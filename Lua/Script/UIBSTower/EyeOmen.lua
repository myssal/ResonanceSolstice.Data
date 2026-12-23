local Omen = {}
local U = CS.UnityEngine
local floor, abs, min, max, sqrt = math.floor, math.abs, math.min, math.max, math.sqrt
local sin, cos, pi, tau = math.sin, math.cos, math.pi, math.pi * 2

local function round(x)
  return floor(x + 0.5)
end

local function smooth(x)
  x = max(0, min(1, x))
  return x * x * (3 - 2 * x)
end

local noise = {}

local function rand(i)
  if not noise[i] then
    local n = sin(i * 45.28 + 3.17) * 13941.91
    noise[i] = n - floor(n)
  end
  return noise[i]
end

local impact = {
  bloodSpine = 0.53,
  bloodBriar = 0.55,
  bloodCrown = 0.63
}
local colors = {}
for _, rgb in ipairs({
  1314334,
  6624045,
  3740970,
  12003383,
  9115952,
  7675957,
  5249068,
  13263708,
  8725046,
  4329511,
  15042929
}) do
  colors[rgb] = string.char(rgb >> 16, rgb >> 8 & 255, rgb & 255, 255)
end
local clear = string.char(0, 0, 0, 0)
local h = 240

local function rect(p, x, y, w, height, rgb)
  local left, right = max(x + 1, 1), min(x + w, p.w)
  if left > right then
    return
  end
  local ink = colors[rgb]
  for j = max(0, y), min(h - 1, y + height - 1) do
    local row = p.rows[h - j]
    for i = left, right do
      row[i] = ink
    end
  end
end

local function stroke(p, x, y, ex, ey, r, rgb)
  x, y, ex, ey = round(x), round(y), round(ex), round(ey)
  if min(x, ex) - r >= p.w or max(x, ex) + r < 0 or min(y, ey) - r >= h or max(y, ey) + r < 0 then
    return
  end
  local dx, sx, dy, sy = abs(ex - x), x < ex and 1 or -1, -abs(ey - y), y < ey and 1 or -1
  local horizontal = dx >= -dy
  local e, size, ax, ay = dx + dy, 2 * r + 1, x, y
  while true do
    local lx, ly, done = x, y, x == ex and y == ey
    if not done then
      local a = 2 * e
      if dy <= a then
        e = e + dy
        x = x + sx
      end
      if dx >= a then
        e = e + dx
        y = y + sy
      end
    end
    if done or horizontal and y ~= ay or not horizontal and x ~= ax then
      rect(p, min(ax, lx) - r, min(ay, ly) - r, abs(lx - ax) + size, abs(ly - ay) + size, rgb)
      if done then
        break
      end
      ax, ay = x, y
    end
  end
end

local function vein(p, x, y, ex, ey, bend, width, phase, hot)
  local dx, dy = ex - x, ey - y
  local d = max(1, sqrt(dx * dx + dy * dy))
  local nx, ny = -dy / d, dx / d
  local points = p.points
  for i = 0, 19 do
    local u = i / 19
    local offset = sin(pi * u) * (bend * (1 - 1.46 * u) + min(16, d * 0.09) * sin(5.7 * u + phase))
    local pt = points[i]
    pt.x = x + u * dx + nx * offset
    pt.y = y + u * dy + ny * offset
    pt.r = max(0, floor(width * (1 - u) ^ 1.12 * (0.9 + 0.13 * sin(u * 16 + phase))))
  end
  for pass = 0, 2 do
    for i = 1, 19 do
      if pass ~= 2 or i % 7 ~= 0 and (hot or i <= 13) and (not (hot and 12 < i) or (i + floor(phase)) % 4 ~= 0) then
        local a, b = points[i - 1], points[i]
        local r = a.r
        local off = pass == 0 and 0 or pass == 1 and -r * 0.24 or -r * 0.64
        local color = pass == 0 and 1314334 or pass == 1 and (hot and 6624045 or 3740970) or hot and (14 < i and 12003383 or 9115952) or 7675957
        stroke(p, a.x + nx * off, a.y + ny * off, b.x + nx * off, b.y + ny * off, pass == 0 and r or pass == 1 and floor(r * 0.65) or 0, color)
      end
    end
  end
  for i = 3, 15, 4 do
    local a = points[i]
    local spur = (i % 3 == 0 and -1 or 1) * max(2, a.r * 2.2)
    stroke(p, a.x, a.y, a.x + nx * spur - dx * 0.043, a.y + ny * spur - dy * 0.043, 0, hot and 12003383 or 5249068)
  end
  local bead = points[3 + floor(phase % tau / tau * 11)]
  local br = max(1, floor(bead.r * 0.52))
  rect(p, round(bead.x - br), round(bead.y - br * 0.7), br * 2 + 1, br + 1, hot and 13263708 or 8725046)
