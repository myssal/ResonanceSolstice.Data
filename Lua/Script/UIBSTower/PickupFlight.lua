local Flight = {}
local U = CS.UnityEngine
local floor, ceil, cos, sin, min, max = math.floor, math.ceil, math.cos, math.sin, math.min, math.max

local function unit(v)
  return min(1, max(0, v))
end

local function round(v)
  return floor(v + 0.5)
end

local function smooth(v)
  return v * v * (3 - 2 * v)
end

local function rand(n)
  local v = sin(n * 73.23 + 1.7) * 43152.456
  return v - floor(v)
end

local colors = {
  fire = {
    14764861,
    16751427,
    16773548
  },
  ice = {
    4558759,
    8973055,
    15007743
  },
  lightning = {
    14658856,
    16767561,
    16774837
  },
  light = {
    14644132,
    16755150,
    16771829
  },
  dark = {
    7551378,
    12940492,
    16438260
  },
  tonic = {
    2141555,
    6415770,
    13959138
  },
  bag = {
    16139092,
    16750737,
    16774108
  },
  gold = {
    12419920,
    15910539,
    16773317
  },
  blood = {
    11223129,
    16028053,
    16769487
  },
  blue = {
    3577774,
    10152156,
    15728628
  }
}

local function glintTexture(ui, id)
  local textures = ui.pickupGlints
  if not textures then
    textures = {}
    ui.pickupGlints = textures
  end
  local tex = textures[id]
  if not tex then
    tex = U.Texture2D(64, 64, U.TextureFormat.RGBA32, false)
    tex.filterMode = U.FilterMode.Point
    tex.wrapMode = U.TextureWrapMode.Clamp
    textures[id] = tex
  end
  return tex
end

function Flight.release(ui)
  for _, tex in pairs(ui.pickupGlints or {}) do
    U.Object.Destroy(tex)
  end
  ui.pickupGlints = nil
end

local function tint(c, a)
  return U.Color((c >> 16) / 255, (c >> 8 & 255) / 255, (c & 255) / 255, a or 1)
end

local star = {}
for i, c in ipairs({
  9924676,
  14464618,
  16771233,
  16775385,
  16777215
}) do
  star[i] = string.char(c >> 16, c >> 8 & 255, c & 255, 255)
end
local diamonds = {
  {
    12,
    -12,
    0.08,
    0.58,
    9
  },
  {
    -13,
    10,
    0.28,
    0.49,
    5
  },
  {
    14,
    14,
    0.49,
    0.33,
    3
  }
}

