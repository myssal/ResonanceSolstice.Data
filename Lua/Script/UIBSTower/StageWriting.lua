local Writing = {}

local function inscriptionId(t)
  return t.fragment or "grimmWill1"
end

local U = CS.UnityEngine
local floor, min, max, sin, cos = math.floor, math.min, math.max, math.sin, math.cos

local function round(x)
  return floor(x + 0.5)
end

local glyphs = {
  a = {
    0,
    0,
    28,
    26,
    13,
    58,
    0,
    0
  },
  b = {
    16,
    8,
    12,
    20,
    14,
    63,
    0,
    0
  },
  c = {
    0,
    16,
    12,
    2,
    57,
    6,
    0,
    0
  },
  d = {
    32,
    16,
    28,
    10,
    13,
    62,
    0,
    0
  },
  e = {
    0,
    4,
    14,
    3,
    57,
    6,
    0,
    0
  },
  f = {
    16,
    56,
    14,
    31,
    30,
    6,
    2,
    1
  },
  g = {
    0,
    0,
    28,
    10,
    45,
    30,
    6,
    3
  },
  h = {
    16,
    8,
    12,
    20,
    58,
    9,
    0,
    0
  },
  i = {
    16,
    0,
    4,
    2,
    30,
    1,
    0,
    0
  },
  j = {
    32,
    0,
    8,
    8,
    5,
    5,
    3,
    3
  },
  k = {
    16,
    8,
    28,
    14,
    54,
    9,
    0,
    0
  },
  l = {
    16,
    12,
    7,
    4,
    30,
    3,
    0,
    0
  },
  m = {
    0,
    0,
    43,
    62,
    127,
    21,
    0,
    0
  },
  n = {
    0,
    0,
    27,
    22,
    59,
    9,
    0,
    0
  },
  o = {
    0,
    0,
    12,
    58,
    5,
    2,
    0,
    0
  },
  p = {
    0,
    0,
    28,
    38,
    61,
    14,
    2,
    1
  },
  q = {
    0,
    0,
    28,
    26,
    45,
    26,
    12,
    4
  },
  r = {
    0,
    0,
    60,
    12,
    2,
    1,
    0,
    0
  },
  s = {
    0,
    0,
    15,
    52,
    15,
    2,
    0,
    0
  },
  t = {
    48,
    24,
    14,
    5,
    52,
    14,
    0,
    0
  },
  u = {
    0,
    0,
    18,
    25,
    61,
    10,
    0,
    0
  },
  v = {
    0,
    0,
    19,
    46,
    3,
    1,
    0,
    0
  },
  w = {
    0,
    0,
    75,
    62,
    15,
    5,
    0,
    0
  },
  x = {
    0,
    0,
    18,
    14,
    54,
    13,
    0,
    0
  },
  y = {
    0,
    0,
    18,
    9,
    13,
    6,
    6,
    3
  },
  z = {
    0,
    0,
    31,
    12,
    3,
    28,
    6,
    3
  },
  ["'"] = {
    4,
    2,
    0,
    0,
    0,
    0,
    0,
    0
  },
  ["\226\128\166"] = {
    0,
    0,
    0,
    0,
    0,
    21,
    0,
    0
  },
  ["."] = {
    0,
    0,
    0,
    0,
    0,
    2,
    0,
    0
  },
  [","] = {
    0,
    0,
    0,
    0,
    0,
    2,
    1,
    0
  },
  ["!"] = {
    16,
    8,
    8,
    4,
    0,
    2,
    0,
    0
  },
  ["?"] = {
    12,
    18,
    8,
    4,
    0,
    2,
    0,
    0
  },
  ["\226\150\160"] = {
    0,
    0,
    30,
    30,
    30,
    30,
    0,
    0
  },
  ["-"] = {
    0,
    0,
    0,
    15,
    0,
    0,
    0,
    0
  },
  [" "] = {
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  }
}
local clear = string.char(0, 0, 0, 0)
local mistColors, mistOver = {}, {}
for a = 1, 255 do
  mistColors[a] = string.char(11, 7, 19, a)
