#!/usr/bin/env node
// Lighthouse over the Chrome DevTools Protocol, headless: every page type of the site, on both
// form factors (mobile with Lighthouse's simulated slow 4G and 4x CPU, and desktop), each run
// RUNS times with the median of every category kept, to fight noise. Prints a table and exits 1
// when any category on any page is below MIN (99). Not part of CI's required check (a score
// wanders with the machine); run it by hand with `make lighthouse` after a change that could move
// one, locally and, after a deploy, against the live site.
//
//   node scripts/lighthouse.ts [--base http://127.0.0.1:8791] [--runs 3] [--min 99]
//                              [--out DIR] [--only /about/,/contact/] [--form mobile|desktop]
//
// --base is the site to measure: serve public/ the way the site does (wrangler dev -c
// site-worker/wrangler.jsonc --port 8791, after CI=1 make build) so _headers apply, or the live
// address. --out keeps each run's JSON report (default: the OS temp folder, never the repo).
// Chrome is found on PATH (chromium, google-chrome) or named by CHROME_PATH.

import { mkdirSync, writeFileSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { execFileSync } from 'node:child_process';
import { launch } from 'chrome-launcher';
// lighthouse ships no types we need beyond the few fields read here.
// @ts-ignore
import lighthouse from 'lighthouse';
// @ts-ignore
import desktopConfig from 'lighthouse/core/config/desktop-config.js';

const arg = (name: string, fallback: string) => {
  const i = process.argv.indexOf(`--${name}`);
  return i > 0 ? process.argv[i + 1] : fallback;
};
const base = arg('base', 'http://127.0.0.1:8791').replace(/\/$/, '');
const runs = Number(arg('runs', '3'));
const min = Number(arg('min', '99'));
const out = arg('out', mkdtempSync(join(tmpdir(), 'lighthouse-')));
const only = arg('only', '');
const onlyForm = arg('form', '');

// One page of each kind (the sitemap, a lane, a design, the blog list and a post, the legal page,
// the form, and the 404 page by its file (/404.html: Lighthouse refuses to score a page that answers
// HTTP 404, and its robots tag is noindex by design, so its SEO score is not held to MIN).
const PAGES = ['/', '/products/', '/products/garage/', '/products/garage/power-tool-wall-station/', '/products/garden/',
  '/blog/', '/blog/2026-12-12-the-over-built-drill-bit-stand/', '/about/', '/contact/', '/privacy/', '/sitemap/', '/404.html'];
const pages = only ? only.split(',') : PAGES;
const FORMS = ['mobile', 'desktop'].filter((f) => !onlyForm || f === onlyForm);
const CATEGORIES = ['performance', 'accessibility', 'best-practices', 'seo'] as const;

function chromePath(): string {
  if (process.env.CHROME_PATH) return process.env.CHROME_PATH;
  for (const name of ['chromium', 'google-chrome', 'google-chrome-stable', 'chromium-browser']) {
    try { return execFileSync('which', [name], { encoding: 'utf8' }).trim(); } catch { /* next */ }
  }
  throw new Error('lighthouse: no Chrome found; set CHROME_PATH');
}

const median = (xs: number[]) => { const s = [...xs].sort((a, b) => a - b); return s[Math.floor(s.length / 2)]; };

mkdirSync(out, { recursive: true });
const chrome = await launch({ chromePath: chromePath(), chromeFlags: ['--headless=new', '--no-sandbox', '--disable-gpu'] });
const rows: { page: string; form: string; scores: Record<string, number>; notes: string[] }[] = [];
try {
  for (const form of FORMS) {
    for (const path of pages) {
      const url = base + path;
      const got: Record<string, number[]> = Object.fromEntries(CATEGORIES.map((c) => [c, []]));
      const fails = new Map<string, number>();
      for (let i = 0; i < runs; i++) {
        const flags = { port: chrome.port, output: 'json' as const, logLevel: 'error' as const, onlyCategories: [...CATEGORIES] };
        const result = await lighthouse(url, flags, form === 'desktop' ? desktopConfig : undefined);
        if (!result) throw new Error(`lighthouse: no result for ${url}`);
        const lhr = result.lhr;
        writeFileSync(join(out, `${form}${path.replace(/\//g, '_')}${i}.json`), JSON.stringify(lhr));
        for (const c of CATEGORIES) got[c].push(Math.round((lhr.categories[c]?.score ?? 0) * 100));
        for (const [id, audit] of Object.entries<{ score: number | null; scoreDisplayMode: string; title: string }>(lhr.audits)) {
          if (audit.score !== null && audit.score < 1 && audit.scoreDisplayMode !== 'informative' && audit.scoreDisplayMode !== 'notApplicable') {
            fails.set(`${id} (${audit.title})`, (fails.get(`${id} (${audit.title})`) ?? 0) + 1);
          }
        }
      }
      const scores = Object.fromEntries(CATEGORIES.map((c) => [c, median(got[c])]));
      rows.push({ page: path, form, scores, notes: [...fails].filter(([, n]) => n >= Math.ceil(runs / 2)).map(([k]) => k) });
      const flat = CATEGORIES.map((c) => String(scores[c]).padStart(3)).join(' ');
      console.log(`${form.padEnd(7)} ${path.padEnd(52)} ${flat}`);
    }
  }
} finally {
  await chrome.kill();
}

console.log(`\n${'form'.padEnd(7)} ${'page'.padEnd(52)} perf  a11y  best   seo   (median of ${runs}; reports in ${out})`);
let bad = 0;
for (const r of rows) {
  const low = CATEGORIES.filter((c) => r.scores[c] < min && !(r.page === '/404.html' && c === 'seo'));
  if (low.length) {
    bad++;
    console.log(`BELOW ${min}: ${r.form} ${r.page}: ${low.map((c) => `${c} ${r.scores[c]}`).join(', ')}`);
    for (const n of r.notes) console.log(`    ${n}`);
  }
}
console.log(bad ? `\n${bad} page/form combination(s) below ${min}` : `\nall categories >= ${min} on every page and form factor`);
process.exit(bad ? 1 : 0);
