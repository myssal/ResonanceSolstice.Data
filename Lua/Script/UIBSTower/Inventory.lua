local Data = require("BSTower/Data")
local Gear = require("UIBSTower/GearCatalog")
local Widgets = require("UIBSTower/Widgets")
local U = CS.UnityEngine
local Norden = require("UIBSTower/Norden")
local Bag = {}
local stock = {
  tonic = "tonics",
  largeTonic = "largeTonics",
  starOrbBox = "starOrbBoxes",
  wine = "wines",
  goldenMead = "goldenMead",
  rabbitWatch = "watches",
  mysteryMeat = "mysteryMeats",
  outsiderSoul = "outsiderSouls"
}
local permanent = {
  wine = true,
  goldenMead = true,
  rabbitWatch = true
}
local fieldOrder = {
  "tonic",
  "largeTonic",
  "starOrbBox",
  "wine",
  "goldenMead",
  "rabbitWatch",
  "mysteryMeat",
  "outsiderSoul"
}
local battleOrder = {
  "wine",
  "goldenMead",
  "tonic",
  "largeTonic",
  "starOrbBox",
  "rabbitWatch"
}
local useSounds = {
  tonic = "fxItemSip",
  largeTonic = "fxItemSip",
  mysteryMeat = "fxItemBite",
  wine = "fxCellarDrink",
  goldenMead = "fxCellarDrink",
  rabbitWatch = "fxItemRewind",
  starOrbBox = "pickupCase0"
}

function Bag.playUse(session, id)
  local cue = useSounds[id]
  if cue then
    session.sound:ui(cue)
  end
end

local keys = {
  {
    "gold",
    "keyGold",
    "brassKey"
  },
  {
    "blood",
    "keyBlood",
    "keyBlood"
  },
  {
    "blue",
    "keyBlue",
    "keyBlue"
  }
}

