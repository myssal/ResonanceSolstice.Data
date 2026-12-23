local U = CS.UnityEngine
local BoardFilm = require("UIBSTower/BoardFilm")
local M = {}
local floorScenes = {
  [5] = "sixthTrain",
  [8] = "ninthTrain",
  [11] = "twelfthTrain",
  [17] = "eighteenthTrain",
  [18] = "nineteenthTrain",
  [19] = "twentiethTrain",
  [20] = "twentyFirstTrain"
}
local asset = "BSTower/art/scene-fx/MazeMemory"
local cloud = "BSTower/art/scene-fx/memory-cloud.bytes"
local trainCloud = "BSTower/art/scene-fx/train-cloud.bytes"
local clipRoot = "BSTower/art/scene-fx/memory-"
local tones = {
  dusk = {
    84,
    116,
    168,
    0.88,
    0.16,
    0.96
  },
  cold = {
    41,
    121,
    151,
    0.72,
    0.29,
    0.74
  },
  violet = {
    120,
    61,
    134,
    0.6,
    0.41,
    0.64
  },
  blood = {
    213,
    27,
    50,
    0.47,
    0.53,
    0.76
  },
  abyss = {
    255,
    8,
    35,
    0.24,
    0.8,
    0.57
  }
}
local floor, min, max = math.floor, math.min, math.max

local function round(x)
  return floor(x + 0.5)
end

local function clamp(x)
  return max(0, min(1, x))
end

local function smooth(x)
  x = clamp(x)
  return x * x * (3 - 2 * x)
end

local function wave(x)
  return math.sin(floor(x * 1024) % 1024 * math.pi / 512)
end

local function rng(seed)
  return function()
    seed = seed + 1831565813 & 4294967295
    local t = (seed ~ seed >> 15) * (seed | 1) & 4294967295
    t = (t ~ t + (t ~ t >> 7) * (t | 61)) & 4294967295
    return (t ~ t >> 14) / 4294967296
  end
end

function M.active(s)
  local w = s.world
  return w and not w.state.dead and not s.menu and floorScenes[w.state.floor] and s.dialogId == floorScenes[w.state.floor] and (s.opening or s.storyBeat and s.storyBeat.id == "trainReturn") and s.dialogId or nil
end

local function tracks(seed)
  local random, out = rng(seed), {}
  for i = 0, 14 do
    local wide = i == 14
    local period = (wide and 1.28 or 0.29) + random() * 0.51
    out[i + 1] = {
      wide = wide,
      row = i / 14,
      period = period,
      offset = random() * 2,
      seed = floor(random() * 4294967296)
    }
  end
  return out
end

local function packet(track, slot)
  local r = rng(track.seed ~ slot * 73244475)
  local delay = r() * 0.24
  local p = {
    delay = delay,
    life = 0.48 + r() * (0.5 - delay)
  }
  local cy = floor((track.wide and r() or track.row + (r() - 0.5) * 0.24) * 576)
  p.direction = r() < 0.5 and -1 or 1
  p.reach = 9 + floor(r() * 21)
  local cx = floor(r() * 576)
  local width = 576 * (0.06 + 0.76 * r() ^ 2)
  local count = track.wide and 1 or 6 + floor(r() * 7)
  for i = 1, count do
    local w = track.wide and 576 or max(9, min(575, round(width * (0.4 + r() * 1.15))))
    local x = max(0, min(576 - w, round(cx - w / 2 + (r() - 0.5) * 576 * 0.17)))
    local y = cy % 576
    local h = y < 575 and r() < 0.29 and 2 or 1
    local drift = (r() < 0.2 and -0.7 or 1) * (0.45 + 0.55 * r())
    p[i] = {
      x = x,
      y = y,
      w = w,
      h = h,
      drift = drift,
      split = 2 + floor(r() * 8),
      hot = track.wide or r() < 0.49
    }
    cy = cy + h + 1 + floor(r() * 4)
  end
  p.latch = 0.24 + r() * 0.22
  p.recoil = 0.61 + r() * 0.18
  return p
end

M.scanPacket = packet

