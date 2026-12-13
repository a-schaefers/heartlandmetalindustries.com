#!/usr/bin/env node
// Check public/ (make dist) before it ships: every link resolves, every page carries its tags,
// and it fits Workers Static Assets. make check runs it; so does CI, on every pull request.
//
// Every href, src and poster in the pages (also inside the #site-data JSON), every url() in the
// styles, every preview picture and every link in the feed must name a file in public/ (or a
// page's directory). A script's relative imports must reach a published file: esbuild bundles
// src/app.ts whole (scripts/build.ts), so it has none, and one that isn't published (a chunk,
// were the bundle ever split) fails here rather than on the site. Each file is under the 25 MiB a
// static asset may be.
//
// Every page, the product pages and every post among them, must carry, as the press site's do:
// a title, a description, the canonical address (its own), the Open Graph set (site name, type,
// locale, title, description, url, image with its size and alt), Twitter's summary_large_image set
// (title, description, image, alt), structured data that parses (an Organization on every page, a
// Product on a design's page, a BlogPosting on a post, a breadcrumb trail on all but the home
// page), the theme colour and the icon links. Its og:image must be a file in public/, a JPEG
// 1200 by 630. Each page names one h1 where the build draws the view, no id twice, an alt and a
// size on every picture. The icons and the manifest are there, and the sitemap lists every page.
//
// The cache names: every hashed file (js/app.<hash>.js, site.<hash>.css, the fonts, the
// pictures) carries the first ten hex of its own sha1, which browsers keep for good on the
// strength of; and version.json names exactly the script and styles every page loads (src/version.ts
// asks it whether an open tab is behind a deploy).
//
// And no draft: nothing from a collection's drafts/ folder (content/blog/drafts/) may be in
// public/ or build/, neither a file of the folder (its .KEEP, a picture) nor anything of a
// draft in it (its page, its place in a listing or #site-data, its feed item, its sitemap
// entry, the build's list of drafts). Only a local build has them (site.el's site--drafts-p):
// CI's and make check's (DRAFTS=0) never do, and one that did fails here before it ships.
//
//   node scripts/check-dist.ts

import { createHash } from 'node:crypto';
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

const ROOT = new URL('..', import.meta.url).pathname;
const PUBLIC = join(ROOT, 'public');
const SITE = 'https://heartlandmetalindustries.com/';
const LIMIT = 25 * 1024 * 1024;

function fail(message: string): never {
  console.error(`check-dist: ${message}`);
  process.exit(1);
}

function walk(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? walk(path) : [path];
  });
}

let paths: string[] = [];
try {
  paths = walk(PUBLIC);
} catch {
  fail('no public/: run make build first');
}
const files = new Map(paths.map((p) => [relative(PUBLIC, p), p]));
for (const page of ['index.html', '404.html']) if (!files.has(page)) fail(`public/ has no ${page}`);
const big = [...files].filter(([, p]) => statSync(p).size > LIMIT).map(([k]) => k);
if (big.length) fail(`over 25 MiB, too big for a static asset: ${big.join(', ')}`);
// Workers Static Assets refuses a _headers file of more than 100 rules, and the whole deploy with it.
const rules = readFileSync(join(PUBLIC, '_headers'), 'utf8').split('\n').filter((l) => l.startsWith('/')).length;
if (rules > 100) fail(`_headers has ${rules} rules, Cloudflare allows 100 (scripts/dist.sh writes them)`);

