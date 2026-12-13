# heartlandmetalindustries.com

Public website for Heartland Metal Industries, served by GitHub Pages at
<https://heartlandmetalindustries.com>.

This repository holds only the public site. Product information, images and prototype photos come from
the company's private repository, `../domestic_product_manufacturing` (a sibling checkout; its existence is
not a secret). Only finished, public-ready product text and pictures are copied from it. Its CAD and
design files, supplier quotes and costs, and business research stay private and must never be copied here.
See `CLAUDE.md` for the exact rules.

## Look

Americana, warm and plain-spoken: one dark evening theme in teal, cream, coral and gold, a heavy slab headline
face and big photographs. Gardens,
the grill and the garage. Details and the origin-wording rules are in `CLAUDE.md`.

## Images

Images are the private repo's accurate renders and photos, plus generated mood pictures made with
VidLab (never used in place of a real product). Shipped images live in `img/` with provenance in `img/CREDITS.md`. See `CLAUDE.md`.

## Layout

- `index.html` is the placeholder home page (hero photo, the three lanes, the origin promise), plain HTML and CSS with no build step.
- `img/` holds the optimised pictures and `fonts/` the self-hosted fonts (Bevan and Libre Franklin, both SIL OFL).
- `CNAME` is the custom domain for GitHub Pages. Do not delete it.
- `.nojekyll` turns off Jekyll processing, so files are served as they are.

## Deploying

Pushing to `main` publishes the site (Pages source: `main`, root). Changes go live within a minute or two.

## Hosting setup

- DNS is on Cloudflare (zone `heartlandmetalindustries.com`): the apex has A/AAAA records for GitHub Pages
  and `www` is a CNAME to `a-schaefers.github.io`, all DNS-only (grey cloud) so GitHub can issue the
  HTTPS certificate.
- HTTPS is enforced in the repository's Pages settings.

## Local preview

```
python3 -m http.server 8000
```

Then open <http://localhost:8000>.
