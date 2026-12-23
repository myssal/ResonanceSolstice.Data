local Gear = require("UIBSTower/GearCatalog")
local Widgets = require("UIBSTower/Widgets")
local Reward = {}

local function find(data, id)
  for _, item in ipairs(data.config.loot.gear) do
    if item.id == id then
      return item
    end
  end
end

function Reward.open(session, id, source, extra)
  local data, s = session.data, session.world.state
  local item = find(data, id)
  if not item then
    return
  end
  local worn = find(data, s.equipped[item.slot])
  local comparing = worn and worn.id ~= id
  if type(extra) == "string" then
    extra = extra ~= "" and {
      {label = extra}
    } or nil
  end
  session.storyOffset = 0
  session.gearReward = {
    item = item,
    worn = comparing and worn or nil,
    extra = extra
  }
  local choices = {}
  
  local function action(equip)
    if source then
      return {kind = source, equip = equip}
    end
    if equip then
      return {
        kind = "equip",
        id = item.id,
        slot = item.slot
      }
    end
  end
  
  if not worn or worn.id ~= id then
    choices[#choices + 1] = {
      label = comparing and "gearReplace" or "gearEquip",
      action = action(true)
    }
  end
  choices[#choices + 1] = {
    label = comparing and "gearKeep" or "leave",
    action = action(false)
  }
  session.choices, session.choicePage = choices, 1
end

local U = CS.UnityEngine
local keyArt = {
  gold = "brassKey",
  blood = "keyBlood",
  blue = "keyBlue"
}
local gold = U.Color(0.89, 0.72, 0.52, 1)
local ivory = U.Color(1, 0.92, 0.8, 1)
local card = U.Color(0.16, 0.08, 0.13, 1)
local edge = U.Color(0.58, 0.41, 0.47, 1)

