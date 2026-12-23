local U = CS.UnityEngine
local BoardFilm = require("UIBSTower/BoardFilm")
local Film = require("UIBSTower/CombatFilm")
local Loot = require("UIBSTower/KaiserLoot")
local Kaiser = {}
local root = "BSTower/art/scene-fx/kf-"
local matPath = "BSTower/art/scene-fx/KaiserWave"
local lightPath = "BSTower/art/scene-fx/KaiserLight"
local plates = {
  {"KaiserBody", "back"},
  {
    "KaiserCoreInk",
    "spray-core-ink"
  },
  {
    "KaiserCoreLight",
    "spray-core-light",
    true
  },
  {
    "KaiserWingInk",
    "spray-wing-ink"
  },
  {
    "KaiserWingLight",
    "spray-wing-light",
    true
  },
  {
    "KaiserFront",
    "spray-rest"
  },
  {"KaiserFan", "fan"},
  {"KaiserRain", "blood-rain"},
  {
    "KaiserGlintInk",
    "glint-ink"
  },
  {
    "KaiserGlintLight",
    "glint-light",
    true
  },
  {
    "KaiserPuppet",
    "guard"
  }
}

local function clamp(n)
  return math.min(1, math.max(0, n))
end

local function round(x)
  return math.floor(x + 0.5)
end

local function read(kind, path, ui)
  return xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(kind))(ResManager, path, ui.key, false)
end

local function hide(ui, id)
  local n = ui.nodes[id]
  if n and n.go.activeSelf then
    n.go:SetActive(false)
  end
end

function Kaiser.prepare(ui, session)
  local cue = session.kaiserFarewell
  local fx = ui.kaiserFx
  if fx and fx.cue == cue then
    return fx
  end
  if fx then
    Kaiser.release(ui)
  end
  fx = {
    cue = cue,
    films = {},
    drops = {},
    order = {},
    settings = session.data.config.cinematics.kaiserFarewell
  }
  ui.kaiserFx = fx
  local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
  fx.clips = ui.data.decode(get(ResManager, "BSTower/config/kaiser-farewell.json", nil, false).text).clips
  fx.back = ui:newBoardLayer("KaiserRupture")
  fx.guard = ui:newBoardLayer("KaiserGuard")
  for _, p in ipairs(cue.dropSeats or {}) do
    fx.drops[p] = ui:newBoardLayer("KaiserLoot" .. p)
  end
  local dx, dy = cue.hero % 8 - cue.p % 8, math.floor(cue.hero / 8) - math.floor(cue.p / 8)
  fx.heroSeat = 27 + dy * 8 + dx
  if not fx.clips["guard-" .. fx.heroSeat] then
    local distance = math.huge
    for name in pairs(fx.clips) do
      local p = tonumber(name:match("^guard%-(%d+)$"))
      if p and fx.clips["fan-" .. p] then
        local r = (p % 8 - 3 - dx) ^ 2 + (math.floor(p / 8) - 3 - dy) ^ 2
        if distance > r or r == distance and p < fx.heroSeat then
          distance, fx.heroSeat = r, p
        end
      end
    end
  end
  fx.guardX = (dx - (fx.heroSeat % 8 - 3)) * 72
  fx.guardY = (dy - (math.floor(fx.heroSeat / 8) - 3)) * 72
  return fx
end

local function clip(ui, fx, id, key, age, x, y)
  local bounds = fx.clips[key]
  local frame = math.floor(age * 0.06 + 1.0E-7)
  if not bounds or frame < bounds[1] or frame >= bounds[2] then
    hide(ui, id)
    return
  end
  BoardFilm.draw(ui, fx.films, id, root .. key .. ".bytes", (frame - bounds[1] + 0.01) / 0.06, x, y, 1)
end

