# Picture credits

Mood art (the hero, the lane pictures, the idea pictures, the footer strip) and the concept pictures on
the design pages were made with VidLab (Nano Banana Pro, 2K, 2026-12-12) and resized to WebP. They are not
photographs of real products, places or people. A concept picture of a design was made from that design's
own render (the render went in as a reference picture), so it follows the real geometry; none is a photo
of a built product, because none is built. The site does not caption mood art (see `CLAUDE.md`).
`render-*` are Blender renders of the real design geometry from the private company repository, shown
with their note. `me-*` is the owner's own photo. Fonts (Bevan, Libre Franklin) are SIL Open Font
License, self-hosted from Google Fonts.

Shared style suffix for the scenes: "Photorealistic natural film look, warm late-afternoon golden hour
light in the American South (south Georgia / north Florida), spanish moss and live oaks, humid soft haze.
No text, no lettering, no logos, no flags, no people's faces."

| Files | Subject prompt |
|---|---|
| `hero-*` | Regenerated for text space: left 45% a calm, dark, out-of-focus oak shade and lawn; right 55% a black steel offset smoker with a ribbon of smoke, a raised steel garden bed of tomatoes, peppers and zinnias, and a detached garage with its door up and a lit workbench. Dusk in south Georgia (4 requested, 3 returned, the first used). |
| `garden-*` | A rustic powder-coated steel raised garden bed and a tall steel trellis with climbing beans and morning glories, a galvanized watering can, a basket of tomatoes and herbs, a brick path, azaleas and a magnolia. |
| `grill-*` | A backyard cookout at dusk: a sturdy black steel fire pit grill with coals and a cast iron grate, ribs and corn on it, a steel utensil rack, a wooden picnic table with mason jars of sweet tea, string lights. |
| `garage-*` | An open home garage workshop at golden hour: a heavy wall-mounted steel tool station with cordless drills and a charger shelf, a wooden workbench, drill bits in a metal index stand, a vintage pickup bumper. |
| `wall-flagship-*` | Reference: the flagship's two renders. The station on a garage wall: four separate matte textured-black steel trays, a deck with eight closed oval slots and a drill hanging chuck-down in each, a charger shelf with a power strip plate and chargers, an open shelf with a tool bag, a hook rail with S-hooks (third of three). |
| `wall-lite-*` | Reference: the lite station's render. Three separate light galvanized steel trays: a deck with eight closed oval slots and drills, a charger shelf, a hook shelf with S-hooks (second of three). |
| `drill-stand-*` | Reference: the stand's two renders. A brushed stainless stand with a long row of holes holding 29 twist drill bits in a staggered double row on a wooden workbench in a garage workshop (second of three). |
| `idea-tool-rack-*` | A wall-mounted black steel rack in a tidy Southern garage holding a rake, a shovel, a hoe and a broom, each in its own slot. |
| `idea-griddle-caddy-*` | A black steel caddy beside an outdoor griddle holding spatulas, a scraper, squeeze bottles and seasoning shakers. |
| `idea-trellis-*` | A tall arched black steel garden trellis with climbing roses and green beans, a brick path, azaleas, a magnolia, golden hour mist. |
| `idea-raised-bed-*` | A flat-pack black steel raised bed with clean bent corners, planted with tomatoes, peppers and herbs, beside a wooden fence. |
| `idea-plant-stand-*` | A slim black steel multi-tier plant stand on a screened Southern porch holding ferns, herbs and a flowering begonia. |
| `strip-*` | Replaced 2026-12-12 (the first version was a flat illustration; the owner wanted a photograph like the hero). A wide photographic strip at dusk: a live oak with moss, a steel raised bed with an arched trellis, a smoker with a ribbon of smoke, a detached garage with its door up and a lit workbench, string lights, a second oak and tall grass. Generated 16:9 with a calm blurred band above and below the sharp middle, then cropped to the sharp band (second of three). |

The pictures beside the blog posts (`content/blog/`) are the same kind: `drill-stand-scene-*` are three
concept pictures made from the stand's render, `drill-stand-render-*` are the private repository's four
renders (empty and with illustrative bits, three quarter and front), and `drill-stand-ai-bench.jpg` is an
earlier AI sketch of the stand on a bench from the private repository, captioned as one.

## The hero loop (`static/video/hero-loop-v1-*`)

Made 2026-12-12 from the hero photograph (`hero-*`, cropped to 16:9) with VidLab **Kling 3.0** (1080p, 5 s, no audio, `end_image` = the start frame so the shot returns to where it began; $0.60). Two other models were tried and rejected: Veo 3.1 Fast ($0.78; audio could not be switched off, smoke less visible) and Seedance 2.5 ($1.05; 720p only). Prompt: a locked-off tripod shot with no camera movement; a gentle breeze sways the hanging spanish moss, the oak leaves, the tomato plants, the zinnias and the tall grass very slightly; a thin ribbon of smoke rises from the smoker chimney and drifts slowly to the right; the garage light flickers faintly; the dark left half stays almost still; everything else stays perfectly still; the shot ends exactly where it began; no new objects, people or text. Negative prompt: camera movement, zoom, pan, people, animals, new objects, morphing, warping, flicker, text, watermark, cartoon. The first and last frames differ by 0.5% (RMSE), so the loop has no visible jump. Encoded with ffmpeg: H.264 (crf 21 and 22) and VP9 (crf 26 and 27) at 1080p and 720p, 24 fps, audio stripped (0.3 to 1.1 MB). `src/herovideo.ts` plays it; to replace it, make `hero-loop-v2-*` and change `data-src` in `content/index.org`.

## The blog post's pictures (`post-*`)

`post-<name>-800.webp` and `-1600.webp` are resized WebP copies of the JPEGs beside the post (`content/blog/<name>.jpg`, which stay: link previews and feeds want a JPEG). The post's own pictures, its featured picture and its listing thumbnail load these (site.el `site--post-pic`). Where they came from is in the post's own words: three Banana Pro concept scenes made from the design's renders, four renders of the real geometry, and one AI bench sketch.