local function bends(seed, block)
  local r = rng(seed ~ block * 73244475 ~ 125774857)
  local start = 0.34 + r() * 0.44
  local events = {}
  while start < 7.28 do
    local duration = min(0.72 + r() * 0.4, 8 - start)
    local event = {
      start = start,
      duration = duration,
      direction = r() < 0.5 and -1 or 1
    }
    local anchor = 576 * (0.12 + 0.76 * r())
    local ranks = r() < 0.5 and {
      2,
      1,
      3
    } or {
      3,
      1,
      2
    }
    if r() < 0.48 then
      ranks[4] = 3
    end
    local y = 0
    for _, rank in ipairs(ranks) do
      local h = round(576 * (({
        0.03,
        0.014,
        0.006
      })[rank] + r() * ({
        0.021,
        0.012,
        0.008
      })[rank]))
      local w = round(576 * (({
        0.34,
        0.18,
        0.07
      })[rank] + r() * ({
        0.4,
        0.32,
        0.23
      })[rank]))
      local full = rank == 1 and r() < 0.14
      local x = max(0, min(576 - w, round(anchor + (r() - 0.5) * 576 * (rank == 1 and 0.4 or 0.86) - w / 2)))
      local reach = 576 * (({
        0.03,
        0.015,
        0.009
      })[rank] + r() * ({
        0.013,
        0.014,
        0.009
      })[rank])
      local delay = rank == 1 and r() * 0.09 or 0.09 + r() * 0.29
      event[#event + 1] = {
        y = y,
        h = h,
        left = full and 0 or x,
        right = full and 576 or x + w,
        reach = reach,
        delay = delay,
        life = rank == 1 and 0.74 + r() * 0.15 or min(0.98 - delay, 0.38 + r() * 0.31),
        polarity = (rank == 1 or r() < 0.4) and 1 or -1,
        cut = 0.29 + r() * 0.3,
        cutWidth = r() < 0.66 and 1 or 2
      }
      y = y + h + round(576 * (0.012 + 0.024 * r()))
    end
    event.travel = 576 * (0.012 + r() * 0.04) * (r() < 0.5 and -1 or 1)
    local inset = math.abs(event.travel) + 2
    local top = inset + r() * max(0, 576 - y - 2 * inset)
    for _, b in ipairs(event) do
      b.y = b.y + top
    end
    events[#events + 1] = event
    start = start + duration + (r() < 0.28 and 0.18 + r() * 0.29 or 0.62 + r() * 1.44)
  end
  return events
end

local empty = string.char(0, 0, 128, 128)

local function encoded(left, right, dx, split)
  return string.char(round(left / 3), round(right / 3), max(0, min(255, 128 + dx)), max(0, min(255, 128 + split)))
end

local function tileRows(rows, x, y, w, h, dx, mode)
  local left, right = max(0, x), min(576, x + w)
  if left >= right then
    return
  end
  local span = encoded(left, right, dx, mode)
  for row = max(1, y + 1), min(576, y + h) do
    rows[row] = span
  end
end

local function fragments(seed, t, settings, swell, flash, sign)
  local density = settings.blockDensity
  local tick = floor(t * (5 + density * 4))
  local r = rng(seed ~ tick * 668265261)
  local count = floor(density * (0.88 + swell * 1.5 + flash * 1.1) + r())
  local tiles = {}
  for _ = 1, count do
    local x0, y0 = r() * 576, r() * 576
    for _ = 1, math.ceil(3 + density * 5) do
      local x = round(x0 / 16 + r() * 7 - 3) * 16
      local y = round(y0 / 16 + r() * 5 - 2) * 16
      local w = 16 * (1 + floor(r() * 5))
      local h = max(2, floor(16 * (0.22 + r() * 1.02)))
      local dx = round(sign * 576 * 0.115 * settings.boardWarp * (r() - 0.3))
      local stretch, cut, light = r() < 0.22, r(), r()
      local mode = (cut < 0.38 and 1 or cut < 0.76 and 2 or 3) + (stretch and 4 or 0)
      tileRows(tiles, x, y, w, h, dx, mode)
      if 0.42 < light then
        tileRows(tiles, x - dx, y, w + 16, 2, 0, 6)
      end
    end
  end
  return tiles
end

local function hold(rows, b, age, progress, direction, travel, gain)
  local strength = gain * direction * b.polarity * b.reach * smooth(age / 0.21) * smooth((1 - age) / 0.35)
  if math.abs(strength) < 0.55 then
    return
  end
  local top = round(b.y + (smooth(progress) - 0.5) * travel)
  local width = b.right - b.left + (b.left == 0 and 75 or 0) + (b.right == 576 and 75 or 0)
  local shoulder = min(floor(width / 3), max(round(width * 0.17), math.ceil(math.abs(strength) * 1.2) + 2))
  local cut = floor(b.h * b.cut)
  for row = max(0, -top), min(b.h - 1, 575 - top) do
    local q = (row + 0.5) * 2 / b.h - 1
    local turn = max(0, 1 - ((q + 0.24) / 0.76) ^ 2) ^ 2 - 0.53 * max(0, 1 - ((q - 0.4) / 0.6) ^ 2) ^ 2
    if b.folds then
      local phase = q * b.folds + age * 0.58
      turn = (1 - q * q) * (0.86 * wave(phase + 0.09 * wave(q * 1.2 + age)) + 0.14 * wave(phase * 2.1 + 0.25))
    end
    local torn = 0.2 < age and age < 0.7 and cut <= row and row < cut + b.cutWidth
    local dx = round(max(2 - shoulder, min(shoulder - 2, strength * (torn and -0.72 or turn * (1 - 1.35 * smooth((age - 0.72) / 0.24))))))
    if dx ~= 0 then
      rows[1 + top + row] = encoded(b.left, b.right, dx, 0)
    end
  end
end

local function courtRefraction(bowed, t, gain)
  local sin = math.sin
  local pulse = 0.62 + 0.38 * sin(5.6 * t - 0.9)
  for y = 1, 576 do
    local q = (y - 0.5) / 576
    local phase = q * 10.8 - t * 6.1
    local dx = round(gain * ((10 + 11 * pulse) * sin(phase + 0.51 * sin(q * 6.3 + t * 3.2)) + 7 * sin(q * 19.6 + t * 4.5) + 3 * pulse * sin(q * 41 - t * 10)))
    if dx ~= 0 then
      bowed[y] = encoded(0, 576, dx, 0)
    end
  end
end

local function signal(fx, t, gain, p)
  local span = 2.92 - 0.75 * p.boardWarp
  local slot = floor(t / span)
  local r = rng(fx.seed ~ slot * 1103515245 ~ 5610183)
  local elapsed = t - slot * span - 0.12 - r() * (span - 0.89)
  local gap = 0.19 + r() * 0.14
  
  local function hit(at)
    return at <= elapsed and elapsed < at + 0.092
  end
  
  local flash = (hit(0) or hit(gap) or p.signalFlash > 0.55 and hit(gap + 0.18)) and 1 or 0
  local swell = smooth((elapsed + 0.18) / 0.22) * smooth((gap + 0.46 - elapsed) / 0.32)
  local sign = r() < 0.5 and -1 or 1
  local shift = sign * round(p.dispersion * gain * (0.36 + 0.17 * wave(t * 0.81) + 0.46 * swell + 0.32 * flash))
  local damage = (fx.id == "lastRail" or 0.12 <= t) and gain or 0
  fx.mat:SetVector("_Signal", U.Vector4(shift, damage * clamp(0.31 + p.dispersion * 0.02 + 0.22 * swell + 0.18 * flash), flash * p.signalFlash * damage, damage * clamp(0.45 + 0.23 * p.blockDensity + 0.32 * swell)))
  local tiles = fragments(fx.seed, t, p, swell, flash, sign)
  local echoes = {}
  if 0 < flash and elapsed >= gap then
    local x0 = round(576 * (elapsed >= gap + 0.18 and 0.67 or 0.33))
    local y0 = round(576 * (0.1 + r() * 0.7))
    for i = 0, 1 + round(p.signalFlash * 5) do
      local w = 16 * (3 + floor(r() * (4 + p.signalFlash * 9)))
      local x = x0 - round(w * r())
      tileRows(echoes, x, y0 + i * 16, w, math.ceil(16 * (0.25 + r() * 0.75)), sign * 3, i % 3 == 0 and 24 or 72)
    end
  end
  local rows, bowed = {}, {}
  for _, track in ipairs(fx.tracks) do
    local clock = (t + track.offset) / track.period
    slot = floor(clock)
    if track.index ~= slot then
      track.packet = packet(track, slot)
      track.index = slot
    end
    local s = track.packet
    local age = (clock - slot - s.delay) / s.life
    if (fx.id == "lastRail" or 0.065 <= t) and 0 <= age and age < 1 and (not track.wide or age <= 0.2) then
      local kick = age < s.latch and 0.7 or age < s.recoil and 1 or -0.53
      for _, strip in ipairs(s) do
        local dx = round(gain * s.direction * kick * s.reach * strip.drift * p.boardWarp)
        if dx ~= 0 then
          local split = round(strip.split * gain * p.dispersion / 4) * (0 < dx and 1 or -1)
          local data = encoded(strip.x, strip.x + strip.w, dx, split)
          for y = strip.y + 1, strip.y + strip.h do
            rows[y] = data
          end
        end
      end
    end
  end
  if fx.id == "lastVertigo" then
    courtRefraction(bowed, t, gain)
  else
    local ht = t * (0.64 + 0.34 * p.boardWarp)
    local beat = floor(ht / 1.54)
    r = rng(fx.seed ~ beat * 4668201 ~ 436856)
    local age = (ht - beat * 1.54 - r() * 0.45) / (0.6 + p.boardWarp * 0.18)
    if 0 < age and age < 1 then
      local w = round(576 * (0.27 + r() * 0.25))
      local h = round(576 * (0.15 + r() * 0.16))
      local left = round(r() * (576 - w))
      local b = {
        left = left,
        right = left + w,
        h = h,
        y = round((0.04 + r() * 0.6) * 576),
        reach = 576 * (0.027 + r() * 0.014),
        polarity = 1,
        cut = 0.18 + r() * 0.6,
        cutWidth = 2,
        folds = 1.14 + r() * 1.18
      }
      hold(bowed, b, age, age, r() < 0.5 and -1 or 1, 40.32000000000001, gain * p.boardWarp * (1 + swell * 0.32))
    end
    local block = floor(ht / 8)
    if fx.block ~= block then
      fx.block = block
      fx.bends = bends(fx.seed, block)
    end
    for _, event in ipairs(fx.bends) do
      local u = (ht - block * 8 - event.start) / event.duration
      if 0 <= u and u < 1 then
        for _, b in ipairs(event) do
          local z = (u - b.delay) / b.life
          if 0 < z and z < 1 then
            hold(bowed, b, z, u, event.direction, event.travel, gain * p.boardWarp)
          end
        end
      end
    end
  end
  for y = 1, 576 do
    rows[y] = (rows[y] or empty) .. (bowed[y] or empty) .. (tiles[y] or empty) .. (echoes[y] or empty)
  end
  fx.strips:LoadRawTextureData(table.concat(rows))
  fx.strips:Apply(false, false)
end

local function load(kind, path, ui)
  return xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(kind))(ResManager, path, ui.key, false)
