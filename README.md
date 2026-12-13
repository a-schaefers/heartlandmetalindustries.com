# heartlandmetalindustries.com

Source for [heartlandmetalindustries.com](https://heartlandmetalindustries.com), the public site of
Heartland Metal Industries. The pages are written in Org (`content/`) and built with Emacs, as
[adamschaefers.com](https://adamschaefers.com) is, blog system and all; GitHub Actions builds the site on
every merge and, once a Cloudflare token is set, deploys it to Cloudflare.

This repository holds only the public site. The company's planning, designs and research live in a
separate private repository and are never copied here; product text and pictures are taken from it as
they are finished (see `CLAUDE.md`).

- `content/`: the Org sources. `index.org` (the home page, About, Contact, Privacy and terms),
  `products.org` and `products/<lane>/<slug>.org` (the products), `blog.org` and `blog/` (the blog).
- `assets/`: the pictures (`assets/img/<id>-<width>.webp`, and `<id>-card.jpg` for link previews) and the
  fonts (Bevan and Libre Franklin, both SIL OFL). They are published under hashed names.
- `static/`: served as it is at the site root (`robots.txt`).
- `src/`: the TypeScript and `site.css` (Tailwind). `site.el` and `scripts/`: the build.
- `site-worker/`: the Cloudflare Worker (static assets) that serves `public/`. `contact-worker/`: the
  contact form's Worker (Turnstile and Email Routing).
- `build/` and `public/`: what `make build` writes, never committed.

Install the toolchain (Node 24 and Emacs 30 or newer; everything else is pinned in `package.json`):

```sh
npm ci
```

- `make build` builds the site into `public/`: its script and styles, the pages, the feed, the sitemap, the
  icons and every page's link-preview card. Drafts (`content/blog/drafts/`) are in; `DRAFTS=0 make build`
  builds exactly what the site serves.
- `make run` serves it at http://localhost:8000 (or `PORT=8001 make run`), the way the site serves it,
  rebuilding on every save and reloading the open page.
- `make check` runs what CI's required check runs: the build without drafts, every link and every page's
  tags, the types, the tests and the workflows' rules.

Changes reach `main` through pull requests; the merge deploys once the owner has set the Cloudflare token
(`.claude/rules/cicd.md`). Until then, nothing here changes the live site.
