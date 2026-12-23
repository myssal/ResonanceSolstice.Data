local Blood = {duration = 900}
local U = CS.UnityEngine
local BoardFilm = require("UIBSTower/BoardFilm")
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max
local abs, sqrt = math.abs, math.sqrt

local function round(x)
  return floor(x + 0.5)
end

local function clamp(x)
  return max(0, min(1, x))
end

local gravity = 1080
local ink = {
  string.char(80, 20, 41, 255),
  string.char(118, 26, 50, 255),
  string.char(163, 34, 58, 255),
  string.char(205, 48, 69, 255),
  string.char(235, 70, 84, 255),
  string.char(255, 135, 144, 255)
}
local siphonInk = {
  ink[1],
  string.char(145, 24, 47, 255),
  string.char(204, 35, 53, 255),
  string.char(237, 55, 69, 255),
  string.char(255, 103, 97, 255),
  string.char(255, 211, 161, 255)
}
local cutInk = {
  ink[1],
  string.char(128, 14, 38, 255),
  string.char(205, 16, 40, 255),
  string.char(244, 35, 54, 255),
  string.char(255, 103, 84, 255),
  string.char(255, 222, 155, 255)
}
local wound = {
  -12,
  10,
  -2,
  -15,
  16,
  4,
  12,
  -6,
  7
}

local function contactRandom(damage, critical, beat)
  local seed = 1831565813 + floor(damage) * 1540483477 + beat * 1315423911 + (critical and 2654435769 or 0) & 4294967295
  return function()
    seed = seed * 1664525 + 1013904223 & 4294967295
    return seed / 4294967296
  end
end

