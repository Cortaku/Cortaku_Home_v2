// Builds the studio's first Instagram post: a five-slide carousel at 1080 x 1350 (4:5, the tallest feed size),
// from the game art in this repo. Writes brand/instagram/01-studio.png ... 05-follow.png.
// Needs brand/cortaku-robot-head.png (node tools/brand/robot-head.mjs) and the Space Waste shot (space-waste.mjs,
// from that game's own project). Run with: node tools/brand/instagram-launch.mjs
import { mkdirSync } from 'node:fs';
import sharp from 'sharp';
import { spaceWasteShot } from './space-waste.mjs';

const W = 1080, H = 1350;
const OUT = 'brand/instagram';
const INK = '#1d1736', PINK = '#ff7aa5', CREAM = '#fff7f5';
const FONT = "'Segoe UI', sans-serif";
const MONO = "Consolas, monospace";

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const svg = (body, w = W, h = H) => Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}">${body}</svg>`);
/** Lines of text, one under the other, starting at baseline y. */
const lines = (list, { x = W / 2, y, size, gap = 1.25, weight = 700, fill = INK, anchor = 'middle', font = FONT, spacing = 0, extra = '' }) =>
  list.map((t, i) => `<text x="${x}" y="${y + i * size * gap}" font-family="${font}" font-weight="${weight}" font-size="${size}" fill="${fill}" text-anchor="${anchor}" letter-spacing="${spacing}" ${extra}>${esc(t)}</text>`).join('');
/** A small spaced-out label, like the site's eyebrows. Written in capitals by the caller, so "iOS" keeps its case. */
const label = (t, y, fill) => lines([t], { y, size: 30, weight: 700, fill, font: MONO, spacing: 5 });
/** The site's wordmark look: white letters, an ink outline and a hard ink shadow. */
const wordmark = (t, y, size) =>
  lines([t], { y: y + size * 0.07, x: W / 2 + size * 0.07, size, weight: 700, fill: INK, extra: `stroke="${INK}" stroke-width="${size * 0.09}" stroke-linejoin="round"` }) +
  lines([t], { y, size, weight: 700, fill: '#fff', extra: `stroke="${INK}" stroke-width="${size * 0.07}" stroke-linejoin="round" paint-order="stroke"` });
const swipe = (fill) => lines(['Swipe →'], { y: H - 60, size: 30, weight: 600, fill, anchor: 'end', x: W - 60 });

/**
 * The game's road (src/game/road.ts) across a scene drawn `scale` times the tile's pixels: coloured from the
 * scene's ground, with the same specks and joints. Its top edge is the line the robot runs on: row 252 of the tile,
 * as GROUND_Y (350 of the game's 450 rows) is. Returns the SVG and that row in slide pixels.
 */
