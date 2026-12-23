local Board = require("UIBSTower/Board")
local Portal = require("UIBSTower/Portal")
local Picking = require("UIBSTower/BoardPicking")
local Norden = require("UIBSTower/Norden")
local StatSouls = require("UIBSTower/StatSouls")
local Art = require("UIBSTower/Art")
local Journal = require("UIBSTower/Journal")
local Bag = require("UIBSTower/Inventory")
local Story = require("UIBSTower/Story")
local StoryFilm = require("UIBSTower/StoryFilm")
local U = CS.UnityEngine
local J = require("BSTower/WorldValues")
local Hud = {}

local function rgb(r, g, b)
  return U.Color(r / 255, g / 255, b / 255, 1)
end

local edge = rgb(135, 56, 78)
local heading = rgb(219, 182, 195)

local function actionInk(ui)
  local hex = ui.data.config.interface.interaction.fightColor
  return rgb(tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16))
end

local faded = rgb(165, 151, 177)

local function clamp(min, value, max)
  return math.max(min, math.min(value, max))
end

local function frame(ui, id, x, y, w, h, button, disabled, actionId)
  ui:card(id, x, y, w, h, button and "button" or "hud", false, disabled)
  if button and not disabled then
    ui:pointerFocus(actionId or id, x, y, w, h, id)
  end
end

local function action(ui, id, x, y, w, h)
  ui.hits[#ui.hits + 1] = {
    id = id,
    x = x,
    y = y,
    w = w,
    h = h
  }
end

local function button(ui, id, label, x, y, w, h, size, disabled)
  frame(ui, id, x, y, w, h, true, disabled)
  ui:label(id .. "Label", label, x + 3, y, w - 6, h, size or 24, true, disabled and rgb(179, 157, 167) or actionInk(ui), "button")
  if not disabled then
    action(ui, id, x, y, w, h)
  end
end

function Hud.iconSheet(ui, key)
  local custom = Art["hud-" .. key]
  if not custom then
    return ui.bank:lookup("sheet", "cut-" .. key)
  end
  local tex = ui:sourceTexture(custom)
  return {
    w = tex.width,
    h = tex.height,
    pages = {
      {
        0,
        0,
        tex.width,
        tex.height,
        custom
      }
    }
  }
end

local function icon(ui, id, key, x, y, w, h, gear)
  local side = math.min(w, h)
  if key:sub(1, 4) == "orb-" then
    ui:orbIcon(id, key, x + (w - side) / 2, y + (h - side) / 2, side)
    return
  end
  if Norden.item(ui, id, key, x + (w - side) / 2, y + (h - side) / 2, side) then
    return
  end
  if StatSouls.icon(ui, id, key, x + (w - side) / 2, y + (h - side) / 2, side) then
    return
  end
  local sheet = Hud.iconSheet(ui, key)
  if sheet and not gear then
    for _, item in ipairs(ui.data.config.loot.gear) do
      if item.art == key then
        gear = item
        break
      end
    end
  end
  if gear and sheet and gear.fxEnabled ~= false and not ui.data.config.loot.sprites[key] then
    local fw, fh = sheet.w / 8, sheet.h / 6
    local scale = math.min(w / fw, h / fh)
    ui:flipbook(id, sheet, 8, 6, gear.fxCycleMs or ui.data.catalog.fieldDefaults.gearFxCycleMs, x + (w - fw * scale) / 2, y + (h - fh * scale) / 2, fw * scale, fh * scale)
    return
  end
  if sheet and not gear and key ~= "rabbitWatch" and not ui.data.config.loot.sprites[key] then
    local side = math.min(w, h)
    ui:flipbook(id, sheet, 8, 6, 2800, x + (w - side) / 2, y + (h - side) / 2, side, side)
    return
  end
  local entry = ui.bank:lookup("image", "loot-icon-" .. key) or ui.bank:lookup("image", "loot-" .. key) or ui.bank:lookup("image", key)
  if entry then
    local ratio = math.min(w / entry.w, h / entry.h)
    local pw, ph = entry.w * ratio, entry.h * ratio
    ui:frame(id, entry, 0, 0, entry.w, entry.h, x + (w - pw) / 2, y + (h - ph) / 2, pw, ph)
  else
    local tex = ui:texture(key)
    if tex then
      local ratio = math.min(w / tex.width, h / tex.height)
      ui:image(id, tex, x + (w - tex.width * ratio) / 2, y + (h - tex.height * ratio) / 2, tex.width * ratio, tex.height * ratio)
    end
  end
end

Hud.icon = icon
local Widgets = require("UIBSTower/Widgets")
local measure = Widgets.measure
Hud.measure = measure

