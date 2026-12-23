local Absorb = {}
local floor, ceil, sin, cos, min, max = math.floor, math.ceil, math.sin, math.cos, math.min, math.max

local function round(x)
  return floor(x + 0.5)
end

local palette = {
  1651785,
  2316139,
  2325897,
  3648681,
  6740684,
  10680036,
  15007729
}

local function currency(rect, x, y, size, frame)
  local a = frame / 48 * math.pi * 2
  local bob = round(1.15 * sin(a))
  local base = 12 + bob
  local left, top = round(x - size / 2), round(y - size / 2)
  
  local function edge(v)
    return max(0, min(size, ceil((16 + v) * size / 32 - 0.5)))
  end
  
  local function span(l, v, r, h, ink)
    local x0, y0 = edge(l), edge(v)
    local w, ht = edge(r + 1) - x0, edge(v + h) - y0
    if 0 < w and 0 < ht then
      rect(left + x0, top + y0, w, ht, palette[ink + 1])
    end
  end
  
  local function tongue(cx, cy, height, width, lean, offset, c, d)
    for r = 0, height - 1 do
      local u = r / height
      local radius = width * min(1, math.sqrt((r + 0.35) / 4)) * (1 - u) ^ 0.78
      local axis = cx + u * u * (lean + 4 * sin(7 * u - 2 * a + offset)) + u * 1.7 * sin(4 * u - a + offset)
      local l, h = round(axis - radius), round(axis + radius)
      span(l, cy - r, h, 1, c)
      if 3 <= h - l then
        span(round(axis - 0.52 * radius), cy - r, round(axis + 0.63 * radius), 1, d)
      end
    end
  end
  
  tongue(-4, base - 3, 16 + round(3 * sin(a + 1)), 5, -5, 2, 0, 2)
  tongue(4, base - 3, 17 + round(3 * sin(a - 1)), 4, 3, 4, 1, 3)
  tongue(0, base, 24 + round(2 * sin(a)), 9, 1, 0, 1, 3)
  tongue(-1, base - 1, 17, 7, 0, 0, 2, 4)
  tongue(-1, base - 2, 11 + round(1.4 * sin(2 * a)), 5, -1, 1, 4, 5)
  tongue(-1, base - 3, 7, 3, 0, 1, 5, 6)
  for i = 0, 3 do
    local u = (frame / 24 + i * 0.25) % 1
    if 0.1 <= u and u <= 0.88 then
      local px = round((i % 2 == 1 and 1 or -1) * (7 + 3 * u) + 2 * sin(a + i * 2 + 3 * u))
      span(px, round(bob - 3 - u * (10 + i % 3)), px, u < 0.52 and 2 or 1, u < 0.38 and 5 or 0.68 < u and 2 or 4)
    end
  end
end

local inks = {
  soulAttack = {
    37,
    0,
    12856908,
    15550039,
    16755845,
    16769202,
    16774360
  },
  soulGuard = {
    229,
    0,
    4153533,
    4492005,
    8904447,
    13104127,
    15728383
  },
  soulLife = {
    83,
    0,
    2524740,
    3717461,
    10219659,
    14351028,
    16056285
  },
  soulCrit = {
    137,
    0,
    12418082,
    15115817,
    16770937,
    16774316,
    16777183
  },
  flaskPickup = {
    271,
    0,
    10167878,
    15550824,
    16745618,
    16765370,
    16774884
  },
  flaskDrink = {
    413,
    0,
    9312572,
    14496599,
    16740992,
    16761774,
    16774623
  }
}

