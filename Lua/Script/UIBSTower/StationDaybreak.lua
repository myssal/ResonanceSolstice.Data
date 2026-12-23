local U = CS.UnityEngine
local Dawn = {}
local floor, ceil, abs, sin, cos, sqrt = math.floor, math.ceil, math.abs, math.sin, math.cos, math.sqrt
local char, concat = string.char, table.concat
local path = "BSTower/config/station-daybreak.json"

local function round(x)
  return floor(x + 0.5)
end

local function sat(x)
  return x < 0 and 0 or 1 < x and 1 or x
end

local function ease(x)
  x = sat(x)
  return x * x * (3 - 2 * x)
end

local function mix(a, b, f)
  local r, g, k = a >> 16, a >> 8 & 255, a & 255
  return floor(r + ((b >> 16) - r) * f) << 16 | floor(g + ((b >> 8 & 255) - g) * f) << 8 | floor(k + ((b & 255) - k) * f)
end

local colors = {
  4543848,
  8690595,
  14270367,
  16044440,
  16770995,
  16774094,
  16775916
}
local ramp = {}
for i = 0, 255 do
  local t = i * 6 / 255
  local v = mix(colors[floor(t) + 1], colors[math.min(7, floor(t) + 2)], t - floor(t))
  ramp[i] = char(v >> 16, v >> 8 & 255, v & 255, 255)
end

local function normals(radius)
  local out = {}
  for y = -radius, radius do
    for x = -radius, radius do
      local nx, ny = x / radius, y / radius
      local r = sqrt(nx * nx + ny * ny)
      if r <= 1 + 0.25 / radius and 0.16 <= r then
        local nz = sqrt(math.max(0, 1 - r * r))
        local skyY = 2 * ny * nz
        out[#out + 1] = {
          x,
          y,
          nx,
          ny,
          r,
          8.3 * nz + 2.2 * ny,
          0.016 + 0.73 * (1 - nz) ^ 2,
          skyY - 0.61 - 0.32 * nx * nz,
          sat((-skyY - 0.3) * 1.6) * r,
          1 / (1 + ((r - 0.91) / 0.059) ^ 2),
          1 / (1 + ((r - 0.84) / 0.063) ^ 2),
          sat(radius + 0.55 - r * radius)
        }
      end
    end
  end
  return out
end

local function bubble(plot, film, cx, cy, sunX, sunY, direct, angle, glints)
  local length = sqrt(sunX * sunX + sunY * sunY)
  local lx, ly = sunX / length, sunY / length
  local drift, shine = 0.62 * sin(angle), (0.47 + 0.53 * direct) * (0.89 + 0.11 * sin(angle * 2.3))
  local veil = (0.72 + 0.28 * cos(angle)) * (0.87 - 0.3 * direct)
  for _, n in ipairs(film) do
    local along, across = n[3] * lx + n[4] * ly, n[4] * lx - n[3] * ly
    local face = along / n[5]
    local h = 1.5 + 1.5 * sin(n[6] + 1.5 * across + drift)
    local rgb = h < 1 and mix(9682625, 8558765, h) or h < 2 and mix(8558765, 13738921, h - 1) or mix(13738921, 15448700, h - 2)
    local horizon = (n[8] - 0.05 * drift) / 0.15
    local ribbon = n[4] > 0 and 1 / (1 + horizon * horizon) or 0
    local alpha = veil * (n[7] * (0.35 + 0.65 * abs(face)) + 0.19 * ribbon * n[5] + 0.17 * n[9])
    rgb = mix(rgb, 11456984, 0.65 * n[9])
    local spotDistance = ((along - 0.72) / 0.093) ^ 2 + ((across - 0.1 * drift) / 0.146) ^ 2
    local crescent = sat((face - 0.16) / 0.84) ^ 2 * n[10]
    local lip = sat((-face - 0.54) / 0.46) * n[11]
    local caustic = sat(1 - ((along + 0.77) / 0.09) ^ 2 - ((across - 0.26) / 0.19) ^ 2)
    local ray = sat(1 - abs(across + 0.37 + drift * 0.16) * 7.4)
    local bow = ray * sat((n[5] - 0.54) * 2.6) * (0.3 + 0.7 * direct)
    local light = shine * sat(1.72 / (1 + spotDistance) ^ 2 + 1.17 * crescent + 0.58 * lip + 0.78 * caustic + 0.75 * bow)
    local disc = sat(1 - spotDistance * 1.7) * (0.35 + 0.65 * direct)
    rgb = mix(mix(rgb, 16769186, sat(light * 2.6)), 16777211, sat((light - 0.21) * 1.85 + disc))
    alpha = round(255 * sat(alpha + light * 1.25 + disc) * n[12]) * glints
    if 0.5 <= alpha then
      plot(cx + n[1], cy + n[2], rgb, alpha / 255)
    end
  end
