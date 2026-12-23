local Data = require("BSTower/Data")
local J = require("BSTower/WorldValues")
local NewRun = require("BSTower/WorldNewRun")
local Rules = require("BSTower/CombatRules")
local compiled = require("BSTower/BestiaryRules")
local Gear = require("UIBSTower/GearCatalog")
local Shelf = require("UIBSTower/Shelf")
local Json = require("vendor/json")
local Bestiary = {}

function Bestiary.known(session, id)
  if session.playback and session.playback.revealed and session.playback.revealed[id] then
    return true
  end
  local state, profile = session.world.state, session.record.profile or {}
  for _, list in ipairs({
    state.bestiaryDefeats or {},
    profile.bestiary or {}
  }) do
    for _, entry in ipairs(list) do
      if entry == id then
        return true
      end
    end
  end
  return false
end

function Bestiary.enemyName(session, e)
  if Bestiary.known(session, e.type) then
    return e.bellGuard and session.screen:text("bellGuardName") or session.data.config.names.monsters[e.type]
  end
  return session.screen:text("bestiaryUnknown")
end

local function jsonValue(v)
  if not J.present(v) then
    return "null"
  end
  if type(v) ~= "table" then
    return Json.encode(v)
  end
  local parts = {}
  if Data.jsonType(v) == "array" then
    for i, child in ipairs(v) do
      parts[i] = jsonValue(child)
    end
    return "[" .. table.concat(parts, ",") .. "]"
  end
  for _, key in ipairs(Data.objectKeys(v)) do
    parts[#parts + 1] = Json.encode(key) .. ":" .. jsonValue(v[key])
  end
  return "{" .. table.concat(parts, ",") .. "}"
end

local function signature(...)
  local parts = {}
  for i = 1, select("#", ...) do
    parts[i] = jsonValue(select(i, ...))
  end
  return "[" .. table.concat(parts, ",") .. "]"
end

local function addUnique(rows, seen, value)
  if seen[value] then
    return
  end
  seen[value] = true
  rows[#rows + 1] = value
end

function Bestiary.open(session, opponent)
  local data, screen, state = session.data, session.screen, session.world.state
  local profile = session.record.profile or {}
  local known = {}
  for _, list in ipairs({
    state.bestiaryDefeats or {},
    profile.bestiary or {}
  }) do
    for _, id in ipairs(list) do
      if data.config.monsters[id] then
        known[id] = true
      end
    end
  end
  local rows = {}
  local book = {
    rows = rows,
    known = known,
    groups = {
      bestiaryAll = rows,
      bestiaryNormal = {},
      bestiaryBoss = {}
    }
  }
  if not opponent and not next(known) then
    return book
  end
  
  local function text(key, args)
    if data.config.skills[key] then
      return data.config.skills[key].name
    end
    if not screen:text(key) then
      return screen:name(key)
    end
    if not args then
      return (screen:named(screen:text(key)))
    end
    local values = {}
    for k, v in pairs(args) do
      values[k] = type(v) == "number" and J.str(v) or v
    end
    return screen:format(key, values)
  end
  
  local supplies = {}
  for _, row in ipairs(Shelf.supplies(data)) do
    supplies[row.id] = row
  end
  for _, row in ipairs(data.config.loot.supplies) do
    supplies[row.id] = row
  end
  local host = {
    state = state,
    magic = session.combat,
    rules = Rules(data),
    text = text,
    signature = signature,
    quantity = function(item, n)
      return text("itemQuantity", {item = item, count = n})
    end,
    ranked = function(g)
      return text("rankedName", {
        item = g.name,
        rank = Gear.rank(screen, g.qualityStars)
      })
    end,
    name = function(id)
      return known[id] and data.config.names.monsters[id] or text("bestiaryUnknown")
    end,
    gameNames = {
      gold = screen:name("gold"),
      yellowGem = screen:name("yellowGem")
    },
    supply = function(id)
      return supplies[id]
    end,
    fresh = function(seed, difficulty)
      local cached = session.bestiaryInitial
      if not cached or cached.seed ~= seed or cached.difficulty ~= difficulty then
        local fresh = assert(NewRun.fresh(data, seed, difficulty))
        cached = {
          seed = seed,
          difficulty = difficulty,
          floors = fresh.floors
        }
        session.bestiaryInitial = cached
      end
      return cached
    end
  }
  local encounters, entry, skills = compiled(data, host)
  book.skills, book.text = skills, text
  if opponent then
    book.opponent = opponent
    book.rows[1] = {
      beast = opponent.type,
      title = Bestiary.enemyName(session, opponent),
      entries = {
        {e = opponent}
      }
    }
    return book
  end
  local byId = {}
  
  local function row(id)
    if not byId[id] then
      local result = {
        beast = id,
        title = data.config.names.monsters[id],
        entries = {},
        boss = J.test(data.config.monsters[id].bossMoves)
      }
      byId[id] = result
      book.rows[#book.rows + 1] = result
    end
    return byId[id]
  end
  
  for _, encounter in ipairs(encounters(state)) do
    local id = encounter.e.type
    if known[id] then
      local item, info = row(id), entry(encounter)
      item.entries[#item.entries + 1] = info
      item.boss = item.boss or info.boss
    end
  end
  for _, id in ipairs(data.objectKeys(data.config.monsters)) do
    if known[id] then
      row(id)
    end
  end
  for _, item in ipairs(book.rows) do
    local group = item.boss and book.groups.bestiaryBoss or book.groups.bestiaryNormal
    group[#group + 1] = item
  end
  return book
end

local function portraitRect(screen, id)
  if not screen.bestiaryRects then
    local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(CS.UnityEngine.TextAsset))
    screen.bestiaryRects = Data.decode(assert(get(ResManager, "BSTower/config/bestiary-portraits.json", nil, false)).text)
  end
  return assert(screen.bestiaryRects[id])
end

function Bestiary.targetPortrait(screen, node, id, x, y, side)
  local rect = portraitRect(screen, id)
  local shape = screen.actorGeometry and screen.actorGeometry[id]
  local rw, rh = rect[3], rect[4]
  local pad = math.ceil(rh / 14)
  local nativeW, nativeH = rw - 2 * pad, rh - 2 * pad
  local cx, cy, scale = 72, 69, 1
  if id == "blackGoat" or id == "kaiser" then
    scale = (id == "kaiser" and 122 or 118) / nativeW
    cy = (id == "kaiser" and 131 or 130) - nativeH * scale / 2
  elseif id == "oldKing" or id == "sleepGod" or id == "oniWarrior" or id == "dullEagle" or id == "ashMabel" then
    scale = math.min(1, 132 / nativeW, 132 / nativeH)
    cy = 138 - nativeH * scale / 2
  elseif id == "infernal" or id == "abyssEye" then
    scale = math.min(144 / (shape and shape[1] or nativeW), 144 / (shape and shape[2] or nativeH))
    cy = id == "abyssEye" and 72 or 140 - nativeH * scale / 2
  elseif shape then
    cx = 72 + shape[4] + shape[6] / 2
    cy = 103 + shape[5] + shape[7] / 2
  end
  local k = side / 144
  local dw, dh = rw * scale * k, rh * scale * k
  require("UIBSTower/Widgets").viewport(screen, node .. "Canvas", x, y, side, side, function()
    screen:image(node, screen:texture("bestiaryPortraits"), cx * k - dw / 2, cy * k - dh / 2, dw, dh, table.unpack(rect))
  end)
end

function Bestiary.portrait(screen, node, id, x, y, w, h)
  local rect = portraitRect(screen, id)
  local scale = math.min(w / rect[3], h / rect[4])
  local dw, dh = rect[3] * scale, rect[4] * scale
  screen:image(node, screen:texture("bestiaryPortraits"), x + (w - dw) / 2, y + (h - dh) / 2, dw, dh, table.unpack(rect))
end

local function drops(text, entries, lines, blocks)
  if #entries == 0 then
    lines[#lines + 1] = text("bestiaryAbsent")
    blocks[#blocks + 1] = {
      copy = lines[#lines]
    }
    return
  end
  local roles, groups = {}, {}
  for _, e in ipairs(entries) do
    if not groups[e.role] then
      groups[e.role] = {}
      roles[#roles + 1] = e.role
    end
    table.insert(groups[e.role], e)
  end
  local sep = text("listSeparator")
  for _, role in ipairs(roles) do
    local block = {
      loot = {},
      card = true
    }
    blocks[#blocks + 1] = block
    if 1 < #roles then
      lines[#lines + 1] = role
      block.label = role
    end
    local group = groups[role]
    local all, seen, chance, chanceSeen = {}, {}, {}, {}
    local counts = {}
    for _, e in ipairs(group) do
      local receipt = {}
      for _, item in ipairs(e.fixed) do
        addUnique(all, seen, item)
        if not receipt[item] then
          counts[item] = (counts[item] or 0) + 1
          receipt[item] = true
        end
      end
      for _, item in ipairs(e.chance) do
        addUnique(chance, chanceSeen, item)
      end
    end
    local common, options, optionSet = {}, {}, {}
    for _, item in ipairs(all) do
      if counts[item] == #group then
        common[#common + 1] = item
      end
    end
    for _, e in ipairs(group) do
      local different = {}
      for _, item in ipairs(e.fixed) do
        if counts[item] ~= #group then
          different[#different + 1] = item
        end
      end
      if 0 < #different then
        addUnique(options, optionSet, table.concat(different, sep))
      end
    end
    if 0 < #options then
      common[#common + 1] = table.concat(options, " " .. text("beastOtherOption") .. " ")
    end
    for _, pair in ipairs({
      {
        "bestiaryGuaranteed",
        common
      },
      {
        "bestiaryRandom",
        chance
      }
    }) do
      if 0 < #pair[2] then
        lines[#lines + 1] = text(pair[1])
        lines[#lines + 1] = table.concat(pair[2], sep)
        block.loot[#block.loot + 1] = {
          name = lines[#lines - 1],
          value = lines[#lines]
        }
      end
    end
    if #all == 0 and #chance == 0 then
      lines[#lines + 1] = text("bestiaryEmpty")
      block.copy = lines[#lines]
    end
  end
end

function Bestiary.detail(session, book, row)
  local text = book.text
  local monster = session.data.config.monsters[row.beast]
  local attributes = {}
  for _, pair in ipairs({
    {
      "weakness",
      "encounterWeak"
    },
    {
      "resist",
      "encounterResist"
    }
  }) do
    local element = pair[1] == "weakness" and book.opponent and book.opponent.weakness or monster[pair[1]]
    if element and element ~= "none" then
      local immune = pair[1] == "resist" and monster.resistance and monster.resistance[element] == 100
      attributes[#attributes + 1] = immune and text(element) .. " " .. text("enemyImmune") or text(pair[2], {
        element = text(element)
      })
    end
  end
  local lines = {}
  if 0 < #attributes then
    lines[#lines + 1] = table.concat(attributes, "\227\128\128")
  end
  lines[#lines + 1] = text("beastSkills")
  local blocks = {
    {
      heading = lines[#lines]
    }
  }
  local moves = book.skills(row.beast, J.array(row.entries))
  for _, pair in J.iter(moves) do
    lines[#lines + 1] = text("quotedName", {
      name = pair[1]
    })
    local first = #lines + 1
    for _, value in J.iter(pair[2]) do
      lines[#lines + 1] = value
    end
    blocks[#blocks + 1] = {
      label = lines[first - 1],
      copy = table.concat(lines, "\n", first),
      card = true
    }
  end
  if not book.opponent then
    lines[#lines + 1] = text("beastDrops")
    blocks[#blocks + 1] = {
      heading = lines[#lines]
    }
    drops(text, row.entries, lines, blocks)
  end
  return {
    title = row.title,
    beast = row.beast,
    body = table.concat(lines, "\n"),
    name = row.title,
    attributes = table.concat(attributes, "\227\128\128"),
    blocks = blocks
  }
end

return Bestiary
