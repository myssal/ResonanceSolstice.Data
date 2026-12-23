local Map = require("BSTower/Map")
local Sound = require("BSTower/Sound")
local Music = {}
Music.__index = Music
local serial = 0
local quiet = {
  burst = true,
  silence = true,
  station = true,
  watch = true,
  again = true,
  car = true,
  pain = true,
  collapse = true
}
local opening = {
  eyeArrival = true,
  wake = true,
  bloom = true,
  arrival = true,
  assistArrival = true,
  assist = true
}
local ally = {
  allyVerdict = true,
  axe = true,
  allyRend = true
}
local rescued = {
  frenzy = true,
  wait = true,
  hood = true,
  hoodCall = true,
  resume = true
}
local outro = {
  thanks = true,
  names = true,
  ["repeat"] = true,
  white = true
}

local function lastTheme(rules, state, scene, previous)
  local key = scene.lastShot
  local score = rules.mabelAftermath
  local floor = state.floors[state.floor + 1]
  if key == "won" or not key and floor.pendingLast == "won" then
    return previous == rules.bossMusic.ashMabel[1] and previous or "quiet"
  end
  if key == "fall" or key == "dark" then
    return previous == score.track and previous or "quiet"
  end
  if score.cues[key] then
    return score.track
  end
  if quiet[key] then
    return "quiet"
  end
  local tracks = rules.bossMusic.abyssEye
  if ally[key] then
    return floor.rescued and tracks[2] or tracks[1]
  end
  if opening[key] then
    return tracks[1]
  end
  if rescued[key] then
    return tracks[2]
  end
  if outro[key] or floor.pendingLast == "thanks" or floor.farewellDone then
    return floor.rescued and tracks[2] or tracks[1]
  end
  local eye = floor.terminalRoom == "blood" and floor.eyeSeat and floor.grid[floor.eyeSeat + 1]
  if floor.terminalRoom == "blood" and (scene.battle and scene.battle.p == floor.eyeSeat or floor.rescued and eye and eye.type == "abyssEye") then
    return floor.rescued and tracks[2] or tracks[1]
  end
end

local function bossTheme(data, foe, hp)
  if not foe or foe.ashSpirit then
    return
  end
  local tracks = data.catalog.rules.bossMusic[foe.type]
  local monster = data.config.monsters[foe.type]
  if not tracks then
    if foe.guardian or foe.ashTrial or monster and monster.bossMoves then
      return "BS_Battle-Unison"
    end
    return
  end
  if not tracks[2] or foe.type == "abyssEye" then
    return tracks[1]
  end
  local max = foe.maxHp
  if not max or max == 0 then
    max = foe.hp
  end
  local second = false
  if foe.type == "oldKing" then
    second = foe.mirrorsCleared or 0 < (foe.mirrorsLeft or 0) and hp <= math.max(1, math.floor(max / 100))
  elseif foe.type == "oniWarrior" then
    for _, move in ipairs(monster.bossMoves or {}) do
      if move.below and move.below ~= 0 and hp * 100 <= max * move.below then
        second = true
        break
      end
    end
  else
    second = max > hp * 2
  end
  return second and tracks[2] or tracks[1]
end

