-- Generates the travel scene sets for the jump game, in the order they were lived:
--   5 Maryland (Chesapeake Bay)   6 Southwest Florida    7 Los Angeles        8 San Francisco
--   9 Joshua Tree                10 Napa Valley          11 Yosemite         12 New York City
--  13 Great Smoky Mountains      14 Seattle              15 Washington DC    16 Grand Canyon
--  17 Chicago                    18 Portland, Maine      19 Paris            20 London
--
-- Run inside Aseprite (File > Scripts, or `aseprite -b --script`) after setting the global SCENE_OUT_DIR to
-- public/game-assets/Backgrounds. The layer format and the shared shapes are in kit.lua, next to this file.
--
-- Rules these scenes keep, so they draw cleanly in the game and on the homepage:
--   * Tiling layers are drawn through px(), which wraps x, and wavy edges use whole numbers of waves.
--   * Anything there should be one of (a tower, a bridge, a lighthouse) goes in a landmark image and stays
--     clear of the tile's left and right edges; it never wraps.
--   * Things stand on footing(), one row into the lowest ground under them, so nothing floats over a dip.
--   * The road covers rows 252 to 272. Layer 5 is ground from 272 down, in its darkest colour (the road takes
--     its colours from there); small foreground things stand at ROADSIDE so they show above the road.
--   * Lit windows stop at WINDOW_FLOOR so the strip the robot and obstacles run along stays calm.
--   * Random extras (fireflies, glints) are drawn last in their layer so they cannot shift anything else.

local K = dofile(debug.getinfo(1, 'S').source:sub(2):match('^(.*)[/\\]') .. '/kit.lua')
local W, H, pc, rgb, hex, mix, srand, rnd, ri, px, rect, disc, ground, layer, sky
  = K.W, K.H, K.pc, K.rgb, K.hex, K.mix, K.srand, K.rnd, K.ri, K.px, K.rect, K.disc, K.ground, K.layer, K.sky
local stars, sun, moon, hills, footing, WINDOW_FLOOR, building, skyline, pole, wire, blossomTree, pine, house, palette
  = K.stars, K.sun, K.moon, K.hills, K.footing, K.WINDOW_FLOOR, K.building, K.skyline, K.pole, K.wire, K.blossomTree, K.pine, K.house, K.palette

local ROADSIDE = 254
local CLEAR = pc.rgba(0, 0, 0, 0)
local BAYER = { { 0, 8, 2, 10 }, { 12, 4, 14, 6 }, { 3, 11, 1, 9 }, { 15, 7, 13, 5 } }

-- ---------- Shapes ----------

local function line(img, x1, y1, x2, y2, c)
  local n = math.max(math.abs(x2 - x1), math.abs(y2 - y1))
  for i = 0, n do
    local t = n == 0 and 0 or i / n
    px(img, x1 + (x2 - x1) * t + 0.5, y1 + (y2 - y1) * t + 0.5, c)
  end
end

-- A shape symmetric about cx: `half(t)` gives its half-width from the top (t = 0) to the base (t = 1).
local function taper(img, cx, top, base, half, c)
  for y = top, base - 1 do
    local hw = math.floor(half((y - top) / (base - top)))
    rect(img, cx - hw, y, 2 * hw + 1, 1, c)
  end
end

-- A mountain range with sharp peaks. k1 and k2 are whole numbers of peaks across the image, so it tiles.
-- Returns the surface, like hills().
local function ridge(img, base, amp, c, phase, k1, k2, k3)
  local function surface(x)
    local a = math.pi * (math.floor(x) % W) / W
    local v = 0.55 * (1 - math.abs(math.sin(k1 * a + phase)))
      + 0.3 * (1 - math.abs(math.sin(k2 * a + phase * 1.7)))
      + 0.15 * math.sin(2 * k3 * a + phase)
    return math.floor(base - amp * v)
  end
  if img then
    for x = 0, W - 1 do
      local y = surface(x)
      rect(img, x, y, 1, H - y, c)
    end
  end
  return surface
end

-- Two hex colours blended, as a hex colour.
local function blend(a, b, t)
  local ca, cb = rgb(a), rgb(b)
  return string.format('#%02x%02x%02x',
    math.floor(ca[1] + (cb[1] - ca[1]) * t), math.floor(ca[2] + (cb[2] - ca[2]) * t), math.floor(ca[3] + (cb[3] - ca[3]) * t))
end

-- Fills under `surface` with hex colour `c` fading into `haze` over `depth` rows, in dithered bands: the mist that
-- pools between one ridge and the next.
local function hazeFill(img, surface, c, haze, depth)
  local bands = 4
  for x = 0, W - 1 do
    local top = surface(x)
    for y = top, H - 1 do
      local t = math.min(1, (y - top) / depth) * bands
      local band = math.floor(t)
      if t - band > (BAYER[y % 4 + 1][x % 4 + 1] + 0.5) / 16 then band = band + 1 end
      img:drawPixel(x, y, mix(c, haze, math.min(band, bands) / bands * 0.8))
    end
  end
end

-- A lumpy tree line along a surface.
local function treeLine(img, surface, c, minR, maxR, step)
  local x = 0
  while x < W do
    local r = ri(minR, maxR)
    disc(img, x, surface(x) - r + 2, r, c)
    x = x + step + ri(0, 2)
  end
end

-- Flat water from row y down, with short glints near the top. The glints are drawn last.
local function water(img, y, c, glint, count)
  ground(img, y, c)
  for _ = 1, count do
    local gx, gy = ri(0, W - 1), y + 2 + ri(0, 9)
    rect(img, gx, gy, ri(3, 9), 1, glint)
  end
end

