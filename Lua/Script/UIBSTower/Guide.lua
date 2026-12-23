local Guide = {}
local Widgets = require("UIBSTower/Widgets")
local U = CS.UnityEngine
local floor, min, max = math.floor, math.min, math.max

local function round(v)
  return floor(v + 0.5)
end

local function clamp(v, a, b)
  return max(a, min(v, b))
end

local function ease(u)
  return u * u * (3 - 2 * u)
end

local function rgb(hex, a)
  local c = tonumber(hex:sub(2), 16)
  return U.Color((c >> 16) / 255, (c >> 8 & 255) / 255, (c & 255) / 255, a or 1)
end

local function focus(ms, c)
  local p = max(0, ms) % c.guideCycleMs / c.guideCycleMs
  local t = p < 0.5 and 1 - p * 2 or max(0, (p - 0.68) / 0.32)
  local f = (1 - math.cos(math.pi * t)) * 0.5
  return round(c.guideReach * f), 1 - 0.4 * f, round(c.guideTravel * f)
end

local function journey(ms, c, move)
  local dt = ms - ((c.guidePulseCount or 3) - 0.35) * c.guideCycleMs
  if dt < 0 or not move then
    local d, a, t = focus(ms, c)
    return d, a, t, 0, true
  end
  local u = dt / (c.guideMoveMs or 700)
  if u < 1 then
    return 0, 1, 0, ease(u), false
  end
  local _, _, t = focus(dt - (c.guideMoveMs or 700), c)
  return 0, 1, t, 1, false
end

