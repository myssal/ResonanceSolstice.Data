local Data = require("BSTower/Data")
local Board = require("UIBSTower/Board")
local Lights = require("UIBSTower/BoardLights")
local U = CS.UnityEngine
local Shadows = {}
local floor, ceil, min, max, abs = math.floor, math.ceil, math.min, math.max, math.abs

local function round(x)
  return floor(x + 0.5)
end

local function clamp(x)
  return min(1, max(0, x))
end

local function fall(x, y, rx, ry, angular)
  local u, v = abs(x / rx), abs(y / ry)
  return max(0, 1 - (angular and u ^ 4 + v ^ 4 or u * u + v * v))
end

function Shadows.mask(r, shape, cx, cy, levels)
  local hover = shape == "hover" or shape == "orb" or shape == "key" or shape == "flask"
  local box, feet = shape == "block" or shape == "ledge", shape == "feet"
  local h = max(2, r * (shape == "ledge" and 0.13 or hover and 0.29 or 0.23))
  local px = 2 * ceil((r * 1.4 + abs(cx) + 2) / 2)
  local py = 2 * ceil((h * 2 + abs(cy) + 2) / 2)
  local step = hover and 1 or 2
  local rx, ry = r * (feet and 0.82 or 0.96), h * 1.3
  local ax, ay = cx / (rx * rx), cy / (ry * ry)
  local len = cx * ax + cy * ay
  if len == 0 then
    len = 1
  end
  local rows = {}
  for y = -py, py - 1, step do
    local row = {}
    for x = -px, px - 1, step do
      local dx, dy = x + step / 2, y + step / 2
      local cast
      if hover then
        cast = fall(dx - r * 0.2 - dy * 0.26, dy - h * 0.52, r * 1.08, h * 1.22, box)
      else
        local u = clamp((dx * ax + dy * ay) / len)
        cast = (1 - 0.42 * u) * fall(dx - u * cx, dy - u * cy, rx * (1 - 0.2 * u), ry, box)
      end
      local contact = fall(dx, dy, r * 0.84, h * 0.77, box)
      if feet then
        contact = fall(abs(dx) - r * 0.42, dy, r * 0.4, h * 0.68)
      end
      if shape == "seatedBear" then
        local paw = fall(abs(dx) - r * 0.62, dy - h * 0.15, r * 0.34, h * 0.66)
        local body = fall(dx, dy + h * 0.6, r * 0.69, h * 0.89)
        local head = fall(dx - cx * 0.82, dy - cy * 0.82, rx * 0.85, h * 1.15)
        contact = max(body, paw)
        cast = max(cast * 0.72, head * 0.74)
      elseif shape == "key" then
        contact = max(fall(dx - r * 0.53, dy + h * 0.34, r * 0.4, h * 0.64), fall(dx + r * 0.18, dy + dx / r * h * 0.52, r * 0.68, h * 0.38))
      end
      local a = shape == "flask" and 0.48 * cast + 0.52 * contact or hover and 0.46 * cast + 0.18 * contact or min(1, 0.68 * cast + 0.48 * contact)
      local parity = ((x + px) / step + (y + py) / step) % 2
      local color = levels[floor(10 * a + (parity ~= 0 and 0.75 or 0.25)) + 1]
      row[#row + 1] = step == 2 and color .. color or color
    end
    local data = table.concat(row)
    for dy = 0, step - 1 do
      rows[py - y - dy] = data
    end
  end
  return px, py, table.concat(rows)
end

local function draw(ui, id, texture, x, y, alpha)
  local w, h = texture.width, texture.height
  local left, top = max(0, x), max(0, y)
  local dw, dh = min(576, x + w) - left, min(576, y + h) - top
  if dw <= 0 or dh <= 0 then
    if ui.nodes[id] then
      ui.nodes[id].go:SetActive(false)
    end
    return
  end
  local l = ui.layout
  local k = l.size / 576
  ui:image(id, texture, l.x + left * k, l.y + top * k, dw * k, dh * k, left - x, top - y, dw, dh)
  ui.nodes[id].graphic.color = U.Color(1, 1, 1, alpha)
end

local function shadow(ui, id, x, y, r, shape, lift, opacity, overhead, warmLights, direction)
  local data = ui.boardShadows
  local style = ui.data.config.interface.sceneShadow
  if not data or style.strength == 0 then
    return
  end
  shape, lift = shape or "round", lift or 0
  local rr = round(r * (1 - 0.3 * lift))
  if rr < 2 then
    return
  end
  if 0 < lift and shape == "round" then
    shape = "hover"
  end
  local dx, dy = 0.76, 0.56
  if direction then
    dx, dy = direction[6], direction[7]
  elseif not overhead and lift == 0 and 16 <= r and (warmLights or data.localLight) then
    dx, dy = Lights.direction(warmLights or data.lights, x, y, style.localLight)
  end
  local hover = shape == "hover" or shape == "orb" or shape == "flask" or shape == "key"
  local reach = rr * (shape == "feet" and 0.94 or shape == "ledge" and 0.54 or 0.76)
  local cx, cy = hover and 0 or 2 * round(reach * dx / 2), hover and 0 or 2 * round(reach * dy / 2)
  local key = shape .. "/" .. rr .. "/" .. cx .. "/" .. cy
  local tex = data.cache[key]
  if not tex then
    if data.count >= 384 then
      local visible = {}
      for name, node in pairs(ui.nodes) do
        if node.go.activeSelf and (name == "HeroShadow" or name:sub(1, 11) == "BoardShadow") then
          visible[node.graphic.texture] = true
        end
      end
      for k, texture in pairs(data.cache) do
        if not visible[texture] then
          U.Object.Destroy(texture)
          data.cache[k] = nil
          data.count = data.count - 1
        end
      end
    end
    local px, py, raw = Shadows.mask(rr, shape, cx, cy, data.levels)
    tex = U.Texture2D(px * 2, py * 2, U.TextureFormat.RGBA32, false)
    tex.filterMode = U.FilterMode.Point
    tex.wrapMode = U.TextureWrapMode.Clamp
    tex:LoadRawTextureData(raw)
    tex:Apply(false, true)
    data.cache[key] = tex
    data.count = data.count + 1
  end
  if warmLights then
    return
  end
  draw(ui, id, tex, round(x) - tex.width / 2, round(y) - tex.height / 2, style.strength / 100 * (1 - 0.42 * lift) * (opacity or 1))
end

local function object(ui, f, t, p, ms, playback, warmLights, cache, shadowId)
  if t.cellarProp or t.barrel or f.cellar and t.kind == "mabelRest" then
    return
  end
  local data = ui.boardShadows.catalog
  local kind = t.kind
  local x = (p % 8 + 0.5 + (data.centerOffsets[t.type] or 0)) * 72
  local y = (p // 8 + 0.5) * 72
  local id = shadowId or "BoardShadow" .. p
  if t.portalChallenge == "waiting" then
    return
  end
  if kind == "nordenWatch" and not f.nordenDone then
    return
  end
  local lift = ui.data.config.interface.sceneShadow.idleLiftPx
  local ground = round(2 + lift * (1 - math.cos(ms * 2 * math.pi / 2400 + x * 0.037 + y * 0.018)))
  if cache and not playback and (kind == "orb" or kind == "potion" or kind == "key") then
    if cache.ground == ground then
      return
    end
    cache.ground = ground
  end
  
  local function at(dy, r, shape, elevation, dx)
    shadow(ui, id, x + (dx or 0), y + dy, r, shape, elevation, nil, nil, warmLights)
  end
  
  if kind == "sanctumClot" then
    at(25, 27, "ledge")
    return
  end
  if kind == "karlRemnant" then
    at(36, 16, "feet", nil, (t.state == "walkRight" or t.state == "idleRight") and 7 or -7)
    return
  end
  if kind == "emmaRemnant" or kind == "sabinaRemnant" then
    at(34, 16, "feet", nil, -7)
    return
  end
  if kind == "storyDiary" then
    at(22, 21, "ledge")
    return
  end
  if kind == "whiteCrow" then
    at(3, 13, "ledge")
    return
  end
  if kind == "polarBear" then
    at(19, 16, "seatedBear")
    return
  end
  if kind == "rabbitDrop" then
    if t.id == "candy" then
      at(17, 15, "ledge")
    elseif t.id == "rabbitKey" then
      at(16, 19, "key")
    else
      at(22, 18, "ledge")
    end
    return
  end
  if kind == "bearDrop" then
    local flask = t.id == "tonic" or t.id == "largeTonic"
    at(19, flask and 13 or 19, flask and "flask" or "block")
    return
  end
  if kind == "gearDrop" then
    at(19, 18, "ledge")
    return
  end
  if t.decoration == "memoryBear" or t.decoration == "greenBear" or t.decoration == "whiteBear" then
    at(19, 16, "seatedBear")
    return
  end
  if (t.prisonGate or t.openGate) and kind == "empty" then
    at(35, 7, "ledge", nil, -29)
    shadow(ui, id .. "Right", x + 29, y + 35, 7, "ledge", nil, nil, nil, warmLights)
    return
  end
  if kind == "ironMaiden" and not ui.data.config.loot.sprites.ironMaiden then
    at(31, 34, "ledge")
    return
  end
  if t.decoration == "courtBrazier" then
    at(33, 20, "ledge")
    return
  end
  if t.decoration == "courtMourner" then
    at(33, 24, "ledge")
    return
  end
  if t.decoration or kind == "ironMaiden" then
    at(32, 22, "ledge")
    return
  end
  if kind == "empty" or kind == "bloodWriting" or kind == "wall" or kind == "gem" or t.type == "yellowSoul" then
    return
  end
  if kind == "spring" then
    if warmLights then
      return
    end
    local tex = ui:sourceTexture("BSTower/art/scene-fx/spring-shadow")
    if tex then
      draw(ui, id, tex, round(x - data.springSize / 2), round(y - data.springSize / 2), ui.data.config.interface.sceneShadow.strength / 100)
    end
    return
  end
  if kind == "orb" then
    at(19, 14, "orb", 0.2 + ground * 0.08)
    return
  end
  if kind == "potion" then
    at(20, 13, "flask", 0.1 + ground * 0.055)
    return
  end
  if kind == "enemy" and t.exit and f.exit == p then
    shadow(ui, id .. "Gate", x, y + 33, 34, "ledge", nil, nil, nil, warmLights)
  end
  if kind == "campfire" or kind == "down" and f.index == 0 and f.campLit then
    at(17, 16)
    return
  end
  if kind == "down" then
    return
  end
  if kind == "enemy" and t.type == "mimic" and not t.revealed and not t.drop and not t.maxHp and not t.firstSpent then
    kind = "sealedChest"
  end
  local spec
  if kind == "enemy" then
    spec = data.enemyFeet[t.type] or data.standardEnemy
  else
    spec = data.footprints[kind] or data.standardProp
  end
  local elevation = spec[4] or 0
  if kind == "key" then
    elevation = elevation + ground * 0.04
  end
  local battle = playback and playback.receipt.p == p
  if kind == "enemy" and 0 < elevation and not battle then
    local floats = t.type == "duskhookRaven" or t.type == "birchBud" or t.type == "fireImp" or t.type == "sleepGod"
    elevation = elevation + round(lift * (floats and 1.6 or 1) * (1 - math.cos(ms * 0.0036 + x * 0.037 + y * 0.018)) * 0.5) * 0.045
  end
  local opacity = 1
  if battle then
    local poses, n = playback.score.poses, playback.poseIndex or 1
    while poses[n + 1] and poses[n + 1][1] <= floor(playback.age * 60 / 1000) do
      n = n + 1
    end
    local pose = poses[n]
    if pose and pose[6] then
      x, y, opacity = x + pose[6], y + pose[7], pose[8] / 255
    end
  end
  local drop = (kind == "conductor" or kind == "karl" or kind == "karlGlitch") and 2 or 0
  local radius = not warmLights and ui.boardShadows.ash and data.spiritShadows[t.type] or spec[2]
  shadow(ui, id, x, y + spec[1] + drop, radius, spec[3], elevation, opacity, nil, warmLights)
end

local shadowData

function Shadows.prepare(ui, f, lights)
  if not lights then
    return
  end
  local data = shadowData(ui)
  if data.ash then
    return
  end
  for i, t in ipairs(f.grid) do
    if data.count >= 384 then
      break
    end
    if t.kind ~= "wall" and t.kind ~= "empty" then
      object(ui, f, t, i - 1, ui.clock or 0, nil, lights)
      coroutine.yield()
    end
  end
end

function shadowData(ui)
  local data = ui.boardShadows
  if not data then
    local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    local catalog = Data.decode(read(ResManager, "BSTower/config/shadow-footprints.json", nil, false).text)
    data = {
      catalog = catalog,
      cache = {},
      count = 0,
      levels = {}
    }
    for i, level in ipairs(catalog.levels) do
      data.levels[i] = string.char(table.unpack(level))
    end
    ui.boardShadows = data
  end
  return data
end

function Shadows.cellar(ui, p, key, lift)
  local marks = ui.data.catalog.scene.lighting.wineCellar.footprints[key]
  if not marks then
    return
  end
  shadowData(ui)
  local left, top = p % 8 * 72, p // 8 * 72 - (lift or 0)
  for i, mark in ipairs(marks) do
    shadow(ui, "BoardShadowCellar" .. p .. "_" .. i, left + mark[1], top + mark[2], mark[3], mark[4], 0, mark[5], true, nil, mark)
  end
end

local function prepareBoard(ui, world, playback, lighting)
  local data = shadowData(ui)
  local f = world:floor()
  if lighting or data.f ~= f or data.campLit ~= f.campLit then
    data.f, data.campLit = f, f.campLit
    data.lights = lighting or Lights.new(f, ui.data.config.interface.sceneShadow)
  end
  data.ash = world.state.rush and world.state.rush ~= Data.null or playback and playback.receipt.ashTrial
  data.localLight = f.terminalRoom ~= "parlor" and not data.ash
end

function Shadows.arena(ui, world, playback)
  prepareBoard(ui, world, playback)
end

function Shadows.candelabrum(ui, id, x, y)
  shadow(ui, id, x, y, 20, "block", 0, 1, true)
end

function Shadows.arenaActor(ui, id, kind, x, y)
  local catalog = ui.boardShadows.catalog
  local spec = catalog.enemyFeet[kind]
  if spec then
    shadow(ui, id, x, y + spec[1], catalog.spiritShadows[kind] or spec[2], spec[3])
  end
end

function Shadows.board(ui, world, playback, session, lighting)
  prepareBoard(ui, world, playback, lighting)
  local f = world:floor()
  if f.terminalRoom == "blood" and type(f.farewellSeat) == "number" and type(f.lastBlood) ~= "number" then
    local p = f.farewellSeat
    shadow(ui, "BoardShadowLastMabel", p % 8 * 72 + 36, math.floor(p / 8) * 72 + 70, 20, "feet")
  end
  local beat = session and session.storyBeat
  if beat and beat.burstClip and f.terminalRoom == "ash" and not f.cellar then
    local p, clip = f.mabelSeat, beat.burstClip
    
    local function paintShadow()
      local opacity = math.min(1, math.max(0, (clip.shadowEnd - beat.age) / (clip.shadowEnd - clip.burst)))
      shadow(ui, "BoardShadowCourtMabel", p % 8 * 72 + 36, p // 8 * 72 + 70, 20, "feet", 0, opacity)
    end
    
    paintShadow()
    ui.animations[#ui.animations + 1] = paintShadow
  end
  local moving = {}
  for p = 0, 63 do
    local t = world:shownTile(p)
    if t and not Board.waitingObject(f, session, p, t) and (world:anchor(p) == p or ui.floorLoot[t.kind]) then
      object(ui, f, t, p, ui.clock or 0, playback)
      local feet = t.kind == "enemy" and ui.boardShadows.catalog.enemyFeet[t.type]
      local gate = session and session.gateArrival
      if gate and gate.p == p then
        local node = ui.nodes["BoardShadow" .. p]
        if node then
          do
            local function reveal()
              local visible = gate.age >= 650
              
              if node.go.activeSelf ~= visible then
                node.go:SetActive(visible)
              end
            end
            
            reveal()
            ui.animations[#ui.animations + 1] = reveal
          end
        end
      elseif t.kind == "orb" or t.kind == "potion" or t.kind == "key" or feet and feet[4] or playback and p == playback.receipt.p then
        moving[#moving + 1] = {p, t}
      end
    end
  end
  if playback and playback.score.floorPrizes then
    for _, prize in ipairs(playback.score.floorPrizes) do
      object(ui, f, prize.tile, prize.seat, ui.clock or 0, nil, nil, nil, "BoardShadowPrize" .. prize.seat)
    end
  end
  if 0 < #moving then
    local function paint(ms)
      for _, o in ipairs(moving) do
        object(ui, f, o[2], o[1], ms, playback, nil, o)
      end
    end
    
    ui.animations[#ui.animations + 1] = paint
  end
end

function Shadows.hero(ui, x, y, hero, fallen)
  local drop = not fallen and (hero == "conductor" or hero == "karl" or hero == "karlGlitch") and 2 or 0
  shadow(ui, "HeroShadow", x, y + 34 + drop, fallen and 28 or 22, fallen and "ledge" or "feet")
end

function Shadows.owl(ui, x, y, r)
  shadow(ui, "OwlRetreatShadow", x, y, r, "ledge")
end

function Shadows.lastAlly(ui, x, y, strength)
  shadow(ui, "BoardShadowLastAlly", x, y + 34, math.floor(21 * strength + 0.5), "feet")
end

function Shadows.trainMask(ui, x, y, r)
  local data = ui.boardShadows
  local dx, dy = 0.76, 0.56
  if data.localLight then
    dx, dy = Lights.direction(data.lights, x, y, ui.data.config.interface.sceneShadow.localLight)
  end
  return Shadows.mask(r, "feet", 2 * round(r * 0.94 * dx / 2), 2 * round(r * 0.94 * dy / 2), data.levels)
end

function Shadows.preview(screen, l, step)
  local view = setmetatable({
    layout = l,
    boardShadows = shadowData(screen)
  }, {__index = screen})
  shadow(view, "SpellHeroShadow", 144 + (step or 0), 130, 22, "feet", 0, 1, true)
  shadow(view, "SpellFoeShadow", 288, 130, 22, "round", 0, 1, true)
end

function Shadows.trainGuest(ui, id, x, feet, opacity)
  shadow(ui, id, x, feet, 18, "feet", 0, opacity)
end

function Shadows.doll(ui, id, x, y, lift)
  shadow(ui, id, x, y + 19, 19, "round", lift, 1, true)
end

function Shadows.clotPrize(ui, id, x, y, lift)
  shadow(ui, id, x, y + 14, 11, "round", lift, 1, true)
end

function Shadows.close(ui)
  if ui.boardShadows then
    for _, texture in pairs(ui.boardShadows.cache) do
      U.Object.Destroy(texture)
    end
  end
end

return Shadows
