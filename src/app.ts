// The site is one page. The menu is static HTML (site.el); this marks the open tab and
// renders one view at a time beside it from the #site-data JSON that site.el builds, so every
// view is already loaded and switching never loads a page. Each view has its own address,
// where site.el writes the same page with that view's link preview (and the view itself
// drawn, so it shows before this script runs), so the address bar always holds a link that
// shares as the view on screen:
//   /  /products/  /products/garage/  /products/garage/power-tool-wall-station/
//   /about/  /contact/  /privacy/  /sitemap/
//   /blog/  /blog/2/  /blog/<entry slug>/
//   (and in a local build, /blog/<draft slug>/: the address it will have once it's live)
// Any other path gets 404.html, which shows Page not found.
// Links to a view switch to it here. Any other hash is a plain in-page anchor (footnotes,
// say). The products are HTML site.el wrote (products.org, products/); the blog's listing,
// entries and the sitemap are drawn here, from the collections in #site-data.

import { html, render, nothing } from 'lit-html';
import { unsafeHTML } from 'lit-html/directives/unsafe-html.js';
import { ifDefined } from 'lit-html/directives/if-defined.js';
import { mountContactForms } from './contact.ts';
import { heroVideo, parkHero } from './herovideo.ts';
import { watchVersion } from './version.ts';
import { zoomable } from './zoom.ts';
import { copyLink } from './copylink.ts';

// The #site-data JSON (site.el): the views (index.org's :view: sections, and every products
// page) and the collections.
interface Section { id: string; title: string; html: string; theme: string; heading: boolean }
interface Entry {
    slug: string; date?: string; dateLabel?: string; title: string; excerpt: string; html: string;
    featured?: string; featuredSrc?: string; featuredSrcset?: string; featuredWidth?: number; featuredHeight?: number; caption?: string; image?: string;
    draft?: boolean; // in drafts/ (only a local build has them); its date, if it has one, is the one it's meant for
}
interface Collection {
    title: string; description: string; image: string; intro: string; perPage: number; entries: Entry[];
    drafts?: Entry[]; // a local build's drafts (site.el's site--drafts-p), never the site's
}
interface SiteData { views: Section[]; collections: Record<string, Collection>; tabs: Record<string, string>; feed: string }
// A view in the menu (SHOWS) or off it (PAGES).
interface View {
    route: string; label: string;
    section?: string; collection?: string;
}
// What an address names: a view (its tab, and its section), and in a collection a page of its
// listing or an entry; a path that names nothing (path).
interface Route { tab: string; view?: string; page?: number; entry?: number; draft?: number; path?: string }

const SITE = 'Heartland Metal Industries';
const ORIGIN = 'https://heartlandmetalindustries.com';
const data: SiteData = JSON.parse(document.getElementById('site-data')!.textContent!);
const sections = Object.fromEntries(data.views.map(v => [v.id, v]));
// The blog (blog.org and blog/): dated entries, newest first, listed a page at a time. One RSS
// feed (data.feed). A local build has its drafts too (blog/drafts/), listed above the entries on
// the first page.
const collections = data.collections;

// Menu tabs, in the menu's order (site-tabs in site.el draws the menu: each tab's address and
// label; the labels come here in #site-data): the route each opens and what it shows (an
// index.org section by CUSTOM_ID, or a collection by name). The products' pages (a lane, a
// design) are views of their own under the Products tab.
const SHOWS: Omit<View, 'label'>[] = [
    { route: 'products', section: 'products' },
    { route: 'blog', collection: 'blog' },
    { route: 'about', section: 'about' },
    { route: 'contact', section: 'contact' },
];
const published = (v: Omit<View, 'label'>) => !v.section || v.section in sections;
const TABS: View[] = SHOWS.filter(published).map(t => ({ ...t, label: data.tabs[t.route] }));
// Views that aren't in the menu.
const PAGES: View[] = ([
    { route: 'privacy', label: 'Privacy and terms', section: 'privacy' },
] as View[]).filter(published);
const HOME = 'home';
const RSS_ICON = '<path d="M5 11a8 8 0 0 1 8 8M5 5a14 14 0 0 1 14 14"/><circle cx="6" cy="18" r="1.2"/>';

