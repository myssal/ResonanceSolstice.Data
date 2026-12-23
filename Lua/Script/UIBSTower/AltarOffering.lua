local Altar = {}
local U = CS.UnityEngine
local floor, ceil, min, max, abs = math.floor, math.ceil, math.min, math.max, math.abs
local sin, cos, pi, sqrt = math.sin, math.cos, math.pi, math.sqrt

local function round(x)
  return floor(x + 0.5)
end

local function smooth(x)
  x = max(0, min(1, x))
  return x * x * (3 - 2 * x)
end

local function noise(i)
  local n = sin(i * 53.31 + 8.72) * 43185.3
  return n - floor(n)
end

local function palette(...)
  local colors = {}
  for i, rgb in ipairs({
    ...
  }) do
    colors[i - 1] = string.char(rgb >> 16, rgb >> 8 & 255, rgb & 255, 255)
  end
  return colors
end

local eye = palette(2167599, 4462420, 6498695, 8798386, 11296977, 13470446, 15716863, 16774911)
local mist = palette(2167599, 3285058, 4599381, 5846376, 7750283, 9919147)
local gold = palette(10708851, 15314278, 16770205, 16775657)
local clear = "\000\000\000\000"
local bayer = {
  0,
  8,
  2,
  10,
  12,
  4,
  14,
  6,
  3,
  11,
  1,
  9,
  15,
  7,
  13,
  5
}

local function plane(w, h)
  local tex = U.Texture2D(w, h, U.TextureFormat.RGBA32, false)
  tex.filterMode = U.FilterMode.Point
  tex.wrapMode = U.TextureWrapMode.Clamp
  local p = {
    tex = tex,
    w = w,
    h = h,
    blank = clear:rep(w),
    rows = {},
    packed = {}
  }
  for y = -h // 2, h // 2 - 1 do
    p.rows[y] = {lo = w, hi = 0}
  end
  return p
end

local function put(p, x, y, color)
  local row = p.rows[y]
  local i = x + p.w // 2 + 1
  if not row or i < 1 or i > p.w then
    return
  end
  if i < row.lo then
    row.lo = i
  end
  if i > row.hi then
    row.hi = i
  end
  row[i] = color
end

function Altar.image(ui, key, tex, left, top, w, h, sx, sy, premultiplied)
  local l = ui.layout
  local k = l.size / 576
  local x, y = max(0, left), max(0, top)
  local width, height = min(576, left + w) - x, min(576, top + h) - y
  if width <= 0 or height <= 0 then
    return
  end
  ui:image(key, tex, l.x + x * k, l.y + y * k, width * k, height * k, sx + x - left, sy + y - top, width, height, false, premultiplied)
end

local function show(ui, p, key, x, y)
  local half = p.h // 2
  local blank = p.blank
  local dirty = false
  for y = -half, half - 1 do
    local row = p.rows[y]
    local lo, hi = row.lo, row.hi
    local bytes = blank
    if lo <= hi then
      dirty = true
      for i = lo, hi do
        if not row[i] then
          row[i] = clear
        end
      end
      bytes = blank:sub(1, 4 * (lo - 1)) .. table.concat(row, "", lo, hi) .. blank:sub(4 * hi + 1)
      for i = lo, hi do
        row[i] = clear
      end
      row.lo, row.hi = p.w, 0
    end
    p.packed[half - y] = bytes
  end
  if not dirty then
    return
  end
  p.tex:LoadRawTextureData(table.concat(p.packed))
  p.tex:Apply(false, false)
  Altar.image(ui, key, p.tex, x - p.w / 2, y - half, p.w, p.h, 0, 0, true)
end

local function line(p, x, y, ex, ey, c, alpha)
  x, y, ex, ey = floor(x), floor(y), floor(ex), floor(ey)
  local dx, dy = abs(ex - x), -abs(ey - y)
  local sx, sy = x < ex and 1 or -1, y < ey and 1 or -1
  local err = dx + dy
  while true do
    if not alpha or alpha * 16 > bayer[1 + y % 4 * 4 + x % 4] + 0.5 then
      put(p, x, y, c)
    end
    if x == ex and y == ey then
      return
    end
    local e = 2 * err
    if dy <= e then
      err = err + dy
      x = x + sx
    end
    if dx >= e then
      err = err + dx
      y = y + sy
    end
  end