end

local function texture(w, h)
  local t = U.Texture2D(w, h, U.TextureFormat.RGBA32, false)
  t.wrapMode = U.TextureWrapMode.Clamp
  t.filterMode = U.FilterMode.Point
  return t
end

local function upload(tex, raw)
  tex:LoadRawTextureData(raw)
  tex:Apply(false, false)
end

local sunY, slope, scale, centre = -4.8, 0.525, 896, 1536
local span, axis = ceil(math.pi * 0.5 * scale), math.atan(slope)

local function gap(x)
  return math.exp(-x * x)
end

local sky, openings, silk = {}, {}, {}
for i = 0, 2 * centre do
  local a = ((i - centre) / scale + axis) * 6.12
  sky[i] = 0.255 * gap((a - 0.045) / 0.92) + 0.074 * gap((a + 0.84) / 0.49)
  openings[i] = 0.162 * gap((a + 0.78) / 0.221) + 0.266 * gap((a + 0.15) / 0.226) + 0.127 * gap((a - 0.42) / 0.114) + 0.055 * gap((a - 0.69) / 0.21)
  silk[i] = 0.045 * gap((a + 1.16) / 0.077) + 0.103 * gap((a + 0.84) / 0.045) + 0.102 * gap((a + 0.525) / 0.082) + 0.031 * gap((a + 0.342) / 0.027) + 0.098 * gap((a + 0.275) / 0.038) + 0.12 * gap((a + 0.136) / 0.066) + 0.089 * gap((a - 0.041) / 0.033) + 0.123 * gap((a - 0.173) / 0.089) + 0.05 * gap((a - 0.31) / 0.03) + 0.092 * gap((a - 0.49) / 0.046) + 0.03 * gap((a - 0.66) / 0.036)
end

local function layer(strength, profile, turn, gain)
  local shift = turn * scale
  local offset = floor(shift)
  local frac = shift - offset
  for i = centre - span, centre + span do
    local j = i + offset
    strength[i] = gain * (profile[j] + frac * (profile[j + 1] - profile[j]))
  end
end

local function direction(dx, dy)
  return round(centre + scale * math.atan(dx, dy))
end