local function core(rect, x, y, size, age, palette)
  local white = 0.9 < age and palette[6] or palette[7]
  x, y = round(x), round(y)
  if size == 1 then
    rect(x, y, 2, 2, palette[5])
    rect(x, y, 1, 1, white)
  elseif size == 2 then
    rect(x - 1, y - 1, 3, 3, palette[4])
    rect(x - 1, y - 1, 2, 1, palette[6])
    rect(x - 1, y, 3, 1, palette[5])
    rect(x, y - 1, 1, 2, white)
  else
    local r = 4 <= size and 3 or 2
    rect(x - 1, y + 1, 3, 1, palette[4])
    rect(x, y + 2, 1, 1, palette[4])
    rect(x - r, y, r * 2 + 1, 1, palette[5])
    rect(x, y - r - 1, 1, 2 * r + 2, palette[5])
    rect(x - 1, y - 1, 3, 3, palette[6])
    rect(x, y - 1, 1, 3, white)
    rect(x - 1, y, 1, 1, white)
  end
end

local function particles(mirror, seed)
  local seed, list = seed or 331, {}
  
  local function rand()
    seed = seed * 1664525 + 1013904223 & 4294967295
    return seed / 4294967296
  end
  
  for i = 0, 23 do
    local a, reach = rand() * math.pi * 2, 12 + rand() * 38
    list[i + 1] = {
      index = i,
      born = 0.015 + rand() * 0.15,
      pull = 0.23 + rand() * 0.22,
      finish = 0.67 + rand() * 0.2,
      dx = cos(a) * reach * (mirror and -1 or 1),
      dy = sin(a) * reach * 0.65 - 8,
      bend = (rand() - 0.5) * 55,
      arc = 14 + rand() * 25,
      size = rand() < 0.62 and 2 or rand() < 0.78 and 3 or 4,
      vx = (rand() - 0.5) * 20,
      vy = 3 + rand() * 13,
      life = 0.09 + rand() * 0.055
    }
  end
  return list
end

local function point(fx, m, t, tx, ty)
  if t < m.pull then
    local u = 1 - (1 - (t - m.born) / (m.pull - m.born)) ^ 2
    return fx.x + m.dx * u, fx.y + m.dy * u - 6 * sin(math.pi * u)
  end
  local u = (t - m.pull) / (m.finish - m.pull)
  u = u * u * (3 - 2 * u)
  local x, y = fx.x + m.dx, fx.y + m.dy
  local dx, dy = (tx or fx.tx) - x, (ty or fx.ty) + 8 - y
  local len = math.sqrt(dx * dx + dy * dy)
  local arc = sin(math.pi * u)
  local bend = arc * m.bend / (len == 0 and 1 or len)
  return x + dx * u - dy * bend, y + dy * u + dx * bend - m.arc * arc
end

function Absorb.create(session, p, x, y, tx, ty)
  local world = session.world
  local state = world.state
  local id = world:shownTile(p).fragment or "grimmWill1"
  local ordinal = 0
  for i = 0, p - 1 do
    local t = world:shownTile(i)
    if t.kind == "bloodWriting" and (t.fragment or "grimmWill1") == id then
      ordinal = ordinal + 1
    end
  end
  local key = "ink:" .. id .. ":" .. ordinal
  local seed = state.seed ~ (state.floor + 1) * 2654435761
  for i = 1, #key do
    seed = (seed ~ key:byte(i)) * 16777619 & 4294967295
  end
  local rewards = session.data.config.distribution.rewards
  local n = rewards.writingMin + floor(require("BSTower/Map").rng(seed)() * (rewards.writingMax - rewards.writingMin + 1))
  session.stageMirror = not session.stageMirror
  local left, top = min(x, tx) - 68, min(y, ty) - 100
  return {
    left = left,
    top = top,
    w = max(x, tx) - left + 68,
    h = max(y, ty) - top + 44,
    x = x - left,
    y = y - top,
    tx = tx - left,
    ty = ty - top,
    count = n,
    motes = particles(session.stageMirror)
  }
end

function Absorb.victory(s, p, id, coins)
  local x = (p % 8 + 0.5 + (id and s.world:centerOffset(id) or 0)) * 72
  local y = floor(p / 8) * 72 + 36
  local tx, ty = require("UIBSTower/PickupFlight").hero(s)
  s.stageMirror = not s.stageMirror
  s.killSoul = {
    x = x,
    y = y,
    tx = tx,
    ty = ty,
    start = s.screen.clock or 0,
    span = s.data.config.pickupFx.soulCurrency,
    count = min(6, coins or 0),
    motes = particles(s.stageMirror),
    dust = {},
    last = 0,
    prevX = tx,
    prevY = ty
  }
