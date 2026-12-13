#!/usr/bin/env node
// Time to the first frame of the home hero's loop, on throttled mobile profiles, in real Chromium
// over CDP: a phone viewport (390x844 at 3x, touch), 4x CPU slowdown and DevTools' network presets
// (Fast 4G: 9 Mbps, 170 ms; Slow 4G: 1.6 Mbps, 150 ms), no input from the visitor. Prints, per
// profile (each run a cold visit in a fresh browser context), the median over RUNS of: ms from navigation start to the first 'playing', the video bytes
// fetched by then, and the size chosen; or 'still' when the loop was (rightly) never started.
//
//   node scripts/hero-ttff.ts [--base http://127.0.0.1:8791] [--runs 3]

import { execFileSync } from 'node:child_process';
import puppeteer from 'puppeteer-core';

const arg = (name: string, fallback: string) => { const i = process.argv.indexOf(`--${name}`); return i > 0 ? process.argv[i + 1] : fallback; };
const base = arg('base', 'http://127.0.0.1:8791').replace(/\/$/, '');
const runs = Number(arg('runs', '3'));
const chrome = (() => { for (const n of ['chromium', 'google-chrome', 'google-chrome-stable']) { try { return execFileSync('which', [n], { encoding: 'utf8' }).trim(); } catch { /* next */ } } throw new Error('hero-ttff: no Chrome found'); })();

const PROFILES = [
  { name: 'Fast 4G, 4x CPU', down: 9_000_000, up: 1_500_000, rtt: 170, cpu: 4 },
  { name: 'Slow 4G, 4x CPU', down: 1_600_000, up: 750_000, rtt: 150, cpu: 4 },
  { name: 'No throttling', down: -1, up: -1, rtt: 0, cpu: 1 },
];
const median = (xs: number[]) => { const s = [...xs].sort((a, b) => a - b); return s[Math.floor(s.length / 2)]; };

const browser = await puppeteer.launch({ executablePath: chrome, headless: true, args: ['--no-sandbox', '--autoplay-policy=no-user-gesture-required'] });
try {
  for (const p of PROFILES) {
    const times: number[] = [], bytes: number[] = []; let size = '', still = 0;
    for (let i = 0; i < runs; i++) {
      // A cold visit: a fresh browser context (no cache from earlier runs), the cache on within it.
      const context = await browser.createBrowserContext();
      const page = await context.newPage();
      await page.emulate({ viewport: { width: 390, height: 844, deviceScaleFactor: 3, isMobile: true, hasTouch: true }, userAgent: 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0 Mobile Safari/537.36' });
      const cdp = await page.createCDPSession();
      await cdp.send('Network.enable');
      await cdp.send('Network.emulateNetworkConditions', { offline: false, latency: p.rtt, downloadThroughput: p.down < 0 ? -1 : p.down / 8, uploadThroughput: p.up < 0 ? -1 : p.up / 8 });
      await cdp.send('Emulation.setCPUThrottlingRate', { rate: p.cpu });
      let videoBytes = 0;
      cdp.on('Network.loadingFinished', (e: { encodedDataLength: number; requestId: string }) => { if (urls.get(e.requestId)) videoBytes += e.encodedDataLength; });
      const urls = new Map<string, boolean>();
      cdp.on('Network.requestWillBeSent', (e: { requestId: string; request: { url: string } }) => { urls.set(e.requestId, /\/video\//.test(e.request.url)); });
      await page.evaluateOnNewDocument(`document.addEventListener('playing', (e) => { if (e.target.classList && e.target.classList.contains('hero-video') && !window.__ttff) window.__ttff = { t: performance.now(), h: e.target.videoHeight }; }, true);`);
      await page.goto(base + '/', { waitUntil: 'load' });
      const deadline = Date.now() + 40000;
      let got: { t: number; h: number } | null = null;
      while (Date.now() < deadline && !got) { await new Promise((r) => setTimeout(r, 100)); got = await page.evaluate('window.__ttff || null') as { t: number; h: number } | null; }
      if (got) { times.push(got.t); bytes.push(videoBytes); size = `${got.h}p`; } else still++;
      await context.close();
    }
    console.log(`${p.name.padEnd(18)} ${times.length ? `first frame at ${(median(times) / 1000).toFixed(1)} s, ${(median(bytes) / 1024).toFixed(0)} KiB of video, ${size}` : 'still (no video started)'}${still && times.length ? ` (${still} of ${runs} runs never started)` : ''}`);
  }
} finally {
  await browser.close();
}
