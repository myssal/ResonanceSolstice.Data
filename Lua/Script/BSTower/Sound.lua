local Sound = {}
Sound.__index = Sound
local U = CS.UnityEngine
local levels = require("BSTower/AudioLevels")
local nextOwner = 0
local orbCue = {
  ice = "OrbIce",
  fire = "OrbFire",
  lightning = "OrbLightning",
  light = "OrbLight",
  dark = "OrbDark"
}
local supplyCue = {
  mysteryMeat = "Potion",
  outsiderSoul = "Soul",
  brassKey = "Key",
  starOrbBox = "Case",
  tonic = "Potion",
  largeTonic = "Potion",
  wine = "Potion",
  goldenMead = "Potion",
  rabbitWatch = "Watch"
}
local itemCue = {
  currency = "Soul",
  soulFragment = "Fragment",
  key = "Key",
  candy = "Key",
  potion = "Heal",
  book = "Book",
  orbCase = "Case",
  gear = "Gear"
}

function Sound.pickupCue(item)
  if item.kind == "gem" then
    return item.color == "yellow" and "Yellow" or item.color == "red" and "Red" or "Blue"
  end
  if item.kind == "orb" then
    return orbCue[item.element]
  end
  if item.kind == "supply" then
    return supplyCue[item.id]
  end
  return itemCue[item.kind]
end

function Sound.bus(name)
  if previewSessionPath and previewBridgePath then
    return nil
  end
  local mixer = assert(SoundManager:GetAudioMixer("AudioMixer/MixOut"))
  local groups = mixer:FindMatchingGroups(name)
  for i = 0, groups.Length - 1 do
    if groups[i].name == name then
      return groups[i]
    end
  end
  assert(groups.Length == 1, "Missing BSTower audio bus: " .. name)
  return groups[0]
end

function Sound.open(data, owner)
  local get = xlua.get_generic_method(CS.ResManager, "GetRes")
  local index = get(typeof(U.TextAsset))(ResManager, "BSTower/config/audio-index.json", nil, false)
  nextOwner = nextOwner + 1
  return setmetatable({
    owner = owner,
    index = data.decode(index.text),
    get = get,
    group = Sound.bus("Sound"),
    defaults = data.catalog.portDefaults,
    settings = data.config.portSettings or {},
    pins = {},
    voices = {},
    variants = {},
    idle = {},
    prefix = "#BSTowerSound" .. nextOwner .. ":"
  }, Sound)
end

local function clipFor(self, row)
  local kind, path = row[1], row[2]
  local pin = self.pins[path]
  if not pin then
    local key = self.prefix .. path
    local clip
    if kind == "mp3" then
      clip = self.get(typeof(U.AudioClip))(ResManager, path, key)
    else
      local prefab = self.get(typeof(U.GameObject))(ResManager, path, key)
      local source = prefab and prefab:GetComponent(typeof(U.AudioSource))
      clip = source and source.clip
    end
    if not clip then
      ResManager:UnloadRes(path, kind == "prefab", key)
      error("Missing BSTower AudioClip: " .. path)
    end
    pin = {
      clip = clip,
      path = path,
      key = key,
      count = 0,
      isPrefab = kind == "prefab"
    }
    self.pins[path] = pin
  end
  pin.count = pin.count + 1
  return pin
end

local function unpin(self, pin)
  pin.count = pin.count - 1
  if pin.count == 0 then
    self.pins[pin.path] = nil
    ResManager:UnloadRes(pin.path, pin.isPrefab, pin.key)
  end
end

function Sound:prepareCue(id, held)
  local row = self.index[id]
  if not (row and self.owner) or self.muted or held[row[2]] then
    return
  end
  local pin = clipFor(self, row)
  held[pin.path] = pin
  local clip = pin.clip
  if clip.loadInBackground and clip.loadState == U.AudioDataLoadState.Unloaded then
    clip:LoadAudioData()
  end
end

function Sound:releaseCues(held)
  for _, pin in pairs(held) do
    unpin(self, pin)
  end
end

