local U = CS.UnityEngine
local Actors = {}

local function round(x)
  return math.floor(x + 0.5)
end

local vents = {
  {
    0,
    1500,
    4,
    28,
    -13,
    28,
    3
  },
  {
    230,
    1190,
    4,
    28,
    -7,
    25,
    2
  },
  {
    970,
    1580,
    59,
    52,
    9,
    35,
    2
  },
  {
    1930,
    1660,
    4,
    28,
    -15,
    34,
    3
  },
  {
    2250,
    1100,
    4,
    28,
    -9,
    22,
    2
  },
  {
    3060,
    1460,
    59,
    52,
    7,
    30,
    2
  }
}
local rim = string.char(67, 118, 135, 255)
local bright = string.char(132, 194, 209, 255)
local white = string.char(213, 242, 238, 255)
local pop = string.char(163, 215, 218, 255)
local blanks = {}
for i = 0, 95 do
  blanks[i] = string.rep("\000", 4 * i)
end
local clearRow = string.rep("\000", 384)
local clearBlock = clearRow:rep(10)

local function gap(parts, n)
  while 960 <= n do
    parts[#parts + 1] = clearBlock
    n = n - 960
  end
  while 96 <= n do
    parts[#parts + 1] = clearRow
    n = n - 96
  end
  if 0 < n then
    parts[#parts + 1] = blanks[n]
  end
end

local function breathPixels(stamp, previous)
  local pose, unchanged = {}, previous ~= nil
  for i, v in ipairs(vents) do
    local age = (stamp - v[1]) % 4000
    if age < v[2] then
      local t = age / v[2]
      local x = round(v[3] + v[5] * (1 - (1 - t) ^ 3) + 2.2 * math.sin(t * math.pi * 3 + v[1]) * t)
      local y = round(v[4] - v[6] * t * (0.65 + 0.35 * t))
      local r = math.max(1, round(v[7] * math.min(1, 0.32 + t * 2.6)))
      if 0.89 < t then
        r = -(r + round((t - 0.89) * 22))
      end
      pose[i * 3 - 2], pose[i * 3 - 1], pose[i * 3] = x, y, r
      if unchanged and (previous[i * 3 - 2] ~= x or previous[i * 3 - 1] ~= y or previous[i * 3] ~= r) then
        unchanged = false
      end
    elseif unchanged and previous[i * 3] then
      unchanged = false
    end
  end
  if unchanged then
    return nil, previous
  end
  local pixels, pos = {}, {}
  
  local function dot(x, y, ink)
    local at = ((95 - y - 16) * 96 + x + 20) * 4 + 1
    if not pixels[at] then
      pos[#pos + 1] = at
    end
    pixels[at] = ink
  end
  
  for i = 1, #vents do
    local x, y, r = pose[i * 3 - 2], pose[i * 3 - 1], pose[i * 3]
    if r then
      if r < 0 then
        local spread = -r
        dot(x - spread, y - 1, pop)
        dot(x + 1, y - spread, pop)
      else
        for dy = -r, r do
          for dx = -r, r do
            local d = dx * dx + dy * dy
            if d <= (r + 0.4) ^ 2 and d >= (r - 0.65) ^ 2 then
              dot(x + dx, y + dy, dx + dy < 0 and bright or rim)
            end
          end
        end
        dot(x - math.floor(r * 0.65), y - math.ceil(r * 0.65), white)
      end
    end
  end
  table.sort(pos)
  local parts, nextByte = {}, 1
  for _, at in ipairs(pos) do
    gap(parts, (at - nextByte) // 4)
    parts[#parts + 1] = pixels[at]
    nextByte = at + 4
  end
  gap(parts, 9216 - (nextByte - 1) // 4)
  return table.concat(parts), pose
end

function Actors.breathPixels(stamp)
  local raw = breathPixels(stamp)
  return raw
end

local owlCrops = {
  owl1 = {
    58,
    58,
    63,
    81
  },
  owl2 = {
    43,
    29,
    63,
    81
  }
}
local flames = {
  fireImp = true,
  frostEye = true,
  voltOrb = true,
  infernal = true,
  stormLord = true
}
local hovering = {
  duskhookRaven = true,
  birchBud = true,
  fireImp = true,
  sleepGod = true
}
local stationary = {
  mimic = true,
  ashMabel = true,
  miranda = true
}
local profiled = {
  oldKing = -1,
  vultureBug = -1,
  stormBug = -1,
  blackGoat = -1,
  kaiser = -1,
  dullEagle = 1,
  oniWarrior = -1,
  skeleton = -1,
  duskhookRaven = -1,
  whiteBone = -1,
  knight = -1,
  deepOne = -1,
  acidPod = -1,
  sandCarapace = -1,
  mimic = -1,
  sleeperLost = 1,
  sleeperTrace = 1,
  sleeperWard = 1,
  birchBud = 1
}

function Actors.dissolveSide(id, dx)
  if id == "yellowSoul" then
    return "right"
  end
  return (dx < 0 or dx == 0 and 0 < (profiled[id] or 0)) and "left" or "right"
end

local function geometry(screen)
  if not screen.actorGeometry then
    local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    local asset = get(ResManager, "BSTower/config/actor-geometry.json", nil, false)
    screen.actorGeometry = screen.data.decode(asset.text)
  end
  return screen.actorGeometry
end

function Actors.geometry(screen, id)
  return geometry(screen)[id]
end

local function atlas(screen, path)
  local tex = screen:sourceTexture(path)
  return {
    w = tex.width,
    h = tex.height,
    pages = {
      {
        0,
        0,
        tex.width,
        tex.height,
        path
      }
    }
  }
end

local enamel = {
  {
    19,
    21,
    18,
    23
  },
  {
    21,
    18,
    20,
    19
  },
  {
    20,
    18,
    19,
    19
  },
  {
    12,
    43,
    11,
    45
  }
}

local function mimic(screen, p, x, y, k, flip, playback)
  local idle = screen.bank:lookup("sheet", "body-mimic")
  local bite = screen.bank:lookup("sheet", "body-mimic-bite")
  local id, detail = "Foe" .. p, "FoeDetail" .. p .. "Page"
  local cycle = screen.data.config.mimicReveal.idleCycleMs
  screen:node(id .. "Page1", "RawImage", 0, 0, 0, 0)
  for j = 1, 2 do
    screen:node(detail .. j, "Image", 0, 0, 0, 0)
    screen.nodes[detail .. j].go:SetActive(false)
  end
  
  local function paint(ms)
    local i = -1
    if playback and playback.receipt.p == p then
      local score, index = playback.score, playback.poseIndex or 1
      local poses = score.poses or {}
      while poses[index + 1] and poses[index + 1][1] <= math.floor(playback.age * 0.06) do
        index = index + 1
      end
      i = poses[index] and poses[index][9] or -1
    end
    local attacking = 0 <= i
    local row = attacking and enamel[i - 1]
    local columns = attacking and 5 or 8
    if not attacking then
      i = math.floor(ms % cycle * 32 / cycle)
    end
    screen:frame(id, attacking and bite or idle, i % columns * 80, math.floor(i / columns) * 80, 80, 80, x - 4 * k, y - 3 * k, 80 * k, 80 * k, flip)
    for j = 1, 2 do
      if row then
        local dx, dy = row[2 * j - 1], row[2 * j]
        screen:box(detail .. j, x + ((flip and 79 - dx or dx) - 4) * k, y + (dy - 3) * k, k, k, U.Color(1, 0.9686274509803922, 0.8745098039215686, 1))
      else
        screen.nodes[detail .. j].go:SetActive(false)
      end
    end
  end
  
  local fixed = screen.fixedOrder
  screen.fixedOrder = true
  paint(screen.clock or 0)
  screen.fixedOrder = fixed
  screen.animations[#screen.animations + 1] = paint
end

function Actors.breathing(screen, ms)
  if not screen.breathTexture then
    local tex = U.Texture2D(96, 96, U.TextureFormat.RGBA32, false)
    tex.filterMode = U.FilterMode.Point
    tex.wrapMode = U.TextureWrapMode.Clamp
    screen.breathTexture = tex
    screen.breathPose, screen.breathStamp = nil, nil
  end
  if screen.breathStamp ~= ms then
    local raw, pose = breathPixels(ms, screen.breathPose)
    if raw then
      screen.breathTexture:LoadRawTextureData(raw)
      screen.breathTexture:Apply(false, false)
      screen.breathPose = pose
    end
    screen.breathStamp = ms
  end
  return screen.breathTexture
end

local function kaiser(ui, p, x, y, k, flip, lift, shape)
  local rear = ui.bank:lookup("sheet", "kaiser-mist-back")
  local body = ui.bank:lookup("image", "loot-kaiser")
  local front = ui.bank:lookup("sheet", "kaiser-mist-front")
  local l = ui.layout
  local cx, feet = round((x - l.x) / k) + 36, round((y - l.y) / k) + 70
  local scale = shape[6] / 140
  
  local function plane(id, entry, sx, sy, sw, sh, dx, dy, w, h)
    local left, top = math.max(0, dx), math.max(0, dy)
    local right, bottom = math.min(576, dx + w), math.min(576, dy + h)
    if left >= right or top >= bottom then
      return
    end
    local startX = flip and dx + w - right or left - dx
    ui:frame(id .. p, entry, sx + startX * sw / w, sy + (top - dy) * sh / h, (right - left) * sw / w, (bottom - top) * sh / h, l.x + left * k, l.y + top * k, (right - left) * k, (bottom - top) * k, flip)
  end
  
  local function paint(ms)
    local cel = math.floor(ms % 4000 * 48 / 4000)
    local foot = feet - round(lift(ms) / k)
    
    local function mist(id, entry)
      plane(id, entry, cel % 8 * 168, math.floor(cel / 8) * 132, 168, 132, cx - round(84 * scale), foot - round(124 * scale), round(168 * scale), round(132 * scale))
    end
    
    mist("FoeBehind", rear)
    plane("Foe", body, 0, 0, body.w, body.h, cx + (flip and -shape[4] - shape[6] or shape[4]), foot + shape[5], shape[6], shape[7])
    mist("FoeDetail", front)
  end
  
  paint(ui.clock or 0)
  ui.animations[#ui.animations + 1] = paint
end

function Actors.draw(screen, world, t, p, x, y, k, playback, selected, beat)
  local id = t.type
  if t.kind ~= "enemy" then
    return false
  end
  if id == "mimic" and not t.revealed and not t.drop and not t.maxHp and not t.firstSpent then
    return false
  end
  local shape = geometry(screen)[id]
  if not shape and id ~= "owl" then
    return false
  end
  local state = world.state
  local engaged = selected == p or playback and playback.receipt.p == p or state.activeBattle and state.activeBattle.p == p
  local offset = world:centerOffset(id)
  x = x + offset * 72 * k
  local flip = engaged and 0 > (profiled[id] or 0) * (state.pos % 8 - p % 8 - offset) or false
  local custom = screen.data.config.loot.sprites[id]
  local centerX, centerY = (p % 8 + offset) * 72 + 36, math.floor(p / 8) * 72 + 36
  
  local function lift(ms)
    if stationary[id] or playback and playback.receipt.p == p then
      return 0
    end
    local amplitude = screen.data.config.interface.sceneShadow.idleLiftPx * (hovering[id] and 1.6 or 1)
    return k * round(amplitude * (1 - math.cos(ms * 0.0036 + centerX * 0.037 + centerY * 0.018)) * 0.5)
  end
  
  if id == "kaiser" then
    kaiser(screen, p, x, y, k, flip, lift, shape)
    return true
  end
  local bosses = require("UIBSTower/BossSprites")
  if not custom and bosses.draw(screen, t, p, x, y, k, flip, lift) then
    if id == "oldKing" then
      bosses.mirrors(screen, t, p, x, y, k, lift, playback)
    end
    return true
  end
  if not custom and id == "mimic" then
    mimic(screen, p, x, y, k, flip, playback)
    return true
  elseif not custom and id == "abyssEye" then
    local floor = world:floor()
    local vault = not floor.eyeSeat and floor.vaultRoom and floor.vaultRoom.guard
    local cue = floor.eyeSeat == p and floor.lastCue
    require("UIBSTower/EnemyEye").draw(screen, p, lift, playback, engaged or vault == p, floor.eyeSeat == p and beat, floor.lastMs, cue)
    return true
  elseif not custom and flames[id] then
    local body = screen.bank:lookup("sheet", "body-" .. id)
    local w, h = body.w / 48, body.h
    local sole = (id == "infernal" or id == "stormLord") and h - 4 or 72
    screen:flipbook("Foe" .. p, body, 48, 1, 2400, x + round(36 - w / 2) * k, y + (70 - sole) * k, w * k, h * k, false, 0, lift)
    if id == "stormLord" then
      screen:flipbook("FoeDetail" .. p, atlas(screen, "BSTower/art/pixel-refined/storm-flash"), 8, 6, 2400, x - 36 * k, y - 18 * k, 144 * k, 96 * k, false, 0, lift)
    end
    return true
  elseif not custom and id == "duskhookRaven" then
    local base = atlas(screen, "BSTower/art/pixel-refined/raven-wings")
    screen:flipbook("Foe" .. p, base, 8, 6, 2800, x, y + 2 * k, 72 * k, 68 * k, flip, 0, lift)
    local detail = screen.bank:lookup("sheet", "foe-idle-duskhookRaven")
    screen:flipbook("FoeDetail" .. p, detail, 8, 6, 2400, x, y + 2 * k, 72 * k, 68 * k, flip, 0, lift)
    return true
  end
  if shape and (custom or id ~= "deepOne") then
    local left = flip and -shape[4] - shape[6] or shape[4]
    local bx, by = x + (36 + left) * k, y + (70 + shape[5]) * k
    local w, h = shape[6] * k, shape[7] * k
    if not custom and (id == "sandCarapace" or id == "vultureBug" or id == "stormBug") then
      local sand = id == "sandCarapace"
      local entry = sand and atlas(screen, "BSTower/art/pixel-refined/sand-idle") or screen.bank:lookup("sheet", "foe-idle-" .. id)
      screen:flipbook("Foe" .. p, entry, 8, 4, sand and 1600 or id == "vultureBug" and 1920 or 2080, bx, by, w, h, flip, 0, lift)
    elseif not custom and (id == "whiteBone" or id == "acidPod" or id == "skeleton") then
      local tex = screen:idleBody(id, screen:texture(id))
      
      local function base(ms)
        screen:image("Entity" .. p, tex, bx, by - lift(ms), w, h, 0, 0, tex.width, tex.height, flip)
      end
      
      screen.animations[#screen.animations + 1] = base
      base(screen.clock or 0)
      screen:flipbook("FoeDetail" .. p, screen.bank:lookup("sheet", "foe-idle-" .. id), 8, 6, 2400, bx, by, w, h, flip, 0, lift)
    else
      local entry = screen.bank:lookup("image", id == "worm" and "worm" or "loot-" .. id)
      if not entry then
        return false
      end
      screen:flipbook("Foe" .. p, entry, 1, 1, 1, bx, by, w, h, flip, 0, lift)
    end
    return true
  end
  local body = id == "deepOne" and screen:texture("deepOne")
  local pose = state.owlAwake and "owl1" or "owl2"
  local owl = id == "owl" and screen.bank:lookup("image", pose)
  
  local function paint(ms)
    local offset = lift(ms)
    if owl then
      local r = owlCrops[pose]
      screen:frame("Foe" .. p, owl, r[1], r[2], r[3], r[4], x + (36 - math.floor(r[3] / 2)) * k, y + (70 - r[4]) * k - offset, r[3] * k, r[4] * k)
    else
      local left, top = x + 3 * k, y - 2 * k - offset
      local bubbleX = flip and left + -10 * k or left - 20 * k
      screen:image("FoeDetail" .. p .. "Page1", Actors.breathing(screen, ms), bubbleX, top - 16 * k, 96 * k, 96 * k, 0, 0, 96, 96, flip)
      screen:image("Entity" .. p, body, left, top, 66 * k, 72 * k, 0, 0, 66, 72, flip)
    end
  end
  
  screen.animations[#screen.animations + 1] = paint
  paint(screen.clock or 0)
  return true
end

return Actors