-- A cumulus cloud: a dome of puffs on a flat base. `shade`, if given, darkens its underside.
local function cumulus(img, cx, base, w, h, c, shade)
  local half = w // 2
  for dx = -half, half do
    local u = dx / half
    local top = math.floor(base - h * 0.8 * math.sqrt(1 - u * u))
    rect(img, cx + dx, top, 1, base - top, c)
  end
  local n = math.max(3, w // 9)
  for k = 0, n do
    local u = -1 + 2 * k / n
    local r = math.max(3, math.floor(h * (0.22 + 0.2 * rnd()) * (1 - 0.45 * u * u)))
    local y = base - h * 0.8 * math.sqrt(1 - u * u * 0.96)
    disc(img, cx + u * (half - r * 0.5), math.min(y, base - r), r, c)
  end
  if shade then
    rect(img, cx - half + 5, base - 3, w - 10, 1, shade)
    rect(img, cx - half + 3, base - 2, w - 6, 1, shade)
    rect(img, cx - half + 1, base - 1, w - 2, 1, shade)
  end
end

-- A thunderhead: cumulus piled on cumulus, each tier narrow enough to sit inside the one below.
local function thunderhead(img, cx, base, w, h, c)
  cumulus(img, cx, base, w, h, c)
  cumulus(img, cx + w * 0.1, base - h * 0.5, math.floor(w * 0.5), math.floor(h * 0.8), c)
  cumulus(img, cx + w * 0.04, base - h * 1.02, math.floor(w * 0.26), math.floor(h * 0.5), c)
end

-- A palm: a slim trunk that bends `lean` px by the top, and a crown of drooping fronds.
local function palm(img, x, base, h, c, lean)
  local topx = x
  for i = 0, h - 1 do
    local t = i / h
    topx = x + math.floor(lean * t * t)
    rect(img, topx, base - 1 - i, t < 0.2 and 3 or 2, 1, c)
  end
  local cy = base - h
  for _, f in ipairs({ { -1, 16, 9 }, { -1, 14, 3 }, { -1, 10, -2 }, { 1, 16, 9 }, { 1, 14, 3 }, { 1, 10, -2 }, { -1, 7, 12 }, { 1, 7, 12 } }) do
    local dir, len, lift = f[1], f[2], f[3]
    for i = 0, len do
      local t = i / len
      local y = cy - lift * 2.4 * t * (1 - t) + len * 0.55 * t * t
      rect(img, topx + (dir > 0 and 1 or 0) + dir * i, y, 1, t < 0.65 and 2 or 1, c)
    end
  end
  disc(img, topx + 1, cy, 2, c)
end

-- A broadleaf tree: a trunk and a crown of overlapping discs, mirrored so it sits square on its trunk.
-- `stem` is the trunk length in units of `s` (9 if not given); the crown hangs 2 below the top of it, so a tree
-- standing on layer 5's ground needs more than 9 for any trunk to show above the road.
local function roundTree(img, x, base, s, trunk, leaf, light, stem)
  local top = base - (stem or 9) * s
  rect(img, x - 1, top, 2 + s // 2, base - top, trunk)
  rect(img, x - 2, base - 2, 4 + s // 2, 2, trunk)
  local cy = top - 3 * s
  disc(img, x, cy, 5 * s, leaf)
  local dx = ri(4, 5) * s
  disc(img, x - dx, cy + 2 * s, 3 * s + ri(0, 1), leaf)
  disc(img, x + dx, cy + 2 * s, 3 * s + ri(0, 1), leaf)
  disc(img, x - 2 * s, cy - 4 * s, 3 * s, leaf)
  disc(img, x + 2 * s, cy - 4 * s, 3 * s, leaf)
  if light then
    disc(img, x - 2 * s, cy - 3 * s, 1.5 * s, light)
    disc(img, x + 3 * s, cy, 1.2 * s, light)
  end
end

-- A street lamp with one lit globe. Returns nothing; the globe sits above WINDOW_FLOOR.
local function lamp(img, x, base, h, c, glow)
  rect(img, x, base - h, 1, h, c)
  rect(img, x - 1, base - 3, 3, 3, c)
  rect(img, x - 2, base - h - 1, 5, 1, c)
  rect(img, x - 1, base - h - 5, 3, 4, glow)
  rect(img, x - 1, base - h - 6, 3, 1, c)
end

local function sailboat(img, x, base, s, hull, sail)
  rect(img, x - 8 * s, base - 2 * s, 17 * s, 2 * s, hull)
  rect(img, x - 6 * s, base, 13 * s, 1, hull)
  rect(img, x, base - 16 * s, 1, 14 * s, hull)
  for i = 0, 12 * s do
    rect(img, x + 2, base - 3 * s - i, math.floor((12 * s - i) * 0.6), 1, sail)
    if i < 9 * s then rect(img, x - 1 - math.floor((9 * s - i) * 0.5), base - 3 * s - i, math.floor((9 * s - i) * 0.5), 1, sail) end
  end
end

-- A Chesapeake skipjack, bow to the right: a low hull with a long bowsprit, one mast raked well aft, a big
-- triangular mainsail on a boom that runs out past the stern, and a jib to the end of the bowsprit.
local function skipjack(img, x, base, s, hull, sail)
  local stern, bow = x - 12 * s, x + 12 * s
  rect(img, stern, base - 2 * s, bow - stern, 2 * s, hull)
  rect(img, stern + 2 * s, base, bow - stern - 4 * s, 1, hull)
  rect(img, bow - 3 * s, base - 3 * s, 4 * s, s, hull)
  line(img, bow, base - 3 * s, bow + 8 * s, base - 4 * s, hull)
  local mx0, my0 = x + 4 * s, base - 2 * s
  local mx1, my1 = x + s, base - 26 * s
  line(img, mx0, my0, mx1, my1, hull)
  local boomY, boomEnd = base - 4 * s, x - 17 * s
  local function mastX(y) return mx0 + (mx1 - mx0) * (my0 - y) / (my0 - my1) end
  for y = my1 + 1, boomY - 1 do
    local t = (y - my1) / (boomY - my1)
    local left = math.floor(mx1 + (boomEnd - mx1) * t)
    rect(img, left, y, math.floor(mastX(y)) - left - 1, 1, sail)
  end
  line(img, mx0, boomY, boomEnd, boomY, hull)
  local jibTop, tipX, tipY = base - 21 * s, bow + 8 * s, base - 4 * s
  for y = jibTop + 1, tipY - 1 do
    local t = (y - jibTop) / (tipY - jibTop)
    local left = math.floor(mastX(y)) + 2
    local right = math.floor(mastX(jibTop) + (tipX - mastX(jibTop)) * t)
    if right > left then rect(img, left, y, right - left, 1, sail) end
  end
end

-- A stepped plateau across the whole image: flat tops, cliffs and talus slopes, with rock strata as bands.
-- `buttes` lists { centre, half-width of the top, top row }. Returns the surface.
local STEPS = { { 0, 9 }, { 7, 5 }, { 0, 11 }, { 12, 8 }, { 0, 8 }, { 16, 9 }, { 0, 6 }, { 22, 10 } }
local function mesa(img, base, buttes, c, band1, band2)
  local function drop(d)
    -- How far below a butte's top the rock is, d px outside its edge: cliffs (run 0) and slopes in turn.
    local fall = 0
    for _, step in ipairs(STEPS) do
      if step[1] == 0 then
        fall = fall + step[2]
      elseif d <= step[1] then
        return fall + step[2] * d / step[1]
      else
        fall = fall + step[2]
        d = d - step[1]
      end
    end
    return fall + d * 0.5
  end
  local function surface(x)
    x = math.floor(x) % W
    local best = base
    for _, b in ipairs(buttes) do
      local dx = math.abs(x - b[1])
      dx = math.min(dx, W - dx)
      local y = dx <= b[2] and b[3] or b[3] + drop(dx - b[2])
      if y < best then best = y end
    end
    return math.floor(best)
  end
  for x = 0, W - 1 do
    for y = surface(x), H - 1 do
      local k = y % 17
      img:drawPixel(x, y, (k == 3 or k == 4) and band1 or (k == 11 and band2 or c))
    end
  end
  return surface
end

-- ---------- Palette helpers ----------

-- The usual pair for one scene: the lit-window colour and the dimmed version of a daytime accent.
local function accent(night, day, dark) return hex(night and dark or day) end

-- ---------- Scene 5: Maryland, the Chesapeake Bay ----------

-- A screw-pile light: a cottage on iron legs out in the water.
local function screwPile(img, cx, base, wall, roof, iron, lit)
  local deck = base - 18
  for _, leg in ipairs({ -19, -10, 0, 10, 19 }) do line(img, cx + leg * 0.75, deck, cx + leg, base, iron) end
  line(img, cx - 14, deck, cx + 10, base, iron); line(img, cx + 14, deck, cx - 10, base, iron)
  rect(img, cx - 20, deck - 2, 41, 2, iron)
  for x = cx - 20, cx + 20, 4 do rect(img, x, deck - 5, 1, 3, iron) end
  rect(img, cx - 20, deck - 6, 41, 1, iron)
  rect(img, cx - 15, deck - 16, 31, 14, wall)
  for _, wx in ipairs({ -11, -3, 6 }) do rect(img, cx + wx, deck - 12, 4, 5, lit) end
  for i = 0, 8 do rect(img, cx - 18 + i * 1.4, deck - 17 - i, 37 - math.floor(i * 2.8), 1, roof) end
  rect(img, cx - 5, deck - 34, 11, 9, wall)
  rect(img, cx - 3, deck - 32, 7, 5, lit)
  for i = 0, 3 do rect(img, cx - 6 + i * 2, deck - 35 - i, 13 - i * 4, 1, roof) end
  rect(img, cx, deck - 42, 1, 4, iron)
end

local function sceneBay(time)
  local night = time == 'night'
  local p = palette(time,
    { '#86cbe8', '#fff0c8', '#c6d3a6', '#a2b47c', '#5e97a3', '#3d5230' },
    { '#07122a', '#1d3a5a', '#1f3340', '#1a2c36', '#12303f', '#0c1a14' })
  local lit = accent(night, '#fff3c4', '#ffd77a')
  local out = {}

  srand(1301)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 130) end

  srand(1302)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 150, 66, 14) else sun(out.sun, 150, 78, 17, '#fffbe2', '#fff0b8') end
  local far = hills(out[2], 230, 4, hex(p[3]), 0.9, 2, 5)
  treeLine(out[2], far, hex(p[3]), 3, 5, 7)

  srand(1303)
  out[3] = layer()
  local shore = hills(out[3], 236, 3, hex(p[4]), 2.2, 3, 7)
  treeLine(out[3], shore, hex(p[4]), 4, 8, 8)
  -- Waterfront cottages in white clapboard, so their walls stand out from the trees and the roofs sit on them.
  local siding = night and mix(p[4], '#5a6878', 0.35) or mix(p[4], '#ffffff', 0.6)
  local glass = night and lit or hex('#4e6068')
  for _, x in ipairs({ 84, 290, 470 }) do
    local base = footing(shore, x, x + 20)
    house(out[3], x, base, 20, 9, siding, mix(p[4], p[5], 0.5), glass)
    rect(out[3], x, base - 1, 20, 1, mix(p[4], p[6], 0.3))
  end

  srand(1304)
  out[4] = layer()
  water(out[4], 240, hex(p[5]), mix(p[5], '#ffffff', night and 0.18 or 0.4), 70)
  out.marks = { [4] = layer() }
  screwPile(out.marks[4], 392, 250,
    accent(night, '#f6f0e4', '#3b4c66'), accent(night, '#c8473c', '#5a2530'), hex(p[6]), lit)
  skipjack(out.marks[4], 150, 246, 2, hex(p[6]), accent(night, '#fbf6ea', '#44566f'))

  srand(1305)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  -- Cordgrass and cattails along the bank, and the pilings of an old dock.
  for x = 0, W - 1, 3 do
    local h = ri(4, 26)
    if rnd() < 0.6 then
      rect(out[5], x + ri(0, 1), 260 - h, 1, h + 12, hex(p[6]))
      if h > 18 and rnd() < 0.5 then rect(out[5], x, 257 - h, 2, 6, hex(p[6])) end
    end
  end
  for _, x in ipairs({ 212, 236, 260, 284 }) do
    rect(out[5], x, 232 + ri(0, 5), 4, 40, hex(p[6]))
  end
  rect(out[5], 208, 242, 84, 2, hex(p[6]))
  return out
end

-- ---------- Scene 6: Southwest Florida ----------

-- A fishing pier out over the Gulf, with a roofed shelter halfway and at the end.
local function pier(img, x0, x1, deck, base, c, roof, lit)
  rect(img, x0, deck, x1 - x0, 3, c)
  rect(img, x0, deck - 5, x1 - x0, 1, c)
  for x = x0, x1 - 1, 5 do rect(img, x, deck - 5, 1, 5, c) end
  for x = x0 + 4, x1 - 2, 14 do
    rect(img, x, deck + 3, 2, base - deck - 3, c)
    line(img, x, deck + 3, x + 13, base, c)
  end
  for _, hx in ipairs({ x0 + (x1 - x0) * 0.45, x1 - 34 }) do
    hx = math.floor(hx)
    rect(img, hx, deck - 14, 30, 9, c)
    rect(img, hx + 4, deck - 11, 6, 4, lit); rect(img, hx + 19, deck - 11, 6, 4, lit)
    for i = 0, 6 do rect(img, hx - 4 + i * 2, deck - 15 - i, 38 - i * 4, 1, roof) end
  end
end

-- Bonita Springs: the flamingos of the Everglades Wonder Gardens, and one of its old banyans.
local FLAMINGO = {
  '....PP..', '....PPB.', '....P...', '....P...', '...PP...', '.PPPPP..', 'PPPPPP..', '.PPPP...',
  '..L.L...', '..L.L...', '..L.L...', '..L.L...', '..L.L...',
}
local function flamingo(img, x, base, pink, beak, leg, flip)
  for row, bits in ipairs(FLAMINGO) do
    for col = 1, #bits do
      local ch = bits:sub(col, col)
      local c = ch == 'P' and pink or ch == 'B' and beak or ch == 'L' and leg or nil
      if c then px(img, x + (flip and (#bits - col) or (col - 1)), base - #FLAMINGO + row - 1, c) end
    end
  end
end

-- A banyan: a wide crown on a stout trunk, with aerial roots dropped to the ground all around it.
local function banyan(img, cx, base, c)
  for _, lobe in ipairs({ { -30, 0, 10 }, { -18, -8, 13 }, { -2, -12, 15 }, { 14, -9, 13 }, { 28, -1, 11 },
    { -8, 2, 12 }, { 10, 3, 12 }, { -38, 6, 6 }, { 38, 5, 6 } }) do
    disc(img, cx + lobe[1], base - 56 + lobe[2], lobe[3], c)
  end
  rect(img, cx - 5, base - 50, 10, 50, c)
  rect(img, cx - 8, base - 6, 16, 6, c)
  for _, r in ipairs({ -34, -27, -19, -12, 13, 21, 29, 35 }) do rect(img, cx + r, base - 48, r % 2 == 0 and 2 or 1, 48, c) end
end

local function sceneGulf(time)
  local night = time == 'night'
  local p = palette(time,
    { '#4fbfe6', '#ffe3ae', '#f3f7f2', '#63b3a6', '#2b97a6', '#1c5560' },
    { '#0a0f30', '#3b2a5e', '#343a6a', '#1b3552', '#15304e', '#0a1a2c' })
  local lit = accent(night, '#fff3c4', '#ffd77a')
  local out = {}

  srand(1401)
  out[1] = sky(p[1], p[2], 10)
  if night then stars(out[1], 120) end

  -- Afternoon thunderheads stacked along the horizon.
  srand(1402)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 440, 60, 14) else sun(out.sun, 440, 66, 18, '#fffbe0', '#ffe9a8') end
  for _, cl in ipairs({ { 64, 88, 36 }, { 178, 128, 60 }, { 292, 72, 28 }, { 398, 150, 70 }, { 520, 92, 42 } }) do
    thunderhead(out[2], cl[1], 229, cl[2], cl[3], hex(p[3]))
  end
  for _, cl in ipairs({ { 252, 150, 46, 13 }, { 76, 128, 34, 10 }, { 508, 112, 40, 12 } }) do
    cumulus(out[2], cl[1], cl[2], cl[3], cl[4], hex(p[3]), mix(p[3], p[5], night and 0.25 or 0.14))
  end
  ground(out[2], 228, mix(p[3], p[5], 0.45))

  -- Mangrove islands.
  srand(1403)
  out[3] = layer()
  local keys = hills(out[3], 240, 5, hex(p[4]), 1.4, 3, 5)
  treeLine(out[3], keys, hex(p[4]), 3, 6, 6)

  srand(1404)
  out[4] = layer()
  water(out[4], 242, hex(p[5]), mix(p[5], '#ffffff', night and 0.16 or 0.45), 80)
  out.marks = { [4] = layer(), [5] = layer() }
  pier(out.marks[4], 96, 430, 232, 252, hex(p[6]), mix(p[6], p[5], 0.4), lit)
  local pink, leg = accent(night, '#ff8fa8', '#8c4a6a'), accent(night, '#ffb3c2', '#6f3d58')
  flamingo(out.marks[4], 30, 252, pink, hex(p[6]), leg, false)
  flamingo(out.marks[4], 46, 251, pink, hex(p[6]), leg, true)
  flamingo(out.marks[4], 62, 252, pink, hex(p[6]), leg, false)

  srand(1405)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  for _, x in ipairs({ 44, 130, 196, 322, 408 }) do
    palm(out[5], x + ri(-10, 10), 272, ri(62, 84), hex(p[6]), ri(-14, 14))
  end
  banyan(out.marks[5], 500, 272, hex(p[6]))
  -- Sea oats on the dune.
  for x = 4, W - 1, 9 do
    local gx, h = x + ri(0, 4), ri(8, 15)
    line(out[5], gx, 272, gx + ri(-3, 3), 250 - h, hex(p[6]))
    line(out[5], gx + 1, 272, gx + ri(-2, 5), 254 - h, hex(p[6]))
  end
  return out
end

-- ---------- Scene 7: Los Angeles ----------

local FONT = {
  H = { '1...1', '1...1', '1...1', '11111', '1...1', '1...1', '1...1' },
  O = { '.111.', '1...1', '1...1', '1...1', '1...1', '1...1', '.111.' },
  L = { '1....', '1....', '1....', '1....', '1....', '1....', '11111' },
  Y = { '1...1', '1...1', '.1.1.', '..1..', '..1..', '..1..', '..1..' },
  W = { '1...1', '1...1', '1...1', '1.1.1', '1.1.1', '11.11', '1...1' },
  D = { '1111.', '1...1', '1...1', '1...1', '1...1', '1...1', '1111.' },
}

-- The sign on the hillside. The real one runs level across the face of the hill with its letters slightly
-- staggered, so `top` is one row for the whole word (the lowest ground under it) and each letter steps a pixel.
local STAGGER = { 1, 0, 1, 2, 1, 0, 1, 2, 1 }
local function hollywood(img, x, top, c, post)
  local word = 'HOLLYWOOD'
  for i = 1, #word do
    local lx, ly = x + (i - 1) * 7, top + STAGGER[i]
    for row, bits in ipairs(FONT[word:sub(i, i)]) do
      for col = 1, 5 do
        if bits:sub(col, col) == '1' then px(img, lx + col - 1, ly + row - 1, c) end
      end
    end
    px(img, lx, ly + 7, post); px(img, lx + 4, ly + 7, post)
  end
end

local function sceneAngeles(time)
  local night = time == 'night'
  local p = palette(time,
    { '#5a3fa0', '#ffa27a', '#d583aa', '#ab5c99', '#703d83', '#3a2258' },
    { '#0e0a2a', '#4b245e', '#33265c', '#281d4c', '#1b143a', '#0f0a24' })
  local lit = accent(night, '#ffe3b8', '#ffd77a')
  local out = {}

  srand(1501)
  out[1] = sky(p[1], p[2], 10)
  if night then stars(out[1], 70) end

  -- The San Gabriels in the haze.
  srand(1502)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 500, 60, 13) else sun(out.sun, 500, 166, 24, '#fff1c9', '#ffc98a') end
  ridge(out[2], 226, 44, hex(p[3]), 0.5, 3, 7, 2)

  -- The Hollywood Hills and the sign.
  srand(1503)
  out[3] = layer()
  local slope = hills(out[3], 198, 18, hex(p[4]), 3.9, 2, 5)
  out.marks = { [3] = layer() }
  -- The sign goes on the highest stretch of hill left of downtown.
  local signX, signY = 40, H
  for x = 40, 300 do
    local y = footing(slope, x, x + 62)
    if y < signY then signX, signY = x, y end
  end
  hollywood(out.marks[3], signX, signY + 2, accent(night, '#fff6ee', '#d8cfe6'), mix(p[4], p[5], 0.6))
  -- Keep the houses and the palms in front clear of the sign, so all nine letters read.
  local function clearOfSign(x, w) return x + w < signX - 4 or x > signX + 66 end
  for _, x in ipairs({ 30, 96, 180, 390, 452, 540 }) do
    if clearOfSign(x, 12) then
      house(out[3], x, footing(slope, x, x + 12) + 8, 12, 5, mix(p[4], p[5], 0.35), mix(p[4], p[5], 0.6), lit)
    end
  end

  -- Downtown, and the flats running out to it.
  srand(1504)
  out[4] = layer()
  skyline(out[4], 214, 232, 16, 34, H, hex(p[5]), night and lit or mix(p[5], '#ffffff', 0.2), night and 0.3 or 0.4)
  for _, b in ipairs({ { 392, 176, 16 }, { 410, 150, 20 }, { 432, 168, 14 }, { 448, 188, 18 }, { 374, 196, 16 } }) do
    building(out[4], b[1], b[2], b[3], H, hex(p[5]), night and lit or mix(p[5], '#ffffff', 0.2), night and 0.4 or 0.5)
  end
  rect(out[4], 419, 138, 2, 12, hex(p[5]))
  for _, x in ipairs({ 40, 122, 206, 352, 520 }) do
    local px0, h, lean = x + ri(-8, 8), ri(40, 56), ri(-4, 4)
    if clearOfSign(px0 - 14, 28) then palm(out[4], px0, 240, h, hex(p[5]), lean) end
  end

  -- The boulevard: tall skinny palms and street lamps.
  srand(1505)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  for _, x in ipairs({ 28, 100, 172, 244, 316, 388, 460, 532 }) do
    palm(out[5], x + ri(-5, 5), 272, ri(92, 118), hex(p[6]), ri(-6, 6))
  end
  rect(out[5], 0, 246, W, 2, hex(p[6]))
  for x = 2, W - 1, 8 do rect(out[5], x, 246, 1, 26, hex(p[6])) end
  for _, x in ipairs({ 64, 208, 352, 496 }) do lamp(out[5], x, 272, 54, hex(p[6]), lit) end
  return out
end

-- ---------- Scene 11: Yosemite ----------

-- Half Dome as it stands over the valley: the sheer north-west face on the left, in shadow, and the rounded
-- back falling away to a shoulder on the right. `s` scales its width.
local function halfDome(img, apex, peak, base, c, shade, s)
  local h = base - peak
  s = s or 1
  for x = math.floor(apex - 110 * s), math.floor(apex + 170 * s) do
    local dx = (x - apex) / s
    local y
    if dx < -18 then
      -- The apron of talus under the face.
      local v = math.min(1, (-18 - dx) / 92)
      y = peak + 3 + h * (0.56 + 0.44 * (1 - (1 - v) ^ 2))
    elseif dx < -5 then
      y = peak + 3 + h * 0.56 * ((-5 - dx) / 13) ^ 0.9
    elseif dx <= 0 then
      y = peak - dx * 0.6
    elseif dx < 112 then
      y = peak + h * 0.74 * (1 - math.sqrt(1 - (dx / 114) ^ 2))
    else
      y = peak + h * 0.6 + (dx - 112) * h * 0.4 / 58
    end
    y = math.floor(math.min(y, base))
    rect(img, x, y, 1, H - y, c)
    if dx >= -18 and dx < 0 then
      local foot = math.floor(peak + h * 0.62 - (dx + 18) * 0.8)
      if foot > y then rect(img, x, y, 1, foot - y, shade) end
    end
  end
end

-- El Capitan: a long rise to the summit, then the Nose, a sheer prow with its far side in shadow.
local function elCapitan(img, x, top, base, c, shade)
  for dx = 0, 178 do
    local y
    if dx < 30 then
      y = base - (base - top - 22) * (dx / 30) ^ 0.7
    elseif dx < 122 then
      y = top + 22 - 22 * ((dx - 30) / 92) ^ 0.8 + 1.5 * math.sin(dx * 0.13)
    elseif dx < 134 then
      y = top + (dx - 122) * 0.6
    elseif dx < 144 then
      y = top + 7 + (base - 37 - top) * (dx - 134) / 10
    else
      y = base - 30 + (dx - 144) * 0.9
    end
    y = math.floor(y)
    rect(img, x + dx, y, 1, H - y, c)
    -- Right of the Nose the wall faces away from the light.
    if dx >= 100 and dx < 144 then
      local foot = base - 34 - (dx - 100) // 3
      if foot > y + 2 then rect(img, x + dx, y + 2, 1, foot - y - 2, shade) end
    end
  end
  for _, crack in ipairs({ { 48, 34 }, { 66, 58 }, { 84, 44 } }) do
    rect(img, x + crack[1], top + 34, 1, crack[2], shade)
  end
end

-- Cathedral Rocks and Bridalveil Fall, across the valley from El Capitan: the rocks' two summits, the notch of
-- the hanging valley the fall drops from, and the Leaning Tower beyond it. { dx, rows below `top` } corners.
local CATHEDRAL = {
  { 0, 110 }, { 14, 62 }, { 24, 54 }, { 31, 8 }, { 37, 0 }, { 43, 5 }, { 47, 13 }, { 51, 9 }, { 56, 8 },
  { 60, 13 }, { 64, 29 }, { 72, 31 }, { 75, 19 }, { 85, 22 }, { 92, 48 }, { 104, 110 },
}
local function bridalveil(img, x, top, base, c, shade, water, mist)
  local scale = (base - top) / 110
  local function skyline(dx)
    for i = 2, #CATHEDRAL do
      local a, b = CATHEDRAL[i - 1], CATHEDRAL[i]
      if dx <= b[1] then return math.floor(top + (a[2] + (b[2] - a[2]) * (dx - a[1]) / (b[1] - a[1])) * scale) end
    end
    return base
  end
  for dx = 0, 104 do
    local y = skyline(dx)
    rect(img, x + dx, y, 1, H - y, c)
    -- The recess the fall drops into, and the tower's wall, face away from the light.
    if dx >= 58 and dx < 92 then
      local foot = base - 30 - (dx - 58) // 3
      if foot > y + 2 then rect(img, x + dx, y + 2, 1, foot - y - 2, shade) end
    end
  end
  -- The fall: a thin ribbon off the lip, spreading and leaning downwind as it comes down, into its own mist.
  local lip = skyline(68) + 1
  for y = lip, base - 4 do
    local t = (y - lip) / (base - 4 - lip)
    local fx = x + 67 + math.floor(t * 3 + 0.5)
    rect(img, fx, y, t < 0.3 and 2 or 3, 1, water)
    if t > 0.3 and y % 2 == 0 then px(img, fx + 3, y, mist) end
    if t > 0.55 and y % 3 == 0 then px(img, fx - 1, y, mist) end
  end
  rect(img, x + 66, base - 8, 10, 4, mist)
end

local function sceneYosemite(time)
  local night = time == 'night'
  local p = palette(time,
    { '#62aee8', '#e4f2f4', '#c2ccd8', '#929fb2', '#4a7663', '#213f36' },
    { '#060d24', '#1b2c4e', '#2a3552', '#1f2944', '#132c26', '#0a1b18' })
  local out = {}

  srand(1601)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 170) end

  srand(1602)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 262, 50, 14) else sun(out.sun, 262, 56, 16, '#fffbe6', '#fff2c2') end
  out.marks = { [2] = layer(), [3] = layer() }
  out.behind = { [2] = true }
  -- As from Tunnel View: Half Dome far up the valley between El Capitan and the fall, smaller than either
  -- and softened by the haze.
  halfDome(out.marks[2], 330, 132, 250, mix(p[3], p[2], 0.3), mix(p[3], p[4], 0.25), 0.62)
  ridge(out[2], 236, 40, mix(p[3], p[4], 0.3), 1.1, 2, 5, 3)

  -- The valley wall.
  srand(1603)
  out[3] = layer()
  local wall = ridge(out[3], 240, 34, hex(p[4]), 2.6, 3, 4, 2)
  elCapitan(out.marks[3], 36, 104, 238, hex(p[4]), mix(p[4], p[5], 0.3))
  bridalveil(out.marks[3], 456, 128, 238, hex(p[4]), mix(p[4], p[5], 0.3),
    night and mix(p[4], '#d6e4ff', 0.55) or hex('#f6fcff'), mix(p[4], night and '#d6e4ff' or '#f6fcff', night and 0.25 or 0.5))
  for x = 6, W - 1, 13 do
    local tx = x + ri(-3, 3)
    pine(out[3], tx, footing(wall, tx, tx + 1) + 2, ri(9, 14), hex(p[4]))
  end

  -- The forest on the valley floor.
  srand(1604)
  out[4] = layer()
  local floor = hills(out[4], 246, 4, hex(p[5]), 0.7, 2, 6)
  for x = 0, W - 1, 9 do
    local tx = x + ri(-3, 3)
    pine(out[4], tx, footing(floor, tx, tx + 1), ri(24, 46), hex(p[5]))
  end

  -- The meadow: a few great pines and boulders.
  srand(1605)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  for _, x in ipairs({ 36, 158, 286, 344, 478 }) do pine(out[5], x + ri(-8, 8), 272, ri(86, 124), hex(p[6])) end
  for _, x in ipairs({ 104, 230, 420, 540 }) do disc(out[5], x, 268, ri(11, 17), hex(p[6])) end
  for x = 2, W - 1, 5 do rect(out[5], x + ri(0, 2), ROADSIDE - ri(2, 6), 1, 24, hex(p[6])) end
  return out
end

-- ---------- Scene 12: New York City ----------

local function empireState(img, cx, base, h, c, lit)
  local top = base - h
  rect(img, cx - 14, base - h * 0.5, 29, h * 0.5, c)
  rect(img, cx - 11, base - h * 0.72, 23, h * 0.24, c)
  rect(img, cx - 8, base - h * 0.8, 17, h * 0.1, c)
  rect(img, cx - 5, base - h * 0.85, 11, h * 0.06, c)
  rect(img, cx - 2, base - h * 0.9, 5, h * 0.06, c)
  rect(img, cx, top, 1, h * 0.11, c)
  for y = math.floor(base - h * 0.7), WINDOW_FLOOR, 5 do
    for x = cx - 9, cx + 8, 4 do
      if rnd() < 0.45 then rect(img, x, y, 2, 3, lit) end
    end
  end
  rect(img, cx - 5, base - h * 0.85, 11, 1, lit)
  rect(img, cx - 2, base - h * 0.9, 5, 1, lit)
end

local function chrysler(img, cx, base, h, c, crown)
  local top = base - h
  rect(img, cx - 9, base - h * 0.7, 19, h * 0.7, c)
  rect(img, cx - 12, base - h * 0.3, 25, h * 0.3, c)
  local crownTop, crownBase = math.floor(top + h * 0.1), math.floor(base - h * 0.7)
  taper(img, cx, crownTop, crownBase, function(t) return 1 + 8 * t ^ 0.75 end, c)
  -- The sunburst: a lit arc on each tier of the crown.
  for tier = 0, 4 do
    local y = crownTop + 4 + tier * math.floor((crownBase - crownTop - 4) / 5)
    local hw = math.floor(8 * ((y - crownTop) / (crownBase - crownTop)) ^ 0.75)
    rect(img, cx - hw, y, 2 * hw + 1, 1, crown)
  end
  rect(img, cx, top, 1, h * 0.1, c)