function Hud.bagHeading(ui, session, x, y, inner, battle, enabled)
  local s = session.world.state
  local bag = session.playback and session.playback.shownOrbs or s.orbs
  local title = ui:format("orbBag", {
    used = #bag,
    capacity = s.orbCapacity
  })
  if battle then
    local size = math.min(22, inner * 0.052)
    local h, sortW = 40, inner * 0.26
    if x then
      local sort = ui:text("sortOrbs")
      local labelSize = math.min(24, inner * 0.058)
      labelSize = math.min(labelSize, (sortW - 8) * labelSize / math.max(1, measure(ui, sort, labelSize)))
      ui:label("OrbBagTitle", title, x, y, inner - sortW - 8, h, size, false, heading)
      button(ui, "sortOrbs", sort, x + inner - sortW, y, sortW, h, math.floor(labelSize + 0.5), not enabled or #bag == 0)
      ui.guideAvoid[#ui.guideAvoid + 1] = {
        x = x,
        y = y,
        w = inner,
        h = h
      }
    end
    return h
  end
  local book, sort = ui:text("spellbook"), ui:text("sortOrbs")
  local size, titleSize = 30, ui.data.config.interface.layout.journalFontSize + 2
  local titleW = measure(ui, title, titleSize) + 2 * utf8.len(title)
  local pad = 34
  local bookW, sortW = measure(ui, book, size) + pad, measure(ui, sort, size) + pad
  if inner < bookW + sortW + 6 then
    size = size * (inner - 2 * pad - 6) / (bookW + sortW - 2 * pad)
    bookW, sortW = measure(ui, book, size) + pad, measure(ui, sort, size) + pad
  end
  local buttonH = math.max(56, size * 1.1 + 24)
  local lineHeight = titleSize * 1.2
  local wrap = inner < titleW + bookW + sortW + 14
  local titleH = wrap and lineHeight * math.max(1, math.ceil(titleW / inner)) or buttonH
  local total = buttonH + (wrap and titleH + 4 or 0)
  if not x then
    return total
  end
  local by = y + total - buttonH
  ui:label("OrbBagTitle", title, x, y, wrap and inner or inner - bookW - sortW - 14, titleH, math.floor(titleSize + 0.5), false, heading)
  button(ui, "sortOrbs", sort, x + inner - bookW - sortW - 6, by, sortW, buttonH, math.floor(size + 0.5), not enabled or #bag == 0)
  button(ui, "book.open", book, x + inner - bookW, by, bookW, buttonH, math.floor(size + 0.5))
  return total
end

local function headerSize(l)
  return math.max(90, 44 / l.scale)
end

local function touchSize(l)
  return math.max(64, 44 / l.scale)
end

local function timeText(ms)
  local seconds = math.floor(math.max(0, ms or 0) / 1000)
  return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

function Hud.entry(ui, session)
  local localRun = session.network.editorLocal
  local settings = ui.data.config.portSettings or {}
  local cost = session.record.startClarityCost or localRun and (settings.clarityCost or ui.data.catalog.portDefaults.clarityCost)
  ui:journeyEntry(session, ui.data.config.names.game.title, cost, ui:text("newGame"))
end

local function floorToast(ui, session, title)
  local toast = session.floorToast
  if not toast or session.menu or session.opening or session.choices or session.storyBeat or session.encounter or session.door or session.clueReading or session.battle or session.trainIntro or session.world.state.floor ~= toast.floor then
    return
  end
  local l = ui.layout
  local w, h = l.size * 1.1, math.floor(49.95 + 50 / l.scale + 0.5)
  local x, y = l.x - 0.05 * l.size, l.y + l.size * 0.42
  local strips = {}
  
  local function strip(index, from, span, alpha)
    local graphic = ui:box("FloorBand" .. index, x + from * w, y, span * w + 0.45, h, U.Color(0, 0, 0, 0))
    strips[#strips + 1] = {graphic, alpha}
  end
  
  strip(0, 0.2, 0.6, 1)
  for j = 1, 12 do
    local span = 0.016666666666666666
    strip(j, (j - 1) * span, span, (j - 0.5) / 12)
    strip(12 + j, 1 - j * span, span, (j - 0.5) / 12)
  end
  ui:label("FloorBandTitle", title, x, y, w, h, 37, true)
  local label = ui.nodes.FloorBandTitle.graphic
  local last
  
  local function pulse(clock)
    local age = clock - toast.start
    if 1700 <= age then
      if last ~= -1 then
        for _, v in ipairs(strips) do
          v[1].gameObject:SetActive(false)
        end
        label.gameObject:SetActive(false)
        last = -1
      end
      return
    end
    local alpha = math.max(0, math.min(1, age / 300, (1700 - age) / 300))
    if last == alpha then
      return
    end
    last = alpha
    for _, v in ipairs(strips) do
      v[1].color = U.Color(0.06666666666666667, 0.03137254901960784, 0.0784313725490196, v[2] * alpha * 238 / 255)
    end
    label.color = U.Color(0.9529411764705882, 0.9176470588235294, 0.8666666666666667, alpha)
  end
  
  ui.animations[#ui.animations + 1] = pulse
  pulse(ui.clock or 0)
end

local pulseInk = {
  HealthValue = rgb(105, 255, 173),
  Value1 = rgb(255, 135, 94),
  Value2 = rgb(113, 204, 255),
  Value3 = rgb(255, 220, 97),
  Value4 = rgb(83, 255, 235),
  ObserverScore = rgb(83, 255, 235),
  BagCount1 = rgb(255, 220, 130),
  BagCount2 = rgb(255, 128, 150),
  BagCount3 = rgb(112, 230, 255)
}
local pulseKeys = {
  {
    0,
    1,
    0
  },
  {
    0.13,
    1.18,
    0.16
  },
  {
    0.32,
    0.98,
    -0.04
  },
  {
    0.49,
    1.06,
    0.05
  },
  {
    0.66,
    1,
    0
  },
  {
    1,
    1,
    0
  }
}
local lossInk = rgb(255, 64, 87)
local lifeTint = rgb(255, 255, 255)

local function lifeNumber(id)
  return id == "HealthValue" or id == "EnemyHealth"
end

local function pulsePose(t)
  local keys = pulseKeys
  for i = 2, #keys do
    local a, b = keys[i - 1], keys[i]
    if t <= b[1] then
      local u = (t - a[1]) / (b[1] - a[1])
      return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
    end
  end
  return 1, 0
end

local function observeNumber(ui, session, id, value)
  local run = session.record and session.record.runId
  local history = ui.hudValues
  if not history or history.run ~= run then
    history = {run = run}
    ui.hudValues = history
  end
  local mark = history[id]
  local owner = id == "EnemyHealth" and session.battle or nil
  if not mark or mark.owner ~= owner then
    mark = {value = value, owner = owner}
    history[id] = mark
  end
  local now = session.elapsedMs
  if mark.value ~= value then
    if id == "HealthValue" or id:sub(1, 8) == "BagCount" then
      mark.gain = not (not (value > mark.value) or id == "HealthValue" and session.playback) and value - mark.value or nil
      mark.gainAt = now
    end
    mark.capGain = id == "HealthMax" and value > mark.value
    if lifeNumber(id) or mark.capGain then
      mark.loss = value < mark.value
      mark.duration = mark.loss and 640 or 520
      mark.ink = mark.loss and lossInk or pulseInk.HealthValue
    else
      mark.duration = nil
      mark.ink = value < mark.value and rgb(255, 115, 110) or pulseInk[id]
    end
    mark.value, mark.at = value, now
  end
  return mark
end

local function receipt(ui, session, id, mark, x, y, w, h)
  if not mark.gain then
    return
  end
  local span = ui.data.config.interface.interaction.noticeMs
  if span <= session.elapsedMs - mark.gainAt then
    mark.gain = nil
    return
  end
  local parts = {}
  local text = "+" .. mark.gain
  local key = id ~= "HealthValue"
  local tag = id .. "Gain"
  local color = key and rgb(255, 223, 141) or rgb(195, 243, 200)
  if key then
    local entry = ui.bank:lookup("ui", "__UI_KEY_GAIN_FRAME__")
    local tex = entry and ui:sourceTexture(entry.pages[1][5])
    if tex then
      local xs, ys = {
        0,
        10,
        w - 10,
        w
      }, {
        0,
        10,
        h - 10,
        h
      }
      for row = 1, 3 do
        for col = 1, 3 do
          local name = tag .. row .. col
          ui:image(name, tex, x + xs[col], y + ys[row], xs[col + 1] - xs[col], ys[row + 1] - ys[row], (col - 1) * 5, (row - 1) * 5, 5, 5)
          parts[#parts + 1] = ui.nodes[name]
        end
      end
    end
    local tw = measure(ui, text, 19) + 6
    x, y, w, h = x + w - tw - 7, y + 6, tw, 19
  else
    w, h = measure(ui, text, 22) + 18, 30
    x = x - w
    ui:box(tag .. "Edge", x, y, w, h, rgb(100, 134, 110))
    ui:box(tag .. "Back", x + 1, y + 1, w - 2, h - 2, rgb(28, 40, 37))
    parts[1], parts[2] = ui.nodes[tag .. "Edge"], ui.nodes[tag .. "Back"]
  end
  ui:label(tag, text, x, y, w, h, key and 19 or 22, true, color)
  local label = ui.nodes[tag]
  label.graphic.verticalOverflow = U.VerticalWrapMode.Overflow
  parts[#parts + 1] = label
  
  local function animate()
    if not mark.gain then
      return
    end
    local t = (session.elapsedMs - mark.gainAt) / span
    if 1 <= t then
      for _, node in ipairs(parts) do
        node.go:SetActive(false)
      end
      mark.gain = nil
    elseif key and (not session.params or not session.params.reducedMotion) then
      local enter, exit = math.max(0, 1 - t / 0.08), math.max(0, (t - 0.86) / 0.14)
      label.rect.anchoredPosition = U.Vector2(x, -y - 4 * enter + 3 * exit)
      label.graphic.color = U.Color(color.r, color.g, color.b, 1 - 0.35 * enter - exit)
    end
  end
  
  ui.animations[#ui.animations + 1] = animate
  animate()
end

local function numeric(ui, session, id, value, text, x, y, w, h, size, center, color, style, mark)
  mark = mark or observeNumber(ui, session, id, value)
  local life = lifeNumber(id) or mark.capGain
  local reduced = (id:sub(1, 8) == "BagCount" or id == "HealthMax") and session.params and session.params.reducedMotion
  local duration = reduced and 340 or mark.duration or 660
  local active = mark.at and duration > session.elapsedMs - mark.at
  local liveHp = not lifeNumber(id) or session.playback or session.battle
  local atlas = not reduced and (active or liveHp) and ui:texture("hud-pulse")
  local tag = id .. "Pulse"
  if atlas then
    ui:node(tag, "RawImage", 0, 0, 0, 0)
  end
  ui:label(id, text, x, y, w, h, size, center, color, style)
  local n = ui.nodes[id]
  n.graphic.horizontalOverflow = U.HorizontalWrapMode.Overflow
  n.graphic.verticalOverflow = U.VerticalWrapMode.Overflow
  n.rect.localScale = U.Vector3(1, 1, 1)
  if life then
    n.presentHealth = nil
  end
  if not active then
    mark.at = nil
    if not liveHp then
      return
    end
    if atlas then
      ui.nodes[tag].go:SetActive(false)
    end
  end
  local ink = n.graphic.color
  local width = id:sub(1, 5) == "Value" and math.min(size * 3.2, w) or id:sub(1, 8) == "BagCount" and size * 2.65 or w + 0.55 * size
  local height = 1.325 * size
  
  local function lifeGeometry()
    width, height = math.max(size * 3.25, w + 1.2 * size), size * 1.9
  end
  
  if life then
    lifeGeometry()
  end
  
  local function paint()
    if not n.used then
      return
    end
    local t = clamp(0, (session.elapsedMs - mark.at) / (reduced and 340 or mark.duration or 660), 1)
    local scale, rise = 1, 0
    if not life then
      scale, rise = pulsePose(t)
    end
    
    local function mix(a, b, k)
      return U.Color(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1)
    end
    
    if reduced then
      n.graphic.color = mix(mark.ink, ink, math.max(0, (t - 0.65) / 0.35))
    elseif life then
      n.graphic.color = mix(mark.ink, ink, math.max(0, (t - 0.6) / 0.4))
    else
      n.graphic.color = t < 0.32 and mix(rgb(255, 247, 210), mark.ink, math.max(0, (t - 0.13) / 0.19)) or mix(mark.ink, ink, math.max(0, (t - 0.66) / 0.34))
    end
    if n.graphic.text ~= text then
      n.graphic.text = text
    end
    if atlas then
      if t == 1 then
        ui.nodes[tag].go:SetActive(false)
      else
        local frame = math.floor(t * 24)
        local row = math.floor(frame / 6) + (mark.loss and 8 or life and 4 or 0)
        ui:image(tag, atlas, x + (w - width * scale) / 2, y + (h - height * scale) / 2 - rise * size, width * scale, height * scale, frame % 6 * 64, row * 32, 64, 32)
        ui.nodes[tag].graphic.color = life and lifeTint or mark.ink
      end
    end
    if t == 1 then
      mark.at = nil
      n.graphic.color = ink
      if n.graphic.SetVerticesDirty then
        n.graphic:SetVerticesDirty()
      end
    end
  end
  
  local function paintNow()
    local fixed = ui.fixedOrder
    ui.fixedOrder = true
    paint()
    ui.fixedOrder = fixed
  end
  
  if liveHp then
    local right = x + w
    
    function n.presentHealth(hp)
      if mark.value == hp and n.graphic.text == tostring(hp) then
        return
      end
      text = tostring(hp)
      n.graphic.text = text
      if mark.value == hp then
        return
      end
      observeNumber(ui, session, id, hp)
      w = measure(ui, n.graphic.text, size)
      lifeGeometry()
      if id == "HealthValue" then
        x = right - w
        ui.nodes.HealthIconAnchor.rect.anchoredPosition = U.Vector2(x - 45.75, -y)
      else
        ui.nodes.EnemyHealthSuffix.rect.anchoredPosition = U.Vector2(x + w, -y)
      end
      n.rect.sizeDelta = U.Vector2(w, h)
      n.rect.anchoredPosition = U.Vector2(x, -y)
      paintNow()
    end
  end
  ui.animations[#ui.animations + 1] = function()
    if mark.at then
      paint()
    end
  end
  if active then
    paintNow()
  end
end

function Hud.enemyHealth(ui, session, hp, maxHp, x, y, h)
  local prefix, suffix = ui:format("enemyLife", {hp = "\001", max = maxHp}):match("^(.-)\001(.*)$")
  local left = x + measure(ui, prefix .. "0", 21) - measure(ui, "0", 21)
  local value = tostring(hp)
  local w = measure(ui, value, 21)
  ui:label("EnemyHealthPrefix", prefix, x, y, left - x + 2, h, 21)
  numeric(ui, session, "EnemyHealth", hp, value, left, y, w, h, 21, true)
  ui:label("EnemyHealthSuffix", suffix, left + w, y, measure(ui, suffix, 21) + 2, h, 21)
end

function Hud.returnButton(ui, session)
  local l = ui.layout
  local compact = l.side <= 560
  local cy = 24 + headerSize(l) / 2
  local height = touchSize(l)
  local btn = compact and height or height * 16 / 9
  local blocked = not not session.battle
  frame(ui, "ReturnButton", l.left, cy - height / 2, btn, height, true, blocked, "exit")
  local arrow = math.min(btn - 32, (height - 20) * 0.58 * 5 / 3)
  ui:image("Return", ui:texture("uiReturn"), l.left + (btn - arrow) / 2, cy - arrow * 0.3, arrow, arrow * 0.6)
  if blocked then
    ui.nodes.Return.graphic.color = rgb(179, 157, 167)
  else
    action(ui, "exit", l.left, cy - height / 2, btn, height)
  end
  return btn, cy, height
end

function Hud.observerBalance(session)
  local s = session.world and session.world.state
  local profile = session.record and session.record.profile
  local score = profile and (profile.observerOffset or profile.observerSouls) or 0
  local observer = s and s.localObserver
  for _, sources in pairs(type(observer) == "table" and observer.earned or {}) do
    for _, n in pairs(sources) do
      if type(n) == "number" then
        score = score + n
      end
    end
  end
  return math.max(0, score)
end

function Hud.header(ui, session, deferControls, story)
  local l = ui.layout
  local compact = l.side <= 560
  local btn, cy, height = Hud.returnButton(ui, session)
  local titleX = l.left + btn + 14
  if not compact then
    ui:image("Brand", ui:texture("uiBrand"), titleX, cy - 12, 24, 24)
    titleX = titleX + 42
  end
  local s = session.world and session.world.state
  local score = Hud.observerBalance(session)
  local width = clamp(38, l.side * 0.14, 64)
  local number = math.floor(clamp(20, l.side * 0.08, 32) + 0.5)
  local badgeRight = l.left + l.side
  local digits = measure(ui, tostring(score), number, "bold")
  local badgeX = badgeRight - digits - width - 3
  local titleW = math.max(1, (not (not s or story) and badgeX - 14 or badgeRight) - titleX)
  local titleSize = compact and 29 or 34
  local line = ui.supplement and 1.5 or 1
  local titleH = titleSize * line
  local top = cy - (titleH + 8 + 16 * line) * 0.5
  
  local function title(id, text, y, h, size, color)
    ui:label(id, text, titleX, y, titleW, h, size, false, color)
    local label = ui.nodes[id].graphic
    local full = label.preferredWidth or 0
    if full > titleW then
      label.fontSize = math.max(1, math.floor(size * titleW / full))
    end
  end
  
  title("Title", ui.data.config.names.game.title, top, titleH, titleSize)
  local tiers = ui.data.config.difficulties
  local tierName = tiers[1].name
  for _, row in ipairs(tiers) do
    if s and row.id == s.difficulty then
      tierName = row.name
      break
    end
  end
  title("Subtitle", tierName, top + titleH + 8, 16 * line, 16, rgb(189, 148, 169))
  if not s then
    return
  end
  if not story then
    icon(ui, "ObserverSoul", "observerSoul", badgeX, cy - width / 2, width, width)
    numeric(ui, session, "ObserverScore", score, tostring(score), badgeRight - digits - 1, cy - 20, digits + 2, 40, number, true, rgb(245, 220, 170), "bold")
  end
  if not deferControls then
    Hud.navigation(ui, session)
  end
end

function Hud.navigation(ui, session)
  local l, s = ui.layout, session.world.state
  local cy = 24 + headerSize(l) / 2
  local height = touchSize(l)
  local compact = l.side <= 439 or ui.height and ui.height <= 540 and l.side <= 500
  local medium = l.side <= 560
  local size = math.floor(math.max(24, 16 / l.scale) + 0.5)
  local right = l.right + l.side
  local inset = medium and 16 or math.max(22, 9 / l.scale) + 2
  local gap = medium and 6 or size / 2
  local w = compact and height or math.max(height, 2 * inset + size + gap + measure(ui, ui:text("settings"), size))
  frame(ui, "SettingsButton", right - w, cy - height / 2, w, height, true, false, "settings")
  ui:menuIcon("SettingsIcon", "GEAR", right - w + (compact and (w - size) / 2 or inset), cy - size / 2, size)
  if not compact then
    ui:label("SettingsText", ui:text("settings"), right - w + inset + size + gap, cy - height / 2, w - inset - size - gap - 4, height, size, false, actionInk(ui), "button")
  end
  if not session.status then
    action(ui, "settings", right - w, cy - height / 2, w, height)
  end
  local clockSize = math.floor(clamp(22, l.side * 0.056, 30) + 0.5)
  local titleSize = math.floor(clamp(14, l.side * 0.036, 18) + 0.5)
  local time = timeText(session.clockMs or s.playTimeMs)
  local clockW = math.min(l.side * 0.36, math.max(measure(ui, ui:text("journeyClock"), titleSize), measure(ui, time, clockSize, "bold")) + 2)
  local clockX = right - w - 15 - clockW
  
  local function fitClock(label, value, size)
    label.alignment = U.TextAnchor.MiddleRight
    label.horizontalOverflow = U.HorizontalWrapMode.Overflow
    label.verticalOverflow = U.VerticalWrapMode.Overflow
    label.fontSize = size
    label.text = value
    local width = label.preferredWidth or 0
    if width <= 0 then
      width = utf8.len(value) * size * (value:find(":", 1, true) and 0.76 or 1)
    end
    local limit = math.max(clockW, math.min(l.side * 0.36, width))
    if width > limit then
      label.fontSize = math.max(1, math.floor(size * limit / width))
    end
  end
  
  local titleH = (height - 3 + titleSize - clockSize) * 0.5
  ui:label("ClockTitle", "", clockX, cy - height / 2, clockW, titleH, titleSize, true, rgb(209, 179, 192))
  fitClock(ui.nodes.ClockTitle.graphic, ui:text("journeyClock"), titleSize)
  ui:label("JourneyTime", "", clockX, cy - height / 2 + titleH + 3, clockW, height - titleH - 3, clockSize, true, rgb(255, 224, 168), "bold")
  
  local function showTime()
    local label = ui.nodes.JourneyTime.graphic
    local value = timeText(session.clockMs or s.playTimeMs)
    if label.text ~= value then
      fitClock(label, value, clockSize)
    end
  end
  
  ui.animations[#ui.animations + 1] = showTime
  showTime()
  local depth = s.floor + 1 == #s.floors and ui:text("hiddenDepth") or s.floor + 1
  local room = math.max(40, clockX - l.right - 15)
  local depthSize = math.floor(math.min(439 >= l.side and 32 or 34, room * 0.17) + 0.5)
  local title = ui:format("floor", {n = depth})
  ui:label("Depth", title, l.right, cy - height / 2, room, height, depthSize, false, rgb(255, 221, 163))
  floorToast(ui, session, title)
end

local slots = {
  "weapon",
  "armor",
  "head",
  "ring"
}
local slotArt = {
  weapon = "sword",
  armor = "shield",
  head = "helmet",
  ring = "violet"
}
local stats = {
  {"atk", "gemRed"},
  {"def", "gemBlue"},
  {"critChance", "gemYellow"},
  {"gold", "soul"}
}

local function hero(ui, session, x, y, w, h)
  local s = session.world.state
  local treasure = Bag.rules(session)
  frame(ui, "Stats", x, y, w, h)
  local content = w - 34
  local iconSize = clamp(16, content * 0.07, 42)
  local statSize = clamp(22, content * 0.09, 36)
  local statsH = iconSize + 2 + 1.1 * statSize
  local statsY = y + h - 22 - statsH
  local barY = statsY - 23
  local healthY = barY - 51
  local bodyY = y + 19
  local ruleY = healthY - 11
  local loadoutH = ruleY - 9 - bodyY
  local opt = ui.data.config.interface.layout
  local portraitW = math.min(content * 0.33, opt.heroPortraitSize)
  local nameSize = clamp(29, content * 0.08, 42)
  local nameH = nameSize * 1.14
  local bodyH = math.min(loadoutH, portraitW + nameH)
  local py = bodyY + (loadoutH - bodyH) / 2
  local imgH = bodyH - nameH
  local ratio = math.min(portraitW, imgH) / 144
  ui.portraitFeet, ui.portraitScale = py + imgH - 6 * ratio, 2 * ratio
  if s.dead then
    ui:fallenHero("HeroPortrait", x + w / 2, py + imgH - 6 * ratio, 2 * ratio)
  else
    local heroId, _, sx, sy, pw, ph = Board.hero(ui.data, {
      facing = {0, 1}
    }, 0, false)
    local tex = ui:texture(heroId)
    pw, ph = pw or tex.width, ph or tex.height
    local nativeW = math.floor(128 * pw / ph + 0.5)
    local nativeH = math.floor(ph * nativeW / pw + 0.5)
    local sole = heroId == "grimmFront" and 76 or ph - 2
    local left = x + w / 2 - math.floor(nativeW / 2) * ratio
    local top = py + imgH + (-13 - math.floor(sole * nativeW / pw + 0.5)) * ratio
    ui:image("HeroPortrait", tex, left, top, nativeW * ratio, nativeH * ratio, sx, sy, pw, ph)
  end
  ui:label("HeroName", ui:text("hero"), x + (w - portraitW) / 2, py + imgH, portraitW, nameH, math.floor(nameSize + 0.5), true)
  local gap = clamp(3, content * 0.014, 12)
  local col = (content - portraitW - 2 * gap) / 2
  local chip = math.min(col, 176)
  local chipH = math.min(opt.gearButtonHeight, (loadoutH - 10) / 2)
  for i, slot in ipairs(slots) do
    local left = x + 17 + (2 < i and col + 2 * gap + portraitW or 0) + (col - chip) / 2
    local top = bodyY + (loadoutH - (2 * chipH + 10)) / 2 + (i - 1) % 2 * (chipH + 10)
    local item = s.equipped and s.equipped[slot]
    local font = clamp(18, 0.058 * content, 28)
    local iw = opt.gearIconSize
    local english = ui.data.languageId == "en-US"
    local stacked = content <= 275 or english and content <= 420
    local text = ui.data.config.names.slots[slot]
    local space = english and 4 or clamp(2, content * 0.012, 8)
    if english then
      iw = math.min(iw, stacked and chipH - 24 or (chip - 10) * 0.29)
      font = clamp(16, 0.04 * content, 23)
    elseif stacked then
      iw, font = math.min(iw, chipH - 26), 18
    end
    local textW = stacked and chip - 10 or math.min(chip - iw - space - 10, english and measure(ui, text, font) or 2 * font)
    local inkW = measure(ui, text, font)
    if textW < inkW then
      font = math.max(1, math.floor(font * textW / inkW))
    end
    local pad = stacked and (chip - iw) * 0.5 or (chip - iw - space - textW) * 0.5
    local line = stacked and font * 1.2 + 1 or 0
    frame(ui, "Equip" .. slot, left, top, chip, chipH, true, false, "gear." .. slot)
    local gear = type(item) == "string" and treasure.gear(item)
    local iy = top + (chipH - iw - line) / 2
    icon(ui, "Equipped" .. slot, gear and gear.art or slotArt[slot], left + pad, iy, iw, iw, gear)
    ui:label("SlotName" .. slot, text, stacked and left + 5 or left + pad + iw + space, stacked and iy + iw + 1 or top, textW, stacked and line - 1 or chipH, math.floor(font + 0.5), stacked, actionInk(ui), "button")
    ui.nodes["SlotName" .. slot].graphic.horizontalOverflow = U.HorizontalWrapMode.Overflow
    action(ui, "gear." .. slot, left, top, chip, chipH)
  end
  ui:box("HeroRule", x + 17, ruleY, content, 2, edge)
  ui:label("HealthName", ui:text("hp"), x + 17, healthY, content * 0.36, 42, 25, false, rgb(210, 171, 180))
  local shownHp = session.playback and session.playback.shownHeroHp or s.hp or 0
  local hp = tostring(shownHp)
  local max = tostring(session.world:maxHp())
  local hpWidth = measure(ui, hp, 38)
  local maxWidth = measure(ui, "\239\188\143" .. max, 22)
  local digitsWidth = measure(ui, max, 22)
  local start = x + w - 17 - maxWidth - 7.5 - hpWidth - 42
  Widgets.viewport(ui, "HealthIconAnchor", start, healthY, 42, 42, function()
    icon(ui, "HealthSoul", "soulFragment", 0, 0, 42, 42)
  end)
  numeric(ui, session, "HealthValue", shownHp, hp, start + 45.75, healthY, hpWidth, 38, 38, true, rgb(244, 195, 206))
  local capInk = rgb(190, 155, 171)
  ui:label("HealthSeparator", "\239\188\143", x + w - 17 - maxWidth, healthY + 14, maxWidth - digitsWidth, 22, 22, true, capInk)
  numeric(ui, session, "HealthMax", session.world:maxHp(), max, x + w - 17 - digitsWidth, healthY + 14, digitsWidth, 22, 22, true, capInk)
  Hud.lifeTrack(ui, session, "HealthValue", x + 17, barY, content, shownHp, session.world:maxHp())
  local colgap = math.min(0.006 * content, 5)
  local cw = (content - colgap * 3) / 4
  for i, row in ipairs(stats) do
    local bx = x + 17 + (i - 1) * (cw + colgap)
    local font = clamp(12, content * 0.053, 25)
    local txt = ui:text(row[1])
    local iw = i == 4 and font * 1.45 or iconSize
    local spacing = math.min(0.007 * content, 5)
    local labelW = measure(ui, txt, font)
    local maxW = cw - iw - spacing
    if labelW > maxW then
      font = math.floor(font * maxW / labelW)
      labelW = maxW
    end
    local pad = (maxW - labelW) / 2
    icon(ui, "StatIcon" .. i, row[2], bx + pad, statsY + (iconSize - iw) / 2, iw, iw)
    ui:label("Stat" .. i, txt, bx + pad + iw + spacing, statsY, labelW, iconSize, math.floor(font + 0.5), true, rgb(189, 157, 168))
    ui.nodes["Stat" .. i].graphic.horizontalOverflow = U.HorizontalWrapMode.Overflow
    local value = row[1] == "gold" and s.gold or treasure.stat(s, row[1])
    numeric(ui, session, "Value" .. i, value, tostring(value) .. (row[1] == "critChance" and "%" or ""), bx, statsY + iconSize + 2, cw, statSize * 1.1, math.floor(statSize + 0.5), true)
  end
  receipt(ui, session, "HealthValue", ui.hudValues.HealthValue, x + w - 17, barY + 14)
end

function Hud.lifeTrack(ui, session, id, x, y, w, hp, maximum)
  local enemy = id == "EnemyHealth"
  local prefix = enemy and "EnemyHealth" or "Health"
  local n = ui.nodes[id]
  local mark = ui.hudValues[id]
  local bar = mark.bar or {}
  mark.bar = bar
  local glow
  if not enemy and (session.healFx or session.playback) then
    ui:box("HealthGainGlow", x - 3, y - 3, w + 6, 20, U.Color(0, 0, 0, 0))
    glow = ui.nodes.HealthGainGlow.graphic
  end
  ui:box(enemy and "EnemyHealthBorder" or "HealthTrack", x, y, w, 14, rgb(121, 84, 95))
  x, y, w = x + 1, y + 1, w - 2
  ui:box(enemy and "EnemyHealthTrack" or "HealthBack", x, y, w, 12, rgb(40, 24, 35))
  
  local function strip(key, dy, h, color)
    ui:box(key, x, y + dy, 0, h, color)
    local rect = ui.nodes[key].rect
    return function(width, offset)
      if offset then
        rect.anchoredPosition = U.Vector2(x + offset, -y - dy)
      end
      rect.sizeDelta = U.Vector2(width, h)
    end
  end
  
  local loss = strip(prefix .. "Loss", 0, 12, rgb(237, 56, 69))
  local bright = strip(prefix .. "LossTop", 0, 2, rgb(255, 121, 102))
  local dark = strip(prefix .. "LossBottom", 10, 2, rgb(170, 34, 57))
  local fill = strip(enemy and "EnemyHealthValue" or "HealthFill", 0, 12, rgb(222, 144, 163))
  local top = strip(prefix .. "Top", 0, 2, rgb(255, 210, 216))
  local bottom = strip(prefix .. "Bottom", 9, 3, rgb(187, 100, 125))
  local glint = strip(prefix .. "Edge", 0, 12, rgb(255, 255, 255))
  
  local function paint()
    local age = bar.at and session.elapsedMs - bar.at or 510
    local left = clamp(0, (510 - age) / 360, 1)
    if left == 0 then
      bar.at = nil
    end
    local displayed = bar.value
    local heal = not enemy and session.healFx
    if heal and 0 < heal.amount and not bar.at then
      local opts = ui.data.config.portSettings or {}
      local defaults = ui.data.catalog.portDefaults
      local elapsed = math.max(0, session.elapsedMs - heal.start)
      local flash = ui.popupReduced and (opts.reducedHealFlashMs or defaults.reducedHealFlashMs) or opts.healFlashMs or defaults.healFlashMs
      local span = opts.healBarMs or defaults.healBarMs
      if not ui.popupReduced and elapsed < span then
        local lo, hi = 0, 1
        for i = 1, 12 do
          local t = (lo + hi) * 0.5
          if t * t * (1.74 - 0.74 * t) < elapsed / span then
            lo = t
          else
            hi = t
          end
        end
        displayed = bar.value - math.min(bar.value, heal.amount / math.max(1, bar.max)) * (1 - lo * lo * (3 - 2 * lo))
      end
      if glow then
        glow.color = U.Color(0.6784313725490196, 0.9098039215686274, 0.7411764705882353, math.max(0, 1 - elapsed / math.max(1, flash)))
      end
    elseif glow then
      glow.color = U.Color(0, 0, 0, 0)
    end
    local width = clamp(0, displayed * w, w)
    bar.edge = displayed + ((bar.from or displayed) - displayed) * left * left
    local tail = bar.at and clamp(0, bar.edge * w, w) or 0
    loss(tail)
    bright(tail)
    dark(tail)
    fill(width)
    top(width)
    bottom(width)
    glint(bar.at and math.min(2, width) or 0, math.max(0, width - 2))
  end
  
  local function update(value, maxHp)
    if maxHp == bar.max and value == bar.hp then
      return
    end
    if maxHp == bar.max and value < bar.hp then
      bar.from, bar.at = bar.edge, session.elapsedMs
    else
      bar.at = nil
    end
    bar.value, bar.max, bar.hp = clamp(0, value / math.max(maxHp, 1), 1), maxHp, value
    paint()
  end
  
  if hp == bar.hp and maximum == bar.max then
    paint()
  else
    update(hp, maximum)
  end
  n.presentBar = update
  if bar.at or glow or session.playback or session.battle then
    ui.animations[#ui.animations + 1] = function()
      if bar.at or glow and session.healFx then
        paint()
      end
    end
  end
end

function Hud.health(ui, hp, maximum, id)
  local n = ui.nodes[id or "HealthValue"]
  if not n or not n.used then
    return
  end
  if n.presentHealth then
    n.presentHealth(hp)
  elseif n.graphic.text ~= tostring(hp) then
    n.graphic.text = tostring(hp)
  end
  if n.presentBar then
    n.presentBar(hp, maximum)
  end
end

local keys = {
  {
    "brassKey",
    "keyGold",
    "gold"
  },
  {
    "keyBlood",
    "keyBlood",
    "blood"
  },
  {
    "keyBlue",
    "keyBlue",
    "blue"
  }
}

local function statusAndKeys(ui, session, l, x, y, w, o)
  local s = session.world.state
  hero(ui, session, x, y, w, o.heroHeight)
  y = y + o.heroHeight + o.cardGap
  frame(ui, "Keys", x, y, w, o.inventoryHeight)
  local itemW = math.min(w - 26, measure(ui, ui:text("shopItems"), 28) + 28)
  local headH = 44.800000000000004
  ui:label("BagTitle", ui:text("bag"), x + 19, y + 13, w - 32 - itemW, headH, o.journalFontSize + 2, false, heading)
  button(ui, "inv.bag", ui:text("shopItems"), x + w - 13 - itemW, y + 13, itemW, headH, 28, not not session.battle)
  local cw = (w - 34) / 3
  ui.pickupKeyTargets = ui.pickupKeyTargets or {}
  for i, row in ipairs(keys) do
    local bx = x + 13 + (i - 1) * (cw + 4)
    local size = clamp(29, (w - 26) * 0.08, 40)
    local font = clamp(18, (w - 26) * 0.056, 24)
    local countSize = clamp(23, (w - 26) * 0.065, 32)
    local english = ui.data.languageId == "en-US"
    if english then
      font = clamp(14, (w - 26) * 0.033, 19)
    elseif w - 26 <= 275 then
      font = 17
    end
    local amount = s.keys[row[3]] or 0
    local count = tostring(amount)
    local countW = measure(ui, count, countSize)
    local label = ui:text(row[2])
    local labelH = font * (english and 1.1 or 1)
    local lineW = measure(ui, label, font)
    if english and lineW > cw - 14 then
      labelH = 2 * labelH
    elseif lineW > cw - 14 then
      font = math.floor(font * (cw - 14) / lineW)
    end
    local top = y + 13 + headH + 30
    local bottom = y + o.inventoryHeight - 17 - labelH
    local ix = bx + (cw - size - 4 - countW) / 2
    local cy = (top + bottom) / 2
    local ih = math.min(size, math.max(1, bottom - top))
    ui.pickupKeyTargets[row[3]] = {
      x = ix + size / 2,
      y = cy,
      size = size
    }
    local mark = observeNumber(ui, session, "BagCount" .. i, amount)
    receipt(ui, session, "BagCount" .. i, mark, bx, top - 30, cw, bottom + labelH + 4 - (top - 30))
    icon(ui, "BagKey" .. i, row[1], ix, cy - ih / 2, size, ih)
    numeric(ui, session, "BagCount" .. i, amount, count, ix + size + 4, cy - countSize / 2, countW, countSize, math.floor(countSize + 0.5), true, nil, nil, mark)
    ui:label("BagName" .. i, label, bx + 6, bottom, cw - 12, labelH, math.floor(font + 0.5), true)
    ui.nodes["BagName" .. i].graphic.verticalOverflow = U.VerticalWrapMode.Overflow
  end
end

function Hud.leftPanel(ui, session, l)
  local s = session.world.state
  local o = ui.data.config.interface.layout
  local x, y, w = l.left, 36 + headerSize(l), l.side
  local eligible = session.battle and not session.menu and not session.choices and not session.confirm and not session.opening and not session.status
  local base = eligible and session.playback and ui.battlePanelBase
  ui.battlePanelBase = nil
  if base and base.state == s and base.layout == l and base.lang == ui.data.languageId and not session.healFx then
    for _, node in ipairs(base) do
      node.used = true
      if not node.clipParent then
        node.rect:SetAsLastSibling()
      end
    end
    for _, paint in ipairs(base.animations) do
      ui.animations[#ui.animations + 1] = paint
    end
    ui.battlePanelBase = base
  elseif eligible and not session.playback and not session.healFx and not session.maxHpBloom then
    local first = #ui.animations + 1
    base = {
      state = s,
      layout = l,
      lang = ui.data.languageId,
      animations = {}
    }
    ui.recordPanel = base
    statusAndKeys(ui, session, l, x, y, w, o)
    ui.recordPanel = nil
    for i = first, #ui.animations do
      base.animations[#base.animations + 1] = ui.animations[i]
    end
    ui.battlePanelBase = base
  else
    statusAndKeys(ui, session, l, x, y, w, o)
  end
  y = y + o.heroHeight + o.inventoryHeight + 2 * o.cardGap
  local h = l.height - 74 - y
  frame(ui, "Journal", x, y, w, h)
  ui:label("JournalTitle", ui:text("journal"), x + 25, y + 27, w - 50, 31.2, o.journalFontSize + 2, false, heading)
  local notice = 0
  if session.hintText and session.hintText ~= "" then
    local font = o.journalFontSize
    local height = math.ceil(font * 1.4)
    ui:label("MoveHint", session.hintText, x + 36, y + 77, w - 69, height, font, false, rgb(255, 219, 155))
    local label = ui.nodes.MoveHint
    height = math.min(h - 110, math.max(height, math.ceil(label.graphic.preferredHeight or 0)))
    label.rect.sizeDelta = U.Vector2(w - 69, height)
    ui:box("MoveHintEdge", x + 25, y + 75, 3, height + 4, rgb(195, 146, 100))
    notice = height + 9
  end
  if not session.battle then
    ui.pendingEffects = nil
  end
  if ui.pendingEffects and 0 < #ui.pendingEffects then
    notice = notice + Journal.effects(ui, ui.pendingEffects, x + 25, y + 75.2 + notice, w - 50, h - 102.2 - notice, o.journalFontSize)
  end
  local liveLog = session.playback and session.playback.score.journal
  local log = liveLog or s.log
  if not log or #log == 0 then
    log = {
      ui:text("startLog")
    }
  end
  Journal.draw(ui, log, x + 25, y + 75.2 + notice, w - 50, h - 102.2 - notice, o.journalFontSize, icon)
  ui:label("MoveHelp", ui:text("moveHint"), x, l.height - 58, w * 0.55, 22, 13, false, faded)
  ui:label("SaveState", ui:text("saved"), x + w * 0.53, l.height - 58, w * 0.47, 22, 14, false, rgb(178, 156, 174))
  ui.nodes.SaveState.graphic.alignment = U.TextAnchor.MiddleRight
end

local function metOnFloor(state, f, id)
  for _, npc in ipairs(f.npcConversations or {}) do
    if npc == id then
      return true
    end
  end
  if id == "merchant" then
    local phase = f.eighthVisit and f.eighthVisit.phase
    return phase == "intro" or phase == "shop" or phase == "call" or phase == "leave" or phase == "done"
  end
  if id == "livia" then
    local lesson = state.firstOrbLesson
    return lesson and lesson.floor == state.floor and lesson.stage == "taught"
  end
  if id == "norden" then
    return f.nordenDone or type(f.nordenPage) == "number"
  end
  if id == "mabelRest" then
    return f.fifthDone or type(f.fifthPage) == "number" or f.terminalRoom == "ash" and (f.courtTalked or f.gateOpen)
  end
  return false
end

function Hud.fieldObject(ui, session, t, p)
  if t.cellarProp == 14 then
    return ui:text(t.drained and "cellarEmptyMug" or "cellarBeer"), ui:format(t.drained and "cellarEmptyHint" or "cellarBeerHint", {
      n = session.data.config.wineCellar.beerGain
    })
  end
  if t.cellarProp and t.kind == "sanctumClot" then
    return ui:text("cellarBottles"), ui:text("cellarBreakHint")
  end
  if t.barrel then
    return ui:text("cellarBarrel"), ui:text("cellarBarrelHint")
  end
  if t.nordenHole then
    return ui:text("nordenHoleTitle"), ui:text("clueInspect"), "norden-hole"
  end
  if t.decoration == "mabelTrace" then
    return ui:text("mabelTraceTitle"), ui:text("clueInspect")
  end
  local s, f = session.world.state, session.world:floor()
  local cfg = ui.data.config
  local affinity
  local id = t.decoration or t.kind
  local keys = {
    gold = "keyGold",
    blue = "keyBlue",
    blood = "keyBlood"
  }
  if t.kind == "enemy" then
    id = "enemy-" .. t.type
  elseif t.kind == "key" then
    id = keys[t.color]
  elseif t.kind == "gem" then
    id = t.color .. "Gem"
  elseif t.kind == "door" then
    id = t.color .. "Door"
  elseif t.kind == "orb" then
    id = "orb-" .. t.element
  elseif t.kind == "book" then
    id = "book-" .. t.book
  elseif t.kind == "gearDrop" then
    id = "gear-" .. t.gear[1]
  elseif t.kind == "karlLetter" and t.searchDiary then
    id = "karlDiaryBody"
  elseif t.kind == "bearDrop" then
    id = "supply-" .. t.id
  elseif t.kind == "rabbitDrop" then
    id = t.id == "rabbitWatch" and "supply-rabbitWatch" or t.id
  elseif t.kind == "nordenWatch" then
    id = "rabbitChest"
  elseif t.kind == "mabel" then
    id = "mabelRest"
  elseif t.kind == "soulFragment" then
    id = "fragment"
  elseif t.kind == "lever" then
    id = f.gateOpen and "leverOn" or "lever"
  elseif t.kind == "up" then
    local _, open = Portal.state(session.world)
    id = open and "gate" or f.terminalRoom == "blood" and "eyeSeal" or "dormantGate"
  elseif t.kind == "campfire" or t.kind == "down" and s.floor == 0 then
    id = f.campLit and "campLit" or "camp"
  elseif t.kind == "down" then
    id = Board.returnStair(ui.data, f)
    if id == "stairsDown" then
      id = "stairway"
    end
  elseif t.kind == "spring" then
    id = (t.usesSpent or 0) < cfg.depth.springUses and "spring" or "springDry"
  elseif t.kind == "altar" and t.used then
    id = "altarSpent"
  end
  if not ui.fieldDefinitions then
    ui.fieldDefinitions = {}
    for _, entry in ipairs(ui.data.catalog.scene.objects) do
      ui.fieldDefinitions[entry[1]] = entry
    end
  end
  local row = cfg.objectText[id] or {}
  local entry = ui.fieldDefinitions[id]
  local art = entry and entry[4] or t.kind == "down" and 0 < f.index and id or Board.entity(t, f)
  local title = row.name or ui:name(id)
  if entry then
    local family, key = entry[3]:match("^([^%.]+)%.(.+)$")
    if family and cfg.names[family] and cfg.names[family][key] then
      title = cfg.names[family][key]
    elseif family == "vitality" or family == "loot" then
      title = cfg[family][key].name
    end
  end
  if id == "gate" then
    title = ui:format("revealedGate", {title = title})
  end
  local potion = cfg.vitality.potion
  local cost, percent
  if t.kind == "spring" then
    cost, percent = require("BSTower/RunItems").springTerms(session.world, t)
  end
  local vars = {
    cost = cost,
    uses = math.max(0, cfg.depth.springUses - (t.usesSpent or 0)),
    heal = percent or potion.base + s.floor * potion.perDepth,
    gain = t.kind == "gem" and require("BSTower/Map").gemGain(cfg, s, t.color, p) or t.gain
  }
  if t.kind == "gem" and p == nil then
    local row = cfg.campaign[s.floor + 1]
    local min, max = row[t.color], row[t.color .. "Max"] or row[t.color]
    if t.color == "yellow" then
      local range = cfg.vitality.yellowGem
      min, max = range and range.min or 1, range and range.max or 1
    end
    vars.gain = min == max and min or min .. "\239\189\158" .. max
  end
  if id == "rabbitChest" then
    vars.key = cfg.objectText.rabbitKey.name
  end
  if id == "rabbitKey" then
    vars.chest = cfg.objectText.rabbitChest.name
  end
  vars.destination = t.kind == "up" and s.floor + 1 == #s.floors and ui:text("endingTitle") or t.kind == "down" and s.floor == 0 and ui:text("floor1Down") or ui:format("floor", {
    n = s.floor + (t.kind == "up" and 2 or 0)
  })
  local body = ui:named(row.description or ""):gsub("{([%w_]+)}", function(k)
    return vars[k] and tostring(vars[k])
  end)
  if require("BSTower/RunItems").corpseSpent(t, session.world) then
    body = ui:text("corpseSearched")
  elseif t.kind == "karlLetter" and t.lootOnly then
    body = ui:text("karlRemains")
  end
  if id == "dormantGate" and session.world:courtLocked() then
    body = ui:text("courtGuarded")
  elseif (id == "leverOn" or id == "dormantGate") and session.world:leverGuarded() then
    body = ui:text("leverGuarded")
  end
  if t.kind == "storyDiary" and cfg.clues[t.fragment] then
    title = ui:text(cfg.clues[t.fragment].category)
  elseif t.kind == "enemy" then
    local m = cfg.monsters[t.type]
    local _, _, rules = Bag.rules(session)
    local bestiary = require("UIBSTower/Bestiary")
    title = bestiary.enemyName(session, t)
    if not bestiary.known(session, t.type) then
      local function conceal(name)
        if not name or name == "" then
          return
        end
        local pattern = name:gsub("(%W)", "%%%1")
        body = body:gsub(pattern, function()
          return title
        end)
      end
      
      conceal(cfg.names.monsters[t.type])
      if t.type == "owl" then
        conceal(ui:text("prisonLordName"))
        conceal(cfg.names.game.owlShort)
      end
    end
    local stats = ui:format("enemyStats", {
      hp = J.str(t.hp),
      atk = J.str(session.combat.panelAttack(t)),
      def = J.str(tonumber(string.format("%.2f", session.combat.activeDefense(nil, t))))
    })
    body = body:match("^%s*(.-)%s*$")
    body = (body ~= "" and body .. "\n" or "") .. stats
    local weak = t.weakness or m.weakness
    local resist = m.resist and m.resist ~= "none" and "\227\128\128" .. ui:format("encounterResist", {
      element = ui:name(m.resist)
    }) or ""
    if m.resistance and m.resistance[m.resist] == 100 then
      resist = "\227\128\128" .. ui:name(m.resist) .. " " .. ui:text("enemyImmune")
    end
    if weak and weak ~= "none" then
      local label = ui:format("encounterWeak", {
        element = ui:name(weak)
      }) .. resist
      affinity = {
        element = weak,
        main = body,
        label = label
      }
      body = body .. "\n" .. label
    else
      body = body .. resist
    end
  elseif t.kind == "key" then
    body = (body ~= "" and body .. "\n" or "") .. ui:format("owned", {
      n = s.keys[t.color] or 0
    })
  elseif t.kind == "orb" then
    title = cfg.names.orbs[t.element] or title
    body = (body ~= "" and body .. "\n" or "") .. ui:format("orbCount", {
      n = t.amount or 1
    })
  elseif t.kind == "book" then
    title = ui:text("roadBook")
    body = ui:text(0 < #Story.books(ui.data, session.world, p) and "roadBookHint" or "roadBookComplete")
  elseif t.kind == "gearDrop" or t.kind == "rabbitDrop" or t.kind == "bearDrop" then
    local group = t.kind == "gearDrop" and cfg.loot.gear or cfg.loot.supplies
    local key = t.kind == "gearDrop" and t.gear[1] or t.id
    for _, item in ipairs(group) do
      if item.id == key then
        art = item.art or key
        if t.kind == "gearDrop" then
          do
            local Gear = require("UIBSTower/GearCatalog")
            title = ui:format("rankedName", {
              item = item.name,
              rank = Gear.rank(ui, item.qualityStars)
            })
            body = Gear.detail(session, {gear = item, inventory = true}).body
          end
          break
        end
        title = item.name
        if cfg.objectText["supply-" .. key] then
          body = require("UIBSTower/Inventory").supplyDescription(session, item)
        end
        break
      end
    end
  end
  if ui.data.catalog.rules.vendorKeys[id] or ui.data.catalog.scene.storyNpcs[id] then
    title = Story.speaker(ui, session, id)
    if not metOnFloor(s, f, id) then
      body = ""
    end
  end
  if t.kind == "emmaRemnant" and s.floor == 0 then
    title, body = Story.speaker(ui, session, "livia"), ""
  end
  return title, body, art, affinity
end

local function targetDetail(ui, body, affinity, x, y, w, h, font)
  if not affinity then
    return Journal.detail(ui, body, x, y, w, h, font)
  end
  Journal.viewport(ui, "hud.detail", x, y, w, h, body, function(width)
    local tint = "#d2bcc7"
    local top = Journal.paragraph(ui, "TargetDetail", affinity.main, 0, 0, width, font, tint, true)
    local size, gap = font * 1.2, font * 0.28
    local textW = math.min(width - size - gap, math.ceil(measure(ui, affinity.label, font)) + 2)
    local left = (width - size - gap - textW) / 2
    ui:orbIcon("TargetWeakness", "orb-" .. affinity.element, left, top + font * 0.1, size)
    return top + Journal.paragraph(ui, "TargetAffinity", affinity.label, left + size + gap, top, textW, font, tint, true)
  end)
end

local previewSize = {
  orb = 96,
  gearDrop = 96,
  key = 96,
  potion = 96,
  book = 96,
  candy = 96,
  bearDrop = 96,
  rabbitDrop = 96,
  nordenWatch = 96,
  woodChest = 96,
  goldChest = 96,
  sealedChest = 96,
  storyDiary = 64,
  orbCase = 48
}

local function itemPortrait(ui, t, art, cx, top)
  local size = previewSize[t.kind]
  if t.maidenBook then
    size, art = 96, "grimoire"
  elseif t.kind == "storyDiary" then
    local clue = ui.data.config.clues[t.fragment]
    art = clue and ui.data.catalog.scene.clueIcons[clue.category] or "sabinaDiary"
  elseif t.kind == "enemy" and Board.entity(t) == "sealedChest" then
    size, art = 96, "sealedChest"
  end
  if not size or not art then
    return false
  end
  local scale = 0.7777777777777778
  local side = size * scale
  icon(ui, "TargetPortrait", art, cx - side / 2, top + 69 * scale - side / 2, side, side)
  return true
end

local function inspect(ui, session, x, y, w, h)
  frame(ui, "Encounter", x, y, w, h)
  ui:label("EncounterTitle", ui:text("target"), x + 29, y + 29, w - 58, 36, 26, false, heading)
  local world = session.world
  local p = session.inspected
  local greeting = world.state.npcGreeting
  if not p and session.opening and type(greeting) == "table" and greeting.returnMenu then
    p = greeting.p
  end
  if not p then
    local here = world:tile(world.state.pos)
    if world:isFixture(here) or here.kind == "orb" then
      p = world.state.pos
    end
  end
  local study = session.mirandaStudy
  local learned = (not study or not study.maiden) and session.choices and session.choices[1] and session.choices[1].learnedBook
  if learned and learned.category and learned.sequence and #learned.sequence > 0 then
    local book = require("UIBSTower/Spellbook")
    local name = ui:format("bookTitle", {
      category = ui:text(learned.category),
      name = learned.name
    })
    icon(ui, "TargetPortrait", learned.category == "holyBooks" and "holyBook" or "grimoire", x + (w - 75) / 2, y + 87, 75, 75)
    ui:label("TargetName", ui:format("bookRead", {name = name}), x + 29, y + 185, w - 58, 54, 26, true)
    ui:label("TargetStudy", ui:text("bookStudy"), x + 28, y + 237, 156, 34, 22)
    book.sequence(ui, "TargetFormula", learned, x + 192, y + 237, 31, w - 205)
    Journal.detail(ui, book.description(session, learned), x + 29, y + 278, w - 58, h - 295, world.data.config.interface.layout.journalFontSize)
    return
  end
  local t = p and Picking.encounterTarget(world, p)
  local cfg = ui.data.config
  local title, body, affinity = ui:text("emptyTarget"), ui:text("emptyHint")
  if t then
    local art
    title, body, art, affinity = Hud.fieldObject(ui, session, t, p)
    local review = Story.sidebarReview(cfg, t)
    if review then
      local reading = Story.clue(ui.data, ui, review)
      if reading then
        body = reading.body
      end
    end
    local soul = StatSouls.art(t)
    if t.cellarProp == 14 and t.drained then
      ui:image("TargetBarrel", ui:emptyStein(), x + (w - 112) / 2, y + 69, 112, 112, 0, 0, 72, 72)
    elseif t.barrel or t.cellarProp then
      local i = t.cellarProp or 17
      local tile = ui.data.catalog.scene.lighting.wineCellar.tiles["tile" .. i]
      local fixture = tile and tile.fixture
      local size = fixture and 96 or 112
      local left, top = x + (w - size) / 2, y + (fixture and 84 or 69)
      ui:image("TargetBarrel", ui:cellarAtlas(), left, top, size, size, i % 6 * 72, i // 6 * 72, 72, 72)
      if fixture then
        require("UIBSTower/BoardLights").fixturePortrait(ui, "TargetVotive", fixture, left, top, size / 72)
      end
    elseif soul then
      local scale = 0.7777777777777778
      local side = (t.type == "yellowSoul" and 48 or 96) * scale
      StatSouls.icon(ui, "TargetPortrait", soul, x + (w - side) / 2, y + 69 + 69 * scale - side / 2, side, t.type == "yellowSoul" and 0 or StatSouls.phase(p))
    elseif t.kind == "lever" then
      local scale = 0.7777777777777778
      ui:lever(session, "TargetPortrait", t, world:floor(), x + w / 2 - 10 * scale, y + 69 + 69 * scale, 2 * scale)
    elseif t.kind == "karlLetter" or t.kind == "fallenHero" then
      local scale = 0.7777777777777778
      local feet = t.kind == "karlLetter" and 104 or 103
      ui:fallenActor("TargetPortrait", t.kind, x + w / 2, y + 69 + feet * scale, scale)
    elseif t.kind == "bloodWriting" then
      require("UIBSTower/StageWriting").portrait(ui, session, p, t, x + (w - 112) / 2, y + 69, 112)
    elseif t.kind == "up" then
      Portal.draw(ui, world, "TargetGate", x + (w - 112) / 2, y + 69, 1.5555555555555556)
    elseif t.kind == "spring" then
      local scale = 0.7777777777777778
      ui:springActor("TargetSpring", t, x + w / 2 - 36 * scale, y + 69 + 33 * scale, scale)
    elseif itemPortrait(ui, t, art, x + w / 2, y + 69) then
    elseif t.kind == "enemy" then
      require("UIBSTower/Bestiary").targetPortrait(ui, "TargetPortrait", t.type, x + (w - 112) / 2, y + 69, 112)
    elseif (t.kind == "campfire" or t.kind == "down" and world.state.floor == 0) and world:floor().campLit then
      local tex = ui:texture("campfireLoop")
      local sheet = {
        w = tex.width,
        h = tex.height,
        pages = {
          {
            0,
            0,
            tex.width,
            tex.height,
            Art.campfireLoop
          }
        }
      }
      ui:flipbook("TargetCamp", sheet, 8, 6, cfg.interface.sceneShadow.campCycleMs, x + (w - 112) / 2, y + 69, 112, 112)
    elseif t.decoration == "courtBrazier" then
      local scale = 0.7777777777777778
      require("UIBSTower/BoardLights").decoration(ui, t, world:floor(), p, x + w / 2 - 36 * scale, y + 69 + 33 * scale, scale, nil, "TargetBrazier")
    elseif t.traceId == "mabelTraceLast" then
      local watch = require("UIBSTower/EndgameWatch")
      for _, vapor in ipairs({false, true}) do
        watch.stain(ui, world:floor(), vapor, x + (w - 112) / 2, y + 69, 112)
      end
    elseif t.decoration == "mabelTrace" then
      require("UIBSTower/WineScene").tracePortrait(ui, x + (w - 112) / 2, y + 69, 112)
    elseif StoryFilm.isRemnant(t.kind) then
      StoryFilm.remnant(ui, "TargetPortrait", t.kind, t.state, x + w / 2, y + 69 + 80.11111111111111, 0.7777777777777778)
    elseif t.kind == "ironMaiden" then
      icon(ui, "TargetPortrait", "ironMaiden", x + (w - 78) / 2, y + 86, 78, 78)
    elseif art then
      local scale = 0.7777777777777778
      if not ui:stationaryActor("TargetPortrait", t.kind, x + w / 2 - 36 * scale, y + 69 + 33 * scale, scale) then
        icon(ui, "TargetPortrait", art, x + (w - 112) / 2, y + 69, 112, 112)
      end
    end
  end
  ui:label("TargetName", title, x + 29, y + 185, w - 58, 54, 26, true)
  local choices = session.choices
  if choices and choices.fieldSeat == p and choices.targetDetail then
    body, affinity = (body or "") .. choices.targetDetail, nil
  end
  targetDetail(ui, body, affinity, x + 29, y + 239, w - 58, h - 268, cfg.interface.layout.journalFontSize)
end

function Hud.draw(ui, session)
  local l, s = ui.layout, session.world.state
  Hud.leftPanel(ui, session, l)
  if session.gateNotice and session.gateNotice.floor == s.floor and (session.world:courtLocked() or session.world:floor().gateOpen) then
    local p = session.world:floor().exit
    local message = session.world:courtLocked() and ui:text("courtGuarded") or session.world:leverGuarded() and ui:text("leverGuarded") or ui:named(ui.data.config.objectText.leverOn.description)
    local cell, col, row = l.size / 8, p % 8, math.floor(p / 8)
    local size, pad = 22, 13.440000000000001
    local tw, th, content, copy = Widgets.caption(ui, "LeverMessage", message, size, l.size * 0.46 - 2 * pad, 1.25)
    local width, height = tw + 2 * pad, th + size * 0.5 + 4
    local right, beside = 4 <= col, false
    if not session.world:floor().gateOpen then
      local first = (row == 0 and 1 or row - 1) * 8
      for q = first, first + 7 do
        if session.world:tile(q).kind == "lever" then
          beside = true
          break
        end
      end
    end
    local x = l.x + col * cell + (right and cell - width or 0)
    local y = l.y + (row == 0 and cell + 4 or row * cell - height - 4)
    if beside then
      x = x + (right and -1 or 1) * (cell + 4)
      y = l.y + (row + 0.5) * cell - height / 2
    end
    x = clamp(l.x, x, l.x + l.size - width)
    ui:box("LeverNoticeShadow", x + 2, y + 2, width, height, rgb(24, 18, 28))
    ui:box("LeverNotice", x, y, width, height, rgb(179, 145, 114))
    ui:box("LeverNoticeFill", x + 2, y + 2, width - 4, height - 4, rgb(33, 25, 35))
    ui:label("LeverMessage", copy, x + pad, y, content, height, size, false, rgb(255, 224, 172), "guide")
    local text = ui.nodes.LeverMessage.graphic
    text.lineSpacing = Widgets.leading(ui, text.font, 1.25)
  end
  local w = l.side
  local innerW = w - 50
  local cfg = ui.data.config.interface
  local cols = ui.data.catalog.rules.orbColumns
  local rows = cols
  local slotW = (innerW - 5 * (cols - 1)) / cols
  local slotH = math.min(slotW, cfg.battleOrbs.battleOrbHeight)
  local gridH = slotH * rows + 5 * (rows - 1)
  local headH = Hud.bagHeading(ui, session, nil, nil, innerW, false, true)
  local bottom = l.height - 36
  local panelTop = 36 + headerSize(l)
  local h = math.max(bottom - panelTop - cfg.layout.cardGap - cfg.layout.encounterHeight, gridH + 4 + headH + 44)
  local top = bottom - h
  inspect(ui, session, l.right, panelTop, w, top - panelTop - cfg.layout.cardGap)
  frame(ui, "OrbPanel", l.right, top, w, h)
  local sx, hy = l.right + 25, top + 22
  Hud.bagHeading(ui, session, sx, hy, innerW, false, true)
  local gy = hy + headH + 4 + (h - 48 - headH - gridH) * 0.5
  local active = {}
  for order, slot in ipairs(session.orbs.chosen) do
    active[slot] = order
  end
  for i = 0, rows * cols - 1 do
    local bx, yy = sx + i % cols * (slotW + 5), gy + math.floor(i / cols) * (slotH + 5)
    ui:orbSlot(session, i, active[i], bx, yy, slotW, slotH)
  end
end

return Hud
