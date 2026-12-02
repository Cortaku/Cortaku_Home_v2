-- Shared drawing kit for the jump game's scene scripts (tokyo.lua, journey.lua).
--
-- Each scene set is five 576x324 layers for day and for night: layer 1 is the sky, layers 2-5 are
-- transparent and tile horizontally. sun.webp holds the sun (or the moon at night) and is drawn once, never
-- tiled. N-landmark.webp holds the landmarks of layer N: drawn on top of that layer and moving with it, but
-- only once across the screen at a time.
--
-- Everything is drawn from code with a seeded random generator, so a rerun reproduces the same art and a
-- tweak to a palette or a shape is one edit. Loaded with dofile; returns a table of everything below.

local W, H = 576, 324
local pc = app.pixelColor

-- ---------- Colour ----------

local function rgb(h)
  return { tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16) }
end

local function hex(h, a)
  local c = rgb(h)
  return pc.rgba(c[1], c[2], c[3], a or 255)
end

-- Blend two hex colours; t = 0 gives a, t = 1 gives b.
local function mix(a, b, t, alpha)
  local ca, cb = rgb(a), rgb(b)
  return pc.rgba(
    math.floor(ca[1] + (cb[1] - ca[1]) * t),
    math.floor(ca[2] + (cb[2] - ca[2]) * t),
    math.floor(ca[3] + (cb[3] - ca[3]) * t),
    alpha or 255)
end

-- ---------- Random ----------

local seed = 1
local function srand(s) seed = s end
local function rnd()
  seed = (seed * 1103515245 + 12345) % 2147483648
  return seed / 2147483648
end
local function ri(a, b) return a + math.floor(rnd() * (b - a + 1)) end

-- ---------- Drawing ----------
-- x wraps around the image, so anything drawn across the right edge continues on the left and the layer tiles.

local function px(img, x, y, c)
  x = math.floor(x) % W
  y = math.floor(y)
  if y >= 0 and y < H then img:drawPixel(x, y, c) end
end

local function rect(img, x, y, w, h, c)
  x = math.floor(x); y = math.floor(y); w = math.floor(w); h = math.floor(h)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do px(img, xx, yy, c) end
  end
end

local function disc(img, cx, cy, r, c)
  r = math.floor(r)
  for yy = -r, r do
    for xx = -r, r do
      if xx * xx + yy * yy <= r * r then px(img, cx + xx, cy + yy, c) end
    end
  end
end

local function ground(img, y, c) rect(img, 0, y, W, H - y, c) end

local function layer() return Image(W, H, ColorMode.RGB) end

-- ---------- Sky ----------

local BAYER = { { 0, 8, 2, 10 }, { 12, 4, 14, 6 }, { 3, 11, 1, 9 }, { 15, 7, 13, 5 } }

-- A banded gradient with ordered dithering between the bands.
local function sky(top, bottom, bands)
  local img = layer()
  local a, b = rgb(top), rgb(bottom)
  for y = 0, H - 1 do
    local t = y / (H - 1) * bands
    local band = math.floor(t)
    local frac = t - band
    for x = 0, W - 1 do
      local n = band
      if frac > (BAYER[y % 4 + 1][x % 4 + 1] + 0.5) / 16 then n = n + 1 end
      local k = math.min(n, bands) / bands
      img:drawPixel(x, y, pc.rgba(
        math.floor(a[1] + (b[1] - a[1]) * k),
        math.floor(a[2] + (b[2] - a[2]) * k),
        math.floor(a[3] + (b[3] - a[3]) * k), 255))
    end
  end
  return img
end

local function stars(img, count)
  for _ = 1, count do
    local x, y, bright = ri(0, W - 1), ri(0, 190), rnd()
    px(img, x, y, pc.rgba(255, 255, 255, bright < 0.2 and 255 or 150))
    if bright < 0.06 then
      px(img, x - 1, y, pc.rgba(255, 255, 255, 110)); px(img, x + 1, y, pc.rgba(255, 255, 255, 110))
      px(img, x, y - 1, pc.rgba(255, 255, 255, 110)); px(img, x, y + 1, pc.rgba(255, 255, 255, 110))
    end
  end
end

local function sun(img, cx, cy, r, core, halo)
  disc(img, cx, cy, r + 5, hex(halo, 60))
  disc(img, cx, cy, r + 2, hex(halo, 110))
  disc(img, cx, cy, r, hex(core))
end

