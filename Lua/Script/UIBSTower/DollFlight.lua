local Sites = require("BSTower/WorldSites")
local Shadows = require("UIBSTower/BoardShadows")
local U = CS.UnityEngine
local Doll = {}
local abs, min, max, floor = math.abs, math.min, math.max, math.floor

local function sign(x)
  return 0 < x and 1 or x < 0 and -1 or 0
end

local function clamp(x)
  return min(1, max(0, x))
end

local function round(x)
  return floor(x + 0.5)
end

function Doll.plan(w, p)
  local s, f = w.state, w:floor()
  local dx, dy = table.unpack(s.facing or {0, 1})
  if s.pos ~= p then
    dx, dy = sign(p % 8 - s.pos % 8), sign(p // 8 - s.pos // 8)
  end
  local plan = Sites.dollKickPlan(w, f, p, dx, dy, s.pos)
  local approach
  if not plan and s.pos ~= p then
    approach = s.pos
    plan = Sites.dollKickPlan(w, f, p, dx, dy, p)
  end
  if not plan then
    return
  end
  local route = plan.route
  local high = min(41.76, 24 + (#route - 1) * 6)
  
  local function point(n)
    local above = f.grid[n - 7]
    return {
      x = (n % 8 + 0.5) * 72,
      y = (n // 8 + 0.5) * 72,
      lift = (n < 8 or above.kind == "wall" or above.kind == "door") and 12 or high
    }
  end
  
  local pos, distance, legs, hits = point(p), 0, {}, {}
  
  local function to(q, hold)
    local vx, vy = q.x - pos.x, q.y - pos.y
    local len = hold or math.sqrt(vx * vx + vy * vy)
    if 0 < len then
      legs[#legs + 1] = {
        x = pos.x,
        y = pos.y,
        lift = pos.lift,
        vx = vx,
        vy = vy,
        endLift = q.lift,
        start = distance,
        length = len
      }
    end
    distance = distance + len
    pos = q
  end
  
  local function bounce(x, y)
    local old = pos
    to({
      x = old.x + x * 12,
      y = old.y + y * 12,
      lift = old.lift
    })
    hits[#hits + 1] = {
      at = distance,
      x = pos.x + x * 24,
      y = pos.y + y * 24,
      lift = pos.lift,
      dx = x,
      dy = y
    }
    to(pos, 34.56)
    to(old)
  end
  
  if plan.bounceStart then
    bounce(plan.dx, plan.dy)
  end
  for i = 2, #route do
    to(point(route[i]))
  end
  local dest, prev = route[#route], route[#route - 1]
  if plan.bounceEnd then
    bounce(dest % 8 - prev % 8, dest // 8 - prev // 8)
  end
  local hop = min(15.84, legs[#legs].length * 0.65)
  local air = distance - hop
  for _, h in ipairs(hits) do
    h.phase = 1 - (1 - h.at / air) ^ 0.7407407407407407
  end
  local cfg = w.data.config.heroes
  local walkMs = approach and cfg[cfg.active].walkStepMs or 0
  return {
    legs = legs,
    hits = hits,
    high = high,
    dest = dest,
    source = p,
    approach = approach,
    walkMs = walkMs,
    dx = plan.dx,
    dy = plan.dy,
    overlap = approach ~= nil or s.pos == p,
    direction = plan.dx > 0 and "right" or plan.dx < 0 and "left" or plan.dy > 0 and "down" or "up",
    hopTravel = hop,
    airTravel = air,
    age = -walkMs
  }
end

local trailColors = {
  U.Color(0.5843137254901961, 0.5450980392156862, 0.5647058823529412, 1),
  U.Color(0.7803921568627451, 0.7137254901960784, 0.6274509803921569, 1)
}
local chipColors = {
  U.Color(1, 0.9294117647058824, 0.8, 1),
  U.Color(0.8392156862745098, 0.7254901960784313, 0.596078431372549, 1),
  U.Color(0.5686274509803921, 0.5137254901960784, 0.5411764705882353, 1)
}

function Doll.draw(screen, s, front)
  local v = s.dollFlight
  if not v then
    return
  end
  local duration = s.data.config.loot.doll.kickMs
  local u = clamp(v.age / duration)
  if v.age < 0 then
    u = 0
  end
  local b = s.data.config.cinematics.doll
  if front ~= (u >= b.strike) then
    return
  end
  local air, hop = clamp((u - b.release) / (b.land - b.release)), clamp((u - b.hop) / (b.settle - b.hop))
  local along = v.airTravel * (1 - (1 - air) ^ 1.35) + v.hopTravel * hop
  local leg = v.legs[#v.legs]
  for _, l in ipairs(v.legs) do
    if along <= l.start + l.length then
      leg = l
      break
    end
  end
  local f = clamp((along - leg.start) / leg.length)
  local x, y = round(leg.x + leg.vx * f), round(leg.y + leg.vy * f)
  local lift = min(y - 24, leg.lift + (leg.endLift - leg.lift) * f)
  local h = round(4 * air * (1 - air) * lift + 4 * hop * (1 - hop) * min(lift, 14))
  local layout, k = screen.layout, screen.layout.size / 576
  
  local function rect(id, xx, yy, w, ht, color)
    local left, top = max(0, xx), max(0, yy)
    local ww, hh = min(576, xx + w) - left, min(576, yy + ht) - top
    if 0 < ww and 0 < hh then
      screen:box(id, layout.x + left * k, layout.y + top * k, ww * k, hh * k, color)
    end
  end
  
  Shadows.doll(screen, "DollFlightShadow", x, y, min(1, h / v.high))
  if 0 < air and air < 0.65 and (leg.vx ~= 0 or leg.vy ~= 0) then
    local vx, vy = sign(leg.vx), sign(leg.vy)
    for i = 0, 2 do
      local len, trail, side = round((1 - air / 0.65) * (13 - i * 3)), 20 + i * 4, (i - 1) * 6
      if 1 <= len then
        rect("DollTrail" .. i, x - vx * trail + vy * side - (0 < vx and len or 0), y - h - vy * trail - vx * side - (0 < vy and len or 0), vx ~= 0 and len or 2, vy ~= 0 and len or 2, trailColors[i == 1 and 2 or 1])
      end
    end
  end
  local frame = max(0, min(math.ceil(duration * 60 / 1000), floor(v.age * 60 / 1000 + 1.0E-9)))
  
  local function cel(id, path, cell, cx, cy)
    local tex = screen:sourceTexture("BSTower/art/scene-fx/doll-kick-" .. path)
    if not tex then
      return
    end
    local xx, yy = cx - cell / 2, cy - cell / 2
    local left, top = max(0, xx), max(0, yy)
    local w, ht = min(576, xx + cell) - left, min(576, yy + cell) - top
    if 0 < w and 0 < ht then
      screen:image(id, tex, layout.x + left * k, layout.y + top * k, w * k, ht * k, frame % 8 * cell + left - xx, frame // 8 * cell + top - yy, w, ht)
    end
  end
  
  cel("DollCloth", "cloth-" .. v.direction .. (v.overlap and "-same" or ""), 80, x, y - h)
  local first = v.legs[1]
  local contact = v.overlap and 17 or -18
  if screen.dollContactFilms == nil then
    local ready, films = pcall(require("UIBSTower/StoryFilm").open, screen, "doll-blend")
    screen.dollContactFilms = ready and films or false
  end
  local impact = screen.dollContactFilms and screen.dollContactFilms[v.direction]
  local contactX, contactY = first.x + v.dx * contact, first.y + 8 + v.dy * contact
  if impact then
    require("UIBSTower/StoryFilm").draw(screen, "DollContact", impact, (frame + 0.1) / 0.06, layout.x + contactX * k, layout.y + contactY * k, k, 96, 96, false, layout)
  else
    cel("DollContact", "impact-" .. v.direction, 192, contactX, contactY)
  end
  
  local function chips(id, cx, cy, vx, vy, age, ground)
    if age < 0 or 1 <= age then
      return
    end
    for i = 0, 4 do
      local side = (i - 2) * (2 + age * (ground and 7 or 4))
      local away = 2 + age * (6 + i % 3 * 4)
      local xx = cx + vy * side - vx * away
      local yy = cy - vx * side - vy * away - 4 * age * (1 - age) * (i % 2 == 1 and 8 or 4)
      rect(id .. i, round(xx / 2) * 2, round(yy / 2) * 2, age < 0.45 and i % 2 == 1 and 4 or 2, 2, chipColors[age < 0.16 and 1 or age < 0.52 and 2 or 3])
    end
  end
  
  for i, hit in ipairs(v.hits) do
    local t = hit.phase
    chips("DollChips" .. i .. "-", hit.x, hit.y - 4 * t * (1 - t) * hit.lift, hit.dx, hit.dy, (u - b.release - (b.land - b.release) * t) / 0.15)
  end
  local last = v.legs[#v.legs]
  local impact = 1 - v.hopTravel / last.length
  chips("DollGround", last.x + last.vx * impact, last.y + last.vy * impact + 19, 0, 1, (u - b.land) / 0.24, true)
end

function Doll.step(s, ms)
  local v = s.dollFlight
  local duration = s.data.config.loot.doll.kickMs
  local before = v.age
  v.age = min(duration, v.age + ms)
  if before < 0 and v.age >= 0 then
    v.age = 0
    local gains = (s.data.config.portSettings or {}).soundGains or s.data.catalog.portDefaults.soundGains
    s.sound:play(s.world.state.steps % 2 == 1 and "stepA" or "stepB", gains.runtime_updateMovement_sound)
  end
  local u = v.age / duration
  local b = s.data.config.cinematics.doll
  if not v.struck and u >= b.strike then
    v.struck = true
    s.hitVariants.fxDollKick = 1 - (s.hitVariants.fxDollKick or 0)
    s.sound:play(s.hitVariants.fxDollKick == 1 and b.kickB or b.kickA, b.kickGain)
  end
  if not v.landed and u >= b.land then
    v.landed = true
    s.sound:play(b.landSound, b.landGain, b.landRate)
  end
  if 1 <= u then
    s.dollFlight = nil
    if s:inspect(v.dest, nil, v) then
      return
    end
  elseif s.screen and s.screen.motionOwner == v then
    s.screen:paintAnimations(s.screen.clock)
    return
  end
  s:render()
end

function Doll.heroOffset(s)
  local v = s.dollFlight
  local u = v.age / s.data.config.loot.doll.kickMs
  local t = (u - s.data.config.cinematics.doll.strike) / 0.19
  local shake = 0 <= t and t < 1 and round(math.cos(t * math.pi * 3) * (1 - t) ^ 2 * 4) or 0
  return v.dx * shake, v.dy * shake
end

return Doll