local function render(fx, t)
  local w, sw = fx.w, fx.sw
  local aspect, sunX = w / 540, fx.sunX
  local pulse = ease(t)
  local drift = 0.4
  local rayTime = 0.5 + (t - 0.5) * drift
  local turn, ambient = (pulse - 0.5) * 0.033 * drift, 0.028 + 0.17 * pulse
  local haze, rays, threads, field = fx.haze, fx.rays, fx.threads, fx.radiance
  layer(haze, sky, turn * 0.61, 1)
  layer(rays, openings, turn, 0.85 + 0.15 * sin(5 * rayTime + 0.2))
  layer(threads, silk, turn * 1.16, 0.76 + 0.24 * sin(5.5 * rayTime - 1.7))
  
  local function exposure(y)
    local d = 1 - y
    return ambient + 0.205 * d + 0.125 * d * d, 0.47 + 0.76 * d, 0.79 + 0.26 * d, 0.88 + 0.38 * d
  end
  
  local function light(x, y)
    local i = direction((x - sunX) * aspect, y - sunY)
    local base, fog, beam, sheen = exposure(y)
    return sat(base + haze[i] * fog + rays[i] * beam + threads[i] * sheen)
  end
  
  local pixels, rows, angles = fx.pixels, fx.rows, fx.angles
  for y = 0, 134 do
    local base, fog, beam, sheen = exposure((y + 0.5) / 135)
    for i = y * sw, (y + 1) * sw - 1 do
      local j = angles[i]
      field[i] = base + haze[j] * fog + rays[j] * beam + threads[j] * sheen
    end
  end
  for i = 1, #fx.data.dust, 6 do
    local m = fx.data.dust[i]
    local z = m[3]
    local angle = m[4] + t * (1.2 + z * 2.3)
    local x = round((m[1] * (w + 50) - 25 + (11 + z * 46) * (t * m[5] + 0.47 * sin(angle))) * sw / w)
    local y = round((m[2] * 600 - 30 - (9 + z * 35) * t + (3 + z * 10) * cos(angle)) * 0.25)
    local radius, gain = 2.5 + z * 8.5, (0.026 + 0.048 * z) * (0.73 + 0.27 * sin(angle * 1.7))
    local rr, d = 1 / (radius * radius), ceil(radius)
    for j = math.max(0, y - d), math.min(134, y + d) do
      local dy = (j - y) * (j - y)
      for k = math.max(0, x - d), math.min(sw - 1, x + d) do
        local q = 1 - ((k - x) * (k - x) + dy) * rr
        if 0 < q then
          field[j * sw + k] = field[j * sw + k] + q * q * gain
        end
      end
    end
  end
  for y = 0, 134 do
    local start = 0.52 + 0.16 * (y + 0.5) / 135
    local wash = ease((t - start) / (1 - start))
    for x = 1, sw do
      local v = field[y * sw + x - 1]
      pixels[x] = ramp[round(255 * (v + (1 - v) * wash))] or ramp[255]
    end
    rows[135 - y] = concat(pixels)
  end
  upload(fx.field, concat(rows))
  local glints = ease(t / 0.18) * (1 - ease((t - 0.7) / 0.28))
  if glints <= 0 then
    return false
  end
  local lines = fx.lines
  
  local function plot(x, y, c, a)
    if x < 0 or x >= w or y < 0 or 540 <= y then
      return
    end
    local line = lines[540 - y]
    local previous = line[x]
    local r, g, b = (c >> 16) * a, (c >> 8 & 255) * a, (c & 255) * a
    if previous then
      local f = 1 - a
      r = r + (previous >> 24) * f
      g = g + (previous >> 16 & 255) * f
      b = b + (previous >> 8 & 255) * f
      a = a + (previous & 255) * f / 255
    end
    line[x] = round(r) << 24 | round(g) << 16 | round(b) << 8 | round(255 * a)
  end
  
  for _, m in ipairs(fx.data.dust) do
    local z, size = m[3], m[6]
    local angle = m[4] + t * (1.2 + z * 2.3)
    local x = m[1] * (w + 50) - 25 + (11 + z * 46) * (t * m[5] + 0.47 * sin(angle))
    local y = m[2] * 600 - 30 - (9 + z * 35 + (5 <= size and 39 or 0)) * t + (3 + z * 10) * cos(angle)
    if -26 <= x and x <= w + 26 and -26 <= y and y <= 566 then
      local lit = light(x / w, y / 540)
      if 5 <= size then
        bubble(plot, fx.films[size - 4], round(x), round(y), w * sunX - x, sunY * 540 - y, ease((lit - 0.2) / 0.59), angle, glints * (0.55 + 0.45 * ease((z - 0.9) / 0.086)) * (0.61 + 0.39 * ease((lit - 0.25) / 0.45)))
      else
        local alpha = glints * (0.15 + 0.85 * ease((lit - 0.28) / 0.42)) * (size < 2 and 0.86 + 0.12 * cos(angle) or 0.73 + 0.21 * cos(angle))
        for _, p in ipairs(fx.data.stamps[size + 1]) do
          plot(round(x) + p[1], round(y) + p[2], 16776690, alpha)
        end
      end
    end
  end
  local keys, parts = fx.keys, fx.parts
  for y, line in ipairs(lines) do
    local n = 0
    for x in pairs(line) do
      n = n + 1
      keys[n] = x
    end
    for i = #keys, n + 1, -1 do
      keys[i] = nil
    end
    table.sort(keys)
    local at, k = 0, 0
    for _, x in ipairs(keys) do
      if x > at then
        k = k + 1
        parts[k] = fx.empty:sub(1, (x - at) * 4)
      end
      local v = line[x]
      line[x] = nil
      k = k + 1
      parts[k] = char(v >> 24, v >> 16 & 255, v >> 8 & 255, v & 255)
      at = x + 1
    end
    k = k + 1
    parts[k] = fx.empty:sub(1, (w - at) * 4)
    fx.overlay[y] = concat(parts, "", 1, k)
  end
  upload(fx.dust, concat(fx.overlay))
  return true
