local Train = {}
local Memory = require("UIBSTower/MazeMemory")
local U = CS.UnityEngine
local Shadows = require("UIBSTower/BoardShadows")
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

local function animate(ui, fn)
  ui.animations[#ui.animations + 1] = fn
  fn(ui.clock or 0)
end

function Train.flash(ui, s, prefix)
  local beat, l = s.storyBeat, ui.layout
  local text = ui:named(ui.data:text(prefix(ui.data, s.dialogId, s.opening) .. "text", s.opening.text))
  Train.flashText(ui, beat, text)
end

local strips = {
  {
    -56,
    2,
    7,
    34
  },
  {
    -51,
    4,
    45,
    86
  },
  {
    -47,
    3,
    -6,
    30
  },
  {
    -43,
    6,
    18,
    71
  },
  {
    -36,
    4,
    39,
    106
  },
  {
    -33,
    7,
    -9,
    61
  },
  {
    -27,
    3,
    69,
    99
  },
  {
    -23,
    10,
    11,
    87
  },
  {
    -16,
    4,
    34,
    108
  },
  {
    -11,
    8,
    -7,
    79
  },
  {
    -4,
    11,
    17,
    104
  },
  {
    4,
    4,
    -7,
    47
  },
  {
    10,
    9,
    5,
    90
  },
  {
    17,
    6,
    24,
    109
  },
  {
    24,
    5,
    -5,
    68
  },
  {
    31,
    7,
    37,
    94
  },
  {
    38,
    4,
    10,
    54
  },
  {
    43,
    2,
    65,
    104
  },
  {
    47,
    3,
    -4,
    31
  },
  {
    52,
    2,
    38,
    76
  }
}

function Train.flashText(ui, beat, text)
  if not text or text == "" then
    return
  end
  local l = ui.layout
  local k = l.size / 576
  local y = l.y + l.size / 2
  local atlas = require("UIBSTower/TrainGlyph").open(ui)
  local letters = {}
  for _, cp in utf8.codes(text) do
    letters[#letters + 1] = utf8.char(cp)
  end
  local advance = min(62, 385.92 / #letters)
  local width, size = round(advance * 32 / 26), round(advance * k)
  local clear = U.Color(0, 0, 0, 0)
  animate(ui, function()
    local u = clamp(beat.age / beat.span)
    local a, tick = min(1, u * 12, (1 - u) * 7), floor(u * 24)
    
    local function pulse(at, width)
      return max(0, 1 - math.abs(u - at) / width)
    end
    
    local force = beat.reducedMotion and 0 or max(pulse(0.19, 0.18), pulse(0.57, 0.13), 0.52 * pulse(0.82, 0.08))
    Memory.flashRows(ui, tick, force, a)
    local phase = floor(tick / 2)
    for index, v in ipairs(strips) do
      local i, h = index - 1, v[2]
      local move = ((phase + i * 3) % 5 - 2) * force
      local left, right = round(5.76 * (v[3] + move * 2.4)), round(5.76 * (v[4] + move * 3.8))
      local span = right - left
      local split = left + round(span * (0.16 + i * 7 % 13 * 0.05))
      local gap = round(span * (i % 4 == 0 and 0.18 or 0.025 + i % 3 * 0.034))
      local color = 7 <= h and U.Color(0.071, 0.027, 0.075, 0.93 * a) or 4 <= h and U.Color(0.141, 0.051, 0.114, 0.85 * a) or U.Color(0.267, 0.078, 0.161, 0.68 * a)
      
      local function bar(part, x0, x1, offset, height, tint)
        x0, x1 = max(0, min(576, x0)), max(0, min(576, x1))
        ui:box("TrainBand" .. index .. part, l.x + round(x0 * k), round(y + (v[1] + offset) * k), max(1, round(x1 * k) - round(x0 * k)), max(1, round(height * k)), x0 < x1 and tint or clear)
      end
      
      bar("L", left, split, 0, h, color)
      bar("R", split + gap, right, 0, h, color)
      if i % 3 == 1 then
        bar("Lip", right - round(span * (0.09 + i % 4 * 0.065)), right, h - 1, 1, i % 2 == 1 and U.Color(0.584, 0.188, 0.282, 0.68 * a) or U.Color(0.345, 0.259, 0.329, 0.64 * a))
      end
    end
    local recoil = (u < 0.4 and 1 or -1) * round(force * 576 * 0.09)
    local cut = -28 + tick * 11 % 24
    
    local function slice(i, top, bottom, shift)
      local id = "TrainFlash" .. i
      
      local function row(key, dx, dy, color)
        local left = 288 - (#letters - 1) * advance / 2 - width / 2
        local gy = dy - 38
        local lo, hi = max(0, top - gy), min(76, bottom - gy)
        for j, ch in ipairs(letters) do
          local name = id .. key .. (j == 1 and "" or j)
          local tile = atlas.index[ch]
          local x = l.x + round(left + (j - 1) * advance + dx) * k
          if tile then
            ui:image(name, atlas.tex, x, y + (lo + gy) * k, width * k, (hi - lo) * k, tile.x, tile.y + lo * 32 / 76, 32, (hi - lo) * 32 / 76)
            ui.nodes[name].graphic.color = color
          else
            local box = name .. "Clip"
            ui:box(box, x, y + (lo + gy) * k, width * k, (hi - lo) * k, clear)
            local clip = ui.nodes[box]
            if not clip.mask then
              clip.mask = clip.go:AddComponent(typeof(U.UI.RectMask2D))
            end
            local parent = ui.clipParent
            ui.clipParent = clip.rect
            ui:label(name .. "Dynamic", ch, 0, (-26 - lo) * k, width * k, 128 * k, size, true, color)
            ui.clipParent = parent
          end
        end
      end
      
      if i == 2 or i == 4 then
        row("Echo", -round(shift * 0.55), 0, U.Color(0.40784313725490196, 0.08627450980392157, 0.18823529411764706, shift ~= 0 and a or 0))
        row("Split", shift - (shift < 0 and -1 or 1) * math.ceil(force * 5), 0, U.Color(0.40784313725490196, 0.5764705882352941, 0.5882352941176471, shift ~= 0 and a or 0))
      end
      row("Shade", shift + 3, 2, 0.02 < force and U.Color(0.6078431372549019, 0.12549019607843137, 0.25882352941176473, a) or U.Color(0.4392156862745098, 0.054901960784313725, 0.1568627450980392, a))
      row("Ink", shift, 0, 0.02 < force and U.Color(1, 0.4745098039215686, 0.49411764705882355, a) or U.Color(1, 0.44313725490196076, 0.44313725490196076, a))
    end
    
    if force <= 0.02 then
      recoil = 0
    end
    slice(1, -44, cut, 0)
    slice(2, cut, cut + 12, recoil)
    slice(3, cut + 12, 12, 0)
    slice(4, 12, 18, -round(recoil * 0.78))
    slice(5, 18, 44, 0)
  end)
end

local Pixels = require("UIBSTower/TrainPixels")

local function stage(grid, cells)
  local function free(p)
    local t = grid[p + 1]
    
    return p == cells[1] or p == cells[2] or p == cells[3] or t and t.kind == "empty" and not t.visit
  end
  
  local routes = {}
  for i, start in ipairs(cells) do
    local paths, queue = {
      [start] = {}
    }, {start}
    local j = 1
    while queue[j] do
      local p = queue[j]
      j = j + 1
      for _, q in ipairs({
        p - 8,
        p - 1,
        p + 1,
        p + 8
      }) do
        if 0 <= q and q < 64 and 1 >= math.abs(q % 8 - p % 8) and not paths[q] and free(q) then
          local route = {
            table.unpack(paths[p])
          }
          route[#route + 1] = q
          paths[q] = route
          queue[#queue + 1] = q
        end
      end
    end
    routes[i] = paths
  end
  local best, pair, center, paths = math.huge, false, cells[2], {
    {},
    {},
    {}
  }
  for p = 0, 63 do
    if free(p) then
      local wide = p % 8 < 7 and free(p + 1)
      local score, trip = wide and 0 or 5, {}
      for i, r in ipairs(routes) do
        local route = r[p]
        if wide and r[p + 1] and (not route or #r[p + 1] < #route) then
          route = r[p + 1]
        end
        if not route then
          score = math.huge
          break
        end
        score = score + #route * #route
        trip[i] = route
      end
      if best > score then
        best, pair, center, paths = score, wide, p, trip
      end
    end
  end
  return {
    x = center % 8 * 72 + (pair and 72 or 36),
    feet = center // 8 * 72 + 59,
    radius = pair and 32 or 24,
    paths = paths,
    cells = cells
  }
end

local function pose(i, stage, ms, p)
  local clock = ms * 2 * math.pi / 2400
  local angle = clock - 1.15 + 0.12 * math.sin(clock * 2) + math.pi / 2 + (2 - i) * 2 * math.pi / 3
  local spread = 0.9 + 0.16 * math.cos(clock * 2 + 0.45)
  local dx = stage.radius * spread * math.cos(angle)
  local px = stage.x + dx
  local z = stage.feet - 23 + 21 * spread * math.sin(angle) + 0.23 * math.sin(clock + 0.4) * dx
  if stage.cells then
    local route = stage.paths[i]
    local t = p * (#route + 1)
    local k = min(#route, floor(t))
    local from = route[k] or stage.cells[i]
    p = t - k
    if k < #route then
      local to = route[k + 1]
      px, z = to % 8 * 72 + 36, to // 8 * 72 + 36
    end
    px = px * p + (from % 8 * 72 + 36) * (1 - p)
    z = z * p + (from // 8 * 72 + (k == 0 and 70 or 36)) * (1 - p)
  end
  return {
    i = i,
    x = round(px),
    feet = round(z),
    z = z
  }
end

local function trio(ui, id, ox, oy, k, stage, fx, cfg, beat, hero)
  local arts = {
    cfg.firstArt,
    "karlRemnantIdle",
    cfg.guestArt
  }
  local model
  if beat then
    local function bodyAt(i)
      return Pixels.torn(ui, fx, i, arts[i], fx.mergeAge, smooth(fx.mergeAge / cfg.mergeMs))
    end
    
    local function birth(i, t)
      local age = fx.mergeAge + max(0, (24 * t - 1) / 23) * beat.span
      return pose(i, stage, age, smooth(age / cfg.mergeMs))
    end
    
    model = Pixels.trioPlan(ui, fx, stage.x, stage.feet, hero, bodyAt, birth, hero.state)
  end
  animate(ui, function(clock)
    local ms = beat and fx.mergeAge + beat.age or max(0, clock - fx.mergeAt)
    local blend = stage.cells and smooth(ms / cfg.mergeMs) or 1
    local actors = {}
    for i = 1, 3 do
      local q = pose(i, stage, ms, blend)
      actors[i] = q
      if not beat and stage.cells then
        Shadows.trainGuest(ui, "TrioShadow" .. i, q.x, q.feet, 1)
      end
    end
    table.sort(actors, function(a, b)
      return a.z < b.z or a.z == b.z and a.i < b.i
    end)
    if beat then
      local u = clamp(0.041666666666666664 + 0.9583333333333334 * beat.age / beat.span)
      Pixels.exit(ui, fx, model, actors, u, hero.x, hero.feet)
      return
    end
    for rank, q in ipairs(actors) do
      local a = Pixels.torn(ui, fx, q.i, arts[q.i], ms, blend)
      Pixels.show(ui, fx, id .. rank .. "_1Page1", a, q.x, q.feet, ox, oy, k)
    end
  end)
end

function Train.merge(ui, s, fx, seats, x, feet, cfg, returning)
  local now = ui.clock or 0
  local beat = returning and s.storyBeat
  if beat then
    fx.mergeAge = fx.mergeAge or fx.mergeAt and now - fx.mergeAt or s.world:floor().trainMergeAge or cfg.mergeMs
  else
    fx.mergeAt = fx.mergeAt or now
  end
  for _, id in ipairs({"Hero", "HeroShadow"}) do
    if ui.nodes[id] then
      ui.nodes[id].go:SetActive(false)
    end
  end
  fx.stage = fx.stage or stage(s.world:floor().grid, {
    seats[1],
    s.world.state.pos,
    seats[2]
  })
  trio(ui, "Trio", nil, nil, nil, fx.stage, fx, cfg, beat, {
    x = x,
    feet = feet,
    state = s.world.state
  })
end

function Train.portrait(ui, x, y, size)
  trio(ui, "TrioPortrait", x, y, size / 148, {
    x = 74,
    feet = 129,
    radius = 32
  }, ui.mazeMemory, ui.data.config.cinematics.nineteenthTrain)
end

local searchFilms = {
  sabinaDiary = "karl-diary",
  sabinaLetter = "train-letter"
}

function Train.beginLetter(s, old, id)
  local entry = s.data.config.clues[id]
  local name = entry and searchFilms[entry.category]
  if not name then
    return
  end
  local cfg = s.data.config
  for i, cell in ipairs(old.floors[old.floor + 1].grid) do
    local t = cell.visit or cell
    local now = s.world:tile(i - 1)
    local fragment = t.kind == "karlLetter" and not t.lootOnly and (t.fragment or "sabinaLetter11") or t.kind == "fallenHero" and t.diaryFragment
    if fragment == id and t.searchedClue ~= id and (now.visit or now).searchedClue == id then
      local rise, hold = round(cfg.interface.orbs.pickupFlightMs * 0.32), cfg.pickupFx.orbBling
      local gain = cfg.interface.interaction.pickupVolume
      s.letterFlight = {
        cell = i - 1,
        age = 0,
        rise = rise,
        hold = hold,
        flash = rise + hold * 0.08,
        volume = gain,
        path = "BSTower/art/scene-fx/" .. name .. ".bytes"
      }
      s.sound:pickup({kind = "book"}, 1, gain)
      return
    end
  end
end

function Train.stepLetter(s, dt)
  local v = s.letterFlight
  if v.age < v.flash and v.age + dt >= v.flash and v.volume > 0 then
    s.sound:play("fxClueGlint", v.volume / 100)
  end
  v.age = v.age + dt
  if v.age >= v.rise + v.hold + 330 then
    s.letterFlight = nil
    s:render()
  end
end

function Train.drawLetter(ui, s)
  local film = require("UIBSTower/BoardFilm")
  ui.trainLetter = ui.trainLetter or {}
  local v, p = s.letterFlight, s.world.state.pos
  local x, y = p % 8 * 72 + 36, floor(p / 8) * 72 + 36
  local hx, hy = x + (y < 76 and (x < 288 and 62 or -62) or 0), max(36, y - 62)
  local sx, sy = v.cell % 8 * 72 + 36, floor(v.cell / 8) * 72 + 36
  animate(ui, function()
    local rise = 1 - (1 - clamp(v.age / max(1, v.rise))) ^ 3
    local hold = clamp((v.age - v.rise) / max(1, v.hold))
    local collect = clamp((v.age - v.rise - v.hold) / 330)
    local px = sx + (hx - sx) * rise + (x - hx) * smooth(collect)
    local py = sy + (hy - sy) * rise + (y - 2 - hy) * smooth(collect)
    local ms = 352 * clamp(v.age / max(1, v.rise)) + 480 * hold + 330 * collect
    film.draw(ui, ui.trainLetter, "TrainLetter", v.path, ms, round(px), round(py))
  end)
end

function Train.releaseLetter(ui)
  require("UIBSTower/BoardFilm").release(ui, ui.trainLetter)
  ui.trainLetter = nil
end

return Train
