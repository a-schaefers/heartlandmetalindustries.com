---
paths:
  - ".github/**"
  - "scripts/test_workflows.py"
  - "scripts/deploy-worker.sh"
  - "scripts/deployed.ts"
  - "scripts/smoke.sh"
  - "scripts/build.ts"
  - "scripts/dist.sh"
  - "scripts/check-dist.ts"
  - "site-worker/**"
  - "package.json"
  - "src/version.ts"
---

# CI/CD

The pipeline is adamschaefers.com's, cut down (its `.claude/rules/cicd.md` is the long version): the merge is the deploy, CI is the build of record, no secret on a pull request, every deploy checks itself. What it leaves out: Terraform (this site's GitHub settings and Cloudflare configuration are done by hand and with the API for now, see CLAUDE.md "Hosting"), the owner-merge automation and the license, media and admin Workers.

## Workflows

- `check.yml`, run on every pull request and as the first job of `deploy.yml`: `make build check-dist typecheck`, then the upload of `public/` as the artifact `site`, then `make test`, in a Debian 13 container (Emacs 30.1, Org 9.7, pinned by digest; Node 24; `CI=true`, so no drafts). No secret, no path filter (a required check that never reports holds a pull request at "Expected" for ever; never rename the job once it is required). Locally Emacs is newer (Org 9.8): the build is checked on both only by CI, so a green `check` is the proof.
- `deploy.yml`, on every push to `main` and by hand: the first job looks for the repository secret `CLOUDFLARE_API_TOKEN` and, **without it, says so and deploys nothing** (so merging changes nothing live until the owner sets it). With it: `check.yml` again on the merged commit, then in the `production` environment the site Worker deployed with that artifact (`wrangler deploy --tag <commit>`: only the changed files upload and the version switches at once), the contact Worker through `scripts/deploy-worker.sh` (only when `contact-worker/` or `package-lock.json` changed since its live version's tag), then `scripts/smoke.sh` against the live site. Deploys never overlap and are never cancelled.
- Every `uses:` names a commit with a `# vX.Y.Z` comment, and the container a digest; `scripts/test_workflows.py` (in `make test`) holds the workflows to it, and to the secret rules above.

## The token

`CLOUDFLARE_API_TOKEN` is an account-owned Cloudflare token, minted in the dashboard (Manage Account, Account API Tokens): Workers Scripts edit on `heartlandmetalindustries-site` and `heartlandmetalindustries-contact`, Workers Routes edit on the heartlandmetalindustries.com zone. Nothing else (not DNS, not Email Routing, not Turnstile). `gh secret set CLOUDFLARE_API_TOKEN --env production`, and `gh variable set CLOUDFLARE_ACCOUNT_ID --body <account id>` (an id, not a secret). Rotate: mint a new one with the same policy, set it, dispatch `deploy.yml`, delete the old. The Workers' own secrets (`TURNSTILE_SECRET`, `CONTACT_TO`) are Worker secrets, set with `wrangler secret put`, never in git; a deploy leaves them alone.

## Cache busting

The script, styles, fonts and pictures are named by their content's sha1 (`site.el`, e.g. `js/app.<hash>.js`, `img/hero-1600.<hash>.webp`), kept for good (`_headers`), and `scripts/check-dist.ts` fails on a name that isn't its file's hash; a link-preview card's name has a hash of what is on it. Everything else revalidates on every request (ETag, 304). `version.json` (`scripts/dist.sh`) names the script and styles every page loads; `src/version.ts` fetches it no-store, on returning to the tab and hourly, and offers Reload, never reloading by itself or over a half-written form (`scripts/version.test.ts`).