// No draft. Each draft is known by its collection's folder (its route) and its slug, found
// on disk, so a draft is caught whatever the build made of it.
{
  const CONTENT = join(ROOT, 'content');
  const BUILD = join(ROOT, 'build');
  const drafts = readdirSync(CONTENT, { withFileTypes: true })
    .filter((d) => d.isDirectory() && existsSync(join(CONTENT, d.name, 'drafts')))
    .flatMap((d) => readdirSync(join(CONTENT, d.name, 'drafts'))
      .filter((n) => n.endsWith('.org') && !/^[.#]/.test(n))
      .map((n) => ({ route: d.name, slug: n.slice(0, -'.org'.length) })));
  const escape = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const leaks: string[] = [];
  for (const [key] of files) if (/^[^/]+\/drafts\//.test(key)) leaks.push(`public/${key}: a drafts/ folder's file`);
  const texts = [...[...files].map(([k, p]) => [`public/${k}`, p]),
    ...(existsSync(BUILD) ? walk(BUILD).map((p) => [relative(ROOT, p), p]) : [])]
    .filter(([k]) => /\.(html|xml|txt|json)$/.test(k) && !k.startsWith('build/dist/'));
  for (const [key, path] of texts) {
    const text = readFileSync(path, 'utf8');
    if (key === 'build/drafts.txt' && text.trim()) leaks.push(`${key}: lists drafts (${text.trim().split('\n').join(', ')})`);
    if (/"draft":true/.test(text)) leaks.push(`${key}: an entry marked draft`);
    for (const m of text.matchAll(/(?<![\w-])([\w-]+)\/drafts\//g)) leaks.push(`${key}: names ${m[1]}/drafts/`);
    for (const { route, slug } of drafts) {
      if (new RegExp(`(?<![\\w-])${escape(route)}/${escape(slug)}(?![\\w.-])|"slug":"${escape(slug)}"`).test(text)) {
        leaks.push(`${key}: has the draft ${route}/drafts/${slug}.org`);
      }
    }
  }
  if (leaks.length) {
    const shown = [...new Set(leaks)];
    fail(`${shown.length} draft leak(s) (a drafts/ folder reached the site; build it as CI does, DRAFTS=0 make build):\n  ${
      shown.slice(0, 12).join('\n  ')}${shown.length > 12 ? `\n  ...and ${shown.length - 12} more` : ''}`);
  }
}

const exists = (path: string) => path === '' ? files.has('index.html')
  : path.endsWith('/') ? files.has(`${path}index.html`)
  : files.has(path) || files.has(`${path}/index.html`);

const broken: string[] = [];
function target(ref: string) {
  let path = ref.replace(/[?#].*$/s, '');
  if (path.startsWith(SITE)) path = path.slice(SITE.length);
  else if (path.startsWith('/') && !path.startsWith('//')) path = path.slice(1);
  else if (/^[a-z][a-z0-9+.-]*:/i.test(path) || path.startsWith('//')) return null; // elsewhere
  try {
    return decodeURIComponent(path);
  } catch {
    return ref;
  }
}
function note(key: string, ref: string) {
  if (ref === '' || ref.startsWith('#')) return;
  const path = target(ref);
  if (path !== null && !exists(path)) broken.push(`${key}: ${ref}`);
}

for (const [key, path] of files) {
  if (key.endsWith('.js')) {
    const text = readFileSync(path, 'utf8');
    for (const m of text.matchAll(/(?:\bfrom\s*|\bimport\s*\(?\s*)['"](\.\.?\/[^'"]+)['"]/g)) {
      const imported = new URL(m[1], `${SITE}${key}`).pathname.slice(1);
      if (!files.has(imported)) broken.push(`${key}: ${m[1]} (not published: scripts/build.ts bundles what src/app.ts imports)`);
    }
    continue;
  }
  if (!/\.(html|css|xml)$/.test(key)) continue;
  const text = readFileSync(path, 'utf8');
  for (const m of text.matchAll(/\b(?:href|src|poster)=\\?"([^"\\]*)\\?"/g)) note(key, m[1]);
  for (const m of text.matchAll(/\bsrcset=\\?"([^"\\]*)\\?"/g)) for (const part of m[1].split(',')) note(key, part.trim().split(/\s+/)[0]);
  for (const m of text.matchAll(/\bcontent=\\?"(https:\/\/[^"\\]*)\\?"/g)) note(key, m[1]);
  for (const m of text.matchAll(/url\(\s*['"]?([^'")]+)['"]?\s*\)/g)) if (!m[1].startsWith('data:')) note(key, m[1]);
  if (key.endsWith('.xml')) {
    for (const m of text.matchAll(/<(?:link|loc)>(https:\/\/[^<]*)</g)) note(key, m[1]);
    for (const m of text.matchAll(/\burl="(https:\/\/[^"]*)"/g)) note(key, m[1]);
  }
}

// The cache names.
const hashed = [...files.keys()].filter((k) => /\.[0-9a-f]{10}\.(js|css|woff2|webp)$/.test(k));
for (const k of hashed) {
  const want = createHash('sha1').update(readFileSync(files.get(k)!)).digest('hex').slice(0, 10);
  if (!k.includes(`.${want}.`)) broken.push(`${k}: named for a hash that isn't its content's (${want})`);
}
let version: { build?: string, assets?: Record<string, string> } = {};
try {
  version = JSON.parse(readFileSync(join(PUBLIC, 'version.json'), 'utf8'));
} catch {
  broken.push('version.json: missing or not JSON');
}
const named = Object.entries(version.assets ?? {}).map(([name, hash]) => name.replace(/\.(js|css)$/, `.${hash}.$1`));
if (!/^[0-9a-f]{12}$/.test(version.build ?? '') || named.length !== 2) broken.push(`version.json: not {build, assets: {app.js, site.css}}: ${JSON.stringify(version)}`);
for (const [k, p] of files) {
  if (!k.endsWith('.html')) continue;
  const html = readFileSync(p, 'utf8');
  for (const n of named) if (!html.includes(n)) broken.push(`${k}: doesn't load ${n}, which version.json names`);
}

// Every page's tags.
function jpegSize(file: string): [number, number] | null {
  const b = readFileSync(file);
  if (b[0] !== 0xff || b[1] !== 0xd8) return null;
  for (let i = 2; i + 9 < b.length;) {
    if (b[i] !== 0xff) { i++; continue; }
    const marker = b[i + 1];
    if (marker >= 0xc0 && marker <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(marker)) return [b.readUInt16BE(i + 7), b.readUInt16BE(i + 5)];
    i += 2 + b.readUInt16BE(i + 2);
  }
  return null;
}
const unescapeHtml = (s: string) => s.replace(/&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
const pages = [...files].filter(([k]) => k.endsWith('.html'));
const sitemap = files.has('sitemap.xml') ? readFileSync(files.get('sitemap.xml')!, 'utf8') : '';
for (const [file, name] of [['favicon.ico', 'favicon.ico'], ['favicon.svg', 'favicon.svg'], ['apple-touch-icon.png', 'apple-touch-icon.png'],
  ['icon-192.png', 'icon-192.png'], ['icon-512.png', 'icon-512.png'], ['manifest.webmanifest', 'manifest.webmanifest'], ['robots.txt', 'robots.txt'], ['rss.xml', 'rss.xml'], ['sitemap.xml', 'sitemap.xml']]) {
  if (!files.has(file)) broken.push(`public/ has no ${name}`);
}
for (const [key, path] of pages) {
  const html = readFileSync(path, 'utf8');
  const bad = (what: string) => broken.push(`${key}: ${what}`);
  const meta = (attr: string, name: string) => {
    const m = html.match(new RegExp(`<meta ${attr}="${name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}" content="([^"]*)">`));
    return m ? unescapeHtml(m[1]) : null;
  };
  const dir = key === 'index.html' ? '' : key.replace(/index\.html$/, '');
  const title = html.match(/<title>([^<]*)<\/title>/)?.[1];
  if (!title || title.length < 3) bad('no <title>');
  if (!/<html lang="en"/.test(html)) bad('no <html lang>');
  if (!/<meta name="viewport"/.test(html)) bad('no viewport');
  for (const [attr, name] of [['name', 'description'], ['property', 'og:site_name'], ['property', 'og:type'], ['property', 'og:locale'],
    ['property', 'og:title'], ['property', 'og:description'], ['property', 'og:url'], ['property', 'og:image'], ['property', 'og:image:width'],
    ['property', 'og:image:height'], ['property', 'og:image:alt'], ['name', 'twitter:card'], ['name', 'twitter:title'],
    ['name', 'twitter:description'], ['name', 'twitter:image'], ['name', 'twitter:image:alt'], ['name', 'theme-color']] as const) {
    if (!meta(attr, name)) bad(`no <meta ${attr}="${name}">`);
  }
  const description = meta('name', 'description') ?? '';
  if (description.length < 30 || description.length > 320) bad(`description is ${description.length} characters (30 to 320)`);
  if (meta('name', 'twitter:card') !== 'summary_large_image') bad('twitter:card is not summary_large_image');
  for (const [a, b] of [['og:title', 'twitter:title'], ['og:description', 'twitter:description'], ['og:image', 'twitter:image']]) {
    if (meta('property', a) !== meta('name', b)) bad(`${a} and ${b} differ`);
  }
  if (meta('property', 'og:image:width') !== '1200' || meta('property', 'og:image:height') !== '630') bad('og:image is not declared 1200 by 630');
  const url = `${SITE}${dir}`;
  if (!/<meta name="robots" content="noindex">/.test(html)) {
    const canonical = html.match(/<link rel="canonical" href="([^"]*)">/)?.[1];
    if (canonical !== url) bad(`canonical is ${canonical}, not ${url}`);
    if (meta('property', 'og:url') !== url) bad(`og:url is ${meta('property', 'og:url')}, not ${url}`);
    if (!sitemap.includes(`<loc>${url}</loc>`)) bad(`not in sitemap.xml (${url})`);
  }
  const image = meta('property', 'og:image');
  if (image) {
    const file = target(image);
    if (file === null || !files.has(file)) bad(`og:image ${image} is not a file in public/`);
    else if (!/^cards\/.+\.[0-9a-f]{10}\.jpg$/.test(file)) bad(`og:image ${file} is not one of the build's cards`);
    else {
      const size = jpegSize(files.get(file)!);
      if (!size || size[0] !== 1200 || size[1] !== 630) bad(`og:image ${file} is ${size?.join('x') ?? 'not a JPEG'}, not 1200x630`);
    }
  }
  // A page that offers a video to link previews (og:video) offers a real MP4 over https, says what it is and
  // how big, and keeps its card image as the fallback for platforms that cannot play it.
  const video = meta('property', 'og:video');
  if (video) {
    const file = target(video);
    if (file === null || !files.has(file)) bad(`og:video ${video} is not a file in public/`);
    else if (!/\.mp4$/.test(file)) bad(`og:video ${file} is not an .mp4`);
    if (!video.startsWith('https://')) bad(`og:video ${video} is not https`);
    if (meta('property', 'og:video:secure_url') !== video) bad('og:video:secure_url is not og:video');
    if (meta('property', 'og:video:type') !== 'video/mp4') bad('og:video:type is not video/mp4');
    for (const n of ['og:video:width', 'og:video:height']) if (!/^\d+$/.test(meta('property', n) ?? '')) bad(`${n} is not a number`);
    if (!image) bad('og:video without an og:image to fall back to');
  }
  for (const rel of ['icon" href="/favicon.ico', 'icon" href="/favicon.svg', 'apple-touch-icon" href="/apple-touch-icon.png', 'manifest" href="/manifest.webmanifest']) {
    if (!html.includes(`<link rel="${rel}"`)) bad(`no <link rel="${rel.split('"')[0]}"> to ${rel.split('"')[2]}`);
  }
  // Structured data.
  const lds = [...html.matchAll(/<script type="application\/ld\+json">([^]*?)<\/script>/g)];
  if (lds.length !== 1) bad(`${lds.length} structured-data blocks, not one`);
  else {
    try {
      const graph: { '@type': string }[] = JSON.parse(lds[0][1].replaceAll('<\\/', '</'))['@graph'];
      const types = graph.map((n) => n['@type']);
      if (!types.includes('Organization')) bad('structured data has no Organization');
      if (dir === '' && !types.includes('WebSite')) bad('the home page has no WebSite structured data');
      if (dir !== '' && !types.includes('BreadcrumbList') && key !== '404.html') bad('no BreadcrumbList structured data');
      if (/^products\/[^/]+\/[^/]+\/$/.test(dir) && !types.includes('Product')) bad('a design\'s page has no Product structured data');
      if (/^blog\/[^/]+\/$/.test(dir) && !/^blog\/\d+\/$/.test(dir) && !types.includes('BlogPosting')) bad('a post has no BlogPosting structured data');
    } catch (err) {
      bad(`structured data isn't JSON: ${(err as Error).message}`);
    }
  }
  // The page itself: one h1 where the build draws the view, no id twice, every picture's alt and size.
  const main = html.match(/<main id="app">([^]*)<\/main>/)?.[1] ?? '';
  if (main.trim() && key !== '404.html') {
    const h1s = (main.match(/<h1[ >]/g) ?? []).length;
    if (h1s !== 1) bad(`${h1s} h1 elements in the view, not one`);
  }
  const ids = [...html.replace(/<script[^]*?<\/script>/g, '').matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]);
  const seen = new Set<string>();
  for (const id of ids) {
    if (seen.has(id)) bad(`id "${id}" appears twice`);
    seen.add(id);
  }
  for (const img of html.replace(/<script[^]*?<\/script>/g, '').matchAll(/<img\b[^>]*>/g)) {
    if (!/\salt="/.test(img[0])) bad(`a picture with no alt: ${img[0].slice(0, 90)}`);
    if (!/\swidth="\d+"/.test(img[0]) || !/\sheight="\d+"/.test(img[0])) bad(`a picture with no width and height: ${img[0].slice(0, 90)}`);
  }
}
// The sitemap lists no draft and nothing missing.
for (const m of sitemap.matchAll(/<loc>([^<]*)<\/loc>/g)) {
  const path = target(m[1]);
  if (path === null || !exists(path)) broken.push(`sitemap.xml: ${m[1]} is not a page in public/`);
}

if (broken.length) fail(`${broken.length} broken link(s):\n  ${[...new Set(broken)].join('\n  ')}`);
console.log(`check-dist: ${files.size} files, every link resolves, every page's tags are there, ${hashed.length} hashed names true, version ${version.build}`);
