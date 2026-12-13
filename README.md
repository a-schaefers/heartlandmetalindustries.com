# heartlandmetalindustries.com

Public website for Heartland Metal Industries, served by GitHub Pages at
<https://heartlandmetalindustries.com>.

This repository holds only the public site. The company's planning, designs and research live in a
separate private repository and must never be copied here.

## Layout

- `index.html` is the placeholder home page (plain HTML and CSS, no build step).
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
