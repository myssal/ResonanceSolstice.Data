local Data = require("BSTower/Data")
local Film = require("UIBSTower/CombatFilm")
local Aim = require("UIBSTower/CombatAim")
local Board = require("UIBSTower/Board")
local Dissolve = require("UIBSTower/EnemyDissolve")
local BossDeath = require("UIBSTower/BossDeath")
local OwlOpening = require("UIBSTower/OwlOpening")
local CombatBlood = require("UIBSTower/CombatBlood")
local U = CS.UnityEngine
local EyeOmen = require("UIBSTower/EyeOmen")
local Playback = {}
Playback.__index = Playback

local function valid(v)
  return v ~= nil and v ~= Data.null
end

local function clamp(v, lo, hi)
  return math.max(lo, math.min(hi, v))
end

local recoilStrength = {
  mirandaAxe = 1.6,
  mirandaRend = 1.95,
  cinderSpit = 0.8,
  infernalClaw = 1.25,
  infernalFireball = 1.55,
  infernalMeteor = 2,
  voltBurst = 1.65,
  cloudFork = 1.35,
  cloudDrop = 1.65
}

local function recoil(art, age, pixels)
  if age < 0 or 165 <= age or art == "dreamFall" then
    return 0
  end
  local strength = recoilStrength[art]
  if not strength then
    return pixels * math.cos(math.max(0, age - 28) * 0.082) * (1 - age / 165) ^ 2
  end
  local hold = art == "infernalMeteor" and 41 or 26
  local u = clamp((age - hold) / (165 - hold), 0, 1)
  return pixels * strength * math.cos(u * 6.1) * (1 - u) ^ 2
end

local function recoilDelta(session, r, now, baked)
  if now == baked then
    return 0, 0
  end
  local arena = require("UIBSTower/EndgameArena")
  local hx, hy = arena.point(session, session.world.state.pos)
  local ex, ey = arena.point(session, r.p)
  local x, y = hx - ex, hy - ey
  local length = math.sqrt(x * x + y * y)
  if length == 0 then
    return 0, 0
  end
  
  local function delta(axis)
    return math.floor(axis / length * now + 0.5) - math.floor(axis / length * baked + 0.5)
  end
  
  return delta(x), delta(y)
end

local function direction(session, a, b)
  local arena = require("UIBSTower/EndgameArena")
  local x1, y1 = arena.point(session, a)
  local x2, y2 = arena.point(session, b)
  local dx, dy = x2 - x1, y2 - y1
  if math.abs(dx) == 72 and math.abs(dy) == 72 then
    return 0 < dx and "right" or "left", (0 < dy and "down" or "up") .. (0 < dx and "Right" or "Left")
  end
  if math.abs(dx) >= math.abs(dy) and dx ~= 0 then
    return 0 < dx and "right" or "left"
  end
  return 0 < dy and "down" or "up"
end

local function directed(screen, key, dir, corner, seat)
  if seat and screen.combatBank[key .. "-" .. seat] then
    return key .. "-" .. seat
  end
  if corner and screen.combatBank[key .. "-" .. corner] then
    return key .. "-" .. corner
  end
  return key .. "-" .. dir
end

local function castVector(session, p)
  local arena = require("UIBSTower/EndgameArena")
  local hx, hy = arena.point(session, session.world.state.pos)
  local ex, ey = arena.point(session, p)
  return Aim.vector(hx, hy, ex, ey)
end

local function playerLayer(self, screen, i, clip, dir, corner, floor)
  local index = floor and -i or i
  self.castLayers = self.castLayers or {}
  local layer = self.castLayers[index]
  if not layer then
    local key = floor and clip.groundId or clip.id
    local name, aim
    if clip.anchor == "hero" or clip.direction then
      name = directed(screen, (floor and "floor-" or "") .. key, clip.direction or dir, not clip.direction and corner)
    else
      self.castVector = self.castVector or castVector(self.session, self.receipt.p)
      name, aim = Aim.resolve(screen.combatBank, self.castVector, key, dir, corner, floor)
    end
    layer = {name = name, aim = aim}
    self.castLayers[index] = layer
  end
  return layer.name, layer.aim
end

