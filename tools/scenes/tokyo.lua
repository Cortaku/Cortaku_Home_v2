-- Generates the Japan scene sets for the jump game: 1 Mount Fuji, 2 neon city, 3 Osaka, 4 bamboo forest.
--
-- Run inside Aseprite (File > Scripts, or `aseprite -b --script`) after setting the global SCENE_OUT_DIR to
-- public/game-assets/Backgrounds. The layer format and the shared shapes are in kit.lua, next to this file.

local K = dofile(debug.getinfo(1, 'S').source:sub(2):match('^(.*)[/\\]') .. '/kit.lua')
local W, H, pc, rgb, hex, mix, srand, rnd, ri, px, rect, disc, ground, layer, sky
  = K.W, K.H, K.pc, K.rgb, K.hex, K.mix, K.srand, K.rnd, K.ri, K.px, K.rect, K.disc, K.ground, K.layer, K.sky
local stars, sun, moon, hills, footing, fuji, WINDOW_FLOOR, building, skyline, pole, wire, blossomTree, pine, house, palette
  = K.stars, K.sun, K.moon, K.hills, K.footing, K.fuji, K.WINDOW_FLOOR, K.building, K.skyline, K.pole, K.wire, K.blossomTree, K.pine, K.house, K.palette

-- ---------- City ----------

-- The red-and-white lattice tower.
local function tokyoTower(img, cx, base, h, red, white)
  for i = 0, h - 1 do
    local t = i / h
    local y = base - h + i
    local c = (math.floor(t * 7) % 2 == 0) and red or white
    if t < 0.14 then
      px(img, cx, y, c)
    else
      local hw = math.floor(1 + h * 0.2 * ((t - 0.14) / 0.86) ^ 2)
      for dx = -hw, hw do
        if math.abs(dx) >= hw - 1 or (i + dx) % 4 == 0 or (i - dx) % 4 == 0 then px(img, cx + dx, y, c) end
      end
    end
  end
  rect(img, cx - 3, base - h * 0.74, 7, 3, white)
  rect(img, cx - h * 0.06 - 2, base - h * 0.5, h * 0.12 + 5, 4, white)
end

-- The tall broadcasting needle with its two observation pods.
local function skytree(img, cx, base, h, c, light)
  rect(img, cx, base - h, 1, h * 0.2, c)
  rect(img, cx - 1, base - h * 0.8, 3, h * 0.8, c)
  rect(img, cx - 2, base - h * 0.45, 5, h * 0.45, c)
  rect(img, cx - 4, base - h * 0.72, 9, 5, c)
  rect(img, cx - 3, base - h * 0.63, 7, 4, c)
  rect(img, cx - 4, base - h * 0.72 + 2, 9, 1, light)
  rect(img, cx - 3, base - h * 0.63 + 1, 7, 1, light)
end

-- A vertical shop sign filled with blocky made-up characters.
local function sign(img, x, y, w, h, frame, ink, glow)
  if glow then rect(img, x - 1, y - 1, w + 2, h + 2, glow) end
  rect(img, x, y, w, h, frame)
  local cell = w - 2
  local gy = y + 1
  while gy + cell <= y + h - 1 do
    for cy = 0, cell - 1 do
      for cx = 0, cell - 1 do
        if rnd() < 0.55 then px(img, x + 1 + cx, gy + cy, ink) end
      end
    end
    gy = gy + cell + 1
  end
end

-- ---------- Tradition ----------

local function pagoda(img, cx, base, tiers, c)
  local y = base
  for i = 1, tiers do
    local bodyW = 10 + (tiers - i) * 5
    rect(img, cx - bodyW / 2, y - 9, bodyW, 9, c)
    y = y - 9
    local roofW = bodyW + 14
    local left = math.floor(cx - roofW / 2)
    rect(img, left, y - 2, roofW, 2, c)
    rect(img, left + 3, y - 4, roofW - 6, 2, c)
    rect(img, left + 7, y - 6, roofW - 14, 2, c)
    -- Upturned eaves.
    px(img, left - 1, y - 3, c); px(img, left - 2, y - 4, c)
    px(img, left + roofW, y - 3, c); px(img, left + roofW + 1, y - 4, c)
    y = y - 6
  end
  rect(img, cx, y - 12, 1, 12, c)
  rect(img, cx - 1, y - 8, 3, 1, c)
  rect(img, cx - 1, y - 5, 3, 1, c)
end

local function torii(img, cx, base, s, c)
  local hw, h, t = math.floor(10 * s), math.floor(26 * s), math.max(2, math.floor(2 * s))
  rect(img, cx - hw, base - h, t, h, c)
  rect(img, cx + hw - t, base - h, t, h, c)
  local beamL, beamW = cx - hw - math.floor(5 * s), 2 * hw + math.floor(10 * s)
  rect(img, beamL, base - h - t, beamW, t, c)
  px(img, beamL - 1, base - h - t - 1, c); px(img, beamL, base - h - t - 1, c)
  px(img, beamL + beamW - 1, base - h - t - 1, c); px(img, beamL + beamW, base - h - t - 1, c)
  rect(img, cx - hw - math.floor(2 * s), base - h + math.floor(5 * s), 2 * hw + math.floor(4 * s), t, c)
