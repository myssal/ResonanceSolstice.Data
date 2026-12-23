local U = CS.UnityEngine
local Film = require("UIBSTower/CombatFilm")
local Pain = {}

local function round(x)
  return math.floor(x + 0.5)
end

local matPath = "BSTower/art/scene-fx/EndPainRupture"

local function hash(s)
  local n = 2166136261
  for i = 1, #s do
    n = (n ~ string.byte(s, i)) * 16777619 & 4294967295
  end
  return string.format("%08x", n)
end

local function fragments(text)
  local chars = {}
  for _, code in utf8.codes(text) do
    chars[#chars + 1] = utf8.char(code)
  end
  local count = 4
  for n = 1, math.min(6, math.floor(#chars / 2)) do
    local same = true
    for i = n + 1, #chars do
      if chars[i] ~= chars[(i - 1) % n + 1] then
        same = false
        break
      end
    end
    if same then
      count = n
      break
    end
  end
  local out = {}
  for i = 1, #chars, count do
    out[#out + 1] = table.concat(chars, "", i, math.min(i + count - 1, #chars))
  end
  return out
end

local colors = {}

local function color(css)
  if not colors[css] then
    colors[css] = U.Color(tonumber(css:sub(2, 3), 16) / 255, tonumber(css:sub(4, 5), 16) / 255, tonumber(css:sub(6, 7), 16) / 255, 1)
  end
  return colors[css]
end

local function resource(t)
  return xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(t))
end

local function rupture(screen, meta, art)
  local l = screen.layout
  if not screen.ruptureFx then
    local film = assert(Film.openPath(meta.map, screen.key), meta.map)
    film.texture = U.Texture2D(film.w, film.h, U.TextureFormat.RGBA32, false, true)
    film.texture.wrapMode = U.TextureWrapMode.Clamp
    film.texture.filterMode = U.FilterMode.Point
    local mat = U.Material(resource(U.Material)(ResManager, matPath, screen.key, false))
    local left = screen:sourceTexture(art.pages[1][5])
    mat:SetTexture("_LeftCG", left)
    mat:SetTexture("_RightCG", art.pages[2] and screen:sourceTexture(art.pages[2][5]) or left)
    mat:SetVector("_Grid", U.Vector4(meta.grid[1], meta.grid[2], 0, 0))
    screen.ruptureFx = {
      film = film,
      mat = mat,
      path = meta.map
    }
  end
  local fx = screen.ruptureFx
  fx.used = screen.bossDraw
  local scale = math.min(l.width / art.w, l.height / art.h) * 1.13
  local dw, dh = math.ceil(art.w * scale), math.ceil(art.h * scale)
  local density = math.min(2, screen.height / 540)
  local detail = math.max(1, math.ceil(math.min(art.w, art.w * scale / l.height * 540 * density) / meta.grid[1]))
  local edge = art.pages[2] and art.pages[2][1] or art.w
  fx.mat:SetVector("_Source", U.Vector4(art.w, art.h, edge, detail))
  return function(age)
    local film = fx.film
    film:upload(film.texture, math.min(film.count - 1, math.floor(age * 0.03 + 1.0E-7)))
    screen:image("LastRupture", film.texture, round((l.width - dw) / 2), round((l.height - dh) / 2), dw, dh)
    screen.nodes.LastRupture.graphic.material = fx.mat
  end
end

function Pain.release(screen, all)
  local fx = screen.ruptureFx
  if fx and (all or fx.used ~= screen.bossDraw) then
    local node = screen.nodes.LastRupture
    if node then
      node.graphic.material = nil
      node.graphic.texture = nil
    end
    fx.film:closeReader()
    U.Object.Destroy(fx.mat)
    U.Object.Destroy(fx.film.texture)
    ResManager:UnloadRes(fx.path, false, screen.key)
    ResManager:UnloadRes(matPath, false, screen.key)
    screen.ruptureFx = nil
  end
end

function Pain.draw(screen, session, key)
  local l = screen.layout
  local art = assert(screen.bank:lookup("image", "lastPainArt"))
  if not screen.painMeta then
    screen.painMeta = screen.data.decode(resource(U.TextAsset)(ResManager, "BSTower/config/end-pain.json", nil, false).text)
  end
  local meta = screen.painMeta
  screen:box("LastFilmBack", 0, 0, l.width, l.height, color("#05030a"))
  if key == "collapse" then
    local step = rupture(screen, meta, art)
    
    local function paint()
      step(session.storyBeat.age)
    end
    
    paint()
    screen.animations[#screen.animations + 1] = paint
    return
  end
  local phrases, ids = {}, {}
  for i = 1, 3 do
    local row = session.data.config.dialogues.lastSteps[8 + i]
    phrases[i] = session.data:text("cfg.dialogues.lastSteps." .. row.textId .. ".text", row.text)
    ids[i] = hash(phrases[i])
  end
  local words = fragments(phrases[2])
  local sans = require("UIBSTower/TrainGlyph").style(screen) == "sans"
  
  local function inkTexture(entry)
    local path = sans and entry.sansPath or entry.path
    return screen:sourceTexture(path)
  end
  
  local old, scale = {}, l.height / 540
  
  local function track(key)
    old[#old + 1] = key
  end
  
  local function marks(t)
    if #words == 0 then
      return
    end
    local cut = t < 191 and 1 or t < 427 and 2 or t < 606 and 3 or 4
    local kick = math.exp(-(t - ({
      0,
      191,
      427,
      606
    })[cut]) / 62)
    local fit = math.min(scale, l.width / 740)
    for i, m in ipairs(meta.placements[cut]) do
      local word = words[(i - 1) % #words + 1]
      local mask = meta.masks[hash(word)]
      local wave = math.sin(t * 0.014 + m[6])
      local size = m[3] * fit * (1 + kick * (m[7] and 0.23 or 0.12) + wave * 0.025)
      local angle = m[4] + wave * 0.038 + kick * math.cos(m[6]) * 0.14
      local x, y = round(l.width * m[1] + fit * (wave * 2 + kick * math.sin(m[6]) * 8)), round(l.height * m[2] + fit * wave * 2)
      local width = size * 0.94 * ((utf8.len(word) or 1) - 1 + 1.2307692307692308)
      local height = round(size * 1.21)
      
      local function ink(suffix, dx, dy, tint)
        local id = "LastInk" .. suffix .. i
        local px, py = x + dx * math.cos(angle) - dy * math.sin(angle), y + dx * math.sin(angle) + dy * math.cos(angle)
        if mask then
          screen:image(id, inkTexture(mask), px, py, width, height)
        else
          id = id .. "Text"
          screen:label(id, word, px, py, width * 1.2, height * 1.2, math.max(1, round(size)), true, tint)
        end
        local n = screen.nodes[id]
        n.rect.pivot = U.Vector2(0.5, 0.5)
        n.rect.localEulerAngles = U.Vector3(0, 0, -math.deg(angle))
        n.graphic.color = tint
        track(id)
      end
      
      if m[7] then
        ink("Echo", (2 + round(kick * 6)) * fit, 3 * fit, color("#640e27"))
      end
      ink("Face", 0, 0, color(m[5]))
    end
  end
  
  local function caption(j, age)
    local m = meta.captions[ids[j]]
    if not m then
      screen:label("LastPainText", phrases[j], 0, l.height * 0.63, l.width, l.height * 0.14, round(32 * scale), true)
      track("LastPainText")
      return
    end
    local frame = math.min(m.frames - 1, math.floor(age * 0.03 + 1.0E-7))
    local dw, dh = m.w * 0.98 * l.height / 576, m.h * 0.98 * l.height / 576
    screen:image("LastPainCaption", inkTexture(m), (l.width - dw) / 2, 378 * scale - dh / 2, dw, dh, frame % m.cols * m.w, math.floor(frame / m.cols) * m.h, m.w, m.h)
    track("LastPainCaption")
  end
  
  local prior = -1
  
  local function paint()
    local t = session.storyBeat.age
    local frame = math.floor(t * 0.03 + 1.0E-7)
    if prior == frame then
      return
    end
    prior = frame
    for _, id in ipairs(old) do
      screen.nodes[id].go:SetActive(false)
    end
    old = {}
    local j = t < 640 and 1 or t < 1410 and 2 or 3
    if j == 3 or t < (j == 1 and 235 or 901) then
      local fit = math.min(l.width / art.w, l.height / art.h) * ({
        1.06,
        1.48,
        1.13
      })[j]
      local dw, dh = art.w * fit, art.h * fit
      screen:frame("LastPainArt", art, 0, 0, art.w, art.h, (l.width - dw) / 2, l.height * (j == 2 and 0.62 or 0.5) - dh / 2, dw, dh)
      for i = 1, #art.pages do
        track("LastPainArtPage" .. i)
      end
    end
    if j == 2 then
      marks(t - 640)
    else
      caption(j, t - (j == 3 and 1410 or 0))
    end
    local sounds = session.painSounds or {}
    session.painSounds = sounds
    if 640 <= t and not sounds[1] then
      sounds[1] = true
      session.sound:play("fxSleepRend1", 0.48)
    end
    if 1410 <= t and not sounds[2] then
      sounds[2] = true
      session.sound:play("fxSleepRend3", 0.48)
    end
  end
  
  paint()
  screen.animations[#screen.animations + 1] = paint
end

return Pain