end

local function tail(fx, m, j, born, t)
  if not fx.dust then
    return point(fx, m, born)
  end
  local k = m.index * 5 + j
  local spot = fx.dust[k]
  if not spot then
    local u = t > fx.last and min(1, max(0, (born - fx.last) / (t - fx.last))) or 1
    spot = {
      point(fx, m, born, fx.prevX + u * (fx.tx - fx.prevX), fx.prevY + u * (fx.ty - fx.prevY))
    }
    fx.dust[k] = spot
  end
  return spot[1], spot[2]
end

local masks = {
  heart = {
    ".bb.bb.",
    "bcdcdcb",
    "cdedddc",
    "bcddddb",
    ".bcdcb.",
    "..bcb..",
    "...a..."
  },
  cross = {
    "..bbb..",
    "..cdc..",
    "bbcdcbb",
    "cddeedc",
    "bbcdcbb",
    "..cdc..",
    "..bbb.."
  },
  drop = {
    "...b...",
    "..bcb..",
    ".bcddb.",
    "bcdeedb",
    "bcddccb",
    ".bcccb.",
    "..aaa.."
  }
}

local function potion(drink, seed)
  local function rand()
    seed = seed * 1664525 + 1013904223 & 4294967295
    
    return seed / 4294967296
  end
  
  local side = rand() < 0.5 and -1 or 1
  local list = {}
  for i = 0, drink and 45 or 23 do
    local reach = side * (rand() < 0.62 and 1 or -1) * (drink and 2 + rand() * 22 or 4 + rand() * 28)
    local born = 0.015 + (drink and 23 <= i and 0.2 or 0) + rand() * (drink and 0.19 or 0.22)
    list[i + 1] = {
      born = born,
      life = min(0.99 - born, (drink and 0.49 or 0.55) + rand() * 0.2),
      dx = reach * (drink and 0.54 or 0.28),
      dy = (drink and 0 or 8) + rand() * 15,
      spread = reach * (0.24 + rand() * 0.45),
      lift = 9 + rand() * (drink and 21 or 11),
      rise = (drink and 22 or 16) * (1 + rand()),
      drift = (rand() - 0.5) * (drink and 6 or 11),
      shape = drink and (rand() < 0.45 and "heart" or "cross") or "drop",
      r = rand() < (drink and 0.28 or 0.16) and (drink and 6 or 5) or 2 + floor(rand() * 3)
    }
  end
  return list
end

local function drop(rect, x, y, r, shape, ink)
  x, y = round(x), round(y)
  if r < 1 then
    return
  end
  if r == 2 then
    core(rect, x, y, r, 0, ink)
    return
  end
  local w = 2 * r - 1
  for j = 0, w - 1 do
    local row = masks[shape][1 + floor((j + 0.5) * 7 / w)]
    for i = 0, w - 1 do
      local color = ink[row:byte(1 + floor((i + 0.5) * 7 / w)) - 94]
      if color then
        rect(x + i - r + 1, y + j - r + 1, 1, 1, color)
      end
    end
  end
  rect(x, y, 1, 1, ink[7])
end

local function flask(rect, fx, t)
  if fx.reduced then
    drop(rect, fx.tx + 24, fx.ty + 4, 4, fx.id == "flaskDrink" and "cross" or "drop", fx.ink)
    return
  end
  for _, m in ipairs(fx.motes) do
    local u = (t - m.born) / m.life
    if 0 <= u and u < 1 then
      if not m.x then
        local a = t > fx.last and min(1, max(0, (m.born - fx.last) / (t - fx.last))) or 1
        m.x, m.y = fx.prevX + (fx.tx - fx.prevX) * a, fx.prevY + (fx.ty - fx.prevY) * a
        fx.dust[m] = {
          m.x,
          m.y
        }
      end
      local spread = 1 - (1 - u) ^ 4
      drop(rect, m.x + m.dx + m.spread * spread + m.drift * u * u, m.y + m.dy - m.lift * spread - m.rise * u * u, ceil(m.r * min(u / 0.08, 1, (1 - u) / 0.54)), m.shape, fx.ink)
    end
  end
  fx.last, fx.prevX, fx.prevY = t, fx.tx, fx.ty
