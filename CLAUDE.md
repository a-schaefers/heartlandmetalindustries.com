# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.
`AGENTS.md` is a symlink to this file; edit `CLAUDE.md` only.

Edit the Org sources in `content/`. The HTML, the feed and the sitemap are build output: git ignores
them, and CI builds (and, once the Cloudflare token is set, deploys) them on every merge. `README.md`
covers repo setup only. After editing, build and look with:

    make build      # or make run: http://localhost:8000, rebuilt on save (PORT=8001 make run)

## What this repo is

The public website for Heartland Metal Industries (heartlandmetalindustries.com). It is built exactly as
`../adamschaefers.com` is (this repository began as a copy of its machinery, with its store, license
server, course, video and Terraform left out): Org sources, Emacs for the export, esbuild and Tailwind
for the script and styles, a pre-rendered page at every address, a small script that switches views
without loading a page, an Org blog with drafts and a feed. Where this file is silent, that repository's
`CLAUDE.md` is the longer account of the same machinery.

The company itself is run from a private sibling repository, `../domestic_product_manufacturing`. That
repo's existence is not a secret, and this site is where its products get shown. **Source the site's
product content from there:** product names and descriptions, specs, product images (the accurate
renders), prototype photos, flyers and the showcase `README.md` in each `company/designs/<slug>/` folder.
Read the design's `decisions.md` and spec first so what the site says matches the real product, and copy
only finished, public-ready assets (images, text) into this repository.

What stays private and must never be copied here: the CAD and DXF design files, generator scripts,
supplier quotes and costs (and supplier names or their screenshots), margins and unit economics, business
research (demand scans, pipeline, candidates, evidence), the `docs/` playbooks, owner to-dos and anything
about accounts or spending. Never commit secrets or API tokens. This repository is public.

## Source of truth (owner, 2026-12-12)

The site is a best effort that gets corrected as the business grows. **The authoritative facts about
products, prices, specs, origin wording and what exists come from `../domestic_product_manufacturing` and
change as that repo grows.** When the two disagree, the private repo wins: fix this site to match, and
drop or soften anything on the site that the private repo no longer supports. Placeholder copy (the
"On the list" ideas, the lane intros) is not a record of fact and is to be replaced as real products
arrive. Before publishing a product page, read that product's `spec.md`, `decisions.md` and `README.md`
there.

## Layout

`content/` is what the site says. `index.org` holds the views tagged `:view:` (Home, About, Contact), each a heading with `:CUSTOM_ID:` (its address), `:DESCRIPTION:` and `:IMAGE:` (a
picture id, for its link preview) properties. `products.org` is the Products index and its three lanes
(level-1 headings with `:SLUG:`, `:TAGLINE:`, `:INTRO:`, `:PIC:`, `:PIC_ALT:`, `:DESCRIPTION:`), and
`products/<lane>/<slug>.org` is one design or idea (keywords below). `blog.org` and `blog/` are the blog.
`assets/` holds the pictures and fonts, `static/` is served as it is at the site root, `src/` is the
TypeScript and `site.css`, `site.el` and `scripts/` are the build, `site-worker/` and `contact-worker/`
are the Workers. Everything generated goes to `build/` and then `public/` (exactly what is served);
neither is committed. Paths in Org files are the site's addresses (`blog/photo.jpg` is
`content/blog/photo.jpg`).

