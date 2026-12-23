local Map = require("BSTower/Map")
local Prison = require("BSTower/WorldPrison")
local Data = require("BSTower/Data")
local Generation = {}

local function includes(values, target)
  for _, v in ipairs(values or {}) do
    if v == target then
      return true
    end
  end
  return false
end

local function shuffle(values, random)
  for i = #values, 2, -1 do
    local j = math.floor(random() * i) + 1
    values[i], values[j] = values[j], values[i]
  end
  return values
end

local function hasCamp(config, index)
  return includes(config.depth.campFloors, index + 1)
end

function Generation.enemy(config, index, id, guard)
  local m, row, depth = config.monsters[id], config.campaign[index + 1], index + 1
  local hp, atk, def
  if guard then
    local curve = m.guardianStats or m
    local level = guard.challengeDepth or depth
    hp = guard.maxHp or math.max(1, curve.hp + level * curve.hpGrowth)
    atk = math.max(0, curve.atk + level * curve.atkGrowth + (guard.atkBonus or 0))
    def = math.max(0, curve.def + level * curve.defGrowth + (guard.defBonus or 0))
  else
    local fixed = (m.fixedStats or {})[tostring(depth)] or {}
    local attackGrowth, defenseGrowth = m.atkGrowth, m.defGrowth
    local attackBonus, defenseBonus = 0, 0
    if not m.bossMoves then
      attackGrowth, defenseGrowth = m.normalAtkGrowth or attackGrowth, m.normalDefGrowth or defenseGrowth
      attackBonus, defenseBonus = row.foeAttack, row.foeDefense
    end
    hp = fixed.hp or math.max(1, m.hp + depth * m.hpGrowth)
    atk = fixed.atk or math.max(0, m.atk + depth * attackGrowth + attackBonus)
    def = fixed.def or math.max(0, m.def + depth * defenseGrowth + defenseBonus)
  end
  local tier = (guard or m.bossMoves) and "boss" or id == "knight" and "elite" or "mob"
  local gold = config.depth[tier .. "SoulBase"] + depth * config.depth[tier .. "SoulGrowth"]
  return {
    kind = "enemy",
    type = id,
    hp = hp,
    atk = atk,
    def = def,
    gold = gold,
    first = 0
  }
end

local function guardian(config, index, key)
  local guard = config.campaign[index + 1][key]
  local tile = Generation.enemy(config, index, guard.type, guard)
  tile.stanceStep, tile.guardian, tile.exit = guard.opening - 1, true, key == "boss"
  if tile.exit and tile.type == "miranda" then
    tile.portalChallenge = "waiting"
  end
  if tile.exit and tile.type == "oldKing" then
    tile.orbWard = math.min(tile.hp, math.ceil(tile.hp / 5))
  end
  return tile
end

function Generation.restoreMirandaPortal(config, s)
  local f = s.floors[21]
  local row = config.campaign[21]
  if not (config.mirandaPortalVersion and f and not f.mirandaPortal and row and row.boss) or row.boss.type ~= "miranda" then
    return
  end
  local exit = f.exit + 1
  if math.max(s.deepest or 0, s.floor or 0) <= f.index and f.grid[exit].kind == "up" then
    f.grid[exit] = guardian(config, f.index, "boss")
  end
  f.mirandaPortal = true
end

