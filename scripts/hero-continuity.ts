#!/usr/bin/env node
// The hero loop must not restart when the visitor leaves the home page and comes back (the site is
// a single page app): it is parked, then put back, and goes on from the frame it stopped at with no
// new request. This drives a real Chromium over CDP through that, on several routes, then soaks the
// loop for SOAK seconds. Exits 1 on any failure. Not part of `make check` (it needs a browser and a
// served site); run it with `make hero-check` after a change to src/herovideo.ts or src/app.ts.
//
//   node scripts/hero-continuity.ts [--base http://127.0.0.1:8791] [--soak 40]

import { execFileSync } from 'node:child_process';
import puppeteer from 'puppeteer-core';

const arg = (name: string, fallback: string) => { const i = process.argv.indexOf(`--${name}`); return i > 0 ? process.argv[i + 1] : fallback; };
const base = arg('base', 'http://127.0.0.1:8791').replace(/\/$/, '');
const soak = Number(arg('soak', '40'));
const chrome = (() => { for (const n of ['chromium', 'google-chrome', 'google-chrome-stable']) { try { return execFileSync('which', [n], { encoding: 'utf8' }).trim(); } catch { /* next */ } } throw new Error('hero-continuity: no Chrome found'); })();

let failures = 0;
const check = (ok: boolean, what: string) => { console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}`); if (!ok) failures++; };
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

const browser = await puppeteer.launch({ executablePath: chrome, headless: true, args: ['--no-sandbox', '--autoplay-policy=no-user-gesture-required'] });
try {
  const page = await browser.newPage();
  await page.setViewport({ width: 1440, height: 900 });
  const errors: string[] = [];
  page.on('console', (m) => { if (m.type() === 'error' && !/cloudflareinsights/.test(m.text())) errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  let media = 0;
  page.on('request', (r) => { if (/\/video\/|\/js\/hls\./.test(r.url())) media++; });

  // (Page code as strings: this file is Node's, with no DOM types.)
  const probe = () => page.evaluate(`(() => {
    const v = document.querySelector('video.hero-video');
    return v && { state: v.dataset.state || '', on: v.classList.contains('on'), paused: v.paused, t: v.currentTime, d: v.duration, inPage: !!v.closest('#app'), id: v.__id || '' };
  })()`) as Promise<{ state: string; on: boolean; paused: boolean; t: number; d: number; inPage: boolean; id: string } | null>;
  const until = async (fn: () => Promise<boolean>, ms: number) => { const end = Date.now() + ms; while (Date.now() < end) { if (await fn()) return true; await sleep(100); } return false; };

  await page.goto(`${base}/?hero=debug`, { waitUntil: 'load' });
  await page.evaluate(`document.querySelector('video.hero-video').__id = 'the-one'`);
  check(await until(async () => (await probe())?.state === 'playing', 15000), 'the loop starts playing on the home page');
  await sleep(1500);
  const home = (await probe())!;
  check(home.on, `it is faded in (on)  [t=${home.t.toFixed(2)}]`);

  // Away and back, through several kinds of page.
  for (const [label, link] of [['Products', 'a[data-route="products"]'], ['About', 'a[data-route="about"]'], ['Blog', 'a[data-route="blog"]'], ['Contact', 'a[data-route="contact"]']] as const) {
    const before = (await probe())!;
    const requestsBefore = media;
    await page.click(link);
    await sleep(1500);
    const away = await probe();
    check(away !== null && !away.inPage && away.paused, `${label}: the loop is parked (out of the page, paused) while the visitor is elsewhere`);
    await sleep(1500);
    await page.click('a.brand');
    await sleep(250);
    const back = (await probe())!;
    const sameElement = back.id === 'the-one';
    check(sameElement, `${label}: back home it is the same <video> element, not a new one`);
    check(!back.paused && back.state === 'playing' && back.on, `${label}: within 250 ms it is playing and still faded in (state ${back.state}, on ${back.on}, paused ${back.paused})`);
    const jump = Math.abs(back.t - before.t);
    const wrapped = Math.min(jump, back.d - jump);
    check(wrapped < 1.2 && !(before.t > 2 && back.t < 0.5), `${label}: it went on from where it was, not from the start  [${before.t.toFixed(2)} s before, ${back.t.toFixed(2)} s after]`);
    check(media === requestsBefore, `${label}: no new video or hls.js request on the round trip (${media - requestsBefore} made)`);
  }

  // A deep page, then home by the browser's Back button.
  await page.click('a[data-route="products"]'); await sleep(600);
  await page.goBack(); await sleep(400);
  const viaBack = (await probe())!;
  check(!viaBack.paused && viaBack.on && viaBack.id === 'the-one', 'Back button from Products: playing, faded in, same element');

  // Soak: the loop goes on, pass after pass.
  const samples: string[] = [];
  let alive = true;
  for (let s = 0; s < soak; s += 5) { await sleep(5000); const p = await probe(); samples.push(`${p?.state}@${p?.t.toFixed(1)}`); if (!p || p.state !== 'playing' || p.paused) alive = false; }
  check(alive, `soak ${soak} s: still playing at every sample  (${samples.join(' ')})`);
  check(errors.length === 0, `no console errors${errors.length ? ': ' + errors.join(' | ').slice(0, 300) : ''}`);
} finally {
  await browser.close();
}
console.log(failures ? `\n${failures} check(s) failed` : '\nall checks passed');
process.exit(failures ? 1 : 0);