end

-- A wooden water tank on a roof.
local function waterTank(img, x, roof, c)
  rect(img, x, roof - 4, 1, 4, c); rect(img, x + 6, roof - 4, 1, 4, c)
  rect(img, x - 1, roof - 12, 9, 8, c)
  for i = 0, 2 do rect(img, x - 1 + i * 2, roof - 13 - i, 9 - i * 4, 1, c) end
end

-- The Brooklyn Bridge across the East River, in its own proportions: side spans a little over half the main
-- span, two massive granite towers each pierced by a pair of tall pointed arches, and the deck through them.
-- The main cables dip to the deck mid-span and sag down the side spans into the stone anchorages; under them
-- run the vertical suspenders, and fanning out from each tower top the diagonal stays that cross them, the web
-- that marks this bridge out from any other. Stone approaches on arches carry the deck to the shore.
local function brooklynBridge(img, x0, x1, deck, water, stone, shade, cable, lights)
  local a0, a1 = x0 + 34, x1 - 34
  local main = math.floor((a1 - a0) / 2.18)
  local t1 = a0 + math.floor((a1 - a0 - main) / 2)
  local t2 = t1 + main
  local top = deck - math.max(38, math.floor(main * 0.3))
  local hang = top + 8

  local function main_cable(x)
    if x <= t1 then
      local u = (x - a0) / (t1 - a0)
      return deck - 4 + (hang - deck + 4) * u + 7 * 4 * u * (1 - u)
    elseif x >= t2 then
      local u = (a1 - x) / (a1 - t2)
      return deck - 4 + (hang - deck + 4) * u + 7 * 4 * u * (1 - u)
    end
    local u = (x - t1) / main
    return deck - 3 - (deck - 3 - hang) * (2 * u - 1) ^ 2
  end

  -- Diagonal stays, fanning from each tower top down to the deck on both sides.
  for _, tx in ipairs({ t1, t2 }) do
    for k = 1, 7 do
      for _, side in ipairs({ -1, 1 }) do
        line(img, tx + side * 6, hang + 2, tx + side * (12 + k * 11), deck - 1, cable)
      end
    end
  end
  -- Main cables and suspenders.
  for x = a0, a1 do
    local y = math.floor(main_cable(x))
    rect(img, x, y, 1, 2, cable)
    if (x - a0) % 4 == 0 and y + 2 < deck then rect(img, x, y + 2, 1, deck - y - 2, cable) end
  end
  if lights then
    for x = a0 + 4, a1 - 4, 8 do px(img, x, math.floor(main_cable(x)), lights) end
  end

  -- The deck, its truss, and the stone approaches on arches to each shore.
  rect(img, x0, deck, x1 - x0 + 1, 3, stone)
  rect(img, a0, deck + 3, a1 - a0 + 1, 2, shade)
  for x = a0, a1, 3 do px(img, x, deck + 3 + (x // 3) % 2, stone) end
  for _, span in ipairs({ { x0, a0 }, { a1, x1 } }) do
    rect(img, span[1], deck + 3, span[2] - span[1] + 1, water - deck + 6, stone)
    for ax = span[1] + 4, span[2] - 10, 12 do
      for y = deck + 9, water + 5 do
        local r = math.max(0, 4 - (y - deck - 9))
        rect(img, ax + r // 2, y, 8 - r, 1, CLEAR)
      end
    end
  end
  -- The anchorages: great blocks of stone at each end of the cables.
  for _, ax in ipairs({ a0, a1 }) do
    rect(img, ax - 12, deck - 10, 25, water - deck + 16, stone)
    rect(img, ax - 13, deck - 12, 27, 2, stone)
    rect(img, ax + 6, deck - 10, 7, water - deck + 16, shade)
  end

  -- The towers: tapering granite, a cornice on top, two tall pointed arches, and a stone pier in the river.
  for _, tx in ipairs({ t1, t2 }) do
    rect(img, tx - 17, water - 2, 35, 10, stone)
    for y = top, water - 1 do
      local hw = 12 + math.floor((y - top) / 30)
      rect(img, tx - hw, y, 2 * hw + 1, 1, stone)
      rect(img, tx + hw - 2, y, 3, 1, shade)
    end
    rect(img, tx - 14, top - 3, 29, 3, stone)
    rect(img, tx - 13, top + 2, 27, 1, shade)
    -- Each arch: straight sides from just above the deck, closing to a point.
    for _, ax in ipairs({ tx - 8, tx + 3 }) do
      local w, archTop = 6, top + 14
      for y = archTop, deck - 1 do
        local d = y - archTop
        local hw = d < 6 and math.floor(d / 2) or 3
        if hw > 0 or d == 0 then rect(img, ax + 3 - hw, y, math.max(1, 2 * hw), 1, CLEAR) end
      end
    end
    rect(img, tx - 15, deck - 1, 31, 4, stone)
  end
end

-- The Statue of Liberty on her island: the star fort, the granite pedestal, the robed figure with her torch
-- held high in her right hand and the tablet in her left, and the crown's rays. `stone` and `copper` are the
-- pedestal and the green of the statue, `flame` the torch.
local function liberty(img, cx, base, ground, stone, stoneShade, copper, copperShade, flame)
  rect(img, cx - 30, base - 3, 61, 3, ground)
  for i = 0, 3 do rect(img, cx - 26 + i * 2, base - 4 - i, 53 - i * 4, 1, ground) end
  -- Fort Wood's walls, then the pedestal: a stepped base, the shaft, and its cornice.
  rect(img, cx - 18, base - 13, 37, 6, stone)
  rect(img, cx + 8, base - 13, 11, 6, stoneShade)
  rect(img, cx - 11, base - 17, 23, 4, stone)
  rect(img, cx - 8, base - 37, 17, 20, stone)
  rect(img, cx + 3, base - 37, 6, 20, stoneShade)
  rect(img, cx - 10, base - 39, 21, 2, stone)
  for y = base - 34, base - 22, 6 do rect(img, cx - 6, y, 2, 3, stoneShade) end
  -- The figure: robes from her feet up to the shoulders, the head and the crown.
  local feet, shoulders = base - 39, base - 62
  for y = shoulders, feet - 1 do
    local hw = math.floor(3 + 2 * (y - shoulders) / (feet - shoulders))
    rect(img, cx - hw, y, 2 * hw + 1, 1, copper)
    rect(img, cx + hw - 1, y, 2, 1, copperShade)
  end
  for y = shoulders + 4, feet - 2, 3 do px(img, cx - 1 + (y % 2), y, copperShade) end
  rect(img, cx - 2, shoulders - 6, 5, 6, copper)
  rect(img, cx + 1, shoulders - 6, 2, 6, copperShade)
  for _, ray in ipairs({ { -4, 1 }, { -3, -1 }, { -1, -2 }, { 1, -2 }, { 3, -1 }, { 4, 1 } }) do
    px(img, cx + ray[1], shoulders - 7 + ray[2], copper)
  end
  -- Her right arm (on our left) raised with the torch; the tablet in the crook of her left.
  line(img, cx - 3, shoulders + 1, cx - 6, shoulders - 15, copper)
  line(img, cx - 2, shoulders + 1, cx - 5, shoulders - 15, copper)
  rect(img, cx - 7, shoulders - 19, 4, 4, copper)
  rect(img, cx - 7, shoulders - 23, 4, 4, flame)
  px(img, cx - 6, shoulders - 24, flame)
  rect(img, cx + 3, shoulders + 3, 3, 8, copperShade)
end

-- One World Trade Center: a square base, then the tower narrowing as it rises, its corners chamfered into
-- the long triangles that make it read as an octagon halfway up, and the spire.
local function oneWorld(img, cx, base, h, c, facet, spire)
  local top = base - h
  rect(img, cx - 11, base - 22, 23, 22, c)
  for y = top, base - 23 do
    local t = (y - top) / (base - 23 - top)
    local hw = math.floor(5 + 6 * t)
    rect(img, cx - hw, y, 2 * hw + 1, 1, c)
    -- The chamfered faces: a triangle on each side, wide at the top and gone at the base.
    local fw = math.floor((hw + 1) * (1 - t) * 0.8)
    if fw > 0 then
      rect(img, cx - hw, y, fw, 1, facet)
      rect(img, cx + hw - fw + 1, y, fw, 1, facet)
    end
  end
  rect(img, cx - 6, top - 2, 13, 2, c)
  rect(img, cx, top - 34, 1, 32, spire)
  rect(img, cx - 1, top - 6, 3, 4, spire)
end

local function sceneNewYork(time)
  local night = time == 'night'
  local p = palette(time,
    { '#7db8e2', '#fbe8c8', '#a6b7bd', '#7b9198', '#526a71', '#2b3d43' },
    { '#060b16', '#1a2a3c', '#1c2c36', '#15242c', '#0f1c22', '#081316' })
  local litChance = night and 0.42 or 0.5
  local function windows(i) return night and hex('#ffd77a') or mix(p[i], '#ffffff', 0.22) end
  local out = {}

  srand(1701)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 70) end

  -- Midtown.
  srand(1702)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 92, 56, 13) else sun(out.sun, 92, 64, 15, '#fffbe8', '#ffeec4') end
  skyline(out[2], 128, 196, 12, 26, H, hex(p[3]), windows(3), litChance * 0.5)
  out.marks = { [2] = layer(), [3] = layer(), [4] = layer() }
  empireState(out.marks[2], 214, 236, 186, mix(p[3], p[4], 0.35), windows(3))
  chrysler(out.marks[2], 398, 236, 160, mix(p[3], p[4], 0.35), night and hex('#ffe9b0') or mix(p[3], '#ffffff', 0.55))

  -- Lower Manhattan, and One World Trade Center over it.
  srand(1703)
  out[3] = layer()
  skyline(out[3], 156, 210, 16, 34, H, hex(p[4]), windows(4), litChance)
  oneWorld(out.marks[3], 300, 236, 148, mix(p[4], p[5], 0.25), night and mix(p[4], '#9ad8ff', 0.25) or mix(p[4], '#ffffff', 0.3),
    night and hex('#e8f0ff') or mix(p[4], p[5], 0.5))

  -- The harbour: the Brooklyn Bridge from the bank at the tile's left end to a bank in the middle, and out in
  -- the water past it, the Statue of Liberty, so the bridge never comes round straight after itself.
  srand(1704)
  out[4] = layer()
  water(out[4], 226, night and hex('#13232c') or mix(p[4], p[5], 0.4), night and hex('#3a5866') or mix(p[4], '#ffffff', 0.35), 60)
  for x = 0, W - 1 do
    local d = math.min(x, W - x)
    if d < 40 then
      local y = math.floor(214 + (d / 40) ^ 2 * 16)
      rect(out[4], x, y, 1, H - y, hex(p[5]))
    end
    -- The Brooklyn bank, under the bridge's far end.
    local b = math.abs(x - 392)
    if b < 36 then
      local y = math.floor(216 + (b / 36) ^ 2 * 14)
      rect(out[4], x, y, 1, H - y, hex(p[5]))
    end
  end
  -- By night the stone is floodlit: lighter than the city behind it, or the bridge is lost among the windows.
  brooklynBridge(out.marks[4], 16, 384, 206, 228,
    night and hex('#6a7478') or mix('#c9b99a', p[5], 0.3), night and hex('#48545a') or mix('#c9b99a', p[6], 0.5),
    night and hex('#8a969a') or mix(p[5], p[6], 0.55), night and hex('#ffe9b0') or nil)
  liberty(out.marks[4], 488, 229, hex(p[5]),
    night and hex('#7c8288') or mix('#c9b99a', p[5], 0.3), night and hex('#5a6066') or mix('#c9b99a', p[6], 0.45),
    night and hex('#7fb3a6') or hex('#6fa898'), night and hex('#557f76') or hex('#4c7f72'), hex('#ffcf5a'))

  -- A street of brownstones, with water tanks on the roofs.
  srand(1705)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  local x = 0
  while x < W - 30 do
    local w, top = ri(34, 50), ri(226, 240)
    rect(out[5], x, top, w, H - top, hex(p[6]))
    rect(out[5], x - 1, top - 2, w + 2, 2, hex(p[6]))
    for wx = x + 4, x + w - 7, 8 do
      if rnd() < 0.5 then rect(out[5], wx, top + 4, 3, 5, night and mix('#ffb86b', p[6], 0.5) or mix(p[6], '#ffffff', 0.18)) end
    end
    if rnd() < 0.55 then waterTank(out[5], x + ri(4, w - 14), top - 2, hex(p[6])) end
    x = x + w + ri(0, 4)
  end
  rect(out[5], x, 242, W - x, H - 242, hex(p[6]))
  for _, lx in ipairs({ 70, 214, 358, 502 }) do lamp(out[5], lx, 272, 60, hex(p[6]), night and hex('#ffd77a') or mix(p[6], '#ffffff', 0.3)) end
  return out
end

-- ---------- Scene 13: the Great Smoky Mountains ----------

local function cabin(img, x, base, wall, roof, stone, lit, smoke)
  rect(img, x, base - 13, 34, 13, wall)
  for y = base - 11, base - 2, 3 do rect(img, x, y, 34, 1, roof) end
  for i = 0, 8 do rect(img, x - 4 + i * 2, base - 14 - i, 42 - i * 4, 1, roof) end
  rect(img, x + 26, base - 28, 6, 15, stone)
  rect(img, x + 5, base - 10, 6, 6, lit)
  rect(img, x + 16, base - 10, 5, 10, lit)
  rect(img, x + 16, base - 10, 5, 1, roof)
  -- Porch.
  rect(img, x - 8, base - 12, 9, 1, roof)
  rect(img, x - 8, base - 12, 1, 12, wall)
  for i, puff in ipairs({ { 30, -33, 3 }, { 34, -41, 4 }, { 31, -51, 5 }, { 37, -62, 6 } }) do
    disc(img, x + puff[1], base + puff[2], puff[3], smoke(110 - i * 20))
  end
end

local function sceneSmokies(time)
  local night = time == 'night'
  local p = palette(time,
    { '#93c2e6', '#f4ecdc', '#aabfd8', '#809dc2', '#5778a0', '#2e4962' },
    { '#070c20', '#1c2a4a', '#22324f', '#1a2843', '#111d35', '#0a1425' })
  local lit = accent(night, '#ffe9b8', '#ffd77a')
  local mist = night and '#2d4268' or '#f4ecdc'
  local out = {}

  srand(1801)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 160) end

  -- Ridge after ridge, each paler than the one in front, with mist lying between them.
  srand(1802)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 424, 62, 15) else sun(out.sun, 424, 76, 17, '#fffbe6', '#fff0c4') end
  local farthest = hills(out[2], 150, 24, mix(p[3], mist, 0.45), 0.3, 1, 3)
  hazeFill(out[2], farthest, blend(p[3], mist, 0.45), mist, 52)
  local far = hills(out[2], 180, 20, hex(p[3]), 2.2, 2, 3)
  hazeFill(out[2], far, p[3], mist, 50)

  srand(1803)
  out[3] = layer()
  local middle = hills(out[3], 206, 18, hex(p[4]), 4.4, 2, 5)
  treeLine(out[3], middle, hex(p[4]), 2, 4, 5)
  hazeFill(out[3], function(x) return middle(x) + 3 end, p[4], mist, 46)

  srand(1804)
  out[4] = layer()
  local near = hills(out[4], 236, 10, hex(p[5]), 1.1, 3, 4)
  treeLine(out[4], near, hex(p[5]), 3, 6, 6)
  out.marks = { [4] = layer() }
  cabin(out.marks[4], 300, footing(near, 292, 334), mix(p[5], p[6], 0.55), hex(p[6]), mix(p[5], p[6], 0.3), lit,
    function(a) return night and pc.rgba(150, 165, 200, a // 2) or pc.rgba(255, 255, 255, a) end)

  -- A split-rail fence and the autumn woods.
  srand(1805)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  local leaves = night and { '#6b3a2a', '#6a2b30', '#75592c' } or { '#e8823a', '#cf4a3c', '#ecb84a' }
  local lights = night and { '#8a5038', '#8a3b40', '#957338' } or { '#f6a865', '#e87060', '#f8d77c' }
  for i, x in ipairs({ 34, 132, 214, 420, 528 }) do
    local tx, k = x + ri(-8, 8), (i - 1) % 3 + 1
    roundTree(out[5], tx, 272, ri(3, 4), hex(p[6]), hex(leaves[k]), hex(lights[k]), 13)
  end
  for x = 0, W - 1, 24 do
    rect(out[5], x, 240, 2, 32, hex(p[6]))
    line(out[5], x, 244, x + 24, 247, hex(p[6]))
    line(out[5], x, 250, x + 24, 246, hex(p[6]))
  end
  if night then
    -- The synchronous fireflies, down among the trees: any higher and they read as more stars. Drawn last so
    -- the extra random numbers cannot shift anything else.
    for _ = 1, 45 do
      local fx, fy = ri(0, W - 1), ri(222, 250)
      px(out[5], fx, fy, hex('#eaff8a'))
      px(out[5], fx + 1, fy, hex('#eaff8a', 110)); px(out[5], fx - 1, fy, hex('#eaff8a', 110))
      px(out[5], fx, fy + 1, hex('#eaff8a', 110)); px(out[5], fx, fy - 1, hex('#eaff8a', 110))
    end
  end
  return out
end

-- ---------- Scene 14: Seattle ----------

-- Mount Rainier as Seattle sees it: a broad, lopsided massif, not a cone. The summit dome is in the middle,
-- Liberty Cap is the second hump to its right, and Little Tahoma is the sharp tooth on the left shoulder.
-- Each point is { px from the centre, height as a fraction of the whole }.
local RAINIER = {
  { -168, 0 }, { -128, 0.17 }, { -100, 0.38 }, { -89, 0.53 }, { -81, 0.46 }, { -62, 0.66 }, { -36, 0.9 }, { -14, 1 },
  { 2, 0.99 }, { 14, 0.94 }, { 28, 0.97 }, { 44, 0.86 }, { 70, 0.6 }, { 104, 0.32 }, { 140, 0.12 }, { 168, 0 },
}
local function rainier(img, cx, peak, base, halfWidth, c, snow, rock)
  local h, k = base - peak, halfWidth / 168
  local function rise(dx)
    dx = dx / k
    for i = 2, #RAINIER do
      local a, b = RAINIER[i - 1], RAINIER[i]
      if dx <= b[1] then return a[2] + (b[2] - a[2]) * (dx - a[1]) / (b[1] - a[1]) end
    end
    return 0
  end
  for dx = -halfWidth, halfWidth do
    -- Rounded off a little, so the summit reads as ice domes and not as corners.
    local f = (rise(dx - 2) + rise(dx - 1) + 2 * rise(dx) + rise(dx + 1) + rise(dx + 2)) / 6
    local y = math.floor(base - h * f)
    rect(img, cx + dx, y, 1, H - y, c)
    -- Glaciers down to an even line of tongues.
    local snowLine = peak + math.floor(h * 0.36 + 4 * math.abs((dx * 0.09) % 2 - 1) + 2 * math.abs((dx * 0.27) % 2 - 1)
      + 1.5 * math.sin(dx * 0.6))
    if y < snowLine then rect(img, cx + dx, y, 1, snowLine - y, snow) end
    -- The snow thins out down the slope instead of stopping on a line: dithered over the rows below. Only
    -- below the snow line itself, so the flanks lower down, which lie under it already, get none.
    for k = 0, 13 do
      local yy = snowLine + k
      if yy >= y and (BAYER[yy % 4 + 1][(cx + dx) % 4 + 1] + 0.5) / 16 < 1 - k / 14 then px(img, cx + dx, yy, snow) end
    end
  end
  -- Rock ribs showing through the ice: the Willis Wall under Liberty Cap, and the cleavers either side.
  for _, rib in ipairs({ { 22, 0.16, 20, 1 }, { 30, 0.2, 14, 1 }, { -30, 0.24, 22, -1 }, { 52, 0.36, 16, 1 }, { -58, 0.42, 12, -1 } }) do
    for i = 0, rib[3] do
      rect(img, cx + rib[1] * k + i * rib[4] * 0.45, peak + h * rib[2] + i, 2, 1, rock)
    end
  end
end

local function spaceNeedle(img, cx, base, h, c, lit)
  local top = base - h
  local saucer = top + math.floor(h * 0.16)
  -- Three legs pinched to a waist, then flaring under the saucer.
  for y = saucer + 8, base - 1 do
    local t = (y - saucer - 8) / (base - saucer - 8)
    local hw = math.floor(2 + 9 * math.abs(t - 0.42) ^ 1.6 * (t > 0.42 and 2.4 or 3.2))
    rect(img, cx - hw, y, 2, 1, c); rect(img, cx + hw - 1, y, 2, 1, c)
    px(img, cx, y, c)
    if (y - saucer) % 14 == 0 then rect(img, cx - hw, y, 2 * hw + 1, 1, c) end
  end
  for i, w in ipairs({ 9, 19, 29, 31, 25, 15, 9 }) do rect(img, cx - w // 2, saucer + i, w, 1, c) end
  rect(img, cx - 14, saucer + 3, 29, 1, lit)
  rect(img, cx - 5, saucer - 3, 11, 4, c)
  rect(img, cx - 2, saucer - 6, 5, 3, c)
  rect(img, cx, top, 1, saucer - 6 - top, c)
end

local function sceneSeattle(time)
  local night = time == 'night'
  local p = palette(time,
    { '#8fb1c8', '#e8eee2', '#b6c8d4', '#86a2b4', '#4b7480', '#234650' },
    { '#06121c', '#17323f', '#1e3644', '#162c39', '#0e2129', '#08161c' })
  local litChance = night and 0.4 or 0.5
  local function windows(i) return night and hex('#ffd77a') or mix(p[i], '#ffffff', 0.22) end
  local out = {}

  srand(1901)
  out[1] = sky(p[1], p[2], 8)
  if night then stars(out[1], 80) end

  srand(1902)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 470, 56, 13) else sun(out.sun, 470, 62, 15, '#fffdf0', '#f6f2d8') end
  out.marks = { [2] = layer(), [3] = layer() }
  out.behind = { [2] = true }
  rainier(out.marks[2], 176, 86, 240, 168, mix(p[3], p[4], 0.3), night and hex('#c3cde0') or hex('#ffffff'),
    mix(p[4], p[5], 0.35))
  hills(out[2], 232, 7, mix(p[3], p[4], 0.4), 0.8, 2, 5)

  -- Downtown and the Needle.
  srand(1903)
  out[3] = layer()
  skyline(out[3], 160, 212, 16, 32, H, hex(p[4]), windows(4), litChance)
  spaceNeedle(out.marks[3], 410, 236, 150, night and hex('#3a5868') or mix(p[4], p[5], 0.45), night and hex('#ffe9b0') or mix(p[4], '#ffffff', 0.5))

  -- Evergreen hills above the Sound.
  srand(1904)
  out[4] = layer()
  local bluff = hills(out[4], 244, 6, hex(p[5]), 3.3, 2, 5)
  for x = 0, W - 1, 10 do
    local tx = x + ri(-3, 3)
    pine(out[4], tx, footing(bluff, tx, tx + 1), ri(18, 38), hex(p[5]))
  end

  -- The waterfront: pier pilings, mooring lines and a few big firs.
  srand(1905)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  for _, x in ipairs({ 24, 250, 300, 524 }) do pine(out[5], x + ri(-6, 6), 272, ri(78, 110), hex(p[6])) end
  for x = 70, 220, 30 do rect(out[5], x, 236 + ri(0, 3), 5, 36, hex(p[6])) end
  for x = 350, 500, 30 do rect(out[5], x, 236 + ri(0, 3), 5, 36, hex(p[6])) end
  rect(out[5], 66, 244, 163, 3, hex(p[6])); rect(out[5], 346, 244, 163, 3, hex(p[6]))
  for _, x in ipairs({ 146, 426 }) do lamp(out[5], x, 244, 30, hex(p[6]), night and hex('#ffd77a') or mix(p[6], '#ffffff', 0.3)) end
  return out
end

-- ---------- Scene 15: Washington DC ----------

-- The Monument: a plain shaft, a tenth as wide as it is tall, under a small pyramid; its right face in shade.
local function obelisk(img, cx, base, h, c, shade)
  local top = base - h
  for y = top + 6, base - 1 do
    local hw = (y - top) * 2 < h and 3 or 4
    rect(img, cx - hw, y, 2 * hw + 1, 1, c)
    rect(img, cx + 1, y, hw, 1, shade)
  end
  for i = 0, 5 do
    rect(img, cx - i // 2, top + i, 2 * (i // 2) + 1, 1, c)
    if i >= 2 then rect(img, cx + 1, top + i, i // 2, 1, shade) end
  end
end

local function capitol(img, cx, base, c, shade, lit)
  -- Wings and the central block, on a terrace.
  rect(img, cx - 62, base - 4, 125, 4, shade)
  rect(img, cx - 58, base - 16, 34, 12, c); rect(img, cx + 25, base - 16, 34, 12, c)
  rect(img, cx - 26, base - 18, 53, 14, c)
  rect(img, cx - 60, base - 18, 38, 2, shade); rect(img, cx + 23, base - 18, 38, 2, shade)
  for x = cx - 56, cx + 56, 3 do
    if math.abs(x - cx) > 28 or math.abs(x - cx) < 20 then rect(img, x, base - 14, 1, 9, shade) end
  end
  for i = 0, 4 do rect(img, cx - 20 + i * 4, base - 19 - i, 41 - i * 8, 1, c) end
  -- The drum, the dome and the lantern.
  rect(img, cx - 15, base - 34, 31, 12, c)
  for x = cx - 14, cx + 14, 3 do rect(img, x, base - 32, 1, 8, shade) end
  rect(img, cx - 17, base - 36, 35, 2, shade)
  for y = 0, 21 do
    local hw = math.floor(15 * math.sqrt(1 - (y / 22) ^ 2))
    rect(img, cx - hw, base - 37 - y, 2 * hw + 1, 1, c)
    rect(img, cx + hw // 2, base - 37 - y, hw - hw // 2 + 1, 1, shade)
  end
  rect(img, cx - 3, base - 66, 7, 8, c)
  rect(img, cx - 1, base - 64, 3, 4, lit)
  rect(img, cx - 2, base - 68, 5, 2, c)
  rect(img, cx, base - 74, 1, 6, c)
end

local function sceneCapital(time)
  local night = time == 'night'
  local p = palette(time,
    { '#7ebfee', '#ffe2ea', '#cdc1da', '#aa98be', '#786690', '#463a5c' },
    { '#0c0a24', '#33265a', '#2d2552', '#231c44', '#191434', '#0e0b20' })
  local lit = accent(night, '#fff3c4', '#ffd77a')
  local marble, shade = accent(night, '#fbf7f0', '#e6dcc6'), accent(night, '#dcd5cc', '#b3a78e')
  local out = {}

  srand(2001)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 110) end

  srand(2002)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 290, 56, 14) else sun(out.sun, 290, 62, 16, '#fffbe8', '#ffeed0') end
  -- Nothing in this city stands taller than the Capitol, so the far side is only trees.
  local far = hills(out[2], 204, 4, hex(p[3]), 1.9, 2, 5)
  treeLine(out[2], far, hex(p[3]), 3, 6, 6)

  -- The Mall: the Monument and the Capitol.
  srand(2003)
  out[3] = layer()
  local mall = hills(out[3], 211, 2, hex(p[4]), 0.4, 1, 3)
  treeLine(out[3], mall, hex(p[4]), 3, 5, 9)
  out.marks = { [3] = layer() }
  obelisk(out.marks[3], 150, footing(mall, 144, 156), 98, marble, shade)
  capitol(out.marks[3], 404, footing(mall, 342, 466), marble, shade, lit)

  -- Cherry trees around the Tidal Basin.
  srand(2004)
  out[4] = layer()
  local basin = hills(out[4], 246, 3, hex(p[5]), 2.9, 2, 4)
  local leaf, light = accent(night, '#ffa6c6', '#8a4a78'), accent(night, '#ffd9e6', '#b0669a')
  for x = 14, W - 1, 34 do
    local tx = x + ri(-6, 6)
    blossomTree(out[4], tx, footing(basin, tx - 1, tx + 3), 1, hex(p[5]), mix(night and '#8a4a78' or '#ffa6c6', p[5], 0.25), leaf)
  end

  srand(2005)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  for _, x in ipairs({ 40, 176, 310, 446 }) do
    local tx = x + ri(-8, 8)
    blossomTree(out[5], tx, 272, 2, hex(p[6]), leaf, light)
  end
  rect(out[5], 0, 248, W, 2, hex(p[6]))
  for x = 3, W - 1, 6 do rect(out[5], x, 248, 2, 24, hex(p[6])) end
  for _, x in ipairs({ 108, 244, 378, 516 }) do lamp(out[5], x, 272, 52, hex(p[6]), lit) end
  return out
end

-- ---------- Scene 16: the Grand Canyon ----------

-- How far out from the rim a canyon wall has come, for u from 0 at the rim to 1 at its foot: a rim cliff, a
-- slope, a second cliff, a longer slope, and the toe running out to the river.
local WALL = { { 0, 0 }, { 0.16, 0.05 }, { 0.38, 0.38 }, { 0.56, 0.46 }, { 0.86, 0.88 }, { 1, 1 } }
local function terraced(u)
  for i = 2, #WALL do
    local a, b = WALL[i - 1], WALL[i]
    if u <= b[1] then return a[2] + (b[2] - a[2]) * (u - a[1]) / (b[1] - a[1]) end
  end
  return 1
end

-- The view down the canyon, painted over a plain wall of rock whose top is row `rim`. The eye is level with the
-- rim, so every wall, near or far, tops out on that same row, and what distance changes is the foot: the
-- further a wall is, the higher up the picture its foot and the river beside it. The two nearest walls are not
-- painted at all: they are the rock already there, and only their edges are used, as the sides of the opening.
-- Inside it, from the back: the wall that closes the view where the canyon bends away, then spurs from the
-- right and left in turn, each darker than the one behind. Their toes stop short of the middle, so the river
-- shows the whole way down, swinging round each one.
-- Colours are hex strings: `wall` is the rock of the layer, `haze` what distance fades it to, `shadow` what the
-- right-hand walls, which face away from the sun, are darkened with.
local function downRiver(img, cx, rim, wall, haze, shadow, bank, river, glint)
  local last = ROADSIDE - 2
  -- Where wall `s` ends at row y. Below its foot that is its base, which runs back from the toe along the
  -- wall and so comes down the picture towards the viewer.
  local function edge(s, y)
    if y > s.foot then return s.tip + s.side * (y - s.foot) * 5 end
    return s.top + (s.tip - s.top) * terraced((y - rim) / (s.foot - rim))
  end
  local nearLeft = { side = -1, top = cx - 135, tip = cx - 70, foot = 262 }
  local nearRight = { side = 1, top = cx + 185, tip = cx + 30, foot = 262 }
  local function inside(x, y) return y >= rim and y <= last and x > edge(nearLeft, y) and x < edge(nearRight, y) end
  local function row(x0, x1, y, c)
    for x = math.ceil(x0), math.floor(x1) do
      if inside(x, y) then px(img, x, y, c) end
    end
  end
  -- Strata sit at the same fractions of every wall's height, so they close up with distance as the walls do.
  local function rock(c, y, foot)
    for _, u in ipairs({ 0.16, 0.38, 0.56 }) do
      if y == math.floor(rim + u * (foot - rim)) then return hex(blend(c, '#ffffff', 0.16)) end
    end
    return hex(c)
  end

  local farFoot = 191
  local far = blend(wall, haze, 0.8)
  for y = rim, last do
    row(edge(nearLeft, y), edge(nearRight, y), y, y < farFoot and rock(far, y, farFoot) or hex(bank))
  end
  local function reach(a, b)
    for y = a[2], b[2] do
      local t = (y - a[2]) / math.max(1, b[2] - a[2])
      local x, hw = cx + a[1] + (b[1] - a[1]) * t, a[3] + (b[3] - a[3]) * t
      row(x - hw, x + hw, y, hex(river))
      if hw >= 2 and y % 3 == 0 then row(x, x, y, hex(glint)) end
    end
  end
  local function spur(s, fade)
    local c = blend(wall, haze, fade)
    if s.side > 0 then c = blend(c, shadow, 0.22) end
    for y = rim, last do
      local e = edge(s, y)
      if s.side < 0 then row(edge(nearLeft, y), e, y, rock(c, y, s.foot)) else row(e, edge(nearRight, y), y, rock(c, y, s.foot)) end
    end
  end
  -- River reaches are { px from the centre, row, half-width }.
  local bends = { { 0, 191, 1 }, { -3, 197, 1.5 }, { 5, 207, 3 }, { -6, 222, 5.5 }, { -20, 262, 15 } }
  reach(bends[1], bends[2])
  spur({ side = 1, top = cx + 45, tip = cx + 5, foot = 197 }, 0.62)
  reach(bends[2], bends[3])
  spur({ side = -1, top = cx - 75, tip = cx - 8, foot = 207 }, 0.48)
  reach(bends[3], bends[4])
  spur({ side = 1, top = cx + 110, tip = cx + 14, foot = 222 }, 0.32)
  reach(bends[4], bends[5])
end

local function juniper(img, x, base, c)
  line(img, x, base, x + 2, base - 9, c); line(img, x + 1, base, x + 3, base - 9, c)
  line(img, x + 2, base - 6, x - 5, base - 13, c); line(img, x + 3, base - 8, x + 9, base - 14, c)
  disc(img, x - 5, base - 15, 5, c); disc(img, x + 3, base - 18, 6, c); disc(img, x + 10, base - 15, 4, c)
end

-- A mule, the canyon's trail animal, in profile facing right: long ears, the neck let down and the head low,
-- looking over the edge. Small, as it's far off on the canyon's top rim. `base` is the row under its hooves;
-- `left` turns it round to face left.
local MULE = {
  '..........#.#',
  '..........#.#',
  '.######..###.',
  '#########.###',
  '#.###########',
  '#.######...##',
  '..##...##....',
  '..#.#..#.#...',
  '..#.#..#.#...',
}
local function mule(img, x, base, c, left)
  local top = base - #MULE
  for r, s in ipairs(MULE) do
    for k = 1, #s do
      if s:sub(k, k) == '#' then px(img, left and x + #s - k or x + k - 1, top + r - 1, c) end
    end
  end
end

local function sceneCanyon(time)
  local night = time == 'night'
  local p = palette(time,
    { '#58abe6', '#fde4be', '#e6ba9c', '#d08a64', '#a85a46', '#5c2e33' },
    { '#090a22', '#2c2350', '#362b50', '#2c2144', '#211736', '#140e22' })
  local function strata(i, t) return mix(p[i], '#ffffff', night and t * 0.45 or t) end
  local out = {}

  srand(2101)
  out[1] = sky(p[1], p[2], 10)
  if night then stars(out[1], 180) end

  -- The far rim.
  srand(2102)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 438, 62, 14) else sun(out.sun, 438, 70, 17, '#fffbe2', '#ffeec0') end
  -- One canyon, and we are in it, level with the rim: the wall across the way fills the view, and where it
  -- opens the Colorado runs off down the canyon between spur after spur. The wall's top is row 108 for the
  -- whole width of the opening (88 to 488), which downRiver needs.
  mesa(out[2], 116, { { 288, 200, 108 }, { 0, 60, 104 } }, hex(p[4]), strata(4, 0.22), mix(p[4], p[5], 0.4))
  out.marks = { [2] = layer() }
  downRiver(out.marks[2], 288, 108, p[4], blend(p[3], p[2], 0.45), p[6], blend(p[5], p[4], 0.3),
    night and '#5b7fb5' or '#5fbcab', night and '#a9c0e6' or '#d8f4ea')
  -- A mule up on the top rim against the sky, at the left lip of the opening (which starts at x 153),
  -- looking down into the canyon. It's in the landmark image so it stays at the lip.
  -- By night a silhouette darker than the sky.
  mule(out.marks[2], 138, 108, night and hex('#06050d') or mix(p[5], p[6], 0.5))

  -- Ledges between us and the wall, low enough to leave the river in view.
  srand(2103)
  out[3] = layer()
  mesa(out[3], 246, { { 100, 70, 238 }, { 290, 50, 241 }, { 470, 60, 237 } }, mix(p[4], p[5], 0.65), strata(5, 0.3), mix(p[5], p[6], 0.2))

  srand(2104)
  out[4] = layer()
  local nearLip = mesa(out[4], 252, { { 60, 60, 246 }, { 250, 70, 248 }, { 440, 60, 245 } }, hex(p[5]), strata(5, 0.18), mix(p[5], p[6], 0.45))
  for x = 0, W - 1 do px(out[4], x, nearLip(x), strata(5, night and 0.5 or 0.3)) end

  -- The rim underfoot: broken rock and junipers.
  srand(2105)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  local rim = ridge(out[5], 262, 16, hex(p[6]), 0.9, 5, 9, 3)
  for _, x in ipairs({ 52, 204, 330, 486 }) do juniper(out[5], x, footing(rim, x - 1, x + 4), hex(p[6])) end
  for _, x in ipairs({ 128, 398 }) do
    -- A dead snag.
    local b = footing(rim, x, x + 1)
    rect(out[5], x, b - 26, 2, 26, hex(p[6]))
    line(out[5], x, b - 18, x - 7, b - 27, hex(p[6])); line(out[5], x + 1, b - 22, x + 8, b - 30, hex(p[6]))
    line(out[5], x - 4, b - 23, x - 5, b - 30, hex(p[6]))
  end
  return out
end

-- ---------- Scene 17: Chicago ----------

-- Willis Tower, seen from the south: nine square tubes in a three-by-three bundle that stop at different
-- heights (two at the 50th floor, two at the 66th, three at the 90th, two at the 108th). From here the outline
-- is the west and middle columns to the roof and the east column to the 90th; the front row shows as faces
-- stepping up across it (the south-west tube to 50, the south tube to 90, the south-east to 66), with the
-- set-back tubes behind them in shade. Two antennas stand on the roof, one at each end.
local function willis(img, cx, base, h, front, back, mid, belt)
  local top = base - h
  local roof = h - 24
  local function floor(n) return math.floor(base - roof * n / 108) end
  local cols = { cx - 16, cx - 5, cx + 6 }
  -- The outline, in the set-back shade.
  rect(img, cols[1], floor(108), 22, base - floor(108), back)
  rect(img, cols[3], floor(90), 11, base - floor(90), back)
  -- The front row of tubes.
  for k, n in ipairs({ 50, 90, 66 }) do rect(img, cols[k], floor(n), 11, base - floor(n), front) end
  -- The middle row where it rises above the front: the west tube to 108 over the south-west's 50.
  rect(img, cols[1], floor(108), 11, floor(50) - floor(108), mid)
  -- The mechanical floors, a belt at each setback.
  for _, n in ipairs({ 32, 50, 66, 90, 104 }) do
    rect(img, cols[1], floor(n), n > 90 and 22 or 33, 1, belt)
  end
  for _, ax in ipairs({ cols[1] + 3, cols[2] + 7 }) do
    rect(img, ax, top, 1, 24, back)
    for y = top + 2, top + 22, 6 do px(img, ax, y, belt) end
  end
end

-- The tapering tower with X-braces up its sides.
local function hancock(img, cx, base, h, c, brace)
  local top = base - h
  taper(img, cx, top + 18, base, function(t) return 8 + 7 * t end, c)
  local sections = 5
  local sh = (h - 18) / sections
  for s = 0, sections - 1 do
    local y0, y1 = top + 18 + s * sh, top + 18 + (s + 1) * sh
    local w0, w1 = 8 + 7 * s / sections, 8 + 7 * (s + 1) / sections
    line(img, cx - w0, y0, cx + w1, y1, brace); line(img, cx + w0, y0, cx - w1, y1, brace)
    rect(img, cx - w1, y1, 2 * w1 + 1, 1, brace)
  end
  rect(img, cx - 4, top, 1, 18, c); rect(img, cx + 4, top, 1, 18, c)
end

-- The elevated railway: riveted girders on steel legs.
local function elTracks(img, y, base, c)
  rect(img, 0, y, W, 2, c)
  rect(img, 0, y + 8, W, 2, c)
  for x = 0, W - 1, 8 do
    line(img, x, y + 2, x + 7, y + 7, c); line(img, x + 7, y + 2, x, y + 7, c)
  end
  for x = 20, W - 1, 48 do
    rect(img, x, y + 10, 3, base - y - 10, c); rect(img, x + 14, y + 10, 3, base - y - 10, c)
    line(img, x + 2, y + 10, x + 14, y + 22, c); line(img, x + 14, y + 10, x + 2, y + 22, c)
  end
end

local function elTrain(img, x, y, cars, body, stripe, win)
  for i = 0, cars - 1 do
    local cx = x + i * 42
    rect(img, cx, y - 14, 40, 14, body)
    rect(img, cx + 2, y - 15, 36, 1, body)
    rect(img, cx, y - 5, 40, 1, stripe)
    for wx = cx + 3, cx + 34, 6 do rect(img, wx, y - 12, 4, 5, win) end
    rect(img, cx + 5, y, 7, 2, body); rect(img, cx + 28, y, 7, 2, body)
  end
end

local function sceneChicago(time)
  local night = time == 'night'
  local p = palette(time,
    { '#3d8fe0', '#d2ecff', '#93b5e8', '#6289d0', '#3c60aa', '#1f3572' },
    { '#050a24', '#16285c', '#1b2c5e', '#15214c', '#0f193a', '#080f26' })
  local litChance = night and 0.42 or 0.5
  local function windows(i) return night and hex('#ffd77a') or mix(p[i], '#ffffff', 0.22) end
  local out = {}

  srand(2201)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 80) end

  srand(2202)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 300, 52, 13) else sun(out.sun, 300, 58, 15, '#fffdee', '#fff2c8') end
  skyline(out[2], 132, 196, 14, 28, H, hex(p[3]), windows(3), litChance * 0.5)
  out.marks = { [2] = layer(), [4] = layer() }
  out.behind = { [4] = true }
  willis(out.marks[2], 176, 236, 190, mix(p[4], p[5], 0.25), mix(p[4], p[5], 0.75), mix(p[4], p[5], 0.5),
    mix(p[3], p[4], 0.4))
  -- The Hancock's roof is four-fifths the height of the Willis's, as it is.
  hancock(out.marks[2], 420, 236, 148, mix(p[3], p[4], 0.9), mix(p[3], '#ffffff', night and 0.1 or 0.3))
  if night then
    -- Office lights, the white antennas, and the band of light round the top of the Hancock. Without them the
    -- two tallest towers are the darkest things in the skyline. Last in this block, so the skyline keeps its
    -- random numbers.
    local glow, white = hex('#ffd77a'), hex('#e8f0ff')
    local function offices(x0, x1, y0, chance)
      for y = y0, WINDOW_FLOOR, 5 do
        for x = x0, x1, 4 do
          if rnd() < chance then rect(out.marks[2], x, y, 2, 3, glow) end
        end
      end
    end
    offices(176 - 14, 176 + 15, 236 - 124, 0.3)
    offices(176 - 14, 176 + 4, 236 - 160, 0.3)
    offices(420 - 6, 420 + 5, 236 - 124, 0.3)
    rect(out.marks[2], 420 - 8, 236 - 130, 17, 1, white)
    for _, ax in ipairs({ 163, 178 }) do rect(out.marks[2], ax, 46, 1, 24, white) end
    for _, ax in ipairs({ 416, 424 }) do rect(out.marks[2], ax, 88, 1, 18, white) end
  end

  srand(2203)
  out[3] = layer()
  skyline(out[3], 152, 208, 18, 36, H, hex(p[4]), windows(4), litChance)

  -- The Loop: the L on its steel legs, and a train.
  srand(2204)
  out[4] = layer()
  ground(out[4], 250, hex(p[5]))
  elTracks(out[4], 212, 250, hex(p[5]))
  elTrain(out.marks[4], 96, 210, 4,
    night and hex('#33457a') or hex('#e9eef4'),
    night and hex('#ff7a3c') or hex('#d8455a'),
    night and hex('#ffd77a') or hex('#7fa5d8'))

  -- The street below: brick storefronts and lamps.
  srand(2205)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  local x = 0
  while x < W - 30 do
    local w, top = ri(30, 52), ri(230, 244)
    rect(out[5], x, top, w, H - top, hex(p[6]))
    rect(out[5], x - 1, top - 2, w + 2, 2, hex(p[6]))
    for i = 0, 2 do rect(out[5], x + i * 2, top - 3 - i, 3, 1, hex(p[6])) end
    x = x + w + ri(2, 10)
  end
  rect(out[5], x, 244, W - x, H - 244, hex(p[6]))
  for _, lx in ipairs({ 36, 180, 324, 468 }) do
    lamp(out[5], lx - 4, 272, 56, hex(p[6]), night and hex('#ffd77a') or mix(p[6], '#ffffff', 0.3))
    lamp(out[5], lx + 4, 272, 56, hex(p[6]), night and hex('#ffd77a') or mix(p[6], '#ffffff', 0.3))
  end
  return out
end

-- ---------- Scene 18: Portland, Maine ----------

-- Portland Head Light: the white tower, the keeper's house, and at night the beam.
local function headLight(img, cx, base, white, shade, roof, iron, lit, beam)
  if beam then
    for d = 0, 150 do
      local spread = d * 0.07
      local c = beam(1 - d / 150)
      for y = -math.floor(spread), math.floor(spread) do
        px(img, cx - 4 - d, base - 71 + y - d * 0.1, c); px(img, cx + 4 + d, base - 71 + y - d * 0.1, c)
      end
    end
  end
  local foot = base - 8
  for y = foot - 56, foot - 1 do
    local hw = math.floor(4 + 3 * (y - (foot - 56)) / 56)
    rect(img, cx - hw, y, 2 * hw + 1, 1, white)
    rect(img, cx + hw - 2, y, 3, 1, shade)
  end
  rect(img, cx - 7, foot - 58, 15, 2, iron)
  for x = cx - 7, cx + 7, 2 do px(img, x, foot - 60, iron); px(img, x, foot - 59, iron) end
  rect(img, cx - 3, foot - 67, 7, 9, lit)
  rect(img, cx - 3, foot - 67, 1, 9, iron); rect(img, cx + 3, foot - 67, 1, 9, iron)
  for i = 0, 3 do rect(img, cx - 4 + i, foot - 68 - i, 9 - 2 * i, 1, iron) end
  rect(img, cx, foot - 75, 1, 4, iron)
  px(img, cx, foot - 40, iron); px(img, cx, foot - 22, iron)
  -- The keeper's house.
  local hx = cx - 52
  rect(img, hx, foot - 14, 36, 14, white)
  for i = 0, 8 do rect(img, hx - 2 + i * 2, foot - 15 - i, 40 - i * 4, 1, roof) end
  rect(img, hx + 36, foot - 9, 12, 9, white)
  rect(img, hx + 35, foot - 11, 14, 2, roof)
  rect(img, hx + 6, foot - 26, 3, 6, roof)
  for _, wx in ipairs({ 5, 15, 26 }) do rect(img, hx + wx, foot - 10, 4, 5, lit) end
end

local function sceneMaine(time)
  local night = time == 'night'
  local p = palette(time,
    { '#7ba2c6', '#f6e8d2', '#aab9c9', '#7d91a8', '#536982', '#2b3b52' },
    { '#070c1a', '#1a2740', '#1d2b42', '#172337', '#111b2c', '#0a121e' })
  local lit = accent(night, '#fff3c4', '#ffe38a')
  local out = {}

  srand(2301)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 150) end

  -- Casco Bay: islands on the horizon.
  srand(2302)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 118, 60, 14) else sun(out.sun, 118, 74, 17, '#fffbe6', '#ffecc4') end
  ground(out[2], 230, mix(p[3], p[2], 0.35))
  for _, isle in ipairs({ { 80, 46 }, { 250, 30 }, { 430, 60 } }) do
    taper(out[2], isle[1], 222, 231, function(t) return isle[2] * math.sqrt(t) end, hex(p[3]))
    for dx = -isle[2] + 12, isle[2] - 12, 5 do disc(out[2], isle[1] + dx, 223, ri(2, 4), hex(p[3])) end
  end

  srand(2303)
  out[3] = layer()
  water(out[3], 236, hex(p[4]), mix(p[4], '#ffffff', night and 0.16 or 0.4), 60)
  sailboat(out[3], 470, 238, 1, hex(p[5]), accent(night, '#f6f1e6', '#3c4b63'))

  -- The headland.
  srand(2304)
  out[4] = layer()
  local rocks = ridge(out[4], 250, 12, hex(p[5]), 2.2, 7, 12, 3)
  out.marks = { [4] = layer() }
  -- The rocky point the light stands on: granite ledges stepping down to the left, a cliff to the sea on the
  -- right, with the surf breaking at its foot.
  local granite = night and blend(p[5], p[4], 0.5) or blend(p[4], p[5], 0.3)
  local function point(x)
    if x < 282 then
      return 228 + math.floor(((282 - x) / 18) ^ 1.25 * 5 / 3) * 3 + math.floor(2 * math.abs(math.sin(x * 0.45)))
    end
    if x <= 346 then return 228 end
    if x <= 380 then return math.floor(228 + (x - 346) * 0.35 + 2 * math.abs(math.sin(x * 0.5))) end
    return math.floor(240 + (x - 380) * 1.5 + 2 * math.abs(math.sin(x * 0.8)))
  end
  local face, lightRock = mix(granite, '#000000', 0.22), mix(granite, '#ffffff', night and 0.1 or 0.2)
  for x = 226, 400 do
    local y = point(x)
    if y < 252 then
      rect(out.marks[4], x, y, 1, 252 - y, hex(granite))
      px(out.marks[4], x, y, mix(granite, '#ffffff', night and 0.18 or 0.35))
      if (point(x + 1) > y + 1 and x < 282) or x > 380 then rect(out.marks[4], x, y + 1, 1, 252 - y - 1, face) end
    end
  end
  -- Boulders and cracks on the face of the point, kept inside its outline.
  for _, b in ipairs({ { 250, 246, 5 }, { 268, 241, 4 }, { 296, 240, 6 }, { 318, 246, 5 }, { 344, 239, 5 }, { 362, 245, 6 }, { 378, 248, 4 } }) do
    for dy = -b[3], b[3] do
      for dx = -b[3], b[3] do
        local x, y = b[1] + dx, b[2] + dy
        if dx * dx + dy * dy <= b[3] * b[3] and y > point(x) + 1 and y < 252 then
          px(out.marks[4], x, y, (dx + dy < -b[3] // 2) and lightRock or ((dx + dy > b[3] // 2) and face or hex(granite)))
        end
      end
    end
  end
  local foam = night and mix(p[4], '#ffffff', 0.25) or hex('#f4f6f8')
  for _, f in ipairs({ { 396, 246 }, { 400, 248 }, { 392, 244 }, { 404, 249 }, { 228, 250 }, { 234, 249 } }) do
    rect(out.marks[4], f[1], f[2], 3, 1, foam)
  end
  headLight(out.marks[4], 336, 228 + 8,
    accent(night, '#fbf7f0', '#c9cfdc'), accent(night, '#d2d6dc', '#8f97aa'), accent(night, '#c8473c', '#6a2a34'),
    hex(p[5]), lit, night and function(k) return pc.rgba(255, 236, 150, math.floor(8 + 44 * k)) end or nil)

  -- Granite ledges and spruce in front.
  srand(2305)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  local ledge = ridge(out[5], 264, 18, hex(p[6]), 0.3, 6, 10, 2)
  for _, x in ipairs({ 30, 62, 96, 500, 534, 560 }) do pine(out[5], x + ri(-4, 4), footing(ledge, x, x + 1) + 2, ri(50, 84), hex(p[6])) end
  return out
end

-- ---------- Scene 19: Paris ----------

local function eiffel(img, cx, base, h, c, deck)
  local top = base - h
  for i = 0, h - 1 do
    local t = i / h
    local y = top + i
    if t < 0.1 then
      px(img, cx, y, c)
    else
      local hw = math.floor(1.5 + h * 0.19 * ((t - 0.1) / 0.9) ^ 2.5)
      -- Below the first platform the tower stands on four legs, with an arch between them.
      local open = 0
      if t > 0.74 then open = math.floor(hw * 0.62 * math.min(1, ((t - 0.74) / 0.07) ^ 0.5)) end
      for dx = -hw, hw do
        local a = math.abs(dx)
        if a >= open and (a >= hw - 1 or (open > 0 and a <= open + 1) or (i + dx) % 4 == 0 or (i - dx) % 4 == 0) then
          px(img, cx + dx, y, c)
        end
      end
    end
  end
  local function platform(t, extra, thick)
    local hw = math.floor(1.5 + h * 0.19 * ((t - 0.1) / 0.9) ^ 2.5) + extra
    rect(img, cx - hw, top + h * t, 2 * hw + 1, thick, deck)
  end
  platform(0.72, 2, 4); platform(0.46, 2, 3)
  rect(img, cx - 2, top + h * 0.1, 5, 4, deck)
end

-- A row of Haussmann blocks: one cornice line, mansard roofs, dormers and chimney pots.
local function boulevard(img, top, c, roof, win, litChance)
  local x = 0
  while x < W do
    local w = ri(40, 64)
    if x + w > W - 20 then w = W - x end
    local t = top + ri(0, 5)
    rect(img, x, t, w, H - t, c)
    rect(img, x + 1, t - 7, w - 2, 7, roof)
    rect(img, x + 2, t - 8, w - 4, 1, roof)
    for dx = 5, w - 6, 7 do
      rect(img, x + dx, t - 5, 3, 4, c)
      for wy = t + 3, math.min(WINDOW_FLOOR, 240), 7 do
        if rnd() < litChance then rect(img, x + dx, wy, 2, 4, win) end
      end
    end
    for _ = 1, 2 do
      local cx = x + ri(4, w - 9)
      rect(img, cx, t - 13, 5, 6, roof)
      px(img, cx, t - 15, roof); px(img, cx, t - 14, roof); px(img, cx + 2, t - 15, roof); px(img, cx + 2, t - 14, roof)
      px(img, cx + 4, t - 14, roof)
    end
    x = x + w
  end
end

-- A clipped plane tree, as along the quays.
local function planeTree(img, x, base, c)
  rect(img, x, base - 16, 2, 16, c)
  rect(img, x - 6, base - 30, 14, 14, c)
  rect(img, x - 8, base - 27, 18, 8, c)
  rect(img, x - 4, base - 32, 10, 2, c)
end

local function sceneParis(time)
  local night = time == 'night'
  local p = palette(time,
    { '#7482c8', '#ffd9a6', '#d9bca8', '#b3928b', '#7e646e', '#46384a' },
    { '#0b0a22', '#3a2a55', '#30284a', '#261f3c', '#1b162c', '#100d1c' })
  local lit = accent(night, '#ffe9c4', '#ffd77a')
  local out = {}

  srand(2401)
  out[1] = sky(p[1], p[2], 10)
  if night then stars(out[1], 90) end

  srand(2402)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 446, 62, 14) else sun(out.sun, 446, 150, 22, '#fff4d6', '#ffd9a0') end
  skyline(out[2], 204, 222, 14, 30, H, hex(p[3]), mix(p[3], '#ffffff', 0.2), 0)
  out.marks = { [2] = layer() }
  eiffel(out.marks[2], 236, 238, 196,
    night and hex('#f2b950') or mix(p[4], p[5], 0.8),
    night and hex('#ffe9a6') or hex(p[5]))

  srand(2403)
  out[3] = layer()
  boulevard(out[3], 204, hex(p[4]), mix(p[4], p[5], 0.55), night and lit or mix(p[4], '#ffffff', 0.25), night and 0.35 or 0.5)

  -- Plane trees along the quay.
  srand(2404)
  out[4] = layer()
  ground(out[4], 248, hex(p[5]))
  for x = 12, W - 1, 30 do planeTree(out[4], x, 248, hex(p[5])) end

  -- The river wall, the booksellers' boxes and the lamps.
  srand(2405)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  rect(out[5], 0, 244, W, 28, hex(p[6]))
  rect(out[5], 0, 242, W, 1, hex(p[6]))
  for x = 28, W - 1, 96 do
    rect(out[5], x, 235, 30, 7, hex(p[6]))
    rect(out[5], x - 1, 231, 32, 1, hex(p[6])); line(out[5], x - 1, 232, x, 235, hex(p[6])); line(out[5], x + 30, 232, x + 29, 235, hex(p[6]))
  end
  for _, lx in ipairs({ 76, 172, 268, 364, 460, 556 }) do
    -- A three-globe lamp.
    rect(out[5], lx, 196, 1, 48, hex(p[6]))
    rect(out[5], lx - 6, 204, 13, 1, hex(p[6]))
    rect(out[5], lx - 1, 240, 3, 4, hex(p[6]))
    for _, gx in ipairs({ -6, 0, 6 }) do
      local gy = gx == 0 and 192 or 200
      rect(out[5], lx + gx - 1, gy, 3, 4, lit)
      rect(out[5], lx + gx - 1, gy - 1, 3, 1, hex(p[6]))
    end
  end
  return out
end

-- ---------- Scene 20: London ----------

local function londonEye(img, cx, cy, r, base, c, pod)
  for a = 0, 359 do
    local rad = math.rad(a)
    px(img, cx + r * math.cos(rad) + 0.5, cy + r * math.sin(rad) + 0.5, c)
    px(img, cx + (r - 2) * math.cos(rad) + 0.5, cy + (r - 2) * math.sin(rad) + 0.5, c)
  end
  for a = 0, 359, 15 do
    local rad = math.rad(a)
    line(img, cx, cy, cx + (r - 2) * math.cos(rad), cy + (r - 2) * math.sin(rad), c)
  end
  for a = 0, 359, 20 do
    local rad = math.rad(a)
    rect(img, cx + (r + 3) * math.cos(rad) - 1, cy + (r + 3) * math.sin(rad) - 1, 3, 3, pod)
  end
  disc(img, cx, cy, 3, c)
  line(img, cx, cy, cx - 22, base, c); line(img, cx + 1, cy, cx - 21, base, c)
  line(img, cx, cy, cx + 22, base, c); line(img, cx + 1, cy, cx + 23, base, c)
end

-- The Palace of Westminster: the clock tower, the long pinnacled front and the Victoria Tower.
local function westminster(img, x, base, c, shade, face, lit)
  -- The clock tower.
  local cx = x + 8
  rect(img, cx - 6, base - 74, 13, 74, c)
  for y = base - 70, base - 20, 4 do rect(img, cx - 4, y, 1, 3, shade); rect(img, cx, y, 1, 3, shade); rect(img, cx + 4, y, 1, 3, shade) end
  rect(img, cx - 8, base - 92, 17, 18, c)
  disc(img, cx, base - 83, 6, face)
  line(img, cx, base - 83, cx, base - 88, c); line(img, cx, base - 83, cx + 3, base - 81, c)
  rect(img, cx - 9, base - 94, 19, 2, c)
  taper(img, cx, base - 108, base - 94, function(t) return 2 + 6 * t end, c)
  rect(img, cx - 3, base - 114, 7, 6, c)
  rect(img, cx - 2, base - 112, 5, 2, lit)
  taper(img, cx, base - 126, base - 114, function(t) return 3 * t end, c)
  rect(img, cx, base - 132, 1, 6, c)
  for _, dx in ipairs({ -8, 8 }) do rect(img, cx + dx, base - 98, 1, 4, c) end
  -- The front along the river.
  local left, right = x + 22, x + 190
  rect(img, left, base - 30, right - left, 30, c)
  for px0 = left, right - 1, 6 do
    rect(img, px0, base - 35, 1, 5, c)
    rect(img, px0 + 2, base - 24, 2, 6, lit); rect(img, px0 + 2, base - 12, 2, 5, shade)
  end
  rect(img, left, base - 31, right - left, 1, shade)
  for _, tx in ipairs({ left + 40, left + 84, left + 128 }) do
    rect(img, tx, base - 44, 7, 14, c)
    taper(img, tx + 3, base - 58, base - 44, function(t) return 3.5 * t end, c)
  end
  -- The central spire.
  taper(img, left + 84 + 3, base - 76, base - 44, function(t) return 1 + 3 * t end, c)
  -- The Victoria Tower.
  rect(img, right - 4, base - 66, 22, 66, c)
  for _, dx in ipairs({ -4, 2, 8, 15 }) do rect(img, right + dx, base - 74, 3, 8, c); px(img, right + dx + 1, base - 76, c); px(img, right + dx + 1, base - 75, c) end
  for y = base - 60, base - 16, 9 do
    for wx = right, right + 12, 5 do rect(img, wx, y, 2, 5, shade) end
  end
  rect(img, right + 7, base - 86, 1, 12, c)
  rect(img, right + 8, base - 86, 5, 3, lit)
end

-- A stone bridge of low arches; each span is 48 px, so twelve fit the tile exactly.
local function archBridge(img, deck, water, c, shade, lit)
  for x = 0, W - 1 do
    local u = x % 48
    local under
    if u < 7 then
      under = water + 6
    else
      local k = (u - 27.5) / 20.5
      under = deck + 5 + math.floor(12 * (1 - math.sqrt(math.max(0, 1 - k * k))))
    end
    rect(img, x, deck, 1, under - deck, c)
  end
  rect(img, 0, deck, W, 1, shade)
  for x = 0, W - 1, 4 do rect(img, x, deck - 3, 1, 3, c) end
  rect(img, 0, deck - 4, W, 1, c)
  for x = 3, W - 1, 48 do
    rect(img, x, deck - 16, 1, 12, c)
    rect(img, x - 1, deck - 19, 3, 3, lit)
    rect(img, x - 1, deck - 20, 3, 1, c)
  end
end

local function bus(img, x, base, red, dark, win)
  rect(img, x, base - 21, 44, 19, red)
  rect(img, x + 1, base - 22, 42, 1, red)
  for wx = x + 3, x + 38, 7 do rect(img, wx, base - 19, 5, 4, win); rect(img, wx, base - 10, 5, 4, win) end
  rect(img, x, base - 13, 44, 1, dark)
  rect(img, x + 6, base - 3, 6, 3, dark); rect(img, x + 31, base - 3, 6, 3, dark)
end

local function sceneLondon(time)
  local night = time == 'night'
  local p = palette(time,
    { '#a9afb0', '#f3e4c4', '#c0b6a4', '#978d7e', '#6b635a', '#3b3733' },
    { '#0b0d14', '#2a2a3a', '#272733', '#1f1f29', '#17171f', '#0e0e13' })
  local lit = accent(night, '#fff0c4', '#ffd77a')
  local out = {}

  srand(2501)
  out[1] = sky(p[1], p[2], 8)
  if night then stars(out[1], 50) end

  srand(2502)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 300, 58, 13) else sun(out.sun, 300, 66, 15, '#fff8e2', '#ffeec4') end
  skyline(out[2], 186, 218, 14, 30, H, hex(p[3]), mix(p[3], '#ffffff', 0.2), night and 0 or 0.3)
  out.marks = { [2] = layer(), [3] = layer() }
  londonEye(out.marks[2], 132, 172, 54, 236, mix(p[3], p[4], 0.9), night and hex('#9ad8ff') or mix(p[3], '#ffffff', 0.45))

  srand(2503)
  out[3] = layer()
  skyline(out[3], 208, 224, 18, 36, H, hex(p[4]), night and lit or mix(p[4], '#ffffff', 0.2), night and 0.3 or 0.4)
  westminster(out.marks[3], 300, 238, night and hex('#4e4634') or mix(p[4], p[5], 0.45), night and hex('#2e2a22') or mix(p[4], p[5], 0.8),
    accent(night, '#f6efdc', '#ffe9a6'), lit)

  -- The Thames, a bridge across it, and a bus on the bridge.
  srand(2504)
  out[4] = layer()
  ground(out[4], 250, mix(p[5], p[6], 0.35))
  -- The river fills the arches, so they show water and not the foot of whatever stands behind the bridge.
  local thames = night and hex('#1a2130') or mix(p[4], '#7d98a4', 0.55)
  rect(out[4], 0, 232, W, 18, thames)
  for _ = 1, 40 do rect(out[4], ri(0, W - 6), ri(240, 249), ri(2, 5), 1, mix(night and '#1a2130' or p[4], '#ffffff', night and 0.12 or 0.45)) end
  archBridge(out[4], 228, 250, hex(p[5]), mix(p[5], '#ffffff', 0.18), lit)
  bus(out[4], 196, 228, accent(night, '#d8353a', '#7a2230'), mix(p[5], p[6], 0.7), night and hex('#ffd77a') or mix(p[5], '#ffffff', 0.55))

  -- The Embankment: the river wall and its lamps.
  srand(2505)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  rect(out[5], 0, 246, W, 26, hex(p[6]))
  for x = 0, W - 1, 48 do rect(out[5], x, 242, 8, 4, hex(p[6])) end
  for _, lx in ipairs({ 52, 196, 340, 484 }) do
    lamp(out[5], lx, 242, 34, hex(p[6]), lit)
    disc(out[5], lx, 236, 3, hex(p[6]))
  end
  return out