end

function Dawn.release(screen, all)
  local fx = screen.stationDawn
  if not fx or not all and fx.used == screen.bossDraw then
    return
  end
  for _, id in ipairs({
    "LastDawnField",
    "LastDawnDust"
  }) do
    local n = screen.nodes[id]
    if n then
      n.graphic.texture = nil
    end
  end
  U.Object.Destroy(fx.field)
  U.Object.Destroy(fx.dust)
  screen.stationDawn = nil
end

function Dawn.draw(screen, session)
  local l = screen.layout
  local w = math.max(2, 2 * round(270 * l.width / l.height))
  local fx = screen.stationDawn
  if not fx or fx.w ~= w then
    Dawn.release(screen, true)
    local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    local data = screen.data.decode(read(ResManager, path, screen.key, false).text)
    ResManager:UnloadRes(path, false, screen.key)
    local sw = ceil(w / 4)
    fx = {
      w = w,
      sw = sw,
      field = texture(sw, 135),
      dust = texture(w, 540),
      data = data,
      films = {
        normals(7),
        normals(12),
        normals(17),
        normals(24)
      },
      pixels = {},
      rows = {},
      lines = {},
      radiance = {},
      haze = {},
      rays = {},
      threads = {},
      empty = string.rep("\000", w * 4),
      keys = {},
      parts = {},
      overlay = {}
    }
    fx.angles = {}
    local aspect = w / 540
    fx.sunX = 0.68 - sunY * slope / aspect
    for y = 0, 134 do
      for x = 0, sw - 1 do
        fx.angles[y * sw + x] = direction(((x + 0.5) / sw - fx.sunX) * aspect, (y + 0.5) / 135 - sunY)
      end
    end
    for y = 1, 540 do
      fx.lines[y] = {}
    end
    screen.stationDawn = fx
  end
  fx.used = screen.bossDraw
  screen:image("LastDawnField", fx.field, 0, 0, l.width, l.height)
  screen:image("LastDawnDust", fx.dust, 0, 0, l.width, l.height, nil, nil, nil, nil, nil, true)
  local field, dust = screen.nodes.LastDawnField, screen.nodes.LastDawnDust
  
  local function paint()
    local age = session.storyBeat.age
    if not fx.age or age < fx.age or age - fx.age >= 30 then
      fx.age = age
      local t = sat(age / 1900)
      fx.visible = render(fx, t)
      field.graphic.color = U.Color(1, 1, 1, ease(t / 0.25))
    end
    dust.go:SetActive(fx.visible)
  end
  
  paint()
  screen.animations[#screen.animations + 1] = paint
end

return Dawn
