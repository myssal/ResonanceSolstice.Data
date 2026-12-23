local E = {}
E.__index = E
local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local transparent = "\000\000\000\000"

local function round(x)
  return floor(x + 0.5)
end

local function byte(x)
  local lo = floor(x)
  if x - lo == 0.5 then
    return lo + lo % 2
  end
  return round(x)
end

local function random(i)
  local x = (i ~ 2654435769) * 2246822507 & 4294967295
  x = (x ~ x >> 13) * 3266489909 & 4294967295
  return ((x ~ x >> 16) & 4294967295) / 4294967296
end

local function smooth(u)
  return u * u * (3 - 2 * u)
end

local function noise(x, y, seed)
  local col, row = floor(x / 5), floor(y / 5)
  local u, v = smooth(x / 5 - col), smooth(y / 5 - row)
  local k = seed + col * 193 + row * 947
  local a, b = random(k), random(k + 947)
  local upper = a + (random(k + 193) - a) * u
  return upper + (b + (random(k + 1140) - b) * u - upper) * v
end

function E.new(film, raw, seed, dx, dy, boss, fragments)
  local l, t, r, b = film.w, film.h, -1, -1
  for y = 0, film.h - 1 do
    for x = 0, film.w - 1 do
      if 0 < raw:byte(((film.h - 1 - y) * film.w + x) * 4 + 4) then
        l = min(l, x)
        r = max(r, x)
        t = min(t, y)
        b = max(b, y)
      end
    end
  end
  if l > r then
    return
  end
  local w, h = r - l + 1, b - t + 1
  local self = setmetatable({
    x = film.x + l - 72,
    y = film.y + t - 72,
    w = w + 144,
    h = h + 144,
    sweep = boss and 390 or 232,
    tail = boss and 350 or 290,
    rim = boss and 38 or 27,
    pixels = {},
    chips = {}
  }, E)
  local cx, cy = w * 0.5, h * 0.53
  local length = max(1, abs(dx) * w + abs(dy) * h)
  local first, last = math.huge, -math.huge
  local candidates = {}
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local offset = ((film.h - 1 - y - t) * film.w + x + l) * 4 + 1
      local red, green, blue, alpha = raw:byte(offset, offset + 3)
      if alpha ~= 0 then
        local along = ((x - cx) * dx + (y - cy) * dy) / length
        local side = (y - cy) * dx - (x - cx) * dy
        local at = along + 0.27 * abs(side) / max(w, h) + 0.23 * noise(x, y, seed) + 0.025 * random(seed + (y * w + x) * 4 * 73)
        local p = {
          x = x + 72,
          y = y + 72,
          at = at,
          red = red,
          green = green,
          blue = blue,
          alpha = alpha,
          rgba = raw:sub(offset, offset + 3)
        }
        self.pixels[#self.pixels + 1] = p
        if 112 <= alpha and 51 <= max(red, green, blue) then
          candidates[#candidates + 1] = p
        end
        first = min(first, at)
        last = max(last, at)
      end
    end
  end
  for _, p in ipairs(self.pixels) do
    p.at = self.sweep * ((p.at - first) / (last == first and 1 or last - first)) ^ 0.88
  end
  if #candidates == 0 then
    candidates = self.pixels
  end
  local count = min(#candidates, round(fragments * (boss and 4.4 or 2.5)))
  local distance = boss and 1.35 or 1
  for n = 0, count - 1 do
    local k = seed + n * 31
    local p = candidates[floor((n + random(k)) * #candidates / count) + 1]
    local weight, major = random(k + 1), n % 4 == 0
    local peel = (4 + weight * 6) * distance
    self.chips[#self.chips + 1] = {
      x = p.x,
      y = p.y,
      born = p.at,
      life = self.tail * (0.65 + 0.34 * random(k + 4)),
      size = major and 3 or n % 3 ~= 0 and 2 or 1,
      px = dx * peel,
      py = dy * peel,
      fall = (10 + random(k + 3) * (major and 24 or 17)) * distance,
      wind = (dx * (9 + weight * 16) + (random(k + 2) - 0.5) * 52) * distance,
      phase = random(k + 5) * 6.283,
      shrink = 0.33 + 0.13 * weight,
      flat = random(k + 6) < 0.45,
      rgba = string.char(p.red, p.green, p.blue, 255)
    }
  end
  self.blank = transparent:rep(self.w)
  self.lines, self.rows, self.empty = {}, {}, {}
  for x = 1, self.w do
    self.empty[x] = transparent
  end
  return self
end

function E:frame(age)
  local lines, rows, w, h = self.lines, self.rows, self.w, self.h
  local blank, empty = self.blank, self.empty
  for i = 1, h do
    rows[i] = blank
  end
  
  local function set(x, y, color)
    if x < 0 or y < 0 or x >= w or y >= h then
      return
    end
    local i = h - y
    local line = rows[i]
    if line == blank then
      line = table.move(empty, 1, w, 1, lines[i] or {})
      lines[i], rows[i] = line, line
    end
    line[x + 1] = color
  end
  
  if age < self.sweep then
    for _, p in ipairs(self.pixels) do
      local remaining = p.at - age
      if 0 < remaining then
        local color = p.rgba
        if remaining < self.rim then
          local glow = 0.16 * (1 - remaining / self.rim)
          color = string.char(byte(p.red + (255 - p.red) * glow), byte(p.green + (255 - p.green) * glow), byte(p.blue + (255 - p.blue) * glow), p.alpha)
        end
        set(p.x, p.y, color)
      end
    end
  end
  for _, p in ipairs(self.chips) do
    local u = (age - p.born) / p.life
    if 0 <= u and u < 1 then
      local peel, fall, wind = 1 - (1 - u) ^ 3, smooth(min(1, u / 0.68)), u * u * (2.1 - 1.1 * u)
      local sway = (math.sin(p.phase + u * 4.8) - math.sin(p.phase)) * wind
      local x = round(p.x + p.px * peel + p.wind * wind + 3 * sway)
      local y = round(p.y + p.py * peel + p.fall * fall + 2 * sway)
      local size = u < p.shrink and p.size or u < p.shrink + 0.27 and min(2, p.size) or 1
      for oy = 0, (p.flat and max(1, size - 1) or size) - 1 do
        for ox = 0, size - 1 do
          set(x + ox, y + oy, p.rgba)
        end
      end
    end
  end
  for y = 1, h do
    if rows[y] ~= blank then
      rows[y] = table.concat(rows[y])
    end
  end
  return table.concat(rows)
end

return E