end

-- ---------- Scene 8: San Francisco ----------

-- The Golden Gate Bridge from end to end, in its real proportions: the side spans little more than a quarter of
-- the main span, the towers low and the deck long (the towers are drawn about twice their true height over the
-- deck, which is the most a side view can take and still read as this bridge). Each tower is a pair of fluted
-- legs that step in as they rise, tied above the deck by four portals, the deepest at the top. The main cables
-- dip almost to the deck mid-span and run nearly straight down the side spans into the anchorages, and the deck
-- is carried on its deep stiffening truss, then on piers over the approaches to each shore.
local function goldenGate(img, x0, x1, deck, water, c, shade, pier, lights, beacon)
  local approach = math.floor((x1 - x0) * 0.08)
  local a0, a1 = x0 + approach, x1 - approach
  local main = math.floor((a1 - a0) / 1.54)
  local t1 = a0 + math.floor((a1 - a0 - main) / 2)
  local t2 = t1 + main
  local towerH = math.floor(main * 0.22)
  local top = deck - towerH

  local function cable(x)
    if x <= t1 then
      local u = (x - a0) / (t1 - a0)
      return deck - 2 + (top + 2 - deck + 2) * u + 5 * 4 * u * (1 - u)
    elseif x >= t2 then
      local u = (a1 - x) / (a1 - t2)
      return deck - 2 + (top + 2 - deck + 2) * u + 5 * 4 * u * (1 - u)
    end
    local u = (x - t1) / main
    return deck - 3 - (deck - 3 - top - 2) * (2 * u - 1) ^ 2
  end

  -- Cables and hangers.
  for x = a0, a1 do
    local y = math.floor(cable(x))
    rect(img, x, y, 1, 2, c)
    if (x - a0) % 4 == 2 and y + 2 < deck then rect(img, x, y + 2, 1, deck - y - 2, c) end
  end
  if lights then
    for x = a0 + 4, a1 - 4, 8 do px(img, x, math.floor(cable(x)), lights) end
  end

  -- The deck on its truss, then piers under the approaches.
  rect(img, x0, deck, x1 - x0 + 1, 2, c)
  rect(img, x0, deck + 2, x1 - x0 + 1, 4, shade)
  for x = x0, x1 do
    local k = x % 8
    px(img, x, deck + 2 + (k < 4 and k or 7 - k), c)
  end
  rect(img, x0, deck + 6, x1 - x0 + 1, 1, c)
  for x = x0 + 4, a0 - 4, 12 do rect(img, x, deck + 7, 2, water - deck + 4, c) end
  for x = a1 + 4, x1 - 4, 12 do rect(img, x, deck + 7, 2, water - deck + 4, c) end
  -- The anchorages, where the cables go to ground.
  for _, ax in ipairs({ a0, a1 }) do
    rect(img, ax - 4, deck - 9, 9, 20, pier)
    rect(img, ax - 3, deck - 11, 7, 2, pier)
  end

  for _, tx in ipairs({ t1, t2 }) do
    rect(img, tx - 13, water - 2, 27, 10, pier)
    -- The legs: six wide at the deck and below, stepping in by one at each portal above it.
    local steps = { top + math.floor(towerH * 0.3), top + math.floor(towerH * 0.56), top + math.floor(towerH * 0.78) }
    for y = top, water - 1 do
      local inset = 0
      for _, sy in ipairs(steps) do if y < sy then inset = inset + 1 end end
      local w = 6 - math.floor(inset * 2 / 3)
      for _, side in ipairs({ -1, 1 }) do
        local outer = side < 0 and tx - 11 + inset or tx + 10 - inset
        local left = side < 0 and outer or outer - w + 1
        rect(img, left, y, w, 1, c)
        px(img, left + w // 2, y, shade)
        px(img, left + w - 1, y, shade)
      end
    end
    -- The portals: deepest at the top, then three more above the deck and one under it.
    local portals = { { top, 7 }, { steps[1] - 1, 4 }, { steps[2] - 1, 4 }, { steps[3] - 1, 4 }, { deck + 7, 4 } }
    for _, pt in ipairs(portals) do
      rect(img, tx - 7, pt[1], 15, pt[2], c)
      for rx = tx - 5, tx + 5, 3 do rect(img, rx, pt[1] + 1, 1, pt[2] - 2, shade) end
    end
    -- Caps on the legs.
    for _, lx in ipairs({ tx - 11, tx + 5 }) do
      rect(img, lx + 1, top - 2, 6, 2, c)
      rect(img, lx + 2, top - 3, 4, 1, c)
      if beacon then px(img, lx + 3, top - 4, beacon) end
    end
  end
end

-- The Painted Ladies, `count` of them from `x`: Victorian houses shoulder to shoulder, each in its own pastel
-- with white trim.
-- Each has a steep front gable with a little attic window, a cornice under it, a two-storey bay window on the
-- left and a column of tall windows on the right. Windows below WINDOW_FLOOR stay dark at night.
local LADIES = { '#e9a3b0', '#9cc6dc', '#f3d68c', '#b5d49a', '#c9aedb', '#f2b98c' }
local function paintedLadies(img, x0, count, base, night, lit, gap)
  local trim = hex(night and '#a9adbd' or '#fbf8f2')
  local glass = hex(night and '#161a26' or '#3d4658')
  local x = x0
  for n = 1, count do
    local w, h = (n % 2 == 0) and 24 or 26, ri(46, 52)
    local front = night and mix(LADIES[(n - 1) % #LADIES + 1], '#141826', 0.62) or hex(LADIES[(n - 1) % #LADIES + 1])
    local bay = night and mix(LADIES[(n - 1) % #LADIES + 1], '#141826', 0.7) or mix(LADIES[(n - 1) % #LADIES + 1], '#000000', 0.1)
    local top, cx = base - h, x + w // 2
    local function window(wx, wy, ww, wh)
      rect(img, wx - 1, wy - 1, ww + 2, wh + 2, trim)
      local on = rnd() < 0.65
      rect(img, wx, wy, ww, wh, (night and wy + wh <= WINDOW_FLOOR and on) and lit or glass)
    end
    rect(img, x, top, w, h, front)
    -- The gable, steeper than it is wide, edged in trim.
    local gh = math.floor(w * 0.62)
    for r = 0, gh - 1 do
      local hw = math.floor((w / 2) * (1 - r / gh) + 0.5)
      if hw > 0 then
        rect(img, cx - hw, top - 1 - r, 2 * hw, 1, front)
        px(img, cx - hw, top - 1 - r, trim); px(img, cx + hw - 1, top - 1 - r, trim)
      end
    end
    window(cx - 2, top - gh // 2 - 2, 4, 4)
    rect(img, x - 1, top, w + 2, 2, trim)
    -- The bay window, two storeys of it.
    local bx, bw = x + 2, 12
    rect(img, bx, top + 4, bw, h - 4, bay)
    rect(img, bx - 1, top + 4, bw + 2, 1, trim)
    for _, fy in ipairs({ top + 8, top + 26 }) do
      window(bx + 2, fy, 3, 10); window(bx + 7, fy, 3, 10)
      rect(img, bx - 1, fy + 13, bw + 2, 1, trim)
    end
    for _, fy in ipairs({ top + 8, top + 26 }) do window(x + w - 7, fy, 3, 10) end
    if n < count then rect(img, x + w, top - 2, 1, h + 2, gap) end
    x = x + w + 1
  end
end

-- The rest of the street: plainer row houses with flat fronts, cornices and bay windows in quiet colours,
-- broken up by corner shops under striped awnings and street trees.
local ROW = { '#e8e2d6', '#cfd6da', '#d9cdb8', '#b8c4c9', '#e6dcc8', '#c9c0b0' }
local AWNINGS = { '#c8473c', '#3f7a5a', '#2f5f8a' }
local function rowHouses(img, base, night, lit, gap, leaf)
  local glass = hex(night and '#161a26' or '#3d4658')
  local function window(wx, wy, ww, wh, trim)
    rect(img, wx - 1, wy - 1, ww + 2, wh + 2, trim)
    local on = rnd() < 0.5
    rect(img, wx, wy, ww, wh, (night and wy + wh <= WINDOW_FLOOR and on) and lit or glass)
  end
  local x, n = 0, 0
  while x < W - 30 do
    n = n + 1
    local kind = rnd()
    local colour = ROW[ri(1, #ROW)]
    local front = night and mix(colour, '#141826', 0.66) or hex(colour)
    local trim = night and mix(colour, '#141826', 0.45) or mix(colour, '#ffffff', 0.55)
    local w
    if kind < 0.14 and n > 1 then
      -- A street tree in front of a low garden wall.
      w = 20
      rect(img, x, base - 14, w, 14, gap)
      roundTree(img, x + w // 2, base - 14, 2, gap, leaf, nil, 8)
    elseif kind < 0.3 then
      -- A corner shop: lower, a sign board, a striped awning and a wide window.
      w = 32
      local top = base - 40
      rect(img, x, top, w, 40, front)
      rect(img, x - 1, top, w + 2, 2, trim)
      local board = AWNINGS[ri(1, #AWNINGS)]
      rect(img, x + 3, top + 4, w - 6, 5, night and hex('#ffd77a') or hex(board))
      local stripe = AWNINGS[ri(1, #AWNINGS)]
      for sx = x - 1, x + w, 1 do
        rect(img, sx, top + 11, 1, 4, ((sx - x) // 3) % 2 == 0 and (night and mix(stripe, '#141826', 0.5) or hex(stripe)) or trim)
      end
      rect(img, x + 3, top + 16, w - 6, 10, night and hex('#ffe3a0') or glass)
    else
      -- A row house: flat front, a deep cornice on brackets, a bay window on one side.
      w = ri(22, 30)
      local h = ri(40, 48)
      local top = base - h
      rect(img, x, top, w, h, front)
      rect(img, x - 1, top - 3, w + 2, 3, trim)
      for bx = x + 1, x + w - 2, 4 do px(img, bx, top, trim) end
      local left = rnd() < 0.5
      local bx = left and x + 2 or x + w - 13
      rect(img, bx, top + 5, 11, h - 5, night and mix(colour, '#141826', 0.72) or mix(colour, '#000000', 0.08))
      for _, fy in ipairs({ top + 8, top + 24 }) do
        window(bx + 2, fy, 3, 10, trim); window(bx + 6, fy, 3, 10, trim)
        window(left and x + w - 7 or x + 4, fy, 3, 10, trim)
      end
    end
    rect(img, x + w, base - 50, 1, 50, gap)
    x = x + w + 1
  end
  -- Whatever is left at the end of the tile is one narrow house, so the row meets itself when it tiles.
  local front = night and mix(ROW[2], '#141826', 0.66) or hex(ROW[2])
  local trim = night and mix(ROW[2], '#141826', 0.45) or mix(ROW[2], '#ffffff', 0.55)
  rect(img, x, base - 44, W - x, 44, front)
  rect(img, x, base - 47, W - x, 3, trim)
  if W - x >= 10 then
    for _, fy in ipairs({ base - 36, base - 20 }) do
      rect(img, x + 3, fy - 1, W - x - 6, 12, trim)
      rect(img, x + 4, fy, W - x - 8, 10, hex(night and '#161a26' or '#3d4658'))
    end
  end
end

-- A cable car, at its real size beside the houses (about 8 m long and 3 m tall, so a third of a row house's
-- height): a dark outline round a wooden body painted maroon below and cream above, a closed cabin of windows
-- in the middle and open benches at each end with riders hanging off the running boards, a clerestory roof,
-- gold trim, a headlamp, and the grip running down to the slot in the street. `out` is the outline (the
-- street's darkest colour).
local function cableCar(img, x, base, body, cream, roof, win, trim, out, lamp, riders, dark)
  local w, h = 30, 15
  local top = base - h
  -- The cabin windows only light when they end above WINDOW_FLOOR.
  if top + 7 > WINDOW_FLOOR then win = dark end
  -- The outline, following the car: body, roof and clerestory.
  rect(img, x - 1, top + 1, w + 2, h, out)
  rect(img, x - 2, top - 1, w + 4, 4, out)
  rect(img, x + 5, top - 3, w - 10, 3, out)
  -- The body: maroon dash panels below, the cream cabin, and the open ends with their benches.
  rect(img, x, top + 8, w, h - 8, body)
  rect(img, x + 7, top + 2, w - 14, 6, cream)
  for wx = x + 8, x + w - 10, 3 do rect(img, wx, top + 3, 2, 4, win) end
  for _, ex in ipairs({ x + 1, x + 5, x + w - 2, x + w - 6 }) do rect(img, ex, top + 2, 1, 6, body) end
  rect(img, x + 2, top + 6, 3, 1, cream)
  rect(img, x + w - 5, top + 6, 3, 1, cream)
  rect(img, x, top + 8, w, 1, trim)
  rect(img, x, top + 12, w, 1, trim)
  -- The roof and the raised clerestory.
  rect(img, x - 1, top, w + 2, 2, roof)
  rect(img, x + 6, top - 2, w - 12, 2, roof)
  for wx = x + 8, x + w - 9, 3 do px(img, wx, top - 2, cream) end
  -- The number board, the headlamp, and the grip.
  rect(img, x + w // 2 - 2, top + 9, 5, 2, cream)
  rect(img, x + w - 1, top + 9, 1, 2, lamp)
  rect(img, x + w // 2, base - 1, 1, 3, out)
  -- Riders hanging off the running boards, one at each end.
  for k, rx in ipairs({ x - 2, x + w }) do
    rect(img, rx, top + 1, 2, 1, riders.hair)
    rect(img, rx, top + 2, 2, 2, riders.skin)
    rect(img, rx, top + 4, 2, 4, riders[k])
    rect(img, rx, top + 8, 2, 3, out)
  end
end

-- Ghirardelli Square: the old chocolate factory's brick buildings, the clock tower at one end with its
-- pyramid roof, and the big sign along the roof, white by day and lit at night.
local SIGN = {
  G = { '111', '100', '101', '101', '111' }, H = { '101', '101', '111', '101', '101' },
  I = { '111', '010', '010', '010', '111' }, R = { '110', '101', '110', '101', '101' },
  A = { '010', '101', '111', '101', '101' }, D = { '110', '101', '101', '101', '110' },
  E = { '111', '100', '110', '100', '111' }, L = { '100', '100', '100', '100', '111' },
}
-- `lift` is how far the layer is raised after drawing, so the window floor is tested where the windows end up.
local function ghirardelli(img, x0, base, brick, shade, roof, win, letters, frame, dark, lift)
  -- Tall enough that its upper floors and the sign show over the street in front.
  local w, h = 74, 42
  local floor = WINDOW_FLOOR + (lift or 0)
  rect(img, x0, base - h, w, h, brick)
  rect(img, x0, base - h, w, 2, shade)
  rect(img, x0 + 34, base - h + 2, 1, h - 2, shade)
  for k = 0, 8 do
    local wx = x0 + 4 + k * 8
    for _, wy in ipairs({ base - 35, base - 25, base - 15 }) do
      -- Windows ending below WINDOW_FLOOR take `dark`, so none light up near the road.
      local c = wy + 5 <= floor and win or dark
      rect(img, wx, wy, 3, 5, c); px(img, wx + 1, wy - 1, c)
    end
  end
  -- The clock tower at the west end.
  local tx, th = x0 - 10, 60
  rect(img, tx, base - th, 12, th, brick)
  rect(img, tx + 9, base - th, 3, th, shade)
  disc(img, tx + 6, base - th + 8, 3, letters)
  px(img, tx + 6, base - th + 7, frame); px(img, tx + 7, base - th + 8, frame)
  for i = 0, 6 do rect(img, tx - 1 + i, base - th - 1 - i, 14 - 2 * i, 1, roof) end
  -- The sign: GHIRARDELLI on a frame above the roof.
  local word = 'GHIRARDELLI'
  local sw = #word * 4 - 1
  local sx, sy = x0 + (w - sw) // 2, base - h - 10
  -- A dark board behind the letters, so the white reads against fog and sky.
  rect(img, sx - 2, sy - 2, sw + 4, 9, frame)
  for k = 0, sw, 6 do rect(img, sx + k, sy + 7, 1, 3, frame) end
  for i = 1, #word do
    local glyph = SIGN[word:sub(i, i)]
    for r, row in ipairs(glyph) do
      for c = 1, 3 do
        if row:sub(c, c) == '1' then px(img, sx + (i - 1) * 4 + c - 1, sy + r - 1, letters) end
      end
    end
  end
end

local function sceneFrisco(time)
  local night = time == 'night'
  local p = palette(time,
    { '#86b9e0', '#fbe6cf', '#a9b1a8', '#7e8c88', '#5a6a6c', '#2f3b44' },
    { '#070c1c', '#1d2842', '#1c2634', '#16202c', '#101822', '#0a1016' })
  local lit = accent(night, '#ffe9c4', '#ffd77a')
  local out = {}

  srand(2601)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 90) end

  -- The Marin Headlands across the strait, with the fog pouring over them.
  srand(2602)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 300, 60, 14) else sun(out.sun, 300, 70, 16, '#fffbe6', '#ffeccc') end
  local marin = ridge(out[2], 210, 46, hex(p[3]), 0.6, 2, 3, 2)
  local fog = night and blend(p[3], '#8a98b8', 0.35) or blend(p[2], '#ffffff', 0.5)
  for x = 0, W - 1 do
    local a = 2 * math.pi * x / W
    local y = math.floor(marin(x) + 8 + 5 * math.sin(4 * a + 1) + 3 * math.sin(9 * a))
    for yy = math.min(y, marin(x) + 1), 218 do
      if yy < y + 3 then
        if BAYER[yy % 4 + 1][x % 4 + 1] < 8 then px(out[2], x, yy, hex(fog)) end
      else
        px(out[2], x, yy, hex(fog))
      end
    end
  end

  -- The strait and the bridge, landing on a headland at each end.
  srand(2603)
  out[3] = layer()
  water(out[3], 214, hex(p[4]), mix(p[4], '#ffffff', night and 0.18 or 0.4), 70)
  for x = 0, W - 1 do
    local d = math.min(x, W - x)
    if d < 40 then
      local y = math.floor(196 + (d / 40) ^ 2 * 22)
      rect(out[3], x, y, 1, H - y, hex(p[5]))
    end
  end
  out.marks = { [3] = layer() }
  goldenGate(out.marks[3], 30, 546, 196, 216,
    night and hex('#8a3328') or hex('#c4452f'), night and hex('#5c2420') or hex('#8f3024'),
    night and hex('#4e5260') or hex('#cfc9bd'), night and hex('#ffe9b0') or nil, night and hex('#ff4a3a') or nil)

  -- The city's hills, row on row of houses.
  srand(2604)
  out[4] = layer()
  local hill = hills(out[4], 244, 6, hex(p[5]), 1.2, 1, 3)
  local x = 0
  while x < W do
    local w = ri(8, 14)
    local y = footing(hill, x, x + w)
    building(out[4], x, y - ri(4, 12), w, H, hex(p[5]), night and lit or mix(p[5], '#ffffff', 0.18), night and 0.35 or 0.25)
    x = x + w + ri(0, 2)
  end
  -- Ghirardelli Square on the waterfront.
  out.marks[4] = layer()
  ghirardelli(out.marks[4], 132, footing(hill, 122, 206), night and hex('#4a2a26') or hex('#a24a36'),
    night and hex('#3a201e') or hex('#7e3628'), night and hex('#2e2a30') or hex('#5a5258'),
    night and lit or mix(p[5], '#000000', 0.25), night and hex('#fff2c0') or hex('#f6f1e6'), night and hex('#1a1a20') or hex('#3a3436'),
    night and hex('#24161a') or mix(p[5], '#000000', 0.25), 38)

  -- With the street up on its terrace, raise the headlands, the bridge and the city's hills to stay clear of it:
  -- each layer moves up `d` rows and its bottom row carries on down to the foot of the tile.
  local function raise(img, d)
    local src = img:clone()
    for y = 0, H - 1 do
      local sy = math.min(H - 1, y + d)
      for x = 0, W - 1 do img:drawPixel(x, y, src:getPixel(x, sy)) end
    end
  end
  raise(out[2], 16); raise(out[3], 18); raise(out.marks[3], 18); raise(out[4], 38); raise(out.marks[4], 38)

  -- The street, up on a terrace above the road: a retaining wall with a stairway climbing it, and on top the
  -- row houses, shops and trees, and once along it the Painted Ladies and a cable car. The road runs clear
  -- along the foot of the wall.
  srand(2605)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  local street = 232
  local wall = night and mix(p[5], p[6], 0.55) or mix(p[5], p[6], 0.35)
  local wallLine = night and mix(p[5], p[6], 0.75) or mix(p[5], p[6], 0.6)
  local coping = night and mix(p[5], '#8a98b8', 0.2) or mix(p[5], '#ffffff', 0.35)
  rowHouses(out[5], street, night, lit, hex(p[6]), night and hex('#1d2e26') or hex('#4f7a58'))
  for lx = 60, W - 1, 144 do lamp(out[5], lx, street, 44, hex(p[6]), lit) end
  -- Push the street back a little into the city's haze.
  local haze = rgb(night and '#1d2842' or '#c9d6de')
  local function hazeOver(img, t)
    for y = 0, street - 1 do
      for x = 0, W - 1 do
        local v = img:getPixel(x, y)
        local a = pc.rgbaA(v)
        if a > 0 then
          local r, g, b = pc.rgbaR(v), pc.rgbaG(v), pc.rgbaB(v)
          img:drawPixel(x, y, pc.rgba(math.floor(r + (haze[1] - r) * t), math.floor(g + (haze[2] - g) * t), math.floor(b + (haze[3] - b) * t), a))
        end
      end
    end
  end
  hazeOver(out[5], night and 0.12 or 0.18)
  -- The wall: board-formed concrete under a pale coping, with a railing along the sidewalk on top.
  rect(out[5], 0, street, W, 272 - street, wall)
  for y = street + 6, 251, 6 do rect(out[5], 0, y, W, 1, wallLine) end
  for x = 0, W - 1, 48 do rect(out[5], x, street + 2, 1, 250 - street, wallLine) end
  rect(out[5], 0, street, W, 2, coping)
  rect(out[5], 0, street - 5, W, 1, hex(p[6]))
  for x = 0, W - 1, 6 do rect(out[5], x, street - 5, 1, 5, hex(p[6])) end
  -- One of the city's stairways, climbing the wall from the road to the street, with a handrail.
  local sx, steps = 236, 10
  for k = 0, steps - 1 do
    local y = 251 - (k + 1) * 2
    rect(out[5], sx + k * 3, y, 3 + (steps - 1 - k) * 3 + 6, 2, coping)
    rect(out[5], sx + k * 3, y + 1, 3, 1, wallLine)
  end
  line(out[5], sx, 243, sx + steps * 3, street - 4, hex(p[6]))
  for k = 0, steps, 3 do rect(out[5], sx + k * 3, 251 - k * 2 - 7, 1, 6, hex(p[6])) end
  out.marks[5] = layer()
  paintedLadies(out.marks[5], 300, 6, street, night, lit, hex(p[6]))
  cableCar(out.marks[5], 116, street, night and hex('#6a2428') or hex('#a82e2a'), night and hex('#9a917a') or hex('#f4e8c8'),
    night and hex('#2a2a30') or hex('#4a4448'), night and lit or hex('#3d4658'), night and hex('#b09a50') or hex('#e8c050'),
    hex(p[6]), night and hex('#fff2c0') or hex('#f6e6a0'),
    { night and hex('#2a3a58') or hex('#3a68b0'), night and hex('#5a4a2a') or hex('#d89a30'),
      skin = night and hex('#7a6050') or hex('#e4b48c'), hair = night and hex('#1a1414') or hex('#3a2a20') },
    hex(night and '#161a26' or '#3d4658'))
  hazeOver(out.marks[5], night and 0.12 or 0.18)
  return out
end

-- ---------- Scene 9: Joshua Tree ----------

-- A Joshua tree: a thick, shaggy trunk that forks into a few fat arms, each bending out, then turning up, and
-- ending in a big spiky ball of leaves over a skirt of dead ones. Sized from `h` (the tree's height), so the
-- small far trees are the same shape in fewer pixels. The forks are random, so the layer's seed settles each
-- tree's shape.
local function joshuaTree(img, x, base, h, bark, leaf)
  local s = h / 70
  -- A limb `r` pixels either side of its line, so the arms read as thick as the trunk they grow from.
  local function limb(x0, y0, x1, y1, r)
    local n = math.max(1, math.ceil(math.max(math.abs(x1 - x0), math.abs(y1 - y0))))
    for i = 0, n do
      local cx = math.floor(x0 + (x1 - x0) * i / n + 0.5)
      local cy = math.floor(y0 + (y1 - y0) * i / n + 0.5)
      rect(img, cx - r, cy - r, 2 * r + 1, 2 * r + 1, bark)
    end
  end
  local R = math.max(3, math.floor(6 * s + 0.5))
  local function tuft(tx, ty)
    -- The skirt of dead leaves hanging under the live ones, then the spiky ball, its spikes pointing up and out.
    for k = -R + 1, R - 1, 2 do rect(img, tx + k, ty, 1, 2 + (k + R) % 3, bark) end
    disc(img, tx, ty - 1, R - 1, leaf)
    for k = 0, 15 do
      local a = math.pi * (-0.2 + 1.4 * k / 15)
      local L = R + (k % 2 == 0 and 2 or 0)
      line(img, tx, ty - 1, tx + math.cos(a) * L, ty - 1 - math.sin(a) * L, leaf)
    end
  end
  local trunkTop = base - math.floor(h * (0.36 + 0.1 * rnd()))
  local tw = math.max(2, math.floor(4 * s + 0.5))
  local tl = x - tw // 2
  rect(img, tl, trunkTop, tw, base - trunkTop, bark)
  rect(img, tl - 1, base - 2, tw + 2, 2, bark)
  -- The shag: old leaves hanging off the trunk, a pixel out from either side on alternate rows.
  for y = trunkTop + 1, base - 3, 2 do px(img, ((y // 2) % 2 == 0) and tl - 1 or tl + tw, y, bark) end
  local r = h >= 40 and 1 or 0
  local function arm(x0, y0, dir, len, depth)
    local ex, ey = x0 + dir * len * 0.45, y0 - len * 0.22
    local tx, ty = ex + dir * len * 0.08, ey - len * 0.42
    limb(x0, y0, ex, ey, r); limb(ex, ey, tx, ty, r)
    if depth > 0 and rnd() < 0.55 then
      arm(tx, ty + len * 0.12, dir, len * 0.55, depth - 1)
      arm(tx, ty + len * 0.12, -dir, len * 0.45, depth - 1)
    else
      tuft(math.floor(tx + 0.5), math.floor(ty + 0.5))
    end
  end
  local len = h - (base - trunkTop)
  arm(x, trunkTop + 1, -1, len * (0.6 + 0.2 * rnd()), 1)
  arm(x, trunkTop + 1, 1, len * (0.75 + 0.2 * rnd()), 1)
  -- Often a short arm straight up the middle.
  if rnd() < 0.5 then
    local top = trunkTop - math.floor(len * 0.35)
    limb(x, trunkTop, x, top, r)
    tuft(x, top)
  end
end

-- One of the park's rounded granite boulders, standing on row `by`, lit from the upper left.
local function boulder(img, bx, by, rx, ry, c, shade, light)
  local cy = by - ry
  for dy = -ry, ry - 1 do
    for dx = -rx, rx do
      local u, v = dx / rx, (dy + 0.5) / ry
      if u * u + v * v <= 1 then
        local s = u + v
        px(img, bx + dx, cy + dy, s > 0.55 and shade or (s < -0.95 and light or c))
      end
    end
  end
end

-- How far a boulder standing on row `by` must drop to rest on whatever is already drawn under it: the
-- smallest gap, over its columns, between its underside and the first opaque pixel below.
local function settle(img, bx, by, rx, ry)
  local drop = H
  for dx = -rx, rx do
    local u = dx / rx
    local under = math.floor(ry * math.sqrt(math.max(0, 1 - u * u)) - 0.5)
    if under >= 0 then
      local y, gap = by - ry + under + 1, 0
      while y + gap < H and pc.rgbaA(img:getPixel((bx + dx) % W, y + gap)) == 0 do gap = gap + 1 end
      drop = math.min(drop, gap)
    end
  end
  return by + (drop < H and drop or 0)
end

-- A heap of those boulders: big ones along the bottom, smaller ones piled on them. Each is dropped until it
-- rests on the ones below and sits well into them, no boulder is wider than the row it stands on, and the
-- gaps behind and between them are filled with shadow, so the heap reads as one solid mass of rock rather
-- than loose stones hanging in the sky.
local function boulderPile(img, cx, base, w, h, c, shade, light)
  local y, half, widest = base, w / 2, math.huge
  -- Shadow only where nothing is drawn yet, so it never paints over a boulder's lit face.
  local function backfill(x0, y0, x1, y1)
    for yy = y0, y1 do
      for xx = x0, x1 do
        if pc.rgbaA(img:getPixel(xx % W, yy)) == 0 then img:drawPixel(xx % W, yy, shade) end
      end
    end
  end
  while half > 6 and base - y < h do
    local n = math.max(1, math.floor(half / 9))
    local rx = math.min(math.floor(half / n), widest)
    local tallest = 0
    for k = 0, n - 1 do
      local r = math.max(4, rx + ri(-2, 1))
      local ry = math.floor(r * (0.7 + 0.25 * rnd()))
      local bx = cx - (n - 1) * rx + k * 2 * rx + ri(-2, 2)
      local by = settle(img, bx, y + 2, r, ry)
      -- The rock it rests on, under its middle and down to the ground.
      if by < base then backfill(bx - math.floor(r * 0.7), by - ry, bx + math.floor(r * 0.7), base + 1) end
      boulder(img, bx, by, r, ry, c, shade, light)
      tallest = math.max(tallest, ry)
    end
    y = y - math.floor(tallest * 1.1)
    half = half * 0.6
    widest = rx + 1
    cx = cx + ri(-3, 3)
  end
end

-- Skull Rock: a granite dome worn into two deep eye sockets side by side and a hollow for a nose, with
-- boulders heaped at its feet.
local function skullRock(img, cx, base, c, shade, light, hollow)
  boulder(img, cx + 24, base, 12, 9, c, shade, light)
  boulder(img, cx - 25, base, 10, 7, c, shade, light)
  boulder(img, cx, base, 22, 19, c, shade, light)
  for _, ex in ipairs({ -8, 7 }) do
    for dy = -5, 5 do
      local hw = math.floor(4 * math.sqrt(1 - (dy / 5.5) ^ 2) + 0.5)
      rect(img, cx + ex - hw, base - 26 + dy, 2 * hw + 1, 1, hollow)
    end
  end
  rect(img, cx - 1, base - 17, 3, 3, hollow)
  px(img, cx, base - 18, hollow)
end

-- The Milky Way over the desert: a band of faint light from low on the left to high on the right, dithered
-- into the sky, brighter and patchier along its middle.
local function milkyWay(img, faint, bright)
  for x = 0, W - 1 do
    local mid = 150 - x * 0.22 + 10 * math.sin(x / 90)
    for y = math.max(0, math.floor(mid - 26)), math.min(200, math.floor(mid + 26)) do
      local d = math.abs(y - mid) / 26
      local t = (1 - d) ^ 1.5 * (0.6 + 0.4 * math.sin(x * 0.11 + y * 0.07) * math.sin(x * 0.031 - y * 0.05))
      local cut = (BAYER[y % 4 + 1][x % 4 + 1] + 0.5) / 16
      if t > 0.55 + cut * 0.4 then img:drawPixel(x, y, bright) elseif t > cut * 0.9 then img:drawPixel(x, y, faint) end
    end
  end
end

local function sceneJoshua(time)
  local night = time == 'night'
  local p = palette(time,
    { '#7db6e6', '#fde6c4', '#b9a3c4', '#dcb894', '#c99f72', '#5a4234' },
    { '#04051a', '#1f1c42', '#25234a', '#2f2a44', '#241f33', '#141120' })
  local out = {}

  -- One of the darkest skies in the country: the Milky Way by night.
  srand(2601)
  out[1] = sky(p[1], p[2], 10)
  if night then
    milkyWay(out[1], hex('#15153a'), hex('#25244e'))
    stars(out[1], 240)
  end

  -- The Little San Bernardino Mountains, hazy in the distance.
  srand(2602)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 132, 58, 13) else sun(out.sun, 132, 72, 17, '#fffbe6', '#ffe9bc') end
  local range = ridge(out[2], 200, 48, hex(p[3]), 0.7, 3, 7, 2)
  hazeFill(out[2], range, p[3], night and '#2a2850' or '#f6dcc8', 46)

  -- Heaps of granite boulders out on the flats.
  srand(2603)
  out[3] = layer()
  local rise = hills(out[3], 232, 3, hex(p[4]), 0.4, 2, 5)
  -- By night the granite is moonlit, a step lighter than the range behind it.
  local rock = night and blend(p[4], '#8a90b8', 0.22) or p[4]
  local rockShade, rockLight = mix(rock, p[6], 0.35), mix(rock, night and '#c8cde6' or '#ffffff', night and 0.3 or 0.28)
  for _, pile in ipairs({ { 70, 96, 54 }, { 250, 60, 34 }, { 432, 116, 62 } }) do
    boulderPile(out[3], pile[1], footing(rise, pile[1] - 10, pile[1] + 10), pile[2], pile[3], hex(rock), rockShade, rockLight)
  end

  -- The desert floor, scattered with Joshua trees and creosote, and Skull Rock.
  srand(2604)
  out[4] = layer()
  local flat = hills(out[4], 240, 2, hex(p[5]), 1.3, 3, 4)
  local far = mix(p[5], p[6], 0.55)
  for _, x in ipairs({ 30, 96, 150, 204, 372, 410, 476, 540 }) do
    joshuaTree(out[4], x, footing(flat, x - 1, x + 1), ri(16, 24), far, far)
  end
  for _ = 1, 24 do
    local bx = ri(0, W - 1)
    disc(out[4], bx, footing(flat, bx, bx) - 1, ri(1, 2), far)
  end
  out.marks = { [4] = layer() }
  skullRock(out.marks[4], 300, footing(flat, 270, 330), mix(p[4], p[5], 0.35), mix(p[4], p[6], 0.45),
    mix(p[4], '#ffffff', night and 0.08 or 0.22), mix(p[5], p[6], 0.75))

  -- Joshua trees by the road, and a cholla or two.
  srand(2605)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  local leaf = night and mix(p[6], '#2c3a24', 0.4) or mix(p[6], '#56692e', 0.5)
  for _, t in ipairs({ { 48, 74 }, { 214, 60 }, { 392, 82 }, { 520, 56 } }) do
    joshuaTree(out[5], t[1] + ri(-6, 6), ROADSIDE, t[2], hex(p[6]), leaf)
  end
  -- Teddy-bear chollas: a squat dark trunk under a cluster of fuzzy arms, their spines pale gold by day (they
  -- seem to glow in low sun) and silvery under the moon.
  local spine = night and mix(p[6], '#a8aec8', 0.5) or hex('#ecd690')
  local spineLight = night and mix(p[6], '#d0d4e8', 0.6) or hex('#fff3c4')
  local spineShade = night and mix(p[6], '#a8aec8', 0.3) or hex('#c4a862')
  -- The arms overlap into one fuzzy body, so no thin stem shows against the sand: each is a shaded clump with
  -- its lit side up and to the left, and the trunk's top is buried in the body.
  for _, x in ipairs({ 120, 300, 460 }) do
    rect(out[5], x - 1, ROADSIDE - 7, 3, 7, hex(p[6]))
    local clumps = { { -3, -9 }, { 2, -10 }, { 0, -13 }, { 4, -7 }, { -4, -6 }, { 0, -8 } }
    for _, a in ipairs(clumps) do disc(out[5], x + a[1], ROADSIDE + a[2], 3, spineShade) end
    for _, a in ipairs(clumps) do
      disc(out[5], x + a[1] - 1, ROADSIDE + a[2] - 1, 2, spine)
      px(out[5], x + a[1] - 2, ROADSIDE + a[2] - 2, spineLight)
    end
  end
  return out
end

-- ---------- Scene 10: Napa Valley ----------

-- A hot-air balloon: an envelope of striped gores, round on top and narrowing to the mouth, and the basket
-- hung under it. `burner`, if given, lights the mouth.
local function balloon(img, cx, cy, r, stripes, basket, rope, burner)
  for dy = -r, math.floor(r * 1.25) do
    local hw = dy <= 0 and math.floor(r * math.sqrt(1 - (dy / r) ^ 2) + 0.5) or math.floor(r * (1 - dy / (r * 1.6)) + 0.5)
    for dx = -hw, hw do
      local gore = math.floor((dx / math.max(1, hw) + 1) * 2.5)
      px(img, cx + dx, cy + dy, stripes[gore % #stripes + 1])
    end
  end
  local mouth = cy + math.floor(r * 1.25)
  if burner then rect(img, cx - 1, mouth - 1, 3, 2, burner) end
  line(img, cx - 3, mouth + 1, cx - 2, mouth + 5, rope); line(img, cx + 3, mouth + 1, cx + 2, mouth + 5, rope)
  rect(img, cx - 2, mouth + 6, 5, 4, basket)
end

-- An Italian cypress: a tall, narrow flame of a tree.
local function cypress(img, cx, base, h, c)
  for y = 0, h - 1 do
    local t = y / h
    local hw = math.floor(3.2 * math.sin(math.min(1, t * 1.4) * math.pi * 0.5) * (1 - t * 0.2) + 0.5)
    rect(img, cx - hw, base - h + y, 2 * hw + 1, 1, c)
  end
end

-- A stone winery in the Mission style: a long hall with an arcade below and small windows above under a
-- terracotta roof, a square bell tower at its east end with an open belfry and a pyramid roof, and cypresses.
local function winery(img, x0, base, stone, shade, roof, win, tree, dark)
  -- Windows that would end below WINDOW_FLOOR take `dark` instead of `win`, so none light up near the road.
  local function pane(wy, wh) return wy + wh <= WINDOW_FLOOR and win or dark end
  local hallW, hallH = 64, 20
  rect(img, x0, base - hallH, hallW, hallH, stone)
  rect(img, x0, base - hallH, hallW, 2, shade)
  for i = 0, 4 do rect(img, x0 - 3 + i * 2, base - hallH - 1 - i, hallW + 6 - i * 4, 1, roof) end
  for k = 0, 6 do
    local wx = x0 + 5 + k * 8
    rect(img, wx, base - 7, 4, 7, pane(base - 8, 8)); rect(img, wx + 1, base - 8, 2, 1, pane(base - 8, 8))
    rect(img, wx + 1, base - 15, 2, 4, pane(base - 15, 4))
  end
  local tx, tw, th = x0 + hallW - 4, 14, 46
  rect(img, tx, base - th, tw, th, stone)
  rect(img, tx + tw - 4, base - th, 4, th, shade)
  for _, bx in ipairs({ tx + 3, tx + 8 }) do rect(img, bx, base - th + 5, 3, 6, win); px(img, bx + 1, base - th + 4, win) end
  rect(img, tx + 5, base - 24, 3, 4, pane(base - 24, 4))
  for i = 0, 7 do rect(img, tx - 1 + i, base - th - 1 - i, tw + 2 - 2 * i, 1, roof) end
  cypress(img, x0 - 7, base, 32, tree)
  cypress(img, x0 - 14, base, 24, tree)
  cypress(img, tx + tw + 6, base, 36, tree)
end

local function sceneNapa(time)
  local night = time == 'night'
  local p = palette(time,
    { '#8cc2ec', '#fbeed4', '#a7b6c8', '#d6b464', '#7f9c4e', '#3b5430' },
    { '#070b22', '#232c4c', '#222b47', '#2a2b3c', '#1b2826', '#0f1915' })
  local lit = accent(night, '#4a3a30', '#ffd27a')
  local out = {}

  srand(2701)
  out[1] = sky(p[1], p[2], 9)
  if night then stars(out[1], 150) end

  -- The Mayacamas across the valley, and balloons drifting over it in the morning (and glowing at night).
  srand(2702)
  out[2] = layer()
  out.sun = layer()
  if night then moon(out.sun, 452, 60, 14) else sun(out.sun, 452, 72, 17, '#fffbe6', '#fff0c4') end
  local range = hills(out[2], 178, 26, hex(p[3]), 0.9, 2, 5)
  treeLine(out[2], range, hex(p[3]), 1, 3, 4)
  hazeFill(out[2], function(x) return range(x) + 2 end, p[3], night and '#2c3658' or '#f6ecd8', 50)
  out.marks = { [2] = layer(), [4] = layer() }
  if night then
    -- The balloons only fly at sunrise, so by night the same spots hold farmhouses up on the slope, their
    -- windows lit.
    for _, fx in ipairs({ 176, 238 }) do
      local base = footing(range, fx - 6, fx + 6) + 12
      local wall, roof = hex('#2e3450'), hex('#1c2036')
      rect(out.marks[2], fx - 6, base - 6, 12, 6, wall)
      for i = 0, 3 do rect(out.marks[2], fx - 7 + i, base - 7 - i, 14 - 2 * i, 1, roof) end
      rect(out.marks[2], fx - 4, base - 4, 2, 2, hex('#ffd27a'))
      rect(out.marks[2], fx + 2, base - 4, 2, 2, hex('#ffd27a'))
    end
  else
    local rope, basket = hex('#4a3a2c'), hex('#7a5634')
    balloon(out.marks[2], 176, 96, 12, { hex('#e0483c'), hex('#f6c43c'), hex('#e0483c'), hex('#ffffff'), hex('#3a7ac8') },
      basket, rope)
    balloon(out.marks[2], 238, 126, 8, { hex('#3a9a6a'), hex('#f2e6c8'), hex('#3a9a6a') }, basket, rope)
  end

  -- Golden hills, their slopes planted in rows of vines, with valley oaks.
  srand(2703)
  out[3] = layer()
  local hill = hills(out[3], 214, 14, hex(p[4]), 2.0, 2, 3)
  local vine = mix(p[4], p[5], 0.8)
  for x = 0, W - 1 do
    -- Two blocks of vines in every three, rows following the slope.
    if math.floor(x / 48) % 3 ~= 1 and x % 3 ~= 0 then
      for k = 0, 6 do px(out[3], x, hill(x) + 3 + k * 3, vine) end
    end
  end
  for _, x in ipairs({ 40, 118, 166, 300, 388, 470, 530 }) do
    roundTree(out[3], x, footing(hill, x - 2, x + 2), 1, mix(p[4], p[6], 0.7), mix(p[5], p[6], 0.55), nil, 5)
  end

  -- The valley floor, row after row of vines, and the winery among them.
  srand(2704)
  out[4] = layer()
  ground(out[4], 236, hex(p[5]))
  for y = 238, H - 1, 3 do rect(out[4], 0, y, W, 1, mix(p[5], p[6], 0.45)) end
  for _, x in ipairs({ 60, 150, 470, 540 }) do
    roundTree(out[4], x, 237, 2, mix(p[5], p[6], 0.8), mix(p[5], p[6], 0.6), nil, 5)
  end
  winery(out.marks[4], 300, 238, night and hex('#5a5048') or hex('#e2cfa8'), night and hex('#463e38') or hex('#c4ad86'),
    night and hex('#4e2c26') or hex('#b65a3a'), lit, mix(p[5], p[6], 0.85), night and hex('#2a2420') or lit)

  -- The near row, kept low so the valley floor and the winery's arches show over it: a trellis of weathered
  -- wooden posts and two wires, knotty vine trunks, the leafy band trained along the wires, and bunches of
  -- grapes hanging under it.
  srand(2705)
  out[5] = layer()
  ground(out[5], 272, hex(p[6]))
  local post = night and hex('#2c2a26') or hex('#8a7a62')
  local wireC = night and hex('#24261f') or hex('#6a6252')
  local trunk = night and hex('#1c1a14') or hex('#5a4630')
  local leaf, leafLight = hex(p[6]), mix(p[5], p[6], 0.45)
  for x = 0, W - 1, 24 do rect(out[5], x, 240, 2, ROADSIDE - 240, post); px(out[5], x, 239, post) end
  rect(out[5], 0, 242, W, 1, wireC)
  rect(out[5], 0, 248, W, 1, wireC)
  for x = 4, W - 1, 8 do
    local tx = x + ri(-1, 1)
    rect(out[5], tx, 247, 1, ROADSIDE - 247, trunk)
    px(out[5], tx + (rnd() < 0.5 and -1 or 1), 249 + ri(0, 2), trunk)
  end
  for x = 0, W - 1, 3 do disc(out[5], x, 245 + ri(0, 1), 2 + ri(0, 1), leaf) end
  for x = 1, W - 1, 5 do px(out[5], x + ri(0, 2), 243 + ri(0, 2), leafLight) end
  local grape, grapeLight = night and hex('#2a1f38') or hex('#5a2f6a'), night and hex('#3c2c50') or hex('#7c4a8c')
  for _ = 1, 26 do
    local gx = ri(0, W - 4)
    rect(out[5], gx, 248, 3, 2, grape); px(out[5], gx + 1, 250, grape); px(out[5], gx, 248, grapeLight)
  end
  roundTree(out[5], 470, 272, 4, hex(p[6]), mix(p[5], p[6], 0.7), mix(p[5], p[6], 0.35), 13)
  return out
end

-- ---------- Output ----------

K.write({
  [5] = sceneBay, [6] = sceneGulf, [7] = sceneAngeles, [8] = sceneFrisco, [9] = sceneJoshua, [10] = sceneNapa,
  [11] = sceneYosemite, [12] = sceneNewYork, [13] = sceneSmokies, [14] = sceneSeattle, [15] = sceneCapital,
  [16] = sceneCanyon, [17] = sceneChicago, [18] = sceneMaine, [19] = sceneParis, [20] = sceneLondon,
})