const findView = (route: string) => TABS.find(t => t.route === route) || PAGES.find(p => p.route === route);
const pageCount = (c: Collection) => Math.max(1, Math.ceil(c.entries.length / c.perPage));

// The view a route names ('products/garage', 'blog/2', 'blog/<entry slug>', '' for the home
// page), or null when it names none (an entry since removed among them).
function parse(route: string): Route | null {
    if (!route) return { tab: HOME, view: HOME };
    if (route === 'sitemap') return { tab: 'sitemap' };
    if (route !== HOME && route in sections) return { tab: route.split('/')[0], view: route };
    const [name, rest] = route.split(/\/(.*)/s);
    const tab = findView(name);
    if (!tab?.collection) return null;
    const c = collections[tab.collection];
    if (rest === undefined) return { tab: name, page: 1 };
    if (/^\d+$/.test(rest)) return { tab: name, page: Math.min(Math.max(Number(rest), 1), pageCount(c)) };
    const i = c.entries.findIndex(e => e.slug === rest);
    if (i >= 0) return { tab: name, entry: i };
    const d = c.drafts?.findIndex(e => e.slug === rest) ?? -1;
    return d < 0 ? null : { tab: name, draft: d };
}

function decode(s: string) {
    try {
        return decodeURIComponent(s);
    } catch {
        // A malformed % sequence (a half-copied link): take it as typed.
        return s;
    }
}

// A view's address, where site.el writes its page: /, /products/garage/, /blog/2/, /blog/<slug>/.
function address(route: string, rest?: string | number) {
    if (route === HOME) return '/';
    return rest ? `/${route}/${rest}/` : `/${route}/`;
}
const pageHref = (route: string, n: number) => address(route, n > 1 ? n : '');

function addressOf(r: Route): string {
    if (r.tab === 'not-found') return r.path!;
    if (r.view) return address(r.view);
    if (r.tab === 'sitemap') return address('sitemap');
    const c = collections[findView(r.tab)?.collection ?? ''];
    if (r.entry !== undefined) return address(r.tab, c.entries[r.entry].slug);
    if (r.draft !== undefined) return address(r.tab, c.drafts![r.draft].slug);
    return pageHref(r.tab, r.page || 1);
}

// The view a URL names. Exactly: only a view's own address, so a link to a file
// (/blog/photo.jpg) stays one.
function routeAt(url: URL | Location, exactly?: boolean): Route | null {
    const r = parse(decode(url.pathname).replace(/^\/+|\/+$/g, ''));
    return r && (!exactly || addressOf(r) === url.pathname) ? r : null;
}

const icon = (paths: string) => unsafeHTML(`<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${paths}</svg>`);

// The styles of the elements drawn here are Tailwind's utilities (site.css). Some repeat:
// an entry's title link, the cards that say there's nothing here, and the pager's and a
// post's newer/older links.
const TITLE_LINK = 'text-sand no-underline hover:text-turq';
const NOTE_CARD = 'mt-6 rounded-xl bg-mesa px-7 py-6 text-dust inset-ring inset-ring-ridge';
const PAGER_LINK = 'whitespace-nowrap rounded-full bg-mesa px-5 py-2 font-semibold text-sand no-underline inset-ring inset-ring-ridge hover:text-turq hover:inset-ring-turq';
const POST_LINK = 'block rounded-lg bg-mesa px-5 py-4 leading-[1.5] font-semibold text-sand no-underline inset-ring inset-ring-ridge hover:text-turq hover:inset-ring-turq';
const POST_LINK_LABEL = 'mb-1 block text-[.875rem] font-normal text-dust';

// An index.org section or a products page, wrapped the way site.el writes it (and Org exports a
// section), so site.css's rules apply.
const cid = (id: string) => id.replaceAll('/', '-');
const section = (s: Section) => html`
    <div id="outline-container-${cid(s.id)}" class="outline-2">
        ${s.heading ? html`<h1>${s.title}</h1>` : nothing}
        <div class="outline-text-2" id="text-${cid(s.id)}">${unsafeHTML(s.html)}</div>
    </div>`;