local function shownOrbs(bag, score)
  if not score.spentSlots and not score.orbsGained and not score.combatOrb then
    return
  end
  local spent, out = {}, {}
  for _, i in ipairs(score.spentSlots or {}) do
    spent[i + 1] = true
  end
  for i, value in ipairs(bag) do
    if not spent[i] then
      out[#out + 1] = value
    end
  end
  for _, value in ipairs(score.orbsGained or {}) do
    out[#out + 1] = value
  end
  if score.combatOrb then
    out[score.combatOrb.slot + 1] = score.combatOrb.element
  end
  return out
end

local function filmPath(name)
  return Film.asset("BSTower/art/spell-fx/seq-" .. name .. ".bytes")
end

local function openFilm(screen, pins, name)
  local path = filmPath(name)
  local film = assert(Film.openPath(path, screen.key, pins), path)
  film.texture = U.Texture2D(film.w, film.h, U.TextureFormat.RGBA32, false)
  film.texture.filterMode = U.FilterMode.Point
  film.texture.wrapMode = U.TextureWrapMode.Clamp
  return film
end

local function closeFilms(films)
  for _, film in pairs(films) do
    film:closeReader()
    U.Object.Destroy(film.texture)
  end
end

function Playback.cancelWarm(session)
  local prep = session.pendingFilms
  if not prep then
    return
  end
  session.pendingFilms = nil
  if prep.async then
    Film.cancel()
  end
  closeFilms(prep.ready)
  for path in pairs(prep.pins) do
    ResManager:UnloadRes(path, false, session.screen.key)
  end
end

function Playback.plan(session, recipe)
  local prep = session.pendingFilms
  if prep and prep.commands == session.battle and prep.commands and type(recipe) ~= "string" then
    prep.queue = {}
    return
  end
  Playback.cancelWarm(session)
  local screen = session.screen
  if not session.desktopPacing or type(recipe) ~= "string" or recipe == "soulShield" or not screen.combatBank then
    return
  end
  local dir, corner = direction(session, session.world.state.pos, session.battle.p)
  local prep = {
    ready = {},
    pins = {},
    queue = {}
  }
  local v = castVector(session, session.battle.p)
  for _, floor in ipairs({false, true}) do
    local name = Aim.resolve(screen.combatBank, v, "recipe-" .. recipe, dir, corner, floor)
    local row = screen.combatFrames and screen.combatFrames.animations[name]
    if screen.combatBank[name] and (not row or row.film or screen.combatBlends and screen.combatBlends[name]) then
      prep.queue[#prep.queue + 1] = name
    end
  end
  if #prep.queue == 0 then
    return
  end
  if Film.prepare then
    prep.async = true
    for _, name in ipairs(prep.queue) do
      Film.prepare(filmPath(name))
    end
  end
  session.pendingFilms = prep
end

function Playback.warmPending(session)
  local prep = session.pendingFilms
  local slot = #prep.queue
  if prep.async then
    while 0 < slot do
      local id = prep.queue[slot]
      if prep.ready[id] or Film.ready(filmPath(id)) then
        break
      end
      if prep.commands then
        return
      end
      slot = slot - 1
    end
  end
  if slot == 0 then
    return
  end
  local name = table.remove(prep.queue, slot)
  if not name then
    return
  end
  if prep.ready[name] then
    local film = prep.ready[name]
    film:upload(film.texture, 0)
    if prep.commands and #prep.queue > 0 then
      Film.prepare(filmPath(prep.queue[#prep.queue]))
    end
  else
    prep.ready[name] = openFilm(session.screen, prep.pins, name)
    prep.queue[#prep.queue + 1] = name
  end
end

local function contacts(session, r, a)
  if not valid(a.poses) then
    a.poses = {}
  end
  local needBlood = not valid(a.hitResponses)
  local blood = needBlood and {} or a.hitResponses
  local target = session.data.config.monsters[r.enemyType]
  local point = require("UIBSTower/EndgameArena").point
  local hx, hy = point(session, session.world.state.pos)
  local ex, ey = point(session, r.p)
  local hero, foe = {x = hx, y = hy}, {x = ex, y = ey}
  local dx, dy = ex - hx, ey - hy
  local dist = math.sqrt(dx * dx + dy * dy)
  if dist == 0 then
    dx, dist = 1, 1
  end
  local reaction = {
    x = dx / dist,
    y = dy / dist,
    hits = {},
    beats = {}
  }
  local remaining = r.enemyHp or 0
  for i, event in ipairs(a.hits or {}) do
    local h = event.hit
    if valid(h) and not h.soulMiss and (not valid(h.targetId) or h.targetId == r.enemyType) then
      local damage = math.min(remaining, h.damage or 0)
      remaining = remaining - damage
      if 0 < damage or a.interrupt then
        reaction.hits[#reaction.hits + 1] = event
        reaction.beats[#reaction.beats + 1] = event.at
      end
      if needBlood and 0 < damage and target and target.bleedsOnHit then
        blood[#blood + 1] = {
          at = event.at,
          from = hero,
          to = foe,
          damage = damage,
          critical = h.critical,
          beat = i - 1
        }
      end
    end
  end
  local hp = session.world.state.hp
  local healed = false
  for _, reply in ipairs(a.replies or {}) do
    if not reply.opening and not healed then
      hp = hp + (a.healing or 0)
      healed = true
    end
    for i, beat in ipairs(reply.contacts or {}) do
      if not a.evadeSuccess and (reply.opening or not a.sealed) then
        reaction.beats[#reaction.beats + 1] = beat.at
        local lost = math.min(math.max(0, hp - (a.rescue or 0)), beat.damage or 0)
        local blocked = beat.blocked or a.mode == "defend" and not a.playerBroken
        if needBlood and (0 < lost or blocked) then
          blood[#blood + 1] = {
            at = beat.at,
            from = foe,
            to = hero,
            damage = lost,
            hero = true,
            blocked = blocked,
            critical = reply.opening and a.openingCritical or not reply.opening and a.counterCritical,
            art = reply.art,
            beat = i - 1
          }
        end
        hp = hp - lost
        if a.playerBroken and not reply.opening and a.mode ~= "defend" then
          reaction.stunAt = reaction.stunAt or beat.at
        end
      end
    end
  end
  if needBlood then
    table.sort(blood, function(l, r)
      return l.at < r.at
    end)
    a.hitResponses = blood
  end
  if a.interrupt and not a.victory and 0 < #reaction.hits then
    reaction.breakAt = reaction.hits[#reaction.hits].at
  end
  table.sort(reaction.beats)
  return reaction
end

local function chargePose(cue, t, reduced)
  if not cue or t >= cue.at then
    return 0, 0
  end
  local since = t - cue.at + cue.windup
  if since <= 0 then
    return 0, 0
  end
  local beat = math.floor(since / (reduced and 52 or 28))
  local pressure = math.min(1, since / (reduced and 92 or 128)) * math.min(1, (cue.at - t) / (reduced and 22 or 34)) * (reduced and 0.29 or 1)
  return math.floor((5 * math.sin(beat * 2.37) + 1.3 * math.sin(beat * 0.79)) * pressure + 0.5), math.floor(2.3 * math.sin(beat * 2.88) * pressure + 0.5)
end

local function targetPose(track, a, t, pixels, reduced)
  local hit
  for _, e in ipairs(track.hits) do
    if t < e.at then
      break
    end
    hit = e
  end
  if not hit then
    return 0, 0, 0
  end
  local age = t - hit.at
  local shove = a.mode == "break" and a.interrupt
  local soft = shove or hit.hit.shot or a.mode == "gunBreak" or a.mode == "slash" and not valid(a.cutElement)
  local flash = age < (reduced and 30 or 55) and (soft and 1 or 2) or 0
  if reduced or 167 <= age then
    return 0, 0, flash
  end
  local push = 0
  if shove then
    local follow = math.min(4, pixels * 0.5) * clamp((age - 20) / 20, 0, 1)
    push = (pixels + follow) * (1 - clamp((age - 40) / 127, 0, 1)) ^ 2
  elseif age < 160 then
    local count = type(a.seq) == "table" and #a.seq or 1
    local weight = a.mode == "magic" and (0.74 + 0.115 * math.max(1, count)) * (hit == track.hits[#track.hits] and 1.13 or 1) or 1
    push = pixels * weight * math.cos(math.max(0, age - 30) * 0.09) * (1 - clamp((age - 30) / 130, 0, 1)) ^ 2
  end
  return math.floor(track.x * push + 0.5), math.floor(track.y * push + 0.5), flash
end

local function healingTrack(score)
  if (score.healing or 0) <= 0 then
    return
  end
  for _, contact in ipairs(score.contacts or {}) do
    if 0 > (contact.hero or 0) then
      return contact.at, true
    end
  end
  return score.healAt or math.max(score.playerStart or 0, (score.replyStart or 0) - 210), false
end

function Playback.swingStart(config, contact)
  return contact - math.floor(config.strikeFx.swingMs * 0.52 + 0.5)
end

function Playback.lunge(settings, elapsed)
  return 0 <= elapsed and elapsed < settings.lungeMs and math.sin(elapsed / settings.lungeMs * math.pi) * settings.lungePx or 0
end

function Playback.new(session, receipt, score)
  local reaction = contacts(session, receipt, score)
  local target = session:battleTarget()
  local prep = session.pendingFilms
  session.pendingFilms = nil
  if prep and prep.async then
    Film.cancel()
  end
  local self = setmetatable({
    session = session,
    receipt = receipt,
    score = score,
    reaction = reaction,
    age = 0,
    cueIndex = 1,
    pages = {},
    nodes = {},
    films = {},
    filmPins = prep and prep.pins or {},
    prepared = prep and prep.ready,
    lifetimes = {},
    hp = session.world.state.hp,
    enemyHp = receipt.enemyHp,
    shownOrbs = shownOrbs(session.world.state.orbs, score),
    revealed = {},
    pendingNames = {}
  }, Playback)
  self.healAt, self.healInContacts = healingTrack(score)
  self.shieldBirthAt = score.shieldBirthAt
  self.shieldReleaseAt = score.shieldReleaseAt
  if score.recipe == "soulShield" and not self.shieldBirthAt then
    local first = (score.clips or {})[1]
    local body = score.hits[first and first.id:match("^orb%-") and 2 or 1]
    if body then
      self.shieldBirthAt = body.at - 285
    end
  end
  local suffix = (session.params or {}).reducedMotion and "-reduced" or ""
  for _, event in ipairs(score.hits or {}) do
    local hit = event.hit
    if type(hit) == "table" and 0 < (hit.echoDamage or 0) then
      local dark = hit.darkEchoDamage or 0
      local holy = hit.echoDamage - dark
      self.echo = {
        at = event.at,
        holy = 0 < holy and "wheel-echo" .. suffix,
        dark = 0 < dark and "thorn-echo" .. suffix,
        lightValue = holy,
        darkValue = dark
      }
      if 0 < dark then
        for _, book in ipairs(session.data.config.recipes) do
          if book.id == "bloodBloom" then
            self.echo.darkName = book.name
            break
          end
        end
      end
      break
    end
  end
  if score.mode == "defend" then
    local last
    for _, reply in ipairs(score.replies or {}) do
      for _, beat in ipairs(reply.contacts) do
        last = math.max(last or 0, beat.at)
      end
    end
    self.guardEnd = last and last + (score.playerBroken and 90 or 350) or score.duration
  end
  local bestiary = require("UIBSTower/Bestiary")
  for id, at in pairs(score.revealAt or {}) do
    if not bestiary.known(session, id) then
      self.pendingNames[id] = at
    end
  end
  for i, c in ipairs(score.cues) do
    c.order = i
  end
  table.sort(score.cues, function(a, b)
    return a.at < b.at or a.at == b.at and a.order < b.order
  end)
  if session.desktopPacing and session.sound.prepareCue then
    self.cuePins, self.nextWarmCue = {}, 1
  end
  local first = score.clips and score.clips[1]
  local element = first and first.id:match("^orb%-(%a+)")
  local seq = valid(score.seq) and score.seq
  local magic = score.mode == "magic" and (element or score.recipeOpener or score.orbCut or seq and #seq == 1)
  local cut = score.hits[1]
  if cut and type(cut.hit) == "table" and cut.hit.shot then
    cut = score.hits[1 + (score.swingHits or 0)]
  end
  if cut and (magic or score.mode == "slash" and (element or score.transform)) and (type(cut.hit) ~= "table" or not cut.hit.shot) then
    self.swingAt = Playback.swingStart(session.data.config, cut.at)
    self.cutAt = cut.at
    local orb = score.transform or element or seq and seq[1]
    if score.transform or score.recipeOpener or element and score.recipe and score.recipe ~= Data.null then
      self.cutKind = orb == "ice" and "frost" or orb == "light" and "mend" or nil
    end
  end
  self:update(0)
  self.startFrame = U.Time and U.Time.frameCount
  self.headerChanged = nil
  return self
end

function Playback:update(delta)
  if self.startFrame then
    if self.startFrame == U.Time.frameCount then
      delta = 0
    end
    self.startFrame = nil
  end
  if 0 < delta and (not self.session.params or not self.session.params.reducedMotion) then
    local frame = 16.666666666666668
    if 34 < delta then
      self.hitchCount = (self.hitchCount or 0) + 1
      if self.hitchCount <= 3 then
        delta = frame
      end
    else
      self.hitchCount = nil
    end
    local elapsed = delta + (self.frameDebt or 0)
    self.frameDebt = math.min(frame, math.max(0, elapsed - frame))
    delta = elapsed - self.frameDebt
  end
  local nextAge = self.age + delta
  if 32 < delta then
    if self.swingAt and self.age <= self.swingAt then
      local heroes = self.session.data.config.heroes
      if nextAge >= self.swingAt + heroes[heroes.active].lungeMs then
        nextAge = self.swingAt + 33.333333333333336
      end
    end
    for _, at in ipairs(self.reaction.beats) do
      if at > self.age and 24 < nextAge - at then
        nextAge = at
        break
      end
    end
    if self.score.floorPrizes and (not self.session.params or not self.session.params.reducedMotion) then
      nextAge = require("UIBSTower/KaiserLoot").sampleAge(self.score, self.age, nextAge)
    end
  end
  self.age = nextAge
  local s = self.session
  local turn = self.score
  if self.healAt and not self.healShown and self.age >= self.healAt then
    self.healShown = true
    local tonic = turn.mode == "tonic" or turn.mode == "largeTonic"
    if tonic then
      s.sound:pickup("CrimsonHeal", 1, s.data.config.interface.interaction.pickupVolume)
    end
    require("UIBSTower/FieldFeedback").heal(s, s.world.state.pos, turn.healing, tonic and "flaskDrink" or nil)
    self.headerChanged = true
  end
  local events = self.reaction
  if events.breakAt and self.age >= events.breakAt then
    s.foeDaze = {
      p = self.receipt.p,
      start = s.elapsedMs
    }
    events.breakAt = nil
    self.headerChanged = true
  end
  if events.stunAt and self.age >= events.stunAt then
    s.heroDaze = {
      p = s.world.state.pos,
      start = s.elapsedMs
    }
    events.stunAt = nil
    self.headerChanged = true
  end
  CombatBlood.advance(s.screen, self, s)
  for id, at in pairs(self.pendingNames) do
    if at <= self.age then
      self.revealed[id] = true
      self.pendingNames[id] = nil
      self.headerChanged = true
    end
  end
  for i = #self.lifetimes, 1, -1 do
    local v = self.lifetimes[i]
    if self.age >= v.untilMs then
      s.sound:stopVoice(v.voice)
      table.remove(self.lifetimes, i)
    end
  end
  local cues = self.score.cues
  while self.cueIndex <= #cues and cues[self.cueIndex].at <= self.age do
    local c = cues[self.cueIndex]
    self.cueIndex = self.cueIndex + 1
    local id = c.id
    if s.hitVariants[id] ~= nil then
      s.hitVariants[id] = 1 - s.hitVariants[id]
      id = id .. s.hitVariants[id]
    end
    if id == "swordSwish" then
      self.swingAt = c.at
    end
    if not c.length or 0 >= c.length or self.age < c.at + c.length then
      local voice = s.sound:play(id, c.gain)
      if voice and c.length and 0 < c.length then
        self.lifetimes[#self.lifetimes + 1] = {
          voice = voice,
          untilMs = c.at + c.length
        }
      end
    end
  end
  if self.cuePins then
    local i = math.max(self.nextWarmCue, self.cueIndex)
    local c = cues[i]
    if c and c.at <= self.age + 500 then
      if s.hitVariants[c.id] == nil then
        s.sound:prepareCue(c.id, self.cuePins)
      end
      self.nextWarmCue = i + 1
    end
  end
  return self.age >= self.score.duration
end

function Playback:release()
  local screen = self.session.screen
  if self.cuePins then
    self.session.sound:releaseCues(self.cuePins)
    self.cuePins = nil
  end
  for _, node in ipairs(self.actorNodes or {}) do
    screen:enemyContact(node, 0)
  end
  self:releaseLayers(screen)
  if self.prepared then
    closeFilms(self.prepared)
  end
  if self.corpse then
    U.Object.Destroy(self.corpse.texture)
  end
  if self.deathBody then
    BossDeath.disposeFilm(screen, self.deathBody)
  end
  if self.omen then
    EyeOmen.release(self.omen)
    self.omen = nil
  end
  BossDeath.finishAir(screen, self)
end

function Playback:releaseLayers(screen)
  for id in pairs(self.nodes) do
    local node = screen.nodes[id]
    if node then
      node.go:SetActive(false)
      if node.kind == "RawImage" then
        node.graphic.texture = nil
      end
      if node.margins then
        for _, part in pairs(node.margins) do
          part.go:SetActive(false)
          part.graphic.texture = nil
        end
      end
    end
  end
  for path in pairs(self.pages) do
    ResManager:UnloadRes(path, false, screen.key)
    screen.textures[path] = nil
  end
  closeFilms(self.films)
  for path in pairs(self.filmPins) do
    ResManager:UnloadRes(path, false, screen.key)
  end
end

function Playback:paintDissolve(screen)
  local desc = self.score.dissolve
  if not desc or self.age < desc.at then
    return
  end
  local corpse = self.corpse
  if not corpse then
    local facing = require("UIBSTower/EnemySprites").dissolveSide(desc.id, desc.dx)
    local name = "body-" .. desc.id .. "-" .. facing
    local duration = screen.combatBank[name]
    local film
    local form = self.receipt.ashSite and require("UIBSTower/EndgameArena").bodyForm(desc.id)
    if form then
      local path = "BSTower/art/pixel-refined/idle-" .. form .. ".bytes"
      duration = assert(screen.bossCycles[form], form)
      film = assert(Film.openPath(path, screen.key, self.filmPins, true), path)
    elseif duration then
      local path = filmPath(name)
      film = assert(Film.openPath(path, screen.key, self.filmPins, true), path)
    else
      film = BossDeath.open(screen, name)
      if not film then
        return
      end
      duration = film.duration
      self.filmPins[film.path] = film.raw
    end
    local clock = screen.clock or 0
    local frame = math.floor(clock % duration / duration * film.count)
    corpse = Dissolve.new(film, film:pixels(frame), desc.seed, desc.dx, desc.dy, desc.boss, desc.fragments)
    film:closeReader()
    if not corpse then
      return
    end
    corpse.premultiplied = film.premultiplied
    local cx, cy = require("UIBSTower/EndgameArena").point(self.session, self.receipt.p)
    local sample = math.floor(self.age * 60 / 1000 + 1.0E-6)
    local ox, oy = 0, 0
    for _, pose in ipairs(self.score.poses or {}) do
      if sample < pose[1] then
        break
      end
      ox, oy = pose[2], pose[3]
    end
    corpse.x, corpse.y = math.floor(cx + ox + 0.5) + corpse.x, math.floor(cy + oy + 0.5) + corpse.y
    corpse.texture = U.Texture2D(corpse.w, corpse.h, U.TextureFormat.RGBA32, false)
    corpse.texture.filterMode = U.FilterMode.Point
    corpse.texture.wrapMode = U.TextureWrapMode.Clamp
    self.corpse = corpse
  end
  local age = self.age - desc.at
  local frame = math.floor(age * 60 / 1000 + 1.0E-6)
  if frame ~= corpse.lastFrame then
    corpse.texture:LoadRawTextureData(corpse:frame(age))
    corpse.texture:Apply(false, false)
    corpse.lastFrame = frame
  end
  local l = screen.layout
  local x, y = corpse.x, corpse.y
  local left, top = math.max(0, x), math.max(0, y)
  local w, h = math.min(576, x + corpse.w) - left, math.min(576, y + corpse.h) - top
  if w <= 0 or h <= 0 then
    return
  end
  local k = l.size / 576
  screen:image("BattleDissolve", corpse.texture, l.x + left * k, l.y + top * k, w * k, h * k, left - x, top - y, w, h, false, corpse.premultiplied)
  self.nodes.BattleDissolve = "image"
end

local function bindMoveCaption(self, screen, reply, index)
  local target = self.session:battleTarget()
  if not target then
    return
  end
  local monster = screen.data.config.monsters[target.type]
  if not target.guardian and not target.prisonLord and not target.ashTrial and not target.ashSpirit and (not monster or not monster.bossMoves and monster.catalogRole ~= "boss") then
    return
  end
  local move = self.session.combat.bossMove(target)
  local label = require("UIBSTower/BattleControls").replyName(screen, self.score, reply, target.type, move)
  if not valid(label) or label == "" then
    return
  end
  local arena = require("UIBSTower/EndgameArena")
  local tx, ty = arena.point(self.session, self.receipt.p)
  local hx, hy = arena.point(self.session, self.session.world.state.pos)
  local nodes = require("UIBSTower/Guide").captionAt(screen, "BossMove" .. index, tx, ty, hx, hy, label, "bossMove")
  local timing = {
    start = reply.start,
    stop = reply.start + math.min(900, reply.duration or 900)
  }
  for _, id in ipairs(nodes) do
    self.nodes[id] = timing
    screen.nodes[id].go:SetActive(false)
  end
end

function Playback:bindActors(screen)
  self.numberStyles = {}
  
  local function reserve(id, number)
    screen:node(id, number and "Text" or "RawImage", 0, 0, 0, 0)
    screen.nodes[id].go:SetActive(false)
    self.nodes[id] = number and "number" or "image"
  end
  
  reserve("ReviewGold")
  for i, beat in ipairs(self.score.hits or {}) do
    local hit = beat.hit
    if type(hit) == "table" and hit.lifeHit then
      reserve("ReviewStrike" .. i)
    end
  end
  if self.guardEnd then
    reserve("HeroGuardBack")
    reserve("HeroGuardFront")
  end
  if self.score.owl then
    reserve("OwlMove")
    reserve("OwlParry")
    reserve("OwlCounterValue", true)
    reserve("OwlRenew")
    reserve("OwlHeroImpact")
    reserve("OwlBlocked", true)
  end
  if self.score.deathBody then
    reserve("BattleDeathBody")
  end
  if self.score.dissolve then
    reserve("BattleDissolve")
  end
  if self.score.bossBlood or self.score.edithBlood then
    reserve("BossBloodFan")
    reserve("BossBloodGlint")
  end
  for i in ipairs(self.score.clips or {}) do
    reserve("BattleHit" .. i)
  end
  if self.echo then
    if self.echo.dark then
      reserve("ThornEcho")
    end
    if self.echo.holy then
      reserve("WheelEcho")
    end
  end
  for i in ipairs(self.score.hits or {}) do
    reserve("BattleDamage" .. i, true)
  end
  if self.echo then
    if self.echo.dark then
      reserve("ThornEchoValue", true)
    end
    if self.echo.holy then
      reserve("WheelEchoValue", true)
    end
  end
  for i, reply in ipairs(self.score.replies or {}) do
    reserve("BattleCounter" .. i)
    reserve("BattleCounterHit" .. i)
    reserve("BattleIncoming" .. i, true)
    bindMoveCaption(self, screen, reply, i)
  end
  require("UIBSTower/BattleControls").bindCastName(screen, self)
  EyeOmen.bind(self, screen, reserve)
  self.actorNodes = {}
  self.fireNodeKind = {}
  self.front = nil
  local cell = tostring(self.receipt.p)
  for id, node in pairs(screen.nodes) do
    local object = id == "Object" .. cell or id:match("^Object" .. cell .. "Page%d+$")
    local mirror = id:match("^KingMirror" .. cell .. "_%d+$")
    if node.used and (object or mirror or self.fireLayers and self.fireLayers[id] or id == "Entity" .. cell or id:match("^FoeDetail" .. cell .. "Page%d+$") or id:match("^FoeBehind" .. cell .. "Page%d+$") or id:match("^Foe" .. cell .. "Page%d+$") or id:match("^Fixture" .. cell .. "Page%d+$")) then
      self.fireNodeKind[node] = (not mirror or not "mirror") and self.fireLayers and self.fireLayers[id]
      self.actorNodes[#self.actorNodes + 1] = node
    end
  end
  local caster = self.receipt.ashSite and screen.nodes[self.receipt.enemyType == "ashMabel" and "Entity" .. cell or "AshMabel"]
  if self.receipt.ashSite and caster and caster.used then
    local function behindCaster(node)
      if node and node.used and node.rect:GetSiblingIndex() > caster.rect:GetSiblingIndex() then
        node.rect:SetSiblingIndex(caster.rect:GetSiblingIndex())
      end
    end
    
    if self.receipt.enemyType ~= "ashMabel" then
      for _, node in ipairs(self.actorNodes) do
        behindCaster(node)
      end
      if self.score.deathBody then
        behindCaster(screen.nodes.BattleDeathBody)
      end
      if self.score.dissolve then
        behindCaster(screen.nodes.BattleDissolve)
      end
    end
    for i, reply in ipairs(self.score.replies or {}) do
      if reply.spirit then
        behindCaster(screen.nodes["BattleCounter" .. i])
      end
    end
  end
end

function Playback:foeInFront(frame)
  local a = self.score
  local track = a.foreground
  local front = false
  if track and 0 < #track then
    for _, key in ipairs(track) do
      if frame < key[1] then
        break
      end
      front = key[2] == true or key[2] == 1
    end
  else
    local ms = frame * 1000 / 60
    if a.owl then
      local beat = a.owl.beatMs
      return ms < beat and (type(a.owl.strike) ~= "table" or not (ms >= beat * 0.35))
    elseif a.opening and ms < (a.playerStart or 0) then
      front = true
    elseif a.responds and a.replyStart and ms >= a.replyStart and (not a.sealed or not not a.evadeSuccess) then
      front = true
      for _, hit in ipairs(a.ripostes or {}) do
        if ms >= hit.at and (not hit.untilMs or ms < hit.untilMs) then
          front = false
          break
        end
      end
    end
  end
  return front
end

local function orderActors(self, screen, front)
  local hero = screen.nodes.Hero
  if not (self.front ~= front and hero) or not hero.used then
    return
  end
  local index = hero.rect:GetSiblingIndex()
  local to = index
  for _, node in ipairs(self.actorNodes) do
    local at = node.rect:GetSiblingIndex()
    to = front and math.min(to, at) or math.max(to, at)
  end
  if to ~= index then
    hero.rect:SetSiblingIndex(to)
  end
  if self.guardEnd then
    local function beside(node, offset)
      local at = hero.rect:GetSiblingIndex()
      
      node.rect:SetSiblingIndex(at + offset - (at > node.rect:GetSiblingIndex() and 1 or 0))
    end
    
    beside(screen.nodes.HeroGuardBack, 0)
    beside(screen.nodes.HeroGuardFront, 1)
  end
  self.front = front
end

function Playback:restOrder()
  if self.front == nil then
    return
  end
  local p = self.receipt.p
  local pos = self.session.world.state.pos
  orderActors(self, self.session.screen, math.floor(p / 8) > math.floor(pos / 8))
end

function Playback:frame(screen, id, name, ms, p, contacts, ox, oy, aim)
  local x, y = require("UIBSTower/EndgameArena").point(self.session, p)
  if aim and aim.rigid then
    x, y = x + aim.x, y + aim.y
    aim = nil
  end
  return self:frameAt(screen, id, name, ms, x, y, contacts, ox, oy, nil, aim)
end

function Playback.layers(screen)
  Playback.warm(screen, true)
  return setmetatable({
    pages = {},
    nodes = {},
    films = {},
    filmPins = {}
  }, Playback)
end

function Playback:frameAt(screen, id, name, ms, x, y, contacts, ox, oy, span, aim)
  local bank = screen.combatFrames
  local l = self.viewport or screen.layout
  local k = l.size / 576
  local x0, y0, x1, y1 = 0, 0, 576, 576
  if self.viewport then
    x0, y0, x1, y1 = l.left, l.top, l.right, l.bottom
  end
  local row = bank.animations[name]
  if not row or row.film or screen.combatBlends and screen.combatBlends[name] then
    local entry = screen.combatBank and screen.combatBank[name]
    if not entry or ms < 0 or ms >= entry then
      return
    end
    local instance = id .. "/" .. name
    local film = self.films[instance]
    if not film then
      film = self.prepared and self.prepared[name]
      if film then
        self.prepared[name] = nil
      else
        film = openFilm(screen, self.filmPins, name)
      end
      self.films[instance] = film
    end
    local index = math.floor(ms * 60 / 1000)
    if contacts then
      for _, at in ipairs(contacts) do
        if at <= ms then
          index = math.max(index, math.ceil(at * 60 / 1000))
        end
      end
    end
    if index >= film.count then
      return
    end
    film:upload(film.texture, index)
    local flipX = (name == "recipe-lantern-up" or name == "recipe-lantern-down") and 288 < x
    local flipY = (name == "recipe-lantern-left" or name == "recipe-lantern-right") and y < 103 and not self.viewport
    span = span or 1
    local fx, fy = (flipX and -film.x - film.w or film.x) * span, flipY and -film.y - film.h or film.y
    x, y = x + fx + (ox or 0), y + fy + (oy or 0)
    local dx, dy = aim and aim.x or 0, aim and aim.y or 0
    local left, top = math.max(x0, x + math.min(0, dx)), math.max(y0, y + math.min(0, dy))
    local w = math.min(x1, x + film.w * span + math.max(0, dx)) - left
    local h = math.min(y1, y + film.h + math.max(0, dy)) - top
    if 0 < w and 0 < h then
      local sx = flipX and film.w - (left - x + w) / span or (left - x) / span
      local sy = flipY and film.h - (top - y) or top - y
      screen:image(id, film.texture, l.x + left * k, l.y + top * k, w * k, h * k, sx, sy, w / span, flipY and -h or h, flipX, film.premultiplied, aim)
      if aim then
        screen:castPath(id, aim, film, fx, fy, flipX, flipY)
      end
      if film.w == 576 and film.h == 576 and (name:match("^floor%-recipe%-") or name:match("^recipe%-")) then
        screen:filmMargins(id, (left - x0) * k, (top - y0) * k, (x1 - left - w) * k, (y1 - top - h) * k, w * k, h * k)
      end
      self.nodes[id] = self.phase or "image"
      return true
    end
    return
  end
  if ms < 0 or ms >= row.duration then
    return
  end
  local f = row.frames[math.floor(ms * bank.fps / 1000) + 1]
  if type(f) ~= "table" then
    return
  end
  local path = Film.asset("BSTower/art/spell-fx/battle-" .. row.pages[f[1]])
  local texture = screen:sourceTexture(path)
  if not texture then
    return
  end
  self.pages[path] = true
  x, y = x + f[6], y + f[7]
  local left, top = math.max(x0, x), math.max(y0, y)
  local w, h = math.min(x1, x + f[4]) - left, math.min(y1, y + f[5]) - top
  if w <= 0 or h <= 0 then
    return
  end
  screen:image(id, texture, l.x + left * k, l.y + top * k, w * k, h * k, f[2] + left - x, f[3] + top - y, w, h)
  self.nodes[id] = self.phase or "image"
  return true
end

local damageSize, criticalSize = 23, 26

function Playback.warmNumbers(screen)
  if not screen.layout then
    return
  end
  local font = screen.boldFont or screen.font
  if not font then
    return
  end
  local size = screen.layout.size
  if screen.damageFont ~= font or screen.damageScale ~= size then
    screen.damageFont, screen.damageScale, screen.damageWarm = font, size, 0
  end
  if screen.damageWarm >= 2 or not font.RequestCharactersInTexture then
    return
  end
  local em = screen.damageWarm == 0 and damageSize or criticalSize
  local chars = "\226\136\1460123456789" .. screen:text("blockedHit") .. screen:text("critLabel") .. screen:text("openingHit")
  font:RequestCharactersInTexture(chars, math.floor(em * size / 576 + 0.5), screen.boldFont and U.FontStyle.Normal or U.FontStyle.Bold)
  screen.damageWarm = screen.damageWarm + 1
end

function Playback:number(screen, id, label, p, u, tint, lane, critical, rise, anchor)
  if u < 0 or 1 <= u then
    return
  end
  self.numberStyles = self.numberStyles or {}
  local l = anchor and anchor.area or screen.layout
  local k = l.size / 576
  local flight, hop = math.min(1, u / 0.5), clamp((u - 0.5) / 0.27, 0, 1)
  local lift = 4 * flight * (1 - flight) * (critical and 29 or 22) + 4 * hop * (1 - hop) * 6
  local squash, stretch = math.max(0, 1 - math.abs(u - 0.51) / 0.085), math.max(0, 1 - u / 0.16)
  local size = critical and criticalSize or damageSize
  local reduced = (not anchor or not anchor.reduced) and self.session and self.session.params and self.session.params.reducedMotion
  if reduced then
    lift, squash, stretch = 0, 0, 0
  end
  local color = U.Color(tint[1], tint[2], tint[3], reduced and 1 or math.min(1, (1 - u) / 0.2))
  local h = size + 10
  local node, style = screen.nodes[id], self.numberStyles[id]
  if not (style and style.node == node and node.used) or style.label ~= label or style.size ~= size or style.scale ~= k or style.font ~= screen.font then
    screen:label(id, label, 0, 0, 576 * k, h * k, math.floor(size * k + 0.5), true, color, "damage")
    node = screen.nodes[id]
    self.nodes[id] = "number"
    local txt = node.graphic
    txt.horizontalOverflow = U.HorizontalWrapMode.Overflow
    txt.verticalOverflow = U.VerticalWrapMode.Overflow
    local measured = txt.preferredWidth
    if not measured or measured <= 0 then
      measured = require("UIBSTower/Widgets").measure(screen, label, txt.fontSize, "damage", txt.font)
    end
    style = {
      node = node,
      label = label,
      size = size,
      scale = k,
      font = screen.font,
      width = math.max(1, measured / k)
    }
    self.numberStyles[id] = style
    node.rect.sizeDelta = U.Vector2(style.width * k, h * k)
  else
    node.used, node.battlePass = true, screen.battlePass
    if not node.go.activeSelf then
      node.go:SetActive(true)
    end
    node.graphic.color = color
  end
  local w = style.width
  local sx = math.min(1 + 0.16 * squash - 0.07 * stretch, 566 / w)
  local sy = 1 - 0.16 * squash + 0.12 * stretch
  local width = w * sx
  local x, y
  if anchor then
    x, y = anchor.x, anchor.y
  else
    x, y = require("UIBSTower/EndgameArena").point(self.session, p)
  end
  y = y - (rise or 0)
  local edge = y < 72
  local side = edge and (x < 288 and 1 or -1) or lane % 2 == 1 and 1 or -1
  local offset = edge and 26 + width / 2 + lane % 2 * 10 or 17
  x = math.floor(clamp(x + side * (offset + (reduced and 0 or 10 * (1 - (1 - flight) ^ 2))), 5 + width / 2, 571 - width / 2) + 0.5)
  local ascent, descent = size * 0.86 * sy, size * 0.16 * sy
  local baseline = math.floor(clamp((edge and y + 4 or y - 37) - lift, 5 + ascent, 571 - descent) + 0.5)
  node.rect.localScale = U.Vector3(sx, sy, 1)
  node.rect.anchoredPosition = U.Vector2(l.x + (x - width / 2) * k, -l.y - (baseline - (h * 0.5 + size * 0.32) * sy) * k)
end

local function readCatalog()
  Data:combatAudio(true)
  coroutine.yield()
  local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
  local frames = Data.decode(read(ResManager, "BSTower/config/combat-frames.json", nil, false).text, true)
  coroutine.yield()
  local catalog = read(ResManager, "BSTower/config/combat-bank.json", nil, false)
  local bank = catalog and Data.decode(catalog.text, true) or {}
  coroutine.yield()
  local ok, blend = pcall(read, ResManager, "BSTower/config/combat-blends.json", nil, false)
  return frames, bank, ok and blend and Data.decode(blend.text, true) or {}
end

function Playback.warm(screen, required)
  if screen.combatFrames or screen.combatWarmFailed and not required then
    return
  end
  local job = screen.combatLoader or coroutine.create(readCatalog)
  screen.combatLoader = job
  repeat
    local ok, frames, bank, blends = coroutine.resume(job)
    if not ok then
      screen.combatLoader = nil
      screen.combatWarmFailed = true
      if required then
        error(frames)
      end
      return
    end
    if frames then
      screen.combatFrames, screen.combatBank, screen.combatBlends = frames, bank, blends
      screen.combatLoader = nil
      return
    end
  until not required
end

function Playback:catalog(screen)
  if not screen.combatFrames then
    Playback.warm(screen, true)
  end
end

local function castSeat(self, reply)
  if self.receipt.ashSite or type(reply.spirit) == "string" then
    return "ash"
  end
  if self.castSeat then
    return self.castSeat
  end
  local arena = require("UIBSTower/EndgameArena")
  local hx, hy = arena.point(self.session, self.session.world.state.pos)
  local ex, ey = arena.point(self.session, self.receipt.p)
  local dx, dy = hx - ex, hy - ey + arena.rowOffset(self.receipt.enemyType)
  if dx % 36 ~= 0 or dy % 72 ~= 0 then
    return
  end
  self.castSeat = string.format("%s%d%s%d", dx < 0 and "L" or 0 < dx and "R" or "C", math.abs(dx) / 36, dy < 0 and "U" or 0 < dy and "D" or "M", math.abs(dy) / 72)
  return self.castSeat
end

function Playback.warmCommands(session)
  local screen, battle = session.screen, session.battle
  local prep = session.pendingFilms
  if prep then
    if prep.commands == battle and #prep.queue > 0 then
      Playback.warmPending(session)
    end
    return
  end
  if not (Film.prepare and Film.ready and screen.combatFrames) or not screen.combatBank then
    return
  end
  local details = screen.battleDetails
  local foe = session:battleTarget()
  if not (details and details.forecast) or not foe then
    return
  end
  local s = session.world.state
  local queue = {}
  
  local function enqueue(name)
    local row = screen.combatFrames.animations[name]
    if screen.combatBank[name] and (not row or row.film or screen.combatBlends and screen.combatBlends[name]) then
      queue[#queue + 1] = name
    end
  end
  
  local out, corner = direction(session, s.pos, battle.p)
  local vector = castVector(session, battle.p)
  local gun = session.combat.breakGun(s)
  local key = type(gun) == "table" and gun.id and "gunBreak-" .. gun.id .. "-3" or "break-melee-1"
  enqueue(Aim.resolve(screen.combatBank, vector, "weapon-" .. key, out, corner, false))
  enqueue(Aim.resolve(screen.combatBank, vector, "slash", out, corner, false))
  local art = details.forecast.attackArt
  if type(art) == "string" then
    local back, diagonal = direction(session, battle.p, s.pos)
    local seat = castSeat({
      session = session,
      receipt = {
        p = battle.p,
        enemyType = foe.type
      }
    }, {})
    enqueue(directed(screen, "foe-" .. art .. "-" .. details.strikes, back, diagonal, seat))
  end
  session.pendingFilms = {
    commands = battle,
    async = true,
    ready = {},
    pins = {},
    queue = queue
  }
  if 0 < #queue then
    Film.prepare(filmPath(queue[#queue]))
  end
end

local function waveSeat(self, reply)
  if reply.art ~= "greatWave" and reply.art ~= "goatShout" then
    return
  end
  local arena = require("UIBSTower/EndgameArena")
  local hx, hy = arena.point(self.session, self.session.world.state.pos)
  local ex, ey = arena.point(self.session, self.receipt.p)
  local dx = hx - ex
  local side = dx < 0 and "Left" or "Right"
  if hy == ey then
    if math.abs(dx) > 144 then
      return dx < 0 and "left" or "right"
    end
    return (math.abs(dx) < 72 and "inner" or "mid") .. side
  end
  local row = hy > ey and "down" or "up"
  if math.abs(dx) > 72 then
    return row .. side
  end
  return dx < 0 and row or row .. "East"
end

local function lakeTrack(self, screen, reply)
  local r = self.receipt
  if (reply.spirit or r.enemyType) ~= "lakeGod" then
    return
  end
  if not screen.lakeAttacks then
    local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    local file = read(ResManager, "BSTower/config/lake-attacks.json", nil, false)
    screen.lakeAttacks = Data.decode(file.text)
    for key, ms in pairs(screen.lakeAttacks.clips) do
      screen.combatBank[key] = ms
    end
  end
  local place = "ash"
  if not r.ashSite and not reply.spirit then
    local arena = require("UIBSTower/EndgameArena")
    local hx, hy = arena.point(self.session, self.session.world.state.pos)
    local ex, ey = arena.point(self.session, r.p)
    local row = hy > ey and "s" or hy < ey and "n" or math.abs(hx - ex) < 72 and "mid" or ""
    place = row .. (hx < ex and "w" or "e")
  end
  local limit = #reply.contacts > 0 and #reply.contacts or reply.count
  return screen.lakeAttacks.rows[reply.art .. "-" .. reply.count .. "-" .. limit .. "-" .. place]
end

function Playback:ground(screen)
  self:catalog(screen)
  local a, r, s = self.score, self.receipt, self.session.world.state
  local out, outCorner = direction(self.session, s.pos, r.p)
  local back, backCorner = direction(self.session, r.p, s.pos)
  local layers = {}
  
  local function add(key, dir, corner, at, p, contacts, exact, seat, aim)
    local name = exact or directed(screen, "floor-" .. key, dir, corner, seat)
    if not screen.combatBank[name] then
      return
    end
    local id = "BattleGround" .. #layers + 1
    screen:node(id, "RawImage", 0, 0, 0, 0)
    screen.nodes[id].go:SetActive(false)
    self.nodes[id] = "floor"
    layers[#layers + 1] = {
      id,
      name,
      at,
      p,
      contacts,
      aim
    }
  end
  
  if self.echo and self.echo.holy then
    add(nil, nil, nil, self.echo.at, r.p, nil, "floor-" .. self.echo.holy)
  end
  for i, clip in ipairs(a.clips or {}) do
    if clip.groundId ~= false and clip.id ~= "recipe-soulShield" and clip.id ~= "recipe-banner" then
      local name, aim = playerLayer(self, screen, i, clip, out, outCorner, true)
      add(nil, nil, nil, clip.at, clip.anchor == "hero" and s.pos or r.p, clip.contacts, name, nil, aim)
    end
  end
  for _, reply in ipairs(a.replies) do
    local lake = lakeTrack(self, screen, reply)
    if not lake or lake.floor then
      add("foe-" .. reply.art .. "-" .. reply.count, back, backCorner, reply.start, s.pos, nil, lake and lake.floor, castSeat(self, reply))
    end
  end
  
  local function paint()
    if self.session.playback ~= self then
      return
    end
    self.phase = "floor"
    for _, layer in ipairs(layers) do
      if not self:frame(screen, layer[1], layer[2], self.age - layer[3], layer[4], layer[5], nil, nil, layer[6]) then
        local go = screen.nodes[layer[1]].go
        if go.activeSelf then
          go:SetActive(false)
        end
      end
    end
    self.phase = nil
  end
  
  screen.animations[#screen.animations + 1] = paint
  paint()
end

local ink, rim

local function sealPixel(self, screen, id, x, y, w, h, color)
  local layout = screen.layout
  local k = layout.size / 576
  screen:box(id, layout.x + x * k, layout.y + y * k, w * k, h * k, color)
  self.nodes[id] = "image"
end

local function sealDust(self, screen, age, pos, reduced)
  if age < 0 or 550 <= age then
    return
  end
  if not ink then
    ink = U.Color(0.06666666666666667, 0.03137254901960784, 0.06274509803921569, 1)
    rim = U.Color(0.26666666666666666, 0.19607843137254902, 0.3137254901960784, 1)
  end
  local cx, cy = require("UIBSTower/EndgameArena").point(self.session, pos)
  for i = 0, reduced and 9 or 21 do
    local u = (age - i * 59 % 160) / (300 + i * 31 % 91)
    if 0 <= u and u < 1 then
      local side = i % 2 == 1 and 1 or -1
      local dx, dy = 6 + i * 17 % 29, i * 23 % 16
      local size = 0.81 < u and 1 or i % 3 == 0 and 4 or 2
      local x = math.floor(cx + side * (dx + math.sin(i * 2 + u * 5) * (reduced and 1 or 3)) + 0.5)
      local y = math.floor(cy - 49 + dy + (81 - dy) * (0.32 * u + 0.68 * u * u) + 0.5)
      local h = size + (u < 0.8 and i % 4 or 0)
      sealPixel(self, screen, "SealDust" .. i, x, y, size, h, ink)
      if 1 < size then
        sealPixel(self, screen, "SealRim" .. i, x + (side < 0 and size - 1 or 0), y - 1, 1, h - 1, rim)
        if size == 4 then
          sealPixel(self, screen, "SealTip" .. i, x + 1, y + h, 2, 1, ink)
        end
      end
    end
  end
end

function Playback:paint(screen, camera)
  self:catalog(screen)
  local parent = screen.clipParent
  screen.clipParent = camera or parent
  local fixedOrder = screen.fixedOrder
  screen.fixedOrder = true
  screen.battlePass = (screen.battlePass or 0) + 1
  local a, r, t = self.score, self.receipt, self.age
  local s = self.session.world.state
  local out, outCorner = direction(self.session, s.pos, r.p)
  local back, backCorner = direction(self.session, r.p, s.pos)
  local hp, enemyHp = self.hp, self.enemyHp
  for _, contact in ipairs(a.contacts or {}) do
    if t < contact.at then
      break
    end
    if contact.hero then
      hp = math.max(contact.floor or 0, hp - contact.hero)
    end
    if contact.foe then
      enemyHp = math.max(0, enemyHp - contact.foe)
    end
    if contact.detonate then
      enemyHp = 0
    end
  end
  if a.owl then
    hp, enemyHp = OwlOpening.paint(self, screen, a.owl, t, out, back)
  end
  self:paintDissolve(screen)
  if a.deathBody and t >= a.deathBody.at then
    if not self.deathBody then
      self.deathBody = BossDeath.open(screen, a.deathBody.id)
    end
    local x, y = require("UIBSTower/EndgameArena").point(self.session, r.p)
    BossDeath.frame(screen, "BattleDeathBody", self.deathBody, t - a.deathBody.at, x, y, false)
    if screen.nodes.BattleDeathBody then
      self.nodes.BattleDeathBody = "image"
    end
  end
  for i, clip in ipairs(a.clips or {}) do
    if clip.id ~= "recipe-soulShield" and clip.id ~= "recipe-banner" and (not clip["until"] or t < clip["until"]) then
      local name, aim = playerLayer(self, screen, i, clip, out, outCorner, false)
      self:frame(screen, "BattleHit" .. i, name, t - clip.at, clip.anchor == "hero" and s.pos or r.p, clip.contacts, nil, nil, aim)
    end
  end
  local echo = self.echo
  if echo and t >= echo.at then
    local age = t - echo.at
    if echo.dark then
      self:frame(screen, "ThornEcho", echo.dark, age, r.p)
    end
    if echo.holy then
      self:frame(screen, "WheelEcho", echo.holy, age, r.p)
    end
  end
  for i, event in ipairs(a.hits) do
    local h = event.hit
    if valid(h) and not h.soulMiss then
      local damage = h.damage or 0
      local age = t - event.at
      if not a.contacts and 0 <= age then
        enemyHp = math.max(0, enemyHp - damage)
      end
      if 0 <= age and age < 430 and (not h.shot or 0 < damage or i == 1) and (not a.interrupt or 0 < damage or i == #a.hits) then
        local critical = h.critical and 0 < damage
        local value = damage - (h.echoDamage or 0)
        if echo and h.echoDamage and age < 430 then
          local u = age / math.max(1, math.min(430, a.duration - event.at))
          if echo.holy then
            self:number(screen, "WheelEchoValue", screen:format("wheelEchoNumber", {
              damage = echo.lightValue
            }), r.p, u, {
              1,
              0.8549019607843137,
              0.5725490196078431
            }, i, false, 28)
          end
          if echo.dark then
            self:number(screen, "ThornEchoValue", screen:format("darkEchoNumber", {
              name = echo.darkName,
              damage = echo.darkValue
            }), r.p, u, {
              1,
              0.6078431372549019,
              0.6745098039215687
            }, i, false, echo.holy and 56 or 28)
          end
        end
        local label = critical and screen:format("critNumber", {damage = value}) or "\226\136\146" .. value
        if a.interrupt and damage == 0 then
          label = screen:text("breakNumber")
        end
        self:number(screen, "BattleDamage" .. i, label, r.p, age / math.max(1, math.min(430, a.duration - event.at)), critical and {
          1,
          0.6784313725490196,
          0.2235294117647059
        } or h.weak and {
          1,
          0.9098039215686274,
          0.6
        } or {
          1,
          1,
          1
        }, i - 1, critical)
      end
    end
  end
  if self.healAt and not self.healInContacts and t >= self.healAt then
    hp = hp + a.healing
  end
  local contact
  local sampleFrame = math.floor(t * 60 / 1000)
  local sampleMs = sampleFrame * 1000 / 60
  local reduced = (self.session.params or {}).reducedMotion
  local pixels = screen.data.config.strikeFx.recoilPx
  local currentPush, sampledPush = 0, 0
  if a.owl and not a.owl.blocked and t >= a.owl.contact then
    local age = t - a.owl.contact
    if age < 55 then
      contact = a.owl.art
    end
    if age < 150 then
      currentPush = recoil(nil, age, pixels)
    end
    if sampleMs - a.owl.contact < 150 then
      sampledPush = recoil(nil, sampleMs - a.owl.contact, pixels)
    end
  end
  for i, reply in ipairs(a.replies) do
    if self.omen then
      EyeOmen.paint(self.omen, screen, reply, t - reply.start, s.pos)
    end
    local lake = lakeTrack(self, screen, reply)
    local blocked = (reply.contacts[1] or {}).blocked or a.mode == "defend" and not a.playerBroken
    local name = reply.art .. (blocked and "-block" or "") .. "-" .. back
    local key = "foe-" .. reply.art .. "-" .. reply.count
    local seat = castSeat(self, reply)
    local attack = directed(screen, key, back, backCorner, waveSeat(self, reply) or seat)
    local hit = "hit-" .. reply.art .. "-" .. reply.count
    local composite = screen.combatBlends or {}
    local split = attack ~= key .. "-" .. back or composite[attack] or composite[hit .. (blocked and "-block" or "") .. "-" .. back]
    local combined = not lake and screen.combatFrames.animations[name] and not split and not a.evadeSuccess and #reply.contacts == reply.count
    for _, beat in ipairs(reply.contacts) do
      if not beat.blocked and (beat.damage or 0) == 0 or beat.blocked == true ~= ((reply.contacts[1] or {}).blocked == true) then
        combined = false
      end
    end
    if combined then
      self:frame(screen, "BattleCounter" .. i, name, t - reply.start, s.pos)
    else
      self:frame(screen, "BattleCounter" .. i, lake and lake.front or attack, t - reply.start, s.pos)
    end
    local latest
    for _, beat in ipairs(reply.contacts) do
      if t >= beat.at and not a.evadeSuccess then
        latest = beat
        if sampleMs >= beat.at then
          sampledPush = beat.blocked and 0 or recoil(reply.art or a.attackArt, sampleMs - beat.at, pixels)
        end
        if not a.contacts then
          hp = math.max(reply.opening and 0 or a.rescue or 0, hp - (beat.damage or 0))
        end
      end
    end
    if latest then
      contact = not latest.blocked and t - latest.at < 55 and (reply.art or a.attackArt) or nil
      currentPush = latest.blocked and 0 or recoil(reply.art or a.attackArt, t - latest.at, pixels)
      if not combined and (latest.blocked or 0 < (latest.damage or 0)) then
        local guard = latest.blocked or a.mode == "defend" and not a.playerBroken
        local impact = directed(screen, hit .. (guard and "-block" or ""), back, backCorner, seat)
        if lake then
          impact = lake[guard and "block" or "hit"]
        end
        if impact then
          self:frame(screen, "BattleCounterHit" .. i, impact, t - reply.start, s.pos)
        end
      end
      local critical = reply.opening and a.openingCritical or not reply.opening and a.counterCritical
      local label = (reply.opening and screen:text("openingHit") .. " " or "") .. (critical and screen:text("critLabel") .. " " or "") .. (latest.blocked and screen:text("blockedHit") .. " " or "") .. "\226\136\146" .. (latest.damage or 0)
      self:number(screen, "BattleIncoming" .. i, label, s.pos, (t - latest.at) / math.max(1, math.min(380, a.duration - latest.at)), latest.blocked and {
        0.659,
        0.91,
        1
      } or critical and {
        1,
        0.68,
        0.224
      } or {
        1,
        0.616,
        0.663
      }, 1, critical)
    end
  end
  local settings = screen.data.config.heroes[screen.data.config.heroes.active]
  local n = self.poseIndex or 1
  local poses = a.poses or {}
  while poses[n + 1] and sampleFrame >= poses[n + 1][1] do
    n = n + 1
  end
  self.poseIndex = n
  local pose = poses[n]
  local fallbackFlash
  if not pose or not valid(a.foeFlash) then
    local x, y, level = targetPose(self.reaction, a, t, pixels, reduced)
    if not pose then
      local dx, dy = chargePose(a.bossBlood, t, reduced)
      pose = {
        0,
        x + dx,
        y + dy,
        0,
        0
      }
    end
    fallbackFlash = level
  end
  orderActors(self, screen, self:foeInFront(sampleFrame))
  BossDeath.air(screen, self, pose)
  local k = screen.layout.size / 576
  local flash = fallbackFlash or 0
  for _, mark in ipairs(valid(a.foeFlash) and a.foeFlash or {}) do
    if t < mark[1] then
      break
    end
    flash = mark[2]
  end
  for _, node in ipairs(self.actorNodes or {}) do
    local fire = self.fireNodeKind[node]
    if not fire then
      screen:enemyContact(node, flash)
    end
    if fire ~= "floor" then
      node.rect.anchoredPosition = U.Vector2(node.baseX + pose[2] * k, node.baseY - pose[3] * k)
    end
    if fire == "body" and enemyHp <= 0 then
      node.go:SetActive(false)
    end
    if a.hideAt and t >= a.hideAt then
      node.go:SetActive(false)
    end
  end
  local elapsed = self.swingAt and t - self.swingAt or math.huge
  local d = Playback.lunge(settings, elapsed)
  local fallen = a.defeated and not a.songExpires and hp <= 0
  local facing = Board.battleFacing(s.pos, r.p, s.facing)
  local dx, dy = 0, 0
  if r.p ~= s.pos then
    dx, dy = facing[1], facing[2]
  end
  if r.ashSite then
    dx, dy = 1, -0.25
  end
  local pushX, pushY = recoilDelta(self.session, r, reduced and 0 or currentPush, poses[n] and sampledPush or 0)
  local ox, oy = pose[4] + dx * d + pushX, pose[5] + dy * d + pushY
  screen:hero(self.session.world, nil, nil, nil, {
    facing = facing,
    fallen = fallen,
    contact = contact,
    ox = ox,
    oy = oy
  })
  self.reviewX, self.reviewY = ox, oy
  if not fallen then
    screen:spellField(self.session, self)
  end
  if self.guardEnd and not fallen and t < self.guardEnd then
    local alpha = math.min(1, t / 65, (self.guardEnd - t) / 100)
    
    local function layer(id, film)
      local cycle = screen.combatBank[film]
      if not cycle then
        return
      end
      self:frame(screen, id, film, t % cycle, s.pos, nil, ox, oy)
      screen.nodes[id].graphic.color = U.Color(1, 1, 1, alpha)
    end
    
    layer("HeroGuardBack", "hero-guard-back")
    layer("HeroGuardFront", "hero-guard-front")
  end
  if a.sealAt and not fallen then
    sealDust(self, screen, t - a.sealAt, s.pos, reduced)
  end
  screen.clipParent = parent
  if fallen then
    screen:fallenHero("HeroPortrait", screen.layout.left + screen.layout.side / 2, screen.portraitFeet, screen.portraitScale)
  end
  for id, kind in pairs(self.nodes) do
    local node = screen.nodes[id]
    if node and type(kind) == "table" then
      local show = t >= kind.start and t < kind.stop
      if node.go.activeSelf ~= show then
        node.go:SetActive(show)
      end
    elseif node and kind ~= "floor" and node.battlePass ~= screen.battlePass and node.go.activeSelf then
      node.go:SetActive(false)
    end
  end
  screen.fixedOrder = fixedOrder
  self.shownHeroHp = hp
  require("UIBSTower/ExploreHud").health(screen, hp, self.session.world:maxHp())
  if self.shownEnemyHp ~= enemyHp then
    self.shownEnemyHp = enemyHp
    local e = self.session:battleTarget()
    screen:enemyHealth(enemyHp, e.maxHp or self.enemyHp)
    self.session:syncMusic()
  end
end

return Playback
