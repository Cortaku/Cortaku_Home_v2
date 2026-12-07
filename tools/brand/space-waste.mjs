// The Space Waste gameplay shot used on the studio site and in the Instagram carousel: a 1280 x 720 screenshot from
// that game's own project, without its score bar, and with its passing "WAVE 4" banner covered. Running this file
// writes the site's card image, public/studio/space-waste.webp: node tools/brand/space-waste.mjs
import { pathToFileURL } from 'node:url';
import sharp from 'sharp';

const SHOT = 'C:/_Projects/SpaceWaste/shots/game_seed20261118_tick00240.png';

/**
 * The shot, 1280 x 688: the 32-row score bar cut off the top, and the "WAVE 4" banner (x 540-740, y 272-318 of the
 * full shot) covered by a soft-edged piece of the empty nebula just to its left, so it shows play rather than a
 * caption.
 */
export async function spaceWasteShot() {
  const w = 300, h = 130;
  const mask = await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}">
    <defs><filter id="f" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="7"/></filter></defs>
    <rect width="${w}" height="${h}" fill="#000"/>
    <rect x="22" y="22" width="${w - 44}" height="${h - 44}" fill="#fff" filter="url(#f)"/></svg>`))
    .removeAlpha().extractChannel(0).raw().toBuffer();
  const rgb = await sharp(SHOT).extract({ left: 250, top: 238, width: w, height: h }).removeAlpha().raw().toBuffer();
  const rgba = Buffer.alloc(w * h * 4);
  for (let i = 0; i < w * h; i++) rgba.set([rgb[i * 3], rgb[i * 3 + 1], rgb[i * 3 + 2], mask[i]], i * 4);
  const patch = await sharp(rgba, { raw: { width: w, height: h, channels: 4 } }).png().toBuffer();
  const patched = await sharp(SHOT).composite([{ input: patch, left: 490, top: 230 }]).png().toBuffer();
  return sharp(patched).extract({ left: 0, top: 32, width: 1280, height: 688 }).png().toBuffer();
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  await sharp(await spaceWasteShot()).resize(960).webp({ quality: 82 }).toFile('public/studio/space-waste.webp');
  console.log('wrote public/studio/space-waste.webp');
}
