#!/bin/sh
# After a deploy, ask the live site what a visitor gets: this build's pages, revalidated on
# every visit; a 404 for a path that names nothing; the security headers; and the contact
# Worker answering its preflight. Run by deploy.yml after every deploy; anyone can run it (it
# needs public/ from the same build).
#
# The site's own pages and files are asked for with a nonce, ?probe=<commit>-<attempt>-<random>
# (as in ../adamschaefers.com): an address no cache has seen, so the answer is what the deploy
# serves. A hashed file (js/app.<hash>.js) is never asked for by its name here: browsers keep
# those for good, and the page naming this build's is the proof it is live.
set -eu
cd "$(dirname "$0")/.."
site=https://heartlandmetalindustries.com
fail() { echo "smoke: $*" >&2; exit 1; }
header() { printf '%s\n' "$1" | tr -d '\r' | grep -i "^$2:" | head -1; }
nonce="${GITHUB_SHA:-local}-${GITHUB_RUN_ATTEMPT:-0}-$(od -An -N4 -tu4 /dev/urandom | tr -d ' ')"

# This build is the one served: the page names the same hashed app.js. A new version reaches
# every Cloudflare location within seconds; give it a minute.
want=$(grep -o 'js/app\.[0-9a-f]*\.js' public/index.html | head -1)
for i in $(seq 1 12); do
  got=$(curl -fsS "$site/?probe=$nonce-$i" | grep -o 'js/app\.[0-9a-f]*\.js' | head -1 || true)
  [ "$got" = "$want" ] && break
  [ "$i" = 12 ] && fail "/ still serves ${got:-nothing like js/app.<hash>.js}, not this build's $want"
  sleep 5
done

h=$(curl -fsSI "$site/?probe=$nonce") || fail "/ doesn't answer"
# A new version can take a few seconds to reach every edge: ask again for up to a minute before failing.
for try in 1 2 3 4 5 6 7 8 9 10 11 12; do
  got=$(curl -fsS "$site/version.json?probe=$nonce-$try") || fail "/version.json doesn't answer"
  [ "$got" = "$(cat public/version.json)" ] && break
  sleep 5
done
[ "$got" = "$(cat public/version.json)" ] || fail "/version.json is $got, not this build's $(cat public/version.json)"
header "$h" cache-control | grep -qi 'must-revalidate\|max-age=0\|no-cache' || fail "/ isn't revalidated: $(header "$h" cache-control)"
header "$h" content-security-policy | grep -q . || fail "/ has no Content-Security-Policy"
for path in products/ products/garage/ blog/ about/ contact/ privacy/ sitemap/; do
  curl -fsS -o /dev/null "$site/$path?probe=$nonce" || fail "/$path doesn't answer"
done
code=$(curl -s -o /dev/null -w '%{http_code}' "$site/no-such-page/?probe=$nonce")
[ "$code" = 404 ] || fail "/no-such-page/ answered $code, not 404"

# The contact form's Worker answers its CORS preflight for this site's origin.
p=$(curl -sS -D - -o /dev/null -X OPTIONS -H "Origin: $site" https://contact-api.heartlandmetalindustries.com/) || fail "the contact Worker doesn't answer"
printf '%s\n' "$p" | head -1 | grep -q ' 204' || fail "the contact Worker's preflight answered: $(printf '%s\n' "$p" | head -1)"
header "$p" access-control-allow-origin | grep -q "$site" || fail "the contact Worker doesn't allow $site"
echo "smoke: ok ($want live, version $(sed 's/.*"build":"\([0-9a-f]*\)".*/\1/' public/version.json); pages revalidate; the contact Worker answers)"
