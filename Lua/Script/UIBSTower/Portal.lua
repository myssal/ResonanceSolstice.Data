local U = CS.UnityEngine
local Portal = {}
local Masonry = require("UIBSTower/Masonry")
local frames = {
  "garnetGate",
  "ossuaryGate",
  "chaliceGate"
}

local function gateTheme(f)
  if f.terminalRoom == "blood" then
    return 3
  end
  if Masonry.randomSanctum(f) then
    return Masonry.usesOssuary(f) and 2 or 1
  end
end

local additive = "BSTower/art/scene-fx/KaiserLight"
local normalInk, bossInk = U.Color(0.06274509803921569, 0.054901960784313725, 0.13725490196078433, 1), U.Color(0.06274509803921569, 0.043137254901960784, 0.10588235294117647, 1)

function Portal.state(world)
  local f = world:floor()
  local exit = f.grid[f.exit + 1]
  if exit.portalChallenge == "waiting" or exit.portalChallenge == "arriving" then
    return true, f.gateOpen == true
  end
  local boss = world.data.config.campaign[f.index + 1].boss
  local red = f.terminalRoom == "blood" or exit.exit == true or boss and boss.type ~= "owl" or false
  return red, world:gateReady()
end

local function sparks(ui, count)
  if ui.portalSparks and ui.portalCount == count then
    return ui.portalSparks
  end
  if ui.portalSparks then
    U.Object.Destroy(ui.portalSparks)
  end
  local pixels, blank = {}, string.rep("\000", 208)
  for y = 1, 2304 do
    pixels[y] = blank
  end
  for frame = 0, 47 do
    local function dot(x, y, ink)
      local row = (48 - frame) * 48 - y
      
      pixels[row] = pixels[row]:sub(1, 4 * x) .. ink .. pixels[row]:sub(4 * x + 5)
    end
    
    for i = 0, count - 1 do
      local age = (frame / 48 + (i + 0.5) * 0.618034) % 1
      local r = 0.93 - 0.68 * age
      local angle = i * 2.39996 + frame / 48 * 2 * math.pi + (1 - r) * 3.6
      
      local function at(dr, da)
        return math.floor(26 + 24 * (r + dr) * math.cos(angle - da)), math.floor(24 + 22 * (r + dr) * math.sin(angle - da))
      end
      
      local x, y = at(0.02, 0.12)
      dot(x, y, "\196N\145\255")
      dot(x + 1, y, "\196N\145\255")
      x, y = at(0, 0)
      local ink = (age < 0.06 or 0.95 < age) and "\219\131\195\255" or "\255\225\245\255"
      dot(x, y, ink)
      if i % 3 == 0 then
        dot(x + 1, y, ink)
        if 0.15 < age and age < 0.85 then
          for dy = -1, 1 do
            dot(x, y + dy, "\248\234\255\255")
          end
        end
      end
      x, y = at(0.065, 0.22)
      dot(x, y, "\207t\181\255")
    end
  end
  local rows = {}
  for block = 0, 5 do
    for y = 1, 48 do
      for col = 7, 0, -1 do
        rows[#rows + 1] = pixels[(block * 8 + col) * 48 + y]
      end
    end
  end
  local texture = U.Texture2D(416, 288, U.TextureFormat.RGBA32, false)
  texture.filterMode = U.FilterMode.Point
  texture.wrapMode = U.TextureWrapMode.Clamp
  texture:LoadRawTextureData(table.concat(rows))
  texture:Apply(false, true)
  ui.portalSparks, ui.portalCount = texture, count
  return texture
end

local function bloodSeal(ui, f, key, x, y, k)
  local alive = f.grid[f.eyeSeat + 1].type == "abyssEye"
  local now = ui.clock or 0
  if key == "ExitGate" then
    if alive then
      ui.sealedRoom = f
      ui.sealRelease = nil
    elseif ui.sealedRoom == f then
      ui.sealedRoom = nil
      ui.sealRelease = {room = f, start = now}
    end
  end
  local release = ui.sealRelease
  local start = release and release.room == f and release.start
  local stain = "BSTower/art/scene-fx/maiden-threshold"
  local id = key .. "Coils"
  if not alive and (not start or 2100 <= now - start) then
    ui:image(id, ui:sourceTexture(stain), x - 48 * k, y, 168 * k, 100 * k)
    return
  end
  local sheet = ui:sourceTexture("BSTower/art/scene-fx/sanctum-seal")
  ui:image(id, sheet, x - 48 * k, y, 168 * k, 100 * k)
  local graphic = ui.nodes[id].graphic
  local last
  
  local function paint(ms)
    local frame = alive and math.floor(ms % 2400 * 36 / 2400) or 36 + math.floor(math.max(0, ms - start) * 48 / 2100)
    if last == frame or last == 84 then
      return
    end
    if 84 <= frame then
      graphic.texture = ui:sourceTexture(stain)
      graphic.uvRect = U.Rect(0, 0, 1, 1)
      last = 84
    else
      graphic.uvRect = U.Rect(frame % 12 / 12, 1 - (frame // 12 + 1) / 7, 0.08333333333333333, 0.14285714285714285)
      last = frame
    end
  end
  
  paint(now)
  ui.animations[#ui.animations + 1] = paint
end

local function litFrame(ui, source)
  local light = ui.gateLight
  if not light or not source then
    return source
  end
  local cache = ui.litGate
  if cache and cache.light == light and cache.source == source then
    return cache.texture
  end
  local raw = Masonry.pixels(source)
  local rows = {}
  for y = 0, 71 do
    local row = {}
    for x = 0, 71 do
      local i = (y * 72 + x) * 4 + 1
      local r, g, b, a = raw:byte(i, i + 3)
      if a == 0 then
        row[x + 1] = "\000\000\000\000"
      else
        local j = (y // 2 * 36 + x // 2) * 4 + 1
        local u, v, w, h = light:byte(j, j + 3)
        local k = 255 - h
        row[x + 1] = string.char((r * k + u * h + 127) // 255, (g * k + v * h + 127) // 255, (b * k + w * h + 127) // 255, a)
      end
    end
    rows[y + 1] = table.concat(row)
  end
  local texture = U.Texture2D(72, 72, U.TextureFormat.RGBA32, false)
  texture.filterMode = U.FilterMode.Point
  texture.wrapMode = U.TextureWrapMode.Clamp
  texture:LoadRawTextureData(table.concat(rows))
  texture:Apply(false, true)
  if cache then
    U.Object.Destroy(cache.texture)
  end
  ui.litGate = {
    texture = texture,
    light = light,
    source = source
  }
  return texture
end

function Portal.draw(ui, world, key, x, y, k)
  local red, open = Portal.state(world)
  if world:floor().terminalRoom == "arena" then
    return ui:cellarGate(key, x, y, k)
  end
  local cfg = ui.data.config.depth
  local glow, count, cycle = cfg.gateGlow / 100, cfg.gateMotes, cfg.gateCycleMs
  local frameId = red and "bossGate" or "magicGate"
  local custom = (ui.data.config.loot.sprites or {})[frameId]
  local theme = not custom and gateTheme(world:floor())
  if theme then
    red = frames[theme] ~= "ossuaryGate"
  end
  local inset = (theme or red) and 18 or 19
  local left, top, w, h = x + 20 * k, y + inset * k, 32 * k, (64 - inset) * k
  ui:box(key .. "Inside", left, y + 18 * k, w, 46 * k, red and bossInk or normalInk)
  
  local function loop(id, sheet, columns, rows, px, py, pw, ph, alpha)
    ui:flipbook(key .. id, sheet, columns, rows, cycle, px, py, pw, ph)
    local tint = U.Color(1, 1, 1, alpha)
    for i = 1, #sheet.pages do
      ui.nodes[key .. id .. "Page" .. i].graphic.color = tint
    end
  end
  
  local vortex, dust, trail
  if open and red then
    loop("Seal", ui.bank:lookup("sheet", "boss-seal-violet"), 48, 1, left, top, w, h, glow)
    if 0 < count then
      trail = ui:node(key .. "Spiral", "RawImage", left, top, w, h)
      trail.texture = sparks(ui, count)
      trail.color = U.Color(1, 1, 1, glow)
    end
  elseif open then
    vortex = ui:node(key .. "Vortex", "RawImage", left, top, w, h)
    vortex.texture = ui:sourceTexture(ui.bank:lookup("sheet", "gate-vortex").pages[1][5])
    if not ui.portalLight then
      local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.Material))
      ui.portalLight = read(ResManager, additive, ui.key, false)
    end
    vortex.material = ui.portalLight
    vortex.color = U.Color(1, 1, 1, glow)
  end
  if theme then
    local folder = "BSTower/art/scene-fx/"
    ui:image(key .. "Frame", litFrame(ui, ui:sourceTexture(folder .. frames[theme])), x, y, 72 * k, 72 * k)
    local edge = ui:node(key .. "Rim", "RawImage", x, y, 72 * k, 72 * k)
    edge.texture = ui:sourceTexture(folder .. "deepGateLight")
    edge.color = U.Color(1, 1, 1, glow * (open and 1 or 0.65))
    local current
    if open then
      current = ui:node(key .. "Current", "RawImage", x, y, 72 * k, 72 * k)
      current.texture = edge.texture
      current.color = edge.color
    end
    local last
    
    local function rim(ms)
      local n = (theme - 1) * 24 + math.floor(ms / cycle * 24) % 24
      if last == n then
        return
      end
      last = n
      local left, bottom = n % 8 / 8, 1 - (n // 8 + 1) / 18
      edge.uvRect = U.Rect(left, bottom, 0.125, 0.05555555555555555)
      if current then
        current.uvRect = U.Rect(left, bottom - 0.5, 0.125, 0.05555555555555555)
      end
    end
    
    rim(ui.clock or 0)
    ui.animations[#ui.animations + 1] = rim
  else
    local frame = ui.bank:lookup("image", "loot-" .. frameId)
    ui:frame(key .. "Frame", frame, 0, 0, frame.w, frame.h, x, y, 72 * k, 72 * k)
    if not custom then
      loop("Runes", ui.bank:lookup("sheet", red and "gate-frame-red" or "gate-frame-blue"), 8, 6, x, y, 72 * k, 72 * k, glow * (open and 1 or 0.65))
    end
  end
  local f = world:floor()
  if f.terminalRoom == "blood" and f.eyeSeat then
    bloodSeal(ui, f, key, x, y, k)
  end
  if vortex then
    dust = {}
    for i = 1, count do
      local g = ui:node(key .. "Dust" .. i, "RawImage", x - 8 * k, y - (theme and 3 or 2) * k, 88 * k, 88 * k)
      g.texture = vortex.texture
      g.color = U.Color(1, 1, 1, glow)
      dust[i] = g
    end
  end
  if not trail and not vortex then
    return
  end
  local last
  
  local function paint(ms)
    local n = math.floor(ms / cycle * 48) % 48
    if n == last then
      return
    end
    last = n
    if trail then
      trail.uvRect = U.Rect(n % 8 / 8, 1 - (n // 8 + 1) / 6, 0.125, 0.16666666666666666)
    else
      local tw, th = vortex.texture.width, vortex.texture.height
      vortex.uvRect = U.Rect((n % 20 * 88 + 26) / tw, 1 - (n // 20 * 88 + 64) / th, 36 / tw, 40 / th)
      for i, g in ipairs(dust) do
        local index = (1 + (i - 1) % 8) * 48 + (n + (i - 1) * 17) % 48
        g.uvRect = U.Rect(index % 20 * 88 / tw, 1 - (index // 20 + 1) * 88 / th, 88 / tw, 88 / th)
      end
    end
  end
  
  paint(ui.clock or 0)
  ui.animations[#ui.animations + 1] = paint
end

function Portal.close(ui)
  if ui.litGate then
    U.Object.Destroy(ui.litGate.texture)
    ui.litGate = nil
  end
  ui.gateLight, ui.gateAmbient = nil, nil
  ui.sealedRoom, ui.sealRelease = nil, nil
  if ui.portalSparks then
    U.Object.Destroy(ui.portalSparks)
    ui.portalSparks = nil
  end
  if ui.portalLight then
    ResManager:UnloadRes(additive, false, ui.key)
    ui.portalLight = nil
  end
end

return Portal