end

local function stoneLantern(img, x, base, c, lit)
  rect(img, x - 2, base - 3, 5, 3, c)
  rect(img, x - 1, base - 9, 3, 6, c)
  rect(img, x - 3, base - 14, 7, 5, c)
  rect(img, x - 1, base - 13, 3, 3, lit)
  rect(img, x - 4, base - 16, 9, 2, c)
  rect(img, x - 1, base - 18, 3, 2, c)
end

-- ---------- Osaka ----------

-- Osaka Castle: the keep on its great curved wall of fitted stone. Five storeys of white wall, each under a
-- flared green roof edged in gold, with a gabled front on the middle storeys and golden fish on the ridge.
local function osakaCastle(img, cx, base, stone, joint, wall, roof, gold, win)
  -- The stone base, its sides curving in as they rise.
  local baseH, foot, top = 36, 74, 54
  for i = 0, baseH - 1 do
    local t = i / (baseH - 1)
    local hw = math.floor(top + (foot - top) * t ^ 2.2)
    local y = base - baseH + i
    rect(img, cx - hw, y, 2 * hw + 1, 1, stone)
    if i % 5 == 4 then rect(img, cx - hw + 1, y, 2 * hw - 1, 1, joint) end
  end
  for i = 0, baseH - 1, 5 do
    local y = base - baseH + i
    local hw = math.floor(top + (foot - top) * (i / (baseH - 1)) ^ 2.2)
    for x = cx - hw + 3 + (i // 5 % 2) * 6, cx + hw - 3, 12 do rect(img, x, y, 1, 4, joint) end
  end
  -- The storeys, narrowing as they go up.
  local y = base - baseH
  local widths = { 86, 72, 60, 48, 36 }
  for n, w in ipairs(widths) do
    local h = n == 1 and 17 or 13
    local left = cx - w // 2
    rect(img, left, y - h, w, h, wall)
    for wx = left + 6, left + w - 8, 9 do rect(img, wx, y - h + 5, 3, 5, win) end
    y = y - h
    -- The roof: three flaring rows, the eaves turned up at the ends, gold along the edge.
    local rw = w + 16
    local rl = cx - rw // 2
    rect(img, rl, y - 2, rw, 2, roof)
    rect(img, rl, y - 1, rw, 1, gold)
    rect(img, rl + 3, y - 4, rw - 6, 2, roof)
    rect(img, rl + 6, y - 5, rw - 12, 1, roof)
    px(img, rl - 1, y - 3, roof); px(img, rl - 2, y - 4, gold)
    px(img, rl + rw, y - 3, roof); px(img, rl + rw + 1, y - 4, gold)
    -- A curved gable on the front of the middle storeys.
    if n == 2 or n == 4 then
      for i = 0, 5 do rect(img, cx - 9 + i, y - 6 - i, 19 - 2 * i, 1, roof) end
      rect(img, cx - 2, y - 9, 5, 2, gold)
    end
    y = y - 5
  end
  -- The top roof's ridge and its pair of golden fish.
  rect(img, cx - 15, y - 2, 31, 2, roof)
  rect(img, cx - 15, y - 3, 31, 1, gold)
  for _, fx in ipairs({ cx - 16, cx + 15 }) do
    rect(img, fx, y - 7, 2, 4, gold)
    px(img, fx + (fx < cx and -1 or 2), y - 8, gold)
  end
end

local function line(img, x1, y1, x2, y2, c, thick)
  local n = math.max(math.abs(x2 - x1), math.abs(y2 - y1))
  for i = 0, n do
    local t = n == 0 and 0 or i / n
    local x, y = math.floor(x1 + (x2 - x1) * t + 0.5), math.floor(y1 + (y2 - y1) * t + 0.5)
    rect(img, x, y, thick or 1, thick or 1, c)
  end
end

-- Dotonbori's giant crab, clinging to the front of its restaurant over the canal walk: a broad shell, four
-- legs a side bent at the knee, two claws raised and eyes on stalks. Below it a sign and a lit doorway.
local function crabHouse(img, x, top, base, wall, ink, door, shell, belly, eye)
  local w = 76
  rect(img, x, top, w, base - top, wall)
  rect(img, x - 2, top, w + 4, 3, wall)
  local cx, cy = x + w // 2, top + 30
  for _, s in ipairs({ -1, 1 }) do
    for i = 0, 3 do
      local sx, sy = cx + s * (9 + i * 3), cy + 3
      local kx, ky = cx + s * (21 + i * 5), cy - 7 + i * 4
      local fx, fy = cx + s * (25 + i * 6), cy + 9 + i * 3
      line(img, sx, sy, kx, ky, shell, 2)
      line(img, kx, ky, fx, fy, shell, 1)
    end
    -- The claw: an arm up and out, a heavy palm and two pincer tips with a gap between.
    local ex, ey = cx + s * 17, cy - 14
    line(img, cx + s * 8, cy - 4, ex, ey, shell, 3)
    disc(img, ex + s * 2, ey - 5, 4, shell)
    line(img, ex, ey - 8, ex - s * 2, ey - 15, shell, 2)
    line(img, ex + s * 5, ey - 8, ex + s * 7, ey - 14, shell, 2)
  end
  for dy = -8, 8 do
    local hw = math.floor(17 * math.sqrt(1 - (dy / 8.5) ^ 2))
    rect(img, cx - hw, cy + dy, 2 * hw + 1, 1, dy > 3 and belly or shell)
  end
  for _, s in ipairs({ -1, 1 }) do
    rect(img, cx + s * 4, cy - 12, 1, 5, shell)
    rect(img, cx + s * 4 - 1, cy - 14, 3, 3, eye)
    px(img, cx + s * 4, cy - 13, wall)
  end
  -- The name board: a lit band with blocky made-up characters.
  rect(img, x + 6, top + 50, w - 12, 12, ink)
  for gx = x + 10, x + w - 16, 9 do
    for k = 0, 8 do
      if rnd() < 0.5 then px(img, gx + k % 3 * 2, top + 52 + k // 3 * 3, wall); px(img, gx + k % 3 * 2 + 1, top + 52 + k // 3 * 3, wall) end
    end
  end
  rect(img, x + w // 2 - 10, top + 68, 20, 14, door)
  rect(img, x + w // 2, top + 68, 1, 14, wall)
  rect(img, x + w // 2 - 10, top + 68, 20, 2, wall)
end

-- The Umeda Sky Building: two slab towers joined at the top by the Floating Garden, a bridge with a round
-- opening in it, and by skyways halfway up.
local function umedaSky(img, cx, base, h, c, win, lit)
  local top = base - h
  for _, lx in ipairs({ cx - 24, cx + 8 }) do
    rect(img, lx, top, 16, h, c)
    for wy = top + 12, math.min(base - 4, WINDOW_FLOOR), 4 do
      for wx = lx + 2, lx + 12, 3 do
        if rnd() < (lit and 0.45 or 0.6) then rect(img, wx, wy, 2, 2, win) end
      end
    end
  end
  rect(img, cx - 26, top, 52, 9, c)
  rect(img, cx - 26, top + 9, 52, 1, win)
  local clear = pc.rgba(0, 0, 0, 0)
  for dy = -4, 4 do
    for dx = -5, 5 do
      if dx * dx + dy * dy <= 20 then img:drawPixel(cx + dx, top + 4 + dy, clear) end
    end
  end
  line(img, cx - 8, top + 30, cx + 8, top + 42, c, 2)
  line(img, cx - 8, top + 52, cx + 8, top + 40, c, 2)
end

-- Abeno Harukas: Japan's tallest building, a glass tower stepping back in three blocks.
local function harukas(img, x, base, c, edge, win, litChance)
  local blocks = { { 0, 34, 76 }, { 6, 26, 48 }, { 12, 16, 30 } }
  local y = base
  for _, b in ipairs(blocks) do
    rect(img, x + b[1], y - b[3], b[2], b[3], c)
    rect(img, x + b[1] + b[2] - 2, y - b[3], 2, b[3], edge)
    for wy = y - b[3] + 3, math.min(y - 3, WINDOW_FLOOR), 4 do
      for wx = x + b[1] + 2, x + b[1] + b[2] - 5, 3 do
        if rnd() < litChance then rect(img, wx, wy, 2, 2, win) end
      end
    end
    y = y - b[3]
  end
  rect(img, x + 19, y - 8, 1, 8, c)
end

-- Tsutenkaku, Shinsekai's tower: an arched base on four legs, an octagonal shaft, the observation deck at the
-- top with its lit band, and the mast.
local function tsutenkaku(img, cx, base, c, band, lit)
  rect(img, cx - 15, base - 18, 31, 18, c)
  rect(img, cx - 17, base - 20, 35, 3, c)
  local clear = pc.rgba(0, 0, 0, 0)
  for y = base - 12, base - 1 do
    local hw = y < base - 9 and 4 or 6
    for dx = -hw, hw do img:drawPixel(cx + dx, y, clear) end
  end
  local top = base - 86
  for y = top + 14, base - 20 do
    local hw = math.floor(4 + 3 * (y - top - 14) / (base - 34 - top))
    rect(img, cx - hw, y, 2 * hw + 1, 1, c)
    if y % 6 == 0 then rect(img, cx - hw + 1, y, 2 * hw - 1, 1, band) end
  end
  rect(img, cx - 9, top, 19, 14, c)
  rect(img, cx - 10, top + 13, 21, 2, c)
  rect(img, cx - 8, top + 4, 17, 4, lit)
  rect(img, cx - 6, top - 4, 13, 4, c)
  rect(img, cx, top - 16, 1, 12, c)
end

-- A board of blocky made-up characters.
local function board(img, x, y, w, h, bg, ink)
  rect(img, x, y, w, h, bg)
  for gx = x + 2, x + w - 6, 7 do
    for k = 0, 8 do
      if rnd() < 0.5 then rect(img, gx + k % 3 * 2, y + 2 + k // 3 * 2, 1, 1, ink) end
    end
  end
end

-- The rest of the Dotonbori block around the crab: neighbours crowded with signs. From the left: a narrow
-- building stacked with boards and a vertical sign, a low shop with a billboard on its roof, then past the crab
-- a restaurant with a great pufferfish lantern hanging from its front, and the tallest, with a rooftop sign.
local function dotonbori(img, wall, inks, glow, door, fugu, spot, eye)
  -- Narrow building, boards stacked up its front.
  rect(img, 330, 184, 30, 88, wall)
  for i = 0, 3 do board(img, 333, 190 + i * 11, 24, 8, inks[i % #inks + 1], wall) end
  sign(img, 352, 178, 7, 34, wall, inks[3], glow and glow[3])
  rect(img, 336, 236, 18, 16, door)
  -- Low shop with a roof billboard on legs.
  rect(img, 361, 208, 32, 64, wall)
  rect(img, 363, 186, 28, 16, wall)
  rect(img, 365, 188, 24, 12, inks[2])
  rect(img, 368, 202, 2, 6, wall); rect(img, 384, 202, 2, 6, wall)
  board(img, 364, 212, 26, 8, inks[4], wall)
  rect(img, 365, 224, 24, 2, inks[1])
  rect(img, 366, 230, 22, 22, door)
  -- The fugu restaurant: its lantern, a round spotted fish with fins, tail and a pout.
  rect(img, 472, 190, 40, 82, wall)
  local fx, fy = 492, 210
  rect(img, fx, 190, 1, 6, wall)
  for _, s in ipairs({ -1, 1 }) do
    for i = 0, 4 do rect(img, fx + s * (12 + i), fy - 3 + i, 1, 7 - 2 * i, fugu) end
  end
  disc(img, fx, fy, 11, fugu)
  for _, d in ipairs({ { -5, -6 }, { 2, -8 }, { 6, -3 }, { -7, 1 }, { 4, 4 }, { -2, 6 }, { 0, -2 } }) do
    px(img, fx + d[1], fy + d[2], spot)
  end
  rect(img, fx - 7, fy - 3, 3, 3, eye); px(img, fx - 6, fy - 2, wall)
  rect(img, fx - 12, fy + 1, 2, 3, spot)
  board(img, 476, 226, 32, 8, inks[5], wall)
  rect(img, 480, 236, 24, 16, door)
  for nx = 482, 502, 5 do rect(img, nx, 236, 4, 7, inks[1]) end
  -- The tallest, with a framed sign on the roof.
  rect(img, 514, 172, 32, 100, wall)
  rect(img, 516, 158, 28, 12, inks[4])
  rect(img, 516, 158, 28, 1, wall); rect(img, 516, 169, 28, 1, wall)
  rect(img, 520, 170, 2, 2, wall); rect(img, 538, 170, 2, 2, wall)
  sign(img, 516, 178, 7, 40, wall, inks[2], glow and glow[2])
  for wy = 180, WINDOW_FLOOR - 4, 7 do
    for wx = 528, 540, 6 do rect(img, wx, wy, 3, 4, door) end
  end
end

-- A string of paper lanterns hung between two posts, the kind that line the canal walks.
local function lanterns(img, x1, x2, y, sag, c, paper, glow)
  wire(img, x1, y, x2, y, sag, c)
  for x = x1 + 8, x2 - 8, 12 do
    local t = (x - x1) / (x2 - x1)
    local ly = math.floor(y + sag * 4 * t * (1 - t)) + 1
    rect(img, x - 2, ly + 1, 5, 7, paper)
    rect(img, x - 3, ly + 2, 7, 5, paper)
    rect(img, x - 1, ly, 3, 1, c); rect(img, x - 1, ly + 8, 3, 1, c)
    if glow then rect(img, x - 4, ly + 3, 9, 3, glow) end
  end
end

-- ---------- Scene 1: Mount Fuji, a pagoda and cherry blossom ----------

local function sceneFuji(time)
  local night = time == 'night'
  local p = palette(time,
    { '#8ecbf2', '#ffe6d6', '#aebbe0', '#8c9bcc', '#5e6dab', '#37437a' },
    { '#0d0b26', '#2f2a63', '#2b2d60', '#222352', '#17183c', '#0d0e26' })
  local lit = night and hex('#ffd77a') or mix(p[4], '#ffffff', 0.3)
  local out = {}

  srand(901)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 150) end

  srand(902)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 452, 62, 15) else sun(out.sun, 452, 70, 17, '#fff6d8', '#fff0c0') end
  out.marks = { [2] = layer(), [3] = layer(), [4] = layer() }
  out.behind = { [2] = true }
  fuji(out.marks[2], 210, 74, 236, 176, hex(p[3]), night and hex('#c9cdf0') or hex('#ffffff'))
  hills(out[2], 232, 8, mix(p[3], p[4], 0.4), 0.6, 2, 5)

  srand(903)
  out[3] = layer()
  local land3 = hills(out[3], 228, 9, hex(p[4]), 2.1, 3, 7)
  local farPagoda = footing(land3, 423, 453)
  pagoda(out.marks[3], 438, farPagoda, 5, night and mix(p[4], '#000000', 0.35) or hex(p[4]))
  if night then
    for i = 1, 3 do rect(out.marks[3], 437, farPagoda - (i - 1) * 15 - 6, 3, 2, lit) end
  end
  for _, x in ipairs({ 40, 62, 92, 300, 330, 520, 548 }) do pine(out[3], x, footing(land3, x, x + 1), ri(16, 24), hex(p[4])) end

  srand(904)
  out[4] = layer()
  local land4 = hills(out[4], 244, 5, hex(p[5]), 4.0, 2, 6)
  torii(out.marks[4], 120, footing(land4, 103, 137), 1.7, night and hex('#7a2238') or hex('#d8455a'))
  local pagodaBase = footing(land4, 308, 328)
  pagoda(out.marks[4], 318, pagodaBase, 3, hex(p[5]))
  for _, x in ipairs({ 20, 190, 214, 400, 470, 496, 560 }) do pine(out[4], x, footing(land4, x, x + 1), ri(22, 34), hex(p[5])) end
  rect(out.marks[4], 318 - 4, pagodaBase - 6, 3, 3, lit)

  srand(905)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  local hill5 = hills(out[5], 270, 3, hex(p[6]), 1.0, 4, 9)
  local function land5(x) return math.min(hill5(x), 272) end
  local leaf = night and hex('#8a4a78') or hex('#ff9fc0')
  local light = night and hex('#b0669a') or hex('#ffd3e2')
  for _, x in ipairs({ 36, 150, 262, 372, 486 }) do
    local tx = x + ri(-8, 8)
    blossomTree(out[5], tx, footing(land5, tx - 1, tx + 3), 2, hex(p[6]), leaf, light)
  end
  for _, x in ipairs({ 96, 318, 432 }) do stoneLantern(out[5], x, footing(land5, x - 2, x + 2), hex(p[6]), lit) end
  rect(out[5], 0, 262, W, 1, hex(p[6]))
  for x = 6, W - 1, 12 do rect(out[5], x, 259, 2, footing(land5, x, x + 1) - 259, hex(p[6])) end
  return out
end

-- ---------- Scene 2: neon city ----------

local function sceneNeon(time)
  local night = time == 'night'
  local p = palette(time,
    { '#a9c9ee', '#f6d9e6', '#b3bfe0', '#8794c6', '#5a67a3', '#333d70' },
    { '#120a2e', '#4a1f5c', '#2a2460', '#1f1a4c', '#151238', '#0b0920' })
  local litChance = night and 0.38 or 0.5
  local function windows(i) return night and hex('#ffd77a') or mix(p[i], '#ffffff', 0.22) end
  local out = {}

  srand(1001)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 90) end

  srand(1002)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 280, 54, 12) else sun(out.sun, 280, 60, 14, '#fffbe8', '#ffe9c4') end
  skyline(out[2], 120, 190, 14, 30, H, hex(p[3]), windows(3), litChance * 0.5)
  out.marks = { [2] = layer() }
  skytree(out.marks[2], 150, 232, 168, night and hex(p[3]) or mix(p[3], p[4], 0.6), night and hex('#9ad8ff') or mix(p[3], '#ffffff', 0.4))
  tokyoTower(out.marks[2], 408, 232, 150,
    night and hex('#ff7a3c') or hex('#e8553f'),
    night and hex('#ffe9b0') or hex('#f6f1ea'))

  srand(1003)
  out[3] = layer()
  skyline(out[3], 150, 205, 18, 36, H, hex(p[4]), windows(4), litChance)

  srand(1004)
  out[4] = layer()
  skyline(out[4], 172, 222, 24, 44, H, hex(p[5]), windows(5), litChance * 0.7)
  local inks = { '#ff5c8f', '#5ce1ff', '#ffd84d', '#9dff8a' }
  local n = 0
  for x = 18, W - 20, 62 do
    n = n + 1
    local ink = inks[(n - 1) % #inks + 1]
    local sx, sy, sh = x + ri(0, 14), ri(150, 176), ri(26, 40)
    sign(out[4], sx, sy, 7, sh,
      night and hex('#0b0920') or hex(p[6]),
      night and hex(ink) or mix(ink, p[5], 0.35),
      night and hex(ink, 70) or nil)
  end

  srand(1005)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  -- Low shopfronts with awnings and lit doorways.
  local x = 0
  while x < W do
    local w, top = ri(26, 46), ri(232, 252)
    rect(out[5], x, top, w, H - top, hex(p[6]))
    rect(out[5], x - 1, top + 5, w + 2, 2, night and hex('#3a1f4f') or mix(p[6], p[5], 0.5))
    if rnd() < 0.6 then rect(out[5], x + 4, 261, 6, 9, night and hex('#ffb86b') or mix(p[6], '#ffffff', 0.18)) end
    if rnd() < 0.35 then rect(out[5], x + w - 9, 258, 5, 12, night and hex('#7fe6ff') or mix(p[6], '#ffffff', 0.25)) end
    x = x + w + ri(2, 8)
  end
  for px0 = 40, W - 1, 144 do pole(out[5], px0, 272, 62, hex(p[6])) end
  for px0 = 40, W - 1, 144 do
    wire(out[5], px0 - 5, 213, px0 + 139, 213, 9, hex(p[6]))
    wire(out[5], px0 + 7, 213, px0 + 151, 213, 12, hex(p[6]))
    wire(out[5], px0 - 3, 218, px0 + 141, 218, 7, hex(p[6]))
  end
  return out
end

-- ---------- Scene 3: Osaka ----------

local function sceneOsaka(time)
  local night = time == 'night'
  local p = palette(time,
    { '#8fb6e4', '#ffd9b8', '#b9b3cf', '#8f88b0', '#5f5a86', '#34305a' },
    { '#0b0d2c', '#2c2050', '#272554', '#1e1c46', '#151436', '#0b0a22' })
  local lit = night and hex('#ffd77a') or hex('#ffe9c4')
  local out = {}

  srand(1101)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 100) end

  -- The city far off: Umeda with its Sky Building on the left, Abeno Harukas on the right.
  srand(1102)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 132, 58, 13) else sun(out.sun, 132, 66, 16, '#fffbe8', '#ffe6c4') end
  skyline(out[2], 150, 200, 14, 30, H, hex(p[3]), night and lit or mix(p[3], '#ffffff', 0.2), night and 0.18 or 0.3)
  out.marks = { [2] = layer() }
  local tower = night and hex('#2c2a5c') or mix(p[3], p[4], 0.35)
  umedaSky(out.marks[2], 70, 232, 120, tower, night and lit or mix(p[3], '#ffffff', 0.45), night)
  harukas(out.marks[2], 478, 232, tower, night and hex('#3c3a74') or mix(p[3], '#ffffff', 0.3),
    night and lit or mix(p[3], '#ffffff', 0.4), night and 0.3 or 0.5)

  -- The castle park: the keep on its wall over the trees, and Tsutenkaku beyond.
  srand(1103)
  out[3] = layer()
  local park = hills(out[3], 214, 3, hex(p[4]), 0.9, 2, 5)
  for x = 0, W - 1, 7 do disc(out[3], x, park(x) - ri(2, 6), ri(4, 7), hex(p[4])) end
  out.marks[3] = layer()
  osakaCastle(out.marks[3], 312, footing(park, 236, 388),
    night and hex('#3a3c66') or mix(p[4], '#ffffff', 0.15), night and hex('#2c2d52') or mix(p[4], p[5], 0.35),
    night and hex('#dfe2f0') or hex('#f7f4ee'),
    night and hex('#2f5a5e') or hex('#4f8f86'),
    night and hex('#d9b25a') or hex('#e2bd55'),
    night and lit or hex('#5b6a78'))
  tsutenkaku(out.marks[3], 150, footing(park, 133, 167), night and hex('#26244e') or mix(p[4], p[5], 0.3),
    night and hex('#3a3870') or mix(p[4], p[5], 0.55), night and hex('#7fe6ff') or mix(p[4], '#ffffff', 0.5))

  -- Dotonbori: low shopfronts along the canal, awnings and tall signs, and the canal itself.
  srand(1104)
  out[4] = layer()
  local inks = { '#ff5c8f', '#5ce1ff', '#ffd84d', '#9dff8a', '#ff8a3c' }
  local x, n = 0, 0
  while x < W - 18 do
    n = n + 1
    local w, top = ri(20, 32), ri(224, 236)
    w = math.min(w, W - x)
    rect(out[4], x, top, w, H - top, hex(p[5]))
    rect(out[4], x, top + 6, w, 2, night and hex(inks[(n + 2) % #inks + 1]) or mix(p[5], p[4], 0.5))
    if n % 2 == 1 then
      local ink = inks[(n - 1) // 2 % #inks + 1]
      local sh = ri(22, 30)
      sign(out[4], x + ri(3, w - 10), top - sh + 8, 7, sh, night and hex('#0b0920') or hex(p[6]),
        night and hex(ink) or mix(ink, p[5], 0.35), night and hex(ink, 70) or nil)
    end
    x = x + w + 1
  end
  rect(out[4], 0, 244, W, 8, night and hex('#1c2250') or mix(p[5], p[4], 0.35))
  for _ = 1, 40 do rect(out[4], ri(0, W - 1), 245 + ri(0, 5), ri(3, 8), 1, night and hex('#4a4f8a') or mix(p[4], '#ffffff', 0.35)) end

  -- The canal walk sits up on a stone embankment above the road, so the road runs clear along its foot. To
  -- keep the city in view over it, the far layers move up too: each layer moves up `d` rows and its bottom row
  -- carries on down to the foot of the tile.
  local street = 232
  local function raise(img, d)
    local src = img:clone()
    for y = 0, H - 1 do
      local sy = math.min(H - 1, y + d)
      for xx = 0, W - 1 do img:drawPixel(xx, y, src:getPixel(xx, sy)) end
    end
  end
  raise(out[2], 22); raise(out.marks[2], 22); raise(out[3], 30); raise(out.marks[3], 30); raise(out[4], 24)

  -- The canal walk: the embankment, and on top of it posts, strings of lanterns and the railing.
  srand(1105)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  local stone = night and mix(p[5], p[6], 0.5) or mix(p[5], p[6], 0.3)
  local joint = night and mix(p[5], p[6], 0.75) or mix(p[5], p[6], 0.6)
  local coping = night and mix(p[5], '#8a8ac0', 0.25) or mix(p[5], '#ffffff', 0.3)
  -- Fitted stone blocks in courses, the joints staggered course to course.
  rect(out[5], 0, street, W, 272 - street, stone)
  for y = street + 2, 251, 5 do
    rect(out[5], 0, y, W, 1, joint)
    local off = ((y - street) // 5) % 2 == 0 and 0 or 9
    for jx = off, W - 1, 18 do rect(out[5], jx, y + 1, 1, 4, joint) end
  end
  rect(out[5], 0, street, W, 2, coping)
  -- Stone steps up from the road to the walk, the kind that go down to the canal.
  local sx, steps = 226, 10
  for k = 0, steps - 1 do
    local y = 251 - (k + 1) * 2
    rect(out[5], sx + k * 3, y, 3 + (steps - 1 - k) * 3 + 6, 2, coping)
    rect(out[5], sx + k * 3, y + 1, 3, 1, joint)
  end
  line(out[5], sx, 243, sx + steps * 3, street - 4, hex(p[6]))
  for k = 0, steps, 3 do rect(out[5], sx + k * 3, 251 - k * 2 - 7, 1, 6, hex(p[6])) end
  rect(out[5], 0, street - 7, W, 2, hex(p[6]))
  for x = 2, W - 1, 8 do rect(out[5], x, street - 7, 2, 7, hex(p[6])) end
  local paper = night and hex('#ff6a4a') or hex('#e8553f')
  for x = 0, W - 1, 96 do
    rect(out[5], x, street - 42, 3, 42, hex(p[6]))
    rect(out[5], x - 3, street - 42, 9, 2, hex(p[6]))
    lanterns(out[5], x + 2, x + 96, street - 39, 10, hex(p[6]), paper, night and hex('#ffb070', 70) or nil)
  end
  -- The crab restaurant, set between two lantern posts.
  out.marks[5] = layer()
  crabHouse(out.marks[5], 394, 170, 272, mix(p[6], p[5], 0.25),
    night and hex('#ffd84d') or mix('#ffd84d', p[5], 0.3), night and hex('#ffb86b') or mix(p[6], '#ffffff', 0.2),
    night and hex('#ff5a3c') or hex('#e0452f'), night and hex('#ffb08a') or hex('#f4a07a'), hex('#ffffff'))
  local blockInks, blockGlow = {}, night and {} or nil
  for i, ink in ipairs({ '#ff5c8f', '#5ce1ff', '#ffd84d', '#9dff8a', '#ff8a3c' }) do
    blockInks[i] = night and hex(ink) or mix(ink, p[5], 0.3)
    if night then blockGlow[i] = hex(ink, 70) end
  end
  dotonbori(out.marks[5], mix(p[6], p[5], 0.25), blockInks, blockGlow,
    night and hex('#ffb86b') or mix(p[6], '#ffffff', 0.2),
    night and hex('#f4ead0') or hex('#f6efd8'), night and hex('#8a7a56') or hex('#9a8a62'), hex('#ffffff'))
  -- The block is drawn for the road to hide its foot at row 252; stand it on the walk instead, and clear what
  -- hangs below so the embankment shows.
  raise(out.marks[5], 252 - street)
  for y = street, H - 1 do
    for xx = 0, W - 1 do out.marks[5]:drawPixel(xx, y, pc.rgba(0, 0, 0, 0)) end
  end
  return out
end

-- ---------- Bamboo ----------

-- One stalk from `top` down to `base`, with a ring at every joint. `lean` tilts it (px sideways per px of height).
local function bamboo(img, x, top, base, w, c, joint, lean)
  local segment = 12 + w * 3
  for y = top, base - 1 do
    local sx = x + math.floor((base - y) * lean)
    rect(img, sx, y, w, 1, c)
    if (base - y) % segment == 0 then rect(img, sx, y, w, 1, joint) end
  end
end

-- A fan of thin drooping leaves around a point.
local function leaves(img, x, y, count, c)
  for _ = 1, count do
    local x0, y0 = x + ri(-6, 6), y + ri(-4, 4)
    local dir = rnd() < 0.5 and -1 or 1
    local len = ri(4, 8)
    for i = 0, len do px(img, x0 + dir * i, y0 + i // 2, c) end
  end
end

-- The leafy roof of the grove: a band hanging from the top of the image with a wavy lower edge.
local function canopy(img, depth, amp, c, phase, k1, k2)
  for x = 0, W - 1 do
    local a = 2 * math.pi * x / W
    local y = math.floor(depth + amp * (0.6 * math.sin(k1 * a + phase) + 0.4 * math.sin(k2 * a + phase * 1.7)))
    rect(img, x, 0, 1, y, c)
  end
end

-- A row of stalks across the whole image, each topped with leaves where it meets the canopy.
local function grove(img, base, spacing, jitter, w, wJitter, canopyY, c, joint, leaf)
  local x = ri(0, spacing)
  while x < W do
    local width = w + ri(0, wJitter)
    local lean = (rnd() - 0.5) * 0.06
    bamboo(img, x, 0, base, width, c, joint, lean)
    leaves(img, x + math.floor(base * lean), canopyY + ri(0, 14), 5, leaf)
    if rnd() < 0.5 then leaves(img, x + math.floor((base - 90) * lean), ri(70, 130), 3, leaf) end
    x = x + spacing + ri(-jitter, jitter)
  end
end

-- A slatted bamboo fence, the kind that lines the paths in Arashiyama.
local function fence(img, top, base, c, rail)
  for x = 0, W - 1, 3 do rect(img, x, top + ((x // 3) % 2), 2, base - top, c) end
  rect(img, 0, top + 4, W, 2, rail)
  rect(img, 0, base - 6, W, 2, rail)
end

local function teaHouse(img, x, base, wall, roof, lit)
  rect(img, x, base - 16, 40, 16, wall)
  for i = 0, 7 do rect(img, x - 8 + i, base - 17 - i, 56 - 2 * i, 1, roof) end
  px(img, x - 9, base - 18, roof); px(img, x - 10, base - 19, roof)
  px(img, x + 48, base - 18, roof); px(img, x + 49, base - 19, roof)
  rect(img, x + 6, base - 12, 9, 9, lit)
  rect(img, x + 10, base - 12, 1, 9, wall)
  rect(img, x + 6, base - 8, 9, 1, wall)
  rect(img, x + 24, base - 12, 9, 12, lit)
  rect(img, x + 28, base - 12, 1, 12, wall)
end

-- ---------- Scene 4: a Kyoto bamboo forest ----------

local function sceneBamboo(time)
  local night = time == 'night'
  local p = palette(time,
    { '#cfe9c4', '#f6f7d6', '#b3d8a6', '#84bb78', '#4c9156', '#2a5e3e' },
    { '#051518', '#12383a', '#17403c', '#123431', '#0c2825', '#071a18' })
  local lit = night and hex('#ffd77a') or hex('#fff3c4')
  local function joint(i) return night and mix(p[i], '#000000', 0.3) or mix(p[i], '#ffffff', 0.3) end
  local out = {}

  srand(1201)
  out[1] = sky(p[1], p[2], 8)
  if night then stars(out[1], 60) end

  -- Far: a pale wall of thin stalks in the mist, with the sun or moon behind them.
  srand(1202)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 404, 96, 14) else sun(out.sun, 404, 100, 20, '#fffde8', '#fbf6c8') end
  canopy(out[2], 46, 10, hex(p[3]), 0.8, 2, 5)
  grove(out[2], H, 13, 4, 2, 1, 50, hex(p[3]), joint(3), hex(p[3]))
  hills(out[2], 236, 6, hex(p[3]), 1.3, 2, 5)

  srand(1203)
  out[3] = layer()
  canopy(out[3], 34, 9, hex(p[4]), 2.4, 3, 7)
  grove(out[3], H, 27, 8, 3, 1, 40, hex(p[4]), joint(4), hex(p[4]))
  hills(out[3], 240, 5, hex(p[4]), 3.0, 3, 4)

  -- Near: thick stalks, a tea house and a gate on the path.
  srand(1204)
  out[4] = layer()
  canopy(out[4], 22, 8, hex(p[5]), 4.1, 2, 6)
  local land = hills(out[4], 246, 4, hex(p[5]), 0.5, 2, 6)
  out.marks = { [4] = layer() }
  out.behind = { [4] = true }
  teaHouse(out.marks[4], 300, footing(land, 300, 339), hex(p[5]), mix(p[5], p[6], 0.6), lit)
  -- The black gate of Nonomiya Shrine, in the grove: dark, unpainted wood, not the usual red.
  torii(out.marks[4], 124, footing(land, 109, 139), 1.5, night and hex('#3e322a') or hex('#3b2f28'))
  grove(out[4], 250, 58, 14, 5, 2, 28, hex(p[5]), joint(5), hex(p[5]))
  if night then
    -- Fireflies. Drawn last so the extra random numbers cannot shift anything else in the layer.
    for _ = 1, 46 do
      local fx, fy = ri(0, W - 1), ri(120, 240)
      px(out[4], fx, fy, hex('#eaff8a'))
      px(out[4], fx + 1, fy, hex('#eaff8a', 110)); px(out[4], fx - 1, fy, hex('#eaff8a', 110))
      px(out[4], fx, fy + 1, hex('#eaff8a', 110)); px(out[4], fx, fy - 1, hex('#eaff8a', 110))
    end
  end

  -- Foreground: the fence along the path, stone lanterns and a few heavy stalks.
  srand(1205)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  fence(out[5], 254, 272, hex(p[6]), mix(p[6], '#000000', 0.25))
  for _, x in ipairs({ 70, 214, 358, 502 }) do stoneLantern(out[5], x, 254, hex(p[6]), lit) end
  for _, x in ipairs({ 20, 164, 290, 440 }) do
    bamboo(out[5], x + ri(-10, 10), 0, 272, 7, hex(p[6]), joint(6), (rnd() - 0.5) * 0.05)
  end
  canopy(out[5], 12, 6, hex(p[6]), 5.2, 3, 8)
  for x = 10, W - 1, 38 do leaves(out[5], x + ri(-8, 8), 18 + ri(0, 8), 6, hex(p[6])) end
  return out
end

K.write({ [1] = sceneFuji, [2] = sceneNeon, [3] = sceneOsaka, [4] = sceneBamboo })
