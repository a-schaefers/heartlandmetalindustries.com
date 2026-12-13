#!/usr/bin/env node
// make build's first step: compile what the pages load, into build/ (git ignores it).
//
//   build/js/app.js    src/app.ts and everything it imports (lit-html from npm included), one
//                      module bundled by esbuild, minified, with its source map
//   build/js/hls.js    src/hls.ts: hls.js's light build apart, which src/herovideo.ts imports only when the
//                      home hero's loop is going to play (not every browser needs it)
//   build/site.css     src/site.css and the Tailwind utilities the templates use (src/, site.el),
//                      compiled by Tailwind's CLI, minified
//   build/brand/       the favicon and the other icons, drawn from one SVG (scripts/brand.ts)
//
// site.el then names each by a hash of its contents (js/app.<hash>.js, site.<hash>.css),
// writes the pages beside them, scripts/cards.ts draws the link-preview cards, and
// scripts/dist.sh publishes it all as public/.
//
//   node scripts/build.ts            everything (make build, and make run on a change)

import { build } from 'esbuild';
import { execFileSync } from 'node:child_process';
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { brandFiles } from './brand.ts';

const ROOT = new URL('..', import.meta.url).pathname;

/** Tailwind's CLI on one stylesheet: the CSS, minified; its own output only when it fails. */
function tailwind(input: string) {
  try {
    return execFileSync(`${ROOT}node_modules/.bin/tailwindcss`, ['--input', input, '--minify'], { cwd: ROOT, stdio: 'pipe', encoding: 'utf8' });
  } catch (err) {
    process.stderr.write((err as { stderr?: string }).stderr ?? '');
    throw new Error(`build: tailwindcss failed on ${input}`);
  }
}

rmSync(`${ROOT}build`, { recursive: true, force: true });
await build({
  absWorkingDir: ROOT,
  entryPoints: ['src/app.ts'],
  outfile: 'build/js/app.js',
  bundle: true,
  format: 'esm',
  target: 'es2022',
  minify: true,
  sourcemap: 'linked',
  logLevel: 'warning',
});
console.log('build: build/js/app.js');
await build({
  absWorkingDir: ROOT,
  entryPoints: ['src/hls.ts'],
  outfile: 'build/js/hls.js',
  bundle: true,
  format: 'esm',
  target: 'es2022',
  minify: true,
  logLevel: 'warning',
});
console.log('build: build/js/hls.js');
mkdirSync(`${ROOT}build`, { recursive: true });
writeFileSync(`${ROOT}build/site.css`, tailwind('src/site.css'));
console.log('build: build/site.css');
mkdirSync(`${ROOT}build/brand`, { recursive: true });
for (const [name, data] of Object.entries(brandFiles('Heartland Metal Industries', '#0d1f21'))) {
  writeFileSync(`${ROOT}build/brand/${name}`, data);
}
console.log('build: build/brand/ (favicon, icons, manifest)');