// A post's #+FEATURED picture, its #+DESCRIPTION under it: beside its opening text, or above
// it on a narrow screen, no taller than most of the screen. Its listing shows it small (thumb).
// A picture sits in its zoom button (zoomPictures).
const MEDIA = '[&_img]:block [&_img]:h-auto [&_img]:w-full [&_img]:bg-mesa '
    + 'narrow:[&_img]:mx-auto narrow:[&_img]:max-h-[75vh] narrow:[&_img]:w-full narrow:[&_img]:max-w-full narrow:[&_img]:object-contain';
const featured = (e: Entry) => html`
    <figure class="float-right mb-5 ml-8 w-[min(18rem,45%)] narrow:float-none narrow:mx-0 narrow:w-full ${MEDIA}">
        <img src=${e.featuredSrc ?? e.featured} srcset=${ifDefined(e.featuredSrcset)} sizes=${ifDefined(e.featuredSrcset ? '(min-width: 40rem) 18rem, 100vw' : undefined)} width=${ifDefined(e.featuredWidth)} height=${ifDefined(e.featuredHeight)} alt="" fetchpriority="high" decoding="async">
        ${e.caption ? html`<figcaption class="leading-[1.5] [&_p]:m-0">${unsafeHTML(e.caption)}</figcaption>` : nothing}
    </figure>`;
const thumb = (e: Entry) => e.featured;

// Where an entry's date goes (CLS places it): its date, or for a draft, Draft (and the date
// it's meant for).
const dated = (e: Entry, cls: string) => e.draft
    ? html`<span class="${cls} font-semibold text-chile">Draft${e.dateLabel ? html` <span class="font-normal text-dust">· ${e.dateLabel}</span>` : nothing}</span>`
    : html`<time class="${cls} text-dust" datetime=${e.date}>${e.dateLabel}</time>`;

// A picture, the products' and a post's (its featured one and those in its text, not one a
// link wraps), grows into a large view on a click (zoom.ts). Each one's dialog goes after its
// figure, out of reach of the figure's styles.
function zoomPictures(root: ParentNode) {
    for (const img of root.querySelectorAll<HTMLImageElement>('.post figure > img, .post .figure img, .banner > img, .render figure > img, .portrait > img')) {
        if (img.closest('button, a')) continue;
        img.closest('figure, .figure')!.after(zoomable(img, 'post-zoom'));
    }
}

// A post's headings each get a link that copies the post's address at that heading
// (copylink.ts). Their ids are made from their titles (site--heading-ids in site.el).
function linkHeadings(root: ParentNode) {
    for (const h of root.querySelectorAll<HTMLElement>('.post :is(h2, h3, h4, h5)[id]:not([data-linked])')) {
        h.dataset.linked = '1';
        copyLink(h, `${ORIGIN}${location.pathname}#${h.id}`);
    }
}

// A listing entry: a post's excerpt (and its featured picture, small).
const entry = (route: string, e: Entry) => html`
    <li class="entry flow-root border-t border-t-ridge py-8 [&_p]:m-0 [&_p]:mb-3 [&_p]:text-bone">
        ${thumb(e) ? html`<a class="float-right mb-2 ml-6 w-44 narrow:w-32" href=${address(route, e.slug)} tabindex="-1" aria-hidden="true"><img class="block aspect-[3/2] h-auto w-full bg-mesa object-cover" src=${e.featuredSrc ?? thumb(e)} srcset=${ifDefined(e.featuredSrcset)} sizes=${ifDefined(e.featuredSrcset ? '11rem' : undefined)} width=${ifDefined(e.featuredWidth)} height=${ifDefined(e.featuredHeight)} alt="" loading="lazy" decoding="async"></a>` : nothing}
        ${dated(e, 'text-[.875rem]')}
        <h2 class="mx-0 mt-1 mb-2 font-display text-[1.375rem] leading-[1.25] font-normal"><a class=${TITLE_LINK} href=${address(route, e.slug)}>${e.title}</a></h2>
        ${unsafeHTML(e.excerpt)}
        <a class="font-semibold" href=${address(route, e.slug)}>Read the post</a>
    </li>`;

// A page of a listing's entries (or its drafts).
const entries = (route: string, shown: Entry[]) => html`<ol class="entries m-0 mt-6 list-none p-0">${shown.map(e => entry(route, e))}</ol>`;

