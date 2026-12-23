local Film = require("UIBSTower/CombatFilm")
local Boss = require("UIBSTower/BossSprites")
local U = CS.UnityEngine
local Arena = {}
local caster = {
  288,
  325.0,
  72,
  130,
  8
}
local seats = {
  ashMabel = caster,
  sleepGod = {
    78,
    202,
    127,
    179
  },
  lakeGod = {
    346,
    218,
    414,
    268,
    form = "ashLakeGod"
  },
  blackGoat = {
    439,
    419,
    250,
    221
  }
}

function Arena.bodyForm(id)
  return seats[id] and seats[id].form
end

local candleSeats = {
  {64, 127},
  {512, 127},
  {64, 548},
  {512, 548}
}
local wicks = {
  {-15, -65},
  {0, -77},
  {15, -65}
}
local shadows = require("UIBSTower/BoardShadows")
local tau = math.pi * 2

local function paintCandles(screen, makeTexture)
  local cfg = screen.data.config
  local style = cfg.interface.sceneShadow
  local candle = screen.bank:lookup("sheet", "arena-candle")
  if not candle then
    return
  end
  local override = cfg.loot.sprites.arenaCandle and screen.bank:lookup("image", "loot-arenaCandle")
  local air = screen.bank:lookup("sheet", "sanctum-air")
  local ms = style.arenaCandleCycleMs or 2400
  local strength = (style.arenaCandleGlow or 78) / 100
  local glow = require("UIBSTower/BoardLights").arenaBloom(screen, makeTexture, wicks)
  local l = screen.layout
  local k = l.size / 576
  for i, seat in ipairs(candleSeats) do
    local x, feet = seat[1], seat[2]
    screen:image("AshLight" .. i, glow, l.x + (x - 64) * k, l.y + (feet - 104) * k, 128 * k, 132 * k)
    local light = screen.nodes["AshLight" .. i].graphic
    shadows.candelabrum(screen, "AshShadow" .. i, x, feet)
    local embers = require("UIBSTower/BoardLights").candleEmbers(screen, "AshSpark" .. i, seat, wicks, air)
    
    local function flame(t)
      local phase = (t / ms + (i - 1) * 0.173) % 1
      light.color = U.Color(1, 1, 1, strength * (0.91 + 0.06 * math.sin(phase * tau * 4) + 0.03 * math.sin(phase * tau * 7)))
      local n = math.floor(phase * 32)
      if override then
        screen:frame("AshCandle" .. i, override, 0, 0, override.w, override.h, l.x + (x - 32) * k, l.y + (feet - 90) * k, 64 * k, 96 * k)
      else
        screen:frame("AshCandle" .. i, candle, n % 8 * 64, math.floor(n / 8) * 96, 64, 96, l.x + (x - 32) * k, l.y + (feet - 90) * k, 64 * k, 96 * k)
      end
      embers(phase)
    end
    
    flame(screen.clock or 0)
    screen.animations[#screen.animations + 1] = flame
  end
end

local function openFilm(screen, id, path, needsRows)
  screen.endBodies = screen.endBodies or {}
  local film = screen.endBodies[id]
  if not film then
    film = assert(Film.openPath(path, screen.key, nil, needsRows), path)
    film.texture = U.Texture2D(film.w, film.h, U.TextureFormat.RGBA32, false)
    film.texture.filterMode = U.FilterMode.Point
    film.texture.wrapMode = U.TextureWrapMode.Clamp
    screen.endBodies[id] = film
  end
  film.used, film.warm = screen.bossDraw, nil
  return film
end

Arena.openFilm = openFilm

function Arena.fullFilm(screen, id, clock, rate, loop)
  local film = openFilm(screen, id, "BSTower/art/scene-fx/" .. id .. ".bytes")
  local l = screen.layout
  local scale = math.max(l.width / film.w, l.height / film.h)
  local w, h = film.w * scale, film.h * scale
  
  local function draw()
    local index = math.max(0, math.floor(clock() * rate / 1000))
    if loop then
      local last = film.count - 1
      index = last - math.abs(index % (2 * last) - last)
    else
      index = math.min(index, film.count - 1)
    end
    film:upload(film.texture, index)
  end
  
  draw()
  screen:image("LastPlate_" .. id, film.texture, (l.width - w) / 2, (l.height - h) / 2, w, h)
  screen.animations[#screen.animations + 1] = draw
end

local function stream(screen, id, clock, cx, cy, node, path, lift)
  local storyFilm = require("UIBSTower/StoryFilm")
  local films = storyFilm.open(screen, "endgame")
  local meta = path and {path = path, oy = 0} or films.rows[id]
  if not meta then
    return
  end
  local film = openFilm(screen, id, meta.path)
  local l = screen.layout
  local k = l.size / 576
  
  local function paint(ms)
    local time = clock(ms)
    if time < 0 then
      if not screen.fixedOrder then
        screen:node(node, "RawImage", 0, 0, 0, 0)
      end
      screen.nodes[node].go:SetActive(false)
      return
    end
    local index = math.min(film.count - 1, storyFilm.frameIndex(time, meta.burst))
    film:upload(film.texture, index)
    local x, y = cx + film.x - (meta.ox or 0), cy + film.y - (meta.oy or films.anchorOffset)
    if lift then
      y = y - math.floor(lift(ms) + 0.5)
    end
    local x0, y0 = math.max(0, x), math.max(0, y)
    local w, h = math.min(576, x + film.w) - x0, math.min(576, y + film.h) - y0
    if 0 < w and 0 < h then
      screen:image(node, film.texture, l.x + x0 * k, l.y + y0 * k, w * k, h * k, x0 - x, y0 - y, w, h, false, film.premultiplied)
    end
  end
  
  paint(screen.clock or 0)
  screen.animations[#screen.animations + 1] = paint
end

Arena.stream = stream

function Arena.hood(screen, beat, p, ground)
  stream(screen, ground and "hood-ground" or "hood", function()
    return beat.age
  end, p % 8 * 72 + 36, math.floor(p / 8) * 72 + 36, ground and "LastHoodGround" or "LastHood")
end

function Arena.challenger(screen, node, beat, x, y)
  stream(screen, "assist-arrival", function()
    return beat.age
  end, x, y, node, "BSTower/art/scene-fx/end-assist-arrival.bytes")
end

function Arena.release(screen, all)
  require("UIBSTower/EndgamePain").release(screen, all)
  if screen.stationDawn then
    require("UIBSTower/StationDaybreak").release(screen, all)
  end
  for id, film in pairs(screen.endBodies or {}) do
    if all or film.used ~= screen.bossDraw and (not film.warm or film.warm ~= screen.warmSanctum) then
      if film.resident then
        for _, tex in pairs(film.resident) do
          U.Object.Destroy(tex)
        end
      end
      film:closeReader()
      U.Object.Destroy(film.texture)
      ResManager:UnloadRes(film.path, false, screen.key)
      screen.endBodies[id] = nil
    end
  end
end

function Arena.rowOffset(id)
  return id == "abyssEye" and -36 or 0
end

function Arena.point(session, p)
  local world = session.world
  local rush = world.state.rush
  local cast = session.playback and session.playback.receipt
  local site = cast and cast.ashSite or type(rush) == "table" and rush.site
  if site then
    if p ~= site then
      return 177, 344
    end
    local target = cast and cast.enemyType or (session:battleTarget() or world:tile(p)).type
    local at = seats[target] or seats.ashMabel
    return at[1], at[2]
  end
  local foe = world:tile(p)
  local id = cast and cast.p == p and cast.enemyType or foe and foe.type
  return (p % 8 + 0.5 + world:centerOffset(id)) * 72, math.floor(p / 8) * 72 + 36 + Arena.rowOffset(id)
end

function Arena.ground(screen, legacyInlay)
  local l = screen.layout
  local base = screen.bank:lookup("image", "loot-ashArena")
  screen:frame("Ash", base, 0, 0, base.w, base.h, l.x, l.y, l.size, l.size)
  if legacyInlay then
    local stone = screen.bank:lookup("image", "loot-ashChamberInlay")
    local k = l.size / 576
    screen:frame("AshInlay", stone, 0, 0, stone.w, stone.h, l.x + 144 * k, l.y + 72 * k, stone.w * k, stone.h * k)
  end
end

local arrivals = {
  sleepGod = {
    280,
    "fxMabelDreamArrival"
  },
  lakeGod = {
    475,
    "fxMabelLakeArrival"
  },
  blackGoat = {
    685,
    "fxMabelGoatArrival"
  }
}

local function summon(screen, session, id, cue, k)
  local reduced = session.params and session.params.reducedMotion
  cue.casting = not reduced
  local at, meta = seats[id], arrivals[id]
  local l = screen.layout
  
  local function reveal(ms)
    local t = math.max(0, math.min(1, (ms - cue.start - meta[1]) / 660))
    return t * t * (3 - 2 * t)
  end
  
  local function animate(ms)
    local age = ms - cue.start
    if 1660 <= age and cue.finished then
      return
    end
    if 1660 <= age then
      cue.finished = true
    end
    if age >= meta[1] and not cue.sounded then
      cue.sounded = true
      session.sound:play(meta[2], 0.62)
    end
    if reduced then
      return
    end
    for i = 1, 16 do
      local t = math.max(0, math.min(1, (age - i * 9) / meta[1]))
      local a = i * tau / 16 + age * 0.008
      local radius = 12 + reveal(ms) * at[3] * 0.42
      local x = caster[1] + (at[1] - caster[1]) * t + math.cos(a) * radius
      local y = caster[2] - 60 + (at[2] - caster[2]) * t - 52 * math.sin(t * math.pi) + math.sin(a) * radius * 0.45
      local size = age < 1660 and (i % 3 + 2) * k or 0
      screen:box("SummonSpark" .. i, l.x + math.floor(x) * k, l.y + math.floor(y) * k, size, size, i % 2 == 0 and U.Color(0.77, 0.55, 1, 1) or U.Color(1, 0.9, 0.72, 1))
    end
  end
  
  animate(screen.clock or 0)
  screen.animations[#screen.animations + 1] = animate
  return reveal
end

function Arena.board(screen, session, playback, makeTexture)
  local world = session.world
  local s, f = world.state, world:floor()
  local rush = s.rush
  if type(rush) ~= "table" or not rush.site then
    return false
  end
  local boss = world:tile(rush.site)
  local l = screen.layout
  local k = l.size / 576
  local cellar = f.cellar or f.index == screen.data.catalog.rules.trialFloor
  if cellar then
    screen:cellarBattle(session, f, k)
  else
    Arena.ground(screen, false)
    require("UIBSTower/BoardLights").arena(screen, f, makeTexture)
  end
  if playback then
    playback:ground(screen)
  end
  require("UIBSTower/CombatBlood").ground(screen, playback)
  shadows.arena(screen, world, playback)
  if not cellar then
    paintCandles(screen, makeTexture)
  end
  local selectable = session.battle and not playback and not rush.arriving and not rush.opening and not session.menu
  
  local function actorHit(id, at)
    if not selectable then
      return
    end
    local w, h = at[3], at[4]
    screen.hits[#screen.hits + 1] = {
      id = "ash." .. id,
      ashActor = id,
      x = l.x + (at[1] - w / 2) * k,
      y = l.y + (at[2] + 34 - h) * k,
      w = w * k,
      h = h * k
    }
  end
  
  local round = (boss.rounds or 0) + 1
  local step = screen.data.config.depth.summonRound
  local unlock = {
    sleepGod = step,
    lakeGod = step * 2,
    blackGoat = step * 3
  }
  if not session.ashCue or session.ashCue.round ~= round or session.ashCue.site ~= rush.site then
    session.ashCue = {
      round = round,
      site = rush.site,
      start = screen.clock or 0
    }
  end
  local cue = session.ashCue
  for i, id in ipairs({
    "lakeGod",
    "sleepGod",
    "blackGoat"
  }) do
    local foe = boss.ashSpirits and boss.ashSpirits[id]
    if foe and 0 < foe.hp and round >= unlock[id] and not rush.arriving then
      local at = seats[id]
      actorHit(id, at)
      local selected = session:battleTarget() == foe
      local p = selected and rush.site or 64 + i
      local form = Arena.bodyForm(id)
      shadows.arenaActor(screen, "AshShade" .. i, id, at[1], at[2])
      screen:bindSpellFire(session, selected and playback, foe, false, at)
      local reveal = round == unlock[id] and (screen.clock or 0) - cue.start < 1660 and summon(screen, session, id, cue, k) or nil
      Boss.draw(screen, foe, p, l.x + (at[1] - 36) * k, l.y + (at[2] - 36) * k, k, false, function()
        return 0
      end, form, reveal)
      screen:bindSpellFire(session, selected and playback, foe, true, at)
      local x = id == "lakeGod" and at[1] - 40 or at[1]
      local y = id == "lakeGod" and at[2] + 34 - 268 - 5 or at[2] + 52
      local label = "SummonName" .. i
      screen:label(label, screen:name(id), l.x + (x - 72) * k, l.y + (y - 14) * k, 144 * k, 22 * k, math.floor(14 * k + 0.5), true)
      local release = selected and playback and playback.score.hideAt
      if reveal or release then
        do
          local function visible(ms)
            local show = (not release or playback.age < release) and (not reveal or 0.5 < reveal(ms))
            
            screen.nodes[label].go:SetActive(show)
            local shade = screen.nodes["AshShade" .. i]
            if shade then
              shade.go:SetActive(show)
            end
          end
          
          visible(screen.clock or 0)
          screen.animations[#screen.animations + 1] = visible
        end
      end
    end
  end
  local selected = session:battleTarget() == boss
  local node = selected and "Entity" .. rush.site or "AshMabel"
  if not rush.arriving and (not (playback and playback.score.ashDepartureAt) or not (playback.age >= playback.score.ashDepartureAt)) then
    shadows.arenaActor(screen, "AshMabelShadow", "ashMabel", caster[1], caster[2])
  end
  screen:bindSpellFire(session, selected and playback, boss, false, caster)
  if rush.arriving then
    local beat = session.storyBeat
    if beat and beat.launch then
      stream(screen, "arrival", function()
        return beat.age - beat.launch.at
      end, caster[1], caster[2], "AshArrival")
    end
  elseif playback and playback.score.ashDepartureAt then
    local release = playback.score.ashDepartureAt
    stream(screen, "mabel", function(t)
      return playback.age < release and t % 3200 or -1
    end, caster[1], caster[2], node)
    stream(screen, "departure", function()
      return playback.age - release
    end, caster[1], caster[2], "MabelDeparture")
  else
    stream(screen, "mabel", function(t)
      return t % 3200
    end, caster[1], caster[2], node, nil, function(t)
      local age = t - cue.start
      return cue.casting and age < 900 and 10 * math.sin(math.pi * age / 900) or 0
    end)
  end
  screen:bindSpellFire(session, selected and playback, boss, true, caster)
  actorHit("ashMabel", caster)
  if selectable then
    local target = seats[session:battleTarget().type]
    if target then
      local pad = target[5] or 0
      require("UIBSTower/Guide").frame(screen, "Target", l.x + (target[1] - target[3] / 2 - pad) * k, l.y + (target[2] + 34 - target[4] - pad) * k, (target[3] + 2 * pad) * k, (target[4] + 2 * pad) * k, 0, 1)
    end
  end
  screen:hero(world, nil, nil, 0, {
    facing = s.facing
  })
  if session.storyBeat and session.storyBeat.id == "concession" then
    require("UIBSTower/Guide").stanceCaption(screen, session, rush.site, screen:text("mabelConcedes"), "bossMove")
  elseif not rush.arriving and not rush.opening and not s.dead and boss.hp > 0 and 0 < session.combat.ashCounterTurns(boss, round) then
    require("UIBSTower/Guide").captionAt(screen, "AshCounter", caster[1], caster[2] - caster[4] - 38, 177, 344, screen:text("stanceFinale"), "lockedCharge")
  end
  return true
end

return Arena
