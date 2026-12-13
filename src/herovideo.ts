// The home hero's moving picture: a seamless 8 second loop of the same photograph (a breeze in the
// moss, smoke from the smoker), lying over the still and fading in once it plays. The still is
// what paints first and what stays for anyone who should not get motion, or whose connection is
// too slow for it.
//
// The loop streams as HLS (static/video/hero-v4/: master.m3u8 and five sizes, 240p to 1080p, each in four
// 2 second segments that start on a key frame, made by scripts/loop-hls.ts):
// - Safari, and every browser on an iPhone or iPad, plays the playlist itself (given the one size's own
//   playlist, chosen below);
// - elsewhere hls.js (its light build, js/hls.<hash>.js, fetched only now) plays it through Media
//   Source Extensions;
// either way the size is chosen once, from the screen and the connection: never larger than the picture
// needs, a step down on a phone, and never one the link cannot carry (the browser's own estimate of it, at
// half, against what each size really averages). hls.js may then step DOWN if the link fails it, never up
// (a loop that changed size midway would show it on every pass). The first frame needs only the first
// 2 second segment (25 to 440 KiB depending on the size), fetched in parallel with the hls.js file itself.
//
// The still stays, and no video is fetched at all, when: the visitor asks for reduced motion or less data
// (Save-Data), the connection reports itself 2G or slower than half a megabit, or it takes a round trip
// over a second and a half. If the loop is going to play but the connection proves too slow after all (no
// frame within 10 seconds, or the picture stalling for good), it is dropped for the rest of the visit: the
// video fades out, hls.js is destroyed and the element emptied, leaving the still.
// It starts when the hero photo has painted and the page has loaded, on the visitor's first move or 2.5 s
// later, and the browser is idle, and pauses when off screen or in a
// hidden tab. The site is a single page app, and the loop must not restart each time the visitor comes back
// to the home page: leaving home PARKS the player (the same <video>, its hls.js and its buffer, paused in a
// hidden holder outside the drawn page), and the home view drawn again takes it back in place of its fresh
// placeholder, resuming from the frame it stopped at, with no new request, no re-fade and no new listeners.
// A parked player is let go after ten minutes, when reduced motion is switched on, or on a fatal error (then
// it is the still).
import type Hls from 'hls.js';
import { StallWatch } from './stall.ts';

const still = matchMedia('(prefers-reduced-motion: reduce)');

// /?hero=debug: the loop says what it is doing in the console (its state, why it stayed a still, the
// size it chose, each stall), and starts at once instead of waiting for a first move.
const debug = new URLSearchParams(location.search).get('hero') === 'debug';
const say = (...what: unknown[]) => { if (debug) console.info('[hero loop]', ...what); };

interface Connection { saveData?: boolean; effectiveType?: string; downlink?: number; rtt?: number }
const connection = (): Connection | undefined => (navigator as Navigator & { connection?: Connection }).connection;

/** The ladder (static/video/hero-v4/master.m3u8), by height, and what each size averages in kilobits a
    second (the figures scripts/loop-hls.ts prints), to choose before the playlist has been fetched. */
const HEIGHTS = [240, 360, 540, 720, 1080];
const AVERAGE_KBPS = [115, 243, 533, 976, 1994];
const START_WITHIN_MS = 10_000;     // no frame by then: the connection is too slow
const START_AFTER_PAINT_MS = 2500;  // the longest the loop waits, after the photo has painted, for the visitor to move
const STALLS_ALLOWED = 2;           // lasting stalls (src/stall.ts) beyond this: too slow

/** Why the loop should not be fetched at all here, or '' when it may be. */
function reasonForStill(): string {
    const c = connection();
    if (still.matches) return 'reduced motion';
    if (c?.saveData) return 'save-data';
    if (c?.effectiveType && /(^|-)2g$/.test(c.effectiveType)) return '2g';
    if (c?.downlink !== undefined && c.downlink > 0 && c.downlink < 0.5) return 'slow link';
    if (c?.rtt !== undefined && c.rtt > 1500) return 'high latency';
    return '';
}

/** What the link can carry for this loop, in kilobits a second: half of what the browser reports (the page
    shares it), or a guess where it reports nothing (Safari, Firefox). */