local function moon(img, cx, cy, r)
  disc(img, cx, cy, r + 3, pc.rgba(255, 255, 255, 35))
  disc(img, cx, cy, r, hex('#f4f1dc'))
  disc(img, cx - 4, cy - 3, 2, hex('#d9d5bd'))
  disc(img, cx + 4, cy + 4, 3, hex('#d9d5bd'))
  disc(img, cx + 5, cy - 6, 1, hex('#d9d5bd'))
end

-- ---------- Land ----------

-- Rolling hills. k1 and k2 are whole numbers of waves across the image, which keeps the edges matching.
-- Returns the surface, a function giving the top row of the hill at any x, so things can stand on it.
local function hills(img, base, amp, c, phase, k1, k2)
  local function surface(x)
    local a = 2 * math.pi * (math.floor(x) % W) / W
    return math.floor(base - amp * (0.6 * math.sin(k1 * a + phase) + 0.4 * math.sin(k2 * a + phase * 1.7)))
  end
  for x = 0, W - 1 do
    local y = surface(x)
    rect(img, x, y, 1, H - y, c)
  end
  return surface
end

-- The base for something standing on `surface` between x0 and x1: one row into the lowest point under it,
-- so no part hangs over a dip. Objects fill the rows above their base.
local function footing(surface, x0, x1)
  local low = surface(x0)
  for x = math.floor(x0) + 1, math.floor(x1) do low = math.max(low, surface(x)) end
  return low + 1
end

local function fuji(img, cx, peak, base, halfWidth, c, snow)
  for dx = -halfWidth, halfWidth do
    local t = 1 - math.abs(dx) / halfWidth
    local y = math.max(math.floor(base - (base - peak) * 1.06 * t ^ 1.7), peak)
    rect(img, cx + dx, y, 1, H - y, c)
    -- A jagged snow line.
    local snowLine = peak + math.floor((base - peak) * 0.26 + 5 * math.sin(dx * 0.45) + 4 * math.sin(dx * 0.19 + 1))
    if y < snowLine then rect(img, cx + dx, y, 1, snowLine - y, snow) end
  end
end

-- ---------- City ----------

-- Windows stop at this height so the strip the robot and obstacles run along stays calm and readable.
local WINDOW_FLOOR = 228

local function building(img, x, top, w, base, c, win, litChance)
  rect(img, x, top, w, base - top, c)
  for wy = top + 3, math.min(base - 5, WINDOW_FLOOR), 5 do
    for wx = x + 2, x + w - 4, 4 do
      if rnd() < litChance then rect(img, wx, wy, 2, 3, win) end
    end
  end
end

