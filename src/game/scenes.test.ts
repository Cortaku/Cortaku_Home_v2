import { describe, expect, it } from 'vitest';
import { sceneOrder } from './scenes';
import { dailySeed } from './replay';
import { SCENE_COUNT } from '../lib/site';

describe('scene order', () => {
  it('starts with the given scene and visits every other one once', () => {
    const order = sceneOrder(1, 12345, SCENE_COUNT);
    expect(order[0]).toBe(1);
    expect([...order].sort((a, b) => a - b)).toEqual(Array.from({ length: SCENE_COUNT }, (_, i) => i + 1));
  });

  it('is the same for the same seed and differs between days', () => {
    const monday = sceneOrder(1, dailySeed('2026-11-30'), SCENE_COUNT);
    expect(sceneOrder(1, dailySeed('2026-11-30'), SCENE_COUNT)).toEqual(monday);
    expect(sceneOrder(1, dailySeed('2026-12-01'), SCENE_COUNT)).not.toEqual(monday);
  });

  it('is not simply the sets in order', () => {
    const inOrder = Array.from({ length: SCENE_COUNT }, (_, i) => i + 1);
    const shuffled = [1, 2, 3, 4, 5].filter((seed) => sceneOrder(1, seed, SCENE_COUNT).join() !== inOrder.join());
    expect(shuffled.length).toBe(5);
  });
});