local function release(self, i)
  local v = table.remove(self.voices, i)
  v.released = true
  v.source:Stop()
  v.source.clip = nil
  v.source.loop = false
  self.idle[#self.idle + 1] = v.source
  unpin(self, v.pin)
end

function Sound:update()
  for i = #self.voices, 1, -1 do
    local v = self.voices[i]
    if not v.paused and not v.source.isPlaying then
      local state = v.pin.clip.loadState
      if state == nil or state ~= U.AudioDataLoadState.Loading then
        release(self, i)
      end
    end
  end
end

function Sound.startVoice(source)
  local audio = U.AudioSettings
  if audio and audio.outputSampleRate > 0 and source.PlayScheduled then
    local frames = audio.GetDSPBufferSize()
    local start = audio.dspTime + 2 * frames / audio.outputSampleRate
    source:PlayScheduled(start)
    return start
  else
    source:Play()
  end
end

local function syncPause(self, v)
  if self.suspended or v.held then
    if not v.paused and (v.source.isPlaying or v.ambient or U.AudioDataLoadState and v.pin.clip.loadState == U.AudioDataLoadState.Loading) then
      v.source:Pause()
      v.paused = true
    end
  elseif v.paused then
    if v.deferred then
      v.deferred = nil
      Sound.startVoice(v.source)
    else
      v.source:UnPause()
    end
    v.paused = false
  end
end

function Sound:setSuspended(value)
  if self.suspended == value then
    return
  end
  self.suspended = value
  for _, v in ipairs(self.voices) do
    syncPause(self, v)
  end
end

local function gainFactor(id, clip, rate)
  local scale = clip.channels == 1 and math.sqrt(2) or 1
  local row = levels[id]
  if row and row.rate == clip.frequency and (rate or 1) == 1 and U.AudioSettings then
    scale = scale * (row[U.AudioSettings.outputSampleRate] or 1)
  end
  return scale
end

function Sound.setGain(voice, level)
  if voice and not voice.released then
    voice.source.volume = math.min(1, level * (voice.scale or 1))
  end
end

function Sound:play(id, volume, rate, restart, loop)
  local row = self.index[id]
  if not (not self.muted and self.owner) or not row then
    return
  end
  local pin = clipFor(self, row)
  if restart then
    self:stop(id)
  end
  local source = table.remove(self.idle) or self.owner:AddComponent(typeof(U.AudioSource))
  source.playOnAwake, source.loop, source.spatialBlend = false, loop == true, 0
  source.outputAudioMixerGroup = self.group
  local level = volume or self.settings.baseSoundVolume or self.defaults.baseSoundVolume
  source.pitch = rate or 1
  source.clip = pin.clip
  local v = {
    source = source,
    id = id,
    pin = pin,
    scale = gainFactor(id, pin.clip, rate)
  }
  Sound.setGain(v, level)
  if self.suspended then
    v.paused, v.deferred = true, true
  else
    Sound.startVoice(source)
  end
  self.voices[#self.voices + 1] = v
  return v
end

function Sound:ui(id, volume, rate)
  return self:play(id, volume or self.settings.uiSoundVolume or self.defaults.uiSoundVolume, rate, true)
end

function Sound:pickup(cue, gain, volumePercent)
  if type(cue) == "table" then
    cue = Sound.pickupCue(cue)
  end
  if not (not self.muted and cue) or volumePercent == 0 then
    return
  end
  local variant = self.variants[cue] or 0
  self.variants[cue] = 1 - variant
  local oldest, count = nil, 0
  for i, v in ipairs(self.voices) do
    if v.pickup then
      oldest = oldest or i
      count = count + 1
    end
  end
  if 3 <= count then
    release(self, oldest)
  end
  local v = self:play("pickup" .. cue .. variant, (gain or 1) * (volumePercent or 100) / 100)
  if v then
    v.pickup = true
  end
  return v
end

function Sound:stop(id)
  for i = #self.voices, 1, -1 do
    if not id or self.voices[i].id == id then
      release(self, i)
    end
  end
end

function Sound:stopVoice(voice)
  for i, v in ipairs(self.voices) do
    if v == voice then
      release(self, i)
      return
    end
  end
end

function Sound:pauseVoice(voice, paused)
  if not voice then
    return
  end
  for _, v in ipairs(self.voices) do
    if v == voice then
      v.held = paused
      syncPause(self, v)
      return
    end
  end
end

function Sound:ambient(voice, id, active, gain, hidden)
  if voice and voice.released then
    voice = nil
  end
  if not active then
    if voice then
      self:stopVoice(voice)
    end
    return nil
  end
  if voice then
    Sound.setGain(voice, gain)
    self:pauseVoice(voice, self.muted or hidden)
  elseif not self.muted and not hidden then
    voice = self:play(id, gain, 1, false, true)
    if voice then
      voice.ambient = true
    end
  end
  return voice
end

function Sound:setMuted(muted)
  self.muted = muted
  if muted then
    for i = #self.voices, 1, -1 do
      local voice = self.voices[i]
      if voice.ambient then
        self:pauseVoice(voice, true)
      else
        release(self, i)
      end
    end
  end
end

function Sound:close()
  self:stop()
  for _, source in ipairs(self.idle) do
    U.Object.Destroy(source)
  end
  self.owner, self.idle = nil, {}
end

return Sound