local function join(parts)
  local result = {}
  for _, part in ipairs(parts) do
    if part ~= "" then
      result[#result + 1] = part
    end
  end
  return table.concat(result, "\n")
end

local function localDescription(session, id, values)
  local entry = session.data.config.objectText[id]
  if not entry or not entry.description then
    return ""
  end
  local text = session.screen:named(entry.description)
  text = text:gsub("{([%w_]+)}", function(k)
    return values and values[k] ~= nil and tostring(values[k]) or nil
  end)
  return Gear.tidy(text)
end

local function itemIcon(ui, id, row, x, y, size, attach)
  local gear = row.equipment
  if ui.data.config.loot.sprites[row.art] or gear and gear.fxEnabled == false then
    return false
  end
  if Norden.item(ui, id, row.art, x, y, size, attach) then
    return true
  end
  local sheet = ui.bank:lookup("sheet", "cut-" .. row.art)
  if not sheet then
    return false
  end
  local w, h = sheet.w / 8, sheet.h / 6
  local scale = math.min(size / w, size / h)
  local cycle = gear and (gear.fxCycleMs or ui.data.catalog.fieldDefaults.gearFxCycleMs) or 2800
  ui:flipbook(id, sheet, 8, 6, cycle, x + (size - w * scale) / 2, y + (size - h * scale) / 2, w * scale, h * scale)
  for page = 1, #sheet.pages do
    attach(id .. "Page" .. page)
  end
  return true
end

local function gearRows(session, tab, add, rarity)
  local s, ui = session.world.state, session.screen
  local byId = {}
  for _, gear in ipairs(session.data.config.loot.gear) do
    byId[gear.id] = gear
  end
  local worn = byId[s.equipped[tab]]
  local list = {}
  for order, id in ipairs(s.gearBag) do
    local g = byId[id]
    if g and g.slot == tab and g ~= worn and (not rarity or g.qualityStars == rarity) then
      list[#list + 1] = {g = g, order = order}
    end
  end
  if tab == "weapon" then
    table.sort(list, function(a, b)
      return a.g.qualityStars < b.g.qualityStars or a.g.qualityStars == b.g.qualityStars and a.order < b.order
    end)
  end
  local slotName = session.data.config.names.slots[tab]
  if worn and (not rarity or worn.qualityStars == rarity) then
    table.insert(list, 1, {g = worn})
  elseif not worn and not rarity then
    add({
      name = ui:format("gearCurrentSlot", {
        slot = slotName,
        item = ui:text("emptySlot")
      }),
      body = ui:text("unequipped"),
      art = ({
        weapon = "sword",
        armor = "shield",
        ring = "violet",
        head = "helmet"
      })[tab]
    })
  end
  local current = worn and Gear.detail(session, {gear = worn, inventory = true})
  for _, entry in ipairs(list) do
    local g = entry.g
    local detail = Gear.detail(session, {gear = g, inventory = true})
    local diff = ""
    if worn and worn ~= g then
      local changes = {}
      
      local function change(key, delta, unit)
        if delta == 0 then
          return
        end
        local sign = 0 < delta and "+" or "\226\136\146"
        if #changes == 0 and tab ~= "ring" then
          changes[1] = ui:format("gearSingleComparison", {
            stat = ui:text(key),
            value = sign .. math.abs(delta) .. unit
          })
        else
          changes[#changes + 1] = ui:format("statFormat", {
            stat = ui:text(key),
            sign = " " .. sign,
            value = math.abs(delta),
            unit = unit
          })
        end
      end
      
      change("atk", detail.attack - current.attack, "")
      change("def", detail.defense - current.defense, "")
      for _, key in ipairs(Gear.percentKeys) do
        local delta = key == "critChance" and Gear.critDelta(s, Bag.rules(session), g) or detail.percent[key] - current.percent[key]
        change(key, delta, "%")
      end
      diff = table.concat(changes, ui:text("changeSeparator"))
      if tab == "ring" and diff ~= "" then
        diff = ui:format("ringComparison", {changes = diff})
      end
    end
    add({
      name = g == worn and ui:format("gearCurrentSlot", {
        slot = slotName,
        item = g.name
      }) or g.name,
      rank = Gear.rank(ui, g.qualityStars) .. " " .. string.rep("\226\152\133", g.qualityStars or 0),
      art = g.illustration or g.art,
      equipment = g,
      body = join({
        detail.stats,
        detail.flavor,
        diff
      }),
      stats = detail.stats,
      flavor = detail.flavor,
      diff = diff,
      worn = g == worn,
      use = g == worn and "unequipAction" or "equipAction",
      id = g.id,
      drop = g.id == "dollShield"
    })
  end
  if #list == 0 then
    return rarity and ui:text("bestiaryNone") or ui:format("emptyEquipmentSlot", {value = slotName})
  end
end

function Bag.rules(session)
  if not session.bagTreasure then
    local rules = require("BSTower/CombatRules")(session.data)
    session.bagVitality = require("BSTower/CombatVitality")(session.data.config, rules)
    session.bagTreasure = require("BSTower/CombatTreasure")(session.data.config, rules, session.bagVitality)
    session.bagRules = rules
  end
  return session.bagTreasure, session.bagVitality, session.bagRules
end

function Bag.supplyDescription(session, item)
  local s, id = session.world.state, item.id
  local values = item
  if id == "tonic" or id == "largeTonic" then
    local treasure = Bag.rules(session)
    local percent = treasure.tonicHealPercent(s, id)
    values = {
      percent = math.tointeger(percent) or percent,
      value = treasure.tonicHealing(s, id)
    }
  elseif id == "starOrbBox" then
    values = {
      value = item.orbMin == item.orbMax and item.orbMin or item.orbMin .. "\239\189\158" .. item.orbMax
    }
  end
  return localDescription(session, "supply-" .. id, values)
end

local function supplyRows(session, showKeys, add)
  local s, ui, c = session.world.state, session.screen, session.combat
  local e = session:battleTarget()
  local items = {}
  for _, item in ipairs(session.data.config.loot.supplies) do
    items[item.id] = item
  end
  Bag.rules(session)
  for _, id in ipairs(e and battleOrder or fieldOrder) do
    local n = s[stock[id]] or 0
    if 0 < n then
      local item = items[id]
      local tonic = id == "tonic" or id == "largeTonic"
      local body = Bag.supplyDescription(session, item)
      if tonic and e then
        body = ui:format("tonicTurn", {value = body})
      end
      local reason, remaining
      if e then
        if id == "wine" or id == "rabbitWatch" then
          remaining = c.remainingUses(e, id)
        end
        if remaining == 0 then
          reason = ui:text("battleItemSpent")
        elseif remaining and c.owlDuel(e) and 0 < c.openingLeft(e) then
          reason = ui:text("owlActs")
        elseif id == "wine" and e.wineTurn then
          reason = ui:text("wineUsed")
        elseif id == "goldenMead" then
          local cost = c.meadCost(s)
          if type(e.meadActions) == "number" then
            reason = 0 < e.meadActions and ui:format("meadActive", {
              n = e.meadActions
            }) or ui:text("meadSpent")
          elseif cost >= s.hp then
            reason = ui:format("meadNeedHp", {hp = cost})
          elseif c.owlDuel(e) and 0 < c.openingLeft(e) then
            reason = ui:text("owlActs")
          end
        elseif tonic and s.hp >= session.bagVitality.limit(s) then
          reason = ui:text("fullHealth")
        elseif id == "starOrbBox" and #s.orbs >= s.orbCapacity then
          reason = ui:format("orbFull", {
            n = s.orbCapacity
          })
        elseif (tonic or id == "starOrbBox") and e.wineTurn then
          reason = ui:text("followupBusy")
        elseif id == "rabbitWatch" and not c.watchCanReset(e) then
          reason = ui:text("cooldownReady")
        end
      elseif tonic and s.hp >= session.world:maxHp() then
        reason = ui:text("fullHealth")
      end
      add({
        id = id,
        art = item.art or id,
        name = remaining and item.name .. ui:format("springUsesLeft", {remaining = remaining}) or permanent[id] and item.name or ui:format("itemQuantity", {
          item = item.name,
          count = n
        }),
        body = body,
        use = id ~= "outsiderSoul" and (e or tonic or id == "mysteryMeat") and "itemUse" or nil,
        reason = reason
      })
    end
  end
  if showKeys then
    local text = session.data.config.objectText
    if 0 < (s.candies or 0) then
      add({
        name = ui:format("itemQuantity", {
          item = text.candy.name,
          count = s.candies
        }),
        art = "candy",
        body = localDescription(session, "candy", {})
      })
    end
    if s.rabbitKey then
      add({
        name = text.rabbitKey.name,
        art = "rabbitKey",
        body = localDescription(session, "rabbitKey", {
          chest = text.rabbitChest.name
        })
      })
    end
    for _, key in ipairs(keys) do
      add({
        art = key[3],
        name = ui:format("itemQuantity", {
          item = ui:text(key[2]),
          count = s.keys[key[1]]
        }),
        body = localDescription(session, key[2])
      })
    end
  end
end

function Bag.open(session, tab, showKeys, offset, rarity)
  local s = session.world and session.world.state
  if not s or session.opening or session.status or session.choices or session.movement or session.confirm or session.playback or session.encounter or session.door or session.storyBeat or session.clueReading or session.fifthCut or s.dead or session.battle and tab ~= "supplies" then
    return
  end
  local rows = {}
  
  local function add(row)
    rows[#rows + 1] = row
  end
  
  local empty
  if tab == "supplies" then
    supplyRows(session, showKeys or not session.battle, add)
  else
    empty = gearRows(session, tab, add, rarity)
  end
  session.menu = "inventory"
  session.inventory = {
    tab = tab,
    rarity = rarity,
    keys = showKeys,
    rows = rows,
    empty = empty,
    offset = offset or 0
  }
  session:render()
end

function Bag.scroll(session, delta)
  local bag = session.inventory
  if not bag or not bag.maxOffset then
    return
  end
  local next = math.max(0, math.min(bag.maxOffset, bag.offset + delta))
  if next ~= bag.offset then
    bag.offset = next
    Widgets.scrollList(session, "BagList", next)
  end
end

function Bag.act(session, id)
  if not id or not id:match("^inv%.") then
    return false
  end
  local action = id:sub(5)
  if action == "bag" and session.battle then
    return true
  end
  if action == "bag" or action == "battle" then
    Bag.open(session, "supplies", action == "bag")
    return true
  end
  if session.menu ~= "inventory" then
    return true
  end
  local bag = session.inventory
  local tab = action:match("^tab%.(%a+)$")
  if tab then
    Bag.open(session, tab, true)
    return true
  end
  local rank = tonumber(action:match("^rank([0-5])$"))
  if rank then
    if bag.tab ~= "supplies" and rank ~= (bag.rarity or 0) then
      Bag.open(session, bag.tab, bag.keys, 0, 0 < rank and rank or nil)
    end
    return true
  end
  if action == "close" or action == "leave" then
    session:stopInput()
    session.menu, session.inventory = nil, nil
    session:render()
    return true
  end
  local n = tonumber(action:match("^use%.(%d+)$") or action:match("^drop%.(%d+)$"))
  local row = n and bag.rows[n]
  if not (row and row.use) or row.reason then
    return true
  end
  local s = session.world.state
  local drop = action:match("^drop%.") ~= nil
  if drop and not row.drop then
    return true
  end
  if drop then
    local spot, reason = require("BSTower/WorldSites").dollDropSpot(session.world)
    if not spot then
      row.dropReason = reason
      session:render()
      return true
    end
  end
  if session.battle and (row.id == "tonic" or row.id == "largeTonic" or row.id == "starOrbBox") then
    session.menu, session.inventory = nil, nil
    session:turn(row.id)
    return true
  end
  local operation
  if bag.tab == "supplies" or drop then
    operation = {
      kind = "useItem",
      id = row.id,
      p = session.battle and session.battle.p or s.pos
    }
  else
    operation = {
      kind = "equip",
      slot = bag.tab,
      id = row.use == "unequipAction" and "" or row.id
    }
  end
  local tonic = row.id == "tonic" or row.id == "largeTonic"
  local healFrom = not session.battle and tonic and s.hp or nil
  session:checkpoint(operation, function()
    if bag.tab == "supplies" then
      Bag.playUse(session, row.id)
    end
    if row.id == "mysteryMeat" then
      session:load({
        floor = s.floor,
        maxHpBefore = s.maxHp
      })
      return
    end
    if not session.battle then
      if tonic then
        session.sound:pickup("CrimsonHeal", 1, session.data.config.interface.interaction.pickupVolume)
      else
        session.sound:play("confirm")
      end
    end
    local resume = {
      floor = s.floor,
      p = s.pos,
      healFrom = healFrom,
      drinkFx = tonic and "flaskDrink" or nil
    }
    if not session.battle and not drop then
      resume.bag = bag.tab
      resume.bagKeys = bag.keys
      resume.bagOffset = bag.tab == "supplies" and bag.offset or 0
      resume.bagRarity = bag.rarity
    end
    if drop then
      resume.dollBoard = session.world:floor().grid
    end
    session:load(resume)
  end)
  return true
end

local function drawIcon(ui, id, row, x, y, size, attach)
  if not row.art or itemIcon(ui, id, row, x, y, size, attach) then
    return
  end
  local entry = ui.bank:lookup("image", "loot-" .. row.art) or ui.bank:lookup("image", row.art)
  if not entry then
    return
  end
  local scale = math.min(size / entry.w, size / entry.h)
  ui:frame(id, entry, 0, 0, entry.w, entry.h, x + (size - entry.w * scale) / 2, y + (size - entry.h * scale) / 2, entry.w * scale, entry.h * scale)
  for page = 1, #entry.pages do
    local node = id .. "Page" .. page
    if ui.nodes[node] then
      attach(node)
    end
  end
end

Bag.drawIcon = drawIcon

local function battleList(ui, session)
  local b, l, opt = session.inventory, ui.layout, Widgets.popup(ui)
  local body, meta = opt.popupBodySize, opt.popupMetaSize
  local gap, pad = math.max(12, 7 / l.scale), math.max(26, 9 / l.scale) + 3
  local w = math.min(l.width - 2 * math.max(20, 10 / l.scale), math.max(30 * body, 540 / l.scale))
  local vw = w - 2 * pad - 28
  local icon, margin = 2.25 * body, 0.65 * body + 2
  local tx = margin + icon + 0.65 * body
  
  local function textHeight(id, text, width, size, leading)
    return Widgets.block(ui, id, text, 0, 0, width, size, leading)
  end
  
  local rows, total = {}, 0
  for i, row in ipairs(b.rows) do
    local key = "BattleSupply" .. i
    local status = not row.reason and row.use and ui:text(row.use)
    local sw = status and math.min(0.32 * vw, ui:textWidth(status, meta) + meta) or 0
    local width = vw - tx - margin - (status and sw + 0.65 * body or 0)
    local titleH = textHeight(key .. "Name", row.name, width, body, 1.2)
    local description = Widgets.wrapCaption(ui, row.body, meta, width)
    local descH = textHeight(key .. "Body", description, width, meta, 1.42)
    local statusH = status and textHeight(key .. "Status", status, sw - 0.5 * meta, meta, 1.28) + meta * 0.6 or 0
    local height = math.max(icon, titleH + 0.18 * body + descH, statusH) + 1.1 * body + 4
    rows[i] = {
      key = key,
      width = width,
      titleH = titleH,
      descH = descH,
      height = height,
      status = status,
      sw = sw,
      sh = statusH,
      description = description
    }
    total = total + height + (1 < i and gap or 0)
  end
  if #rows == 0 then
    total = body * 1.6
  end
  local header, footer = opt.tap, opt.footer
  local fixed = 2 * pad + header + footer + 2 * gap + 4
  local vh = math.min(total, math.max(1, l.height - 2 * math.max(20, 10 / l.scale) - fixed))
  local h = fixed + vh
  b.maxOffset = math.max(0, total - vh)
  b.offset = math.min(b.offset, b.maxOffset)
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  local left, top = x + pad + 2, y + pad + header + gap + 2
  ui:popupCard("InventoryPanel", x, y, w, h)
  ui:modalTitle("InventoryTitle", ui:text("itemCommand"), x + pad, y + pad, w - 2 * pad, header, "inv.close", header)
  Widgets.footer(ui, "inv.leave", ui:text("leave"), x + w - pad, y + h - pad - footer, w - 2 * pad, opt)
  local viewport = Widgets.clip(ui, "InventoryClip", left, top, vw, vh, true)
  ui.hits[#ui.hits + 1] = {
    id = "inv.scroll",
    x = left,
    y = top,
    w = vw,
    h = vh
  }
  local view = Widgets.beginList(ui, "BagList", viewport, left, top, vw, vh)
  local py = 0
  
  local function attach(id)
    ui.nodes[id].rect:SetParent(view.body, false)
  end
  
  if #rows == 0 then
    ui:label("BattleEmpty", ui:text("noSupplies"), 0, 0, vw, vh, math.floor(body + 0.5))
  end
  for i, r in ipairs(rows) do
    local row, key = b.rows[i], r.key
    ui:card(key, 0, py, vw, r.height, "button", false, row.reason ~= nil)
    if not row.reason then
      ui:pointerFocus("inv.use." .. i, 0, py, vw, r.height, key)
    end
    local textY = py + (r.height - r.titleH - r.descH - 0.18 * body) / 2
    local color = row.reason and U.Color(0.72, 0.65, 0.69, 1) or U.Color(0.89, 0.82, 0.85, 1)
    ui:label(key .. "Name", row.name, tx, textY, r.width, r.titleH, math.floor(body + 0.5), false, row.reason and color or U.Color(0.77, 0.48, 0.32, 1))
    Widgets.block(ui, key .. "Body", r.description, tx, textY + r.titleH + 0.18 * body, r.width, meta, 1.42, color)
    local mid = py + r.height / 2
    ui:box(key .. "TileFrame", margin, mid - icon / 2, icon, icon, U.Color(0.47, 0.33, 0.39, 1))
    ui:box(key .. "Tile", margin + 1, mid - icon / 2 + 1, icon - 2, icon - 2, U.Color(0.11, 0.06, 0.1, 1))
    local inset = 0.18 * body + 1
    drawIcon(ui, key .. "Art", row, margin + inset, mid - icon / 2 + inset, icon - 2 * inset, attach)
    if r.status then
      local sx, sy = vw - margin - r.sw, mid - r.sh / 2
      ui:box(key .. "BadgeEdge", sx, sy, r.sw, r.sh, row.reason and U.Color(0.376, 0.267, 0.337, 1) or U.Color(0.655, 0.47, 0.475, 1))
      ui:box(key .. "Badge", sx + 1, sy + 1, r.sw - 2, r.sh - 2, row.reason and U.Color(0.157, 0.102, 0.141, 1) or U.Color(0.314, 0.188, 0.267, 1))
      ui:label(key .. "Status", r.status, sx + 0.25 * meta, sy, r.sw - 0.5 * meta, r.sh, math.floor(meta + 0.5), true, color)
    end
    if row.use and not row.reason then
      ui.hits[#ui.hits + 1] = {
        id = "inv.use." .. i,
        x = 0,
        y = py,
        w = vw,
        h = r.height
      }
    end
    py = py + r.height + gap
  end
  Widgets.endList(view, b.offset, b.maxOffset)
  view.rail = Widgets.scrollbar(ui, "BattleSupply", left + vw + 3, top, vh, b.offset, b.maxOffset)
end

function Bag.draw(ui, session)
  local b, l = session.inventory, ui.layout
  if session.battle then
    return battleList(ui, session)
  end
  local opt = Widgets.popup(ui)
  local inset = math.max(20, 10 / l.scale)
  local w, h = math.min(l.width - 2 * inset, l.normalSize + 2), math.min(l.height - 2 * inset, l.normalSize + 2)
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  local pad, gap = math.max(22, math.min(38, l.normalSize * 0.03)) + 3, opt.gap
  local gutter = 14
  local body, meta, button, tap = opt.popupBodySize, opt.popupMetaSize, opt.popupActionSize, opt.tap
  local left, top, inner = x + pad, y + pad, w - 2 * pad
  ui:popupCard("InventoryPanel", x, y, w, h)
  ui:modalTitle("InventoryTitle", ui:text("equipment"), left, top, inner, tap, "inv.close", tap)
  top = top + tap + gap
  local tabs = {
    "weapon",
    "armor",
    "head",
    "ring",
    "supplies"
  }
  local widths, labels, total = {}, {}, 0
  local available = inner - gutter - (#tabs - 1) * gap
  for i, key in ipairs(tabs) do
    labels[i] = key == "supplies" and ui:text("shopItems") or session.data.config.names.slots[key]
    widths[i] = math.max(tap, ui:textWidth(labels[i], button) + 1.1 * button + 4)
    total = total + widths[i]
  end
  local px = left
  for i, key in ipairs(tabs) do
    local width = available < total and widths[i] * available / total or widths[i] + (available - total) / #tabs
    local size = math.floor(math.min(button, (width - 14) / math.max(1, ui:textWidth(labels[i], 1))))
    ui:button("inv.tab." .. key, labels[i], px, top, width, tap, size, key == b.tab, session, "tab")
    if key == b.tab then
      ui:box("InvTabUnderline", px + 3, top + tap - 6, width - 6, 4, U.Color(0.9, 0.745, 0.505, 1))
    end
    px = px + width + gap
  end
  top = top + tap + gap
  if b.tab ~= "supplies" then
    top = top + Gear.rankTabs(ui, session, "inv.rank", b.rarity, left, top, inner - gutter, opt, true) + gap
  end
  local vw, vh = inner - 2 * gutter, y + h - pad - top - gutter
  local viewport = Widgets.clip(ui, "InventoryClip", left, top, vw, vh, true)
  ui.hits[#ui.hits + 1] = {
    id = "inv.scroll",
    x = left,
    y = top,
    w = vw,
    h = vh
  }
  local view = Widgets.beginList(ui, "BagList", viewport, left, top, vw, vh)
  
  local function attach(id)
    ui.nodes[id].rect:SetParent(view.body, false)
  end
  
  local function action(id, label, ax, ay, width, enabled)
    local size = math.floor(math.min(button, (width - 16) / math.max(1, ui:textWidth(label, 1))))
    if enabled then
      ui:button(id, label, ax, ay, width, tap, size)
    else
      ui:card(id, ax, ay, width, tap, "button", false, true)
      ui:label(id .. "Disabled", label, ax + 6, ay, width - 12, tap, size, true, U.Color(0.72, 0.65, 0.69, 1), "button")
    end
  end
  
  local offset = 0
  local supplies = b.tab == "supplies"
  local iconSide = (supplies and 1.65 or 1.85) * body
  local gapX, gapY = (supplies and 0.65 or 0.55) * body, 0.25 * body
  if l.height * l.scale <= 540 then
    iconSide, gapX = 1.7 * body, 0.3 * body
  end
  local ink = U.Color(0.89, 0.82, 0.85, 1)
  for i, row in ipairs(b.rows) do
    local py = offset
    local prefix = "InventoryRow" .. i
    local edge = row.worn and U.Color(0.68, 0.52, 0.42, 1) or U.Color(0.43, 0.28, 0.35, 1)
    local bg = row.worn and U.Color(0.22, 0.13, 0.17, 1) or U.Color(0.16, 0.08, 0.125, 1)
    local inset = Widgets.insetFrame(ui, prefix, 0, py, vw, body, edge, bg)
    local margin, padY = inset + 0.6 * body, inset + 0.55 * body
    local use = row.use and ui:text(row.use)
    local drop = row.drop and ui:text("dropDoll")
    local bw = use and math.min(vw * 0.36, math.max(tap, math.max(ui:textWidth(use, button), drop and ui:textWidth(drop, button) or 0) + 1.6 * button + 4)) or 0
    local bh = drop and tap * 2 + gapY or use and tap or 0
    local icon = row.art and iconSide or 0
    local tx = margin + (row.art and icon + gapX or 0)
    local width = vw - margin - tx - (use and bw + gapX or 0)
    local ty = py + padY
    local nameTint = row.worn and U.Color(1, 0.875, 0.667, 1) or nil
    local content = Widgets.block(ui, prefix .. "Name", row.name, tx, ty, width, body, 1.2, nameTint)
    content = content + Widgets.block(ui, prefix .. "Rank", row.rank, tx, ty + content, width, meta, 1.35, U.Color(1, 0.84, 0.54, 1))
    if row.rank and row.rank:find("\226\152\133", 1, true) then
      ui.nodes[prefix .. "Rank"].graphic.font = ui.japaneseFont
    end
    local description = row.stats or row.body
    if supplies then
      description = Widgets.wrapCaption(ui, description, meta, width)
    end
    if description and description ~= "" then
      content = content + 0.2 * body
    end
    content = content + Widgets.block(ui, prefix .. "Body", description, tx, ty + content, width, meta, 1.42, ink)
    local main = math.max(icon, bh, content)
    local mid = ty + main / 2
    drawIcon(ui, prefix .. "Art", row, margin, mid - icon / 2, icon, attach)
    if use then
      action("inv.use." .. i, use, vw - margin - bw, mid - bh / 2, bw, not row.reason)
    end
    if drop then
      action("inv.drop." .. i, drop, vw - margin - bw, mid - bh / 2 + tap + gapY, bw, true)
    end
    local bottom = ty + main
    if row.flavor and row.flavor ~= "" then
      bottom = bottom + gapY
      ui:box(prefix .. "Line", margin, bottom, vw - 2 * margin, inset, U.Color(0.38, 0.25, 0.31, 1))
      bottom = bottom + inset + 0.2 * meta
      bottom = bottom + Widgets.orbBlock(ui, prefix .. "Flavor", row.flavor, margin, bottom, vw - 2 * margin, meta, 1.35, ink)
    end
    if row.diff and row.diff ~= "" then
      bottom = bottom + gapY
      bottom = bottom + Widgets.block(ui, prefix .. "Comparison", row.diff, margin, bottom, vw - 2 * margin, meta, 1.35, U.Color(0.8, 0.7, 0.75, 1))
    end
    if row.dropReason then
      bottom = bottom + gapY
      bottom = bottom + Widgets.block(ui, prefix .. "DropReason", ui:text(row.dropReason), margin, bottom, vw - 2 * margin, meta, 1.35, U.Color(1, 0.84, 0.54, 1))
    end
    local height = bottom - py + padY
    ui.nodes[prefix .. "Edge"].rect.sizeDelta = U.Vector2(vw, height)
    ui.nodes[prefix .. "Well"].rect.sizeDelta = U.Vector2(vw - 2 * inset, height - 2 * inset)
    offset = offset + height + gap
  end
  if b.empty or #b.rows == 0 then
    offset = offset + Widgets.block(ui, "InventoryEmpty", b.empty or ui:text("noSupplies"), 0, offset, vw, body, 1.4) + gap
  end
  b.maxOffset = math.max(0, offset - gap - vh)
  b.offset = math.min(b.offset, b.maxOffset)
  Widgets.endList(view, b.offset, b.maxOffset)
  view.rail = Widgets.scrollbar(ui, "Inventory", left + vw + 3, top, vh, b.offset, b.maxOffset)
  if session.healFx then
    require("UIBSTower/FieldFeedback").menuHeal(ui, session, x, y, w, left, y + pad, tap, opt.popupTitleSize)
  end
end

return Bag
