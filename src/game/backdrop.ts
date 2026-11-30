// The homepage hero's moving scene, drawn into one canvas.
//
// It used to be about twenty stacked, screen-sized CSS layers (day and night, each with sky, sun, four drifting
// layers and their landmarks). Phones draw layers that big in tiles and can't keep up: on a theme switch or a
// scroll back up, blocks of the scene (and the text over it) went missing for a moment. One canvas the size of
// the screen holds the same picture in a few megabytes and is always fully drawn.
//
// The motion matches what the CSS did: layer N drifts one tile every SECONDS[N] and leans DEPTH[N] px with the
// pointer; the sun stays put; each landmark crosses the screen once per pass of whole tiles (so it comes back on
// the same patch of hill) instead of repeating with its layer.
import { loadScene, type DayTime, type Scene } from './assets';
import type { RoadPalette } from './road';
import { LANDMARK_FOCUS, LANDMARK_SPOTS, SUN_X } from '../lib/site';
import { watchPixelRatio } from '../lib/pixel-ratio';

/** Per layer, sky first: seconds to drift one tile (0 = still), and px of lean at full pointer offset. */
const SECONDS = [0, 240, 120, 60, 36];
const DEPTH = [0, 4, 8, 14, 22];
const SUN_DEPTH = 2;
/** The scene reaches this far past each side, so leaning never shows an edge. */
const BLEED = 32;
const NIGHT_FADE_SECONDS = 0.8;
const SCENE_FADE_SECONDS = 0.5;
/** How quickly the lean catches up with the pointer (time constant). */
const LEAN_SECONDS = 0.15;
const MAX_DPR = 2;

type Pair = { set: number; day: Scene; night: Scene };
type Box = { left: number; right: number; top: number; bottom: number };

/**
 * Where on a portrait screen the sun (or moon) goes, as fractions of the scene's width and height: up in the left
 * corner under the header, clear of the title (which starts at 15% of the height, see .hero-copy) and of the
 * lantern hanging on the right.
 */
const PORTRAIT_SUN = { x: 0.16, y: 0.095 };

/** The middle and radius (with its halo) of the sun in each sun image, in image pixels; found once per image. */
type SunDisc = { x: number; y: number; r: number };
const sunCentres = new WeakMap<HTMLImageElement, SunDisc>();
function sunCentre(img: HTMLImageElement): SunDisc {
  const known = sunCentres.get(img);
  if (known) return known;
  const w = img.naturalWidth, h = img.naturalHeight;
  const canvas = document.createElement('canvas');
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext('2d', { willReadFrequently: true });
  let centre = { x: w / 2, y: h / 2, r: 20 };
  if (ctx) {
    ctx.drawImage(img, 0, 0);
    const { data } = ctx.getImageData(0, 0, w, h);
    let x0 = w, y0 = h, x1 = -1, y1 = -1;
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        if (data[(y * w + x) * 4 + 3] > 200) {
          if (x < x0) x0 = x;
          if (x > x1) x1 = x;
          if (y < y0) y0 = y;
          if (y > y1) y1 = y;
        }
      }
    }
    if (x1 >= 0) centre = { x: (x0 + x1) / 2, y: (y0 + y1) / 2, r: Math.max(x1 - x0, y1 - y0) / 2 + 6 };
  }
  sunCentres.set(img, centre);
  return centre;
}

const smooth = (t: number) => t * t * (3 - 2 * t);
/** Remainder that is never negative. */
const mod = (a: number, n: number) => ((a % n) + n) % n;

export class Backdrop {
  private readonly ctx: CanvasRenderingContext2D;
  private readonly reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  private width = 0;
  private height = 0;
  private dpr = 1;

  /** Seconds of drift so far; stands still while the scene is off screen or paused. */
  private time = 0;
  private last = 0;
  private raf = 0;

  private lean = 0;
  private leanTarget = 0;
  /** 0 is day, 1 is night; eases toward nightTarget when the theme changes. */
  private night: number;
  private nightTarget: number;

  /**
   * The scenes on screen, oldest first: the first is drawn solid, each later one fades in over those below
   * (fade 0 to 1). Switching again mid-fade just adds another, so nothing on screen jumps. `shift` is how far
   * along its drift each layer starts, in tiles (see shiftsFor).
   */
  private scenes: { pair: Pair; fade: number; shift: number[] }[] = [];
  private sceneToken = 0;

  /** What the scene should keep its sun and far landmark out from behind (the title), in canvas px. */
  private clear: Box | null = null;

  private onScreen = true;
  private readonly resizer: ResizeObserver;
  private readonly stopPixelRatio: () => void;
  private readonly visibility: IntersectionObserver;
  private readonly htmlWatcher: MutationObserver;

