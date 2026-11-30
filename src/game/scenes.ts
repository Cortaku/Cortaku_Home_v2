import { createRng } from './sim';

/**
 * The scene sets a run passes through, one per zone: `first`, then every other set in an order shuffled by
 * `seed`. The same seed always gives the same order, so a daily run is the same trip for everyone that day.
 * Past the last one the order repeats.
 */
export function sceneOrder(first: number, seed: number, count: number): number[] {
  const rest: number[] = [];
  for (let set = 1; set <= count; set++) if (set !== first) rest.push(set);
  // Its own stream, so it can never disturb the course the simulation builds from the same seed.
  const random = createRng(seed ^ 0x5ce9e5);
  for (let i = rest.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1));
    [rest[i], rest[j]] = [rest[j], rest[i]];
  }
  return [first, ...rest];
}