async function road(set, scale, width) {
  const { data } = await sharp(`public/game-assets/Backgrounds/${set}/day/5.webp`).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  // The ground: the commonest opaque colour along row 301, as sampleGround picks it.
  const counts = new Map();
  for (let x = 0, row = Math.round(324 * 0.93); x < 576; x++) {
    const i = (row * 576 + x) * 4;
    if (data[i + 3] < 250) continue;
    const key = (data[i] << 16) | (data[i + 1] << 8) | data[i + 2];
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  const best = [...counts].sort((a, b) => b[1] - a[1])[0]?.[0] ?? 0x37437a;
  const ground = [best >> 16, (best >> 8) & 255, best & 255];
  const mix = (t, to) => `rgb(${ground.map((v, i) => Math.round(v + (to[i] - v) * t)).join(',')})`;
  const W3 = [255, 255, 255], B3 = [0, 0, 0];
  const p = { edge: mix(0.55, W3), top: mix(0.22, W3), lip: mix(0.25, B3), face: mix(0, B3), speck: mix(0.38, W3), joint: mix(0.35, B3) };
  const hash = (n) => {
    let x = Math.imul(n ^ 0x9e3779b9, 0x85ebca6b);
    x ^= x >>> 13; x = Math.imul(x, 0xc2b2ae35); x ^= x >>> 16;
    return (x >>> 0) / 4294967296;
  };
  const u = (324 * scale) / 450; // slide px per game px
  const y = 252 * scale;
  const rect = (x, top, w, h, fill, opacity = 1) => `<rect x="${(x * u).toFixed(1)}" y="${(y + top * u).toFixed(1)}" width="${(w * u).toFixed(1)}" height="${(h * u).toFixed(1)}" fill="${fill}" fill-opacity="${opacity}"/>`;
  let body = rect(0, 0, width / u, 28, p.face) + rect(0, 0, width / u, 12, p.top) + rect(0, 12, width / u, 1, p.lip) + rect(0, 0, width / u, 2, p.edge);
  for (let k = 0; k * 26 < width / u; k++) {
    if (hash(k) < 0.55) {
      const w = 2 + Math.floor(hash(k * 3 + 1) * 5);
      body += rect(k * 26 + Math.floor(hash(k * 7 + 3) * 26), 4 + Math.floor(hash(k * 5 + 2) * 7), w, hash(k * 11 + 4) < 0.7 ? 1 : 2, p.speck, 0.9);
    }
    if (hash(k * 13 + 5) < 0.3) body += rect(k * 26 + Math.floor(hash(k * 17 + 6) * 26), 15, 1, 9, p.joint, 0.8);
  }
  return { svg: `<g shape-rendering="crispEdges">${body}</g>`, top: y };
}

/** One JumpBot scene, day, layer by layer as the game draws it, at 576 x 324. */
async function scene(set, landmarks) {
  const dir = `public/game-assets/Backgrounds/${set}/day`;
  const order = ['1', 'sun', '2', '3', '4', '5'].flatMap((n) => (landmarks.includes(Number(n)) ? [n, `${n}-landmark`] : [n]));
  const layers = await Promise.all(order.map((n) => sharp(`${dir}/${n}.webp`).png().toBuffer()));
  return sharp({ create: { width: 576, height: 324, channels: 4, background: '#000' } })
    .composite(layers.map((input) => ({ input }))).png().toBuffer();
}

const slides = {
  // 1. Who we are.
  async '01-studio'() {
    const head = await sharp('brand/cortaku-robot-head.png').resize(520, 520, { kernel: 'nearest' }).toBuffer();
    const bg = svg(`
      <defs><pattern id="g" width="54" height="54" patternUnits="userSpaceOnUse"><path d="M54 0H0V54" fill="none" stroke="#ffffff" stroke-opacity="0.18" stroke-width="2"/></pattern></defs>
      <rect width="${W}" height="${H}" fill="${PINK}"/><rect width="${W}" height="${H}" fill="url(#g)"/>
      ${label('SOUTHWEST FLORIDA', 150, INK)}
      ${wordmark('Cortaku', 880, 150)}
      ${wordmark('Studios', 1040, 150)}
      ${lines(['Independent games for', 'PC and mobile'], { y: 1150, size: 48, weight: 600 })}
      ${swipe(INK)}`);
    return sharp(bg).composite([{ input: head, left: (W - 520) / 2, top: 200 }]);
  },

  // 2. BrickTrip, in its neon look (it has no screenshots yet).
  async '02-bricktrip'() {
    const colours = ['#ff4fd8', '#40e0ff', '#b4ff4f', '#ffd84d'];
    let bricks = '';
    for (let row = 0; row < 4; row++) {
      for (let col = 0; col < 6; col++) {
        if ((row * 6 + col) % 7 === 3) continue; // a few already broken
        const c = colours[row];
        bricks += `<rect x="${90 + col * 152}" y="${150 + row * 70}" width="136" height="44" rx="10" fill="${c}" fill-opacity="0.18" stroke="${c}" stroke-width="5" filter="url(#glow)"/>`;
      }
    }
    const bg = svg(`
      <defs>
        <radialGradient id="bg" cx="50%" cy="35%" r="75%"><stop offset="0" stop-color="#121c4a"/><stop offset="1" stop-color="#04050f"/></radialGradient>
        <pattern id="grid" width="60" height="60" patternUnits="userSpaceOnUse"><path d="M60 0H0V60" fill="none" stroke="#40e0ff" stroke-opacity="0.08" stroke-width="2"/></pattern>
        <filter id="glow" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="9" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
      </defs>
      <rect width="${W}" height="${H}" fill="url(#bg)"/><rect width="${W}" height="${H}" fill="url(#grid)"/>
      ${bricks}
      <g filter="url(#glow)">
        <text x="${W / 2 - 14}" y="660" font-family="${FONT}" font-weight="700" font-size="150" letter-spacing="10" text-anchor="end" fill="#7fe9ff">BRICK</text>
        <text x="${W / 2 - 4}" y="660" font-family="${FONT}" font-weight="700" font-size="150" letter-spacing="10" text-anchor="start" fill="#ff8fe6">TRIP</text>
        <circle cx="640" cy="800" r="16" fill="#ffffff"/>
        <rect x="420" y="880" width="240" height="22" rx="11" fill="#b9f4ff"/>
      </g>
      ${label('COMING TO iOS AND ANDROID', 1050, '#40e0ff')}
      ${lines(['100 levels.', 'One very strange trip.'], { y: 1140, size: 54, weight: 700, fill: '#ffffff' })}
      ${swipe('#a9b6e8')}`);
    return sharp(bg);
  },

  // 3. Space Waste, from its gameplay.
  async '03-space-waste'() {
    // The full-size screenshot from the Space Waste project, without its score bar, scaled to fill the top and
    // centred so both black holes stay in frame.
    const shot = await sharp(await spaceWasteShot())
      .resize({ height: 880 }).extract({ left: 278, top: 0, width: W, height: 880 }).toBuffer();
    const bg = svg(`<rect width="${W}" height="${H}" fill="#07060f"/>`);
    const text = svg(`
      <defs><linearGradient id="fade" x1="0" y1="0" x2="0" y2="1"><stop offset="0.55" stop-color="#07060f" stop-opacity="0"/><stop offset="1" stop-color="#07060f"/></linearGradient></defs>
      <rect y="0" width="${W}" height="880" fill="url(#fade)"/>
      ${label('COMING TO STEAM', 960, '#9fb4ff')}
      ${lines(['SPACE WASTE'], { y: 1070, size: 104, weight: 700, fill: '#f6c45a', spacing: 6 })}
      ${lines(['Clean up the galaxy,', 'one rock at a time.'], { y: 1160, size: 54, weight: 700, fill: '#ffffff' })}
      ${swipe('#8f93b8')}`);
    return sharp(bg).composite([{ input: shot, left: 0, top: 0 }, { input: text, left: 0, top: 0 }]);
  },

  // 4. JumpBot: Mount Fuji (its peak sits at x 210 of the tile) at three times the game's pixels, with the game's
  // road across it and the robot standing on the road.
  async '04-jumpbot'() {
    const art = await sharp(await scene(1, [2, 3, 4])).resize(1728, 972, { kernel: 'nearest' }).extract({ left: 210 * 3 - 540, top: 0, width: W, height: 972 }).toBuffer();
    const path = await road(1, 3, W);
    const robot = await sharp('public/game-assets/robot-sprite.png').extract({ left: 0, top: 0, width: 320, height: 320 }).resize(240, 240, { kernel: 'nearest' }).toBuffer();
    const bg = svg(`
      <rect width="${W}" height="${H}" fill="${CREAM}"/>
      ${label('JUST FOR FUN', 1040, '#e0457a')}
      ${lines(['JumpBot'], { y: 1125, size: 90, weight: 700 })}
      ${lines(['A tiny robot’s journey of a lifetime.'], { y: 1190, size: 42, weight: 600, fill: '#655e80' })}
      ${lines(['Play it free at cortaku.com'], { y: 1256, size: 38, weight: 700, fill: '#e0457a' })}
      ${swipe('#655e80')}`);
    // The robot's feet are the bottom row of its frame; they rest on the road's top edge, as in the game, in
    // front of the gap between the torii gate and the cherry trees.
    return sharp(bg).composite([
      { input: art, left: 0, top: 0 },
      { input: svg(path.svg, W, 972), left: 0, top: 0 },
      { input: robot, left: 375, top: path.top - 240 },
    ]);
  },

  // 5. Follow along.
  async '05-follow'() {
    const head = await sharp('brand/cortaku-robot-head.png').resize(360, 360, { kernel: 'nearest' }).toBuffer();
    const bg = svg(`
      <defs><pattern id="g" width="54" height="54" patternUnits="userSpaceOnUse"><path d="M54 0H0V54" fill="none" stroke="#ffffff" stroke-opacity="0.18" stroke-width="2"/></pattern></defs>
      <rect width="${W}" height="${H}" fill="${PINK}"/><rect width="${W}" height="${H}" fill="url(#g)"/>
      ${wordmark('Follow along', 650, 120)}
      ${wordmark('as we build them', 800, 96)}
      ${lines(['@cortaku.studios'], { y: 960, size: 56, weight: 700 })}
      ${lines(['www.cortaku.com'], { y: 1040, size: 44, weight: 600 })}`);
    return sharp(bg).composite([{ input: head, left: (W - 360) / 2, top: 160 }]);
  },
};

mkdirSync(OUT, { recursive: true });
for (const [name, build] of Object.entries(slides)) {
  await (await build()).png().toFile(`${OUT}/${name}.png`);
  console.log(`wrote ${OUT}/${name}.png`);
}