function Reward.extras(session, receipt)
  local ui, rows = session.screen, {}
  
  local function push(art, label)
    rows[#rows + 1] = {art = art, label = label}
  end
  
  for _, color in ipairs(receipt.keys or {}) do
    push(keyArt[color], ui:keyName(color))
  end
  if 0 < (receipt.souls or 0) then
    push("soul", receipt.souls .. " " .. ui:name("gold"))
  end
  
  local function supply(item)
    for _, row in ipairs(ui.data.config.loot.supplies) do
      if row.id == item.id then
        local name = ui.data:text("cfg.loot.supplies." .. row.id .. ".name", row.name)
        push(row.art or row.id, ui:format("itemQuantity", {
          item = name,
          count = item.quantity or 1
        }))
        return
      end
    end
  end
  
  for _, item in ipairs(receipt.items or {}) do
    supply(item)
  end
  local bonus = receipt.bonus
  if type(bonus) == "table" then
    if bonus.kind == "supply" then
      supply(bonus)
    elseif bonus.kind == "gear" and bonus.id ~= receipt.equipment then
      local gear = find(ui.data, bonus.id)
      if gear then
        push(gear.art, ui:format("rankedName", {
          item = gear.name,
          rank = Gear.rank(ui, gear.qualityStars)
        }))
      end
    elseif bonus.kind == "book" then
      for _, book in ipairs(ui.data.config.recipes) do
        if book.id == bonus.id then
          push("grimoire", ui:format("learned", {
            name = book.name
          }))
        end
      end
    end
  end
  return rows
end

local function well(ui, id, item, x, y, side)
  ui:box(id .. "Edge", x, y, side, side, gold)
  ui:box(id .. "Well", x + 2, y + 2, side - 4, side - 4, U.Color(0.125, 0.075, 0.114, 1))
  require("UIBSTower/ExploreHud").icon(ui, id, item.art or item.illustration, x + 10, y + 10, side - 20, side - 20, item)
end

local function measured(ui, text, w, size)
  local n = 0
  for line in (text .. "\n"):gmatch([[
([^
]*)
]]) do
    n = n + math.max(1, math.ceil(ui:textWidth(line, size) / w))
  end
  return math.ceil(n * size * 1.35)
end

local function color(hex)
  return U.Color(tonumber(hex:sub(2, 3), 16) / 255, tonumber(hex:sub(4, 5), 16) / 255, tonumber(hex:sub(6, 7), 16) / 255, 1)
end

local function compare(ui, items, parts, critDelta)
  local worn, item = items[1], items[2]
  
  local function add(label, a, b, unit)
    a, b = a or 0, b or 0
    local diff = tonumber(string.format("%.2f", label == "critChance" and critDelta or b - a))
    for i, n in ipairs({a, b}) do
      local fixed = label == "critChance" and parts[i].fixedCrit
      if n ~= 0 or fixed or i == 2 and diff ~= 0 then
        local rows = parts[i].rows
        local value = n == 0 and "" or unit == "\195\151" and "\195\151" .. n or unit == "%" and n .. "%" or (0 < n and "+" or "") .. n
        if fixed then
          value = "=" .. n .. "%"
        elseif label == "critChance" and 0 < n then
          value = "+" .. value
        end
        local mark = diff == 0 and ui:text("gearEqual") or (0 < diff and "+" or "\226\136\146") .. string.format("%g", math.abs(diff)) .. (unit == "%" and "%" or "")
        rows[#rows + 1] = {
          label = ui:text(label),
          value = value,
          delta = i == 2 and mark or nil,
          diff = diff
        }
      end
    end
  end
  
  add("atk", parts[1].attack, parts[2].attack)
  add("def", parts[1].defense, parts[2].defense)
  for _, key in ipairs(Gear.percentKeys) do
    add(key, parts[1].percent[key], parts[2].percent[key], "%")
  end
  if 0 < (worn.hitReduction or 0) or 0 < (item.hitReduction or 0) then
    add("hitReduction", worn.hitReduction or 0, item.hitReduction or 0, "%")
  end
  if 0 < (worn.gunPower or 0) or 0 < (item.gunPower or 0) then
    add("gunPowerLabel", worn.gunPower, item.gunPower, "\195\151")
    add("ignoreGuardLabel", worn.ignoreGuard, item.ignoreGuard, "%")
    for i, g in ipairs(items) do
      if 0 < (g.gunPower or 0) then
        local part = parts[i]
        local element = g.gunElement == "physical" and ui:text("gearNeutral") or ui:name(g.gunElement)
        part.copy = ui.data.config.skills.gunBreak.name .. " \194\183 " .. element .. (part.copy ~= "" and "\n" .. part.copy or "")
      end
    end
  end
  return math.max(#parts[1].rows, #parts[2].rows)
end

local function stats(ui, id, rows, x, y, w, h, size)
  local colors = ui.data.config.interface.gearComparison
  local ink = U.Color(0.812, 0.718, 0.706, 1)
  for i, row in ipairs(rows) do
    local key = id .. "Stat" .. i
    local top = y + (i - 1) * h
    local badge = row.delta and 3.85 * size or 0
    local value = math.min(w * 0.3, ui:textWidth(row.value, size) + 12)
    local label = w - badge - value - size * 0.6
    
    local function fit(text, width)
      return math.min(size, math.floor(width / math.max(1, ui:textWidth(text, 1))))
    end
    
    ui:box(key .. "Rule", x, top, w, 1, U.Color(0.408, 0.278, 0.322, 1))
    ui:label(key .. "Name", row.label, x, top, label, h, fit(row.label, label), false, ink)
    if row.value ~= "" then
      ui:label(key .. "Value", row.value, x + label + 0.3 * size, top, value, h, fit(row.value, value), true, ivory)
    end
    if row.delta then
      local tint = U.Color(0.765, 0.686, 0.714, 1)
      if row.diff ~= 0 then
        local up = 0 < row.diff
        tint = color(up and colors.gearGainColor or colors.gearLossColor)
        local bg = up and U.Color(0.098, 0.22, 0.173, 1) or U.Color(0.278, 0.141, 0.173, 1)
        ui:box(key .. "Panel", x + w - badge, top + 0.12 * h, badge, 0.76 * h, bg)
      end
      local side = row.diff ~= 0 and size * 0.68 or 0
      local inset = 0 < side and side + size * 0.2 or 0
      local em = fit(row.delta, badge - inset - 8)
      if 0 < side then
        local left = x + w - badge + (badge - inset - ui:textWidth(row.delta, em)) / 2
        local up = 0 < row.diff
        ui:menuIcon(key .. "Arrow", "NEXT", left + (up and side or 0), top + (h + (up and side or -side)) / 2, side)
        local arrow = ui.nodes[key .. "ArrowPage1"]
        if arrow and U.Quaternion then
          arrow.rect.localRotation = U.Quaternion.Euler(0, 0, up and 180 or 0)
          arrow.graphic.color = tint
        end
      end
      ui:label(key .. "Change", row.delta, x + w - badge + inset, top, badge - inset, h, em, true, tint)
    end
  end
end

local function summaryBadges(ui, item, part, w, meta, fs)
  local gap, h = math.ceil(meta * 0.3), math.ceil(meta * 1.55)
  local cells, x, y = {}, 0, 0
  
  local function push(key, value, suffix)
    local fixed = key == "critChance" and part.fixedCrit
    if not value or value == 0 and not fixed then
      return
    end
    local label = ui:text(key)
    local number = (fixed and "=" or 0 < value and "+" or "") .. value .. (suffix or "")
    local lw, nw = math.ceil(ui:textWidth(label, meta)), math.ceil(ui:textWidth(number, meta))
    local bw = math.min(w, lw + nw + math.ceil(meta * 1.35))
    if 0 < x and x + bw > w then
      x, y = 0, y + h + gap
    end
    cells[#cells + 1] = {
      label = label,
      number = number,
      x = x,
      y = y,
      w = bw,
      nw = nw
    }
    x = x + bw + gap
  end
  
  push("atk", part.attack)
  push("def", part.defense)
  for _, key in ipairs(Gear.percentKeys) do
    push(key, part.percent[key], "%")
  end
  if #cells == 0 or 0 < (item.gunPower or 0) then
    local statH = Widgets.block(ui, "WidgetMeasure", part.stats, 0, -12000, w + 129, meta, 1.35)
    part.nameW = w
    return 150 + statH
  end
  local nameW = math.max(ui:textWidth(item.name, fs), ui:textWidth(ui.data.config.names.slots[item.slot] .. " " .. Gear.rank(ui, item.qualityStars), meta) + meta * ((item.qualityStars or 0) + 1))
  local wrap = 0 < y or w < x + nameW + fs * 0.6
  part.badges, part.badgeH, part.badgeX, part.badgeY = cells, h, wrap and 0 or w - x + gap, wrap and 130 or (150 - h) / 2
  part.nameW = wrap and w or w - x - fs * 0.6
  return wrap and 150 + y + h or 150
end

function Reward.receipt(ui, session, r)
  local layout, opt = ui.layout, ui.data.config.interface.windows
  local rows = Reward.extras(session, r)
  local w = math.min(layout.width - 60, opt.modalWidth + 200)
  local body = opt.popupBodySize
  local offset = 0 < (r.souls or 0) and 1 or 0
  local coin = offset == 1 and 1 < #rows and math.min(308, w * 0.32) or 0
  local height = math.max(1, #rows - (0 < coin and 1 or 0)) * 118
  local h = math.min(layout.height - 60, 222 + height)
  local x, y = (layout.width - w) / 2, (layout.height - h) / 2
  ui:modalBackdrop("ChestShade", false)
  ui:popupCard("ChestReceipt", x, y, w, h)
  ui:modalTitle("ChestTitle", ui:text("receiptTitle"), x + 26, y + 20, w - 52, 60, "choice1")
  local size = math.min(118, (h - 222) / math.max(1, #rows - (0 < coin and 1 or 0)))
  for j, row in ipairs(rows) do
    local currency = j == 1 and 0 < coin
    local dx = currency and 0 or coin
    local xx = x + 26 + dx
    local yy = y + 98 + math.max(0, j - 1 - (0 < coin and 1 or 0)) * size
    local span = currency and coin - 12 or w - 52 - dx
    local id = "ChestRow" .. j
    local side = math.min(76, size - 12)
    ui:box(id .. "Back", xx, yy, span, size - 6, U.Color(0.12, 0.07, 0.11, 0.96))
    require("UIBSTower/ExploreHud").icon(ui, id .. "Icon", row.art, xx + 10, yy + (size - side) / 2, side, side)
    local item = (r.items or {})[j - offset]
    local detail
    if item then
      for _, supply in ipairs(ui.data.config.loot.supplies) do
        if supply.id == item.id then
          detail = require("UIBSTower/Inventory").supplyDescription(session, supply)
          break
        end
      end
    end
    local textX, textW = xx + side + 24, span - side - 36
    ui:label(id .. "Name", row.label, textX, yy, textW, detail and size * 0.48 or size, body)
    if detail then
      ui:label(id .. "Info", detail, textX, yy + size * 0.46, textW, size * 0.5, body - 2)
    end
  end
  if #rows == 0 then
    ui:label("EmptyChest", ui:text("chestEmpty"), x + 26, y + 96, w - 52, 100, body)
  end
  ui:button("choice1", ui:text("leave"), x + w - 256, y + h - 87, 230, 62, opt.popupActionSize)
end

function Reward.draw(ui, session)
  local v, l, cfg = session.gearReward, ui.layout, Widgets.popup(ui)
  local comparing = v.worn ~= nil
  local fs, meta = cfg.popupBodySize, cfg.popupMetaSize
  local width = math.min(l.width - 60, comparing and 1292 or 1064)
  local inner = width - 50
  local cw = comparing and (inner - 24) / 2 or inner
  local cards = comparing and {
    v.worn,
    v.item
  } or {
    v.item
  }
  local textW = cw - (comparing and 62 or 52)
  local extras, dx, dy = v.extra or {}, 0, 0
  local icon = math.ceil(fs * 1.4)
  for _, drop in ipairs(extras) do
    drop.inset = drop.art and icon + 10 or 0
    local w = math.min(inner - 52, drop.inset + math.ceil(ui:textWidth(drop.label, fs)) + 10)
    if 0 < dx and dx + w > inner - 52 then
      dx, dy = 0, dy + icon + 12
    end
    drop.dx, drop.dy, drop.w = dx, dy, w
    dx = dx + w + 32
  end
  local extraH = 0 < #extras and dy + icon + 36 or 0
  local parts, bodyH = {}, 0
  for i, item in ipairs(cards) do
    local part = Gear.detail(session, {gear = item, inventory = true})
    parts[i] = part
    part.copy, part.rows = part.flavor or "", {}
    if comparing then
      part.copy = part.copy:gsub("\227\128\128", "   ")
    end
  end
  local count = 0
  if comparing then
    local treasure = require("UIBSTower/Inventory").rules(session)
    count = compare(ui, cards, parts, Gear.critDelta(session.world.state, treasure, v.item))
  end
  local dense = 6 <= count
  local step = dense and 1.52 or 1.78
  local statH = math.min(step * fs, math.max(42, math.floor((l.height - 620 - extraH) / math.max(1, count))))
  local headingH = dense and 190 or 206
  local summaryH = comparing and headingH + count * statH or summaryBadges(ui, v.item, parts[1], textW - 129, meta, fs)
  local fixed = 90 + cfg.footer + 37 + summaryH + 20 + extraH
  local available = math.max(1, l.height - 60 - fixed)
  for i, part in ipairs(parts) do
    part.size = fs
    part.start = comparing and headingH + #part.rows * statH or summaryH
    if part.copy ~= "" then
      if comparing then
        local room = available + summaryH - part.start
        repeat
          part.linesH, part.inline = Widgets.orbBlock(ui, "WidgetMeasure", part.copy, 0, -12000, textW, part.size, 1.32)
          if room >= part.linesH or 24 >= part.size then
            break
          end
          part.size = part.size - 1
        until false
        bodyH = math.max(bodyH, part.start + part.linesH - summaryH)
      else
        part.linesH, part.inline = Widgets.orbBlock(ui, "WidgetMeasure", part.copy, 0, -12000, textW, part.size, 1.35)
        bodyH = part.inline and math.ceil(part.linesH) or measured(ui, part.copy, textW, part.size)
      end
    end
  end
  bodyH = math.min(available, bodyH)
  local height = fixed + bodyH
  local x, y = math.floor((l.width - width) / 2), math.floor((l.height - height) / 2)
  ui:modalBackdrop("GearAwardShade", false)
  ui:popupCard("GearAward", x, y, width, height)
  local heading = comparing and ui:text("gearCompare") or ui:format("gearRewardTitle", {
    slot = ui.data.config.names.slots[v.item.slot]
  })
  ui:modalTitle("GearAwardTitle", heading, x + 25, y + 22, inner, 54, "choice" .. #session.choices, 48)
  local top = y + 90
  
  local function paint(item, i, cx)
    local id = "GearAward" .. i
    local part = parts[i]
    local ch = summaryH + bodyH + 20 + (comparing and 0 or extraH)
    local newColor = i == 2 and color(ui.data.config.interface.gearComparison.newGearColor)
    local border = comparing and 2 or 1
    ui:box(id .. "Border", cx, top, cw, ch, newColor or comparing and U.Color(0.388, 0.267, 0.314, 1) or edge)
    ui:box(id .. "Body", cx + border, top + border, cw - 2 * border, ch - 2 * border, newColor and U.Color(0.205, 0.135, 0.128, 1) or comparing and U.Color(0.141, 0.098, 0.133, 1) or card)
    if newColor then
      ui:box(id .. "Accent", cx + 2, top + 2, cw - 4, 3, newColor)
    end
    local slot = ui.data.config.names.slots[item.slot] .. " " .. Gear.rank(ui, item.qualityStars)
    local tx = cx + (cw - textW) / 2
    if comparing then
      local tag = ui:text(i == 1 and "gearWorn" or "gearNew")
      local tagW = math.min(textW * 0.54, math.max(4.88 * fs, ui:textWidth(tag, fs) + 0.88 * fs))
      ui:box(id .. "TagPlate", tx, top + 17, tagW, 52, U.Color(0.22, 0.157, 0.2, 1))
      local fit = math.min(fs, math.floor((tagW - 12) / math.max(1, ui:textWidth(tag, 1))))
      ui:label(id .. "Tag", tag, tx + 6, top + 17, tagW - 12, 52, fit, true, U.Color(0.84, 0.74, 0.77, 1))
      local rank = slot .. " " .. string.rep("\226\152\133", item.qualityStars or 0)
      local slotW = textW - tagW - 12
      local rankSize = math.min(meta, math.floor(slotW / math.max(1, ui:textWidth(rank, 1))))
      ui:label(id .. "Slot", rank, tx + tagW + 12, top + 17, slotW, 52, rankSize, true, gold)
      local iconTop = top + 69 + (headingH - 76 - 105) / 2
      require("UIBSTower/ExploreHud").icon(ui, "GearAwardArt" .. i, item.art or item.illustration, tx, iconTop, 105, 105, item)
      local nameSize = math.min(fs, math.floor(2 * (textW - 123) / math.max(1, ui:textWidth(item.name, 1))))
      ui:label(id .. "Name", item.name, tx + 123, iconTop, textW - 123, 105, nameSize, false, ivory)
      stats(ui, id, part.rows, tx, top + headingH - 7, textW, statH, math.min(fs, math.floor(statH / step)))
    else
      well(ui, id .. "Art", item, tx, top + 25, 105)
      local nameW = part.nameW
      ui:label(id .. "Slot", slot, tx + 129, top + 20, nameW, 50, meta, false, gold)
      local stars = string.rep("\226\152\133", item.qualityStars or 0)
      if stars ~= "" then
        local offset = ui:textWidth(slot, meta) + 10
        ui:label(id .. "Stars", stars, tx + 129 + offset, top + 20, math.max(10, nameW - offset), 50, meta, false, gold)
        ui.nodes[id .. "Stars"].graphic.font = ui.japaneseFont
      end
      ui:label(id .. "Name", item.name, tx + 129, top + 65, nameW, 64, fs, false, ivory)
      if part.badges then
        for j, b in ipairs(part.badges) do
          local k = id .. "Stat" .. j
          local bx, by = tx + 129 + part.badgeX + b.x, top + part.badgeY + b.y
          local pad = math.ceil(0.42 * meta)
          ui:box(k .. "Plate", bx, by, b.w, part.badgeH, U.Color(0.22, 0.137, 0.188, 1))
          ui:label(k .. "Label", b.label, bx + pad, by, b.w - b.nw - 2 * pad, part.badgeH, meta, false, U.Color(0.84, 0.74, 0.78, 1))
          ui:label(k .. "Value", b.number, bx + b.w - pad - b.nw - 2, by, b.nw + 4, part.badgeH, meta, false, U.Color(1, 0.88, 0.64, 1))
        end
      else
        Widgets.block(ui, id .. "Stats", part.stats, tx, top + 134, textW, meta, 1.35, ivory)
      end
    end
    if part.copy ~= "" then
      local name = id .. (comparing and "CompareEffect" or "Effect")
      local room = summaryH + bodyH - part.start
      if part.inline then
        Widgets.viewport(ui, name .. "Viewport", tx, top + part.start, textW, room, function()
          local parent = ui.clipParent
          ui:box(name .. "Content", 0, 0, textW, part.linesH, U.Color(0, 0, 0, 0))
          local node = ui.nodes[name .. "Content"]
          ui.clipParent = node.rect
          Widgets.orbBlock(ui, name, part.copy, 0, 0, textW, part.size, comparing and 1.32 or 1.35, ivory)
          ui.clipParent = parent
          if part.linesH > room then
            ui.storyTextRegion = {
              node = node,
              width = textW,
              height = part.linesH,
              range = part.linesH - room
            }
            ui:scrollStory(session, 0)
            ui.hits[#ui.hits + 1] = {
              id = "storyScroll",
              x = tx,
              y = top + part.start,
              w = textW,
              h = room
            }
          end
          return part.linesH
        end)
      elseif comparing and room >= part.linesH then
        Widgets.block(ui, name, part.copy, tx, top + part.start, textW, part.size, 1.32)
        ui.nodes[name].graphic.alignment = U.TextAnchor.UpperLeft
      else
        ui:scrollText(session, name, part.copy, tx, top + part.start, textW, room, part.size)
      end
    end
  end
  
  for i, item in ipairs(cards) do
    paint(item, i, x + 25 + (i - 1) * (cw + 24))
  end
  if 0 < extraH then
    local bx, by = x + 51, top + summaryH + bodyH + 13
    ui:box("GearExtrasLine", bx, by, inner - 52, 1, edge)
    for i, row in ipairs(extras) do
      local xx, yy = bx + row.dx, by + 19 + row.dy
      if row.art then
        require("UIBSTower/ExploreHud").icon(ui, "GearDrop" .. i, row.art, xx, yy, icon, icon)
      end
      ui:label("GearDropText" .. i, row.label, xx + row.inset, yy, row.w - row.inset, icon, fs)
    end
  end
  local buttons = session.choices
  local maxW = (inner - 8 * (#buttons - 1)) / #buttons
  local right = x + width - 25
  for i = #buttons, 1, -1 do
    right = right - Widgets.footer(ui, "choice" .. i, ui:text(buttons[i].label), right, y + height - 25 - cfg.footer, maxW, cfg) - 8
  end
end

return Reward
