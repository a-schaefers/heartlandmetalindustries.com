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

## Rules

- Keep `CNAME` (contains `heartlandmetalindustries.com`) and `.nojekyll` in the repo root.
- Product pages and copy are public-facing and need the owner's approval before they are pushed.
  Origin claims must be honest: do not write "Made in USA"; use process-only wording that matches the
  facts (for example "Laser cut and bent in the USA") and only once it is true.
- Prices, specs and claims on the site must match the private repo's records (recommended retail price
  is fine to publish; cost and margin figures are not); do not invent figures.
- Make pages responsive and readable in light and dark mode, with no external scripts or trackers
  unless the owner asks.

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
