#!/bin/sh
# Assemble public/, exactly what the site serves: the site Worker's static assets
# (site-worker/wrangler.jsonc). make build runs this after the Org export and the cards.
#
# From build/: what site.el wrote (index.html, 404.html, the feed, the sitemap, and every
# page in share-pages.txt), the icons scripts/build.ts drew (the favicon, the app icons, the
# manifest: at the site root), the link-preview cards scripts/cards.ts drew (cards/), and the
# styles and scripts scripts/build.ts compiled, the fonts and the pictures, under the hashed
# names pages load them by (assets.txt: the script with its source map). From the repository:
# static/, served as it is at the site root (robots.txt; not its README), and every tracked
# file under content/ that isn't Org (a post's pictures), at its path under the site root
# (content/blog/photo.jpg at /blog/photo.jpg), but a drafts/ folder's only when the build has
# drafts (site.el lists them in build/drafts.txt: a local build, never CI's), and never its
# .KEEP. Nothing else: the TypeScript, node_modules, the Org sources, the Worker, the scripts
# and the docs stay out. Then _redirects, a _headers that keeps every hashed file for good, and
# version.json: the hashes of the script and styles pages load, which src/version.ts asks to
# learn whether an open tab is behind a deploy. Pages, the feed and version.json revalidate on
# every request (the default, _headers' first rule). scripts/check-dist.ts fails on any link
# this leaves dangling.
#
# It is assembled in build/dist/, and public/ then takes it in place, never deleted and
# remade: wrangler dev (make run) watches public/, and stops seeing changes for good once
# that folder is deleted.
set -eu
cd "$(dirname "$0")/.."

out=build/dist
rm -rf "$out"
mkdir -p "$out"
copy() { # copy FILE [NAME]: FILE into the assembly as NAME (default FILE)
  if [ ! -f "$1" ]; then
    echo "dist: $1 is missing (run make build)" >&2
    exit 1
  fi
  mkdir -p "$out/$(dirname "${2:-$1}")"
  cp "$1" "$out/${2:-$1}"
}

for f in index.html 404.html rss.xml sitemap.xml $(cat build/share-pages.txt); do copy "build/$f" "$f"; done
git ls-files -- static ':(exclude)*.md' | while read -r f; do copy "$f" "${f#static/}"; done
for f in build/brand/*; do copy "$f" "$(basename "$f")"; done
for f in build/cards/*.jpg; do copy "$f" "cards/$(basename "$f")"; done
# A draft's pictures, in its drafts/ folder, only beside the drafts themselves.
drafts=":(exclude)content/*/drafts/**"
[ ! -s build/drafts.txt ] || drafts=":(exclude)content/*/drafts/.KEEP"
git ls-files -- content ':(exclude)*.org' "$drafts" | while read -r f; do copy "$f" "${f#content/}"; done
while read -r file hashed; do
  copy "$file" "$hashed"
  # A source map keeps its plain name beside the hashed file (the name the file gives it).
  [ ! -f "$file.map" ] || copy "$file.map" "$(dirname "$hashed")/$(basename "$file").map"
done < build/assets.txt

cp site-worker/_redirects "$out/_redirects"
{
  cat site-worker/_headers
  # One rule per folder that holds only hashed files (img/, fonts/), else one per file (the stylesheet
  # at the root, js/ beside its plain-named source map): a rule per picture passed Cloudflare's limit of
  # 100 _headers rules, and the deploy refused the whole file (scripts/check-dist.ts counts them).
  cut -d' ' -f2 build/assets.txt | while read -r hashed; do
    d=$(dirname "$hashed")
    if [ "$d" != . ] && ! ls "$out/$d" | grep -qv -E '\.[0-9a-f]{10}\.[a-z0-9]+$'; then echo "/$d/*"; else echo "/$hashed"; fi
  done | sort -u | while read -r rule; do
    printf '\n%s\n  Cache-Control: public, max-age=31536000, immutable\n' "$rule"
  done
  # A card's name has a hash of what is on it.
  printf '\n/cards/*\n  Cache-Control: public, max-age=31536000, immutable\n'
  # Early Hints (the zone has them on: Cloudflare turns a page's Link headers into a 103 sent before the page
  # itself is ready): the two fonts every page needs. (Not the home page's hero picture: a preload header for
  # it, with its srcset, made Chrome fetch a different candidate than the <img> used, and slowed the LCP.)
  fonts=""
  while read -r file hashed; do
    case "$hashed" in
      fonts/*.woff2) fonts="${fonts:+$fonts, }</$hashed>; rel=preload; as=font; type=\"font/woff2\"; crossorigin" ;;
    esac
  done < build/assets.txt
  [ -z "$fonts" ] || printf '\n/*\n  Link: %s\n' "$fonts"

} > "$out/_headers"
# {"build": <12 hex of the hashed names>, "assets": {"app.js": <hash>, "site.css": <hash>}}: the two
# every page loads (js/hls.<hash>.js, which src/video.ts imports when it needs it, isn't one).
assets=$(sed -n 's#^[^ ]* \(js/\)\{0,1\}\(app\|site\)\.\([0-9a-f]\{10\}\)\.\(js\|css\)$#"\2.\4":"\3"#p' build/assets.txt | paste -sd, -)
build=$(cut -d' ' -f2 build/assets.txt | sort | sha256sum | cut -c1-12)
printf '{"build":"%s","assets":{%s}}\n' "$build" "$assets" > "$out/version.json"
# Into public/: new and changed files first and the pages last, so no page names a file
# that isn't there yet; then what this build no longer has goes.
mkdir -p public
update() { # update FIND-TEST...: the assembled files passing the test, where public/ differs
  (cd "$out" && find . -type f "$@") | while read -r f; do
    if ! cmp -s "$out/$f" "public/$f"; then
      mkdir -p "public/$(dirname "$f")"
      cp "$out/$f" "public/$f"
    fi
  done
}
update ! -name '*.html'
update -name '*.html'
(cd public && find . ! -type d) | while read -r f; do [ -f "$out/$f" ] || rm "public/$f"; done
find public -mindepth 1 -type d -empty -delete
echo "dist: $(find public -type f ! -name '_*' | wc -l) files in public/ (version $build)"
