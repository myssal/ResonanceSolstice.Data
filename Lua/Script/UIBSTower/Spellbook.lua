local J = require("BSTower/WorldValues")
local Rules = require("BSTower/CombatRules")
local compile = require("BSTower/SpellbookRules")
local Gear = require("UIBSTower/GearCatalog")
local Records = require("UIBSTower/Records")
local Widgets = require("UIBSTower/Widgets")
local Preview = require("UIBSTower/SpellPreview")
local Controls = require("UIBSTower/BattleControls")
local U = CS.UnityEngine
local Book = {}

local function interpolate(template, values)
  return (template:gsub("{([%w_]+)}", function(key)
    local v = values and values[key]
    return J.present(v) and J.str(v) or nil
  end))
end

local function rules(session)
  if session.bookRules then
    return session.bookRules
  end
  local d = session.data
  
  local function formatter(recipe)
    local entry = d.config.objectText["book-" .. recipe.id]
    local overrides = entry and entry.effectTemplates or {}
    return function(key, values)
      return interpolate(overrides[key] or session.screen:text(key), values)
    end
  end
  
  local function description(recipe, config, effects)
    return Book.description(session, recipe, effects)
  end
  
  local combatRules = Rules(d)
  local compare, opener, effects, card = compile(d, {
    rules = combatRules,
    formatter = formatter,
    tidy = Gear.tidy,
    description = description
  })
  session.bookRules = {
    compare = compare,
    opener = opener,
    effects = effects,
    formatter = formatter,
    card = card,
    combat = combatRules
  }
  return session.bookRules
end

function Book.description(session, recipe, cardEffects)
  local data, ui, compiled = session.data, session.screen, rules(session)
  local record = data.config.objectText["book-" .. recipe.id]
  local template = record and record.description or "{effects}"
  local format = compiled.formatter(recipe)
  local body = template:gsub("{(%w+)}", function(key)
    if key == "spell" then
      return recipe.name
    end
    if key ~= "effects" then
      return nil
    end
    if recipe.id == "spellblade" then
      return ui:text("spellbladeDesc")
    end
    if cardEffects then
      return cardEffects()
    end
    return compiled.effects(recipe, data.config, format)
  end)
  if recipe.id ~= "spellblade" and recipe.id ~= "banner" then
    body = compiled.opener(recipe.sequence, body, data.config, format)
  end
  local lang = data.languageId
  if lang == "en-US" or lang == "ko-KR" then
    body = body:gsub("%.?\227\128\130 *", ". ")
    if lang == "en-US" then
      body = body:gsub(" and Cast ", " and cast ", 1)
    end
  end
  if recipe.primeOrb then
    body = body .. "\n" .. format("primeOrbEffect")
  end
  return Gear.tidy(ui:named(body))
end

