local Endgame = {}
local Sound = require("BSTower/Sound")
local Glyph = require("UIBSTower/TrainGlyph")
Endgame.replay = require("UIBSTower/FinalReplay").start
local U = CS.UnityEngine
local dialogueSounds = {
  mystery = "fxMabelFilmMid",
  arrival = "fxSleepEyelid",
  dark = "fxSleepFold",
  gift = "fxMabelFilmHigh",
  vertigo = "fxSleepFold",
  flood = "fxKaiserIntake",
  fall = "fxPortalSlip",
  car = "gateSlam",
  pain = "fxSleepTear",
  collapse = "fxAbyssCoreBurst",
  wake = "fxBloodBloomGather",
  bloom = "fxBloodBloomSpines",
  assistArrival = "fxMirandaArrival",
  frenzy = "fxKaiserThroat",
  hoodCall = "fxWatchLand",
  watch = "fxHeavyChime",
  farewell = "fxArcanaEcho",
  again = "fxBloodMistFall",
  resume = "fxWatchLand",
  names = "fxSleepFold",
  white = "fxChime"
}

local function choice(id, label, title, disabled)
  return {
    label = label,
    title = title,
    disabled = disabled,
    action = {
      kind = "courtChoice",
      id = id
    }
  }
end

local function filled(t, v)
  for _, item in ipairs(t or {}) do
    if item == v then
      return true
    end
  end
  return false
end

