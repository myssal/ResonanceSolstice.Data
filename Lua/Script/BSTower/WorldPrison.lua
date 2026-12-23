local Map = require("BSTower/Map")
local Data = require("BSTower/Data")
local Prison = {}

local function has(values, needle)
  for _, v in ipairs(values or {}) do
    if v == needle then
      return true
    end
  end
  return false
end

local function appendUnique(list, p)
  if not has(list, p) then
    list[#list + 1] = p
  end
end

local function find(g, condition)
  for i, t in ipairs(g) do
    if condition(t, i - 1) then
      return i - 1
    end
  end
end

local function blank(layout)
  local g = {}
  for c in layout:gmatch(".") do
    g[#g + 1] = {
      kind = c == "#" and "wall" or "empty"
    }
  end
  return g
end

local function shopLesson(data, spell)
  if data.catalog.rules.shopOwners[spell.id] == Data.null then
    return false
  end
  local loot = data.config.loot
  if loot.merchant.randomLesson and has(loot.merchant.randomLesson.spells, spell.id) then
    return true
  end
  local vendors = {
    "merchant",
    "livia",
    "mabelRest",
    table.unpack(data.catalog.rules.extraNpcIds)
  }
  for _, vendor in ipairs(vendors) do
    local owner = loot[vendor]
    if owner and (vendor ~= "merchant" or not owner.randomLesson) then
      local custom = (owner.shop or {})[spell.id]
      if custom ~= nil then
        if type(custom) == "number" then
          return true
        end
      elseif vendor == "merchant" and spell.forSale or vendor == "livia" and has(owner.lessons, spell.id) or vendor == "mabelRest" and spell.mabelLesson then
        return true
      end
    end
  end
  return false
end

function Prison.worldRecipe(data, spell)
  if not spell or not spell.id then
    return false
  end
  for _, m in pairs(data.config.monsters) do
    if not m.noLoot and (m.fixedBook == spell.id or has(m.prizeSpells, spell.id)) then
      return false
    end
  end
  for _, f in ipairs(data.config.campaign) do
    if f.boss and f.boss.fixedBook == spell.id then
      return false
    end
  end
  return not spell.acquisitionPending and not spell.karlOnly and not spell.crowOnly and not spell.maidenOnly and not spell.boss and spell.id ~= "soulArrow" and spell.id ~= "spellblade" and not data.catalog.rules.starterBooks[spell.id] and not shopLesson(data, spell)
end

Prison.shopLesson = shopLesson

function Prison.bookDepth(data, spell)
  local len = #spell.sequence
  return math.max(spell.floor + 1, len <= 3 and 1 or data.config.depth["bookTier" .. len .. "Depth"] or math.huge)
end

function Prison.rewardFloor(data, f, p, tile)
  local index = f.index
  local boss = (data.config.campaign[index + 1] or {}).boss
  if not (f.owlRoom and boss) or boss.type ~= "owl" or not boss.challengeDepth then
    return index
  end
  local center = f.owlRoom.boss
  local inside = 0 <= p and 1 >= math.abs(p % 8 - center % 8) and p // 8 <= center // 8 and p // 8 >= center // 8 - 2
  return (inside or tile and tile.prisonLoot) and boss.challengeDepth - 1 or index
end

local function prisonBooks(data, index, preferred, positions, seed)
  local cfg, rules = data.config, data.catalog.rules
  local result, reserved, available, road = {}, {}, {}, {}
  for _, id in ipairs(preferred) do
    reserved[id] = true
  end
  for _, spell in ipairs(cfg.recipes) do
    local len = #spell.sequence
    if Prison.worldRecipe(data, spell) then
      local unlock = len <= 3 and 1 or Prison.bookDepth(data, spell)
      if unlock <= index + 1 then
        if spell.category == "magicBooks" then
          available[#available + 1] = spell.id
        end
        if 0 < (cfg.distribution.rewards.bookWeight[spell.id] or 0) then
          road[#road + 1] = spell.id
        end
      end
    end
  end
  for i, id in ipairs(preferred) do
    local replacement
    if has(available, id) then
      replacement = id
    else
      for _, book in ipairs(available) do
        if not reserved[book] then
          replacement = book
          break
        end
      end
    end
    if replacement then
      reserved[replacement] = true
    end
    replacement = replacement or road[1]
    if replacement then
      result[i] = {kind = "book", book = replacement}
    else
      local r = ((seed or 0) ~ (index + 1) * 73513 ~ (positions[i] + 1) * 2654435761 ~ 37514456251) & 4294967295
      r = (r * 1664525 + 1013904223 & 4294967295) / 4.294967296E9
      local weights, total = cfg.distribution.rewards.spentBook, 0
      for _, e in ipairs(rules.elements) do
        total = total + weights[e]
      end
      local roll = r * total
      local tile = {
        kind = "orb",
        amount = 1,
        bookOrb = true
      }
      for _, e in ipairs(rules.elements) do
        roll = roll - weights[e]
        if roll < 0 then
          tile.element = e
          break
        end
      end
      result[i] = tile
    end
  end
  return result
end

function Prison.owl(data, f, guardian, seed, around)
  local cfg = data.config
  local d = data.catalog.portDefaults.prison
  local s = (cfg.portSettings or {}).prison or {}
  local boss, gate = s.prisonBoss or d.prisonBoss, s.prisonGate or d.prisonGate
  local approach = s.prisonApproach or d.prisonApproach
  local g = f.grid
  if g[approach + 1].kind ~= "empty" or not Map.path(g, f.start, approach, function(t, p)
    return t.kind ~= "wall" and t.kind ~= "sealedChest" and (t.kind ~= "door" or has(f.route, p))
  end) then
    return false
  end
  f.owlRoom = {boss = boss, gate = gate}
  for p = 0, 31 do
    if p % 8 >= 4 then
      g[p + 1] = {
        kind = (p % 8 == 4 or 24 <= p) and "wall" or "empty"
      }
    end
  end
  local foe = guardian(cfg, f.index, "boss")
  foe.prisonLord, foe.exit, foe.first, foe.portalChallenge = true, false, 20, nil
  g[boss + 1], g[gate + 1], g[f.exit + 1] = foe, {
    kind = "door",
    color = "blood",
    prisonGate = true
  }, {kind = "up"}
  g[6], g[8] = {
    kind = "goldChest",
    reward = "cuirass",
    prisonLoot = true
  }, {
    kind = "goldChest",
    reward = "lastQuill",
    prisonLoot = true
  }
  g[14], g[16] = {
    kind = "sealedChest",
    prisonLoot = true
  }, {
    kind = "woodChest",
    reward = "tonic",
    quantity = 3,
    prisonLoot = true
  }
  local books = prisonBooks(data, Prison.rewardFloor(data, f, 21), cfg.distribution.rewards.prisonBooks, {21, 23}, seed)
  books[1].prisonLoot, books[2].prisonLoot = true, true
  g[22], g[24] = books[1], books[2]
  return true
end

local function widenDragon(data, f, around)
  local old, base = f.grid, blank("###.####.#...#.#.#...#.#..#..#.##.#.##.#")
  local g = {
    table.unpack(old)
  }
  for i, t in ipairs(base) do
    g[i] = t
  end
  local move = {
    [9] = 8,
    [17] = 16,
    [11] = 10,
    [27] = 19,
    [19] = 27
  }
  local taken, pending = {
    [3] = true,
    [11] = true,
    [33] = true,
    [38] = true
  }, {}
  if old[28].type == "kaiser" then
    taken[18], taken[20] = true, true
  end
  for p = 0, 39 do
    local t = old[p + 1]
    if t.kind ~= "wall" then
      local dest = move[p] or p
      if not taken[dest] and g[dest + 1].kind ~= "wall" then
        g[dest + 1] = t
        taken[dest] = true
      elseif t.kind ~= "empty" then
        pending[#pending + 1] = p
      end
    end
  end
  for _, p in ipairs(pending) do
    local n = find(g, function(t, i)
      return 40 <= i and t.kind == "empty" and not t.landing and not t.openGate
    end)
    n = n or find(g, function(t, i)
      if 48 <= i and t.kind == "wall" then
        for _, q in ipairs(around[i]) do
          if g[q + 1].kind ~= "wall" then
            return true
          end
        end
      end
    end)
    n = n or find(g, function(t, i)
      return i < 40 and not taken[i] and t.kind == "empty"
    end)
    assert(n, "Prison overflow")
    g[n + 1] = old[p + 1]
    taken[n] = true
  end
  local brass = find(g, function(t, p)
    return 44 <= p and p < 49 and t.kind == "empty" and not t.landing
  end)
  if brass then
    g[brass + 1] = {kind = "key", color = "gold"}
  end
  g[4], g[12], g[34], g[39] = {kind = "up"}, {kind = "empty", landing = true}, {kind = "door", color = "gold"}, {kind = "door", color = "blood"}
  for _, p in ipairs({16, 22}) do
    if g[p + 1].type == data.config.distribution.floors[f.index + 1].jailer then
      g[p + 1].gateKey = "blue"
    end
  end
  return g
end

local function straightenDragon(data, f, around)
  local old = widenDragon(data, f, around)
  local g = blank(table.concat({
    "##....##",
    ".#....#.",
    ".#....#.",
    ".#....#.",
    "..#.##..",
    "#.#..#.#",
    "........",
    "........"
  }))
  local move = {
    [10] = 2,
    [12] = 5,
    [14] = 15,
    [22] = 23,
    [30] = 31,
    [25] = 32,
    [18] = 26,
    [19] = 27,
    [20] = 28,
    [27] = 19,
    [28] = 20,
    [33] = 41,
    [38] = 46,
    [41] = 57,
    [42] = 44,
    [44] = 60,
    [45] = 53,
    [46] = 55
  }
  local taken, pending = {
    [26] = true,
    [28] = true,
    [29] = true
  }, {}
  for i, t in ipairs(old) do
    if t.kind ~= "wall" and (t.kind ~= "empty" or t.landing or t.openGate or t.approaches) then
      local p = i - 1
      local dest = move[p] or p
      if g[dest + 1].kind == "wall" or taken[dest] then
        pending[#pending + 1] = p
      else
        g[dest + 1] = t
        taken[dest] = true
      end
    end
  end
  for _, p in ipairs(pending) do
    local dest = find(g, function(t, i)
      return 48 <= i and t.kind == "empty" and not taken[i]
    end)
    assert(dest, "Prison overflow")
    g[dest + 1] = old[p + 1]
    taken[dest] = true
  end
  if g[28].type == "kaiser" then
    for _, p in ipairs({
      2,
      4,
      5,
      10,
      13
    }) do
      if g[p + 1].kind == "empty" then
        local book = prisonBooks(data, f.index, {
          data.config.distribution.rewards.dragonBook
        }, {p})[1]
        book.vaultLoot = true
        g[p + 1] = book
        break
      end
    end
  end
  local reserved = {}
  for i, t in ipairs(g) do
    local p = i - 1
    if p < 48 and t.kind == "wall" or has({
      3,
      11,
      19,
      26,
      27,
      28,
      29,
      35,
      41,
      43,
      46
    }, p) then
      reserved[#reserved + 1] = p
    end
  end
  f.grid, f.exit, f.route = g, 3, {
    59,
    51,
    43,
    44,
    43,
    35,
    27,
    19,
    11,
    3
  }
  f.vaultRoom = {
    guard = 27,
    gate = 35,
    shelf = 5,
    reserved = reserved
  }
  f.prisonLayoutVersion = 2
end

local function lockWings(data, f)
  local g = f.grid
  g[20], g[12], g[4] = g[12], {kind = "empty", landing = true}, {kind = "up"}
  f.exit, f.route = 3, {
    59,
    51,
    43,
    42,
    43,
    35,
    27,
    19,
    11,
    3
  }
  g[34], g[39] = {kind = "door", color = "gold"}, {kind = "door", color = "blood"}
  if g[18].type == data.config.distribution.floors[f.index + 1].jailer then
    g[18].gateKey = "blue"
  end
  for _, p in ipairs({
    45,
    53,
    54
  }) do
    if g[p + 1].kind == "empty" then
      g[p + 1] = {kind = "key", color = "gold"}
      break
    end
  end
  for p = 0, 39 do
    if g[p + 1].kind == "wall" then
      appendUnique(f.vaultRoom.reserved, p)
    end
  end
  appendUnique(f.vaultRoom.reserved, 33)
  appendUnique(f.vaultRoom.reserved, 38)
  f.prisonLayoutVersion = 2
end

local function tenthRooms(f)
  local g = f.grid
  for _, p in ipairs({
    48,
    55,
    56,
    63
  }) do
    if g[p + 1].kind == "wall" then
      g[p + 1] = {kind = "empty"}
    end
  end
  local shelves = {
    48,
    56,
    55,
    62,
    63,
    57,
    49,
    54,
    44,
    45,
    52,
    60
  }
  for _, p in ipairs({
    40,
    47,
    50,
    53,
    58,
    61
  }) do
    local t = g[p + 1]
    if t.kind ~= "wall" and (t.kind ~= "empty" or next(t, next(t))) then
      local dest
      for _, n in ipairs(shelves) do
        if g[n + 1].kind == "empty" and not next(g[n + 1], next(g[n + 1])) and (not dest or math.abs(n % 8 - p % 8) < math.abs(dest % 8 - p % 8)) then
          dest = n
        end
      end
      if not dest then
        return
      end
      g[dest + 1] = t
    end
    g[p + 1] = {kind = "wall"}
    appendUnique(f.vaultRoom.reserved, p)
  end
  f.tenthSideRooms = true
end

function Prison.central(data, index, enemy, guardian, service, around)
  local cfg, rules = data.config, data.catalog.rules
  local row, stock = cfg.campaign[index + 1], cfg.distribution.floors[index + 1]
  local g = blank(string.rep("#", 64))
  for _, p in ipairs({
    9,
    14,
    17,
    22,
    25,
    30,
    33,
    38,
    41,
    42,
    43,
    44,
    45,
    46,
    49,
    50,
    51,
    52,
    53,
    54,
    57,
    58,
    59,
    60,
    61,
    62,
    11,
    12,
    19,
    20,
    27,
    28,
    35
  }) do
    g[p + 1] = {kind = "empty"}
  end
  local color = row.routeKey == "blood" and "blood" or "gold"
  g[60], g[52].landing = {kind = "down"}, true
  g[28], g[36] = guardian(cfg, index, "boss"), {kind = "door", color = color}
  if row.vanguard then
    g[50] = guardian(cfg, index, "vanguard")
    g[50].gateKey = color
  else
    g[50] = {kind = "key", color = color}
  end
  g[42], g[43] = {kind = "lever"}, {
    kind = service(data, index) or "spring"
  }
  g[18], g[23] = enemy(cfg, index, stock.jailer), enemy(cfg, index, stock.jailer)
  if not row.vanguard and (row.routeEnemy or rules.defaultRouteGuards[index + 1]) == "mimic" then
    g[51] = enemy(cfg, index, "mimic")
  end
  g[10], g[15] = {kind = "potion"}, {kind = "gem", color = "red"}
  g[12], g[13] = {
    kind = "woodChest",
    reward = "tonic",
    quantity = 3,
    vaultLoot = true
  }, {kind = "woodChest", vaultLoot = true}
  local reserved = {}
  for p = 0, 39 do
    if p % 8 >= 2 and p % 8 <= 5 then
      reserved[#reserved + 1] = p
    end
  end
  reserved[#reserved + 1] = 43
  local f = {
    grid = g,
    index = index,
    start = 59,
    exit = 27,
    route = {
      59,
      51,
      43,
      42,
      43,
      35,
      27
    },
    bossRoom = "centralPrison",
    vaultRoom = {
      guard = 27,
      gate = 35,
      shelf = 12,
      reserved = reserved
    }
  }
  local boss = row.boss.type
  if has({
    "kaiser",
    "sleepGod",
    "blackGoat",
    "lakeGod",
    "oldKing",
    "ripperJack",
    "dullEagle"
  }, boss) then
    straightenDragon(data, f, around)
    g = f.grid
    if boss == "ripperJack" then
      f.jackArena = {
        18,
        19,
        20,
        21,
        26,
        27,
        28,
        29
      }
      g[19], g[21] = g[3], g[6]
      for _, p in ipairs({
        2,
        4,
        5,
        10,
        12,
        13
      }) do
        g[p + 1] = {kind = "wall"}
      end
      f.vaultRoom.shelf = 20
      g[64], g[58] = g[58], {kind = "empty"}
      f.vaultRoom.soloCells = {
        table.unpack(f.jackArena)
      }
      table.insert(f.vaultRoom.soloCells, 11)
      for _, p in ipairs({
        2,
        4,
        5,
        10,
        12,
        13,
        table.unpack(f.jackArena)
      }) do
        table.insert(f.vaultRoom.reserved, p)
      end
    end
    if boss == "dullEagle" and row.roomGuard then
      local p = find(g, function(t)
        return t.type == stock.jailer and not t.guardian
      end)
      if p then
        local t = enemy(cfg, index, row.roomGuard)
        t.gateKey = g[p + 1].gateKey
        g[p + 1] = t
      end
    end
    if has({
      "blackGoat",
      "lakeGod",
      "oldKing",
      "dullEagle",
      "sleepGod"
    }, boss) then
      f.vaultRoom.soloCells = {}
      for p = 0, 31 do
        if p % 8 >= 2 and p % 8 <= 5 then
          table.insert(f.vaultRoom.soloCells, p)
        end
      end
      if boss == "sleepGod" then
        for i, t in ipairs(g) do
          if t.type == "fireImp" then
            local n = enemy(cfg, index, "sleeperTrace")
            n.gateKey = t.gateKey
            g[i] = n
          end
        end
      end
    end
  else
    lockWings(data, f)
  end
  if index == 9 then
    tenthRooms(f)
  end
  return f
end

function Prison.cornerIndex(data, seed, index, shuffle)
  local rows, fixed = data.config.campaign, data.catalog.rules.cornerRoomFixedCorners
  local prescribed = fixed[rows[index + 1].boss.type]
  if prescribed then
    return prescribed
  end
  local occupied, ordinal = {}, 0
  for i, row in ipairs(rows) do
    if row.bossRoom == "cornerPrison" then
      local corner = fixed[row.boss.type]
      if corner then
        occupied[corner] = true
      elseif i <= index then
        ordinal = ordinal + 1
      end
    end
  end
  local free = {}
  for i = 0, 3 do
    if not occupied[i] then
      free[#free + 1] = i
    end
  end
  shuffle(free, Map.rng(seed ~ 1504490033))
  return free[ordinal % #free + 1]
end

local function append(list, source, start)
  for i = start or 1, #source do
    list[#list + 1] = source[i]
  end
end

local function copy(t)
  local result = {}
  for k, v in pairs(t) do
    result[k] = v
  end
  return result
end

local function bodyCells(shape, seat)
  local ax, ay
  for y, row in ipairs(shape) do
    ax = row:find("@", 1, true)
    if ax then
      ay = y
      break
    end
  end
  if not ax then
    return
  end
  local result = {}
  for y, row in ipairs(shape) do
    for x = 1, #row do
      if row:sub(x, x) ~= "." then
        local cx, cy = seat % 8 + x - ax, seat // 8 + y - ay
        if cx < 0 or 8 <= cx or cy < 0 or 8 <= cy then
          return
        end
        result[#result + 1] = cy * 8 + cx
      end
    end
  end
  return result
end

function Prison.corner(data, f, corner, seed, shuffle, around, service)
  local g, old = {}, f.grid
  local guard = (f.vaultRoom or {}).guard or f.exit
  local boss = old[guard + 1]
  local main = (f.vaultRoom or {}).gate
  if not main then
    for _, p in ipairs(f.route) do
      if old[p + 1].kind == "door" then
        main = p
        break
      end
    end
  end
  local sides = {}
  for i, t in ipairs(old) do
    if t.kind == "door" and i - 1 ~= main then
      sides[#sides + 1] = i - 1
    end
  end
  
  local function pass(p)
    return old[p + 1].kind ~= "wall" and old[p + 1].kind ~= "door"
  end
  
  local _, front = Map.floorRegion(f.start, pass)
  local _, back = Map.floorRegion(guard, pass)
  local wings = {}
  for i, p in ipairs(sides) do
    wings[i] = {}
    for _, n in ipairs(around[p]) do
      if pass(n) and not front[n] and not back[n] then
        local order
        order, wings[i] = Map.floorRegion(n, pass)
        break
      end
    end
  end
  local random = Map.rng(seed ~ (f.index + 1) * 2654435761)
  local layouts = data.catalog.rules.cornerRoomPlans
  local side = corner & 2 ~= 0 and "lower" or "upper"
  local choices = layouts[boss.type] or {}
  local plans = choices[side] or layouts[side]
  local entrance = f.index == 8 and choices.ninthEntrance and choices.ninthEntrance[corner + 1]
  local plan = table.concat(entrance or plans[math.floor(random() * #plans) + 1])
  
  local function cell(x, y)
    return (corner & 2 ~= 0 and 7 - y or y) * 8 + (corner & 1 ~= 0 and 7 - x or x)
  end
  
  local zones, boundary = {
    A = {},
    L = {},
    R = {},
    ["."] = {}
  }, {}
  local oldDoor, doors = {
    D = main,
    l = sides[1],
    r = sides[2]
  }, {}
  for i = 1, 64 do
    local ch = plan:sub(i, i)
    local p = cell((i - 1) % 8, (i - 1) // 8)
    g[p + 1] = {
      kind = ch == "#" and "wall" or "empty"
    }
    if ch == "#" then
      boundary[#boundary + 1] = p
    end
    local zone = (ch == "X" or ch == "B" or ch == "a") and zones.A or ch == "t" and zones["."] or zones[ch]
    if zone then
      zone[#zone + 1] = p
    end
    if ch == "D" or ch == "l" or ch == "r" then
      doors[ch] = p
      if oldDoor[ch] then
        g[p + 1] = copy(old[oldDoor[ch] + 1])
      end
    end
  end
  if doors.l then
    g[doors.l + 1].afterGate = nil
  end
  if doors.r then
    g[doors.r + 1].afterGate = nil
  end
  
  local function at(k)
    local i = assert(plan:find(k, 1, true)) - 1
    return cell(i % 8, i // 8)
  end
  
  local start, landing, exit, exitLanding, seat = at("S"), at("s"), at("X"), at("a"), at("B")
  local trainSeats = entrance and {
    at("m"),
    at("b")
  } or {}
  for _, p in ipairs(trainSeats) do
    g[p + 1].trainSeat = true
  end
  local area = zones.A
  local body = bodyCells(data.config.monsters[boss.type].footprint or {"@"}, seat)
  if not body then
    return
  end
  for _, p in ipairs(body) do
    if not has(area, p) or p == exit or p == exitLanding then
      return
    end
  end
  g[start + 1], g[exit + 1], g[seat + 1] = {kind = "down"}, {kind = "up"}, boss
  g[landing + 1].landing, g[exitLanding + 1].landing = true, true
  
  local function frontPass(t)
    return t.kind ~= "wall" and t ~= g[start + 1]
  end
  
  local approach = {landing}
  if plan:find("t", 1, true) then
    approach = Map.path(g, landing, at("t"), frontPass) or {}
  end
  local route = {start}
  append(route, approach)
  append(route, Map.path(g, approach[#approach], doors.D, function(t, p)
    return frontPass(t) and not has(approach, p)
  end) or {}, 2)
  append(route, Map.path(g, doors.D, seat) or {}, 2)
  append(route, Map.path(g, seat, exitLanding, function(t, p)
    return p ~= exit and t.kind ~= "wall"
  end) or {}, 2)
  route[#route + 1] = exit
  local keep = {
    [start] = true,
    [landing] = true,
    [exit] = true,
    [exitLanding] = true,
    [seat - 8] = true
  }
  for _, p in ipairs(body) do
    keep[p] = true
  end
  for _, p in pairs(doors) do
    keep[p] = true
  end
  for _, z in ipairs({
    "A",
    "L",
    "R",
    "."
  }) do
    shuffle(zones[z], random)
  end
  local rear, cache = {}, false
  local edith = boss.type == "dullEagle"
  for i, p in ipairs(area) do
    if not has(route, p) then
      rear[#rear + 1] = {
        p = p,
        depth = #(Map.path(g, seat, p) or {}),
        order = i
      }
    end
  end
  table.sort(rear, function(a, b)
    if edith and a.p // 8 ~= b.p // 8 then
      return a.p // 8 < b.p // 8
    end
    if a.depth ~= b.depth then
      return a.depth > b.depth
    end
    return a.order < b.order
  end)
  for i, entry in ipairs(rear) do
    rear[i] = entry.p
  end
  for _, t in ipairs(old) do
    if t.vaultLoot then
      cache = true
      break
    end
  end
  local prize, loose, shelf = nil, nil, exit
  if not cache then
    prize = find(old, function(t)
      return t.kind == "sealedChest"
    end)
    loose = find(old, function(t)
      return t.kind == "gem"
    end)
  end
  for i, t in ipairs(old) do
    local p = i - 1
    if p ~= guard and p ~= f.start and p ~= f.exit and t.kind ~= "wall" and t.kind ~= "door" and t.kind ~= "empty" then
      local wing
      for w, region in ipairs(wings) do
        if region[p] then
          wing = w
          break
        end
      end
      local guarded = t.vaultLoot or p == prize or p == loose
      local pool = guarded and rear or wing and (wing == 1 and zones.L or zones.R) or (front[p] or t.kind == "enemy") and zones["."] or area
      local onRoute = service(data, f.index) == t.kind
      local dest
      for _, n in ipairs(pool) do
        if not keep[n] and (not onRoute or has(route, n)) then
          dest = n
          break
        end
      end
      if not dest then
        return
      end
      g[dest + 1] = copy(t)
      keep[dest] = true
      if guarded then
        g[dest + 1].vaultLoot = true
      end
      if p == (f.vaultRoom or {}).shelf or p == prize then
        shelf = dest
      end
    end
  end
  local isolated, reserved = {}, {}
  for _, p in ipairs(area) do
    if p ~= exit and p ~= exitLanding then
      isolated[#isolated + 1] = p
    end
  end
  append(reserved, area)
  append(reserved, boundary)
  append(reserved, trainSeats)
  local result = {
    index = f.index,
    grid = g,
    start = start,
    exit = exit,
    route = route,
    bossRoom = "cornerPrison",
    vaultRoom = {
      guard = seat,
      gate = doors.D,
      shelf = shelf,
      reserved = reserved,
      soloCells = isolated
    }
  }
  if entrance then
    result.trainSeats = trainSeats
  end
  if boss.type == "ripperJack" then
    result.jackSeat, result.jackArena = seat, {}
    for _, p in ipairs(isolated) do
      if g[p + 1].kind == "empty" or p == seat then
        result.jackArena[#result.jackArena + 1] = p
      end
    end
  end
  return result
end

return Prison
