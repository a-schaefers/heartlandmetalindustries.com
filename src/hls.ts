// hls.js, its light build (HLS in fragmented MP4; no subtitles, alternate audio or DRM, none of
// which the hero loop has), as a module of its own: scripts/build.ts bundles it into
// js/hls.<hash>.js, which src/herovideo.ts imports only when the home hero's loop is going to play
// in a browser without HLS of its own. (As ../adamschaefers.com does for its videos.)
export { default } from 'hls.js/light';