end

function Absorb.start(s, p, id)
  local ink = inks[id]
  if not ink then
    return
  end
  local tx, ty = require("UIBSTower/PickupFlight").hero(s)
  local drink = id == "flaskDrink" or id == "flaskPickup"
  local start = s.screen.clock or 0
  local list = s.pickupBursts or {}
  s.pickupBursts = list
  local slot = 1
  while list[slot] do
    slot = slot + 1
  end
  if not drink then
    s.stageMirror = not s.stageMirror
  end
  list[slot] = {
    id = id,
    ink = ink,
    flask = drink,
    reduced = s.params and s.params.reducedMotion,
    x = (p % 8 + 0.5) * 72,
    y = (floor(p / 8) + 0.5) * 72,
    tx = tx,
    ty = ty,
    start = start,
    span = s.data.config.pickupFx[id],
    count = 0,
    motes = drink and potion(id == "flaskDrink", ink[1] + floor(start)) or particles(s.stageMirror, ink[1]),
    dust = {},
    last = 0,
    prevX = tx,
    prevY = ty
  }
  return list[slot]
end

function Absorb.portrait(fx, center)
  local copy = {
    id = fx.id,
    ink = fx.ink,
    flask = true,
    reduced = fx.reduced,
    span = fx.span,
    motes = {},
    dust = {},
    last = 0,
    tx = center,
    ty = center,
    prevX = center,
    prevY = center
  }
  for i, m in ipairs(fx.motes) do
    local particle = {}
    for key, value in pairs(m) do
      if key ~= "x" and key ~= "y" then
        particle[key] = value
      end
    end
    copy.motes[i] = particle
  end
  return copy
end

function Absorb.paint(rect, fx, t, clock)
  if t < 0 or 1 <= t then
    return
  end
  if fx.flask then
    return flask(rect, fx, t)
  end
  if fx.reduced then
    core(rect, fx.tx - 11, fx.ty, 1, 0, fx.ink)
    core(rect, fx.tx + 9, fx.ty + 7, 1, 0, fx.ink)
    core(rect, fx.tx, fx.ty - 12, 2, 0, fx.ink)
    return
  end
  for _, m in ipairs(fx.motes) do
    for j = 0, 4 do
      local born = m.born + (m.finish - m.born) * (j + 0.4) / 5
      local age = t - born
      if 0 <= age and age <= m.life * 0.72 then
        local x, y = tail(fx, m, j, born, t)
        core(rect, x + m.vx * age, y + m.vy * age + 16 * age * age, 1, age / m.life, fx.ink or palette)
      end
    end
  end
  for _, m in ipairs(fx.motes) do
    local alpha = min(1, (t - m.born) * 35, (m.finish - t) * 35)
    if 0.14 <= alpha then
      local x, y = point(fx, m, t)
      core(rect, x, y, max(1, ceil(m.size * min(1, alpha * 2))), (t - m.born) / (m.finish - m.born), fx.ink or palette)
    end
  end
  if fx.dust then
    fx.last, fx.prevX, fx.prevY = t, fx.tx, fx.ty
  end
  local stride = 0 < fx.count and floor(#fx.motes / fx.count) or 0
  if 0 < stride then
    for i = 0, fx.count - 1 do
      local m = fx.motes[i * stride + 1]
      local alpha = min(1, (t - m.born) * 35, (m.finish - t) * 35)
      local size = round(25 * min(1, alpha * 2) * (1 - 0.3 * (t - m.born) / (m.finish - m.born)))
      if 2 <= size then
        local x, y = point(fx, m, t)
        currency(rect, x, y, size, (floor(clock * 48 / 2800) + m.index) % 48)
      end
    end
  end
end

return Absorb
