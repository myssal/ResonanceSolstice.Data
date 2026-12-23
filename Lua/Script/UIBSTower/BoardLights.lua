local Masonry = require("UIBSTower/Masonry")
local L = {}
local floor, min, max, abs = math.floor, math.min, math.max, math.abs

local function distance(a, b)
  return abs(a % 8 - b % 8) + abs(a // 8 - b // 8)
end

function L.new(f, style)
  local cells, mask = f.grid, Masonry.layout(f.grid)
  local room, depth = f.terminalRoom, f.index
  local sanctum = room == "mary" or room == "blood" or 20 <= depth and depth <= 23 or Masonry.randomSanctum(f)
  local court = f.courtLayout == 2
  local limit = f.library and 0 or court and style.courtLightPairs or style.torchCount
  local sites, byCell = {}, {}
  
  local function at(p)
    return 0 <= p and p < 64 and mask:sub(p + 1, p + 1)
  end
  
  local function add(p, id)
    if byCell[p] then
      byCell[p].id = id
      return
    end
    local slot = {p = p, id = id}
    sites[#sites + 1] = slot
    byCell[p] = slot
  end
  
  local function besideDoor(p)
    for _, q in ipairs({
      p - 8,
      p + 8,
      p % 8 > 0 and p - 1 or -1,
      p % 8 < 7 and p + 1 or -1
    }) do
      if 0 <= q and q < 64 and (at(q) == "g" or q == f.start or q == f.exit) then
        return true
      end
    end
  end
  
  local function face(p)
    local west, east = p % 8 > 0 and at(p - 1) == "0", p % 8 < 7 and at(p + 1) == "0"
    if west and east then
      return (p + depth) % 2 == 1 and 1 or -1
    end
    return east and 1 or west and -1 or 0
  end
  
  if court then
    if 0 < limit and at(1) == "1" and at(6) == "1" then
      add(1, "chandelier")
      add(6, "chandelier")
    end
    if #sites < limit * 2 and cells[26].decoration == "courtMourner" and cells[31].decoration == "courtMourner" and cells[34].kind == "empty" and cells[39].kind == "empty" and at(33) == "0" and at(38) == "0" then
      add(33, "votiveCandle")
      add(38, "votiveCandle")
    end
  elseif sanctum then
    local candidates = {}
    for p = 0, 63 do
      local aisle = p + face(p)
      if at(p) == "1" and not besideDoor(p) and aisle ~= p and (room ~= "blood" or cells[aisle + 1].kind ~= "sanctumClot" and (not f.clotBlood or not f.clotBlood[tostring(aisle)])) then
        candidates[#candidates + 1] = p
      end
    end
    for _, pref in ipairs(room == "blood" and {
      24,
      14,
      46
    } or room == "mary" and {26, 37} or {}) do
      for _, p in ipairs(candidates) do
        if limit > #sites and pref == p then
          add(p, "wallCandle")
        end
      end
    end
    while limit > #sites do
      local best, score = nil, -1
      for _, p in ipairs(candidates) do
        local d
        if #sites == 0 then
          d = 8 - min(8, distance(p, f.start))
        else
          d = math.huge
          for _, q in ipairs(sites) do
            d = min(d, distance(p, q.p))
          end
        end
        local weight = d * 100 + (p * 43 + depth * 17) % 89
        if (#sites == 0 or 2 <= d) and score < weight then
          best, score = p, weight
        end
      end
      if not best then
        break
      end
      add(best, "wallCandle")
    end
  elseif 0 < limit then
    local candidates = {}
    for p = 0, 55 do
      if at(p) == "1" and at(p + 8) == "0" and p + 8 ~= f.jackSeat and not besideDoor(p) then
        candidates[#candidates + 1] = p
      end
    end
    
    local function order(p)
      return (p + 1 ~ (depth + 1) * 53) * 2654435761 & 4294967295
    end
    
    table.sort(candidates, function(a, b)
      return order(a) < order(b)
    end)
    local candleFloor = (type(room) ~= "string" or room == "") and depth % 2 == 0
    
    local function available(p)
      if #sites >= limit then
        return false
      end
      for _, site in ipairs(sites) do
        if distance(p, site.p) < 3 then
          return false
        end
      end
      return true
    end
    
    for _, p in ipairs(candidates) do
      if candleFloor and p < 8 and (0 < p % 8 and at(p - 1) == "1" or p % 8 < 7 and at(p + 1) == "1") and (0 < p % 8 and at(p + 7) == "0" or p % 8 < 7 and at(p + 9) == "0") and available(p) then
        add(p, "chandelier")
        break
      end
    end
    for _, p in ipairs(candidates) do
      if available(p) then
        local candle = 0 < p % 8 and at(p - 1) == "1" and p % 8 < 7 and at(p + 1) == "1" and "wallCandle" or "votiveCandle"
        add(p, candleFloor and candle or "wallTorch")
      end
    end
    if room == "arena" then
      do
        local n = 0
        for _, p in ipairs({
          34,
          13,
          36
        }) do
          if cells[p + 1].rail and limit > n then
            add(p, "wallTorch")
            n = n + 1
          end
        end
      end
    end
  end
  local flames, wicks = {}, {}
  local radii = {
    chandelier = 131,
    votiveCandle = 85,
    wallCandle = 99,
    wallTorch = 100
  }
  for _, site in ipairs(sites) do
    local p, id = site.p, site.id
    local tile = cells[p + 1]
    local top = p // 8 * 72 - (sanctum and 10 or tile.kind == "empty" and 24 or tile.rail and 25 or 0)
    local y = top + (sanctum and 56 or tile.kind == "empty" and 65 or 75)
    local x = (p % 8 + 0.5) * 72 + (id == "wallCandle" and sanctum and face(p) * 48 or 0)
    if id == "wallCandle" and sanctum then
      wicks[#wicks + 1] = {
        p = p,
        x = x,
        y = top + 29
      }
    end
    flames[#flames + 1] = {
      x = x,
      y = y,
      r = radii[id],
      torch = not sanctum and tile.kind ~= "empty"
    }
  end
  for i, t in ipairs(cells) do
    local bowl = t.decoration == "courtBrazier"
    if bowl or f.campLit and (t.kind == "campfire" or depth == 0 and t.kind == "down") then
      local p = i - 1
      if t.kind == "campfire" and f.campLit then
        wicks[#wicks + 1] = {
          x = (p % 8 + 0.5) * 72,
          y = (p // 8 + 0.5) * 72
        }
      end
      flames[#flames + 1] = {
        x = (p % 8 + 0.5) * 72,
        y = (p // 8 + 0.5) * 72 + (bowl and 27 or 5),
        r = bowl and 124 or 143,
        torch = bowl
      }
    end
  end
  return {
    flames = flames,
    wicks = wicks,
    sites = sites,
    byCell = byCell,
    mask = mask,
    cells = cells,
    directions = {}
  }
end

local function visible(l, flame, x, y)
  local dx, dy = flame.x - x, flame.y - y
  if flame.torch then
    local count = math.ceil(max(abs(dx), abs(dy)) / 2)
    local limit = min(count, math.ceil(count * 24 / 35))
    for i = 1, limit - 1 do
      local t = i / count
      if Masonry.solidAtGround(l.mask, x + t * dx, y + t * dy) then
        return max(0, min(1, 0.5 + (42 * t - 24) / (14 * t)))
      end
    end
  else
    local count = math.ceil(max(abs(dx), abs(dy)) / 8)
    local source = floor(flame.y / 72) * 8 + floor(flame.x / 72)
    local target = floor(y / 72) * 8 + floor(x / 72)
    for i = 1, count - 1 do
      local p = floor((flame.y - dy * i / count) / 72) * 8 + floor((flame.x - dx * i / count) / 72)
      if p ~= source and p ~= target and l.cells[p + 1] and l.cells[p + 1].kind == "wall" then
        return 0
      end
    end
  end
  return 1
end

local colors = {
  candle = {
    99,
    251,
    167,
    78,
    0.6
  },
  fire = {
    143,
    255,
    153,
    67,
    0.53
  },
  yellow = {
    33,
    255,
    211,
    71,
    0.52
  },
  red = {
    33,
    253,
    77,
    94,
    0.52
  },
  blue = {
    33,
    78,
    154,
    255,
    0.52
  },
  fragment = {
    33,
    92,
    233,
    118,
    0.52
  },
  spring = {
    86,
    83,
    218,
    123,
    0.57
  },
  gate = {
    119,
    134,
    139,
    246,
    0.73
  },
  garnetLight = {
    91,
    176,
    66,
    110,
    0.22
  },
  boneLight = {
    91,
    84,
    132,
    211,
    0.22
  }
}

function L.sanctumReceivers(f, l, springUses)
  local key, lights = {}, {}
  
  local function add(kind, x, y, side)
    lights[#lights + 1] = {
      color = colors[kind],
      x = x,
      y = y,
      side = side
    }
    key[#key + 1] = kind .. x .. "," .. y
  end
  
  for _, w in ipairs(l.wicks) do
    if w.p then
      add("candle", w.x, w.y - 6, true)
    end
  end
  for i, t in ipairs(f.grid) do
    local kind = t.kind == "campfire" and f.campLit and "fire" or t.kind == "soulFragment" and "fragment" or t.type == "yellowSoul" and "yellow" or t.kind == "gem" and (t.color == "yellow" and "yellow" or t.color == "red" and "red" or "blue") or t.kind == "spring" and springUses > (t.usesSpent or 0) and "spring" or t.kind == "up" and f.terminalRoom ~= "arena" and f.gateOpen and "gate"
    if kind == "gate" then
      kind = f.terminalRoom ~= "blood" and Masonry.usesOssuary(f) and "boneLight" or "garnetLight"
    end
    if kind then
      local p = i - 1
      add(kind, (p % 8 + 0.5) * 72, (p // 8 + 0.5) * 72 + (kind == "fire" and 5 or 17))
    end
  end
  return table.concat(key, "/"), lights
end

local function roomKind(f)
  if f.library then
    return "libraryHall"
  end
  local room = f.terminalRoom
  if room == "arena" then
    return f.courtLayout == 2 and "ash" or "oldAsh"
  end
  if room == "mary" or room == "blood" or room == "parlor" then
    return room
  end
  if Masonry.randomSanctum(f) then
    return Masonry.usesOssuary(f) and "ossuary" or "sanctum"
  end
  return f.index >= 10 and "deep" or "dungeon"
end

local function ramp(distance, width)
  local t = max(0, 1 - abs(distance) / width)
  return t * t * (3 - 2 * t)
end

local function rgb(hex)
  local n = tonumber(hex:sub(2), 16)
  return n >> 16, n >> 8 & 255, n & 255
end

local function ambientSampler(kind, catalog)
  local preset = catalog.scene.lighting[kind]
  local cx, cy, radius, color, gain = table.unpack(preset.key)
  local base, slope, rim = 0.14, 0.11, 0.43
  if preset.falloff then
    base, slope, rim = table.unpack(preset.falloff)
  end
  local sr, sg, sb = rgb(preset.shade)
  local kr, kg, kb = rgb(color)
  local windows = preset.windows
  local pane = kind == "libraryHall"
  return function(x, y)
    x, y = x + 1, y + 1
    local edge = max(0, math.sqrt((x - 288) ^ 2 + (y - 288) ^ 2) - 126) / 282
    local key = ramp(math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2), radius) * gain
    local ray = 0
    if windows then
      for _, window in ipairs(windows) do
        local u, v, w, drift, length = table.unpack(window)
        local t = (y - v) / length
        if 0 <= t and t < 1 then
          local distance = abs(x - u - drift * t) - w / 2 - t * 18
          ray = ray + (pane and 0.24 or 0.15) * (1 - t) * ramp(max(0, distance), 4 + 23 * t)
        elseif pane and y < v and y > v - 54 and abs(x - u) < w / 2 then
          ray = ray + 0.28 * ramp(y - v + 26, 30)
        end
      end
    end
    local dark = (base + slope * y / 576 + rim * edge * edge) * (1 - key) * (1 - ray)
    local warm = key * (1 - ray)
    local a = dark + warm + ray
    return floor((sr * dark + kr * warm + 182 * ray) / a + 0.5), floor((sg * dark + kg * warm + 219 * ray) / a + 0.5), floor((sb * dark + kb * warm + 255 * ray) / a + 0.5), floor(a * 255 + 0.5)
  end
end

function L.gateLight(ui, f, raw)
  local sx, sy = f.exit % 8 * 36, (7 - f.exit // 8) * 36
  local rows = {}
  for y = 0, 35 do
    local i = ((sy + y) * 288 + sx) * 4
    rows[y + 1] = raw:sub(i + 1, i + 144)
  end
  local light = table.concat(rows)
  if f.terminalRoom ~= "blood" then
    return light
  end
  local sample = ambientSampler(roomKind(f), ui.data.catalog)
  local strength = ui.data.config.interface.sceneShadow.ambient / 100
  if strength <= 0 then
    return light
  end
  local both = {}
  for p = 0, 1295 do
    local i = p * 4 + 1
    local r, g, b, a = light:byte(i, i + 3)
    local u, v, w, h = sample(2 * (sx + p % 36), 2 * (287 - sy - p // 36))
    h = h * strength * (1 - a / 255)
    local weight = a + h
    
    local function mix(x, y)
      return 0 < weight and floor((x * a + y * h) / weight + 0.5) or 0
    end
    
    both[p + 1] = string.char(mix(r, u), mix(g, v), mix(b, w), floor(weight + 0.5))
  end
  return table.concat(both)
end

function L.sanctumLighting(f, mask, lights, style, sliced, catalog)
  local sample = ambientSampler(roomKind(f), catalog)
  
  local function transmission(light, x, y)
    local dx, dy = x - light.x, y - light.y
    local target = floor(y / 72) * 8 + floor(x / 72)
    if light.side and mask:sub(target + 1, target + 1) == "1" then
      local d = math.sqrt(dx * dx + dy * dy)
      local count = max(1, math.ceil(d / 2))
      local walls = 0
      for i = 0, count - 1 do
        local t = (i + 0.5) / count
        local p = floor((light.y + t * dy) / 72) * 8 + floor((light.x + t * dx) / 72)
        if mask:sub(p + 1, p + 1) == "1" then
          walls = walls + 1
        end
      end
      local v = max(0, 1 - walls * d / (count * 72 * 0.85))
      return v * v * (3 - 2 * v)
    end
    local count = math.ceil(max(abs(dx), abs(dy)) / 8)
    local source = floor(light.y / 72) * 8 + floor(light.x / 72)
    for i = 1, count - 1 do
      local p = floor((light.y + dy * i / count) / 72) * 8 + floor((light.x + dx * i / count) / 72)
      if p ~= source and p ~= target and f.grid[p + 1] and f.grid[p + 1].kind == "wall" then
        return 0
      end
    end
    return 1
  end
  
  local rows, active, dy2 = {}, {}, {}
  for y = 0, 574, 2 do
    if sliced and y % 6 == 0 then
      coroutine.yield()
    end
    local row, n = {}, 0
    if 0 < style.localLight then
      for _, light in ipairs(lights) do
        local dy = (y - light.y) / floor(light.color[1] * 0.74 + 0.5)
        if abs(dy) < 1 then
          n = n + 1
          active[n], dy2[n] = light, dy * dy
        end
      end
    end
    for x = 0, 574, 2 do
      local r, g, b, v = 0, 0, 0, 0
      if 0 < style.ambient then
        r, g, b, v = sample(x, y)
        v = v / 255 * style.ambient / 100
        r, g, b = r * v, g * v, b * v
      end
      if 0 < n then
        local lr, lg, lb, a = 0, 0, 0, 0
        for i = 1, n do
          local light = active[i]
          local c = light.color
          local dx = (x - light.x) / c[1]
          local dd = dx * dx + dy2[i]
          if dd < 1 then
            local d = math.sqrt(dd)
            local core = max(0, 1 - d * 2)
            local alpha = floor((1 - d) ^ 2 * c[5] * transmission(light, x, y) * 255 / 3 + 0.5) * 3 / 255
            lr = lr * (1 - alpha) + min(255, c[2] + core * 20) * alpha
            lg = lg * (1 - alpha) + min(255, c[3] + core * 22) * alpha
            lb = lb * (1 - alpha) + min(255, c[4] + core * 16) * alpha
            a = a * (1 - alpha) + alpha
          end
        end
        local strength = style.localLight / 100
        local old = 1 - a * strength
        r, g, b, v = r * old + lr * strength, g * old + lg * strength, b * old + lb * strength, v * old + a * strength
      end
      local op = 0 < v and 1 / v or 0
      row[x // 2 + 1] = string.char(min(255, floor(r * op + 0.5)), min(255, floor(g * op + 0.5)), min(255, floor(b * op + 0.5)), min(255, floor(v * 255 + 0.5)))
    end
    rows[288 - y // 2] = table.concat(row)
  end
  return table.concat(rows)
end

function L.arenaBloom(ui, texture, wicks)
  local cache = ui.corridorLight or {
    sky = {},
    stamps = {}
  }
  ui.corridorLight = cache
  if cache.arenaBloom then
    return cache.arenaBloom
  end
  local pixels = {}
  for y = 65, 0, -1 do
    for x = 0, 63 do
      local dx, dy = x * 2 - 63, y * 2 - 103
      local light = 0
      if -40 < dy then
        light = 0.29 * max(0, 1 - math.sqrt((dx / 62) ^ 2 + ((dy + 1) / 24) ^ 2)) ^ 2
        pixels[#pixels + 1] = string.char(233, 152, 83, floor(light * 255 + 0.5))
      else
        for _, wick in ipairs(wicks) do
          light = light + 0.44 * max(0, 1 - math.sqrt((dx - wick[1]) ^ 2 + (dy - wick[2] + 3) ^ 2) / 23) ^ 2
        end
        pixels[#pixels + 1] = string.char(255, 180, 78, floor(light * 255 + 0.5))
      end
    end
  end
  cache.arenaBloom = texture(64, 66, table.concat(pixels))
  return cache.arenaBloom
end

function L.arena(ui, f, makeTexture)
  L.sky(ui, f, makeTexture, "FieldLight", "ash")
end

function L.decoration(ui, t, f, p, x, y, k, beat, portraitKey)
  local id = t.decoration
  if id ~= "courtMourner" and id ~= "courtBrazier" then
    return false
  end
  local key = portraitKey or "CourtProp" .. p
  local art
  if id == "courtBrazier" and not ui.data.config.loot.sprites[id] then
    art = ui.bank:lookup("image", "courtBrazierLoop")
    ui:flipbook(key, art, 24, 1, 2000, x, y - 64 * k, 72 * k, 136 * k, false, p % 8 * 3 + p // 8 * 7)
  else
    art = ui.bank:lookup("image", "loot-" .. id)
    ui:frame(key, art, 0, 0, art.w, art.h, x, y, 72 * k, 72 * k, id == "courtMourner" and p % 8 >= 4)
    local cache = ui.corridorLight
    local candle = cache and cache.cells == f.grid and cache.byCell[p + 8]
    local light = ui.data.config.interface.sceneShadow.localLight
    if id == "courtMourner" and candle and candle.id == "votiveCandle" and 0 < light then
      do
        local glow = ui:sourceTexture("BSTower/art/scene-fx/court-votive")
        local name = key .. "Reflection"
        
        local function reflect(ms)
          local i = (floor(ms * 0.012) + candle.p * 7) % 24
          ui:image(name, glow, x, y, 72 * k, 72 * k, i * 72, 0, 72, 72, p % 8 >= 4)
          ui.nodes[name].graphic.color = CS.UnityEngine.Color(1, 1, 1, min(1, light / 100))
        end
        
        reflect(ui.clock or 0)
        ui.animations[#ui.animations + 1] = reflect
      end
    end
  end
  if beat and beat.id == "courtStatue" and beat.seat == p then
    require("UIBSTower/Endgame").statueDust(ui, beat, key, art, x, y, k)
  end
  if not portraitKey and id == "courtBrazier" and f.terminalRoom == "arena" then
    ui:courtFireReflection(key .. "Page1", p, false)
  end
  return true
end

function L.direction(l, x, y, light)
  if light == 0 or #l.flames == 0 then
    return 0.76, 0.56
  end
  local key = 0 <= x and x < 576 and 0 <= y and y < 576 and floor(y / 72) * 8 + floor(x / 72)
  local old = key and l.directions[key]
  if old and old.x == x and old.y == y and old.light == light then
    return old.dx, old.dy
  end
  local dx, dy, w = 0.76, 0.56, 1
  for _, f in ipairs(l.flames) do
    local vx, vy = x - f.x, y - f.y
    local d = math.sqrt(vx * vx + (vy / 0.84) ^ 2)
    if 1 <= d and d < f.r then
      local influence = 5 * (light / 100) * visible(l, f, x, y) * (1 - d / f.r) ^ 2
      local len = max(16, math.sqrt(vx * vx + vy * vy))
      dx = dx + influence * vx / len
      dy = dy + influence * vy / len
      w = w + influence
    end
  end
  dx, dy = dx / w, dy / w
  if key then
    l.directions[key] = {
      x = x,
      y = y,
      light = light,
      dx = dx,
      dy = dy
    }
  end
  return dx, dy
end

local U = CS.UnityEngine
local lampRows = {
  chandelier = 0,
  votiveCandle = 1,
  wallCandle = 2
}
local wickPoints = {
  chandelier = {
    {17, 43},
    {55, 43},
    {36, 50}
  },
  votiveCandle = {
    {36, 36}
  },
  wallCandle = {
    {36, 29}
  }
}
colors.chandelier = {
  131,
  255,
  173,
  76,
  0.71
}
colors.votiveCandle = {
  85,
  251,
  167,
  78,
  0.53
}
colors.wallCandle = colors.candle
colors.wallTorch = {
  100,
  246,
  146,
  61,
  0.8
}
colors.brazier = {
  124,
  255,
  156,
  71,
  0.74
}

local function releaseStamps(cache)
  for _, v in pairs(cache.stamps) do
    U.Object.Destroy(v.tex)
  end
  cache.stamps = {}
end

function L.finishWarm(cache, ui)
  if not cache then
    return
  end
  if not ui then
    releaseStamps(cache)
    return
  end
  local live = ui.corridorLight
  releaseStamps(live)
  live.stamps, live.mask, live.index = cache.stamps, cache.mask, cache.index
  cache.stamps = {}
end

local function stairwellMask()
  local pixels = {}
  local clear = string.char(0, 0, 0, 0)
  for i = 1, 5184 do
    pixels[i] = clear
  end
  
  local function rect(x, y, w, h, alpha, lip)
    local cr, cg, cb = 14, 14, 26
    if lip then
      cr, cg, cb = 224, 207, 192
    end
    for row = y, y + h - 1 do
      for col = x, x + w - 1 do
        local i = (71 - row) * 72 + col + 1
        local r, g, b, a = pixels[i]:byte(1, 4)
        local keep = a / 255 * (1 - alpha)
        local opacity = alpha + keep
        
        local function blend(c, old)
          return floor((c * alpha + old * keep) / opacity + 0.5)
        end
        
        pixels[i] = string.char(blend(cr, r), blend(cg, g), blend(cb, b), floor(opacity * 255 + 0.5))
      end
    end
  end
  
  for step = 0, 5 do
    local x, y, d = 9 + step * 9, 40 - step * 6, (5 - step) / 5
    rect(x, 9, 9, y - 9, 0.45 + 0.45 * d)
    rect(x, y, 9, 61 - y, 0.28 + 0.48 * d)
    rect(x + 6, y + 1, 3, 60 - y, 0.3 + 0.32 * d)
    rect(x, y + 2, 6, 2, 0.16 + 0.18 * d)
    local glint = 0.04 + 0.27 * (1 - d)
    rect(x + 1, y + 1, 4, 1, glint, true)
    rect(x, y + 2, 1, floor((59 - y) * 0.5 + 0.5), glint, true)
  end
  return table.concat(pixels)
end

function L.stairwell(ui, texture, x, y, side)
  if not ui.stairwellMask then
    ui.stairwellMask = texture(72, 72, stairwellMask())
  end
  ui:image("ReturnStairShade", ui.stairwellMask, x, y, side, side)
end

function L.release(ui)
  if ui.stairwellMask then
    U.Object.Destroy(ui.stairwellMask)
    ui.stairwellMask = nil
  end
  local cache = ui.corridorLight
  if not cache then
    return
  end
  releaseStamps(cache)
  for _, t in pairs(cache.sky) do
    U.Object.Destroy(t)
  end
  if cache.arenaBloom then
    U.Object.Destroy(cache.arenaBloom)
  end
  if cache.bloom then
    U.Object.Destroy(cache.bloom)
  end
  if cache.cellarBloom then
    U.Object.Destroy(cache.cellarBloom)
  end
  ui.corridorLight = nil
end

local function sky(kind, catalog, sliced)
  local sample = ambientSampler(kind, catalog)
  local rows = {}
  for y = 0, 574, 2 do
    local row = {}
    for x = 0, 574, 2 do
      row[x // 2 + 1] = string.char(sample(x, y))
    end
    rows[288 - y // 2] = table.concat(row)
    if sliced and y % 8 == 6 then
      coroutine.yield()
    end
  end
  return table.concat(rows)
end

function L.skyTexture(ui, texture, kind, sliced)
  local cache = ui.corridorLight or {
    sky = {},
    stamps = {}
  }
  ui.corridorLight = cache
  if not cache.sky[kind] then
    cache.sky[kind] = texture(288, 288, sky(kind, ui.data.catalog, sliced))
  end
  return cache.sky[kind]
end

function L.sky(ui, f, texture, id, kind)
  local style = ui.data.config.interface.sceneShadow
  if style.ambient <= 0 then
    return
  end
  local a = ui.layout
  kind = kind or roomKind(f)
  ui:image(id, L.skyTexture(ui, texture, kind), a.x, a.y, a.size, a.size)
  ui.nodes[id].graphic.color = U.Color(1, 1, 1, style.ambient / 100)
end

local function lightStamp(l, kind, sx, sy, mounted, texture, emitter, sliced)
  local c = colors[kind]
  emitter = emitter or sy
  if not mounted then
    sy = emitter
  end
  local r = c[1]
  local ry = floor(r * 0.74 + 0.5)
  local x0, y0 = max(0, (sx - r) // 2) * 2, max(0, (emitter - ry) // 2) * 2
  local x1, y1 = min(576, math.ceil((sx + r) / 2) * 2), min(576, math.ceil((emitter + ry) / 2) * 2)
  local body, pitch
  if mounted then
    body, pitch = Masonry.bodyMask(l.mask)
  end
  local source = sy // 72 * 8 + sx // 72
  
  local function vis(x, y, h)
    if mounted and h == 24 then
      return 1
    end
    local dx, dy = sx - x, sy - y
    local count = math.ceil(max(abs(dx), abs(dy)) / (mounted and 2 or 8))
    if mounted then
      local limit = min(count, math.ceil(count * (24 - h) / (35 - h)))
      for i = 1, limit - 1 do
        local t = i / count
        if Masonry.solidAtGround(l.mask, x + t * dx, y + t * dy) then
          return max(0, min(1, 0.5 + (h + (42 - h) * t - 24) / (14 * t)))
        end
      end
    else
      local target = y // 72 * 8 + x // 72
      for i = 1, count - 1 do
        local p = floor((sy - dy * i / count) / 72) * 8 + floor((sx - dx * i / count) / 72)
        if p ~= target and p ~= source and l.cells[p + 1] and l.cells[p + 1].kind == "wall" then
          return 0
        end
      end
    end
    return 1
  end
  
  local rows = {}
  for y = y1 - 2, y0, -2 do
    local row = {}
    for x = x0, x1 - 2, 2 do
      local depth = mounted and body[(y + 1) * pitch + x + 1]
      local h = depth and 25 - depth or 0
      local dist = ((x - sx) / r) ^ 2 + ((y - emitter) / ry) ^ 2
      local rgba = "\000\000\000\000"
      if dist < 1 then
        local d = math.sqrt(dist)
        local visible = mounted and vis(x + 0.5, y + h + 1, h) or vis(x, y, h)
        if kind == "brazier" then
          local length = math.sqrt((sx - x) ^ 2 + (sy - y - h) ^ 2 + (42 - h) ^ 2)
          visible = visible * (depth and max(0, (1 < depth and sy - y - h or 42 - h) / length) or 0.9)
        end
        local core = max(0, 1 - 2 * d)
        rgba = string.char(min(255, floor(c[2] + core * 20 + 0.5)), min(255, floor(c[3] + core * 22 + 0.5)), min(255, floor(c[4] + core * 16 + 0.5)), floor((1 - d) ^ 2 * c[5] * visible * 85 + 0.5) * 3)
      end
      row[#row + 1] = rgba
    end
    rows[#rows + 1] = table.concat(row)
    if sliced and #rows % 6 == 0 then
      coroutine.yield()
    end
  end
  return {
    tex = texture((x1 - x0) // 2, (y1 - y0) // 2, table.concat(rows)),
    x = x0,
    y = y0,
    w = x1 - x0,
    h = y1 - y0
  }
end

local function wick(ui, cache, texture, id, x, y, r, amount)
  if amount <= 0 then
    return
  end
  if not cache.bloom then
    local pixels = {}
    for j = -16, 16 do
      for i = -16, 16 do
        local t = max(0, 1 - math.sqrt(i * i + j * j) / 16)
        pixels[#pixels + 1] = string.char(255, 161, 61, floor(t * t * 118 + 0.5))
      end
    end
    cache.bloom = texture(33, 33, table.concat(pixels))
  end
  local a = ui.layout
  local k = a.size / 576
  ui:image(id, cache.bloom, a.x + (x - r) * k, a.y + (y - r) * k, 2 * r * k, 2 * r * k)
  ui.nodes[id].graphic.color = U.Color(1, 1, 1, amount / 100)
end

local tau = math.pi * 2

local function rand(i)
  return math.sin(i * 45.28 + 3.17) * 13941.91 % 1
end

local function smooth(x)
  x = math.min(1, math.max(0, x))
  return x * x * (3 - 2 * x)
end

function L.candleEmbers(screen, prefix, seat, wicks, air)
  local sparks = {}
  if not air then
    return function()
    end
  end
  for j, wick in ipairs(wicks) do
    local x, y = seat[1] + wick[1], seat[2] + wick[2]
    for n = 0, 10, 7 do
      local id = prefix .. "_" .. j .. "_" .. n
      local scale = rand(x + 5 * y) < 0.72 and 1 or n == 7 and 2 or 1
      local angle = rand(735 + n) * tau
      sparks[#sparks + 1] = {
        id = id,
        x = x,
        y = y,
        scale = scale,
        angle = angle,
        offset = math.sin(angle),
        phase = rand(x + y) + (n + rand(410 + n) * 0.68) / 11,
        flights = n == 0 and 1 or 2,
        dir = rand(x * 3 + y) > 0.5 and 1 or -1,
        reach = 22 + rand(510 + n) * 76,
        height = 24 + rand(570 + n) * 65,
        curl = 2 + rand(670 + n) * 6
      }
    end
  end
  local l = screen.layout
  local k = l.size / 576
  for _, s in ipairs(sparks) do
    s.pages = {}
    for page in ipairs(air.pages) do
      local name = s.id .. "Page" .. page
      screen:node(name, "RawImage", 0, 0, 0, 0)
      s.pages[page] = screen.nodes[name]
    end
  end
  return function(phase)
    for _, s in ipairs(sparks) do
      local u = (phase * s.flights + s.phase) % 1
      local wave = math.sin(u * tau * 1.3 + s.angle) - s.offset
      local px = math.floor(s.x + s.dir * (s.reach * u ^ 1.42 + s.curl * u * wave) * 0.22 + 0.5)
      local py = math.floor(s.y - 4 - (s.height * u * (1.45 - 0.45 * u) - wave * u * 2) * 0.42 + 0.5)
      local cols = air.w // 96
      local frame = math.ceil(math.floor(24 * u) * cols * (air.h // 288) / 24)
      screen:frame(s.id, air, frame % cols * 96 + 46, frame // cols * 288 + 39, 4, 5, l.x + (px - 2) * k, l.y + (py - 2) * k, 4 * s.scale * k, 5 * s.scale * k)
      local alpha = 0.82 * smooth(u / 0.09) * smooth((0.93 - u) / 0.23) * (0.83 + 0.17 * math.sin(u * tau * 3 + s.angle))
      local sx = frame % cols * 96 + 46
      local sy = frame // cols * 288 + 39
      for page, node in ipairs(s.pages) do
        local p = air.pages[page]
        local visible = 0 < alpha and sx + 4 > p[1] and sx < p[1] + p[3] and sy + 5 > p[2] and sy < p[2] + p[4]
        if node.go.activeSelf ~= visible then
          node.go:SetActive(visible)
        end
        if visible then
          node.graphic.color = U.Color(1, 1, 1, alpha)
        end
      end
    end
  end
end

local lampContact = {
  chandelier = 3,
  wallCandle = 56,
  votiveCandle = 65
}

local function fixtureSprite(ui, texture, cache, id, kind, left, top, phase)
  local style = ui.data.config.interface.sceneShadow
  local a = ui.layout
  local k = a.size / 576
  local sheet = ui.bank:lookup("image", "dungeonFixtureLoop")
  if sheet then
    local row = lampRows[kind]
    local contact = lampContact[kind]
    local r = kind == "chandelier" and 4 or 10
    ui:box(id .. "Shade", a.x + (left + 38 - r) * k, a.y + (top + contact - 2) * k, r * 2 * k, 4 * k, U.Color(0.075, 0.059, 0.125, style.strength / 160))
    local last
    
    local function paint(ms)
      local frame = (floor(ms * 0.012) + phase) % 24
      if frame == last then
        return
      end
      last = frame
      ui:frame(id, sheet, frame * 72, row * 72, 72, 72, a.x + left * k, a.y + top * k, 72 * k, 72 * k)
    end
    
    ui.animations[#ui.animations + 1] = paint
    paint(ui.clock or 0)
    for n, pt in ipairs(wickPoints[kind]) do
      wick(ui, cache, texture, id .. "Glow" .. n, left + pt[1], top + pt[2] - 6, 30, style.fireBloom)
    end
  end
end

local function cellarFixture(ui, texture, p, phase, fixture)
  local kind, dx, dy = table.unpack(fixture)
  local left = p % 8 * 72 + dx - 36
  local top = p // 8 * 72 + dy - lampContact[kind]
  local id = "CellarLamp" .. p
  local a = ui.layout
  local k = a.size / 576
  local cache = ui.corridorLight or {
    sky = {},
    stamps = {}
  }
  ui.corridorLight = cache
  local light = ui.data.config.interface.sceneShadow.localLight
  local points = wickPoints[kind]
  if 0 < light then
    local x, y = left + points[1][1], top + points[1][2] - 6
    local key = id .. "/" .. x .. "/" .. y
    local v = cache.stamps[key]
    if not v then
      v = lightStamp({
        cells = {}
      }, kind, x, y, false, texture, y)
      cache.stamps[key] = v
    end
    ui:image(id .. "Light", v.tex, a.x + v.x * k, a.y + v.y * k, v.w * k, v.h * k)
    ui.nodes[id .. "Light"].graphic.color = U.Color(1, 1, 1, light / 100)
  end
  fixtureSprite(ui, texture, cache, id, kind, left, top, phase)
  local embers = L.candleEmbers(ui, id .. "Spark", {left, top}, points, ui.bank:lookup("sheet", "sanctum-air"))
  
  local function play(ms)
    embers((ms / 2000 + phase / 24) % 1)
  end
  
  play(ui.clock or 0)
  ui.animations[#ui.animations + 1] = play
end

function L.fixturePortrait(ui, id, fixture, x, y, k)
  local sheet = ui.bank:lookup("image", "dungeonFixtureLoop")
  if not sheet then
    return
  end
  local kind, dx, dy = table.unpack(fixture)
  ui:frame(id, sheet, 0, lampRows[kind] * 72, 72, 72, x + (dx - 36) * k, y + (dy - lampContact[kind]) * k, 72 * k, 72 * k)
end

function L.cellarDetail(ui, texture, atlas, p, i)
  local profile = ui.data.catalog.scene.lighting.wineCellar
  local tile = profile.tiles["tile" .. i]
  if not tile then
    return
  end
  local a = ui.layout
  local k = a.size / 576
  local x, y = a.x + p % 8 * 72 * k, a.y + p // 8 * 72 * k
  local m = profile.motion
  local phase = p * 67 % 239
  if tile.fixture then
    return cellarFixture(ui, texture, p, phase, tile.fixture)
  end
  if atlas and (tile.strip or tile.flames or tile.bubbles) then
    local function loop(id, dx, dy, w, h, top, columns, period, offset)
      local last
      
      local function paint(ms)
        local frame = (floor(ms * m.frames / period) + phase + offset) % m.frames
        if frame == last then
          return
        end
        local sx, sy = frame % columns * w, top + frame // columns * h
        if last then
          ui.nodes[id].graphic.uvRect = U.Rect(sx / atlas.width, 1 - (sy + h) / atlas.height, w / atlas.width, h / atlas.height)
        else
          ui:image(id, atlas, x + dx * k, y + dy * k, w * k, h * k, sx, sy, w, h)
        end
        last = frame
      end
      
      ui.animations[#ui.animations + 1] = paint
      paint(ui.clock or 0)
    end
    
    local strip = tile.strip
    if strip then
      loop("CellarStrip" .. p, strip.x, strip.y, strip.size, strip.size, strip.top, strip.columns, strip.period, 0)
    end
    for j, point in ipairs(tile.flames or tile.bubbles or {}) do
      local row = tile.bubbles and 1 + (j - 1) % 2 or 0
      loop("CellarDetail" .. p .. "_" .. j, point[1] - m.anchor[1], point[2] - m.anchor[2], m.width, m.height, m.top + m.height * row, m.frames, m.period[row + 1], (j - 1) * 7)
    end
  end
  local strength = ui.data.config.interface.sceneShadow.fireBloom / 100
  if not tile.light or strength <= 0 then
    return
  end
  local cache = ui.corridorLight or {
    sky = {},
    stamps = {}
  }
  ui.corridorLight = cache
  if not cache.cellarBloom then
    local bytes = {}
    for v = -32, 32 do
      for u = -32, 32 do
        local alpha = 170 * max(0, 1 - math.sqrt(v * v + u * u) / 32) ^ 3
        bytes[#bytes + 1] = string.char(255, 255, 255, floor(alpha + 0.5))
      end
    end
    cache.cellarBloom = texture(65, 65, table.concat(bytes))
  end
  local dx, dy, r, color = table.unpack(tile.light)
  local cr, cg, cb = rgb(color)
  local id = "CellarLight" .. p
  ui:image(id, cache.cellarBloom, x + (dx - r) * k, y + (dy - r) * k, 2 * r * k, 2 * r * k)
  
  local function shimmer(ms)
    local alpha = 0.84 + 0.09 * math.sin(ms * 0.004 + p) + 0.07 * math.sin(ms * 0.009 + p * 3)
    ui.nodes[id].graphic.color = U.Color(cr / 255, cg / 255, cb / 255, strength * alpha)
  end
  
  shimmer(ui.clock or 0)
  ui.animations[#ui.animations + 1] = shimmer
end

function L.wallGlow(ui, texture, id, x, y)
  ui.corridorLight = ui.corridorLight or {
    sky = {},
    stamps = {}
  }
  wick(ui, ui.corridorLight, texture, id, x, y - 6, 30, ui.data.config.interface.sceneShadow.fireBloom)
end

function L.corridor(ui, f, texture, prepare)
  local style = ui.data.config.interface.sceneShadow
  local a = ui.layout
  local k = a.size / 576
  local cache = ui.corridorLight or {
    sky = {},
    stamps = {}
  }
  ui.corridorLight = cache
  if prepare then
    if style.ambient > 0 then
      L.skyTexture(ui, texture, roomKind(f), true)
    end
  else
    L.sky(ui, f, texture, "CorridorSky")
  end
  local l = L.new(f, style)
  cache.cells, cache.byCell = f.grid, l.byCell
  if cache.mask ~= l.mask or cache.index ~= f.index then
    releaseStamps(cache)
    cache.mask = l.mask
    cache.index = f.index
  end
  
  local function stamp(p, kind, x, y, mounted, emitter)
    if style.localLight <= 0 then
      return
    end
    local key = kind .. p .. "/" .. y
    local v = cache.stamps[key]
    if not v then
      v = lightStamp(l, kind, x, y, mounted, texture, emitter, prepare)
      cache.stamps[key] = v
    end
    if prepare then
      return
    end
    local id = "LampLight" .. p
    ui:image(id, v.tex, a.x + v.x * k, a.y + v.y * k, v.w * k, v.h * k)
    ui.nodes[id].graphic.color = U.Color(1, 1, 1, style.localLight / 100)
  end
  
  for i, site in ipairs(l.sites) do
    local flame = l.flames[i]
    local top = flame.y - (flame.torch and 75 or 65)
    local emitter = top + ({
      wallTorch = 14,
      wallCandle = 23,
      votiveCandle = 30,
      chandelier = 39
    })[site.id]
    stamp(site.p, site.id, flame.x, flame.y, flame.torch, emitter)
  end
  for i, t in ipairs(f.grid) do
    local p = i - 1
    local kind = (t.kind == "campfire" or t.kind == "down" and f.index == 0) and f.campLit and "fire" or t.decoration == "courtBrazier" and "brazier" or t.kind == "soulFragment" and "fragment" or t.type == "yellowSoul" and "yellow" or t.kind == "gem" and (t.color == "yellow" and "yellow" or t.color == "red" and "red" or "blue") or t.kind == "spring" and (t.usesSpent or 0) < ui.data.config.depth.springUses and "spring" or t.kind == "up" and f.terminalRoom ~= "arena" and f.gateOpen and "gate"
    if kind then
      stamp(p, kind, (p % 8 + 0.5) * 72, (p // 8 + 0.5) * 72 + (kind == "fire" and 5 or kind == "brazier" and 27 or 17), kind == "brazier", kind == "brazier" and p // 8 * 72 + 10 or nil)
    end
  end
  if prepare then
    return l
  end
  for _, site in ipairs(l.sites) do
    local p, kind = site.p, site.id
    local tile = f.grid[p + 1]
    local top = p // 8 * 72 - (tile.kind == "empty" and 24 or tile.rail and 25 or 0)
    local left = p % 8 * 72
    local id = "CorridorLamp" .. p
    if kind == "wallTorch" then
      local sheet = ui.bank:lookup("image", "wallTorchLoop")
      if sheet then
        local w, h = sheet.w / 6, sheet.h / 4
        ui:flipbook(id, sheet, 6, 4, 2000, a.x + (left + 36 - w / 2) * k, a.y + (top - 38) * k, w * k, h * k, false, p * 7)
        wick(ui, cache, texture, id .. "Glow", left + 36, top + 14, 37, style.fireBloom)
      end
    else
      fixtureSprite(ui, texture, cache, id, kind, left, top, p * 7)
    end
  end
  return l
end

return L
