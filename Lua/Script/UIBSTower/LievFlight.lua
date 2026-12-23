local Motion = {}
local normal = {
  entry = 900,
  hover = 1850,
  approach = 920,
  departure = 1280,
  sound = "flightSound"
}
Motion.normalDeparture = normal.departure
local short = {
  entry = 230,
  hover = 320,
  approach = 300,
  departure = 450,
  sound = "shortSound",
  reduced = true
}

function Motion.timing(session)
  return session.params and session.params.reducedMotion and short or normal
end

function Motion.depart(session, beat, id, live)
  local timing = Motion.timing(session)
  local cue = session.data.config.cinematics.lievDeparture
  beat(id, live and timing.departure or 0, live and cue[timing.sound], cue.gain)
end

local function clamp(u)
  return math.max(0, math.min(1, u))
end

local cache = {}

local function curve(span)
  if cache[span] then
    return cache[span]
  end
  local cx, rx = span * 0.53, math.max(28, math.min(39, span * 0.11))
  local points = {
    {
      x = 0,
      y = 42,
      s = 0
    }
  }
  
  local function add(x, y)
    local p = points[#points]
    points[#points + 1] = {
      x = x,
      y = y,
      s = p.s + ((x - p.x) ^ 2 + (y - p.y) ^ 2) ^ 0.5
    }
  end
  
  local function arc(ax, ay, bx, by, x, y)
    local p = points[#points]
    for i = 1, 48 do
      local u = i / 48
      local v = 1 - u
      add(v ^ 3 * p.x + 3 * u * v * v * ax + 3 * u * u * v * bx + u ^ 3 * x, v ^ 3 * p.y + 3 * u * v * v * ay + 3 * u * u * v * by + u ^ 3 * y)
    end
  end
  
  arc(span * 0.12, 99, cx + rx, 104, cx + rx, 38)
  for i = 1, 72 do
    local a = 1.5 * math.pi * i / 72
    add(cx + rx * math.cos(a), 38 - 26 * math.sin(a))
  end
  arc(cx + rx * 1.45, 64, span * 0.865, 34, span, 0)
  cache[span] = points
  return points
end

local function point(u, span)
  local points = curve(span)
  local endU = clamp((u - 0.72) / 0.28)
  local s = (math.min(u, 0.72) + 0.28 * (endU - endU ^ 3 + 0.5 * endU ^ 4)) / 0.86 * points[#points].s
  local lo, hi = 1, #points
  while 1 < hi - lo do
    local k = math.floor((lo + hi) / 2)
    if s > points[k].s then
      lo = k
    else
      hi = k
    end
  end
  local a, b = points[lo], points[hi]
  local v = clamp((s - a.s) / (b.s - a.s))
  return (a.x + (b.x - a.x) * v) / span, a.y + (b.y - a.y) * v
end

Motion.impact, Motion.wall, Motion.rebound = 225, 505, 1429

function Motion.returnMs(timing, dizzy)
  return timing.reduced and 280 or 1140 + math.max(0, 680 - dizzy)
end

function Motion.sample(kind, age, sign, x, y, dizzyStart, reduced)
  local edge = 0 < sign and 564 or 12
  local origin = x + sign * 39
  local rest = origin + sign * 30
  local rise = y < 120 and 1 or -1
  local hit = kind == "punch" and age >= Motion.impact
  local wallAge = kind == "punch" and age - Motion.wall or -1
  local returning = kind == "return"
  local atRest = kind == "knockback" or returning
  local flight = atRest and 1 or hit and clamp((age - 267) / 238) or 0
  local rebound = atRest and 1 or hit and clamp((wallAge - 54) / 870) or 0
  local moving = hit and age < Motion.rebound
  local cx = origin + (edge - origin) * flight * (1.1 - 0.1 * flight)
  local wallLift = rise * (reduced and 13 or 42)
  local dy = wallLift * flight + rise * (reduced and 0 or 28 * flight * (1 - flight))
  if 0 < rebound then
    local progress, lift
    if reduced then
      progress, lift = rebound * (2 - rebound), 13 * (1 - rebound) ^ 2
    else
      progress, lift = point(rebound, math.abs(rest - edge))
    end
    cx, dy = edge + (rest - edge) * progress, rise * lift
  end
  local dizzyAge = atRest and age + dizzyStart or age - Motion.rebound
  local z = clamp(dizzyAge / 1760)
  local phase = z * math.pi * 4.8
  local dizzy = not reduced and (hit or atRest) and 0 <= dizzyAge and (1 - z) ^ 1.24 or 0
  local back = returning and clamp(reduced and age / 280 or (age - math.max(0, 680 - dizzyStart)) / 1140) or 0
  local coast = back * back * (3 - 2 * back)
  local sag = dizzy * (17 * math.sin(math.pi * clamp(dizzyAge / 550)) + 5 * (1 - math.cos(phase)))
  return {
    dx = (cx - x + 31) * (1 - coast) + sign * dizzy * math.sin(phase) * 12,
    dy = dy + sag + (reduced and 0 or rise * 32 * math.sin(back * math.pi)),
    edge = edge,
    wallY = y - 18 + wallLift,
    wallAge = wallAge,
    direct = moving or atRest or hit,
    spin = reduced and 0 or sign * (moving and (flight * 1.25 - 1.41 * rebound) * 2 * math.pi or -0.32 * math.pi * dizzy * math.cos(phase)),
    curling = hit and 0 < rebound and rebound < 1,
    dizzy = dizzy,
    squash = not reduced and 0 <= wallAge and wallAge < 54 and 0.3 or 0,
    tumbling = moving
  }
end

return Motion