end

local function mistBlend(a)
  local row = mistOver[a]
  if not row then
    local scale = 1 - a / 255
    row = setmetatable({
      [clear] = mistColors[a]
    }, {
      __index = function(t, old)
        local value = mistColors[round(a + old:byte(4) * scale)]
        t[old] = value
        return value
      end
    })
    mistOver[a] = row
  end
  return row
end

local function surface(ui, key, w, h)
  ui.stageInk = ui.stageInk or {}
  local f = ui.stageInk[key]
  if f and (f.w ~= w or f.h ~= h) then
    U.Object.Destroy(f.texture)
    f = nil
  end
  if not f then
    local tex = U.Texture2D(w, h, U.TextureFormat.RGBA32, false)
    tex.filterMode = U.FilterMode.Point
    tex.wrapMode = U.TextureWrapMode.Clamp
    local pixels, rows, empty = {}, {}, {}
    for x = 1, w do
      empty[x] = clear
    end
    local blank = clear:rep(w)
    for j = 1, h do
      rows[j] = blank
    end
    local top, bottom = h + 1, 0
    f = {
      texture = tex,
      w = w,
      h = h
    }
    
    function f.reset()
      for j = top, bottom do
        rows[j] = blank
      end
      top, bottom = h + 1, 0
    end
    
    function f.rect(x, y, rw, rh, c, alpha)
      local a = round(255 * (alpha or 1))
      if a <= 0 then
        return
      end
      local left, right = max(0, x) + 1, min(w, x + rw)
      local first, last = max(1, h - y - rh + 1), min(h, h - y)
      if first > last or left > right then
        return
      end
      if first < top then
        top = first
      end
      if last > bottom then
        bottom = last
      end
      local blend = c == 722707 and mistBlend(a)
      local r, g, b = c >> 16, c >> 8 & 255, c & 255
      local ink = not blend and string.char(r, g, b, a)
      for j = first, last do
        local line = rows[j]
        if line == blank then
          line = table.move(empty, 1, w, 1, pixels[j] or {})
          pixels[j], rows[j] = line, line
        end
        if blend then
          for i = left, right do
            line[i] = blend[line[i]]
          end
        elseif a == 255 then
          for i = left, right do
            line[i] = ink
          end
        else
          for i = left, right do
            local old = line[i]
            if old == clear then
              line[i] = ink
            else
              local pr, pg, pb, pa = old:byte(1, 4)
              local back = pa * (1 - a / 255)
              local sum = a + back
              line[i] = string.char(round((r * a + pr * back) / sum), round((g * a + pg * back) / sum), round((b * a + pb * back) / sum), round(sum))
            end
          end
        end
      end
    end
    
    function f.upload(frame)
      for j = top, bottom do
        if rows[j] ~= blank then
          rows[j] = table.concat(rows[j])
        end
      end
      local data = table.concat(rows)
      if frame then
        f.frames[frame] = data
      end
      tex:LoadRawTextureData(data)
      tex:Apply(false, false)
    end
    
    ui.stageInk[key] = f
  end
  f.used = ui.bossDraw
  return f
end

Writing.surface = surface

local function plane(ui, id, f, x, y)
  local l = ui.layout
  local k = l.size / 576
  local left, top = max(x, 0), max(y, 0)
  local w, h = min(576, x + f.w) - left, min(576, y + f.h) - top
  if 0 < w and 0 < h then
    ui:image(id, f.texture, l.x + left * k, l.y + top * k, w * k, h * k, left - x, top - y, w, h)
  end
end

