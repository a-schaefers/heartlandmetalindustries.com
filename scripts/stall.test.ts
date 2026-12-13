// The hero loop's stall watch (src/stall.ts). The bug it prevents: a loop's seam fires 'waiting'
// each pass, and counting every one dropped a healthy loop to the still on the third pass.
import { test, mock } from 'node:test';
import assert from 'node:assert/strict';
import { StallWatch, STALL_MS } from '../src/stall.ts';

test('a loop that blips "waiting" at every seam is never dropped', () => {
  mock.timers.enable({ apis: ['setTimeout'] });
  let dropped = 0;
  const w = new StallWatch({ allowed: 2, stuck: () => false, tooSlow: () => { dropped++; } });
  for (let pass = 0; pass < 12; pass++) {
    w.waiting();
    mock.timers.tick(80);      // playing again within 100 ms
    w.playing();
    mock.timers.tick(7000);    // the rest of the pass
  }
  assert.equal(dropped, 0);
  assert.equal(w.stalls, 0);
  mock.timers.reset();
});

test('even if the check fires, a blip that recovered in time is not a stall', () => {
  mock.timers.enable({ apis: ['setTimeout'] });
  let dropped = 0;
  const w = new StallWatch({ allowed: 2, stuck: () => false, tooSlow: () => { dropped++; } });
  for (let i = 0; i < 5; i++) { w.waiting(); mock.timers.tick(STALL_MS + 1); }
  assert.equal(dropped, 0);
  mock.timers.reset();
});

test('stalls that last are counted, and the one past the allowance gives up', () => {
  mock.timers.enable({ apis: ['setTimeout'] });
  let dropped = 0;
  const w = new StallWatch({ allowed: 2, stuck: () => true, tooSlow: () => { dropped++; } });
  for (let i = 0; i < 3; i++) { w.waiting(); mock.timers.tick(STALL_MS + 1); }
  assert.equal(w.stalls, 3);
  assert.equal(dropped, 1);
  mock.timers.reset();
});

test('a stall that recovers before the check does not count', () => {
  mock.timers.enable({ apis: ['setTimeout'] });
  let dropped = 0;
  const w = new StallWatch({ allowed: 0, stuck: () => true, tooSlow: () => { dropped++; } });
  w.waiting(); mock.timers.tick(STALL_MS - 100); w.playing(); mock.timers.tick(5000);
  assert.equal(w.stalls, 0);
  assert.equal(dropped, 0);
  mock.timers.reset();
});
