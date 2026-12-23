local Board = require("UIBSTower/Board")
local Portal = require("UIBSTower/Portal")
local StatSouls = require("UIBSTower/StatSouls")
local EnemySprites = require("UIBSTower/EnemySprites")
local BossSprites = require("UIBSTower/BossSprites")
local Masonry = require("UIBSTower/Masonry")
local BoardShadows = require("UIBSTower/BoardShadows")
local BoardLights = require("UIBSTower/BoardLights")
local DollFlight = require("UIBSTower/DollFlight")
local ArtBank = require("BSTower/ArtBank")
local Data = require("BSTower/Data")
local Wine = require("UIBSTower/WineScene")
local Art = require("UIBSTower/Art")
local OrbSlots = require("UIBSTower/OrbSlots")
local Widgets = require("UIBSTower/Widgets")
local Story = require("UIBSTower/Story")
local StoryFilm = require("UIBSTower/StoryFilm")
local StageStory = require("UIBSTower/StageStory")
local MazeMemory = require("UIBSTower/MazeMemory")
local Liev = require("UIBSTower/Liev")
local Writing = require("UIBSTower/StageWriting")
local Norden = require("UIBSTower/Norden")
local Finia = require("UIBSTower/Finia")
local ExploreHud = require("UIBSTower/ExploreHud")
local BattleControls = require("UIBSTower/BattleControls")
local CombatBlood = require("UIBSTower/CombatBlood")
local Records = require("UIBSTower/Records")
local Screen = {}
Screen.__index = Screen
local U, UI = CS.UnityEngine, CS.UnityEngine.UI
local topLeft = U.Vector2(0, 1)
local serial = 0

local function place(rect, x, y, w, h)
  rect.anchoredPosition = U.Vector2(x, -y)
  rect.sizeDelta = U.Vector2(w, h)
end

local function element(parent, id)
  local obj = U.GameObject(id, typeof(U.RectTransform))
  obj.layer = parent.gameObject.layer
  local rect = obj.transform
  rect:SetParent(parent, false)
  rect.pivot, rect.anchorMin, rect.anchorMax = topLeft, topLeft, topLeft
  return obj, rect
end

function Screen.new(behaviour, data)
  serial = serial + 1
  local orbEpoch = U.Time.unscaledTime
  local root = behaviour.transform
  local go, stage = element(root, "TowerStage")
  local get = xlua.get_generic_method(CS.ResManager, "GetRes")
  local msg = get(typeof(U.TextAsset))(ResManager, "BSTower/config/ui-host.json", nil, false)
  local self = setmetatable({
    owner = go,
    root = root,
    stage = stage,
    data = data,
    nodes = {},
    textures = {},
    hits = {},
    materials = {},
    groundTextures = {},
    idleBodies = {},
    getTexture = get(typeof(U.Texture2D)),
    key = "BSTowerBoard" .. serial,
    orbEpoch = orbEpoch,
    bank = ArtBank.open(data),
    floorLoot = {},
    hostStrings = data.decode(msg.text)
  }, Screen)
  self:refreshLanguage()
  self.eyeSheets = {}
  for key in pairs(self.bank.ids.sheet or {}) do
    local actor = key:match("^body%-(.+)%-blink$")
    if actor then
      local base = self.bank:lookup("image", actor)
      local sheet = self.bank:lookup("sheet", key)
      local cfg = data.config
      if base and sheet and #base.pages == 1 and #sheet.pages == 1 and sheet.w == 4 * base.w and sheet.h == base.h and not cfg.loot.sprites[actor] and (not (actor == "mabel" and cfg.mabelArt) or not cfg.mabelArt.mabel) then
        self.eyeSheets[base.pages[1][5]] = {
          actor = actor,
          path = sheet.pages[1][5]
        }
      end
    end
  end
  for _, kind in ipairs(data.catalog.rules.floorLoot) do
    self.floorLoot[kind] = true
  end
  self:resize()
  return self
end

function Screen:refreshLanguage()
  local function templateFont(path)
    return self.root:Find(path):GetComponent(typeof(UI.Text)).font
  end
  
  local wideFont = self.data.languageId == "ja-JP" or self.data.languageId == "zh-TW" or self.data.languageId == "en-US" or self.data.languageId == "ko-KR"
  self.chineseFont = templateFont("TypeTemplate")
  self.japaneseFont = templateFont("TypeTemplate/Japanese")
  self.font = wideFont and self.japaneseFont or self.chineseFont
  self.numberFont = templateFont("TypeTemplate/JapaneseBold")
  self.boldFont = wideFont and self.numberFont
  self.glyphSupplement = templateFont("TypeTemplate/JapaneseSupplement")
  self.supplement = wideFont and self.glyphSupplement
  self.strings = self.hostStrings[self.data.languageId] or self.hostStrings["zh-CN"]
end

local function pixelTexture(width, height, raw)
  local texture = U.Texture2D(width, height, U.TextureFormat.RGBA32, false)
  texture.filterMode = U.FilterMode.Point
  texture.wrapMode = U.TextureWrapMode.Clamp
  texture:LoadRawTextureData(raw)
  texture:Apply(false, true)
  return texture
end

