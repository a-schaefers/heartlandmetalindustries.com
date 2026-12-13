// The home hero's moving picture: a seamless 8 second loop of the same photograph (a breeze in the
// moss, smoke from the smoker), lying over the still and fading in once it plays. The still is
// what paints first and what stays for anyone who should not get motion, or whose connection is
// too slow for it.
//
// The loop streams as HLS (static/video/hero-v3/: master.m3u8 and four sizes, 360p to 1080p, each
// the whole loop as one CMAF segment, made by scripts/loop-hls.ts):
// - Safari, and every browser on an iPhone or iPad, plays the playlist itself;
// - elsewhere hls.js (its light build, js/hls.<hash>.js, fetched only now) plays it through Media
//   Source Extensions;
// either way the size is chosen once, from the screen and the connection (never larger than the
// picture needs, a step down on a mobile screen or a slow link), because a loop that changed size
// midway would show it on every pass.
//
// The still stays, and no video is fetched at all, when: the visitor asks for reduced motion or
// less data (Save-Data), the connection reports itself 2G or slower than half a megabit, or it
// takes a round trip over a second and a half. If the loop is going to play but the connection
// proves too slow after all (no frame within 10 seconds, or the picture stalling twice), it is
// dropped: the video fades out, hls.js is destroyed and the element emptied, leaving the still.
// It starts on the visitor's first move (or six seconds after the load) and an idle moment, and pauses
// when off screen or in a hidden tab. The site is a single page app, and the loop must not restart each
// time the visitor comes back to the home page: leaving home PARKS the player (the same <video>, its
// hls.js and its buffer, paused in a hidden holder outside the drawn page), and the home view drawn
// again takes it back in place of its fresh placeholder, resuming from the frame it stopped at, with
// no new request, no re-fade and no new listeners. A parked player is let go after ten minutes, when
// reduced motion is switched on, or on a fatal error (then it is the still).
import type Hls from 'hls.js';
import { StallWatch } from './stall.ts';

const still = matchMedia('(prefers-reduced-motion: reduce)');

// /?hero=debug: the loop says what it is doing in the console (its state, why it stayed a still, the
// size it chose, each stall), and starts at once instead of waiting for a first move.
const debug = new URLSearchParams(location.search).get('hero') === 'debug';
const say = (...what: unknown[]) => { if (debug) console.info('[hero loop]', ...what); };

interface Connection { saveData?: boolean; effectiveType?: string; downlink?: number; rtt?: number }
const connection = (): Connection | undefined => (navigator as Navigator & { connection?: Connection }).connection;

/** The ladder (static/video/hero-v3/master.m3u8), by height: what the picture may need. */
const HEIGHTS = [360, 540, 720, 1080];
const START_WITHIN_MS = 10_000;     // no frame by then: the connection is too slow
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

/** The height of the size to play: what the picture needs on this screen (the video fills the
    hero, cropped), no more on a phone or a 3G link, an index into HEIGHTS. */
function wanted(video: HTMLVideoElement): number {
    const dpr = Math.min(devicePixelRatio || 1, 1.5);
    const fills = Math.max(video.clientHeight, video.clientWidth * 9 / 16) * dpr;
    let want = HEIGHTS.findIndex(h => h >= fills);
    if (want < 0) want = HEIGHTS.length - 1;
    const c = connection();
    let cap = HEIGHTS.length - 1;
    if (innerWidth < 700) cap = Math.min(cap, 2);                       // a phone: 720p at most
    if (c?.effectiveType === '3g') cap = Math.min(cap, 1);              // 3G: 540p at most
    if (c?.downlink) cap = Math.min(cap, c.downlink < 1.5 ? 1 : c.downlink < 3 ? 2 : cap);
    return Math.min(want, cap);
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
        // The size is chosen once, from the screen and the link (a loop of one segment has nothing to
        // adapt to later), so the native player is given that size's own playlist, not the master.
        const playNative = () => {
            video.src = url.replace(/master\.m3u8$/, `${HEIGHTS[wanted(video)]}p/index.m3u8`);
            say('native HLS,', video.src);
            video.play().catch(() => {});
        };
        const native = video.canPlayType('application/vnd.apple.mpegurl') !== '';
        // Safari, and every browser on an iPhone or iPad (all Apple's engine), play HLS themselves.
        // Chrome now does too, but it starts at the smallest size and, with one segment, stays there.
        if (native && /Apple/.test(navigator.vendor)) return playNative();
        const script = document.querySelector<HTMLMetaElement>('meta[name="hls-script"]')?.content;
        const HlsJs = script ? await load(script) : null;
        if (active !== a || !video.isConnected) return giveUp(a);
        if (!HlsJs) { say('hls.js unavailable', native ? '(native HLS instead)' : ''); return native ? playNative() : giveUp(a, 'no hls.js and no native HLS', true); }
        const hls = new HlsJs({
            autoStartLoad: false,
            enableWorker: false,                        // fragmented MP4 needs no transmuxing: no worker, no blob: worker
            capLevelToPlayerSize: true,
            // A first guess from the browser's own estimate of the link, when it has one.
            abrEwmaDefaultEstimate: (connection()?.downlink || 5) * 1_000_000 * 0.8,
            maxBufferLength: 6,
            backBufferLength: Infinity,                 // the whole loop stays buffered: no refetch on each pass
        });
        a.hls = hls;
        hls.on(HlsJs.Events.ERROR, (_, error) => { say('hls error', error.type, error.details, error.fatal ? '(fatal)' : ''); if (error.fatal) giveUp(a, `hls ${error.details}`, true); });
        hls.once(HlsJs.Events.MEDIA_ATTACHED, () => hls.loadSource(url));
        hls.once(HlsJs.Events.MANIFEST_PARSED, () => {
            // The size is chosen once, from the screen and the link: the nearest the playlist has.
            const target = HEIGHTS[wanted(video)];
            let level = 0;
            hls.levels.forEach((l, i) => { if (l.height <= target) level = i; });
            say('level', hls.levels[level]?.height + 'p of', hls.levels.map(l => l.height + 'p').join(', '), 'for a', video.clientWidth + 'x' + video.clientHeight, 'box');
            hls.startLevel = level;
            hls.currentLevel = level;                   // and kept: the loop is one segment, so there is nothing to adapt to
            hls.startLoad(0);
            video.play().catch(() => {});
        });
        hls.attachMedia(video);
    };

    // Not with the page: the loop is decoration, so it waits until the page is done and the visitor
    // is there (a first scroll, touch, key or pointer move), or six seconds after the load, whichever
    // comes first, and then for an idle moment. It never competes with the still, the fonts or the
    // script, and a page that is only glanced at never downloads it.
    let started = false;
    const go = () => {
        if (started) return;
        started = true;
        for (const type of ['pointermove', 'pointerdown', 'keydown', 'scroll', 'touchstart']) removeEventListener(type, go);
        ('requestIdleCallback' in window ? requestIdleCallback(() => void start(), { timeout: 2000 }) : setTimeout(() => void start(), 200));
    };
    const arm = () => {
        for (const type of ['pointermove', 'pointerdown', 'keydown', 'scroll', 'touchstart']) addEventListener(type, go, { once: true, passive: true });
        const timer = window.setTimeout(go, 6000);
        stopers.push(() => { clearTimeout(timer); for (const type of ['pointermove', 'pointerdown', 'keydown', 'scroll', 'touchstart']) removeEventListener(type, go); });
    };
    if (debug) { say('starting at once (debug)'); go(); }
    else if (document.readyState === 'complete') arm();
    else on(window, 'load', arm, { once: true });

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
