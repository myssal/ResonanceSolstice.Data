local Map = require("BSTower/Map")
local Data = require("BSTower/Data")
local F = {}

local function has(list, target)
  for _, v in ipairs(list or {}) do
    if v == target then
      return true
    end
  end
  return false
end

local function neighbors(p)
  local row = {}
  if 8 <= p then
    row[#row + 1] = p - 8
  end
  if p < 56 then
    row[#row + 1] = p + 8
  end
  if p % 8 > 0 then
    row[#row + 1] = p - 1
  end
  if p % 8 < 7 then
    row[#row + 1] = p + 1
  end
  return row
end

local function plain(t)
  if not t or t.kind ~= "empty" then
    return false
  end
  for k in pairs(t) do
    if k ~= "kind" then
      return false
    end
  end
  return true
end

local walkable = {}
for _, id in ipairs({
  "empty",
  "gearDrop",
  "gem",
  "potion",
  "key",
  "orb",
  "orbCase",
  "soulFragment",
  "book",
  "lever",
  "spring",
  "altar",
  "woodChest",
  "goldChest",
  "sealedChest",
  "rabbitDrop",
  "fallenHero",
  "karlLetter",
  "bloodWriting",
  "campfire",
  "lievBear",
  "nordenWatch"
}) do
  walkable[id] = true
end

local function dropSeats(w, origin)
  local f, s = w:floor(), w.state
  
  local function reachable(p)
    local t = f.grid[p + 1]
    return walkable[t.kind] and not t.visit and not t.inspectOnly and w:anchor(p) == p and not w:covering(p) and not w:guard(t, p)
  end
  
  local order = Map.floorRegion(s.pos, function(p, from)
    local a, b = f.grid[p + 1].approaches, f.grid[from + 1].approaches
    return reachable(p) and (not a or has(a, from)) and (not b or has(b, p))
  end)
  local seats = {}
  for _, p in ipairs(order) do
    if p ~= s.pos and p ~= f.start and p ~= f.exit and plain(f.grid[p + 1]) and reachable(p) then
      seats[#seats + 1] = p
    end
  end
  
  local function rank(p)
    return 64 * ((p % 8 - origin % 8) ^ 2 + (p // 8 - origin // 8) ^ 2) + p
  end
  
  table.sort(seats, function(a, b)
    return rank(a) < rank(b)
  end)
  return seats
end

function F.courtSeat(w, origin)
  local f = w:floor()
  local g = f.grid
  local lit = f.courtLayout == 2 and w.data.config.interface.sceneShadow.courtLightPairs > 1 and g[26].decoration == "courtMourner" and g[31].decoration == "courtMourner" and g[34].kind == "empty" and g[39].kind == "empty"
  for _, p in ipairs(dropSeats(w, origin)) do
    if not lit or p ~= 33 and p ~= 38 then
      return p
    end
  end
end

function F.drop(w, origin, item, pick)
  local f = w:floor()
  local seats = dropSeats(w, origin)
  local p = 0 < #seats and seats[pick and pick(#seats) or 1]
  if not p then
    f.pendingFloorDrops = f.pendingFloorDrops or Data.decode("[]")
    f.pendingFloorDrops[#f.pendingFloorDrops + 1] = {origin = origin, item = item}
    return
  end
  if item.kind == "bearDrop" then
    f.grid[p + 1] = {kind = "empty", visit = item}
  else
    item.under = f.grid[p + 1]
    f.grid[p + 1] = item
  end
  return p
end

function F.dropSpareKey(w, origin)
  local f = w:floor()
  local reserved = {}
  for _, tile in ipairs(f.grid) do
    if type(tile.mentorSeat) == "number" then
      reserved[tile.mentorSeat] = true
    end
  end
  local item = {kind = "key", color = "gold"}
  for _, p in ipairs(dropSeats(w, origin)) do
    if p ~= origin and not reserved[p] then
      f.grid[p + 1] = item
      return p
    end
  end
  f.pendingFloorDrops = f.pendingFloorDrops or Data.decode("[]")
  f.pendingFloorDrops[#f.pendingFloorDrops + 1] = {origin = origin, item = item}
end

function F.splitKeyBundle(w, f, p)
  f.grid[p + 1].branchCache = nil
  for _, gate in ipairs(f.grid) do
    if gate.kind == "door" and gate.keyExchange then
      gate.spareKeyOrigin = p
      return
    end
  end
  if f == w:floor() then
    F.dropSpareKey(w, p)
    return
  end
  f.pendingFloorDrops = f.pendingFloorDrops or Data.decode("[]")
  f.pendingFloorDrops[#f.pendingFloorDrops + 1] = {
    origin = p,
    item = {kind = "key", color = "gold"}
  }
end

function F.releaseDrops(w)
  local f = w:floor()
  local pending = f.pendingFloorDrops
  if not pending or #pending == 0 then
    return false
  end
  f.pendingFloorDrops = nil
  for _, row in ipairs(pending) do
    if row.item.kind == "key" then
      F.dropSpareKey(w, row.origin)
    else
      F.drop(w, row.origin, row.item)
    end
  end
  return not f.pendingFloorDrops or #f.pendingFloorDrops < #pending
end

function F.separateClue(w, p)
  local t = w:tile(p)
  local top = t.visit or t
  if top.kind ~= "lievBear" and top.kind ~= "storyDiary" and top.decoration ~= "memoryBear" then
    return
  end
  if t.visit and w.floorLoot[t.kind] then
    t.visit = nil
  elseif not t.visit and t.under and w.floorLoot[t.under.kind] then
    w:floor().grid[p + 1] = t.under
  else
    return
  end
  top.under, top.underVisit = nil, nil
  F.drop(w, p, top)
end

local function floorEnd(f, p)
  local t = f.grid[p + 1]
  return p == f.exit or t.kind == "up" or t.kind == "down" and f.index ~= 0
end

local function floorAccess(w, closeDoors)
  local f = w:floor()
  local g, near, road = f.grid, neighbors(f.start), f.route[2]
  local landing
  if has(near, road) and g[road + 1].landing then
    landing = road
  end
  if not landing then
    for _, p in ipairs(near) do
      if g[p + 1].landing then
        landing = p
        break
      end
    end
  end
  if not landing and has(near, road) then
    landing = road
  end
  if not landing then
    for _, p in ipairs(near) do
      if g[p + 1].kind == "empty" then
        landing = p
        break
      end
    end
  end
  
  local function pass(n)
    local t = g[n + 1]
    local k = t.kind
    return k ~= "wall" and not floorEnd(f, n) and k ~= "merchant" and k ~= "livia" and k ~= "mabelRest" and k ~= "mabel" and not w.extraNpc[k] and (not closeDoors or k ~= "door" and not t.openGate and not t.prisonGate and n ~= (f.vaultRoom or {}).gate and n ~= (f.owlRoom or {}).gate)
  end
  
  if not landing or not pass(landing) then
    return {}, {}
  end
  return Map.floorRegion(landing, pass)
end

local function storyGround(w, origin)
  local f, s = w:floor(), w.state
  local all, available = floorAccess(w)
  local nearby = Map.floorRegion(origin, function(n)
    return available[n]
  end)
  for _, sites in ipairs({nearby, all}) do
    for _, p in ipairs(sites) do
      if available[p] and plain(f.grid[p + 1]) and p ~= f.start and p ~= f.exit and p ~= s.pos and w:anchor(p) == p and not w:covering(p) then
        return p
      end
    end
  end
end

local function storyProp(w, origin, item)
  local f = w:floor()
  local p = storyGround(w, origin)
  if p then
    f.grid[p + 1] = item
    return
  end
  f.pendingFloorDrops = f.pendingFloorDrops or Data.decode("[]")
  for _, r in ipairs(f.pendingFloorDrops) do
    if r.origin == origin and r.item.kind == item.kind and r.item.fragment == item.fragment then
      return
    end
  end
  f.pendingFloorDrops[#f.pendingFloorDrops + 1] = {origin = origin, item = item}
end

function F.storyVictory(w, p, enemy)
  local f, s = w:floor(), w.state
  local item
  local memory = s.floor == 13 and enemy.type == "sleepGod" and enemy.guardian and "mabelMemory14" or s.floor == 19 and enemy.type == "lakeGod" and enemy.guardian and "mabelMemory20" or s.floor == 22 and enemy.wineEye and "mabelMemory23" or s.floor == 23 and enemy.type == "blackGoat" and enemy.guardian and "mabelMemory24"
  if memory and not enemy.ashTrial and not has(s.clues, memory) then
    local layout = require("BSTower/WorldLateAdapter")(w, require("BSTower/WorldStoryLayout"))
    layout.tenthPrize(s, f, p, memory)
    return
  end
  if s.floor == 13 and enemy.type == "frostEye" and not enemy.ashTrial and not f.emmaDiaryDropped and not has(s.clues, "emmaDiary14") then
    local layout = require("BSTower/WorldLateAdapter")(w, require("BSTower/WorldStoryLayout"))
    layout.placeStoryDiary(s, f, p, "emmaDiary14")
    f.emmaDiaryDropped = true
    return
  end
  if not enemy.ashTrial and (s.floor == 8 or s.floor == 9 or s.floor == 12) then
    local layout = require("BSTower/WorldLateAdapter")(w, require("BSTower/WorldStoryLayout"))
    if s.floor == 8 and enemy.type == "dullEagle" and enemy.guardian then
      f.edithMist = {p = p}
      if not f.edithDiaryDropped then
        layout.placeEdithDiary(s, f, p)
      end
    elseif s.floor == 9 and f.tenthSideRooms then
      if enemy.type == "fireImp" and (p % 8 == 1 or p % 8 == 6) then
        layout.tenthPrize(s, f, p, p % 8 == 1 and "sabinaDiary10" or "lievMemory10")
      elseif enemy.type == "infernal" and enemy.guardian then
        layout.tenthPrize(s, f, p, "mabelMemory10")
      end
    elseif s.floor == 12 and (enemy.type == "sleeperLost" or enemy.type == "sleeperTrace" or enemy.type == "sleeperWard") and not f.thirteenthDiaryDropped and not has(s.clues, "sabinaDiary13") then
      layout.placeStoryDiary(s, f, p, "sabinaDiary13")
      f.thirteenthDiaryDropped = true
    end
    return
  end
  if s.floor == 3 and enemy.drop and enemy.drop.storyMimic then
    item = {
      kind = "lievBear",
      decoration = "greenBear",
      fragment = "lievMemory4"
    }
  elseif s.floor == 3 and enemy.type == "stormLord" or s.floor == 4 and enemy.storyEye then
    item = {
      kind = "storyDiary",
      fragment = "sabinaDiary" .. s.floor + 1
    }
  elseif enemy.storyDiaryDrop and (s.floor == 7 or s.floor == 16 or s.floor == 17 or s.floor == 18) then
    item = {
      kind = "storyDiary",
      fragment = enemy.storyDiaryDrop
    }
  end
  if not item or has(s.clues, item.fragment) then
    return
  end
  for _, cell in ipairs(f.grid) do
    if (cell.visit or cell).fragment == item.fragment then
      return
    end
  end
  for _, row in ipairs(f.pendingFloorDrops or {}) do
    if row.item.fragment == item.fragment then
      return
    end
  end
  storyProp(w, p, item)
end

local function fragment(cell)
  if not cell then
    return
  end
  local t = cell.visit or cell
  if t.decoration == "memoryBear" then
    return t.fragment or "mabelMemory1"
  end
  if t.decoration == "greenBear" or t.kind == "lievBear" then
    return t.fragment or "lievMemory11"
  end
end

local function uncover(f, p)
  local cell = f.grid[p + 1]
  local bear = cell.visit or cell
  if cell.visit then
    cell.visit = nil
    if cell.decoration == bear.decoration or cell.decoration == bear.kind then
      cell.decoration = nil
    end
  elseif bear.under then
    f.grid[p + 1] = bear.under
  else
    cell.decoration, cell.fragment, cell.inspectOnly = nil, nil, nil
    if cell.kind == "lievBear" then
      cell.kind = "empty"
    end
  end
end

function F.investigateBear(w, p)
  local s, f = w.state, w:floor()
  local cell = f.grid[p + 1]
  local id = fragment(cell)
  if not id or s.dead or s.activeBattle and s.activeBattle ~= Data.null or 1 < math.abs(s.pos % 8 - p % 8) + math.abs(s.pos // 8 - p // 8) then
    return
  end
  local bear = cell.visit or cell
  local reward = w.data.config.bearDrops[bear.decoration == "memoryBear" and "memoryBear" or "greenBear"]
  if not reward then
    return
  end
  uncover(f, p)
  cell = f.grid[p + 1]
  cell.visit = {
    kind = "bearDrop",
    id = reward,
    onBearCell = true,
    underVisit = cell.visit
  }
  s.investigatedBears = s.investigatedBears or {}
  s.investigatedBears[id] = true
  return id
end

function F.memoryBear(w)
  local s = w.state
  if not s.investigatedBears then
    s.investigatedBears = {}
    for _, floor in ipairs(s.floors) do
      for i, t in ipairs(floor.grid) do
        local id = fragment(t)
        if id and has(s.clues, id) then
          s.investigatedBears[id] = true
          uncover(floor, i - 1)
        end
      end
    end
  end
  local f = w:floor()
  local id = f.index == 0 and "mabelMemory1" or "mabelMemory4"
  local seatKey = f.index == 0 and "firstBearSeat" or "leverMemorySeat"
  local landed = f[seatKey]
  local read = s.investigatedBears[id]
  for i, t in ipairs(f.grid) do
    if f.index == 0 then
      t.memoryBear = nil
    end
    if fragment(t) == id and (not (not read and f.gateOpen) or i - 1 ~= landed) then
      uncover(f, i - 1)
    end
  end
  if not (not read and f.gateOpen) or landed and fragment(f.grid[landed + 1]) == id then
    return
  end
  local seat
  for _, p in ipairs(neighbors(f.exit)) do
    local t = f.grid[p + 1]
    local vacant = t.kind == "empty"
    for k in pairs(t) do
      if k ~= "kind" and k ~= "landing" then
        vacant = false
      end
    end
    if vacant and s.pos ~= p and w:anchor(p) == p and not w:covering(p) then
      seat = p
      break
    end
  end
  seat = seat or storyGround(w, f.exit)
  if seat then
    f.grid[seat + 1].decoration, f.grid[seat + 1].fragment, f[seatKey] = "memoryBear", id, seat
  end
end

local function portalBear(w)
  local layout = require("BSTower/WorldLateAdapter")(w, require("BSTower/WorldStoryLayout"), true)
  layout.preparePortalBear(w.state, w:floor())
end

function F.openingBlock(w)
  local s, f = w.state, w:floor()
  if s.floor ~= 0 or not f.openingLessonRoute and 0 < (s.deepest or 0) then
    return
  end
  if (s.firstOrbLesson or {}).stage ~= "taught" then
    return "openingLessonOrb"
  end
  local guard = (f.openingLessonRoute or {}).guard
  if guard and f.grid[guard + 1].orbLessonGuard then
    return "openingLessonGuard"
  end
end

function F.pullLever(w, p)
  local s, f = w.state, w:floor()
  local tile = w:tile(p)
  if not (not s.dead and not f.terminalRoom and not f.gateOpen and not F.openingBlock(w) and tile) or tile.kind ~= "lever" or math.abs(s.pos % 8 - p % 8) + math.abs(s.pos // 8 - p // 8) > 1 then
    return false
  end
  if p ~= s.pos then
    w:faceContact(p)
  end
  f.gateOpen = true
  if s.floor == 0 or s.floor == 3 then
    F.memoryBear(w)
  end
  if s.floor == 10 then
    portalBear(w)
  end
  if s.floor == 23 and f.goatStory and not f.leverBearDropped and not has(s.clues, "lievMemory24") then
    storyProp(w, f.exit, {
      kind = "lievBear",
      decoration = "greenBear",
      fragment = "lievMemory24"
    })
    f.leverBearDropped = true
  end
  return true
end

function F.stairLanding(w, f, anchor, avoid)
  local near = neighbors(anchor)
  local road = anchor == f.start and f.route[2] or f.route[#f.route - 1]
  local order = {}
  if has(near, road) then
    order[1] = road
  end
  for _, p in ipairs(near) do
    if p ~= road then
      order[#order + 1] = p
    end
  end
  local g = f.grid
  local rt = g[road + 1]
  if has(near, road) and w.floorLoot[rt.kind] and rt.landing then
    return road
  end
  if f.terminalRoom == "blood" and anchor == f.exit and rt.kind == "ironMaiden" then
    return road
  end
  for _, p in ipairs(order) do
    local t = g[p + 1]
    if t.landing and (t.kind == "empty" or t.kind == "fallenHero" or t.kind == "bloodWriting" or t.kind == "doll" and t.kicked) then
      return p
    end
  end
  
  local function usable(p)
    local k = g[p + 1].kind
    return p ~= f.start and p ~= f.exit and (k == "empty" or k == "gem" or k == "potion" or k == "orb" or k == "orbCase" or k == "key" or k == "soulFragment" or k == "book")
  end
  
  local spot
  for _, p in ipairs(order) do
    if usable(p) then
      spot = p
      break
    end
  end
  if not spot then
    return nil, "invalidSpot"
  end
  local old = g[spot + 1]
  g[spot + 1] = {kind = "empty", landing = true}
  if old.kind ~= "empty" then
    local region = Map.floorRegion(spot, usable)
    local free
    for _, p in ipairs(region) do
      if p ~= avoid and not g[p + 1].landing and g[p + 1].kind == "empty" then
        free = p
        break
      end
    end
    if free then
      g[free + 1] = old
    else
      old.landing = true
      g[spot + 1] = old
    end
  end
  return spot
end

F.floorAccess = floorAccess
return F