local function pageSound(session, source)
  local gains = (session.data.config.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
  session.sound:ui("fxBookPage", gains[source])
end

local attackAuras = {
  firebreak = true,
  cinder = true,
  infernoCrown = true,
  thornCage = true
}
local guardAuras = {
  soulShield = true,
  iceRain = true,
  iceLance = true,
  rime = true,
  flashCorona = true,
  thornCage = true
}

local function traits(session, b)
  if not b.sequence then
    return false, false, false
  end
  local combat = rules(session).combat
  local cut = combat.grantsOrbCut(b.sequence, b) and combat.openingCut(session.data.config, b.sequence) or {}
  local banner = b.id == "banner" and combat.royalBanner
  local aura = 0 < (b.auraTurns or 0) and 0 < (b.auraValue or 0)
  local heals = 0 < (b.heal or 0) or 0 < (b.healPercent or 0) or 0 < (b.regenRate or 0) or 0 < (b.drain or 0) or banner and 0 < banner.heal or 0 < (cut.healPercent or 0)
  local offense = 0 < (b.fragile or 0) or 0 < (b.vulnerable or 0) or 0 < (b.shredRate or 0) or b.pierce and 0 < (b.pierceRate or session.data.config.skills.magic.pierceMax) or cut.pierce and 0 < (cut.pierceRate or 0) or 0 < (b.nextStats or 0) or 0 < (b.castAttack or 0) or 0 < (b.nextSpell or 0) or 0 < (b.nextAttackBonus or 0) or J.present(b.relay) and b.relay.effect == "power" and 0 < b.relay.value or 0 < (b.chargeBonus or 0) or 0 < (b.selfHighBonus or 0) or 0 < (b.selfLowBonus or 0) or 0 < (b.aboveBonus or 0) or 0 < (b.execute or 0) or 0 < (b.doubleRate or 0) or 0 < (b.doubleTurns or 0) or 0 < (b.doubleUses or 0) or 0 < (b.choiceRate or 0) and b.choiceRate < 100 or aura and attackAuras[b.id]
  local protection = 0 < (b.nextDamageReduction or 0) or 0 < (cut.nextDamageReduction or 0) or 0 < (b.nextStats or 0) or 0 < (b.counterWard or 0) or b.counterImmune or b.normalImmune or 0 < (b.immuneTurns or 0) or 0 < (b.guardBonus or 0) or 0 < (b.reductionTurns or 0) and 0 < (b.wallBlockChance or 0) or banner and 0 < (b.bannerDefense or banner.defense) or aura and guardAuras[b.id]
  return heals, offense, protection
end

local function availability(session, b)
  local s, ui = session.world.state, session.screen
  local slots = session.combat.recipeOrbs(s, b.id)
  if not J.present(slots) then
    slots = nil
  end
  local a = slots and session.battle and session.combat.displayPreview(s, session:battleTarget(), "enchanted", slots)
  local error = a and J.present(a.error) and a.error
  local relay = a and J.present(a.relayFrom) and a.relayFrom
  local reason
  if not b.sequence then
    reason = ui:text("bookSelectOrbs")
  elseif not slots then
    reason = ui:text("bookMissingOrbs")
  elseif error then
    reason = Controls.castErrorText(ui, a)
  elseif relay then
    reason = ui:format("relayFrom", {
      name = session.library.books[relay].name
    })
  else
    reason = ui:text(session.battle and "bookUsable" or "bookOrbsReady")
  end
  local damage = not (not a or error) and Controls.damageTotal(a) or nil
  local weak, boosted = false, false
  if a and not error then
    for _, hit in ipairs(a.hits or {}) do
      if hit.weak == true then
        weak = true
      end
      if hit.chargeBoost == true and hit.damage > 0 then
        boosted = true
      end
      if weak and boosted then
        break
      end
    end
  end
  local heals, offense, protection = traits(session, b)
  local recovery = heals and a and not error and s.hp * 2 < session.world:maxHp() and a.healing or 0
  return {
    id = b.id,
    book = b,
    ready = slots ~= nil and not error,
    weak = weak,
    boosted = boosted,
    heals = heals,
    offense = offense,
    protection = protection,
    recovery = recovery,
    slots = slots,
    relay = relay,
    reason = reason,
    damage = damage
  }
end

local function filter(session, key)
  local lib, state = session.library, session.world.state
  local compare = rules(session).compare
  local rows = {}
  for i, id in ipairs(state.learned) do
    local book = lib.books[id]
    if book then
      local row = availability(session, book)
      local show = key == "all" or key == "ready" and row.ready
      for _, element in ipairs(book.sequence or {"any"}) do
        if element == key then
          show = true
        end
      end
      if show then
        row.index = i
        rows[#rows + 1] = row
      end
    end
  end
  table.sort(rows, function(a, b)
    if a.ready ~= b.ready then
      return a.ready
    end
    if a.recovery ~= b.recovery then
      return a.recovery > b.recovery
    end
    if a.boosted ~= b.boosted then
      return a.boosted
    end
    if a.boosted and a.damage ~= b.damage then
      return a.damage > b.damage
    end
    if a.weak ~= b.weak then
      return a.weak
    end
    if not not a.relay ~= not not b.relay then
      return not not a.relay
    end
    local order = compare(a.book, b.book)
    return order < 0 or order == 0 and a.index < b.index
  end)
  local selected = 1
  for i, row in ipairs(rows) do
    if row.id == lib.selected then
      selected = i
      break
    end
  end
  lib.filter, lib.rows, lib.reveal = key, rows, selected
  lib.detail = rows[selected]
  lib.selected = lib.detail and lib.detail.id
  lib.offset, lib.maxOffset = 0, 0
end

function Book.act(session, id)
  local action = id:match("^book%.(.+)$")
  if not action then
    return false
  end
  if action == "open" then
    if not session.world or session.status or session.menu or session.opening or session.movement or session.encounter or session.confirm or session.door or session.choices or session.clueReading or session.storyBeat then
      return true
    end
    session:stopInput()
    local cfg = session.data.config
    local books = {
      spellblade = setmetatable({id = "spellblade"}, {
        __index = cfg.loot.spellblade
      })
    }
    for _, b in ipairs(cfg.recipes) do
      books[b.id] = b
    end
    session.menu = "spellbook"
    session.library = {
      owner = session.world.state,
      battle = session.battle,
      books = books
    }
    session.sound:ui("fxBookOpen")
    filter(session, session.battle and "ready" or "all")
  elseif session.menu ~= "spellbook" then
    return true
  elseif action == "back" or action == "return" then
    if session.library.zoom then
      session.library.zoom = nil
    else
      Preview.release(session.screen)
      session.menu, session.library = nil, nil
    end
  else
    local lib = session.library
    local category = action:match("^filter%.(%a+)$")
    local index = tonumber(action:match("^row%.(%d+)$"))
    if action == "preview" and lib.detail then
      pageSound(session, "combat-runtime_showDetail_fxBookPage")
      lib.zoom = {
        detail = lib.detail
      }
    elseif category and lib.filter ~= category then
      pageSound(session, "combat-runtime_openSpellbook_fxBookPage")
      filter(session, category)
    elseif index and lib.rows[index] then
      if lib.selected ~= lib.rows[index].id then
        pageSound(session, "combat-runtime_filter_fxBookPage")
      end
      lib.detail = lib.rows[index]
      lib.selected, lib.offset = lib.detail.id, 0
    elseif action == "use" and session.world.state == lib.owner and session.battle and session.battle == lib.battle and lib.detail then
      local now = availability(session, lib.detail.book)
      if now.ready then
        session.orbs.chosen = now.slots
        Preview.release(session.screen)
        session.menu, session.library = nil, nil
        session:turn("enchanted", false)
        return true
      end
      filter(session, lib.filter)
    end
  end
  session:render()
  return true
end

local function sequence(ui, id, recipe, x, y, size, width)
  local orbs = recipe.sequence
  if not orbs or #orbs == 0 then
    ui:label(id .. "Any", ui:text("bookAny"), x, y, width, size + 6, size)
    return
  end
  size = math.min(size, math.floor(width / (#orbs * 1.6 - 0.6)))
  for i, element in ipairs(orbs) do
    local left = x + (i - 1) * size * 1.6
    if 1 < i then
      ui:label(id .. "Arrow" .. i, "\226\134\146", left - size * 0.6, y, size * 0.6, size, math.floor(size * 0.55), true)
    end
    ui:orbIcon(id .. "Orb" .. i, "orb-" .. element, left, y, size)
  end
end

Book.sequence = sequence

local function spellGrid(ui, lib, x, y, w, h)
  local opt = Widgets.popup(ui)
  local gap, size = opt.gap, opt.popupMetaSize
  local usable = w - 18
  local columns = math.min(2, math.max(1, math.floor((usable - gap) / (8.5 * opt.popupMetaSize + gap))))
  local width = (usable - gap * (columns + 1)) / columns
  local cellW = width - 0.9 * size - 4
  local badgeSize = math.floor(size * 1.36 + 0.5)
  
  local function nameWidth(row)
    return cellW - ((row.weak or row.boosted or row.recovery > 0) and 1.55 * size or 0) - (row.heals and 1.2 * size or 0) - (row.boosted and 1.25 * size or 0)
  end
  
  local rows, labels, heights = {}, {}, {}
  local total = gap
  for i, row in ipairs(lib.rows) do
    local text = row.book.name .. (row.relay and " \194\183 " .. ui:text("relayReady") or "")
    local limit = nameWidth(row)
    labels[i] = Widgets.wrapCaption(ui, text, size, limit)
    local titleHeight = 1.16 * size
    if labels[i] ~= text or limit < ui:textWidth(text, size) then
      titleHeight = Widgets.block(ui, "BookTitleMeasure", labels[i], 0, -4096, limit, size, 1.16, nil, false, "button")
    end
    heights[i] = titleHeight
    local height = math.max(opt.tap, math.ceil(2.06 * size + titleHeight) + 4)
    local n = 1 + math.floor((i - 1) / columns)
    if not rows[n] then
      rows[n] = {top = total, height = 0}
    end
    rows[n].height = math.max(rows[n].height, height)
    total = rows[n].top + rows[n].height + gap
  end
  lib.pitch, lib.columns = rows[1].height + gap, columns
  lib.gridMax = math.max(0, total + 4 - h)
  if lib.reveal then
    local band = rows[1 + math.floor((lib.reveal - 1) / columns)]
    lib.gridOffset = band and math.max(0, band.top + band.height + gap + 4 - h) or 0
    lib.reveal = nil
  end
  lib.gridOffset = math.min(lib.gridOffset or 0, lib.gridMax)
  Widgets.listFrame(ui, "BookList", x, y, w, h)
  local clip = Widgets.clip(ui, "BookClip", x + 2, y + 2, w - 4, h - 4)
  ui.hits[#ui.hits + 1] = {
    id = "book.grid",
    x = x,
    y = y,
    w = w,
    h = h
  }
  local view = Widgets.beginList(ui, "RecordGrid", clip, x + 2, y + 2, w - 4, h - 4)
  local scale = ui.layout.scale
  local originX, originY = view.x, view.y + (ui.layout.offsetY or 0) / scale
  
  local function snap(position, origin)
    return math.floor((origin + position) * scale + 0.5) / scale - origin
  end
  
  local side = 2 * math.max(1, math.floor(size * 1.125 * scale / 2 + 0.5)) / scale
  local badgeGap = math.floor(size * 0.16 * scale + 0.5) / scale
  local badgePitch = math.floor(size * 1.55 * scale + 0.5) / scale
  Widgets.gridRows(view, rows, function(n, band, slot)
    local first = (n - 1) * columns + 1
    local top, height = band.top, band.height
    for i = first, math.min(#lib.rows, first + columns - 1) do
      local row = lib.rows[i]
      local left = gap + (i - first) * (width + gap)
      local id = "book.row." .. (slot - 1) * columns + i - first + 1
      local action = "book.row." .. i
      local selected = lib.selected == row.id
      ui:card(id, left, top, width, height, "button", selected)
      ui:pointerFocus(action, left, top, width, height, id)
      local px = left + 0.45 * size + 2
      local labelY = top + (height - heights[i] - 1.22 * size) / 2
      local orbY = labelY + heights[i] + 0.22 * size
      local shade = selected and U.Color(1, 0.878, 0.64, 1) or row.ready and U.Color(0.878, 0.929, 0.757, 1) or nil
      ui:label(id .. "Label", labels[i], px, labelY, nameWidth(row), heights[i], size, false, shade, "button")
      local graphic = ui.nodes[id .. "Label"].graphic
      graphic.lineSpacing = Widgets.leading(ui, graphic.font, 1.16)
      graphic.verticalOverflow = U.VerticalWrapMode.Overflow
      local edge = snap(px + cellW, originX)
      local center = edge - side / 2
      local right = left + width - 2 - 0.38 * size
      if row.weak or row.boosted or row.recovery > 0 then
        ui:menuIcon(id .. "Recommend", "RECOMMEND", snap(center - badgeSize * 8.5 / 16, originX), top + 2 + 0.32 * size, badgeSize)
        center = center - badgePitch
        right = right - badgePitch
      end
      if row.heals then
        local unit = math.max(1, math.floor(0.34 * size + 0.5))
        local x, y = snap(center - unit * 1.5, originX), top + 2 + 0.49 * size
        local green = U.Color(0.396078431372549, 0.9607843137254902, 0.6039215686274509, 1)
        ui:box(id .. "HealH", x, y + unit, unit * 3, unit, green)
        ui:box(id .. "HealV", x + unit, y, unit, unit * 3, green)
        right = right - 1.2 * size
      end
      if row.boosted then
        local u = size * 1.05 / 9
        local x, y = right - 1.15 * size, top + 2 + 0.47 * size
        for k = 0, 1 do
          local color = k == 0 and U.Color(1, 0.6862745098039216, 0.32941176470588235, 1) or U.Color(1, 0.3803921568627451, 0.25882352941176473, 1)
          for j = -2, 2 do
            local dx = 4 + 2 * j + (0 < j and -1 or 0)
            ui:box(id .. "Boost" .. k .. "_" .. j, x + dx * u, y + (4 * k + math.abs(j)) * u, (j == 0 and 1 or 2) * u, 3 * u, color)
          end
        end
      end
      local y = snap(orbY + (0.96 * size - side) / 2, originY)
      if row.protection then
        ui:menuIcon(id .. "Guard", "BOOK_GUARD", edge - side, y, side)
        edge = edge - (row.offense and badgePitch or side + badgeGap)
      end
      if row.offense then
        ui:menuIcon(id .. "Offense", "BOOK_OFFENSE", edge - side, y, side)
        edge = edge - side - badgeGap
      end
      sequence(ui, id, row.book, px, orbY, math.floor(size * 0.96), edge - px)
      ui.hits[#ui.hits + 1] = {
        id = action,
        x = left,
        y = top,
        w = width,
        h = height
      }
    end
  end)
  Widgets.endList(view, lib.gridOffset, lib.gridMax)
  view.rail = Widgets.scrollbar(ui, "BookScroll", x + w - 11, y + 3, h - 6, lib.gridOffset, lib.gridMax)
end

local function spellCopy(ui, text, width, size, prefix)
  return Widgets.orbBlock(ui, prefix or "Book", text, 0, 0, width, size, 1.4, nil, true)
end

local function filterTabs(ui, session, x, y, w, h, gap)
  local U = CS.UnityEngine
  local lib = session.library
  local size = Widgets.popup(ui).popupActionSize
  local filters = {
    "all",
    "ready",
    table.unpack(session.data.catalog.rules.elements)
  }
  filters[#filters + 1] = "any"
  local keys = {
    all = "bookAll",
    ready = "bookUsable",
    any = "bookAny"
  }
  local clip = Widgets.clip(ui, "BookTabClip", x, y, w, h)
  local tabs, total = {}, gap * (#filters - 1)
  for _, key in ipairs(filters) do
    local id = "book.filter." .. key
    local label = keys[key] and ui:text(keys[key]) or session.data.config.names.elements[key]
    ui:label(id .. "Label", label, 0, 0, w, h, size, true, nil, "button")
    local advance = ui.nodes[id .. "Label"].graphic.preferredWidth
    if not advance or advance <= 0 then
      local em = (session.data.languageId == "ja-JP" or session.data.languageId == "zh-TW") and 1 or 0.92
      advance = 0
      for _, cp in utf8.codes(label) do
        advance = advance + size * (cp < 128 and 0.54 or em)
      end
    end
    local icon = not keys[key] and math.min(1.05 * size, h) or 0
    local content = advance + (0 < icon and icon + 0.15 * size or 0)
    local width = math.max(h, content + 1.1 * size + 4)
    total = total + width
    tabs[#tabs + 1] = {
      id = id,
      key = key,
      label = label,
      width = width,
      advance = advance,
      content = content,
      icon = icon
    }
  end
  if w < total then
    local spare = 0
    for _, tab in ipairs(tabs) do
      tab.spare = math.max(0, tab.width - math.max(h, tab.content + 0.48 * size + 4))
      spare = spare + tab.spare
    end
    if 0 < spare then
      local used = math.min(total - w, spare)
      for _, tab in ipairs(tabs) do
        tab.width = tab.width - used * tab.spare / spare
      end
      total = total - used
    end
  end
  lib.tabsMax = math.max(0, total - w)
  lib.tabsOffset = math.min(lib.tabsOffset or 0, lib.tabsMax)
  local bx, extra = 0, math.max(0, w - total) / #tabs
  ui.hits[#ui.hits + 1] = {
    id = "book.tabs",
    x = x,
    y = y,
    w = w,
    h = h
  }
  local strip = Widgets.beginList(ui, "BookTabs", clip, x, y, w, h, true)
  for _, tab in ipairs(tabs) do
    local bw = tab.width + extra
    ui:button(tab.id, tab.label, bx, 0, bw, h, size, lib.filter == tab.key)
    if 0 < tab.icon then
      local start = bx + (bw - tab.content) / 2
      local labelRect = ui.nodes[tab.id .. "Label"].rect
      labelRect.anchoredPosition = U.Vector2(start - 1, 0)
      labelRect.sizeDelta = U.Vector2(tab.advance + 2, h)
      ui:orbIcon(tab.id .. "Icon", "orb-" .. tab.key, start + tab.advance + 0.15 * size, (h - tab.icon) / 2, tab.icon)
    end
    bx = bx + bw + gap
  end
  Widgets.endList(strip, lib.tabsOffset, lib.tabsMax)
end

function Book.scrollFilters(session, delta)
  local lib = session.library
  if not lib or lib.zoom then
    return
  end
  local nextOffset = math.min(lib.tabsMax, math.max(0, lib.tabsOffset + delta))
  if nextOffset ~= lib.tabsOffset then
    lib.tabsOffset = nextOffset
    Widgets.scrollList(session, "BookTabs", nextOffset)
  end
end

function Book.filterStrip(session, id)
  return session.menu == "spellbook" and id and (id == "book.tabs" or id:match("^book%.filter%."))
end

local function previewFrame(ui, session, id, x, y, w, h)
  ui:box("SpellPreviewBorder", x, y, w, h, U.Color(0.369, 0.255, 0.306, 1))
  ui:box("SpellPreviewBackdrop", x + 2, y + 2, w - 4, h - 4, U.Color(0.086, 0.063, 0.098, 1))
  Preview.draw(ui, session, id, x + 2, y + 2, w - 4, h - 4)
end

local function drawPreview(ui, session, view)
  local l, opt, row = ui.layout, Widgets.popup(ui), view.detail
  local gap, pad = math.max(12, 6 / l.scale), math.max(22, 9 / l.scale) + 3
  local inset = math.max(16, 10 / l.scale)
  local close = math.max(48, 44 / l.scale)
  local titleH = math.max(close, 1.15 * opt.popupTitleSize)
  local size = opt.popupBodySize
  local stacked = ui.width <= 600 and ui.height > ui.width
  local w = math.min(1584, l.width - 2 * inset)
  local h = math.min(l.height - 2 * inset, math.max(744, 17 * size))
  if stacked then
    h = l.height - 2 * inset
  end
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  local inner = w - 2 * pad
  local left, top = x + pad, y + pad + titleH + gap
  local contentH = h - 2 * pad - titleH - 2 * gap - opt.footer
  ui:popupCard("SpellPanel", x, y, w, h, nil, "preview")
  ui:modalTitle("PreviewTitle", row.book.name, left, y + pad, inner, titleH, "book.back", close)
  local space = pad - 3
  local infoW = stacked and inner or (inner - space) * 0.38
  local infoH = stacked and contentH * 0.58 - space or contentH
  Widgets.listFrame(ui, "PreviewInfo", left, top, infoW, infoH)
  local bx, textW = left + pad, infoW - 2 * pad
  local ruleY = top + pad + size * 1.55
  sequence(ui, "PreviewFormula", row.book, bx, top + pad, math.floor(size * 1.12), textW)
  ui:box("PreviewRule", bx, ruleY, textW, 2, U.Color(0.455, 0.314, 0.365, 1))
  local copyY = ruleY + gap
  Records.textViewport(ui, view, "", bx, copyY, textW, math.max(1, top + infoH - pad - copyY), function()
    return spellCopy(ui, Book.description(session, row.book), textW, size, "Preview")
  end)
  local sw = stacked and inner or inner - infoW - space
  local sh = stacked and contentH - infoH - space or contentH
  local pw = math.min(sw, sh * 2.25)
  local ph = pw / 2.25
  previewFrame(ui, session, row.id, left + inner - (sw + pw) / 2, top + contentH - (sh + ph) / 2, pw, ph)
  Widgets.footer(ui, "book.return", ui:text("back"), x + w - pad, y + h - pad - opt.footer, inner, opt)
end

function Book.draw(ui, session)
  local lib, l = session.library, ui.layout
  if lib.zoom then
    return drawPreview(ui, session, lib.zoom)
  end
  local opt = Widgets.popup(ui)
  local gap = math.max(12, 6 / l.scale)
  local pad = math.max(20, 8 / l.scale) + 3
  local inset = math.max(16, 10 / l.scale)
  local w, h = math.min(1872, l.width - 2 * inset), math.min(988, l.height - 2 * inset)
  if ui.height <= 540 or ui.width <= 600 and ui.height > ui.width then
    w, h = l.width - 2 * inset, l.height - 2 * inset
  end
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  ui:popupCard("SpellPanel", x, y, w, h)
  local left, inner = x + pad, w - 2 * pad
  local titleH = opt.tap
  ui:modalTitle("SpellTitle", ui:text(session.battle and "battleSpellbook" or "spellbook"), left, y + pad, inner, titleH, "book.back", titleH)
  local by = y + pad + titleH + gap
  filterTabs(ui, session, left, by, inner, titleH, gap)
  local top, bottom = by + titleH + gap, y + h - pad
  if not lib.detail then
    Preview.release(ui)
    local key = #session.world.state.learned == 0 and "noBooks" or lib.filter == "ready" and "bookNoneReady" or "bookFilterEmpty"
    Widgets.listFrame(ui, "BookList", left, top, inner, bottom - top)
    Widgets.block(ui, "BookEmpty", ui:text(key), left + opt.popupBodySize, top + gap + opt.popupBodySize, inner - 2 * opt.popupBodySize, opt.popupBodySize, 1.35, nil, true)
    return
  end
  local stacked = ui.width <= 600 and ui.height > ui.width
  local short = ui.height <= 540 and not stacked
  local detailWidth = math.max(inner * 0.47, math.min(748, inner * 0.54))
  local listWidth = short and (inner - gap) * 0.46 or inner - gap - detailWidth
  local listHeight = bottom - top
  if stacked then
    listWidth, listHeight = inner, (listHeight - gap) / 3
  end
  spellGrid(ui, lib, left, top, listWidth, listHeight)
  local dx, dw = left + listWidth + gap, inner - listWidth - gap
  if stacked then
    dx, dw, top = left, inner, top + listHeight + gap
  end
  Widgets.listFrame(ui, "BookDetail", dx, top, dw, bottom - top)
  local row, recipe = lib.detail, lib.detail.book
  dx, dw = dx + 22, dw - 44
  local art = ui.bank:lookup("image", recipe.category == "holyBooks" and "loot-holyBook" or "loot-grimoire")
  local side = math.floor(1.8 * opt.popupBodySize)
  local count = #(recipe.sequence or {})
  local lang = ui.data.languageId
  local compact = lang == "en-US" or lang == "ja-JP" or lang == "ko-KR"
  local titleSize = math.min(opt.popupTitleSize, dw * (compact and 0.045 or 0.0525))
  local orbSize = math.floor(1.35 * math.min(opt.popupMetaSize, dw * (compact and 0.03 or 0.0355)))
  local seqW = 0 < count and (count * 1.6 - 0.6) * orbSize or 0
  local category = ui:text(recipe.category)
  local categoryW = math.ceil(Widgets.measure(ui, category, opt.popupMetaSize)) + 2
  local categoryX = dx + side + gap
  local titleX = categoryX + categoryW + gap
  local titleW = dx + dw - titleX - (0 < count and seqW + gap or 0)
  local headerY = top + opt.pad + 2
  local titleH = Widgets.block(ui, "BookName", recipe.name, titleX, headerY, titleW, titleSize, 1.18, U.Color(1, 0.8862745098039215, 0.6980392156862745, 1))
  local mid = headerY + math.max(side, titleH) * 0.5
  ui.nodes.BookName.rect.anchoredPosition = U.Vector2(titleX, -(mid - titleH * 0.5))
  if art then
    ui:frame("BookCover", art, 0, 0, art.w, art.h, dx, mid - side * 0.5, side, side)
  end
  ui:label("BookSequence", category, categoryX, mid - side * 0.5, categoryW, side, opt.popupMetaSize, false, U.Color(0.8352941176470589, 0.6901960784313725, 0.7411764705882353, 1))
  if 0 < count then
    sequence(ui, "BookRecipe", recipe, dx + dw - seqW, mid - orbSize * 0.5, orbSize, seqW)
  end
  local ruleY = headerY + math.max(side, titleH) + gap
  ui:box("BookHeadingRule", dx, ruleY, dw, 2, U.Color(0.4549019607843137, 0.3137254901960784, 0.36470588235294116, 1))
  local copyY = ruleY + 2 + gap
  local actionY = bottom - gap - opt.tap
  local previewBottom = actionY - gap - 2 - opt.pad
  local available = previewBottom - copyY
  local copyW = short and (dw - gap) / 2.05 or dw
  local limit = short and available or math.min(math.ceil(7.0 * opt.popupBodySize) + 2, available - gap - (previewBottom - headerY) * 0.26)
  local copyH = Records.textViewport(ui, lib, "", dx, copyY, copyW, limit, function()
    return spellCopy(ui, Book.description(session, recipe), copyW, opt.popupBodySize)
  end, not short)
  local stageW = short and dw - gap - copyW or dw
  local stageH = short and available or available - copyH - gap
  local previewWidth = math.min(stageW, stageH * 2.25)
  local previewHeight = previewWidth / 2.25
  local previewX = dx + dw - (stageW + previewWidth) / 2
  local previewY = previewBottom - (stageH + previewHeight) / 2
  previewFrame(ui, session, row.id, previewX, previewY, previewWidth, previewHeight)
  ui.hits[#ui.hits + 1] = {
    id = "book.preview",
    x = previewX,
    y = previewY,
    w = previewWidth,
    h = previewHeight
  }
  ui:box("BookActionRule", dx - 20, actionY - gap - 2, dw + 40, 2, CS.UnityEngine.Color(0.44, 0.26, 0.33, 1))
  local status = row.reason
  if row.ready and not session.battle then
    status = status .. " \194\183 " .. ui:text("bookBattleOnly")
  end
  local useW = math.min(230, dw * 0.46)
  local statusW = dw - useW - gap
  if row.damage ~= nil then
    local text = ui:format("totalDamage", {
      total = row.damage
    })
    local width = math.min(statusW * 0.54, ui:textWidth(text, opt.popupBodySize) + 10)
    local size = math.min(opt.popupBodySize, math.floor((width - 4) / math.max(1, ui:textWidth(text, 1))))
    ui:label("BookDamage", text, dx + statusW - width, actionY, width, opt.tap, size, true, CS.UnityEngine.Color(1, 0.86, 0.57, 1))
    statusW = statusW - width - gap
  end
  local statusTint = row.ready and U.Color(0.804, 0.886, 0.659, 1) or U.Color(0.843, 0.73, 0.78, 1)
  local lines = math.max(1, math.floor(opt.tap / (1.18 * opt.popupMetaSize)))
  local statusSize = math.min(opt.popupMetaSize, math.floor(lines * statusW / math.max(1, ui:textWidth(status, 1))))
  ui:label("BookStatus", status, dx, actionY, statusW, opt.tap, math.max(20, statusSize), false, statusTint)
  if session.battle and row.ready then
    ui:button("book.use", ui:text("bookUse"), dx + dw - useW, actionY, useW, opt.tap, opt.popupActionSize)
  else
    ui:card("BookLocked", dx + dw - useW, actionY, useW, opt.tap, "button", false, true)
    ui:label("BookUseUnavailable", ui:text("bookUse"), dx + dw - useW, actionY, useW, opt.tap, opt.popupActionSize, true, CS.UnityEngine.Color(0.7, 0.62, 0.65, 1), "button")
  end
end

function Book.roadAction(session, id)
  local list = session.choices
  local state = list.road
  if state.zoom then
    if id == "book.back" or id == "book.return" then
      Preview.release(session.screen)
      state.zoom = nil
      session:render()
    end
    return
  end
  local n = tonumber(id:match("^choice(%d+)$"))
  if n == #list then
    return id
  end
  if n and list[n] then
    state.selected = n
  elseif state.selected and id == "road.preview" then
    local recipe = list[state.selected].recipe
    state.zoom = {
      detail = {
        book = recipe,
        id = recipe.id
      }
    }
  elseif state.selected and id == "road.take" then
    return "choice" .. state.selected
  else
    return
  end
  session:render()
end

function Book.drawRoad(ui, session)
  local list, l = session.choices, ui.layout
  local state, opt = list.road, Widgets.popup(ui)
  ui:box("RoadShade", 0, 0, l.width, l.height, U.Color(0, 0, 0, 0.73))
  if state.zoom then
    return drawPreview(ui, session, state.zoom)
  end
  local gap, pad, size = opt.gap, opt.pad, opt.popupBodySize
  local w, h = math.min(l.width - 2 * gap, math.max(opt.modalWidth, 40 * size)), math.min(l.height - 2 * gap, 20 * size)
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  local inner, left = w - 2 * pad, x + pad
  local titleH = math.max(opt.menuTouch, opt.popupTitleSize * 1.3)
  local top, footer = y + pad + titleH + gap, y + h - pad - opt.footer
  ui:popupCard("RoadPanel", x, y, w, h)
  ui:modalTitle("RoadTitle", ui:text("chooseRoadSpell"), left, y + pad, inner, titleH, "choice" .. #list, opt.menuTouch)
  local slots = {}
  for i = 1, #list - 1 do
    slots[i] = list[i]
  end
  local bottom = footer - gap
  local height = bottom - top
  Widgets.tracks(left, inner, gap, slots, function(row, cx, cw, i)
    local id, r = "Road" .. i, row.recipe
    local chosen = state.selected == i
    ui:card(id, cx, top, cw, height, "choiceCard", chosen)
    if not row.disabled then
      ui:pointerFocus("choice" .. i, cx, top, cw, height, id)
    end
    ui.hits[#ui.hits + 1] = {
      id = "choice" .. i,
      x = cx,
      y = top,
      w = cw,
      h = height
    }
    local inset = math.min(pad, cw * 0.05)
    local width, bx, by = cw - inset * 2, cx + inset, top + inset
    local side = math.min(width * 0.28, size * 3.1, height * 0.32)
    local art = ui.bank:lookup("image", r.category == "holyBooks" and "loot-holyBook" or "loot-grimoire")
    Widgets.listFrame(ui, id .. "Cover", bx, by, side, side)
    local page = chosen and ui.bank:lookup("sheet", "event-studyBurn")
    if page then
      local cell = page.w / 8
      ui:frame(id .. "OpenBook", page, 6 * cell + cell / 2 - 24, cell / 2 - 52 - 25, 48, 48, bx, by, side, side)
    elseif art then
      ui:frame(id .. "Book", art, 0, 0, art.w, art.h, bx + 4, by + 4, side - 8, side - 8)
    end
    local nameX, nameW = bx + side + gap, width - side - gap
    local font = math.min(size, math.max(opt.popupMetaSize * 0.85, size * nameW / math.max(1, Widgets.measure(ui, r.name, size))))
    ui:label(id .. "Title", r.name, nameX, by, nameW, side * 0.62, font, false, U.Color(1, 0.85, 0.6, 1))
    sequence(ui, id, r, nameX, by + side * 0.64, math.min(side * 0.32, opt.popupMetaSize), nameW)
    local copyY = by + side + gap
    local body = math.floor(size * 0.84)
    local line = body * 1.4
    local copyH = math.floor((bottom - inset - copyY) / line) * line
    if 0 < copyH then
      Widgets.viewport(ui, id .. "Copy", bx, copyY, width, copyH, function()
        return spellCopy(ui, rules(session).card(r, session.data.config), width, body, id)
      end)
    end
  end)
  local right = left + inner
  for _, action in ipairs({
    {
      "road.take",
      "confirmRoadSpell"
    },
    {
      "road.preview",
      "previewRoadSpell"
    }
  }) do
    local id, label = action[1], ui:text(action[2])
    local cap = (inner - gap) / 2
    local width = math.min(cap, math.max(230, Widgets.measure(ui, label, opt.popupActionSize, "button") + 36))
    if state.selected then
      Widgets.footer(ui, id, label, right, footer, cap, opt)
    else
      ui:card(id, right - width, footer, width, opt.footer, "button", false, true)
      ui:label(id .. "Label", label, right - width, footer, width, opt.footer, opt.popupActionSize, true, U.Color(0.55, 0.49, 0.52, 1), "button")
    end
    right = right - width - gap
  end
end

return Book
