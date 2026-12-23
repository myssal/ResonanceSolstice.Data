local U = CS.UnityEngine
local Widgets = {}

local function rgb(hex, alpha)
  return U.Color((hex >> 16 & 255) / 255, (hex >> 8 & 255) / 255, (hex & 255) / 255, alpha or 1)
end

local textShadow, guideShadow = rgb(1311242), rgb(1311242, 0.48)
local buttonShadow, smallShadow = rgb(459524, 0.2), rgb(1444627, 0.54)
local fieldStroke, fieldShadow = rgb(1707276, 0.68), rgb(459524, 0.7)
local buttonStroke, damageStroke = rgb(1707276, 0.28), rgb(1444896)

local function effect(node, key, kind, active)
  local component = node[key]
  if active and not component then
    component = node.go:AddComponent(typeof(kind))
    component.useGraphicAlpha = true
    node[key] = component
  end
  if component then
    component.enabled = active
  end
  return active and component
end

function Widgets.prepareText(node)
  local UI = U.UI
  effect(node, "inkCoverage", UI.Shadow, true).enabled = false
  effect(node, "glyphOutline", UI.Outline, true).enabled = false
  effect(node, "textEdge", UI.Shadow, true).enabled = false
end

function Widgets.textEffects(screen, node, style, em, ink)
  local size = style == "damage" and screen.layout.size or style == "mapNotice" and screen.layout.scale or false
  if node.effectEm == em and node.effectStyle == style and node.effectSize == size then
    if node.inkCoverage and node.effectFill then
      node.inkCoverage.effectColor = ink
    end
    return
  end
  node.effectEm, node.effectStyle, node.effectSize = em, style, size
  local UI = U.UI
  local field = style == "fieldAction"
  local button, small, damage = field or style == "button", style == "buttonSmall", style == "damage"
  local compact = button or small or style == "guide" or style == "reading"
  node.effectFill = compact
  local fill = effect(node, "inkCoverage", UI.Shadow, compact)
  if fill then
    fill.effectColor = ink
    fill.effectDistance = U.Vector2(0, small and 0.48 or 0.22)
  end
  local stroke = effect(node, "glyphOutline", UI.Outline, button or damage)
  if stroke then
    local radius = damage and 1.42 * screen.layout.size / 576 or em * 0.045 / 2
    stroke.effectColor = damage and damageStroke or field and fieldStroke or buttonStroke
    stroke.effectDistance = U.Vector2(radius, -radius)
  end
  local shadow = effect(node, "textEdge", UI.Shadow, not damage)
  if shadow then
    shadow.effectColor = style == "mapNotice" and rgb(1708058) or field and fieldShadow or button and buttonShadow or small and smallShadow or style == "guide" and guideShadow or textShadow
    shadow.effectDistance = style == "mapNotice" and U.Vector2(math.floor(size + 0.5), -math.floor(2 * size + 0.5)) or button and U.Vector2(0, -em * 0.055) or small and U.Vector2(0, -1) or U.Vector2(1, -2)
  end
end

local noStart = "\239\188\140\227\128\130\239\188\129\239\188\159\227\128\129\239\188\154\239\188\155\239\188\137\227\128\139\227\128\145\227\128\141\227\128\143\226\128\157\226\128\153\226\128\166"

function Widgets.readingText(node, value, width)
  local g = node.graphic
  local last = node.readingWrap
  if last and last.source == value and last.width == width and last.font == g.font and last.size == g.fontSize then
    return last.text
  end
  local text = value
  
  local function wrappedLines()
    g.text = text
    local height = g.preferredHeight
    local layout = g.cachedTextGeneratorForLayout
    return height and layout and layout.lines
  end
  
  local row, lines = 1, wrappedLines()
  while lines and row < lines.Count do
    local pos = utf8.offset(text, lines[row].startCharIdx + 1)
    local first = utf8.offset(text, lines[row - 1].startCharIdx + 1)
    if first and pos and pos <= #text then
      local start = pos
      local c = text:sub(pos, utf8.offset(text, 2, pos) - 1)
      local mask = c == "\226\150\160"
      while first < start and (mask and c == "\226\150\160" or not mask and noStart:find(c, 1, true)) do
        local prev = utf8.offset(text, -1, start)
        c = text:sub(prev, start - 1)
        if c == "\n" or mask and c ~= "\226\150\160" then
          break
        end
        start = prev
      end
      if first < start and pos > start then
        text = text:sub(1, start - 1) .. "\n" .. text:sub(start)
        lines = wrappedLines()
      end
    end
    row = row + 1
  end
  node.readingWrap = {
    source = value,
    width = width,
    font = g.font,
    size = g.fontSize,
    text = text
  }
  return text
