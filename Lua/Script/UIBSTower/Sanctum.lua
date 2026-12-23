local U = CS.UnityEngine
local Arena = require("UIBSTower/EndgameArena")
local Pigment = require("UIBSTower/SanctumBlood")
local Masonry = require("UIBSTower/Masonry")
local BoardLights = require("UIBSTower/BoardLights")
local M = {}
local path = "BSTower/art/scene-fx/sanctum-"

local function stamp(screen, id, texture, x, y, w, h, alpha)
  local l = screen.layout
  local k = l.size / 576
  screen:image(id, texture, l.x + x * k, l.y + y * k, w * k, h * k)
  if alpha then
    screen.nodes[id].graphic.color = U.Color(1, 1, 1, alpha)
  end
end

local function image(screen, id, name, alpha)
  stamp(screen, id, screen:sourceTexture(path .. name), 0, 0, 576, 576, alpha)
end

local function residentFrame(film, n)
  local tex = film.resident[n]
  if not tex then
    tex = U.Texture2D(film.w, film.h, U.TextureFormat.RGBA32, false)
    tex:LoadRawTextureData(film.inflate(film.raw:sub(film.starts[n + 1], film.starts[n + 2] - 1)))
    tex:Apply(false, true)
    film.resident[n] = tex
  end
  return tex
end

local function loopFilm(screen, name)
  local film = Arena.openFilm(screen, "sanctum-" .. name, path .. name .. ".bytes")
  if film.regions and film.resident == nil then
    film.resident = false
    if U.RuntimePlatform and U.RuntimePlatform.WindowsPlayer and U.Application.platform == U.RuntimePlatform.WindowsPlayer and U.SystemInfo.graphicsMemorySize >= 2048 and U.SystemInfo.copyTextureSupport ~= U.Rendering.CopyTextureSupport.None then
      local w, h = 0, 0
      for _, r in ipairs(film.regions) do
        w = math.max(w, r.x + r.w)
        h = math.max(h, r.y + r.h)
      end
      local surface = U.Texture2D(w, h, U.TextureFormat.RGBA32, false)
      surface.filterMode = U.FilterMode.Point
      surface.wrapMode = U.TextureWrapMode.Clamp
      surface:LoadRawTextureData(string.rep("\000", w * h * 4))
      surface:Apply(false, true)
      U.Object.Destroy(film.texture)
      film.texture, film.width, film.height = surface, w, h
      film.resident = {}
    end
  end
  return film
end