function listing(route: string, c: Collection, page: number) {
    const pages = pageCount(c);
    const shown = c.entries.slice((page - 1) * c.perPage, page * c.perPage);
    return html`
    <div class="outline-2 blog">
        <h1>${c.title}</h1>
        ${unsafeHTML(c.intro)}
        <p class="m-0"><a class="inline-flex items-center gap-2 text-[.875rem] font-semibold text-dust no-underline hover:text-turq [&>svg]:size-4" href="/${data.feed}">${icon(RSS_ICON)}RSS feed</a></p>
        ${page === 1 && c.drafts?.length ? html`
        <section class="drafts mt-8" aria-label="Drafts">
            <h2 class="m-0 text-base font-semibold text-chile">Drafts</h2>
            <p class="m-0 mt-1 text-[.875rem] text-dust">Only a local build shows these. The site never has them.</p>
            ${entries(route, c.drafts)}
        </section>` : nothing}
        ${shown.length
            ? entries(route, shown)
            : html`<div class=${NOTE_CARD}>
                <p class="m-0 text-base font-semibold text-sand">Nothing here yet</p>
                <p class="m-0">Watch this space. The RSS feed will tell you when the first post lands.</p>
              </div>`}
        ${pages > 1 ? html`
        <nav class="pager mt-2 grid grid-cols-[1fr_auto_1fr] items-center gap-4 border-t border-t-ridge pt-6 [&>:last-child]:justify-self-end" aria-label="Pages">
            ${page > 1 ? html`<a class=${PAGER_LINK} href=${pageHref(route, page - 1)} rel="prev">Newer</a>` : html`<span></span>`}
            <span class="text-[.875rem] text-dust tabular-nums">Page ${page} of ${pages}</span>
            ${page < pages ? html`<a class=${PAGER_LINK} href=${pageHref(route, page + 1)} rel="next">Older</a>` : html`<span></span>`}
        </nav>` : nothing}
    </div>`;
}

// An entry, or with draft, a draft (no newer or older: it's in no order yet).
function single(route: string, label: string, c: Collection, i: number, draft?: boolean) {
    const e = draft ? c.drafts![i] : c.entries[i];
    const newer = draft ? undefined : c.entries[i - 1], older = draft ? undefined : c.entries[i + 1];
    return html`
    <article class="outline-2 post flow-root">
        <header class="mb-10">
            <a class="mb-5 inline-block text-[.875rem] font-semibold text-dust no-underline hover:text-turq" href=${pageHref(route, draft ? 1 : Math.floor(i / c.perPage) + 1)}>${label}</a>
            <h1 class="post-title">${e.title}</h1>
            ${dated(e, 'block')}
        </header>
        ${e.featured ? featured(e) : nothing}
        ${unsafeHTML(e.html)}
        ${newer || older ? html`
        <nav class="clear-both mt-12 grid grid-cols-[1fr_1fr] gap-4 border-t border-t-ridge pt-6 narrow:grid-cols-[1fr]" aria-label="More">
            ${newer ? html`<a class=${POST_LINK} href=${address(route, newer.slug)} rel="prev"><span class=${POST_LINK_LABEL}>Newer</span>${newer.title}</a>` : nothing}
            ${older ? html`<a class="${POST_LINK} col-start-2 text-right narrow:col-auto" href=${address(route, older.slug)} rel="next"><span class=${POST_LINK_LABEL}>Older</span>${older.title}</a>` : nothing}
        </nav>` : nothing}
    </article>`;
}