local function relocate(data, f)
  local defaults = data.catalog.portDefaults.rooms[f.terminalRoom]
  local settings = (data.config.portSettings or {}).rooms or {}[f.terminalRoom] or {}
  local cells, positions, seen = {}, {}, {}
  local changed, actor = false
  for k, v in pairs(defaults) do
    local p = settings[k] or v
    if seen[p] then
      error("Room positions overlap: " .. f.terminalRoom)
    end
    seen[p], positions[k], cells[k] = true, p, f.grid[f[k] + 1]
    if f[k] ~= p then
      changed = true
    end
    if k:sub(-4) == "Seat" then
      actor = k
    end
  end
  if not changed then
    return f
  end
  for k in pairs(defaults) do
    f.grid[f[k] + 1] = {kind = "empty"}
  end
  for k, p in pairs(positions) do
    local prev = f.grid[p + 1]
    if not prev or prev.kind ~= "empty" and prev.kind ~= "wall" or prev.decoration then
      error("Room position unavailable: " .. k)
    end
    f.grid[p + 1], f[k] = cells[k], p
  end
  local route = Map.path(f.grid, f.start, f.exit)
  assert(route and 3 <= #route and (not actor or Map.path(f.grid, f.start, f[actor])), "Unreachable room position")
  f.route = route
  f.grid[route[2] + 1].landing = true
  f.grid[route[#route - 1] + 1].landing = true
  return f
end

local function terminalGrid(rows)
  local grid = {}
  for mark in table.concat(rows):gmatch(".") do
    grid[#grid + 1] = {
      kind = mark == "#" and "wall" or "empty"
    }
  end
  return grid
end

local function eyeSanctum(data, index)
  local grid = terminalGrid({
    "###.####",
    "##....##",
    "##....##",
    "#......#",
    "#......#",
    "##....##",
    "##....##",
    "###.####"
  })
  grid[60], grid[4], grid[12] = {kind = "campfire"}, {kind = "up"}, {kind = "ironMaiden", landing = true}
  grid[52].landing = true
  grid[28] = guardian(data.config, index, "boss")
  grid[28].exit = false
  grid[39], grid[22] = {kind = "gem", color = "red"}, {kind = "potion"}
  return relocate(data, {
    index = index,
    grid = grid,
    start = 59,
    exit = 3,
    eyeSeat = 27,
    maidenInstalled = true,
    terminalRoom = "blood",
    joinedCorners = true,
    openArena = true,
    orbSeats = {
      50,
      52,
      42,
      44,
      43
    },
    route = {
      59,
      51,
      43,
      35,
      27,
      19,
      11,
      3
    },
    gateOpen = false
  })
end

local function maryChamber(data, index)
  local rows = {
    ".#.U..#.",
    ".G....B.",
    ".#....#.",
    "###.M###",
    "###..###",
    ".#....#.",
    ".B....G.",
    ".#.D..#."
  }
  local grid = terminalGrid(rows)
  for i = 1, 64 do
    local row = rows[math.floor((i - 1) / 8) + 1]
    local c = (i - 1) % 8 + 1
    local mark = row:sub(c, c)
    if mark == "M" then
      grid[i] = guardian(data.config, index, "boss")
    elseif mark == "G" or mark == "B" then
      grid[i] = {
        kind = "door",
        color = mark == "G" and "gold" or "blood"
      }
    end
  end
  grid[60], grid[4] = {kind = "down"}, {kind = "up"}
  grid[52].landing, grid[12].landing = true, true
  grid[54], grid[1], grid[64] = {kind = "spring"}, {kind = "goldChest"}, {kind = "goldChest"}
  grid[8], grid[57] = {kind = "gem", color = "blue"}, {kind = "gem", color = "red"}
  grid[17], grid[48] = {
    kind = "orb",
    element = "light",
    amount = 1
  }, {
    kind = "orb",
    element = "fire",
    amount = 1
  }
  grid[24], grid[41] = {kind = "potion"}, {kind = "potion"}
  for _, p in ipairs({
    2,
    5,
    58,
    61
  }) do
    grid[p + 1] = {
      kind = "sanctumClot"
    }
  end
  return relocate(data, {
    index = index,
    grid = grid,
    start = 59,
    exit = 3,
    marySeat = 28,
    terminalRoom = "mary",
    clotsPlaced = true,
    gateOpen = false,
    route = {
      59,
      51,
      43,
      35,
      27,
      19,
      11,
      3
    },
    groundOrbsStocked = true,
    campSupplyVersion = 1
  })
end

function Generation.openWineBanks(f)
  if not f or f.terminalRoom ~= "arena" or f.courtLayout ~= 2 then
    return
  end
  local g = f.grid
  for _, p in ipairs({
    8,
    15,
    48,
    55
  }) do
    local inner = p + (p % 8 == 0 and 1 or -1)
    local t = g[p + 1]
    if g[inner + 1].decoration == "courtBrazier" and t.kind == "wall" and not t.decoration and not t.visit then
      g[p + 1], g[inner + 1] = g[inner + 1], {kind = "empty"}
    end
  end
  for _, p in ipairs({
    16,
    23,
    24,
    31,
    32,
    39,
    40,
    47
  }) do
    local t = g[p + 1]
    if t.kind == "wall" and not t.decoration and not t.visit then
      g[p + 1] = {kind = "empty"}
    end
  end
end

local function arenaChamber(data, index)
  local grid = terminalGrid({
    "####.###",
    "........",
    "........",
    "........",
    "........",
    "........",
    "........",
    "###.####"
  })
  grid[60], grid[5] = {kind = "down"}, {kind = "up"}
  grid[52].landing, grid[13].landing = true, true
  for _, p in ipairs({10, 13}) do
    grid[p + 1] = {kind = "potion"}
  end
  for _, p in ipairs({
    8,
    15,
    48,
    55
  }) do
    grid[p + 1] = {
      kind = "wall",
      decoration = "courtBrazier"
    }
  end
  for _, p in ipairs({25, 30}) do
    grid[p + 1] = {
      kind = "wall",
      decoration = "courtMourner"
    }
  end
  return relocate(data, {
    index = index,
    start = 59,
    exit = 4,
    grid = grid,
    terminalRoom = "arena",
    courtLayout = 2,
    orbSeats = {
      50,
      44,
      46
    },
    route = {
      59,
      51,
      43,
      35,
      36,
      28,
      20,
      12,
      4
    },
    gateOpen = true,
    groundBlood = Data.decode("[]"),
    clotsPlaced = true,
    deepLootPlaced = true
  })
end

function Generation.sealCellar(f, s, props)
  if not (f and f.cellar) or f.terminalRoom ~= "ash" then
    return f
  end
  if f.gateOpen then
    f.courtTalked = true
  end
  f.gateOpen = false
  for p = 0, 7 do
    local t = f.grid[p + 1]
    if p ~= f.start and (not (t.kind ~= "empty" or t.visit or t.decoration) or t.kind == "up") then
      f.grid[p + 1] = {kind = "wall"}
    end
  end
  if f.grid[f.exit + 1].kind == "up" then
    f.grid[f.exit + 1] = {kind = "wall"}
  end
  local broken = {}
  for _, p in ipairs(f.brokenProps or {}) do
    broken[p] = true
  end
  for _, prop in ipairs(props) do
    local p, i = prop[1], prop[2]
    local t = f.grid[p + 1]
    if i == 8 and 8 <= p then
      if broken[p] then
        for n = #f.brokenProps, 1, -1 do
          if f.brokenProps[n] == p then
            table.remove(f.brokenProps, n)
          end
        end
        broken[p] = nil
      end
      if t.kind == "sanctumClot" and t.cellarProp == i then
        t.kind = "wall"
      end
    end
    if i == 14 and not broken[p] and not t.visit and not t.decoration and (t.kind == "empty" or t.kind == "wall" and t.cellarProp == 14) then
      t.kind, t.cellarProp = "wall", 14
    elseif 8 <= p and (p % 8 == 0 or p % 8 == 7) and not broken[p] and t.kind == "empty" and not t.visit and not t.decoration then
      local canBreak = i == 12 or i == 13 or i == 20
      f.grid[p + 1] = {
        kind = canBreak and "sanctumClot" or "wall",
        cellarProp = i
      }
    end
  end
  if s and s.floor == f.index and (f.grid[s.pos + 1].kind == "wall" or f.grid[s.pos + 1].kind == "sanctumClot" and f.grid[s.pos + 1].cellarProp) then
    local nearest, distance = f.route[#f.route - 1], math.huge
    for n, t in ipairs(f.grid) do
      if t.kind == "empty" and not t.visit and not t.decoration then
        local p = n - 1
        local d = math.abs(p % 8 - s.pos % 8) + math.abs(p // 8 - s.pos // 8)
        if distance > d then
          nearest, distance = p, d
        end
      end
    end
    s.pos = nearest
  end
  return f
end

local function ashChamber(data, index)
  local room = data.config.wineCellar
  local route, grid = {}, {}
  for i = 1, 64 do
    grid[i] = {kind = "empty"}
  end
  for i, n in ipairs(room.route) do
    route[i] = n
  end
  local start, exit = route[1], route[#route]
  grid[start + 1], grid[exit + 1] = {kind = "down"}, {kind = "up"}
  grid[route[2] + 1].landing, grid[route[#route - 1] + 1].landing = true, true
  grid[room.seat + 1] = {kind = "mabelRest"}
  grid[room.seat - 7].landing = true
  for _, p in ipairs(room.barrels) do
    grid[p + 1] = {
      kind = "sanctumClot",
      barrel = true
    }
  end
  for _, p in ipairs({14, 49}) do
    grid[p + 1] = {kind = "potion"}
  end
  return Generation.sealCellar(relocate(data, {
    index = index,
    start = start,
    exit = exit,
    grid = grid,
    mabelSeat = room.seat,
    cellar = true,
    terminalRoom = "ash",
    courtLayout = 3,
    orbSeats = {
      9,
      46,
      54
    },
    route = route,
    gateOpen = false,
    groundBlood = Data.decode("[]"),
    clotsPlaced = true,
    deepLootPlaced = true
  }), nil, room.props)
end

local function libraryFloor(data, seed, index)
  local config, rules = data.config, data.catalog.rules
  local plan = data.catalog.library
  local grid, start, exit = {}
  for key in table.concat(plan.rows):gmatch(".") do
    if key == "S" then
      start = #grid
    elseif key == "X" then
      exit = #grid
    end
    local surface = plan.legend[key]
    grid[#grid + 1] = surface and {
      kind = "wall",
      surface = surface,
      openingWall = true
    } or {kind = "empty"}
  end
  local row = config.campaign[index + 1]
  local stock = config.distribution.floors[index + 1]
  local roll = Map.rng(seed + index * 73513)
  grid[start + 1] = {kind = "down"}
  grid[exit + 1] = row.boss and guardian(config, index, "boss") or {kind = "up"}
  grid[53].landing, grid[11].landing = true, true
  if plan.polarBearSeat and includes(config.loot.polarBear.floors, index + 1) and not (rules.npcFloorEvents.polarBear or {})[tostring(index + 1)] then
    grid[plan.polarBearSeat + 1] = {kind = "polarBear"}
  end
  local entry = {
    43,
    44,
    51
  }
  for _, p in ipairs(entry) do
    grid[p + 1].openingWall = true
  end
  grid[54] = {kind = "karlLetter"}
  grid[35] = row.vanguard and guardian(config, index, "vanguard") or Generation.enemy(config, index, row.routeEnemy or rules.defaultRouteGuards[index + 1] or "knight")
  grid[38] = Generation.enemy(config, index, stock.keyGuard)
  if includes(config.loot.mabelRest.floors, index + 1) and not (rules.npcFloorEvents.mabelRest or {})[tostring(index + 1)] then
    grid[36] = {kind = "mabelRest"}
  else
    grid[36] = {kind = "spring"}
  end
  if hasCamp(config, index) then
    grid[60] = {kind = "campfire"}
  end
  grid[15] = {kind = "lever"}
  if includes(config.loot.chests.sealedChest.floors, index + 1) then
    grid[9] = {
      kind = "sealedChest"
    }
  end
  for i, p in ipairs(shuffle({9, 13}, roll)) do
    grid[p + 1] = Generation.enemy(config, index, stock.branches[i])
  end
  local sites = shuffle({
    18,
    19,
    21,
    32,
    36,
    39,
    48,
    55
  }, roll)
  for _, color in ipairs({
    "red",
    "blue",
    "red",
    "blue"
  }) do
    grid[table.remove(sites) + 1] = {kind = "gem", color = color}
  end
  for i = 1, 3 do
    grid[table.remove(sites) + 1] = {kind = "potion"}
  end
  for _, p in ipairs({26, 29}) do
    if grid[p + 1].kind == "door" then
      grid[p + 1] = {kind = "empty", openingWall = true}
    elseif grid[p + 1].kind == "empty" then
      grid[p + 1].openGate = nil
      grid[p + 1].openingWall = true
    end
  end
  for _, p in ipairs({34, 37}) do
    local mob = grid[p + 1]
    if mob.kind == "enemy" and not mob.guardian then
      mob.gateKey = nil
      mob.noKeyDrop = true
    end
  end
  return {
    index = index,
    grid = grid,
    start = start,
    exit = exit,
    route = {
      start,
      52,
      51,
      43,
      35,
      34,
      26,
      18,
      10,
      exit
    },
    nordenEntry = entry,
    library = true,
    gateOpen = false,
    leverBranch = true,
    libraryAislesOpen = true
  }
end

function Generation.specialFloor(data, seed, index, offset)
  local last = #data.config.campaign - 1
  if index == 10 then
    return libraryFloor(data, seed + (offset or 0), index)
  end
  if index == data.catalog.rules.maryFloor then
    return maryChamber(data, index)
  end
  if index == last then
    return eyeSanctum(data, index)
  end
  if index == (data.catalog.rules.trialFloor or last - 1) - 1 then
    return arenaChamber(data, index)
  end
  if index == (data.catalog.rules.trialFloor or last - 1) then
    return ashChamber(data, index)
  end
end

local around, compass = {}, {}
for p = 0, 63 do
  local n, e, s, w
  if 8 <= p then
    n = p - 8
  end
  if p % 8 < 7 then
    e = p + 1
  end
  if p < 56 then
    s = p + 8
  end
  if 0 < p % 8 then
    w = p - 1
  end
  
  local function pack(a, b, c, d)
    local t = {}
    for i = 1, 4 do
      local v = select(i, a, b, c, d)
      if v then
        t[#t + 1] = v
      end
    end
    return t
  end
  
  around[p], compass[p] = pack(n, s, w, e), pack(n, e, s, w)
end

local function trace(g, start, blocked)
  local parent, order = {
    [start] = start
  }, {start}
  local head = 1
  while head <= #order do
    local p = order[head]
    for _, n in ipairs(compass[p]) do
      if n ~= blocked and not parent[n] and g[n + 1].kind ~= "wall" then
        parent[n] = p
        order[#order + 1] = n
      end
    end
    head = head + 1
  end
  return parent, order
end

local function gateSite(g, p, side)
  if p < 8 or 56 <= p or p % 8 == 0 or p % 8 == 7 then
    return false
  end
  side = side or 1
  local through = side == 1 and 8 or 1
  return g[p - side + 1].kind == "wall" and g[p + side + 1].kind == "wall" and g[p - through + 1].kind ~= "wall" and g[p + through + 1].kind ~= "wall"
end

local function vaultColor(index)
  if index == 5 then
    return "blood"
  end
  return index % 6 == 5 and "blue" or index % 2 == 0 and "blood" or "gold"
end

local function serviceKind(data, index)
  local cfg = data.config
  if index == (data.catalog.rules.trialFloor or #cfg.campaign - 2) or includes(cfg.loot.mabelRest.floors, index + 1) and not (data.catalog.rules.npcFloorEvents.mabelRest or {})[tostring(index + 1)] then
    return "mabelRest"
  end
  if includes({
    0,
    4,
    7,
    10,
    13,
    16,
    19
  }, index) then
    return "spring"
  end
end

local function placeTreasure(cfg, g, route, index, side)
  local hasChest = index == 0 or includes(cfg.loot.chests.sealedChest.floors, index + 1)
  local parent, order = trace(g, route[1])
  local size, main = {}, {}
  for _, p in ipairs(route) do
    main[p] = true
  end
  for _, p in ipairs(order) do
    size[p] = 1
  end
  for i = #order, 2, -1 do
    local p = order[i]
    size[parent[p]] = size[parent[p]] + size[p]
  end
  local gate, free
  for _, p in ipairs(order) do
    if not main[p] then
      free = p
      if 5 <= size[p] and gateSite(g, p, side) and (not gate or size[p] > size[gate]) then
        gate = p
      end
    end
  end
  if gate then
    local _, leaves = trace(g, gate, parent[gate])
    local leaf = leaves[#leaves]
    local key
    for _, p in ipairs(route) do
      if g[p + 1].kind == "empty" and not g[p + 1].landing then
        key = p
        break
      end
    end
    local color = vaultColor(index)
    g[gate + 1] = {kind = "door", color = color}
    if color == "gold" and cfg.campaign[index + 1].vaultCopper and key then
      g[key + 1] = {kind = "key", color = "gold"}
    end
    if hasChest then
      g[leaf + 1] = {
        kind = "sealedChest"
      }
    end
  elseif hasChest then
    if not free then
      for i = #route, 1, -1 do
        local p = route[i]
        if g[p + 1].kind == "empty" and not g[p + 1].landing then
          free = p
          break
        end
      end
    end
    if free then
      g[free + 1] = {
        kind = "sealedChest"
      }
    end
  end
end

local function emptyGrid()
  local grid = {}
  for i = 1, 64 do
    grid[i] = {kind = "wall"}
  end
  return grid
end

local directions = {
  {0, -1},
  {1, 0},
  {0, 1},
  {-1, 0}
}

local function mouths(g, p)
  local result = {}
  for _, n in ipairs(around[p]) do
    if g[n + 1].kind ~= "wall" then
      result[#result + 1] = n
    end
  end
  return result
end

function Generation.mazeAttempt(data, seed, index, exitColumn, campColumn)
  local cfg, rules = data.config, data.catalog.rules
  local row = cfg.campaign[index + 1]
  local prison = index == 6 and row.boss ~= nil
  local roomGuard = not prison and row.roomGuard
  local chamber = prison or roomGuard
  local northEye = roomGuard == "abyssEye" and index == 18
  local firstRow = northEye and 1 or 0
  local random, g, seen = Map.rng(seed + index * 73513), emptyGrid(), {}
  local visit = index == 10 and not chamber
  local shop = index == 11 and not chamber and includes(cfg.loot.merchant.floors, 12) and (rules.npcFloorEvents.merchant or {})["12"] or {}.event == "twelfthTrain"
  if visit or shop then
    seen[16] = true
  end
  
  local function carve(x, y)
    local p = y * 8 + x
    seen[p], g[p + 1] = true, {kind = "empty"}
    for _, d in ipairs(shuffle({
      table.unpack(directions)
    }, random)) do
      local xx, yy = x + d[1] * 2, y + d[2] * 2
      if 0 <= xx and xx <= 6 and yy >= firstRow and yy <= firstRow + 6 and (not (chamber and 4 <= xx) or not (yy < 4)) and not seen[yy * 8 + xx] then
        g[(y + d[2]) * 8 + x + d[1] + 1] = {kind = "empty"}
        carve(xx, yy)
      end
    end
  end
  
  local mirrorCamp = index == 0 and campColumn % 2 == 1
  local start = index == 0 and 56 + (mirrorCamp and 7 - campColumn or campColumn) or northEye and 56 or 0
  if index == 0 then
    carve(start % 8, 6)
    g[start + 1] = {kind = "empty"}
  else
    carve(0, northEye and 7 or 0)
  end
  local pocket = visit and {
    8,
    9,
    16,
    10,
    17,
    24,
    7,
    15,
    23
  } or shop and {
    8,
    9,
    10,
    16,
    17
  } or {}
  for _, p in ipairs(pocket) do
    if g[p + 1].kind ~= "wall" then
      return
    end
    g[p + 1].openingWall = true
  end
  local defaults = data.catalog.portDefaults.prison
  local settings = (cfg.portSettings or {}).prison or {}
  local approach, prisonGate, prisonBoss = settings.prisonApproach or defaults.prisonApproach, settings.prisonGate or defaults.prisonGate, settings.prisonBoss or defaults.prisonBoss
  local exit, mirrorExit = index == 0 and 7 or visit and 62 or 55, false
  if northEye then
    mirrorExit = 4 <= exitColumn
    exit = mirrorExit and 7 - exitColumn or exitColumn
    if g[exit + 9].kind == "wall" then
      g[exit] = {kind = "empty"}
    end
    g[approach + 1] = {kind = "empty"}
  elseif index == 18 then
    mirrorExit = random() < 0.5
    exit = 56 + (mirrorExit and 7 - exitColumn or exitColumn)
    if g[exit - 7].kind == "wall" then
      g[exit] = {kind = "empty"}
    end
  end
  g[exit + 1] = {kind = "empty"}
  local route = Map.path(g, start, exit)
  if not route or #route < 10 then
    return
  end
  g[route[2] + 1].landing, g[route[#route - 1] + 1].landing = true, true
  local slots, main = {}, {}
  for i, p in ipairs(route) do
    main[p] = true
    if 2 < i and i <= #route - 2 then
      slots[#slots + 1] = p
    end
  end
  local routeKey = row.routeKey == "blood" and "blood" or "gold"
  local rot = visit and 2 or chamber and 2 * math.floor(random() * 2) or math.floor(random() * 4)
  local mirror = 0.5 < random() and not visit
  local side = not (index == 0 or index == 18 or prison) and rot % 2 == 1 and 8 or 1
  local preferred = (#slots - 1) * 0.8
  local gateIndex
  for i = 4, #slots - 2 do
    if gateSite(g, slots[i + 1], side) and (not gateIndex or math.abs(i - preferred) < math.abs(gateIndex - preferred)) then
      gateIndex = i
    end
  end
  if not gateIndex then
    return
  end
  local guard = row.vanguard and guardian(cfg, index, "vanguard") or Generation.enemy(cfg, index, row.routeEnemy or rules.defaultRouteGuards[index + 1] or "knight")
  local red, blue, key = {kind = "gem", color = "red"}, {kind = "gem", color = "blue"}, {kind = "key", color = "gold"}
  if index == 0 then
    if math.abs(route[3] - route[2]) ~= 1 then
      return
    end
    for i = 1, 3 do
      for _, n in ipairs(around[route[i]]) do
        if n ~= route[1] and n ~= route[2] and n ~= route[3] and n ~= route[4] then
          if g[n + 1].kind ~= "wall" then
            return
          end
          g[n + 1].openingWall = true
        end
      end
    end
    g[slots[1] + 1], g[slots[2] + 1], g[slots[3] + 1], g[slots[4] + 1] = key, guard, red, blue
  else
    local loose = routeKey == "gold" and not row.guardCopper
    local supply = loose and key or {kind = "empty"}
    if row.routeGuardKey and not row.vanguard then
      guard.gateKey = routeKey
      if loose then
        supply = (row.orbStock or {})[1] and {
          kind = "orb",
          element = row.orbStock[1],
          amount = 1
        } or {kind = "empty"}
      end
    end
    for i, tile in ipairs({
      red,
      blue,
      supply,
      guard
    }) do
      g[slots[math.floor((i - 1) * gateIndex / 4) + 1] + 1] = tile
    end
  end
  g[slots[gateIndex + 1] + 1], g[slots[#slots] + 1] = {kind = "door", color = routeKey}, {kind = "potion"}
  g[start + 1], g[exit + 1] = {kind = "down"}, {kind = "up"}
  if not roomGuard then
    placeTreasure(cfg, g, route, index, side)
  end
  local branches, hasDoor = {}, false
  for i, t in ipairs(g) do
    if not main[i - 1] then
      if t.kind == "door" then
        hasDoor = true
      elseif t.kind == "empty" then
        branches[#branches + 1] = i - 1
      end
    end
  end
  if not chamber and not hasDoor then
    return
  end
  shuffle(branches, random)
  local stock = cfg.distribution.floors[index + 1]
  local items = {
    {kind = "gem", color = "red"},
    8 <= index and index % 2 == 1 and {kind = "potion"} or {kind = "gem", color = "blue"},
    {kind = "potion"},
    Generation.enemy(cfg, index, stock.branches[1]),
    8 <= index and index % 2 == 0 and {kind = "potion"} or {kind = "gem", color = "red"},
    Generation.enemy(cfg, index, stock.branches[2])
  }
  for i, p in ipairs(branches) do
    if items[i] then
      g[p + 1] = items[i]
    end
  end
  if routeKey ~= "gold" or 0 < index and row.guardCopper then
    local before = {}
    if index == 0 then
      for i = 2, gateIndex do
        before[slots[i]] = true
      end
    else
      for j = 2, #route do
        local p = route[j]
        if g[p + 1].kind == "enemy" then
          break
        end
        before[p] = true
      end
    end
    local alcove
    for i, t in ipairs(g) do
      local p = i - 1
      if t.kind == "wall" and not t.openingWall and (not visit or p % 8 ~= 7) and (not (chamber and p % 8 >= 4) or not (p < 32)) then
        local near = mouths(g, p)
        if #near == 1 and before[near[1]] then
          alcove = p
          break
        end
      end
    end
    if not alcove then
      return
    end
    local foe = Generation.enemy(cfg, index, stock.keyGuard)
    foe.gateKey = routeKey
    g[alcove + 1] = foe
  end
  if row.boss then
    g[exit + 1] = guardian(cfg, index, "boss")
  end
  local service = serviceKind(data, index)
  if service then
    for i = 2, #route - 1 do
      local p = route[i]
      if g[p + 1].kind == "empty" and not g[p + 1].landing then
        g[p + 1] = {kind = service}
        break
      end
    end
  end
  
  local function transform(p)
    if visit then
      p = p + (p % 8 == 7 and -7 or 1)
    end
    if prison then
      return p
    end
    if index == 0 then
      return mirrorCamp and p + 7 - 2 * (p % 8) or p
    end
    if index == 18 then
      return (northEye and p // 8 or 7 - p // 8) * 8 + (mirrorExit and 7 - p % 8 or p % 8)
    end
    if mirror then
      p = p + 7 - 2 * (p % 8)
    end
    for i = 1, rot do
      p = p % 8 * 8 + 7 - p // 8
    end
    return p
  end
  
  local floor = {
    index = index,
    start = transform(start),
    exit = transform(exit),
    grid = {},
    route = {}
  }
  if visit then
    floor.nordenEntry = {}
    for i, p in ipairs(pocket) do
      floor.nordenEntry[i] = transform(p)
    end
  end
  if shop then
    floor.twelfthShopSeat = transform(9)
  end
  if roomGuard then
    if g[approach + 1].kind ~= "empty" or not Map.path(g, start, approach, function(t, p)
      return t.kind ~= "wall" and (t.kind ~= "door" or main[p])
    end) then
      return
    end
    local reserved = {}
    for p = 0, 31 do
      if 4 <= p % 8 then
        g[p + 1] = {
          kind = (p % 8 == 4 or 24 <= p) and "wall" or "empty"
        }
        reserved[#reserved + 1] = transform(p)
      end
    end
    reserved[#reserved + 1] = transform(approach)
    g[prisonGate + 1] = {
      kind = "door",
      color = vaultColor(index)
    }
    local foe = Generation.enemy(cfg, index, roomGuard)
    foe.hp = (cfg.monsters[roomGuard].fixedStats or {})[tostring(index + 1)] or {}.vaultHp or foe.hp
    g[prisonBoss + 1], g[6], g[8] = foe, {
      kind = "sealedChest",
      vaultLoot = true
    }, {
      kind = "woodChest",
      reward = "tonic",
      quantity = 2,
      vaultLoot = true
    }
    floor.vaultRoom = {
      guard = transform(prisonBoss),
      gate = transform(prisonGate),
      shelf = transform(7),
      reserved = reserved
    }
  end
  for i, tile in ipairs(g) do
    floor.grid[transform(i - 1) + 1] = tile
  end
  for i, p in ipairs(route) do
    floor.route[i] = transform(p)
  end
  return floor
end

local function floorEnd(f, p)
  local k = f.grid[p + 1].kind
  return p == f.exit or k == "up" or k == "down" and f.index ~= 0
end

local function occupancy(data, f)
  local body = {}
  for i, t in ipairs(f.grid) do
    local shape = t.type and data.config.monsters[t.type] and data.config.monsters[t.type].footprint
    if t.kind == "enemy" and shape then
      local ax, ay
      for y, row in ipairs(shape) do
        ax = row:find("@", 1, true)
        if ax then
          ay = y
          break
        end
      end
      if ax then
        for y, row in ipairs(shape) do
          for x = 1, #row do
            local dx, dy = x - ax, y - ay
            local tx, ty = (i - 1) % 8 + dx, (i - 1) // 8 + dy
            if (dx ~= 0 or dy ~= 0) and 0 <= tx and tx < 8 and 0 <= ty and ty < 8 and row:sub(x, x) ~= "." then
              body[ty * 8 + tx] = true
            end
          end
        end
      end
    end
  end
  return function(p)
    local g = f.grid
    return body[p] or g[p + 1].leverBearSeat or p == f.farewellSeat or (g[p + 1].visit or g[p + 1]).kind == "bloodWriting" or f.fifthHall and 42 <= p and p % 8 >= 2 or includes(f.jackArena, p) or g[p + 1].openingWall or f.vaultRoom and includes(f.vaultRoom.reserved, p) or f.owlRoom and (p == 38 or p < 32 and p % 8 >= 4) or g[p + 1].kind == "wall" and (p % 8 > 0 and g[p].kind == "door" or p % 8 < 7 and g[p + 2].kind == "door")
  end
end

local function standing(data, k)
  return k == "merchant" or k == "livia" or k == "mabelRest" or k == "mabel" or includes(data.catalog.rules.extraNpcIds, k)
end

local function localLeverAccess(data, f, walk, initial, routeOnly, goals)
  local g, cfg = f.grid, data.config
  local allowed, visited, doors = {}, {}, {}
  for i, t in ipairs(g) do
    if t.kind == "door" and t.color ~= "blue" and not t.prisonGate and (not routeOnly or t.routeLock) then
      doors[#doors + 1] = i - 1
    end
  end
  local opened = {}
  
  local function visit(spent)
    local keys = {
      gold = (initial.gold or 0) - spent.gold,
      blood = (initial.blood or 0) - spent.blood
    }
    local list = {}
    for _, p in ipairs(doors) do
      if opened[p] then
        list[#list + 1] = p
      end
    end
    local signature = table.concat(list, ",")
    if visited[signature] then
      return
    end
    visited[signature] = true
    local order, reached = Map.floorRegion(f.route[2], function(p, from)
      local t, previous = g[p + 1], g[from + 1]
      return walk(p) and (t.kind ~= "door" or opened[p]) and (not t.approaches or includes(t.approaches, from)) and (not previous.approaches or includes(previous.approaches, p))
    end)
    local goalsReached = true
    for _, p in ipairs(goals or {}) do
      if not reached[p] then
        goalsReached = false
        break
      end
    end
    if reached[f.route[#f.route - 1]] and (not f.bossRoom or reached[f.vaultRoom.guard]) and goalsReached then
      for _, p in ipairs(order) do
        allowed[p] = true
      end
    end
    for _, p in ipairs(order) do
      local t = g[p + 1]
      if not t.prisonLoot and not t.vaultLoot then
        if t.kind == "key" and t.color ~= "blue" then
          keys[t.color] = keys[t.color] + 1
        end
        if t.kind == "enemy" and not t.noKeyDrop and not t.lootClaimed and not t.rematch and (t.gateKey or t.type == "knight" or t.guardian) then
          local color = t.gateKey or not (not t.guardian or t.ashTrial) and cfg.campaign[f.index + 1].bossKey or t.type == "knight" and "blood" or "blue"
          local drop = cfg.monsters[t.type].keyDrop or cfg.distribution.rewards.keyDrop
          if color ~= "blue" and (f.index ~= 2 or color ~= "blood") then
            keys[color] = keys[color] + (not drop and 1 or drop.chance == 100 and drop.min or 0)
          end
        end
        if t.kind == "fallenHero" and not t.searched and not t.noKeyDrop then
          keys.blood = keys.blood + ((t.bloodKey or f.index == 0 or t.corpseSpell == "soulArrow" or 0 < cfg.distribution.rewards.corpse.bloodKeys) and 1 or 0)
        end
        if t.kind == "bloodWriting" and t.bloodKey and not t.writingRead then
          keys.blood = keys.blood + 1
        end
      end
    end
    for _, p in ipairs(doors) do
      local t = g[p + 1]
      if not opened[p] and 0 < keys[t.color] and (not t.afterGate or g[t.afterGate + 1].kind ~= "door" or opened[t.afterGate]) then
        for _, n in ipairs(around[p]) do
          if reached[n] then
            opened[p] = true
            spent[t.color] = spent[t.color] + 1
            visit(spent)
            spent[t.color] = spent[t.color] - 1
            opened[p] = nil
            break
          end
        end
      end
    end
  end
  
  visit({gold = 0, blood = 0})
  return allowed
end

local function routeArea(data, f, keys)
  local goals = {}
  if not f.gateOpen then
    for i, t in ipairs(f.grid) do
      if t.kind == "lever" then
        goals[#goals + 1] = i - 1
      end
    end
  end
  
  local function walk(p)
    local t = f.grid[p + 1]
    return p ~= f.exit and t.kind ~= "wall" and t.kind ~= "up" and (t.kind ~= "down" or f.index == 0) and not standing(data, t.kind)
  end
  
  return localLeverAccess(data, f, walk, keys, true, goals)
end

local function routePossible(data, f, keys)
  return next(routeArea(data, f, keys)) ~= nil
end

local function leverDistances(start, pass)
  local distance = {
    [start] = 0
  }
  Map.floorRegion(start, function(n, p)
    if pass(n) then
      distance[n] = distance[p] + 1
      return true
    end
  end)
  return distance
end

local function branchLever(data, f, reserved, old, stocked, occupied, keys, planning)
  local g, start, finish = f.grid, f.route[2], f.route[#f.route - 1]
  
  local function walk(p)
    return g[p + 1].kind ~= "wall" and not floorEnd(f, p) and (not stocked or not standing(data, g[p + 1].kind))
  end
  
  local from, to = leverDistances(start, walk), leverDistances(finish, walk)
  local safe = localLeverAccess(data, f, walk, keys or {})
  if not next(safe) and not f.routeLocksVersion then
    local uncertain, locks = false, 0
    for _, t in ipairs(g) do
      if t.kind == "door" then
        locks = locks + 1
      end
      if t.kind == "enemy" and (t.gateKey or t.type == "knight" or t.guardian) and (data.config.monsters[t.type].keyDrop or data.config.distribution.rewards.keyDrop).chance < 100 then
        uncertain = true
      end
    end
    if uncertain then
      safe = localLeverAccess(data, f, walk, {gold = locks, blood = locks})
    end
  end
  local lock = (f.owlRoom or f.vaultRoom or {}).gate
  local outside
  if lock then
    local _
    _, outside = Map.floorRegion(start, function(p)
      return walk(p) and p ~= lock
    end)
  end
  local easy = leverDistances(start, function(p)
    return walk(p) and g[p + 1].kind ~= "door" and g[p + 1].kind ~= "enemy"
  end)
  local best, high = nil, -math.huge
  local far = data.config.leverSide[f.index + 1] == "far"
  for i, t in ipairs(g) do
    local p = i - 1
    local carve = t.kind == "wall"
    local available = p == old or (carve or t.kind == "empty") and next(t, next(t)) == nil
    if available and (not carve or planning ~= false) and p ~= occupied and not includes(f.route, p) and not t.landing and not t.approaches and not reserved(p) then
      local near = mouths(g, p)
      if not carve or #near == 1 and g[near[1] + 1].kind ~= "door" then
        local access, onRoad, defended = false, false, true
        local distance, detour = math.huge, math.huge
        for _, n in ipairs(near) do
          if from[n] and to[n] then
            if safe[n] and (not outside or outside[n]) then
              access = true
            end
            if includes(f.route, n) then
              onRoad = true
            end
            if easy[n] then
              defended = false
            end
            distance = math.min(distance, from[n])
            detour = math.min(detour, from[n] + to[n])
          end
        end
        if access and not onRoad and (carve or safe[p] and (not outside or outside[p])) then
          detour = detour - from[finish]
          if 4 <= distance and 2 <= detour and (stocked or 5 <= distance and 4 <= detour) then
            local score = math.min(detour, 16) * 3 + (defended and 9 or 0) + (far and distance or -distance) * 0.25 + (carve and -1 or 0)
            if high < score then
              best, high = p, score
            end
          end
        end
      end
    end
  end
  if best then
    if best ~= old then
      g[best + 1] = {kind = "lever"}
      if old then
        g[old + 1] = {kind = "empty"}
      end
    end
    return true
  end
  return false
end

function Generation.finishLeverLayout(data, f, occupied, keys, planning)
  if f.index == 0 or f.index == #data.config.campaign - 1 or f.terminalRoom or f.gateOpen or f.leverBranch then
    return true
  end
  local old
  for i, t in ipairs(f.grid) do
    if t.kind == "lever" then
      old = i - 1
      break
    end
  end
  if not old or not branchLever(data, f, occupancy(data, f), old, true, occupied, keys, planning == true) then
    return false
  end
  f.leverBranch = true
  return true
end

Generation.localLeverAccess = localLeverAccess
Generation.routePossible = routePossible

function Generation.planKeySupply(data, s)
  local cfg = data.config
  local limit = cfg.depth.keySurplusLimit
  if limit == nil then
    return
  end
  local net, hidden, spare, side = {
    gold = 0,
    blood = 0,
    blue = 0
  }, {}, {}, {}
  for _, f in ipairs(s.floors) do
    local front
    local locks, required = {}, {}
    for _, t in ipairs(f.grid) do
      if t.kind == "door" then
        locks[t.color] = true
        if t.routeLock then
          required[t.color] = true
        end
        net[t.color] = net[t.color] - 1
        if t.keyExchange and type(t.spareKeyOrigin) == "number" then
          net.gold = net.gold + 1
        end
      end
      local chest = cfg.loot.chests[t.kind]
      if chest and chest.key ~= "none" then
        net[chest.key] = net[chest.key] - chest.keyCount
      end
    end
    for i, t in ipairs(f.grid) do
      local color
      if t.kind == "key" then
        net[t.color] = net[t.color] + 1
        if t.color == "gold" and not locks.gold and not t.returnKey then
          color = "gold"
        end
      elseif t.kind == "bloodWriting" and t.bloodKey then
        net.blood = net.blood + 1
      elseif t.kind == "fallenHero" or t.kind == "karlLetter" then
        if not t.searched and not t.noKeyDrop and (t.bloodKey or f.index == 0 or t.kind == "karlLetter" or t.corpseSpell == "soulArrow" or 0 < cfg.distribution.rewards.corpse.bloodKeys) then
          net.blood = net.blood + 1
          if not t.bloodKey and not t.corpseSpell then
            color = "blood"
          end
        end
      elseif t.kind == "enemy" then
        if t.returnKey then
          net.blue = net.blue + 1
        end
        local m = cfg.monsters[t.type]
        local key = require("BSTower/RunItems").enemyKey(cfg, f.index, t)
        local drop = m.keyDrop or cfg.distribution.rewards.keyDrop
        if key and (not t.returnKey or key ~= "blue") and drop.chance == 100 then
          net[key] = net[key] + drop.min
          if not t.returnKey and not t.guardian and not t.ashTrial and drop.min == 1 and drop.max == 1 and (key == "blue" and t.gateKey or key == "blood" and not t.gateKey) then
            color = key
          end
        end
      end
      if color and f.index >= 3 then
        if color == "blood" and not front then
          front = routeArea(data, f, {})
        end
        local list
        if color == "blood" and not front[i - 1] then
          list = hidden
        elseif not required[color] then
          list = locks[color] and side or spare
        end
        if list then
          list[#list + 1] = {
            f,
            i,
            color
          }
        end
      end
    end
  end
  for _, list in ipairs({
    hidden,
    spare,
    side
  }) do
    for j = #list, 1, -1 do
      local f, i, color = table.unpack(list[j])
      if limit < net[color] then
        local t = f.grid[i]
        if t.kind == "key" then
          f.grid[i] = {kind = "empty"}
        else
          t.noKeyDrop = true
        end
        if routePossible(data, f, {}) then
          net[color] = net[color] - 1
        else
          f.grid[i] = t
          t.noKeyDrop = nil
        end
      end
    end
  end
  s.chestBrassRemaining = math.max(0, limit - net.gold)
end

function Generation.bindBloodKeys(data, s)
  local cfg = data.config
  for _, f in ipairs(s.floors) do
    local g = f.grid
    for i, key in ipairs(g) do
      if key.kind == "key" and key.color == "blood" and not key.prisonLoot and not key.vaultLoot and not key.branchCache and not key.visit then
        local room = Map.floorRegion(i - 1, function(n, from)
          local t, prev = g[n + 1], g[from + 1]
          return not floorEnd(f, n) and n ~= f.start and t.kind ~= "wall" and t.kind ~= "door" and t.kind ~= "ironMaiden" and not standing(data, t.kind) and not t.inspectOnly and (not t.approaches or includes(t.approaches, from)) and (not prev.approaches or includes(prev.approaches, n))
        end)
        local ink, carrier
        for _, n in ipairs(room) do
          local t = g[n + 1]
          if not t.bloodKey and not t.visit and not t.vaultLoot and not t.prisonLoot then
            if t.kind == "bloodWriting" and not t.writingRead then
              ink = t
              break
            end
            if not carrier and t.kind == "enemy" and f.index ~= 2 and not t.gateKey and not t.guardian and not t.noKeyDrop and not t.lootClaimed and not t.rematch and not t.drop and not t.ashSpirit and not t.ashTrial and t.type ~= "knight" and t.type ~= "mimic" and t.type ~= "yellowSoul" then
              local m = cfg.monsters[t.type]
              local drop = m.keyDrop or cfg.distribution.rewards.keyDrop
              if not m.noLoot and not m.bossMoves and drop and drop.chance == 100 and drop.min == 1 and drop.max == 1 then
                carrier = t
              end
            end
          end
        end
        if ink then
          ink.bloodKey = true
          g[i] = {kind = "empty"}
        elseif carrier then
          carrier.gateKey = "blood"
          g[i] = {kind = "empty"}
        else
          g[i] = {kind = "fallenHero", bloodKey = true}
        end
      end
    end
  end
end

function Generation.placeOpeningSpring(f)
  local g, old, lever, gate = f.grid
  for i, t in ipairs(g) do
    if t.kind == "spring" then
      old = i - 1
    elseif t.kind == "lever" then
      lever = i - 1
    elseif t.kind == "door" and t.color == "blood" and not includes(f.route, i - 1) then
      gate = i - 1
    end
  end
  if not (old and lever) or not gate then
    return false
  end
  local _, outside = Map.floorRegion(f.route[2], function(p)
    return p ~= gate and g[p + 1].kind ~= "wall"
  end)
  local room = Map.floorRegion(gate, function(p)
    return not outside[p] and g[p + 1].kind ~= "wall"
  end)
  for i = #room, 2, -1 do
    local at = room[i]
    if at ~= lever then
      for _, p in ipairs(around[at]) do
        local t = g[p + 1]
        if (t.kind == "wall" or t.kind == "empty") and next(t) == "kind" and next(t, "kind") == nil and math.abs(p % 8 - lever % 8) + math.abs(p // 8 - lever // 8) >= 3 and #mouths(g, p) == 1 then
          g[p + 1], g[old + 1] = g[old + 1], {kind = "empty"}
          return true
        end
      end
    end
  end
  return false
end

function Generation.restoreOpeningSpring(s)
  local f = s.floors[1]
  local g, start = f.grid, f.route and f.route[2]
  if not start then
    return
  end
  local old, lever
  for i, t in ipairs(g) do
    if t.kind == "spring" and not old then
      old = i - 1
    end
    if t.kind == "lever" and not lever then
      lever = i - 1
    end
  end
  if not old or g[old + 1].visit or g[old + 1].under then
    return
  end
  
  local function gate(p)
    return g[p + 1].kind == "door" or g[p + 1].openGate
  end
  
  local function walk(p)
    return g[p + 1].kind ~= "wall" and p ~= f.exit
  end
  
  local _, outside = Map.floorRegion(start, function(p)
    return walk(p) and not gate(p)
  end)
  if not outside[old] then
    return
  end
  local _, main = Map.floorRegion(start, function(p)
    return walk(p) and (not gate(p) or includes(f.route, p))
  end)
  local orb = f.openingLessonRoute and f.openingLessonRoute.orb
  local seat = orb and g[orb + 1].mentorSeat
  local best, rank = nil, -1
  for _, p in ipairs(Map.floorRegion(start, walk)) do
    local t = g[p + 1]
    if not outside[p] and t.kind == "empty" and next(t) == "kind" and next(t, "kind") == nil and (s.floor ~= 0 or p ~= s.pos) and p ~= f.start and p ~= seat then
      local safe, doorway = true, false
      for _, n in ipairs(around[p]) do
        if gate(n) then
          doorway = true
        end
        if n == lever or n == f.exit then
          safe = false
        end
      end
      if safe then
        local _, bypass = Map.floorRegion(start, function(n)
          return n ~= p and walk(n)
        end)
        local edges, clear = mouths(g, p), true
        for _, n in ipairs(edges) do
          if not bypass[n] then
            clear = false
          end
        end
        local score = (doorway and 0 or 8) + (clear and 4 or 0) + (main[p] and 0 or 2) + (#edges == 1 and 1 or 0)
        if rank <= score then
          best, rank = p, score
        end
      end
    end
  end
  if best then
    g[best + 1], g[old + 1] = g[old + 1], {kind = "empty"}
  end
end

local function openingLever(data, f, reserved)
  local g, gate = f.grid
  for i, t in ipairs(g) do
    if not includes(f.route, i - 1) and (t.kind == "door" and t.color == "blood" or t.openGate) then
      gate = i - 1
      break
    end
  end
  if not gate then
    return false
  end
  local start = f.route[2]
  local _, outside = Map.floorRegion(start, function(p)
    return p ~= gate and g[p + 1].kind ~= "wall"
  end)
  local access = Map.floorRegion(start, function(p)
    return g[p + 1].kind ~= "wall" and not floorEnd(f, p) and not standing(data, g[p + 1].kind)
  end)
  local room, seats = {}, {}
  for _, p in ipairs(access) do
    if p ~= gate and not outside[p] then
      room[#room + 1] = p
      seats[p] = true
    end
  end
  for index = 1, #room do
    local at = room[data.config.leverSide[1] == "far" and #room + 1 - index or index]
    local kind = g[at + 1].kind
    if kind ~= "door" and kind ~= "sealedChest" and kind ~= "goldChest" then
      for _, p in ipairs(around[at]) do
        local t = g[p + 1]
        if not t.landing and not t.approaches and not t.openGate and not reserved(p) and not includes(around[p], gate) then
          local near = mouths(g, p)
          if #near == 1 and near[1] == at and (t.kind == "wall" or t.kind == "empty" and seats[p]) then
            g[p + 1] = {kind = "lever"}
            return true
          end
        end
      end
    end
  end
  return false
end

local function openingCorpse(data, f, reserved)
  local g, gate, inside = f.grid
  for i, p in ipairs(f.route) do
    if g[p + 1].kind == "door" or g[p + 1].openGate then
      gate, inside = p, f.route[i + 1]
      break
    end
  end
  if not inside then
    return false
  end
  local front = trace(g, f.start, gate)
  if front[inside] then
    return false
  end
  
  local function solid(p)
    local k = g[p + 1].kind
    return k == "wall" or k == "door" or k == "up" or k == "down" or k == "enemy" or standing(data, k)
  end
  
  local region = Map.floorRegion(inside, function(p)
    return p ~= gate and not front[p] and not solid(p)
  end)
  for _, at in ipairs(region) do
    if not solid(at) then
      for _, p in ipairs(around[at]) do
        local t = g[p + 1]
        if (t.kind == "wall" or t.kind == "empty") and not includes(f.route, p) and not t.landing and not t.openGate and not t.approaches and not reserved(p) and #mouths(g, p) == 1 then
          local suitable = true
          for _, n in ipairs(around[p]) do
            if g[n + 1].kind == "door" or g[n + 1].openGate or n == f.exit then
              suitable = false
            end
          end
          for i = 1, 2 do
            local n = f.route[i]
            if 2 >= math.abs(n % 8 - p % 8) + math.abs(n // 8 - p // 8) then
              suitable = false
            end
          end
          if suitable then
            g[p + 1] = {kind = "fallenHero", beyondGate = true}
            return true
          end
        end
      end
    end
  end
  return false
end

local function fallenHero(f, reserved)
  local pass = {
    empty = true,
    key = true,
    gem = true,
    orb = true,
    potion = true,
    spring = true,
    lever = true,
    book = true,
    orbCase = true,
    soulFragment = true,
    campfire = true,
    woodChest = true,
    goldChest = true,
    sealedChest = true,
    altar = true
  }
  local g, queue, dist = f.grid, {
    f.start
  }, {
    [f.start] = 0
  }
  local pockets, niches, near = {}, {}, {}
  local i = 1
  while i <= #queue do
    local at = queue[i]
    if dist[at] < 5 then
      for _, p in ipairs(around[at]) do
        if not dist[p] then
          local t = g[p + 1]
          if t.kind == "wall" then
            if not reserved(p) or t.openingWall then
              local neighbors = mouths(g, p)
              if #neighbors == 1 and neighbors[1] == at and at ~= f.start then
                niches[#niches + 1] = p
              end
            end
          elseif pass[t.kind] then
            dist[p] = dist[at] + 1
            queue[#queue + 1] = p
          end
        end
      end
    end
    i = i + 1
  end
  for _, p in ipairs(queue) do
    if p ~= f.start and g[p + 1].kind == "empty" and not g[p + 1].landing and not reserved(p) then
      near[#near + 1] = p
      if not includes(f.route, p) and #mouths(g, p) == 1 then
        pockets[#pockets + 1] = p
      end
    end
  end
  local fallback, spot
  for _, list in ipairs({
    pockets,
    niches,
    near
  }) do
    for _, p in ipairs(list) do
      fallback = fallback or p
      local valid = true
      for _, n in ipairs(around[p]) do
        if g[n + 1].kind == "door" or g[n + 1].openGate then
          valid = false
          break
        end
      end
      if valid then
        spot = p
        break
      end
    end
    if spot then
      break
    end
  end
  spot = spot or fallback
  if spot then
    g[spot + 1] = {kind = "fallenHero"}
    return true
  end
end

local function finalizeMaze(data, f, seed)
  local hasBlood, service, hasLever = false, serviceKind(data, f.index), false
  local row = data.config.campaign[f.index + 1]
  if (row.boss or {}).type == "ripperJack" or (row.vanguard or {}).type == "ripperJack" then
    for i, t in ipairs(f.grid) do
      if t.type == "ripperJack" then
        local above = f.grid[i - 8]
        if not above or above.landing or above.openGate or above.prisonGate or above.kind ~= "empty" and above.kind ~= "wall" then
          return
        end
        f.jackSeat = i - 1
        break
      end
    end
  end
  for _, t in ipairs(f.grid) do
    if t.kind == "door" and t.color == "blood" then
      hasBlood = true
    end
    if t.kind == "lever" then
      hasLever = true
    end
  end
  if f.index == 0 and not hasBlood then
    return
  end
  if service then
    local found = false
    for _, p in ipairs(f.route) do
      local kind = f.grid[p + 1].kind
      if kind == "spring" or kind == "mabelRest" then
        found = true
        break
      end
    end
    if not found then
      return
    end
  end
  local boss = (data.config.campaign[f.index + 1].boss or {}).type
  if f.index == 6 and boss and not Prison.owl(data, f, guardian, seed, around) then
    return
  end
  local reserved = occupancy(data, f)
  if not hasLever then
    local place = f.index == 0 and openingLever or branchLever
    if not place(data, f, reserved) then
      return
    end
  end
  f.gateOpen = false
  for i, t in ipairs(f.grid) do
    if t.kind == "door" and not gateSite(f.grid, i - 1) then
      return
    end
  end
  if f.index == 0 then
    if not openingCorpse(data, f, reserved) then
      return
    end
    f.openingChestMigrated, f.openingSideLayout = true, true
    for _, t in ipairs(f.grid) do
      if t.kind == "sealedChest" then
        t.kind, t.mimicGear = "goldChest", "knightSword"
        break
      end
    end
  elseif (f.index == 6 or boss == "kaiser") and not fallenHero(f, reserved) then
    return
  end
  return f
end

function Generation.baseFloor(data, seed, index, offset)
  local special = Generation.specialFloor(data, seed, index, offset)
  if special then
    return special
  end
  local row = data.config.campaign[index + 1]
  if not row then
    return nil, "floorIndex"
  end
  local cornerLayout = row.bossRoom == "cornerPrison"
  local layout = cornerLayout and data.catalog.rules.cornerRoomSources[(row.boss or {}).type] or row.bossRoom
  local corner = cornerLayout and Prison.cornerIndex(data, seed, index, shuffle)
  local exitColumn = index == 18 and math.floor(Map.rng(seed ~ 1298231929)() * 8) or nil
  local depth = data.config.depth
  local campColumn = depth.campColumnMin - 1 + math.floor(Map.rng(seed ~ 653933337)() * (depth.campColumnMax - depth.campColumnMin + 1))
  local roll = seed + (offset or 0) & 4294967295
  for i = 1, 4096 do
    local f
    if layout == "centralPrison" then
      f = Prison.central(data, index, Generation.enemy, guardian, serviceKind, around)
    else
      f = Generation.mazeAttempt(data, roll, index, exitColumn, campColumn)
    end
    if f and cornerLayout then
      f = Prison.corner(data, f, corner, roll, shuffle, around, serviceKind)
    end
    if f then
      f = finalizeMaze(data, f, seed)
      if f then
        return f
      end
    end
    roll = roll + 131 & 4294967295
  end
  return nil, "layoutAttempts"
end

function Generation.create(data, seed, offset)
  local stats = data.config.vitality
  local run = {
    version = 1,
    firstOrbLesson = {stage = "waiting"},
    combatGrowthVersion = 1,
    seed = seed & 4294967295,
    floor = 0,
    pos = 0,
    hp = stats.initialHp,
    maxHp = stats.initialHp,
    atk = stats.initialAtk,
    def = stats.initialDef,
    gold = 0,
    journeyVersion = 1,
    wines = 0,
    keys = {
      gold = 0,
      blood = 0,
      blue = 0
    },
    floors = {},
    owlAwake = false,
    dead = false,
    ending = Data.null,
    mabelStage = "idle",
    steps = 0,
    kills = 0,
    bestiaryDefeats = Data.decode("[]"),
    log = Data.decode("[]")
  }
  for index = 0, #data.config.campaign - 1 do
    if data.yieldBuild then
      data.yieldBuild()
    end
    local floor, reason = Generation.baseFloor(data, seed, index, offset)
    if not floor then
      return nil, reason
    end
    run.floors[index + 1] = floor
  end
  return run
end

return Generation
