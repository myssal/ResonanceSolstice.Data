local StatSouls = require("UIBSTower/StatSouls")
local Widgets = require("UIBSTower/Widgets")
local Journal = {}

local function value(screen, node)
  if node == nil or node == screen.data.null then
    return ""
  end
  if type(node) ~= "table" then
    return node
  end
  if node.ref then
    local text = screen.data:text(node.ref) or node.ref
    if type(text) == "string" and text:find("{name:", 1, true) then
      return (screen:named(text))
    end
    return text
  end
  local parts = node.parts or node.list
  if parts then
    local text = {}
    for i, part in ipairs(parts) do
      text[i] = tostring(value(screen, part))
    end
    local separator = node.list and screen:format(node.separator or "listSeparator", {}) or ""
    return table.concat(text, separator)
  end
  if node.key then
    local args = {}
    for k, v in pairs(node.params or {}) do
      args[k] = value(screen, v)
    end
    local cfg = screen.data.config
    if cfg.skills[node.key] then
      return cfg.skills[node.key].name
    end
    for _, r in ipairs(cfg.recipes or {}) do
      if r.id == node.key then
        return r.name
      end
    end
    if screen:text(node.key) then
      return screen:format(node.key, args)
    end
    return screen:name(node.key)
  end
  return ""
end

function Journal.text(screen, entry)
  if type(entry) == "string" then
    return entry
  end
  if type(entry) ~= "table" then
    return ""
  end
  return entry.message and tostring(value(screen, entry.message)) or entry.text or ""
end

local function iconId(data, item)
  if not item then
    return
  end
  local soul = StatSouls.art(item)
  if soul then
    return soul
  end
  local kind = item.kind
  if kind == "gear" or kind == "supply" or kind == "item" then
    local group = kind == "gear" and data.config.loot.gear or data.config.loot.supplies
    for _, row in ipairs(group) do
      if row.id == item.id then
        return row.illustration or row.art or row.id
      end
    end
  elseif kind == "currency" then
    return "soul"
  elseif kind == "orb" then
    return "orb-" .. item.element
  elseif kind == "key" then
    return ({
      gold = "brassKey",
      blood = "keyBlood",
      blue = "keyBlue"
    })[item.color]
  elseif kind == "book" then
    return "holyBook"
  elseif kind == "enemy" then
    return item.type
  end
  return item.id or kind
end

Journal.iconId = iconId

function Journal.lootName(screen, item)
  if type(item) == "table" and item.kind == "key" and not item.message then
    local key = ({
      blue = "keyBlue",
      blood = "keyBlood",
      gold = "keyGold"
    })[item.color]
    return screen:format("itemQuantity", {
      item = screen:text(key),
      count = item.quantity or 1
    })
  end
  return Journal.text(screen, item)
end

local U = CS.UnityEngine

local function color(hex)
  local n = tonumber(hex:sub(2), 16)
  return U.Color((n >> 16 & 255) / 255, (n >> 8 & 255) / 255, (n & 255) / 255, 1)
end

function Journal.scrollable(screen, id)
  local region = screen.hudScroll and screen.hudScroll[id]
  return region and region.body.used and region.range > 0
end

function Journal.scroll(screen, id, delta)
  local region = screen.hudScroll and screen.hudScroll[id]
  if not region or not region.body.used then
    return
  end
  region.offset = math.max(0, math.min(region.range, region.offset + delta))
  region.body.rect.anchoredPosition = U.Vector2(0, region.offset)
  if region.thumb then
    local pos = region.thumb.rect.anchoredPosition
    region.thumb.rect.anchoredPosition = U.Vector2(pos.x, -region.top - region.travel * region.offset / region.range)
  end
end