end

function Widgets.leading(screen, font, leading)
  local native, nominal = font.lineHeight or 0, font.fontSize or 0
  local ratio = 0 < native and 0 < nominal and native / nominal or screen.supplement and 1.5 or 1
  return leading / ratio
end

function Widgets.measure(screen, text, size, style, font)
  if not text or text == "" then
    return 0
  end
  local em = math.max(size < 10 and 64 or 1, math.floor(size + 0.5))
  local parent = screen.clipParent
  screen.clipParent = nil
  screen:label("WidgetMeasure", text, 0, -4096, 8192, em * 2, em, false, nil, style)
  screen.clipParent = parent
  local g = screen.nodes.WidgetMeasure.graphic
  if font then
    g.font = font
  end
  g.horizontalOverflow = U.HorizontalWrapMode.Overflow
  local width = g.preferredWidth or 0
  if 0 < width then
    return width * size / em
  end
  local advance = screen.data.languageId == "zh-CN" and 0.92 or 1
  local total = 0
  for _, cp in utf8.codes(text) do
    total = total + (cp < 128 and 0.54 or advance) * size
  end
  return total
end

function Widgets.trackedTitle(screen, value, size, spacing)
  local run = {width = 0}
  for _, cp in utf8.codes(value) do
    local glyph = utf8.char(cp)
    local width = Widgets.measure(screen, glyph, size)
    run[#run + 1] = {
      glyph = glyph,
      x = run.width,
      width = width
    }
    run.width = run.width + width + spacing
  end
  return run
end

function Widgets.drawTitle(screen, id, run, x, y, width, height, size, color)
  local left = x + (width - run.width) / 2
  for i, v in ipairs(run) do
    screen:label(id .. i, v.glyph, left + v.x, y, v.width, height, size, true, color)
    screen.nodes[id .. i].graphic.horizontalOverflow = U.HorizontalWrapMode.Overflow
  end
end

function Widgets.insetFrame(screen, id, x, y, w, h, edge, fill)
  local inset = math.max(1, 1 / screen.layout.scale)
  screen:box(id .. "Edge", x, y, w, h, edge)
  screen:box(id .. "Well", x + inset, y + inset, w - 2 * inset, h - 2 * inset, fill)
  return inset
end

