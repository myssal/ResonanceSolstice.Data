local M = {}
local converted = setmetatable({}, {__mode = "k"})

local function readback(texture, w, h)
  local U = CS.UnityEngine
  local previous = U.RenderTexture.active
  local target, copy
  local ok, bytes = pcall(function()
    target = U.RenderTexture.GetTemporary(w, h, 0, U.RenderTextureFormat.ARGB32)
    U.Graphics.Blit(texture, target)
    U.RenderTexture.active = target
    copy = U.Texture2D(w, h, U.TextureFormat.RGBA32, false)
    copy:ReadPixels(U.Rect(0, 0, w, h), 0, 0, false)
    return copy:GetRawTextureData()
  end)
  U.RenderTexture.active = previous
  if target then
    U.RenderTexture.ReleaseTemporary(target)
  end
  if copy then
    U.Object.Destroy(copy)
  end
  if not ok or type(bytes) ~= "string" or #bytes ~= w * h * 4 then
    error(("BSTower RGBA readback failed for %s (%dx%d, %s): %s"):format(tostring(texture.name), w, h, tostring(texture.format), ok and "invalid byte count" or tostring(bytes)))
  end
  return bytes
end

function M.rawPixels(texture)
  local F = CS.UnityEngine.TextureFormat
  local cached = converted[texture]
  if cached then
    return cached, F.RGBA32, 4
  end
  local w, h, fmt = texture.width, texture.height, texture.format
  local channels
  if fmt == F.RGB24 then
    channels = 3
  elseif fmt == F.RGBA32 or fmt == F.ARGB32 or fmt == F.BGRA32 then
    channels = 4
  end
  if channels and texture.isReadable ~= false then
    local ok, raw = pcall(function()
      return texture:GetRawTextureData()
    end)
    if ok and type(raw) == "string" then
      local size = w * h * channels
      if #raw == size then
        return raw, fmt, channels
      end
      if size < #raw and texture.mipmapCount > 1 then
        return raw:sub(1, size), fmt, channels
      end
    end
  end
  local bytes = readback(texture, w, h)
  converted[texture] = bytes
  return bytes, F.RGBA32, 4
end

function M.pixels(texture)
  local bytes, fmt, channels = M.rawPixels(texture)
  if channels == 3 then
    return (bytes:gsub("...", "%0\255"))
  elseif fmt == CS.UnityEngine.TextureFormat.ARGB32 then
    return (bytes:gsub("(.)(...)", "%2%1"))
  elseif fmt == CS.UnityEngine.TextureFormat.BGRA32 then
    return (bytes:gsub("(.)(.)(.)(.)", "%3%2%1%4"))
  end
  return bytes
end

local tile, side, pitch, rise = 72, 576, 578, 24
local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local invisible = string.char(0, 0, 0, 0)

local function clamp(v)
  return max(0, min(255, v))
end

local function hexColor(hex)
  return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
end

local base = {
  floorDark = {
    76,
    66,
    79
  },
  floorLight = {
    85,
    75,
    88
  },
  wall = {
    122,
    101,
    116
  }
}

function M.paletteOffset(kind, color)
  local r, g, b = hexColor(color)
  local origin = base[kind]
  return r - origin[1], g - origin[2], b - origin[3]
end

function M.stoneKey(f)
  if not f or f.library or f.terminalRoom or f.index >= 20 then
    return ""
  end
  return f.index >= 10 and "deep" or "dungeon"
end

function M.paletteReader(kind, color, stone)
  local dr, dg, db = M.paletteOffset(kind, color)
  local grade = stone and stone[kind]
  local gain, r0, g0, b0 = 1, 0, 0, 0
  if grade then
    gain, r0, g0, b0 = table.unpack(grade)
  end
  return function(r, g, b)
    return clamp(floor((r + dr) * gain - r0 + 0.5)), clamp(floor((g + dg) * gain - g0 + 0.5)), clamp(floor((b + db) * gain - b0 + 0.5))
  end
