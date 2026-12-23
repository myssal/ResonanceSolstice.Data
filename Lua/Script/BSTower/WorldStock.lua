local Map = require("BSTower/Map")
local Data = require("BSTower/Data")
local Lesson = require("BSTower/WorldLesson")
local Prison = require("BSTower/WorldPrison")
local Stock = {}

local function has(list, v)
  for _, x in ipairs(list or {}) do
    if x == v then
      return true
    end
  end
  return false
end

local function copy(t)
  local r = {}
  for k, v in pairs(t) do
    r[k] = v
  end
  return r
end

local function view(world, f)
  return setmetatable({
    floor = function()
      return f
    end
  }, {__index = world})
end

local function near(f, p)
  local result = {}
  for _, n in ipairs(Lesson.neighbors(p)) do
    if f.grid[n + 1].kind ~= "wall" then
      result[#result + 1] = n
    end
  end
  return result
end

local function freeSeat(w, p, kind, avoid)
  local f = w:floor()
  local t = f.grid[p + 1]
  return t.kind == "empty" and not t.visit and not t.decoration and not t.under and not t.rail and p ~= avoid and p ~= f.start and p ~= f.exit and not t.openGate and not t.prisonGate and (not t.landing or w.floorLoot[kind] and w:covering(p)) and not Lesson.reserved(w, p, kind)
end

local function stockTile(f, p, t)
  if f.grid[p + 1].landing then
    t = copy(t)
    t.landing = true
  end
  f.grid[p + 1] = t
end

function Stock.place(w, item, avoid, keepAlcove)
  local f = w:floor()
  local g = f.grid
  
  local function fits(p)
    return item.kind ~= "enemy" or w:enemyFits(p, item.type)
  end
  
  local function free(p)
    return freeSeat(w, p, item.kind, avoid) and fits(p)
  end
  
  local function canCarve(p)
    return g[p + 1].kind == "wall" and not Lesson.reserved(w, p) and fits(p) and (not keepAlcove or not has(near(f, p), keepAlcove))
  end
  
  local function alcove(p)
    local n = near(f, p)
    return #n == 1 and not has({
      "up",
      "down",
      "door",
      "sealedChest",
      "doll",
      "merchant"
    }, g[n[1] + 1].kind) and not w.extraNpc[g[n[1] + 1].kind]
  end
  
  local function first(check)
    for p = 0, 63 do
      if check(p) then
        return p
      end
    end
  end
  
  local p
  if item.kind == "merchant" or item.kind == "doll" or w.extraNpc[item.kind] then
    p = first(function(n)
      return free(n) and alcove(n)
    end) or first(function(n)
      return canCarve(n) and alcove(n)
    end)
  end
  p = p or first(function(n)
    return free(n) and not has(f.route, n)
  end) or first(free) or first(function(n)
    return canCarve(n) and #near(f, n) == 1
  end)
  if not p then
    local locks = {}
    for i, t in ipairs(g) do
      if t.kind == "door" then
        local door = i - 1
        local _, reach = Map.floorRegion(f.start, function(n)
          return n ~= door and g[n + 1].kind ~= "wall"
        end)
        locks[#locks + 1] = {door = door, reached = reach}
      end
    end
    p = first(function(n)
      if not canCarve(n) then
        return false
      end
      local sides = near(f, n)
      if #sides == 0 then
        return false
      end
      for _, lock in ipairs(locks) do
        local outside, inside = false, false
        for _, q in ipairs(sides) do
          if q ~= lock.door then
            if lock.reached[q] then
              outside = true
            else
              inside = true
            end
          end
        end
        if outside and inside then
          return false
        end
      end
      return true
    end)
  end
  if not p then
    error("No available stock tile on floor " .. f.index)
  end
  stockTile(f, p, item)
end

local function bookSpace(data, f)
  local n = 0
  for _, t in ipairs(f.grid) do
    if t.kind == "book" or t.drop and t.drop.kind == "book" then
      n = n + 1
    end
  end
  return n < data.config.depth.floorBookLimit
end

local function magicPopulate(w, f, catalog)
  if f.terminalRoom == "mary" or f.terminalRoom == "parlor" or f.grid[f.exit + 1].kind == "mabel" then
    return
  end
  local road = {}
  for i = 2, #f.route - 1 do
    road[#road + 1] = f.route[i]
  end
  
  local function put(t, preferred, early)
    local choices = {}
    for _, p in ipairs(preferred) do
      if freeSeat(w, p, t.kind) then
        choices[#choices + 1] = p
      end
    end
    if #choices == 0 then
      for p = 0, 63 do
        if freeSeat(w, p, t.kind) then
          choices[#choices + 1] = p
        end
      end
    end
    if #choices == 0 then
      Stock.place(w, t)
      return
    end
    stockTile(f, choices[early and 1 or #choices // 2 + 1], t)
  end
  
  for _, book in ipairs(catalog[f.index] or {}) do
    if book.original and bookSpace(w.data, f) then
      put({
        kind = "book",
        book = book.id
      }, road, true)
    end
  end
  local colors = w.data.config.campaign[f.index + 1].orbStock or {}
  local count = math.min(#colors, f.index < w.data.config.depth.orbStartDepth and 3 or 5)
  local placed = 0
  for _, t in ipairs(f.grid) do
    if t.kind == "orb" or t.drop and t.drop.kind == "orb" then
      placed = placed + 1
    end
  end
  for i = placed + 1, count do
    put({
      kind = "orb",
      element = colors[i],
      amount = 1
    }, f.orbSeats or road, f.orbSeats or i == 1)
  end
  f.groundOrbsStocked, f.campSupplyVersion = true, 2
end

local function bookCatalog(data)
  local perFloor, available = {}, {}
  for _, spell in ipairs(data.config.recipes) do
    if Prison.worldRecipe(data, spell) then
      local depth = Prison.bookDepth(data, spell) - 1
      local list = perFloor[depth] or {}
      perFloor[depth] = list
      list[#list + 1] = {
        id = spell.id,
        original = has(data.catalog.migrations.stock.originalRecipes, spell.id)
      }
      if 0 < (data.config.distribution.rewards.bookWeight[spell.id] or 0) then
        available[#available + 1] = {
          id = spell.id,
          floor = #spell.sequence <= 3 and 0 or depth
        }
      end
    end
  end
  return perFloor, available
end

function Stock.populateMagic(w)
  local s, data = w.state, w.data
  assert(not s.combatVersion and not s.learned and not s.orbs, "Expected a new campaign candidate")
  local cfg = data.config
  local perFloor = bookCatalog(data)
  if cfg.fixedSpellPower then
    s.fixedSpellPower = true
  end
  s.critChance, s.critDamage = cfg.vitality.initialCrit, cfg.vitality.initialCritDamage
  s.bossBalanceVersion = 1
  local capacity = data.catalog.rules.orbColumns
  local count = capacity * capacity - capacity
  s.orbCapacity = capacity
  local start = cfg.depth.orbCaseStartDepth
  local last = cfg.depth.orbCaseEndDepth or start + count - 1
  for i = 0, count - 1 do
    local j = start + 1 + math.floor(i * (last - start) / math.max(1, count - 1) + 0.5)
    if j >= #s.floors then
      break
    end
    local f = s.floors[j]
    local vw = view(w, f)
    local stocked = false
    for _, t in ipairs(f.grid) do
      if t.kind == "orbCase" then
        stocked = true
        break
      end
    end
    if not stocked then
      local occupied = f.index == s.floor and s.pos or nil
      local spot
      for i = #f.route, 1, -1 do
        if freeSeat(vw, f.route[i], "orbCase", occupied) then
          spot = f.route[i]
          break
        end
      end
      if not spot then
        for p = 0, 63 do
          if freeSeat(vw, p, "orbCase", occupied) then
            spot = p
            break
          end
        end
      end
      if spot then
        stockTile(f, spot, {kind = "orbCase"})
      else
        Stock.place(vw, {kind = "orbCase"}, occupied)
      end
    end
  end
  s.orbDepthVersion = last + 1 < #s.floors and 3 or "expanding25"
  s.orbs, s.learned = Data.decode("[]"), Data.decode("[]")
  for _, f in ipairs(s.floors) do
    magicPopulate(view(w, f), f, perFloor)
  end
  s.combatVersion = 3
end

local function populateTreasure(w, f, catalog, available)
  if f.terminalRoom == "parlor" or f.terminalRoom == "mary" then
    return
  end
  local s, cfg = w.state, w.data.config
  local g = f.grid
  
  local function add(t)
    if t.kind == "book" and not bookSpace(w.data, f) then
      return
    end
    if t.kind == "goldChest" and f.vaultRoom and g[f.vaultRoom.shelf + 1].kind == "woodChest" then
      t.vaultLoot = true
      g[f.vaultRoom.shelf + 1] = t
      return
    end
    Stock.place(w, t, s.floor == f.index and s.pos or -1)
  end
  
  for _, book in ipairs(catalog[f.index] or {}) do
    if not book.original and not has(s.learned, book.id) then
      local seen = false
      for _, t in ipairs(g) do
        if t.book == book.id then
          seen = true
          break
        end
      end
      if not seen then
        add({
          kind = "book",
          book = book.id
        })
      end
    end
  end
  if f.index == 0 then
    local found = false
    for _, t in ipairs(g) do
      if t.kind == "book" then
        found = true
        break
      end
    end
    if not found then
      for _, book in ipairs(available) do
        if 0 >= book.floor and not has(s.learned, book.id) then
          add({
            kind = "book",
            book = book.id
          })
          break
        end
      end
    end
  end
  for _, kind in ipairs({"goldChest", "woodChest"}) do
    if has(cfg.loot.chests[kind].floors, f.index + 1) then
      add({kind = kind})
    end
  end
  if has(cfg.loot.merchant.floors, f.index + 1) and not (w.data.catalog.rules.npcFloorEvents.merchant or {})[tostring(f.index + 1)] then
    add({kind = "merchant"})
  end
  f.dollTaken = false
  if has(cfg.loot.doll.floors, f.index + 1) then
    add({kind = "doll"})
  end
end

function Stock.populateTreasure(w)
  local s, data = w.state, w.data
  assert(not s.treasureVersion and s.combatVersion == 3, "Expected a new magic inventory")
  local cfg = data.config
  local catalog, available = bookCatalog(data)
  for _, id in ipairs(Data.objectKeys(data.catalog.rules.starterBooks)) do
    s.learned[#s.learned + 1] = id
  end
  s.starOrbBoxes, s.largeTonics, s.goldenMead, s.watches = 0, 0, 0, 0
  local bossGear = {
    cuirass = true,
    wingRing = true,
    lastQuill = true,
    bellThorn = true,
    nightSkyHelm = true,
    jackGun = true,
    playwrightHood = true,
    leafRing = true,
    wyvernSword = true,
    uchigatana = true
  }
  local limited = {}
  for _, gear in ipairs(cfg.loot.gear) do
    if gear.corpseOnly or gear.shopOnly or gear.upgradeFrom or gear.id == "dollShield" or (cfg.loot.chests.sealedChest.rareEquipmentRates or {})[gear.id] ~= nil then
      limited[gear.id] = true
    end
    if gear.boss then
      bossGear[gear.id] = true
    end
  end
  for _, m in pairs(cfg.monsters) do
    if not m.noLoot then
      for _, id in ipairs(m.prizeGear or {}) do
        bossGear[id] = true
      end
      if m.bossMoves or m.catalogRole == "boss" then
        for _, row in ipairs(m.extraDrops or {}) do
          if row.chance == 100 and 1 <= row.min then
            bossGear[row.id] = true
          end
        end
      end
    end
  end
  for _, f in ipairs(s.floors) do
    for _, t in ipairs(f.grid) do
      if limited[t.reward] or bossGear[t.reward] and (not t.prisonLoot or t.reward ~= "lastQuill") then
        t.reward = nil
      end
      if t.drop and (limited[t.drop.reward] or bossGear[t.drop.reward]) then
        t.drop = nil
      end
    end
  end
  s.abyssKnightHelmLoot, s.starterHeadgear = true, true
  s.gearBag = Data.decode(cfg.earlyLootVersion and "[]" or "[\"whiteHeadband\"]")
  s.equipped = {
    weapon = Data.null,
    armor = Data.null,
    head = Data.null,
    ring = Data.null
  }
  s.tonics, s.maskCloudLibrary, s.bloodBloomLibrary, s.soulArrowLibrary = 0, 2, true, true
  for _, f in ipairs(s.floors) do
    if f.terminalRoom ~= "parlor" and f.grid[f.exit + 1].kind ~= "mabel" then
      populateTreasure(view(w, f), f, catalog, available)
    end
  end
  s.armoryVersion, s.academyLibrary, s.schoolLibrary, s.elementBookVersion, s.gunLootVersion, s.treasureVersion = 1, true, true, 8, 1, 1
end

Stock.freeSeat = freeSeat
Stock.stockTile = stockTile

local function vitalityTile(w, item, emptyOnly)
  local s, f = w.state, w:floor()
  local g = f.grid
  local dist = {
    [f.start] = 0
  }
  Map.floorRegion(f.start, function(n, from)
    if g[n + 1].kind ~= "wall" and not has({
      "merchant",
      "doll",
      "altar"
    }, g[n + 1].kind) then
      dist[n] = dist[from] + 1
      return true
    end
  end)
  
  local function free(p)
    return not Lesson.reserved(w, p, item.kind) and p ~= f.start and p ~= f.exit and (s.floor ~= f.index or s.pos ~= p) and (not has(f.route, p) or w.floorLoot[item.kind] and w:covering(p))
  end
  
  local rank = {empty = 1, wall = 2}
  if not emptyOnly then
    rank.orb, rank.book, rank.woodChest, rank.goldChest = 3, 4, 5, 6
  end
  local best, priority, reach = nil, math.huge, -1
  for i, t in ipairs(g) do
    local p = i - 1
    if rank[t.kind] and free(p) then
      local ns = near(f, p)
      if #ns == 1 and dist[ns[1]] and not has({
        "door",
        "merchant",
        "doll",
        "altar",
        "sealedChest"
      }, g[ns[1] + 1].kind) and (priority > rank[t.kind] or rank[t.kind] == priority and reach < dist[ns[1]]) then
        best, priority, reach = p, rank[t.kind], dist[ns[1]]
      end
    end
  end
  if best then
    local stock = g[best + 1]
    if stock.kind ~= "empty" and stock.kind ~= "wall" then
      Stock.place(w, stock, s.floor == f.index and s.pos or -1, best)
    end
    stockTile(f, best, item)
    return
  end
  if emptyOnly then
    for i, t in ipairs(g) do
      local p = i - 1
      if Lesson.plain(t) and dist[p] and free(p) and w:anchor(p) == p then
        for _, n in ipairs(near(f, p)) do
          local k = g[n + 1].kind
          if not has({
            "door",
            "merchant",
            "livia",
            "doll",
            "altar",
            "sealedChest"
          }, k) and not w.extraNpc[k] then
            stockTile(f, p, item)
            return
          end
        end
      end
    end
    return
  end
  if f.bossRoom then
    for p = 0, 63 do
      if free(p) and dist[p] and freeSeat(w, p, item.kind) then
        stockTile(f, p, item)
        return
      end
    end
  end
  for i, t in ipairs(g) do
    local p = i - 1
    if free(p) and (t.kind == "potion" or t.kind == "gem") and not t.vaultLoot and not t.prisonLoot then
      local ns = near(f, p)
      if #ns == 1 and dist[ns[1]] and not has({
        "door",
        "merchant",
        "doll",
        "altar",
        "sealedChest"
      }, g[ns[1] + 1].kind) then
        local side = Map.floorRegion(p, function(n)
          return g[n + 1].kind ~= "wall" and g[n + 1].kind ~= "door"
        end)
        for _, n in ipairs(side) do
          if free(n) and Lesson.plain(g[n + 1]) then
            g[n + 1], g[p + 1] = t, item
            return
          end
        end
      end
    end
  end
  error("No available vitality tile on floor " .. f.index)
end

function Stock.populateAltar(w, f, emptyOnly)
  local settings = w.data.config.vitality.altar
  if not has(settings.floors, f.index + 1) then
    return
  end
  for _, t in ipairs(f.grid) do
    if t.kind == "altar" then
      return
    end
  end
  vitalityTile(view(w, f), {
    kind = "altar",
    gain = settings.gain,
    used = false
  }, emptyOnly)
end

function Stock.fragmentFloors(w)
  local fragment = w.data.config.vitality.fragment
  local anchors = {
    table.unpack(fragment.floors)
  }
  table.sort(anchors)
  if fragment.spread ~= 1 then
    return anchors
  end
  local plan, roll = {}, Map.rng(w.state.seed ~ 1198679397)
  for i, d in ipairs(anchors) do
    local prev, nextDepth = plan[i - 1], anchors[i + 1]
    local gap = 1 < i and d - anchors[i - 1] or 0
    local lo = math.max(1, d - 1, prev and prev + (3 <= gap and 2 or 1) or 1)
    local hi = math.min(#w.data.config.campaign - 1, d + 1)
    if nextDepth then
      hi = math.min(hi, nextDepth - (3 <= nextDepth - d and 2 or 1))
    end
    if gap == 3 then
      hi = math.min(hi, prev + 4)
    end
    plan[i] = lo + math.floor(roll() * (hi - lo + 1))
  end
  return plan
end

function Stock.populateVitality(w)
  local fragmentFloors = Stock.fragmentFloors(w)
  local s = w.state
  local settings = w.data.config.vitality
  assert(not s.vitalityVersion and s.treasureVersion == 1 and s.maxHp, "Expected a new treasure inventory")
  for _, f in ipairs(s.floors) do
    if f.terminalRoom ~= "parlor" and f.terminalRoom ~= "mary" and f.grid[f.exit + 1].kind ~= "mabel" then
      if has(fragmentFloors, f.index + 1) then
        vitalityTile(view(w, f), {
          kind = "soulFragment",
          gain = settings.fragment.gain
        }, false)
      else
        Stock.populateAltar(w, f, false)
      end
    end
  end
  s.vitalityVersion = 1
end

local function bookFloor(data, b)
  return #b.sequence <= 3 and 0 or Prison.bookDepth(data, b) - 1
end

local function prizeBook(data, index, t)
  local cfg = data.config
  local m = cfg.monsters[t.type]
  local tier = m.bossMoves and m.bookMaxTier or m.guardianBookMaxTier or m.bookMaxTier
  local best, element, starter
  for _, b in ipairs(cfg.recipes) do
    if data.catalog.rules.starterBooks[b.id] and b.sequence[1] == m.dropElement and not starter then
      starter = b
    end
    if not b.randomOnly and Prison.worldRecipe(data, b) and index >= bookFloor(data, b) and tier >= #b.sequence then
      if b.id == m.prizeBook then
        return b
      end
      
      local function ahead(old)
        return not old or #b.sequence > #old.sequence or #b.sequence == #old.sequence and bookFloor(data, b) > bookFloor(data, old)
      end
      
      if ahead(best) then
        best = b
      end
      if b.sequence[1] == m.dropElement and ahead(element) then
        element = b
      end
    end
  end
  return element or best or starter
end

local function victoryBookPool(w, f, t)
  local cfg, s = w.data.config, w.state
  local m = cfg.monsters[t.type]
  if m.noLoot or t.ashSpirit then
    return {}
  end
  if m.prizeSpells then
    local rewards = {}
    for _, id in ipairs(m.prizeSpells) do
      for _, book in ipairs(cfg.recipes) do
        if book.id == id then
          rewards[#rewards + 1] = book
          break
        end
      end
    end
    return rewards
  end
  if t.type == "mimic" or t.bellGuard and t.type == "knight" and not t.guardian and not t.ashTrial and not m.bossMoves then
    return {}
  end
  local geared = false
  for _, gear in ipairs(cfg.loot.gear) do
    if gear.boss == t.type and (t.guardian or m.bossMoves) then
      geared = true
      break
    end
  end
  local guardian = cfg.campaign[f.index + 1] and cfg.campaign[f.index + 1].boss
  local fixedBook = t.guardian and t.exit and not t.ashTrial and guardian and guardian.type == t.type and guardian.fixedBook or m.fixedBook
  local pool = {}
  if geared and t.type ~= "knight" or not geared and (t.guardian or t.ashTrial or fixedBook) then
    local primary
    for _, b in ipairs(cfg.recipes) do
      if fixedBook and b.id == fixedBook then
        primary = b
        break
      end
      if not fixedBook and b.id ~= "soulArrow" and b.boss == t.type and (b.id ~= "blackSlash" or t.guardian and not t.ashTrial and (f.index == b.floor or s.bossCadenceVersion == 0 and f.index == 17 or s.bossProgressionVersion ~= 1 and (f.index == 12 or f.index == 13) and not t.exit)) then
        primary = b
        break
      end
    end
    if primary and fixedBook and (primary.id == "soulArrow" or Prison.shopLesson(w.data, primary)) then
      primary = prizeBook(w.data, f.index, t)
    end
    if primary then
      local list = {primary}
      if t.type == "stormLord" then
        for _, b in ipairs(cfg.recipes) do
          if b.boss == t.type and b.id ~= primary.id and b.id ~= "soulArrow" then
            list[#list + 1] = b
          end
        end
      end
      for _, b in ipairs(list) do
        local tier = #b.sequence
        local start = tier <= 3 and 1 or cfg.depth["bookTier" .. tier .. "Depth"] or math.huge
        if b == primary and fixedBook or start <= f.index + 1 and (tier <= 3 or m.bossMoves or t.guardian) then
          pool[#pool + 1] = b
        end
      end
    end
  end
  if #pool == 0 and not t.ashSpirit and (t.guardian or t.ashTrial or m.bossMoves) then
    local gear = m.prizeGear and t.type ~= "sleepGod" and t.type ~= "dullEagle" or false
    for _, g in ipairs(cfg.loot.gear) do
      local awarded
      if geared and t.type ~= "knight" then
        awarded = (not t.drop or not t.drop.ambushCleared) and not t.bellGuard and t.type ~= "ashMabel" and not g.shopOnly and not g.upgradeFrom and g.boss == t.type and (g.id ~= "lastQuill" or t.prisonLord and f.index >= 14)
      else
        awarded = g.enemyDrop == t.type and (g.floor == f.index + 1 or g.dropFromFloor and g.floor <= f.index + 1)
      end
      if awarded and (t.type ~= "dullEagle" or g.id ~= "wingRing") then
        gear = true
        break
      end
    end
    if not gear then
      local b = prizeBook(w.data, f.index, t)
      if b then
        pool[1] = b
      end
    end
  end
  return pool
end

local function replacementOrb(w, f, t, p)
  local cfg = w.data.config
  local weights = cfg.distribution.rewards.spentBook
  local seed = (w.state.seed ~ (f.index + 1) * 73513 ~ (p + 1) * 2654435761 ~ 37514456251) & 4294967295
  local roll = (seed * 1664525 + 1013904223 & 4294967295) / 4.294967296E9
  local total = 0
  for _, e in ipairs(w.data.catalog.rules.elements) do
    total = total + weights[e]
  end
  local remaining = roll * total
  local element = Data.null
  for _, e in ipairs(w.data.catalog.rules.elements) do
    remaining = remaining - weights[e]
    if remaining < 0 then
      element = e
      break
    end
  end
  local tile = copy(t)
  tile.book, tile.choices = nil, nil
  tile.kind, tile.element, tile.amount, tile.bookOrb = "orb", element, 1, true
  return tile
end

local function bookSpaceOnFloor(w, f)
  local s, cfg = w.state, w.data.config
  local list, reserved = {}, {}
  for _, g in ipairs({
    f.grid,
    (f.owlRoom or {}).grid
  }) do
    for i, t in ipairs(g) do
      local b = t.kind == "book" and t or t.drop
      if b and b.kind == "book" and not b.maidenBook then
        list[#list + 1] = {
          g = g,
          i = i,
          t = t,
          b = b,
          order = #list + 1
        }
      end
      if t.kind == "enemy" and not t.lootClaimed then
        local m = cfg.monsters[t.type]
        if not t.ashSpirit and (t.guardian or t.ashTrial or m.bossMoves) or m.fixedBook then
          for n = 1, m.randomPrizeSpells or 0 do
            reserved[t.type .. ":" .. n] = true
          end
          for _, spell in ipairs(victoryBookPool(w, f, t)) do
            local chance = m.prizeSpells and 100 or (m.namedDropChances or {})[spell.id] or cfg.distribution.rewards.namedChance
            if not has(s.learned, spell.id) and 0 < chance then
              reserved[spell.id] = true
            end
          end
        end
      end
    end
  end
  local remaining = cfg.depth.floorBookLimit - (f.booksFound or 0)
  for _ in pairs(reserved) do
    remaining = remaining - 1
  end
  return list, remaining
end

function Stock.randomBookPool(w, f, index)
  local list, remaining = bookSpaceOnFloor(w, f)
  local s, cfg = w.state, w.data.config
  local pool = {}
  if remaining <= #list then
    return pool
  end
  for _, b in ipairs(cfg.recipes) do
    local weight = cfg.distribution.rewards.bookWeight[b.id] or 0
    if 0 < weight and Prison.worldRecipe(w.data, b) and bookFloor(w.data, b) <= (index or f.index) and not has(s.learned, b.id) then
      pool[#pool + 1] = {
        id = b.id,
        weight = weight
      }
    end
  end
  return pool
end

function Stock.limitBooks(w, f)
  local s, cfg = w.state, w.data.config
  local list, remaining = bookSpaceOnFloor(w, f)
  if #list == 0 then
    return
  end
  local limit = cfg.depth.floorBookLimit
  if f.index <= math.max(s.floor, s.deepest or 0) then
    local available = {}
    for i = #list, 1, -1 do
      local x = list[i]
      local index = Prison.rewardFloor(w.data, f, x.i - 1, x.b)
      if available[index] == nil then
        available[index] = false
        if limit > (f.booksFound or 0) then
          for _, b in ipairs(cfg.recipes) do
            if index >= bookFloor(w.data, b) and 0 < (cfg.distribution.rewards.bookWeight[b.id] or 0) and not has(s.learned, b.id) and Prison.worldRecipe(w.data, b) then
              available[index] = true
              break
            end
          end
        end
      end
      if not available[index] then
        table.remove(list, i)
        if not x.b.choices then
          local reward = replacementOrb(w, f, x.b, x.i - 1)
          if x.t == x.b then
            x.g[x.i] = reward
          else
            x.t.drop = reward
          end
        end
      end
    end
  end
  
  local function priority(b)
    return (b.prisonLoot or b.vaultLoot) and 2 or b.choices and #b.choices > 0 and 1 or 0
  end
  
  table.sort(list, function(a, b)
    local x, y = priority(a.b), priority(b.b)
    if x ~= y then
      return x > y
    end
    return a.order < b.order
  end)
  for i = math.max(0, remaining) + 1, #list do
    local x = list[i]
    if x.t ~= x.b then
      x.t.drop = nil
    else
      x.g[x.i] = x.t.landing and {kind = "empty", landing = true} or {kind = "empty"}
    end
  end
end

Stock.victoryBookPool = victoryBookPool
Stock.replacementOrb = replacementOrb

function Stock.bookChoices(data, world, p)
  local state, config = world.state, data.config
  local offers, candidates, eligible, seen = {}, {}, {}, {}
  local tile = world:tile(p)
  if tile and tile.maidenBook then
    for _, id in ipairs(state.learned or {}) do
      if id == "starRain" then
        return offers
      end
    end
    return {"starRain"}
  end
  if (world:floor().booksFound or 0) >= config.depth.floorBookLimit then
    return offers
  end
  for _, id in ipairs(state.learned or {}) do
    seen[id] = true
  end
  local weights = config.distribution.rewards.bookWeight
  local index = Prison.rewardFloor(data, world:floor(), p, tile)
  for _, row in ipairs(config.recipes) do
    if not seen[row.id] and Prison.worldRecipe(data, row) and index >= bookFloor(data, row) and 0 < (weights[row.id] or 0) then
      eligible[row.id] = true
    end
  end
  for _, id in ipairs(world:tile(p).choices or {}) do
    if eligible[id] and #offers < 3 then
      offers[#offers + 1] = id
      eligible[id] = nil
    end
  end
  for _, row in ipairs(config.recipes) do
    if eligible[row.id] then
      candidates[#candidates + 1] = row.id
    end
  end
  local seed = (state.seed ~ (state.floor + 1) * 73513 ~ (p + 1) * 2654435761) & 4294967295
  
  local function roll()
    seed = seed * 1664525 + 1013904223 & 4294967295
    return seed / 4294967296
  end
  
  local weighted = false
  for _, id in ipairs(candidates) do
    if weights[id] ~= weights[candidates[1]] then
      weighted = true
      break
    end
  end
  if weighted then
    while 0 < #candidates and #offers < 3 do
      local total = 0
      for _, id in ipairs(candidates) do
        total = total + weights[id]
      end
      local sample = roll() * total
      for i, id in ipairs(candidates) do
        sample = sample - weights[id]
        if sample < 0 then
          offers[#offers + 1] = table.remove(candidates, i)
          break
        end
      end
    end
  else
    for i = #candidates, 2, -1 do
      local j = math.floor(roll() * i) + 1
      candidates[i], candidates[j] = candidates[j], candidates[i]
    end
    for i = 1, math.min(3 - #offers, #candidates) do
      offers[#offers + 1] = candidates[i]
    end
  end
  return offers
end

return Stock