-- A row of buildings across the whole image, with the odd antenna or water tank on the roofs.
local function skyline(img, minTop, maxTop, minW, maxW, base, c, win, litChance)
  local x = 0
  while x < W do
    local w, top = ri(minW, maxW), ri(minTop, maxTop)
    building(img, x, top, w, base, c, win, litChance)
    local extra = rnd()
    if extra < 0.3 then
      rect(img, x + w // 2, top - ri(5, 11), 1, 11, c)
    elseif extra < 0.5 then
      rect(img, x + 2, top - 4, math.min(7, w - 4), 4, c)
    end
    x = x + w + ri(0, 3)
  end
end

local function pole(img, x, base, h, c)
  rect(img, x, base - h, 2, h, c)
  rect(img, x - 5, base - h + 3, 12, 1, c)
  rect(img, x - 3, base - h + 8, 8, 1, c)
  rect(img, x - 5, base - h + 1, 1, 2, c)
  rect(img, x + 6, base - h + 1, 1, 2, c)
end

-- A sagging cable between two points.
local function wire(img, x1, y1, x2, y2, sag, c)
  for x = x1, x2 do
    local t = (x - x1) / (x2 - x1)
    px(img, x, y1 + (y2 - y1) * t + sag * 4 * t * (1 - t) + 0.5, c)
  end
end

-- A cherry tree centred on x: a trunk flaring at the root, two boughs reaching up into the crown, and a crown
-- built around the trunk top. Lobes come in mirrored pairs (with a little jitter) and the middle lobe overlaps
-- the trunk, so the blossom never floats or leans off its trunk.
local function blossomTree(img, x, base, s, trunk, leaf, light)
  local top = base - 21 * s
  rect(img, x - 1, top, 3, base - top, trunk)
  rect(img, x - 2, base - 3, 5, 3, trunk)
  rect(img, x - 3, base - 1, 7, 1, trunk)
  -- Boughs: a diagonal each way from the upper trunk, ending inside the side lobes.
  for i = 0, 3 * s do
    local y = top + 4 * s - math.floor(i * 0.7)
    rect(img, x - 1 - i, y, 1, 2, trunk)
    rect(img, x + 1 + i, y - s, 1, 2, trunk)
  end
  local cy = top - 3 * s
  disc(img, x, cy, 6 * s, leaf)
  for _ = 1, 2 do
    local dx, dy = ri(6, 9) * s, ri(-1, 2) * s
    disc(img, x - dx, cy + dy + ri(-1, 1), 4 * s + ri(0, 2), leaf)
    disc(img, x + dx, cy + dy + ri(-1, 1), 4 * s + ri(0, 2), leaf)
  end
  local ux = ri(2, 4) * s
  disc(img, x - ux, cy - 5 * s, 4 * s, leaf)
  disc(img, x + ux, cy - 5 * s - ri(0, 1) * s, 4 * s, leaf)
  for _ = 1, 3 do
    local dx, dy = ri(2, 7) * s, ri(-6, 1) * s
    disc(img, x - dx, cy + dy, 1.5 * s, light)
    disc(img, x + ri(2, 7) * s, cy + ri(-6, 1) * s, 1.5 * s, light)
  end
end

local function pine(img, x, base, h, c)
  rect(img, x, base - h * 0.3, 2, h * 0.3, c)
  for tier = 0, 2 do
    local top = base - h + tier * h * 0.22
    local rows = math.floor(h * 0.34)
    for r = 0, rows - 1 do
      local half = math.floor(1 + r * (0.5 + tier * 0.12))
      rect(img, x + 1 - half, top + r, half * 2, 1, c)
    end
  end
end

local function house(img, x, base, w, h, wall, roof, win)
  rect(img, x, base - h, w, h, wall)
  for i = 0, 5 do rect(img, x - 3 + i, base - h - 1 - i, w + 6 - 2 * i, 1, roof) end
  rect(img, x + 3, base - h + 4, 3, 3, win)
  if w > 18 then rect(img, x + w - 7, base - h + 4, 3, 3, win) end
end

-- ---------- Palettes ----------
-- The sun and moon get an image of their own (sun.webp), drawn once between the sky and layer 2: the sky is
-- stretched to fit and layer 2 tiles, so either would warp the sun or repeat it on a wide screen.
-- Palettes are sky top and bottom, then silhouette colours from the farthest layer (2) to the nearest (5).

local function palette(time, day, night)
  return time == 'day' and day or night
end

-- ---------- Output ----------

-- A landmark marked `behind` sits behind everything else in its layer (hills, stalks, masts): clear
-- whatever of it the layer covers, since the landmark image is drawn on top of the layer.
local function tuckBehind(mark, img)
  local clear = pc.rgba(0, 0, 0, 0)
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      if pc.rgbaA(img:getPixel(x, y)) > 0 then mark:drawPixel(x, y, clear) end
    end
  end
end

-- Draws every scene in `scenes` (set number -> function(time) returning its layers) for day and night and
-- saves them under the global SCENE_OUT_DIR (public/game-assets/Backgrounds).
local function write(scenes)
  local OUT = SCENE_OUT_DIR
  local written = 0
  for set, build in pairs(scenes) do
    for _, time in ipairs({ 'day', 'night' }) do
      local layers = build(time)
      for i, img in ipairs(layers) do
        img:saveAs(OUT .. '/' .. set .. '/' .. time .. '/' .. i .. '.webp')
        written = written + 1
      end
      layers.sun:saveAs(OUT .. '/' .. set .. '/' .. time .. '/sun.webp')
      written = written + 1
      for n, mark in pairs(layers.marks or {}) do
        if layers.behind and layers.behind[n] then tuckBehind(mark, layers[n]) end
        mark:saveAs(OUT .. '/' .. set .. '/' .. time .. '/' .. n .. '-landmark.webp')
        written = written + 1
      end
    end
  end
  print('wrote ' .. written .. ' layers to ' .. OUT)
end

return {
  W = W,
  H = H,
  pc = pc,
  rgb = rgb,
  hex = hex,
  mix = mix,
  srand = srand,
  rnd = rnd,
  ri = ri,
  px = px,
  rect = rect,
  disc = disc,
  ground = ground,
  layer = layer,
  sky = sky,
  stars = stars,
  sun = sun,
  moon = moon,
  hills = hills,
  footing = footing,
  fuji = fuji,
  WINDOW_FLOOR = WINDOW_FLOOR,
  building = building,
  skyline = skyline,
  pole = pole,
  wire = wire,
  blossomTree = blossomTree,
  pine = pine,
  house = house,
  palette = palette,
  write = write,
}
