# Picture credits

Mood art (the hero, the lane pictures, the idea pictures, the footer strip) and the concept pictures on
the design pages were made with VidLab (Nano Banana Pro, 2K, 2026-12-12) and resized to WebP. They are not
photographs of real products, places or people. A concept picture of a design was made from that design's
own render (the render went in as a reference picture), so it follows the real geometry; none is a photo
of a built product, because none is built. The site does not caption mood art (see `CLAUDE.md`).
`render-*` are Blender renders of the real design geometry from the private company repository, shown
with their note. Fonts (Bevan, Libre Franklin) are SIL Open Font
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
| `wall-flagship-*` | Reference: the v2 flagship's two renders (2026-12-13). Four separate textured matte black trays lagged to a garage wall: a drill deck with eight open-front slots and eight drills hanging handle-down, a charger shelf with chargers and a power strip on a steel plate, an open shelf with a tool bag and a case, a hook rail with S-hooks; drills in plain colors with no readable brands; a Georgia garage at golden hour, a workbench below (2K, 3:2; second of three: the others showed brand names). |
| `wall-lite-*` | Reference: the v2 lite's render (2026-12-13). Three unpainted G90 galvanized trays lagged to a garage wall: a drill deck with eight open-front slots and eight drills hanging handle-down, a charger shelf with chargers and no strip, a hook shelf with a 2 in lip and S-hooks holding a hammer, pliers and a tape measure; a Georgia garage in late afternoon light (2K, 3:2; first of three: one showed a brand, one had seven drills). |
| `drill-stand-*` | Reference: the stand's two renders. A brushed stainless stand with a long row of holes holding 29 twist drill bits in a staggered double row on a wooden workbench in a garage workshop (second of three). |
| `idea-tool-rack-*` | A wall-mounted black steel rack in a tidy Southern garage holding a rake, a shovel, a hoe and a broom, each in its own slot. |
| `griddle-caddy-*` | Reference: the flagship caddy's two renders (empty, and with illustrative bottles). The same object kept exactly: one open-top bent sheet-steel tub with solid walls in textured matte black, a flat jaw on the side shelf of an outdoor flat-top griddle, two C-clamps, a magnetic tool bar on the outer wall with a spatula and a scraper, two dividers making three compartments with three squeeze bottles; no towel holder, hooks, text, logos or flags; a Georgia backyard patio at dusk with string lights (2K, 3:2; second of three: the other two showed a griddle maker's logo). |
| `strip-*` | Replaced 2026-12-12 (the first version was a flat illustration; the owner wanted a photograph like the hero). A wide photographic strip at dusk: a live oak with moss, a steel raised bed with an arched trellis, a smoker with a ribbon of smoke, a detached garage with its door up and a lit workbench, string lights, a second oak and tall grass. Generated 16:9 with a calm blurred band above and below the sharp middle, then cropped to the sharp band (second of three). |
| `plant-stand-*`, `trellis-*`, `shoe-rack-*`, `fire-pit-flames-*` | From the private repository's image pass (nano-banana-pro, each made from the design's own render and checked there against its spec): the corner plant shelf in a bright room, the pot trellis on a patio, the shoe rack by a window, the fire pit burning on gravel. |
| `fire-pit-*` | Reference: the fire pit's two renders (2026-12-13). Eight flat brushed 304 stainless panels bolted at outward corner flanges on four channel legs, a slotted grate with a wood fire; a Georgia gravel patio at dusk with live oaks and Adirondack chairs (2K, 3:2; second of three: one had no front panel, one had two fire levels). |
| `raised-bed-*` | Reference: the bed's two renders (2026-12-13). A bottomless 4 x 2 x 1 ft bed of textured black panels with outside corner angles and splices, planted with tomatoes, peppers, basil and marigolds, pine straw around it, a fence and azaleas behind (2K, 3:2; first of three). |
| `griddle-caddy-lite-*` | Reference: the lite caddy's two renders (2026-12-13). One open bare aluminum tub clamped to a griddle's side shelf with C-clamps, a magnetic bar with a spatula and a scraper, three squeeze bottles; a Georgia patio in late afternoon (2K, 3:2; second of three: one had words on the bottles). |
| `fire-pit-lite-*`, `plant-stand-lite-*`, `raised-bed-lite-*`, `trellis-lite-*`, `shoe-rack-lite-*`, `drill-stand-lite*`, `wall-flagship-studio-*`, `wall-lite-studio-*` | From the private repository's image passes (nano-banana-pro, each made from the design's own render and checked there against its spec). |

The pictures beside the blog posts (`content/blog/`) are the same kind: `drill-stand-scene-*` are three
concept pictures made from the stand's render, `drill-stand-render-*` are the private repository's four
renders (empty and with illustrative bits, three quarter and front), and `drill-stand-ai-bench.jpg` is an
earlier AI sketch of the stand on a bench from the private repository, captioned as one.

## The hero loop (`static/video/hero-v4/`)

An 8 second seamless loop of the hero photograph (cropped to 16:9), streamed as HLS and played by `src/herovideo.ts`. Made 2026-12-12 with VidLab **Kling 3.0** (1080p, 10 s, no audio, no end frame so the wind could do something; $1.20). Prompt: a steady breeze with gusts moves the moss, the branches, the grass and the plants; a thick column of smoke rises from the smoker chimney and rolls steadily to the right; a locked-off camera, nothing else moves. The last two seconds were then crossfaded into the first two to make the loop seamless (the seam differs by 0.46 grey levels, the same as any one-frame step), giving 8.04 s (193 frames), kept near-lossless (crf 14) as the encoder's source. Rejected: Veo 3.1 Fast ($1.04: giant cartoon smoke clouds) and an earlier Kling 3.0 clip made with the first frame as the end frame (a seamless loop by construction, but with almost invisible motion: about 1.3 of 255 grey levels of change, which the owner could not see).

The ladder (`scripts/loop-hls.ts`, ffmpeg): five sizes, **240p, 360p, 540p, 720p, 1080p**, H.264 High (`avc1`), yuv420p, 24 fps, no B-frames (so the timeline starts at 0 and the loop restarts without a stall), cut to 192 frames (8.0 s) in four 2 second CMAF segments that each start on a key frame, so the first frame needs only the first segment. Quality 28, 26, 24, 23 and 22, capped at 120, 240, 520, 950 and 1900 kbps; about 112, 237, 520, 953 and 1947 KiB in all, and 25, 58, 118, 216 and 442 KiB for the first segment. To replace it, make `hero-v5` and change `data-hls` in `content/index.org` (and `AVERAGE_KBPS` in `src/herovideo.ts` if the sizes change).

## The blog post's pictures (`post-*`)

`post-<name>-800.webp` and `-1600.webp` are resized WebP copies of the JPEGs beside the post (`content/blog/<name>.jpg`, which stay: link previews and feeds want a JPEG). The post's own pictures, its featured picture and its listing thumbnail load these (site.el `site--post-pic`). Where they came from is in the post's own words: three Banana Pro concept scenes made from the design's renders, four renders of the real geometry, and one AI bench sketch.
