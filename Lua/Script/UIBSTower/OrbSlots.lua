local U = CS.UnityEngine
local Slots = {}
local floor, min, max = math.floor, math.min, math.max

local function rgb(code, a)
  return U.Color((code >> 16 & 255) / 255, (code >> 8 & 255) / 255, (code & 255) / 255, a or 1)
end

local masks = {
  "09ffd405e80db09d009d4bb008e5bb008e59d009d48e80db009ffd00",
  "009f8004dde800005e800005e800005e800005e800005e800005e800",
  "0bffd405c00db00000bd00005e90008f9000bd40008d400009ffffd4",
  "09ffd005c04d900005e8009fe5000005e900000bd09904d900dffb00",
  "0009e50005ee5000dad500bb5d509d05d50dfffff90005d500005d50",
  "0dfff900d900004d800004dffd400004db000009d05a04db00bffd00",
  "00dffb00dd00008e500009ddff809f809d49d005d55e80bd408ffe50",
  "dffffd40000d900008d40004d900009d40000d900005d500009d4000",
  "09ffe505e80bd05e80bd008ffd405d50bd0bd005d59e50bd40bffe50",
  "0bffd008e50db0bd009d09e50bd40bffdd40000bb00005e805eff900",
  "08fff805efffe59fb0df9bf809f9bf809f9bfb0df88ffffd409ffe50",
  "005ed005effd005eced00005ed00005ed00005ed00005ed00005ed00",
  "09fff805efffd45804de50005ed000bfd400df90009ffffe5bffffe5",
  "0bfff804dfffd44a04dd409fff8009fffd08800df88ffffe55efff80",
  "0009fb0005efb000ddeb00be8eb09f85eb0dfffffd0005eb00005eb0",
  "0dfffd40dfffd44dd40004dfff904dfffe54500df85efffd45effe50",
  "00bffd40dfffd45ef80009fcefd09fffff99f909fb5effff808fff90",
  "dfffff9dfffff90004dd0000df80008fb0000de50008fd0000bf9000",
  "09fff808fd0de58fb0de50bfff805efffd4bf809f99f90bf80bfff90",
  "09ffe509ffffd4bf80bf89fffff80dfecf80005ee55efffb05effd00"
}

