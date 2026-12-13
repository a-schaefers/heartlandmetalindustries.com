.PHONY: build run check check-dist typecheck test lighthouse hero-check hero-ttff

PORT ?= 8000

# The site: its script and styles compiled (scripts/build.ts: esbuild and Tailwind, and the icons,
# into build/), the Org export (site.el: content/ into pages in build/), the link-preview cards
# (scripts/cards.ts), then public/, exactly what the site serves (scripts/dist.sh, from build/,
# assets/ and static/). None of it is committed: CI builds and deploys it on every merge. Here
# it has the drafts too (content/*/drafts/); CI's build never does, nor DRAFTS=0 make build,
# exactly what the site serves.
build:
	node scripts/build.ts
	emacs -Q --batch -l site.el -f site-build
	node scripts/cards.ts
	sh scripts/dist.sh

# public/ served the way the site serves it (Workers Static Assets, locally), at
# http://localhost:8000, rebuilt as the sources change, and open pages reloaded once the
# change is served (scripts/dev.ts: a WebSocket only its local answers carry, never the site).
# Always with the drafts.
run:
	PORT=$(PORT) node scripts/dev.ts

# What CI's required check runs: the build, every link and every page's tags, the types, the
# tests (offline), the workflows' rules. The site as CI builds it, without the drafts, which
# check-dist holds it to.
check: export DRAFTS = 0
check: build check-dist typecheck test

check-dist:
	node scripts/check-dist.ts

# Every TypeScript project, checked (tsc only checks: esbuild, wrangler and node compile, or
# strip the types). Each has the globals it runs with: the browser's (tsconfig.json), the
# contact Worker's and the Node scripts'.
TSCONFIGS = tsconfig.json contact-worker/tsconfig.json scripts/tsconfig.json
typecheck:
	@for p in $(TSCONFIGS); do echo "tsc -p $$p"; npx tsc -p $$p || exit 1; done

test:
	node --test scripts/*.test.ts
	python3 scripts/test_workflows.py

# Lighthouse (headless Chrome over the DevTools Protocol), every page type on mobile and desktop,
# the median of three runs, failing under 99 in any category. Serve the production build first:
#   CI=1 make build && npx wrangler dev -c site-worker/wrangler.jsonc --port 8791
# then `make lighthouse`, or `make lighthouse BASE=https://heartlandmetalindustries.com` for the live
# site. Not part of `make check`: a score wanders with the machine. Reports go to the temp folder.
BASE ?= http://127.0.0.1:8791
lighthouse:
	node scripts/lighthouse.ts --base $(BASE)

# The home hero's loop must go on, not restart, when the visitor leaves home and comes back: a real
# Chromium over CDP drives it through several routes and soaks it. Serve the production build first
# (as for `make lighthouse`); BASE can name the live site. Not part of `make check`.
hero-check:
	node scripts/hero-continuity.ts --base $(BASE)

# The time to the loop's first frame on throttled phone profiles (Fast 4G, Slow 4G, 4x CPU), cold visits.
hero-ttff:
	node scripts/hero-ttff.ts --base $(BASE) --runs 3