local function captionLayout(screen, text, size, limit)
  local em = 100
  local width = Widgets.measure(screen, text, em)
  if not text:find(" ", 1, true) or text:find("\n", 1, true) then
    return width * size / em, text
  end
  
  local function ideographic(cp)
    return cp and (12352 <= cp and cp <= 12543 or 13312 <= cp and cp <= 40959 or 44032 <= cp and cp <= 55203)
  end
  
  local stops, spaces = {}, 0
  local prev
  for offset, cp in utf8.codes(text) do
    if ideographic(cp) and (ideographic(prev) or prev == 32) then
      stops[#stops + 1] = {offset, spaces}
    end
    if cp == 32 then
      spaces = spaces + 1
    end
    prev = cp
  end
  if #stops == 0 then
    return width * size / em, text
  end
  local delta = 0.28 * em - (Widgets.measure(screen, "M M", em) - Widgets.measure(screen, "MM", em))
  width = (width + spaces * delta) * size / em
  if limit >= width then
    return width, text
  end
  local lines, first, consumed = {}, 1, 0
  local best
  for _, stop in ipairs(stops) do
    local part = text:sub(first, stop[1] - 1)
    if limit < (Widgets.measure(screen, part, em) + (stop[2] - consumed) * delta) * size / em and best then
      lines[#lines + 1] = text:sub(first, best[1] - 1):gsub(" +$", "")
      first, consumed = best[1], best[2]
    end
    best = stop
  end
  if best and first < best[1] and limit < (Widgets.measure(screen, text:sub(first), em) + (spaces - consumed) * delta) * size / em then
    lines[#lines + 1] = text:sub(first, best[1] - 1):gsub(" +$", "")
    first = best[1]
  end
  lines[#lines + 1] = text:sub(first)
  return width, table.concat(lines, "\n")
end

function Widgets.wrapCaption(screen, text, size, limit)
  if not text or not text:find(" ", 1, true) then
    return text
  end
  local _, copy = captionLayout(screen, text, size, limit)
  return copy
end

local function hangingMark(value, size, limit, width)
  if width <= limit or size <= width - limit or utf8.len(value) < 2 then
    return false
  end
  return ("\227\128\130\239\188\140\227\128\129\239\188\129\239\188\159\239\188\154\239\188\155\227\128\141\227\128\143\239\188\137\227\128\145\226\128\166"):find(value:sub(utf8.offset(value, -1)), 1, true) ~= nil
end

function Widgets.readingWidth(screen, value, size, limit)
  local width = Widgets.measure(screen, value, size)
  if not hangingMark(value, size, limit, width) then
    return limit
  end
  local prefix = value:sub(1, utf8.offset(value, -2) - 1)
  local before = Widgets.measure(screen, prefix, size)
  return math.min(limit, before + (width - before) * 0.2)
end

function Widgets.caption(screen, id, value, size, limit, leading)
  local em = math.max(1, math.floor(size + 0.5))
  local width, copy = captionLayout(screen, value, size, limit)
  local natural = Widgets.measure(screen, value, em)
  local box = math.min(limit, math.max(1, width))
  local content = math.max(1, box * natural / math.max(1, width))
  if hangingMark(value, size, limit, width) then
    content = math.min(content, natural - em * 1.25)
  end
  if copy ~= value then
    for part in copy:gmatch([[
[^
]+]]) do
      content = math.max(content, Widgets.measure(screen, part, em) + 0.5)
    end
  end
  screen:label(id, copy, 0, 0, content, em * 8, em, false, nil, "guide")
  local g = screen.nodes[id].graphic
  g.lineSpacing = Widgets.leading(screen, g.font, leading)
  local measured = g.preferredHeight or 0
  local lines = math.max(1, math.ceil(width / limit), math.floor(measured / (em * leading) + 0.5))
  return box, size * leading * lines, content, copy
end

function Widgets.clip(screen, id, x, y, w, h, framed)
  if framed then
    local pixel = 1 / screen.layout.scale
    local parent = screen.clipParent
    local mask = Widgets.clip(screen, id .. "Mask", x - pixel, y - pixel, w + 2 * pixel, h + 2 * pixel)
    screen.clipParent = mask.rect
    screen:box(id, pixel, pixel, w, h, U.Color(0, 0, 0, 0))
    screen.clipParent = parent
    return screen.nodes[id]
  end
  screen:box(id, x, y, w, h, U.Color(0, 0, 0, 0))
  local node = screen.nodes[id]
  if not node.mask then
    node.mask = node.go:AddComponent(typeof(U.UI.RectMask2D))
  end
  return node
end

function Widgets.viewport(screen, id, x, y, w, h, render)
  local parent = screen.clipParent
  local clip = Widgets.clip(screen, id, x, y, w, h)
  screen.clipParent = clip.rect
  local height = render(w, clip)
  screen.clipParent = parent
  return height
end

local function inlineWidth(screen, text, size, style)
  local width = Widgets.measure(screen, text, 64, style) / 64
  if screen.font == screen.japaneseFont and screen.font then
    local previous
    for _, cp in utf8.codes(text) do
      if cp == 32 and previous and 44032 <= previous and previous <= 55203 then
        width = width + 0.05500000000000002
      end
      if cp ~= 44 and cp ~= 46 then
        previous = cp
      end
    end
  end
  return width * size
end

function Widgets.paragraph(screen, value, size, width)
  local result = {}
  
  local function fits(s)
    return inlineWidth(screen, s, size) <= width
  end
  
  local function split(line)
    local row, word, space = "", "", ""
    
    local function flush()
      if word == "" then
        return
      end
      local candidate = row .. space .. word
      if row ~= "" and not fits(candidate) then
        result[#result + 1] = row
        candidate = word
      end
      if not fits(candidate) then
        local part = ""
        for _, cp in utf8.codes(candidate) do
          local ch = utf8.char(cp)
          if part ~= "" and not fits(part .. ch) then
            result[#result + 1] = part
            part = ""
          end
          part = part .. ch
        end
        candidate = part
      end
      row, word, space = candidate, "", ""
    end
    
    local ideograph = false
    for _, cp in utf8.codes(line) do
      local ch = utf8.char(cp)
      if ch == " " or ch == "\t" then
        flush()
        if row ~= "" then
          space = " "
        end
        ideograph = false
      else
        local wide = 12352 <= cp and cp <= 12543 or 13312 <= cp and cp <= 40959 or 44032 <= cp and cp <= 55203
        local close = ("\227\128\130\239\188\140\227\128\129\239\188\154\239\188\155\239\188\129\239\188\159\239\188\137\227\128\141\227\128\143\227\128\145\239\188\133,.!?:;%"):find(ch, 1, true)
        if not close and (wide or ideograph) then
          flush()
        end
        word = word .. ch
        ideograph = wide or close ~= nil
      end
    end
    flush()
    result[#result + 1] = row
  end
  
  for line in (value .. "\n"):gmatch([[
([^
]*)
]]) do
    split(line)
  end
  return table.concat(result, "\n"), #result
end

function Widgets.popup(screen)
  local cfg = screen.data.config.interface.windows
  local scale = screen.layout.scale
  local f = math.max(1, 0.5 / scale)
  
  local function typeSize(size)
    return math.floor(size * f + 0.5)
  end
  
  return {
    typeScale = f,
    modalWidth = cfg.modalWidth,
    popupBodySize = typeSize(cfg.popupBodySize),
    popupMetaSize = typeSize(cfg.popupMetaSize),
    popupActionSize = typeSize(cfg.popupActionSize),
    popupTitleSize = typeSize(cfg.popupTitleSize),
    tap = math.max(cfg.lootButtonHeight, 44 / scale),
    menuTouch = math.max(64, 44 / scale),
    footer = math.max(62, 44 / scale),
    pad = math.max(20, 8 / scale),
    gap = math.max(12, 6 / scale)
  }
end

function Widgets.block(screen, id, text, x, y, width, size, leading, color, center, style)
  if not text or text == "" then
    return 0
  end
  width = math.max(1, width)
  screen:label(id, text, x, y, width, 9000, size, center, color, style)
  local node = screen.nodes[id]
  local g = node.graphic
  g.lineSpacing = Widgets.leading(screen, g.font, leading)
  local h = g.preferredHeight or 0
  if h <= 0 then
    for line in (text .. "\n"):gmatch("(.-)\n") do
      h = h + math.max(1, math.ceil(screen:textWidth(line, size) / width)) * leading * size
    end
  end
  if style == "reading" then
    local pitch = size * leading
    h = math.max(1, math.floor(h / pitch + 0.5)) * pitch
  end
  h = math.ceil(math.max(size * leading, h))
  node.rect.sizeDelta = U.Vector2(width, h)
  return h
end

function Widgets.orbBlock(ui, prefix, text, left, top, width, size, leading, color, spell)
  if not text or text == "" then
    return 0
  end
  local names = ui.data.config.names
  local pieces = {}
  for _, key in ipairs(ui.data.catalog.rules.elements) do
    local full = names.orbs[key]
    if full and full ~= "" then
      pieces[full] = key
      
      local function english(name)
        pieces[name] = key
        pieces[name .. "s"] = key
        local lower = name:gsub(" Orb$", " orb")
        pieces[lower] = key
        pieces[lower .. "s"] = key
      end
      
      if full:match(" Orb$") then
        english(full)
        if key == "lightning" then
          english("Lightning Orb")
        end
      elseif key == "fire" and full == "\235\182\136 \235\179\180\236\163\188" then
        pieces["\237\153\148\236\151\188 \235\179\180\236\163\188"] = key
      end
    end
    local lang = ui.data.languageId
    if not lang or lang == "zh-CN" or lang == "zh-TW" then
      local element = names.elements[key]
      pieces[element .. "\231\143\160"] = key
      pieces[element .. "\229\174\157\231\143\160"] = key
      pieces[element .. "\229\175\182\231\143\160"] = key
      if key == "lightning" then
        pieces["\233\155\183\231\143\160"] = key
      end
    end
  end
  local icons, words = {}, {}
  for word in pairs(pieces) do
    words[#words + 1] = word
  end
  table.sort(words, function(a, b)
    return #a > #b
  end)
  for i, word in ipairs(words) do
    if text:find(word, 1, true) then
      local token = utf8.char(57600 + i)
      icons[token] = pieces[word]
      text = text:gsub(word:gsub("(%W)", "%%%1"), token)
    end
  end
  if not spell and not next(icons) then
    return Widgets.block(ui, prefix, text, left, top, width, size, leading, color)
  end
  local measuring = prefix == "WidgetMeasure"
  local lineH = size * leading
  local x, y, part = 0, 0, 0
  local U = CS.UnityEngine
  
  local function advance()
    x, y = 0, y + lineH
  end
  
  local function put(s)
    while s ~= "" do
      part = part + 1
      local id = measuring and prefix or prefix .. "Text" .. part
      ui:label(id, s, left + x, top + y, width - x, lineH, size, false, color or U.Color(0.9568627450980393, 0.9098039215686274, 0.9019607843137255, 1))
      local g = ui.nodes[id].graphic
      g.horizontalOverflow = U.HorizontalWrapMode.Overflow
      
      local function measure(count)
        g.text = s:sub(1, (utf8.offset(s, count + 1) or #s + 1) - 1)
        return g.preferredWidth or ui:textWidth(g.text, size)
      end
      
      local high = utf8.len(s)
      local low = high
      if measure(high) > width - x then
        low = 0
        while high > low do
          local mid = math.ceil((high + low) / 2)
          if measure(mid) <= width - x then
            low = mid
          else
            high = mid - 1
          end
        end
      end
      local language = ui.data.languageId
      local wordWrap = language == "en-US" or language == "ko-KR"
      if wordWrap and 0 < low and low < utf8.len(s) then
        local boundary = utf8.offset(s, low + 1)
        local phrase = s:sub(1, boundary - 1)
        local split = phrase:match("^.*()%s")
        if not s:sub(boundary, boundary):match("%s") then
          if split then
            low = utf8.len(phrase:sub(1, split - 1))
          elseif 0 < x then
            low = 0
          end
        end
      end
      while 1 < low and low < utf8.len(s) do
        local nextChar = utf8.char(utf8.codepoint(s, utf8.offset(s, low + 1)))
        if not ("\239\188\140\227\128\130\239\188\129\239\188\159\227\128\129\239\188\154\239\188\155\227\128\145\227\128\141\227\128\143\239\188\137"):find(nextChar, 1, true) then
          break
        end
        low = low - 1
      end
      if 0 < low and low < utf8.len(s) then
        local boundary = utf8.offset(s, low + 1)
        local head = s:sub(1, boundary - 1)
        local number = head:find("%d+%.?%d*$")
        if number and (1 < number or 0 < x) and s:sub(boundary, boundary):match("[%d%%]") then
          low = utf8.len(head:sub(1, number - 1))
        end
      end
      if x == 0 and low == 0 then
        low = 1
      end
      local used = measure(low)
      s = s:sub(#g.text + 1)
      x = x + used
      if s ~= "" then
        if wordWrap then
          s = s:gsub("^ +", "")
        end
        if s ~= "" then
          advance()
        end
      end
    end
  end
  
  local start = 1
  for pos, cp in utf8.codes(text) do
    local char = utf8.char(cp)
    local icon = icons[char]
    if icon or char == "\n" then
      put(text:sub(start, pos - 1))
      if icon then
        if width < x + size then
          advance()
        end
        if not measuring then
          ui:orbIcon(prefix .. "Mention" .. pos, "orb-" .. icon, left + x, top + y + (lineH - size) / 2, size)
        end
        x = x + size
      else
        advance()
      end
      start = pos + #char
    end
  end
  put(text:sub(start))
  return y + lineH, true
end

function Widgets.beginList(ui, key, clip, x, y, w, h, horizontal)
  local view = {
    ui = ui,
    key = key,
    parent = ui.clipParent,
    hits = ui.hits,
    anchor = ui.hits[#ui.hits],
    x = x,
    y = y,
    w = w,
    h = h,
    horizontal = horizontal,
    visible = 0,
    items = {},
    drawing = ui.drawingParent,
    popup = ui.popupDrawing
  }
  local name = key .. "Content"
  ui.clipParent = clip.rect
  ui:box(name, 0, 0, w, h, U.Color(0, 0, 0, 0))
  view.body = ui.nodes[name].rect
  ui.clipParent, ui.hits = view.body, view.items
  return view
end

local function positionList(view, offset)
  local ui, hits = view.ui, view.hits
  local dx, dy = 0, offset
  if view.horizontal then
    dx, dy = offset, 0
  end
  view.body.anchoredPosition = U.Vector2(-dx, dy)
  local rail = view.rail
  if rail then
    ui.nodes[rail.id].rect.anchoredPosition = U.Vector2(rail.x, -rail.y - rail.span * offset / view.limit)
  end
  if view.refresh then
    view.refresh(offset)
  end
  local at = #hits
  while 0 < at and hits[at] ~= view.anchor do
    at = at - 1
  end
  local used = 0
  for _, item in ipairs(view.items) do
    local x, y = item.x - dx, item.y - dy
    local left, top = math.max(x, 0), math.max(y, 0)
    local right, bottom = math.min(x + item.w, view.w), math.min(y + item.h, view.h)
    if left < right and top < bottom then
      used = used + 1
      if used > view.visible then
        table.insert(hits, at + used, {})
      end
      local hit = hits[at + used]
      hit.id, hit.x, hit.y, hit.w, hit.h = item.id, view.x + left, view.y + top, right - left, bottom - top
    end
  end
  for i = view.visible, used + 1, -1 do
    table.remove(hits, at + i)
  end
  view.visible = used
  ui.hoverDirty = true
end

function Widgets.endList(view, offset, limit)
  local ui = view.ui
  ui.clipParent, ui.hits = view.parent, view.hits
  ui.listViews = ui.listViews or {}
  ui.listViews[view.key] = view
  view.limit = limit
  positionList(view, offset)
end

function Widgets.scrollList(session, key, offset)
  local ui = session.screen
  local view = ui.listViews and ui.listViews[key]
  if not view or view.hits ~= ui.hits or not ui.nodes[key .. "Content"].used then
    session:render()
    return
  end
  positionList(view, offset)
end

function Widgets.scrollSettings(session, delta)
  local offset = math.min(session.menuRange, math.max(0, session.menuOffset + delta))
  if offset ~= session.menuOffset then
    session.menuOffset = offset
    Widgets.scrollList(session, "SettingsList", offset)
  end
end

function Widgets.gridRows(view, tracks, draw)
  local ui = view.ui
  local live, free, slots = {}, {}, 0
  local first, last = 1, 0
  
  local function dispatch(field, time)
    for n = first, last do
      for _, update in ipairs(live[n][field]) do
        update(time)
      end
    end
  end
  
  ui.focusUpdates = ui.focusUpdates or {}
  table.insert(ui.focusUpdates, function()
    dispatch("focus")
  end)
  table.insert(ui.animations, function(time)
    dispatch("animations", time)
  end)
  
  function view.refresh(offset)
    local low, high = 1, #tracks
    while low <= high and offset >= tracks[low].top + tracks[low].height do
      low = low + 1
    end
    while high >= low and tracks[high].top >= offset + view.h do
      high = high - 1
    end
    if low == first and high == last then
      return
    end
    local retired = {}
    for n = first, last do
      if n < low or n > high then
        local row = live[n]
        free[#free + 1] = row.slot
        for _, node in ipairs(row.nodes) do
          node.used = false
        end
        for _, hit in ipairs(row.hits) do
          if ui.focusTargets then
            ui.focusTargets[hit.id] = nil
          end
          local layer = ui.focusLayers and ui.focusLayers[hit.id]
          if layer and layer.go.activeSelf then
            layer.go:SetActive(false)
          end
        end
        retired[#retired + 1] = row
        live[n] = nil
      end
    end
    local parent, drawing, popup = ui.clipParent, ui.drawingParent, ui.popupDrawing
    local hits, focus, animations, panel = ui.hits, ui.focusUpdates, ui.animations, ui.recordPanel
    ui.clipParent, ui.drawingParent, ui.popupDrawing = view.body, view.drawing, view.popup
    view.items = {}
    for n = low, high do
      local row = live[n]
      if not row then
        local slot = table.remove(free)
        if not slot then
          slots = slots + 1
          slot = slots
        end
        row = {
          slot = slot,
          hits = {},
          focus = {},
          animations = {},
          nodes = {}
        }
        live[n] = row
        ui.hits, ui.focusUpdates, ui.animations, ui.recordPanel = row.hits, row.focus, row.animations, row.nodes
        draw(n, tracks[n], slot)
      end
      for _, hit in ipairs(row.hits) do
        view.items[#view.items + 1] = hit
      end
    end
    ui.hits, ui.focusUpdates, ui.animations, ui.recordPanel = hits, focus, animations, panel
    ui.clipParent, ui.drawingParent, ui.popupDrawing = parent, drawing, popup
    for _, row in ipairs(retired) do
      for _, node in ipairs(row.nodes) do
        if not node.used and node.go.activeSelf then
          node.go:SetActive(false)
        end
      end
    end
    first, last = low, high
  end
end

function Widgets.scrollbar(screen, id, x, y, h, offset, limit)
  if limit <= 0 then
    return
  end
  local thumb = math.min(h, math.max(30, h * h / (h + limit)))
  local t = y + (h - thumb) * offset / limit
  screen:box(id .. "Track", x, y, 8, h, U.Color(0.08, 0.04, 0.07, 0.85))
  screen:box(id .. "Thumb", x, t, 8, thumb, U.Color(0.75, 0.46, 0.51, 1))
  return {
    x = x,
    y = y,
    span = h - thumb,
    id = id .. "Thumb"
  }
end

function Widgets.listFrame(screen, id, x, y, w, h)
  screen:box(id .. "Edge", x, y, w, h, U.Color(0.54, 0.28, 0.35, 1))
  screen:box(id .. "Lining", x + 2, y + 2, w - 4, h - 4, U.Color(0.27, 0.14, 0.2, 1))
  screen:box(id, x + 4, y + 4, w - 8, h - 8, U.Color(0.13, 0.075, 0.114, 1))
end

function Widgets.footerWidth(screen, label, maxW, opt)
  return math.min(maxW, math.max(230, inlineWidth(screen, label, opt.popupActionSize, "button") + 36))
end

function Widgets.footer(screen, id, label, right, y, maxW, opt, focusOwner, kind)
  local w = Widgets.footerWidth(screen, label, maxW, opt)
  screen:button(id, label, right - w, y, w, opt.footer, opt.popupActionSize, false, focusOwner, kind)
  return w
end

function Widgets.tracks(left, width, gap, items, draw)
  local total = 0
  for _, item in ipairs(items) do
    total = total + (item.weight or 1)
  end
  local unit = math.max(0, width - gap * (#items - 1)) / math.max(0.001, total)
  for i, item in ipairs(items) do
    local span = unit * (item.weight or 1)
    draw(item, left, span, i)
    left = left + span + gap
  end
end

return Widgets
