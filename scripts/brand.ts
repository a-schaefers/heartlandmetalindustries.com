// The favicon and the other icons, drawn from one SVG (a slab-serif H with a gold crossbar, the
// shape of the headline type) so they never drift apart. Output goes to the site root.
import { Resvg } from '@resvg/resvg-js';

const NIGHT = '#0d1f21', CREAM = '#f1e3cf', GOLD = '#e9b65a';

function mark(radius: number): string {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect width="64" height="64" rx="${radius}" fill="${NIGHT}"/>`
    + `<g fill="${CREAM}"><rect x="15" y="15" width="9" height="34"/><rect x="40" y="15" width="9" height="34"/>`
    + `<rect x="10" y="13" width="19" height="5"/><rect x="10" y="46" width="19" height="5"/>`
    + `<rect x="35" y="13" width="19" height="5"/><rect x="35" y="46" width="19" height="5"/></g>`
    + `<rect x="22" y="28" width="20" height="7" fill="${GOLD}"/></svg>`;
}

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
  const rounded = mark(12), square = mark(0);
  return {
    'favicon.svg': rounded,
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