function Journal.viewport(screen, id, x, y, w, h, key, render)
  if h < 5 then
    return
  end
  local cfg = screen.data.config.interface.scroll
  local rail = cfg.railWidth
  local body
  local full = Widgets.viewport(screen, id .. "Viewport", x, y, w - rail, h, function(width)
    screen:box(id .. "Body", 0, 0, width, h, U.Color(0, 0, 0, 0))
    body = screen.nodes[id .. "Body"]
    screen.clipParent = body.rect
    return math.max(h, render(width))
  end)
  body.rect.sizeDelta = U.Vector2(w - rail, full)
  screen.hudScroll = screen.hudScroll or {}
  local last = screen.hudScroll[id]
  local region = {
    top = y + 2,
    body = body,
    range = full - h,
    offset = last and last.key == key and last.offset or 0,
    key = key
  }
  screen.hudScroll[id] = region
  if region.range > 0 then
    local thumbH = math.min(h - 4, math.max(14, (h - 4) * h / full))
    screen:box(id .. "Rail", x + w - rail, y, rail, h, color(cfg.railColor))
    screen:box(id .. "Thumb", x + w - rail + 2, y + 2, rail - 4, thumbH, color(cfg.thumbColor))
    region.thumb, region.travel = screen.nodes[id .. "Thumb"], h - 4 - thumbH
    screen.hits[#screen.hits + 1] = {
      id = id,
      x = x,
      y = y,
      w = w,
      h = h
    }
  end
  Journal.scroll(screen, id, 0)
end

function Journal.paragraph(screen, id, text, x, y, w, font, tint, center)
  return Widgets.block(screen, id, text, x, y, w, font, 1.4, color(tint), center)
end

function Journal.detail(screen, text, x, y, w, h, font)
  Journal.viewport(screen, "hud.detail", x, y, w, h, text, function(width)
    return Journal.paragraph(screen, "TargetDetail", text, 0, 0, width, font, "#d2bcc7", true)
  end)
end

function Journal.effects(screen, rows, x, y, w, available, font)
  font = math.min(21, font)
  local limit = math.min(106, math.floor(available * 0.6))
  if limit < 24 then
    return 0
  end
  local rail = screen.data.config.interface.scroll.railWidth
  local height = 12
  for i, text in ipairs(rows) do
    local lines = math.max(1, math.ceil(Widgets.measure(screen, text, font) / math.max(1, w - 38 - rail)))
    height = height + math.ceil(lines * font * 1.4) + 4
  end
  height = math.min(limit, height)
  screen:box("EffectBorder", x, y, w, height, color("#bf8952"))
  screen:box("EffectFill", x + 2, y + 2, w - 4, height - 4, color("#241521"))
  Journal.viewport(screen, "hud.effects", x + 12, y + 8, w - 24, height - 16, table.concat(rows, "\n"), function(width)
    local top = 0
    for i, text in ipairs(rows) do
      screen:box("EffectMark" .. i, 0, top + font * 0.55, 6, 6, color("#efb967"))
      top = top + Widgets.orbBlock(screen, "BattleEffect" .. i, text, 14, top, width - 14, font, 1.4, color("#ffe0a3")) + 4
    end
    return top - 4
  end)
  return height + 8
end

function Journal.draw(screen, log, x, y, w, h, font, icon)
  Journal.viewport(screen, "hud.log", x, y, w, h, log[1], function(width)
    local top = 0
    local total = math.min(#log, 3)
    for i = 1, total do
      local entry = log[i]
      local key = iconId(screen.data, type(entry) == "table" and entry.item)
      local offset = 0
      if key and icon then
        local size = font * (key:sub(1, 4) == "orb-" and 1.2 or 1.4)
        icon(screen, "LogIcon" .. i, key, 0, top + (font * 1.4 - size) / 2, size, size)
        offset = size + font * 0.28
      end
      top = top + Journal.paragraph(screen, "Log" .. i, Journal.text(screen, entry), offset, top, width - offset, font, i == 1 and "#e9ced7" or "#d2bcc7", false)
      if i < total then
        screen:box("LogRule" .. i, 0, top + 7, width, 1, U.Color(0.325, 0.2, 0.263, 0.25))
        top = top + 15
      end
    end
    return top
  end)
end

return Journal