function Blood.emit(event)
  local damage = event.damage
  if damage <= 0 then
    return
  end
  local beat = event.beat or 0
  local rand = contactRandom(damage, event.critical, beat)
  local pressure = min(1.12, damage / (damage + 52) * (event.critical and 1.2 or 1))
  if event.art == "eyeSiphon" then
    pressure = 0.34 + 0.32 * (damage / (damage + 52))
  end
  local count, lobes = 2 + round(41 * pressure), pressure < 0.18 and 1 or pressure < 0.61 and 2 or 3
  local yaw, side = (rand() - 0.5) * 0.38, rand() < 0.5 and -1 or 1
  local angles, speeds, lifts = {
    0,
    0.42,
    -0.67
  }, {
    1,
    0.8,
    0.64
  }, {
    0.95,
    1.18,
    0.57
  }
  local jets = {}
  for i = 1, lobes do
    jets[i] = {
      angle = yaw + side * angles[i] * (0.8 + rand() * 0.4),
      speed = (58 + 401 * pressure) * speeds[i],
      lift = (22 + 124 * pressure) * lifts[i],
      delay = (i - 1) * (0.011 + 0.021 * pressure)
    }
  end
  local ox, oy = (rand() - 0.5) * 5, -6 + (rand() - 0.5) * 4
  local drops = {}
  for i = 1, count do
    local jet, lead = jets[(i - 1) % lobes + 1], lobes >= i
    local spray = (rand() + rand() - 1) * (0.22 + 0.63 * pressure)
    local angle = jet.angle + (lead and 0 or spray)
    local speed = jet.speed * (lead and 1 or 0.36 + 0.73 * rand())
    local lift = jet.lift * (lead and 1 or 0.18 + rand() * 1.03)
    local radius = lead and 1.05 + 4.15 * pressure or 0.65 + rand() ^ 2 * (1 + 2.55 * pressure)
    local height = 29 + rand() * 4
    local x = ox + (lead and 0 or (rand() - 0.5) * 4)
    local y = oy + (lead and 0 or (rand() - 0.5) * 3)
    local birth = jet.delay + (lead and 0 or rand() * (0.027 + 0.081 * pressure))
    drops[i] = {
      forward = math.cos(angle) * speed,
      side = math.sin(angle) * speed,
      lift = lift,
      radius = radius,
      x = x,
      y = y,
      birth = birth,
      flight = (lift + sqrt(lift * lift + 2 * gravity * height)) / gravity,
      settle = 0.065 + 0.095 * rand() + 0.065 * pressure,
      shine = rand(),
      lead = lead,
      exposure = lead and 0.027 + 0.115 * pressure or 0.008 + rand() * 0.038 * pressure
    }
  end
  if event.art == "eyeCut" then
    for i, d in ipairs(drops) do
      local counter = i % 3 == 0
      d.ink = cutInk
      d.forward = d.forward * (counter and -1 or 1) * (1 + (counter and 0.62 or 0.45) * pressure)
      d.side = d.side * 0.58
      d.lift = d.lift + (d.lead and 132 or 88) * pressure
      d.radius = d.radius * (1 + (d.lead and 0.08 or 0.16) * pressure)
      d.flight = (d.lift + sqrt(d.lift * d.lift + 2 * gravity * 31)) / gravity
    end
  elseif event.art == "eyeSiphon" then
    for i, d in ipairs(drops) do
      local lead = i <= 2
      d.lead = lead
      d.birth = lead and 0 or d.birth * 1.45
      d.forward = lead and 104 + rand() * 74 or 36 + rand() * 199
      d.side = d.side * 0.38
      d.lift = lead and 213 + rand() * 63 or 68 + rand() * 206
      d.y = d.y + (2 > (i - 1) % 4 and 3 or 12)
      d.flight = (d.lift + sqrt(d.lift * d.lift + 2 * gravity * (29 - d.y))) / gravity
      d.radius = lead and 2.8 + pressure or min(2.35, d.radius + 0.22)
      d.exposure = lead and 0.051 or min(0.025, d.exposure)
      d.ink = siphonInk
    end
    return {
      pressure = pressure,
      sides = true,
      drops = drops
    }
  end
  if event.art == "dreamFall" then
    local mainSide = rand() < 0.5 and -1 or 1
    local mainY, otherY = wound[beat % #wound + 1] + (rand() - 0.5) * 11, -13 + rand() * 30
    local mainSpeed, otherSpeed = 212 + 105 * rand(), 126 + 86 * rand()
    local rise, counterRise, fan = 74 + 96 * rand(), 24 + 82 * rand(), 0.19 + 0.23 * rand()
    for i = #drops, 25, -1 do
      drops[i] = nil
    end
    for i, d in ipairs(drops) do
      local other, lead = i == 2 or 3 < i and fan > rand(), i <= 2
      local direction = other and -mainSide or mainSide
      local speed = (other and otherSpeed or mainSpeed) * (lead and 1 or 0.17 + 0.78 * rand())
      d.x = direction * (9 + 6 * rand())
      d.y = (other and otherY or mainY) + (rand() - 0.5) * 6
      d.forward, d.side = direction * speed, (rand() - 0.5) * 224
      d.lift = (other and counterRise or rise) * (lead and 1 or 0.18 + 1.12 * rand()) + (rand() - 0.5) * 26
      d.birth = i == 1 and 0 or rand() * 0.043
      d.drag = 3.4 + (lead and 1.2 or 2.8) * rand()
      d.radius = lead and 1.45 + 0.8 * rand() or 0.62 + rand() ^ 2 * 1.14
      d.exposure = lead and 0.043 + 0.021 * rand() or 0.011 + 0.021 * rand()
      d.lead = lead
    end
    return {
      pressure = pressure,
      bodyDrip = true,
      drops = drops
    }
  end
  return {pressure = pressure, drops = drops}
end

local function painter()
  local p = {
    rows = {},
    left = 576,
    top = 576,
    right = -1,
    bottom = -1
  }
  
  function p.span(x, y, r, color)
    if y < 0 or 576 <= y or r < 0 or 576 <= x or r < x then
      return
    end
    x, r = max(0, x), min(575, r)
    local row = p.rows[y]
    if not row then
      row = {}
      p.rows[y] = row
    end
    local pixel = p.ink[color]
    for i = x, r do
      row[i] = pixel
    end
    p.left, p.top, p.right, p.bottom = min(p.left, x), min(p.top, y), max(p.right, r), max(p.bottom, y)
  end
  
  function p.dot(x, y, color, size)
    local left, top = round(x), round(y)
    size = size or 1
    for row = top, top + size - 1 do
      p.span(left, row, left + size - 1, color)
    end
  end
  
  function p.line(x, y, rx, ry, color)
    local dx, dy = rx - x, ry - y
    local steps = max(1, ceil(max(abs(dx), abs(dy))))
    for i = 0, steps do
      p.dot(x + dx * i / steps, y + dy * i / steps, color)
    end
  end
  
  function p.poly(points, color)
    local l, h = 576, -1
    for _, v in ipairs(points) do
      l, h = min(l, v[2]), max(h, v[2])
    end
    local cuts = {}
    for y = max(0, ceil(l)), min(575, ceil(h) - 1) do
      local n = 0
      for i, first in ipairs(points) do
        local second = points[i % #points + 1]
        local x0, y0, x1, y1 = first[1], first[2], second[1], second[2]
        if y >= y0 and y < y1 or y >= y1 and y < y0 then
          n = n + 1
          cuts[n] = x0 + (x1 - x0) * (y - y0) / (y1 - y0)
        end
      end
      for i = #cuts, n + 1, -1 do
        cuts[i] = nil
      end
      table.sort(cuts)
      for i = 2, n, 2 do
        p.span(ceil(cuts[i - 1]), y, floor(cuts[i]), color)
      end
    end
  end
  
  return p
end

local function position(d, x, y, vx, vy, t)
  local travel = t / (1 + (d.drag or 1.1) * t)
  return x + d.x + vx * travel, y + d.y + vy * travel + (gravity * t * 0.5 - d.lift) * t
end

local function airborne(p, d, x, y, vx, vy, t, force)
  local hx, hy = position(d, x, y, vx, vy, t)
  local neck = clamp((t - 0.075) / 0.19)
  local exposure = min(t, d.exposure * (1 - 0.75 * neck))
  local bx, by = position(d, x, y, vx, vy, t - exposure)
  local dx, dy = hx - bx, hy - by
  local len = sqrt(dx * dx + dy * dy)
  local radius = d.radius * (0.7 + 0.3 * clamp(t / 0.022))
  if radius < 1.1 then
    if 1.5 < len then
      p.line(bx, by, hx, hy, 3)
    end
    p.dot(hx, hy, d.shine > 0.73 and 5 or 4)
    return
  end
  local nx, ny = 0.01 < len and -dy / len or 0, 0.01 < len and dx / len or 1
  
  local function at(along, across)
    return {
      hx + along * ny + across * nx,
      hy - along * nx + across * ny
    }
  end
  
  local tip, shoulder = at(radius * 0.65, 0), min(len * 0.6, radius * 1.3)
  local far, neckWidth = at(-len - radius * 0.5, 0), radius * (1 - 0.76 * neck)
  p.poly({
    far,
    at(-len * 0.44, -neckWidth * 0.63),
    at(-shoulder, -radius),
    at(0.1, -radius * 0.77),
    tip,
    at(0.1, radius * 0.78),
    at(-shoulder, radius),
    at(-len * 0.44, neckWidth * 0.5)
  }, 2)
  p.poly({
    far,
    at(-shoulder, -radius * 0.68),
    at(0, -radius * 0.5),
    tip,
    at(-shoulder, radius * 0.43)
  }, 4)
  p.dot(hx - 0.5, hy - 0.75, 5, 2.5 < radius and 2 or 1)
  if d.lead and 0.3 < force and t < 0.23 then
    local a, b = at(-min(len * 0.45, radius * 1.7), -0.36 * radius), at(-0.5, -0.36 * radius)
    p.line(a[1], a[2], b[1], b[2], 5)
    p.dot(hx - 1, hy - 1, 6)
  end
  if d.lead and 0 < neck and neck < 1 and 0.2 < force then
    for j = 1, 2 do
      local back = t - exposure - (0.009 + 0.009 * j) * neck
      if 0 < back then
        local px, py = position(d, x, y, vx, vy, back)
        p.dot(px, py, j == 1 and 4 or 3, j == 1 and 0.58 < force and 2 or 1)
      end
    end
  end
end

local function touchdown(p, d, x, y, vx, age, force)
  local spread = clamp(age / 0.054)
  local half = (0.6 + d.radius * (0.65 + 0.75 * spread)) * (1 - clamp((age / d.settle - 0.56) / 0.44))
  if half < 0.3 then
    return
  end
  local u = age / d.settle
  p.line(x - half, y, x + half, y, u < 0.44 and 3 or 1)
  if 1.9 < half then
    p.line(x - half * 0.55, y - 1, x + half * 0.73, y - 1, u < 0.37 and 4 or 2)
  end
  if d.radius < 1.75 or 0.104 < age then
    return
  end
  local v, dir = age / 0.104, vx < 0 and -1 or 1
  for side = -1, 1, 2 do
    local hop = (2 + 5 * force) * (side == dir and 1 or 0.56)
    p.dot(x + side * (half + hop * v), y - 4 * v * (1 - v) * hop, v < 0.42 and 5 or 3)
  end
end

local function layer(planes, d, vy, t, flight)
  local drag = 1 + (d.drag or 1.1) * t
  local key = (flight <= t or gravity * t - d.lift + vy / (drag * drag) >= 0) and "back" or "front"
  if not planes[key] then
    planes[key] = painter()
  end
  planes[key].ink = d.ink or ink
  return planes[key]
end

local function jet(planes, burst, age, event, side)
  local to, from = event.to, event.from
  local dx, dy = to.x - from.x, to.y - from.y
  local length = sqrt(dx * dx + dy * dy)
  local ux, uy = 0 < length and dx / length or 1, 0 < length and dy / length or 0
  if side then
    ux, uy = side, 0
  end
  local pressure = burst.pressure
  local exit = 4.5 + 8 * pressure
  local x, y = to.x + ux * exit, to.y + uy * exit
  local first, step = side == 1 and 2 or 1, side and 2 or 1
  for i = first, #burst.drops, step do
    local d = burst.drops[i]
    local birth = side and i == first and 0 or d.birth
    local t = age * 0.001 - birth
    if 0 <= t and t < d.flight + d.settle then
      local vx, vy = ux * d.forward - uy * d.side, uy * d.forward + ux * d.side
      local p = layer(planes, d, vy, t, d.flight)
      if t < d.flight then
        airborne(p, d, x, y, vx, vy, t, pressure)
      else
        local px, py = position(d, x, y, vx, vy, d.flight)
        touchdown(p, d, px, py, vx, t - d.flight, pressure)
      end
    end
  end
end

local function draw(planes, burst, age, event)
  if burst.sides then
    jet(planes, burst, age, event, -1)
    jet(planes, burst, age, event, 1)
  elseif burst.bodyDrip then
    local x, y = event.to.x, event.to.y
    for _, d in ipairs(burst.drops) do
      local t = age * 0.001 - d.birth
      if 0 <= t then
        local h = max(0, event.floorY - y - d.y)
        local flight = (d.lift + sqrt(d.lift * d.lift + 2 * gravity * h)) / gravity
        local p = layer(planes, d, d.side, t, flight)
        if t < flight then
          airborne(p, d, x, y, d.forward, d.side, t, burst.pressure)
        elseif t < flight + d.settle then
          local px, py = position(d, x, y, d.forward, d.side, flight)
          touchdown(p, d, px, py, d.forward, t - flight, burst.pressure)
        end
      end
    end
  else
    jet(planes, burst, age, event)
  end
end

function Blood.advance(ui, play, session)
  for i = play.bloodIndex or 1, #(play.score.hitResponses or {}) do
    local hit = play.score.hitResponses[i]
    if hit.at > play.age then
      break
    end
    play.bloodIndex = i + 1
    local burst = Blood.emit(hit)
    local late = play.age - hit.at
    if burst and late < Blood.duration or hit.blocked and late < 320 then
      local x, y = hit.to.x, hit.to.y
      if hit.hero then
        local sample = floor(hit.at * 60 / 1000 + 1.0E-6)
        for _, pose in ipairs(play.score.poses or {}) do
          if sample < pose[1] then
            break
          end
          x, y = hit.to.x + pose[4], hit.to.y + pose[5]
        end
      end
      ui.hitBlood = ui.hitBlood or {}
      ui.hitBlood[#ui.hitBlood + 1] = {
        start = session.elapsedMs - late,
        floor = session.world.state.floor,
        run = session.record.runId,
        burst = burst,
        blocked = hit.blocked,
        anchor = hit.to,
        from = hit.from,
        to = {x = x, y = y},
        floorY = hit.to.y + 34
      }
    end
  end
end

function Blood.ground(ui, play)
  if ui.hitBlood or play and #(play.score.hitResponses or {}) > 0 then
    ui:node("BattleBloodBack", "RawImage", 0, 0, 0, 0)
  end
end

local function upload(ui, p, id, key)
  if not p or p.right < 0 then
    if ui.nodes[id] then
      ui.nodes[id].go:SetActive(false)
    end
    return
  end
  local w, h = p.right - p.left + 1, p.bottom - p.top + 1
  local plane = ui[key]
  if not plane or w > plane.width or h > plane.height then
    if plane then
      w, h = max(w, plane.width), max(h, plane.height)
      U.Object.Destroy(plane)
    end
    plane = U.Texture2D(ceil(w / 16) * 16, ceil(h / 16) * 16, U.TextureFormat.RGBA32, false)
    plane.filterMode = U.FilterMode.Point
    plane.wrapMode = U.TextureWrapMode.Clamp
    ui[key] = plane
  end
  local zero = string.char(0, 0, 0, 0)
  local empty = string.rep(zero, plane.width)
  local rows, scratch = {}, {}
  for y = plane.height - 1, 0, -1 do
    local spans = y <= p.bottom - p.top and p.rows[y + p.top]
    if spans then
      for x = 0, plane.width - 1 do
        scratch[x + 1] = spans[x + p.left] or zero
      end
      rows[#rows + 1] = table.concat(scratch)
    else
      rows[#rows + 1] = empty
    end
  end
  plane:LoadRawTextureData(table.concat(rows))
  plane:Apply(false, false)
  local l, k = ui.layout, ui.layout.size / 576
  ui:image(id, plane, l.x + p.left * k, l.y + p.top * k, (p.right - p.left + 1) * k, (p.bottom - p.top + 1) * k, 0, 0, p.right - p.left + 1, p.bottom - p.top + 1)
end

function Blood.paint(ui, session)
  local events = ui.hitBlood
  local planes, guards = {}, 0
  if events then
    local kept = 0
    for _, e in ipairs(events) do
      local age = session.elapsedMs - e.start
      if e.run == session.record.runId and e.floor == session.world.state.floor and (e.burst and age < Blood.duration or e.blocked and age < 320) then
        kept = kept + 1
        events[kept] = e
        if e.burst then
          draw(planes, e.burst, age, e)
        end
      end
    end
    for i = #events, kept + 1, -1 do
      events[i] = nil
    end
    if kept == 0 then
      ui.hitBlood = nil
    end
  end
  local fixed = ui.fixedOrder
  ui.fixedOrder = true
  upload(ui, planes.back, "BattleBloodBack", "hitBloodBackPlane")
  upload(ui, planes.front, "BattleBlood", "hitBloodPlane")
  ui.fixedOrder = fixed
  for _, e in ipairs(ui.hitBlood or {}) do
    local age = session.elapsedMs - e.start
    if e.blocked and age < 320 then
      local x, y = e.anchor.x - e.from.x, e.anchor.y - e.from.y
      local direction = abs(x) >= abs(y) and (x < 0 and "left" or "right") or y < 0 and "up" or "down"
      local key = "grimm-guard-" .. direction
      if ui.combatBank and ui.combatBank[key] then
        guards = guards + 1
        ui.hitGuardFilms = ui.hitGuardFilms or {}
        ui.hitGuardFilms[guards] = ui.hitGuardFilms[guards] or {}
        BoardFilm.draw(ui, ui.hitGuardFilms[guards], "BattleGuard" .. guards, "BSTower/art/spell-fx/seq-" .. key .. ".bytes", age, e.anchor.x, e.anchor.y)
      end
    end
  end
  for i = guards + 1, #(ui.hitGuardFilms or {}) do
    ui.nodes["BattleGuard" .. i].go:SetActive(false)
  end
end

function Blood.release(ui)
  local released = {}
  for _, layers in ipairs(ui.hitGuardFilms or {}) do
    BoardFilm.release(ui, layers, released)
  end
  if ui.hitBloodPlane then
    U.Object.Destroy(ui.hitBloodPlane)
  end
  if ui.hitBloodBackPlane then
    U.Object.Destroy(ui.hitBloodBackPlane)
  end
  ui.hitBlood, ui.hitBloodPlane, ui.hitBloodBackPlane = nil, nil, nil
end

return Blood
