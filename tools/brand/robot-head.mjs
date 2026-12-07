// JumpBot's head, the studio logo: the head of the first frame of public/game-assets/robot-sprite.png, pixel for
// pixel, closed off with an outline row where the sprite's neck would be. This grid is the one source for:
//   src/app/icon.svg and src/components/Logo.tsx  (the same pixels as overlapping rects on a 16 x 16 pink tile;
//                                                  the run-by-run list printed below is there to check them against)
//   brand/cortaku-robot-instagram.png  1080 x 1080, pink background, head kept inside the circle Instagram crops to
//   brand/cortaku-robot-head.png       1080 x 1080, transparent background, head only
// Run with: node tools/brand/robot-head.mjs
import { mkdirSync } from 'node:fs';
import sharp from 'sharp';

export const HEAD = [
  '.AAA........',
  '....A.......',
  '.AAAAAAAAAA.',
  'ABBCCCCCCCCA',
  'ABBCDDDDDDCA',
  'ABBCEAEEADCA',
  'ABBCEEAAEDCA',
  'ABBCEEEEEDCA',
  'ABBCCCCCCCCA',
  '.AAAAAAAAAA.',
];
export const COLOURS = { A: '#222034', B: '#696a6a', C: '#847e87', D: '#879da9', E: '#9badb7' };
const PINK = '#ff7aa5';

/** The head as rects, one per horizontal run of a colour, offset by (dx, dy). */
export function rects(dx, dy) {
  const out = [];
  HEAD.forEach((row, y) => {
    for (let x = 0; x < row.length; ) {
      const c = row[x];
      let w = 1;
      while (row[x + w] === c) w++;
      if (c !== '.') out.push({ x: x + dx, y: y + dy, w, colour: COLOURS[c] });
      x += w;
    }
  });
  return out;
}

const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));

/** A square PNG of `grid` logo pixels, the head centred, scaled up with hard edges to `size`. */
function render(grid, size, background) {
  const px = Buffer.alloc(grid * grid * 4);
  const fill = (x, y, w, h, colour) => {
    const [r, g, b] = rgb(colour);
    for (let yy = y; yy < y + h; yy++) for (let xx = x; xx < x + w; xx++) px.set([r, g, b, 255], (yy * grid + xx) * 4);
  };
  if (background) fill(0, 0, grid, grid, background);
  const dx = (grid - HEAD[0].length) / 2, dy = (grid - HEAD.length) / 2;
  for (const r of rects(dx, dy)) fill(r.x, r.y, r.w, 1, r.colour);
  return sharp(px, { raw: { width: grid, height: grid, channels: 4 } }).resize(size, size, { kernel: 'nearest' }).png();
}

mkdirSync('brand', { recursive: true });
// 18 logo pixels across (60 px each): the head's farthest corner sits 7.2 pixels from the centre, inside the circle.
await render(18, 1080, PINK).toFile('brand/cortaku-robot-instagram.png');
await render(18, 1080, null).toFile('brand/cortaku-robot-head.png');
console.log('wrote brand/cortaku-robot-instagram.png and brand/cortaku-robot-head.png\n');
// The 16 x 16 icon: the head two pixels in from the sides and three from the top.
console.log(rects(2, 3).map((r) => `<rect x="${r.x}" y="${r.y}" width="${r.w}" height="1" fill="${r.colour}"/>`).join('\n'));