end

local cuts = {
  {
    -70,
    14,
    0.095
  },
  {
    -56,
    4,
    -0.13
  },
  {
    49,
    7,
    -0.11
  },
  {
    56,
    3,
    0.064
  }
}

function M.flashRows(ui, tick, force, opacity)
  local fx = ui.flashRows
  if not fx then
    fx = {
      mat = U.Material(load(U.Material, asset, ui)),
      strips = U.Texture2D(4, #cuts, U.TextureFormat.RGBA32, false, true)
    }
    fx.strips.filterMode = U.FilterMode.Point
    fx.strips.wrapMode = U.TextureWrapMode.Clamp
    fx.mat:SetTexture("_Strips", fx.strips)
    fx.mat:SetVector("_Board", U.Vector4(0, 0, 576, 0))
    fx.mat:SetVector("_Stage", U.Vector4(576, 576, 1, 0))
    fx.mat:SetVector("_TimeGain", U.Vector4(0, 0, 0, 0))
    fx.mat:SetVector("_Rail", U.Vector4(0, 0, 0, 0))
    ui.flashRows = fx
  end
  local l = ui.layout
  local k, drift = l.size / 576, tick % 4 * 2
  local rows = {}
  fx.mat:SetVector("_Signal", U.Vector4(0, 0, 0, opacity))
  for i, band in ipairs(cuts) do
    local top = 288 + band[1] + (0 > band[1] and drift or -drift)
    local dx = 0.02 < force and round(576 * band[3] * force) or 0
    local left, span = max(0, dx), dx ~= 0 and 576 - math.abs(dx) or 0
    rows[i] = empty .. empty .. encoded(0, 576, dx, 0) .. empty
    local g = ui:node("FlashRoom" .. i, "RawImage", l.x + left * k, l.y + top * k, span * k, band[2] * k)
    g.texture = fx.strips
    g.uvRect = U.Rect(left / 576, 1 - ((i - 0.5) * 576 / #cuts + 1.5) / 576, span / 576, 0)
    g.material = fx.mat
  end
  local data = table.concat(rows)
  if data ~= fx.last then
    fx.strips:LoadRawTextureData(data)
    fx.strips:Apply(false, false)
    fx.last = data
  end
end

function M.releaseFlash(ui)
  local fx = ui.flashRows
  if not fx then
    return
  end
  for i = 1, #cuts do
    local node = ui.nodes["FlashRoom" .. i]
    if node then
      node.graphic.material = nil
      node.graphic.texture = nil
      node.go:SetActive(false)
    end
  end
  U.Object.Destroy(fx.mat)
  U.Object.Destroy(fx.strips)
  ui.flashRows = nil
end

function M.release(ui)
  local fx = ui.mazeMemory
  if not fx then
    return
  end
  ui.mazeMemory = nil
  local node = ui.nodes.MazeMemoryField
  if node then
    node.graphic.material = nil
    node.go:SetActive(false)
  end
  BoardFilm.release(ui, fx.clips)
  require("UIBSTower/TrainPixels").release(fx)
  U.Object.Destroy(fx.mat)
  U.Object.Destroy(fx.strips)
  U.Object.Destroy(fx.cloud)
  ResManager:UnloadRes(asset, false, ui.key)
  ResManager:UnloadRes(fx.cloudPath, false, ui.key)
end

local function guestSeats(world)
  local s, f = world.state, world:floor()
  if s.floor == 11 then
    for i, t in ipairs(f.grid) do
      if t.twelfthGuest then
        return {
          i - 1
        }
      end
    end
    return {}
  end
  if s.floor == 5 then
    local near = f.exit < 8 and f.exit + 8 or f.route[#f.route - 1]
    local seats = {}
    for i, p in ipairs({
      near - 1,
      near + 1,
      near + 8,
      near,
      near + 7,
      near + 9
    }) do
      local cell = world:tile(p)
      if cell and cell.kind ~= "wall" and p ~= s.pos and p ~= seats[1] and (2 < i or floor(p / 8) == floor(near / 8)) then
        seats[#seats + 1] = p
        if #seats == 2 then
          break
        end
      end
    end
    return seats
  end
  if type(f.trainSeats) == "table" then
    return f.trainSeats
  end
  local excluded = {
    wall = true,
    door = true,
    up = true,
    down = true,
    bloodWriting = true,
    fallenHero = true
  }
  local available = {}
  
  local function distance(p)
    return math.abs(p % 8 - s.pos % 8) + math.abs(floor(p / 8) - floor(s.pos / 8))
  end
  
  for p = 0, 63 do
    if p ~= s.pos and not excluded[world:tile(p).kind] and not world:covering(p, false) then
      available[#available + 1] = p
    end
  end
  table.sort(available, function(a, b)
    local x, y = distance(a), distance(b)
    return x < y or x == y and a < b
  end)
  local near = table.remove(available, 1)
  if not near then
    return {}
  end
  local nextCell
  for _, p in ipairs(available) do
    if not nextCell or math.abs(p - near) < math.abs(nextCell - near) then
      nextCell = p
    end
  end
  return nextCell and {nextCell, near} or {near}
end

function M.actors(ui, s)
  local fx, l, state = ui.mazeMemory, ui.layout, s.world.state
  local cfg = ui.data.config.cinematics[fx.id]
  local reveal = fx.id == "twelfthTrain"
  local late = s.trainSeats ~= nil or reveal
  local seats = s.trainSeats or guestSeats(s.world)
  local k = l.size / 576
  local x, feet = state.pos % 8 * 72 + 36, floor(state.pos / 8) * 72 + 70
  local facing = state.facing or {0, 1}
  local arrival = 0 > facing[2] and "Back" or 0 < facing[2] and "Front" or 0 < facing[1] and "Right" or "Left"
  local ninth = fx.id == "ninthTrain"
  local view = ninth and (seats[1] and seats[1] % 8 > state.pos % 8 and "Right" or "Left") or arrival
  local heroArt = fx.id == "nineteenthTrain" and "karlRemnantIdle" or (ninth or late) and "karlGlitch" .. view or "karlIdle" .. (view == "Front" and "" or view)
  local returning = s.storyBeat and s.storyBeat.id == "trainReturn"
  if fx.id == "nineteenthTrain" then
    local line = ui.data.config.dialogues[fx.id][s.world:floor().trainPage + 1]
    if line and line.cue == "merge" then
      require("UIBSTower/LateTrain").merge(ui, s, fx, seats, x, feet, cfg, returning)
      return
    end
  end
  if returning then
    fx.release = fx.release or ui.clock or 0
  end
  if ninth and not fx.hug then
    for i, line in ipairs(ui.data.config.dialogues.ninthTrain) do
      if line.cue == "embrace" and i <= (s.world:floor().trainPage or 0) + 1 then
        fx.hug = ui.clock or 0
        break
      end
    end
  end
  if ui.nodes.Hero then
    ui.nodes.Hero.go:SetActive(false)
  end
  local film = require("UIBSTower/StoryFilm")
  local shadows = require("UIBSTower/BoardShadows")
  
  local function sprite(label, art, px, py, time, mirror, alpha)
    local im = ui.bank:lookup("image", "loot-" .. art)
    local animated = im.w == 704 and im.h == 528
    local cycle = film.actorCycle(ui, art)
    local cel = animated and floor(time * 48 / cycle) % 48 or 0
    local w, h = animated and 88 or im.w, animated and 88 or im.h
    local sole = animated and 79 or w == 88 and 80 or 71
    if art:match("^karlGlitch") or art == "karlRemnantIdle" then
      sole = 80
    end
    ui:frame(label, im, cel % 8 * w, floor(cel / 8) * h, w, h, l.x + (round(px) - floor(w / 2)) * k, l.y + (round(py) - sole) * k, w * k, h * k, mirror)
    for i = 1, #im.pages do
      local n = ui.nodes[label .. "Page" .. i]
      if n then
        n.graphic.color = U.Color(1, 1, 1, alpha)
      end
    end
  end
  
  local function paint(clock)
    local age = max(0, clock - fx.start)
    local u = returning and clamp(0.041666666666666664 + 0.9583333333333334 * max(0, s.storyBeat.age - (cfg.vanishMs or 0)) / cfg.returnMs) or 0
    local hold = fx.release or clock
    local opacity = cfg.fadeMs and clamp((hold - fx.start) / cfg.fadeMs) or 1
    
    local function guests(front)
      for i, p in ipairs(seats) do
        local px, py = p % 8 * 72 + 36, floor(p / 8) * 72 + 70
        if i == 2 and fx.hug then
          local hug = clamp((hold - fx.hug) / cfg.hugMs)
          px = px + (x + (seats[1] % 8 > p % 8 and 1 or -1) * cfg.hugPx - px) * hug
          py = py + (feet - py) * cfg.hugY * hug
        end
        py = py + (reveal and 0 or i == 1 and -2 or 1)
        if py > feet == front then
          local art = i == 1 and cfg.firstArt or cfg.guestArt
          if returning and reveal then
            shadows.trainGuest(ui, "TrainShadow" .. i, px, py, 1)
            BoardFilm.draw(ui, fx.clips, "TrainReveal", "BSTower/art/scene-fx/train-reveal.bytes", u * 1740, round(px), round(py) - 12)
          elseif returning then
            require("UIBSTower/TrainPixels").visitor(ui, fx, i, art, hold, round(px), round(py), u, opacity)
          else
            shadows.trainGuest(ui, "TrainShadow" .. i, px, py, opacity)
            sprite("TrainGuest" .. i, art, px, py, hold, false, opacity)
          end
        end
      end
    end
    
    guests(false)
    if not ui.fixedOrder then
      ui:node("TrainHeroPage1", "RawImage", 0, 0, 0, 0)
      ui:node("TrainShift", "RawImage", 0, 0, 0, 0)
    end
    local intro = (ninth or late) and fx.intro and age < fx.intro.duration
    if returning or not (ninth or late) and age < cfg.shiftMs or intro then
      if intro or late or ui.data.config.heroes.active ~= "grimm" then
        local clip = intro and fx.intro or film.open(ui, "finia-shifts")[ui.data.config.heroes.active .. view .. "toGrimm"]
        local elapsed = intro and age or clip.duration * (returning and u or 1 - clamp(age / cfg.shiftMs))
        film.draw(ui, "TrainShift", clip, elapsed, l.x + x * k, l.y + feet * k, k, 60, 96)
      else
        local direction = returning and (ninth and "leave-fault-" or "leave-") or "enter-"
        local elapsed = returning and s.storyBeat.age * 520 / cfg.returnMs or age * 560 / cfg.shiftMs
        BoardFilm.draw(ui, fx.clips, "TrainShift", clipRoot .. direction .. view .. ".bytes", elapsed, x, feet)
      end
      if ui.nodes.TrainHeroPage1 then
        ui.nodes.TrainHeroPage1.go:SetActive(false)
      end
    else
      if ui.nodes.TrainShift then
        ui.nodes.TrainShift.go:SetActive(false)
      end
      sprite("TrainHero", heroArt, x, feet, clock, view == "Right" and fx.id ~= "nineteenthTrain", 1)
    end
    guests(true)
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint(ui.clock or 0)
  if fx.id == "twentyFirstTrain" and (returning or s.opening and s.opening.actor == "abyssEye") then
    require("UIBSTower/TrainInk").eye(ui, s, returning)
  end
end

local function memoryLight(t, sky, profile, red, seed)
  local slot = floor(t / 1.65)
  local r = rng(seed ~ slot * 73244475)
  local start = 0.16 + r() * 0.65
  local duration = 0.25 + r() * 0.48
  local age = t - slot * 1.65 - start
  
  local function pulse(at, width)
    return smooth(1 - math.abs(age - at) / width)
  end
  
  local burst = profile.flicker * (pulse(0, 0.118) - 0.58 * pulse(0.14, 0.085) + 0.44 * pulse(duration, 0.115))
  local mono = red and smooth((age + 0.065) / 0.095) * smooth((duration - age) / 0.11) or smooth((wave(sky / 5.4 - 0.15) + 0.31) * 1.24)
  local drop = profile.grade == "abyss" and profile.flicker * pulse(duration + 0.025, 0.14) or 0
  return mono, drop, burst
end

function M.draw(ui, s, id)
  local state = s.world.state
  local morning = id == "stationSky"
  local rail, skyOnly = id == "lastRail", id == "lastRoomSky" or morning
  local cfg = ui.data.config.cinematics[id]
  local vertigo = id == "lastVertigo"
  local preset = skyOnly and ui.data.catalog.lastRemnantWall.skyPreset or rail and "sen0" or vertigo and "sen10" or cfg.mazePreset
  local profile = ui.data.config.mazeHallucinations[preset]
  if vertigo then
    profile = setmetatable({
      boardWarp = profile.boardWarp * 1.36,
      speed = profile.speed * 1.15
    }, {__index = profile})
  end
  local seed = (skyOnly or vertigo) and state.seed or state.seed ~ (rail and 279 or state.floor + 1)
  local returning = cfg and s.storyBeat and s.storyBeat.id == "trainReturn"
  local fx = ui.mazeMemory
  if not fx or fx.id ~= id or fx.seed ~= seed then
    M.release(ui)
    fx = {
      id = id,
      seed = seed,
      clips = {},
      start = (ui.clock or 0) - (returning and 650 or 0),
      tracks = tracks(seed),
      skyGain = returning and 1 or 0
    }
    fx.intro = s.trainIntro
    fx.mat = U.Material(load(U.Material, asset, ui))
    if not rail then
      fx.mat:SetVector("_Rail", U.Vector4(0, 0, 0, 0))
    end
    fx.strips = U.Texture2D(4, 576, U.TextureFormat.RGBA32, false, true)
    fx.strips.filterMode = U.FilterMode.Point
    fx.strips.wrapMode = U.TextureWrapMode.Clamp
    fx.cloud = U.Texture2D(256, 128, U.TextureFormat.RGBA32, false, true)
    fx.cloud.wrapMode = U.TextureWrapMode.Repeat
    fx.cloud.filterMode = U.FilterMode.Bilinear
    fx.cloudPath = floorScenes[state.floor] == id and trainCloud or cloud
    fx.cloud:LoadRawTextureData(load(U.TextAsset, fx.cloudPath, ui).bytes)
    fx.cloud:Apply(false, true)
    fx.mat:SetTexture("_Strips", fx.strips)
    fx.mat:SetTexture("_Cloud", fx.cloud)
    ui.mazeMemory = fx
  end
  
  local function stationTime()
    return max(0, s.elapsedMs - (s.lastCueBegan or s.elapsedMs))
  end
  
  local legacySky = fx.mat.HasProperty and not fx.mat:HasProperty("_StationDaylight")
  if morning and legacySky then
    require("UIBSTower/EndgameArena").fullFilm(ui, "station-sky", stationTime, 16, true)
    return
  end
  local l = ui.layout
  ui:image("MazeMemoryField", ui:texture("uiBrand"), 0, 0, l.width, l.height)
  ui.nodes.MazeMemoryField.graphic.material = fx.mat
  local tone = tones[profile.grade]
  local skyExposure = profile.exposure * tone[6]
  if legacySky and (rail or skyOnly) and profile.grade == "abyss" and profile.palette == "redMono" then
    skyExposure = skyExposure * 1.5
  end
  fx.mat:SetVector("_Stage", U.Vector4(l.width, l.height, l.scale, seed % 65521))
  fx.mat:SetVector("_Board", U.Vector4(l.x, l.y, l.size, skyOnly and 1 or 0))
  fx.mat:SetVector("_Profile", U.Vector4(morning and 0.56 or profile.warp, profile.contrast, profile.blackPoint, profile.toneContrast))
  fx.mat:SetVector("_Ink", U.Vector4(tone[1] / 255, tone[2] / 255, tone[3] / 255, tone[5]))
  
  local function paint(clock, centers, top, span, exposure)
    local ms = morning and stationTime() or (rail or skyOnly) and clock or max(0, clock - fx.start)
    if skyOnly then
      local frame = floor(ms * 0.024)
      if frame == fx.skyFrame then
        return
      end
      fx.skyFrame = frame
    end
    local u = returning and clamp(0.041666666666666664 + 0.9583333333333334 * max(0, s.storyBeat.age - (cfg.vanishMs or 0)) / cfg.returnMs) or 0
    if not returning then
      fx.skyGain = skyOnly and 1 or smooth(ms / 650)
    end
    local gain = smooth(ms / 420) * (1 - u)
    if rail then
      gain = 0.18 + 0.16 * math.sin(ms * 0.0031) ^ 12
      fx.skyGain = 1
      fx.mat:SetVector("_Rail", U.Vector4(top, span, exposure, ms * 0.001))
      fx.mat:SetVector("_Centers", centers)
    end
    local tick = floor(ms * 0.03)
    if not skyOnly and (fx.tick ~= tick or rail) then
      fx.tick = tick
      signal(fx, ms / 1000, gain, profile)
    end
    local t = rail and ms / 1000 or floor(ms * 0.024) / 24
    if morning then
      fx.mat:SetVector("_TimeGain", U.Vector4(t * 0.46, 1, 0, 0))
      fx.mat:SetVector("_Air", U.Vector4(0, 0, 0, 1))
      return
    end
    local sky = t * profile.speed
    local red = profile.palette == "redMono"
    local mono, drop, burst = memoryLight(t, sky, profile, red, rail and state.seed or seed)
    local tint = 1 - mono
    fx.mat:SetVector("_Light", U.Vector4(mono + tint * (red and 1.92 or 1.06 + 0.53 * wave(sky * 0.34 + 0.05)), mono + tint * (red and 0.048 or 0.92 + 0.47 * wave(sky * 0.34 + 0.39)), mono + tint * (red and 0.075 or 1.2 + 0.48 * wave(sky * 0.34 + 0.7)), skyExposure * (1 + 0.72 * burst) * (1 - drop * 0.74)))
    fx.mat:SetVector("_TimeGain", U.Vector4(sky, fx.skyGain * (1 - smooth(u)), gain, tick))
    fx.mat:SetVector("_Air", U.Vector4(burst, red and 0 or tint, profile.grade == "abyss" and 1 or 0, 0))
    if rail then
      mono, drop = memoryLight(t, sky, profile, red, seed)
    end
    fx.mat:SetVector("_Grade", U.Vector4(tone[4], red and mono or mono * 0.62, drop, profile.signalFlash))
  end
  
  if rail then
    return paint
  end
  ui.animations[#ui.animations + 1] = paint
  paint(ui.clock or 0)
end

return M
