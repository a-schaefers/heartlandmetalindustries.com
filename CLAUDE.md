# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.
`AGENTS.md` is a symlink to this file; edit `CLAUDE.md` only.

## What this repo is

The public website for Heartland Metal Industries (heartlandmetalindustries.com), served by GitHub Pages
from `main`, root. It is a static site: plain HTML and CSS, no build step, no dependencies. Right now it
is a single placeholder `index.html`.

The company itself is run from a private sibling repository (`../domestic_product_manufacturing`). This
repo is public: never copy private planning, quotes, costs, supplier names, designs or research into it,
and never commit secrets or API tokens.

## Rules

- Keep `CNAME` (contains `heartlandmetalindustries.com`) and `.nojekyll` in the repo root.
- Product pages and copy are public-facing and need the owner's approval before they are pushed.
  Origin claims must be honest: do not write "Made in USA"; use process-only wording that matches the
  facts (for example "Laser cut and bent in the USA") and only once it is true.
- Prices, specs and claims on the site must match the private repo's records; do not invent figures.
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
