// The favicon and the other icons, rendered from the logo kit's small mark (assets/brand/icon.svg) so
// they never drift apart from the logo. Output goes to the site root.
import { Resvg } from '@resvg/resvg-js';

import { readFileSync, existsSync } from 'node:fs';

const ROOT = new URL('..', import.meta.url).pathname;
const brand = (f: string) => readFileSync(ROOT + 'assets/brand/' + f, 'utf8');

const png = (svg: string, size: number) => new Resvg(svg, { fitTo: { mode: 'width', value: size } }).render().asPng();

/** An .ico holding PNG images (every browser since IE9 reads them). */
function ico(sizes: number[], svg: string): Buffer {
  const images = sizes.map(s => png(svg, s));
  const head = Buffer.alloc(6 + 16 * images.length);
  head.writeUInt16LE(1, 2); head.writeUInt16LE(images.length, 4);
  let offset = head.length;
  images.forEach((img, i) => {
    const e = 6 + 16 * i;
    head[e] = sizes[i] % 256; head[e + 1] = sizes[i] % 256;
    head.writeUInt16LE(1, e + 4); head.writeUInt16LE(32, e + 6);
    head.writeUInt32LE(img.length, e + 8); head.writeUInt32LE(offset, e + 12);
    offset += img.length;
  });
  return Buffer.concat([head, ...images]);
}

export function brandFiles(name: string, themeColor: string): Record<string, Buffer | string> {
  // icon.svg: the small mark on its rounded night square (favicon.svg, the .ico, the 192 and 512
  // icons). icon-square.svg: the same, full bleed, for the apple-touch-icon.
  const rounded = brand('icon.svg');
  const square = existsSync(ROOT + 'assets/brand/icon-square.svg') ? brand('icon-square.svg') : rounded;
  return {
    'favicon.svg': existsSync(ROOT + 'assets/brand/favicon.svg') ? brand('favicon.svg') : rounded,
    'favicon.ico': ico([16, 32, 48], rounded),
    'apple-touch-icon.png': Buffer.from(png(square, 180)),
    'icon-192.png': Buffer.from(png(rounded, 192)),
    'icon-512.png': Buffer.from(png(rounded, 512)),
    'manifest.webmanifest': JSON.stringify({
      name, short_name: 'Heartland Metal', start_url: '/', display: 'browser', background_color: themeColor, theme_color: themeColor,
      icons: [{ src: '/icon-192.png', sizes: '192x192', type: 'image/png' }, { src: '/icon-512.png', sizes: '512x512', type: 'image/png' }],
    }, null, 2),
  };
}