function usableKbps(): number {
    const c = connection();
    const mbps = c?.downlink || (c?.effectiveType === '3g' ? 0.8 : c?.effectiveType === '4g' ? 4 : 3);
    return mbps * 1000 * 0.5;
}

/** The size to play, an index into HEIGHTS: what the picture needs on this screen (the video fills the
    hero, cropped), 540p at most on a phone (720p when the link is quick), and none the link cannot carry. */
function wanted(video: HTMLVideoElement): number {
    const dpr = Math.min(devicePixelRatio || 1, 1.5);
    const fills = Math.max(video.clientHeight, video.clientWidth * 9 / 16) * dpr;
    let want = HEIGHTS.findIndex(h => h >= fills);
    if (want < 0) want = HEIGHTS.length - 1;
    let cap = HEIGHTS.length - 1;
    if (innerWidth < 700) cap = usableKbps() >= 3000 ? 3 : 2;
    const carry = AVERAGE_KBPS.reduce((best, kbps, i) => (kbps <= usableKbps() ? i : best), 0);
    return Math.min(want, cap, carry);
}

/** Fetch what the first frame needs, at once and beside the hls.js file (all the names are the ladder's),
    so by the time hls.js asks for them they are in the browser's cache. */
function warm(url: string, height: number) {
    const sized = url.replace(/master\.m3u8$/, `${height}p/`);
    for (const u of [url, `${sized}index.m3u8`, `${sized}init.mp4`, `${sized}seg-0.m4s`]) {
        fetch(u).then(r => r.arrayBuffer()).catch(() => {});
    }
}

interface Active {
    video: HTMLVideoElement; hls?: Hls; timer?: number; watch: StallWatch; stop: () => void;
    /** Out of the page, in the hidden holder, paused; and the timer that lets it go in the end. */
    parked?: boolean; parkTimer?: number;
    /** Play it if it may be seen (after it is put back). */
    resume: () => void;
}
let active: Active | null = null;
/** The connection proved too slow, or the stream failed: the still for the rest of this visit. */
let abandoned = false;
const PARK_MS = 10 * 60 * 1000;
let holderEl: HTMLElement | undefined;
const holder = () => holderEl ??= Object.assign(document.body.appendChild(document.createElement('div')), { id: 'hero-park', hidden: true });
let hlsjs: Promise<typeof Hls | null> | undefined;

function load(script: string) {
    return hlsjs ??= import(/* @vite-ignore */ script).then(
        (module: { default: typeof Hls }) => (module.default.isSupported() ? module.default : null),
        () => null);
}

/** Leave the still: the video fades out, hls.js is destroyed and the element emptied. */
function giveUp(a: Active, why = '', permanent = false) {
    if (active !== a) return;
    if (permanent) abandoned = true;
    say('gave up:', why || 'unspecified', 'state was', a.video.dataset.state, a.parked ? '(parked)' : '');
    clearTimeout(a.timer);
    clearTimeout(a.parkTimer);
    a.watch.stop();
    a.video.classList.remove('on');
    a.video.pause();
    a.hls?.destroy();
    a.hls = undefined;
    a.video.removeAttribute('src');
    a.video.load();
    a.video.dataset.state = 'still';
    a.stop();
    if (a.parked) a.video.remove();
    active = null;
}

const fullyBuffered = (v: HTMLVideoElement) => v.buffered.length > 0 && v.buffered.end(v.buffered.length - 1) >= (v.duration || Infinity) - 0.2;

/** The visitor is leaving the home page: take the player out of the page, paused, before the page is
    redrawn (call it ahead of the new view). The same element goes to a hidden holder in one task, so
    the browser does not treat it as removed; nothing decodes or loads while it is there. */
export function parkHero(root: ParentNode) {
    const a = active;
    if (!a || a.parked || !root.contains(a.video)) return;
    a.parked = true;
    a.watch.stop();
    a.video.pause();
    holder().append(a.video);
    if (a.hls && !fullyBuffered(a.video)) a.hls.stopLoad();     // a loop still arriving waits, too
    a.parkTimer = window.setTimeout(() => giveUp(a, 'parked for ten minutes'), PARK_MS);
    say('parked at', a.video.currentTime.toFixed(2));
}

/** The home view is drawn again: its fresh placeholder gives way to the parked player, which goes on
    from the frame it stopped at (already `on`, so nothing re-fades). */
