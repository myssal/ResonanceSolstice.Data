local Gear = {}
Gear.slots = {
  "weapon",
  "armor",
  "head",
  "ring"
}
Gear.percentKeys = {
  "critChance",
  "critDamage",
  "guardBonus",
  "evadeBonus"
}
local rankKeys = {
  "rankN",
  "rankR",
  "rankSR",
  "rankSSR",
  "rankUR"
}

function Gear.rank(screen, stars)
  return screen:text(rankKeys[stars] or "") or ""
end

local rankColors = {
  {
    228,
    216,
    205
  },
  {
    145,
    213,
    238
  },
  {
    221,
    179,
    255
  },
  {
    255,
    207,
    122
  },
  {
    255,
    168,
    173
  }
}

function Gear.rankColor(i)
  local c = rankColors[i] or rankColors[1]
  return CS.UnityEngine.Color(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

function Gear.rankTabs(screen, session, prefix, active, left, top, available, opt, compact)
  local Widgets = require("UIBSTower/Widgets")
  local height, space = opt.menuTouch, opt.gap
  local room = available - #rankKeys * space
  local font = compact and opt.popupMetaSize or opt.popupActionSize
  local widths, names, total = {}, {}, 0
  for i = 0, #rankKeys do
    names[i] = i == 0 and screen:text(compact and "bookAll" or "gearAnyRank") or Gear.rank(screen, i)
    local text = Widgets.measure(screen, names[i], font, "button")
    widths[i] = compact and room / (#rankKeys + 1) or math.max(3.15 * font, text + 1.1 * font + 4)
    total = total + widths[i]
  end
  local factor = math.min(1, room / total)
  for i = 0, #rankKeys do
    local id, width = prefix .. i, widths[i] * factor
    local size = math.floor(font * factor)
    local selected = i == (active or 0)
    if compact then
      size = math.min(size, math.floor((width - 14) / math.max(1, screen:textWidth(names[i], 1))))
    end
    screen:button(id, names[i], left, top, width, height, size, selected, session, "tab")
    if 0 < i then
      screen.nodes[id .. "Label"].graphic.color = Gear.rankColor(i)
    end
    if compact and selected then
      screen:box(prefix .. "Underline", left + 3, top + height - 6, width - 6, 4, CS.UnityEngine.Color(0.9, 0.745, 0.505, 1))
    end
    left = left + width + space
  end
  return height
end

local function nonzero(v)
  return v and v ~= 0
end

local function member(rows, item)
  for _, v in ipairs(rows or {}) do
    if v == item then
      return true
    end
  end
  return false
end

local function tokens(text, g, args)
  return (text:gsub("{([%w_]+)}", function(k)
    local v = (g.traits or {})[k]
    if v == nil then
      v = args[k]
    end
    if v == nil and g.combatPerk then
      v = g.combatPerk[k]
    end
    if v ~= nil then
      return tostring(v)
    end
  end))
end

function Gear.tidy(text)
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do
    line = line:gsub("(\227\128\130)[ \t]*$", ""):gsub("\227\128\130+$", "")
    if not line:match("%.%.%s*$") then
      line = line:gsub("%.[ \t]*$", "")
    end
    lines[#lines + 1] = line
  end
  return table.concat(lines, "\n")
end

function Gear.rows(session, category, rarity, query)
  local d, s, screen = session.data, session.world.state, session.screen
  local owned = session.record.profile and session.record.profile.gear
  local rows = {}
  query = (query or ""):upper():match("^%s*(.-)%s*$")
  for i, g in ipairs(d.config.loot.gear) do
    local rank = Gear.rank(screen, g.qualityStars)
    local collected = member(owned, g.id) or member(s.gearBag, g.id)
    if (not category or category == g.slot or category == "collected" and collected) and (not rarity or g.qualityStars == rarity) and (query == "" or rank:upper() == query or g.name:upper():find(query, 1, true)) then
      rows[#rows + 1] = {
        gear = g,
        title = g.name,
        rank = rank,
        index = i,
        status = s.equipped[g.slot] == g.id and "gearWorn" or member(s.gearBag, g.id) and "bestiaryOwned" or collected and "gearCollected" or "gearUncollected"
      }
    end
  end
  local slotOrder = {
    weapon = 1,
    armor = 2,
    head = 3,
    ring = 4
  }
  table.sort(rows, function(a, b)
    local x, y = a.gear, b.gear
    if x.slot ~= y.slot then
      return slotOrder[x.slot] < slotOrder[y.slot]
    end
    if x.qualityStars ~= y.qualityStars then
      return x.qualityStars < y.qualityStars
    end
    return a.index < b.index
  end)
  return rows
end

function Gear.critDelta(state, treasure, item)
  local equipped = {}
  for slot, id in pairs(state.equipped) do
    equipped[slot] = id
  end
  equipped[item.slot] = item.id
  local projected = {
    equipped = equipped,
    forged = state.forged,
    critChance = state.critChance
  }
  return treasure.stat(projected, "critChance") - treasure.stat(state, "critChance")
end

function Gear.detail(session, row)
  local s, d, ui = session.world.state, session.data, session.screen
  local g, rule = row.gear, d.catalog.rules
  local level = (s.forged or {})[g.id]
  level = type(level) == "number" and level % 1 == 0 and math.max(0, math.min(g.forgeLimit or 0, level)) or 0
  local attack = (g.atk or 0) + level * d.config.depth.forgeGain
  local defense = g.def or 0
  local stats = {}
  local gun = ""
  if nonzero(g.gunPower) then
    gun = ui:format("gunSummary", {
      command = d.config.skills.gunBreak.name,
      gunPower = g.gunPower,
      element = g.gunElement == "physical" and ui:text("gearNeutral") or ui:text(g.gunElement),
      ignore = nonzero(g.ignoreGuard) and ui:format("gearIgnoreGuard", g) or ""
    })
  end
  if attack ~= 0 and defense ~= 0 then
    stats[#stats + 1] = ui:format("gearSummary", {
      attack = attack,
      def = defense,
      gun = gun
    })
  else
    if attack ~= 0 or defense ~= 0 then
      stats[#stats + 1] = ui:format("gearSingleStat", {
        stat = ui:text(attack ~= 0 and "atk" or "def"),
        value = attack ~= 0 and attack or defense
      })
    end
    if gun ~= "" then
      stats[#stats + 1] = gun:gsub("^\227\128\128", ""):match("^%s*(.-)%s*$")
    end
  end
  local traits = g.traits or {}
  local perk = g.combatPerk
  local mastered = g.slot == "weapon" and traits.forgeCritical ~= nil and 5 <= level
  local fixedCrit = g.slot == "weapon" and traits.perfect and traits.perfect ~= 0 and 100 or g.slot == "ring" and perk and perk.kind == "bearResolve" and perk.value
  local rate = 0
  if g.slot == "ring" then
    rate = g.critChance or 0
    if perk and (perk.kind == "keenEye" or perk.kind == "reckless") then
      rate = rate + perk.value
    end
  elseif (g.slot == "weapon" or g.slot == "armor") and not mastered then
    rate = traits.crit or 0
  elseif g.slot == "head" and perk and perk.kind == "oniGuard" then
    rate = perk.value
  end
  local percent = {
    critChance = fixedCrit or rate,
    critDamage = (g.slot == "ring" and g.critDamage or 0) + (traits.criticalPower or 0) + (mastered and traits.forgeCritical or 0),
    guardBonus = g.guardBonus or 0,
    evadeBonus = mastered and math.max(0, g.evadeBonus or 0) or g.evadeBonus or 0
  }
  local bonuses = {}
  for _, key in ipairs(Gear.percentKeys) do
    local value = percent[key]
    local fixed = key == "critChance" and fixedCrit
    if nonzero(value) or fixed then
      bonuses[#bonuses + 1] = ui:format("statFormat", {
        stat = ui:text(key),
        sign = fixed and " =" or value < 0 and "" or " +",
        value = value,
        unit = "%"
      })
    end
  end
  local description = {}
  
  local function add(text)
    if text and text ~= "" then
      description[#description + 1] = text
    end
  end
  
  if g.description ~= "{attributes}" and g.description then
    local rules = require("BSTower/CombatRules")(d)
    add(tokens(g.description, g, {
      effectPercent = rules.weaponEffect(g),
      vorpalWound = rules.vorpalWound,
      healCap = g.healCap,
      moonPursuitHeal = rules.moonPursuitHeal,
      hitReduction = g.hitReduction or 0
    }))
  end
  if perk and perk.kind == "keenEye" and (not perk.description or perk.description == "" or perk.description == rule.gearPerkText.keenEye) then
    perk = nil
  end
  local template = perk and (perk.description or rule.gearPerkText[perk.kind] or "")
  local prefix = not (not (perk and nonzero(g.hitReduction)) or template:find("{hitReduction}", 1, true)) and ui:format("hitReductionEffect", {
    value = g.hitReduction
  }) .. "\227\128\128" or ""
  if perk then
    add(prefix .. tokens(template, g, {
      hitReduction = g.hitReduction or 0,
      n = perk.value,
      timed = perk.timedBonus or math.min(100, math.floor(perk.value * 1.5 + 0.5)),
      power = rule.slashGear.cutPower,
      wound = rule.slashGear.weakWound
    }))
  end
  if not perk and nonzero(g.hitReduction) and g.id ~= "dollShield" and g.id ~= "whiteHeadband" then
    add(ui:format("hitReductionEffect", {
      value = g.hitReduction
    }))
  end
  if nonzero(g.combatOrbBonus) then
    add(ui:format("combatOrbEffect", {
      n = g.combatOrbBonus
    }))
  end
  if g.id == "nightSkyHelm" then
    add(ui:text("mabelHelmCarry"))
  end
  if g.slot == "weapon" then
    add(nonzero(g.forgeLimit) and ui:format("forgeProgress", {
      level = level,
      limit = g.forgeLimit
    }) or ui:text("forgeLocked"))
    
    local function ranked(target)
      return ui:format("rankedName", {
        item = target.name,
        rank = Gear.rank(ui, target.qualityStars)
      })
    end
    
    for _, other in ipairs(d.config.loot.gear) do
      if other.upgradeFrom == g.id then
        add(ui:format("forgeRoute", {
          limit = g.forgeLimit,
          name = ranked(other)
        }))
      end
    end
    for _, other in ipairs(d.config.loot.gear) do
      if other.id == g.upgradeFrom then
        add(ui:format("gearUpgradeSource", {
          name = ranked(other)
        }))
        break
      end
    end
  end
  if row.inventory then
    local summary = table.concat(stats, "\227\128\128") .. (0 < #stats and 0 < #bonuses and "\n" or "") .. table.concat(bonuses, "\227\128\128")
    local flavor = Gear.tidy(table.concat(description, "\n"))
    return {
      stats = summary,
      flavor = flavor,
      attack = attack,
      defense = defense,
      percent = percent,
      fixedCrit = fixedCrit,
      body = summary .. (summary ~= "" and flavor ~= "" and "\n" or "") .. flavor
    }
  end
  local status = d.config.names.slots[g.slot] .. " \194\183 " .. ui:text(row.status)
  local sections, blocks = {status}, {}
  if 0 < #stats + #bonuses then
    sections[#sections + 1] = ui:text("gearAttributes")
    local first = #sections + 1
    if 0 < #stats then
      sections[#sections + 1] = table.concat(stats, "\227\128\128")
    end
    if 0 < #bonuses then
      sections[#sections + 1] = table.concat(bonuses, "\227\128\128")
    end
    blocks[#blocks + 1] = {
      heading = sections[first - 1],
      copy = table.concat(sections, "\n", first)
    }
  end
  if 0 < #description then
    sections[#sections + 1] = ui:text("gearNotes")
    sections[#sections + 1] = Gear.tidy(table.concat(description, "\n"))
    blocks[#blocks + 1] = {
      heading = sections[#sections - 1],
      copy = sections[#sections]
    }
  end
  return {
    title = g.name .. " \194\183 " .. row.rank,
    body = table.concat(sections, "\n"),
    itemArt = g.illustration or g.art,
    name = g.name,
    gear = g,
    rank = row.rank,
    attributes = status,
    blocks = blocks
  }
end

return Gear