// Every view and entry, for people; sitemap.xml is for crawlers. The products are listed from
// the views site.el wrote: a lane is products/<lane>, a design products/<lane>/<slug>.
const laneIds = data.views.filter(v => /^products\/[^/]+$/.test(v.id));
const itemsOf = (lane: Section) => data.views.filter(v => v.id.startsWith(`${lane.id}/`));
const sitemap = () => html`
    <div class="outline-2 sitemap">
        <h1>Sitemap</h1>
        <ul class="m-0 mb-6 pl-5">
            <li class="my-2"><a href="/">Home</a></li>
            ${TABS.map(t => html`<li class="my-2">
                <a href=${address(t.route)}>${t.label}</a>
                ${t.route === 'products' ? html`<ul class="mx-0 mt-2 mb-3 pl-5">
                    ${laneIds.map(lane => html`<li class="my-2"><a href=${address(lane.id)}>${lane.title}</a>
                        ${itemsOf(lane).length ? html`<ul class="mx-0 mt-2 mb-3 pl-5">${itemsOf(lane).map(i => html`<li class="my-2"><a href=${address(i.id)}>${i.title}</a></li>`)}</ul>` : nothing}
                    </li>`)}
                </ul>` : nothing}
                ${t.collection && collections[t.collection].entries.length ? html`<ul class="mx-0 mt-2 mb-3 pl-5">
                    ${collections[t.collection].entries.map(e => html`<li class="my-2"><a href=${address(t.route, e.slug)}>${e.title}</a> <time class="text-[.875rem] text-dust" datetime=${e.date}>${e.dateLabel}</time></li>`)}
                </ul>` : nothing}
            </li>`)}
            ${PAGES.map(p => html`<li class="my-2"><a href=${address(p.route)}>${p.label}</a></li>`)}
        </ul>
        <h2>Feeds</h2>
        <ul class="m-0 mb-6 pl-5">
            <li class="my-2"><a href="/${data.feed}">RSS feed</a> (the blog)</li>
            <li class="my-2"><a href="/sitemap.xml">sitemap.xml</a></li>
        </ul>
    </div>`;

// A path that names no view (404.html). Points at the view its first part names, if any:
// /products/<a removed page>/ offers Products.
function notFound(path: string) {
    const near = findView(decode(path).split('/')[1]);
    return html`
    <div class="outline-2 not-found">
        <h1>Page not found</h1>
        <div class=${NOTE_CARD}>
            <p class="m-0 mb-2 text-base font-semibold text-sand">Nothing lives at <code>${decode(path)}</code></p>
            <p class="m-0">The link may be mistyped, or the page may have moved. Try ${near
                ? html`<a href=${address(near.route)}>${near.label}</a>, `
                : nothing}the <a href="/">home page</a> or the <a href="/sitemap/">sitemap</a>.</p>
        </div>
    </div>`;
}

function view(r: Route) {
    if (r.view) return section(sections[r.view]);
    if (r.tab === 'sitemap') return sitemap();
    if (r.tab === 'not-found') return notFound(r.path!);
    const t = findView(r.tab)!;
    const c = collections[t.collection!];
    if (r.draft !== undefined) return single(t.route, t.label, c, r.draft, true);
    return r.entry === undefined ? listing(t.route, c, r.page!) : single(t.route, t.label, c, r.entry);
}

function title(r: Route) {
    if (r.view === HOME) return SITE;
    if (r.view) return `${sections[r.view].title} · ${SITE}`;
    if (r.tab === 'sitemap') return `Sitemap · ${SITE}`;
    if (r.tab === 'not-found') return `Page not found · ${SITE}`;
    const t = findView(r.tab)!;
    if (r.entry !== undefined) return `${collections[t.collection!].entries[r.entry].title} · ${SITE}`;
    if (r.draft !== undefined) return `${collections[t.collection!].drafts![r.draft].title} · ${SITE}`;
    if (r.page! > 1) return `${t.label}, page ${r.page} · ${SITE}`;
    return `${t.label} · ${SITE}`;
}

const nav = document.getElementById('site-nav')!;
const app = document.getElementById('app')!;
const root = document.documentElement;
let shown: string | null = null; // the address of the view on screen
let drawn = false; // whether lit has drawn into #app (else it holds the page's own copy)

// The menu is site.el's static HTML (each tab's link carries its route); the open tab is
// marked here.
function menu(active: string) {
    for (const a of nav.querySelectorAll<HTMLAnchorElement>('a[data-route]')) {
        if (a.dataset.route === active) a.setAttribute('aria-current', 'page');
        else a.removeAttribute('aria-current');
    }
}

// The page's accent follows the lane it is in (its view's theme, site.el); the colours fade
// (site.css registers them). On the Products page each lane's section sets it as it crosses the
// middle of the window, and the page's own while none does.
let band: IntersectionObserver | null = null;
function setTheme(theme: string | undefined) {
    if (theme) root.dataset.theme = theme;
    else delete root.dataset.theme;
}
function bindTheme(r: Route) {
    band?.disconnect();
    band = null;
    const base = r.view ? sections[r.view].theme : '';
    setTheme(base);
    const lanes = app.querySelectorAll<HTMLElement>('section.lane[data-theme]');
    if (!lanes.length) return;
    const seen = new Map<Element, string>();
    band = new IntersectionObserver(entries => {
        for (const e of entries) {
            const name = (e.target as HTMLElement).dataset.theme;
            if (e.isIntersecting && name) seen.set(e.target, name);
            else seen.delete(e.target);
        }
        setTheme([...seen.values()].pop() || base);
    }, { rootMargin: '-45% 0px -45% 0px' });
    lanes.forEach(l => band!.observe(l));
}

