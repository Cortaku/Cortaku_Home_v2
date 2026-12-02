// Checks the generated scene art in public/game-assets/Backgrounds against the rules the game relies on and
// against SCENES in src/lib/site.ts. Runs with `npm test`, so a bad regeneration fails before a deploy.
import { existsSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { LANDMARK_SPOTS, SCENE_COUNT, SCENE_NAMES, SUN_X } from '../../src/lib/site';
import { alphaAt, opaqueBox, pixelAt, readLayer, type Layer } from './image';

const ROOT = join(__dirname, '../../public/game-assets/Backgrounds');
const W = 576, H = 324;
/** Layer 5 is solid ground from here down; the game's road covers it. */
const GROUND_TOP = 272;
/** A landmark closer to the tile's edge than this would be cut off where the tile repeats. */
const EDGE = 4;
/** How far from its listed spot a landmark's art may start, and the sun's middle from its listed x. */
const SPOT_SLACK = 12, SUN_SLACK = 3;

const sets = Array.from({ length: SCENE_COUNT }, (_, i) => i + 1);
const times = ['day', 'night'] as const;

describe.each(sets)('scene %i', (set) => {
  describe.each(times)('%s', (time) => {
    const dir = join(ROOT, String(set), time);
    const spots = LANDMARK_SPOTS[set];
    const load = (name: string): Promise<Layer> => readLayer(join(dir, `${name}.webp`));

    it(`has exactly the layers ${SCENE_NAMES[set]} lists`, () => {
      const expected = ['1', '2', '3', '4', '5', 'sun', ...Object.keys(spots).map((l) => `${l}-landmark`)];
      expect(readdirSync(dir).sort()).toEqual(expected.map((n) => `${n}.webp`).sort());
    });

    it('has every layer at tile size', async () => {
      for (const file of readdirSync(dir)) {
        const img = await readLayer(join(dir, file));
        expect([file, img.width, img.height]).toEqual([file, W, H]);
      }
    });

    // Night skies keep their star holes on purpose: the twinkling stars show through them.
    it.runIf(time === 'day')('has an opaque sky', async () => {
      const sky = await load('1');
      for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (alphaAt(sky, x, y) !== 255) throw new Error(`hole at ${x},${y}`);
    });

    it('has solid ground of one colour under the road', async () => {
      const near = await load('5');
      for (let y = GROUND_TOP; y < H; y++) {
        for (let x = 0; x < W; x++) if (alphaAt(near, x, y) !== 255) throw new Error(`hole in the ground at ${x},${y}`);
      }
      const row = new Set(Array.from({ length: W }, (_, x) => pixelAt(near, x, 301)));
      expect(row.size).toBe(1);
    });

    it('has its sun where site.ts says, clear of the tile edges', async () => {
      const box = opaqueBox(await load('sun'));
      expect(box).not.toBeNull();
      const [left, , right] = box!;
      expect(left).toBeGreaterThanOrEqual(EDGE);
      expect(right).toBeLessThanOrEqual(W - EDGE);
      expect(Math.abs((left + right) / 2 - SUN_X[set] * W)).toBeLessThanOrEqual(SUN_SLACK);
    });

    it.each(Object.entries(spots))('has art at each spot listed for landmark layer %s', async (layer, xs) => {
      const file = join(dir, `${layer}-landmark.webp`);
      expect(existsSync(file)).toBe(true);
      const mark = await readLayer(file);
      const [left, , right] = opaqueBox(mark)!;
      expect(left).toBeGreaterThanOrEqual(EDGE);
      expect(right).toBeLessThanOrEqual(W - EDGE);
      for (const x of xs) {
        let found = false;
        for (let sx = Math.max(0, x - SPOT_SLACK); sx < Math.min(W, x + SPOT_SLACK) && !found; sx++) {
          for (let y = 0; y < H && !found; y++) found = alphaAt(mark, sx, y) > 0;
        }
        expect([x, found]).toEqual([x, true]);
      }
    });
  });
});