function Music.choose(data, state, scene, previous)
  local rules = data.catalog.rules
  local theme = lastTheme(rules, state, scene, previous)
  if theme == "quiet" or scene.train or scene.muted or scene.hidden or state.dead then
    return nil
  end
  local pool = data.config.campaign[state.floor + 1].music
  local random = Map.rng((state.seed ~ 4343629) + state.floor * 73513)
  local floorTrack = tostring(pool[math.floor(random() * #pool) + 1])
  local cue = state.floor < rules.trialFloor and rules.storyMusic.cues[scene.cue]
  if cue and not theme then
    local id = not cue.track and cue.boss and rules.bossMusic[cue.boss][1]
    if id then
      return id, floorTrack, true
    end
  end
  local farewell = scene.farewell and rules.bossMusic[scene.farewell]
  if farewell and not theme then
    return farewell[1], floorTrack, true
  end
  local grid = state.floors[state.floor + 1].grid
  local foe
  if scene.battle then
    foe = scene.ashHost or scene.target or grid[scene.battle.p + 1]
  elseif state.rush and state.rush.floor == state.floor then
    foe = grid[state.rush.site + 1]
  end
  local hp = foe and foe.hp
  if foe and foe == scene.target and scene.shownEnemyHp ~= nil then
    hp = scene.shownEnemyHp
  end
  if theme then
    return theme, floorTrack, true
  end
  if scene.battle and (scene.battle.openingDialogue or foe and (foe.portalChallenge == "arriving" or foe.portalChallenge == "arrived")) then
    return floorTrack, floorTrack, false
  end
  theme = bossTheme(data, foe, hp)
  if theme and foe and hp and hp <= 0 then
    for _, track in ipairs(rules.bossMusic[foe.type] or {}) do
      if track == previous then
        return previous, floorTrack, true
      end
    end
  end
  return theme or floorTrack, floorTrack, theme ~= nil
end

function Music:storyCue(session, floor)
  local rules = self.data.catalog.rules
  local state = session.world.state
  if state.floor >= rules.trialFloor or state.dead then
    return
  end
  local beat = session.storyBeat and session.storyBeat.id
  if type(state.pendingKaiserFarewell) == "table" and state.pendingKaiserFarewell.phase == "scene" then
    return "kaiser"
  end
  if type(floor.owlDeparture) == "table" and not session.battle then
    return "owl"
  end
  if beat == "mabelArrival" or beat == "mabelDeparture" or session.fifthCut then
    return "doll"
  end
  local id = session.opening and session.dialogId or beat
  if id == "maryTwentyFive" then
    local rows = self.data.config.dialogues.maryTwentyFive
    for i = 1, math.min(#rows, (session.storyPage or 0) + 1) do
      if rows[i].cue == "reveal" then
        return "reveal"
      end
    end
  end
  return rules.storyMusic.scenes[id]
end

local function newSource(owner, group)
  local src = owner:AddComponent(typeof(CS.UnityEngine.AudioSource))
  src.playOnAwake, src.loop, src.spatialBlend = false, true, 0
  src.priority = 32
  src.outputAudioMixerGroup = group
  return src
end

function Music:finishFade()
  if not self.fade then
    return
  end
  self.source.volume = self.fade.to
  if self.fade.tail then
    self.spare:Stop()
    self.spare.clip = nil
    local id = self.fade.tail
    if id ~= self.track then
      ResManager:UnloadRes(self.paths[id], false, self.gcKey .. ":" .. id)
    end
  end
  self.fade = nil
end

function Music:step(ms)
  if not self.fade and self.loopAt and not self.paused then
    self.checkIn = (self.checkIn or 0) - ms
    if self.checkIn <= 0 then
      local remaining = self.loopAt - self.source.time
      self.checkIn = math.max(100, remaining * 1000 - 500)
      if remaining <= 0 and self.source.isPlaying then
        self.spare = self.spare or newSource(self.owner, self.source.outputAudioMixerGroup)
        self.source, self.spare = self.spare, self.source
        self.source.volume = 0
        self.source.clip = self.spare.clip
        self.source.time = self.data.catalog.rules.storyMusic.inSeconds[self.track] or 0
        local start = Sound.startVoice(self.source)
        self:blend(self.spare.volume, self.track, start)
      end
    end
  end
  local f = self.fade
  if not f then
    return
  end
  if f.waiting then
    local states = CS.UnityEngine.AudioDataLoadState
    local status = self.source.clip.loadState
    if states and status == states.Failed then
      self:finishFade()
      return
    end
    if not ((not states or status ~= states.Loading and status ~= states.Unloaded) and self.source.isPlaying) or f.start and CS.UnityEngine.AudioSettings.dspTime < f.start then
      return
    end
    f.waiting = false
    return
  end
  f.age = f.age + ms
  local k = math.min(1, f.age / f.ms)
  local u = k * k * (3 - 2 * k)
  self.source.volume = f.from + (f.to - f.from) * u
  if f.tail then
    self.spare.volume = f.out * (1 - u)
  end
  if k == 1 then
    self:finishFade()
  end
end

function Music:blend(to, tail, start)
  local settings = self.data.catalog.rules.storyMusic
  local f = self.fade
  if not tail and math.abs((f and f.to or self.source.volume) - to) < 1.0E-5 then
    return
  end
  local waiting = tail ~= nil or f and f.waiting
  tail = tail or f and f.tail
  self.fade = {
    from = self.source.volume,
    to = to,
    tail = tail,
    out = tail and self.spare.volume,
    waiting = waiting,
    start = start or f and f.start,
    ms = tail and settings.crossMs or settings.levelMs,
    age = 0
  }
end

function Music.open(data, owner)
  local rules = data.catalog.rules
  local dir = assert(rules.musicProjectDir:match("^Assets/GameRes/Res/(.+/)$"))
  local story = rules.mabelAftermath.track
  local paths = {
    [story] = dir .. story
  }
  for _, cue in pairs(rules.storyMusic.cues) do
    if cue.track then
      paths[cue.track] = dir .. cue.track
    end
  end
  for _, id in ipairs(rules.musicTracks) do
    paths[tostring(id)] = dir .. "Bs_Dungeon_" .. id
  end
  for _, tracks in pairs(rules.bossMusic) do
    for _, id in ipairs(tracks) do
      paths[id] = dir .. id
    end
  end
  local missing = {}
  local app = CS.UnityEngine.Application
  if app and app.isEditor then
    for id, path in pairs(paths) do
      if not CS.System.IO.File.Exists(app.dataPath .. "/GameRes/Res/" .. path .. ".mp3") then
        missing[id] = true
      end
    end
  end
  local source = newSource(owner, Sound.bus("Music"))
  source.volume = (data.config.portSettings or {}).musicVolume or data.catalog.portDefaults.musicVolume
  serial = serial + 1
  return setmetatable({
    data = data,
    paths = paths,
    missing = missing,
    owner = owner,
    source = source,
    volume = source.volume,
    gcKey = "#BSTowerMusic" .. serial
  }, Music)
end

local function importGain(id, clip)
  if id == "BS_Carol_of_the_Bells" and clip and clip.frequency == 44100 and math.abs(clip.length - 169.84816) < 0.001 then
    return 1.1494762434198347
  end
  return 1
end

function Music:tryLoad(track)
  local path = self.paths[track]
  local reason = "unregistered track"
  if path then
    local key = self.gcKey .. ":" .. track
    local getClip = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(CS.UnityEngine.AudioClip))
    local ok, clip = pcall(getClip, ResManager, path, key)
    if ok and clip then
      return clip
    end
    ResManager:UnloadRes(path, false, key)
    reason = ok and "missing clip" or tostring(clip)
  end
  self.missing[track] = true
  CS.UnityEngine.Debug.LogWarning("[BSTower] Skipping BGM " .. (path or track) .. " (" .. reason .. ")")
end

function Music:sync(state, scene)
  if not scene.hidden and not self.hostChecked then
    self.hostChecked = true
    self.previous = SoundManager:GetBgmSource()
    if self.previous and self.previous.isPlaying then
      self.resumeClip = self.previous.clip
      SoundManager:PauseBGM(true)
    end
  end
  local track, floorTrack, isTheme
  if state then
    track, floorTrack, isTheme = Music.choose(self.data, state, scene, self.track)
  elseif not scene.hidden and not scene.muted then
    local pool = self.data.config.campaign[1].music
    if #pool == 1 then
      track = tostring(pool[1])
    end
  end
  if self.missing[track] then
    track = nil
  end
  local clip
  if track and track ~= self.track then
    self:finishFade()
    clip = self:tryLoad(track)
    if not clip then
      track = nil
    end
  end
  local cfg = self.data.catalog.rules
  local early = not state or state.floor < cfg.trialFloor
  self.loopAt = early and track and cfg.storyMusic.loopAt[track] or nil
  local cue = early and cfg.storyMusic.cues[scene.cue]
  local level = self.volume * (cue and cue.gain or 1)
  if scene.cue == "kaiser" then
    level = self.volume * self.data.config.cinematics.kaiserFarewell.musicGain
  end
  if not track or not early then
    self:finishFade()
  end
  if not track then
    if self.track and not self.paused then
      self.source:Pause()
      self.paused = true
    end
    return
  end
  if track == self.track then
    level = level * (self.trackGain or 1)
    if early then
      if self.paused or scene.cue == "kaiser" or scene.returning then
        self:finishFade()
        self.source.volume = scene.returning and 0 or level
      else
        self:blend(level)
      end
    end
    if self.paused then
      self.source:UnPause()
      self.paused = false
    end
    return
  end
  self.trackGain = importGain(track, clip)
  level = level * self.trackGain
  if isTheme and self.track == floorTrack then
    self.bookmark = {
      state = state,
      floor = state.floor,
      track = floorTrack,
      time = self.source.time
    }
  end
  local old = self.track
  local overlap = early and old and not self.paused and not scene.returning and self.source.isPlaying
  if overlap then
    self.spare = self.spare or newSource(self.owner, self.source.outputAudioMixerGroup)
    self.source, self.spare = self.spare, self.source
    self.source.volume = 0
  else
    self.source:Stop()
    self.source.volume = scene.returning and 0 or level
  end
  self.source.clip = clip
  self.track, self.paused = track, false
  self.checkIn = 0
  local start = early and cfg.storyMusic.inSeconds[track] or 0
  if not isTheme then
    local mark = self.bookmark
    if state and mark and (mark.state == state or state.accountRun and mark.state.accountRun == state.accountRun) and mark.floor == state.floor and mark.track == track then
      start = mark.time
    end
    self.bookmark = nil
  end
  self.source.time = start
  local scheduled = Sound.startVoice(self.source)
  if overlap then
    self:blend(level, old, scheduled)
  elseif old then
    ResManager:UnloadRes(self.paths[old], false, self.gcKey .. ":" .. old)
  end
end

function Music:close()
  if not self.source then
    return
  end
  self:finishFade()
  if self.spare then
    CS.UnityEngine.Object.Destroy(self.spare)
    self.spare = nil
  end
  self.source:Stop()
  self.source.clip = nil
  CS.UnityEngine.Object.Destroy(self.source)
  if self.track then
    ResManager:UnloadRes(self.paths[self.track], false, self.gcKey .. ":" .. self.track)
  end
  if self.resumeClip and SoundManager:GetBgmSource() == self.previous and self.previous.clip == self.resumeClip then
    SoundManager:PauseBGM(false)
  end
  self.source, self.previous, self.resumeClip, self.bookmark = nil, nil, nil, nil
  self.loopAt = nil
end

return Music