  /**
   * `onScene` hears each scene set and its road colours as it starts to show, so the road (CSS) can change
   * with the scene rather than ahead of it. `keepClear` gives the page box (the title) the sun and the far
   * landmark shouldn't open behind.
   */
  constructor(
    private readonly canvas: HTMLCanvasElement,
    private readonly onScene?: (road: Record<DayTime, RoadPalette>, set: number) => void,
    private readonly keepClear?: () => DOMRect | null,
  ) {
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('Canvas 2D is not available');
    this.ctx = ctx;
    this.night = this.nightTarget = this.isDark() ? 1 : 0;

    this.resizer = new ResizeObserver(() => this.resize());
    this.resizer.observe(canvas);
    this.stopPixelRatio = watchPixelRatio(() => this.resize());
    this.visibility = new IntersectionObserver(([entry]) => {
      this.onScreen = entry.isIntersecting;
      // The road (CSS) pauses with the scene.
      canvas.parentElement?.classList.toggle('is-offscreen', !this.onScreen);
      this.wake();
    });
    this.visibility.observe(canvas);
    this.htmlWatcher = new MutationObserver(() => this.onHtmlChange());
    this.htmlWatcher.observe(document.documentElement, { attributes: true, attributeFilter: ['class', 'data-arcade-open'] });
    document.addEventListener('visibilitychange', this.wake);
    if (!this.reduced) window.addEventListener('pointermove', this.onPointer, { passive: true });
    this.resize();
  }

  destroy() {
    cancelAnimationFrame(this.raf);
    this.raf = 0;
    this.sceneToken += 1;
    this.resizer.disconnect();
    this.stopPixelRatio();
    this.visibility.disconnect();
    this.htmlWatcher.disconnect();
    document.removeEventListener('visibilitychange', this.wake);
    window.removeEventListener('pointermove', this.onPointer);
  }

  /** Switch to scene set `set`, fading over once both its day and night art have loaded. */
  setScene(set: number) {
    const token = ++this.sceneToken;
    Promise.all([loadScene(set, 'day'), loadScene(set, 'night')])
      .then(([day, night]) => {
        if (token !== this.sceneToken) return;
        const pair = { set, day, night };
        // The title may have reflowed since the last resize (web fonts arriving).
        this.measureClear();
        const shift = this.shiftsFor(set);
        if (this.scenes.length && !this.reduced) {
          // No cap needed: each one is solid within SCENE_FADE_SECONDS, which drops everything under it.
          this.scenes.push({ pair, fade: 0, shift });
        } else {
          this.scenes = [{ pair, fade: 1, shift }];
        }
        this.onScene?.({ day: day.road, night: night.road }, set);
        this.draw();
        this.wake();
      })
      .catch(() => {});
  }

  private isDark() {
    return document.documentElement.classList.contains('dark');
  }

  private shouldRun() {
    if (!this.onScreen || document.hidden || document.documentElement.hasAttribute('data-arcade-open')) return false;
    return !this.reduced;
  }

  private onHtmlChange() {
    const target = this.isDark() ? 1 : 0;
    if (target !== this.nightTarget) {
      this.nightTarget = target;
      // Off screen or still: no one sees a fade, so just switch.
      if (!this.shouldRun()) {
        this.night = target;
        this.draw();
      }
    }
    this.wake();
  }

  private readonly onPointer = (e: PointerEvent) => {
    this.leanTarget = (e.clientX / window.innerWidth - 0.5) * -1;
  };

  private readonly wake = () => {
    if (this.raf || !this.shouldRun()) return;
    this.last = performance.now();
    this.raf = requestAnimationFrame(this.frame);
  };

  private readonly frame = (now: number) => {
    this.raf = 0;
    if (!this.shouldRun()) return;
    // A frame's timestamp can be a little before the performance.now() taken in wake().
    const dt = Math.max(0, Math.min(0.1, (now - this.last) / 1000));
    this.last = now;

    this.time += dt;
    this.lean += (this.leanTarget - this.lean) * (1 - Math.exp(-dt / LEAN_SECONDS));
    if (this.night !== this.nightTarget) {
      const step = dt / NIGHT_FADE_SECONDS;
      this.night = this.nightTarget > this.night ? Math.min(1, this.night + step) : Math.max(0, this.night - step);
    }
    for (let i = 1; i < this.scenes.length; i++) {
      const scene = this.scenes[i];
      scene.fade = Math.min(1, scene.fade + dt / SCENE_FADE_SECONDS);
      // Fully faded in: everything below it is covered.
      if (scene.fade >= 1) {
        this.scenes.splice(0, i);
        i = 0;
      }
    }

    this.draw();
    this.raf = requestAnimationFrame(this.frame);
  };