end

local function fissure(p, x, y, ex, ey, seed)
  local dx, dy = ex - x, ey - y
  local d, ax, ay = max(1, sqrt(dx * dx + dy * dy)), x, y
  for i = 1, 16 do
    local u = i / 16
    local offset = (rand(seed + i * 31) - 0.5) * 9 * sin(pi * u) / d
    local bx, by = x + dx * u - dy * offset, y + dy * u + dx * offset
    stroke(p, ax, ay, bx, by, 1, 4329511)
    stroke(p, ax, ay, bx, by, 0, 12003383)
    if i % 5 == 2 then
      local side = (i % 2 == 1 and 9 or -9) / d
      stroke(p, bx, by, bx + dx * 0.09 - dy * side, by + dy * 0.09 + dx * side, 0, 6624045)
    end
    ax, ay = bx, by
  end
end

local function shape(p, art, u, hit, tx, ty)
  local w = p.w
  if art == "bloodSpine" then
    local reach = 0.38 + 0.65 * smooth((u - 0.16) / 0.38) * smooth((1 - u) / 0.4)
    for i = 0, 9 do
      local k = rand(i + 46)
      local ax, ay = (i % 2 == 0 and -0.015 or 1.015) * w, h * (0.11 + 0.78 * k)
      vein(p, ax, ay, ax + (tx - ax) * reach, ay + (ty - ay) * reach, (i % 3 - 1) * h * 0.42, 3.5 + 3 * k, i + u * 5, 0.3 < hit)
    end
  elseif art == "bloodBriar" then
    for i = 0, 12 do
      local k = rand(i + 91)
      local px = (i + 0.27 + k * 0.58) * w / 13
      local rise = smooth((u - 0.07 - k * 0.23) / 0.28) * smooth((1 - u) / 0.32)
      local tip = h - rise * h * (0.42 + k * 0.55)
      vein(p, px, h + 9, px + (k - 0.5) * w * 0.17, tip, (k - 0.5) * h * 0.61, 4 + 4 * k, i + u * 4, 0.35 < hit)
    end
  elseif art == "bloodCrown" then
    local r = h * (0.7 - 0.51 * smooth((u - 0.12) / 0.5) + 0.3 * smooth((u - 0.69) / 0.31))
    for i = 0, 14 do
      local k = i / 15 * tau + u * 0.47
      local ax, ay = tx + cos(k) * w * 0.66, ty + sin(k) * h * 0.85
      local bx, by = tx + cos(k + 0.5) * r, ty + sin(k + 0.5) * r * 0.71
      vein(p, ax, ay, bx, by, h * 0.24, 3.8 + 3.3 * rand(i), i + u * 6, 0.35 < hit)
      if i % 3 == 0 and 0.2 < hit then
        fissure(p, bx, by, tx + cos(k + 0.92) * r, ty + sin(k + 0.92) * r * 0.71, i + 18)
      end
    end
  end
  for i = 0, 92 do
    local k, z = rand(i + 71), rand(i + 88)
    local t = (rand(i + 325) + u * (0.33 + k)) % 1
    local x, y = round(rand(i + 123) * w + sin(i + u * 4) * 7), round((1 - t) * h)
    local ink = colors[0.86 < k and 15042929 or 0.54 < k and 12003383 or 8725046]
    local tint = ink:sub(1, 3) .. string.char(round(255 * sin(pi * t) * (0.4 + 0.57 * z)))
    for j = max(0, y), min(h - 1, y + (0.6 < k and 2 or 0)) do
      local row = p.rows[h - j]
      for a = max(1, x + 1), min(w, x + (0.8 < z and 2 or 1)) do
        row[a] = tint
      end
    end
  end