local function guardFeet(fx, heroX, heroY, coreX, coreY)
  local cfg, age = fx.settings, fx.cue.age
  local hit = cfg.burstMs + cfg.bloodTravelMs
  local recall = hit + cfg.guardHoldMs
  if age < hit - cfg.landLeadMs - cfg.dropMs or age >= recall + cfg.recallMs then
    return math.huge
  end
  local dx, dy = coreX - heroX, coreY - heroY + 9
  local y = heroY - 9 + dy / math.max(1.0E-4, math.sqrt(dx * dx + dy * dy)) * cfg.guardPx
  local u = clamp((age - recall) / cfg.recallMs)
  return y + 22 + (heroY + 24 - y - 22) * u * u * (3 - 2 * u)
end

local function order(ui, session, fx, hx, hy, cx, cy)
  local group = ui.boardLayers
  local order = {
    group.ground,
    group.shadow
  }
  local behind, front = {}, {}
  local k = ui.layout.size / 576
  local wall = guardFeet(fx, hx, hy, cx, cy)
  for p, layer in pairs(fx.drops) do
    local dx, dy, gx, gy = Loot.pose(session, p)
    local visible = dx ~= false
    layer.gameObject:SetActive(visible)
    local shadow = ui.nodes["BoardShadow" .. p]
    if shadow then
      shadow.go:SetActive(visible)
      if visible then
        shadow.rect.anchoredPosition = U.Vector2(shadow.baseX + (gx or 0) * k, shadow.baseY - (gy or 0) * k)
      end
    end
    if visible then
      layer.anchoredPosition = U.Vector2((type(dx) == "number" and dx or 0) * k, -(dy or 0) * k)
      local feet = math.floor(p / 8) * 72 + 70 + (gy or 0)
      local pile = feet < hy + 34 and behind or front
      pile[#pile + 1] = {
        p = p,
        layer = layer,
        feet = feet
      }
    end
  end
  
  local function increasing(a, b)
    return a.feet < b.feet or a.feet == b.feet and a.p < b.p
  end
  
  table.sort(behind, increasing)
  table.sort(front, increasing)
  local row = 0
  while row < 8 and row * 72 + 70 <= hy + 34 do
    order[#order + 1] = group.rows[row]
    row = row + 1
  end
  order[#order + 1] = fx.back
  local i = 1
  while behind[i] and wall >= behind[i].feet do
    order[#order + 1] = behind[i].layer
    i = i + 1
  end
  order[#order + 1] = fx.guard
  for j = i, #behind do
    order[#order + 1] = behind[j].layer
  end
  order[#order + 1] = group.hero
  i = 1
  while row < 8 do
    while front[i] and front[i].feet < row * 72 + 70 do
      order[#order + 1] = front[i].layer
      i = i + 1
    end
    order[#order + 1] = group.rows[row]
    row = row + 1
  end
  for j = i, #front do
    order[#order + 1] = front[j].layer
  end
  local same = #order == #fx.order
  if same then
    for j, v in ipairs(order) do
      if v ~= fx.order[j] then
        same = false
        break
      end
    end
  end
  if not same then
    for _, layer in ipairs(order) do
      layer:SetAsLastSibling()
    end
    fx.order = order
  end
end

function Kaiser.board(ui, session)
  local fx = ui.kaiserFx
  local cue = fx.cue
  local cx = (cue.p % 8 + 0.5 + session.world:centerOffset("kaiser")) * 72
  local cy = (math.floor(cue.p / 8) + 0.5) * 72
  local hx, hy = (cue.hero % 8 + 0.5) * 72, (math.floor(cue.hero / 8) + 0.5) * 72
  local side = cue.flip and "right" or "left"
  local x, y = cx, 288 + cy - 252
  for _, plate in ipairs(plates) do
    local id = plate[1]
    ui.boardLayer = id == "KaiserPuppet" and fx.guard or fx.back
    local graphic = ui:node(id, "RawImage", 0, 0, 0, 0)
    if plate[3] then
      if not fx.light then
        fx.light = read(U.Material, lightPath, ui)
      end
      graphic.material = fx.light
    end
  end
  
  local function paint()
    if ui.kaiserFx ~= fx then
      return
    end
    local age = cue.age
    ui.boardLayer = fx.back
    for _, plate in ipairs(plates) do
      local id, stem = plate[1], plate[2]
      if stem == "guard" then
        ui.boardLayer = fx.guard
      end
      local seat = (stem == "guard" or stem == "fan") and fx.heroSeat or side
      local gx, gy = x, y
      if stem == "guard" then
        gx, gy = x + fx.guardX, y + fx.guardY
      end
      clip(ui, fx, id, stem .. "-" .. seat, age, gx, gy)
    end
    ui.boardLayer = nil
    order(ui, session, fx, hx, hy, cx + (cue.flip and -14 or 14), cy + 34 - 226 + 113)
  end
  
  fx.order = {}
  ui.boardLayer = nil
  ui.animations[#ui.animations + 1] = paint
  paint()
  for _, plate in ipairs(plates) do
    ui.nodes[plate[1]].rect:SetAsLastSibling()
  end
end

local function prepareEye(ui, fx)
  local film = Film.open(read(U.TextAsset, root .. "eye-body.bytes", ui).bytes)
  film.texture = U.Texture2D(film.w, film.h, U.TextureFormat.RGBA32, false)
  film.texture.filterMode = U.FilterMode.Point
  film.texture.wrapMode = U.TextureWrapMode.Clamp
  film.order = read(U.TextAsset, root .. "eye-order.bytes", ui).bytes
  fx.eye = film
end

local function eye(ui, fx, hx, hy, age, clock)
  local cfg = fx.settings
  local solid = cfg.eyeAtMs + cfg.gatherMs
  local leave = solid + cfg.eyeHoldMs
  if age < cfg.eyeAtMs or age >= leave + cfg.eyeExitMs then
    hide(ui, "KaiserEye")
    return
  end
  local film = fx.eye
  local pose = math.floor((clock / 1000 % 2.4 + 2.4) % 2.4 * 20)
  local fill = math.min(clamp((age - cfg.eyeAtMs) / cfg.gatherMs), 1 - clamp((age - leave) / cfg.eyeExitMs))
  local tick = math.floor(fill * 38)
  if film.frame ~= pose or film.tick ~= tick then
    if film.frame ~= pose then
      film.base = film:pixels(pose)
    end
    local bytes = film.base
    if tick < 38 then
      local limit = tick * 255 / 38
      local rows = {}
      for y = 0, film.h - 1 do
        local sy = math.floor((film.y + 115 + (film.h - 1 - y)) / 2)
        local begin = y * film.w * 4 + 1
        local segments, start, previous = {}, 0
        local left = film.x + 126
        local x = 0
        while true do
          local sample = math.floor((left + x) / 2)
          local inside = x < film.w and limit >= film.order:byte(1 + sy * 126 + sample)
          if inside ~= previous or x == film.w then
            if start < x then
              segments[#segments + 1] = previous and bytes:sub(begin + start * 4, begin + x * 4 - 1) or string.rep("\000", (x - start) * 4)
            end
            start, previous = x, inside
          end
          if x == film.w then
            break
          end
          x = math.min(film.w, 2 * sample + 2 - left)
        end
        rows[#rows + 1] = table.concat(segments)
      end
      bytes = table.concat(rows)
    end
    film.texture:LoadRawTextureData(bytes)
    film.texture:Apply(false, false)
    film.tick = tick
  end
  local x, y = hx + film.x, hy + film.y
  local left, top = math.max(0, x), math.max(0, y)
  local w, h = math.min(576, x + film.w) - left, math.min(576, y + film.h) - top
  local l = ui.layout
  local k = l.size / 576
  ui:image("KaiserEye", film.texture, l.x + left * k, l.y + top * k, w * k, h * k, left - x, top - y, w, h)
end

function Kaiser.overlay(ui, session)
  local fx = ui.kaiserFx
  if not fx then
    return
  end
  local cfg = fx.settings
  local hx, hy = (fx.cue.hero % 8 + 0.5) * 72, (math.floor(fx.cue.hero / 8) + 0.5) * 72 + 13
  for _, id in ipairs({
    "KaiserWave",
    "KaiserEyeGrains",
    "KaiserEye"
  }) do
    ui:node(id, "RawImage", 0, 0, 0, 0)
  end
  if not fx.mat and fx.cue.age < cfg.waveAtMs + cfg.waveMs then
    fx.mat = U.Material(read(U.Material, matPath, ui))
  end
  if not fx.eye and fx.cue.age < cfg.eyeAtMs + cfg.gatherMs + cfg.eyeHoldMs + cfg.eyeExitMs then
    prepareEye(ui, fx)
  end
  
  local function paint(clock)
    if ui.kaiserFx ~= fx then
      return
    end
    local age = fx.cue.age
    if age > cfg.waveAtMs and age < cfg.waveAtMs + cfg.waveMs then
      local l = ui.layout
      local tick = math.floor(age / 25)
      if fx.waveTick ~= tick then
        fx.waveSample = age
        fx.waveTick = tick
      end
      fx.mat:SetVector("_Stage", U.Vector4(l.width, l.height, l.scale, cfg.edgeDensity))
      fx.mat:SetVector("_Board", U.Vector4(l.x, l.y, l.size, 0))
      fx.mat:SetVector("_Wave", U.Vector4(age, fx.waveSample, cfg.waveAtMs, cfg.waveMs))
      fx.mat:SetVector("_Center", U.Vector4(hx, hy, 0, 0))
      ui:image("KaiserWave", ui:texture("uiBrand"), 0, 0, l.width, l.height)
      ui.nodes.KaiserWave.graphic.material = fx.mat
    else
      hide(ui, "KaiserWave")
    end
    clip(ui, fx, "KaiserEyeGrains", "eye-grains", age, hx, hy)
    eye(ui, fx, hx, hy, age, clock)
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint(ui.clock or 0)
end

function Kaiser.release(ui)
  local fx = ui and ui.kaiserFx
  if not fx then
    return
  end
  ui.kaiserFx = nil
  BoardFilm.release(ui, fx.films)
  if fx.eye then
    fx.eye:closeReader()
    U.Object.Destroy(fx.eye.texture)
    for _, key in ipairs({"eye-body", "eye-order"}) do
      ResManager:UnloadRes(root .. key .. ".bytes", false, ui.key)
    end
  end
  if fx.mat then
    ui.nodes.KaiserWave.graphic.material = nil
    U.Object.Destroy(fx.mat)
    ResManager:UnloadRes(matPath, false, ui.key)
  end
  if fx.light then
    for _, plate in ipairs(plates) do
      if plate[3] then
        ui.nodes[plate[1]].graphic.material = nil
      end
    end
    ResManager:UnloadRes(lightPath, false, ui.key)
  end
  local parents = {
    [fx.back] = true,
    [fx.guard] = true
  }
  for _, v in pairs(fx.drops) do
    parents[v] = true
  end
  for _, node in pairs(ui.nodes) do
    if node.boardParent and parents[node.boardParent] then
      node.rect:SetParent(ui.stage, false)
      node.boardParent = nil
    end
  end
  for _, id in ipairs({
    "KaiserWave",
    "KaiserEye",
    "KaiserEyeGrains"
  }) do
    hide(ui, id)
  end
  for _, plate in ipairs(plates) do
    hide(ui, plate[1])
  end
  for parent in pairs(parents) do
    U.Object.Destroy(parent.gameObject)
  end
  ui.boardLayers.back = nil
end

return Kaiser
