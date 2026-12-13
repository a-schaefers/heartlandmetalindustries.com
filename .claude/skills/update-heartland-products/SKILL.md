---
name: update-heartland-products
description: Bring heartlandmetalindustries.com up to date with ../domestic_product_manufacturing. Reads the commit the site was last synced to (.claude/product-sync), diffs the private repo from there, judges what is website-worthy (new designs, changed specs, new renders or prototype photos, dropped products, changed origin wording), updates the site through a branch, a pull request and make check, merges, and moves the marker forward. Load when the owner says "update heartland metal products", "update the products", "sync the site", "is there anything new for the website", or when the site watch pass runs.
---

# Update Heartland Metal products

The site was last brought into line with the private repo at the commit in `.claude/product-sync` (one
line, a full SHA of `../domestic_product_manufacturing`). Everything since then is what to judge.

## 1. See what changed

```sh
P=../domestic_product_manufacturing
BASE=$(cat .claude/product-sync)
git -C $P fetch -q 2>/dev/null; git -C $P log --oneline $BASE..HEAD
git -C $P diff --stat $BASE..HEAD -- company/designs company/brand.md
```

Nothing under `company/designs/` or `company/brand.md` changed: nothing to do. Say so and stop (no commit,
the marker stays). Business-only changes (research, pipeline, quotes, costs, docs, to-dos) never reach the
site, so they do not count either.

## 2. Judge each changed design

For every `company/designs/<slug>/` touched, read its `spec.md`, `decisions.md`, `README.md` and `audit.md`
(and `lite/` if present). It is website-worthy only when it is **complete**: a settled spec, accurate renders
or prototype photos, honest origin wording, and nothing failing an audit gate in a way that would make a
public fact wrong. Half-done work waits; leave the marker before it only if nothing at all was published (see 4).

Kinds of change and what they mean for the site:

- A new design that is complete: a new `content/products/<lane>/<slug>.org` (see CLAUDE.md "Adding things"),
  the right lane (garage, grill, garden), its design renders, Banana Pro scenes checked against the spec.
- A changed spec, stage, name, count, material, finish or origin: correct that product's page, facts,
  pictures and alt text. The private repo wins.
- A design dropped, paused or merged: change the page's `#+STAGE`, or remove it.
- New accurate renders or prototype photos: add them (WebP 800/1600 and a `-card.jpg`, `git add` them).

## 3. Rules that always bind

All of CLAUDE.md's "Look and voice", "Images and VidLab" and the never-publish list: no prices, costs,
margins, demand, supplier names, CAD/DXF, generator scripts or business research; first person; origin in
process-only wording; no blog post unless the owner asked (suggest one in the summary for a milestone).

## 4. Ship and move the marker

Branch, edit, `make check`, commit, push, pull request, wait for the check, squash-merge (the merge
deploys). In the same pull request set `.claude/product-sync` to the private repo commit you judged up to
(normally its HEAD). Move the marker past work you held back only if that work is noted in the pull
request as "waiting" so the next pass looks at it again; otherwise leave the marker at the last commit
whose design changes are all on the site. Also write the same SHA to
`~/.cache/heartland-site-watch/last-sha` for the cron watch.

Tell the owner afterwards in a few lines: what reached the site, what is waiting and why, the PR link.
