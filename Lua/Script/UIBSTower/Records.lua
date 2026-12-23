local Widgets = require("UIBSTower/Widgets")
local Story = require("UIBSTower/Story")
local Gear = require("UIBSTower/GearCatalog")
local Bestiary = require("UIBSTower/Bestiary")
local Records = {}
local U = CS.UnityEngine

local function collected(state, profile, field)
  local found = {}
  for _, list in ipairs({
    state[field] or {},
    profile[field] or {}
  }) do
    for _, id in ipairs(list) do
      found[id] = true
    end
  end
  return found
end

local function index(session, section, category)
  local d, s = session.data, session.world.state
  local profile = session.record.profile or {}
  local rows = {}
  if section == "gearCatalog" then
    return Gear.rows(session)
  end
  if section == "clueJournal" then
    local found = collected(s, profile, "clues")
    local groups = {}
    for id in pairs(found) do
      local clue = d.config.clues[id]
      if clue then
        local g = groups[clue.category] or {}
        groups[clue.category] = g
        g[#g + 1] = id
      end
    end
    for _, group in ipairs(d.objectKeys(d.catalog.scene.clueIcons)) do
      local ids = groups[group]
      if ids and not category then
        rows[#rows + 1] = {
          category = group,
          count = #ids
        }
      elseif ids and category == group then
        table.sort(ids, function(a, b)
          local x, y = d.config.clues[a].floor, d.config.clues[b].floor
          return x < y or x == y and a < b
        end)
        for _, id in ipairs(ids) do
          local entry = Story.clue(d, session.screen, id)
          if entry then
            rows[#rows + 1] = entry
          end
        end
      end
    end
  elseif section == "cgGallery" then
    local found = collected(s, profile, "storyArt")
    for _, key in ipairs(d.objectKeys(d.content.ui)) do
      local id = key:match("^cgTitle_(.+)$")
      if id and found[id] and session.screen.bank:lookup("image", id) then
        rows[#rows + 1] = {
          title = session.screen:text(key),
          picture = id
        }
      end
    end
  end
  return rows
end

local function rules(session)
  local screen, cfg = session.screen, session.data.config
  local gun = session.combat.breakGun(session.world.state)
  local params = {
    defend = screen:text("defend"),
    evade = screen:text("evade"),
    breakAction = cfg.skills[gun and gun ~= session.data.null and "gunBreak" or "break"].name,
    spellbook = screen:text("battleSpellbook"),
    bookUse = screen:text("bookUse"),
    slash = cfg.skills.slash.power,
    magic = cfg.skills.magic.power
  }
  local multipliers = {}
  for i, bonus in ipairs(cfg.skills.magic.weaknessBonuses) do
    local factor = string.format("%.6f", 1 + bonus / 100):gsub("0+$", ""):gsub("%.$", "")
    multipliers[i] = "\195\151" .. factor
  end
  params.weaknessMultipliers = table.concat(multipliers, " / ")
  local rates = cfg.combatOrbRates
  params.slashRate, params.interruptRate, params.guardRate, params.evadeRate = rates.slash, rates.interrupt, rates.guard, rates.evade
  local limits = session.data.catalog.rules
  params.startingCapacity = limits.orbColumns
  params.maxCapacity = limits.orbColumns ^ 2
  params.orbStart, params.caseStart = cfg.depth.orbStartDepth + 1, cfg.depth.orbCaseStartDepth + 1
  params.caseEnd = (cfg.depth.orbCaseEndDepth or cfg.depth.orbCaseStartDepth + params.maxCapacity - params.startingCapacity - 1) + 1
  return {
    title = screen:text("rulesTitle"),
    body = screen:format("rulesBody", params)
  }
end

local beastGroups = {
  "bestiaryAll",
  "bestiaryNormal",
  "bestiaryBoss"
}

local function filterGear(session, r, query)
  r.query, r.page, r.gridOffset = query, 1, 0
  r.rows = Gear.rows(session, r.slot, r.rarity, query)
end

function Records.act(session, id)
  local action = id:match("^rec%.(.+)$")
  if not action then
    return false
  end
  local r = session.records
  if action == "battle" then
    if not session.battle or session.menu or session.playback or session.confirm or session.choices then
      return true
    end
    local target = session:battleTarget()
    if not target then
      return true
    end
    local book = Bestiary.open(session, target)
    r = {
      section = "bestiary",
      page = 1,
      bestiary = book,
      rows = book.rows,
      detail = Bestiary.detail(session, book, book.rows[1])
    }
    session.menu, session.records = "records", r
  elseif action == "personalRecords" or action == "rules" or action == "clueJournal" or action == "cgGallery" or action == "gearCatalog" or action == "bestiary" then
    r = {
      section = action,
      page = 1,
      offset = 0,
      rows = index(session, action)
    }
    if action == "bestiary" then
      r.bestiary = Bestiary.open(session)
      r.beastGroup = "bestiaryAll"
      r.rows = r.bestiary.groups[r.beastGroup]
    end
    if action == "clueJournal" and #r.rows > 0 then
      r.categories = r.rows
      r.category = r.categories[1].category
      r.rows = index(session, action, r.category)
    end
    if action == "rules" then
      r.detail = rules(session)
    end
    session.menu, session.records = "records", r
  elseif not r or session.menu ~= "records" then
    return true
  elseif r.bestiary and not r.detail and r.bestiary.groups[action] then
    session.panelFocus = id
    if action ~= r.beastGroup then
      r.beastGroup, r.rows = action, r.bestiary.groups[action]
      r.gridOffset, r.gridMax, r.returnRow, r.active = 0, 0, nil, nil
    end
  elseif action == "clear" and not r.detail and r.section == "gearCatalog" then
    filterGear(session, r, "")
    session.panelFocus = "rec.back"
  elseif r.categories and action:match("^tab%d+$") then
    local tab = r.categories[tonumber(action:sub(4))]
    if tab then
      session.panelFocus = id
    end
    if tab and tab.category ~= r.category then
      r.category, r.gridOffset = tab.category, 0
      r.rows = index(session, r.section, r.category)
    end
  elseif r.section == "gearCatalog" and (action:match("^slot") or action:match("^rank")) then
    session.panelFocus = id
    local slot = action:match("^slot(%w+)$")
    if slot then
      r.slot = slot ~= "all" and slot or nil
    else
      r.rarity = tonumber(action:match("^rank([1-5])$"))
    end
    filterGear(session, r, r.query)
  elseif action == "back" or action == "close" then
    if r.bestiary and r.bestiary.opponent then
      session.menu, session.records = nil, nil
    elseif r.section == "rules" and action == "back" then
      session.menu, session.records = nil, nil
    elseif r.detail and r.section ~= "rules" then
      r.detail = nil
    else
      session.menu, session.records = "settings", nil
    end
  else
    local pos = tonumber(action:match("^row(%d+)$"))
    local row = pos and r.rows[pos]
    if not row then
      return true
    end
    r.active, r.returnRow = row.beast, id
    if row.gear then
      r.detail = Gear.detail(session, row)
    elseif row.beast then
      r.detail = Bestiary.detail(session, r.bestiary, row)
    else
      r.detail = row
    end
  end
  r.offset, r.maxOffset = 0, 0
  session:render()
  return true
end

function Records.scroll(session, delta, bookGrid, tabs)
  local r = session.menu == "spellbook" and session.library or session.records
  if not session.menu and session.choices and session.choices.road then
    r = session.choices.road
  end
  if r and r.zoom then
    r = r.zoom
  end
  if r and tabs and r.tabMax then
    local offset = math.min(r.tabMax, math.max(0, r.tabOffset + delta))
    if offset ~= r.tabOffset then
      r.tabOffset = offset
      Widgets.scrollList(session, "RecordTabs", offset)
    end
    return
  end
  if r and (not r.detail or bookGrid) and r.gridMax then
    local offset = math.min(r.gridMax, math.max(0, (r.gridOffset or 0) + delta))
    if offset ~= r.gridOffset then
      r.gridOffset = offset
      Widgets.scrollList(session, "RecordGrid", offset)
    end
    return
  end
  if not (r and r.detail and r.maxOffset) or 0 >= r.maxOffset then
    return
  end
  r.offset = math.min(r.maxOffset, math.max(0, r.offset + delta))
  session.screen.nodes.RecordsBody.rect.anchoredPosition = U.Vector2(0, r.offset)
  local rail = r.scrollbar
  if rail then
    session.screen.nodes[rail.id].rect.anchoredPosition = U.Vector2(rail.x, -rail.y - rail.span * r.offset / r.maxOffset)
  end
end

local function picture(screen, node, key, x, y, w, h)
  local art = screen.bank:lookup("image", key)
  if not art then
    return
  end
  local ratio = art.w / art.h
  local dw = math.min(w, h * ratio)
  local dh = dw / ratio
  screen:frame(node, art, 0, 0, art.w, art.h, x + (w - dw) / 2, y + (h - dh) / 2, dw, dh)
end

local function article(screen, e, w, opt)
  local y = 0
  local body, meta = opt.popupBodySize, opt.popupMetaSize
  local ink = U.Color(1, 0.9215686274509803, 0.8156862745098039, 1)
  for i, block in ipairs(e.blocks) do
    local id = "Article" .. i
    if block.heading then
      y = y + 0.5 * opt.popupActionSize
      y = y + Widgets.block(screen, id .. "Section", block.heading, 0, y, w, opt.popupActionSize, 1.4, U.Color(1, 0.8784313725490196, 0.6470588235294118, 1))
      y = y + 0.18 * opt.popupActionSize
      screen:box(id .. "Rule", 0, y, w, 2, U.Color(0.5764705882352941, 0.4, 0.47843137254901963, 1))
      y = y + 2
    end
    if block.card then
      y = y + 0.45 * body
    end
    if block.label then
      y = y + Widgets.block(screen, id .. "Label", block.label, 0, y, w, meta, 1.4, U.Color(1, 0.788235294117647, 0.5294117647058824, 1), false, "bold")
    end
    if block.copy and block.copy ~= "" then
      y = y + 0.1 * body
      local draw = e.gear and Widgets.orbBlock or Widgets.block
      y = y + draw(screen, id .. "Copy", block.copy, 0, y, w, body, 1.4, ink)
    end
    for j, pair in ipairs(block.loot or {}) do
      local width = math.min(w * 0.46, screen:textWidth(pair.name, meta) + meta * 0.6)
      local x = width + 0.45 * body
      y = y + 0.25 * body
      local label = Widgets.block(screen, id .. "Key" .. j, pair.name, 0, y, width, meta, 1.4, U.Color(0.7098039215686275, 0.8431372549019608, 0.8980392156862745, 1))
      local value = Widgets.block(screen, id .. "Value" .. j, pair.value, x, y, w - x, body, 1.4, ink)
      y = y + math.max(label, value)
    end
    if block.card then
      y = y + 0.45 * body
      screen:box(id .. "Divider", 0, y, w, 1, U.Color(0.4588235294117647, 0.2823529411764706, 0.3411764705882353, 1))
      y = y + 1
    end
  end
  return y + opt.pad
end

local gearPicture

local function ruleArticle(screen, r, width)
  local em = Widgets.popup(screen).popupBodySize
  local gap, space = em * 0.3, em
  local x, y, line = 0, 0, em * 1.65
  local entries = {
    table.unpack(screen.data.catalog.rules.elements)
  }
  entries[#entries + 1] = "orbCase"
  r.firstRuleAnimation = #screen.animations + 1
  for _, key in ipairs(entries) do
    local box = key == "orbCase"
    local caption = box and screen:text(key) or screen.data.config.names.elements[key]
    local icon = box and em * 1.65 or 26
    local natural = icon + gap + Widgets.measure(screen, caption, em)
    local size = math.min(width, natural)
    if 0 < x and width < x + size then
      x, y = 0, y + line + space
    end
    local id = "RuleLegend" .. key
    local top = y + (line - icon) / 2
    if box then
      screen:image(id, screen:texture(key), x, top, icon, icon)
    else
      screen:orbIcon(id, "orb-" .. key, x, top, icon)
    end
    screen:label(id .. "Label", caption, x + icon + gap, y, size - icon - gap, line, em)
    if width >= natural then
      screen.nodes[id .. "Label"].graphic.horizontalOverflow = U.HorizontalWrapMode.Overflow
    end
    x = x + size + space
  end
  y = y + line + 0.6 * em
  local n = 0
  for paragraph in (r.detail.body .. [[


]]):gmatch([[
(.-)

]]) do
    n = n + 1
    if 1 < n then
      y = y + em * 0.5
    end
    y = y + Widgets.block(screen, "RuleParagraph" .. n, paragraph, 0, y, width, em, 1.4, U.Color(0.96, 0.91, 0.9, 1))
  end
  return y
end

local function reading(screen, r, x, y, w, h)
  local e = r.detail
  if e.picture then
    screen:box("GalleryStage", x, y, w, h, U.Color(0.06274509803921569, 0.047058823529411764, 0.0784313725490196, 1))
    picture(screen, "RecordsPicture", e.picture, x, y, w, h)
    return
  end
  if e.blocks then
    local opt = Widgets.popup(screen)
    local pad, meta = opt.pad, opt.popupMetaSize
    Widgets.listFrame(screen, "RecordDetail", x, y, w, h)
    x, y, w, h = x + 2, y + 2, w - 4, h - 4
    local head = 0.28 * w
    screen:box("RecordHeadLine", x + head - 2, y, 2, h, U.Color(0.5019607843137255, 0.32941176470588235, 0.4117647058823529, 1))
    local tx, tw = x + pad, head - 2 * pad - 2
    local nameH = Widgets.block(screen, "RecordName", e.name, tx, y, tw, opt.popupActionSize, 1.2, U.Color(1, 0.88, 0.65, 1), true, "bold")
    local rankH = 0
    local gap = e.gear and opt.popupActionSize * 0.2 or 0
    if e.gear then
      local rank = e.rank .. " " .. string.rep("\226\152\133", e.gear.qualityStars or 0)
      rankH = Widgets.block(screen, "RecordRank", rank, tx, y, tw, meta, 1.2, U.Color(0.94, 0.78, 0.47, 1), true)
    end
    local infoH = Widgets.block(screen, "RecordAttributes", e.attributes, tx, y, tw, meta, 1.2, U.Color(0.85, 0.74, 0.79, 1), true)
    local textH = nameH + rankH + infoH + gap * 3 + meta * 0.25
    local side = math.max(0, math.min(tw * (e.gear and 0.85 or 1), e.gear and 240 or 288, (h - pad * 2) * (e.gear and 0.48 or 0.6), h - pad * 2 - textH))
    local top = y + (h - side - textH) / 2
    if 0 < side then
      if e.beast then
        Bestiary.portrait(screen, "RecordsBeast", e.beast, x + (head - side) / 2, top, side, side)
      else
        r.firstGearAnimation = #screen.animations + 1
        gearPicture(screen, "RecordsItemArt", e.gear, x + (head - side) / 2 - 13, top - 6, side + 26, side + 12)
      end
    end
    local ty = top + side + gap
    screen.nodes.RecordName.rect.anchoredPosition = U.Vector2(tx, -ty)
    if 0 < rankH then
      screen.nodes.RecordRank.rect.anchoredPosition = U.Vector2(tx, -ty - nameH - gap)
    end
    if 0 < infoH then
      screen.nodes.RecordAttributes.rect.anchoredPosition = U.Vector2(tx, -ty - nameH - rankH - gap * 2 - meta * 0.25)
    end
    local width = w - head - pad * 2 - 14
    Records.textViewport(screen, r, "", x + head + pad, y, width, h, function()
      return article(screen, e, width, opt)
    end)
    return
  end
  if r.section == "rules" then
    local width = w - 14
    Records.textViewport(screen, r, "", x, y, width, h, function()
      return ruleArticle(screen, r, width)
    end)
  else
    Records.textViewport(screen, r, e.body, x, y, w, h)
  end
end

function Records.textViewport(screen, r, body, x, y, w, h, drawBody, fitContent)
  local view = Widgets.clip(screen, "RecordsViewport", x, y, w, h)
  screen:label("RecordsBody", body, 0, 0, w, h, Widgets.popup(screen).popupBodySize, false, U.Color(0.96, 0.91, 0.9, 1))
  local label = screen.nodes.RecordsBody
  label.rect:SetParent(view.rect, false)
  label.graphic.alignment = U.TextAnchor.UpperLeft
  label.graphic.lineSpacing = Widgets.leading(screen, label.graphic.font, 1.4)
  local measured = label.graphic.preferredHeight or 0
  if drawBody then
    local parent = screen.clipParent
    screen.clipParent = label.rect
    measured = drawBody()
    screen.clipParent = parent
  end
  local contentH = math.ceil(measured) + 2
  if fitContent then
    h = math.min(h, contentH)
    view.rect.sizeDelta = U.Vector2(w, h)
  end
  local total = math.max(h, contentH)
  label.rect.sizeDelta = U.Vector2(w, total)
  r.maxOffset = total - h
  r.offset = math.min(r.maxOffset, r.offset or 0)
  r.scrollbar = Widgets.scrollbar(screen, "RecordReader", x + w + 3, y, h, r.offset, r.maxOffset)
  label.rect.anchoredPosition = U.Vector2(0, r.offset)
  screen.hits[#screen.hits + 1] = {
    id = "rec.scroll",
    x = x,
    y = y,
    w = w,
    h = h
  }
  return h
end

local function search(screen, r, x, y, w, h, session)
  local size = Widgets.popup(screen).popupBodySize
  screen:box("SearchBorder", x, y, w, h, U.Color(0.596078431372549, 0.403921568627451, 0.4823529411764706, 1))
  screen:box("SearchInset", x + 2, y + 2, w - 4, h - 4, U.Color(0.20392156862745098, 0.13725490196078433, 0.18823529411764706, 1))
  local bg = screen:node("RecordsSearch", "Image", x + 5, y + 5, w - 10, h - 10)
  bg.raycastTarget = true
  bg.color = U.Color(0.11764705882352941, 0.07450980392156863, 0.11372549019607843, 1)
  local node = screen.nodes.RecordsSearch
  local query = r.query or ""
  local px = 0.55 * size - 3
  local parent = screen.clipParent
  screen.clipParent = node.rect
  local hintText = screen:text("gearCatalogSearch")
  local space = w - 10 - px * 2
  local hintSize = math.min(size, math.floor(size * (space - 2) / math.max(1, Widgets.measure(screen, hintText, size))))
  screen:label("SearchHint", hintText, px, 0, space, h - 10, hintSize, false, U.Color(0.788235294117647, 0.6784313725490196, 0.7294117647058823, 1))
  local clear = query ~= "" and math.min(h, Widgets.popup(screen).menuTouch) or 0
  screen:label("SearchText", query, px, 0, math.max(1, space - clear), h - 10, size, false, U.Color(1, 0.9333333333333333, 0.8745098039215686, 1))
  screen.clipParent = parent
  local field = node.field
  if not field then
    field = node.go:AddComponent(typeof(U.UI.InputField))
    node.field = field
    local text, hint = screen.nodes.SearchText, screen.nodes.SearchHint
    field.targetGraphic = bg
    field.textComponent = text.graphic
    field.placeholder = hint.graphic
  end
  if field.text ~= query then
    field.text = query
  end
  screen.nodes.SearchHint.go:SetActive(query == "")
  if 0 < clear then
    local bx = x + w - clear
    local side = size * 0.55
    screen:buttonFocus(session, "rec.clear", bx, y, clear, h)
    screen:menuIcon("SearchClear", "CLOSE", bx + (clear - side) / 2, y + (h - side) / 2, side)
    screen.hits[#screen.hits + 1] = {
      id = "rec.clear",
      x = bx,
      y = y,
      w = clear,
      h = h
    }
  end
end

function Records.update(session)
  local r, screen = session.records, session.screen
  local node = screen.nodes.RecordsSearch
  if session.menu ~= "records" or not r then
    return
  end
  if r.detail then
    if r.firstRuleAnimation then
      screen:paintAnimations(session.elapsedMs, r.firstRuleAnimation)
    end
    if r.firstGearAnimation and r.detail.gear then
      screen:paintAnimations(session.elapsedMs, r.firstGearAnimation)
    end
    return
  end
  if not node or r.section ~= "gearCatalog" then
    return
  end
  if r.firstGearAnimation and screen.nodes.IndexClip.used then
    screen:paintAnimations(session.elapsedMs, r.firstGearAnimation)
  end
  local text = node.field.text or ""
  if text == r.query or r.query == nil and text == "" then
    return
  end
  filterGear(session, r, text)
  session:render()
end

function gearPicture(screen, node, gear, x, y, w, h)
  local key = gear.illustration or gear.art
  local sheet = not screen.data.config.loot.sprites[key] and screen.bank:lookup("sheet", "cut-" .. key)
  local art = sheet or screen.bank:lookup("image", "loot-" .. key) or screen.bank:lookup("image", key)
  if not art then
    return
  end
  local fw, fh = art.w, art.h
  if sheet then
    fw, fh = fw / 8, fh / 6
  end
  local zoom = math.min((w - 26) / fw, (h - 12) / math.max(fw, fh))
  local dw, dh = fw * zoom, fh * zoom
  local left, top = x + (w - dw) / 2, y + (h - dh) / 2
  if sheet and gear.fxEnabled ~= false then
    local cycle = gear.fxCycleMs or screen.data.catalog.fieldDefaults.gearFxCycleMs
    screen:flipbook(node, sheet, 8, 6, cycle, left, top, dw, dh)
  else
    screen:frame(node, art, 0, 0, fw, fh, left, top, dw, dh)
  end
end

local function grid(screen, r, x, y, w, h, session)
  local scale = screen.layout.scale
  local gallery = r.section == "cgGallery"
  local gap = math.max(12, 6 / scale)
  local minWidth = gallery and math.max(340, 165 / scale) or math.max(240, 130 / scale)
  local usable = w - (gallery and 0 or 14)
  local columns = math.max(1, math.floor((usable - gap) / (minWidth + gap)))
  local width = (usable - gap * (columns + 1)) / columns
  local opt = Widgets.popup(screen)
  local meta = gallery and opt.popupBodySize or opt.popupMetaSize
  local px, py = gallery and meta * 0.25 + 2 or 7, gallery and meta * 0.25 + 2 or 9
  local pictureH = gallery and (width - 2 * px) * 9 / 16 or r.bestiary and math.min(176, math.max(124, 84 / scale)) or math.min(180, math.max(136, 94 / scale))
  local labelGap = gallery and meta * 0.3 or 0
  local titleW = width - 2 * px - (gallery and 0 or meta * 0.4)
  local layout = r.tracks
  if not layout or layout.rows ~= r.rows or layout.width ~= w or layout.scale ~= scale or layout.lang ~= screen.data.languageId then
    layout = {
      rows = r.rows,
      width = w,
      scale = scale,
      lang = screen.data.languageId
    }
    r.tracks = layout
    local top = gap
    for first = 1, #r.rows, columns do
      local titleH = gallery and meta * 1.4 or meta * 2
      for i = first, math.min(#r.rows, first + columns - 1) do
        local title = r.rows[i].title
        if titleW < Widgets.measure(screen, title, meta, "button") then
          local measured = Widgets.block(screen, "WidgetMeasure", title, 0, -4096, titleW, meta, gallery and 1.4 or 1.15, nil, true, "button")
          titleH = math.max(titleH, measured + (gallery and 0 or meta * 0.26 + 2))
        end
      end
      local height = pictureH + 2 * py + labelGap + titleH
      layout[#layout + 1] = {top = top, height = height}
      top = top + height + gap
    end
    layout.total = top
  end
  r.gridMax = math.max(0, layout.total - h)
  r.gridOffset = math.min(r.gridMax, r.gridOffset or 0)
  local clip = Widgets.clip(screen, "IndexClip", x, y, w, h)
  screen.hits[#screen.hits + 1] = {
    id = "rec.grid",
    x = x,
    y = y,
    w = w,
    h = h
  }
  local view = Widgets.beginList(screen, "RecordGrid", clip, x, y, w, h)
  r.firstGearAnimation = r.section == "gearCatalog" and #screen.animations + 1 or nil
  local badges = {}
  Widgets.gridRows(view, layout, function(band, track, slot)
    local first = (band - 1) * columns + 1
    local top, height = track.top, track.height
    for i = first, math.min(#r.rows, first + columns - 1) do
      local row = r.rows[i]
      local left = gap + (i - first) * (width + gap)
      local node = "Index" .. (slot - 1) * columns + i - first + 1
      local current = row.beast and (r.active or r.rows[1].beast) == row.beast
      screen:card(node, left, top, width, height, "tab", current)
      screen:buttonFocus(session, "rec.row" .. i, left, top, width, height, node)
      if gallery then
        screen:box(node .. "GalleryBack", left + px, top + py, width - 2 * px, pictureH, U.Color(0.06274509803921569, 0.047058823529411764, 0.0784313725490196, 1))
      else
        screen:image(node .. "ArtBack", screen:indexArtBacking(), left + px, top + py, width - 2 * px, pictureH)
      end
      if row.beast then
        Bestiary.portrait(screen, node .. "Portrait", row.beast, left + 7, top + 9, width - 14, pictureH)
      elseif row.picture then
        picture(screen, node .. "Picture", row.picture, left + px, top + py, width - 2 * px, pictureH)
      else
        gearPicture(screen, node .. "Picture", row.gear, left, top + 9, width, pictureH)
        if row.rank and row.rank ~= "" then
          local color = Gear.rankColor(row.gear.qualityStars)
          local bw = badges[row.rank]
          if not bw then
            bw = math.min(width * 0.45, math.ceil(Widgets.measure(screen, row.rank, meta, "bold") + 0.62 * meta))
            badges[row.rank] = bw
          end
          local bh = math.ceil(1.3 * meta)
          screen:box(node .. "RankEdge", left + 13, top + 15, bw, bh, color)
          screen:box(node .. "RankBack", left + 14, top + 16, bw - 2, bh - 2, U.Color(0.1568627450980392, 0.10196078431372549, 0.1450980392156863, 1))
          screen:label(node .. "Rank", row.rank, left + 13, top + 15, bw, bh, meta, true, color, "bold")
        end
      end
      if not gallery then
        screen:box(node .. "TitleRule", left + 7, top + pictureH + 9, width - 14, 2, U.Color(0.4745098039215686, 0.28627450980392155, 0.35294117647058826, 1))
      end
      local textY = py + pictureH + labelGap
      screen:label(node .. "Title", row.title, left + (width - titleW) / 2, top + textY, titleW, height - textY - py, meta, true, row.gear and U.Color(1, 0.9058823529411765, 0.807843137254902, 1) or screen:buttonInk(current), "button")
      local label = screen.nodes[node .. "Title"].graphic
      label.lineSpacing = Widgets.leading(screen, label.font, gallery and 1.4 or 1.15)
      screen.hits[#screen.hits + 1] = {
        id = "rec.row" .. i,
        x = left,
        y = top,
        w = width,
        h = height
      }
    end
  end)
  Widgets.endList(view, r.gridOffset, r.gridMax)
  view.rail = Widgets.scrollbar(screen, "IndexScroll", x + w - 11, y + 3, h - 6, r.gridOffset, r.gridMax)
end

local function clueList(screen, r, x, y, w, h, session)
  local cfg = Widgets.popup(screen)
  local size, gap = cfg.popupMetaSize, cfg.gap
  local tabW = math.min(w * 0.3, math.max(w * 0.25, 10.8 * cfg.popupBodySize))
  local tabs = Widgets.clip(screen, "ClueTabs", x, y, tabW, h)
  screen.hits[#screen.hits + 1] = {
    id = "rec.tabs",
    x = x,
    y = y,
    w = tabW,
    h = h
  }
  local side, pad, space, badge = size * 1.65, size * 0.75 + 2, size * 0.62, math.floor(size * 0.82)
  local rows, total = {}, 0
  for i, group in ipairs(r.categories) do
    local text, count = screen:text(group.category), tostring(group.count)
    local bw = math.max(badge * 1.45, Widgets.measure(screen, count, badge) + 0.44 * badge)
    local lineW = math.max(1, tabW - 2 * pad - side - 2 * space - bw)
    local height = math.max(3.15 * size, cfg.menuTouch, side + size * 1.1 + 4)
    if lineW < Widgets.measure(screen, text, size, "button") then
      local lines = Widgets.block(screen, "WidgetMeasure", text, 0, -4096, lineW, size, 1.38, nil, false, "button")
      height = math.max(height, lines + size * 1.1 + 4)
    end
    rows[i] = {
      top = total,
      height = height,
      width = lineW,
      badge = bw,
      text = text,
      count = count
    }
    total = total + height + gap
  end
  r.tabMax = math.max(0, total - gap - h)
  r.tabOffset = math.min(r.tabMax, r.tabOffset or 0)
  local strip = Widgets.beginList(screen, "RecordTabs", tabs, x, y, tabW, h)
  Widgets.gridRows(strip, rows, function(i, row)
    local group = r.categories[i]
    local top, height = row.top, row.height
    local button = "rec.tab" .. i
    local selected = r.category == group.category
    screen:card(button, 0, top, tabW, height, "tab", selected)
    screen:buttonFocus(session, button, 0, top, tabW, height)
    Story.clueIcon(screen, button .. "Icon", screen.data.catalog.scene.clueIcons[group.category], pad, top + (height - side) / 2, side)
    local color = screen:buttonInk(selected)
    screen:label(button .. "Title", row.text, pad + side + space, top, row.width, height, size, false, color, "button")
    local text = screen.nodes[button .. "Title"].graphic
    text.lineSpacing = Widgets.leading(screen, text.font, 1.38)
    local bx = tabW - pad - row.badge
    screen:box(button .. "CountBack", bx, top + (height - badge * 1.62) / 2, row.badge, badge * 1.62, U.Color(0.08, 0.055, 0.1, 0.65))
    screen:label(button .. "Count", row.count, bx, top, row.badge, height, badge, true, U.Color(0.95, 0.83, 0.65, 1))
    screen.hits[#screen.hits + 1] = {
      id = button,
      x = 0,
      y = top,
      w = tabW,
      h = height
    }
  end)
  Widgets.endList(strip, r.tabOffset, r.tabMax)
  strip.rail = Widgets.scrollbar(screen, "TabScroll", x + tabW - 10, y, h, r.tabOffset, r.tabMax)
  x, w = x + tabW + 1.4 * gap, w - tabW - 1.4 * gap
  Widgets.listFrame(screen, "ClueList", x, y, w, h)
  local clip = Widgets.clip(screen, "ClueClip", x + 4, y + 4, w - 8, h - 8)
  screen.hits[#screen.hits + 1] = {
    id = "rec.grid",
    x = x,
    y = y,
    w = w,
    h = h
  }
  local view = Widgets.beginList(screen, "RecordGrid", clip, x + 4, y + 4, w - 8, h - 8)
  local body = cfg.popupBodySize
  local margin = 1.15 * body
  local side = math.min((w - 2 * margin - 18) * 0.19, body * 3.85)
  local left = margin + side + body
  local width = w - left - margin - 16
  local at = body
  for i, entry in ipairs(r.rows) do
    local id = "ClueEntry" .. i
    if 1 < i then
      screen:box(id .. "Rule", margin, at, w - margin * 2 - 8, 2, U.Color(0.44, 0.26, 0.34, 1))
      at = at + margin
    end
    local top = at
    Story.cluePortrait(screen, entry.author, id, margin, top, side, body)
    local titleH = Widgets.block(screen, id .. "Title", entry.title, left, top, width, cfg.popupActionSize, 1.35, U.Color(1, 0.8549019607843137, 0.6, 1))
    local header = titleH + body * 0.56
    local textH = Widgets.block(screen, id .. "Body", entry.body, left, top + header, width, body, 1.85, U.Color(0.9568627450980393, 0.9098039215686274, 0.9019607843137255, 1), false, "reading")
    at = at + math.max(side, header + textH) + margin
  end
  r.gridMax = math.max(0, at + 8 - h)
  r.gridOffset = math.min(r.gridOffset or 0, r.gridMax)
  Widgets.endList(view, r.gridOffset, r.gridMax)
  view.rail = Widgets.scrollbar(screen, "ClueScroll", x + w - 14, y + 5, h - 10, r.gridOffset, r.gridMax)
end

function Records.catalogWidth(screen)
  local l = screen.layout
  local inset = math.max(16, 10 / l.scale)
  local small = screen.height <= 540 or screen.width <= 600 and screen.height > screen.width
  local available = l.width - 2 * inset
  return small and available or math.min(1584, available), inset, small
end

local function personalTimes(screen, session, x, y, w, h, opt)
  local profile = session.record.profile or {}
  local best, cleared = {}, {}
  
  local function consider(id, ms)
    if type(id) == "string" and type(ms) == "number" and 0 < ms and ms <= 9007199254740991 and ms == math.floor(ms) and (not best[id] or ms < best[id]) then
      best[id] = ms
    end
  end
  
  for id, ms in pairs(profile.bestClearMs or {}) do
    consider(id, ms)
  end
  for _, receipt in pairs(profile.clearTimesMs or {}) do
    if type(receipt) == "table" then
      consider(receipt.difficulty, receipt.elapsedMs)
    end
  end
  for _, id in ipairs(profile.clearedDifficulties or {}) do
    cleared[id] = true
  end
  local tiers = screen.data.config.difficulties
  local em = math.min(opt.popupBodySize, h / (1.55 + 2.49 * #tiers))
  local meta = math.min(em, opt.popupMetaSize)
  local gold, muted = U.Color(0.9607843137254902, 0.8392156862745098, 0.5450980392156862, 1), U.Color(0.7725490196078432, 0.6666666666666666, 0.7137254901960784, 1)
  
  local function line(i, name, value, active, timed)
    local key = "TimeRecord" .. i
    local height = (i == 0 and 1.55 or 2.25) * em
    if 0 < i then
      screen:box(key .. "Edge", x, y, w, height, active and U.Color(0.77, 0.6, 0.41, 1) or U.Color(0.4, 0.25, 0.32, 1))
      screen:box(key .. "Fill", x + 1, y + 1, w - 2, height - 2, active and U.Color(0.25, 0.14, 0.19, 1) or U.Color(0.16, 0.08, 0.12, 1))
      if active then
        screen:box(key .. "Mark", x, y, 4, height, gold)
      end
    end
    
    local function cell(node, text, left, width, size, color, right)
      local natural = Widgets.measure(screen, text, size)
      local fit = math.max(1, math.floor(size * math.min(1, width / math.max(1, natural))))
      screen:label(node, text, left, y, width, height, fit, false, color)
      if right then
        screen.nodes[node].graphic.alignment = U.TextAnchor.MiddleRight
      end
    end
    
    local space = w - 1.9 * em
    cell(key .. "Name", name, x + 0.7 * em, space * 0.43, i == 0 and meta or em, i == 0 and muted or active and gold or U.Color(0.95, 0.92, 0.87, 1))
    cell(key .. "Time", value, x + 1.2 * em + space * 0.43, space * 0.57, timed and em or meta, timed and gold or muted, true)
    y = y + height + 0.24 * em
  end
  
  line(0, screen:text("recordTier"), screen:text("fastestClear"))
  for i, tier in ipairs(tiers) do
    local sec = best[tier.id] and math.floor(best[tier.id] / 1000)
    local value = sec and string.format("%02d:%02d:%02d", math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60) or screen:text(cleared[tier.id] and "recordUntimed" or "recordUncleared")
    line(i, tier.name, value, tier.id == session.world.state.difficulty, sec ~= nil)
  end
end

function Records.draw(screen, session)
  local r, l = session.records, screen.layout
  local rulesPage = r.section == "rules"
  local opt = Widgets.popup(screen)
  local standardInset = math.max(36, 14 / l.scale)
  local pad = (rulesPage and standardInset or opt.pad) + 3
  local w, inset, small = Records.catalogWidth(screen)
  local h = math.min(rulesPage and math.max(screen.data.config.interface.windows.modalHeight, 25 * opt.popupBodySize) or 988, l.height - inset * 2)
  if rulesPage then
    w = math.min(math.max(screen.data.config.interface.windows.modalWidth, 33 * opt.popupBodySize), w)
  elseif small then
    h = l.height - 2 * inset
  end
  if r.section == "personalRecords" then
    pad = standardInset + 3
    w = math.min(w, math.max(screen.data.config.interface.windows.modalWidth, 426 / l.scale))
    local rowsH = (1.55 + 2.49 * #screen.data.config.difficulties) * opt.popupBodySize
    h = math.min(h, 2 * pad + math.max(opt.menuTouch, opt.popupTitleSize * 1.2) + 2 * opt.gap + rowsH + opt.footer)
  end
  if r.detail and r.section == "gearCatalog" then
    w, h = math.min(1280, w), math.min(680, h)
  end
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  screen:popupCard("RecordsPanel", x, y, w, h, nil, r.detail and "detail" or r.section)
  local left, inner = x + pad, w - 2 * pad
  local titleH = math.max(opt.menuTouch, opt.popupTitleSize * 1.2)
  local footerH = opt.footer
  local bottom = y + h - pad - footerH
  local gap = rulesPage and math.max(18, 8 / l.scale) or opt.gap
  local rowY = y + pad + titleH + gap
  local floor = bottom - gap
  local caption = r.detail and (rulesPage or r.section == "cgGallery") and r.detail.title or screen:text(r.section)
  local compact = r.section == "clueJournal" or r.section == "gearCatalog" or r.section == "bestiary"
  screen:modalTitle("RecordsTitle", caption, left, y + pad, inner, titleH, "rec.close", nil, session, compact and 0 or standardInset + 3 - pad)
  local searchH = math.max(opt.menuTouch, opt.popupBodySize * 1.7599999999999998 + 4)
  if not r.detail and r.section == "gearCatalog" then
    local slots = {
      "all",
      table.unpack(Gear.slots)
    }
    slots[#slots + 1] = "collected"
    local stacked = screen.width <= 850 or inner <= 40 * opt.popupBodySize
    local sw = stacked and inner or (inner - gap) / 2.8
    local rowH = math.max(opt.menuTouch, opt.popupActionSize * 1.66 + 4)
    local toolsH = math.max(rowH, searchH)
    search(screen, r, left, rowY + (stacked and 0 or (toolsH - searchH) / 2), sw, searchH, session)
    if stacked then
      rowY = rowY + searchH + gap
    end
    local filterY = rowY + (stacked and 0 or (toolsH - rowH) / 2)
    local tx = stacked and left or left + sw + gap
    local labels, units, total = {}, {}, 0
    local room = left + inner - tx - gap * (#slots - 1)
    local padding = math.min(24, room / (#slots * 4))
    for i, slot in ipairs(slots) do
      local label = screen.data.config.names.slots[slot] or screen:text(slot == "all" and "bookAll" or "gearCollected")
      labels[i] = label
      units[i] = Widgets.measure(screen, label, opt.popupActionSize, "button") / opt.popupActionSize
      total = total + units[i]
    end
    local size = math.max(1, math.min(opt.popupActionSize, math.floor((room - padding * #slots) / total)))
    local extra = (room - size * total) / #slots
    for i, slot in ipairs(slots) do
      local width = size * units[i] + extra
      screen:button("rec.slot" .. slot, labels[i], tx, filterY, width, rowH, size, slot == (r.slot or "all"), session, "tab")
      tx = tx + width + gap
    end
    rowY = rowY + (stacked and rowH or toolsH) + gap
    local label = screen:text("gearRarity")
    local labelW = math.min(inner * 0.23, Widgets.measure(screen, label, opt.popupMetaSize) + opt.popupMetaSize * 0.65)
    local rankH = opt.menuTouch
    screen:label("RarityTitle", label, left, rowY, labelW, rankH, opt.popupMetaSize)
    Gear.rankTabs(screen, session, "rec.rank", r.rarity, left + labelW, rowY, inner - labelW, opt)
    rowY = rowY + rankH + gap
  elseif not r.detail and r.bestiary then
    local rowH = math.max(opt.menuTouch, opt.popupActionSize * 1.66 + 4)
    local size = opt.popupActionSize
    local labels, widths, total = {}, {}, 0
    for i, key in ipairs(beastGroups) do
      labels[i] = screen:text(key == "bestiaryAll" and "bookAll" or key)
      widths[i] = math.max(opt.menuTouch, 4 * size, Widgets.measure(screen, labels[i], size, "button") + 1.8 * size + 4)
      total = total + widths[i]
    end
    local scale = math.min(1, (inner - gap * (#beastGroups - 1)) / total)
    local tx = left
    for i, key in ipairs(beastGroups) do
      local width = widths[i] * scale
      screen:button("rec." .. key, labels[i], tx, rowY, width, rowH, size * scale, r.beastGroup == key, session, "tab")
      tx = tx + width + gap
    end
    rowY = rowY + rowH + gap
  end
  if r.section == "personalRecords" then
    personalTimes(screen, session, left, rowY, inner, floor - rowY, opt)
  elseif r.detail then
    reading(screen, r, left, rowY, inner, floor - rowY)
  elseif #r.rows == 0 then
    r.gridMax, r.gridOffset = 0, 0
    local empty = r.section == "clueJournal" and "clueEmpty" or r.section == "gearCatalog" and "bestiaryNone" or "cgGalleryEmpty"
    if r.bestiary then
      empty = #r.bestiary.rows == 0 and "bestiaryUndiscovered" or "bestiaryNone"
    end
    if r.section ~= "cgGallery" then
      Widgets.listFrame(screen, "EmptyIndex", left, rowY, inner, floor - rowY)
    end
    local index = r.bestiary or r.section == "gearCatalog"
    local color = index and U.Color(1, 0.9215686274509803, 0.8156862745098039, 1) or U.Color(0.85, 0.73, 0.77, 1)
    local em = opt.popupBodySize
    local message = Widgets.block(screen, "RecordsEmpty", screen:text(empty), left + em, rowY, inner - 2 * em, em, 1.4, color, true)
    local top = empty == "bestiaryNone" and rowY + 2 + gap + em or (rowY + floor - message) / 2
    screen.nodes.RecordsEmpty.rect.anchoredPosition = U.Vector2(left + em, -top)
  elseif r.categories then
    clueList(screen, r, left, rowY, inner, floor - rowY, session)
  elseif r.section == "cgGallery" then
    grid(screen, r, left, rowY, inner, floor - rowY, session)
  else
    Widgets.listFrame(screen, "IndexList", left, rowY, inner, floor - rowY)
    grid(screen, r, left + 2, rowY + 2, inner - 4, floor - rowY - 4, session)
  end
  local back = rulesPage and "leave" or not r.detail and "bestiaryBack" or (r.bestiary or r.section == "gearCatalog") and "bestiaryIndex" or r.section == "cgGallery" and "cgGalleryBack" or "back"
  if r.bestiary and r.bestiary.opponent then
    back = "battleBestiaryBack"
  end
  local text = screen:text(back)
  Widgets.footer(screen, "rec.back", text, left + inner, bottom, inner, opt, session, "exit")
end

return Records