function Writing.base(ui, world, stone, prepare)
  local state, f = world.state, world:floor()
  local key = {
    state.seed,
    state.floor,
    f.start,
    f.exit,
    stone and 1 or 0
  }
  local marks, required = {}, {}
  local first = state.floor == 0 and f.groundBlood and f.groundBlood[1]
  if first and f.grid[first.p + 1].kind ~= "bloodWriting" then
    first = nil
  end
  for i, cell in ipairs(f.grid) do
    local t = cell.visit or cell
    if t.kind == "bloodWriting" and (not first or first.p ~= i - 1) then
      local roll = require("BSTower/Map").rng(state.seed ~ (state.floor + 1) * 1326813821 ~ i * 73244475)
      marks[#marks + 1] = {
        p = i - 1,
        writing = true,
        art = floor(roll() * 4),
        flip = roll() < 0.5,
        dx = 29 + floor(roll() * 12),
        dy = 36
      }
      required[i - 1] = true
      key[#key + 1] = "w" .. i
    elseif cell.kind == "fallenHero" then
      key[#key + 1] = "h" .. i
    elseif cell.kind == "wall" or cell.kind == "door" or cell.openGate or cell.prisonGate then
      key[#key + 1] = i
    end
  end
  local ambient = 0
  if stone and #marks == 0 and not first and state.floor ~= 23 and state.floor ~= 24 then
    return false
  end
  if type(f.groundBlood) == "table" then
    local limit = max(first and 1 or 0, ui.data.config.interface.sceneShadow.bloodMarkCount or #f.groundBlood)
    for i = 1, min(limit, #f.groundBlood) do
      local m = f.groundBlood[i]
      if not required[m.p] then
        ambient = ambient + 1
        table.insert(marks, ambient, m)
        key[#key + 1] = table.concat({
          "a",
          m.p,
          m.dx,
          m.dy,
          m.art,
          m.flip and 1 or 0
        }, ".")
      end
    end
  end
  if #marks == 0 then
    return false
  end
  key = table.concat(key, ",")
  local layer = ui.writingBase
  if not layer or layer.key ~= key then
    if layer and layer.texture then
      U.Object.Destroy(layer.texture)
    end
    local pigment = require("UIBSTower/SanctumBlood")
    
    local function image(name)
      local entry = ui.bank:lookup("image", "loot-" .. name)
      return ui:sourceTexture(entry.pages[1][5])
    end
    
    local spread = image("floorBloodSpreads")
    local atlas = 0 < ambient and image("floorBloodAtlas") or spread
    local field = {
      index = state.floor,
      start = f.start,
      exit = f.exit,
      grid = f.grid,
      groundBlood = marks
    }
    layer = pigment.bake(field, state.seed, #marks, stone or pigment.tiledStone(ui, state.floor, f), atlas, spread, prepare) or {}
    if layer.bytes then
      local tex = U.Texture2D(layer.w, layer.h, U.TextureFormat.RGBA32, false)
      tex.filterMode = U.FilterMode.Point
      tex.wrapMode = U.TextureWrapMode.Clamp
      tex:LoadRawTextureData(layer.bytes)
      tex:Apply(false, true)
      layer.texture = tex
      layer.bytes = nil
    end
    layer.key = key
    ui.writingBase = layer
  end
  layer.used = ui.bossDraw
  if prepare then
    return true
  end
  if layer.texture then
    plane(ui, "WritingSpill", layer, layer.x, layer.y)
  end
  return true
end

local function inscription(f, lines)
  local key = table.concat(lines, "\n")
  if f.text == key then
    return
  end
  f.text = key
  f.reset()
  local mask = {}
  for n, line in ipairs(lines) do
    local chars, total = {}, 0
    for _, cp in utf8.codes(line:lower()) do
      local c = utf8.char(cp)
      local w = c == " " and 3 or (c == "i" or c == "l") and 3.3 or 4.6
      chars[#chars + 1] = {
        glyphs[c] or glyphs["?"],
        total
      }
      total = total + w
    end
    local scale = min(1.65, 50 / (total + 2))
    local left = 35 - total * scale / 2 + (n == 1 and 2 or -2)
    for _, letter in ipairs(chars) do
      local glyph, cursor = letter[1], letter[2]
      for x = floor(cursor * scale), math.ceil((cursor + 8) * scale) - 1 do
        local col = floor(x / scale - cursor)
        if 0 <= col and col < 8 then
          for y = 0, 11 do
            if glyph[1 + floor(y / 1.5)] & 1 << col ~= 0 then
              local px = round(left + x)
              local py = round((#lines == 1 and 31 or 24 + (n - 1) * 13) + y - (px - 36) * 0.21)
              if 0 <= px and px < 72 and 0 <= py and py < 72 then
                mask[py * 72 + px] = true
              end
            end
          end
        end
      end
    end
  end
  local rect = f.rect
  for _, s in ipairs({
    {
      12,
      44,
      8
    },
    {
      20,
      42,
      6
    },
    {
      30,
      50,
      6
    },
    {
      41,
      47,
      7
    },
    {
      16,
      33,
      2
    },
    {
      52,
      30,
      2
    },
    {
      57,
      38,
      3
    }
  }) do
    rect(s[1], s[2], s[3], 1, 4726827)
  end
  for pass = 1, 2 do
    for i = 0, 5183 do
      if mask[i] then
        local x, y = i % 72, floor(i / 72)
        local grain = (x * 617 + y * 379 + x * y * 41) % 101
        if 6 <= grain then
          if pass == 2 then
            rect(x, y, 1, 1, 89 < grain and 13914947 or grain < 23 and 9578289 or 12138549)
          else
            rect(x, y + 1, 1, 1, 3413795)
            if grain % 4 == 0 then
              rect(x - 1, y, 2, 2, 6824236)
            end
            if grain == 54 then
              rect(x, y + 1, 1, 2, 9578289)
            end
          end
        end
      end
    end
  end
  f.upload()
end

local function embers(rect, x, y, phase, opacity, extraRise)
  for i = 0, 5 do
    local u = (phase + i / 6) % 1
    local dx = i * 17 % 43 - 21
    local glow = sin(math.pi * u)
    local tall = i % 2 == 0 and 0.78 < glow
    local px = round(x + dx + u * sin(i * 4 + u * 3))
    local py = round(y + 3 - dx * 0.35 + (i % 3 - 1) * 2 - (5 + i % 4 + extraRise) * u)
    local color = 0 < extraRise and (tall and 16746855 or 16728647) or tall and 15425886 or 14042448
    local alpha = opacity * (0.4 + 0.6 * glow) * min(1, u * 7, (1 - u) * 5)
    rect(px, py, 1, tall and 2 or 1, color, alpha)
    if 0 < extraRise and 0.64 < glow then
      rect(px + 1, py + 1, 1, 1, 15541049, alpha * 0.64)
    end
  end
end

local function mist(rect, x, y, phase, opacity)
  for k, dx in ipairs({
    -16,
    3,
    17
  }) do
    local base = y + 3 - dx * 0.35
    for i = 0, 15 do
      local u = (phase + i / 16 + (k - 1) * 0.31) % 1
      local bend = 6.28 * (u * 1.2 - phase) + (k - 1) * 3
      local px = round(x + dx + sin(bend) * u * 7 + sin(i * 27) * u * 3)
      local py = round(base - u * (19 + 5 * (k - 1)))
      local r = floor(1 + 2 * u + cos(i * 17))
      local alpha = opacity * sin(math.pi * u) * (0.65 + 0.3 * cos(i * 9))
      rect(px - r - 1, py - 1, 2 * r + 3, 3, 722707, alpha * 0.34)
      rect(px - r, py, 1 + r, 2, 722707, alpha * 0.76)
    end
  end
  embers(rect, x, y, phase, opacity, 0)
end

local function soulOrigin(x, y, a)
  return round(x + 13 * sin(a)), round(y - 14 + 3 * sin(2 * a))
end

local function soul(rect, x, y, a, release)
  local cx, cy = soulOrigin(x, y, a)
  for j = 0, 7 do
    local u = (a / math.pi + j / 8) % 1
    rect(cx + round(sin(j * 13 + 4 * u) * 9), cy + round(6 - u * 23), j % 2 + 1, 2, 1575970, 1 - release * 3)
  end
  
  local function row(left, v, w)
    if release == 0 then
      rect(cx + left, cy + v, w, 1, 1051673)
      return
    end
    for i = left, left + w - 1 do
      local seed = floor(i / 2) * 37 + floor(v / 2) * 73
      local noise = 0.5 + 0.5 * sin(seed * 15.17)
      local start = max(0, 0.22 + v * 0.022 - math.abs(i) * 0.025 + noise * 0.24)
      local u = max(0, (release - start) / (0.47 + 0.09 * sin(i * 7 + v)))
      if u < 1 then
        local dx = ((i < 0 and -1 or 1) * (5 + noise * 12) + 5 * sin(7 * u + seed) + sin(i * 31 + v) * 4) * u
        local px, py = cx + round(i + dx), cy + round(v - (19 + noise * 19) * u)
        if 0.05 < u then
          rect(px - 1, py, 3, 3, 1051673, 0.14 * (1 - u))
        end
        rect(px, py, 1, 1, 1051673, 1 - u * u)
      end
    end
  end
  
  for j = 9, 0, -1 do
    local r = max(0, 4 - floor(j * 0.47))
    row(round(sin(a * 3 - j * 0.42) * j * 0.35) - r, -j, 2 * r + 1)
  end
  for i = 1, 3 do
    row(-3, i, 7)
  end
  row(-2, 4, 5)
  for i = -2, 1, 3 do
    rect(cx + i, cy, 1, 2, 16760260, 1 - release * 3.4)
  end
end

local function center(p)
  return p % 8 * 72 + 36, floor(p / 8) * 72 + 36
end

local sampleRate, cycleFrames = 60, 150

local function animateTexture(ui, f, beat, draw)
  local function paint(clock)
    local tick = floor((beat and beat.age or clock) * sampleRate / 1000 + 1.0E-6)
    
    if f.tick == tick and f.beat == beat then
      return
    end
    f.tick, f.beat = tick, beat
    local frame
    if not beat then
      frame = tick % cycleFrames + 1
      f.frames = f.frames or {}
      local cached = f.frames[frame]
      if cached then
        f.texture:LoadRawTextureData(cached)
        f.texture:Apply(false, false)
        return
      end
      clock = (frame - 1) * 1000 / sampleRate
    end
    f.reset()
    draw(f.rect, clock)
    f.upload(frame)
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint(ui.clock or 0)
end

local function animated(ui, id, planeKey, x, y, beat, draw, w, h)
  local f = surface(ui, planeKey, w or 88, h or 100)
  animateTexture(ui, f, beat, draw)
  plane(ui, id, f, x, y)
end

local function spirit(ui, p, session, covered)
  local x, y = center(p)
  local b = session.storyBeat
  local beat = b and b.id == "writingRelease" and b.action.p == p and b or nil
  local key = beat and "release" or covered and "shoulder" or "hover"
  if covered then
    x, y = x + 21, y - 19
  end
  animated(ui, "StageSoul" .. p, key, x - 44, y - 72, beat, function(rect, clock)
    local u = beat and min(1, beat.age / 900) or 0
    if u < 1 then
      soul(rect, 44, 72, beat and beat.angle or clock * 8.0E-4 * math.pi, u)
    end
  end)
end

local function lettering(ui, t)
  local id = inscriptionId(t)
  local lines = ui.data.config.bloodInscriptions[id]
  if not lines or id == "grimmWill1" and table.concat(lines, "\n") == "\226\128\166Don't trust\n\226\150\160\226\150\160\226\150\160\226\128\166" then
    return ui:texture("bloodWriting")
  end
  local f = surface(ui, id, 72, 72)
  inscription(f, lines)
  return f.texture
end

function Writing.corpse(ui, p, t)
  if t.searched or t.kind == "karlLetter" and not t.lootOnly and t.searchedClue == (t.fragment or "sabinaLetter11") then
    return
  end
  local x, y = center(p)
  animated(ui, "CorpseMist" .. p, "corpseMist", x - 36, y - 43, nil, function(rect, clock)
    local phase = clock / 2500
    mist(rect, 36, 39, phase, 1)
    embers(rect, 36, 50, phase, 1, 0)
    embers(rect, 40, 36, phase + 0.37, 1, 21)
    for i = 0, 5 do
      local u = (phase + i / 6) % 1
      local light = sin(math.pi * u)
      local px = round(15 + i * 17 % 43 + 3 * sin(i * 4 + u * 4))
      local py = round(53 - i % 3 * 4 - u * 36)
      rect(px - 1, py - 1, 4, 4, 15541049, light * 0.32)
      rect(px, py, 2, 2, 16730195, light)
      if 0.78 < light then
        rect(px, py, 1, 1, 16764825, light)
      end
    end
  end, 72, 64)
end

function Writing.ground(ui, session, p, t)
  local x, y = center(p)
  local l = ui.layout
  local size = l.size / 8
  ui:image("StageInscription" .. p, lettering(ui, t), l.x + p % 8 * size, l.y + floor(p / 8) * size, size, size)
  if t.writingRead then
    return true
  end
  local b = session.storyBeat
  local beat = b and b.id == "writingRelease" and b.action.p == p and b or nil
  animated(ui, "StageMist" .. p, beat and "fumes" or "mist", x - 44, y - 45, beat, function(rect, clock)
    local opacity = beat and 1 - beat.age / 900 * 1.6 or 1
    if 0 < opacity then
      mist(rect, 44, 45, clock / 2500, opacity)
    end
  end, 88, 66)
  if p ~= session.world.state.pos or session.world:tile(p) ~= t then
    spirit(ui, p, session, false)
  end
  return true
end

function Writing.portrait(ui, session, p, t, x, y, size)
  local left, top = p % 8 * 72, floor(p / 8) * 72
  if ui.randomTerrain and require("UIBSTower/Masonry").randomSanctum(session.world:floor()) then
    ui:image("WritingStone", ui.randomTerrain, x, y, size, size, left, top, 72, 72)
  else
    local id, sx, sy, w, h = require("UIBSTower/Board").ground(p, session.world.state.floor, false)
    ui:image("WritingStone", ui:floorTexture(id, session.world:floor()), x, y, size, size, sx, sy, w, h)
  end
  local layer = ui.writingBase
  if layer and layer.texture and layer.used == ui.bossDraw then
    local a, b = max(left, layer.x), max(top, layer.y)
    local cw, ch = min(left + 72, layer.x + layer.w) - a, min(top + 72, layer.y + layer.h) - b
    local k = size / 72
    if 0 < cw and 0 < ch then
      ui:image("WritingStain", layer.texture, x + (a - left) * k, y + (b - top) * k, cw * k, ch * k, a - layer.x, b - layer.y, cw, ch)
    end
  end
  ui:image("TargetPortrait", lettering(ui, t), x, y, size, size)
  if t.writingRead then
    return
  end
  local b = session.storyBeat
  local beat = b and b.id == "writingRelease" and b.action.p == p and b or nil
  local f = surface(ui, "portraitSpirit", 72, 72)
  animateTexture(ui, f, beat, function(rect, clock)
    local u = beat and min(1, beat.age / 900) or 0
    if u < 0.625 then
      mist(rect, 36, 36, clock / 2500, 1 - u * 1.6)
    end
    if u < 1 then
      soul(rect, 36, 36, beat and beat.angle or clock * 8.0E-4 * math.pi, u)
    end
  end)
  ui:image("PortraitSpirit", f.texture, x, y, size, size)
end

local function victory(ui, session, list, slot)
  local fx = list[slot]
  local absorb = require("UIBSTower/StageAbsorption")
  local hero = require("UIBSTower/PickupFlight").hero
  local id = slot == "killSoul" and "BattleSoulGain" or "TileGain" .. slot
  
  local function draw(clock)
    local age = fx.healAge or clock - fx.start
    if age >= fx.span or list[slot] ~= fx then
      if list[slot] == fx then
        list[slot] = nil
      end
      local node = ui.nodes[id]
      if node then
        node.go:SetActive(false)
      end
      return
    end
    fx.tx, fx.ty = hero(session)
    local left, top = min(fx.x, fx.tx) - 68, min(fx.y, fx.ty) - 100
    for _, spot in pairs(fx.dust) do
      left, top = min(left, spot[1] - 10), min(top, spot[2] - 10)
    end
    left, top = floor(left), floor(top)
    local right, base = max(fx.x, fx.tx) + 68, max(fx.y, fx.ty) + 46
    for _, spot in pairs(fx.dust) do
      right, base = max(right, spot[1] + 10), max(base, spot[2] + 10)
    end
    fx.w = max(fx.w or 0, math.ceil((right - left) / 64) * 64)
    fx.h = max(fx.h or 0, math.ceil((base - top) / 64) * 64)
    local f = surface(ui, id, fx.w, fx.h)
    f.reset()
    absorb.paint(function(x, y, w, h, c)
      f.rect(x - left, y - top, w, h, c)
    end, fx, age / fx.span, clock)
    f.upload()
    plane(ui, id, f, left, top)
  end
  
  ui.animations[#ui.animations + 1] = draw
  draw(ui.clock or 0)
end

function Writing.foreground(ui, session)
  local gain = session.pickupGains and session.pickupGains[1]
  if session.corpseSequence and gain and gain.corpseSouls and not gain.absorbed then
    gain.absorbed = true
    require("UIBSTower/StageAbsorption").victory(session, gain.p, nil, gain.corpseSouls)
    session.sound:pickup({kind = "currency"}, 1, session.data.config.interface.interaction.pickupVolume)
  end
  if session.killSoul then
    victory(ui, session, session, "killSoul")
  end
  if session.pickupBursts then
    for slot in pairs(session.pickupBursts) do
      victory(ui, session, session.pickupBursts, slot)
    end
  end
  local p = session.world.state.pos
  local t = session.world:tile(p)
  if t and t.kind == "bloodWriting" and not t.writingRead then
    spirit(ui, p, session, true)
  end
  local b = session.storyBeat
  if not b or b.id ~= "writingRelease" then
    return
  end
  local fx = b.motion
  animated(ui, "StageAbsorb", "currency", fx.left, fx.top, b, function(rect, clock)
    require("UIBSTower/StageAbsorption").paint(rect, fx, (b.age - 120) / b.travel, clock)
  end, fx.w, fx.h)
end

function Writing.begin(session, action)
  if session.params and session.params.reducedMotion then
    return false
  end
  local world = session.world
  local t = world:shownTile(action.p)
  if t.kind ~= "bloodWriting" or t.writingRead or not session.data.config.bloodInscriptions[inscriptionId(t)] then
    return false
  end
  local x, y = center(action.p)
  if action.p == world.state.pos and world:tile(action.p) == t then
    x, y = x + 21, y - 19
  end
  local a = (session.screen.clock or 0) * 8.0E-4 * math.pi
  local sx, sy = soulOrigin(x, y, a)
  local travel = session.data.config.pickupFx.soulCurrency
  session:stopInput()
  session.choices, session.choiceDetail = nil, nil
  session.storyBeat = {
    id = "writingRelease",
    age = 0,
    span = max(900, 120 + travel),
    travel = travel,
    angle = a,
    action = action,
    motion = require("UIBSTower/StageAbsorption").create(session, action.p, sx, sy, center(world.state.pos))
  }
  session:render()
  return true
end

function Writing.release(ui, all)
  if ui.writingBase and (all or ui.writingBase.used ~= ui.bossDraw) then
    if ui.writingBase.texture then
      U.Object.Destroy(ui.writingBase.texture)
    end
    ui.writingBase = nil
  end
  if not ui.stageInk then
    return
  end
  for key, f in pairs(ui.stageInk) do
    if all or f.used ~= ui.bossDraw then
      U.Object.Destroy(f.texture)
      ui.stageInk[key] = nil
    end
  end
end

return Writing