local function glint(tex, t)
  local rows = {}
  
  local function span(x, y, w, c)
    local i = 32 - y
    local row = rows[i] or string.rep("\000", 256)
    local p = (x + 32) * 4
    rows[i] = row:sub(1, p) .. string.rep(star[c], w) .. row:sub(p + 4 * w + 1)
  end
  
  if 0 < t and t < 0.38 then
    local u = t / 0.38
    local r = 25 - 12 * smooth(u)
    for i = 0, 4 do
      local a = i * 6.283 / 5 + 0.3
      local x, y = floor(cos(a) * (r + 2)), floor(sin(a) * (r + 2))
      local tx, ty = floor(cos(a) * r), floor(sin(a) * r)
      local dx, dy = math.abs(tx - x), -math.abs(ty - y)
      local sx, sy = x < tx and 1 or -1, y < ty and 1 or -1
      local e = dx + dy
      while x ~= tx or y ~= ty do
        span(x, y, 1, u < 0.5 and 1 or 2)
        local twice = 2 * e
        if dy <= twice then
          e = e + dy
          x = x + sx
        end
        if dx >= twice then
          e = e + dx
          y = y + sy
        end
      end
      span(tx, ty, 1, 3)
    end
  end
  for _, d in ipairs(diamonds) do
    local x, y = d[1], d[2]
    local u = (t - d[3]) / d[4]
    if 0 <= u and u < 1 then
      local r = round(d[5] * (u < 0.23 and smooth(u / 0.23) or (1 - (u - 0.23) / 0.77) ^ 1.7))
      if 0 < r then
        local points = {
          {
            -r,
            0
          },
          {-2, -1},
          {
            0,
            -r - 2
          },
          {2, -1},
          {r, 0},
          {1, 2},
          {
            0,
            r + 2
          },
          {-1, 2}
        }
        for j = -r - 2, r + 1 do
          local cy, left, right = j + 0.5, 100, -100
          for i, b in ipairs(points) do
            local a = points[i - 1] or points[8]
            if cy < a[2] ~= (cy < b[2]) then
              local cut = ceil(a[1] + (b[1] - a[1]) * (cy - a[2]) / (b[2] - a[2]) - 0.5)
              left, right = min(left, cut), max(right, cut)
            end
          end
          if left < right then
            span(x + left, y + j, right - left, 2)
          end
        end
        span(x - r + 1, y, r * 2 - 1, 3)
        for j = -r - 1, r + 1 do
          span(x, y + j, 1, 3)
        end
        for j = -1, 1 do
          span(x - 1, y + j, 3, 4)
        end
        span(x, y, 1, 5)
      end
    end
  end
  for i = 0, 8 do
    local u = (t - 0.22 - i * 0.024) / (0.48 + i % 3 * 0.08)
    if 0 <= u and u < 1 then
      local a, r = i * 2.399, 16 + 7 * u
      local x, y = round(cos(a) * r), round(sin(a) * r - 4 * u)
      span(x, y, 1, 0.65 < u and 1 or 3)
      if i % 3 == 0 and u < 0.3 then
        span(x, y - 1, 1, 4)
      end
    end
  end
  local clear = string.rep("\000", 256)
  for i = 1, 64 do
    if not rows[i] then
      rows[i] = clear
    end
  end
  tex:LoadRawTextureData(table.concat(rows))
  tex:Apply(false, false)
end

function Flight.hero(s)
  local m = s.movement
  local a = m and m.result.from or s.world.state.pos
  local b = m and m.result.p or a
  local t = m and m.fraction or 0
  if m and s.screen.fixedOrder then
    local heroes = s.data.config.heroes
    t = min(m.accepted and 1 or 0.9999, (m.elapsed + U.Time.unscaledDeltaTime) * 1000 / heroes[heroes.active].walkStepMs)
  end
  return (a % 8 + (b % 8 - a % 8) * t) * 72 + 36, (floor(a / 8) + (floor(b / 8) - floor(a / 8)) * t) * 72 + 36
end

local function lift(v, age, duration, dx, dy, c, rect)
  local list = v.motes
  if not list then
    list = {}
    v.motes = list
  end
  for i = #list, 16 do
    local f = i / 17
    local born = duration * 0.32 * (1 - (1 - f) ^ 0.3333333333333333)
    if age < born then
      break
    end
    local prev = v.prev or 0
    local t = age == prev and 1 or unit((born - prev) / (age - prev))
    local side, seed = i % 2 == 1 and 1 or -1, i * 7
    list[i + 1] = {
      born = born,
      x = ((v.dx or 0) * (1 - t) + dx * t) * f + side * (1 + rand(seed + 2) * 5),
      y = ((v.dy or 0) * (1 - t) + dy * t) * f + 10,
      drift = side * (2 + rand(seed + 3) * 5),
      life = (0.75 + 0.45 * rand(seed + 4)) * min(230, duration * 0.2),
      spark = i % 4 == 0
    }
  end
  v.prev, v.dx, v.dy = age, dx, dy
  for i = #list, 1, -1 do
    local m = list[i]
    local u = (age - m.born) / m.life
    if u < 1 then
      local x, y = round(v.ox + m.x + m.drift * u), round(v.oy + m.y + 6 * u * u)
      local side = u < 0.42 and 3 or u < 0.76 and 2 or 1
      local color = c[u < 0.58 and 2 or 1]
      rect(x, y, side, side + (u < 0.32 and 2 or 0), color)
      if m.spark and u < 0.56 then
        rect(x - 2, y + 1, 6, 1, color)
        rect(x + 1, y, 1, 2, c[3])
      end
    end
  end
