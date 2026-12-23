local Ink = {}
local U = CS.UnityEngine
local floor, min, max, cos, sin = math.floor, math.min, math.max, math.cos, math.sin

local function hash(i)
  i = (i ~ i >> 16) * 2146121005 & 4294967295
  i = (i ~ i >> 15) * 2221713035 & 4294967295
  return (i ~ i >> 16) / 4294967296
end

local function chars(text)
  local out = {}
  for _, v in utf8.codes((text:gsub("%s+", ""))) do
    if v ~= 12288 and v ~= 160 then
      out[#out + 1] = utf8.char(v)
    end
  end
  return out
end

function Ink.gain(s, key)
  local g = (s.data.config.portSettings or {}).soundGains or s.data.catalog.portDefaults.soundGains
  return g["sixth-visit_" .. key]
end

function Ink.restore(s, prefix, beat)
  local id, index = s.dialogId, s.storyPage
  local cfg = s.data.config.cinematics[id]
  if s.opening.actor == "abyssEye" then
    return
  end
  local start, prev = 0
  for i, row in ipairs(s.data.config.dialogues[id]) do
    local glyphs = chars(s.screen:named(s.data:text(prefix(s.data, id, row) .. "text", row.text)))
    local density = #glyphs <= 4 and 0.57 or 30 <= #glyphs and 1.21 or 1
    local span = floor(cfg.flashMs * density * (0.82 + hash(30 + i) * 0.39) + 0.5)
    if i == index + 1 then
      local following = s.data.config.dialogues[id][i + 1]
      local noise = chars(s.screen:text("trainNoiseGlyphs"))
      if #noise == 0 then
        noise = chars("\226\150\167\226\150\147\226\149\179\195\151")
      end
      if #glyphs == 0 then
        glyphs = noise
      end
      beat("trainFlash", span)
      s.storyBeat.ink = {
        index = index,
        start = start,
        glyphs = glyphs,
        prev = prev or glyphs,
        noise = noise,
        last = not following or following.actor == "abyssEye"
      }
      return
    end
    start = start + span
    if 0 < #glyphs then
      prev = glyphs
    end
  end
end

function Ink.sync(s, voices, hidden)
  local b = s.storyBeat
  local signal = b and b.ink and not s.trainIntro and b.age < min(330, b.span * 0.42)
  local eye = s.opening and s.opening.actor == "abyssEye"
  local key = signal and b.ink.index or eye and "eye" or nil
  if s.inkSound ~= key or hidden or s.sound.muted then
    if voices.signal then
      s.sound:stopVoice(voices.signal)
      voices.signal = nil
    end
    s.inkSound = nil
  end
  if not key or s.inkSound == key or hidden or s.sound.muted then
    return
  end
  s.inkSound = key
  local cfg = s.data.config.cinematics[s.dialogId]
  if eye then
    voices.signal = s.sound:play(cfg.eyeSound, Ink.gain(s, "sixthLineChanged_sound"))
  else
    voices.signal = s.sound:play(cfg.micSound, cfg.micGain, 0.69 + hash(key + 64) * 0.63)
  end
end

function Ink.draw(ui, b)
  local l, part = ui.layout, b.ink
  local w, h, ix = l.width, l.height, part.index
  local q = min(w / 960, h / 510)
  local glyphs, noise = part.glyphs, part.noise
  local dark = ui:box("InkBlackout", 0, 0, w, h, U.Color(0, 0, 0, 1))
  local count = min(184, 104 + #glyphs * 2)
  local focus = 1
  for i = 2, #glyphs do
    if glyphs[i] ~= glyphs[1] then
      focus = min(3, #glyphs)
      break
    end
  end
  local atlas = require("UIBSTower/TrainGlyph").open(ui)
  local native = true
  for _, line in ipairs({
    glyphs,
    noise,
    part.prev
  }) do
    for _, ch in ipairs(line) do
      if not atlas.index[ch] then
        native = false
      end
    end
  end
  local pool = {}
  local center = U.Vector2(0.5, 0.5)
  
  local function stamp(ch, x, y)
    local i = #pool + 1
    local key = (native and "InkStamp" or "InkDynamic") .. i
    if native then
      local tile = atlas.index[ch]
      ui:image(key, atlas.tex, x, y, 80, 80, tile.x, tile.y, 32, 32)
    else
      ui:label(key, ch, x, y, 80, 80, 32, true, U.Color(0, 0, 0, 0))
    end
    local n = ui.nodes[key]
    n.inkGlyph = ch
    n.rect.pivot = center
    pool[i] = n
    return n
  end
  
  local last
  
  local function paint()
    local t = part.start + b.age
    local frame = floor(t * 0.03)
    if last == frame then
      return
    end
    last = frame
    local u = min(1, b.age / b.span)
    local cut = hash(ix * 5 + 173)
    local gate = max(0, min(1, (b.age - 25 - 65 * cut) / 38, (b.span - b.age) / 46))
    local shut = b.span > 420 and u > 0.29 + cut * 0.28 and u < 0.35 + cut * 0.28
    local release = part.last and max(0, (u - 0.89) / 0.11) or 0
    local gain = shut and 0 or 1 - release
    local leak = 0.035 + 0.29 * max(0, sin(t * 0.0058 - 1.4)) ^ 5
    dark.color = U.Color(0.012, 0.008, 0.02, shut and 1 or (1 - leak) * gain)
    local k = 0
    
    local function put(ch, x, y, size, a, flip, r, g, blue, opacity)
      k = k + 1
      local n = pool[k] or stamp(ch, x, y)
      if n.inkGlyph ~= ch then
        if native then
          local tile = atlas.index[ch]
          n.graphic.uvRect = U.Rect(tile.x / 512, 1 - (tile.y + 32) / atlas.h, 0.0625, 32 / atlas.h)
        else
          n.graphic.text = ch
        end
        n.inkGlyph = ch
      end
      n.graphic.color = U.Color(r / 255, g / 255, blue / 255, gain * opacity)
      n.rect.anchoredPosition = U.Vector2(floor(x + 0.5), -floor(y + 0.5))
      local scale = size / (native and 64 or 32)
      n.rect.localScale = U.Vector3(scale * flip, scale, 1)
      n.rect.localEulerAngles = U.Vector3(0, 0, -math.deg(a))
    end
    
    local clock, turn = t * 0.001, floor(t / 115)
    local wind = clock + 0.65 * max(0, clock - 0.7)
    local drift = 0.052 * sin(wind * 2.37)
    for i = 0, count - 1 do
      local seed = i * 109 + 947
      local r, z = hash(seed), hash(seed + 1)
      local phase = r * 6.283
      local travel = (0.24 + 0.39 * z) * wind * (0.36 + 0.64 * z)
      local x = (hash(seed + 2) + drift * (z - 0.48) * 2 + sin(phase + wind * 2) * 0.053 + cos(phase) * travel * h / w) % 1
      local y = (hash(seed + 3) + 0.09 * wind + sin(phase) * travel + cos(phase + wind * 1.7) * 0.061) % 1
      local angle = phase + clock * (hash(seed + 4) > 0.5 and 1 or -1) * (3.84 + z * 7.6)
      local src = i % 5 == 0 and part.prev or glyphs
      local ch = hash(seed + turn * 23) > 0.87 and noise[1 + floor(#noise * hash(seed + turn))] or src[1 + floor(r * #src)]
      local size = (8 + z * z * 25 + (i % 41 == 0 and 55 or 0)) * q
      local pale = i % 9 == 0
      put(ch, x * w, y * h, size, angle, 0.25 + 0.75 * math.abs(cos(phase + clock * (4 + z * 4))), pale and 193 or i % 4 == 0 and 219 or 139, pale and 180 or 12, pale and 172 or 27, (0.14 + 0.51 * z) * (0.39 + 0.61 * gate))
    end
    for j = 0, 2 do
      local seed = ix * 53 + j * 23 + 84
      put(glyphs[1 + (j * 7 + ix) % #glyphs], w * (0.12 + 0.76 * hash(seed + 3) + (0.5 < hash(seed) and 1 or -1) * 0.038 * u), h * (0.02 + 0.96 * hash(seed + 1)), h * (0.47 + 0.71 * hash(seed + 2)), (hash(seed + 4) - 0.5) * 1.5, 0.72, 111, 7, 22, 0.15 * gate)
    end
    local fx, fy = 0.32 + 0.36 * hash(ix * 7 + 430), 0.28 + 0.39 * hash(ix * 11 + 85)
    local dir = hash(ix + 432)
    local tilt = dir < 0.28 and 1.48 or (dir - 0.62) * 1.56
    local burst, pulse = max(0, (u - 0.29) / 0.71) ^ 2, math.exp(-u * 8) * sin(9 * u)
    for i = 0, #glyphs - 1 do
      local seed, front = ix * 137 + i * 41 + 59, i < focus
      local z, pos = hash(seed + 2), i - (focus - 1) * 0.5
      local wave = sin(clock * 4.1 + seed) * 0.012
      local broken = 0.76 < hash(seed + floor(t / 76) * 13)
      local scatter = (front and 0.31 or 0.52) * burst
      local dx = (front and pos * 0.075 * cos(tilt) + (hash(seed + 6) - 0.5) * 0.035 or (hash(seed + 4) - 0.5) * 0.81) + scatter * (hash(seed + 14) - 0.5)
      local dy = (front and pos * 0.15 * sin(tilt) + (z - 0.5) * 0.103 or (hash(seed + 5) - 0.5) * 0.75) + scatter * (hash(seed + 15) - 0.4)
      local x = w * ((front and fx or 0.5) + dx * (1 + pulse * 0.83) + wave + (broken and 0.013 or 0))
      local y = h * ((front and fy or 0.5) + dy * (1 + pulse * 0.53) + wave * 2)
      local size = q * (front and (focus == 1 and 86 + 82 * hash(ix + 19) or 58 + z * 48) or 14 + z * z * (focus == 1 and 94 or 51))
      local angle = front and (hash(seed + 7) - 0.5) * (0.46 + burst * 2.1) or hash(seed + 7) * 6.28 + clock * (hash(seed + 8) - 0.5) * 4.7
      local flip = front and 0.86 or 0.47 + 0.53 * math.abs(sin(seed + clock * 2))
      local alpha = gate * (front and 0.95 or 0.46 + 0.45 * z) * (1 - 0.48 * burst)
      if front then
        put(glyphs[i + 1], x - (broken and 12 or 3) * q, y + 2 * q, size, angle, flip, 102, 4, 17, alpha * 0.84)
      end
      put(glyphs[i + 1], x, y, size, angle, flip, i == 0 and 216 or 0.45 < z and 193 or 150, i == 0 and 201 or 20, i == 0 and 181 or 39, alpha)
    end
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint()
end

function Ink.eye(ui, s, returning)
  local l, p = ui.layout, s.world:floor().exit
  local k = l.size / 576
  local x = max(107, min(469, p % 8 * 72 + 36))
  local y = max(103, min(473, floor(p / 8) * 72 + 36))
  local start = ui.clock or 0
  local layers = {}
  for i, key in ipairs({
    "body-abyssEye",
    "body-abyssEye-face"
  }) do
    local im = ui.bank:lookup("sheet", key)
    local id = "TrainEye" .. i
    for j = 1, #im.pages do
      ui:node(id .. "Page" .. j, "RawImage", 0, 0, 0, 0)
    end
    layers[i] = {
      im = im,
      id = id,
      w = im.w / 48,
      h = im.h / (i == 1 and 1 or 7)
    }
  end
  
  local function paint(clock)
    local age = clock - start
    local open = returning and max(0, 1 - s.storyBeat.age / ui.data.config.cinematics.twentyFirstTrain.vanishMs) or min(1, age / 125)
    local jolt = (1 - open) ^ 2
    for i, v in ipairs(layers) do
      for j = 1, #v.im.pages do
        ui.nodes[v.id .. "Page" .. j].go:SetActive(false)
      end
      if 0 < open then
        local w, h = v.w * (1 + 0.12 * jolt), v.h * max(0.02, 1 - jolt)
        local row = i == 2 and (returning and 6 or min(6, floor(age * 7 / 650))) or 0
        ui:frame(v.id, v.im, floor(clock / 50) % 48 * v.w, row * v.h, v.w, v.h, l.x + (x + sin(age * 0.132) * 14 * jolt - w / 2) * k, l.y + (y - h / 2) * k, w * k, h * k)
      end
    end
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint(start)
end

return Ink