local function restoreSummons(session, boss)
  local state = session.world.state
  local roster = boss.ashSpirits or {}
  local missing = {}
  local cfg = session.data.config
  local tier = cfg.difficulties[1]
  for _, t in ipairs(cfg.difficulties) do
    if t.id == state.difficulty then
      tier = t
    end
  end
  local migration = (session.data.catalog.migrations or {}).trialWard
  for index, id in ipairs(session.combat.spirits) do
    local old = roster[id]
    if old and migration and (boss.rounds or 0) + 1 < cfg.depth.summonRound * index then
      local rate = (old.tierBase or {}).hpRate or tier.bossHp
      
      local function matches(base)
        return base and (not old.tierBase or old.tierBase.hp == base) and old.maxHp == math.floor(base * rate / 100 + 0.5)
      end
      
      if (matches(migration.spiritHp[id]) or matches((migration.spiritHpV1 or {})[id])) and old.hp == old.maxHp and (old.rounds or 0) == 0 and not old.firstSpent then
        do
          local raw = require("BSTower/WorldGeneration").enemy(cfg, state.floor, id).hp
          old.hp = math.max(1, math.floor(raw * tier.bossHp / 100 + 0.5))
          old.maxHp = old.hp
          if old.tierBase then
            old.tierBase.hp = raw
          end
        end
      end
    end
    if not roster[id] then
      do
        local enemy = require("BSTower/WorldGeneration").enemy(session.data.config, state.floor, id)
        enemy.ashSpirit, enemy.maxHp, enemy.gold = true, enemy.hp, 0
        roster[id] = enemy
        missing[#missing + 1] = enemy
      end
    end
  end
  if 0 < #missing then
    require("BSTower/WorldCampaign").applyMapDifficulty({
      data = session.data,
      state = {
        difficulty = state.difficulty,
        floors = {
          {grid = missing}
        }
      }
    })
    boss.ashSpirits = roster
  end
  if boss.counterUsed ~= nil or boss.counterTurns ~= nil then
    boss.counterUsed, boss.counterTurns, boss.exposed = nil, nil, nil
  end
end

function Endgame.confirmConcession(session)
  if session.storyBeat.id ~= "concession" then
    return false
  end
  session:stopInput()
  session.storyBeat = nil
  session.choiceDetail = session.screen:text("mabelConcedeLine")
  session.choices = {
    {
      label = "continue",
      action = {kind = "storyNext"}
    },
    notice = {
      title = session.screen:text("mabelConcedes"),
      required = true
    }
  }
  session:render()
  return true
end

local contactCue = {
  allyVerdict = true,
  axe = true,
  allyRend = true,
  frenzy = true,
  hood = true
}

local function contactScore(session, key)
  if not contactCue[key] then
    return
  end
  return require("BSTower/Data").endContacts()[key]
end

local function siphonTrack(session, f, score)
  local arena = require("UIBSTower/EndgameArena")
  local state = session.world.state
  local x, y = arena.point(session, state.pos)
  local ex, ey = arena.point(session, f.eyeSeat)
  local from, to = {x = ex, y = ey}, {x = x, y = y}
  local hp = state.hp
  local initial = type(f.drainStart) == "table" and f.drainStart.hero or hp
  local drainMs = 3200
  local hits = {}
  for i = math.max(2, (f.lastContact or 0) + 1), #score.hits + 1 do
    local cue = score.hits[i]
    local at = cue and cue.at or drainMs
    local after = math.min(hp, math.max(1, math.ceil(initial * (cue and 1 - at / drainMs * 0.96 or 0.04))))
    if hp > after then
      hits[#hits + 1] = {
        at = at,
        beat = i - 1,
        art = "eyeSiphon",
        hero = true,
        from = from,
        to = to,
        damage = hp - after
      }
      hp = after
    end
  end
  return {
    score = {hitResponses = hits}
  }
end

local function eyeCutTrack(session, f, score, beat)
  local eye = f.grid[f.eyeSeat + 1]
  local spec = session.data.config.monsters[eye.type]
  if not spec or not spec.bleedsOnHit then
    return
  end
  local hood = beat.id == "hood"
  local done = f.lastContact or 0
  if done >= #score.hits then
    return
  end
  local x, y = require("UIBSTower/EndgameArena").point(session, f.eyeSeat)
  local hits, to = {}, {x = x, y = y}
  local hp = eye.hp
  local cap = type(eye.maxHp) == "number" and eye.maxHp or hp
  local ally = beat.ally
  if not hood and not ally then
    ally = require("UIBSTower/EndgameAlly").sequence(f, score, session.data.config.monsters.miranda.assist.damage[session.world.state.difficulty])
  end
  for i = done + 1, #score.hits do
    local damage
    if hood then
      local after = math.max(1, math.ceil(cap * (#score.hits - i) / #score.hits))
      damage = hp - after
      hp = after
    else
      damage = ally.loss[i]
    end
    if 0 < damage then
      local left = hood and (i == 2 or i == 3) or not hood and i % 2 == 0
      hits[#hits + 1] = {
        at = score.hits[i].at,
        beat = i - 1,
        art = "eyeCut",
        damage = damage,
        from = {
          x = x + (left and 1 or -1),
          y = y
        },
        to = to
      }
    end
  end
  if 0 < #hits then
    return {
      score = {hitResponses = hits}
    }
  end
end

local function nameTick(session, beat)
  local lines = session.data.config.dialogues.lastNames
  if not lines or #lines == 0 or 0 >= beat.span then
    return
  end
  local tick = math.min(#lines - 1, math.floor(beat.age / beat.span * #lines))
  if session.journeyMarks.address ~= tick then
    session.journeyMarks.address = tick
    session.sound:play("fxSleepPane" .. tick % 5 + 1, 0.19)
  end
end

local function inkHash(i)
  i = (i ~ i >> 16) * 2146121005 & 4294967295
  i = (i ~ i >> 15) * 2221713035 & 4294967295
  return (i ~ i >> 16) / 4294967296
end

local floodCuts = {
  0.075,
  0.28,
  0.49,
  0.68,
  0.815
}
local courtMemoryDigits = {
  4,
  2,
  7
}

local function floodCut(u)
  for i = #floodCuts, 1, -1 do
    if u >= floodCuts[i] then
      return i - 1, math.max(0, 1 - (u - floodCuts[i]) / 0.064)
    end
  end
  return -1, 0
end

local function drawFlood(ui, session)
  local words, beat, l = {}, session.storyBeat, ui.layout
  for i, row in ipairs(session.data.config.dialogues.lastFlood or {}) do
    words[i] = session.data:text("cfg.dialogues.lastFlood." .. row.textId .. ".text", row.text)
  end
  if #words == 0 or 0 >= beat.span then
    return
  end
  local unit = l.height / 540
  local w, h = l.width / unit, 540
  local floor, min, max = math.floor, math.min, math.max
  
  local function round(v)
    return floor(v + 0.5)
  end
  
  local count, prior = 0, -1
  local atlas = Glyph.courtCode(ui)
  local masks, nextLine = {}, {}
  local nextText
  for i = #words, 1, -1 do
    masks[i] = words[i]:gsub("\226\150\160", ""):match("^%s*$") ~= nil
    if not masks[i] then
      nextText = i
    end
    nextLine[i] = nextText
  end
  
  local function stamp(sx, sy, sw, sh, x, y, width, height, tint, mirror)
    count = count + 1
    local id = "LastFlood" .. count
    ui:image(id, atlas, x * unit, y * unit, width * unit, height * unit, sx, sy, sw, sh, mirror)
    ui.nodes[id].graphic.color = tint
  end
  
  ui:box("LastFloodBack", 0, 0, l.width, l.height, U.Color(0.0392156862745098, 0.00392156862745098, 0.047058823529411764, 0.6274509803921569))
  
  local function row(text, tint, x, y, scale, shift, seed, right)
    local n = utf8.len(text)
    if n == 0 then
      return
    end
    local height = round(32 * scale) * unit
    local top = round(y - height / unit / 2) * unit
    
    local function band(a, b, dx, dy, color)
      count = count + 1
      local id = "LastFlood" .. count
      Glyph.strip(ui, id, text, (x + dx) * unit, top + dy * unit, scale * unit, height, color, a, b, false, right)
    end
    
    if not shift or shift == 0 then
      band(0, 32, 0, 0, tint)
      return
    end
    local a = 5 + seed % 9
    local b = a + 3 + seed % 5
    local c = min(30, b + 6)
    band(0, a, 0, 0, tint)
    band(a, b, -round(shift * 0.39), 1, U.Color(0.46, 0.23, 0.39, tint.a or 1))
    band(a, b, shift, seed % 2, tint)
    band(b, c, -round(shift * 0.18), 0, tint)
    band(c, 32, 0, 0, tint)
  end
  
  local function paint()
    local age = beat.age
    if age - prior < 30 and 0 <= prior then
      return
    end
    prior = age
    local old = count
    count = 0
    local u = min(1, age / beat.span)
    local parent = ui.clipParent
    ui.clipParent = ui.nodes.LastFloodBack.rect
    local cursor = min(#words - 1, min(1, u / 0.9) * #words)
    local index = floor(cursor) + 1
    local cut, shock = floodCut(u)
    local pressure = min(1, 0.17 + u * 3.2, max(0, (1 - u) * 6))
    local cy, side = round(h / 2), cut % 2 == 0 and 1 or -1
    local cx = round(w / 2 + side * shock * shock * min(36, w * 0.044))
    local lanes = 42
    for j = 0, lanes - 1 do
      local seed, dir = 17 * j + 13, j % 2 == 1 and -1 or 1
      local near = j % 7 == 1
      local far = j % 3 == 0 and not near
      local cell = near and 4 or far and 1 or j % 4 == 3 and 3 or 2
      local n = 13 + floor(20 * inkHash(seed + 7))
      local width, height = n * 8 * cell, 12 * cell
      local rate = (far and 240 or near and 900 or 510) + inkHash(seed + 5) * 340
      local span = w + width
      local travel = (inkHash(seed + 1) * span + age * 0.001 * rate) % span
      local left = round(0 < dir and travel - width or w - travel)
      local y = round(h * (j * 17 % lanes + 0.22 + 0.56 * inkHash(seed + 4)) / lanes - height / 2)
      local frame = floor(age / (46 + seed % 33) + seed) % 24
      local band = j == 8 and 4 or j % 4
      local sy, sx = (band * 24 + frame) * 12, 256 - 8 * n
      local quiet = math.abs(y + height / 2 - cy) < 40 + height / 2
      local alpha = (far and 0.48 or near and 0.94 or 0.78) * pressure * (quiet and 0.24 or 1)
      stamp(sx, sy, n * 8, 12, left, y, width, height, U.Color(1, 1, 1, alpha), dir < 0)
      if not quiet and 0.12 < shock and (j + cut) % 3 == 0 then
        stamp(sx, sy + 5, n * 8, 2, left + dir * round(52 * shock), y + 5 * cell, width, 2 * cell, U.Color(1, 1, 1, alpha * 0.85), dir < 0)
      end
    end
    local focus = nextLine[index]
    local reveal = not masks[index] and 1 or not focus and 0 or min(1, max(0, 1 - (focus - 1 - cursor - 0.62) / 2.45))
    local letters = min(14, max(1, utf8.len(words[index])))
    local pitch = min(39, floor(w * 0.76 / letters))
    local tick, size = floor(age / 53), 0
    if focus and 0 < reveal then
      local text = words[focus]
      local n = utf8.len(text)
      local width = math.ceil((n + 1) * min(25, 480 / max(1, n))) + 2
      local scale = min(1.72, w * 0.84 / width)
      local shift = side * round((13 + inkHash(tick + 14) * 45) * shock)
      size = round(width * scale)
      local right = reveal < 1 and (round(cx - size / 2) + round(reveal * size)) * unit or nil
      row(text, U.Color(0.545, 0.035, 0.165, 0.9), cx + 2, cy + 3, scale, nil, nil, right)
      row(text, U.Color(1, 0.906, 0.847, 1), cx, cy, scale, 0.12 < shock and shift, tick + 22, right)
    end
    if reveal < 1 then
      local step = max(1, floor(pitch / 9))
      local gap = max(pitch, size / letters)
      for j = 0, letters - 1 do
        local center = cx + (j + 0.5 - letters / 2) * gap
        if reveal <= (j + 0.5) / letters and (reveal == 0 or center - 4 * step >= cx + (reveal - 0.5) * size) then
          local salt = j * 61 + floor(age / (43 + j % 4 * 13)) * 37
          local slot = j - floor((letters - 3) / 2)
          local phase = u - slot * 0.012
          local held = 3 <= letters and 0 <= slot and slot < 3 and 0.073 <= phase and phase < 0.221
          local id = held and courtMemoryDigits[slot + 1] or floor(48 * inkHash(salt + 3))
          local sx, sy = id % 32 * 8, 1440 + floor(id / 32) * 12
          local x, y = round(center - 4 * step), cy - 6 * step
          local dx = side * round((6 + inkHash(salt + 21) * 36) * shock)
          local tint = U.Color(1, 1, 1, 0.78 + 0.22 * inkHash(salt + 19))
          stamp(sx, sy, 8, 12, x - side * (step + dx), y, 8 * step, 12 * step, U.Color(1, 1, 1, 0.16 + shock * 0.25))
          if dx == 0 then
            stamp(sx, sy, 8, 12, x, y, 8 * step, 12 * step, tint)
          else
            stamp(sx, sy, 8, 5, x, y, 8 * step, 5 * step, tint)
            stamp(sx, sy + 5, 8, 2, x + dx, y + 5 * step, 8 * step, 2 * step, tint)
            stamp(sx, sy + 7, 8, 5, x, y + 7 * step, 8 * step, 5 * step, tint)
          end
        end
      end
    end
    ui.clipParent = parent
    for i = count + 1, old do
      ui.nodes["LastFlood" .. i].go:SetActive(false)
    end
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint()
end

local function nameFault(ui, atlas, text, w, h, unit, span, base, frame, phase)
  local floor, round = math.floor, function(v)
    return math.floor(v + 0.5)
  end
  local beat, tick = math.max(0, 1 - phase / 0.43), floor(phase * 6)
  local side = frame % 2 == 1 and -1 or 1
  local mid, cy = round(w / 2), round(h / 2 - 3)
  local half = math.min(w * 0.39, math.max(58, span * 0.51) + 10)
  local rise = math.ceil(16 * base * 1.19) + 5
  local jitter = 0.63 + beat
  local bands = {
    -1,
    -0.93,
    -0.79,
    -0.75,
    -0.48,
    -0.36,
    -0.28,
    0.07,
    0.13,
    0.29,
    0.53,
    0.6,
    0.83,
    0.94,
    1
  }
  for i = 0, 13 do
    local k = frame * 911 + 31 * i + tick * 47
    local y, stop = round(rise * bands[i + 1]), round(rise * bands[i + 2])
    local length = half + (9 + inkHash(k) * 85) * jitter
    local dx = side * (inkHash(k + 1) - 0.5) * 58 * jitter
    ui:box("LastNamesTear" .. i, round(mid - length + dx) * unit, (cy + y) * unit, round(length * 2) * unit, (stop - y) * unit, U.Color(0.023529411764705882, 0.00392156862745098, 0.03529411764705882, (i < 2 or 12 <= i) and 0.46 or 0.93))
  end
  local line = atlas.strips[text]
  local tile = atlas.index[text:match(utf8.charpattern) or "\226\150\160"] or atlas.index["\226\150\160"]
  local tx, ty, tw = line and 0 or tile.x, line and line.y or tile.y, line and line.w or 32
  for i = 0, 23 do
    local dir, j, k = i % 2 == 1 and 1 or -1, i // 2, 337 + i * 89 + frame * 1321
    local clock = tick * (j % 3 == 0 and 1 or 7)
    local r, q = inkHash(k + clock), inkHash(k + clock + 3)
    local y = cy + round((j - 5.5) * rise * 0.175) + round((inkHash(k + 2) - 0.5) * 10)
    local len = 12 + round((0.04 + 0.2 * q) * w * (0.8 + 0.43 * beat))
    local gap = round(half * (0.83 + 0.24 * r) + (r * r * 107 - 23) * jitter)
    local x = mid + (0 < dir and gap or -gap - len)
    local size = j % 3 == 0 and 2 or 3 + floor(7 * r)
    local sx, sy = tx + floor((0.09 + 0.43 * inkHash(k + 4)) * tw), ty + 5 + floor(inkHash(k + 5) * 19)
    local sw, sh = math.max(1, floor(tw * (0.09 + 0.28 * q))), 1 + floor(3 * r)
    local id = "LastNamesInk" .. i
    ui:box("LastNamesVoid" .. i, x * unit, (y - 1) * unit, len * unit, (size + 2) * unit, U.Color(0.0196078431372549, 0.00392156862745098, 0.03529411764705882, 0.67))
    ui:image(id, atlas.tex, x * unit, y * unit, len * unit, size * unit, sx, sy, sw, sh)
    ui.nodes[id].graphic.color = U.Color(0.6509803921568628, 0.043137254901960784, 0.19607843137254902, (0.32 + 0.52 * q) * (0.84 + 0.16 * beat))
    if j % 3 == 0 then
      id = "LastNamesSlip" .. i
      ui:image(id, atlas.tex, (x + dir * round(9 + q * 41 * jitter)) * unit, (y + size + 2) * unit, len * unit, unit, sx, sy, sw, 1)
      ui.nodes[id].graphic.color = U.Color(0.6509803921568628, 0.043137254901960784, 0.19607843137254902, 0.58 + 0.32 * beat)
    end
  end
end

local function drawNames(ui, session)
  local beat, l = session.storyBeat, ui.layout
  local words = {}
  for i, row in ipairs(session.data.config.dialogues.lastNames or {}) do
    words[i] = session.data:text("cfg.dialogues.lastNames." .. row.textId .. ".text", row.text)
  end
  if #words == 0 or 0 >= beat.span then
    return
  end
  local w, h = l.width, l.height
  local unit = h / 540
  local min, max, round = math.min, math.max, function(x)
    return math.floor(x + 0.5)
  end
  local colors = {
    U.Color(0.573, 0.086, 0.18, 1),
    U.Color(0.459, 0.075, 0.165, 1),
    U.Color(0.729, 0.149, 0.247, 1)
  }
  local letters = {}
  
  local function wrap(x, span, pad)
    return (x + pad) % (span + 2 * pad) - pad
  end
  
  local atlas = Glyph.open(ui)
  local trail = U.Color(0.8862745098039215, 0.23137254901960785, 0.34509803921568627, 0.46)
  for i = 0, 31 do
    local seed = 73 * i + 17
    local text = words[i % #words + 1]
    local size = (16 + round(inkHash(seed + 1) * 17)) * unit
    local row = {
      x = w * (i % 8 + 0.14 + 0.72 * inkHash(seed + 3)) / 8,
      y = (math.floor(i / 8) + 0.14 + 0.72 * inkHash(seed + 4)) / 4,
      turn = 0.46 + inkHash(seed + 2) * 0.12,
      drift = (i % 2 == 1 and 1 or -1) * (0.47 + inkHash(seed + 5) * 0.46),
      side = inkHash(seed + 6) > 0.5 and 1 or -1,
      color = colors[i % 3 + 1],
      size = size
    }
    local j, n = 0, utf8.len(text)
    local advance = min(size, 0.4 * w / max(1, n))
    local width, height = max(1, round(advance * 32 / 26)), round(size * 32 / 26)
    for _, code in utf8.codes(text) do
      local k = seed * 97 + j * 13
      local cut = 8 + math.floor(inkHash(k + 4) * 12)
      letters[#letters + 1] = {
        row = row,
        id = "LastEcho" .. #letters,
        k = k,
        launch = inkHash(k) * 0.065,
        tile = atlas.index[utf8.char(code)] or atlas.index["\226\150\160"],
        width = width,
        height = height,
        cut = cut,
        split = round(cut * height / 32),
        resume = round((cut + 4) * height / 32),
        x = row.x + (j - (n - 1) / 2) * advance - width / 2,
        dx = (inkHash(k + 1) - 0.5) * 0.69,
        dy = (inkHash(k + 2) - 0.5) * 1.04,
        bend = (inkHash(k + 3) - 0.5) * 1.15
      }
      j = j + 1
    end
  end
  
  local function piece(c, suffix, from, count, height, color)
    local id = c.id .. suffix
    ui:image(id, atlas.tex, 0, 0, c.width, height, c.tile.x, c.tile.y + from, 32, count)
    local node = ui.nodes[id]
    node.graphic.color = color
    return node.rect
  end
  
  local function paint()
    local u = min(1, beat.age / beat.span)
    ui:box("LastNamesBack", 0, 0, w, h, U.Color(0.024, 0.008, 0.039, 1))
    for _, c in ipairs(letters) do
      local row = c.row
      if not c.head then
        c.head = piece(c, "", 0, c.cut, c.split, row.color)
        c.tail = piece(c, "Tail", c.cut + 4, 28 - c.cut, c.height - c.resume, row.color)
        c.ghost = piece(c, "Trail", c.cut, 4, c.resume - c.split, trail)
        c.chip = piece(c, "Chip", c.cut, 4, c.resume - c.split, row.color)
      end
      local t = max(0, (u - row.turn) / (1 - row.turn))
      local fly = max(0, t - 0.065 - c.launch)
      local swerve = max(0, fly - 0.29)
      local kick = min(1, t * 19)
      local vx, vy = w * (row.side * 0.22 + c.dx), h * (row.drift * 0.18 + c.dy)
      local x, y = c.x, wrap(h * (row.y + (min(u, row.turn) - row.turn) * row.drift), h, c.height) - c.height / 2
      local tear, skew = 0, 0
      if u >= row.turn then
        local snag = row.side * kick * max(0, 1 - t * 3) * 18 * unit
        x = wrap(x + snag + vx * fly + w * c.bend * swerve * swerve, w, c.width)
        y = wrap(y + vy * fly + h * (c.dx - c.dy) * swerve * 0.67, h, c.height)
        tear = inkHash(c.k + math.floor(t * 13))
        skew = row.side * round(kick * (0.64 < tear and 12 + tear * 15 or 2 + tear * 5) * unit)
      end
      x, y = round(x), round(y)
      c.head.anchoredPosition = U.Vector2(x, -y)
      c.tail.anchoredPosition = U.Vector2(x + round(skew * 0.23), -y - c.resume)
      c.chip.anchoredPosition = U.Vector2(x + skew, -y - c.split)
      local show = 0.64 < tear
      if show ~= c.visible then
        c.ghost.gameObject:SetActive(show)
        c.visible = show
      end
      if show then
        local lag = min(0.032, fly)
        c.ghost.anchoredPosition = U.Vector2(x - round(lag * vx), -y - c.split + round(lag * vy))
      end
    end
    local index = min(#words - 1, math.floor(u * #words))
    local phase, text = u * #words - index, words[index + 1]
    local n = max(1, utf8.len(text))
    local base = min(2.78 * unit, 0.85 * w / (((n + 1) * min(25, 480 / n) + 2) * 1.48))
    local scale = base * (1 + 0.7 * math.exp(-phase * 7) * math.sin(phase * 14 + 0.4))
    local center = h / 2 - 3 * unit
    local strip = atlas.strips[text]
    local span = round((strip and strip.w or math.ceil((n + 1) * min(25, 480 / n)) + 2) * scale / unit)
    nameFault(ui, atlas, text, w / unit, 540, unit, span, base / unit, index, phase)
    local shock = max(0, 1 - phase / 0.38)
    local shift = (index % 2 == 1 and -1 or 1) * math.ceil(24 * shock * unit)
    local height = 32 * scale
    local top = round(center - height / 2)
    Glyph.strip(ui, "LastNamesShade", text, w / 2 + (2 + 9 * shock) * unit, top + 2 * unit, scale, height, U.Color(0.65, 0.043, 0.196, 1))
    
    local function slice(i, a, b, dx)
      Glyph.strip(ui, "LastNameCut" .. i, text, w / 2 + dx, top, scale, height, U.Color(1, 0.94, 0.855, 1), a, b)
    end
    
    local y0, y2 = 7 + index % 5, 23 + index % 4
    slice(1, 0, y0, 0)
    slice(2, y0, y0 + 5, shift)
    slice(3, y0 + 5, y2, 0)
    slice(4, y2, 32, -round(shift * 0.48))
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint()
end

function Endgame.contacts(session, beat, before)
  if beat.id == "fall" and before < 640 and 640 <= beat.age then
    session.sound:play("fxKaiserIntake", 0.41)
  end
  if beat.id == "car" then
    local travel = math.max(0, beat.age - 650) / 1000
    for _, pass in ipairs({2.5, 6.5}) do
      for _, offset in ipairs({-0.99, 1.17}) do
        local at = 650 + (pass + offset) * 1000
        if before < at and at <= beat.age and beat.age - at < 400 then
          session.sound:play(offset < 0 and "fxUnlock" or "gateSlam", offset < 0 and 0.32 or 0.24)
        end
      end
    end
    local stride = math.min(7, math.floor(travel))
    if 0.59 <= travel - stride and beat.railStep ~= stride then
      beat.railStep = stride
      session.sound:play(stride % 2 == 1 and "stepB" or "stepA", 0.44)
    end
  end
  if beat.id == "bloom" and before < 610 and beat.age >= 610 then
    session.sound:play("fxBloodBloomSplash", 0.6)
  end
  if beat.id == "names" then
    nameTick(session, beat)
    return
  end
  if beat.id == "flood" and 0 < beat.span then
    local cut = floodCut(beat.age / beat.span)
    if 0 <= cut and before < beat.span * floodCuts[cut + 1] and session.journeyMarks.flood ~= cut then
      session.journeyMarks.flood = cut
      session.sound:play("fxSleepPane" .. cut + 1, 0.19)
    end
    return
  end
  if beat.id == "burst" then
    for _, cue in ipairs(beat.burstClip.cues) do
      if before < cue.at and beat.age >= cue.at then
        session.sound:play(cue.id, cue.gain)
      end
    end
    return
  end
  local score = contactScore(session, beat.id)
  if not score then
    return
  end
  beat.overshoot = math.max(0, beat.age - beat.span)
  beat.age = math.min(beat.age, beat.span)
  local f = session.world:floor()
  if beat.bloodTrack then
    beat.bloodTrack.age = beat.age
    require("UIBSTower/CombatBlood").advance(session.screen, beat.bloodTrack, session)
  end
  local count = f.lastContact or 0
  
  local function play(mark, cue)
    if not session.journeyMarks[mark] then
      session.journeyMarks[mark] = true
      session.sound:play(cue.id, cue.gain)
    end
  end
  
  for i, cue in ipairs(score.lead) do
    if cue.at <= beat.age and (count == 0 or cue.at > f.lastElapsed) then
      play("lead" .. i, cue)
    end
  end
  if beat.sequence then
    local a = beat.sequence
    while score.hits[a.count + 1] and score.hits[a.count + 1].at <= beat.age do
      a.count = a.count + 1
      local hit = score.hits[a.count]
      if beat.id ~= "frenzy" or beat.age - hit.at < 120 then
        play("hit" .. a.count, hit)
      end
    end
    return
  end
  for i = count + 1, #score.hits do
    local hit = score.hits[i]
    if hit.at > beat.age + 0.001 then
      break
    end
    play("hit" .. i, hit)
  end
end

function Endgame.followThrough(session, beat, delta)
  if not (beat.id == "hood" and beat.overshoot) or beat.age < beat.span then
    return
  end
  local f = session.world:floor()
  local index = (f.lastContact or 0) + 1
  local score = contactScore(session, beat.id)
  local step = math.min(delta, 50)
  beat.pendingMs = math.min(900, (beat.pendingMs or 0) + step)
  if not score.hits[index] then
    return
  end
  local nextHit = score.hits[index + 1]
  local room = nextHit and nextHit.at - beat.span - 70 or 0
  if not nextHit then
    local prior = score.hits[index - 1]
    if prior then
      room = beat.span - prior.at
    end
  end
  beat.age = beat.span + math.min(math.max(0, room), beat.overshoot + beat.pendingMs)
end

local function smoothGain(age, span)
  local u = math.min(1, math.max(0, age / span))
  return u * u * (3 - 2 * u)
end

local function stationGains(session, key)
  local age = session.elapsedMs - (session.lastCueBegan or session.elapsedMs)
  local cue = session.data.catalog.rules.mabelAftermath.cues[key]
  if key == "farewell" and session.world:floor().lastCue ~= key then
    cue = nil
  end
  if cue then
    local from = session.journeyMusicFrom or 0
    return from + (cue.gain - from) * smoothGain(age, cue.ms), 0, 0
  end
  if key == "burst" or key == "silence" then
    return 0, 0, 0
  end
  if key == "white" then
    return 1 - smoothGain(age, 1900), 0.14 * smoothGain(age - 700, 1700), 0
  end
  if key == "station" then
    local overlap = session.fromDaybreak and 1200 or 0
    local rail = session.opening and session.opening.beat == "445" and 0.07 or 0.14
    return 0, rail * smoothGain(age + overlap, 1700), 0.28 * smoothGain(age, 1750)
  end
  return 1, 0.28, 0
end

function Endgame.mixJourney(session, key)
  local score, rail, piano = stationGains(session, key)
  local music = session.music
  if music and music.source and music.volume then
    music.source.volume = music.volume * score
  end
  local loops = session.journeyLoops
  if (key == "white" or key == "station") and loops then
    Sound.setGain(loops.sixthRail, rail)
    Sound.setGain(loops.lastPeace, piano)
  end
end

function Endgame.syncAmbience(session, key, hidden)
  if not key and not session.journeyLoops then
    return
  end
  local _, rail, piano = stationGains(session, key)
  local loops = session.journeyLoops or {}
  session.journeyLoops = loops
  local rolling = key == "white" or key == "station" or key == "car" or key == "pain"
  loops.sixthRail = session.sound:ambient(loops.sixthRail, "sixthRail", rolling, rail, hidden)
  loops.lastPeace = session.sound:ambient(loops.lastPeace, "lastPeace", key == "station", piano, hidden)
  Endgame.mixJourney(session, key)
end

function Endgame.releaseAllyCues(session)
  if session.allyPins then
    session.sound:releaseCues(session.allyPins)
    session.allyPins = nil
  end
end

local lineSounds = {
  ["412"] = {"swordSwish", 0.22},
  ["418"] = {
    "fxThornPierce1",
    0.47
  },
  ["421"] = {
    "fxWatchLand",
    0.18
  },
  ["450"] = {
    "fxArcanaBell1",
    0.22
  }
}

function Endgame.restore(session, page, previous, previousBeat)
  Endgame.releaseAllyCues(session)
  local s, f = session.world.state, session.world:floor()
  local key = f.lastCue or f.courtPhase
  if f.terminalRoom == "ash" and session.battle and session.battle.p == f.mabelSeat then
    local boss = session.world:tile(f.mabelSeat)
    if boss.ashTrial then
      restoreSummons(session, boss)
      if not key and type(s.rush) == "table" and s.rush.arriving and s.rush.floor == s.floor and s.rush.site == f.mabelSeat then
        key = "arriving"
      end
      if not key and session.combat.ashConcedes(boss) then
        key = "concession"
      end
    end
  end
  local legacy = f.legacyFinale
  if type(legacy) == "table" and legacy.phase or s.floor + 1 == #s.floors and s.ending == "lastSquare" and not s.stationEnding then
    local phase = legacy and legacy.phase or "ending"
    if phase == "final" and #session.data.config.dialogues.mabelFinal == 0 then
      phase = "pull"
    end
    if phase == "intro" then
      require("UIBSTower/FinalReplay").resumeIntro(s, legacy, session.data.config.dialogues.mabelIntro)
      phase = legacy.phase
    end
    local timing = session.data.config.cinematics.finale
    if phase == "choice" then
      session.choiceDetail = session.screen:text("mabelChoice")
      session.encounterFocus, session.encounterHighlight = 1, 1
      session.choices = {
        requiredSeat = f.exit,
        cinematic = true,
        {
          label = "tryGate",
          action = {
            kind = "finalChoice",
            id = "gate"
          }
        },
        {
          label = "hearMabel",
          action = {
            kind = "finalChoice",
            id = "hear"
          }
        }
      }
    elseif phase == "pull" or phase == "gate" then
      session.storyBeat = {
        id = "mabelFinal" .. phase,
        age = 0,
        span = phase == "pull" and timing.endingMs or timing.gateChoiceMs
      }
    elseif phase == "ending" then
      page("ending", math.max(0, #session.data.config.dialogues.ending - 1), nil)
    else
      page(phase == "intro" and "mabelIntro" or "mabelFinal", legacy.page, "storyNext")
    end
    return
  end
  session.courtPrize = nil
  if f.terminalRoom == "arena" then
    local old = previous and previous.floor == s.floor and previous.floors[s.floor + 1]
    local gains = (session.data.config.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
    if type(f.statueInspect) == "number" then
      session.inspected = f.statueInspect
      session.storyBeat = {
        id = "courtStatue",
        age = 0,
        span = 610,
        seat = f.statueInspect
      }
      if old and old.statueInspect ~= f.statueInspect then
        session.sound:play("wallTension", gains["last-journey_courtStatue_wallTension"])
      end
      return
    end
    local p = old and old.statueInspect
    if type(p) == "number" then
      session.inspected = p
    end
    if type(p) == "number" and not old.grid[p + 1].searched and f.grid[p + 1].searched then
      for i, cell in ipairs(f.grid) do
        local prize = cell.courtOrigin == p and old.grid[i].courtOrigin ~= p and cell or not old.grid[i].visit and cell.visit
        if prize then
          session.courtPrize = {
            p = p,
            seat = i - 1,
            tile = prize,
            age = 0,
            lootAt = 0,
            start = session.screen.clock or 0,
            floor = s.floor,
            run = session.record.runId
          }
          session.sound:play("fxWatchLand", gains["last-journey_updateCourt_fxWatchLand"])
          break
        end
      end
    end
  end
  if not previous and not session.finaleReplaying then
    session.lastJourneySound = nil
  end
  local arrival = key == "eyeArrival" and require("BSTower/RunActions").eyeArrivalCue(session.params and session.params.reducedMotion)
  if key ~= session.lastJourneySound then
    if key == "concession" then
      local gains = (session.data.config.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
      session.sound:play("fxMabelFilmHigh", gains["combat-runtime_mabelConcession_fxMabelFilmHigh"])
    elseif key == "courtReward" and f.courtReceipt.item and session.lastJourneySound then
      session.sound:pickup(f.courtReceipt.item, 1, session.data.config.interface.interaction.pickupVolume)
    end
    session.fromDaybreak = key == "station" and session.lastJourneySound == "white"
    session.painSounds = nil
    session.journeyMarks = {}
    session.lastCueBegan = session.elapsedMs - (f.lastElapsed or 0)
    local music = session.music
    local score = session.data.catalog.rules.mabelAftermath
    session.journeyMusicFrom = 0
    if score.cues[key] and music and 0 < music.volume and not music.paused and (key == "won" or music.track == score.track) then
      session.journeyMusicFrom = music.source.volume / music.volume
    end
    if arrival then
      session.sound:play(arrival.name, arrival.gain)
    end
    if key == "wake" or key == "bloom" and session.lastJourneySound ~= "wake" then
      session.lastLoveBegan = session.lastCueBegan
    end
    local midContact = contactCue[key] and 0 < (f.lastContact or 0)
    if key == "hood" then
      session.hoodSound = f.hoodCutin
      session.heldCutin = f.hoodCutin
    end
    if key and dialogueSounds[key] and not midContact then
      session.sound:play(dialogueSounds[key], 0.46)
    end
    session.lastJourneySound = key
  end
  if not key then
    return
  end
  if key == "concession" then
    session.battle = nil
  end
  if key == "station" and s.stationEnding == true and not session.finaleReplaying then
    page("lastStation", math.max(0, #session.data.config.dialogues.lastStation - 1), nil)
  elseif type(f.lastDialogue) == "string" then
    page(f.lastDialogue, f.lastLine, "storyNext")
    local prior = previous and previous.floor == s.floor and previous.floors[s.floor + 1]
    if prior and (prior.lastDialogue ~= f.lastDialogue or prior.lastLine ~= f.lastLine) then
      local rows = session.data.config.dialogues[f.lastDialogue]
      local line = rows and rows[(f.lastLine or 0) + 1]
      local cue = line and lineSounds[line.beat]
      if cue then
        session.sound:play(cue[1], cue[2])
      end
      local gains = (session.data.config.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
      session.sound:play("cursor", gains.runtime_lineChanged_cursor)
    end
    session.dialogueGifts = not (not previous or previous.mabelGiftOffered or session.finaleReplaying) and f.lastDialogue == "mabelMystery" and f.dialogueGifts or nil
    if s.stationEnding and not session.finaleReplaying then
      session.nextAction = nil
    end
  elseif type(f.courtDialogue) == "string" then
    page(f.courtDialogue, f.courtPage, "storyNext")
  elseif key == "choice" then
    local titles = {}
    for i, line in ipairs(session.data.config.dialogues.lastChoices) do
      titles[i] = session.data:text("cfg.dialogues.lastChoices." .. line.textId .. ".text", line.text)
    end
    session.choices = {
      choice("accept", nil, titles[1]),
      choice("decline", nil, titles[2]),
      fieldSeat = f.mabelSeat,
      dialogueId = "mabelTrialOffer"
    }
    session.encounterFocus, session.encounterHighlight = 1, 1
  elseif key == "courtReward" then
    local receipt = f.courtReceipt
    local journal = require("UIBSTower/Journal")
    session.choiceDetail = journal.text(session.screen, receipt)
    if receipt.item and receipt.item.kind == "gear" then
      require("UIBSTower/GearReward").open(session, receipt.item.id, nil, session.choiceDetail)
      session.choices[#session.choices].action = {kind = "storyNext"}
    else
      local message = receipt.message
      if message and message.key == "victoryDrops" and message.params then
        session.choiceDetail = journal.text(session.screen, {
          message = {
            key = "storedLoot",
            params = message.params
          }
        })
        local enemy = require("UIBSTower/Bestiary").enemyName(session, {type = "ashMabel"})
        local title = session.screen:format("lootTitle", {enemy = enemy})
        session.choices = {
          {
            label = "leave",
            action = {kind = "storyNext"}
          },
          notice = {title = title}
        }
      else
        session.choices = {
          {
            label = "continue",
            action = {kind = "storyNext"}
          }
        }
      end
    end
  else
    local age = f.lastElapsed or 0
    if not contactCue[key] then
      age = math.max(age, session.elapsedMs - (session.lastCueBegan or session.elapsedMs))
    end
    session.storyBeat = {
      id = key,
      age = age,
      firstFrame = not previousBeat or previousBeat.id ~= key,
      span = arrival and arrival.duration or f.nextContactMs or f.lastMs or f.courtMs or key == "concession" and 1500 or 0
    }
    local beat = session.storyBeat
    if previous and previous.floor == s.floor and f.terminalRoom == "blood" and f.eyeSeat and contactCue[key] and previousBeat and previousBeat.id == key then
      local prior = previous.floors[previous.floor + 1]
      if prior.lastCue == key and (prior.lastContact or 0) + 1 == f.lastContact then
        local eye = f.eyeSeat + 1
        local before, after = prior.grid[eye].hp, f.grid[eye].hp
        if type(before) == "number" and type(after) == "number" then
          beat.loss = before - after
        end
        local extra = previousBeat.overshoot or 0
        if key == "hood" then
          local left = f.hoodCutin and 480 or f.lastContact == 4 and 600 or 70
          local drift = extra + (previousBeat.pendingMs or 0) + (previousBeat.carryMs or 0)
          extra = math.min(drift, math.max(0, beat.span - age - left))
          beat.carryMs = math.min(600, drift - extra)
          if f.hoodCutin then
            beat.firstFrame = true
            beat.impactStart = age + extra
          end
        end
        beat.age = math.min(beat.span, age + extra)
      end
    end
    local score = contactScore(session, key)
    if key == "frenzy" and score then
      beat.bloodTrack = siphonTrack(session, f, score)
    end
    if score and (score.art or key == "frenzy") and not session.finaleReplaying and type(f.lastMs) == "number" then
      beat.span = f.lastMs
      if key == "frenzy" then
        local done = f.lastContact or 0
        local actions = {}
        for i = done + 1, #score.hits + 2 do
          actions[#actions + 1] = {kind = "storyNext"}
        end
        beat.sequence = {count = done, actions = actions}
      else
        beat.ally = require("UIBSTower/EndgameAlly").sequence(f, score, session.data.config.monsters.miranda.assist.damage[session.world.state.difficulty])
        beat.sequence = beat.ally
      end
      if session.sound.prepareCue then
        session.allyPins = {}
        for _, cue in ipairs(score.lead) do
          if age == 0 or age < cue.at then
            session.sound:prepareCue(cue.id, session.allyPins)
          end
        end
        for i = beat.sequence.count + 1, #score.hits do
          session.sound:prepareCue(score.hits[i].id, session.allyPins)
        end
      end
    end
    if score and (key == "hood" or key == "axe" or key == "allyRend") then
      beat.bloodTrack = eyeCutTrack(session, f, score, beat)
    end
    if key == "arriving" then
      local clip = require("UIBSTower/StoryFilm").open(session.screen, "endgame").rows.arrival
      if not f.courtPhase then
        beat.span = clip.duration
      end
      beat.launch = {
        at = beat.span - clip.duration,
        id = clip.sound,
        gain = clip.gain
      }
    elseif key == "burst" then
      beat.burstClip = require("UIBSTower/StoryFilm").open(session.screen, "endgame").rows["court-burst"]
    elseif key == "return" then
      local cfg = session.data.config.cinematics.firstEncounter
      beat.launch = {
        at = beat.span - cfg.enterMs,
        id = cfg.enterSound,
        gain = cfg.enterGain
      }
    end
  end
end

local contactMs, plateMs = 73, 1800

function Endgame.releaseBreakCue(session)
  local hit = session.maidenBreak
  if hit and hit.cuePins then
    session.sound:releaseCues(hit.cuePins)
    hit.cuePins = nil
  end
end

local function breakSounds(session, gains)
  local hit = session.maidenBreak
  if not hit.clot then
    hit.cue = "fxIronMaidenBreak"
  elseif session.world:floor().cellar then
    local material = hit.prop and "Glass" or "Wood"
    hit.cue = "fxCellar" .. material .. string.format("%d", (hit.p + hit.p // 8) % 2)
  end
  if hit.cue and session.sound.prepareCue then
    hit.cuePins = {}
    session.sound:prepareCue(hit.cue, hit.cuePins)
  end
  session.sound:play("swordSwish", gains.runtime_openSceneChoices_sound)
  session.sound:play("confirm")
end

function Endgame.startDrink(session, p)
  local w = session.world
  if not w:floor().cellar or not w:tile(p).drained then
    return
  end
  session:stopInput()
  session.inspected, session.choices = nil, nil
  session.maidenBreak = {
    p = w.state.pos,
    age = 0,
    clot = "beer",
    drink = true
  }
  session.sound:play("fxCellarDrink", 0.84)
end

function Endgame.startClot(session, p, prop, goldBefore)
  local w = session.world
  local s = w.state
  local token = s.pendingChestReward
  if prop then
    if not (prop ~= 8 and w:floor().cellar) or w:tile(p).kind ~= "empty" then
      return
    end
  elseif not session.choices or type(token) ~= "table" or token.p ~= p or not token.receipt then
    return
  end
  local receipt = prop and {
    souls = math.max(0, s.gold - (goldBefore or s.gold))
  } or token.receipt
  local dx, dy = p % 8 - s.pos % 8, p // 8 - s.pos // 8
  if math.abs(dx) + math.abs(dy) ~= 1 then
    return
  end
  s.facing = {dx, dy}
  session:stopInput()
  local cfg = session.data.config
  local gains = (cfg.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
  local hit = {
    session = session,
    p = p,
    prop = prop,
    age = 0,
    clot = (prop and "cellar" .. prop .. "-" or w:floor().cellar and "barrel-" or "clot-") .. dx .. "_" .. dy,
    souls = receipt.souls or 0,
    splash = gains.runtime_draw_fxBloodBloomSplash,
    choices = not prop and session.choices or nil,
    prizes = {},
    items = receipt.items
  }
  
  local function prize(rows, id)
    for _, row in ipairs(rows) do
      if row.id == id then
        hit.prizes[#hit.prizes + 1] = {
          art = row.art or id,
          cycle = row.fxCycleMs or 2800
        }
        return
      end
    end
  end
  
  if receipt.equipment then
    prize(cfg.loot.gear, receipt.equipment)
  end
  for _, item in ipairs(receipt.items or {}) do
    prize(cfg.loot.supplies, item.id)
  end
  for i, seat in ipairs(token and token.clotSeats or {}) do
    if hit.prizes[i] then
      hit.prizes[i].seat = seat
    end
  end
  session.maidenBreak, session.inspected, session.choices = hit, nil, nil
  breakSounds(session, gains)
end

local function drawClot(ui, hit)
  local p, k = hit.p, ui.layout.size / 576
  require("UIBSTower/EndgameArena").stream(ui, hit.clot, function()
    return hit.age
  end, p % 8 * 72 + 36, p // 8 * 72 + 36, "ClotImpact", "BSTower/art/scene-fx/end-" .. hit.clot .. ".bytes")
  if hit.drink or #hit.prizes == 0 then
    return
  end
  local paints = {}
  for i, drop in ipairs(hit.prizes) do
    local seat = drop.seat
    local area = not ui.data.config.loot.sprites[drop.art] and ui.bank:lookup("sheet", "cut-" .. drop.art)
    local cols, rows = 8, 6
    if not area then
      area = ui.bank:lookup("image", "loot-" .. drop.art)
      cols, rows = 1, 1
    end
    if area and seat then
      do
        local w, h = area.w / cols, area.h / rows
        local id = "ClotPrize" .. i
        local cue = {
          p = p,
          lootAt = contactMs + 142 + 38 * (i - 1)
        }
        
        local function paint()
          cue.age = hit.age
          local dx, dy, sx, sy = require("UIBSTower/KaiserLoot").pose(hit.session, seat, cue)
          if dx == false then
            return
          end
          if dx == true then
            dx, dy, sx, sy = 0, -3, 0, 0
          end
          local x, y = seat % 8 * 72 + 36, seat // 8 * 72 + 36
          require("UIBSTower/BoardShadows").clotPrize(ui, id .. "Shadow", x + sx, y + sy, sy - dy)
          local index = math.floor(hit.age % drop.cycle * cols * rows / drop.cycle)
          ui:frame(id, area, index % cols * w, index // cols * h, w, h, ui.layout.x + (x + dx - 18) * k, ui.layout.y + (y + dy - 18) * k, 36 * k, 36 * k)
        end
        
        paints[#paints + 1] = paint
      end
    end
  end
  if 0 < #paints then
    ui:boardMotion(hit, function()
      for _, paint in ipairs(paints) do
        paint()
      end
    end)
  end
end

function Endgame.startMaiden(session, p)
  local w = session.world
  if w:floor().terminalRoom ~= "blood" or w:tile(p).kind == "ironMaiden" then
    return
  end
  local s = w.state
  s.facing = {
    p % 8 - s.pos % 8,
    math.floor(p / 8) - math.floor(s.pos / 8)
  }
  session:stopInput()
  session.inspected = nil
  local lootAt = w:tile(p).maidenBook and contactMs + 3 * plateMs / 36
  local cfg = session.data.config
  local gains = (cfg.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
  session.maidenBreak = {
    p = p,
    age = 0,
    lootAt = lootAt,
    impact = gains.runtime_drawSanctumForeground_wallImpact
  }
  breakSounds(session, gains)
end

function Endgame.stepMaiden(session, dt)
  local hit = session.maidenBreak
  local nextAge = hit.age + dt * 1000
  if hit.drink then
    hit.age = nextAge
    if hit.age >= 1160 then
      session.maidenBreak = nil
      session.hintText = session.screen:format("cellarBeerGain", {
        n = session.data.config.wineCellar.beerGain
      })
      session.hintUntil = session.elapsedMs + session.data.config.interface.interaction.noticeMs
      session.wallHint = {
        text = session.hintText,
        start = session.screen.clock or 0,
        notice = true
      }
      session:render()
    else
      session.screen:animate(dt)
    end
    return
  end
  if not hit.clot and not hit.split and nextAge >= contactMs then
    if nextAge >= contactMs + plateMs / 36 then
      nextAge = contactMs
    end
    session.sound:play(hit.cue, hit.impact)
    Endgame.releaseBreakCue(session)
  end
  hit.age = nextAge
  if hit.clot then
    if not hit.split and hit.age >= contactMs then
      hit.split = true
      if hit.cue then
        session.sound:play(hit.cue, 0.84)
        Endgame.releaseBreakCue(session)
      else
        session.sound:play("fxBloodBloomSplash", hit.splash)
      end
    end
    local absorb = contactMs + 510
    if not hit.absorbed and absorb <= hit.age and 0 < hit.souls then
      hit.absorbed = true
      require("UIBSTower/StageAbsorption").victory(session, hit.p)
      session.sound:pickup({kind = "currency"}, 1, session.data.config.interface.interaction.pickupVolume)
      session:render()
    end
    if hit.age >= math.max(contactMs + 1066, 0 < hit.souls and absorb + session.data.config.pickupFx.soulCurrency or 0) then
      session.maidenBreak, session.choices = nil, hit.choices
      local volume = session.data.config.interface.interaction.pickupVolume
      for _, item in ipairs(hit.items or {}) do
        session.sound:pickup({
          kind = "supply",
          id = item.id
        }, 1, volume)
      end
      session:render()
    end
  elseif hit.age >= contactMs + plateMs then
    session.maidenBreak = nil
    session.inspected = session.world:tile(hit.p).maidenBook and hit.p or nil
    session:render()
  elseif hit.lootAt and hit.age >= hit.lootAt and not hit.released then
    hit.split, hit.released = true, true
    session:render()
  elseif not hit.split and hit.age >= contactMs then
    hit.split = true
    session:render()
  end
  session.screen:animate(dt)
  local heroes = session.data.config.heroes
  local motion = heroes[heroes.active]
  if hit.age - dt * 1000 < motion.lungeMs then
    local d = math.sin(math.min(1, hit.age / motion.lungeMs) * math.pi) * motion.lungePx
    local facing = session.world.state.facing
    session.screen:hero(session.world, nil, nil, nil, {
      facing = facing,
      ox = d * facing[1],
      oy = d * facing[2]
    })
  end
end

function Endgame.drawMaiden(ui, hit, layer)
  if hit.clot then
    return drawClot(ui, hit)
  end
  local l, p = ui.layout, hit.p
  local k, col, row = l.size / 576, p % 8, math.floor(p / 8)
  local x, y = l.x + col * 72 * k, l.y + row * 72 * k
  ui.boardLayer = layer
  if hit.split then
    ui:flipbook("MaidenPlates", ui.bank:lookup("image", "ironMaidenBreak"), 36, 1, plateMs, x - 56 * k, y - 48 * k, 184 * k, 152 * k, false, nil, nil, function()
      return hit.age - contactMs
    end)
  else
    ui:frame("MaidenShell", ui.bank:lookup("image", "loot-ironMaiden"), 0, 0, 96, 96, x - 12 * k, y - 23 * k, 96 * k, 96 * k)
  end
  require("UIBSTower/EndgameArena").stream(ui, "maiden", function()
    return hit.age
  end, col * 72 + 36, row * 72 + 36, "MaidenImpact", "BSTower/art/scene-fx/end-maiden.bytes")
  ui.boardLayer = nil
end

function Endgame.inspect(session, p)
  local w = session.world
  local f, t = w:floor(), w:tile(p)
  local kind
  if f.terminalRoom == "ash" and p == f.mabelSeat and t.kind == "mabelRest" and (not (f.courtTalked or f.gateOpen) or w.state.rushCleared) and not w.state.floors[#w.state.floors].arrivedByTrain then
    kind = "talk"
  elseif f.cellar and t.cellarProp == 14 and not t.drained and not t.visit then
    session:stopInput()
    session.inspected, session.choiceDetail = p, nil
    session.hintText, session.hintUntil = nil, nil
    session.encounterFocus, session.encounterHighlight = 1, 1
    session.choices = {
      {
        label = "cellarDrink",
        action = {kind = "drinkBeer", p = p}
      },
      {label = "leave"},
      fieldSeat = p
    }
    session.choicePage = 1
    session:render()
    return true
  elseif t.kind == "sanctumClot" or f.terminalRoom == "blood" and t.kind == "ironMaiden" then
    session:stopInput()
    session.inspected, session.choiceDetail = p, nil
    session.hintText, session.hintUntil = nil, nil
    session.encounterFocus, session.encounterHighlight = 1, 1
    w.state.facing = {
      p % 8 - w.state.pos % 8,
      math.floor(p / 8) - math.floor(w.state.pos / 8)
    }
    session.choices = {
      {label = "leave"},
      fieldSeat = p
    }
    if t.kind ~= "ironMaiden" or not w:maidenAwaitsRescue() then
      table.insert(session.choices, 1, {
        label = "breakMaiden",
        action = {
          kind = "breakFixture",
          p = p
        }
      })
    end
    session.choicePage = 1
    session:render()
    return true
  end
  if kind then
    session:checkpoint({kind = kind, p = p}, function()
      session:load({})
    end)
    return true
  end
end

function Endgame.target(session, boss)
  if not (boss and boss.ashTrial and session.battle and session.battle.target) or session.battle.target == boss.type then
    return boss
  end
  local id = session.battle.target
  if filled(session.combat.ashLiving(boss), id) then
    return boss.ashSpirits[id] or boss
  end
  return boss
end

function Endgame.activate(session, id)
  if id == "skipLast" and Endgame.canSkip(session) then
    session:checkpoint({kind = "skipLast"}, function()
      session:load({})
    end)
    return true
  end
  local target = id:match("^ash%.(%a+)$")
  if target and session.battle and not session.playback and not session.menu then
    local boss = session.world:tile(session.battle.p)
    if not boss.ashTrial or target ~= boss.type and not filled(session.combat.ashLiving(boss), target) then
      return true
    end
    if session:battleTarget().type == target then
      return true
    end
    session:checkpoint({kind = "ashTarget", id = target}, function()
      session:load({})
    end)
    return true
  end
end

function Endgame.canSkip(s)
  if not s.world or not s.opening then
    return false
  end
  if s.finaleReplaying and s.dialogId == "mabelIntro" then
    return s.data.config.dialogueModes.mabelIntro == "story"
  end
  if type(s.world.state.ending) == "string" and (not s.finaleReplaying or s.dialogId ~= "lastStation") then
    return false
  end
  local f = s.world:floor()
  return f.lastCue and f.lastCue ~= "wake" and type(f.lastDialogue) == "string" and s.data.config.dialogueModes[f.lastDialogue] == "story"
end

local cg = {
  mystery = "lastGiftArt",
  calm = "lastGiftArt",
  farewell = "lastFarewellArt",
  hoodCall = "lastStrikeArt"
}

function Endgame.hasIllustration(f)
  local key = f.lastCue or f.courtPhase
  return cg[key] ~= nil or key == "pain" or key == "collapse" or key == "hood" and f.hoodCutin ~= nil
end

local function hoodMeter(screen, eye)
  if not eye or type(eye.hp) ~= "number" then
    return
  end
  local maxHp = type(eye.maxHp) == "number" and eye.maxHp or eye.hp
  if maxHp <= 0 then
    return
  end
  local l = screen.layout
  local k = l.height / 540
  local width = math.floor(l.size / k * 0.79 + 0.5)
  local x = math.floor((l.x + l.size / 2) / k - width / 2 + 0.5)
  local y = math.min(531, math.floor((l.y + l.size) / k + 0.5) + 4)
  local fill = math.ceil((width - 4) * math.max(0, math.min(1, eye.hp / maxHp)))
  screen:box("LastEyeMeter", x * k, y * k, width * k, 8 * k, U.Color(0.12941176470588237, 0.06666666666666667, 0.12549019607843137, 1))
  screen:box("LastEyeHealth", (x + 2) * k, (y + 2) * k, fill * k, 4 * k, U.Color(0.9333333333333333, 0.15294117647058825, 0.26666666666666666, 1))
end

local function hoodImpact(screen, session, f, entry)
  local l = screen.layout
  local finisher = f.hoodCutin == 2
  local cue = session.data.config.cinematics.hoodImpact
  local strength = finisher and cue.strikeKick or cue.revealKick
  local hold, duration = finisher and 33 or 24, finisher and 430 or 330
  
  local function round(v)
    return math.floor(v + 0.5)
  end
  
  local k = l.height / 540
  local width = math.ceil(math.min(l.width / k, 540 * entry.w / entry.h))
  local height = math.ceil(math.min(540, l.width / k * entry.h / entry.w))
  local left, top = round((l.width / k - width) / 2), round((540 - height) / 2)
  if session.hoodSound ~= f.hoodCutin then
    session.hoodSound = f.hoodCutin
    session.sound:play(finisher and cue.strikeSound or cue.revealSound, finisher and cue.strikeGain or cue.revealGain)
  end
  
  local function paint()
    local age = session.storyBeat.age - (session.storyBeat.impactStart or f.lastElapsed or 0)
    local u = session.heldCutin == f.hoodCutin and 1 or math.min(1, math.max(0, age - hold) / (duration - hold))
    local amplitude = math.min(strength, math.min(width, height) / 4) * (1 - u) ^ 2
    local stroke = amplitude * math.cos(u * (finisher and 18 or 14))
    local dx, dy = round(stroke * (finisher and -1 or 0.24)), round(stroke * (finisher and 0.64 or -1))
    local zoom = 1 + 2 * amplitude / math.min(width, height)
    local sw, sh = math.ceil(width * zoom), math.ceil(height * zoom)
    local px = math.max(width - sw, math.min(0, round((width - sw) / 2) + dx))
    local py = math.max(height - sh, math.min(0, round((height - sh) / 2) + dy))
    screen:frame("LastFilmCG", entry, -px * entry.w / sw, -py * entry.h / sh, width * entry.w / sw, height * entry.h / sh, left * k, top * k, width * k, height * k)
  end
  
  paint()
  screen.animations[#screen.animations + 1] = paint
end

local function drawEyeArrival(ui, session, f)
  local arena = require("UIBSTower/EndgameArena")
  local film = arena.openFilm(ui, "eyeArrival", "BSTower/art/scene-fx/end-eye-arrival.bytes")
  local l, beat = ui.layout, session.storyBeat
  local k = l.height / 240
  local px, py = arena.point(session, f.eyeSeat)
  local sx = -14 - film.x - math.floor((l.x + px * l.size / 576) / k + 0.5)
  local sy = -29 - film.y - math.floor((l.y + py * l.size / 576) / k + 0.5)
  
  local function paint()
    local index = math.min(film.count - 1, math.floor(beat.age * film.count / beat.span))
    film:upload(film.texture, index)
    ui:image("LastEyeArrival", film.texture, 0, 0, l.width, l.height, sx, sy, l.width / k, l.height / k, false, film.premultiplied)
  end
  
  paint()
  ui.animations[#ui.animations + 1] = paint
end

local function drawLove(ui, session, f, key)
  local row = session.data.config.dialogues.lastLove[1]
  local l, source = ui.layout, session.data.catalog.lastLoveInscription
  if not row or not source then
    return
  end
  local text = session.data:text("cfg.dialogues.lastLove." .. row.textId .. ".text", row.text)
  if text == "" then
    return
  end
  local count, k = utf8.len(text), l.size / 576
  
  local function noise(i)
    local n = (i + 3197) * 73244475 & 4294967295
    n = (n ~ n >> 16) * 73244475 & 4294967295
    return (n ~ n >> 16) / 4294967296
  end
  
  local avoid = {}
  
  local function protect(p, w, h)
    if p then
      avoid[#avoid + 1] = {
        p % 8 * 72 + 36,
        p // 8 * 72 + 36,
        w,
        h
      }
    end
  end
  
  protect(session.world.state.pos, 31, 37)
  protect(f.farewellSeat, 31, 37)
  avoid[#avoid + 1] = {
    f.eyeSeat % 8 * 72 + 36,
    f.eyeSeat // 8 * 72 + 36 + require("UIBSTower/EndgameArena").rowOffset("abyssEye"),
    54,
    26
  }
  for i, t in ipairs(f.grid) do
    if t.kind == "orb" then
      protect(i - 1, 21, 24)
    end
  end
  
  local function paint()
    local age = session.elapsedMs - session.lastLoveBegan
    local open = key == "bloom" and math.min(1, math.max(0, (session.storyBeat.age / 1750 - 0.1) * 1.42)) or 0
    for i = 0, 31 do
      local id = "LastLove" .. i
      local t = age - (i + 0.58 * noise(i + 17)) * 2850 / 32
      local p = t % 2850 / 2850
      local visible = 0 <= t and p <= 1 - open * 0.75
      if visible then
        local size = (10 + noise(i + 11) * 7) * (1 + p * 0.74)
        local h, w = math.ceil(size * 16 / 26) + 2, math.ceil((count + 0.23076923076923078) * size / 2) + 2
        local x = source.x + (noise(i + 7) - 0.5) * 12 + (noise(i + 37) - 0.5) * 440 * p + math.sin(i * 5 + p * 5) * 20 * p
        local y = source.y - 7 - h - (282 + noise(i + 23) * 48) * p
        for _, a in ipairs(avoid) do
          if math.abs(a[1] - x) < w + a[3] and math.abs(a[2] - y) < h + a[4] then
            visible = false
            break
          end
        end
        if visible then
          local alpha = math.min(1, t % 2850 / 115, (1 - p) * 10)
          local color = i % 3 == 0 and U.Color(1, 0.67, 0.61, alpha) or U.Color(0.86, 0.19, 0.27, alpha)
          local height = math.floor(size * 32 / 26 + 0.5) * k
          Glyph.strip(ui, id, text, l.x + x * k, l.y + y * k - height / 2, size * k / 25, height, color, nil, nil, true)
        end
      end
      if not visible and ui.nodes[id] then
        ui.nodes[id].go:SetActive(false)
      end
    end
  end
  
  paint()
  ui.animations[#ui.animations + 1] = paint
end

local function fractureNoise(i)
  local n = (i + 3197) * 73244475 & 4294967295
  n = (n ~ n >> 16) * 73244475 & 4294967295
  return (n ~ n >> 16) / 4294967296
end

function Endgame.statueDust(ui, beat, key, art, x, y, k)
  local pieces, dust = {}, {}
  for i = 1, #art.pages do
    local node = ui.nodes[key .. "Page" .. i]
    if node and node.used then
      pieces[#pieces + 1] = node
    end
  end
  local colors = {
    U.Color(0.5607843137254902, 0.4666666666666667, 0.4196078431372549, 1),
    U.Color(0.8313725490196079, 0.7098039215686275, 0.5686274509803921, 1),
    U.Color(0.3843137254901961, 0.3254901960784314, 0.3254901960784314, 1)
  }
  for i = 0, 45 do
    local name = key .. "Dust" .. i
    ui:box(name, x, y, k, k, colors[1 + i % 3])
    dust[i] = {
      node = ui.nodes[name],
      delay = fractureNoise(i + 32) * 0.48,
      side = i % 2 == 1 and 1 or -1,
      offset = 7 + fractureNoise(i) * 19,
      height = fractureNoise(i + 87) * 19
    }
  end
  
  local function paint()
    local u = math.min(1, beat.age / beat.span)
    local dx = math.floor(math.sin(beat.age * 0.085) * 4 * (1 - u) + 0.5)
    for _, n in ipairs(pieces) do
      n.rect.anchoredPosition = U.Vector2(n.baseX + dx * k, n.baseY)
    end
    for i = 0, 45 do
      local d = dust[i]
      local z = u - d.delay
      local show = 0 <= z and z <= 0.5
      d.node.go:SetActive(show)
      if show then
        local size = (1 + math.floor(4 * (1 - 2 * z))) * k
        local rx = 36 + math.floor(d.side * (d.offset + z * 42) + 0.5)
        local ry = 63 + math.floor(-math.sin(z * 6.28) * d.height + 0.5)
        d.node.rect.anchoredPosition = U.Vector2(x + rx * k, -y - ry * k)
        d.node.rect.sizeDelta = U.Vector2(size, size)
      end
    end
  end
  
  paint()
  ui.animations[#ui.animations + 1] = paint
end

local grades = {
  {
    255,
    246,
    38,
    2,
    0
  },
  {
    0,
    26,
    250,
    255,
    255
  },
  {
    0,
    7,
    223,
    251,
    255
  },
  {
    0,
    2,
    24,
    205,
    255
  }
}
local beats = {
  {115, 1},
  {272, 3},
  {337, 4},
  {408, 2},
  {472, 3},
  {621, 4},
  {690, 3},
  {754, 1},
  {822, 4},
  {885, 2},
  {950, 3},
  {1018, 4}
}
local floor, min, max = math.floor, math.min, math.max

local function nearest(n)
  return floor(n + 0.5)
end

function Endgame.prepareFall(ui, raw)
  local plate = {
    rows = {},
    noise = {},
    index = ui.randomTerrainKey
  }
  ui.fallPlate = plate
  plate.thread = coroutine.create(function()
    local palette = {}
    local stops = {
      0,
      34,
      77,
      146,
      255
    }
    for g, levels in ipairs(grades) do
      local ramp, j = {}, 2
      palette[g] = ramp
      for n = 0, 255 do
        if n > stops[j] then
          j = j + 1
        end
        local v = nearest(levels[j - 1] + (levels[j] - levels[j - 1]) * (n - stops[j - 1]) / (stops[j] - stops[j - 1]))
        ramp[n] = g == 3 and string.char(v, 0, 0, 255) or string.char(v, v, v, 255)
      end
      plate.rows[g] = {}
    end
    for j = 0, 47 do
      for i = 0, 47 do
        plate.noise[j * 48 + i] = fractureNoise(i * 47 + j * 91)
      end
    end
    for y = 0, 431 do
      local a, b, c, d = {}, {}, {}, {}
      local neg, white, red, black = palette[1], palette[2], palette[3], palette[4]
      local row = (575 - floor((y + 0.5) * 4 / 3)) * 2304
      for x = 0, 431 do
        local start = row + floor((x + 0.5) * 4 / 3) * 4 + 1
        local r, g, b1 = raw:byte(start, start + 2)
        local n = 54 * r + 183 * g + 19 * b1 >> 8
        a[x + 1], b[x + 1], c[x + 1], d[x + 1] = neg[n], white[n], red[n], black[n]
      end
      plate.rows[1][y], plate.rows[2][y] = a, b
      plate.rows[3][y], plate.rows[4][y] = c, d
      if y % 8 == 7 then
        coroutine.yield()
      end
    end
    plate.blank, plate.raster = {}, {}
    for i = 1, 512 do
      plate.blank[i] = "\000\000\000\000"
    end
    for i = 1, 540 do
      plate.raster[i] = table.move(plate.blank, 1, 512, 1, {})
      if i % 32 == 0 then
        coroutine.yield()
      end
    end
    plate.ready = true
  end)
end

local function departurePlate(ui, cellar)
  local base = ui.nodes[cellar and "CellarWood" or "SanctumTerrain"]
  if not (U.RenderTexture and U.GL) or not base then
    return
  end
  local l, draws = ui.layout, {}
  local start = base.rect:GetSiblingIndex()
  local unit = 576 / l.size
  for name, n in pairs(ui.nodes) do
    if n.used and n.kind == "RawImage" and (cellar or n.go.activeSelf) and n.graphic.enabled and n.graphic.texture and not name:match("^Hero") and not name:match("^Fall") then
      local order = n.rect:GetSiblingIndex()
      if start <= order then
        local v = n.rect.sizeDelta
        local x, y = (n.baseX - l.x) * unit, (-n.baseY - l.y) * unit
        if x < 576 and y < 576 and x + v.x * unit > 0 and y + v.y * unit > 0 then
          draws[#draws + 1] = {
            order = order,
            dst = U.Rect(x, y, v.x * unit, v.y * unit),
            g = n.graphic
          }
        end
      end
    end
  end
  if #draws < 2 then
    return
  end
  table.sort(draws, function(a, b)
    return a.order < b.order
  end)
  local active = U.RenderTexture.active
  local target = U.RenderTexture.GetTemporary(576, 576, 0, U.RenderTextureFormat.ARGB32)
  U.RenderTexture.active = target
  U.GL.PushMatrix()
  local tex
  local ok, why = pcall(function()
    U.GL.Clear(true, true, U.Color(0, 0, 0, 1))
    U.GL.LoadPixelMatrix(0, 576, 576, 0)
    for _, d in ipairs(draws) do
      local g = d.g
      local c = g.color
      U.Graphics.DrawTexture(d.dst, g.texture, g.uvRect, 0, 0, 0, 0, U.Color(c.r * 0.5, c.g * 0.5, c.b * 0.5, c.a * 0.5), nil)
    end
    tex = U.Texture2D(576, 576, U.TextureFormat.RGBA32, false)
    tex.filterMode = U.FilterMode.Point
    tex:ReadPixels(U.Rect(0, 0, 576, 576), 0, 0, false)
    tex:Apply(false, false)
  end)
  U.GL.PopMatrix()
  U.RenderTexture.active = active
  U.RenderTexture.ReleaseTemporary(target)
  if ok then
    return tex
  end
  if tex then
    U.Object.Destroy(tex)
  end
  U.Debug.LogWarning("Fall board capture: " .. tostring(why))
end

local function fractureRows(plate, src, at, recoil)
  local cut = {}
  for y = 0, 431 do
    cut[y] = src[y]
  end
  local packet = require("UIBSTower/MazeMemory").scanPacket
  for j = 0, 8 do
    local wide = j % 3 == 1
    local scan = packet({
      seed = (plate.seed or 0) ~ (j + 1) * 73244475,
      row = (j + 0.5) / 9,
      wide = wide
    }, at)
    for _, row in ipairs(scan) do
      local dx = nearest(nearest(scan.direction * scan.reach * row.drift * (recoil and -0.48 or 1)) * 0.75)
      local a, b = nearest(row.x * 0.75) + 1, nearest((row.x + row.w) * 0.75)
      for y = nearest(row.y * 0.75), min(431, nearest((row.y + (wide and 4 + j or row.h)) * 0.75) - 1) do
        if cut[y] == src[y] then
          cut[y] = table.move(src[y], 1, 432, 1, {})
        end
        table.move(plate.blank, 1, b - a + 1, a, cut[y])
        local first, last = max(a, 1 - dx), min(b, 432 - dx)
        if first <= last then
          table.move(src[y], first, last, first + dx, cut[y])
        end
      end
    end
  end
  return cut
end

local function fallPixels(plate, z, grade, at, recoil)
  if at ~= plate.lastBeat or recoil ~= plate.recoil then
    plate.cut = fractureRows(plate, plate.rows[grade], at, recoil)
    plate.lastBeat, plate.recoil = at, recoil
  end
  local rows, src, move = plate.raster, plate.cut, table.move
  for y = 1, 540 do
    move(plate.blank, 1, 512, 1, rows[y])
  end
  for j = 0, 47 do
    local base = z * 1.8 - (47 - j) / 120
    for i = 0, 47 do
      local n = plate.noise[j * 48 + i]
      local p = max(0, base - n * 0.72)
      if p < 0.7 then
        local side = math.ceil(max(1, 12 - floor(17 * p)) * 0.75)
        local x = nearest(40 + i * 9 + (n - 0.5) * 92 * p) + 1
        local y = nearest(54 + j * 9 - p * p * 600)
        for dy = max(0, -y), side - 1 do
          local k = 540 - y - dy
          move(src[j * 9 + dy], 9 * i + 1, 9 * i + side, x, rows[k])
        end
      end
    end
  end
  local pixels = {}
  for y = 1, 540 do
    pixels[y] = table.concat(rows[y])
  end
  return table.concat(pixels)
end

local function cloakTrail(ui, mid, k, noise)
  local w, h = 136, 360
  local tex = ui.fallTrail
  if not tex then
    tex = U.Texture2D(w, h, U.TextureFormat.RGBA32, false)
    tex.filterMode = U.FilterMode.Point
    tex.wrapMode = U.TextureWrapMode.Clamp
    ui.fallTrail = tex
  end
  ui:image("FallAshBack", tex, mid - 68 * k, 0, w * k, 224 * k, 0, 0, w, 224)
  local back = ui.nodes.FallAshBack
  local blank, rows, output = {}, {}, {}
  for i = 1, w do
    blank[i] = "\000\000\000\000"
  end
  local clear = table.concat(blank)
  for i = 1, h do
    output[i] = clear
  end
  local ink = {}
  for i, rgb in ipairs({
    394249,
    1052178,
    2498091,
    4731720,
    6310241,
    9666711,
    4853533,
    9966117,
    15477809,
    16745301,
    11049365
  }) do
    ink[i - 1] = string.char(rgb >> 16, rgb >> 8 & 255, rgb & 255, 255)
  end
  
  local function dot(x, y, id)
    local j = h - y
    local row = rows[j]
    if not row then
      row = {}
      rows[j] = row
    end
    if output[j] then
      table.move(blank, 1, w, 1, row)
      output[j] = false
    end
    row[x + 1] = ink[id]
  end
  
  local joints = {
    {-13, 0},
    {13, -30},
    {14, 0},
    {-9, -35},
    {11, 5},
    {18, -15},
    {-10, 5},
    {13, -30},
    {-18, -16},
    {0, -41},
    {-14, -30},
    {14, 0}
  }
  local dust = {}
  for i = 0, 167 do
    local band = i < 60 and 0 or i < 118 and 1 or 2
    local span = (band == 0 and 154 or band == 1 and 229 or 333) + noise(i + 151) * (band == 0 and 90 or band == 1 and 117 or 128)
    dust[i] = {
      band = band,
      span = span,
      phase = noise(708 + i),
      finish = 2420 + noise(i + 1517) * 117
    }
  end
  
  local function clamp01(v)
    return min(1, max(0, v))
  end
  
  local function drop(t)
    return min(75, t * 96 / 2680) + 38 * clamp01((t - 1100) / 1400) ^ 3
  end
  
  local function mark(x, y, a, b, c)
    dot(x, y, 0)
    if a < 0.89 then
      dot(x + b, y, 1)
      dot(x, y - 1, c)
    end
    if a < 0.56 then
      dot(x - b, y + 1, 2)
      dot(x + b, y - 1, 0)
      dot(x + 2 * b, y - 2, 3)
      dot(x + 2 * b, y - 1, 1)
      dot(x, y + 1, 1)
    end
    if a < 0.27 then
      dot(x - b, y, 0)
      dot(x + 2 * b, y, 2)
      dot(x + b, y + 1, 0)
      dot(x + b, y + 2, 3)
      dot(x + 3 * b, y - 2, 4)
    end
  end
  
  local last
  return function(t)
    local front = ui.nodes.FallCloakTrail
    local active = 0 <= t and t < 2540
    front.graphic.enabled, back.graphic.enabled = active, active
    if not active then
      return
    end
    local now = drop(t)
    local y0 = nearest(237.6 + now)
    front.rect.anchoredPosition = U.Vector2(mid - 68 * k, -(y0 - 100) * k)
    back.rect.anchoredPosition = U.Vector2(mid - 68 * k, -(y0 - 188) * k)
    if last == t then
      return
    end
    last = t
    for i = 0, 167 do
      local q = dust[i]
      local band, span, finish = q.band, q.span, q.finish
      local clock = t / span + q.phase
      local turn = floor(clock)
      local p = clock - turn
      local at = max(0, t - p * span)
      if at < 2400 and t < finish then
        local seed = 1750 + i + turn * 173
        local joint = joints[1 + (i * 7 + turn * 5) % #joints]
        local side = 0 > joint[1] and -1 or 1
        local merge, sink = clamp01((at - 1130) / 970), clamp01((at - 2025) / 350)
        local width = 1 + 0.09375 * (1 - clamp01((at - 730) / 400))
        local angle = math.sin(at * 0.003) * (0.18 - 0.13 * merge)
        local s, c = math.sin(angle), math.cos(angle)
        local sx = (joint[1] + (noise(seed + 1) - 0.5) * 5) * width * (1 - 0.66 * sink)
        local sy = (24 + (joint[2] - 24) * width + (noise(seed + 2) - 0.5) * 6) * (1 - sink) - 41 * sink
        local twist = noise(seed + 9) * 6.28
        local curl = math.sin(twist + p * 6.8)
        local release = p * (1.7 - 0.7 * p)
        local reach = (band == 0 and 4 or band == 1 and 10 or 15) * (1 + noise(seed + 4))
        local drift = side * reach * release + curl * reach * 0.67 * p + math.sin(at * 0.009 + p * 4) * p * 6
        local lift = (band == 0 and 17 or band == 1 and 54 or 143) * (0.73 + 0.48 * noise(seed + 7)) * (0.73 + 0.4 * at / 2500)
        local x = nearest(c * sx - s * sy + drift)
        local y = nearest(s * sx + c * sy + drop(at) - now - lift * p * (0.22 + 0.78 * p) + math.cos(twist + p * 5) * p * 3)
        local fore = band ~= 2
        local visor = fore and -31 <= y and y <= -7 and 15 > math.abs(x)
        if not visor and y >= (fore and -92 or -180) and y <= 28 and math.abs(x) <= 61 then
          local px, py = x + 68, y + (fore and 324 or 188)
          local life = max(p, 1 - (finish - t) / 115)
          local b = 0 < curl and 1 or -1
          local ash = noise(seed + 11)
          local wear = life * 0.65 + ash * 0.33
          if wear < 0.48 then
            mark(px + 2 * b, py - 2, wear + 0.17, -b, 3)
            dot(px + 3 * b, py - 3, 5)
            dot(px + 4 * b, py, 1)
          end
          mark(px, py, wear, b, 0.78 < ash and 5 or 0.36 < ash and 4 or 3)
          local dx, dy = b * (2 + floor(3 * p)), 1 + floor(p * 7)
          if life < 0.79 then
            dot(px - dx, py - dy, 2)
            if ash < 0.56 then
              dot(px - dx - 1, py - dy, 0)
            end
            if wear < 0.57 then
              dot(px + dx, py + dy, 1)
            end
          end
          if 0.73 < ash and life < 0.85 then
            local fire = math.abs(life - noise(seed + 13) * 0.43) < 0.145
            dot(px, py, fire and 0.92 < ash and 9 or (fire or life < 0.38) and 8 or life < 0.63 and 7 or 6)
            if fire or life < 0.38 then
              dot(px - b, py + 1, fire and 8 or 7)
            end
            if fire then
              dot(px + dx, py - dy, 8)
              dot(px + b, py, 7)
              dot(px, py - 1, 8)
              dot(px + b, py - 2, 6)
              if 0.88 < ash then
                dot(px - 2 * b, py + 2, 7)
              end
            end
          elseif ash < 0.1 and life < 0.31 and band == 0 then
            dot(px + b, py - 1, 10)
          end
        end
      end
    end
    for j = 1, h do
      output[j] = output[j] and clear or table.concat(rows[j])
    end
    tex:LoadRawTextureData(table.concat(output))
    tex:Apply(false, false)
  end
end

local function fallNight(ui, mid, k, noise)
  local blank, ink = "\000\000\000\000", "\000\000\000\255"
  local cache = ui.fallNight
  if not cache then
    cache = {}
    for i, size in ipairs({
      {135, 192},
      {56, 54}
    }) do
      local tex = U.Texture2D(size[1], size[2], U.TextureFormat.RGBA32, false)
      tex.filterMode = U.FilterMode.Point
      tex.wrapMode = U.TextureWrapMode.Clamp
      cache[i] = tex
    end
    ui.fallNight = cache
  end
  local l = ui.layout
  ui:image("FallUndertow", cache[1], mid, l.height / 2, l.height, l.width)
  local cover = ui.nodes.FallUndertow
  cover.rect.pivot = U.Vector2(0.5, 0.5)
  cover.rect.localRotation = U.Quaternion.Euler(0, 0, -90)
  local lanes, strip = {}, {}
  for i = 0, 191 do
    local z = math.abs((i + 0.5) / 192 * 2 - 1)
    local clump = floor(i / 5)
    lanes[i + 1] = {
      1810 - 630 * z * z + noise(clump + 81) * 132 + noise(i + 442) * 86,
      150 + noise(clump + 131) * 96,
      noise(i + 526),
      noise(i + 778)
    }
  end
  local empty, full = blank:rep(135), ink:rep(135)
  local last
  
  local function sweep(t)
    cover.graphic.enabled = 1170 <= t
    if t < 1170 or 2280 <= t and last == 2280 then
      return
    end
    last = min(t, 2280)
    for i, c in ipairs(lanes) do
      local p = min(1, max(0, (t - c[1]) / c[2]))
      if p <= 0 then
        strip[i] = empty
      elseif 1 <= p then
        strip[i] = full
      else
        local top = floor(135 * (1 - p * p * (3 - 2 * p)))
        local row = blank:rep(top) .. ink:rep(135 - top)
        if c[4] > 0.38 then
          local gap = floor((t * 0.009 + c[3]) % 1 * 14) + 1
          local head = top - gap
          if 3 <= head then
            row = blank:rep(head - 3) .. ink:rep(3) .. blank:rep(gap) .. ink:rep(135 - top)
          end
        end
        strip[i] = row
      end
    end
    cache[1]:LoadRawTextureData(table.concat(strip))
    cache[1]:Apply(false, false)
  end
  
  local turn = require("UIBSTower/StoryFilm").open(ui, "finia-shifts").grimmFronttoKarl
  local page = ui:sourceTexture(turn.pages[1])
  local trail = cloakTrail(ui, mid, k, noise)
  ui:image("FallGrimm", ui:texture("grimmFront"), mid, 0, 70 * k, 88 * k, 8, 44, 64, 80)
  ui:image("FallKarl", page, mid, 0, turn.w * k, turn.h * k, 0, 0, turn.w, turn.h)
  ui:image("FallConsume", cache[2], mid, 0, 112 * k, 108 * k)
  ui:image("FallCloakTrail", ui.fallTrail, mid - 68 * k, 0, 136 * k, 136 * k, 0, 224, 136, 136)
  local grimm, karl, mask = ui.nodes.FallGrimm, ui.nodes.FallKarl, ui.nodes.FallConsume
  karl.rect.pivot = U.Vector2(0.5, 1 - 72 / turn.h)
  mask.rect.pivot = U.Vector2(0.5, 0.2962962962962963)
  local thresholds, bits = {}, {}
  for row = 0, 53 do
    for col = 0, 55 do
      local x, y = col * 2 - 56, row * 2 - 76
      local grain = noise(row * 71 + col + 1920)
      local crack = noise(floor(row / 3) * 29 + floor(col / 2) + 683)
      local rise = min(1, max(0, (27 - y) / 75))
      local eye = math.abs(x + 7) < 7 and 8 > math.abs(y + 23) and 49 or 0
      thresholds[(53 - row) * 56 + col + 1] = 2015 + rise * 300 + crack * 71 + grain * 55 + eye
    end
  end
  local frame
  
  local function paintNight(t, u)
    sweep(t)
    grimm.graphic.enabled = t < 1130
    karl.graphic.enabled = 1130 <= t and t < 2500
    mask.graphic.enabled = 2015 <= t and t < 2500
    if 2500 <= t then
      return
    end
    local split = min(1, max(0, (t - 1130) / 970))
    local y = nearest(237.6 + min(75, u * 96) + 38 * min(1, max(0, (t - 1100) / 1400)) ^ 3)
    local at = U.Vector2(mid, -y * k)
    local rotation = U.Quaternion.Euler(0, 0, -math.deg(math.sin(t * 0.003) * (0.18 - 0.13 * split)))
    local actor = grimm.rect
    if t < 1130 then
      local width = 70 - 6 * min(1, max(0, (t - 730) / 400))
      local h = nearest(width * 80 / 64)
      actor.pivot = U.Vector2(0.5, (24 + h - nearest(width * 76 / 64)) / h)
      actor.sizeDelta = U.Vector2(width * k, h * k)
    else
      actor = karl.rect
      local cel = min(turn.count - 1, floor(split * turn.count))
      if cel ~= frame then
        frame = cel
        karl.graphic.uvRect = U.Rect(cel % turn.cols * turn.w / page.width, 1 - (cel // turn.cols + 1) * turn.h / page.height, turn.w / page.width, turn.h / page.height)
      end
    end
    actor.anchoredPosition, actor.localRotation = at, rotation
    if 2015 <= t then
      mask.rect.anchoredPosition, mask.rect.localRotation = at, rotation
      for i, threshold in ipairs(thresholds) do
        bits[i] = t >= threshold and ink or blank
      end
      cache[2]:LoadRawTextureData(table.concat(bits))
      cache[2]:Apply(false, false)
    end
  end
  
  return paintNight, trail
end

local function drawFall(ui, session)
  local beat, l = session.storyBeat, ui.layout
  local k, mid = l.height / 540, l.width / 2
  local plate = ui.fallPlate
  local cellar = session.world:floor().cellar
  local terrain = not cellar and ui.randomTerrain
  local index = cellar and "wineCellar" or ui.randomTerrainKey
  if (terrain or cellar) and beat.age < 1535 and (not plate or plate.index ~= index or plate.shot ~= beat) then
    local photo = departurePlate(ui, cellar)
    if photo or terrain then
      require("UIBSTower/Sanctum").releaseFall(ui)
      Endgame.prepareFall(ui, (photo or terrain):GetRawTextureData())
      plate = ui.fallPlate
      plate.departure, plate.index = photo, index
      plate.shot, plate.seed = beat, session.world.state.seed
    end
  end
  require("UIBSTower/EndgameArena").fullFilm(ui, "descent-smoke", function()
    return beat.age
  end, 24, false)
  if plate and (plate.index ~= index or plate.shot ~= beat) then
    plate = nil
  end
  local board = plate and plate.departure or terrain
  if board then
    ui:image("FallBase", board, mid - 216 * k, 54 * k, 432 * k, 432 * k)
  end
  if plate then
    if not plate.texture then
      local tex = U.Texture2D(512, 540, U.TextureFormat.RGBA32, false)
      tex.filterMode = U.FilterMode.Point
      tex.wrapMode = U.TextureWrapMode.Clamp
      plate.texture = tex
    end
    ui:image("FallShards", plate.texture, mid - 256 * k, 0, 512 * k, 540 * k)
  end
  
  local function noise(n)
    local v = math.sin(n * 73.23 + 1.7) * 43152.456
    return v - floor(v)
  end
  
  local embers = {}
  for i = 0, 157 do
    local id = "FallEmber" .. i
    ui:box(id, 0, 0, k, k, U.Color(1, 1, 1, 0))
    embers[i + 1] = {
      rect = ui.nodes[id].rect,
      graphic = ui.nodes[id].graphic,
      x = noise(i + 732),
      phase = noise(i + 12),
      z = noise(i + 461),
      bend = noise(i + 85) * 2 - 1,
      turn = noise(i + 172) * 6.28,
      heat = noise(i + 278),
      side = i % 4
    }
  end
  local night, trail = fallNight(ui, mid, k, noise)
  ui:box("FallBlack", 0, 0, l.width, l.height, U.Color(0, 0, 0, 1))
  local black = ui.nodes.FallBlack.graphic
  
  local function paint()
    local age = beat.age
    black.enabled = 2540 <= age
    if black.enabled then
      night(age, 1)
      trail(age)
      return
    end
    local z = min(1, max(0, (age - 405) / 1130))
    local u = min(1, age / 2680)
    local grade, at
    for _, mark in ipairs(beats) do
      if age < mark[1] then
        break
      end
      grade, at = mark[2], mark[1]
    end
    local recoil = at and 145 < age - at
    if plate and plate.thread then
      require("UIBSTower/Sanctum").step(plate, age < 115 and 0.012 or 0.005)
    end
    local fractured = plate and plate.ready and grade ~= nil
    if board then
      ui.nodes.FallBase.graphic.enabled = not fractured and z < 1
    end
    if plate then
      ui.nodes.FallShards.graphic.enabled = fractured and z < 1 or false
      if fractured and z < 1 and (plate.grade ~= grade or plate.z ~= z or plate.recoil ~= recoil) then
        plate.texture:LoadRawTextureData(fallPixels(plate, z, grade, at, recoil))
        plate.texture:Apply(false, false)
        plate.grade, plate.z = grade, z
      end
    end
    local lift, alpha = u * 128 + u * u * 595, min(1, u * 7) * min(1, (1 - u) * 12)
    for _, q in ipairs(embers) do
      local life = (q.phase + lift * (0.33 + q.z * 1.32) / 568) % 1
      local spin = q.turn + life * (3.4 + q.z * 2)
      local x = q.x * l.width / k + math.sin(spin) * (4 + 17 * q.z) + q.bend * life * life * 27
      local y = (1 - life) * 568 - 14
      local heat = min(1, life * 9, (1 - life) * 8) * (0.63 + 0.37 * math.sin(spin * 2.4)) * (0.5 + 0.5 * q.heat)
      local scale = (0.63 + 1.14 * q.z * q.z) * (1 + 0.28 * math.cos(spin))
      local hot = 0.59 < heat and q.z > 0.37
      q.rect.anchoredPosition = U.Vector2(nearest(x) * k, -nearest(y) * k)
      q.rect.sizeDelta = U.Vector2(max(1, nearest(scale)) * k, max(1, nearest((4 + q.side % 2) * scale)) * k)
      q.rect.localRotation = U.Quaternion.Euler(0, 0, (q.side - 1.5) * 16)
      q.graphic.color = U.Color(hot and 1 or 0.3 < heat and 0.95 or 0.68, hot and 0.46 or 0.12, hot and 0.31 or 0.2, alpha * (0.45 + 0.55 * q.z))
    end
    night(age, u)
    trail(age)
  end
  
  paint()
  ui.animations[#ui.animations + 1] = paint
end

function Endgame.draw(screen, session)
  if session.storyBeat and session.storyBeat.id == "fall" then
    drawFall(screen, session)
    return
  end
  local w = session.world
  if not w then
    return
  end
  local f, l = w:floor(), screen.layout
  if f.terminalRoom ~= "ash" and f.terminalRoom ~= "blood" and f.terminalRoom ~= "parlor" then
    return
  end
  if type(f.legacyFinale) == "table" and f.legacyFinale.phase or w.state.ending == "lastSquare" and not w.state.stationEnding then
    return
  end
  local key = f.lastCue or f.courtPhase
  if key == "eyeArrival" then
    drawEyeArrival(screen, session, f)
    return
  end
  if key == "wake" or key == "bloom" or key == "arrival" then
    require("UIBSTower/EndgameWatch").board(screen, 0.47)
    if key ~= "arrival" then
      drawLove(screen, session, f, key)
    end
    return
  end
  local art = cg[key]
  local score = contactScore(session, key)
  if score and score.art then
    require("UIBSTower/EndgameAlly").strike(screen, session, score)
    return
  end
  if key == "vertigo" then
    Glyph.courtCode(screen)
  end
  if key == "flood" then
    drawFlood(screen, session)
    return
  end
  if key == "names" then
    drawNames(screen, session)
    return
  end
  if key == "white" then
    require("UIBSTower/StationDaybreak").draw(screen, session)
    return
  end
  if key == "pain" or key == "collapse" then
    require("UIBSTower/EndgamePain").draw(screen, session, key)
    return
  end
  if key == "dark" then
    screen:box("LastFilmBack", 0, 0, l.width, l.height, U.Color(0.00784313725490196, 0.00392156862745098, 0.01568627450980392, 1))
    return
  end
  if key == "watch" or key == "resume" then
    require("UIBSTower/EndgameWatch").draw(screen, session, key)
    return
  end
  if key == "again" then
    local scene = require("UIBSTower/EndgameWatch")
    scene.board(screen, 0.3)
    scene.stain(screen, f, true)
    return
  end
  if key == "frenzy" or key == "hood" then
    local p = f.eyeSeat
    local x, y = p % 8 * 72 + 36, math.floor(p / 8) * 72 + 36
    local stream = require("UIBSTower/EndgameArena").stream
    if key == "frenzy" then
      local overlay = require("UIBSTower/EndgameWatch")
      
      local function shade()
        local t = session.storyBeat.age
        overlay.board(screen, 0.18 + 0.14 * math.sin(math.pi * math.min(1, t / math.max(1, f.lastMs or session.storyBeat.span))))
      end
      
      shade()
      screen.animations[#screen.animations + 1] = shade
      local d = w.state.pos % 8 - p % 8 .. "_" .. math.floor(w.state.pos / 8) - math.floor(p / 8)
      stream(screen, "drain-" .. d, function()
        return session.storyBeat.age
      end, x, y, "LastDrain")
      return
    elseif not f.hoodCutin then
      hoodMeter(screen, f.grid[p + 1])
      return
    end
    art = f.hoodCutin == 2 and "lastStrikeArt" or "lastHoodArt"
  end
  if key == "station" or key == "car" then
    require("UIBSTower/EndgameTrain").draw(screen, session, key)
    return
  end
  if key == "clockwork" or key == "arriving" then
    local beat = session.storyBeat
    local sheet = key == "clockwork" and screen.bank:lookup("image", "mabelClockwork")
    local scale = math.max(l.width / 512, l.height / 240)
    local w, h = l.width / scale, l.height / scale
    if sheet then
      for i = 1, #sheet.pages do
        screen:node("LastClockworkPage" .. i, "RawImage", 0, 0, 0, 0)
      end
    end
    
    local function paint()
      local ms = beat.age
      if sheet then
        local n = math.min(23, math.floor(ms * 0.03))
        for i = 1, #sheet.pages do
          local node = screen.nodes["LastClockworkPage" .. i]
          node.go:SetActive(false)
          node.graphic.color = U.Color(1, 1, 1, math.min(1, ms / 90))
        end
        screen:frame("LastClockwork", sheet, n % 4 * 512 + (512 - w) / 2, math.floor(n / 4) * 240 + (240 - h) / 2, w, h, 0, 0, l.width, l.height)
      end
      local alpha = key == "clockwork" and (ms - 520) / 270 or (300 - ms) / 255
      screen:box("LastCourtFade", 0, 0, l.width, l.height, U.Color(0, 0, 0, math.max(0, math.min(1, alpha))))
    end
    
    paint()
    screen.animations[#screen.animations + 1] = paint
    return
  end
  if not art then
    return
  end
  local entry = screen.bank:lookup("image", art)
  if not entry then
    return
  end
  if key == "hood" then
    screen:box("LastFilmBack", 0, 0, l.width, l.height, U.Color(0.0196, 0.0118, 0.0392, 1))
    hoodImpact(screen, session, f, entry)
    return
  end
  screen:box("LastFilmBack", 0, 0, l.width, l.height, U.Color(0.0196, 0.0118, 0.0392, 1))
  local camera = require("UIBSTower/StoryCamera")
  local start = session.lastCueBegan or session.elapsedMs
  local settled
  
  local function paint()
    if settled then
      return
    end
    local scale, dx, dy, done = camera.pose(key, session.elapsedMs - start)
    local x, y, w, h = camera.frame(screen, entry, scale, dx, dy, 1)
    screen:frame("LastFilmCG", entry, 0, 0, entry.w, entry.h, x, y, w, h)
    settled = done
  end
  
  paint()
  if not settled then
    screen.animations[#screen.animations + 1] = paint
  end
end

return Endgame