function Screen:indexArtBacking()
  if not self.indexArt then
    local pixels = {}
    for y = 0, 31 do
      for x = 0, 63 do
        local dx, dy = (x - 31.5) / 32, (y - 15.5) / 16
        local k = math.min(1, math.sqrt((dx * dx + dy * dy) / 2) / 0.8)
        pixels[#pixels + 1] = string.char(math.floor(77 - 39 * k + 0.5), math.floor(53 - 26 * k + 0.5), math.floor(65 - 26 * k + 0.5), 255)
      end
    end
    self.indexArt = pixelTexture(64, 32, table.concat(pixels))
  end
  return self.indexArt
end

function Screen:purchaseGlow()
  if not self.purchaseLight then
    local bytes = {}
    for y = -24, 24 do
      for x = -24, 24 do
        local f = math.max(0, 1 - (x * x + y * y) / 576)
        bytes[#bytes + 1] = string.char(255, 255, 255, math.floor(168 * f * f + 0.5))
      end
    end
    self.purchaseLight = pixelTexture(49, 49, table.concat(bytes))
  end
  return self.purchaseLight
end

function Screen:fairyGlow()
  if not self.fairyLight then
    local bytes = {}
    for y = -14, 14 do
      for x = -14, 14 do
        local d = x * x + y * y
        local translucent = (d <= 196 and 0.94 or 1) * (d <= 121 and 0.89 or 1) * (d <= 64 and 0.83 or 1)
        bytes[#bytes + 1] = string.char(98, 246, 141, math.floor((1 - translucent) * 255 + 0.5))
      end
    end
    self.fairyLight = pixelTexture(29, 29, table.concat(bytes))
  end
  return self.fairyLight
end

function Screen:material(id, kind, override, scene, sliced)
  local key = id .. (override or "") .. (scene or "")
  if not self.materials[key] then
    local t = self:texture(id)
    local profile = scene and scene ~= "" and self.data.catalog.scene.lighting[scene]
    self.materials[key] = Masonry.material(Masonry.pixels(t), t.width, t.height, kind, override or self.data.config.interface.boardPalette[kind], profile and profile.stone, sliced)
  end
  return self.materials[key]
end

function Screen:floorTexture(id, f, sliced)
  local scene = Masonry.stoneKey(f)
  local key = id .. scene
  if not self.groundTextures[key] then
    local kind = (id == "deepFloorDark" or id == "floorDark") and "floorDark" or "floorLight"
    local m = self:material(id, kind, nil, scene, sliced)
    self.groundTextures[key] = pixelTexture(m.width, m.height, Masonry.bottomUp(m))
    self.materials[key] = nil
  end
  return self.groundTextures[key]
end

function Screen:spellFloor()
  local cache = self.groundTextures
  if not cache.spellFloor then
    local rows, tiles = {}, {}
    local cols, rowsCount = 11, 9
    for y = 0, rowsCount - 1 do
      for x = 0, cols - 1 do
        local id, sx, sy = Board.groundAt(x - 1, y - 1, 22)
        local kind = id == "deepFloorLight" and "floorLight" or "floorDark"
        local m = self:material(id, kind, nil, "")
        for dy = 0, 71 do
          local row = y * 72 + dy + 1
          rows[row] = (rows[row] or "") .. m.rows[sy + dy + 1]:sub(4 * sx + 1, 4 * sx + 288)
        end
        tiles[id] = true
      end
    end
    cache.spellFloor = pixelTexture(cols * 72, rowsCount * 72, Masonry.bottomUp({
      height = rowsCount * 72,
      rows = rows
    }))
    for id in pairs(tiles) do
      self.materials[id] = nil
    end
  end
  return cache.spellFloor
end

local cutouts = {
  skeleton = {
    {
      13,
      35,
      3,
      7
    },
    {
      29,
      43,
      1,
      3
    }
  },
  acidPod = {
    {
      28,
      50,
      1,
      5
    },
    {
      41,
      49,
      1,
      8
    },
    {
      44,
      50,
      2,
      8
    },
    {
      60,
      41,
      1,
      5
    },
    {
      60,
      50,
      1,
      6
    }
  }
}

function Screen:idleBody(id, texture)
  if self.idleBodies[id] then
    return self.idleBodies[id]
  end
  local w, h = texture.width, texture.height
  local pixels = Masonry.pixels(texture)
  assert(#pixels == w * h * 4, "BSTower idle body requires RGBA32")
  local changes = {}
  
  local function offset(x, y)
    return ((h - 1 - y) * w + x) * 4 + 1
  end
  
  if id == "whiteBone" then
    for y = 6, 17 do
      for x = 35, 41 do
        local i = offset(x, y)
        local _, g, b, a = pixels:byte(i, i + 3)
        if b > g + 25 then
          local color = y < 10 and {
            112,
            101,
            86
          } or y < 14 and {
            61,
            58,
            53
          } or {
            30,
            29,
            26
          }
          changes[i] = string.char(color[1], color[2], color[3], a)
        end
      end
    end
  else
    for _, r in ipairs(cutouts[id]) do
      for y = r[2], r[2] + r[4] - 1 do
        for x = r[1], r[1] + r[3] - 1 do
          changes[offset(x, y)] = string.char(0, 0, 0, 0)
        end
      end
    end
  end
  local indices = {}
  for i in pairs(changes) do
    indices[#indices + 1] = i
  end
  table.sort(indices)
  local parts, start = {}, 1
  for _, i in ipairs(indices) do
    parts[#parts + 1] = pixels:sub(start, i - 1)
    parts[#parts + 1] = changes[i]
    start = i + 4
  end
  parts[#parts + 1] = pixels:sub(start)
  local base = pixelTexture(w, h, table.concat(parts))
  self.idleBodies[id] = base
  return base
end

local function wallSource(f, scene)
  if not f.library and not f.terminalRoom then
    for _, variant in ipairs(scene.wallVariants or {}) do
      for _, depth in ipairs(variant.depths) do
        if depth == f.index + 1 then
          return variant.art, variant.lighting
        end
      end
    end
  end
  return f.index >= 10 and f.index < 20 and "deepWall" or "wall", Masonry.stoneKey(f)
end

local function textureRequests(self, collect)
  if not self.localResources then
    return
  end
  local paths, seen = {}, {}
  
  local function add(path)
    if path and not seen[path] and not self.textures[path] then
      seen[path] = true
      paths[#paths + 1] = path
    end
  end
  
  local function atlas(group, id)
    local entry = self.bank:lookup(group, id)
    if entry then
      for _, page in ipairs(entry.pages) do
        add(page[5])
      end
    end
    return entry
  end
  
  collect(add, atlas)
  local nextPath, requests = 1, {}
  return function()
    for i = #requests, 1, -1 do
      if requests[i].isDone then
        table.remove(requests, i)
      end
    end
    while nextPath <= #paths and #requests < 2 do
      local path = paths[nextPath]
      nextPath = nextPath + 1
      if not self.textures[path] then
        requests[#requests + 1] = self.localResources(path, typeof(U.Texture2D))
      end
    end
    return nextPath > #paths and #requests == 0
  end
end

local function roomPages(self, f, add, atlas)
  local bones = Masonry.usesOssuary(f)
  add("BSTower/art/treasure/bloodSanctumFloor")
  add("BSTower/art/treasure/" .. (bones and "ossuaryWall" or "bloodSanctumRock"))
  if bones then
    add("BSTower/art/treasure/ossuaryEdge")
  end
  atlas("image", "loot-floorBloodAtlas")
  atlas("image", "loot-floorBloodSpreads")
  for _, tile in ipairs(f.grid) do
    local id = Board.entity(tile, f)
    if tile.kind == "enemy" and id then
      atlas("sheet", "foe-idle-" .. id)
      if not atlas("sheet", "body-" .. id) and not atlas("image", "loot-" .. id) then
        add(Art[id])
      end
      if id == "duskhookRaven" then
        add("BSTower/art/pixel-refined/raven-wings")
      end
    elseif tile.kind == "down" then
      atlas("image", "loot-" .. Board.returnStair(self.data, f))
    elseif tile.kind == "door" then
      atlas("image", "loot-sanctumRailGate")
      add(Art.prisonKeyhole)
    elseif tile.kind == "merchant" then
      atlas("image", "loot-finia")
    elseif tile.kind == "sanctumClot" then
      atlas("image", "loot-sanctumClot")
    elseif tile.kind == "karlLetter" then
      atlas("image", "karlFallen")
    elseif tile.kind == "lever" then
      atlas("sheet", "cut-" .. id)
      if not f.gateOpen then
        atlas("sheet", "cut-leverReady")
      end
    elseif id then
      if tile.kind == "gem" then
        add("BSTower/art/scene-fx/stat-soul-light")
      end
      if not atlas("sheet", "cut-" .. id) then
        add(Art[id])
      end
    end
  end
end

function Screen:roomTextures(f)
  return textureRequests(self, function(add, atlas)
    roomPages(self, f, add, atlas)
  end)
end

local function finishCorridor(self, adopt)
  local job = self.warmCorridor
  if not job then
    return
  end
  self.warmCorridor = nil
  local stage = job.stage
  if adopt and not job.thread and not job.failure then
    BoardLights.finishWarm(stage.corridorLight, self)
    if stage.writingBase then
      Writing.release({
        writingBase = self.writingBase
      }, true)
      self.writingBase = stage.writingBase
    end
  else
    BoardLights.finishWarm(stage.corridorLight)
    Writing.release(stage, true)
  end
end

local function prepareCorridor(self, f, seed)
  if not (f and f.grid and not f.library and not f.terminalRoom and not f.cellar and not Masonry.randomSanctum(f) and self.layout) or not self.corridorLight then
    return
  end
  local id, scene = wallSource(f, self.data.catalog.scene)
  local layout = Masonry.layout(f.grid)
  local key = id .. layout .. scene
  local style = self.data.config.interface.sceneShadow
  local old = self.warmCorridor
  if old and old.key == key and old.seed == seed and old.index == f.index and old.style == style then
    return old
  end
  finishCorridor(self, false)
  local stage = {
    layout = self.layout,
    data = self.data,
    bank = self.bank,
    materials = self.materials,
    texture = function(_, name)
      return self:texture(name)
    end,
    sourceTexture = function(_, name)
      return self:sourceTexture(name)
    end,
    corridorLight = {
      sky = self.corridorLight.sky,
      stamps = {}
    }
  }
  local wall = {key = key, style = style}
  local job = {
    stage = stage,
    key = key,
    index = f.index,
    style = style,
    seed = seed
  }
  self.warmWall, self.warmCorridor = wall, job
  job.thread = coroutine.create(function()
    local m = self:material(id, "wall", nil, scene, true)
    wall.rgba, wall.top, wall.body = Masonry.render(layout, m, style, true)
    coroutine.yield()
    local state = {
      seed = seed,
      floor = f.index
    }
    Writing.base(stage, {
      state = state,
      floor = function()
        return f
      end
    }, nil, true)
    coroutine.yield()
    local lights = BoardLights.corridor(stage, f, pixelTexture, true)
    BoardShadows.prepare(self, f, lights)
  end)
  return job
end

function Screen:prepareArrival(state)
  local sanctum = require("UIBSTower/Sanctum")
  local f = state.floors and state.floors[state.floor + 1]
  if sanctum.canPrepare(f) then
    return sanctum.arrival(self, state)
  end
  local job = prepareCorridor(self, f, state.seed)
  if job and job.thread then
    return job
  end
end

function Screen:warmWalls(f, currentIndex, seed)
  if self.fallPlate and self.fallPlate.thread then
    require("UIBSTower/Sanctum").step(self.fallPlate)
  end
  local pending = self.warmSanctum
  if pending and pending.index == currentIndex then
    if pending.thread then
      require("UIBSTower/Sanctum").step(pending)
    end
    return
  end
  if self.warmCorridor and self.warmCorridor.index == currentIndex then
    return
  end
  if self.warmTarget ~= f then
    self.warmTarget = f
    if require("UIBSTower/Sanctum").canPrepare(f) then
      finishCorridor(self, false)
      self.warmWall = nil
      require("UIBSTower/Sanctum").prepare(self, f, seed)
      return
    end
    self.warmSanctum = nil
    if not prepareCorridor(self, f, seed) then
      finishCorridor(self, false)
      self.warmWall = nil
      return
    end
  end
  if self.warmCorridor and self.warmCorridor.thread then
    require("UIBSTower/Sanctum").step(self.warmCorridor, 0.003)
  end
  if self.warmSanctum and self.warmSanctum.thread then
    require("UIBSTower/Sanctum").step(self.warmSanctum)
  end
end

function Screen:walls(f, sliced)
  local layout = Masonry.layout(f.grid)
  local id, scene = wallSource(f, self.data.catalog.scene)
  local override = f.terminalRoom == "arena" and "#383853" or nil
  local key = id .. layout .. (override or "") .. scene
  if self.wallKey ~= key then
    local job, style = self.warmWall, self.data.config.interface.sceneShadow
    local rgba
    if job and job.key == key and job.style == style then
      rgba = job.rgba
      if rgba then
        Masonry.lastLayout, Masonry.lastCap, Masonry.lastBody = layout, job.top, job.body
      end
      self.warmWall, self.warmTarget = nil, nil
    end
    if not rgba then
      local material = self:material(id, "wall", override, scene, sliced)
      if sliced then
        local top, body
        rgba, top, body = Masonry.render(layout, material, style, true)
        Masonry.lastLayout, Masonry.lastCap, Masonry.lastBody = layout, top, body
      else
        rgba = Masonry.render(layout, material, style)
      end
    end
    local new = pixelTexture(576, 576, rgba)
    if self.wallTexture then
      U.Object.Destroy(self.wallTexture)
    end
    self.wallTexture, self.wallKey = new, key
  end
  return self.wallTexture
end

function Screen:prepareEntry(state)
  local f = state.floors[state.floor + 1]
  if not (f and f.grid) or not self.layout then
    return
  end
  local sanctum = require("UIBSTower/Sanctum")
  if sanctum.canPrepare(f) then
    return sanctum.arrival(self, state)
  end
  if f.terminalRoom or f.library or f.cellar or Masonry.randomSanctum(f) then
    return
  end
  return {
    entry = true,
    thread = coroutine.create(function()
      local seen = {}
      for p = 0, 63 do
        local id = Board.ground(p, state.floor, false)
        if not seen[id] then
          self:floorTexture(id, f, true)
          seen[id] = true
          coroutine.yield()
        end
      end
      self:walls(f, true)
      coroutine.yield()
      local lights = BoardLights.corridor(self, f, pixelTexture, true)
      BoardShadows.prepare(self, f, lights)
      self:reserveSceneImages(true)
      Writing.base(self, {
        state = state,
        floor = function()
          return f
        end
      }, nil, true)
    end)
  }
end

function Screen:resize()
  local rect = self.root.rect
  if rect.width == self.width and rect.height == self.height then
    return false
  end
  self.layoutDirty = true
  self.width, self.height = rect.width, rect.height
  self.layout = Board.layout(rect.width, rect.height, self.data.config.interface.layout)
  if self.layout then
    local l = self.layout
    self.stage.localScale = U.Vector3(l.scale, l.scale, 1)
    place(self.stage, 0, l.offsetY, l.width, l.height)
  end
  return true
end

local function createNode(self, id, kind, spare)
  local go, rect = element(self.drawingParent or self.stage, id)
  if spare then
    go:SetActive(false)
  end
  local graphic = go:AddComponent(typeof(UI[kind]))
  graphic.raycastTarget = false
  if kind == "Text" then
    graphic.font = self.font
    graphic.supportRichText = false
    graphic.verticalOverflow = U.VerticalWrapMode.Truncate
  end
  return {
    go = go,
    rect = rect,
    graphic = graphic,
    kind = kind
  }
end

local reserve = {
  {"Text", 36},
  {"Image", 64},
  {"RawImage", 56}
}

local function spare(self, kind)
  self.spares = self.spares or {
    Image = {},
    RawImage = {},
    Text = {}
  }
  local list = self.spares[kind]
  local node = createNode(self, "Spare" .. kind, kind, true)
  if kind == "Text" then
    Widgets.prepareText(node)
  end
  list[#list + 1] = node
end

function Screen:reserveSceneImages(entry)
  if self.sceneImagesReserved then
    return
  end
  for _, entry in ipairs({
    {"RawImage", 108},
    {"Image", 56}
  }) do
    local kind = entry[1]
    for _ = (self.spares and #self.spares[kind] or 0) + 1, entry[2] do
      if self.spares and #self.spares[kind] >= entry[2] then
        break
      end
      spare(self, kind)
      coroutine.yield()
    end
  end
  if not entry then
    self.sceneImagesReserved = true
  end
end

function Screen:warmControls()
  if self.localResources and not self.controlTexturesReady then
    self.controlReads = self.controlReads or textureRequests(self, function(add, atlas)
      atlas("ui", "__UI_CLOSE__")
      for _, element in ipairs(self.data.catalog.rules.elements) do
        add(Art["orb-" .. element])
      end
      atlas("image", "loot-grimoire")
      atlas("image", "loot-slime")
    end)
    if self.controlReads() then
      self.controlTexturesReady, self.controlReads = true, nil
    end
  end
  if self.reserveReady then
    return
  end
  if not self.spellCues and self.data.config.recipes[1] then
    require("UIBSTower/SpellPreview").warm(self)
    return
  end
  local untilTime = U.Time.realtimeSinceStartup + 6.0E-4
  for _ = 1, 4 do
    local entry = reserve[self.reserveIndex or 1]
    if not entry then
      self.reserveReady = true
      return
    end
    local kind = entry[1]
    if not self.spares or #self.spares[kind] < entry[2] then
      spare(self, kind)
    end
    if #self.spares[kind] >= entry[2] then
      self.reserveIndex = (self.reserveIndex or 1) + 1
    end
    if untilTime <= U.Time.realtimeSinceStartup then
      return
    end
  end
end

local function raiseGraphic(ui, rect, parent)
  if ui.stageCursor and not parent then
    local index = rect:GetSiblingIndex()
    if index and index > ui.stageCursor then
      ui.stageCursor = index
      return
    end
    ui.stageCursor = nil
  end
  rect:SetAsLastSibling()
end

function Screen:node(id, kind, x, y, w, h)
  local node = self.nodes[id]
  if node and node.kind ~= kind then
    if node.staticGroup then
      node.staticGroup.invalid = true
      node.staticGroup = nil
    end
    node.used = false
    if self.motionNodes then
      self.motionNodes[node] = nil
    end
    if node.go.activeSelf then
      node.go:SetActive(false)
    end
    self.nodeVariants = self.nodeVariants or {}
    local variants = self.nodeVariants[id] or {}
    self.nodeVariants[id] = variants
    variants[node.kind] = node
    node = variants[kind]
    variants[kind] = nil
    self.nodes[id] = node
  end
  if not node then
    local list = not self.drawingParent and self.spares and self.spares[kind]
    node = list and table.remove(list)
    if node then
      node.go.name = id
      if kind == "Text" then
        node.graphic.font = self.font
      end
    else
      node = createNode(self, id, kind)
    end
    self.nodes[id] = node
  end
  node.used = true
  node.battlePass = self.battlePass
  if node.staticGroup then
    node.staticGroup.invalid = true
  end
  node.staticGroup = self.recordGroup
  if self.recordGroup then
    self.recordGroup[#self.recordGroup + 1] = node
  end
  if self.recordPanel then
    self.recordPanel[#self.recordPanel + 1] = node
  end
  if self.motionNodes then
    self.motionNodes[node] = true
  end
  if self.boardLayer or self.boardPass and node.boardParent then
    local parent = self.boardLayer or self.stage
    if node.boardParent ~= parent then
      node.rect:SetParent(self.clipParent or parent, false)
      node.boardParent = self.boardLayer
    end
  end
  if node.clipParent ~= self.clipParent or not self.fixedOrder and node.popupParent ~= self.popupDrawing then
    node.popupParent = self.popupDrawing
    node.rect:SetParent(self.clipParent or self.boardLayer or self.drawingParent or self.stage, false)
    node.clipParent = self.clipParent
  end
  if not self.fixedOrder then
    raiseGraphic(self, node.rect, node.clipParent or node.boardParent or self.drawingParent)
  end
  if not node.go.activeSelf then
    node.go:SetActive(true)
  end
  node.baseX, node.baseY = x, -y
  place(node.rect, x, y, w, h)
  return node.graphic
end

function Screen:reuseGroup(group)
  if not group or group.invalid or group.layout ~= self.layout or group.layer ~= self.boardLayer or group.clip ~= self.clipParent or group.parent ~= self.drawingParent or self.motionNodes then
    return false
  end
  for _, node in ipairs(group) do
    if self.recordPanel then
      self.recordPanel[#self.recordPanel + 1] = node
    end
    node.used = true
    if not self.fixedOrder then
      raiseGraphic(self, node.rect, node.clipParent or node.boardParent or self.drawingParent)
    end
    if not node.go.activeSelf then
      node.go:SetActive(true)
    end
  end
  return true
end

function Screen:beginGroup()
  local group = {
    layout = self.layout,
    layer = self.boardLayer,
    clip = self.clipParent,
    parent = self.drawingParent
  }
  self.recordGroup = group
  return group
end

local panel = U.Color(0.1, 0.074, 0.11, 0.97)
local frame = U.Color(0.39, 0.29, 0.35, 1)
local ink = U.Color(0.9529411764705882, 0.9176470588235294, 0.8666666666666667, 1)
local subdued = U.Color(0.77, 0.7, 0.68, 1)
local selected = U.Color(0.38, 0.24, 0.24, 1)

function Screen:box(id, x, y, w, h, color)
  local image = self:node(id, "Image", x, y, w, h)
  image.color = color
  return image
end

local function menuRgb(hex, alpha)
  return U.Color((hex >> 16 & 255) / 255, (hex >> 8 & 255) / 255, (hex & 255) / 255, alpha or 1)
end

local menuGold = menuRgb(16768419)

local function menuActionColor(ui, exit)
  local style = ui.data.config.interface.interaction
  local hex = exit and style.leaveColor or style.fightColor
  return menuRgb(tonumber(hex:sub(2), 16))
end

local function trimFrame(ui, id, x, y, w, h, button, disabled, unit, encounter)
  local entry = ui.bank:lookup("ui", "__UI_TRIM__")
  local trim = entry and ui:sourceTexture(entry.pages[1][5])
  if not trim then
    return
  end
  trim.wrapModeU = U.TextureWrapMode.Repeat
  local dx, dy, th, period = 3, 3, 12, 32
  if button then
    dx, dy, th, period = 4, 2, 6, 16
  end
  if encounter or id == "Dialogue" then
    dx = 6
  end
  if unit then
    dx, dy, th, period = 6 * unit, 3 * unit, 10 * unit, 27 * unit
  end
  local span = (w - 2 * dx) * trim.width / period
  ui:image(id .. "TrimTop", trim, x + dx, y + dy, w - 2 * dx, th, 0, 0, span, trim.height)
  ui:image(id .. "TrimBottom", trim, x + dx, y + h - dy - th, w - 2 * dx, th, 0, trim.height, span, -trim.height)
  local tint = U.Color(1, 1, 1, disabled and 0.23 or 1)
  ui.nodes[id .. "TrimTop"].graphic.color = tint
  ui.nodes[id .. "TrimBottom"].graphic.color = tint
end

local function posePopup(p, t)
  local left = (1 - t) ^ 3
  local scale = 1 - p.shrink * left
  if p.result then
    if t < 0.6 then
      scale = 1.045 - 0.305 * (1 - t / 0.6) ^ 2
    else
      local u = (t - 0.6) / 0.4
      scale = 1 + 0.045 * (1 - u) ^ 2 * (1 + 2 * u)
    end
  end
  local x, y = p.cx * (1 - scale), p.cy * (1 - scale) + p.lift * left
  p.rect.localScale = U.Vector3(scale, scale, 1)
  p.rect.anchoredPosition = U.Vector2(x, -y)
  p.group.alpha = p.result and 1 or 1 - 0.78 * left
  p.scale, p.x, p.y = scale, x, y
end

local function tickPopupLayer(p, dt)
  if not (p and p.id) or p.age >= p.duration then
    return
  end
  if p.first then
    p.first = false
    if p.createdFrame == U.Time.frameCount then
      return
    end
  end
  p.age = math.min(p.duration, p.age + math.min(dt, 0.03333333333333333) * 1000)
  posePopup(p, p.age / p.duration)
end

function Screen:tickPopup(dt)
  tickPopupLayer(self.popupMotion, dt)
  tickPopupLayer(self.nestedMotion, dt)
end

function Screen:beginPopupLayer(id, x, y, w, h, kind, page)
  if not self.popupReduced and U.CanvasGroup then
    local nested = kind == "nested"
    local key = nested and "nestedMotion" or "popupMotion"
    local p = self[key]
    if not p then
      local go, rect = element(self.stage, nested and "NestedPopupMotion" or "PopupMotion")
      p = {
        rect = rect,
        group = go:AddComponent(typeof(U.CanvasGroup))
      }
      self[key] = p
    end
    if p.id ~= id or p.page ~= page then
      local compact = kind == "encounter" or kind == "receipt"
      p.passThrough = kind == "receipt"
      p.id, p.page, p.age, p.first = id, page, 0, true
      p.createdFrame = U.Time.frameCount
      p.shrink, p.lift, p.duration = compact and 0.03 or 0.045, compact and 6 or 16, compact and 140 or 200
      p.result = nested and page and page.paid
      if p.result then
        p.lift, p.duration = 0, 300
      end
    end
    p.cx, p.cy = x + w * 0.5, y + h * 0.5
    p.width, p.height = w, h
    p.rect.sizeDelta = U.Vector2(self.layout.width, self.layout.height)
    raiseGraphic(self, p.rect)
    posePopup(p, p.age / p.duration)
    self.drawingParent, self.popupDrawing = p.rect, p.rect
    if nested then
      self.nestedDrawn = true
    else
      self.popupDrawn = true
    end
  end
end

function Screen:popupRegion(id, x, y, w, h, action, page)
  self.dismissBounds = {
    panel = id,
    x = x,
    y = y,
    w = w,
    h = h,
    action = action,
    page = page
  }
  self.hits[#self.hits + 1] = {
    id = "popupPaper",
    x = x,
    y = y,
    w = w,
    h = h
  }
end

function Screen:popupCard(id, x, y, w, h, kind, page, action)
  if kind ~= "receipt" and kind ~= "encounter" then
    self:popupRegion(id, x, y, w, h, action, page)
  end
  self:beginPopupLayer(id, x, y, w, h, kind, page)
  self:card(id, x, y, w, h, kind == "nested" and "panel" or kind)
end

local function endPopupLayer(ui)
  if ui.popupDrawing then
    ui.popupDrawing, ui.drawingParent = nil, nil
  end
end

Screen.endPopupLayer = endPopupLayer

local function finishPopups(ui)
  endPopupLayer(ui)
  if not ui.popupDrawn and ui.popupMotion then
    ui.popupMotion.id = nil
  end
  if not ui.nestedDrawn and ui.nestedMotion then
    ui.nestedMotion.id, ui.nestedMotion.page = nil, nil
  end
end

local frameBorder = 3

function Screen:card(id, x, y, w, h, kind, active, disabled)
  if id == "BoardFrame" then
    local palette = self.data.config.interface.boardPalette
    local edge = menuRgb(tonumber(palette.border:sub(2), 16))
    local lining = menuRgb(tonumber(palette.frame:sub(2), 16))
    
    local function ring(key, pad, color)
      self:box(id .. key, x - pad, y - pad, w + 2 * pad, h + 2 * pad, color)
    end
    
    ring("Frame", 9, menuRgb(6510453))
    ring("", 8, menuRgb(1315879))
    if kind == "story" then
      ring("Outline", 6, menuRgb(16769958))
      ring("Inset", 4, menuRgb(1315879))
    end
    ring("Edge", 1, edge)
    ring("Interior", 0, lining)
    return
  end
  local button = kind == "button" or kind == "skip" or kind == "tab" or kind == "choiceCard"
  local hud = kind == "hud"
  if hud then
    self.hudFrames = self.hudFrames or {}
    local cached = self.hudFrames[id]
    local strength = self.data.config.interface.layout.panelPatternStrength
    if cached and cached.x == x and cached.y == y and cached.w == w and cached.h == h and cached.strength == strength and cached.active == active and cached.disabled == disabled and self:reuseGroup(cached.group) then
      return
    end
    self.hudFrames[id] = {
      x = x,
      y = y,
      w = w,
      h = h,
      strength = strength,
      active = active,
      disabled = disabled,
      group = self:beginGroup()
    }
  end
  local entry = kind == "entry"
  local encounter = kind == "encounter"
  if encounter then
    self:box(id .. "Drop", x, y + h + 2, w, 1, menuRgb(0, 0.6666666666666666))
    self:box(id .. "Outline", x - 2, y - 2, w + 4, h + 4, menuRgb(1705995))
  end
  local unit = entry and 1 / self.layout.scale or 1
  local border = (button and 2 or frameBorder) * unit
  local inset = (button and 3 or 5) * unit
  local pad = (button and 6 or encounter and 11 or 10) * unit
  local edge = active and 15710838 or disabled and 6771037 or 8861774
  self:box(id .. "Frame", x, y, w, h, menuRgb(edge))
  self:box(id .. "Highlight", x + border, y + border, w - 2 * border, h - 2 * border, menuRgb(active and 11171664 or disabled and 4075579 or 13468565))
  self:box(id .. "Rim", x + inset, y + inset, w - 2 * inset, h - 2 * inset, menuRgb(active and 11171664 or disabled and 4075579 or 4329765))
  local selectedFill = kind == "choiceCard" and 7943756 or 5256506
  if button then
  end
  local fill = active and kind ~= "tab" and selectedFill or 1771794 or entry and 1704714 or hud and 2164496 or kind == "receipt" and 2166299 or 2688007
  self:box(id, x + pad, y + pad, w - 2 * pad, h - 2 * pad, menuRgb(fill))
  if not button or kind == "skip" then
    local paper = self:texture("uiPattern")
    if paper then
      paper.wrapMode = U.TextureWrapMode.Repeat
      local period = entry and 128 * unit or hud and 128 or 152
      local pw, ph = w - 2 * pad, h - 2 * pad
      local phase = (entry or encounter or id == "Dialogue" or kind == "skip") and pad - border or 0
      self:image(id .. "Paper", paper, x + pad, y + pad, pw, ph, paper.width * phase / period, paper.height * phase / period, paper.width * pw / period, paper.height * ph / period)
      local strength = self.data.config.interface.layout.panelPatternStrength
      if entry then
        if not self.entryShade then
          local rows = {}
          for i = 0, 35 do
            rows[i + 1] = string.char(17, 3, 12, 192 + i)
          end
          self.entryShade = pixelTexture(1, #rows, table.concat(rows))
          self.entryShade.filterMode = U.FilterMode.Bilinear
        end
        self:image(id .. "EntryShade", self.entryShade, x + pad, y + pad, pw, ph)
      else
        self:box(id .. "PaperShade", x + pad, y + pad, pw, ph, hud and menuRgb(2098704, 1 - strength / 100) or kind == "skip" and menuRgb(1048581, 0.3333333333333333) or menuRgb(1575699, 0.8117647058823529))
      end
    end
  end
  trimFrame(self, id, x, y, w, h, button, disabled, entry and unit, encounter)
  if hud then
    self.recordGroup = nil
  end
end

local dialogueInk = U.Color(0.9568627450980393, 0.9098039215686274, 0.9019607843137255, 1)
local speakerInk = U.Color(0.9137254901960784, 0.7490196078431373, 0.803921568627451, 1)

function Screen:label(id, value, x, y, w, h, size, center, color, style)
  size = math.max(1, math.floor(size + 0.5))
  local raster
  if style == "mapNotice" then
    raster = self.layout.scale or 1
    local offset = self.layout.offsetY or 0
    x = math.floor(x * raster + 0.5) / raster
    y = (math.floor(y * raster + offset + 0.5) - offset) / raster
    w, h = math.ceil(w * raster), math.ceil(h * raster)
    size = math.max(1, math.floor(size * raster + 0.5))
  end
  local txt = self:node(id, "Text", x, y, w, h)
  txt.horizontalOverflow = U.HorizontalWrapMode.Wrap
  txt.lineSpacing = 1
  txt.supportRichText = false
  local node = self.nodes[id]
  if node.noticeScale ~= raster then
    local scale = 1 / (raster or 1)
    node.rect.localScale = U.Vector3(scale, scale, 1)
    node.noticeScale = raster
  end
  local damage = style == "damage"
  txt.alignment = center and U.TextAnchor.MiddleCenter or U.TextAnchor.MiddleLeft
  local bold = damage or style == "bold"
  txt.fontStyle = not (not damage or self.numberFont or self.boldFont) and U.FontStyle.Bold or U.FontStyle.Normal
  Widgets.textEffects(self, node, style, size, color or ink)
  local source = tostring(value or "")
  value = Story.displayGlyphs(source)
  local font = self.font
  if damage and self.numberFont and value == source then
    font = self.numberFont
  elseif self.supplement then
    if value ~= source then
      font = self.glyphSupplement
    elseif bold then
      font = self.boldFont
    end
  elseif value:find("\226\152\133", 1, true) then
    font = self.japaneseFont
  end
  if txt.font ~= font then
    txt.font = font
  end
  txt.resizeTextForBestFit = false
  local singleLine = not value:find("\n", 1, true) and h <= size * 1.6
  if raster and singleLine then
    txt.horizontalOverflow = U.HorizontalWrapMode.Overflow
  end
  txt.verticalOverflow = singleLine and U.VerticalWrapMode.Overflow or U.VerticalWrapMode.Truncate
  txt.fontSize, txt.color = size, color or ink
  txt.text = style == "reading" and Widgets.readingText(node, value, w) or value
end

local function layoutScrollText(self, session, id, text, x, y, w, h, size, dialogueId, leading)
  local clipId = id .. "Viewport"
  local clip = Widgets.clip(self, clipId, x, y, w, h)
  local reading = id == "ClueBody"
  local color = (reading or id == "Line") and dialogueInk or id == "ChallengeCopy" and U.Color(1, 0.39215686274509803, 0.39215686274509803, 1) or nil
  local parent = self.clipParent
  self.clipParent = clip.rect
  self:label(id, text, 0, 0, w, h, size, false, color, reading and "reading" or nil)
  self.clipParent = parent
  local n = self.nodes[id]
  n.graphic.alignment = U.TextAnchor.UpperLeft
  if id == "Line" then
    n.graphic.lineSpacing = Widgets.leading(self, n.graphic.font, 1.4)
    n.graphic.supportRichText = session.stagePlay ~= nil
    n.graphic.verticalOverflow = U.VerticalWrapMode.Overflow
    Story.fitLine(session, n.graphic, h, dialogueId)
  elseif leading then
    n.graphic.lineSpacing = Widgets.leading(self, n.graphic.font, leading)
    n.graphic.verticalOverflow = U.VerticalWrapMode.Overflow
  end
  local height = math.max(h, math.ceil(n.graphic.preferredHeight or h))
  local inset = reading and leading and math.max(0, (h - n.graphic.preferredHeight) / 2) or 0
  self.storyTextRegion = {
    node = n,
    width = w,
    height = height,
    range = height - h,
    battle = id == "EnemyStats",
    inset = inset
  }
  self:scrollStory(session, 0)
end

function Screen:scrollText(session, id, text, x, y, w, h, size, dialogueId, leading)
  layoutScrollText(self, session, id, text, x, y, w, h, size, dialogueId, leading)
  self.hits[#self.hits + 1] = {
    id = "storyScroll",
    x = x,
    y = y,
    w = w,
    h = h
  }
end

function Screen:scrollStory(session, dy)
  local region = self.storyTextRegion
  if not region then
    return
  end
  local key = region.battle and "battleStatsOffset" or "storyOffset"
  session[key] = math.max(0, math.min(region.range, (session[key] or 0) + dy))
  place(region.node.rect, 0, (region.inset or 0) - session[key], region.width, region.height)
end

local function rawText(self, id)
  if id == "physical" and self.usesRangedWeapon then
    id = "shoot"
  end
  return self.data:text("ui." .. id, self.data.config.uiText[id] or self.data.content.ui[id])
end

function Screen:text(id)
  local value = rawText(self, id)
  if value and value:find("{name:", 1, true) then
    return (self:named(value))
  end
  return value
end

local skillNames = {
  slashName = "slash",
  magicName = "magic",
  bladeName = "blade"
}

function Screen:name(key)
  local cfg = self.data.config
  if key == "physical" then
    return rawText(self, key)
  end
  if key == "hero" and cfg.heroes.active ~= "grimm" then
    return cfg.names.characters.conductor
  end
  if key == "owlName" then
    return cfg.names.monsters.owl
  end
  if key == "mabelName" then
    return self:format("nameWithEpithet", {
      epithet = cfg.names.characters.mabelEpithet,
      name = cfg.names.characters.mabelRest
    })
  end
  if skillNames[key] then
    return cfg.skills[skillNames[key]].name
  end
  if key == "fragment" or key == "altar" then
    return cfg.vitality[key].name
  end
  if key == "keyGold" or key == "tonic" or key == "wine" then
    local id = key == "keyGold" and "brassKey" or key
    for _, s in ipairs(cfg.loot.supplies) do
      if s.id == id then
        return s.name
      end
    end
  end
  local vendor = cfg.loot[key]
  if type(vendor) == "table" and vendor.name then
    return vendor.name
  end
  if self.data.catalog.scene.storyNpcs[key] and cfg.objectText[key] then
    return cfg.objectText[key].name
  end
  for _, group in ipairs({
    "places",
    "items",
    "elements",
    "monsters",
    "characters",
    "game"
  }) do
    if cfg.names[group][key] then
      return cfg.names[group][key]
    end
  end
  local object = cfg.objectText[key]
  if object and object.name then
    return object.name
  end
  return key
end

function Screen:named(text)
  return (text or ""):gsub("{name:([%w_]+)}", function(key)
    return self:name(key)
  end)
end

local keyNames = {
  gold = "keyGold",
  blue = "keyBlue",
  blood = "keyBlood"
}

function Screen:keyName(color)
  return self:name(keyNames[color])
end

function Screen:format(id, values)
  return ((rawText(self, id) or ""):gsub("{([%w_:]+)}", function(key)
    local name = key:match("^name:([%w_]+)$")
    if name then
      return self:name(name)
    end
    if key:find(":", 1, true) then
      return nil
    end
    if values[key] ~= nil then
      return tostring(values[key])
    end
    return skillNames[key] and self:name(key) or ""
  end))
end

function Screen:sourceTexture(path)
  if not path then
    return
  end
  if not self.textures[path] then
    self.textures[path] = self.getTexture(ResManager, path, self.key, false)
    if path == Art.mabelPortrait and self.textures[path] then
      self.textures[path].filterMode = U.FilterMode.Bilinear
    end
    if not self.textures[path] then
      ResManager:UnloadRes(path, false, self.key)
    end
  end
  return self.textures[path]
end

function Screen:texture(id)
  return self:sourceTexture(Art[id])
end

function Screen:eyePose(eye, now)
  if self.popupReduced then
    eye.at = nil
    return 0
  end
  if not eye.last or now < eye.last or now - eye.last > 1000 then
    eye.at = nil
  end
  eye.last = now
  if not eye.at or now - eye.at >= 170 then
    local timing = self.data.config.interface.cinematic
    if not eye.seed then
      local seed = math.floor(now)
      for i = 1, #eye.actor do
        seed = seed * 31 + eye.actor:byte(i) & 4294967295
      end
      eye.seed = seed
    end
    eye.seed = 1664525 * eye.seed + 1013904223 & 4294967295
    eye.at = now + (timing.blinkRestMs or 2000) + eye.seed / 4294967296 * (timing.blinkJitterMs or 1000)
    return 0
  end
  local age = now - eye.at
  return age < 0 and 0 or age < 46 and 1 or age < 100 and 2 or 3
end

function Screen:bindEyes(node, eye, mirror)
  if not eye or self.popupReduced then
    return
  end
  local sheet = self:sourceTexture(eye.path)
  if not sheet then
    return
  end
  local g = node.graphic
  
  local function paint(ms)
    local pose = self:eyePose(eye, ms)
    if node.eyeIndex == pose and node.eyeMirror == mirror and node.eyeSheet == eye then
      return
    end
    node.eyeIndex, node.eyeMirror, node.eyeSheet = pose, mirror, eye
    g.texture = sheet
    g.uvRect = U.Rect((pose + (mirror and 1 or 0)) * 0.25, 0, mirror and -0.25 or 0.25, 1)
  end
  
  node.eyeIndex = nil
  paint(self.clock or 0)
  if node.eyeEpoch ~= self.eyeEpoch then
    node.eyeEpoch = self.eyeEpoch
    self.animations[#self.animations + 1] = function(ms)
      if node.used and node.eyeSheet == eye then
        paint(ms)
      end
    end
  end
end

local function frameWriter(self, id, pages)
  return function(i, path, x, y, w, h, u, v, uw, vh)
    local page = pages and pages[i]
    if not page then
      local name = id .. "Page" .. i
      local raw = self:node(name, "RawImage", x, y, w, h)
      raw.texture = self:sourceTexture(path)
      raw.uvRect = U.Rect(u, v, uw, vh)
      local eye = self.eyeSheets and self.eyeSheets[path]
      if eye and math.abs(uw) == 1 and vh == 1 then
        self:bindEyes(self.nodes[name], eye, uw < 0)
      end
      if pages then
        pages[i] = {
          node = self.nodes[name],
          w = w,
          h = h,
          u = u,
          v = v,
          uw = uw,
          vh = vh,
          visible = true,
          seen = true
        }
      end
      return
    end
    local node = page.node
    if not page.w then
      node.graphic.texture = self:sourceTexture(path)
    end
    if not page.visible then
      node.go:SetActive(true)
    end
    page.visible, page.seen = true, true
    if node.baseX ~= x or node.baseY ~= -y then
      node.baseX, node.baseY = x, -y
      node.rect.anchoredPosition = U.Vector2(x, -y)
    end
    if page.w ~= w or page.h ~= h then
      page.w, page.h = w, h
      node.rect.sizeDelta = U.Vector2(w, h)
    end
    if page.u ~= u or page.v ~= v or page.uw ~= uw or page.vh ~= vh then
      page.u, page.v, page.uw, page.vh = u, v, uw, vh
      node.graphic.uvRect = U.Rect(u, v, uw, vh)
    end
  end
end

function Screen:frame(id, entry, sx, sy, sw, sh, x, y, w, h, mirror)
  ArtBank.draw(entry, sx, sy, sw, sh, x, y, w, h, mirror, frameWriter(self, id))
end

function Screen:reservePages(id, entry)
  for i = 1, #entry.pages do
    local name = id .. "Page" .. i
    self:node(name, "RawImage", 0, 0, 0, 0)
    self.nodes[name].go:SetActive(false)
  end
end

local function singlePage(texture, path)
  return {
    w = texture.width,
    h = texture.height,
    pages = {
      {
        0,
        0,
        texture.width,
        texture.height,
        path
      }
    }
  }
end

function Screen:orbSheet(texture, key)
  local sheet = singlePage(texture, Art[key])
  sheet.orb = true
  return sheet
end

function Screen:orbIcon(id, key, x, y, size)
  local tex = self:texture(key)
  if not tex then
    return
  end
  self:flipbook(id, self:orbSheet(tex, key), tex.width / 32, 1, self.data.config.interface.orbs.orbCycleMs, x, y, size, size)
end

function Screen:flipbook(id, entry, columns, rows, cycle, x, y, w, h, mirror, offset, lift, localTime, project)
  local celW, celH = entry.w / columns, entry.h / rows
  local pages = {}
  if #entry.pages > 1 or project then
    for i = 1, #entry.pages do
      local name = id .. "Page" .. i
      self:node(name, "RawImage", x, y, 0, 0)
      pages[i] = {
        node = self.nodes[name],
        visible = true
      }
    end
  end
  local emit = frameWriter(self, id, pages)
  local last, lastX, lastY
  
  local function paint(time)
    if localTime then
      time = localTime()
    end
    local px, py = x, y
    if project then
      local dx, dy = project(time)
      if dx == false then
        for _, page in ipairs(pages) do
          if page.visible then
            page.node.go:SetActive(false)
            page.visible = false
          end
        end
        last = nil
        return
      end
      px, py = x + dx, y + dy
    end
    local index
    if entry.orb then
      local ms = self.orbEpoch and math.floor((U.Time.unscaledTime - self.orbEpoch) * 1000000.0 + 0.5) / 1000 or time
      index = math.floor(ms % cycle * (columns * rows) / cycle)
    else
      index = (math.floor(time / cycle * columns * rows) + (offset or 0)) % (columns * rows)
    end
    if lift then
      py = py - lift(time)
    end
    if last == index and lastX == px and lastY == py then
      return
    end
    ArtBank.draw(entry, index % columns * celW, math.floor(index / columns) * celH, celW, celH, px, py, w, h, mirror, emit)
    if #entry.pages > 1 then
      for _, page in pairs(pages) do
        if page.visible and not page.seen then
          page.node.go:SetActive(false)
          page.visible = false
        end
        page.seen = false
      end
    end
    last, lastX, lastY = index, px, py
  end
  
  self.animations[#self.animations + 1] = paint
  paint(self.clock or 0)
end

local function rowByID(rows, id)
  for _, row in ipairs(rows) do
    if row.id == id then
      return row
    end
  end
end

local Early = require("UIBSTower/EarlyInteractions")

function Screen:lever(session, key, t, f, cx, cy, k)
  local sheet = self.bank:lookup("sheet", f.gateOpen and "cut-leverOn" or "cut-lever")
  if not sheet then
    return false
  end
  local x, y = cx - 32 * k, cy - 32 * k
  local pull = session and session.leverPull
  local action = pull and t == pull.tile and (self.clock or 0) - pull.start < 1020 and self.bank:lookup("sheet", "cut-leverAction")
  if not action then
    self:flipbook(key, sheet, 8, 6, 2800, x, y, 64 * k, 64 * k)
    local ready = not f.gateOpen and self.bank:lookup("sheet", "cut-leverReady")
    if ready then
      self:flipbook(key .. "Ready", ready, 8, 6, 2800, x, y, 64 * k, 64 * k)
    end
    return true
  end
  local boss = self.data.config.campaign[f.index + 1].boss
  local sparks = type(boss) == "table" and boss.type and boss.type ~= "owl" and 30 or 12
  local spark = key .. "Spark"
  
  local function cel(name, atlas, index, dx, dy)
    self:frame(name, atlas, index % 8 * 64, index // 8 * 64, 64, 64, x + dx * k, y + dy * k, 64 * k, 64 * k)
  end
  
  local function paint(ms)
    local age = ms - pull.start
    if age < 320 then
      local u = math.max(0, age) / 320
      cel(key, action, math.floor(11 * u * u * (3 - 2 * u) + 0.5), 0, 0)
    else
      cel(key, sheet, math.floor(ms * 48 / 2800) % 48, 0, 0)
    end
    if 320 <= age and age < 1020 then
      cel(spark, action, sparks + math.floor(18 * (age - 320) / 700), 20, -11)
    else
      if not self.fixedOrder then
        self:node(spark .. "Page1", "RawImage", x, y, 0, 0)
      end
      local n = self.nodes[spark .. "Page1"]
      if n and n.go.activeSelf then
        n.go:SetActive(false)
      end
    end
  end
  
  paint(self.clock or 0)
  self.animations[#self.animations + 1] = paint
  return true
end

local stationaryNpc = {
  whiteCrow = {
    "whiteCrow",
    0,
    0,
    48,
    48,
    12,
    0
  },
  polarBear = {
    "whiteBear",
    15,
    11,
    33,
    41,
    20,
    15
  }
}

function Screen:springActor(key, t, x, y, k)
  local cfg = self.data.config
  local dry = (t.usesSpent or 0) >= cfg.depth.springUses
  local loop = not dry and not cfg.loot.sprites.spring
  local sheet = self.bank:lookup("image", loop and "lifeSpringLoop" or dry and "loot-springDry" or "loot-spring")
  if not sheet then
    return false
  end
  if loop and not self.popupReduced then
    self:flipbook(key, sheet, 8, 6, cfg.depth.springCycleMs, x, y, 72 * k, 72 * k)
  else
    self:frame(key, sheet, 0, 0, loop and 72 or sheet.w, loop and 72 or sheet.h, x, y, 72 * k, 72 * k)
  end
  return true
end

function Screen:stationaryActor(key, kind, x, y, k)
  local crop = stationaryNpc[kind]
  if not crop then
    return false
  end
  local art, sx, sy, w, h, dx, dy = table.unpack(crop)
  local image = self.bank:lookup("image", art)
  if not image then
    return false
  end
  self:frame(key .. art .. dx, image, sx, sy, w, h, x + dx * k, y + dy * k, w * k, h * k)
  return true
end

function Screen:emptyStein()
  if not self.cellarMug then
    local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    local path = "BSTower/art/scene-fx/emptyStein.bytes"
    self.cellarMug = pixelTexture(72, 72, assert(get(ResManager, path, self.key, false)).bytes)
    ResManager:UnloadRes(path, false, self.key)
  end
  return self.cellarMug
end

local cellarPath = "BSTower/art/scene-fx/wineCellar.bytes"

function Screen:cellarAtlas()
  if not self.cellarSheet then
    local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    local m = self.data.catalog.scene.lighting.wineCellar.motion
    local raw = assert(get(ResManager, cellarPath, self.key, false)).bytes
    self.cellarSheet = pixelTexture(m.atlasWidth, m.atlasHeight, raw)
    ResManager:UnloadRes(cellarPath, false, self.key)
    local wood = {}
    for i = 1, 72 do
      local at = (m.atlasHeight - 72 + i - 1) * m.atlasWidth * 4
      local a, b = raw:sub(at + 1, at + 288), raw:sub(at + 289, at + 576)
      wood[i], wood[i + 72] = b .. a, a .. b
    end
    self.cellarWood = pixelTexture(144, 144, table.concat(wood))
    self.cellarWood.wrapMode = U.TextureWrapMode.Repeat
  end
  return self.cellarSheet
end

function Screen:cellarTile(id, i, x, y, k)
  self:image("Cellar" .. id, self:cellarAtlas(), x, y, 72 * k, 72 * k, i % 6 * 72, math.floor(i / 6) * 72, 72, 72)
end

function Screen:wineAtlas()
  if not self.wineSheet then
    local a = self.data.config.wineCellar.pool
    local path = "BSTower/art/scene-fx/winePool.bytes"
    local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    self.wineSheet = pixelTexture(a.width * a.cols, a.height * (a.frames // a.cols), assert(get(ResManager, path, self.key, false)).bytes)
    ResManager:UnloadRes(path, false, self.key)
  end
  return self.wineSheet
end

function Screen:prepareSky(kind)
  if self.data.config.interface.sceneShadow.ambient > 0 then
    BoardLights.skyTexture(self, pixelTexture, kind, true)
  end
end

function Screen:prepareCellar()
  self:cellarAtlas()
  coroutine.yield()
  if self.data.config.wineCellar.variant == "pool" then
    self:wineAtlas()
    coroutine.yield()
    self:wineRim()
    coroutine.yield()
  end
  self:prepareSky("wineCellar")
end

function Screen:winePatch(id, name, x, y, phase, flip, scale, gate)
  local a = self.data.config.wineCellar.pool
  local u, v, w, h = table.unpack(a.patches[name])
  local l = self.layout
  local k = l.size / 576
  local size = (scale or 1) * k
  local key = "WinePool" .. id
  local left, top = l.x + math.floor(x + 0.5) * k, l.y + math.floor(y + 0.5) * k
  if gate then
    left, top, size = gate.x, gate.y, gate.k
  end
  local g = self:node(key, "RawImage", left, top, w * size, h * size)
  local n = self.nodes[key]
  g.texture = self:wineAtlas()
  if n.poolClock ~= self.animations then
    n.poolClock = self.animations
    local tw, th = self.wineSheet.width, self.wineSheet.height
    local last = -1
    
    local function advance(ms)
      local f = (math.floor(ms * a.frames / a.period) + (phase or 0)) % a.frames
      if f == last then
        return
      end
      last = f
      g.uvRect = U.Rect((u + f % a.cols * a.width + (flip and w or 0)) / tw, 1 - (v + f // a.cols * a.height + h) / th, (flip and -w or w) / tw, h / th)
    end
    
    self.animations[#self.animations + 1] = advance
    advance(self.clock or 0)
  end
end

function Screen:cellarGate(key, x, y, k)
  local gate = {
    x = x,
    y = y,
    k = k
  }
  if key ~= "ExitGate" then
    gate.x, gate.y, gate.k = x + 4.32 * k, y - 6.24 * k, 0.88 * k
  end
  self:winePatch(key, "cellarGate", 0, 0, 0, false, 1, gate)
end

function Screen.wineContact(ui, x, y, court)
  if court then
    local u, v = math.floor((x + 0.5) / 2), math.floor((y + 0.5) / 2)
    return 36 <= v and v < 252 and ((u - 143.5) / 123.5) ^ 2 + ((v - 146.5) / 100.5) ^ 2 >= 1
  end
  return ui.data.config.wineCellar.variant == "pool" and 165 <= x and x <= 411 and 85 <= y and y <= 558
end

local function wineStencil(ui, key, x, y, w, h)
  local l = ui.layout
  local k = l.size / 576
  local left, top = math.max(0, math.floor(x / 2) * 2), math.max(72, math.floor(y / 2) * 2)
  local right, bottom = math.min(576, math.ceil((x + w) / 2) * 2), math.min(504, math.ceil((y + h) / 2) * 2)
  local g = ui:node(key, "RawImage", l.x + left * k, l.y + top * k, (right - left) * k, (bottom - top) * k)
  local node = ui.nodes[key]
  local sheet = ui:wineRim()
  if not node.stencil then
    g.texture = sheet
    node.stencil = node.go:AddComponent(typeof(UI.Mask))
    node.stencil.showMaskGraphic = false
  end
  g.uvRect = U.Rect(left / (2 * sheet.width), 1 - bottom / (2 * sheet.height), (right - left) / (2 * sheet.width), (bottom - top) / (2 * sheet.height))
  ui.clipParent = node.rect
  return left, top
end

function Screen:courtFireReflection(key, p, hearth)
  local source = self.nodes[key]
  if not (source and source.used) or not source.graphic.texture then
    return
  end
  local tall = not hearth and not self.data.config.loot.sprites.courtBrazier
  local fire = {
    hearth = hearth,
    height = tall and 136 or 72,
    step = tall and 7 or 6
  }
  local k = self.layout.size / 576
  
  local function sample()
    fire.uv = source.graphic.uvRect
    fire.shift = (source.rect.anchoredPosition.x - source.baseX) / k
  end
  
  self.animations[#self.animations + 1] = sample
  sample()
  self:wineReflection("Fire" .. p .. "_", source.graphic.texture, p % 8 * 72 + 36, math.floor(p / 8) * 72 + (hearth and 57 or 69), p, 0, 0, 72, hearth and 57 or fire.height - 3, false, nil, true, fire)
end

function Screen:wineReflection(id, tex, x, y, phase, sx, sy, w, sole, flip, guest, court, fire)
  local pool = self.data.config.wineCellar.pool
  local l = self.layout
  local k = l.size / 576
  local limit = (court or 204 <= x and x <= 372) and 504 or 576
  local hearth = fire and fire.hearth
  local band, step = 3, fire and fire.step or 6
  local wet = hearth or self:wineContact(x, y, court)
  local parent = self.boardLayer
  if self.sortBoard and self.boardLayers then
    self.boardLayer = self.boardLayers.shadow
  end
  local clip = self.clipParent
  local ox, oy = l.x, l.y
  if court and not wet then
    local mask = self.nodes["WineMirrorMask" .. id]
    if mask and mask.go.activeSelf then
      mask.go:SetActive(false)
    end
  elseif court and not hearth then
    local left, top = wineStencil(self, "WineMirrorMask" .. id, x - w / 2 - 10, y, w + 20, 36)
    ox, oy = -left * k, -top * k
  end
  local tw, th = tex.width, tex.height
  for i = 0, hearth and 8 or 11 do
    local key = "WineReflection" .. id .. i
    local top = y + i * band
    local src = sole - (i + 1) * step
    local node = self.nodes[key]
    if not wet or limit < top + band or src < 0 and (not guest or not guest.jumping) then
      if node and node.reflectX then
        node.reflectX = nil
        node.go:SetActive(false)
      end
    else
      do
        local g
        local reuse = node and node.reflectClock == self.animations and node.boardParent == self.boardLayer and self.sortBoard and node.reflectWidth == w and node.clipParent == self.clipParent
        if reuse then
          g = node.graphic
          if not node.reflectX then
            node.go:SetActive(true)
          end
        else
          g = self:node(key, "RawImage", ox + x * k, oy + (top + band / 2) * k, (guest and band or w) * k, (guest and w or band) * k)
          node = self.nodes[key]
          node.rect.pivot = U.Vector2(0.5, 0.5)
          node.reflectWidth, node.lastWave, node.reflectLift = w, nil, nil
        end
        node.reflectX, node.reflectY = x, top
        node.reflectOX, node.reflectOY = ox, oy
        if not reuse or node.reflectTex ~= tex or node.reflectSX ~= sx or node.reflectSY ~= sy or node.reflectFlip ~= flip or node.reflectSrc ~= src then
          node.reflectTex, node.reflectSX, node.reflectSY, node.reflectFlip, node.reflectSrc = tex, sx, sy, flip, src
          g.texture = tex
          if fire then
            node.fireU, node.fireV = nil, nil
          elseif guest then
            node.rect.localEulerAngles = U.Vector3(0, 0, -90)
            g.enabled = true
            g.uvRect = U.Rect((src + step) / 72, 0, -step / 72, 1)
          else
            g.uvRect = U.Rect(((sx or 0) + (flip and w or 0)) / tw, 1 - ((sy or 0) + src) / th, (flip and -w or w) / tw, -6 / th)
          end
        end
        if node.reflectClock ~= self.animations then
          node.reflectClock = self.animations
          
          function node.moveReflection(ms)
            if not node.reflectX then
              return
            end
            local tick = math.floor(ms * pool.frames / pool.period)
            local wetY = node.reflectY
            if guest and guest.jumping and node.reflectLift ~= guest.lift then
              node.reflectLift = guest.lift
              local edge = src + guest.lift + step
              g.enabled = 0 < edge and edge - step < 72
              if g.enabled then
                g.uvRect = U.Rect(edge / 72, 0, -step / 72, 1)
              end
            end
            local wetX = node.reflectX
            if fire then
              wetX = wetX + fire.shift
              local uv = fire.uv
              if node.fireU ~= uv.x or node.fireV ~= uv.y then
                node.fireU, node.fireV = uv.x, uv.y
                g.uvRect = U.Rect(uv.x, uv.y + uv.height * (1 - src / fire.height), uv.width, -uv.height * step / fire.height)
              end
            end
            if tick == node.lastWave and node.lastX == wetX and node.lastY == wetY then
              return
            end
            node.lastWave, node.lastX, node.lastY = tick, wetX, wetY
            local t = (tick + phase) * math.pi * 2 / pool.frames
            local wave = (0.7 + i * 0.21) * math.sin(2 * t + i * 0.96) + math.sin(i * 2.1 - t)
            local dx = math.floor(0.5 + (hearth and 0.4 or 1) * wave)
            node.rect.anchoredPosition = U.Vector2(node.reflectOX + (wetX + dx) * k, -node.reflectOY - (wetY + band / 2) * k)
            g.color = U.Color(1, 1, 1, (hearth and 0.46 - i * 0.025 or 0.44 - i * 0.022) * (0.85 + 0.15 * math.sin(i * 2 + t)))
          end
          
          self.animations[#self.animations + 1] = node.moveReflection
        end
        node.moveReflection(self.clock or 0)
      end
    end
  end
  self.boardLayer, self.clipParent = parent, clip
end

function Screen:wineWake(id, x, y, front, phase, court)
  local name = front and "toe" or "wake"
  if not self:wineContact(x, y, court) then
    local old = self.nodes["WinePool" .. id .. name]
    if old then
      old.go:SetActive(false)
    end
    local mask = court and self.nodes["WineWakeMask" .. id .. name]
    if mask and mask.go.activeSelf then
      mask.go:SetActive(false)
    end
    return
  end
  local clip = self.clipParent
  local left, top = x - 43, y - 17
  if court then
    local a = self.data.config.wineCellar.pool.patches[name]
    local ox, oy = wineStencil(self, "WineWakeMask" .. id .. name, left, top, a[3], a[4])
    local k = self.layout.size / 576
    self:winePatch(id .. name, name, left, top, phase, nil, nil, {
      x = (left - ox) * k,
      y = (top - oy) * k,
      k = k
    })
  else
    self:winePatch(id .. name, name, left, top, phase)
  end
  self.clipParent = clip
  return self.nodes["WinePool" .. id .. name]
end

local function cellarGround(ui, f, k)
  if ui.warmSanctum and ui.warmSanctum.index == f.index then
    ui.warmSanctum, ui.warmTarget = nil, nil
  end
  local l = ui.layout
  local room = ui.data.config.wineCellar
  local wet = room.variant == "pool"
  
  local function visible(p)
    if 8 <= p and (p % 8 == 0 or p % 8 == 7) then
      return f.grid[p + 1].cellarProp ~= nil
    end
    if wet and 8 <= p and p % 8 >= 2 and p % 8 <= 5 then
      return false
    end
    return p < 8 or p == f.start or f.grid[p + 1].kind == "empty"
  end
  
  ui:cellarAtlas()
  ui:image("CellarWood", ui.cellarWood, l.x, l.y, l.size, l.size, 0, 0, 576, 576)
  if not wet then
    for row = 0, 7 do
      for col = 2, 5 do
        ui:cellarTile("Runner" .. row * 8 + col, col == 2 and 3 or col == 5 and 4 or 2, l.x + col * 72 * k, l.y + row * 72 * k, k)
      end
    end
  end
  for _, a in ipairs(ui.data.config.wineCellar.props) do
    local p, i = a[1], a[2]
    local x, y = l.x + p % 8 * 72 * k, l.y + p // 8 * 72 * k
    if visible(p) then
      local lift = 56 <= p and i == 8 and ui.data.catalog.scene.lighting.wineCellar.cornerLift or 0
      y = y - lift * k
      if 8 <= p then
        BoardShadows.cellar(ui, p, "tile" .. i, lift)
      end
      if i == 14 and f.grid[p + 1].drained then
        ui:image("Dressing" .. p, ui:emptyStein(), x, y, 72 * k, 72 * k, 0, 0, 72, 72)
      else
        ui:cellarTile("Dressing" .. p, i == 9 and 6 or i, x, y, k)
      end
    end
  end
  if wet then
    for i, a in ipairs(room.pool.surface) do
      if a[1] ~= "threshold" then
        ui:winePatch("Base" .. i, table.unpack(a))
      end
    end
    ui:wineFilm("CellarOverflow", l.x + f.start % 8 * 72 * k, l.y + f.start // 8 * 72 * k, k, nil, "wood")
  end
  for p = 0, 7 do
    BoardShadows.cellar(ui, p, "wall")
  end
  BoardLights.sky(ui, f, pixelTexture, "CellarSky", "wineCellar")
  for _, a in ipairs(ui.data.config.wineCellar.props) do
    local p = a[1]
    if visible(p) and a[2] ~= 9 and (a[2] ~= 14 or not f.grid[p + 1].drained) then
      BoardLights.cellarDetail(ui, pixelTexture, ui:cellarAtlas(), p, a[2])
    end
  end
end

function Screen:cellarBattle(session, f, k)
  cellarGround(self, f, k)
  local l = self.layout
  for i, t in ipairs(f.grid) do
    if t.barrel then
      local p = i - 1
      self:floorObject(t, f, p, t.kind, l.x + p % 8 * 72 * k, l.y + p // 8 * 72 * k, k, nil, session)
    end
  end
end

function Screen:wineRim()
  if not self.rimSheet then
    local path = "BSTower/art/scene-fx/wineRim.bytes"
    local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    self.rimSheet = pixelTexture(1728, 1408, assert(get(ResManager, path, self.key, false)).bytes)
    ResManager:UnloadRes(path, false, self.key)
  end
  return self.rimSheet
end

function Screen:wineFilm(key, x, y, k, age, stairs, layer)
  local pool = self.data.config.wineCellar.pool
  local u = stairs == "wood" and 168 or stairs and 96 or 0
  local sw, sh = stairs and 72 or age and 96 or 288, (stairs or age) and 64 or 288
  if stairs == "sill" then
    u, sw, sh = 240, 48, 24
  end
  local scale = (stairs or age) and k or 2 * k
  local top = layer == "front" and 44 or 0
  sh = (layer == "back" and 44 or sh) - top
  local g = self:node(key, "RawImage", x, y + top * scale, sw * scale, sh * scale)
  g.texture = self:wineRim()
  local previous
  
  local function advance(ms)
    local frame = age and math.max(0, math.min(23, math.floor(age() * 24))) or math.floor(ms * pool.frames / pool.period) % pool.frames
    if frame == previous then
      return
    end
    previous = frame
    g.uvRect = U.Rect((frame % 6 * 288 + u) / 1728, 1 - (frame // 6 * 352 + ((age or stairs) and 288 or 0) + top + sh) / 1408, sw / 1728, sh / 1408)
  end
  
  self.animations[#self.animations + 1] = advance
  advance(self.clock or 0)
end

function Screen:cellarGuest(session, f, p, x, y, k)
  local art = StageStory.mabelArt(self.data.config, session.world)
  local tex = self:sourceTexture(self.bank:lookup("image", art).pages[1][5])
  local cx, feet = p % 8 * 72 + 36, p // 8 * 72 + 60
  if session.world.state.rushCleared then
    if art == "mabelJK" then
      self:image("CellarStanding", tex, x, y, 72 * k, 72 * k)
      return
    end
    self:wineWake("Returned", cx, feet - 66, false, 8)
    self:image("CellarReturned", tex, x, y - 74 * k, 72 * k, 72 * k)
    self:wineWake("Returned", cx, feet - 66, true, 8)
    return
  end
  local wet = self:wineContact(cx, feet)
  local cut = wet and 47 or 72
  local jumping = session.dialogId == "lastDecline" and session.opening ~= nil and (not session.params or not session.params.reducedMotion)
  local guest = {jumping = jumping, lift = 0}
  if jumping then
    local function sample()
      local age = math.max(0, session.elapsedMs - session.lineStarted)
      
      local phase = age % 400 / 400
      guest.lift = math.floor(216 * phase * (1 - phase) + 0.5)
    end
    
    self.animations[#self.animations + 1] = sample
    sample()
  end
  self:wineReflection("Guest", tex, cx, feet, 8, 0, 0, 72, cut, false, guest)
  self:wineWake("Guest", cx, feet, false, 8)
  
  local function strip(id, at, src, width, depth, opacity)
    self:image(id, tex, x + 36 * k, y + at * k, depth * k, 72 * k, src * tex.width / 72, 0, width * tex.width / 72, tex.height)
    local node = self.nodes[id]
    node.rect.pivot = U.Vector2(0.5, 0.5)
    node.rect.localEulerAngles = U.Vector3(0, 0, -90)
    node.graphic.color = U.Color(1, 1, 1, opacity)
    node.graphic.enabled = true
    return node
  end
  
  local body = strip("CellarGuest", wet and 60 - cut / 2 or 39, 0, cut, cut, 1)
  local under = wet and strip("CellarGuestUnder", 61.5, cut, 4, 3, 0.32)
  if jumping then
    local last
    
    local function pose(node, at, src, width, depth)
      node.rect.anchoredPosition = U.Vector2(x + 36 * k, -y - at * k)
      node.rect.sizeDelta = U.Vector2(depth * k, 72 * k)
      node.graphic.uvRect = U.Rect(src / 72, 0, width / 72, 1)
    end
    
    local function bounce()
      if last == guest.lift then
        return
      end
      last = guest.lift
      local depth = cut + last
      local visible = math.min(72, depth)
      pose(body, wet and 60 - depth + visible / 2 or 39 - last, 0, visible, visible)
      if under then
        local width = math.min(4, 72 - visible)
        under.graphic.enabled = 0 < width
        if 0 < width then
          pose(under, 60 + width * 0.375, visible, width, width * 0.75)
        end
      end
    end
    
    self.animations[#self.animations + 1] = bounce
    bounce()
  end
  self:wineWake("Guest", cx, feet, true, 8)
end

function Screen:floorObject(t, f, p, id, x, y, k, beat, session, fallingPrize)
  local kind = t.kind
  if t.decoration and BoardLights.decoration(self, t, f, p, x, y, k, beat) then
    return true
  end
  if kind == "bloodWriting" and session then
    return Writing.ground(self, session, p, t)
  end
  local key = (fallingPrize and "CombatPrize" or "Object") .. p
  local pending = session and session.fieldFalls and session.fieldFalls[p]
  if pending and pending.tile == t then
    fallingPrize = pending
  end
  local court = session and session.courtPrize
  if court and court.seat == p and court.tile == t then
    fallingPrize = court
  end
  local cfg, bank = self.data.config, self.bank
  
  local function groundLift(ms)
    if session and session.params and session.params.reducedMotion then
      return 0
    end
    local phase = (p % 8 * 72 + 36) * 0.037 + (math.floor(p / 8) * 72 + 36) * 0.018
    return k * math.floor(2 + cfg.interface.sceneShadow.idleLiftPx * (1 - math.cos(ms * 2 * math.pi / 2400 + phase)) + 0.5)
  end
  
  local function still(art, sx, sy, sw, sh, dx, dy, dw, dh)
    local image = bank:lookup("image", art)
    if not image then
      return false
    end
    self:frame(key .. art .. dx, image, sx, sy, sw or image.w, sh or image.h, x + dx * k, y + dy * k, dw * k, dh * k)
    return true
  end
  
  if t.barrel then
    BoardShadows.cellar(self, p, "tile17")
    self:cellarTile("Barrel" .. p, 17, x, y, k)
    if cfg.wineCellar.variant == "pool" then
      for i, a in ipairs(cfg.wineCellar.pool.spigots) do
        if a[7] == p then
          self:winePatch("Spout" .. i, table.unpack(a, 1, 6))
        end
      end
    end
    return true
  end
  if f.cellar and p == f.mabelSeat and kind == "mabelRest" and not session.world:cellarReunion() then
    self:cellarGuest(session, f, p, x, y, k)
    return true
  end
  if kind == "sanctumClot" then
    return still("loot-sanctumClot", 0, 0, 72, 72, 0, 0, 72, 72)
  end
  if kind == "ironMaiden" and not cfg.loot.sprites.ironMaiden then
    still("loot-ironMaiden", 0, 0, 96, 96, -12, -23, 96, 96)
    self:flipbook(key .. "Drip", bank:lookup("image", "ironMaidenDrip"), 48, 1, 3000, x - 12 * k, y - 23 * k, 96 * k, 108 * k)
    return true
  end
  if kind == "down" and id ~= "campfireLoop" then
    if f.terminalRoom == "arena" then
      self:wineFilm("CourtOverflow", x, y, k, nil, "stone")
    end
    return true
  elseif kind == "empty" and t.openGate and (Masonry.randomSanctum(f) or f.terminalRoom == "blood") then
    return still("loot-sanctumRailGateOpen", 0, 0, 72, 72, 0, 0, 72, 72)
  end
  if stationaryNpc[kind] then
    return self:stationaryActor(key, kind, x, y, k)
  end
  if t.decoration == "memoryBear" or t.decoration == "greenBear" or t.decoration == "whiteBear" then
    local drawn = still(t.decoration, 15, 11, 33, 41, 20, 15, 33, 41)
    if drawn and session then
      Early.animateBear(self, session, p, key .. t.decoration .. "20", bank:lookup("image", t.decoration), fallingPrize, groundLift)
    end
    return drawn
  elseif (t.prisonGate or t.openGate) and kind == "empty" then
    local door = bank:lookup("image", "loot-prisonGate")
    if not door then
      return false
    end
    for _, dx in ipairs({0, 58}) do
      self:frame(key .. dx, door, dx, 0, 14, 72, x + dx * k, y, 14 * k, 72 * k)
    end
    return true
  elseif kind == "fallenHero" or kind == "karlLetter" then
    local drawn = self:fallenActor(key, kind, x + 36 * k, y + 70 * k, k)
    if drawn and session then
      Writing.corpse(self, p, t)
    end
    return drawn
  elseif kind == "storyDiary" then
    local entry = cfg.clues[t.fragment]
    local icon = entry and self.data.catalog.scene.clueIcons[entry.category] or "sabinaDiary"
    if not session then
      return still(icon, 0, 0, nil, nil, 4, 4, 64, 64)
    end
    local area = bank:lookup("image", icon)
    if not area then
      return false
    end
    if fallingPrize then
      Early.fallingPrize(self, session, p, area, 1, 1, 2400, 64, fallingPrize, key, 0, groundLift)
    else
      self:flipbook(key, area, 1, 1, 2400, x + 4 * k, y + 4 * k, 64 * k, 64 * k, false, 0, groundLift)
    end
    return true
  elseif kind == "nordenWatch" then
    if not f.nordenDone then
      return true
    end
    return Norden.item(self, key, "rabbitChest", x + 12 * k, y + 12 * k, 48 * k) or still("loot-rabbitChest", 0, 0, nil, nil, 12, 12, 48, 48)
  elseif kind == "rabbitDrop" and not fallingPrize then
    if t.id == "candy" and Early.fallingCandy(self, session, p, key, x, y, k, groundLift) then
      return true
    end
    local watch = t.id == "rabbitWatch"
    local dx, dy, size = watch and 13 or 12, watch and 14 or 12, watch and 46 or 48
    return Norden.item(self, key, t.id, x + dx * k, y + dy * k, size * k, nil, groundLift) or still("loot-" .. t.id, 0, 0, nil, nil, dx, dy, size, size)
  elseif kind == "livia" and beat and beat.id == "liviaArrival" and beat.seat == p then
    return Story.drawLesson(self, beat, key .. "Livia", x, y, k)
  elseif StoryFilm.isRemnant(kind) then
    return StoryFilm.remnant(self, key, kind, t.state, x + 36 * k, y + 70 * k, k)
  elseif kind == "merchant" or t.eighthGuest and f.eighthVisit then
    return Finia.guest(self, f, p, key .. "Finia", x, y, k, beat)
  elseif kind == "spring" then
    return self:springActor(key, t, x, y, k)
  elseif kind == "altar" then
    if t.used then
      return still("loot-altarSpent", 0, 0, nil, nil, 0, 0, 72, 72)
    end
    local sheet = bank:lookup("sheet", "altar-eye")
    if sheet then
      self:flipbook(key, sheet, 8, 12, cfg.vitality.altar.cycleMs, x, y, 72 * k, 72 * k)
      return true
    end
  elseif kind == "lever" then
    return self:lever(session, key, t, f, x + 36 * k, y + 36 * k, k)
  end
  if not self.floorLoot[kind] and kind ~= "bearDrop" and t.type ~= "yellowSoul" then
    return false
  end
  local size, dx, dy, phase, cycle = 48, 0, 0, 0, 2800
  local rows, cols = 6, 8
  if kind == "book" then
    local book = t.book == "spellblade" and cfg.loot.spellblade or rowByID(cfg.recipes, t.book)
    id = book and book.category == "holyBooks" and "holyBook" or "grimoire"
    dy = -5
  elseif kind == "rabbitDrop" then
    id, cycle = t.id, 2400
  elseif kind == "bearDrop" then
    local supply = rowByID(cfg.loot.supplies, t.id)
    id = supply and supply.art or t.id
  elseif kind == "gearDrop" then
    local gear = t.gear and rowByID(cfg.loot.gear, t.gear[1])
    if not gear then
      return false
    end
    id, size = gear.art, 44
    cycle = gear.fxCycleMs or self.data.catalog.fieldDefaults.gearFxCycleMs
  elseif kind == "gem" or kind == "soulFragment" then
    phase = StatSouls.phase(p)
  elseif t.type == "yellowSoul" then
    id = "gemYellow"
  elseif kind == "orb" then
    local orb = self:texture(id)
    if not orb then
      return false
    end
    cols, rows, size, cycle = orb.width / 32, 1, 32, cfg.interface.orbs.orbCycleMs
  end
  if not id or id == "rabbitWatch" then
    return false
  end
  local area = kind == "orb" and self:orbSheet(self:texture(id), id) or not cfg.loot.sprites[id] and bank:lookup("sheet", "cut-" .. id)
  if not area then
    area = bank:lookup("image", "loot-" .. id)
    rows, cols = 1, 1
  end
  if not area then
    return false
  end
  if t.traceWine and session and session.wineRise then
    local rise = session.wineRise
    
    local function fraction()
      local u = math.min(1, math.max(0, (session.elapsedMs - rise.start) / 1750))
      return u * u * (3 - 2 * u)
    end
    
    local page = area.pages[1]
    local tex = self:sourceTexture(page[5])
    local g = self:node("SurfacingWine", "RawImage", x + 12 * k, y + 54 * k, 48 * k, 0)
    local rect = self.nodes.SurfacingWine.rect
    g.texture = tex
    local last
    
    local function draw()
      local h = math.max(0, 42 - math.floor(46 * (1 - fraction()) + 0.5))
      if h == last then
        return
      end
      last = h
      place(rect, x + 12 * k, y + (54 - h) * k, 48 * k, h * k)
      local dh = h * area.h / (rows * 48)
      g.uvRect = U.Rect(0, 1 - dh / tex.height, area.w / (cols * tex.width), dh / tex.height)
    end
    
    draw()
    self.animations[#self.animations + 1] = draw
    self:wineFilm("BottleSplash", x - 12 * k, y + 11 * k, k, fraction)
    return true
  end
  if kind == "bearDrop" and session and session.bearSearch and session.bearSearch.seat == p then
    Early.fallingPrize(self, session, p, area, cols, rows, cycle, size, session.bearSearch, "SearchPrize", 0, groundLift)
    return true
  end
  if fallingPrize then
    Early.fallingPrize(self, session, p, area, cols, rows, cycle, size, fallingPrize, key, dy, not kind:match("Chest$") and groundLift, phase)
    return true
  end
  local hit = t.maidenBook and session and session.maidenBreak
  if hit and hit.p == p and hit.released then
    Early.fallingPrize(self, session, p, area, cols, rows, cycle, size, hit, key, dy, groundLift)
    return true
  end
  local lift
  if not kind:match("Chest$") and t.type ~= "yellowSoul" then
    lift = groundLift
  end
  self:flipbook(key, area, cols, rows, cycle, x + (36 + dx - size / 2) * k, y + (36 + dy - size / 2) * k, size * k, size * k, false, phase, lift)
  return true
end

function Screen:paintAnimations(time, first)
  self.fixedOrder = true
  local animations = self.animations or {}
  for i = first or 1, #animations do
    animations[i](time)
  end
  self.fixedOrder = false
end

function Screen:animate(delta)
  self.clock = (self.clock or 0) + delta * 1000
  self:paintAnimations(self.clock)
end

local pixelFXCompositePath = "BSTower/art/scene-fx/PixelFXComposite"

function Screen:image(id, texture, x, y, w, h, sx, sy, sw, sh, mirror, premultiplied, aim)
  if not texture then
    return
  end
  local g = self:node(id, "RawImage", x, y, w, h)
  g.texture = texture
  local node = self.nodes[id]
  if premultiplied == true ~= (node.pixelFXComposite == true) then
    node.enemyContact = nil
  end
  if not aim and node.castAim then
    node.castAim = nil
    g.material = nil
    node.pixelFXComposite = nil
  end
  if premultiplied or aim then
    if not self.pixelFXComposite then
      local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.Material))
      self.pixelFXComposite = assert(read(ResManager, pixelFXCompositePath, self.key, false))
    end
    if not node.pixelFXComposite then
      g.material = self.pixelFXComposite
      node.pixelFXComposite = true
    end
  elseif node.pixelFXComposite then
    g.material = nil
    node.pixelFXComposite = nil
  end
  if id == "Hero" then
    g.color = U.Color(1, 1, 1, 1)
  end
  local tw, th = texture.width, texture.height
  sx, sy, sw, sh = sx or 0, sy or 0, sw or tw, sh or th
  g.uvRect = U.Rect((sx + (mirror and sw or 0)) / tw, 1 - (sy + sh) / th, (mirror and -sw or sw) / tw, sh / th)
end

function Screen:castPath(id, aim, film, fx, fy, flipX, flipY)
  local node = self.nodes[id]
  if node.castAim == aim then
    return
  end
  self.castMaterials = self.castMaterials or {}
  local mat = self.castMaterials[id]
  if not mat then
    mat = U.Material(self.pixelFXComposite)
    self.castMaterials[id] = mat
  end
  local w, h = film.w, film.h
  local sx, sy = flipX and -w or w, flipY and h or -h
  local x, y = fx + (flipX and w or 0), fy + (flipY and 0 or h)
  mat:SetVector("_CastAxis", U.Vector4(aim.ax * sx / aim.gap, aim.ay * sy / aim.gap, (aim.ax * x + aim.ay * y - aim.edge) / aim.gap, 1))
  mat:SetVector("_CastShift", U.Vector4(aim.x / sx, aim.y / sy, film.premultiplied and 0 or 1, w == 576 and h == 576 and 1 or 0))
  node.graphic.material = mat
  node.castAim = aim
end

function Screen:filmMargins(id, left, top, right, bottom, w, h)
  local node = self.nodes[id]
  local source = node.graphic
  
  local function strip(slot, x, y, width, height)
    local part = node.margins and node.margins[slot]
    if width <= 0 or height <= 0 then
      if part then
        part.go:SetActive(false)
      end
      return
    end
    if not part then
      local go, rect = element(node.rect, "FilmMargin" .. slot)
      local g = go:AddComponent(typeof(UI.RawImage))
      g.raycastTarget = false
      g.uvRect = U.Rect(0, 0, 0.001736111111111111, 0.001736111111111111)
      part = {
        go = go,
        rect = rect,
        graphic = g
      }
      node.margins = node.margins or {}
      node.margins[slot] = part
    end
    place(part.rect, x, y, width, height)
    part.graphic.texture = source.texture
    part.graphic.material = node.castAim and self.pixelFXComposite or source.material
    part.graphic.color = source.color
    if not part.go.activeSelf then
      part.go:SetActive(true)
    end
  end
  
  strip(1, -left, -top, left + w + right, top)
  strip(2, -left, h, left + w + right, bottom)
  strip(3, -left, 0, left, h)
  strip(4, w, 0, right, h)
end

local blurPath = "BSTower/art/scene-fx/ModalBlur"

function Screen:modalBackdrop(id, blur)
  local g = self:box(id, 0, 0, self.layout.width, self.layout.height, U.Color(0, 0, 0, self.data.config.interface.pauseMenu.backdropPercent / 100))
  if blur and self.blurSource == nil then
    local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.Material))
    local ok, material = pcall(get, ResManager, blurPath, self.key, false)
    self.blurSource = ok and material or false
  end
  g.material = blur and self.blurSource or nil
end

local enemyContactPath = "BSTower/art/scene-fx/EnemyContact"

function Screen:enemyContact(node, flash)
  if node.kind ~= "RawImage" then
    return
  end
  if flash == 0 then
    if node.enemyContact then
      node.graphic.material = node.pixelFXComposite and self.pixelFXComposite or nil
      node.enemyContact = nil
    end
    return
  end
  local key = flash + (node.pixelFXComposite and 2 or 0)
  if node.enemyContact == key then
    return
  end
  if not self.enemyContactMaterials then
    local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.Material))
    self.enemyContactSource = assert(read(ResManager, enemyContactPath, self.key, false))
    self.enemyContactMaterials = {}
  end
  local mat = self.enemyContactMaterials[key]
  if not mat then
    mat = U.Material(self.enemyContactSource)
    mat:SetVector("_Contact", U.Vector4(flash == 1 and 1 or 0, node.pixelFXComposite and 1 or 0, 0, 0))
    self.enemyContactMaterials[key] = mat
  end
  node.graphic.material = mat
  node.enemyContact = key
end

function Screen:fallenActor(key, kind, centerX, feet, scale)
  local art = kind == "karlLetter" and "karlFallen" or "fallenHero"
  local actor = self.bank:lookup("image", art)
  if not actor then
    return false
  end
  local half = math.floor(actor.w / 2)
  self:frame(key .. art .. 36 - half, actor, 0, 0, actor.w, actor.h, centerX - half * scale, feet - actor.h * scale, actor.w * scale, actor.h * scale)
  return true
end

function Screen:fallenHero(id, centerX, feet, scale)
  local entry = self.bank:lookup("image", self.data.config.heroes.active .. "Fallen")
  if entry then
    self:image(id, self:sourceTexture(entry.pages[1][5]), centerX - math.floor(entry.w / 2) * scale, feet - entry.h * scale, entry.w * scale, entry.h * scale)
  end
end

function Screen:buttonInk(active, exit)
  return active and menuGold or menuActionColor(self, exit)
end

function Screen:button(id, label, x, y, w, h, size, active, focusOwner, kind)
  if kind == "entry" then
    self:entryAction(focusOwner, id, label, x, y, w, h, size)
    return
  end
  local exit = kind == "exit" or id == "dismiss" or id:match("%.back$") or id:match("%.close$") or label == self:text("leave")
  local ink
  if kind == "action" then
    ink = BattleControls.actionFace(self, id, x, y, w, h, true)
  else
    self:card(id, x, y, w, h, kind == "tab" and "tab" or "button", active)
    ink = self:buttonInk(active, exit)
  end
  if focusOwner then
    self:buttonFocus(focusOwner, id, x, y, w, h, nil, kind == "default" or kind == "tab" and active)
  else
    self:pointerFocus(id, x, y, w, h)
  end
  self:label(id .. "Label", label, x + 6, y, w - 12, h, size or 26, true, ink, "button")
  self.hits[#self.hits + 1] = {
    id = id,
    x = x,
    y = y,
    w = w,
    h = h
  }
end

function Screen:dialogueAdvance(session, x, y, touch, sheen)
  self:image("AdvanceSheen", sheen, x, y, touch, touch)
  local hover = self.nodes.AdvanceSheen
  local size = touch * 0.44 - 2
  local pad = (touch - size) / 2
  self:menuIcon("AdvanceHint", "NEXT", x + pad, y + pad, size)
  local hint = self.nodes.AdvanceHintPage1
  if hint then
    local function pulse(ms)
      local hot = session.hoveredButton == "next" and hint.go.activeSelf
      
      if hover.go.activeSelf ~= hot then
        hover.go:SetActive(hot)
      end
      local phase = 0.5 - 0.5 * math.cos(ms * math.pi / 500)
      hint.rect.anchoredPosition = U.Vector2(x + pad, -y - pad - 3 * phase)
      hint.graphic.color = U.Color(1, 1, 1, 1 - 0.35 * phase)
    end
    
    self.animations[#self.animations + 1] = pulse
    pulse(self.clock or 0)
  end
  self.hits[#self.hits + 1] = {
    id = "next",
    x = x,
    y = y,
    w = touch,
    h = touch
  }
end

function Screen:skipStoryButton(id)
  local l = self.layout
  local em = math.max(32, 16 / l.scale)
  local size = math.floor(em + 0.5)
  local label = self:text("skipStory")
  local w, h = math.max(208, Widgets.measure(self, label, em, "button") + 56), math.max(72, 44 / l.scale, self.supplement and em * 1.5 + 28 or 0)
  local x, y = l.width - self.data.config.interface.layout.edgeInset - w, l.height - 24 - l.dialogueHeight - 8 - h
  self:card(id, x, y, w, h, "skip")
  self:label(id .. "Label", label, x + 8, y, w - 16, h, size, true, menuGold, "button")
  self.hits[#self.hits + 1] = {
    id = id,
    x = x,
    y = y,
    w = w,
    h = h
  }
end

function Screen:modalTitle(id, title, x, y, w, height, closeId, side, focusOwner, closeInset)
  if self.dismissBounds then
    self.dismissBounds.action = closeId
  end
  local opt = Widgets.popup(self)
  side = side and math.max(side, 44 / self.layout.scale) or opt.menuTouch
  local inset = closeInset or 0
  local cx, cy = x + w - side - inset, y + inset
  local closeHeight = closeInset and side or height
  self:label(id, title, x, y, w - side - inset - 8, height, opt.popupTitleSize)
  if focusOwner then
    self:buttonFocus(focusOwner, closeId, cx, cy, side, math.max(side, closeHeight))
  else
    self:pointerFocus(closeId, cx, cy, side, math.max(side, closeHeight))
  end
  self:menuIcon(id .. "Close", "CLOSE", cx + side * 0.25, cy + (closeHeight - side * 0.5) / 2, side * 0.5)
  self.hits[#self.hits + 1] = {
    id = closeId,
    x = cx,
    y = cy,
    w = side,
    h = math.max(closeHeight, side)
  }
end

function Screen:menuIcon(id, key, x, y, size)
  local icon = self.bank:lookup("ui", "__UI_" .. key .. "__")
  if icon then
    self:frame(id, icon, 0, 0, icon.w, icon.h, x, y, size, size)
  end
end

local function selectionBorder(ui, id, x, y, w, h, t, color)
  ui:box(id .. "Top", x, y, w, t, color)
  ui:box(id .. "Bottom", x, y + h - t, w, t, color)
  ui:box(id .. "Left", x, y + t, t, h - 2 * t, color)
  ui:box(id .. "Right", x + w - t, y + t, t, h - 2 * t, color)
end

local function priceRow(ui, price, size)
  local label = ui:format("journeyClarityCost", {n = price})
  return label, Widgets.measure(ui, label, size) + 1.7 * size
end

function Screen:journeyCost(price, x, y, width, size)
  local label, total = priceRow(self, price, size)
  local side = 1.4 * size
  local left = x + math.max(0, (width - total) / 2)
  self:menuIcon("JourneyCostIcon", "CLARITY", left, y, side)
  self:label("JourneyCost", label, left + 1.7 * size, y, math.min(total, width) - 1.7 * size, side, size, false, menuRgb(16770221))
  self.nodes.JourneyCost.graphic.horizontalOverflow = U.HorizontalWrapMode.Overflow
end

function Screen:journeyEntry(session, title, price, label)
  local l = self.layout
  local px = 1 / l.scale
  local em = math.min(26, math.max(18, self.width * 0.02)) * px
  local heading = em * 1.65
  local pad = em + 3 * px
  local limit = l.width * 0.92 - 2 * pad
  local stacked = self.width < 400 or self.width < 530 and self.height >= 390
  local art = self.bank:lookup("image", "journeyEye")
  local column = math.min(limit, 13 * em)
  local available = stacked and limit or limit - column - em
  local maxArtH = self.height * px - (stacked and 15 or 3) * em
  local aw = art and math.max(0, math.min((stacked and 17 or 18) * em, available, maxArtH)) or 0
  local ah = art and aw * art.h / art.w or 0
  local gap = 0 < aw and em or 0
  local bw = math.min(column, 11 * em)
  local run = Widgets.trackedTitle(self, title, heading, 2 * px)
  local titleH = heading * 1.4
  local bh = 2.5 * em
  local exitH = math.max(44 * px, 2.1 * em, 2 * em + 4 * px)
  local exitRow = 0.6 * em + exitH
  local infoH = titleH + (price and 2.15 * em or 0) + 1.15 * em + bh + exitRow
  local w = stacked and math.max(aw, column) or aw + gap + column
  local h = stacked and ah + gap + infoH or math.max(ah, infoH)
  local left, top = (l.width - w) / 2, (l.height - h) / 2
  self:card("Status", left - pad, top - pad, w + pad * 2, h + pad * 2, "entry")
  if 0 < aw then
    local ax = stacked and left + (w - aw) / 2 or left
    local ay = stacked and top or top + (h - ah) / 2
    selectionBorder(self, "JourneyEyeRim", ax - 4 * px, ay - 4 * px, aw + 8 * px, ah + 8 * px, px, menuRgb(12417933))
    self:frame("JourneyEye", art, 0, 0, art.w, art.h, ax, ay, aw, ah)
  end
  local x = stacked and left + (w - column) / 2 or left + aw + gap
  local spacer = math.min(exitRow, h - infoH)
  local y = stacked and top + ah + gap or top + (h - infoH + spacer) / 2
  Widgets.drawTitle(self, "JourneyTitle", run, x, y, column, titleH, heading, menuRgb(16771035))
  if price then
    self:journeyCost(price, x, y + titleH + 0.75 * em, column, em)
  end
  local bx = x + (column - bw) / 2
  self:button("start", label, bx, y + infoH - exitRow - bh, bw, bh, em, false, session, "entry")
  self:button("exit", self:text("exitGame"), bx, y + infoH - exitH, bw, exitH, em, false, session, "entry")
end

function Screen:textWidth(text, size)
  return Widgets.measure(self, text, size)
end

local function choiceLabel(ui, choice)
  local label = choice.title or choice.vars and ui:format(choice.label, choice.vars) or ui:text(choice.label)
  return label .. (choice.suffix or "")
end

local function menuBorder(ui, id, x, y, w, h, active, enabled)
  ui:card(id, x, y, w, h, "button", active, not enabled)
end

local function menuPanel(self, id, x, y, w, h)
  self:popupCard(id, x, y, w, h, id == "EncounterMenu" and "encounter" or nil)
end

local function encounterPosition(layout, p, hero, w, h)
  local side = math.floor(layout.size + 0.5)
  local cell = side / 8
  local x, y = p % 8 * cell, math.floor(p / 8) * cell
  local hx, hy = hero % 8 * cell, math.floor(hero / 8) * cell
  local cx = math.max(6, math.min(x + (cell - w) / 2, side - w - 6))
  local cy = math.max(6, math.min(y + (cell - h) / 2, side - h - 6))
  local first
  for _, v in ipairs({
    {
      x + cell + 6,
      cy
    },
    {
      x - w - 6,
      cy
    },
    {
      cx,
      y - h - 6
    },
    {
      cx,
      y + cell + 6
    }
  }) do
    local a, b = v[1], v[2]
    if 0 <= a and 0 <= b and side >= a + w and side >= b + h then
      first = first or v
      if hx >= a + w or a >= hx + cell or hy >= b + h or b >= hy + cell then
        first = v
        break
      end
    end
  end
  local v = first or {cx, cy}
  return layout.x + math.floor(v[1] + 0.5), layout.y + math.floor(v[2] + 0.5)
end

local function selectionTexture(ui, modal)
  local key = modal and "modalSheen" or "choiceSheen"
  local color = ui.data.config.interface.interaction.highlightColor
  if ui[key] and (modal or ui.choiceSheenColor == color) then
    return ui[key]
  end
  if ui[key] then
    U.Object.Destroy(ui[key])
  end
  local rgb = tonumber(color:sub(2), 16)
  local stops = modal and {
    {
      0,
      5064258,
      221
    },
    {
      0.52,
      8353905,
      204
    },
    {
      1,
      5064258,
      221
    }
  } or {
    {
      0,
      5064258,
      221
    },
    {
      0.46,
      rgb,
      188.7
    },
    {
      0.68,
      8353905,
      204
    },
    {
      1,
      5064258,
      221
    }
  }
  local rows = {}
  for y = 0, 100 do
    local t = (100 - y) / 100
    local i = 1
    while t > stops[i + 1][1] do
      i = i + 1
    end
    local a, b = stops[i], stops[i + 1]
    local k = (t - a[1]) / (b[1] - a[1])
    local alpha = (1 - k) * a[3] + k * b[3]
    
    local function channel(shift)
      local ca, cb = a[2] >> shift & 255, b[2] >> shift & 255
      return math.floor(((1 - k) * ca * a[3] + k * cb * b[3]) / alpha + 0.5)
    end
    
    rows[y + 1] = string.char(channel(16), channel(8), channel(0), math.floor(alpha + 0.5))
  end
  ui[key] = pixelTexture(1, #rows, table.concat(rows))
  ui[key].filterMode = U.FilterMode.Bilinear
  if not modal then
    ui.choiceSheenColor = color
  end
  return ui[key]
end

function Screen:orbSlot(session, i, order, x, y, w, h, enabled)
  OrbSlots.draw(self, session, i, order, x, y, w, h, pixelTexture, selectionTexture, enabled)
end

local function encounterSelection(ui, x, y, w, h, edge, prefix, modal)
  ui:image(prefix or "EncounterSelection", selectionTexture(ui, modal), x + edge, y + edge, w - edge * 2, h - edge * 2)
  selectionBorder(ui, (prefix or "Choice") .. "Edge", x, y, w, h, edge, menuRgb(8682357))
  selectionBorder(ui, (prefix or "Choice") .. "Bevel", x + edge, y + edge, w - edge * 2, h - edge * 2, 1, menuRgb(14998480))
end

local function watchButton(ui, session, id, paint, pointerOnly)
  ui.focusTargets = ui.focusTargets or {}
  if not pointerOnly then
    ui.focusTargets[id] = true
  end
  local last, held, waiting
  
  local function update()
    local down = false
    for _, p in pairs(session.pointers or {}) do
      if p.id == id and not p.outsideButton and not p.moved then
        down = true
        break
      end
    end
    local busy = session.busy and session.startId ~= nil
    local keyboard = not session.focusPointer
    if session.focusPanel == "entry" and session.focusPointer == "mouse" then
      keyboard = not session.hoveredButton and not next(session.pointers or {})
    end
    local focused = not pointerOnly and keyboard and session.panelFocus == id
    local hot = not busy and (down or focused or session.focusPointer == "mouse" and session.hoveredButton == id)
    if hot ~= last or held ~= down or waiting ~= busy then
      paint(hot, down, busy)
      last, held, waiting = hot, down, busy
    end
  end
  
  ui.focusUpdates = ui.focusUpdates or {}
  ui.focusUpdates[#ui.focusUpdates + 1] = update
  update()
end

function Screen:pointerFocus(id, x, y, w, h, frameId)
  if self.focusOwner then
    self:buttonFocus(self.focusOwner, id, x, y, w, h, frameId, false, true)
  end
end

function Screen:buttonFocus(session, id, x, y, w, h, frameId, selected, pointerOnly)
  local key = id .. "Focus"
  local parent = self.clipParent or self.drawingParent or self.stage
  self.focusLayers = self.focusLayers or {}
  local layer = self.focusLayers[id]
  if not layer then
    local go, rect = element(parent, key .. "Layer")
    place(rect, 0, 0, 0, 0)
    layer = {
      go = go,
      rect = rect,
      parent = parent
    }
    self.focusLayers[id] = layer
  elseif layer.parent ~= parent then
    layer.rect:SetParent(parent, false)
    layer.parent = parent
  end
  self.stageCursor = nil
  layer.rect:SetAsLastSibling()
  for _, suffix in ipairs({"TrimTop", "TrimBottom"}) do
    local trim = self.nodes[(frameId or id) .. suffix]
    if trim and trim.used then
      trim.rect:SetAsLastSibling()
    end
  end
  local painted = false
  watchButton(self, session, id, function(show)
    show = show or selected == true
    if show and not painted then
      local clip, drawing = self.clipParent, self.drawingParent
      self.clipParent, self.drawingParent = layer.rect, layer.rect
      encounterSelection(self, x, y, w, h, 2, key, true)
      self.clipParent, self.drawingParent = clip, drawing
      painted = true
    end
    if layer.go.activeSelf ~= show then
      layer.go:SetActive(show)
    end
  end, pointerOnly)
end

function Screen:entryAction(session, id, label, x, y, w, h, em)
  local px = 1 / self.layout.scale
  local ring = id .. "Outline"
  selectionBorder(self, ring, x - 4 * px, y - 4 * px, w + 8 * px, h + 8 * px, 2 * px, menuRgb(16767379))
  self:box(id .. "Frame", x, y, w, h, menuRgb(12417933))
  self:box(id .. "Rim", x + 2 * px, y + 2 * px, w - 4 * px, h - 4 * px, menuRgb(2166039))
  local face = self:box(id, x + 5 * px, y + 5 * px, w - 10 * px, h - 10 * px, menuRgb(4200741))
  self:label(id .. "Label", label, x + 4 * px, y, w - 8 * px, h, em, true, menuRgb(16770221))
  local text = self.nodes[id .. "Label"].graphic
  text.horizontalOverflow = U.HorizontalWrapMode.Overflow
  local names = {
    id .. "Frame",
    id .. "Rim",
    id,
    id .. "Label",
    ring .. "Left",
    ring .. "Right",
    ring .. "Top",
    ring .. "Bottom"
  }
  watchButton(self, session, id, function(hot, down, busy)
    for i, name in ipairs(names) do
      local n = self.nodes[name]
      if 4 < i then
        n.go:SetActive(hot)
      end
      n.rect.anchoredPosition = U.Vector2(n.baseX, n.baseY - (not (not down or busy) and px or 0))
    end
    face.color = menuRgb(hot and 5648445 or 4200741)
    text.color = menuRgb(busy and 12755113 or 16770221)
  end)
  self.hits[#self.hits + 1] = {
    id = id,
    x = x,
    y = y,
    w = w,
    h = h
  }
end

local function encounterButton(ui, id, label, x, y, w, h, font, boxed, exit, focused)
  local ink = menuActionColor(ui, exit)
  if focused then
    encounterSelection(ui, x, y, w, h, boxed and 2 or 1, nil, true)
  elseif boxed then
    menuBorder(ui, id, x, y, w, h, false, true)
  end
  ui:label(id .. "Label", label, x + 17, y, w - 34, h, math.floor(font + 0.5), boxed, ink, boxed and "button" or "fieldAction")
  ui.hits[#ui.hits + 1] = {
    id = id,
    x = x,
    y = y,
    w = w,
    h = h
  }
end

local function sceneSeat(session)
  local list = session.choices
  if list and list.requiredSeat then
    return list.requiredSeat
  end
  if not (list and not list.serviceTab and list[#list]) or list[#list].label ~= "leave" then
    return
  end
  if list.shopSeat then
    return list.shopSeat
  end
  if not session.choiceDetail then
    return list.fieldSeat
  end
end

local function campFaces(ui, session, action)
  if not action or action.kind ~= "campTravel" then
    return
  end
  local depth = action.floor + 1
  local floor = session.world.state.floors[depth]
  if not floor then
    return
  end
  local cfg, rules = ui.data.config, ui.data.catalog.rules
  local present, faces = {}, {}
  for _, cell in ipairs(floor.grid) do
    local kind = type(cell.visit) == "table" and cell.visit.kind or cell.kind
    present[kind == "mabel" and "mabelRest" or kind] = true
  end
  
  local function add(id)
    if not present[id] then
      return
    end
    local events = rules.npcFloorEvents[id]
    local event = events and events[tostring(depth)]
    if event and event.after == "leave" then
      return
    end
    for _, stop in ipairs(cfg.loot[id].floors) do
      if stop == depth then
        local key = id == "mabelRest" and StageStory.costume(cfg, action.floor) or id == "merchant" and "loot-finia" or "loot-" .. id
        local image = ui.bank:lookup("image", key)
        if image then
          faces[#faces + 1] = image
        end
        break
      end
    end
  end
  
  add("merchant")
  add("livia")
  add("mabelRest")
  for _, id in ipairs(rules.extraNpcIds) do
    add(id)
  end
  return faces
end

local function sceneMenu(ui, session, seat)
  local l, cfg, list = ui.layout, ui.data.config.interface, session.choices
  local metrics = Widgets.popup(ui)
  local font, bh = metrics.popupActionSize, metrics.footer
  local labels, faces, w = {}, {}, math.min(cfg.interaction.choiceWidth, l.size * 0.48)
  local textWidth, faceCount = font * 6.15, 0
  for i, item in ipairs(list) do
    labels[i] = choiceLabel(ui, item)
    local measured = Widgets.measure(ui, labels[i], font, "button")
    w = math.max(w, measured + 64)
    faces[i] = campFaces(ui, session, item.action)
    if faces[i] then
      textWidth = math.max(textWidth, measured)
      faceCount = math.max(faceCount, #faces[i])
    end
  end
  if 0 < faceCount then
    w = math.max(w, textWidth + 64 + font * 1.6 * faceCount)
  end
  w = math.min(l.size - 12, w)
  local limit = math.max(2, math.floor((l.size - 44) / bh))
  local count = limit < #list and limit - 1 or #list
  local pages = math.ceil(#list / count)
  local page = math.min(pages, math.max(1, session.choicePage or 1))
  local first = (page - 1) * count + 1
  local last = math.min(#list, first + count - 1)
  local h = 30 + (last - first + 1 + (1 < pages and 1 or 0)) * bh
  local x, y = encounterPosition(l, seat, session.world.state.pos, w, h)
  ui.interactionBounds = {
    x = x,
    y = y,
    w = w,
    h = h,
    choices = list,
    first = first,
    last = last
  }
  menuPanel(ui, "EncounterMenu", x, y, w, h)
  for i = first, last do
    local id, by = "choice" .. i, y + 15 + (i - first) * bh
    if list[i].disabled then
      ui:label(id .. "Label", labels[i], x + 32, by, w - 64, bh, font, false, menuRgb(11771303), "fieldAction")
    else
      local action = list[i].action
      local leave = list[i].label == "leave" or action and action.kind == "courtChoice" and action.id == "decline"
      encounterButton(ui, id, labels[i], x + 15, by, w - 30, bh, font, false, leave, session.encounterHighlight == i)
      if faces[i] and 0 < #faces[i] then
        local pitch = math.min(font * 1.6, (w - 64 - textWidth) / #faces[i])
        for j, image in ipairs(faces[i]) do
          local scale = pitch / 1.6 * 1.48 / 64
          if 0 < scale then
            ui:frame(id .. "Guest" .. j, image, image.w / 18, 0, image.w * 8 / 9, image.h * 0.75, x + 32 + textWidth + pitch * j - scale * 64, by + (bh - scale * 54) / 2, scale * 64, scale * 54)
          end
        end
      end
    end
  end
  if 1 < pages then
    local row = y + h - 15 - bh
    if 1 < page then
      ui:button("pagePrev", ui:text("spellPrevPage"), x + 15, row, (w - 36) / 2, bh)
    end
    if pages > page then
      ui:button("pageNext", ui:text("spellNextPage"), x + w / 2 + 3, row, (w - 36) / 2, bh)
    end
  end
end

function Screen:encounterMenu(session, seat, fight, leave, primaryLabel)
  local l, cfg = self.layout, self.data.config.interface
  local metrics = Widgets.popup(self)
  local font, bh = metrics.popupActionSize, metrics.footer
  local yes, no = primaryLabel or self:text("fight"), self:text("leave")
  local rowW = math.max(Widgets.measure(self, yes, font, "button"), Widgets.measure(self, no, font, "button")) + 34
  local w = math.min(l.size - 12, math.max(rowW + 30, math.min(cfg.interaction.choiceWidth, l.size * 0.48)))
  local h = 2 * bh + 30
  local x, y = encounterPosition(l, seat, session.world.state.pos, w, h)
  self.interactionBounds = {
    x = x,
    y = y,
    w = w,
    h = h,
    action = leave == "retreat" and "dismissEncounter" or leave == "leaveDoor" and "dismissDoor" or "challengeClose"
  }
  menuPanel(self, "EncounterMenu", x, y, w, h)
  encounterButton(self, fight, yes, x + 15, y + 15, w - 30, bh, font, false, false, session.encounterHighlight == 1)
  encounterButton(self, leave, no, x + 15, y + 15 + bh, w - 30, bh, font, false, true, session.encounterHighlight == 2)
end

local function warningPanel(self, session, turn)
  local notice = not turn and session.choices and session.choices.notice
  local l = self.layout
  local cfg = self.data.config.interface
  local metrics = Widgets.popup(self)
  local font, bh = metrics.popupActionSize, metrics.footer
  local body, title = cfg.windows.popupBodySize * metrics.typeScale, cfg.windows.popupTitleSize * metrics.typeScale
  local labels, ids, heading, copy, pad, gap, close, w, minButton, buttonGap, gate = {}
  if turn then
    local a = session:preview(turn)
    heading = self:text("castLethalTitle")
    copy = self:format(turn == "evade" and "evadeLethal" or "castLethalBody", {
      hp = session.world.state.hp,
      rate = a.actionRate,
      n = a.loss
    })
    if a.collapse then
      copy = self:text("collapseFatal") .. "\n" .. copy
    end
    labels = {
      self:text("cancel"),
      self:text("useBattleItem"),
      self:text("fightAnyway")
    }
    ids = {
      "cancelTurn",
      "turnItems",
      "confirmTurn"
    }
    pad, gap, close = 3 + math.max(22, 9 / l.scale), 12, math.max(48, 44 / l.scale)
    minButton, buttonGap = math.min(cfg.interaction.choiceWidth, l.size * 0.48) - 30, 8
    w = math.min(l.width - 60, math.max(23 * body, 2 * (minButton + pad - 3) + 14, 410 / l.scale))
  else
    for i, item in ipairs(session.choices) do
      labels[i] = self:format(item.label, item.vars or {})
    end
    ids = {"choice1", "choice2"}
    gate = session.choices[1].prisonWarning
    heading = notice and notice.title or gate and ExploreHud.fieldObject(self, session, session.world:shownTile(gate), gate) or self.nodes.TargetName.graphic.text
    copy = session.choiceDetail
    pad, gap, close = 3 + math.max(36, 14 / l.scale), math.max(18, 8 / l.scale), math.max(64, 44 / l.scale)
    minButton, buttonGap = math.max(230, 120 / l.scale), math.max(12, 8 / l.scale)
    w = math.min(l.width - 60, math.max(cfg.windows.modalWidth, 488 / l.scale))
    if gate then
      body, title = body * 2, title * 1.2
      w = math.min(l.width - 60, math.max(cfg.windows.modalWidth * 1.35, 680 / l.scale))
    elseif notice then
      pad, gap = metrics.pad + 4, metrics.gap
      close = notice.required and 0 or metrics.menuTouch
      w = math.min(l.width - 60, notice.required and math.max(cfg.windows.modalWidth + 108, 460 / l.scale) or metrics.modalWidth)
    end
  end
  local inner = w - 2 * pad
  local caption = turn and "ConfirmTitle" or "ChallengeTitle"
  local message = notice and "NoticeBody" or turn and "ConfirmBody" or "ChallengeCopy"
  local titleW = inner - close - (turn and 8 or 0)
  
  local function textHeight(id, value, width, size, lineHeight)
    size = math.floor(size + 0.5)
    self:label(id, value, 0, 0, width, l.height, size)
    local rows = 0
    for line in (value .. "\n"):gmatch([[
([^
]*)
]]) do
      rows = rows + math.max(1, math.ceil(self:textWidth(line, size) / math.max(1, width)))
    end
    return math.max(rows * lineHeight, self.nodes[id].graphic.preferredHeight or 0)
  end
  
  local titleH = math.max(close, textHeight(caption, heading, titleW, title, (turn and 1.15 or 1.2) * title))
  local copyH = textHeight(message, copy, inner, body, 1.4 * body)
  local widths = {}
  for i, label in ipairs(labels) do
    widths[i] = math.min(inner, math.max(minButton, Widgets.measure(self, label, font, "button") + 36))
  end
  local rows = {
    {first = 1, width = 0}
  }
  for i, width in ipairs(widths) do
    local row = rows[#rows]
    if row.width > 0 and inner < row.width + buttonGap + width then
      row = {first = i, width = 0}
      rows[#rows + 1] = row
    end
    row.last = i
    row.width = row.width + (row.width > 0 and buttonGap or 0) + width
  end
  local footerH = #rows * bh + (#rows - 1) * buttonGap
  local fixed = 2 * pad + titleH + 2 * gap + footerH
  copyH = math.min(copyH, math.max(body * 1.4, l.height - 60 - fixed))
  local h = fixed + copyH
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  if notice then
    self:modalBackdrop("ChallengeShade", not notice.required)
  elseif turn ~= "tonic" and turn ~= "largeTonic" and turn ~= "starOrbBox" then
    self:box("ChallengeShade", 0, 0, l.width, l.height, menuRgb(0, cfg.pauseMenu.backdropPercent / 100))
  end
  menuPanel(self, turn and "ConfirmTurn" or "ChallengePanel", x, y, w, h)
  local cancel = notice and ids[1] or turn and "turnClose" or "challengeClose"
  if not notice or not notice.required then
    self.dismissBounds.action = cancel
  end
  self:label(caption, heading, x + pad, y + pad, titleW, titleH, math.floor(title + 0.5))
  local right = x + w - pad
  if 0 < close then
    if session.encounterHighlight == 0 then
      encounterSelection(self, right - close, y + pad, close, close, 1)
    end
    self:menuIcon("ChallengeClose", "CLOSE", right - 0.75 * close, y + pad + 0.25 * close, close * 0.5)
    self.hits[#self.hits + 1] = {
      id = cancel,
      x = right - close,
      y = y + pad,
      w = close,
      h = close
    }
  end
  self:scrollText(session, message, copy, x + pad, y + pad + titleH + gap, inner, copyH, math.floor(body + 0.5), nil, gate and 1.4 or nil)
  local by = y + h - pad - footerH
  for _, row in ipairs(rows) do
    local bx = right - row.width
    for i = row.first, row.last do
      encounterButton(self, ids[i], labels[i], bx, by, widths[i], bh, font, true, i == 1, session.encounterHighlight == i)
      bx = bx + widths[i] + buttonGap
    end
    by = by + bh + buttonGap
  end
end

function Screen:bossChallenge(session)
  warningPanel(self, session, nil)
end

function Screen:deathPanel(session)
  local l, s = self.layout, session.world.state
  local windows = Widgets.popup(self)
  local sizes = self.data.config.interface.windows
  local body, title = sizes.popupBodySize * windows.typeScale, sizes.popupTitleSize * windows.typeScale
  local pad = 3 + math.max(22, 9 / l.scale)
  local w = math.min(l.width - 60, math.max(23 * body, 410 / l.scale))
  local inner = w - 2 * pad
  local copyW = inner - 96 - body
  local cost = session.world:deathPenalty()
  local penalty = self:format(cost.percent == 0 and "deathFree" or "deathCost", cost)
  local message = self:format(session.world:inFinalSanctum() and "sanctumDeathBody" or "deathBody", {penalty = penalty})
  if s.failedGuardian and s.failedGuardian ~= Data.null then
    message = message .. self:format("guardianReturns", s)
  end
  message = message .. [[


]] .. self:format("journeyStats", s)
  local cached = self.deathText
  if not cached or cached.value ~= message or cached.width ~= copyW or cached.size ~= body or cached.font ~= self.font then
    local text, count = Widgets.paragraph(self, message, body, copyW)
    cached = {
      value = message,
      width = copyW,
      size = body,
      font = self.font,
      text = text,
      count = count
    }
    self.deathText = cached
  end
  local titleH = math.max(48, 44 / l.scale, title * 1.15)
  local footerH = windows.footer
  local copyH = math.max(96, cached.count * body * 1.4)
  local h = 2 * pad + titleH + footerH + 24 + copyH
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  local left, top = x + pad, y + pad + titleH + 12
  self:box("DeathBackdrop", 0, 0, l.width, l.height, menuRgb(0, self.data.config.interface.pauseMenu.backdropPercent / 100))
  menuPanel(self, "DeathPanel", x, y, w, h)
  self:label("DeathTitle", self:format("deathTitle", s), left, y + pad, inner, titleH, math.floor(title + 0.5))
  self:fallenHero("DeathPortrait", left + 48, top + (copyH - 96) / 2 + 81, 1)
  self:label("DeathCopy", cached.text, left + 96 + body, top, copyW, copyH, body)
  local text = self.nodes.DeathCopy.graphic
  text.horizontalOverflow = U.HorizontalWrapMode.Overflow
  text.lineSpacing = Widgets.leading(self, text.font, 1.4 * body / text.fontSize)
  local label = self:text("campReturn")
  Widgets.footer(self, "choice1", label, left + inner, top + copyH + 12, inner, windows)
end

function Screen:settings(session)
  local l, config = self.layout, self.data.config
  local s, rows = session.world.state, config.difficulties
  local limit = session:tierLimit()
  local choosing = session.menu == "languages"
  local settingsRows = {
    "audioSetting",
    "languageSetting",
    "personalRecords",
    "rules",
    "clueJournal",
    "bestiary",
    "gearCatalog",
    "cgGallery"
  }
  local restarting = session.menu == "restart"
  local picker = restarting and 1 < limit
  local compact = restarting and not picker
  local windows, opt = Widgets.popup(self), config.interface.pauseMenu
  local body, action, meta, title = windows.popupBodySize, windows.popupActionSize, windows.popupMetaSize, windows.popupTitleSize
  local touch = math.max(64, 44 / l.scale)
  local close = compact and math.max(48, 44 / l.scale) or touch
  local rowH = math.max(opt.pauseButtonHeight, touch)
  local footerH = (restarting or choosing) and windows.footer or rowH
  local pad = 3 + (compact and math.max(22, 9 / l.scale) or math.max(36, 14 / l.scale))
  local w = picker and math.min(1100, (l.width - 60) * 0.96) or compact and math.max(23 * body, 410 / l.scale) or math.max(windows.modalWidth, 426 / l.scale)
  w = math.min(w, l.width - 60)
  local inner = w - 2 * pad
  local titleH = math.max(close, title * (compact and 1.15 or 1.2) + (restarting and 0 or 9))
  local gap = picker and 0.4 * body or compact and 12 or math.max(18, 8 / l.scale)
  local rowGap = math.max(6, 3 / l.scale)
  local hasTier = not restarting and not choosing and 1 < limit
  local captionH = hasTier and meta * 1.4 + rowGap or 0
  local d = rows[session.difficultyIndex or 1]
  local price = session.record.startClarityCost or (config.portSettings or {}).clarityCost or self.data.catalog.portDefaults.clarityCost
  local groups = self.width <= 850 and 2 or 4
  local cols = math.min(groups, #rows)
  local tierH = math.max(2.5 * action, 2.5 * action + 4)
  local tierGap = 0.3 * body
  local tierRows = math.ceil(#rows / cols)
  local optionsH = tierRows * tierH + (tierRows - 1) * tierGap
  local inset = 0.6 * body + 2
  local faceSize = 3.2 * body
  local readingW = inner - 14 - 2 * inset - faceSize - 0.65 * body
  
  local function lines(value, width, size)
    local count = 0
    for line in (value .. "\n"):gmatch([[
([^
]*)
]]) do
      count = count + math.max(1, math.ceil(self:textWidth(line, size) / width))
    end
    return count
  end
  
  local rates = self:format("difficultyRates", d)
  local speech = d.line
  local lineH = body * 1.4 * lines(speech, readingW, body)
  local speechH = math.max(faceSize, meta * 1.4 + 0.15 * body + lineH) + 0.96 * body + 4
  local ratesH = meta * 1.4 * lines(rates, inner - 14, meta)
  local costH = price and 0.7 * body + 1.4 * body or 0
  local copyH = body * 1.4 * lines(self:text("restartBody"), inner, body)
  local count = choosing and #session.languageChoices or #settingsRows
  local contentH = picker and optionsH + 0.65 * body + speechH + 0.65 * body + ratesH + 0.65 * body + costH or compact and copyH + costH or captionH + count * rowH + (count - 1) * rowGap
  local footerGap = gap + ((restarting or choosing) and 0 or 5)
  local maxH = (l.height - 60) * (picker and 0.94 or 1)
  local h = math.min(maxH, 2 * pad + titleH + gap + contentH + footerGap + footerH)
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  local bx, by = x + pad, y + pad + titleH + gap
  local fy = y + h - pad - footerH
  local visibleH = fy - footerGap - by
  session.menuRange = math.max(0, contentH - visibleH)
  session.menuOffset = math.min(session.menuRange, session.menuOffset or 0)
  self.hits = {}
  self:modalBackdrop("MenuBackdrop", restarting)
  self:popupCard("SettingsPanel", x, y, w, h, nil, session.menu, "menuClose")
  local heading = choosing and "languageSetting" or picker and "difficultyTitle" or restarting and "restartTitle" or "settings"
  self:label("MenuTitle", self:text(heading), bx, y + pad, inner - close - 8, titleH - (restarting and 0 or 9), math.floor(title + 0.5), false, menuRgb(15985373))
  self:buttonFocus(session, "menuClose", bx + inner - close, y + pad, close, close)
  self:menuIcon("MenuClose", "CLOSE", bx + inner - close * 0.75, y + pad + close * 0.25, close * 0.5)
  self.hits[#self.hits + 1] = {
    id = "menuClose",
    x = bx + inner - close,
    y = y + pad,
    w = close,
    h = close
  }
  if not restarting then
    self:box("MenuRule", bx, y + pad + titleH - 1, inner, 1, menuRgb(8541799))
  end
  local clip = Widgets.clip(self, "MenuViewport", bx, by, inner, visibleH)
  self.menuViewport = {
    x = bx,
    y = by,
    w = inner,
    h = visibleH
  }
  self.hits[#self.hits + 1] = {
    id = "menuScroll",
    x = bx,
    y = by,
    w = inner,
    h = visibleH
  }
  local view = Widgets.beginList(self, "SettingsList", clip, bx, by, inner, visibleH)
  local top = 0
  
  local function hit(id, left, at, width, height)
    self.hits[#self.hits + 1] = {
      id = id,
      x = left,
      y = at,
      w = width,
      h = height
    }
  end
  
  local function text(id, value, left, at, width, height, size, center, color)
    self:label(id, value, left, at, width, height, math.floor(size + 0.5), center, color, id:match("Label$") and "button" or nil)
  end
  
  local function languageText(option, id, x, width, size, center, color)
    local value = self:text(option.key)
    local font = option.code == "zh-CN" and self.chineseFont or self.japaneseFont
    local natural = Widgets.measure(self, value, size, "button", font)
    text(id, value, x, top, width, rowH, math.min(size, size * width / math.max(1, natural)), center, color)
    local g = self.nodes[id].graphic
    g.font = font
    g.horizontalOverflow = U.HorizontalWrapMode.Overflow
    if not center then
      g.alignment = U.TextAnchor.MiddleRight
    end
  end
  
  if choosing then
    for _, option in ipairs(session.languageChoices) do
      local active = option.code == self.data.languageId
      menuBorder(self, option.id, 0, top, inner, rowH, active, true)
      self:buttonFocus(session, option.id, 0, top, inner, rowH)
      languageText(option, option.id .. "Label", 6, inner - 12, action, true, active and menuGold or menuActionColor(self))
      hit(option.id, 0, top, inner, rowH)
      top = top + rowH + rowGap
    end
  elseif not restarting then
    if hasTier then
      local current = rows[1]
      for _, row in ipairs(rows) do
        if row.id == s.difficulty then
          current = row
          break
        end
      end
      text("CurrentDifficulty", self:format("difficultyCurrent", {
        value = current.name
      }), 0, top, inner, captionH - rowGap, meta, false, menuRgb(14008498))
      top = top + captionH
    end
    for i, key in ipairs(settingsRows) do
      local id = i == 1 and "menuSound" or key == "languageSetting" and "menuLanguage" or "rec." .. key
      self:buttonFocus(session, id, 0, top, inner, rowH)
      local icon = math.max(32, 16 / l.scale)
      local left = 1 + 0.7 * action
      self:menuIcon("MenuIcon" .. i, i == 1 and "SOUND" or "BOOK", left, top + (rowH - icon) / 2, icon)
      local labelX = left + icon + 0.65 * action
      if id == "menuLanguage" then
        local span = inner - left - labelX - 0.65 * action - 4 * math.max(3, action * 0.09)
        Widgets.tracks(labelX, span, 0.35 * action, {
          {},
          {}
        }, function(_, x, width, column)
          if column == 1 then
            text("LanguageLabel", self:text(key), x, top, width, rowH, action, false, menuActionColor(self))
          else
            for _, option in ipairs(session.languageChoices) do
              if option.code == self.data.languageId then
                languageText(option, "CurrentLanguage", x, width, meta, false, menuGold)
                break
              end
            end
          end
        end)
      else
        text(id .. "Label", self:text(key), labelX, top, inner - labelX - (i == 1 and 155 * windows.typeScale or 60), rowH, action, false, menuActionColor(self))
      end
      if i == 1 then
        local on = not session.sound.muted
        local sw, sh = 1.8 * meta, 0.9 * meta
        local mark = self.bank:lookup("ui", "__UI_SETTINGS_SWITCH__")
        self:frame("SoundSwitch", mark, 0, on and mark.h / 2 or 0, mark.w, mark.h / 2, inner - left - sw, top + (rowH - sh) / 2, sw, sh)
        local state = self:text(on and "settingOn" or "settingOff")
        local width = self:textWidth(state, meta) + 8
        text("SoundState", state, inner - left - sw - meta * 0.5 - width, top, width, rowH, meta, true, menuRgb(on and 15981218 or 12823223))
      else
        local edge = math.max(3, action * 0.09)
        for j = 0, 3 do
          self:box("MenuArrow" .. i .. "_" .. j, inner - left - (4 - j) * edge, top + rowH / 2 - (4 - j) * edge, edge, (j == 3 and 2 or 1) * edge, menuGold)
          if j < 3 then
            self:box("MenuArrowBottom" .. i .. "_" .. j, inner - left - (4 - j) * edge, top + rowH / 2 + (3 - j) * edge, edge, edge, menuGold)
          end
        end
      end
      hit(id, 0, top, inner, rowH)
      top = top + rowH + rowGap
    end
  elseif picker then
    local contentW = inner - 14
    local cw = (contentW - (cols - 1) * tierGap) / cols
    for i, row in ipairs(rows) do
      local left = (i - 1) % cols * (cw + tierGap)
      local at = top + math.floor((i - 1) / cols) * (tierH + tierGap)
      local enabled, active = limit >= i, i == (session.difficultyIndex or 1)
      local id = "difficulty" .. i
      menuBorder(self, id, left, at, cw, tierH, false, enabled)
      if enabled then
        self:buttonFocus(session, id, left, at, cw, tierH)
      end
      if active then
        selectionBorder(self, id .. "Selected", left + 2, at + 2, cw - 4, tierH - 4, 3, menuRgb(15253110))
      end
      text(id .. "Label", row.name, left + 4, at + (enabled and 0 or 4), cw - 8, enabled and tierH or tierH * 0.57, action, true, active and menuRgb(16769954) or enabled and menuActionColor(self) or menuRgb(11771303))
      if enabled then
        hit(id, left, at, cw, tierH)
      else
        text("LockedTier" .. i, self:text("difficultyLocked"), left + 4, at + tierH * 0.54, cw - 8, tierH * 0.38, action * 0.52, true, subdued)
      end
    end
    top = top + optionsH + 0.65 * body
    self:box("DifficultyDialogueEdge", 0, top, contentW, speechH, menuRgb(9527409))
    self:box("DifficultyDialogue", 2, top + 2, contentW - 4, speechH - 4, menuRgb(2168865))
    local faceY = top + (speechH - faceSize) / 2
    self:box("DifficultyFaceBorder", inset, faceY, faceSize, faceSize, menuRgb(8607336))
    local portrait = self.bank:lookup("image", "mabelPortrait")
    self:frame("DifficultyFace", portrait, 0, 0, portrait.w, portrait.h, inset + 2, faceY + 2, faceSize - 4, faceSize - 4)
    local sx = inset + faceSize + 0.65 * body
    local sy = top + (speechH - (meta * 1.4 + 0.15 * body + lineH)) / 2
    text("DifficultySpeaker", config.names.characters.mabelRest, sx, sy, readingW, meta * 1.4, meta, false, menuRgb(15448965))
    text("DifficultyLine", speech, sx, sy + meta * 1.4 + 0.15 * body, readingW, lineH, body, false, menuRgb(16050406))
    top = top + speechH + 0.65 * body
    text("DifficultyRates", rates, 0, top, contentW, ratesH, meta, false, menuRgb(14008498))
    top = top + ratesH + 0.65 * body
  else
    local copy = self:text("restartBody")
    local available = Widgets.readingWidth(self, copy, body, inner)
    text("RestartProgress", copy, 0, top, available, copyH, body)
    local g = self.nodes.RestartProgress.graphic
    g.lineSpacing = Widgets.leading(self, g.font, 1.4)
    top = top + copyH
  end
  if restarting and price then
    self:journeyCost(price, 0, top + 0.7 * body, inner, body)
  end
  Widgets.endList(view, session.menuOffset, session.menuRange)
  
  local function footer(id, label, left, width, icon, exit)
    menuBorder(self, id, left, fy, width, footerH, false, true)
    self:buttonFocus(session, id, left, fy, width, footerH)
    local iconW = icon and math.max(32, 16 / l.scale) or 0
    local gapW = icon and 0.45 * action or 0
    local size = action
    local labelWidth = math.min(width - 10, self:textWidth(label, action) + 8)
    if self.boldFont and icon then
      local available = width - iconW - gapW - 14
      local natural = Widgets.measure(self, label, action, "button")
      size = math.min(action, action * (available - 4) / math.max(1, natural))
      labelWidth = math.min(available, Widgets.measure(self, label, size, "button") + 4)
    end
    local start = left + (width - labelWidth - iconW - gapW) / 2
    if icon then
      self:menuIcon(id .. "Icon", icon, start, fy + (footerH - iconW) / 2, iconW)
    end
    text(id .. "Label", label, start + iconW + gapW, fy, labelWidth, footerH, size, true, menuActionColor(self, exit))
    self.hits[#self.hits + 1] = {
      id = id,
      x = left,
      y = fy,
      w = width,
      h = footerH
    }
  end
  
  if choosing then
    Widgets.footer(self, "language.back", self:text("bestiaryBack"), bx + inner, fy, inner, windows, session, "exit")
  elseif restarting then
    local label = picker and self:format("difficultyStart", {
      value = d.name
    }) or self:text("newGame")
    local right = bx + inner
    local width = Widgets.footerWidth(self, label, inner, windows)
    Widgets.footer(self, "cancelRestart", self:text("cancel"), right - width - 8, fy, inner - width - 8, windows, session, "exit")
    Widgets.footer(self, "start", label, right, fy, inner, windows, session)
  else
    local terminal = s.dead == true or type(s.ending) == "string"
    local restart = session:canRestart()
    local between = math.max(14, 8 / l.scale)
    local width = restart and (inner - between) / 2 or inner
    footer("resume", self:text(terminal and "leave" or "resume"), bx, width, "GO", terminal)
    if restart then
      footer("restart", self:text(terminal and "newGame" or "restart"), bx + width + between, width, "RESTART")
    end
  end
end

function Screen:hit(x, y)
  for i = #self.hits, 1, -1 do
    local b = self.hits[i]
    if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
      if b.id == "popupPaper" then
        return nil
      end
      if not b.ashActor or require("UIBSTower/BoardPicking").actorHit(self, b, x, y) then
        return b.id
      end
    end
  end
end

function Screen:point(position)
  local pass, pos = U.RectTransformUtility.ScreenPointToLocalPointInRectangle(self.stage, U.Vector2(position.x, position.y), UIManager.UICamera)
  if not pass then
    return
  end
  local x, y = pos.x, -pos.y
  local p = self.nestedDrawn and self.nestedMotion or self.popupMotion
  if p and p.id and not p.passThrough and p.age < p.duration then
    local px, py = (x - p.x) / p.scale, (y - p.y) / p.scale
    if math.abs(px - p.cx) <= p.width * 0.5 and math.abs(py - p.cy) <= p.height * 0.5 or math.abs(x - p.cx) <= p.width * 0.5 and math.abs(y - p.cy) <= p.height * 0.5 then
      return px, py
    end
  end
  return x, y
end

function Screen:hero(world, from, to, fraction, staged)
  local l = self.layout
  if not l then
    return
  end
  local s = world.state
  local a, b = from or s.pos, to or s.pos
  local alpha = fraction or 0
  local x = a % 8 + (b % 8 - a % 8) * alpha
  local y = math.floor(a / 8) + (math.floor(b / 8) - math.floor(a / 8)) * alpha
  local ash = type(s.rush) == "table" and s.rush.site
  if ash then
    x, y = 1.9583333333333333, 4.277777777777778
  end
  local layers = self.sortBoard and self.boardLayers
  if layers then
    local feet = math.floor(y * 72 + 70 + (not (not staged or staged.kick) and staged.oy or 0) + 0.5)
    local back = math.max(-1, math.min(7, math.floor((feet - 70) / 72)))
    if back ~= layers.back then
      layers.shadow:SetAsLastSibling()
      for row = 0, back do
        layers.rows[row]:SetAsLastSibling()
      end
      layers.hero:SetAsLastSibling()
      for row = back + 1, 7 do
        layers.rows[row]:SetAsLastSibling()
      end
      layers.back = back
    end
    self.boardLayer = layers.shadow
  elseif self.combatLayers then
    self.boardLayer = self.combatLayers.shadow
  end
  local fallen = s.dead == true or staged and staged.fallen == true
  BoardShadows.hero(self, x * 72 + 36 + (not (not staged or staged.kick) and staged.ox or 0), y * 72 + 36 + (not (not staged or staged.kick) and staged.oy or 0), self.data.config.heroes.active, fallen)
  if layers or self.combatLayers then
    self.boardLayer = layers and layers.hero or nil
  end
  local settings = self.data.config.heroes[self.data.config.heroes.active]
  local steps = (world.walkTiles or 0) + alpha
  local walking = staged and staged.walking or not staged and from ~= nil
  local k = l.size / 576
  if fallen then
    self:fallenHero("Hero", l.x + (x * 72 + 36 + (staged and staged.ox or 0)) * k, l.y + (y * 72 + 70 + (staged and staged.oy or 0)) * k, k)
    self.boardLayer = nil
    return
  end
  if Finia.hero(self, world, staged or s, walking, l.x + (x * 72 + 36) * k, l.y + (y * 72 + 70) * k, k) then
    self.boardLayer = nil
    return
  end
  if staged then
    steps = alpha
  end
  local frameNo = walking and math.floor(steps * settings.framesPerStep) % 8 or 0
  local id, flip, sx, sy, w, h = Board.hero(self.data, ash and {
    facing = {1, 0}
  } or staged or s, frameNo, walking, not staged and not ash and world:floor())
  local tex = self:texture(id)
  if not tex then
    self.boardLayer = nil
    return
  end
  w, h = w or tex.width, h or tex.height
  local sole = id:sub(1, 5) == "grimm" and 76 or h - 2
  local cx = math.floor(x * 72 + 36 + (staged and staged.ox or 0) + 0.5)
  local feet = math.floor(y * 72 + 70 + (staged and staged.oy or 0) + 0.5)
  if staged and staged.contact and id:sub(1, 5) == "grimm" and frameNo == 0 then
    tex, sx, sy = Board.grimmContact(self, id, staged.contact, tex, sx, sy)
  end
  local f = world:floor()
  local court = f.terminalRoom == "arena"
  local wet = court or f.cellar or ash and f.index == self.data.catalog.rules.trialFloor
  if wet then
    self:wineReflection("Hero", tex, cx, feet - 4, 0, sx, sy, w, sole - 4, flip, nil, court)
    self:wineWake("Hero", cx, feet - 4, false, 0, court)
  end
  self:image("Hero", tex, l.x + (cx - math.floor(w / 2)) * k, l.y + (feet - sole) * k, w * k, h * k, sx, sy, w, h, flip)
  if wet then
    self:wineWake("Hero", cx, feet - 4, true, 0, court)
  end
  self.boardLayer = nil
end

function Screen:targetFrame(world, p)
  local l = self.layout
  local owner = world:anchor(p)
  local tile = world:tile(owner)
  local left, right, top, bottom = owner % 8, owner % 8, math.floor(owner / 8), math.floor(owner / 8)
  for _, point in ipairs(tile.kind == "enemy" and world.shapes[tile.type] or {}) do
    local x, y = owner % 8 + point[1], math.floor(owner / 8) + point[2]
    if 0 <= x and x < 8 and 0 <= y and y < 8 then
      left, right = math.min(left, x), math.max(right, x)
      top, bottom = math.min(top, y), math.max(bottom, y)
    end
  end
  local cell = l.size / 8
  require("UIBSTower/Guide").frame(self, "Target", l.x + left * cell, l.y + top * cell, (right - left + 1) * cell, (bottom - top + 1) * cell, 0, 1)
end

local function plainCell(world, p)
  if not p or world:anchor(p) ~= p then
    return false
  end
  local tile = world:tile(p)
  return tile.kind == "empty" and not tile.visit and not tile.decoration and not tile.inspectOnly and not tile.cellarProp and not tile.landing and world:interactionTile(p) == tile
end

function Screen:reuseWalkTarget(session, p)
  local world = session.world
  if not (self.walkWorld == world and self.walkRoom == world:floor() and self.sortBoard and self.boardLayers) or self.layoutDirty or self.gateGuide or session.wallHint or session.hintText or session.busy or session.status or session.menu or session.choices or session.encounter or session.storyBeat or session.playback or session.opening or session.battle or session.stagePlay or session.mimicReveal or session.door or world.state.moveGuidePending then
    return false
  end
  if (session.movement or session.keyWalk and session.inspected == p) and self.walkCursor == session.destination and self.walkEmpty and plainCell(world, p) and plainCell(world, world.state.pos) then
    return true
  end
  if session.keyWalk or session.inspected ~= p then
    return false
  end
  if session.movement and self.walkCursor == p and session.destination == p and self.walkPreview == p and self.walkTile == world:tile(p) then
    return true
  end
  if not (self.walkEmpty and plainCell(world, p) and plainCell(world, world.state.pos)) or self.walkCursor and not plainCell(world, self.walkCursor) then
    return false
  end
  if self.walkCursor ~= p then
    if session.destination ~= p or session.movement and not plainCell(world, session.movement.result.p) then
      return false
    end
    self.boardPass, self.boardLayer = true, self.boardLayers.ground
    self:targetFrame(world, p)
    self.boardLayer, self.boardPass = nil, false
    self.walkCursor, self.walkTile = p, world:tile(p)
  end
  return true
end

function Screen:openingMotion(session)
  local playback, l = session.stagePlay, self.layout
  local k = l.size / 576
  local actor = self:texture("mabel")
  local clips = {
    In = self.bank:lookup("image", "mabelFoamIn"),
    Out = self.bank:lookup("image", "mabelFoamOut")
  }
  
  local function at(p)
    return l.x + (p % 8 * 72 + 36) * k, l.y + (math.floor(p / 8) * 72 + 70) * k
  end
  
  local function paint()
    local visible = {}
    playback:pose(function(p)
      local cx, feet = at(p)
      self:image("OpeningMabel", actor, cx - 36 * k, feet - 71 * k, 72 * k, 72 * k)
      visible.OpeningMabel = true
    end, function(clip, p, u)
      local strip = clips[clip]
      local cx, feet = at(p)
      if strip then
        StageStory.foam(self, "Foam" .. clip, strip, u, cx, feet, k)
        visible[clip] = true
      end
    end, function(a, b, u, walking)
      local dir = {
        b % 8 - a % 8,
        math.floor(b / 8) - math.floor(a / 8)
      }
      self:hero(session.world, a, b, u, {
        facing = dir,
        walking = walking and u < 1
      })
    end)
    
    local function hide(id)
      local n = self.nodes[id]
      if n and n.go.activeSelf then
        n.go:SetActive(false)
      end
    end
    
    if not visible.OpeningMabel then
      hide("OpeningMabel")
    end
    for key, clip in pairs(clips) do
      if not visible[key] then
        for i = 1, #clip.pages do
          hide("Foam" .. key .. "Page" .. i)
        end
      end
    end
  end
  
  self.animations[#self.animations + 1] = paint
  paint()
end

local function boardGroups(ui)
  if not ui.boardLayers then
    local _, actors = element(ui.stage, "BoardActors")
    local groups = {
      root = actors,
      rows = {}
    }
    
    local function child(name)
      local _, r = element(actors, name)
      return r
    end
    
    groups.ground, groups.shadow = child("GroundObjects"), child("HeroShadowLayer")
    for row = 0, 7 do
      groups.rows[row] = child("FootRow" .. row)
    end
    groups.hero = child("WalkingHero")
    ui.boardLayers = groups
  end
  raiseGraphic(ui, ui.boardLayers.root)
  return ui.boardLayers
end

function Screen:newBoardLayer(id)
  local _, rect = element(self.boardLayers.root, id)
  return rect
end

function Screen:boardMotion(owner, draw, seat)
  local layer = seat and self.sortBoard and self.boardLayers.rows[math.floor(seat / 8)]
  if not layer then
    if not self.motionLayer then
      local _, rect = element(self.stage, "BoardMotion")
      self.motionLayer = rect
    end
    layer = self.motionLayer
    self.stageCursor = nil
    layer:SetAsLastSibling()
  end
  local nodes = {}
  self.motionOwner = owner
  
  local function paint()
    if self.motionOwner ~= owner then
      return
    end
    local parent, fixed = self.boardLayer, self.fixedOrder
    self.boardLayer, self.fixedOrder, self.motionNodes = layer, false, nodes
    for n in pairs(nodes) do
      n.used = false
    end
    draw(layer)
    self.boardLayer, self.fixedOrder, self.motionNodes = parent, fixed, nil
    for n in pairs(nodes) do
      if not n.used then
        n.go:SetActive(false)
        nodes[n] = nil
      end
    end
  end
  
  self.animations[#self.animations + 1] = paint
  paint()
end

local function beginImpact(screen, sample)
  local l = screen.layout
  local clip = Widgets.clip(screen, "StoryImpactViewport", l.x, l.y, l.size, l.size)
  if not clip.camera then
    local _, rect = element(clip.rect, "StoryImpactCamera")
    clip.camera = rect
  end
  local parent, animations = screen.clipParent, screen.animations
  
  local function move()
    local x, y = sample()
    local k = l.size / 576
    place(clip.camera, x * k - l.x, y * k - l.y, l.width, l.height)
  end
  
  move()
  screen.clipParent, screen.animations = clip.camera, {}
  return function()
    local board = screen.animations
    screen.clipParent, screen.animations = parent, animations
    animations[#animations + 1] = function(time)
      move()
      screen.clipParent = clip.camera
      for i = 1, #board do
        board[i](time)
      end
      screen.clipParent = parent
    end
  end
end

function Screen:spellCel(id, kind, ms, cx, cy, scale, reduced, front)
  local tex = self:sourceTexture("BSTower/art/scene-fx/spell-" .. kind)
  if not tex then
    return
  end
  local i = math.floor(ms / 40) % 32
  self:image(id, tex, cx - 64 * scale, cy - 64 * scale, 128 * scale, 128 * scale, i % 8 * 128, math.floor(i / 8) * 128 + (front and 512 or 0), 128, 128)
  self.nodes[id].graphic.color = U.Color(1, 1, 1, reduced and 0.54 or 1)
end

local fireFields = {dragonAria = "ash", firePillar = "wild"}

function Screen:spellFireKind(recipe)
  return fireFields[recipe]
end

function Screen:bindSpellFire(session, playback, foe, front, seat)
  local score = playback and playback.score
  local recipe = score and score.recipe
  local nextFire = self:spellFireKind(recipe)
  local prior = foe and self:spellFireKind(foe.groundBook)
  local wasBurning = front and foe and 0 < (foe.burnTurns or 0)
  local igniteAt
  if front and score and not wasBurning then
    for _, beat in ipairs(score.hits or {}) do
      if type(beat.hit) == "table" and beat.hit.burn and not beat.hit.ground then
        igniteAt = score.hits[1].at
        break
      end
    end
  end
  if not prior and not nextFire and not wasBurning and not igniteAt then
    return
  end
  local p = (not playback or not playback.receipt.p) and session.battle and session.battle.p
  local x, y
  if seat then
    x, y = seat[1], seat[2]
  else
    x, y = require("UIBSTower/EndgameArena").point(session, p)
  end
  local id = (front and "SpellFireFront" or "SpellFireBack") .. (seat and foe.type or p)
  local l = self.layout
  local scale = l.size / 576
  local reduced = (session.params or {}).reducedMotion
  if wasBurning or igniteAt then
    local mark = "SpellBurn" .. (seat and foe.type or p)
    local monster = self.data.config.monsters[foe.type]
    local rise = foe.type ~= "abyssEye" and monster and monster.footprint and math.max(0, #monster.footprint - 1) * 24 or 0
    self:node(mark, "RawImage", 0, 0, 0, 0)
    if playback then
      playback.fireLayers = playback.fireLayers or {}
      playback.fireLayers[mark] = "body"
    end
    
    local function burn(ms)
      if igniteAt and playback.age < igniteAt or playback and ((playback.shownEnemyHp or 1) <= 0 or score.hideAt and playback.age >= score.hideAt or score.ashDepartureAt and playback.age >= score.ashDepartureAt) then
        self.nodes[mark].go:SetActive(false)
        return
      end
      self:spellCel(mark, "burn", ms, l.x + x * scale, l.y + (y - rise) * scale, scale, reduced)
    end
    
    self.animations[#self.animations + 1] = burn
    burn(self.clock or 0)
  end
  if not prior and not nextFire then
    return
  end
  local contact = nextFire and (score.hits[#score.hits] or {}).at or 0
  self:node(id, "RawImage", 0, 0, 0, 0)
  if playback then
    playback.fireLayers = playback.fireLayers or {}
    playback.fireLayers[id] = "floor"
  end
  
  local function paint(ms)
    local fire = nextFire and playback.age >= contact and nextFire or prior
    if not fire then
      self.nodes[id].go:SetActive(false)
      return
    end
    self:spellCel(id, fire, ms, l.x + x * scale, l.y + y * scale, scale, reduced, front)
  end
  
  self.animations[#self.animations + 1] = paint
  paint(self.clock or 0)
end

local function auraPlane(hero, node, plane, playback, id)
  local at = hero.rect:GetSiblingIndex()
  local n = node.rect:GetSiblingIndex()
  local slot = at + plane - (at > n and 1 or 0)
  if n ~= slot then
    node.rect:SetSiblingIndex(slot)
  end
  if playback then
    playback.nodes[id] = "image"
  end
end

function Screen:bannerCel(id, l, x, y, right, front, age, exit, pulse, reduced)
  local k = l.size / 576
  local dx, dy = math.floor(x + 0.5) - 96, math.floor(y + 0.5) - 108
  local preview = l ~= self.layout
  local left, top = math.max(preview and l.left or 0, dx), math.max(preview and l.top or 0, dy)
  local w, h = math.min(preview and l.right or 576, dx + 192) - left, math.min(preview and l.bottom or 576, dy + 160) - top
  if age < 0 or 800 <= exit or w <= 0 or h <= 0 then
    if self.nodes[id] then
      self.nodes[id].go:SetActive(false)
    end
    return
  end
  local i = 0 <= exit and 72 + math.floor(exit / 40) or age < 830 and math.floor(age / 40) or 0 <= pulse and pulse < 540 and 58 + math.floor(pulse / 40) or 21 + math.floor((age - 830) / 40) % 37
  local texture = self:sourceTexture("BSTower/art/scene-fx/spell-banner-" .. (front and "front" or "back"))
  if not texture then
    return
  end
  local sx = right and 192 - (left - dx) - w or left - dx
  self:image(id, texture, l.x + left * k, l.y + top * k, w * k, h * k, i % 10 * 192 + sx, math.floor(i / 10) * 160 + top - dy, w, h, right)
  local node = self.nodes[id]
  node.graphic.color = U.Color(1, 1, 1, reduced and 0.75 or 1)
  return node
end

local function battleBanner(screen, session, owner, playback, reduced, hero, x, y)
  local a = playback and playback.score
  local active = 0 < (tonumber(owner.bannerTurns) or 0)
  local birth = a and (a.bannerBirthAt or a.recipe == "banner" and a.playerStart)
  if not active and not birth then
    return
  end
  local battle = session.battle
  local now = screen.clock or 0
  local age = active and (battle and battle.bannerStart and now - battle.bannerStart or 830 + now) or playback.age - birth
  if not active and battle then
    battle.bannerStart = now - age
  end
  local exit = a and a.bannerReleaseAt and playback.age - a.bannerReleaseAt or -1
  local pulse = a and a.bannerPulseAt and playback.age - a.bannerPulseAt or -1
  local p = battle and battle.p or playback.receipt.p
  local target = require("UIBSTower/EndgameArena").point(session, p)
  local right = x > target
  if x < 90 then
    right = true
  elseif 486 < x then
    right = false
  end
  for plane = 0, 1 do
    local id = plane == 0 and "BannerBack" or "BannerFront"
    local node = screen:bannerCel(id, screen.layout, x, y, right, plane == 1, age, exit, pulse, reduced)
    if node then
      auraPlane(hero, node, plane, playback, id)
    end
  end
end

local supportCels = {
  {
    "butterflies",
    "regenTurns",
    "butterflyDance",
    520
  },
  {
    "leaves",
    "orbTurns",
    "natureEcho"
  },
  {
    "wall",
    "wallLayers",
    "fleshWall"
  },
  {
    "wind",
    "evadeTurns",
    "swiftDance"
  },
  {
    "waltz",
    "doubleTurns",
    "liviaWaltz"
  },
  {
    "charge",
    "cutOrbTurns",
    "sparkBolt"
  }
}

local function heroSupport(screen, session, owner, playback, reduced)
  local hero = screen.nodes.Hero
  if not hero or not hero.used then
    return
  end
  local l = screen.layout
  local k = l.size / 576
  local parent, layer = screen.clipParent, screen.boardLayer
  screen.clipParent, screen.boardLayer = hero.rect.parent, hero.rect.parent
  local x, y = require("UIBSTower/EndgameArena").point(session, session.world.state.pos)
  battleBanner(screen, session, owner, playback, reduced, hero, x, y)
  x, y = x + (playback and playback.reviewX or 0), y + (playback and playback.reviewY or 0)
  
  local function show(kind, ms)
    local id = "HeroAura_" .. kind
    screen:spellCel(id, kind, ms, l.x + x * k, l.y + y * k, k, reduced)
    local node = screen.nodes[id]
    if node then
      auraPlane(hero, node, 1, playback, id)
    end
  end
  
  local a = playback and playback.score
  local age = playback and playback.age or 0
  local first = a and a.hits[1]
  local clip = a and a.clips and a.clips[1]
  local gift = a and (a.recipeOpener or clip and clip.id:match("^orb%-") and a.recipe and not screen.data.catalog.rules.starterBooks[a.recipe])
  local body = first and a.hits[1 + (a.swingHits or 0) + (gift and 1 or 0)]
  for _, v in ipairs(supportCels) do
    local turns = owner[v[2]]
    local live = type(turns) == "table" and 0 < #turns or 0 < (tonumber(turns) or 0)
    local fresh = body and a.recipe == v[3] and age >= body.at + (v[4] or 0)
    if v[1] == "charge" and first and (a.transform == "lightning" or a.recipeOpener and a.seq and a.seq[1] == "lightning") then
      fresh = age >= first.at
    end
    if live or fresh then
      show(v[1], screen.clock or 0)
    end
  end
  local marks = tonumber(owner.requiemTurns) or 0
  if a and a.recipe == "requiem" and age >= (a.playerStart or 0) + 460 then
    marks = screen.data.catalog.rules.requiem.turns
  end
  if 0 < marks then
    show("song" .. math.min(3, marks), screen.clock or 0)
  end
  if playback and playback.cutKind then
    local dt = age - playback.cutAt
    if 0 <= dt and dt < 800 then
      show(playback.cutKind, dt)
    end
  end
  screen.clipParent, screen.boardLayer = parent, layer
end

local function battleShield(screen, session, owner, playback, reduced)
  local hero = screen.nodes.Hero
  if not hero or not hero.used then
    return
  end
  local guard = owner and owner.soulShieldGuard
  local active = guard ~= nil and guard ~= Data.null or owner and 0 < (tonumber(owner.soulShieldTurns) or 0)
  local birth = playback and playback.shieldBirthAt
  if not active and not birth then
    return
  end
  local now, battle = screen.clock or 0, session.battle
  local age = active and (battle and battle.shieldStart and now - battle.shieldStart or 470 + now) or playback.age - birth
  if not active and battle then
    battle.shieldStart = now - age
  end
  local release = playback and playback.shieldReleaseAt
  local exit = release and playback.age - release or -1
  if age < 0 or 680 <= exit then
    return
  end
  local cel = 0 <= exit and 48 + math.floor(exit * 28 / 680) or age < 470 and math.floor(age * 20 / 470) or 20 + math.floor((age - 470) * 28 / 800) % 28
  local sheet = screen.bank:lookup("sheet", "fx-soulShield")
  if not sheet then
    return
  end
  local l = screen.layout
  local k = l.size / 576
  local x, y = require("UIBSTower/EndgameArena").point(session, session.world.state.pos)
  x = math.floor(x + (playback and playback.reviewX or 0) + 0.5) - 67
  y = math.floor(y + (playback and playback.reviewY or 0) + 0.5) + 34 - 91
  local left, top = math.max(x, 0), math.max(y, 0)
  local w, h = math.min(x + 134, 576) - left, math.min(y + 118, 576) - top
  if w <= 0 or h <= 0 then
    return
  end
  local parent, layer = screen.clipParent, screen.boardLayer
  screen.clipParent, screen.boardLayer = hero.rect.parent, hero.rect.parent
  local alpha = reduced and (cel < 20 and 0.48 or 0.76) or 1
  for plane = 0, 1 do
    local id = plane == 0 and "SoulShieldBack" or "SoulShieldFront"
    local sy = (math.floor(cel / 8) + (plane == 0 and 10 or 0)) * 118 + top - y
    screen:frame(id, sheet, cel % 8 * 134 + left - x, sy, w, h, l.x + left * k, l.y + top * k, w * k, h * k)
    for i, page in ipairs(sheet.pages) do
      local name = id .. "Page" .. i
      local node = screen.nodes[name]
      if node then
        if sy < page[2] + page[4] and sy + h > page[2] then
          node.graphic.color = U.Color(1, 1, 1, alpha)
          auraPlane(hero, node, plane, playback, name)
        elseif node.go.activeSelf then
          node.go:SetActive(false)
        end
      end
    end
  end
  screen.clipParent, screen.boardLayer = parent, layer
end

function Screen:spellField(session, playback)
  local p = session.battle and session.battle.p or playback and playback.receipt.p
  if not p then
    return
  end
  local owner = session.world:tile(p)
  local e = session.battle and session:battleTarget() or owner
  if not e then
    return
  end
  local score = playback and playback.score
  local gold = 0 < (owner.immuneTurns or 0)
  local l = self.layout
  local k = l.size / 576
  local reduced = (session.params or {}).reducedMotion
  battleShield(self, session, owner, playback, reduced)
  heroSupport(self, session, owner, playback, reduced)
  
  local function show(id, kind, ms, at, dx, dy)
    self:spellCel(id, kind, ms, l.x + (at % 8 * 72 + 36 + (dx or 0)) * k, l.y + (math.floor(at / 8) * 72 + 36 + (dy or 0)) * k, k, reduced)
    if playback then
      playback.nodes[id] = "image"
    end
  end
  
  local now = self.clock or 0
  if score then
    local age = playback.age
    local landed = age >= ((score.hits[#score.hits] or {}).at or 0)
    local recipe = score.recipe
    if recipe == "awakening" and landed then
      gold = true
    end
    for i, beat in ipairs(score.hits) do
      local h = beat.hit
      if type(h) == "table" then
        local dt = age - beat.at
        local kind = h.lifeHit and "life"
        if kind and 0 <= dt and dt < 1280 then
          show("ReviewStrike" .. i, kind, dt, p)
        end
      end
    end
  end
  if gold then
    if self.nodes.Hero then
      self.nodes.Hero.graphic.color = U.Color(1, 0.83, 0.26, 1)
    end
    show("ReviewGold", "gold", now, session.world.state.pos, playback and playback.reviewX, playback and playback.reviewY)
  end
end

function Screen:groundStair(world)
  local f, l = world:floor(), self.layout
  local p = f.start
  local t = p and world:shownTile(p)
  if not t or t.kind ~= "down" or Board.entity(t, f) == "campfireLoop" then
    return
  end
  local art = Board.returnStair(self.data, f)
  local entry = self.bank:lookup("image", "loot-" .. art)
  if not entry then
    return
  end
  local side = l.size / 8
  local x, y = l.x + p % 8 * side, l.y + p // 8 * side
  self:frame("ReturnStair", entry, 0, 0, 72, 72, x, y, side, side)
  if art == "stairsDown" and not self.data.config.loot.sprites.stairsDown then
    BoardLights.stairwell(self, pixelTexture, x, y, side)
  end
end

function Screen:board(world, playback, selected, session, target)
  self.combatLayers = nil
  local l = self.layout
  local s, f = world.state, world:floor()
  if self.warmCorridor and self.warmCorridor.index == s.floor then
    finishCorridor(self, self.warmCorridor.seed == s.seed)
  end
  local k = l.size / 576
  self.sortBoard = not playback and f.terminalRoom ~= "parlor" and (type(s.rush) ~= "table" or not s.rush.site) and (not session or not session.storyBeat and not session.fifthCut and not session.dollFlight and not session.stagePlay)
  local farewell = session and session.kaiserFarewell and require("UIBSTower/KaiserFarewell")
  local retreat = session and s.floor == 6 and (type(f.owlBloodRoute) == "table" or type(f.owlDeparture) == "table" and not playback and not session.battle)
  if farewell or retreat and not playback and not session.battle then
    self.sortBoard = true
  end
  if session and (Story.nordenMotion(session.storyBeat) or session.storyBeat and session.storyBeat.id == "courtStatue") then
    self.sortBoard = true
  end
  if session then
    self.boardPass = true
    if not playback and s.floor + 1 == #s.floors and require("UIBSTower/FinalReplay").board(self, session, pixelTexture) then
      if target then
        self:targetFrame(world, target)
      end
      self.boardPass = nil
      return true
    end
    session.parlorShot = nil
    local arena = require("UIBSTower/EndgameArena").board(self, session, playback, pixelTexture)
    self.boardPass = nil
    if arena then
      return
    end
  end
  local wicks, lighting
  local sanctum = f.terminalRoom == "blood" and require("UIBSTower/Sanctum")
  if f.library then
    self:image("Library", self:texture("libraryHall"), l.x, l.y, l.size, l.size)
    self:groundStair(world)
    lighting = BoardLights.corridor(self, f, pixelTexture)
  elseif f.cellar then
    cellarGround(self, f, k)
  elseif sanctum then
    sanctum.ground(self, world, pixelTexture)
  elseif Masonry.randomSanctum(f) then
    wicks = require("UIBSTower/Sanctum").randomGround(self, world, pixelTexture, session)
  else
    local parent = self.clipParent
    local battle = session and session.battle
    local ground = battle and self.battleGround
    if battle then
      if not self.groundPlane then
        local _, plane = element(self.stage, "BattleGround")
        self.groundPlane = plane
      end
      if parent ~= self.groundParent then
        self.groundPlane:SetParent(parent or self.stage, false)
        self.groundParent = parent
      end
      place(self.groundPlane, 0, 0, l.width, l.height)
      self.groundPlane:SetAsLastSibling()
      self.clipParent = self.groundPlane
    end
    if ground and ground.floor == s.floor and ground.layout == l and not ground.invalid and ground.x == l.x and ground.y == l.y and ground.size == l.size and ground.room == f.terminalRoom then
      for _, node in ipairs(ground) do
        node.used = true
      end
    else
      self.battleGround = nil
      if battle then
        ground = self:beginGroup()
        ground.floor, ground.room, ground.x, ground.y, ground.size = s.floor, f.terminalRoom, l.x, l.y, l.size
        self.battleGround = ground
      end
      for p = 0, 63 do
        local id, sx, sy, sw, sh = Board.ground(p, s.floor, f.terminalRoom == "parlor")
        self:image("Ground" .. p, self:floorTexture(id, f), l.x + p % 8 * 72 * k, l.y + math.floor(p / 8) * 72 * k, 72 * k, 72 * k, sx, sy, sw, sh)
      end
      self.recordGroup = nil
    end
    self.clipParent = parent
    Writing.base(self, world)
    if f.terminalRoom == "arena" then
      require("UIBSTower/EndgameArena").ground(self, false)
      self:wineFilm("ArenaWine", l.x, l.y, k)
    end
    self:image("Masonry", self:walls(f), l.x, l.y, l.size, l.size)
    self:groundStair(world)
    lighting = BoardLights.corridor(self, f, pixelTexture)
  end
  if session then
    require("UIBSTower/KaiserResidue").ground(self, session)
  end
  if session then
    require("UIBSTower/KaiserWallBlood").draw(self, session)
  end
  if session then
    require("UIBSTower/BossDeath").floor(self, session)
  end
  if sanctum then
    wicks = sanctum.environment(self, world, session, pixelTexture)
  end
  StatSouls.ground(self, world)
  BoardShadows.board(self, world, playback, session, lighting)
  if session and not f.wineStory then
    Wine.ground(self, session)
  end
  if playback then
    playback:ground(self)
  end
  CombatBlood.ground(self, playback or session and session.storyBeat and session.storyBeat.bloodTrack)
  local nordenActors = session and Norden.board(self, session)
  if sanctum and session and not session.menu and session.storyBeat and session.storyBeat.id == "hood" and not f.hoodCutin then
    require("UIBSTower/EndgameArena").hood(self, session.storyBeat, f.eyeSeat, true)
  end
  local roots = sanctum and sanctum.foreground(self, world, session and session.params and session.params.reducedMotion)
  local eyeMist = sanctum and type(f.bossBlood) == "table" and (f.bossBlood[tostring(f.eyeSeat)] or f.bossBlood[f.eyeSeat])
  local layers = self.sortBoard and boardGroups(self)
  if not layers and (selected or playback or session and session.battle) then
    self.combatLayers = boardGroups(self)
  end
  local planes = layers or self.combatLayers
  if retreat and not layers then
    require("UIBSTower/OwlRetreat").board(self, session, {
      ground = self.stage
    })
  end
  local farewellLayers = farewell and farewell.prepare(self, session)
  self.boardPass = true
  if f.terminalRoom == "blood" and type(f.farewellSeat) == "number" then
    self.boardLayer = layers and (type(f.lastBlood) == "number" and layers.ground or layers.rows[math.floor(f.farewellSeat / 8)])
    require("UIBSTower/EndgameWatch").sanctum(self, f)
    self.boardLayer = nil
  end
  local hit = session and session.maidenBreak
  local court = session and session.courtPrize
  local airborne = court and court.tile.courtOrigin and court.age < 754 and world:shownTile(court.seat) == court.tile and court.seat
  local search = session and session.bearSearch
  if search then
    self.boardLayer = layers and layers.rows[math.floor(search.p / 8)]
    Early.drawSearch(self, session)
    self.boardLayer = nil
  end
  local focusDrawn = false
  for p = 0, 63 do
    if hit and not hit.clot and hit.p == p then
      local layer = layers and (eyeMist and layers.ground or layers.rows[math.floor(p / 8)])
      require("UIBSTower/Endgame").drawMaiden(self, hit, layer)
    end
    local t = world:shownTile(p)
    local col, row = p % 8, math.floor(p / 8)
    local x, y = l.x + col * 72 * k, l.y + row * 72 * k
    local behind = self.floorLoot[t.kind] and world:covering(p, false)
    if (not f.cellar or p ~= f.exit and p ~= f.start and not t.cellarProp) and (not roots or t.kind ~= "sanctumClot") and (t.kind ~= "wall" or t.decoration) and (behind or world:anchor(p) == p) and not Board.waitingObject(f, session, p, t) then
      if planes then
        local emerging = hit and hit.p == p and hit.released and t.maidenBook or search and search.seat == p
        local onGround = Board.onGroundPlane(world, t) or eyeMist and t.kind == "ironMaiden"
        self.boardLayer = not emerging and onGround and planes.ground or layers and layers.rows[row]
        if farewellLayers and farewellLayers.drops[p] then
          self.boardLayer = farewellLayers.drops[p]
        end
      end
      local id = Board.entity(t, f)
      if t.kind == "up" or p == f.exit and t.kind == "enemy" and t.exit then
        if p == target and t.portalChallenge then
          self:targetFrame(world, target)
          focusDrawn = true
        end
        local actorLayer = self.boardLayer
        if planes then
          self.boardLayer = planes.ground
        end
        Portal.draw(self, world, "ExitGate", x, y, k)
        self.boardLayer = actorLayer
      end
      local gate = session and session.gateArrival
      local forming = gate and gate.p == p
      if forming then
        require("UIBSTower/EndgameArena").challenger(self, "GateChallenger", gate, col * 72 + 36, row * 72 + 36)
      end
      local burning = session and ((not playback or not playback.receipt.p) and session.battle and session.battle.p) == p
      if burning and t.groundBook and target == p and not focusDrawn then
        self:targetFrame(world, p)
        focusDrawn = true
      end
      local orbit = burning and not forming and require("UIBSTower/Guide").guardOrbit(self, session, p, playback)
      if orbit then
        orbit("back")
      end
      if burning then
        self:bindSpellFire(session, playback, t, false)
      end
      local drewObject = forming or session and session.openingChest and session.openingChest.p == p or p == airborne or t.kind == "up" or EnemySprites.draw(self, world, t, p, x, y, k, playback, selected, session and session.storyBeat) or self:floorObject(t, f, p, id, x, y, k, session and session.storyBeat, session)
      local tex, actorPath
      if not drewObject and id == "mabel" then
        local art = StageStory.mabelArt(self.data.config, world)
        actorPath = self.bank:lookup("image", art).pages[1][5]
        tex = self:sourceTexture(actorPath)
      elseif not drewObject and id == "prisonGate" and Masonry.randomSanctum(f) then
        tex = self:sourceTexture(self.bank:lookup("image", "loot-sanctumRailGate").pages[1][5])
      elseif not drewObject and id then
        tex = self:texture(id)
      end
      if tex then
        local w, h = tex.width, tex.height
        if id:sub(1, 4) == "orb-" then
          w, h = 32, 32
        elseif id == "campfireLoop" then
          w, h = 72, 72
        end
        local dx = x + (36 - w / 2) * k
        local dy = y + (id == "mabel" and -1 or t.kind == "enemy" and 70 - h or (72 - h) / 2) * k
        if id:sub(1, 4) == "orb-" then
          self:flipbook("Entity" .. p, self:orbSheet(tex, id), tex.width / w, 1, self.data.config.interface.orbs.orbCycleMs, dx, dy, w * k, h * k)
        elseif id == "campfireLoop" then
          self:flipbook("Camp" .. p, singlePage(tex, Art[id]), 8, 6, self.data.config.interface.sceneShadow.campCycleMs, dx, dy, w * k, h * k)
        else
          self:image("Entity" .. p, tex, dx, dy, w * k, h * k, 0, 0, w, h)
          local eye = self.eyeSheets and self.eyeSheets[actorPath or Art[id]]
          if eye then
            self:bindEyes(self.nodes["Entity" .. p], eye, false)
          end
        end
        if f.terminalRoom == "arena" and t.kind == "campfire" then
          self:courtFireReflection(f.campLit and "Camp" .. p .. "Page1" or "Entity" .. p, p, true)
        end
        if id == "prisonGate" then
          local rowIndex = ({
            gold = 0,
            blood = 1,
            blue = 2
          })[t.color]
          if rowIndex then
            do
              local graphic = self:node("Lock" .. p, "RawImage", x + 46 * k, y + 35 * k, 12 * k, 16 * k)
              local keyhole = self:texture("prisonKeyhole")
              graphic.texture = keyhole
              local previous
              
              local function paint(ms)
                local frameNo = math.floor(ms * 12 / 1000) % 24
                if frameNo == previous then
                  return
                end
                previous = frameNo
                graphic.uvRect = U.Rect(frameNo * 12 / keyhole.width, 1 - (rowIndex + 1) * 16 / keyhole.height, 12 / keyhole.width, 16 / keyhole.height)
              end
              
              self.animations[#self.animations + 1] = paint
              paint(self.clock or 0)
            end
          end
        end
      elseif not drewObject and t.kind ~= "empty" then
        local entry = self.bank:lookup("image", "loot-" .. (id or t.kind))
        if entry and entry.w <= 144 and 144 >= entry.h then
          self:frame("Fixture" .. p, entry, 0, 0, entry.w, entry.h, x + (36 - entry.w / 2) * k, y + (72 - entry.h) * k, entry.w * k, entry.h * k)
        end
      end
      if burning then
        self:bindSpellFire(session, playback, t, true)
      end
      if orbit then
        orbit("front")
      end
    end
  end
  if airborne then
    local row = math.floor(airborne / 8)
    self.boardLayer = layers and layers.rows[row]
    self:floorObject(court.tile, f, airborne, Board.entity(court.tile, f), l.x + airborne % 8 * 72 * k, l.y + row * 72 * k, k, nil, session)
  end
  self.boardLayer = nil
  if hit and hit.clot then
    require("UIBSTower/Endgame").drawMaiden(self, hit)
  end
  if session then
    self.boardLayer = layers and layers.ground
    if session.healFx then
      require("UIBSTower/FieldFeedback").drink(self, session, true)
    end
    require("UIBSTower/BossDeath").foreground(self, session)
    self.boardLayer = nil
  end
  local enemyFocus = target and planes and world:tile(world:anchor(target)).kind == "enemy"
  local framed = focusDrawn or enemyFocus or target and wicks and 0 < #wicks
  if framed and not focusDrawn then
    self.boardLayer = planes and planes.ground
    self:targetFrame(world, target)
    self.boardLayer = nil
  end
  if wicks then
    require("UIBSTower/Sanctum").wallCandles(self, wicks, layers, pixelTexture)
  end
  if nordenActors then
    nordenActors(layers)
  end
  if session and f.terminalRoom == "blood" and f.eyeSeat then
    require("UIBSTower/EndgameAlly").board(self, session, layers)
  end
  if session and session.offering then
    require("UIBSTower/FieldFeedback").drawOffering(self, session)
  elseif session and session.openingChest then
    require("UIBSTower/FieldFeedback").chest(self, session)
  elseif session and session.dollFlight then
    local v = session.dollFlight
    self:boardMotion(v, function(layer)
      DollFlight.draw(self, session, false)
      local dx, dy = DollFlight.heroOffset(session)
      if v.age < 0 then
        self:hero(world, v.approach, v.source, 1 + v.age / v.walkMs)
      else
        self:hero(world, nil, nil, nil, {
          facing = s.facing,
          ox = dx,
          oy = dy,
          kick = true
        })
      end
      self.boardLayer = layer
      DollFlight.draw(self, session, true)
    end)
  elseif farewell then
    self:hero(world, nil, nil, nil, {
      facing = Board.battleFacing(s.pos, session.kaiserFarewell.p, s.facing)
    })
  else
    self:hero(world)
  end
  if session and session.battle and not playback then
    self:spellField(session)
    self.animations[#self.animations + 1] = function()
      self:spellField(session)
    end
  end
  if session then
    Writing.foreground(self, session)
  end
  if session and session.healFx then
    require("UIBSTower/FieldFeedback").drink(self, session, false)
  end
  if session and session.heroDaze then
    require("UIBSTower/FieldFeedback").daze(self, session, "heroDaze")
  end
  if session and session.foeDaze then
    require("UIBSTower/FieldFeedback").daze(self, session, "foeDaze")
  end
  if retreat and layers then
    require("UIBSTower/OwlRetreat").board(self, session, layers)
  end
  if farewell then
    farewell.board(self, session)
  end
  if session and session.maxHpBloom then
    self:maxHpEffect(session, l.x, l.y)
  end
  self.boardPass = nil
  return framed
end

function Screen:maxHpEffect(session, x, y)
  local bloom = session.maxHpBloom
  if not bloom or bloom.floor ~= session.world.state.floor then
    return
  end
  local sheet = self.bank:lookup("image", "maxHpBloom")
  local pages = {}
  local emit = frameWriter(self, "MaxHpBloom", pages)
  local k = self.layout.size / 576
  local reduced = self.popupReduced
  local tint = U.Color(1, 1, 1, reduced and 0.56 or 1)
  self:label("MaxHpGain", "+" .. bloom.amount, 0, 0, 88 * k, 24 * k, math.floor(17 * k + 0.5), true, U.Color(1, 0.9294117647058824, 0.6745098039215687, 1), "bold")
  local label = self.nodes.MaxHpGain
  local last
  
  local function paint()
    local frame = math.min(35, math.max(0, math.floor((session.elapsedMs - bloom.start) * 0.024)))
    local sx, sy = frame % 6 * 144, math.floor(frame / 6) * 144
    local cx, cy = require("UIBSTower/PickupFlight").hero(session)
    cx, cy = math.floor(cx + 0.5), math.floor(cy + 0.5)
    local top = math.max(-10, cy - 78)
    ArtBank.draw(sheet, sx, sy, 144, 120, x + (cx - 72) * k, y + top * k, 144 * k, 120 * k, false, emit)
    local visible = 6 <= frame and frame < 34
    if last == nil or visible ~= (6 <= last and last < 34) then
      label.go:SetActive(visible)
    end
    if visible then
      local lift = reduced and 0 or math.floor(8 * math.max(0, 1 - (frame - 6) / 10) ^ 2 + 0.5)
      local tx, ty = math.max(34, math.min(542, cx)), (top < 16 and cy + 49 or top + 9) + lift
      place(label.rect, x + (tx - 44) * k, y + (ty - 12) * k, 88 * k, 24 * k)
    end
    for _, page in pairs(pages) do
      if page.seen then
        page.node.graphic.color = tint
      elseif page.visible then
        page.node.go:SetActive(false)
        page.visible = false
      end
      page.seen = false
    end
    last = frame
  end
  
  paint()
  self.animations[#self.animations + 1] = paint
end

function Screen:enemyHealth(hp, maxHp)
  ExploreHud.health(self, hp, maxHp, "EnemyHealth")
end

local intentColors = {
  guard = 12445439,
  charge = 16766857,
  lockedCharge = 16752019,
  breaker = 16752019,
  finale = 16752019,
  ritual = 16752019,
  exposed = 10282717
}

function Screen:battleHeader(session, details)
  local e = session:battleTarget()
  local x, y, w = BattleControls.geometry(self)
  self.guideAvoid, self.guideBag = {}, nil
  local inner = w - 50
  x, y = x + 25, y + 26
  local bestiary = require("UIBSTower/Bestiary")
  local name = bestiary.enemyName(session, e)
  local owner = e.wineTurn == "ready" and self:text("extraAction") or e.wineTurn == "followup" and self:text("extraUsed") or ""
  local mead = session.world:tile(session.battle.p).meadActions
  if 0 < (mead or 0) then
    owner = (owner ~= "" and owner .. " \194\183 " or "") .. self:format("meadActive", {n = mead})
  end
  local ownerW = owner ~= "" and math.min(inner * 0.5, Widgets.measure(self, owner, 17)) or 0
  local infoSize = 42.5
  local titleW = inner - infoSize - 8 - (0 < ownerW and ownerW + 8 or 0)
  local titleH, ownerH = 42.5, self.supplement and 26 or 17
  local nameWidth = math.max(1, titleW - 51.25)
  local size = math.max(12, math.min(25, math.floor(25 * nameWidth / math.max(1, Widgets.measure(self, name, 25)))))
  bestiary.portrait(self, "BattlePortrait", e.type, x, y, 42.5, 42.5)
  self:label("BattleName", name, x + 51.25, y, nameWidth, titleH, size, false, menuRgb(16768455))
  local infoX = x + inner - infoSize
  local infoY, iconSize = y + (titleH - infoSize) * 0.5, 30
  self:button("rec.battle", "", infoX, infoY, infoSize, infoSize, 27, false, session)
  local inset = (infoSize - iconSize) * 0.5
  self:menuIcon("BattleInfo", "BATTLE_INFO", infoX + inset, infoY + inset, iconSize)
  self:label("BattleOwner", owner, infoX - 8 - ownerW, y + (titleH - ownerH) * 0.5, math.max(1, ownerW), ownerH, 17, true, menuRgb(16768424))
  local hp = session.playback and session.playback.shownEnemyHp or e.hp
  local maxHp = e.maxHp or e.hp
  local healthY = y + titleH + 4
  ExploreHud.enemyHealth(self, session, hp, maxHp, x, healthY, 27)
  local intentSize = math.max(11, math.min(14, math.floor(14 * inner / math.max(1, Widgets.measure(self, details.stance, 14)))))
  self:label("EnemyIntent", details.stance, x, healthY + 27, inner, 22, intentSize, false, menuRgb(intentColors[details.intent] or 13155019))
  local barY = healthY + 49 + 6
  ExploreHud.lifeTrack(self, session, "EnemyHealth", x, barY, inner, hp, maxHp)
  local font = self.data.config.interface.layout.journalFontSize
  local statsY = barY + 22
  local iconX, iconY
  local leading = 1.4
  local first = details.beforeIcon and details.beforeIcon:match([[
^([^
]+)
]])
  if first and inner < Widgets.measure(self, first, font) then
    local left, right = first:match("^(.*) \194\183 (.+)$")
    if not left then
      left, right = first:match("^(.*)\227\131\187(.+)$")
    end
    if left then
      local wrapped = left .. "\n" .. right
      details.stats = wrapped .. details.stats:sub(#first + 1)
      details.beforeIcon = wrapped .. details.beforeIcon:sub(#first + 1)
    end
  end
  if details.beforeIcon then
    local advance = math.max(1, ExploreHud.measure(self, "X X", font) - ExploreHud.measure(self, "XX", font))
    local gap = string.rep(" ", math.ceil(font * 1.48 / advance))
    local last = details.beforeIcon:match([[
[^
]*$]])
    local _, breaks = details.beforeIcon:gsub("\n", "")
    local before = Widgets.measure(self, last, font)
    iconX = before % inner
    if inner < before then
      local word = last:match("%s+(%S+)$")
      if word then
        iconX = Widgets.measure(self, word, font)
      end
    end
    iconY = (breaks + math.floor(before / inner)) * font * leading + font * 0.18
    if inner < iconX + font * 1.48 then
      iconX = 0
      iconY = iconY + font * leading
      gap = "\n" .. gap
    end
    details.stats = details.stats:gsub("\239\191\188", gap)
  end
  local lines = 0
  for line in (details.stats .. "\n"):gmatch("(.-)\n") do
    lines = lines + math.max(1, math.ceil(ExploreHud.measure(self, line, font) / inner))
  end
  local height = math.max(y + 196 - statsY, math.ceil(2 * font * leading) + 2)
  local headerBottom = statsY + height
  details.bagY = headerBottom + 8
  self.guideAvoid[#self.guideAvoid + 1] = {
    x = x,
    y = y,
    w = inner,
    h = headerBottom - y
  }
  if self.battleStatsTarget ~= e then
    self.battleStatsTarget = e
    session.battleStatsOffset = 0
  end
  self:scrollText(session, "EnemyStats", details.stats, x, statsY, inner, height, font)
  local g = self.nodes.EnemyStats.graphic
  g.color = menuRgb(13679307)
  local native, nominal = g.font and g.font.lineHeight or 0, g.font and g.font.fontSize or 0
  local ratio = 0 < native and 0 < nominal and native / nominal or self.supplement and 1.5 or 1
  g.lineSpacing = leading / ratio
  g.verticalOverflow = U.VerticalWrapMode.Overflow
  local region = self.storyTextRegion
  region.height = math.max(height, math.ceil(g.preferredHeight or 0), lines * font * leading)
  region.range = region.height - height
  self:scrollStory(session, 0)
  if iconX then
    local key = "orb-" .. details.element
    local tex = self:texture(key)
    if tex then
      local parent = self.clipParent
      self.clipParent = self.nodes.EnemyStats.rect
      self:flipbook("EnemyWeakness", self:orbSheet(tex, key), tex.width / 32, 1, self.data.config.interface.orbs.orbCycleMs, iconX, iconY, font * 1.2, font * 1.2)
      self.clipParent = parent
    end
  end
end

function Screen:encounter(session)
  local e = session:battleTarget()
  if not e or e.kind ~= "enemy" then
    return
  end
  local x, _, w, _, top, h = BattleControls.geometry(self)
  local details = self.battleDetails
  local owl = session.playback and session.playback.score.owl
  local prelude = require("UIBSTower/OwlOpening")
  if owl or prelude.pending(session) then
    local title = prelude.title(session, owl)
    local width = w - 50
    local size = math.max(18, math.min(27, math.floor(27 * width / math.max(1, Widgets.measure(self, title, 27)))))
    self:label("OwlTurnOwner", title, x + 25, top, width, h, size)
    self.nodes.OwlTurnOwner.graphic.lineSpacing = Widgets.leading(self, self.nodes.OwlTurnOwner.graphic.font, 1.15)
    return
  end
  local attack, forecast = details.attack, details.forecast
  local counter = BattleControls.draw(self, session, e, attack, forecast)
  Early.drawBattleGuide(self, session, e, attack, forecast, counter)
  BattleControls.spellHint(self, session)
end

function Screen:hud(session)
  local l, s = self.layout, session.world.state
  local w = l.side
  self.battleDetails = BattleControls.details(self, session)
  ExploreHud.leftPanel(self, session, l)
  local right, panelTop, _, bottom, actionsY = BattleControls.geometry(self)
  self:card("BattlePanel", right, panelTop, w, bottom - panelTop, "hud")
  local details = self.battleDetails
  if not details then
    return
  end
  require("UIBSTower/Guide").stance(self, session, details.intent, details.cooling)
  self:battleHeader(session, details)
  local canArrange = not session.playback and session.orbs:canArrange(s, session.battle)
  local inner = w - 50
  local top = details.bagY
  self.guideBag = {
    x = right + 25,
    y = top,
    w = inner * 0.74 - 8,
    h = actionsY - 8 - top
  }
  local controlsY = top + 7
  self:box("BattleBagTop", right + 25, top, inner, 1, menuRgb(7489369))
  self:box("BattleBagBottom", right + 25, actionsY - 9, inner, 1, menuRgb(7489369))
  local buttonH = ExploreHud.bagHeading(self, session, right + 25, controlsY, inner, true, canArrange)
  local columns = self.data.catalog.rules.orbColumns
  local gy = controlsY + buttonH + 6
  local slotW = (inner - 4 * (columns - 1)) / columns
  local footer = 68
  local slotH = math.min(slotW, (actionsY - 15 - gy + 4 - footer) / columns - 4, self.data.config.interface.battleOrbs.battleOrbHeight * 1.4)
  local active = {}
  for order, slot in ipairs(session.orbs.chosen) do
    active[slot] = order
  end
  for i = 0, columns * columns - 1 do
    local bx, by = right + 25 + i % columns * (slotW + 4), gy + math.floor(i / columns) * (slotH + 4)
    self:orbSlot(session, i, active[i], bx, by, slotW, slotH, canArrange)
  end
end

function Screen:orbTrace(gesture)
  local points = {}
  if gesture and gesture.mode == "battle" and gesture.dragging and #gesture.path > 1 then
    for _, slot in ipairs(gesture.path) do
      for _, box in ipairs(self.hits) do
        if box.id == "orb" .. slot then
          points[#points + 1] = {
            box.x + box.w / 2,
            box.y + box.h / 2
          }
          break
        end
      end
    end
    points[#points + 1] = {
      gesture.x,
      gesture.y
    }
  end
  for i = 1, #points - 1 do
    local p, q = points[i], points[i + 1]
    local dx, dy = q[1] - p[1], q[2] - p[2]
    local id = "OrbTrace" .. i
    self:box(id, p[1], p[2], math.sqrt(dx * dx + dy * dy), 3, U.Color(1, 0.898, 0.659, 1))
    local rect = self.nodes[id].rect
    rect.pivot = U.Vector2(0, 0.5)
    rect.anchoredPosition = U.Vector2(p[1], -p[2])
    rect.localEulerAngles = U.Vector3(0, 0, -math.deg(math.atan(dy, dx)))
  end
  for i = math.max(1, #points), self.traceSegments or 0 do
    self.nodes["OrbTrace" .. i].go:SetActive(false)
  end
  self.traceSegments = math.max(0, #points - 1)
end

local function drawCosmos(ui, l)
  local sky = ui:texture("uiCosmos")
  if not sky then
    return
  end
  sky.filterMode = U.FilterMode.Bilinear
  local height = sky.height / 3
  
  local function layer(id)
    ui:image(id, sky, 0, 0, l.width, l.height, 0, 0, sky.width, height)
    return ui.nodes[id].graphic
  end
  
  local back, front = layer("CosmosBack"), layer("CosmosFront")
  local current
  
  local function tick(ms)
    local t = 2 - math.abs(2 - ms / 1800 % 4)
    local key = math.min(1, math.floor(t))
    if key ~= current then
      back.uvRect = U.Rect(0, (2 - key) / 3, 1, 0.3333333333333333)
      front.uvRect = U.Rect(0, (1 - key) / 3, 1, 0.3333333333333333)
      current = key
    end
    front.color = U.Color(1, 1, 1, t - key)
  end
  
  tick(ui.clock or 0)
  ui.animations[#ui.animations + 1] = tick
end

function Screen:dialoguePortrait(portrait, trio, x, y, h)
  local inset = 37
  if trio or portrait then
    local px, py = x + inset, y + (h - 170) / 2
    local border = Widgets.insetFrame(self, "DialoguePortrait", px, py, 170, 170, menuRgb(9396601), menuRgb(1182486))
    local inside = 170 - 2 * border
    if trio then
      require("UIBSTower/LateTrain").portrait(self, px + border, py + border, inside)
    else
      local side = inside * (portrait.canvasSize or 180) / 180
      local lift = (portrait.canvasLift or 0) * inside / 180
      Story.face(self, portrait, "SpeakerPortrait", px + (170 - side) / 2, py + (170 - side) / 2 - lift, side)
    end
    inset = inset + 200
  end
  return inset
end

function Screen:dialogueReceipts(rows, x, y, w, h, atTop)
  if type(rows) ~= "table" or #rows == 0 then
    return
  end
  local entries, width = {}, 0
  local bag = require("UIBSTower/Inventory")
  local loot = self.data.config.loot
  for _, row in ipairs(rows) do
    for _, g in ipairs(row.kind == "gear" and loot.gear or loot.supplies) do
      if g.id == row.id then
        local text = self:format("gearReceivedName", {
          item = g.name
        })
        width = math.max(width, Widgets.measure(self, text, 26))
        entries[#entries + 1] = {
          text = text,
          art = g.art or g.id,
          equipment = row.kind == "gear" and g or nil
        }
        break
      end
    end
  end
  if #entries == 0 then
    return
  end
  local padX, padY = 18 + frameBorder, 8 + frameBorder
  local icon, gap, rowH = 40, 10, 44
  local left = x + frameBorder
  local labelX = padX + icon + gap
  local box = math.min(w - 2 * frameBorder, math.ceil(width) + labelX + padX)
  local height = #entries * rowH + 2 * padY
  local top = atTop and y + h - frameBorder + 12 or y + frameBorder - height - 12
  self:popupCard("DialogueReceipts", left, top, box, height, "receipt")
  for i, row in ipairs(entries) do
    local ry = top + padY + (i - 1) * rowH
    bag.drawIcon(self, "DialogueGiftIcon" .. i, row, left + padX, ry + (rowH - icon) / 2, icon, function()
    end)
    self:label("DialogueGiftText" .. i, row.text, left + labelX, ry, box - labelX - padX, rowH, 26, false, U.Color(1, 0.8745098039215686, 0.611764705882353, 1))
  end
  endPopupLayer(self)
end

function Screen:dialogue(session, dialogue, memory)
  local l = self.layout
  local dialogId, line, mode = dialogue.id, dialogue.line, dialogue.mode
  local question = dialogue.choiceSeat ~= nil
  local windows = Widgets.popup(self)
  local x = self.data.config.interface.layout.edgeInset
  local w, h = l.width - 2 * x, l.dialogueHeight
  local y = dialogue.atTop and 24 or l.height - h - 24
  self:card("Dialogue", x, y, w, h)
  self:dialogueReceipts(dialogue.receipts, x, y, w, h, dialogue.atTop)
  local speaker, portrait = Story.identity(self, session, dialogId, line)
  local inset = self:dialoguePortrait(portrait, memory == "nineteenthTrain" and line.cue == "merge", x, y, h)
  local timing = dialogId and self.data.config.cinematics[dialogId]
  if portrait and line.cue == "protest" and timing and timing.protestMs and not session.params.reducedMotion then
    local offsets = {
      0,
      -9,
      7,
      -5,
      3,
      0
    }
    local span = math.max(1, timing.protestMs)
    local parts = {}
    for id, node in pairs(self.nodes) do
      if node.used and (id == "DialoguePortraitEdge" or id == "DialoguePortraitWell" or id:match("^SpeakerPortrait")) then
        parts[#parts + 1] = {
          rect = node.rect,
          base = node.rect.anchoredPosition
        }
      end
    end
    local finished = false
    
    local function shake()
      if finished then
        return
      end
      local t = math.min(5, math.max(0, session.elapsedMs - session.lineStarted) * 5 / span)
      finished = 5 <= t
      local i = math.min(4, math.floor(t))
      local dx = offsets[i + 1] + (offsets[i + 2] - offsets[i + 1]) * (t - i)
      for _, part in ipairs(parts) do
        part.rect.anchoredPosition = U.Vector2(part.base.x + dx, part.base.y)
      end
    end
    
    self.animations[#self.animations + 1] = shake
    shake()
  end
  local memoryRed = memory and U.Color(1, 0.40784313725490196, 0.40784313725490196, 1)
  local speakerSize, bodySize = windows.popupTitleSize, windows.popupBodySize
  local speakerHeight = 1.2 * speakerSize
  local padY = 3 + math.max(18, 8 / l.scale)
  local lineY = padY + (speaker and speaker ~= "" and speakerHeight * 1.1 or 0)
  local terminal = dialogue.terminal
  local touch = math.max(64, 44 / l.scale)
  local reserved = question and 37 or touch + 3
  if terminal then
    local fs = windows.popupActionSize
    local bh = math.max(64, 44 / l.scale)
    local stack = session.world.state.stationEnding == true or self.height <= 650
    local gap = session.world.state.stationEnding == true and 0 or 8
    local actions = {
      {
        "replayFinal",
        "GO"
      }
    }
    if session:canRestart() then
      actions[2] = {"restart", "RESTART"}
    end
    local pad, icon, labelGap = (self.height <= 650 and 10 or 18) + 2, 28, 10
    local widest, total = 0, (#actions - 1) * 12
    for _, item in ipairs(actions) do
      item.text = self:text(item[1])
      item.width = math.max(176, Widgets.measure(self, item.text, fs, "button") + 2 * pad + icon + labelGap)
      widest, total = math.max(widest, item.width), total + item.width
    end
    local span = stack and widest or total
    reserved = span + 65
    local left = x + w - 37 - span
    for i, item in ipairs(actions) do
      local width = stack and widest or item.width
      local at = y + (h - bh) / 2 + (stack and (i - (#actions + 1) / 2) * (bh + gap) or 0)
      local id = item[1]
      menuBorder(self, "Ending" .. id, left, at, width, bh, false, true)
      self:buttonFocus(session, id, left, at, width, bh, "Ending" .. id)
      self:menuIcon("EndingIcon" .. i, item[2], left + pad, at + (bh - icon) / 2, icon)
      self:label("EndingLabel" .. i, item.text, left + pad + icon + labelGap, at, width - 2 * pad - icon - labelGap, bh, math.floor(fs + 0.5), true, menuActionColor(self), "button")
      self.hits[#self.hits + 1] = {
        id = id,
        x = left,
        y = at,
        w = width,
        h = bh
      }
      if not stack then
        left = left + width + 12
      end
    end
  elseif not question then
    self:dialogueAdvance(session, x + w - touch - 9, y + h - touch - 3, touch, selectionTexture(self))
  end
  self:label("Speaker", speaker, x + inset, y + padY, w - inset - reserved, speakerHeight, speakerSize, false, memoryRed or speakerInk)
  local body = Story.lineText(self, dialogId, line)
  local lineHeight = math.max(1, h - lineY - padY - math.max(20, 12 / l.scale))
  self:scrollText(session, "Line", body, x + inset, y + lineY, w - inset - reserved, lineHeight, bodySize, dialogId)
  if memoryRed then
    self.nodes.Line.graphic.color = memoryRed
  end
  if question then
    sceneMenu(self, session, dialogue.choiceSeat)
    self.interactionBounds.required = true
  elseif (dialogId == "mabelThirteen" or Story.canSkipTrain(session)) and mode == "story" then
    self:skipStoryButton("skipVisit")
  elseif require("UIBSTower/Endgame").canSkip(session) then
    self:skipStoryButton("skipLast")
  elseif not Story.canSkipGuest(session) and session.canSkipDialogue and session:canSkipDialogue() then
    self:skipStoryButton("skipDialogue")
  end
  if session.storyCopy and not question then
    local copy = session.storyCopy
    
    local function typeLine()
      local text = Story.displayGlyphs(Story.typed(copy))
      local label = self.nodes.Line.graphic
      if label.text ~= text then
        label.text = text
      end
    end
    
    self.animations[#self.animations + 1] = typeLine
    typeLine()
    if not memory and not terminal and not line.cg and not session.stagePlay then
      do
        local language = self.data.languageId
        
        function self.refreshDialogueLine()
          local current = session.opening
          if not (current and not self.layoutDirty and self.layout == l and self.data.languageId == language and session.dialogId == dialogId and session.storyCopy) or current.cg or current.actor ~= line.actor or current.narration ~= line.narration or current.cue ~= line.cue then
            return false
          end
          local name, face = Story.identity(self, session, dialogId, current)
          if name ~= speaker or face ~= portrait then
            return false
          end
          local previous = self.fixedOrder
          self.fixedOrder = true
          copy = session.storyCopy
          layoutScrollText(self, session, "Line", Story.lineText(self, dialogId, current), x + inset, y + lineY, w - inset - reserved, lineHeight, bodySize, dialogId)
          self.fixedOrder = previous
          typeLine()
          return true
        end
      end
    end
  end
  if session.stagePlay then
    local playback = session.stagePlay
    local names = {"Speaker", "Line"}
    for id, n in pairs(self.nodes) do
      if n.used and (id:match("^Dialogue") or id:match("^AdvanceHint") or id:match("^SpeakerPortrait")) then
        names[#names + 1] = id
      end
    end
    
    local function progress()
      local shown = not playback.leaving and playback.age >= playback.lead
      if not shown then
        self.nodes.AdvanceSheen.go:SetActive(false)
      end
      for _, id in ipairs(names) do
        local n = self.nodes[id]
        if n.go.activeSelf ~= shown then
          n.go:SetActive(shown)
        end
      end
      local copy = playback:reading()
      if self.nodes.Line.graphic.text ~= copy then
        self.nodes.Line.graphic.text = copy
      end
    end
    
    self.animations[#self.animations + 1] = progress
    progress()
  end
end

local exitCopy = {
  ["zh-CN"] = {
    title = "\230\156\172\230\172\161\231\187\147\231\174\151",
    item = "\232\167\130\230\181\139\232\128\133\228\185\139\233\173\130",
    paid = "\232\191\155\229\186\166\229\183\178\228\191\157\229\173\152\239\188\140\229\177\128\229\134\133\232\167\130\230\181\139\232\128\133\228\185\139\233\173\130\n\229\183\178\230\177\135\230\181\129\232\135\179\229\177\128\229\164\150\233\173\130\228\185\139\229\149\134\229\186\151\227\128\130",
    empty = "\230\156\172\230\172\161\230\151\160\230\150\176\229\162\158",
    pending = "\230\156\141\229\138\161\229\153\168\230\154\130\228\184\141\230\148\175\230\140\129\232\189\172\229\135\186\239\188\140\232\167\130\230\181\139\232\128\133\228\185\139\233\173\130\229\176\154\230\156\170\229\136\176\232\180\166\227\128\130",
    progress = "\232\191\155\229\186\166\229\183\178\228\191\157\229\173\152",
    back = "\231\161\174\232\174\164\232\191\148\229\155\158",
    proceed = "\231\187\167\231\187\173",
    split = "\233\166\150\233\128\154\229\165\150\229\138\177 +%d\227\128\128\230\156\170\232\189\172\229\135\186 +%d",
    quit = "\231\161\174\232\174\164\233\128\128\229\135\186"
  },
  ["zh-TW"] = {
    title = "\230\156\172\230\172\161\231\181\144\231\174\151",
    item = "\232\167\128\230\184\172\232\128\133\228\185\139\233\173\130",
    paid = "\233\128\178\229\186\166\229\183\178\229\132\178\229\173\152\239\188\140\229\177\128\229\133\167\232\167\128\230\184\172\232\128\133\228\185\139\233\173\130\n\229\183\178\229\140\175\230\181\129\232\135\179\229\177\128\229\164\150\233\173\130\228\185\139\229\149\134\229\186\151\227\128\130",
    empty = "\230\156\172\230\172\161\231\132\161\230\150\176\229\162\158",
    pending = "\228\188\186\230\156\141\229\153\168\230\154\171\228\184\141\230\148\175\230\143\180\232\189\137\229\135\186\239\188\140\232\167\128\230\184\172\232\128\133\228\185\139\233\173\130\229\176\154\230\156\170\229\133\165\229\184\179\227\128\130",
    progress = "\233\128\178\229\186\166\229\183\178\229\132\178\229\173\152",
    back = "\231\162\186\232\170\141\232\191\148\229\155\158",
    proceed = "\231\185\188\231\186\140",
    split = "\233\166\150\233\128\154\231\141\142\229\139\181 +%d\227\128\128\230\156\170\232\189\137\229\135\186 +%d",
    quit = "\231\162\186\232\170\141\233\155\162\233\150\139"
  },
  ["ja-JP"] = {
    title = "\228\187\138\229\155\158\227\129\174\231\141\178\229\190\151\229\160\177\233\133\172",
    item = "\232\166\179\230\184\172\232\128\133\227\129\174\233\173\130",
    paid = "\233\128\178\232\161\140\231\138\182\230\179\129\227\130\146\228\191\157\229\173\152\227\129\151\227\129\190\227\129\151\227\129\159\227\128\130\n\229\161\148\227\129\167\233\155\134\227\130\129\227\129\159\232\166\179\230\184\172\232\128\133\227\129\174\233\173\130\227\130\146\n\233\173\130\227\129\174\227\130\183\227\131\167\227\131\131\227\131\151\227\129\171\231\167\187\227\129\151\227\129\190\227\129\151\227\129\159\227\128\130",
    empty = "\230\150\176\232\166\143\231\141\178\229\190\151\227\129\170\227\129\151",
    pending = "\227\130\181\227\131\188\227\131\144\227\131\188\227\129\140\233\128\129\233\135\145\227\129\171\230\156\170\229\175\190\229\191\156\227\129\174\227\129\159\227\130\129\227\128\129\232\166\179\230\184\172\232\128\133\227\129\174\233\173\130\227\129\175\230\156\170\229\133\165\233\135\145\227\129\167\227\129\153\227\128\130",
    progress = "\233\128\178\232\161\140\231\138\182\230\179\129\227\130\146\228\191\157\229\173\152\230\184\136\227\129\191",
    back = "\230\136\187\227\130\139",
    proceed = "\231\182\154\227\129\145\227\130\139",
    split = "\229\136\157\229\155\158\229\160\177\233\133\172 +%d\227\128\128\230\156\170\233\128\129\233\135\145\229\136\134 +%d",
    quit = "\231\181\130\228\186\134\227\129\153\227\130\139"
  },
  ["ko-KR"] = {
    title = "\236\157\180\235\178\136 \236\160\149\236\130\176",
    item = "\234\180\128\236\184\161\236\158\144\236\157\152 \236\152\129\237\152\188",
    paid = "\236\167\132\237\150\137 \236\131\129\237\153\169\236\157\132 \236\160\128\236\158\165\237\150\136\236\138\181\235\139\136\235\139\164.\n\234\180\128\236\184\161\236\158\144\236\157\152 \236\152\129\237\152\188\236\157\132 \236\152\129\237\152\188 \236\131\129\236\160\144\236\151\144\n\235\179\180\235\131\136\236\138\181\235\139\136\235\139\164.",
    empty = "\236\182\148\234\176\128 \237\154\141\235\147\157 \236\151\134\236\157\140",
    pending = "\236\132\156\235\178\132\234\176\128 \236\157\180\236\160\132\236\157\132 \236\167\128\236\155\144\237\149\152\236\167\128 \236\149\138\236\149\132 \234\180\128\236\184\161\236\158\144\236\157\152 \236\152\129\237\152\188\236\157\180 \236\149\132\236\167\129 \236\167\128\234\184\137\235\144\152\236\167\128 \236\149\138\236\149\152\236\138\181\235\139\136\235\139\164.",
    progress = "\236\167\132\237\150\137 \236\131\129\237\153\169 \236\160\128\236\158\165\235\144\168",
    back = "\235\143\140\236\149\132\234\176\128\234\184\176",
    proceed = "\234\179\132\236\134\141",
    split = "\236\181\156\236\180\136 \237\129\180\235\166\172\236\150\180 +%d\227\128\128\235\175\184\236\160\149\236\130\176 +%d",
    quit = "\236\162\133\235\163\140"
  },
  ["en-US"] = {
    title = "Rewards",
    item = "Observer Souls",
    paid = [[
Progress saved.
Observer Souls sent to
the Soul Shop.]],
    empty = "No new souls",
    pending = "Server transfer unavailable. Observer Souls have not been credited.",
    progress = "Progress saved",
    back = "Return",
    proceed = "Continue",
    split = "First clear +%d \194\183 Unbanked +%d",
    quit = "Exit"
  }
}

function Screen:observerReceipt(session)
  local copy = exitCopy[self.data.languageId] or exitCopy["zh-CN"]
  local cloud = session.network.flush ~= nil and not session.network.editorLocal
  local n = session.observerGain
  local note = n and 0 < n and copy.paid or copy.progress .. " \194\183 " .. (n == 0 and copy.empty or copy.pending)
  local l, m = self.layout, Widgets.popup(self)
  local gap, pad = m.gap, m.pad * 1.6
  local title, body = m.popupTitleSize, m.popupBodySize
  local w = math.min(l.width - 48, 620)
  local wrapped, rows = Widgets.paragraph(self, note, body, w - 2 * pad)
  local noteHeight = math.max(2 * body, math.ceil(rows * body * 1.55))
  local line, icon = math.ceil(title * 1.6), math.max(88, body * 3)
  local detail, detailHeight = nil, 0
  if session.observerBonus and n then
    local parts = string.format(copy.split, session.observerBonus, n - session.observerBonus)
    local count
    detail, count = Widgets.paragraph(self, parts, body, w - 2 * pad)
    detailHeight = math.ceil(count * body * 1.55) + gap
  end
  local h = 2 * pad + line + icon + detailHeight + noteHeight + m.footer + gap * 5
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  local cx, top = l.width / 2, y + pad
  self.hits, self.dismissBounds, self.menuViewport = {}, nil, nil
  self:modalBackdrop("SettlementShade", true)
  self:popupCard("Settlement", x, y, w, h, nil, "observerExit")
  self:label("SettlementTitle", copy.title, x, top, w, line, title, true, menuRgb(16768928))
  top = top + line + gap
  self:box("SettlementRule", x + pad, top, w - 2 * pad, 2, menuRgb(8537170))
  top = top + gap * 1.5
  local value = n and "+" .. tostring(n) or "\226\128\148"
  local size = math.floor(title * 1.25)
  local textW = math.max(Widgets.measure(self, copy.item, body), Widgets.measure(self, value, size)) + gap
  local left = cx - (icon + gap + textW) / 2
  ExploreHud.icon(self, "SettlementSoul", "observerSoul", left, top, icon, icon)
  left = left + icon + gap
  self:label("SettlementName", copy.item, left, top, textW, icon * 0.44, body, false, menuRgb(16772822))
  self:label("SettlementValue", value, left, top + icon * 0.4, textW, icon * 0.6, size, false, menuRgb(5505003))
  top = top + icon + gap
  if detail then
    self:label("SettlementBreakdown", detail, x + pad, top, w - 2 * pad, detailHeight - gap, body, true, menuRgb(16768928))
    top = top + detailHeight
  end
  self:label("SettlementNote", wrapped, x + pad, top, w - 2 * pad, noteHeight, body, true, menuRgb(14862031))
  local bw = math.min(w - 2 * pad, math.max(300, m.footer * 4))
  local action = session.completionReceipt and copy.proceed or cloud and copy.back or copy.quit
  self:button("observerReturn", action, cx - bw / 2, y + h - pad - m.footer, bw, m.footer, m.popupActionSize, true, session, "default")
end

function Screen:render(session)
  self.listViews = nil
  self.focusOwner = session
  self.hoverDirty = true
  for _, layer in pairs(self.focusLayers or {}) do
    if layer.go.activeSelf then
      layer.go:SetActive(false)
    end
  end
  self.walkWorld, self.walkRoom, self.walkCursor, self.walkTile = nil, nil, nil, nil
  self.walkEmpty, self.walkPreview = nil, nil
  self.dismissBounds = nil
  self.popupDrawn, self.nestedDrawn = false, false
  self.popupReduced = session.params and session.params.reducedMotion == true
  self.motionOwner = nil
  self.refreshDialogueLine = nil
  if not self.layout then
    return
  end
  local room = session.world and session.world:floor()
  local canPause = room and not session.status and not session.confirm and not session.choices and not session.playback and not session.movement and not session.battle
  local base = self.pauseBase
  if canPause and (session.menu == "settings" or session.menu == "languages") and not self.layoutDirty and base and base.room == room and base.layout == self.layout and base.language == self.data.languageId then
    if not base.nodes then
      base.nodes = {}
      for _, n in pairs(self.nodes) do
        if n.used then
          base.nodes[n] = true
        end
      end
    else
      for _, n in pairs(self.nodes) do
        n.used = base.nodes[n] or false
      end
    end
    self.interactionBounds, self.focusUpdates, self.focusTargets = nil, nil, nil
    self.animations = {}
    self:settings(session)
    finishPopups(self)
    for _, n in pairs(self.nodes) do
      if not n.used and n.go.activeSelf then
        n.go:SetActive(false)
      end
    end
    return
  end
  self.pauseBase = nil
  if not (not self.layoutDirty and session.battle) or session.menu or session.status or session.opening or session.choices or session.confirm then
    self.battlePanelBase, self.battleGround = nil, nil
  end
  self.layoutDirty = nil
  local gun = session.world and session.combat.rangedWeapon(session.world.state)
  self.usesRangedWeapon = gun ~= nil and gun ~= Data.null
  for _, n in pairs(self.nodes) do
    n.used = false
  end
  self.interactionBounds = nil
  if not session.battle or session.playback then
    self.controlGuide = nil
  end
  if not session.world or not session.world.state.moveGuidePending then
    self.walkGuide = nil
  end
  self.hits, self.animations, self.eyeFaces = {}, {}, {}
  self.eyeEpoch = (self.eyeEpoch or 0) + 1
  self.focusUpdates, self.focusTargets = nil, nil
  self.bossDraw = (self.bossDraw or 0) + 1
  self.eighthPose = nil
  self.finiaShift = session.finiaShift
  local l = self.layout
  local dialogue = Story.presentation(session)
  Story.warmStrike(session)
  local cue = room and room.lastCue
  local memory = MazeMemory.active(session)
  local beatId = session.storyBeat and session.storyBeat.id
  if self.flashRows and (beatId ~= "seventhPain" and beatId ~= "trainFlash" or session.menu) then
    MazeMemory.releaseFlash(self)
  end
  local vertigo = room and room.terminalRoom == "ash" and (cue == "vertigo" or cue == "flood")
  if self.trainLetter and not session.letterFlight then
    require("UIBSTower/LateTrain").releaseLetter(self)
  end
  if self.searchFilm and not session.bearSearch then
    require("UIBSTower/BoardFilm").release(self, self.searchFilm)
    self.searchFilm = nil
  end
  local courtCut = room and room.terminalRoom == "ash" and (cue == "burst" or cue == "return")
  local descent = cue == "fall" and session.storyBeat and session.storyBeat.id == "fall"
  local arenaCut = room and room.terminalRoom == "blood" and session.storyBeat and (cue == "hood" or cue == "frenzy" or cue == "assistArrival" or cue == "allyVerdict" or cue == "axe" or cue == "allyRend" or cue == "arrival" or cue == "eyeArrival" or cue == "wake" or cue == "bloom" or cue == "resume" or cue == "watch" or cue == "white")
  local cinematic = memory or vertigo or not session.menu and (courtCut or arenaCut or descent or cue == "car" or session.choices and session.choices.cinematic or dialogue and dialogue.mode == "story" or session.storyBeat and session.storyBeat.id == "clockwork" and self.data.config.dialogueModes.mabelTrialAccept == "story" or session.storyBeat and ({
    mabelArrival = true,
    mabelDeparture = true,
    wineStrike = true,
    wineExit = true,
    nordenArrival = true,
    nordenDeparture = true
  })[session.storyBeat.id])
  local station = cue == "station" and room.terminalRoom == "blood"
  local cg = station or cinematic and session.opening and session.opening.cg and (not session.stagePlay or not session.stagePlay.leaving)
  if not cg and not session.menu then
    self.openingCamera = nil
  end
  local arenaBoard = arenaCut and cue ~= "white" or room and room.terminalRoom == "blood" and session.opening and (cue == "wake" or cue == "arrival" or cue == "wait")
  local storyBoard = cinematic and not arenaBoard and (not session.world or not session.world.state.rush)
  Board.presentation(l, self.data.config, storyBoard)
  if cue == "car" and cinematic then
    Board.fullscreen(l)
  end
  self.stageCursor = not (not room or cinematic or session.storyBeat or session.battle or session.playback or session.stagePlay or session.movement or session.menu or session.status) and -1 or nil
  self:box("Backdrop", 0, 0, l.width, l.height, U.Color(0.053, 0.044, 0.063, 1)).raycastTarget = true
  local lastSky = room and room.terminalRoom == "blood" and room.index == #self.data.config.campaign - 1 and cue ~= "car"
  if self.mazeMemory and not memory and not vertigo and not lastSky then
    MazeMemory.release(self)
  end
  if session.status == "newGame" then
    self:box("JourneyBackdrop", 0, -l.offsetY / l.scale, l.width, self.height / l.scale, menuRgb(394771))
  elseif lastSky then
    MazeMemory.draw(self, session, station and "stationSky" or "lastRoomSky")
  else
    drawCosmos(self, l)
  end
  local impact, combatCamera
  if session.world and not cg then
    impact = require("UIBSTower/StoryCamera").impact(session)
    local challenge = Story.challengeChoice(session.choices)
    local interlude = room.terminalRoom == "blood" and room.lastCue
    local showWalkGuide = not cinematic and not session.battle and Early.canDrawMoveGuide(self, session)
    local cursor = session.destination
    if not cursor and not showWalkGuide and session.inspected == session.world.state.pos and not session.menu and not session.status and not session.opening and not session.storyBeat and not session.choices and not session.keyWalk then
      cursor = session.inspected
    end
    local gateIntro = session.battle and session.battle.openingDialogue and session.world:tile(session.battle.p).portalChallenge
    local gatePending = session.gateArrival or gateIntro or session.choices and session.choices.requiredSeat
    local target = not session.gateArrival and not gateIntro and not session.playback and not interlude and not session.mimicReveal and (session.battle and session.battle.p or session.encounter or challenge and (challenge.challenge or challenge.prisonWarning) or session.door or dialogue and dialogue.choiceSeat or sceneSeat(session) or cursor)
    local focus = not session.offering and target and (type(session.world.state.rush) ~= "table" or not session.world.state.rush.site) and target
    local outlined = storyBoard and not memory and not vertigo and cue ~= "car"
    self:card("BoardFrame", l.x, l.y, l.size, l.size, outlined and "story" or nil)
    local finishImpact = impact and beginImpact(self, impact)
    if finishImpact and session.playback then
      combatCamera = self.clipParent
    end
    local framed = self:board(session.world, session.playback, not session.gateArrival and not gateIntro and (session.encounter or session.battle and session.battle.p), session, focus)
    if not session.menu then
      Story.mabelOnBoard(self, session)
    end
    if vertigo then
      MazeMemory.draw(self, session, "lastVertigo")
    elseif memory then
      MazeMemory.draw(self, session, memory)
      MazeMemory.actors(self, session)
    elseif not session.menu then
      Story.trainActors(self, session)
    end
    if not session.menu then
      Wine.actors(self, session, false)
    end
    if not session.menu then
      Liev.bind(self, session)
    end
    if not session.menu then
      Wine.actors(self, session, true)
    end
    require("UIBSTower/MimicReveal").draw(self, session)
    if focus and not framed then
      self.boardPass = true
      if self.sortBoard and (target == cursor or session.world:tile(target).kind == "ironMaiden") then
        self.boardLayer = self.boardLayers.ground
      end
      self:targetFrame(session.world, target)
      self.boardLayer, self.boardPass = nil, false
      self:hero(session.world)
    end
    local routeFocus = focus and focus == cursor and session.world:anchor(cursor) == cursor
    local keyFocus = session.keyWalk and not focus and not cursor
    local idleGround = not focus and not target and not cursor and not session.inspected and not session.movement and not session.offering and not session.gateArrival and plainCell(session.world, session.world.state.pos)
    if (routeFocus or keyFocus or idleGround) and not showWalkGuide and not cinematic and not storyBoard and not impact and not session.menu and not session.status and not session.choices and not session.battle and not session.opening and not session.encounter and not session.storyBeat and not session.playback and not session.stagePlay and not session.hintText and not session.door and not session.mirandaStudy and not session.world.state.npcGreeting then
      self.walkWorld, self.walkRoom, self.walkCursor = session.world, room, cursor
      self.walkTile = cursor and session.world:tile(cursor)
      self.walkPreview = session.inspected
      self.walkEmpty = idleGround or plainCell(session.world, session.inspected)
    end
    local gate = not session.menu and not session.battle and not session.opening and (target or session.inspected)
    if gate and session.world:tile(gate) then
      require("UIBSTower/Guide").lever(self, session.world, gate)
    else
      self.gateGuide = nil
    end
    if session.stagePlay and not session.menu then
      self:openingMotion(session)
    end
    for _, face in ipairs(self.eyeFaces) do
      face()
    end
    if cue == "hood" and session.storyBeat and not room.hoodCutin and not session.menu then
      require("UIBSTower/EndgameArena").hood(self, session.storyBeat, room.eyeSeat, false)
    end
    if session.fifthCut and not session.menu then
      Story.drawStrike(self, session.fifthCut)
    end
    if finishImpact then
      finishImpact()
    end
    if not cinematic then
      if session.battle and not gatePending and (not session.storyBeat or session.storyBeat.id ~= "arriving") then
        self:hud(session)
      else
        ExploreHud.draw(self, session)
        if showWalkGuide then
          Early.drawMoveGuide(self, session)
        end
      end
    end
  end
  local film = room and not session.menu and (session.opening or session.storyBeat) and (cue == "flood" or descent or arenaCut or cue == "car" or require("UIBSTower/Endgame").hasIllustration(room))
  local storyNavigation = not session.menu and session.opening and (cue == "dark" or cue == "names" or cue == "arrival")
  if not cg and not film and session.world then
    ExploreHud.header(self, session, storyNavigation, impact ~= nil or memory or dialogue and dialogue.mode == "story" or session.choices and session.choices.cinematic)
  elseif not cg and not film and session.status ~= "newGame" then
    self:image("Return", self:texture("uiReturn"), l.left, l.y + 7, 72, 44)
    self.hits[#self.hits + 1] = {
      id = "exit",
      x = l.left,
      y = l.y,
      w = 78,
      h = 70
    }
    self:image("Brand", self:texture("uiBrand"), l.left + 82, l.y + 11, 48, 48)
    self:label("Title", self.data:text("cfg.names.game.title", self.data.content.title), l.left + 136, l.y, l.side - 206, 68, 32)
  end
  self.stageCursor = nil
  local status = session.status
  if session.menu and session.battle and self.battleDetails and not status and not session.gateArrival then
    local count = #self.hits
    self:encounter(session)
    for i = #self.hits, count + 1, -1 do
      self.hits[i] = nil
    end
  end
  if not status and (not (session.menu ~= "records" and session.menu ~= "spellbook" and (not session.clueReading or session.bearSearch or session.letterFlight)) or session.choices and (session.choices.serviceTab or session.choices.shopReceipt)) then
    local records = session.menu == "records" and session.records
    self:modalBackdrop("LibraryShade", records and records.section ~= "clueJournal" or session.clueReading and not session.clueReading.author)
  end
  if session.menu == "observerExit" then
    self:observerReceipt(session)
  elseif status == "newGame" and session.record.canStart then
    ExploreHud.entry(self, session)
  elseif status then
    local w, h = math.min(l.size - 52, 760), 290
    local x, y = (l.width - w) / 2, (l.height - h) / 2
    self:popupCard("Status", x, y, w, h, nil, status, status == "unsupported" and "dismiss" or nil)
    local label = self.strings[status] or self:text(status)
    self:label("StatusText", label, x + 24, y + 26, w - 48, 90, 32, true)
    if status == "network" or status == "configOutOfSync" or status == "configInvalid" then
      self:button("retry", self.strings.retry, x + (w - 320) / 2, y + 155, 320, 64)
    elseif status == "unsupported" then
      self:button("dismiss", self:text("back"), x + (w - 320) / 2, y + 155, 320, 64)
    end
  elseif session.menu == "spellbook" then
    require("UIBSTower/Spellbook").draw(self, session)
  elseif session.menu == "inventory" then
    require("UIBSTower/Inventory").draw(self, session)
  elseif session.menu == "records" then
    Records.draw(self, session)
  elseif session.menu then
    self:settings(session)
  elseif session.world and session.world.state.dead then
    self:deathPanel(session)
  elseif session.bearSearch then
  elseif session.letterFlight then
    require("UIBSTower/LateTrain").drawLetter(self, session)
  elseif session.clueReading then
    Story.reading(self, session.clueReading, session)
  elseif session.fifthCut then
    if session:canSkipDialogue() then
      self:skipStoryButton("skipDialogue")
    end
  elseif session.storyBeat then
    require("UIBSTower/Endgame").draw(self, session)
    if session.storyBeat.ink and not session.trainIntro then
      require("UIBSTower/TrainInk").draw(self, session.storyBeat)
    elseif (session.storyBeat.id == "skyReaction" or Story.nordenMotion(session.storyBeat)) and session:canSkipDialogue() then
      self:skipStoryButton("skipDialogue")
    elseif session.storyBeat.id == "trainFlash" and not session.trainIntro then
      require("UIBSTower/LateTrain").flash(self, session, Story.linePrefix)
      self:skipStoryButton("skipVisit")
    elseif session.storyBeat.id == "seventhPain" then
      local reading = Story.clue(self.data, self, "seventhPain")
      require("UIBSTower/SeventhPain").draw(self, session.storyBeat, reading.body)
    end
  elseif not session.trainIntro and not session.finiaShift and dialogue then
    local line = dialogue.line
    require("UIBSTower/Endgame").draw(self, session)
    if storyNavigation then
      ExploreHud.navigation(self, session)
    end
    if not dialogue.choiceSeat and line.cg and dialogue.mode == "story" and (not session.stagePlay or not session.stagePlay.leaving) then
      Story.cg(self, session, line.cg)
    end
    self:dialogue(session, dialogue, memory or vertigo)
    if (cg or film) and dialogue.terminal then
      ExploreHud.returnButton(self, session)
    end
  elseif session.choices and session.choices.road then
    require("UIBSTower/Spellbook").drawRoad(self, session)
  elseif session.choices and session.choices[1] and session.choices[1].learnedBook then
    Early.drawLearnedBook(self, session, session.choices[1].learnedBook)
  elseif session.choices and session.choices[1] and session.choices[1].challenge then
    self:encounterMenu(session, session.choices[1].challenge, "choice1", "choice2")
  elseif session.choices and session.choices.notice or Story.challengeChoice(session.choices) then
    self:bossChallenge(session)
  elseif session.choices and session.choices[1] and session.choices[1].altarTitle then
    Early.drawAltar(self, session)
  elseif session.choices and session.choices[1] and session.choices[1].action and session.choices[1].action.kind == "claimChest" and not session.gearReward and type(session.world.state.pendingChestReward) == "table" then
    require("UIBSTower/GearReward").receipt(self, session, session.world.state.pendingChestReward.receipt or {})
  elseif session.choices and session.gearReward then
    require("UIBSTower/GearReward").draw(self, session)
  elseif session.choices and session.choices[1] and session.choices[1].orb then
    self:modalBackdrop("GroundOrbShade", true)
    local metrics = Widgets.popup(self)
    local count = #session.choices - 1
    local columns = math.min(count, 5)
    local rows = math.ceil(count / columns)
    local pad, gap = math.max(24, 10 / l.scale), math.max(8, 3 / l.scale)
    local title, leave = self:text("swapOrb"), self:text("leaveOrb")
    local fs = metrics.popupBodySize
    local heading = metrics.popupTitleSize
    local titleW = Widgets.measure(self, title, heading) + 8
    local buttonW = math.max(2.8 * fs, Widgets.measure(self, leave, metrics.popupActionSize, "button") + 36)
    local incoming = session.choices.incomingOrb
    local caption = self:text("incomingOrb")
    local small = math.floor(fs * 0.84)
    local captionW = Widgets.measure(self, caption, small) + 4
    local nameW = Widgets.measure(self, incoming.name, fs) + 4
    local iconSize = fs * 1.15
    local desired = titleW + buttonW + captionW + nameW + iconSize + gap * 4 + pad * 2
    local w = math.min(l.width - 32, math.max(metrics.modalWidth, 21 * fs, desired))
    local inner = w - 2 * pad
    local stacked = desired > w
    local header = metrics.footer + (stacked and math.ceil(fs * 1.6) or 0)
    local step = math.min(math.max(72, 44 / l.scale) + gap, (l.height - 32 - 2 * pad - header - gap) / rows)
    local h = 2 * pad + header + gap + rows * step
    local x, y = (l.width - w) / 2, (l.height - h) / 2
    local cancel = "choice" .. count + 1
    self:popupCard("GroundOrb", x, y, w, h, nil, session.choices, cancel)
    x, y = x + pad, y + pad
    self:label("GroundOrbHeader", title, x, y, titleW, metrics.footer, heading)
    self:button(cancel, leave, x + inner - buttonW, y, buttonW, metrics.footer, metrics.popupActionSize)
    local iy = stacked and y + metrics.footer or y
    local ih = stacked and header - metrics.footer or metrics.footer
    local right = x + inner - (stacked and 0 or buttonW + gap)
    local iconX = right - nameW - gap - iconSize
    self:label("GroundOrbIncoming", caption, iconX - gap - captionW, iy, captionW, ih, small, false, menuRgb(13938876))
    self:orbIcon("GroundOrbIcon", "orb-" .. incoming.element, iconX, iy + (ih - iconSize) / 2, iconSize)
    self:label("GroundOrbName", incoming.name, right - nameW, iy, nameW, ih, fs)
    local col = (inner + gap) / columns
    local size = math.min((col - gap) * 0.82, step - gap - 8, math.max(48, 30 / l.scale))
    for i = 1, count do
      local bx = x + (i - 1) % columns * col
      local by = y + header + gap + math.floor((i - 1) / columns) * step
      local id = "choice" .. i
      local bw, bh = col - gap, step - gap
      local rim = math.max(2, math.floor(2 / l.scale + 0.5))
      self:box("ReplaceRim" .. i, bx, by, bw, bh, menuRgb(7951722))
      self:box("ReplaceInset" .. i, bx + rim, by + rim, bw - 2 * rim, bh - 2 * rim, menuRgb(1380126))
      self:buttonFocus(session, id, bx, by, bw, bh)
      self.hits[#self.hits + 1] = {
        id = id,
        x = bx,
        y = by,
        w = bw,
        h = bh
      }
      self:orbIcon("ReplaceOrb" .. i, "orb-" .. session.choices[i].orb, bx + (col - gap - size) / 2, by + (step - gap - size) / 2, size)
    end
  elseif session.choices and session.choices.serviceTab then
    require("UIBSTower/Shelf").draw(self, session)
  elseif sceneSeat(session) then
    sceneMenu(self, session, sceneSeat(session))
  elseif session.choices then
    local x, y, w = l.right + 20, l.y + 145, l.side - 40
    local detail = session.choiceDetail and session.choiceDetail ~= ""
    local perPage = math.max(1, math.floor((l.height - l.y - y - (detail and 182 or 0) - 76) / 76))
    local seat, count = session.choices.fieldSeat, #session.choices
    if seat and (count <= 3 or not detail and session.world:tile(seat).kind == "mabelRest") then
      local room = l.size - 42 - (detail and 182 or 0)
      perPage = count
      if room < count * 76 - 12 then
        perPage = math.max(1, math.floor((room + 12) / 76) - 1)
      end
      local h = (perPage + (count > perPage and 1 or 0)) * 76 - 12 + (detail and 182 or 0)
      if not detail then
        w = self.data.config.interface.interaction.choiceWidth - 30
        for _, option in ipairs(session.choices) do
          w = math.max(w, self:textWidth(choiceLabel(self, option), 26) + 36)
        end
      end
      w = math.min(l.size - 42, w)
      x, y = encounterPosition(l, seat, session.world.state.pos, w + 30, h + 30)
      menuPanel(self, "EncounterMenu", x, y, w + 30, h + 30)
      self.interactionBounds = {
        x = x,
        y = y,
        w = w + 30,
        h = h + 30,
        choices = session.choices
      }
      x, y = x + 15, y + 15
    elseif session.choices[count] and session.choices[count].label == "leave" and not session.choices[count].action then
      local rows = math.min(count, perPage) + (count > perPage and 1 or 0)
      local height = rows * 76 - 12 + (detail and 182 or 0)
      self:popupRegion("FieldChoices", x, y, w, height, "choice" .. count, session.choicePage)
      self:beginPopupLayer("FieldChoices", x, y, w, height, nil, session.choices)
    end
    if detail then
      self:label("ItemDetail", session.choiceDetail, x, y, w, 174, 25)
      y = y + 182
    end
    local pages = math.ceil(#session.choices / perPage)
    local page = math.min(pages, math.max(1, session.choicePage or 1))
    local first = (page - 1) * perPage + 1
    for i = first, math.min(#session.choices, first + perPage - 1) do
      local choice = session.choices[i]
      local label = choiceLabel(self, choice)
      if choice.disabled then
        self:label("Unavailable" .. i, label, x, y + (i - first) * 76, w, 64, 24, true, subdued)
      else
        self:button("choice" .. i, label, x, y + (i - first) * 76, w, 64)
      end
    end
    if 1 < page then
      self:button("pagePrev", self:text("spellPrevPage"), x, y + perPage * 76, w * 0.47, 64)
    end
    if pages > page then
      self:button("pageNext", self:text("spellNextPage"), x + w * 0.51, y + perPage * 76, w * 0.47, 64)
    end
  elseif session.encounter then
    self:encounterMenu(session, session.encounter, "fight", "retreat")
  elseif not session.mimicReveal and session.battle and not session.gateArrival then
    self:encounter(session)
  elseif session.door then
    local tile = session.world:tile(session.door)
    local key = session.doorSource.key
    local label = tile.prisonGate and self:format("useKey", {
      key = self:keyName(key)
    }) or self:text(key == tile.color and "openDoor" or "useMasterKey")
    self:encounterMenu(session, session.door, "openDoor", "leaveDoor", label)
  end
  endPopupLayer(self)
  if Story.canSkipGuest(session) then
    self:skipStoryButton("skipGuest")
  end
  self:orbTrace(session.orbs.gesture)
  if session.kaiserFarewell then
    require("UIBSTower/KaiserFarewell").overlay(self, session)
  elseif self.kaiserFx then
    require("UIBSTower/KaiserFarewell").release(self)
  end
  if session.playback then
    local effect = session.playback
    local parent = self.clipParent
    self.clipParent = combatCamera or parent
    effect:bindActors(self)
    local score = effect.score
    if score.floorPrizes then
      local f, k = session.world:floor(), l.size / 576
      for _, prize in ipairs(score.floorPrizes) do
        local tile, p = prize.tile, prize.seat
        local flight = require("UIBSTower/KaiserLoot").flight(self, effect, prize)
        self:floorObject(tile, f, p, Board.entity(tile, f), l.x + p % 8 * 72 * k, l.y + math.floor(p / 8) * 72 * k, k, nil, session, flight)
      end
    end
    self.clipParent = parent
    
    local function paint()
      if effect == session.playback then
        effect:paint(self, combatCamera)
      end
    end
    
    self.animations[#self.animations + 1] = paint
    paint()
  end
  local bloodTrack = not session.playback and session.storyBeat and session.storyBeat.bloodTrack
  if session.world and not cg and not session.menu and (self.hitBlood or bloodTrack and 0 < #(bloodTrack.score.hitResponses or {})) then
    self:node("BattleBlood", "RawImage", 0, 0, 0, 0)
    
    local function blood()
      local parent = self.clipParent
      self.clipParent = combatCamera or parent
      CombatBlood.paint(self, session)
      self.clipParent = parent
    end
    
    self.animations[#self.animations + 1] = blood
    blood()
  end
  if session.world and not session.menu and not session.status and not cg then
    Early.drawPickupGain(self, session)
    if session.orbFlights then
      require("UIBSTower/PickupFlight").drawOrbs(self, session)
    end
  end
  if session.confirm and not session.status and session.menu ~= "observerExit" then
    warningPanel(self, session, session.confirm)
  end
  finishPopups(self)
  for _, n in pairs(self.nodes) do
    if not n.used and n.go.activeSelf then
      n.go:SetActive(false)
    end
  end
  BossSprites.release(self)
  require("UIBSTower/KaiserResidue").release(self)
  require("UIBSTower/StageWriting").release(self)
  require("UIBSTower/KaiserWallBlood").release(self)
  require("UIBSTower/BossDeath").release(self)
  require("UIBSTower/EndgameArena").release(self)
  if canPause and not session.menu then
    self.pauseBase = {
      room = room,
      layout = self.layout,
      language = self.data.languageId
    }
  end
end

function Screen:close()
  finishCorridor(self, false)
  self.controlReads = nil
  self.hudFrames = nil
  self.spares = nil
  self.nodeVariants = nil
  self.pauseBase = nil
  self.warmWall, self.warmTarget, self.combatLoader = nil, nil, nil
  Masonry.lastLayout, Masonry.lastCap, Masonry.lastBody = nil, nil, nil
  require("UIBSTower/BoardLights").release(self)
  require("UIBSTower/TrainGlyph").close(self)
  CombatBlood.release(self)
  OrbSlots.close(self)
  if self.trainLetter then
    require("UIBSTower/LateTrain").releaseLetter(self)
  end
  if self.searchFilm then
    require("UIBSTower/BoardFilm").release(self, self.searchFilm)
    self.searchFilm = nil
  end
  if self.enemyGuardFilms then
    require("UIBSTower/BoardFilm").release(self, self.enemyGuardFilms)
    self.enemyGuardFilms = nil
  end
  require("UIBSTower/PickupFlight").release(self)
  MazeMemory.releaseFlash(self)
  MazeMemory.release(self)
  if self.choiceSheen then
    U.Object.Destroy(self.choiceSheen)
  end
  if self.modalSheen then
    U.Object.Destroy(self.modalSheen)
  end
  if self.indexArt then
    U.Object.Destroy(self.indexArt)
  end
  if self.entryShade then
    U.Object.Destroy(self.entryShade)
  end
  if self.battleButtonGradient then
    U.Object.Destroy(self.battleButtonGradient)
  end
  if self.castMaterials then
    for _, material in pairs(self.castMaterials) do
      U.Object.Destroy(material)
    end
  end
  if self.pixelFXComposite then
    ResManager:UnloadRes(pixelFXCompositePath, false, self.key)
  end
  if self.blurSource then
    ResManager:UnloadRes(blurPath, false, self.key)
    self.blurSource = nil
  end
  if self.enemyContactMaterials then
    for _, material in pairs(self.enemyContactMaterials) do
      U.Object.Destroy(material)
    end
    ResManager:UnloadRes(enemyContactPath, false, self.key)
  end
  require("UIBSTower/Sanctum").close(self)
  if self.kaiserFx then
    require("UIBSTower/KaiserFarewell").release(self)
  end
  require("UIBSTower/EndgameArena").release(self, true)
  if self.rimSheet then
    U.Object.Destroy(self.rimSheet)
    self.rimSheet = nil
  end
  if self.wineSheet then
    U.Object.Destroy(self.wineSheet)
    self.wineSheet = nil
  end
  if self.cellarMug then
    U.Object.Destroy(self.cellarMug)
    self.cellarMug = nil
  end
  if self.cellarSheet then
    U.Object.Destroy(self.cellarSheet)
    self.cellarSheet = nil
  end
  if self.cellarWood then
    U.Object.Destroy(self.cellarWood)
    self.cellarWood = nil
  end
  Wine.close(self)
  BossSprites.release(self, true)
  require("UIBSTower/KaiserResidue").release(self, true)
  require("UIBSTower/StageWriting").release(self, true)
  require("UIBSTower/KaiserWallBlood").release(self, true)
  require("UIBSTower/BossDeath").release(self, true)
  BoardShadows.close(self)
  Portal.close(self)
  if self.breathTexture then
    U.Object.Destroy(self.breathTexture)
  end
  require("UIBSTower/SpellPreview").release(self)
  U.Object.Destroy(self.owner)
  if self.wallTexture then
    U.Object.Destroy(self.wallTexture)
  end
  if self.purchaseLight then
    U.Object.Destroy(self.purchaseLight)
  end
  if self.fairyLight then
    U.Object.Destroy(self.fairyLight)
  end
  for _, texture in pairs(self.groundTextures) do
    U.Object.Destroy(texture)
  end
  for _, texture in pairs(self.idleBodies) do
    U.Object.Destroy(texture)
  end
  for path in pairs(self.textures) do
    ResManager:UnloadRes(path, false, self.key)
  end
  self.textures = {}
end

return Screen