local function movie(screen, id, name, duration, dx, dy, elapsed, still)
  local film = loopFilm(screen, name)
  
  local function paint(ms)
    local n = math.floor((elapsed and elapsed(ms) or ms) % duration * film.count / duration)
    if film.resident then
      if film.frame ~= n then
        local tex = residentFrame(film, n)
        for _, r in ipairs(film.regions) do
          U.Graphics.CopyTexture(tex, 0, 0, r.sx, film.h - r.sy - r.h, r.w, r.h, film.texture, 0, 0, r.x, film.height - r.y - r.h)
        end
        film.frame = n
      elseif screen.prefetchClock ~= ms and not film.resident[(n + 1) % film.count] then
        screen.prefetchClock = ms
        residentFrame(film, (n + 1) % film.count)
      end
      return
    end
    film:upload(film.texture, n)
  end
  
  paint(still and 0 or screen.clock or 0)
  if not still then
    screen.animations[#screen.animations + 1] = paint
  end
  local x, y = 288 + film.x + (dx or 0), 288 + film.y + (dy or 0)
  if film.resident then
    return stamp(screen, id, film.texture, x, y, film.width, film.height)
  end
  if not film.regions then
    return stamp(screen, id, film.texture, x, y, film.w, film.h)
  end
  local l = screen.layout
  local k = l.size / 576
  local group = film.group
  if group and group.x == x and group.y == y and group.size == l.size and group.left == l.x and group.top == l.y and screen:reuseGroup(group) then
    return
  end
  group = screen:beginGroup()
  group.x, group.y, group.size, group.left, group.top = x, y, l.size, l.x, l.y
  film.group = group
  for i, r in ipairs(film.regions) do
    screen:image(i == 1 and id or id .. "Part" .. i, film.texture, l.x + (x + r.x) * k, l.y + (y + r.y) * k, r.w * k, r.h * k, r.sx, r.sy, r.w, r.h)
  end
  screen.recordGroup = nil
end

function M.release(screen)
  local blood = screen.sanctumBlood
  if blood and blood.texture then
    U.Object.Destroy(blood.texture)
  end
  screen.sanctumBlood = nil
end

function M.releaseFall(screen)
  if screen.fallNight then
    for _, tex in ipairs(screen.fallNight) do
      U.Object.Destroy(tex)
    end
    screen.fallNight = nil
  end
  if screen.fallTrail then
    U.Object.Destroy(screen.fallTrail)
    screen.fallTrail = nil
  end
  local plate = screen.fallPlate
  if plate and plate.texture then
    U.Object.Destroy(plate.texture)
  end
  if plate and plate.departure then
    U.Object.Destroy(plate.departure)
  end
  screen.fallPlate = nil
end

function M.close(screen)
  M.releaseFall(screen)
  screen.warmSanctum = nil
  M.release(screen)
  if screen.randomTerrain then
    U.Object.Destroy(screen.randomTerrain)
  end
  if screen.randomLighting then
    U.Object.Destroy(screen.randomLighting)
  end
end

local function bloodKey(f, seed, limit)
  local parts = {
    tostring(seed),
    tostring(limit),
    tostring(f.maidenInstalled),
    tostring(f.start),
    tostring(f.exit)
  }
  for _, m in ipairs(type(f.groundBlood) == "table" and f.groundBlood or {}) do
    parts[#parts + 1] = table.concat({
      m.p,
      m.dx,
      m.dy,
      m.art,
      m.flip and 1 or 0,
      m.writing and 1 or 0
    }, ",")
  end
  for _, t in ipairs(f.grid) do
    local blocked = t.kind == "wall" or t.kind == "door" or t.openGate or t.prisonGate
    parts[#parts + 1] = t.kind == "fallenHero" and "b" or blocked and "w" or "o"
  end
  return table.concat(parts, "/")
end

local function bakePigment(screen, f, seed, limit, base, sliced)
  local function source(id)
    local entry = screen.bank:lookup("image", "loot-" .. id)
    
    return screen:sourceTexture(entry.pages[1][5])
  end
  
  return Pigment.bake(f, seed, limit, base, source("floorBloodAtlas"), source("floorBloodSpreads"), sliced) or {}
end

local function pigment(screen, world, base)
  local f = world:floor()
  local limit = screen.data.config.interface.sceneShadow.bloodMarkCount
  local key = bloodKey(f, world.state.seed, limit)
  local layer = screen.sanctumBlood
  if not layer or layer.key ~= key then
    M.release(screen)
    local job = screen.warmSanctum
    layer = job and job.pigmentKey == key and job.pigment or bakePigment(screen, f, world.state.seed, limit, base)
    if layer.bytes then
      local t = U.Texture2D(layer.w, layer.h, U.TextureFormat.RGBA32, false)
      t.filterMode = U.FilterMode.Point
      t.wrapMode = U.TextureWrapMode.Clamp
      t:LoadRawTextureData(layer.bytes)
      t:Apply(false, true)
      layer.texture = t
      layer.bytes = nil
    end
    layer.key = key
    screen.sanctumBlood = layer
  end
  if layer.texture then
    stamp(screen, "SanctumPigment", layer.texture, layer.x, layer.y, layer.w, layer.h)
  end
end

function M.ground(screen, world, makeTexture)
  local l = screen.layout
  local floor = screen:sourceTexture(path .. "floor")
  stamp(screen, "SanctumFloor", floor, 0, 0, 576, 576)
  pigment(screen, world, floor)
  local inscription = screen.bank:lookup("image", "loot-bloodSanctumInscription")
  screen:frame("SanctumInscription", inscription, 0, 0, 576, 576, l.x, l.y, l.size, l.size)
  image(screen, "SanctumWalls", "walls")
  BoardLights.sky(screen, world:floor(), makeTexture, "SanctumSky", "blood")
end

local arm = {
  {
    33,
    57,
    3,
    5,
    -7,
    -9,
    5,
    14
  },
  {
    27,
    54,
    3,
    2,
    -6,
    -7,
    3,
    2
  },
  {
    27,
    54,
    3,
    2,
    -6,
    1,
    2,
    2
  },
  {
    40,
    56,
    2,
    5,
    -3,
    -5,
    5,
    5
  },
  {
    40,
    56,
    2,
    5,
    2,
    -3,
    4,
    5
  },
  {
    40,
    56,
    2,
    5,
    6,
    -2,
    8,
    5
  }
}

local function terrainKey(f, lamps, style)
  return table.concat({
    f.index,
    f.start,
    f.exit,
    lamps.mask,
    style.torchCount,
    style.localLight,
    tostring(f.campLit),
    tostring(Masonry.usesOssuary(f)),
    f.wineStory and "layers" or "solid"
  }, ":")
end

local function terrain(screen, f, lamps, style, ground, sliced)
  local ossuary = Masonry.usesOssuary(f)
  local rock = screen:sourceTexture("BSTower/art/treasure/" .. (ossuary and "ossuaryWall" or "bloodSanctumRock"))
  if sliced then
    coroutine.yield()
  end
  local bones = ossuary and screen:sourceTexture("BSTower/art/treasure/ossuaryEdge")
  if sliced then
    coroutine.yield()
  end
  return Masonry.sanctumTerrain(f, lamps.mask, ground, rock, lamps.wicks, style.localLight / 100, bones, sliced)
end

function M.step(job, budget)
  local deadline = (U.Time.realtimeSinceStartup or 0) + (budget or 0.002)
  if job.poll and job.poll() then
    job.poll = nil
  end
  for _ = 1, 48 do
    local ok, reason = coroutine.resume(job.thread)
    if not ok or coroutine.status(job.thread) == "dead" then
      job.thread = nil
      if not ok then
        job.failure = reason
      end
      break
    end
    if deadline <= (U.Time.realtimeSinceStartup or 0) then
      break
    end
  end
end

function M.canPrepare(f)
  return f and f.grid and f.index and not f.library and (f.cellar or f.terminalRoom == "blood" or Masonry.randomSanctum(f))
end

function M.prepare(screen, f, seed)
  if f.cellar then
    local pending = screen.warmSanctum
    if pending and pending.index == f.index and pending.cellar then
      return
    end
    screen.warmSanctum = {
      index = f.index,
      cellar = true,
      thread = coroutine.create(function()
        screen:prepareCellar()
      end)
    }
    return
  end
  local style = screen.data.config.interface.sceneShadow
  local lamps = BoardLights.new(f, style)
  local key = terrainKey(f, lamps, style)
  local lampsKey, receivers = BoardLights.sanctumReceivers(f, lamps, screen.data.config.depth.springUses)
  local blood = f.terminalRoom == "blood"
  local lighting = blood and {
    ambient = 0,
    localLight = style.localLight
  } or style
  local lightKey = key .. "/" .. lighting.ambient .. "/" .. lampsKey
  local pigmentKey = blood and seed and bloodKey(f, seed, style.bloodMarkCount)
  local pending = screen.warmSanctum
  if pending and pending.lightKey == lightKey and pending.pigmentKey == pigmentKey then
    return
  end
  local job = {
    index = f.index,
    key = key,
    lightKey = lightKey,
    pigmentKey = pigmentKey,
    poll = not blood and screen.roomTextures and screen:roomTextures(f)
  }
  screen.warmSanctum = job
  job.thread = coroutine.create(function()
    require("UIBSTower/BoardShadows").prepare(screen, f, lamps)
    if blood then
      local function warm(asset)
        if screen.textures[asset] then
          return
        end
        if screen.localResources then
          local request = screen.localResources(asset, typeof(U.Texture2D))
          while not request.isDone do
            coroutine.yield()
          end
        end
        screen:sourceTexture(asset)
        coroutine.yield()
      end
      
      warm(path .. "floor")
      warm(path .. "walls")
      warm(path .. "remains")
      warm("BSTower/art/scene-fx/deepGateLight")
      local vortex = screen.bank:lookup("sheet", "gate-vortex")
      if vortex then
        warm(vortex.pages[1][5])
      end
      local eye = f.eyeSeat and f.grid[f.eyeSeat + 1].type == "abyssEye"
      if eye then
        warm(path .. "seal")
        for _, id in ipairs({
          "body-abyssEye",
          "body-abyssEye-face"
        }) do
          local sheet = screen.bank:lookup("sheet", id)
          if sheet then
            for _, page in ipairs(sheet.pages) do
              warm(page[5])
            end
          end
        end
      end
      for _, id in ipairs({
        "ironMaidenDrip",
        "dungeonFixtureLoop"
      }) do
        local entry = screen.bank:lookup("image", id)
        if entry then
          for _, page in ipairs(entry.pages) do
            warm(page[5])
          end
        end
      end
      if pigmentKey then
        job.pigment = bakePigment(screen, f, seed, style.bloodMarkCount, screen:sourceTexture(path .. "floor"), true)
      end
      screen:prepareSky("blood")
      if screen.localResources then
        screen:reserveSceneImages()
        
        local function prefetch(name)
          local film = loopFilm(screen, name)
          film.warm = job
          coroutine.yield()
          if film.resident then
            residentFrame(film, 0)
            coroutine.yield()
          end
        end
        
        prefetch("shedding")
        prefetch("drips")
        if eye then
          prefetch("roots")
        end
      end
    else
      local ground = screen:sourceTexture("BSTower/art/treasure/bloodSanctumFloor")
      coroutine.yield()
      job.raw = terrain(screen, f, lamps, style, ground, true)
    end
    coroutine.yield()
    job.lighting = BoardLights.sanctumLighting(f, lamps.mask, receivers, lighting, true, screen.data.catalog)
  end)
end

function M.arrival(screen, state)
  local f = state.floors and state.floors[state.floor + 1]
  if not M.canPrepare(f) then
    return
  end
  M.prepare(screen, f, state.seed)
  local job = screen.warmSanctum
  if job and job.thread then
    return job
  end
end

local function lightStage(screen, f, lamps, style, key, makeTexture, job)
  local lampsKey, receivers = BoardLights.sanctumReceivers(f, lamps, screen.data.config.depth.springUses)
  local lightKey = key .. "/" .. style.ambient .. "/" .. lampsKey
  local ambient = screen.data.config.interface.sceneShadow.ambient
  if screen.randomLightingKey ~= lightKey or screen.gateAmbient ~= ambient then
    local raw = job and job.lightKey == lightKey and job.lighting
    raw = raw or BoardLights.sanctumLighting(f, lamps.mask, receivers, style, false, screen.data.catalog)
    local texture = makeTexture(288, 288, raw)
    screen.gateLight = BoardLights.gateLight(screen, f, raw)
    screen.gateAmbient = ambient
    if screen.randomLighting then
      U.Object.Destroy(screen.randomLighting)
    end
    screen.randomLightingKey, screen.randomLighting = lightKey, texture
  end
  stamp(screen, "SanctumLight", screen.randomLighting, 0, 0, 576, 576)
end

function M.randomGround(screen, world, makeTexture, session)
  local f, l = world:floor(), screen.layout
  local style = screen.data.config.interface.sceneShadow
  local lamps = BoardLights.new(f, style)
  local key = terrainKey(f, lamps, style)
  local job = screen.warmSanctum
  if job and job.index == f.index then
    screen.warmSanctum, screen.warmTarget = nil, nil
    if job.key ~= key then
      job = nil
    end
  else
    job = nil
  end
  if screen.randomTerrainKey ~= key then
    local ground = screen:sourceTexture("BSTower/art/treasure/bloodSanctumFloor")
    local raw = job and job.raw or terrain(screen, f, lamps, style, ground, false)
    local texture = makeTexture(576, 576, raw)
    if screen.randomTerrain then
      U.Object.Destroy(screen.randomTerrain)
    end
    screen.randomTerrainKey, screen.randomTerrain = key, texture
    M.releaseFall(screen)
    local nextRoom = world.state.floors[world.state.floor + 2]
    if nextRoom and nextRoom.terminalRoom == "blood" then
      require("UIBSTower/Endgame").prepareFall(screen, raw)
    end
    local bytes, w, h = Masonry.pixels(ground), ground.width, ground.height
    local channels = #bytes / (w * h)
    
    function screen.randomFloorSample(x, y)
      local i = ((h - 1 - y % h) * w + x % w) * channels + 1
      return bytes:byte(i, i + 2)
    end
  end
  if f.wineStory then
    local tile = screen:sourceTexture("BSTower/art/treasure/bloodSanctumFloor")
    local scale = l.size / 576
    for y = 0, 575, tile.height do
      for x = 0, 575, tile.width do
        local w, h = math.min(tile.width, 576 - x), math.min(tile.height, 576 - y)
        screen:image("WineFloor" .. x .. "_" .. y, tile, l.x + x * scale, l.y + y * scale, w * scale, h * scale, 0, 0, w, h)
      end
    end
    if session then
      require("UIBSTower/WineScene").ground(screen, session)
    end
  end
  stamp(screen, "SanctumTerrain", screen.randomTerrain, 0, 0, 576, 576)
  if not require("UIBSTower/StageWriting").base(screen, world, screen.randomFloorSample) then
    pigment(screen, world, screen.randomFloorSample)
  end
  
  local function entry(id)
    return screen.bank:lookup("image", id)
  end
  
  local k = l.size / 576
  for p = 0, 63 do
    local c = lamps.mask:sub(p + 1, p + 1)
    if c == "-" or c == "|" then
      local x, y = l.x + p % 8 * 72 * k, l.y + p // 8 * 72 * k
      local long = entry("loot-sanctumRailLong")
      if c == "-" and 8 <= p and lamps.mask:sub(p - 7, p - 7) == "|" then
        screen:frame("SanctumPost" .. p, long, 0, 0, 72, 46, x, y, 72 * k, 46 * k)
      end
      screen:frame("SanctumRail" .. p, c == "|" and long or entry("loot-sanctumRail"), 0, 0, 72, 72, x, y, 72 * k, 72 * k)
    end
  end
  screen:groundStair(world)
  lightStage(screen, f, lamps, style, key, makeTexture, job)
  return lamps.wicks
end

function M.wallCandles(screen, wicks, layers, texture)
  local l = screen.layout
  local k = l.size / 576
  local sheet = screen.bank:lookup("image", "dungeonFixtureLoop")
  for _, w in ipairs(wicks) do
    if w.p then
      screen.boardLayer = layers and layers.rows[w.p // 8]
      local id = "SanctumLamp" .. w.p
      local face = w.x > (w.p % 8 + 0.5) * 72 and 1 or -1
      local seam, cupY = w.x - face * 12, w.y + 27
      for i, a in ipairs(arm) do
        local ax = face == 1 and seam + a[5] or seam - a[5] - a[7]
        screen:frame(id .. "Arm" .. i, sheet, a[1], 144 + a[2], a[3], a[4], l.x + ax * k, l.y + (cupY + a[6]) * k, a[7] * k, a[8] * k, face < 0)
      end
      local last
      
      local function paint(ms)
        local frame = (math.floor(ms * 0.012) + w.p * 7) % 24
        if frame == last then
          return
        end
        last = frame
        screen:frame(id, sheet, frame * 72, 144, 72, 72, l.x + (w.x - 36) * k, l.y + (w.y - 29) * k, 72 * k, 72 * k)
      end
      
      paint(screen.clock or 0)
      screen.animations[#screen.animations + 1] = paint
      if texture then
        BoardLights.wallGlow(screen, texture, id .. "Bloom", w.x, w.y)
      end
    end
  end
  screen.boardLayer = nil
end

function M.environment(screen, world, session, makeTexture)
  local f = world:floor()
  M.releaseFall(screen)
  image(screen, "SanctumRemains", "remains")
  movie(screen, "SanctumShedding", "shedding", 3000)
  local period = screen.data.catalog.lastRemnantWall.dripPeriodMs
  local initial = screen.clock or 0
  
  local function elapsed(ms)
    if not session then
      return ms
    end
    if not session.sanctumDripStart and ms > initial then
      session.sanctumDripStart = ms
    end
    return math.max(0, ms - (session.sanctumDripStart or ms))
  end
  
  movie(screen, "SanctumDrips", "drips", period, nil, nil, elapsed)
  if session then
    local function impact(ms)
      local n = math.floor(elapsed(ms) / period - 0.79)
      
      if session.sanctumDripIndex == n - 1 and not session.maidenBreak and not session.storyBeat and not session.menu and not session.playback and (not session.choices or session.busy) and not session.clueReading and not session.status and not session.confirm and not session:battleTarget() and not session.opening then
        session.sound:play("fxBloodMistFall", 0.22, 0.86)
      end
      session.sanctumDripIndex = n
    end
    
    impact(screen.clock or 0)
    screen.animations[#screen.animations + 1] = impact
  end
  local style = screen.data.config.interface.sceneShadow
  local lamps = BoardLights.new(f, style)
  local job = screen.warmSanctum
  if job and job.index == f.index then
    screen.warmSanctum, screen.warmTarget = nil, nil
  else
    job = nil
  end
  lightStage(screen, f, lamps, {
    ambient = 0,
    localLight = style.localLight
  }, terrainKey(f, lamps, style), makeTexture, job)
  local l = screen.layout
  local k = l.size / 576
  local sill = f.exit + 8
  local pool = screen.bank:lookup("image", "ironMaidenPool")
  if pool then
    screen:frame("SanctumPool", pool, 0, 0, pool.w, pool.h, l.x + sill % 8 * 72 * k, l.y + (sill // 8 * 72 + 46) * k, pool.w * k, pool.h * k)
  end
  return lamps.wicks
end

function M.foreground(screen, world, reduced)
  local f = world:floor()
  local l = screen.layout
  local k = l.size / 576
  local seat = f.eyeSeat
  if f.grid[seat + 1].type ~= "abyssEye" then
    return false
  end
  local clot = screen.bank:lookup("image", "loot-sanctumClot")
  for i, t in ipairs(f.grid) do
    if t.kind == "sanctumClot" then
      local p = i - 1
      screen:frame("SanctumClot" .. p, clot, 0, 0, clot.w, clot.h, l.x + (p % 8 * 72 + 36 - clot.w / 2) * k, l.y + (p // 8 * 72 + 36 - clot.h / 2) * k, clot.w * k, clot.h * k)
    end
  end
  movie(screen, "SanctumEyeRoots", "roots", 4800, (seat % 8 - 3) * 72, (seat // 8 - 3) * 72, nil, reduced)
  return true
end

return M
