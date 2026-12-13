#!/usr/bin/env node
// The hero loop as HLS: one short seamless clip cut into a ladder of sizes (360p to 1080p), each a
// single CMAF segment (the whole loop, key frame first) with its init file and playlist, and a
// master playlist that names them with their bandwidth, size and codecs. It is the media domain
// pipeline of ../adamschaefers.com simplified for a silent loop, and served from this site's own
// static/ (no media domain). One segment per size because a loop that changes size midway would
// show it on every pass; src/herovideo.ts picks the size once, from the connection and the screen.
//
//   node scripts/loop-hls.ts <source.mp4> <out dir, e.g. static/video/hero-v3>
//
// Needs ffmpeg and ffprobe on PATH. The source should be the loop as generated (1080p or more,
// first and last frames matching); nothing here makes a loop seamless.

import { execFileSync, spawnSync } from 'node:child_process';
import { mkdirSync, rmSync, writeFileSync, renameSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';

const [input, out] = process.argv.slice(2);
if (!input || !out) {
  console.error('usage: node scripts/loop-hls.ts <source.mp4> <out dir>');
  process.exit(64);
}

// height, bitrate cap (bits/s), quality. Bitrates are the cap a size may use; a dark, mostly still
// scene needs far less, so the real averages come out lower (printed at the end).
const RUNGS = [
  { height: 360, width: 640, maxrate: 280_000, crf: 24 },
  { height: 540, width: 960, maxrate: 560_000, crf: 23 },
  { height: 720, width: 1280, maxrate: 1_000_000, crf: 22 },
  { height: 1080, width: 1920, maxrate: 2_000_000, crf: 21 },
];
const FPS = 24;
const SECONDS = Number(execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', input], { encoding: 'utf8' }));
const length = Math.round(SECONDS * 100) / 100;

rmSync(out, { recursive: true, force: true });
mkdirSync(out, { recursive: true });
const master = ['#EXTM3U', '#EXT-X-VERSION:7', '#EXT-X-INDEPENDENT-SEGMENTS'];
for (const rung of RUNGS) {
  const dir = join(out, `${rung.height}p`);
  mkdirSync(dir, { recursive: true });
  const run = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-i', input, '-an', '-map_metadata', '-1',
    '-vf', `scale=${rung.width}:${rung.height}:flags=lanczos,fps=${FPS},format=yuv420p`,
    // No B-frames: with them the first frame is shown 83 ms after zero, and a looping player finds nothing
    // buffered at the start of every pass and stalls for a moment. Costs about 5% in size.
    '-c:v', 'libx264', '-profile:v', 'high', '-bf', '0', '-preset', 'slower', '-crf', String(rung.crf),
    '-maxrate', String(rung.maxrate), '-bufsize', String(rung.maxrate * 2),
    // The segment starts on a key frame, and there is one every four seconds (the loop never seeks, so
    // more would only cost bytes); none at scene cuts.
    '-g', String(Math.min(Math.ceil(length * FPS), 4 * FPS)), '-keyint_min', String(Math.min(Math.ceil(length * FPS), 4 * FPS)), '-sc_threshold', '0',
    '-f', 'hls', '-hls_time', String(Math.ceil(length)), '-hls_playlist_type', 'vod', '-hls_segment_type', 'fmp4',
    '-hls_fmp4_init_filename', 'init.mp4', '-hls_segment_filename', join(dir, 'seg-%d.m4s'), join(dir, 'index.m3u8')],
    { stdio: 'inherit' });
  if (run.status !== 0) throw new Error(`loop-hls: ffmpeg failed at ${rung.height}p`);
  // The codec string from the encoded stream itself.
  const probe = JSON.parse(execFileSync('ffprobe', ['-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=profile,level,bit_rate', '-of', 'json', join(dir, 'init.mp4')], { encoding: 'utf8' }));
  const level = Number(probe.streams?.[0]?.level) || 40;
  const codec = `avc1.6400${level.toString(16).padStart(2, '0')}`;
  const bytes = readdirSync(dir).filter((f) => f.endsWith('.m4s')).reduce((n, f) => n + statSync(join(dir, f)).size, 0);
  const average = Math.round((bytes * 8) / length);
  const peak = Math.max(average, Math.round(rung.maxrate * 0.9));
  master.push(`#EXT-X-STREAM-INF:BANDWIDTH=${Math.round(peak * 1.1)},AVERAGE-BANDWIDTH=${average},RESOLUTION=${rung.width}x${rung.height},FRAME-RATE=${FPS}.000,CODECS="${codec}"`, `${rung.height}p/index.m3u8`);
  console.log(`loop-hls: ${rung.height}p ${(bytes / 1024).toFixed(0)} KiB, ${(average / 1000).toFixed(0)} kbps average, ${codec}`);
}
writeFileSync(join(out, 'master.m3u8'), master.join('\n') + '\n');
console.log(`loop-hls: ${join(out, 'master.m3u8')}`);