local function digits(make)
  local bytes = {}
  for row = 1, 0, -1 do
    for y = 7, 0, -1 do
      for d = 1, 10 do
        local cells = masks[row * 10 + d]
        for x = 1, 7 do
          local index = y * 7 + x
          bytes[#bytes + 1] = string.char(255, 255, 255, tonumber(cells:sub(index, index), 16) * 17)
        end
      end
    end
  end
  return make(70, 16, table.concat(bytes))
end

local function blurAxis(size, pad, sigma, shrink)
  local radius = floor(sigma * 3 + 0.5)
  local sum, total = {}, 0
  for v = -radius, radius do
    total = total + math.exp(-0.5 * v * v / (sigma * sigma))
    sum[v] = total
  end
  
  local function integral(x)
    return x < -radius and 0 or x >= radius and 1 or sum[x] / total
  end
  
  local values = {}
  for i = 0, size + pad * 2 - 1 do
    values[i] = integral(i - pad - shrink) - integral(i - pad - size + shrink)
  end
  return values
end

local function shadow(make, w, h, inside)
  local pad = inside and 0 or 14
  local sigma, shrink = inside and 5 or 4.5, inside and 3 or 0
  local ax, ay = blurAxis(w, pad, sigma, shrink), blurAxis(h, pad, sigma, shrink)
  local pixels = {}
  for y = 0, h + 2 * pad - 1 do
    for x = 0, w + 2 * pad - 1 do
      local amount = ax[x] * ay[y]
      if inside then
        if x == 0 or x == w - 1 or y == 0 or y == h - 1 then
          pixels[#pixels + 1] = string.char(228, 219, 208, 255)
        else
          pixels[#pixels + 1] = string.char(232, 223, 209, floor(61 * (1 - amount) + 0.5))
        end
      else
        pixels[#pixels + 1] = string.char(235, 200, 123, floor(119 * amount + 0.5))
      end
    end
  end
  return make(w + 2 * pad, h + 2 * pad, table.concat(pixels))
end

local function surface(bank, key, make, w, h, inset)
  local item = bank[key]
  w, h = max(1, floor(w + 0.5)), max(1, floor(h + 0.5))
  if not item or item.w ~= w or item.h ~= h then
    if item then
      U.Object.Destroy(item.texture)
    end
    item = {
      w = w,
      h = h,
      texture = shadow(make, w, h, inset)
    }
    bank[key] = item
  end
  return item.texture
end

local function etching(ui, index, x, y, width, height, unlock, cfg)
  local stroke, seal = cfg.frameWidth, 0.51
  local w, h = width - stroke, height - stroke
  if min(w, h) <= 0 or (ui.clock or 0) - unlock.start >= cfg.durationMs then
    return
  end
  local tint = tonumber(cfg.frameColor:sub(2), 16) or 15580534
  local prefix = "OrbEtch" .. index .. "_"
  
  local function part(name)
    local key = prefix .. name
    ui:box(key, x, y, 1, 1, rgb(tint, 0))
    local node = ui.nodes[key]
    return function(dx, dy, sx, sy, color, alpha)
      local show = 0 < alpha and 0 < sx and 0 < sy
      if node.graphic.enabled ~= show then
        node.graphic.enabled = show
      end
      if not show then
        return
      end
      node.rect.anchoredPosition = U.Vector2(x + dx, -y - dy)
      node.rect.sizeDelta = U.Vector2(sx, sy)
      node.graphic.color = rgb(color, alpha)
    end
  end
  
  local base, fill = part("edge"), part("cover")
  local rims, flash = {}, {}
  for j = 1, 4 do
    rims[j] = part("rim" .. j)
    flash[j] = part("shine" .. j)
  end
  local cross, stem = part("cross"), part("stem")
  
  local function rand(n)
    local value = math.sin(n * 73.23 + 1.7) * 43152.456
    return value - floor(value)
  end
  
  local function clamp(v)
    return max(0, min(1, v))
  end
  
  local function round(v)
    return floor(v + 0.5)
  end
  
  local span = 2 * (w + h)
  
  local function point(t)
    if t <= w then
      return t, 0
    end
    if t <= w + h then
      return w, t - w
    end
    if t <= 2 * w + h then
      return 2 * w + h - t, h
    end
    return 0, span - t
  end
  
  local particles, count = {}, round(cfg.particleCount * 0.45)
  for j = 0, cfg.particleCount - 1 do
    local n, trail = index * 127 + j * 13, j < count
    local along = trail and (j + rand(n) * 0.65) / count or (j - count + rand(n)) / (cfg.particleCount - count)
    local px, py = point(along * span)
    particles[j + 1] = {
      draw = part("chip" .. j),
      x = px,
      y = py,
      born = trail and 0.025 + along * (seal - 0.025) or seal + rand(n + 1) * 0.045,
      life = trail and 0.17 + rand(n + 2) * 0.09 or 0.3 + rand(n + 2) * 0.14,
      vx = (rand(n + 3) - 0.5) * (trail and 77 or 105),
      vy = -(trail and 16 or 30) - rand(n + 4) * 62,
      gravity = 440 + rand(n + 5) * 145,
      size = trail and 2 or rand(n + 6) < 0.4 and 6 or 4
    }
  end
  ui:label(prefix .. "plus", "+1", x, y, width, height, 24, true, rgb(tint))
  local label = ui.nodes[prefix .. "plus"].graphic
  local done = false
  
  local function draw(now)
    if done then
      return
    end
    local u = (now - unlock.start) / cfg.durationMs
    local edge = clamp((u - 0.025) / (seal - 0.025)) * span
    local kick = clamp((u - seal) / 0.115)
    local amp = cfg.shakePx * (1 - kick) ^ 2
    local dx, dy = round(math.sin(kick * math.pi * 2) * amp), round(math.sin(kick * math.pi * 2.5) * amp * 1.25)
    local fade = 1 - clamp((u - 0.76) / 0.2)
    base(dx, dy, width, height, 4272192, fade)
    fill(dx + stroke, dy + stroke, w - stroke, h - stroke, u < seal and 1445400 or 3153970, fade)
    local off = 0
    for j = 1, 4 do
      local length = j % 2 == 1 and w or h
      
      local function line(paint, a, b, color, alpha)
        a, b = max(off, a), min(off + length, b)
        if a >= b then
          paint(0, 0, 0, 0, 0, 0)
          return
        end
        local ax, ay = point(a)
        local bx, by = point(b)
        paint(dx + min(ax, bx), dy + min(ay, by), math.abs(bx - ax) + stroke, math.abs(by - ay) + stroke, color, alpha)
      end
      
      line(rims[j], 0, edge, tint, fade * 0.94)
      line(flash[j], u < seal and edge - 17 or 0, edge, 16775135, 1 - clamp((u - seal) / 0.09))
      off = off + length
    end
    local tx, ty = point(edge)
    cross(tx - 4, ty, 12, stroke, 16777199, u < seal and 1 or 0)
    stem(tx, ty - 4, stroke, 12, 16777199, u < seal and 1 or 0)
    for _, p in ipairs(particles) do
      local age = u - p.born
      local t, dt = age / p.life, age * 1.5
      local size = 0.82 < t and max(2, p.size - 2) or p.size
      p.draw(stroke / 2 + 2 * round((p.x + p.vx * dt) / 2), stroke / 2 + 2 * round((p.y + p.vy * dt + 0.5 * p.gravity * dt * dt) / 2), size, size, t < 0.16 and 16775643 or tint, t < 0 and 0 or 1 - clamp((t - 0.72) / 0.28))
    end
    label.color = rgb(tint, u >= seal and fade or 0)
    done = 1 <= u
  end
  
  ui.animations[#ui.animations + 1] = draw
  draw(ui.clock or 0)
end

function Slots.draw(ui, session, i, order, x, y, w, h, make, sheen, enabled)
  local state = session.world.state
  local settings = ui.data.config.interface
  local rim = settings.orbUnlock.frameWidth
  local innerW, innerH = max(0, w - rim * 2), max(0, h - rim * 2)
  local locked = i >= state.orbCapacity
  local bag = session.playback and session.playback.shownOrbs or state.orbs
  local orb = not locked and bag[i + 1]
  local filled = type(orb) == "string"
  local battle = session.battle ~= nil
  local lit = filled and enabled ~= false and session.orbLit == i and not session.playback and not session.menu and not session.status
  local over = not battle and session.orbs.gesture and session.orbs.gesture.over == i
  local bank = ui.orbSurfaces
  if not bank then
    bank = {}
    ui.orbSurfaces = bank
  end
  if order and not lit then
    ui:image("OrbGlow" .. i, surface(bank, "glow", make, w, h, false), x - 14, y - 14, w + 28, h + 28)
  end
  local edge = order and 16769697 or lit and 8682357 or locked and 4272192 or 7033452
  local fill = over and 5583173 or locked and 1445400 or battle and order and 3678517 or 1183008
  ui:box("Slot" .. i, x, y, w, h, rgb(edge))
  ui:box("OrbInset" .. i, x + rim, y + rim, innerW, innerH, rgb(lit and 2167322 or fill))
  if locked then
    return
  end
  if lit and 0 < innerW and 0 < innerH then
    ui:image("OrbSheen" .. i, sheen(ui), x + rim, y + rim, innerW, innerH)
    ui:image("OrbBevel" .. i, surface(bank, "bevel", make, innerW, innerH, true), x + rim, y + rim, innerW, innerH)
  end
  if over then
    local outline = rgb(15978638)
    ui:box("OrbDropTop" .. i, x, y, w, 2, outline)
    ui:box("OrbDropBottom" .. i, x, y + h - 2, w, 2, outline)
    ui:box("OrbDropLeft" .. i, x, y + 2, 2, h - 4, outline)
    ui:box("OrbDropRight" .. i, x + w - 2, y + 2, 2, h - 4, outline)
  end
  if filled then
    local key = "orb-" .. orb
    if battle and ui.guideAvoid then
      ui.guideAvoid[#ui.guideAvoid + 1] = {
        x = x,
        y = y,
        w = w,
        h = h
      }
    end
    local size = max(0, min(min(innerW, innerH) - (battle and 2 or 6), settings.orbs.orbIconSize * (battle and 1.3 or 1)))
    local delivery = session.orbFlights and session.orbFlights[i]
    if delivery and not delivery.landed and delivery.turn == session.playback and delivery.flight == orb and delivery.floor == state.floor and delivery.run == session.record.runId and 0 < size then
      delivery.target = {
        x = x + w / 2,
        y = y + h / 2,
        size = size
      }
    elseif 0 < size then
      ui:orbIcon("Orb" .. i, key, x + (w - size) / 2, y + (h - size) / 2, size)
    end
    if enabled ~= false then
      ui.hits[#ui.hits + 1] = {
        id = "orb" .. i,
        x = x,
        y = y,
        w = w,
        h = h
      }
    end
  end
  local number = tostring(order or i + 1)
  local bold = battle and order ~= nil
  local inset = rim + settings.battleOrbs.orbNumberInset
  local offset = battle and (bold and 4 or 2) or 0
  local nx, ny = x + inset, y + inset
  if battle then
    local bw, bh = offset * 2 + #number * (bold and 6.8 or 6.45), bold and 17 or 15
    ui:box("OrbOrderBadge" .. i, nx, ny, bw, bh, bold and rgb(15848089) or rgb(1642526, 0.85))
  end
  if not bank.digits then
    bank.digits = digits(make)
  end
  for j = 1, #number do
    local id = (j == 1 and "OrbOrder" or "OrbUnit") .. i
    local digit = tonumber(number:sub(j, j))
    ui:image(id, bank.digits, nx + offset + (j - 1) * 6.45, ny + (bold and 5 or 4), 7, 8, digit * 7, bold and 8 or 0, 7, 8)
    ui.nodes[id].graphic.color = rgb(bold and 2693158 or 12627143)
  end
  if session.orbEtch and session.orbEtch.index == i and not battle then
    etching(ui, i, x, y, w, h, session.orbEtch, settings.orbUnlock)
  end
end

function Slots.close(ui)
  local bank = ui.orbSurfaces
  if not bank then
    return
  end
  if bank.digits then
    U.Object.Destroy(bank.digits)
  end
  if bank.glow then
    U.Object.Destroy(bank.glow.texture)
  end
  if bank.bevel then
    U.Object.Destroy(bank.bevel.texture)
  end
  ui.orbSurfaces = nil
end

return Slots
