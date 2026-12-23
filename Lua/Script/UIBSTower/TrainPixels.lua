local P = {}
local U = CS.UnityEngine
local Film = require("UIBSTower/CombatFilm")
local Shadows = require("UIBSTower/BoardShadows")
local min, max, floor, ceil, sin, cos = math.min, math.max, math.floor, math.ceil, math.sin, math.cos

local function round(n)
  return floor(n + 0.5)
end

local zero = "\000\000\000\000"

local function rng(seed)
  return function()
    seed = seed + 1831565813 & 4294967295
    local t = seed
    t = (t ~ t >> 15) * (t | 1) & 4294967295
    t = (t ~ t + (t ~ t >> 7) * (t | 61)) & 4294967295
    return (t ~ t >> 14) / 4294967296
  end
end

local function poses(ui, fx)
  if fx.poses then
    return fx.poses
  end
  local path = "BSTower/art/scene-fx/train-poses.bytes"
  local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
  local raw = Film.inflate(assert(read(ResManager, path, ui.key, false)).bytes)
  ResManager:UnloadRes(path, false, ui.key)
  local offset = 1
  local bank = {}
  while offset <= #raw do
    local j = assert(raw:find("\n", offset, true))
    local name = raw:sub(offset, j - 1)
    local w, h, sole, count = raw:byte(j + 1, j + 4)
    offset = j + 5
    bank[name] = {
      raw = raw,
      base = offset,
      w = w,
      h = h,
      sole = sole,
      count = count,
      cycle = name:match("Glitch$") and 3360 or 3000
    }
    offset = offset + 4 * w * h * count
  end
  assert(offset == #raw + 1)
  fx.poses = bank
  return bank
end

local function plane(w, h, x, y)
  local a = {
    w = w,
    h = h,
    x = x,
    y = y,
    pixels = {}
  }
  for i = 1, w * h do
    a.pixels[i] = zero
  end
  return a
end

local function address(a, x, y)
  if x >= a.x and x < a.x + a.w and y >= a.y and y < a.y + a.h then
    return (a.h - 1 - y + a.y) * a.w + (x - a.x) + 1
  end
end

local function put(a, x, y, v)
  local i = address(a, x, y)
  if not i then
    return
  end
  local alpha = v:byte(4)
  local old = a.pixels[i]
  if alpha < 255 and old ~= zero then
    local f = (1 - alpha / 255) * old:byte(4)
    
    local function c(j)
      return round((v:byte(j) * alpha + old:byte(j) * f) / (alpha + f))
    end
    
    v = string.char(c(1), c(2), c(3), round(alpha + f))
  end
  a.pixels[i] = v
end

local function shadow(ui, body, x, y, r, drop)
  local style = ui.data.config.interface.sceneShadow
  if not ui.boardShadows or style.strength == 0 then
    return
  end
  local px, py, raw = Shadows.trainMask(ui, x, y + drop, r)
  for j = 0, py * 2 - 1 do
    for i = 0, px * 2 - 1 do
      local idx = (j * px * 2 + i) * 4
      local alpha = round(raw:byte(idx + 4) * style.strength / 100)
      if 0 < alpha then
        put(body, i - px, py - j - 1 + drop, raw:sub(idx + 1, idx + 3) .. string.char(alpha))
      end
    end
  end
end

local function sprite(sheet, ms, mirror)
  local cel = floor(ms * sheet.count / sheet.cycle) % sheet.count
  local pos = sheet.base + cel * sheet.w * sheet.h * 4
  local a = plane(128, 112, -64, -94)
  for y = 0, sheet.h - 1 do
    for x = 0, sheet.w - 1 do
      if 0 < sheet.raw:byte(pos + 3) then
        local px = (mirror and sheet.w - 1 - x or x) - floor(sheet.w / 2)
        a.pixels[address(a, px, y - sheet.sole)] = sheet.raw:sub(pos, pos + 3)
      end
      pos = pos + 4
    end
  end
  return a
end

local function tear(body, i, tick, blend)
  local seed = tick * 1327 + (i - 1) * 491 + 71
  
  local function random()
    seed = seed * 1664525 + 1013904223 & 4294967295
    return (seed >> 8) / 16777216
  end
  
  local a = plane(144, 104, -72, -94)
  local row = 0
  while row < 104 do
    local h = min(104 - row, 1 + floor(random() * 4))
    local broken = random() < 0.21 * blend
    local dx = broken and round((random() - 0.5) * 19) or 0
    for y = row - 94, row + h - 95 do
      for x = -44, 43 do
        local v = body.pixels[address(body, x, y)]
        if v ~= zero then
          put(a, x + dx, y, v)
        end
      end
    end
    if broken then
      local y = row - 94
      for x = -44, 43 do
        local v = body.pixels[address(body, x, y)]
        if v ~= zero then
          put(a, x - 2 * dx, y, v:sub(1, 3) .. string.char(round(v:byte(4) * 0.54)))
        end
      end
      local accent = i == 2 and "\229AR\255" or "\233\188\207\255"
      for x = 1, ceil(random() * 6) do
        put(a, dx * 3 + x - 1, y, accent)
      end
    end
    row = row + h
  end
  return a
end

function P.torn(ui, fx, i, name, age, blend)
  fx.torn = fx.torn or {}
  local frame = floor(age * 48 / 3000) % 48
  local tick = floor(age / 68)
  local prev = fx.torn[i]
  if not prev or prev.frame ~= frame or prev.tick ~= tick or prev.blend ~= blend then
    local im = assert(poses(ui, fx)["loot-" .. name])
    local a = tear(sprite(im, age), i, tick, blend)
    a.frame, a.tick, a.blend = frame, tick, blend
    fx.torn[i] = a
  end
  return fx.torn[i]
end

function P.show(ui, fx, id, a, x, y, ox, oy, k, alpha)
  fx.planes = fx.planes or {}
  local target = fx.planes[id]
  if target and (target.tex.width ~= a.w or target.tex.height ~= a.h) then
    U.Object.Destroy(target.tex)
    target = nil
  end
  if not target then
    local tex = U.Texture2D(a.w, a.h, U.TextureFormat.RGBA32, false)
    tex.filterMode = U.FilterMode.Point
    tex.wrapMode = U.TextureWrapMode.Clamp
    target = {tex = tex}
    fx.planes[id] = target
  end
  if target.source ~= a then
    target.tex:LoadRawTextureData(table.concat(a.pixels))
    target.tex:Apply(false, false)
    target.source = a
  end
  local left, top = x + a.x, y + a.y
  local x0, y0, x1, y1 = left, top, left + a.w, top + a.h
  if not ox then
    local l = ui.layout
    ox, oy, k = l.x, l.y, l.size / 576
    x0, y0, x1, y1 = max(0, left), max(0, top), min(576, x1), min(576, y1)
  end
  if x0 >= x1 or y0 >= y1 then
    if ui.nodes[id] then
      ui.nodes[id].go:SetActive(false)
    end
    return
  end
  ui:image(id, target.tex, ox + x0 * k, oy + y0 * k, (x1 - x0) * k, (y1 - y0) * k, x0 - left, y0 - top, x1 - x0, y1 - y0)
  ui.nodes[id].graphic.color = U.Color(1, 1, 1, alpha or 1)
end

function P.release(fx)
  for _, target in pairs(fx.planes or {}) do
    U.Object.Destroy(target.tex)
  end
  fx.planes, fx.torn, fx.poses, fx.exits = nil, nil, nil, nil
end

local function chip(random, x, y, color, born, focus, focusTop)
  local f = {
    x = x,
    y = y,
    color = color,
    born = born
  }
  if focus then
    f.size = 1 + floor(random() * 2.4)
    local a, r = random() * math.pi * 2, 2 + math.sqrt(random()) * 9
    f.tx, f.ty = focus.x + cos(a) * r, focus.y + sin(a) * r * 0.82
    local angle, reach = a + (random() - 0.5) * 0.95, 34 + random() * 56
    f.burst = 0.51 + random() * 0.055
    f.bend = 0.36 + random() * 0.32
    f.life = min(1 - f.burst, 0.23 + random() * 0.24)
    f.dx, f.dy, f.fall = cos(angle) * reach, sin(angle) * reach * 0.89 - 6, reach * (0.08 + random() * 0.18)
  else
    local angle = math.atan((y - focusTop) * 0.85 + (random() - 0.55) * 28, x + (random() - 0.5) * 26)
    local duration = 0.31 + random() * 0.24
    f.life = min(duration, 1 - born)
    local reach = (27 + random() * 36) * f.life / duration
    f.size = 1 + floor(random() * 2.4)
    f.dx, f.dy = cos(angle) * reach, sin(angle) * reach
    f.lift, f.fall = reach * (0.12 + 0.16 * random()), reach * (0.06 + 0.19 * random())
  end
  return f
end

local function plan(body, index, bodyEnd, emit, atBirth, focus)
  local left, top, right, bottom = 999, 999, -999, -999
  for j, v in ipairs(body.pixels) do
    if v ~= zero then
      local x, y = body.x + (j - 1) % body.w, body.y + body.h - 1 - (j - 1) // body.w
      left, top, right, bottom = min(left, x), min(top, y), max(right, x), max(bottom, y)
    end
  end
  local grain, scatter = rng(4271 + index * 173), rng(7351 + index * 197)
  local tiles, flakes, starts = {}, {}, {}
  local width, height = right - left + 1, bottom - top + 1
  local paired = {}
  for sy = 0, height - 1 do
    for sx = 0, width - 1 do
      local x, y = left + sx, top + sy
      local pair = sx & -2
      local g = (sx | sy) & 1 ~= 0 and grain() < 0.38 and paired[pair] or floor(grain() * 256)
      if (sx | sy) & 1 == 0 then
        paired[pair] = g
      end
      local value = body.pixels[address(body, x, y)]
      if value ~= zero then
        local born = bodyEnd * g / 256
        tiles[#tiles + 1] = {
          x = x,
          y = y,
          v = value,
          born = born
        }
        local color = emit and emit.pixels[address(emit, x, y)]
        if color and color ~= zero and scatter() <= 0.1 then
          local ox, oy = x, y
          if atBirth then
            local src = starts[g] or atBirth(born)
            starts[g] = src
            ox, oy = x + src.x, y + src.feet
          end
          flakes[#flakes + 1] = chip(scatter, ox, oy, color, born, focus, top + height * 0.54)
        end
      end
    end
  end
  return {
    tiles = tiles,
    flakes = flakes,
    bodyEnd = bodyEnd
  }
end

local function paint(a, model, t, x, y)
  for _, f in ipairs(model.flakes) do
    if t >= f.born then
      local px, py, size
      if f.burst and t < f.burst then
        local u = (t - f.born) / (f.burst - f.born)
        local turn = f.bend * u * (1 - u) * 4
        u = u * u * (3 - 2 * u)
        local dx, dy = f.tx - f.x, f.ty - f.y
        px, py = f.x + dx * u - dy * turn, f.y + dy * u + dx * turn
        size = ceil(f.size * (1 - u * 0.72))
      else
        local u = (t - (f.burst or f.born)) / f.life
        if u < 1 then
          size = ceil(f.size * (1 - u))
          if f.burst then
            local stride = 1 - (1 - u) ^ 3
            px, py = f.tx + f.dx * stride, f.ty + f.dy * stride + f.fall * u * u
          else
            local stride = u * (2 - u)
            px = x + f.x + f.dx * stride
            py = y + f.y + f.dy * stride - 4 * f.lift * u * (1 - u) + f.fall * u * u
          end
        end
      end
      if size then
        local tx, ty = round(px), round(py)
        for j = ty, ty + size - 1 do
          for i = tx, tx + size - 1 do
            put(a, i, j, f.color)
          end
        end
      end
    end
  end
  if t < model.bodyEnd then
    for _, v in ipairs(model.tiles) do
      if t <= v.born then
        put(a, x + v.x, y + v.y, v.v)
      end
    end
  end
end

local function withShadow(ui, x, y, body, r, drop)
  local a = plane(128, 124, -64, -94)
  shadow(ui, a, x, y, r, drop)
  for i, v in ipairs(body.pixels) do
    if v ~= zero then
      put(a, (i - 1) % body.w + body.x, body.y + body.h - 1 - (i - 1) // body.w, v)
    end
  end
  return a
end

function P.visitor(ui, fx, i, art, age, x, y, u, alpha)
  fx.exits = fx.exits or {}
  local key = "TrainGuestExit" .. i
  local model = fx.exits[i]
  if not model then
    local im = assert(poses(ui, fx)["loot-" .. art])
    local body = sprite(im, age)
    model = plan(withShadow(ui, x, y, body, 18, 0), i - 1, 0.8, body)
    fx.exits[i] = model
  end
  local a = plane(208, 216, -104, -156)
  paint(a, model, u, 0, 0)
  P.show(ui, fx, key, a, x, y, nil, nil, nil, alpha)
end

function P.trioPlan(ui, fx, center, feet, cells, bodyAt, birth, hero)
  if fx.trioExit then
    return fx.trioExit
  end
  local models = {
    bodies = {},
    shadows = {},
    cx = center,
    cy = feet - 56
  }
  local focus = {
    x = center,
    y = feet - 56
  }
  for i = 1, 3 do
    local source = bodyAt(i)
    models.bodies[i] = plan(source, i - 1, 0.38, source, function(t)
      return birth(i, t)
    end, focus)
    local ground = plane(100, 68, -50, -34)
    shadow(ui, ground, 0, 0, 18, 0)
    models.shadows[i] = plan(ground, i - 1, 0.38)
  end
  local id, flip = require("UIBSTower/Board").hero(ui.data, hero, 0, false)
  local im = assert(poses(ui, fx)[id])
  models.hero = plan(withShadow(ui, cells.x, cells.feet, sprite(im, 0, flip), 22, id:match("^conductor") and 2 or 0), 3, 0.8)
  fx.trioExit = models
  return models
end

function P.exit(ui, fx, model, actors, u, x, feet)
  local cx, cy = model.cx, model.cy
  local left, top, right, bottom = cx - 112, cy - 112, cx + 112, cy + 112
  if u < 0.57 then
    for _, q in ipairs(actors) do
      left, right = min(left, q.x - 72), max(right, q.x + 72)
      top, bottom = min(top, q.feet - 94), max(bottom, q.feet + 30)
    end
  end
  local a = plane(right - left, bottom - top, left, top)
  for _, q in ipairs(actors) do
    paint(a, model.shadows[q.i], u, q.x, q.feet)
  end
  for _, q in ipairs(actors) do
    paint(a, model.bodies[q.i], u, q.x, q.feet)
  end
  P.show(ui, fx, "TrioExit", a, 0, 0)
  local hero = plane(128, 124, -64, -94)
  if 0.52 < u then
    paint(hero, model.hero, (1 - u) * 0.8 / 0.48, 0, 0)
  end
  P.show(ui, fx, "TrioReturn", hero, x, feet)
end

return P