function unpark(a: Active, slot: HTMLVideoElement) {
    clearTimeout(a.parkTimer);
    a.parked = false;
    slot.replaceWith(a.video);                                  // one task: not removed, not reset
    if (a.hls && !fullyBuffered(a.video)) a.hls.startLoad(a.video.currentTime);
    a.video.play().catch(() => {});
    a.resume();
    say('resumed at', a.video.currentTime.toFixed(2));
}

/** Start the hero's loop (if this page has one and the connection and the visitor allow it), or put
    the parked one back. Run after each view is drawn. */
export function heroVideo(root: ParentNode) {
    if (active && !active.parked && !active.video.isConnected) giveUp(active, 'removed from the page');
    const video = root.querySelector<HTMLVideoElement>('video.hero-video[data-hls]');
    if (!video) return;
    if (active?.parked) {
        if (still.matches || reasonForStill()) giveUp(active, reasonForStill() || 'reduced motion');
        else return unpark(active, video);
    }
    if (video.dataset.state) return;
    const reason = abandoned ? 'too slow earlier in this visit' : reasonForStill();
    if (reason) { video.dataset.state = 'still'; say('still:', reason); return; }
    video.dataset.state = 'waiting';
    video.muted = true;

    const stopers: (() => void)[] = [];
    const a: Active = {
        video,
        watch: new StallWatch({
            allowed: STALLS_ALLOWED,
            stuck: () => video.readyState < 3 && !video.paused,
            tooSlow: () => giveUp(a, 'stalled too often', true),
        }),
        stop: () => stopers.forEach(f => f()),
        resume: () => {},
    };
    const on = <T extends EventTarget>(target: T, type: string, fn: EventListener, options?: AddEventListenerOptions) => {
        target.addEventListener(type, fn, options);
        stopers.push(() => target.removeEventListener(type, fn));
    };

    const start = async () => {
        active = a;
        if (!video.isConnected || still.matches || reasonForStill()) return giveUp(a, reasonForStill() || 'reduced motion or removed');
        video.dataset.state = 'loading';
        a.timer = window.setTimeout(() => giveUp(a, `no frame within ${START_WITHIN_MS / 1000} s`, true), START_WITHIN_MS);
        on(video, 'playing', () => {
            clearTimeout(a.timer);
            a.watch.playing();
            const first = video.dataset.state !== 'playing';
            video.dataset.state = 'playing';
            video.classList.add('on');
            if (first) say('playing', video.videoWidth + 'x' + video.videoHeight, 'via', a.hls ? 'hls.js' : 'native HLS');
        });
        // A loop's seam fires 'waiting' on every pass: a stall counts only if it lasts (src/stall.ts).
        on(video, 'waiting', () => { if (video.dataset.state === 'playing') { say('waiting at', video.currentTime.toFixed(2)); a.watch.waiting(); } });
        const url = video.dataset.hls!;
        // What the first frame needs is fetched now, beside the hls.js file, not one after the other.
        warm(url, HEIGHTS[wanted(video)]);
        // The size is chosen once, from the screen and the link, so the native player is given that
        // size's own playlist, not the master.
        const playNative = () => {
            video.src = url.replace(/master\.m3u8$/, `${HEIGHTS[wanted(video)]}p/index.m3u8`);
            say('native HLS,', video.src);
            video.play().catch(() => {});
        };
        const native = video.canPlayType('application/vnd.apple.mpegurl') !== '';
        // Safari, and every browser on an iPhone or iPad (all Apple's engine), play HLS themselves.
        // Chrome now does too, but it starts at the smallest size and picks no better, so hls.js plays it there.
        if (native && /Apple/.test(navigator.vendor)) return playNative();
        const script = document.querySelector<HTMLMetaElement>('meta[name="hls-script"]')?.content;
        const HlsJs = script ? await load(script) : null;
        if (active !== a || !video.isConnected) return giveUp(a);
        if (!HlsJs) { say('hls.js unavailable', native ? '(native HLS instead)' : ''); return native ? playNative() : giveUp(a, 'no hls.js and no native HLS', true); }
        const hls = new HlsJs({
            autoStartLoad: false,
            enableWorker: false,                        // fragmented MP4 needs no transmuxing: no worker, no blob: worker
            // A first guess from the browser's own estimate of the link, when it has one.
            abrEwmaDefaultEstimate: (connection()?.downlink || 5) * 1_000_000 * 0.8,
            maxBufferLength: 10,                        // the whole loop (8 s) is fetched at once
            backBufferLength: Infinity,                 // the whole loop stays buffered: no refetch on each pass
        });
        a.hls = hls;
        hls.on(HlsJs.Events.ERROR, (_, error) => { say('hls error', error.type, error.details, error.fatal ? '(fatal)' : ''); if (error.fatal) giveUp(a, `hls ${error.details}`, true); });
        hls.once(HlsJs.Events.MEDIA_ATTACHED, () => hls.loadSource(url));
        hls.once(HlsJs.Events.MANIFEST_PARSED, () => {
            // The size chosen from the screen and the link, in the playlist's own figures: the largest
            // that is no taller than the picture needs and averages less than the link can carry.
            const target = HEIGHTS[wanted(video)], kbps = usableKbps();
            let level = 0;
            hls.levels.forEach((l, i) => { if (l.height <= target && (l.averageBitrate || l.bitrate) / 1000 <= kbps) level = i; });
            say('level', hls.levels[level]?.height + 'p of', hls.levels.map(l => l.height + 'p').join(', '), 'for a', video.clientWidth + 'x' + video.clientHeight, 'box on about', Math.round(kbps * 2 / 100) / 10, 'Mbps');
            // It starts there and may only step DOWN if the link fails it: a loop that moved up midway
            // would show a change of quality on every pass.
            hls.startLevel = level;
            hls.autoLevelCapping = level;
            hls.startLoad(0);
            video.play().catch(() => {});
        });
        hls.attachMedia(video);
    };

    // As soon as the still has painted (the page's largest contentful paint is the hero photo) and the page
    // has loaded, and the browser has a moment to spare: never ahead of the photo, the fonts or the script,
    // and the loop's own downloads never compete with the paint that tells people the page is here.
    const painted = new Promise<void>(resolve => {
        const done = () => resolve();
        setTimeout(done, 2500);                                 // where the browser reports no LCP: do not wait for it
        try {
            const po = new PerformanceObserver(list => {
                if (list.getEntries().some(e => (e as PerformanceEntry & { element?: Element }).element?.closest('.hero'))) { po.disconnect(); done(); }
            });
            po.observe({ type: 'largest-contentful-paint', buffered: true });
        } catch { done(); }
    });
    const loaded = new Promise<void>(resolve => (document.readyState === 'complete' ? resolve() : addEventListener('load', () => resolve(), { once: true })));
    // Then at once on the visitor's first move, scroll, touch or key, or after 2.5 s if there is none. The
    // wait keeps the loop's own work (the hls.js file, parsing it, the first segment) out of the page's
    // first moments, which the browser (and Lighthouse) judges the page by.
    const INPUTS = ['pointermove', 'pointerdown', 'keydown', 'scroll', 'touchstart', 'wheel'];
    const begin = () => {
        let fired = false;
        const go = () => {
            if (fired) return;
            fired = true;
            clearTimeout(timer);
            for (const type of INPUTS) removeEventListener(type, go);
            ('requestIdleCallback' in window ? requestIdleCallback(() => void start(), { timeout: 1500 }) : setTimeout(() => void start(), 100));
        };
        const timer = window.setTimeout(go, debug ? 0 : START_AFTER_PAINT_MS);
        for (const type of INPUTS) addEventListener(type, go, { once: true, passive: true });
        stopers.push(() => { fired = true; clearTimeout(timer); for (const type of INPUTS) removeEventListener(type, go); });
    };
    if (debug) say('starting once the photo has painted and the page has loaded');
    void Promise.all([painted, loaded]).then(() => { if (video.isConnected || active?.video === video) begin(); });

    // Paused whenever it cannot be seen: off screen, or in a hidden tab.
    let visible = true;
    const sync = () => {
        if (!video.src && !a.hls) return;
        if (visible && !document.hidden && !still.matches) video.play().catch(() => {});
        else video.pause();
    };
    a.resume = () => { visible = true; sync(); };   // put back in the page: the observer then says what is true
    const seen = new IntersectionObserver(([e]) => { visible = e.isIntersecting; sync(); });
    seen.observe(video);
    stopers.push(() => seen.disconnect());
    on(document, 'visibilitychange', sync);
    on(still, 'change', () => { if (still.matches) giveUp(a); });
}