  private resize() {
    const width = this.canvas.clientWidth;
    const height = this.canvas.clientHeight;
    if (width < 1 || height < 1) return;
    const oldTile = (this.height * 16) / 9;
    const oldPass = this.width ? this.passTiles(oldTile) : 0;
    this.width = width;
    this.height = height;
    this.dpr = Math.min(window.devicePixelRatio || 1, MAX_DPR);
    this.canvas.width = Math.round(width * this.dpr);
    this.canvas.height = Math.round(height * this.dpr);
    this.measureClear();
    // The head starts depend on the screen's size and the title's place on it, so they're checked again, but a
    // layer only jumps if its landmark would now be out of view or behind the title.
    for (const shown of this.scenes) {
      if (oldPass) this.keepMarksPut(shown, oldTile, oldPass);
      shown.shift = this.shiftsFor(shown.pair.set, shown.shift);
    }
    // Resizing wipes the canvas.
    this.draw();
  }

  /**
   * After a resize that changes the tiles per landmark pass, the same head start would put a landmark in a
   * different tile (markX counts its turns modulo the pass). So each landmark layer moves on by whole tiles,
   * which leaves its ground where it was, until its landmark is back where it was on the old screen.
   */
  private keepMarksPut(shown: { pair: Pair; shift: number[] }, oldTile: number, oldPass: number) {
    const tile = (this.height * 16) / 9;
    const passTiles = this.passTiles(tile);
    if (passTiles === oldPass) return;
    for (const layer of Object.keys(LANDMARK_FOCUS[shown.pair.set] ?? {})) {
      const i = Number(layer) - 1;
      const turns = this.time / SECONDS[i] + shown.shift[i];
      // Where it was, scaled to the new tile size (everything scales with the screen's height).
      const was = ((this.markX(turns, oldTile, oldPass) + BLEED) / oldTile) * tile - BLEED;
      // One more turn moves the landmark one tile to the left.
      shown.shift[i] += Math.round((this.markX(turns, tile, passTiles) - was) / tile);
    }
  }

  private measureClear() {
    const box = this.keepClear?.();
    if (!box) {
      this.clear = null;
      return;
    }
    const at = this.canvas.getBoundingClientRect();
    this.clear = { left: box.left - at.left, right: box.right - at.left, top: box.top - at.top, bottom: box.bottom - at.top };
  }

  /**
   * On a landscape screen, where the far landmark should open instead if `x` would put it, or any other
   * landmark on its layer (`others`: px from it), behind the title: the middle of a space beside the title
   * that keeps them all clear, the wider space first. Null if they're clear already, or there's no room.
   */
  private besideTitle(x: number, others: number[]): number | null {
    const { clear, width, height } = this;
    if (!clear || width <= height) return null;
    const margin = width * 0.04;
    const behind = (at: number) => at > clear.left - margin && at < clear.right + margin;
    const allClear = (at: number) => !behind(at) && others.every((d) => !behind(at + d));
    if (allClear(x)) return null;
    const leftGap = clear.left;
    const rightGap = width - clear.right;
    const sides = [
      { gap: leftGap, at: leftGap / 2 },
      { gap: rightGap, at: clear.right + rightGap / 2 },
    ]
      .filter((side) => side.gap >= width * 0.18)
      .sort((a, b) => b.gap - a.gap);
    if (!sides.length) return null;
    return (sides.find((side) => allClear(side.at)) ?? sides[0]).at;
  }

  /** Round to a whole canvas pixel so pixel art doesn't shimmer. */
  private snap(value: number) {
    return Math.round(value * this.dpr) / this.dpr;
  }

  private draw() {
    const { ctx, width, height } = this;
    if (!width) return;
    ctx.setTransform(this.dpr, 0, 0, this.dpr, 0, 0);
    ctx.globalAlpha = 1;
    ctx.imageSmoothingEnabled = false;
    ctx.clearRect(0, 0, width, height);
    // Until the art loads, the .scene gradient shows through.
    this.scenes.forEach(({ pair, fade, shift }, i) => this.drawPair(pair, shift, i === 0 ? 1 : smooth(fade)));
    ctx.globalAlpha = 1;
  }

  /** Day, then night over it as far as the theme fade has got. */
  private drawPair(pair: Pair, shift: number[], alpha: number) {
    const night = smooth(this.night);
    if (night < 1) this.drawStack(pair, shift, 'day', alpha);
    if (night > 0) this.drawStack(pair, shift, 'night', alpha * night);
  }

  /**
   * Whole tiles between one showing of a landmark and the next. Wider than a tile, the screen gets enough to
   * clear it plus one, so there is only ever one of each in view. Narrower, a landmark comes round with every
   * tile: the screen is too narrow to show two, and it would otherwise be away most of the time.
   */
  private passTiles(tile: number) {
    const span = this.width + BLEED * 2;
    return span > tile ? Math.ceil(span / tile) + 1 : 1;
  }