end

local function scan(p, y, left, right, c)
  local row = p.rows[y]
  if not row then
    return
  end
  local a, b = max(1, left + p.w // 2 + 1), min(p.w, right + p.w // 2 + 1)
  if a > b then
    return
  end
  row.lo, row.hi = min(row.lo, a), max(row.hi, b)
  for i = a, b do
    row[i] = c
  end
end

local function ellipse(p, x, y, rx, ry, c)
  for j = ceil(y - ry - 0.5), floor(y + ry - 0.5) do
    local dx = rx * sqrt(max(0, 1 - ((j + 0.5 - y) / ry) ^ 2))
    scan(p, j, ceil(x - dx - 0.5), floor(x + dx - 0.5), c)
  end
end

local function poly(p, pts, c)
  local low, high = math.huge, -math.huge
  for _, v in ipairs(pts) do
    low, high = min(low, v[2]), max(high, v[2])
  end
  local edges = {}
  for y = floor(low), ceil(high) - 1 do
    local prev, q = pts[#pts], y + 0.5
    for _, v in ipairs(pts) do
      if q < v[2] ~= (q < prev[2]) then
        edges[#edges + 1] = ceil(v[1] + (q - v[2]) * (prev[1] - v[1]) / (prev[2] - v[2]) - 0.5)
      end
      prev = v
    end
    table.sort(edges)
    for i = 1, #edges - 1, 2 do
      scan(p, y, edges[i], edges[i + 1] - 1, c)
    end
    for i = #edges, 1, -1 do
      edges[i] = nil
    end
  end
end

local function star(p, x, y, w, h, n, c)
  poly(p, {
    {
      x,
      y - h
    },
    {
      x + n,
      y - n
    },
    {
      x + w,
      y
    },
    {
      x + n,
      y + n
    },
    {
      x,
      y + h
    },
    {
      x - n,
      y + n
    },
    {
      x - w,
      y
    },
    {
      x - n,
      y - n
    }
  }, c)
end

local function illuminate(p, x, y, r, c, k)
  local cr, cg, cb = c:byte(1, 3)
  for j = floor(y - r), ceil(y + r) - 1 do
    local row = p.rows[j]
    local dy = (j + 0.5 - y) / r
    for i = floor(x - r), ceil(x + r) - 1 do
      local d = ((i + 0.5 - x) / r) ^ 2 + dy * dy
      if d < 1 then
        local a = (1 - sqrt(d)) ^ 2 * k
        if 0.004 < a and row then
          local red, green, blue, alpha = (row[i + p.w // 2 + 1] or clear):byte(1, 4)
          put(p, i, j, string.char(min(255, red + floor(cr * a)), min(255, green + floor(cg * a)), min(255, blue + floor(cb * a)), alpha))
        end
      end
    end
  end
end

local function grain(p, x, y, r)
  x, y = round(x), round(y)
  if 1.4 <= r then
    ellipse(p, x, y, r + 0.35, max(1, r * 0.8), eye[4])
    put(p, x - 1, y, eye[6])
  else
    put(p, x, y + 1, eye[4])
  end
  put(p, x, y, eye[1 <= r and 7 or 6])
end

local dust = {}
for i = 0, 105 do
  dust[i + 1] = {
    start = noise(i + 124) * 0.44 - 0.045,
    span = 0.21 + noise(i + 223) * 0.3,
    angle = i * 2.39996,
    bend = 0.64 + noise(i + 254) * 1.54,
    reach = 26 + noise(i + 279) * 56,
    depth = 0.5 + 0.33 * noise(i + 306),
    size = noise(i + 347) > 0.69 and 1.7 or 0.75
  }
end

local function spiral(m, q)
  local a, r = m.angle + q * m.bend, m.reach * (1 - q * q)
  return r * cos(a), r * sin(a) * m.depth
end

local function stream(p, hx, hy, t)
  local dx, dy = -hx, 5 - hy
  local len = sqrt(dx * dx + dy * dy)
  if len < 12 or t <= 0.1 or 0.65 <= t then
    return
  end
  for i = 0, 21 do
    local age = (t - 0.1 - i % 8 * 0.046 - floor(i / 8) * 0.017) / (0.16 + i % 3 * 0.026)
    if 0 < age and age < 1 then
      local function point(f)
        local q = 0.1 + 0.9 * f * f
        
        local bend = sin(pi * q) * (sin(i * 2.4) * 11 + 4 * cos(q * 5 + i))
        return round(hx + q * dx - dy / len * bend), round(hy - 5 + q * dy + dx / len * bend)
      end
      
      local a, b = point(age)
      local x, y = point(max(0, age - 0.15))
      local n = max(1, abs(x - a), abs(y - b))
      for j = 0, n - 1 do
        put(p, round(x + (a - x) * j / n), round(y + (b - y) * j / n), eye[i % 3 == 0 and 2 or 3])
      end
      put(p, a - 1, b, eye[4])
      if i % 4 == 0 then
        put(p, a + 1, b, eye[4])
      end
      put(p, a, b, eye[i % 4 == 0 and 7 or 6])
    end
  end
end

local plumes = {}
for _, i in ipairs({
  1,
  2,
  3,
  4,
  6,
  10
}) do
  local a = i * 2.39996 + (noise(i + 971) - 0.5) * 0.6
  local ground = i < 4
  local birth = ground and noise(i + 965) * 0.035 or 0.045 + noise(i + 987) * 0.17
  plumes[#plumes + 1] = {
    ground = ground,
    birth = birth,
    life = min(1 - birth, (ground and 0.54 or 0.66) + noise(i + 921) * 0.24),
    dx = cos(a),
    dy = sin(a),
    reach = 49 + noise(i + 20) * 40,
    width = 12 + noise(i + 9) * 10,
    bend = (noise(i + 84) - 0.5) * 43,
    rise = ground and 3 or 10 + noise(i + 89) * 17,
    seed = i * 3.1,
    side = i % 2 == 1 and 1 or -1,
    stop = i == 10 and 0.33 or 1
  }
end
table.sort(plumes, function(a, b)
  if a.ground ~= b.ground then
    return a.ground
  end
  return a.dy < b.dy
end)

local function body(p, x, y, r, roll, side, glint)
  for j = 0, 2 do
    local a = roll + j * 2.05
    local bx, by = x + cos(a) * r * 0.56, y + sin(a) * r * 0.44
    ellipse(p, bx, by, r * 0.8, r * 0.64, mist[1])
    ellipse(p, bx - side * r * 0.14, by - r * 0.17, r * 0.65, r * 0.49, mist[3])
    ellipse(p, bx + side * r * 0.15, by + r * 0.1, r * 0.52, r * 0.4, mist[2])
    if glint and j == 1 then
      line(p, bx - side * r * 0.55, by - r * 0.28, bx - side * r * 0.19, by - r * 0.54, mist[4])
    end
  end
end

local function plume(p, m, t)
  if t <= 0 or t >= m.stop then
    return
  end
  local remaining = m.stop < 1 and smooth((m.stop - t) / 0.24) or 1
  local swell = sin(pi * t) ^ 0.72
  local r = m.width * swell * (m.ground and 0.71 or 0.92) * remaining
  if r < 0.7 then
    return
  end
  local travel = 1 - (1 - t) ^ 2.3
  local drift, distance = m.bend * sin(pi * travel), 5 + m.reach * travel
  local x, y = m.dx * distance - m.dy * drift, (m.dy * distance + m.dx * drift) * 0.66 - m.rise * t
  local roll, side = m.seed + t * (m.ground and 2.1 or 3.3), m.side
  local tail = distance * (0.52 + 0.14 * sin(m.seed)) * max(0, 1 - t ^ 3 * 2) * remaining
  if 2 < tail then
    local edge, ridge = {}, {}
    for j = 0, 9 do
      local f = j / 9
      local width = r * 0.5 * (1 - f) ^ 0.82
      local sweep = sin(pi * f) * r * (0.72 * sin(roll) + 0.27 * sin(f * 6 + roll))
      local a, b = x - m.dx * tail * f - m.dy * sweep, y - m.dy * 0.66 * tail * f + m.dx * sweep * 0.66
      edge[j + 1] = {
        a - m.dy * width,
        b + m.dx * 0.66 * width
      }
      ridge[j + 1] = edge[j + 1]
      edge[20 - j] = {
        a + m.dy * width,
        b - m.dx * 0.66 * width
      }
      ridge[20 - j] = {
        a + m.dy * width * 0.38,
        b - m.dx * 0.66 * width * 0.38 - 0.15 * width
      }
    end
    poly(p, edge, mist[2])
    poly(p, ridge, mist[3])
  end
  local trail = r * (0.79 + 0.12 * sin(m.seed)) * max(0, 1 - t * t * 1.45)
  if 0.7 < trail then
    body(p, x - m.dx * (0.98 * r + 6 * t) - m.dy * side * 0.35 * r, y - m.dy * 0.69 * r + m.dx * side * 0.35 * r + 3 * swell, trail, roll - 1, -side)
  end
  body(p, x, y, r, roll, side, not m.ground)
end

local peak, irisSpan = 0.635, 0.82
Altar.bloom = peak * irisSpan

local function behind(p, hx, hy, t)
  stream(p, hx, hy, t)
  for _, m in ipairs(dust) do
    local q = (t - m.start) / m.span
    if 0 < q and q < 1 then
      local x, y = spiral(m, q)
      local a, b = spiral(m, max(0, q - 0.065))
      line(p, a, b, x, y, eye[0.55 < q and 3 or 2])
      grain(p, x, y, m.size)
    end
  end
  local u = (t - peak) / (1 - peak)
  if u <= 0 or 1 <= u then
    return
  end
  for _, m in ipairs(plumes) do
    plume(p, m, (u - m.birth) / m.life)
  end
  if u < 0.27 then
    local f = sin(pi * u / 0.27)
    local w, h, n = 46 * f, 26 * f, 5 * f
    star(p, 0, 0, w, h, n, eye[4])
    line(p, -w * 0.83, 0, w * 0.83, 0, eye[5])
    line(p, 0, -h * 0.78, 0, h * 0.78, eye[5])
    ellipse(p, 0, 0, 1 + n, 1 + n * 0.65, eye[5])
    line(p, -n * 0.65, 0, n * 0.65, 0, eye[6])
  end
end

local function flight(m, t)
  local radius, side = 7 + m.reach * (1 - (1 - t) ^ 2.3), m.skew * sin(pi * t)
  return radius * m.dx - side * m.dy, (radius * m.dy + side * m.dx) * 0.66 - m.lift * t * t
end

local grains, first, last, landing = {}, 2, 0
for i = 0, 77 do
  local a = i * 2.39996 + (noise(i + 551) - 0.5) * 0.28
  local reach, birth = 50 + 90 * noise(i + 706), noise(i + 601) * 0.31
  local recall = 0.756 + noise(i + 512) * 0.082
  local land = recall + 0.34 + 0.06 * reach / 140 + 0.105 * noise(i + 413)
  local m = {
    dx = cos(a),
    dy = sin(a),
    reach = reach,
    lift = 3 + noise(i + 850) * 13,
    birth = birth,
    life = min(1 - birth, 0.44 + 0.53 * noise(i + 640)),
    skew = (noise(i + 795) - 0.5) * 26,
    recall = recall,
    land = land,
    ax = round((noise(i + 196) - 0.5) * 25),
    ay = round(-8 + noise(i + 379) * 23),
    turn = (noise(i + 563) - 0.5) * 40,
    arch = 8 + noise(i + 765) * 18,
    star = i % 7 == 0,
    size = 0.65 + 2.5 * noise(i + 924)
  }
  m.x, m.y = flight(m, 1)
  if first > land then
    first, landing = land, m
  end
  last = max(last, land)
  grains[i + 1] = m
end
Altar.first = first
local stars = {
  {
    landing.ax,
    landing.ay,
    0,
    260,
    7
  },
  {
    -19,
    -6,
    58,
    282,
    8
  },
  {
    14,
    10,
    106,
    212,
    4
  },
  {
    21,
    -17,
    175,
    305,
    7
  },
  {
    -13,
    14,
    228,
    210,
    4
  },
  {
    -9,
    -27,
    316,
    275,
    6
  }
}

local function outbound(p, m, t)
  local x, y = flight(m, t)
  local size = round(m.size * (1 - min(t, 0.72)) ^ 0.8)
  if 0 < size then
    local tx, ty = flight(m, max(0, t - 0.055))
    line(p, tx, ty, x, y, eye[t < 0.5 and 4 or 3])
    if m.star then
      line(p, x - size * 2, y, x + size * 2, y, eye[4])
      line(p, x, y - size * 3, x, y + size * 3, eye[5])
    end
  end
  grain(p, x, y, max(size, m.size * 0.5))
end

local function arc(m, ex, ey, q)
  local k = q * q * (5 - q * (6 - 2 * q))
  local sway = sin(pi * k)
  return m.x + (ex - m.x) * k - m.dy * m.turn * sway, m.y + (ey - m.y) * k + (m.dx * m.turn * 0.66 - m.arch) * sway
end

local function returning(p, m, ex, ey, t)
  local x, y = arc(m, ex, ey, t)
  local tx, ty = arc(m, ex, ey, max(0, t - 0.023))
  line(p, tx, ty, x, y, eye[t < 0.4 and 3 or 4])
  if m.star and 0.19 < t and t < 0.83 then
    local arm = round(1 + 2 * sin(pi * t) ^ 2)
    line(p, x - arm + 1, y, x + arm - 1, y, eye[5])
    line(p, x, y - arm, x, y + arm, eye[5])
  end
  grain(p, x, y, m.size * (0.53 + 0.24 * sin(pi * t)))
end

local function contact(p, x, y, glow, flash, quiet)
  local a = glow * (quiet and 0.45 or 1)
  if 0.004 < a and p.rows[y] then
    local r, g, b, alpha = (p.rows[y][x + p.w // 2 + 1] or clear):byte(1, 4)
    put(p, x, y, string.char(floor(255 * a + r * (1 - a)), floor(246 * a + g * (1 - a)), floor(255 * a + b * (1 - a)), floor(255 * a + alpha * (1 - a))))
  end
  if flash and not quiet then
    local r = round(2 * glow)
    line(p, x - r, y, x + r, y, eye[5], glow)
    line(p, x, y, x, y, eye[7], glow)
    p.lights[#p.lights + 1] = {
      x,
      y,
      3 + 3 * glow,
      eye[4],
      glow * 0.38
    }
  end
end

local function blessing(p, hx, hy, t, span, quiet)
  p.lights = {}
  if t < last + 0.045 then
    local expansion = (t - Altar.bloom) / (0.74 - Altar.bloom)
    for i, m in ipairs(grains) do
      if t < m.recall then
        if not quiet and expansion > m.birth then
          outbound(p, m, min(1, (expansion - m.birth) / m.life))
        end
      elseif t < m.land then
        if not quiet then
          returning(p, m, hx + m.ax, hy + m.ay, (t - m.recall) / (m.land - m.recall))
        end
      elseif t < m.land + 0.045 and (not quiet or (i - 1) % 8 == 0) then
        contact(p, hx + m.ax, hy + m.ay, 1 - (t - m.land) / 0.045, m.star, quiet)
      end
    end
  end
  local age = (t - first) * span
  for i, s in ipairs(stars) do
    local u = quiet and age / 265 or (age - s[3]) / s[4]
    if 0 < u and u < 1 and (not quiet or i == 2) then
      local pulse = u < 0.22 and smooth(u / 0.22) or 1 - smooth((u - 0.22) / 0.78)
      local r = round((quiet and 4 or s[5]) * pulse)
      if 0 < r then
        local x, y = hx + s[1], round(hy + s[2] - (quiet and 0 or 3 * smooth(u)))
        local w = max(1, round(r * 0.73))
        p.lights[#p.lights + 1] = {
          x,
          y,
          r + 5,
          gold[1],
          pulse * (quiet and 0.12 or 0.28)
        }
        star(p, x, y, w, r, 5 <= r and 2 or 1, gold[1])
        line(p, x, y - r + 1, x, y + r - 1, gold[2])
        line(p, x - w + 1, y, x + w - 1, y, gold[2])
        if 5 <= r then
          line(p, x - 1, y, x + 1, y, gold[3])
          line(p, x, y - 2, x, y + 2, gold[3])
        else
          put(p, x, y, gold[2 < r and 3 or 0])
        end
      end
    end
  end
  for _, v in ipairs(p.lights) do
    illuminate(p, v[1], v[2], v[3], v[4], v[5])
  end
end

function Altar.start(world, p, now, span, quiet)
  local state = world.state
  local pos = state.pos
  local look = require("UIBSTower/Board").battleFacing(pos, p, {-1, 0})
  local backstep = -12
  if pos == p then
    local side = (state.facing or {})[1]
    if not side or side == 0 then
      side = -1
    end
    look, backstep = {side, 0}, 12
    for _, dir in ipairs({
      {
        -side,
        0
      },
      {side, 0},
      {0, 1},
      {0, -1}
    }) do
      local x, y = pos % 8 + dir[1], pos // 8 + dir[2]
      local q = x + 8 * y
      if 0 <= x and x < 8 and 0 <= y and y < 8 and world:canTransit(world:tile(q), q) then
        look, backstep = {
          -dir[1],
          -dir[2]
        }, 40
        break
      end
    end
  end
  return {
    p = p,
    start = now,
    span = span,
    reduced = quiet,
    look = look,
    backstep = backstep,
    duration = max((last + 0.045) * span, first * span + (quiet and 265 or 591), last * span + (quiet and 0 or 190))
  }
end

function Altar.release(v)
  if not v then
    return
  end
  if v.front then
    U.Object.Destroy(v.front.tex)
    v.front = nil
  end
  if v.back then
    U.Object.Destroy(v.back.tex)
    v.back = nil
  end
end

local function pose(v, ms)
  if v.reduced then
    return 0, 0, 0
  end
  local enter = smooth(ms / min(260, v.span * 0.22))
  local leave = smooth((ms - last * v.span) / 190)
  local travel = round(v.backstep * enter * (1 - leave))
  local age = (ms - Altar.bloom * v.span) / min(158, v.span * 0.17)
  local kick = 0 <= age and age < 1 and round(4 * cos(age * pi * 6) * (1 - age) ^ 1.25) or 0
  local lift = 0 <= age and age < 0.4 and -round(2 * (1 - age / 0.4)) or 0
  local step = ms < last * v.span and enter or leave
  return -v.look[1] * (travel + kick), -v.look[2] * (travel + kick) + lift, step < 1 and floor(step * 8) or 0
end

function Altar.draw(ui, s, sheet)
  local v = s.offering
  local pos = s.world.state.pos
  local x, y = v.p % 8 * 72 + 36, v.p // 8 * 72 + 25
  local frames = s.data.config.heroes[s.data.config.heroes.active].framesPerStep
  ui:boardMotion(v, function(layer)
    if s.offering ~= v then
      return
    end
    local ms = s.elapsedMs - v.start
    local progress = ms / v.span
    local ox, oy, frame = pose(v, ms)
    local hx, hy = pos % 8 * 72 + 36 + ox - x, pos // 8 * 72 + 36 + oy - y
    local t = progress / irisSpan
    if ui.sortBoard and ui.boardLayers then
      ui.boardLayer = ui.boardLayers.hero
    end
    if t < 1 then
      if t >= peak then
        sheet(ui, "OfferingIris", "altarIris", x, y + 11, t, v.reduced)
      end
      if not v.reduced then
        v.back = v.back or plane(224, 192)
        behind(v.back, hx, hy, t)
        show(ui, v.back, "OfferingDust", x, y)
      end
      if t < peak then
        sheet(ui, "OfferingIris", "altarIris", x, y + 11, t, v.reduced)
      end
    end
    ui:hero(s.world, nil, nil, frame / frames, {
      facing = v.look,
      ox = ox,
      oy = oy,
      walking = 0 < frame
    })
    ui.boardLayer = layer
    if progress >= Altar.bloom and (not v.reduced or progress >= first) then
      v.front = v.front or plane(320, 240)
      blessing(v.front, hx, hy, progress, v.span, v.reduced)
      show(ui, v.front, "OfferingReturn", x, y)
    end
  end)
end

return Altar