end

function Flight.button(ui)
  local originals = {}
  
  local function pulse(ms)
    if not ui.bagPulse then
      return
    end
    local boost = 1 + 0.9 * unit(1 - (ms - ui.bagPulse) / 280)
    for _, name in ipairs({
      "Frame",
      "Highlight",
      "Rim",
      "",
      "Label"
    }) do
      local node = ui.nodes["inv.bag" .. name]
      if node and node.used then
        local c = originals[name] or node.graphic.color
        originals[name] = c
        node.graphic.color = U.Color(min(1, (c.r or c[1]) * boost), min(1, (c.g or c[2]) * boost), min(1, (c.b or c[3]) * boost), c.a or c[4])
      end
    end
    if boost <= 1 then
      ui.bagPulse = nil
    end
  end
  
  ui.animations[#ui.animations + 1] = pulse
  pulse(ui.clock or 0)
end

function Flight.start(ui, s, v, id, icon)
  if s.params and s.params.reducedMotion then
    return
  end
  local l, cfg = ui.layout, ui.data.config
  local k, duration, hold = l.size / 576, cfg.interface.orbs.pickupFlightMs, cfg.pickupFx.orbBling
  local tonic = v.flight == "bag" and (v.supplyId == "tonic" or v.supplyId == "largeTonic")
  local c = colors[tonic and "tonic" or v.flight]
  local anchor = not v.target and ui.pickupKeyTargets and ui.pickupKeyTargets[v.flight]
  local gx, gy, finish
  if anchor then
    gx, gy, finish = anchor.x / k, anchor.y / k, anchor.size / k
  elseif v.flight == "bag" then
    for _, hit in ipairs(ui.hits) do
      if hit.id == "inv.bag" then
        gx, gy, finish = (hit.x + hit.w / 2) / k, (hit.y + hit.h / 2) / k, 20
        break
      end
    end
  end
  if not gx then
    return
  end
  local vw = l.width or 0
  local margin = (l.offsetY or 0) / (l.scale or 1)
  local vh = (l.height or 0) + margin * 2
  local sx = 0 < vw and vw / round(vw / k) or k
  local sy = 0 < vh and vh / round(vh / k) or k
  
  local function screenY(y)
    return y * sy - margin
  end
  
  gy = gy + margin / k
  v.ox, v.oy = l.x / k + v.p % 8 * 72 + 36, (l.y + margin) / k + floor(v.p / 8) * 72 + 36
  local dots = {}
  for i = 1, 27 do
    local key = id .. "Mote" .. i
    ui:node(key, "Image", 0, 0, 0, 0)
    dots[i] = ui.nodes[key]
  end
  local used, visible = 0, #dots
  
  local function rect(x, y, w, h, color, alpha)
    used = used + 1
    local n = dots[used]
    if not n.go.activeSelf then
      n.go:SetActive(true)
    end
    n.rect.anchoredPosition = U.Vector2(x * sx, -screenY(y))
    n.rect.sizeDelta = U.Vector2(w * sx, h * sy)
    n.graphic.color = tint(color, alpha)
  end
  
  local function paint(ms)
    local age = ms - v.start
    if v.turn then
      age = v.turn.age - v.start
    end
    if age < 0 then
      for i = 1, visible do
        dots[i].go:SetActive(false)
      end
      visible = 0
      return
    end
    local u = (age - max(0, min(hold, age - duration * 0.32))) / duration
    if v.turn and v.turn ~= s.playback then
      return
    end
    if v.batch then
      local batch = v.batch
      if v.turn and not batch.rise then
        batch.rise = true
        s.sound:pickup({
          kind = "orb",
          element = batch.element
        }, 1, cfg.interface.interaction.pickupVolume)
      end
      if not batch.departed and 0.45 <= u then
        batch.departed = true
        if u < 1 then
          s.sound:pickup("OrbFlight", 1, cfg.interface.interaction.pickupVolume)
        end
      end
    end
    local hx, hy = Flight.hero(s)
    if 0.45 <= u then
      v.hx, v.hy = v.hx or hx, v.hy or hy
      hx, hy = v.hx, v.hy
    end
    hx, hy = l.x / k + hx, max(v.target and 18 or 24, (l.y + margin) / k + hy - 55)
    local lane = v.lane
    if lane then
      hx, hy = hx + lane.x, max(hy, lane.minY) + lane.y
      v.ox, v.oy = lane.ox, lane.oy + margin / k
      if 0.45 < u then
        u = max(0.45, u - lane.delay / duration)
      end
    end
    local crest = max(18, min(hy, gy) - min(105, 35 + math.abs(gx - hx) * 0.2))
    if lane then
      local rise = min(88, 32 + math.abs(lane.cx - hx + lane.x) * 0.12, max(0, min(hy - lane.y + lane.high, lane.top + margin / k) - lane.fan))
      crest = (hy + gy) * 0.5 - 2 * rise
      if lane.stacked then
        crest = max(crest, min(hy, gy))
      end
    end
    
    local function arc(t)
      local q = smooth(t)
      return hx + (gx - hx) * q, (1 - q) ^ 2 * hy + 2 * (1 - q) * q * crest + q * q * gy
    end
    
    local phase = max(0, (u - 0.45) / 0.55)
    used = 0
    if phase == 0 then
      lift(v, age, duration, hx - v.ox, hy - v.oy, c, rect)
    elseif phase < 1.26 then
      local count = min(38, 18 + round(math.sqrt((gx - hx) ^ 2 + (gy - hy) ^ 2) / 32))
      for i = 0, count - 1 do
        local birth = (i + 0.45 * rand(i + 11)) / count
        local t = (phase - birth) / (0.12 + 0.14 * rand(i + 51))
        if 0 <= t and t < 1 then
          local x, y = arc(birth)
          x = round(x + (rand(i + 81) - 0.5) * (6 + 13 * t))
          y = round(y + (rand(i + 111) - 0.5) * 11 + 6 * t * t)
          local side = t < 0.55 and 3 or 2
          local color, alpha = c[t < 0.68 and 2 or 1], 1 - 0.4 * t
          rect(x, y, side, side, color, alpha)
          if i % 3 == 0 and t < 0.65 then
            rect(x - 2, y + 1, 7, 1, color, alpha)
            rect(x + 1, y - 2, 1, 7, color, alpha)
            rect(x + 1, y, 1, 2, c[3], alpha)
          end
        end
      end
    end
    for i = used + 1, visible do
      dots[i].go:SetActive(false)
    end
    visible = used
    if u < 1 then
      local x, y = arc(phase)
      if u < 0.45 then
        local rise = 1 - (1 - unit(u / 0.32)) ^ 3
        x, y = v.ox + (hx - v.ox) * rise, v.oy + (hy - v.oy) * rise
      end
      local base = v.target and 32 or 48
      local size = round(base + (finish - base) * phase ^ 2)
      if lane then
        size = round(lane.seed + (lane.fan - lane.seed) * (1 - (1 - unit(u / 0.32)) ^ 3) + (finish - lane.fan) * smooth(phase))
      end
      icon("Flight", round(x - size / 2) * sx, screenY(round(y - size / 2)), size * sx, size * sy)
    else
      if v.target then
        if not v.landed then
          v.landed = true
          s.sound:pickup("OrbSeat", lane and 0.78 or 1, cfg.interface.interaction.pickupVolume)
        end
        icon("Flight", (gx - finish / 2) * k, (gy - finish / 2) * k - margin, finish * k)
      else
        icon("Flight")
      end
      if not v.landed and v.flight == "bag" then
        v.landed = true
        ui.bagPulse = ms
      end
    end
    local t = 0 < hold and (age - duration * 0.32) / hold or -1
    if 0 <= t and t < 1 then
      local tex = glintTexture(ui, id)
      glint(tex, t)
      ui:image(id .. "Star", tex, (round(hx) - 32) * sx, screenY(round(hy) - 32), 64 * sx, 64 * sy)
    elseif ui.nodes[id .. "Star"] then
      ui.nodes[id .. "Star"].go:SetActive(false)
    end
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint(ui.clock or 0)
  if (ui.clock or 0) - v.start < duration * 0.32 then
    ui:node(id .. "Star", "RawImage", 0, 0, 0, 0)
    ui.nodes[id .. "Star"].go:SetActive(false)
  end
end

function Flight.receive(s, elements, first, turn)
  if not elements or #elements == 0 then
    return
  end
  local cfg = s.data.config
  local reduced = s.params and s.params.reducedMotion
  if reduced then
    if turn then
      s.sound:pickup({
        kind = "orb",
        element = elements[1]
      }, 1, cfg.interface.interaction.pickupVolume)
    end
    return
  end
  local start = turn and (turn.score.playerStart or 0) or s.screen.clock or 0
  local batch = {
    first = first,
    count = #elements,
    element = elements[1]
  }
  s.orbFlights = s.orbFlights or {}
  for n, element in ipairs(elements) do
    local i = first + n - 1
    s.orbFlights[i] = {
      p = s.world.state.pos,
      flight = element,
      turn = turn,
      start = start,
      batch = batch,
      floor = s.world.state.floor,
      run = s.record.runId
    }
  end
end

local function fan(flights, b, k, x, y, beat)
  local a, z = flights[b.first], flights[b.first + 1]
  if not (a and z and a.batch == b and z.batch == b and a.target) or not z.target then
    return
  end
  local dx, dy = (z.target.x - a.target.x) / k, (z.target.y - a.target.y) / k
  local pitch = max(math.abs(dx), math.abs(dy), 1)
  local seed = min(22 / pitch, 38 / max(1, math.abs(dx)), 28 / max(1, math.abs(dy)))
  local spread = min(58 / pitch, 146 / max(1, math.abs(dx)), 100 / max(1, math.abs(dy)))
  local size = min(32, pitch * spread * 0.68)
  local high = -math.abs(dy - dx * 0.16) * spread * 0.5
  local lead = 1 < dx or 1 >= math.abs(dx) and 0 < dy
  for n, v in ipairs({a, z}) do
    local offset = n - 1.5
    local ox, oy = dx * offset, (dy - dx * 0.16) * offset
    v.lane = {
      x = ox * spread,
      y = oy * spread,
      minY = size - high,
      high = high,
      top = min(a.target.y, z.target.y) / k,
      cx = a.target.x / k + dx * 0.5,
      stacked = 1 > math.abs(dx),
      seed = min(16, pitch * seed * 0.68),
      fan = size,
      ox = x + ox * seed,
      oy = y + oy * seed,
      delay = n == 2 == lead and 0 or beat
    }
  end
end

function Flight.drawOrbs(ui, s)
  local flights = s.orbFlights
  if not flights then
    return
  end
  local cfg = ui.data.config
  local k = ui.layout.size / 576
  for i, v in pairs(flights) do
    if v.landed or v.run ~= s.record.runId or v.floor ~= s.world.state.floor or v.turn ~= s.playback then
      flights[i] = nil
    elseif v.target then
      local tex = ui:texture("orb-" .. v.flight)
      if tex then
        do
          local b = v.batch
          if b.count == 2 then
            local defaults = cfg.portSettings or ui.data.catalog.portDefaults
            fan(flights, b, k, ui.layout.x / k + v.p % 8 * 72 + 36, ui.layout.y / k + floor(v.p / 8) * 72 + 36, defaults.orbDepartureMs)
          end
          local id = "PickupOrb" .. i
          
          local function icon(_, x, y, size, height)
            local frame = floor((ui.clock or 0) / cfg.interface.orbs.orbCycleMs * tex.width / 32) % (tex.width / 32)
            ui:image(id, tex, x, y, size, height or size, frame * 32, 0, 32, 32)
          end
          
          Flight.start(ui, s, v, id, icon)
        end
      end
    end
  end
  if not next(flights) then
    s.orbFlights = nil
  end
end

return Flight
