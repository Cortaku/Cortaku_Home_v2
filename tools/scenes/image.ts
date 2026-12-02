// Reads a scene layer (lossless WebP, as Aseprite writes it) into plain RGBA pixels for the art checks.
import sharp from 'sharp';

export type Layer = { width: number; height: number; /** RGBA, 4 bytes a pixel, rows top to bottom. */ data: Uint8Array };

export async function readLayer(path: string): Promise<Layer> {
  const { data, info } = await sharp(path).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  return { width: info.width, height: info.height, data };
}

export const alphaAt = (img: Layer, x: number, y: number) => img.data[(y * img.width + x) * 4 + 3];
export const pixelAt = (img: Layer, x: number, y: number) => {
  const o = (y * img.width + x) * 4;
  return (img.data[o] << 24 | img.data[o + 1] << 16 | img.data[o + 2] << 8 | img.data[o + 3]) >>> 0;
};

/** The box around the opaque pixels as [left, top, right, bottom) or null if there are none. */
export function opaqueBox(img: Layer): [number, number, number, number] | null {
  let l = img.width, t = img.height, r = -1, b = -1;
  for (let y = 0; y < img.height; y++) {
    for (let x = 0; x < img.width; x++) {
      if (!alphaAt(img, x, y)) continue;
      if (x < l) l = x; if (x > r) r = x; if (y < t) t = y; if (y > b) b = y;
    }
  }
  return r < 0 ? null : [l, t, r + 1, b + 1];
}