  /** Left edge of a landmark image whose layer has drifted `turns` tiles. */
  private markX(turns: number, tile: number, passTiles: number) {
    return -BLEED + tile * (passTiles - 1) - mod(turns + passTiles - 1, passTiles) * tile;
  }

  /**
   * A head start for each layer of scene `set`, in tiles. On a screen narrower than a tile (a phone, a tall
   * window) a landmark can sit off the right edge, minutes of drift away, or never arrive with reduced motion.
   * A layer whose landmark would open out of view starts drifted far enough to show it instead; the layer
   * moves with its landmark, so the landmark stays on its patch of ground. On a landscape screen the far
   * landmark (Fuji, the towers) also never opens hidden behind the title: it starts beside it. With `current`
   * (the head starts the scene already has), a layer whose landmark is fine where it is keeps its own.
   */
  private shiftsFor(set: number, current?: number[]): number[] {
    const shifts = current ? [...current] : SECONDS.map(() => 0);
    const { width, height } = this;
    if (!width) return shifts;
    const tile = (height * 16) / 9;
    const passTiles = this.passTiles(tile);
    for (const [layer, focus] of Object.entries(LANDMARK_FOCUS[set] ?? {})) {
      const i = Number(layer) - 1;
      const at = (focus / 576) * tile;
      const drifted = this.time / SECONDS[i];
      const turns = drifted + (current?.[i] ?? 0);
      let now = this.markX(turns, tile, passTiles) + at;
      if (now < 0) now += tile * passTiles;
      // Deeper layers further right, so two landmarks don't open stacked on each other.
      let target = now > width * 0.12 && now < width * 0.88 ? null : width * (0.85 - 0.1 * i);
      if (i === 1) {
        const others = (LANDMARK_SPOTS[set]?.[Number(layer)] ?? []).slice(1).map((spot) => ((spot - focus) / 576) * tile);
        target = this.besideTitle(target ?? now, others) ?? target;
      }
      if (target === null) continue;
      shifts[i] = (-BLEED - (target - at)) / tile - drifted;
    }
    return shifts;
  }

  private drawStack(pair: Pair, shift: number[], time: DayTime, alpha: number) {
    const { ctx, width, height } = this;
    const scene = pair[time];
    const tile = (height * 16) / 9;
    const left = -BLEED;
    const span = width + BLEED * 2;
    ctx.globalAlpha = alpha;

    // The sky, stretched across.
    ctx.drawImage(scene.layers[0], left, 0, span, height);

    // The sun, once, at the same fraction of the screen as of its tile. On a portrait screen that would put it
    // behind the title, so there it moves up into the corner instead.
    if (width < height) {
      const centre = sunCentre(scene.sun);
      const scale = height / scene.sun.naturalHeight;
      const x = width * PORTRAIT_SUN.x - centre.x * scale + this.lean * SUN_DEPTH;
      const y = height * PORTRAIT_SUN.y - centre.y * scale;
      ctx.drawImage(scene.sun, this.snap(x), this.snap(y), tile, height);
    } else {
      let sunX = left + (span - tile) * (SUN_X[pair.set] ?? 0.5);
      // If that would put it behind (or touching) the title, slide it out to the nearer side.
      const clear = this.clear;
      if (clear) {
        const disc = sunCentre(scene.sun);
        const scale = height / scene.sun.naturalHeight;
        const cx = sunX + disc.x * scale, cy = disc.y * scale, r = disc.r * scale;
        const margin = width * 0.03;
        if (cx + r > clear.left - margin && cx - r < clear.right + margin && cy + r > clear.top - margin && cy - r < clear.bottom + margin) {
          const toRight = cx >= (clear.left + clear.right) / 2;
          const moved = toRight ? clear.right + margin + r : clear.left - margin - r;
          if (moved - r >= 0 && moved + r <= width) sunX += moved - cx;
        }
      }
      ctx.drawImage(scene.sun, this.snap(sunX + this.lean * SUN_DEPTH), 0, tile, height);
    }

    const passTiles = this.passTiles(tile);

    for (let i = 1; i < scene.layers.length; i++) {
      const seconds = SECONDS[i];
      const lean = this.lean * DEPTH[i];
      const turns = this.time / seconds + shift[i];
      const drift = mod(turns, 1) * tile;
      for (let x = left - drift + lean; x < width; x += tile) {
        const x0 = this.snap(x);
        ctx.drawImage(scene.layers[i], x0, 0, this.snap(x + tile) - x0, height);
      }

      const mark = scene.marks[i];
      if (mark) {
        for (let x = this.markX(turns, tile, passTiles) + lean; x < width; x += tile * passTiles) {
          if (x + tile <= 0) continue;
          const x0 = this.snap(x);
          ctx.drawImage(mark, x0, 0, this.snap(x + tile) - x0, height);
        }
      }
    }
  }
}