end

function M.material(raw, width, height, kind, color, stone, sliced)
  local channels = #raw / (width * height)
  assert(channels == 3 or channels == 4, "BSTower board importer requires RGB24/RGBA32")
  local grade = M.paletteReader(kind, color, stone)
  local pixels, topColors, faceColors = {}, {}, {}
  local cw, ch = floor(width * 0.75), floor(height * 2 / 3)
  
  local function colors(bank)
    local seen = {}
    return setmetatable({}, {
      __index = function(t, sample)
        local ar, ag, ab, aa = sample:byte(1, 4)
        local r, g, b = grade(ar, ag, ab)
        local c = aa == 0 and string.char(ar, ag, ab, 0) or string.char(r, g, b, aa or 255)
        t[sample] = c
        if bank and aa ~= 0 and not seen[c] then
          local cr, cg, cb = c:byte(1, 3)
          bank[#bank + 1] = {
            c = c,
            light = cr * 0.21 + cg * 0.72 + cb * 0.07,
            tint = cr - cb,
            index = #bank
          }
          seen[c] = true
        end
        return c
      end
    })
  end
  
  local caps = colors(kind == "wall" and topColors)
  local faces = kind == "wall" and colors(faceColors)
  local pattern = channels == 3 and "..." or "...."
  local stride = width * channels
  for y = 0, height - 1 do
    local start = (height - y - 1) * stride
    local row = raw:sub(start + 1, start + stride)
    if faces and y >= ch then
      pixels[y + 1] = row:sub(1, cw * channels):gsub(pattern, faces) .. row:sub(cw * channels + 1):gsub(pattern, caps)
    else
      pixels[y + 1] = row:gsub(pattern, caps)
    end
    if sliced and y % 24 == 23 then
      coroutine.yield()
    end
  end
  
  local function at(x, y)
    return pixels[y + 1]:sub(4 * x + 1, 4 * x + 4)
  end
  
  local mat = {
    width = width,
    height = height,
    rows = pixels,
    occlusion = stone and stone.occlusion
  }
  if kind ~= "wall" then
    return mat
  end
  local upright = width == 768 and 180 or width - cw
  
  function mat.cap(x, y, vertical)
    if vertical then
      return at(cw + x % upright, y % height)
    end
    return at(x % cw, y % ch)
  end
  
  function mat.face(x, course, dy)
    return at(x % cw, ch + course % ((height - ch) / 8) * 8 + dy)
  end
  
  local function shades(bank, shift)
    local tones = {
      table.unpack(bank)
    }
    table.sort(tones, function(a, b)
      return a.light < b.light or a.light == b.light and a.index < b.index
    end)
    local mapping = {}
    for _, v in ipairs(bank) do
      local target = v.light + shift
      local lo, hi = 1, #tones + 1
      while lo < hi do
        local mid = floor((lo + hi) / 2)
        if target > tones[mid].light then
          lo = mid + 1
        else
          hi = mid
        end
      end
      local best, score = v, math.abs(shift)
      for n = max(1, lo - 3), min(#tones, lo + 3) do
        local q = tones[n]
        local delta = math.abs(q.light - target) + 0.15 * math.abs(q.tint - v.tint)
        if score > delta then
          best, score = q, delta
        end
      end
      mapping[v.c] = best.c
    end
    return mapping
  end
  
  mat.sun = shades(topColors, 20)
  mat.lip = shades(topColors, 10)
  mat.turn = shades(topColors, -12)
  mat.edge = shades(topColors, -24)
  mat.plinth = shades(faceColors, 13)
  mat.under = shades(faceColors, -14)
  return mat
end

function M.bottomUp(material)
  local rows = {}
  for i = 1, material.height do
    rows[i] = material.rows[material.height + 1 - i]
  end
  return table.concat(rows)
end

function M.layout(cells)
  local chars = {}
  for i, t in ipairs(cells) do
    chars[i] = t.rail == "across" and "-" or t.rail == "along" and "|" or t.kind == "whiteCrow" and "c" or t.kind == "wall" and (not t.decoration or t.visit) and "1" or (t.kind == "door" or t.prisonGate or t.openGate) and "g" or "0"
  end
  return table.concat(chars)
end

local function geometry(layout, sliced)
  local squared, top, body, vertical = {}, {}, {}, {}
  
  local function cell(x, y)
    if x < 0 or 7 < x or y < 0 or 7 < y then
      return ""
    end
    local p = 8 * y + x + 1
    return layout:sub(p, p)
  end
  
  for row = 0, 7 do
    for col = 0, 7 do
      local perch = cell(col, row) == "c"
      if perch or cell(col, row) == "1" then
        local n, s = cell(col, row - 1) == "1", cell(col, row + 1) == "1"
        local w, e = cell(col - 1, row), cell(col + 1, row)
        if perch then
          n, s, w, e = false, false, "0", "0"
        end
        vertical[row * 8 + col] = (n or s) and w ~= "1" and w ~= "g" and e ~= "1" and e ~= "g"
        for y = 0, tile - 1, 3 do
          local dy = y < 6 and -1 or y >= tile - rise - 3 and 1 or 0
          if dy == 0 or dy == -1 and n or dy == 1 and s then
            local west = w == "g" or w == "1" and (dy == 0 or cell(col - 1, row + dy) == "1")
            local east = e == "g" or e == "1" and (dy == 0 or cell(col + 1, row + dy) == "1")
            local i = (row * tile + y + 1) * pitch + col * tile + 1
            for ix = i + (west and 0 or 9), i + tile - (east and 0 or 9) - 1, 3 do
              squared[ix] = true
            end
          end
        end
      end
    end
  end
  local rowStride = 3 * pitch
  local corners, irregular = {}, {}
  
  local function corner(i)
    corners[#corners + 1] = i
  end
  
  local count = 0
  for i in pairs(squared) do
    if sliced then
      count = count + 1
      if count % 512 == 0 then
        coroutine.yield()
      end
    end
    for j = i, i + 2 * pitch, pitch do
      top[j], top[j + 1], top[j + 2] = true, true, true
      body[j], body[j + 1], body[j + 2] = 1, 1, 1
    end
    if not squared[i - rowStride] then
      if not squared[i - 3] then
        corner(i)
      end
      if not squared[i + 3] then
        corner(i + 2)
      end
    end
    if not squared[i + rowStride] then
      local bottom = i + pitch * 2
      if not squared[i - 3] then
        corner(bottom)
      end
      if not squared[i + 3] then
        corner(bottom + 2)
      end
      for d = 1, rise do
        local j = bottom + d * pitch
        if j > side * pitch + side or squared[j - (d - 1) % 3 * pitch] then
          break
        end
        body[j], body[j + 1], body[j + 2] = d + 1, d + 1, d + 1
      end
    end
  end
  for _, i in ipairs(corners) do
    top[i] = nil
  end
  for _, i in ipairs(corners) do
    local above = i - pitch
    while above > pitch and not top[above] and i - above <= rise * pitch do
      above = above - pitch
    end
    local j = i
    while j <= side * pitch + side and not top[j] and j - i <= rise * pitch do
      local depth = (j - above) // pitch
      local value = depth <= rise and top[above] and depth + 1 or nil
      if body[j] ~= nil ~= (value ~= nil) then
        irregular[(j // pitch - 1) // 3 * 192 + (j % pitch - 1) // 3] = true
      end
      body[j] = value
      j = j + pitch
    end
  end
  return top, body, vertical, irregular
end

local function shelterFor(body, sliced, edge)
  local size, reach = side / 3, 16
  local west, north, south, out = {}, {}, {}, {}
  for y = 0, size - 1 do
    if sliced and y % 24 == 0 then
      coroutine.yield()
    end
    for x = 0, size - 1 do
      local i = y * size + x
      local solid = body[(y * 3 + 2) * pitch + x * 3 + 2]
      west[i] = solid and reach or max(0, (0 < x and west[i - 1] or 0) - 1)
      north[i] = solid and reach or max(0, (north[i - size] or 0) - 1)
    end
  end
  for y = size - 1, 0, -1 do
    if sliced and y % 16 == 0 then
      coroutine.yield()
    end
    local east = 0
    for x = size - 1, 0, -1 do
      local i = y * size + x
      local solid = body[(y * 3 + 2) * pitch + x * 3 + 2]
      east = solid and reach or max(0, east - 1)
      south[x] = solid and reach or max(0, (south[x] or 0) - 1)
      local horizontal, vertical = max(west[i], east), max(north[i], south[x])
      local near = max(horizontal, vertical)
      out[i] = floor(0.5 + 255 * ((1 - edge) * horizontal * vertical + edge * near * near) / (reach * reach))
    end
  end
  return out
end

function M.bodyMask(layout)
  if M.lastLayout ~= layout then
    M.lastCap, M.lastBody = geometry(layout)
    M.lastLayout = layout
  end
  return M.lastBody, pitch
end

function M.solidAtGround(layout, x, y)
  local capY = floor(y) - rise
  if capY < 0 or capY >= side then
    return false
  end
  M.bodyMask(layout)
  return M.lastCap[(capY + 1) * pitch + floor(x) + 1] == true
end

local bands = {
  {
    3,
    3,
    0.53
  },
  {
    6,
    6,
    0.39
  },
  {
    9,
    9,
    0.24
  },
  {
    12,
    12,
    0.12
  },
  {
    15,
    15,
    0.04
  }
}

function M.render(layout, m, style, sliced)
  local top, body, vertical, irregular = geometry(layout, sliced)
  if not sliced then
    M.lastLayout, M.lastCap, M.lastBody = layout, top, body
  end
  local occlusion = m.occlusion
  local strength = occlusion and occlusion.strength or 0.32
  local shelter = style.ambient > 0 and shelterFor(body, sliced, occlusion and occlusion.edge or 0)
  local r, g, b = hexColor(style.ink)
  if occlusion then
    local scale = occlusion.inkScale
    r, g, b = floor(r * scale + 0.5), floor(g * scale + 0.5), floor(b * scale + 0.5)
  end
  local shadow = {}
  for i = 0, 255 do
    shadow[i] = string.char(r, g, b, i)
  end
  local refine = {}
  for k in pairs(irregular) do
    refine[k], refine[k + 1], refine[k + 192] = true, true, true
    for _, band in ipairs(bands) do
      refine[k + band[1] // 3 + band[2] // 3 * 192] = true
    end
  end
  
  local function shadeAt(x, y, i, k)
    local west, north = 3 <= x and body[i - 3], 3 <= y and body[i - 3 * pitch]
    local opacity = 0
    if west or north then
      opacity = west and north and 0.73 or 0.63
    else
      for _, band in ipairs(bands) do
        if x >= band[1] and y >= band[2] and body[i - band[1] - band[2] * pitch] then
          opacity = band[3]
          break
        end
      end
    end
    if shelter then
      local enclosed = shelter[k] / 255
      opacity = opacity + (1 - opacity) * enclosed * strength * style.ambient / 100
    end
    if 0 < opacity then
      return shadow[floor(0.5 + 255 * (style.strength / 100) * opacity)]
    end
    return invisible
  end
  
  local rows, coarse = {}, {}
  for y = 0, side - 1 do
    if sliced and y % 8 == 0 then
      coroutine.yield()
    end
    local row = {}
    local x = 0
    while x < side do
      local i = (y + 1) * pitch + x + 1
      local c
      if body[i] then
        local shade
        local p = floor(y / tile) * 8 + floor(x / tile)
        if top[i] then
          c = m.cap(x, y, vertical[p])
          if not top[i + 1] or not top[i + pitch] then
            shade = m.edge
          elseif not top[i - pitch] or not top[i - 1] then
            shade = m.sun
          elseif not top[i + 2] or not top[i + 2 * pitch] then
            shade = m.turn
          elseif not (top[i - 2 * pitch] and top[i - 2]) or not top[i + 3 * pitch] then
            shade = m.lip
          end
          if shade then
            c = shade[c] or c
            shade = nil
          end
          if y % tile == 0 and top[i - pitch] and vertical[p] ~= vertical[p - 8] then
            shade = m.turn
          end
        else
          local d = body[i] - 1
          local cy = y - d
          if d <= 4 then
            c = m.cap(x, cy, vertical[floor(cy / tile) * 8 + floor(x / tile)])
            shade = d == 1 and m.lip or d <= 3 and m.turn or m.edge
          else
            c = m.face(x, floor(cy / tile) + floor((d - 1) / 8), d == rise and 7 or (d - 1) % 8)
            if d == 5 or d == 6 or d >= rise - 1 then
              shade = m.under
            elseif d == rise - 6 then
              shade = m.plinth
            end
          end
        end
        if shade then
          c = shade[c] or c
        end
      else
        local k = y // 3 * 192 + x // 3
        if not refine[k] then
          c = coarse[k]
          if not c then
            c = shadeAt(x, y, i, k)
            coarse[k] = c
          end
          row[x + 1], row[x + 2] = c, c
          x = x + 2
        else
          c = shadeAt(x, y, i, k)
        end
      end
      row[x + 1] = c
      x = x + 1
    end
    rows[side - y] = table.concat(row)
  end
  if sliced then
    coroutine.yield()
    return table.concat(rows), top, body
  end
  return table.concat(rows)
end

function M.usesOssuary(f)
  return f.index == 23 or f.terminalRoom == "mary" or f.terminalRoom == "blood" or not f.terminalRoom and (f.index == 25 or f.index == 27 or f.index == 28)
end

function M.randomSanctum(f)
  return f.terminalRoom == "mary" or f.index >= 20 and f.index <= 23 or f.index >= 25 and not f.terminalRoom
end

local function paintBones(rows, stone, index, atlas, sliced)
  local bytes = M.pixels(atlas)
  local w, h = atlas.width, atlas.height
  assert(w == 144 and h == 144 and #bytes == w * h * 4, "Expected the RGBA32 ossuary edge atlas")
  local dirs = {
    {0, -1},
    {1, 0},
    {0, 1},
    {-1, 0}
  }
  
  local function stamp(cx, cy, nx, ny, piece, size, flip)
    local sx, sy = piece % 3 * 48, piece // 3 * 48
    local half = size // 2
    local lookup = {}
    for i = 0, size - 1 do
      lookup[i] = ((2 * i + 1) * 48 - 1) // (2 * size)
    end
    for j = 0, size - 1 do
      local v = j - half
      local offset = ((h - 1 - sy - lookup[j]) * w + sx) * 4 + 1
      for i = 0, size - 1 do
        local src = offset + lookup[i] * 4
        local u = flip and half - 1 - i or i - half
        local x = cx + ny * u + nx * v + (ny + nx - 1) // 2
        local y = cy - nx * u + ny * v + (ny - nx - 1) // 2
        if 0 <= x and x < side and 0 <= y and y < side and 0 < bytes:byte(src + 3) then
          rows[side - y][x + 1] = bytes:sub(src, src + 3)
        end
      end
    end
  end
  
  for row = 0, 7 do
    for col = 0, 7 do
      if stone(col, row) then
        if sliced then
          coroutine.yield()
        end
        for dir, delta in ipairs(dirs) do
          local nx, ny = delta[1], delta[2]
          if not stone(col + nx, row + ny) then
            local seed = (1 + index) * 6121 + row * 937 + col * 139 + (dir - 1) * 71
            
            local function random()
              seed = seed + 2654435769 & 4294967295
              local n = (seed ~ seed >> 16) * 569420461 & 4294967295
              n = (n ~ n >> 15) * 1935289751 & 4294967295
              return (n ~ n >> 15) / 4294967296
            end
            
            local centers = random() < 0.27 and {
              0.33 + 0.34 * random()
            } or {0.22, 0.75}
            for _, center in ipairs(centers) do
              local along = floor((center - 0.5 + (random() - 0.5) * 0.12) * tile + 0.5)
              local radial = 32 - floor(random() * 13)
              local piece = floor(random() * 9)
              local size = 34 + floor(random() * 16)
              stamp(col * tile + 36 + nx * radial - ny * along, row * tile + 36 + ny * radial + nx * along, nx, ny, piece, size, random() < 0.5)
            end
          end
        end
      end
    end
  end
end

function M.sanctumTerrain(room, layout, floorTexture, rockTexture, wicks, light, boneTexture, sliced)
  local function sample(texture)
    local bytes = M.pixels(texture)
    
    local w, h = texture.width, texture.height
    local channels = #bytes / (w * h)
    assert(channels == 3 or channels == 4)
    return function(x, y)
      local offset = ((h - 1 - y % h) * w + x % w) * channels + 1
      return bytes:byte(offset, offset + 2)
    end
  end
  
  local ground, rock = sample(floorTexture), sample(rockTexture)
  local clearGround = room.wineStory and string.char(0, 0, 0, 0)
  local lipShade = clearGround and string.char(0, 0, 0, 128)
  
  local function route(x, y)
    if 0 <= x and x < 8 and 0 <= y and y < 8 then
      local i = y * 8 + x + 1
      return layout:sub(i, i) ~= "1" and layout:sub(i, i) ~= "c"
    end
    if (x < 0 or 8 <= x) and (y < 0 or 8 <= y) then
      return false
    end
    local p = min(7, max(0, y)) * 8 + min(7, max(0, x))
    return p == room.start or p == room.exit
  end
  
  local function stone(x, y)
    if x < 0 or 8 <= x or y < 0 or 8 <= y or route(x, y) then
      return false
    end
    for j = -1, 1 do
      for i = -1, 1 do
        if route(x + i, y + j) then
          return true
        end
      end
    end
    return false
  end
  
  local rows = {}
  
  local function unit(x)
    return min(1, max(0, x))
  end
  
  local function rgb(r, g, b)
    return string.char(min(255, max(0, floor(r + 0.5))), min(255, max(0, floor(g + 0.5))), min(255, max(0, floor(b + 0.5))), 255)
  end
  
  local black = string.char(3, 3, 6, 255)
  for cy = 0, 7 do
    for cx = 0, 7 do
      local walk, wall = route(cx, cy), stone(cx, cy)
      local near = {}
      if wall then
        for j = -1, 1 do
          for i = -1, 1 do
            if not stone(cx + i, cy + j) then
              near[#near + 1] = {
                i,
                j,
                not route(cx + i, cy + j)
              }
            end
          end
        end
      end
      local edges = {
        not stone(cx, cy - 1),
        not stone(cx + 1, cy),
        not stone(cx, cy + 1),
        not stone(cx - 1, cy)
      }
      local sides = {}
      for v = 0, 71 do
        if sliced and (v == 0 or wall and v % 9 == 0) then
          coroutine.yield()
        end
        local y = cy * 72 + v
        local line = rows[576 - y] or {}
        rows[576 - y] = line
        local pixels = {}
        for u = 0, 71 do
          local x = cx * 72 + u
          if walk then
            if clearGround then
              pixels[u + 1] = clearGround
            else
              local r, g, b = ground(x, y)
              pixels[u + 1] = string.char(r, g, b, 255)
            end
          elseif not wall then
            pixels[u + 1] = black
          else
            local depth, top, outer, inside, nx, ny = 999, 999, 999, 999, 0, 0
            for _, n in ipairs(near) do
              local i, j = n[1], n[2]
              local dx = i < 0 and u + 1 or 0 < i and 72 - u or 0
              local dy = j < 0 and v + 1 or 0 < j and 72 - v or 0
              local d = max(dx, dy) + 0.56 * min(dx, dy)
              depth = min(depth, d)
              if 0 < j then
                top = min(top, d)
              end
              if n[3] then
                outer = min(outer, d)
              elseif inside > d then
                inside, nx, ny = d, i, j
              end
            end
            local r, g, b = rock(x, y)
            local chip = min(3, max(0, floor((42 - r) / 10)))
            local face = min(unit((depth - chip) / 8), unit((top - chip) / 13))
            local shade = floor(16 * (0.54 + 0.46 * face) * (0.76 + 0.24 * unit((outer - chip) / 12)) + 0.5) / 16
            sides[1], sides[2], sides[3], sides[4] = v, 71 - u, 71 - v, u
            local toe = 999
            for n = 1, 4 do
              if edges[n] then
                toe = min(toe, sides[n])
                local following = n % 4 + 1
                if edges[following] then
                  toe = min(toe, sides[n] + sides[following] - 7)
                end
              end
            end
            local cut = 1 + min(5, max(0, floor((56 - r) / 10)))
            if toe < 22 then
              local broken = 8 + 4 * math.sin(x * 0.093 + y * 0.073 + room.index) + 3 * math.sin(x * 0.183 - y * 0.137) + min(3, cut - 1)
              if not boneTexture then
                broken = floor(broken * 0.55 + 0.5)
              end
              if toe < broken then
                if inside > outer or inside == 999 then
                  pixels[u + 1] = black
                elseif inside < 25 and toe > broken - 3 then
                  local fr, fg, fb = ground(x, y)
                  pixels[u + 1] = lipShade or rgb(fr // 2, fg // 2, fb // 2)
                else
                  pixels[u + 1] = clearGround or rgb(ground(x, y))
                end
              else
                toe = toe - broken
                local strength = shade * (0.25 + 0.75 * unit((toe - cut) * 0.29))
                local facet = unit((r - 20) / 73)
                local crown = unit(1 - abs(inside - (4 + floor(6 * facet + 0.5)) - 3) / 4)
                local flank = unit(1 - abs(inside - 5) / 7)
                local exposed = unit(1 - inside / 30)
                local candle = 0
                if 0 < exposed and 0 < light then
                  for _, wick in ipairs(wicks) do
                    local vx, vy = wick.x - x, wick.y - y
                    local squared = vx * vx + vy * vy
                    if squared < 13924 then
                      local d = math.sqrt(squared)
                      candle = candle + unit((vx * nx + vy * ny) / max(1, d)) * (1 - d / 118) ^ 1.35
                    end
                  end
                end
                local glint = candle * light * exposed * (0.14 + facet) * (0.44 + 0.76 * crown)
                local cool = crown * (0.18 + 0.82 * facet) * (ny < 0 and 0.67 or 1)
                local relief = strength * (1 - 0.29 * flank) + cool * 0.28
                pixels[u + 1] = rgb(r * relief + cool * 18 + glint * 115, g * relief + cool * 23 + glint * 61, b * relief + cool * 27 + glint * 24)
              end
            end
          end
        end
        if boneTexture then
          table.move(pixels, 1, tile, cx * tile + 1, line)
        else
          line[cx + 1] = table.concat(pixels)
        end
      end
    end
  end
  if boneTexture then
    paintBones(rows, stone, room.index, boneTexture, sliced)
  end
  for i, parts in ipairs(rows) do
    if sliced and i % 48 == 0 then
      coroutine.yield()
    end
    rows[i] = table.concat(parts)
  end
  return table.concat(rows)
end

return M