end

function Omen.release(p)
  if p.texture then
    U.Object.Destroy(p.texture)
    p.texture = nil
  end
end

local function sizePlane(p, w)
  if p.w == w then
    return
  end
  Omen.release(p)
  p.w, p.points, p.rows, p.upload = w, {}, {}, {}
  for i = 0, 19 do
    p.points[i] = {}
  end
  p.empty = {}
  for i = 1, w do
    p.empty[i] = clear
  end
  for i = 1, h do
    p.rows[i] = {}
  end
  p.texture = U.Texture2D(w, h, U.TextureFormat.RGBA32, false)
  p.texture.filterMode = U.FilterMode.Point
  p.texture.wrapMode = U.TextureWrapMode.Clamp
end

local sheet = "BSTower/art/spell-fx/abyssEye-nebula"

function Omen.bind(effect, ui, reserve)
  for _, reply in ipairs(effect.score.replies or {}) do
    if impact[reply.art] then
      if not effect.omen then
        effect.omen = {
          atlas = ui:sourceTexture(sheet)
        }
      end
      reserve("EyeOmenShade")
      for i = 0, 12 do
        reserve("EyeOmenKnot" .. i)
      end
      reserve("EyeOmenVeins")
      return
    end
  end
end

function Omen.paint(p, ui, reply, ms, pos)
  if not (impact[reply.art] and reply.duration) or ms <= 0 or ms >= reply.duration then
    return
  end
  local u = ms / reply.duration
  local env = smooth(u / 0.13) * smooth((1 - u) / 0.21)
  local hit = max(0, 1 - abs(u - impact[reply.art]) / 0.17)
  local l = ui.layout
  local width, height = l.width, ui.height / l.scale
  local top = -l.offsetY / l.scale
  local w = max(160, round(width * h / height))
  local sx, sy = width / w, height / h
  local tx, ty = (l.x + (pos % 8 + 0.5) * l.size / 8) / sx, (l.y - top + (pos // 8 + 0.5) * l.size / 8) / sy
  sizePlane(p, w)
  local shade = ui:node("EyeOmenShade", "RawImage", 0, top, width, height)
  shade.color = U.Color(0.07450980392156863, 0.01568627450980392, 0.07450980392156863, env * (0.15 + hit * 0.13))
  local sec = (ui.clock or 0) * 0.001
  if p.atlas then
    for i = 0, 12 do
      local k = rand(30 + i)
      local delta = w * (0.015 + 0.1 * sin(sec * 0.9 + i))
      local px, py = i % 2 == 0 and delta or w - delta, h * (i // 2) / 6 + h * 0.04 * cos(i + sec)
      local bw, bh = h * (0.67 + 0.45 * k), h * (0.55 + 0.38 * k)
      local id = "EyeOmenKnot" .. i
      ui:image(id, p.atlas, round(px - bw / 2) * sx, top + round(py - bh / 2) * sy, round(bw) * sx, round(bh) * sy, floor((sec + i * 0.35) * 10) % 24 * 80, 0, 80, 64)
      ui.nodes[id].graphic.color = U.Color(1, 1, 1, env * (0.62 + 0.2 * k))
    end
  end
  for j = 1, h do
    table.move(p.empty, 1, w, 1, p.rows[j])
  end
  shape(p, reply.art, u, hit, tx, ty)
  for j = 1, h do
    p.upload[j] = table.concat(p.rows[j])
  end
  p.texture:LoadRawTextureData(table.concat(p.upload))
  p.texture:Apply(false, false)
  ui:image("EyeOmenVeins", p.texture, 0, top, width, height)
  ui.nodes.EyeOmenVeins.graphic.color = U.Color(1, 1, 1, env)
end

return Omen