The routes: `/` (home), `/products/`, `/products/<garden|grill|garage>/`, `/products/<lane>/<slug>/` (a
design's own page; an idea has none), `/blog/`, `/blog/2/`, `/blog/<slug>/`, `/about/`, `/contact/`,
`/sitemap/` (listed by `src/app.ts`, plus
`sitemap.xml` for crawlers), and `404.html`. The menu is Products, Blog, About, Contact; the footer has
Home and those links (the Sitemap page exists but is not linked there, by the owner's call, 2026-12-13; there is no
privacy page, and `/privacy/` redirects home), the strip of dusk (`assets/img/strip-*`) across the bottom, and
"© <year>" which `src/app.ts` keeps current (the build writes 2026 as the fallback).

## How the build works

`make build` = `node scripts/build.ts` (esbuild bundles `src/app.ts` into `build/js/app.js`; Tailwind
compiles `src/site.css` into `build/site.css`; `scripts/brand.ts` draws the favicon set into
`build/brand/`), `emacs -Q --batch -l site.el -f site-build` (the Org export: pages, feed, sitemap,
hashed asset list, `cards.json`), `node scripts/cards.ts` (the link-preview cards, kept in `.cache/`),
and `sh scripts/dist.sh` (assembles `public/`). `make run` (`scripts/dev.ts`) serves `public/` the way
the site serves it (wrangler dev, so `_headers` and the 404 are real), rebuilds on save and reloads the
open page; it always has the drafts.

- The home, About and Contact views are exported from `index.org`. The Products index, the lanes
  and the designs are HTML `site.el` writes from `products.org` and `products/` (`site--product-views`),
  so they show with no script; the blog's listing, entries and the sitemap are drawn by `src/app.ts` from
  `#site-data`, as on adamschaefers.com.
- A picture in an export block is `<!--pic:ID|alt text-->` (`<!--pic:ID:eager|...-->` for the first thing
  on a page); `site.el` makes it an `<img>` with a `srcset` of every `assets/img/ID-<width>.webp`, each
  published under a hashed name, with its size read from the file. A picture needs `ID-<width>.webp` in
  two or three widths (800 and 1600 usually) and `ID-card.jpg` (about 1000 wide) for its link-preview card.
- Every page and every design gets its own 1200x630 link-preview card (`scripts/cards.ts`: satori and
  resvg, fonts from `assets/fonts/*.ttf`; named by a hash of what is on it, `site-card-version` in
  `site.el` is bumped when the card's look changes) and the full set of tags: title, description,
  canonical, Open Graph (with image size and alt), Twitter, theme colour, icons and structured data
  (Organization everywhere, WebSite on the home page, Product on a design, BlogPosting on a post, a
  breadcrumb trail). `scripts/check-dist.ts` fails the build when any is missing, when an `og:image` is
  not a 1200x630 JPEG in `public/`, when a link is broken, an id repeats or a picture lacks alt or size.
  Set a page's words and picture in the Org source: `:DESCRIPTION:`, `:IMAGE:`, `:IMAGE_ALT:` on a view's
  heading; `#+DESCRIPTION`, `#+IMAGE` in `blog.org`, a post and a product.
- Each lane has an accent (garden mint-teal, grill coral, garage gold): `html[data-theme]`, set from the
  view's theme and, on the Products page, by whichever lane crosses the middle of the window
  (`src/app.ts` `bindTheme`); the colours are registered `@property` values that fade (`src/site.css`).

## Adding things

- **A design or idea:** one file in `content/products/<lane>/`. Keywords: `#+TITLE`, `#+STAGE` (In design,
  Paused or Idea), `#+ORDER`, `#+SUMMARY` (the card), `#+DESCRIPTION` (the meta description), `#+PIC` and
  `#+PIC_ALT` (the concept picture), optionally `#+RENDER`, `#+RENDER_ALT`, `#+RENDER_NOTE` (an accurate
  render of the real geometry, with its note), any number of `#+MORE: id|alt text` lines (more renders
  and scenes, shown as a "More pictures" grid under the render), `#+STATUS`, `#+STORY` (a blog post's slug, linked as "Read
  the story"), `#+PAGE: no` (an idea has no page of its own). The body is the about text; a `* Facts`
  section of `- Label :: value` lines becomes the facts list. Put the pictures in `assets/img/`.
- **A post:** `content/blog/YYYY-MM-DD-slug.org` with `#+TITLE`, `#+DESCRIPTION` (also its excerpt and the
  caption under its featured picture), `#+FEATURED: blog/<picture>.jpg` and `#+IMAGE:` (its card; a JPEG or
  PNG). Pictures sit beside the post (`content/blog/photo.jpg`, linked `[[file:blog/photo.jpg]]` with
  `#+CAPTION:` and `#+ATTR_HTML: :alt ... :class wide` above it). A draft goes in `content/blog/drafts/`
  (shown by `make run` and a local build, never by CI or `DRAFTS=0`); publishing is moving it up a folder.
  `DRAFTS=0 make build` builds exactly what is served, and `make check` builds that way.
- **Featured designs on the home page:** `<!--featured:LANE/SLUG ...-->` in `content/index.org`
  (between the hero and `#categories`). `site.el` draws each design from its product file (with an
  optional 48px-wide `assets/img/<pic>-wash.webp` for its blurred backdrop; falls back to the smallest
  width) and `src/carousel.ts` drives the ring carousel (arrows, dots, keyboard, drag and 7 s turn,
  matching `../merecatholicity.com/press/`).
- **A page of words:** a `:view:` heading in `index.org`, then a tab or link to it in `site-tabs` in
  `site.el` and `SHOWS` or `PAGES` in `src/app.ts`.
- Build files are tracked by git for `dist.sh` (`git ls-files`): `git add` a new picture before `make build`
  or `make run` will serve it.

## Look and voice (owner, 2026-12-12)

The site is Americana, imagined from the Deep South (Florida, Georgia): the women want things for their
gardens, the men want things for their BBQ and their garage. The owner is serious about America, so the
look is warm, proud and plain-spoken. One dark "evening on the porch" theme: night teal (`#0d1f21`) and
cream (`#f1e3cf`), gold (`#e9b65a`) as the one accent (the lanes' own accents are their pages'), Bevan (a heavy sign-painter slab) for headlines and Libre
Franklin for text (both OFL, self-hosted), and full-bleed photographs doing the work. The palette comes
from Lérins America, the American shelf of `../merecatholicity.com` (`press/src/press.css`, the
`data-theme="america"` block: Church's *Our Banner in the Sky*). The voice comes from the Pineroot
Network's rules (`../a-new-organization/CLAUDE.md`, "Brand, tone"): serious, adult, understated, plain
active sentences, no hype or slogans, no filler, and the writing rules below. Say what a thing is made of, how, and where.

- **One person, first person (owner, 2026-12-12):** the site is one person's. Write "I", "me" and "my"
  everywhere ("I'm working on it", "Write to me", "I have my parts made in the United States wherever I
  can"). Never "we", "us" or "our": it would be a lie. Blog posts are already first person. Buttons and
  headings follow the same rule.
- **Do not keep saying nothing is for sale (owner, 2026-12-12):** the work moves fast and the site talks about
  designs and products in progress. No "nothing is for sale", "not built yet" or "coming soon" in About,
  the home page, lane intros, descriptions, kickers or cards (it also costs search
  ranking). The honest status belongs only on a specific product's page (its `#+STATUS:` line and its
  stage chip), where it stays. Never claim a product is available, though.
- **No blog posts unless asked (owner, 2026-12-12):** never write or seed a blog post, draft or otherwise, that
  the owner did not ask for. The blog has the owner's own posts only (the site watch may suggest a milestone
  post in its summary, never create one).
- **Link previews and the video (owner, 2026-12-12):** the home page's tags also carry `og:video` (a small MP4 of
  the hero loop, `static/video/hero-social-v3.mp4`, 1280x720, `site-social-video` in `site.el`) with the card
  image still in `og:image`, so Discord, Telegram and the like play it and every other platform shows the image;
  its `og:type` is `video.other`. `check-dist` requires the file, https, the type and sizes. X/Twitter and
  iMessage show the image (`summary_large_image`). A new loop gets a new social file name (`-v4`), since
  `/video/*` is cached for good.
- **The one flag (owner, 2026-12-12):** a United States flag (inline SVG, accurate stripes and fifty stars)
  sits beside the promise line on the home page and nowhere else. It goes with that exact statement. Keep
  every other origin claim process-only as above, and do not put the flag on product pages, cards or pictures.
- **No "Coming soon" labels** (owner, 2026-12-12): not on the hero, not in a card's kicker. Say what is true.
- **Buttons:** one style, the 4px gold `.button` (the contact form's Send included). No pills.
- **Made in America, said exactly:** the company makes as much as it can in the USA, and the site may say
  so, but only in process-only wording that is true of that product ("Laser cut and bent in the USA", or
  "Laser cut, bent and powder coated in the USA"), and for a product that is not built yet only as
  "Planned origin". Never "Made in USA" or "American-made" unless the private repo's origin rules say it
  qualifies. A flag or patriotic slogan counts toward the net impression of origin, so keep stars and
  stripes as decoration, not as an origin claim, and re-check the wording whenever a part's source
  changes. See "Origin impression" in the private repo's `company/brand.md`.
- **No prices, costs, margins, demand numbers, supplier names or lane-positioning talk** (the private
  repo's "men's premium, women's value" is a hypothesis it is still testing). No durability, lifetime,
  load or strength claims until the private repo's records support them.
- Products that are not built say "Pre-production concept. Not yet built, tested or available."
- House rules (from the unslop pass): spacing in multiples of 4px; one accent used sparingly; short strings
  and single-sentence taglines end without a period; sentence case; no emoji; no exclamation marks.
- Make pages responsive down to phone width, keep text readable and focus visible, respect
  `prefers-reduced-motion`, and use no external scripts, trackers or hosted fonts (fonts are self-hosted in
  `assets/fonts/`). The one outside request is Cloudflare's Turnstile, loaded on the first click or key in
  the contact form (the CSP in `site-worker/_headers` allows exactly that and nothing else).

## Writing rules against slop and AI-isms

These rules bind every sentence written for this project: its docs and READMEs, site and UI copy, this file, commit messages and pull request bodies. The owner adopted them on 2026-12-16 from the house style of the owner's publishing work, where readers who spot one AI-ism stop trusting the rest. They apply to our own sentences only, never to what we quote, to code or to program output.

"Look and voice" above wins where it differs: the site speaks as one person ("I", "me" and "my", never "we"), short strings and single-sentence taglines end without a period, and origin wording follows "Made in America, said exactly".

### The four tests

- **The deletion test:** Delete the sentence in your head. If every fact, step, command and needed transition survives, the sentence was ceremony. Cut it.
- **The room test:** Read it aloud to the people who use this project. Rewrite any sentence nobody would say to that room.
- **The deep tell:** The writing is smooth and empty. Every sentence is the safest one available, and the reader could have guessed it from the heading. The cure is the particular fact: the file, the flag, the command, the version, the date, the number that does not round off.
- **The absurdity test:** Ask what the opposite claim would be. If no serious project would claim the opposite ("untested", "badly designed", "insecure by design"), the claim is table stakes. Delete it.

### Cut first, never synonym-swap

When a phrase fails these rules, delete the whole sentence or lop off the clause. Nearly every time, that is the fix. Never trade the bad phrase for a thesaurus neighbour ("live and verified" for "fully operational", "seamless" for "frictionless"). That puts a new coat on the same disease. A sentence that adds no concrete fact about the project, its code or its users goes. Shorter beats padded. A reader can scroll to what they want, so do not summarize what sits a screen away. The owner's verdict on padded copy was "too much words", and "be more interesting, shorter and concise".

### Ceremonial AI-speak (twelve kinds)

Ceremonial language performs a virtue of good writing (fairness, rigor, depth, punch) instead of doing the work.
1. **Rating:** grading the thing before stating it ("a powerful feature", "an important note", "famous", "notable", "interesting", "significant").
2. **Performed credit:** "to its credit", "in fairness to the old design".
3. **Performed honesty:** "to be clear", "honestly", "to be candid", "we must admit".
4. **Reflex contrast:** "not X, but Y" where nobody claimed X, "Rather than X, we Y", "It is not merely X. It is Y.", or the same shape repeated nearby. State what the thing does first.
5. **Pointing:** "Note that", "Notice", "It is worth noting", "Keep in mind", "Importantly".
6. **Stingers:** a closing line that restates the paragraph or adds only cadence ("That is the whole point.", "No setup required."). A page's one closing tagline, where the project has one, is the only exception.
7. **Ventriloquism:** what an absent party (the author, an attacker, a reviewer, "most users") would think or do, with nothing behind it.
8. **Fake dialogue:** a question no real reader would ask, answered at once ("Why does this matter?", "What does this mean for you?").
9. **Stage directions:** "Let's look at", "Below we cover", "As we will see", "Next, we turn to".
10. **Metaphor on autopilot:** a figure extended after it stops adding meaning. Prose about the system uses the technical word.
11. **Authority garnish:** a quotation, standard or well-known name decorating a point already made.
12. **Doc-talk:** a sentence whose subject is the page, the section, the document or its plan ("This page explains", "The next section covers", "As described below"). Open a section with the fact, the case or the command. End it on the last fact, not a pointer. A cross-reference is a plain link on the words it is about.

### Machine fingerprints

1. **Signature words:** seamless, seamlessly, robust, comprehensive, meticulous, rigorous, pivotal, crucial, vital, indispensable, delve, tapestry, landscape, testament, underscore, showcase, leverage, utilize, facilitate, foster, bolster, paradigm, synergy, holistic, streamline, empower, supercharge, unlock, magic, revolutionize, game-changing, cutting-edge, battle-tested, production-grade, rock-solid, first-class, high-signal, out of the box, clean, modern, sleek, minimal (state the exact line or dependency count instead), premium, intricate, vibrant, multifaceted, nuanced, embark, garner, boasts, interplay, indelible, quietly, load-bearing, deeply rooted, realm of, resonate with, navigate the, valuable insights. One may be the exact word. A cluster is a fingerprint. Use the plain word.
2. **Empty intensifiers:** truly, genuinely, profoundly, remarkably, incredibly, notably, importantly, furthermore, moreover, additionally.
3. **"Serves as" for "is":** "serves as", "stands as", "acts as", "functions as", "marks a shift", "represents a turning point". Write "is", "was", "has" or "uses".
4. **Significance asserted, not shown:** "a key role", "a lasting impact", "sets the stage", "a broader movement", and the trailing clause that adds it (", ensuring...", ", enabling...", ", highlighting...", ", underscoring...", ", reflecting...", ", culminating in...", ", paving the way..."). Give the fact that shows it, or cut.
5. **Vague attribution:** "experts agree", "researchers note", "many users want". Name who, and where, or state the fact.
6. **Hedging disclaimers:** "should be read as ... rather than ...", "does not by itself", "details are limited". Say what is known, or leave it out. A qualification stays if it adds a distinction and goes if it only lowers the claim.
7. **Vague connection:** "associated with", "connected with", "integrates with", "works with", where the plain relation belongs (calls, reads, writes, stores, sends, runs).
8. **Elegant variation:** cycling names for one thing. Name the project the same way every time, never also "the tool", "the platform" and "our solution" in one page. A file, a command or a function is named by its exact name every time.
9. **The reflexive three:** three adjectives or three clauses as a habit of rhythm. Give two when there are two.
10. **"From X to Y" and "whether ... or":** breadth gestured at with nothing named between. Name the things.
11. **Formula openers and closers:** "In today's world", "At its core", "In summary", "In conclusion", "remains relevant", and the closing paragraph that restates and ends on uplift ("Together, these pieces form...").
12. **Stiff synonyms:** utilize, facilitate, commence, prior to, in order to, authored. Write use, help or let, begin, before, to, wrote.
13. **Uniform rhythm and symmetry:** every bullet the same length, every section the same size, every table cell a full sentence. Give the weight where the matter is. Use short lines for verdicts and turns, and longer sentences joined by commas or "and" for walking through an example. A run of short sentences all the way through reads as a drum.
14. **Project slop:**
    - **Feature stacking:** four or more products, flags, versions or figures crammed into one sentence with parenthetical asides. One claim per sentence. Version pins live in the lockfile, not in prose.
    - **Code font as decoration:** backticks mark only what a reader types or finds in code (commands, flags, paths, package names, identifiers, config keys). Never put numbers, ratios, percentages, years, slogans or plain product names in code font.
    - **Link and path stuffing:** a link sits on the words it is about, once per section. Never trail a claim with a parenthesis of links and paths.
    - **Defining the project by absence:** "zero dependencies, zero servers, zero config". Say what it runs on. "Zero" stays only for a measured fact a reader relies on, said once.
    - **Brand words as filler:** the project's slogan words repeated for cadence. A slogan appears once, where it belongs.
    - **Ceremonial headings:** "Founding doctrine", "Abstract (TL;DR)", "Manifesto", "Philosophy". A heading names what its section holds ("How installs work").
    - **Status narration:** "settled and implemented", "live and verified". A status appears once, where status is tracked, with the test or date that shows it.
15. **Boasting of table stakes:** never advertise competence every serious project already has ("fully tested", "carefully designed", "secure by design", "privacy-first", "production-ready", "well-documented", "blazing fast"). Announcing basic competence sounds like an amateur trying to prove legitimacy. Name what only this project has, or say nothing.
16. **Universal claims:** "every", "all", "always", "never" and "any" appear only with a count, a test or the code behind them.
17. **Say it once and stop:** no tail that restates what the sentence said (", so you stay in control", "in a fully automated way"). End the sentence on its fact.
18. **Name the actor:** write the program, the command, the user or the maintainer as the subject. Use "we" only for a decision the maintainers made, and never to praise the project.

**Never flagged:** a contrast that corrects something a real person or document actually claimed, a quotation that supplies the evidence, a short line that delivers a new claim, concrete plain writing with real objects in it, and a word used in its literal technical sense. Never flag anything only because it sounds like AI. Judge what the sentence does.

### Punctuation and sentence shape

- **No semicolon** in our sentences. Split the sentence or join it with a comma and "and".
- **No long dash,** em or en. Write ranges as "60 to 130".
- **Colons** only after a bold lead-in label, before a list, table or code block, and inside code, quotations, titles, times and references. Never mid-sentence to stage a punchline.
- **Straight quotes only,** never curly quotes.
- **Sentence case** in headings, "and" never "&", no trailing period on headings, labels, buttons or table headers.
- **No exclamation marks and no emoji** in prose, headings, badges, tables or UI labels. Use plain words (Yes, Caveat, No).
- **Plain, active sentences:** name the concrete actor and use a direct finite verb. Average 12 to 25 words. Split any sentence past 35 words. Keep paragraphs to 2 to 4 sentences.
- **No double negatives or murky abstractions:** write the plain positive ("runs on one machine"), never "no X is ever indispensable".
- **No ambiguous "it", "this" or "that".** Name the thing.
- **One sense per key term.** Introduce a technical term once, say it plainly, then use it without apology.
- **Quotations** keep their source's words and punctuation exactly, semicolons and dashes included.
- **The template check:** if a heading, summary or claim would still fit after swapping in another project's name, rewrite it with this project's own nouns and measured figures. Never invent a claim or a placeholder number.

### How writing is checked

For a new page or a rewrite, a fresh agent that did not draft the text audits it read-only and fixes nothing. Each finding gives its place, the exact quote, its kind, why it does no work (one line), the fix (cut it, or a rewrite using only facts already there) and a confidence (high, medium or low). The audit reads the first and last sentence of every section for doc-talk and stingers, and ends with the five most overused patterns. A separate pass applies the findings. The writer never grades its own work. When the owner bans a new phrase, add it to this section in the same change.

## Images and VidLab (owner, 2026-12-12, standing authorization)

Claude may use the VidLab API (skill `vidlab`) for this site's images, video and voice whenever useful,
without asking first. The owner put it plainly: the Nano Banana Pro image model ("banana pro") is Claude's
to use, and money is not the worry. This covers generating, iterating on and discarding images for this
site; it does not cover spending money elsewhere. The VidLab key lives in the owner's environment or
VidLab setup; never write it into this repo.

- **No captions on mood art (owner, 2026-12-12):** scenes, backgrounds and lifestyle pictures carry no
  "imagined" or "AI" label; the owner decided the site does not owe visitors one. The one line that stays:
  a picture standing in for a specific product (a product page, a "this is what you get" picture) must be
  the real product or an accurate render of the real geometry, checked against the product's `spec.md` in
  the private repo (shapes, counts, materials, finish). A concept picture made from a design's own render
  (the product pages' scenes) is fine as the page's picture while the page says the product is a concept;
  the real renders are labelled "Design render" and nothing more.
- **No disclaimers, no AI people, photoreal (owner, 2026-12-13):** pictures carry no disclaimers or
  caveats (no "illustrative", "stand-ins", "colours not final", "AI sketch"); a Blender render is plainly a
  render and is called one. Never ship an AI picture with people, faces, hands or body parts in it: products,
  tools and places only. Keep generated pictures highly photorealistic, and drop any that show a readable
  brand or logo.
- **Prefer the real thing for products:** use the private repo's accurate renders and prototype photos
  first; use VidLab for atmosphere (Southern gardens, the BBQ, the garage) and for hero and background art.
- **Show the work, freely (owner, 2026-12-13):** 3D renders and Banana Pro pictures are welcome all over the
  site, not only one per product: they give it flair and a human touch, someone in a shop making things. Use
  more of the private repo's renders (several angles, empty and in use) and Banana Pro scenes built from them
  (on the bench, in the garage, at the cookout, in the garden). The accuracy rule above still holds for any
  picture of a specific product, and the voice stays first person ("I'm making").
- **No fake origin cues:** generated images must not carry flags, "Made in USA" text or other origin
  claims the facts do not support.
- Record the model and prompt of each generated picture that ships in `assets/img/CREDITS.md`.

## Site watch (owner, 2026-12-12, standing authorization)

Agents keep developing products in `../domestic_product_manufacturing`. Every 30 minutes (a Claude Code
cron job, `11,41 * * * *`, which lives only while a session is open and must be re-created in a new session,
and which expires after 30 days) a pass checks that repo for work that is **website-worthy and complete**
(a settled spec, accurate renders or prototype photos, honest origin wording, nothing failing an audit gate
in a way that would make a public fact wrong) and puts it in the right lane (garage, grill or garden): a
product page with its design render, Banana Pro concept pictures checked against the spec, the facts, and a
blog post only for a milestone. It also corrects existing pages when the private repo changes. The owner has
pre-approved these additions: no asking, but every change goes through a branch, a pull request and the
`check`, and the merge deploys. Half-done work waits for a later pass; with nothing to add, nothing is
committed. The never-publish list above still binds (prices, costs, suppliers, demand, CAD, placeholders,
unsupported claims). State between passes: `~/.cache/heartland-site-watch/last-sha`.

**The sync marker (owner, 2026-12-13):** `.claude/product-sync` holds the private repo's commit the site was
last brought into line with (8fcb347, 2026-12-13, when the owner called the website done). To see what
might need to reach the site, diff `../domestic_product_manufacturing` from that commit to its HEAD. The
skill `update-heartland-products` (`.claude/skills/`) is the whole procedure, for the watch and for the
owner asking "update heartland metal products"; it moves the marker forward in the same pull request as
the site change.

## The logo (owner chose Porch-light Oak, 2026-12-12)

- Header: `static/logo/lockup-horizontal.svg` (mark and name, outlined type, for the dark background); footer and
  link-preview cards: `static/logo/mark.svg`. Icons (favicon.svg/.ico, apple-touch-icon, 192/512, manifest) are
  rendered by `scripts/brand.ts` from `assets/brand/icon.svg` (the small mark on its rounded night square) and
  `assets/brand/icon-square.svg` (full bleed, for iOS). To change the logo, replace those files (keep the file
  names); the build, the header's width and the card hashes follow. Not trademark-cleared.
- The kit (concepts, board, logs) is outside the repo; the first-round oak is a stand-in until the hand-redrawn
  final kit replaces it.

## The hero loop and the way back (owner, 2026-12-12)

- The home hero carries a seamless 8 second video loop over the still photograph, **streamed as HLS**
  (`static/video/hero-v4/`: `master.m3u8` and five sizes, 240p to 1080p, each in four 2 second CMAF segments that
  start on a key frame; made by `scripts/loop-hls.ts`, how in `assets/img/CREDITS.md`). `src/herovideo.ts` plays
  it: Apple's browsers natively (given the one size's own playlist), everywhere else hls.js's light build, its
  own file (`js/hls.<hash>.js`, named in a `<meta name="hls-script">`, imported only when the loop is going to
  play). **The size is chosen once** from the screen (never taller than the picture needs, 540p at most on a
  phone unless the link is quick) and the link (half of the browser's downlink estimate against what each
  size really averages); hls.js may then step **down** if the link fails it, never up (a loop that changed size
  midway would show it on every pass). **The first frame needs only the first segment** (25 to 440 KiB), which
  is fetched in parallel with the hls.js file (`warm()`, by the ladder's file names). The still always paints
  first (it is the LCP element) and stays, with no video fetched, for reduced motion, Save-Data, a 2G or
  under-half-a-megabit link or more than 1.5 s of latency; a loop that proves too slow (no frame in 10 s, or
  lasting stalls) is dropped for the rest of the visit and the video fades out. **It starts when the hero photo
  has painted and the page has loaded, on the visitor's first move/scroll/touch/key or 2.5 s later**, and pauses
  when off screen: starting earlier put its downloads inside Lighthouse's window (the score swung from 99 to
  90); `make hero-ttff` measures the time to the first frame on throttled phone profiles. `/?hero=debug` starts
  it at once and prints what it decides. A new loop gets a new directory (`hero-v5`): `/video/*` is cached for
  good. **No `Link` preload header for the hero picture** (Early Hints for the fonts are fine): it made Chrome
  fetch a different srcset candidate than the `<img>` and slowed the LCP.
- **The loop is parked, not restarted, on navigation (a single page app).** Leaving the home page moves the
  playing `<video>` (with its hls.js and buffer) paused into a hidden `#hero-park` outside the drawn page
  (`parkHero`, called by `show()` in `src/app.ts` before each view change); the home view drawn again takes it
  back in place of its fresh placeholder (`unpark`) and it goes on from the same frame: no new request, no
  re-fade, no new listeners. It is let go after ten minutes, with reduced motion, or on a fatal error; a loop
  that proved too slow stays the still for the rest of the visit. The header, footer and photo strip are
  outside the drawn region and never re-render. `make hero-check` (`scripts/hero-continuity.ts`, real Chromium
  over CDP, a running site: `BASE=...`) walks home, Products, About, Blog, Contact and the Back button, asserts
  the same element, playing within 250 ms, continuing, no new requests, then soaks 40 s. A stall counts only if
  it lasts (`src/stall.ts`, tested in `scripts/stall.test.ts`): the loop seam fires `waiting` every pass.
- Every lane and product page has "Back to categories" at the top only (never at the bottom), as a standard
  `.button` that goes to the front page's categories (`/#categories`, the lane cards). A product page also has
  "Back to the garage" (or grill, garden) beside it, to its lane's page, as the press site does for its
  collection. Keep both when adding page types.

## Performance (owner, 2026-12-12: Lighthouse 99 or more everywhere)

`make lighthouse` (see the Makefile; serve the production build with wrangler dev first) runs headless Chrome over
CDP on every page type, mobile and desktop, the median of three, and fails under 99. What keeps it there: the
blog list and entries, the sitemap and the 404 are pre-rendered by site.el (the script adopts the page's own
copy, never redrawing it on a first load); every picture is sized, below-the-fold ones lazy, the first one eager;
post pictures are hashed WebP sets (`assets/img/post-*`); the contact form is in the page (`src/contact-form.html`);
both fonts are preloaded and have metric-matched fallbacks (`src/site.css`); the zoom wrapper is full width so a
lazy picture never shifts the page. A change that adds a late-arriving element needs a reserved size.


## Hosting (read before merging or deploying)

- GitHub repo: `a-schaefers/heartlandmetalindustries.com` (public). Cloudflare holds the zone.
- **Today the live site is still GitHub Pages**, serving `main`'s root, behind Cloudflare's proxy (the
  apex A and AAAA records and `www` are proxied; the zone's SSL mode is Full (strict), Always Use HTTPS on,
  minimum TLS 1.2). This branch replaces the repository's root with an Org build, so **merging it into
  `main` before the cutover below would take the live site down** (Pages would find no `index.html`).
- The new host is a Cloudflare Worker with static assets (`site-worker/`, name
  `heartlandmetalindustries-site`, custom domains at the apex and `www`, no Worker script), as the press
  site and adamschaefers.com are: `public/` served with `_headers` and `_redirects`, hashed files kept for
  good, pages revalidated. **Cutover**, in this order: (1) `make build` (CI's way: `DRAFTS=0`, or with
  `CI=1`); (2) delete the apex `A`/`AAAA` records and the `www` CNAME in Cloudflare DNS (a custom domain
  refuses to replace a record it did not make); (3) `npx wrangler deploy -c site-worker/wrangler.jsonc`
  (it creates the proxied records itself), then `sh scripts/smoke.sh`; (4) turn GitHub Pages off
  (`gh api -X DELETE repos/a-schaefers/heartlandmetalindustries.com/pages`); (5) merge to `main`; (6) add a
  Cloudflare redirect rule from `www` to the apex. After that, merging deploys: set `CLOUDFLARE_API_TOKEN`
  (`.claude/rules/cicd.md`). Rollback: `npx wrangler rollback`, or put the Pages A records back.
- **Cache purge (owner, 2026-12-12):** `deploy.yml` empties the zone's Cloudflare cache after every deploy (its
  own `purge` job, `CLOUDFLARE_ZONE_ID` variable), and `purge-cache.yml` is a manual button (whole zone, or one
  host). Both use `CLOUDFLARE_API_TOKEN`, which therefore needs Zone > Cache Purge on this zone; the token goes
  to curl on stdin, never in an argument or a log, and is never in the repo. Workers Static Assets serves each
  deploy's own files, so the purge is a safety net.
- **Infrastructure is managed by hand and with the Cloudflare API for now (no Terraform here).** What is
  set, so it can be put back: DNS-only-proxied records as above; Email Routing is on for the zone
  (MX `route1-3.mx.cloudflare.net`, the DKIM key `cf2024-1._domainkey`, SPF `v=spf1
  include:_spf.mx.cloudflare.net ~all`; DMARC `p=reject` was already there); the contact Worker's custom
  domain `contact-api.heartlandmetalindustries.com` is proxied. wrangler's OAuth login can deploy Workers
  and read zones but cannot write DNS; the Cloudflare API connector in Claude Code can.
- **The contact form:** `contact-worker/` (Worker `heartlandmetalindustries-contact`) checks a Turnstile
  token (widget "heartlandmetalindustries contact form", hostname heartlandmetalindustries.com), rate
  limits (3 a minute per IP), and emails the message through Email Routing to the address in its secret
  `CONTACT_TO` (a verified Email Routing destination; the address is not in this repo), with Reply-To set
  to the sender. Its secrets are Worker secrets (`wrangler secret put TURNSTILE_SECRET`, `CONTACT_TO`), set
  once; a deploy leaves them. The public sitekey is in `src/contact.ts` (on localhost Cloudflare's test key
  is used). Deploy: `npx wrangler deploy -c contact-worker/wrangler.jsonc`.

## Keep docs in sync

When the layout, hosting or conventions change, update `README.md` and this file in the same commit.
