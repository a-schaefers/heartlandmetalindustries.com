// Link-preview cards (Open Graph and Twitter), one 1200x630 JPEG per page, drawn at build time
// from build/cards.json (site.el writes it: each card's name, which has a hash of what is on
// it, its words and its picture): satori lays the card out, resvg rasterises it, jpeg-js
// encodes it (a JPEG, because big PNGs are dropped by some chat apps). Fonts are the site's
// own (assets/fonts), never the system's. A drawn card is kept in .cache/cards/ under its
// name, so only a changed card is drawn again. Run by make build after site.el.
//
//   node scripts/cards.ts
import { copyFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import satori from 'satori';
import { Resvg } from '@resvg/resvg-js';
import jpeg from 'jpeg-js';

const ROOT = new URL('..', import.meta.url).pathname;
const font = (f: string) => readFileSync(ROOT + 'assets/fonts/' + f);
const FONTS = [
  { name: 'Bevan', data: font('Bevan-400.ttf'), weight: 400 as const, style: 'normal' as const },
  { name: 'Libre Franklin', data: font('LibreFranklin-400.ttf'), weight: 400 as const, style: 'normal' as const },
  { name: 'Libre Franklin', data: font('LibreFranklin-600.ttf'), weight: 600 as const, style: 'normal' as const },
];

// The logo's mark, top left of every card (static/logo/mark.svg).
const MARK = 'data:image/svg+xml;base64,' + readFileSync(ROOT + 'static/logo/mark.svg').toString('base64');

export interface CardSpec { name: string; kicker: string; title: string; line: string; image: string; accent: string }

const NIGHT = '#0d1f21', CREAM = '#f1e3cf', MUTED = '#b3beb6', TEAL = '#3f8f93', CORAL = '#de7856';

type Node = { type: string; props: Record<string, unknown> };
const h = (type: string, style: Record<string, unknown>, children?: unknown, extra: Record<string, unknown> = {}): Node =>
  ({ type, props: { style, children, ...extra } });

export async function renderCard(spec: CardSpec): Promise<Buffer> {
  const img = 'data:image/jpeg;base64,' + readFileSync(spec.image).toString('base64');
  const titleSize = spec.title.length > 34 ? 56 : spec.title.length > 22 ? 64 : 76;
  const tree = h('div', { display: 'flex', width: 1200, height: 630, background: NIGHT, color: CREAM, fontFamily: 'Libre Franklin' }, [
    h('div', { display: 'flex', flexDirection: 'column', justifyContent: 'space-between', width: 700, height: 630, padding: '52px 56px 48px 64px' }, [
      h('div', { display: 'flex', flexDirection: 'column' }, [
        h('img', { width: 104, height: 104, marginBottom: 36 }, undefined, { src: MARK, width: 104, height: 104 }),
        h('div', { display: 'flex', fontSize: 28, fontWeight: 600, color: spec.accent }, spec.kicker),
        h('div', { display: 'flex', fontFamily: 'Bevan', fontSize: titleSize, lineHeight: 1.08, marginTop: 20 }, spec.title),
        h('div', { display: 'flex', fontSize: 30, lineHeight: 1.35, color: MUTED, marginTop: 28, maxWidth: 560 }, spec.line),
      ]),
      h('div', { display: 'flex', fontSize: 26, color: MUTED }, 'heartlandmetalindustries.com'),
    ]),
    h('div', { display: 'flex', position: 'relative', width: 500, height: 630 }, [
      h('img', { width: 500, height: 630, objectFit: 'cover' }, undefined, { src: img, width: 500, height: 630 }),
      h('div', { position: 'absolute', top: 0, left: 0, width: 220, height: 630, backgroundImage: `linear-gradient(to right, ${NIGHT}, rgba(13,31,33,0))` }),
    ]),
  ]);
  const svg = await satori(tree as never, { width: 1200, height: 630, fonts: FONTS });
  const png = new Resvg(svg, { fitTo: { mode: 'width', value: 1200 } }).render();
  return jpeg.encode({ data: png.pixels, width: png.width, height: png.height }, 88).data;
}

const list: CardSpec[] = JSON.parse(readFileSync(`${ROOT}build/${'cards.json'}`, 'utf8'));
let drawn = 0;
for (const spec of list) {
  const cache = `${ROOT}.cache/${spec.name}`;
  if (!existsSync(cache)) {
    mkdirSync(dirname(cache), { recursive: true });
    writeFileSync(cache, await renderCard({ ...spec, image: `${ROOT}${spec.image}` }));
    drawn++;
  }
  mkdirSync(dirname(`${ROOT}build/${spec.name}`), { recursive: true });
  copyFileSync(cache, `${ROOT}build/${spec.name}`);
}
console.log(`cards: ${list.length} cards in build/cards/ (${drawn} drawn, ${list.length - drawn} from .cache/)`);
