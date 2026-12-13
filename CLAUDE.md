# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.
`AGENTS.md` is a symlink to this file; edit `CLAUDE.md` only.

## What this repo is

The public website for Heartland Metal Industries (heartlandmetalindustries.com), served by GitHub Pages
from `main`, root. It is a static site: plain HTML and CSS, no build step, no dependencies. Right now it
is a single placeholder `index.html`.

The company itself is run from a private sibling repository, `../domestic_product_manufacturing`. That
repo's existence is not a secret, and this site is where its products get shown. **Source the site's
product content from there:** product names and descriptions, specs, recommended prices, product
images (the accurate renders and the imagined-product pictures), prototype photos, flyers and the
showcase `README.md` in each `company/designs/<slug>/` folder. Read the design's `decisions.md` and
spec first so what the site says matches the real product, and copy only the finished, public-ready
assets (images, text) into this repo.

What stays private and must never be copied here: the CAD and DXF design files, generator scripts,
supplier quotes and costs, margins and unit economics, business research (demand scans, pipeline,
candidates, evidence), the `docs/` playbooks, owner to-dos and anything about accounts or spending.
Never commit secrets or API tokens.

## Source of truth (owner, 2026-12-12)

The site is a best effort that gets corrected as the business grows. **The authoritative facts about
products, prices, specs, origin wording and what exists come from `../domestic_product_manufacturing`
and change as that repo grows.** When the two disagree, the private repo wins: fix this site to match,
and drop or soften anything on the site that the private repo no longer supports. Placeholder copy
(the "On the list" lane notes, the scene descriptions) is not a record of fact and is to be replaced
as real products arrive. Before publishing a product page, read that product's `spec.md`,
`decisions.md` and `README.md` there.

## Look and voice (owner, 2026-12-12)

The site is Americana, imagined from the Deep South (Florida, Georgia): the women want things for their
gardens, the men want things for their BBQ and their garage. The owner is serious about America, so the
look is warm, proud and plain-spoken.

- **Look:** take the colours from Lérins America, the American shelf of `../merecatholicity.com`
  (`press/src/press.css`, the `data-theme="america"` block): the palette of Frederic Church's *Our Banner
  in the Sky*, with teal, cream, coral and gold. One dark "evening on the porch" theme, Bevan (a heavy sign-painter slab) for headlines and Libre
  Franklin for text, a thin teal, cream and coral band at the top, and full-bleed photographs doing the work. Re-read that shelf for the mood before adding pages.
- **Voice:** take it from the Pineroot Network's rules (`../a-new-organization/CLAUDE.md`, "Brand, tone"):
  serious, adult, understated, plain active sentences, no hype or slogans, no filler. Say what a thing is
  made of, how, and where.
- **Lanes** (the private repo's positioning, a hypothesis it is still testing): men's items for the grill
  and the garage are built to last a lifetime at premium prices; women's garden items are value-first.
- **Made in America, said exactly:** the company makes as much as it can in the USA, and the site may say
  so, but only in process-only wording that is true of that product ("Laser cut and bent in the USA", or
  "Laser cut, bent and powder coated in the USA"). Never "Made in USA" or "American-made" unless the
  private repo's origin rules say it qualifies. A flag or patriotic slogan counts toward the net
  impression of origin, so keep stars and stripes as decoration, not as an origin claim, and re-check the
  wording whenever a part's source changes. See "Origin impression" in the private repo's `company/brand.md`.

## Images and VidLab (owner, 2026-12-12, standing authorization)

Claude may use the VidLab API (skill `vidlab`) for this site's images, video and voice whenever useful,
without asking first. The owner put it plainly: the Nano Banana Pro image model ("banana pro") is Claude's
to use. This covers generating, iterating on and discarding images for this site; it does not cover
spending money elsewhere. The VidLab key lives in the owner's environment or VidLab setup; never write it
into this repo.

- **No captions on mood art (owner, 2026-12-12):** scenes, backgrounds and lifestyle pictures carry no
  "imagined" or "AI" label; the owner decided the site does not owe visitors one. The one line that
  stays: a picture standing in for a specific product (a product page, a listing, a "this is what you
  get" picture) must be the real product or an accurate render of the real geometry, checked against the
  product's `spec.md` in the private repo (shapes, counts, materials, finish). Generated art never
  stands in for a product we sell.
- **Prefer the real thing for products:** use the private repo's accurate renders and prototype photos
  first; use VidLab for atmosphere (Southern gardens, the BBQ, the garage) and for hero and background art.
- **No fake origin cues:** generated images must not carry flags, "Made in USA" text or other origin
  claims the facts do not support (see Look and voice).
- Keep generated assets that ship (web-sized `.webp` or `.jpg`, with alt text) in `img/`, and record the
  model and prompt for each in `img/CREDITS.md`. Drop the rejects; do not commit them.

## Rules

- Keep `CNAME` (contains `heartlandmetalindustries.com`) and `.nojekyll` in the repo root.
- Product pages and copy are public-facing and need the owner's approval before they are pushed.
  Origin claims must be honest: do not write "Made in USA"; use process-only wording that matches the
  facts (for example "Laser cut and bent in the USA") and only once it is true.
- Prices, specs and claims on the site must match the private repo's records (recommended retail price
  is fine to publish; cost and margin figures are not); do not invent figures.
- House rules from the unslop pass (2026-12-12): spacing in multiples of 4px; one accent (gold) used
  sparingly, with coral kept to the top band; short strings and single-sentence taglines end without a
  period; no durability, lifetime or strength claims until the private repo's records support them.
- Make pages responsive down to phone width, keep text readable and focus visible, and use no external
  scripts, trackers or hosted fonts (fonts are self-hosted in `fonts/`) unless the owner asks.

## Hosting

- GitHub repo: `a-schaefers/heartlandmetalindustries.com` (public, since GitHub Pages on a free plan
  needs a public repo).
- DNS is on Cloudflare: apex A/AAAA records pointing at GitHub Pages (185.199.108-111.153 and the
  matching IPv6 addresses) and `www` CNAME to `a-schaefers.github.io`, all DNS-only (grey cloud), so
  GitHub can issue and renew the HTTPS certificate. Do not switch them to proxied without checking SSL mode.
- Wrangler is only used to authenticate against Cloudflare; it has no DNS commands, and its OAuth token
  has read-only zone access. DNS changes go through the Cloudflare dashboard or API.

## Keep docs in sync

When the layout, hosting or conventions change, update `README.md` and this file in the same commit.