// A new view starts at the top of the page, or at the anchor its address names
// (/blog/<slug>/#heading).
function toStart(first?: boolean) {
    const anchor = location.hash.length > 1 && document.getElementById(decode(location.hash.slice(1)));
    if (anchor && !first) anchor.scrollIntoView({ behavior: 'instant', block: 'start' });
    else if (!first) scrollTo({ top: 0, behavior: 'instant' });
}

// Show the view the address bar names. An in-page anchor and a query (?fbclid=...) stay, and so
// does a path that names no view: Page not found shows what was asked for.
function show() {
    const r: Route = routeAt(location) || { tab: 'not-found', path: location.pathname };
    const at = addressOf(r);
    if (at === shown) return;
    menu(r.tab);
    // The home hero's loop leaves with the visitor, paused, and comes back where it was (herovideo.ts).
    if (shown !== null) parkHero(app);
    // The page came with its view drawn (site.el: every view but the 404's address, which only the
    // script knows). The first time that copy is kept as it is (redrawing it would only move
    // things); lit draws beside what is there, so the first draw of its own clears it.
    if (shown === null && r.tab !== 'not-found' && app.childElementCount) drawn = false;
    else {
        if (!drawn) app.replaceChildren();
        render(view(r), app);
        drawn = true;
    }
    mountContactForms(app);
    heroVideo(app);
    zoomPictures(app);
    linkHeadings(app);
    anchorLinks(app, at);
    bindTheme(r);
    document.title = title(r);
    // The heading takes focus, so a keyboard or screen reader user lands on the new view.
    if (shown !== null) app.querySelector<HTMLElement>('h1')?.setAttribute('tabindex', '-1');
    if (shown !== null) app.querySelector<HTMLElement>('h1')?.focus({ preventScroll: true });
    toStart(!shown);
    shown = at;
}

// The page has <base href="/"> (site.el), so a bare #anchor (a footnote's, say) would name
// the home page wherever it's copied from: point each at the view it's on.
function anchorLinks(root: ParentNode, at: string) {
    for (const a of root.querySelectorAll<HTMLAnchorElement>('a[href^="#"]')) {
        const href = a.getAttribute('href')!;
        if (href.length > 1) a.setAttribute('href', at + href);
    }
}

// Where a link goes, if to a view: its route, else null (a file, another site, an anchor).
function linkRoute(a: HTMLAnchorElement) {
    const href = a.getAttribute('href')!;
    if (href.startsWith('#')) return null;
    const url = new URL(href, document.baseURI);
    return url.origin === location.origin ? routeAt(url, true) : null;
}

// A link to a view switches to it here, without loading a page, at its anchor if it names
// one; one to the view on screen goes back to its start, or to its anchor. A bare #anchor (one
// outside the view, which anchorLinks doesn't reach) is followed here on the page it's on.
document.addEventListener('click', e => {
    const a = (e.target as Element).closest<HTMLAnchorElement>('a[href]');
    if (!a || e.defaultPrevented || e.button || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey
        || a.target || a.hasAttribute('download')) return;
    const r = linkRoute(a);
    if (r) {
        e.preventDefault();
        const at = addressOf(r);
        const to = a.hash.length > 1 ? at + a.hash : at;
        if (at === shown && to !== at) {
            location.hash = a.hash;
            return;
        }
        if (location.pathname + location.hash !== to) history.pushState(null, '', to);
        if (at === shown) toStart();
        else show();
    } else if (a.getAttribute('href')!.startsWith('#')) {
        e.preventDefault();
        location.hash = a.getAttribute('href')!;
    }
});

// The year in the footer stays current (site.el writes the year it was built in).
document.getElementById('year')!.textContent = String(new Date().getFullYear());
addEventListener('popstate', show);
show();
watchVersion();