local function animate(ui, paint)
  ui.animations[#ui.animations + 1] = paint
  paint(ui.clock or 0)
end

function Guide.frame(ui, id, x, y, w, h, d, alpha, lever)
  local s, l = ui.data.config.interface.destination, ui.layout
  local k = l.size / 576
  local shadow = rgb(lever and "#294442" or s.shadowColor, alpha)
  local middle = rgb(lever and "#63a695" or s.middleColor, alpha)
  local light = rgb(lever and "#bdedd0" or s.lightColor, alpha)
  for i = 0, 1 do
    for j = 0, 1 do
      local key = id .. i .. j
      local cx = i == 0 and x - d * k or x + w + d * k
      local cy = j == 0 and y - d * k or y + h + d * k
      if lever or s.keepCornersVisible then
        cx = clamp(cx, l.x, l.x + l.size)
        cy = clamp(cy, l.y, l.y + l.size)
      end
      
      local function strip(part, a, b, color)
        ui:box(key .. part, cx - i * a * k, cy - j * b * k, a * k, b * k, color)
      end
      
      strip("ShadeH", s.cornerSize + 4, 12, shadow)
      strip("ShadeV", 12, s.cornerSize + 4, shadow)
      strip("MiddleH", s.cornerSize, 4, middle)
      strip("MiddleV", 4, s.cornerSize, middle)
      strip("LightH", 12, 4, light)
      strip("LightV", 4, 12, light)
    end
  end
end

local function arrow(ui, id, x, y, size, angle)
  ui:menuIcon(id, "NEXT", x + (angle == -90 and size or 0), y + (angle == 90 and size or 0), size)
  local icon = ui.nodes[id .. "Page1"]
  if icon then
    if U.Quaternion then
      icon.rect.localRotation = U.Quaternion.Euler(0, 0, angle)
    end
    if not icon.arrowShadow then
      local shadow = icon.go:AddComponent(typeof(U.UI.Shadow))
      shadow.useGraphicAlpha = true
      shadow.effectColor = rgb("#201319")
      shadow.effectDistance = U.Vector2(1, -2)
      icon.arrowShadow = shadow
    end
  end
end

local function measure(ui, id, value, size, limit)
  return Widgets.caption(ui, id, value, size, limit, 1.2)
end

local function caption(ui, id, x, y, w, h, move)
  if move then
    ui:box(id .. "Shadow", x, y + 2, w, h, rgb("#231420"))
  end
  ui:box(id .. "Border", x, y, w, h, rgb(move and "#b78967" or "#aa8069"))
  ui:box(id .. "Inset", x + 2, y + 2, w - 4, h - 4, rgb(move and "#563740" or "#4a3239"))
  ui:box(id .. "Fill", x + 4, y + 4, w - 8, h - 8, rgb(move and "#261a25" or "#291d25"))
end

function Guide.spell(ui, name, center, playback, actionLine)
  local bag = ui.guideBag
  if not (bag and name) or name == "" then
    return
  end
  local size, h = 20, 36
  local w = min(bag.w, math.ceil(Widgets.measure(ui, name, size, "guide")) + 20)
  local x = clamp(center - w / 2, bag.x, bag.x + bag.w - w)
  local y = bag.y + bag.h - h
  if bag.overflow then
    local width = min(bag.w, math.ceil(Widgets.measure(ui, bag.overflow, size, "guide")) + 2)
    actionLine(ui, "CastOverflow", bag.overflow, clamp(center - width / 2, bag.x, bag.x + bag.w - width), y - 28, width, 24, size, rgb("#ffae78"), "guide")
  end
  local key = "SpellHint"
  ui:beginPopupLayer(key, x, y, w, h, "receipt", name)
  caption(ui, key, x, y, w, h)
  actionLine(ui, key .. "Text", name, x + 10, y, w - 20, h, size, rgb("#ffe0a3"), "guide")
  ui:endPopupLayer()
  if playback then
    local timing = {
      start = 0,
      stop = playback.score.replyStart or playback.score.duration
    }
    for _, suffix in ipairs({
      "Border",
      "Inset",
      "Fill",
      "Text"
    }) do
      playback.nodes[key .. suffix] = timing
    end
  end
end

local function clearOffset(ui, x, y, w, h)
  local l, best, ox, oy = ui.layout, math.huge, 0, 0
  for dy = -192, 192, 16 do
    for dx = -320, 320, 16 do
      local left, top, cost = x + dx, y + dy, math.abs(dx) + math.abs(dy) * 1.4
      if best > cost and left >= l.right + 4 and left + w <= l.right + l.side - 4 and top >= max(126, 36 + 44 / l.scale) + 18 and top + h <= l.height - 54 then
        local free = true
        for _, r in ipairs(ui.guideAvoid or {}) do
          if left < r.x + r.w + 2 and left + w > r.x - 2 and top < r.y + r.h + 14 and top + h > r.y - 14 then
            free = false
            break
          end
        end
        if free then
          best, ox, oy = cost, dx, dy
        end
      end
    end
  end
  return ox, oy
end

function Guide.battle(ui, hit, copy)
  local l, bag = ui.layout, ui.guideBag
  local k, c = l.size / 576, ui.data.config.interface.interaction
  local s = ui.controlGuide
  if not s or s.id ~= hit.id or s.copy ~= copy then
    s = {
      id = hit.id,
      copy = copy,
      start = ui.clock or 0,
      from = s and s.box
    }
    ui.controlGuide = s
  end
  local fs = bag and 20 or max(22, 14 / l.scale)
  local side = bag and 8 or 12
  local tw, th, content, display = measure(ui, "EarlyGuideText", copy, fs, (bag and bag.w or l.side - 22) - side * 2)
  local w, h = tw + side * 2, th + (bag and 12 or 16)
  
  local function left(center)
    return clamp(center - w * 0.5, l.right + 9, l.right + l.side - 9 - w)
  end
  
  local ox, oy = 0, 0
  if not bag then
    ox, oy = clearOffset(ui, left(hit.x + hit.w / 2), hit.y - h - 34, w, h)
  end
  animate(ui, function(ms)
    local age = ms - s.start
    local spread, alpha, travel = focus(age, c)
    local blend = ease(clamp(age / min(350, c.guideMoveMs or 350), 0, 1))
    local b = hit
    if s.from and blend < 1 then
      b = {}
      for _, key in ipairs({
        "x",
        "y",
        "w",
        "h"
      }) do
        b[key] = s.from[key] + (hit[key] - s.from[key]) * blend
      end
    end
    s.box = b
    local cx = b.x + b.w / 2
    local fw, fh = max(1, round(b.w / k)) * k, max(1, round(b.h / k)) * k
    local reach = c.guideReach * k
    local x = clamp(cx - fw / 2, reach, l.width - reach - fw)
    local y = clamp(b.y + (b.h - fh) / 2, reach, l.height - reach - fh)
    Guide.frame(ui, "GuideFocus", x, y, fw, fh, spread, alpha)
    local tx, ty
    if bag then
      tx, ty = bag.x + (bag.w - w) / 2, bag.y + bag.h - h - (bag.spell and 40 or 0) - (bag.overflow and 28 or 0)
    else
      local anchor = left(cx)
      tx, ty = anchor + ox, b.y - h - 34 - travel + oy
      arrow(ui, "GuideArrow", clamp(cx - 12, anchor, anchor + w - 24), b.y - 30 - travel, 24, 0)
    end
    caption(ui, "Guide", tx, ty, w, h)
    ui:label("EarlyGuideText", display, tx + side + (bag and (tw - content) / 2 or 0), ty, content + 0.05, h, fs, bag ~= nil, rgb("#ffe0a3"), "guide")
    local label = ui.nodes.EarlyGuideText.graphic
    label.lineSpacing = Widgets.leading(ui, label.font, 1.2)
    label.verticalOverflow = U.VerticalWrapMode.Overflow
    if content > tw - 1 and th < fs * 1.5 then
      label.horizontalOverflow = U.HorizontalWrapMode.Overflow
    end
  end)
end

function Guide.walk(ui, session, route)
  local l, c = ui.layout, session.data.config.interface.interaction
  local k = l.size / 576
  local s = session.world.state
  local g = ui.walkGuide
  if not g or g.pos ~= s.pos or g.run ~= session.record.runId then
    g = {
      pos = s.pos,
      run = session.record.runId,
      elapsed = 0
    }
    ui.walkGuide = g
  end
  
  local function copy(key)
    return ui:named(session.data:text("cfg.interface.interaction." .. key, c[key]))
  end
  
  local title = {
    copy("guideHeading"),
    (copy("guideGroundHeading"))
  }
  local instruction = copy("moveInstruction")
  local fs = round(clamp(l.size * 0.025, 18, 26))
  local small = round(fs * 0.86)
  local size, pad = l.size / 25, fs * 0.56 + 2
  local limit = l.size * 0.46 - size - pad * 2
  local tw, th, textWidth, body = measure(ui, "EarlyGuideText", instruction, fs, limit)
  tw = max(tw, textWidth + 0.5)
  local headings = {}
  for i, text in ipairs(title) do
    local w, h, headingWidth, heading = measure(ui, "GuideHeading", text, small, limit)
    w = max(w, headingWidth + 0.5)
    headings[i] = {
      text = heading,
      w = max(w, tw) + 2 * pad,
      h = h + th + 6 + fs * 0.58,
      first = h
    }
  end
  local previous = ui.clock or 0
  animate(ui, function(ms)
    g.elapsed = g.elapsed + max(0, ms - previous)
    previous = ms
    local spread, alpha, travel, progress, hero = journey(g.elapsed, c, 1 < #route)
    local d = progress * (#route - 1)
    local i = floor(d) + 1
    local a, b = route[i], route[i + 1] or route[i]
    local x = round((a % 8 + (b % 8 - a % 8) * (d % 1)) * 72)
    local y = round((floor(a / 8) + (floor(b / 8) - floor(a / 8)) * (d % 1)) * 72)
    local left = x < 288
    local index = hero and 1 or 2
    local m = headings[index]
    local edge = l.x + (x + 36 + (left and 1 or -1) * (3 + travel)) * k
    local top = l.y + (y + 31) * k
    local bx, by = left and edge + size or edge - size - m.w, top - m.h / 2
    Guide.frame(ui, "WalkFocus", l.x + x * k, l.y + y * k, 72 * k, 72 * k, spread, alpha)
    arrow(ui, "WalkArrow", left and edge or edge - size, top - size / 2, size, left and -90 or 90)
    caption(ui, "WalkGuide", bx, by, m.w, m.h, true)
    local at = by + 2 + fs * 0.26
    ui:label("GuideHeading", m.text, bx + pad, at, m.w - pad * 2, m.first, small, false, rgb("#e5bc80"), "guide")
    ui:label("EarlyGuideText", body, bx + pad, at + m.first + 2, m.w - pad * 2, th, fs, false, rgb("#f5e5d0"), "guide")
  end)
end

function Guide.lever(ui, world, gate)
  local f = world:floor()
  if f.gateOpen or world:shownTile(gate).kind ~= "up" then
    ui.gateGuide = nil
    return
  end
  local p
  for i, t in ipairs(f.grid) do
    if t.kind == "lever" then
      p = i - 1
      break
    end
  end
  if not p then
    return
  end
  local g = ui.gateGuide
  if not g or g.floor ~= f or g.p ~= p then
    g = {
      floor = f,
      p = p,
      start = ui.clock or 0
    }
    ui.gateGuide = g
  end
  local l = ui.layout
  local cell = l.size / 8
  animate(ui, function(ms)
    local spread, alpha = journey(ms - g.start, ui.data.config.interface.interaction, true)
    Guide.frame(ui, "LeverFocus", l.x + p % 8 * cell, l.y + floor(p / 8) * cell, cell, cell, spread, alpha, true)
  end)
end

function Guide.guardOrbit(ui, session, p, playback)
  if not session.battle or session.confirm or session.storyBeat and session.storyBeat.ally then
    return
  end
  local e = session:battleTarget()
  if not e or e.kind ~= "enemy" or e.type == "lakeGod" or e.type == "ripperJack" then
    return
  end
  local score = playback and playback.score
  if (score and score.stance or session.combat.intent(e)) ~= "guard" then
    return
  end
  local last = score and score.hits and score.hits[#score.hits]
  local release = score and (score.interrupt and last and last.at or score.replyStart)
  local film = require("UIBSTower/BoardFilm")
  local x, y = require("UIBSTower/EndgameArena").point(session, p)
  local reduced = (session.params or {}).reducedMotion
  ui.enemyGuardFilms = ui.enemyGuardFilms or {}
  return function(plane)
    local id = "EnemyGuard" .. plane
    local path = "BSTower/art/spell-fx/seq-hero-guard-" .. plane .. ".bytes"
    
    local function paint(ms)
      if playback and (release and playback.age >= release or (playback.shownEnemyHp or 1) <= 0) then
        if ui.nodes[id] then
          ui.nodes[id].go:SetActive(false)
        end
        return
      end
      film.draw(ui, ui.enemyGuardFilms, id, path, reduced and 400 or ms % 2400, x, y)
    end
    
    paint(ui.clock or 0)
    ui.animations[#ui.animations + 1] = paint
  end
end

local warningKeys = {
  guard = {
    "stanceGuard",
    "guardOnCooldown"
  },
  charge = {
    "chargeCanInterrupt",
    "chargeOnCooldown"
  },
  lockedCharge = {
    "chargeCannotInterrupt"
  }
}

function Guide.stance(ui, session, stance, cooling)
  local keys = warningKeys[stance]
  if not (keys and not session.playback and (not session.storyBeat or not session.storyBeat.ally) and session.battle) or session.confirm then
    return
  end
  local label = ui:text(cooling and keys[2] or keys[1])
  if not label then
    return
  end
  return Guide.stanceCaption(ui, session, session.battle.p, label, stance)
end

function Guide.stanceCaption(ui, session, seat, label, stance)
  local arena = require("UIBSTower/EndgameArena")
  local ex, ey = arena.point(session, seat)
  local hx, hy = arena.point(session, session.world.state.pos)
  return Guide.captionAt(ui, "Stance", ex, ey, hx, hy, label, stance)
end

function Guide.captionAt(ui, prefix, ex, ey, hx, hy, label, stance)
  local l = ui.layout
  local k = l.size / 576
  local natural = Widgets.measure(ui, label, 16)
  local w, h = min(570, math.ceil(natural) + 12), 22
  if math.abs(hx - ex) < 32 and ey < hy and hy - ey <= 72 then
    ex = ex + (ex < 288 and 72 or -72)
  end
  local x = round(round(clamp(ex, 3 + w / 2, 573 - w / 2)) - w / 2)
  local y = round(clamp(ey + 34 + 11, 3, 573 - h))
  local guard, locked = stance == "guard" or stance == "bossMove", stance == "lockedCharge"
  local edge = rgb(guard and "#589bc9" or locked and "#df796f" or "#dca35d")
  local ink = rgb(guard and "#cbedff" or locked and "#ffc1ad" or "#ffe2a4")
  local left, top = l.x + x * k, l.y + y * k
  ui:box(prefix .. "Fill", left, top, w * k, h * k, rgb(guard and "#152235" or "#241821"))
  for i = 0, 1 do
    ui:box(prefix .. "H" .. i, left + k, top + i * (h - 1) * k, (w - 2) * k, k, edge)
    ui:box(prefix .. "V" .. i, left + i * (w - 1) * k, top + k, k, (h - 2) * k, edge)
  end
  ui:label(prefix .. "Text", label, left + 2 * k, top, (w - 4) * k, h * k, 16 * k * min(1, (w - 12) / math.max(1, natural)), true, ink)
  ui.nodes[prefix .. "Text"].graphic.horizontalOverflow = U.HorizontalWrapMode.Overflow
  ui.nodes[prefix .. "Text"].graphic.verticalOverflow = U.VerticalWrapMode.Overflow
  return {
    prefix .. "Fill",
    prefix .. "H0",
    prefix .. "V0",
    prefix .. "H1",
    prefix .. "V1",
    prefix .. "Text"
  }
end

return Guide
