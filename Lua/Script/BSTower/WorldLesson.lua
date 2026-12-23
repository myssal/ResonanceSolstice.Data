local Map = require("BSTower/Map")
local Data = require("BSTower/Data")
local Lesson = {}

local function contains(list, value)
  for _, v in ipairs(list or {}) do
    if value == v then
      return true
    end
  end
  return false
end

local function neighbors(p)
  local v = {}
  if 8 <= p then
    v[#v + 1] = p - 8
  end
  if p < 56 then
    v[#v + 1] = p + 8
  end
  if p % 8 > 0 then
    v[#v + 1] = p - 1
  end
  if p % 8 < 7 then
    v[#v + 1] = p + 1
  end
  return v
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

local function nearby(center, q)
  return math.abs(q % 8 - center % 8) <= 1 and math.abs(q // 8 - center // 8) <= 1
end

local function standing(world, kind)
  return kind == "merchant" or kind == "livia" or kind == "mabelRest" or kind == "mabel" or world.extraNpc[kind]
end

local function floorEnd(f, p)
  local t = f.grid[p + 1]
  return p == f.exit or t.kind == "up" or t.kind == "down" and f.index ~= 0
end

local function mouths(f, p)
  local result = {}
  for _, q in ipairs(neighbors(p)) do
    if f.grid[q + 1].kind ~= "wall" then
      result[#result + 1] = q
    end
  end
  return result
end

local function connected(sides, region, walk)
  for _, p in ipairs(sides) do
    if not region[p] then
      if walk and walk(p) then
        return false
      end
      local adjacent = false
      for _, q in ipairs(neighbors(p)) do
        if region[q] then
          adjacent = true
          break
        end
      end
      if not adjacent then
        return false
      end
    end
  end
  return true
end

local function npcRoomSeat(world, p)
  local f = world:floor()
  if f.grid[p + 1].kind == "whiteCrow" then
    return p < 8
  end
  local g = f.grid
  local sides = mouths(f, p)
  if #sides == 0 or g[p + 1].trainSeat or contains((f.vaultRoom or {}).soloCells, p) then
    return false
  end
  
  local function terrain(n)
    local t = g[n + 1]
    return not floorEnd(f, n) and t.kind ~= "door" and not t.prisonGate and not t.openGate
  end
  
  for _, n in ipairs(sides) do
    if not terrain(n) then
      return false
    end
  end
  if #sides == 1 then
    return not standing(world, g[sides[1] + 1].kind)
  end
  local _, region = Map.floorRegion(sides[1], function(n)
    return n ~= p and nearby(p, n) and g[n + 1].kind ~= "wall" and terrain(n)
  end)
  for _, q in ipairs(sides) do
    if not region[q] then
      return false
    end
  end
  
  local function walk(n)
    local t = g[n + 1]
    return not floorEnd(f, n) and not standing(world, t.kind) and not t.visit and not t.inspectOnly and t.kind ~= "wall" and t.kind ~= "door" and t.kind ~= "enemy" and t.kind ~= "sealedChest" and t.kind ~= "storyDiary" and t.kind ~= "ironMaiden" and world:anchor(n) == n
  end
  
  if f.library and p == world.data.catalog.library.polarBearSeat and g[p + 1].kind == "polarBear" then
    return walk(p + 1)
  end
  local start
  for _, q in ipairs(sides) do
    if walk(q) then
      start = q
      break
    end
  end
  if not start then
    return false
  end
  _, region = Map.floorRegion(start, function(n)
    return n ~= p and nearby(p, n) and walk(n)
  end)
  return connected(sides, region, walk)
end

local function fitsOthers(world, p)
  local grid = world:floor().grid
  local old = grid[p + 1]
  grid[p + 1] = {kind = "livia"}
  local valid = true
  for y = math.max(0, p // 8 - 1), math.min(7, p // 8 + 1) do
    for x = math.max(0, p % 8 - 1), math.min(7, p % 8 + 1) do
      local n = y * 8 + x
      if n ~= p and standing(world, grid[n + 1].kind) and not npcRoomSeat(world, n) then
        valid = false
        break
      end
    end
    if not valid then
      break
    end
  end
  grid[p + 1] = old
  return valid
end

local function reserved(world, p, kind)
  local f = world:floor()
  local g, t = f.grid, f.grid[p + 1]
  if t.leverBearSeat or p == f.farewellSeat or (t.visit or t).kind == "bloodWriting" or f.fifthHall and 42 <= p and p % 8 >= 2 or contains(f.jackArena, p) or f.bossRoom == "cornerPrison" and contains(f.vaultRoom.reserved, p) then
    return true
  end
  local owner = world:covering(p)
  if owner then
    if not (kind and world.floorLoot[kind]) or t.kind == "wall" then
      return true
    end
    local id = g[owner + 1].type
    if id == "oniWarrior" or id == "oldKing" then
      return true
    end
    for _, point in ipairs(world.shapes[id]) do
      if point[1] == p % 8 - owner % 8 and point[2] == p // 8 - owner // 8 then
        return point[4]
      end
    end
    return false
  end
  return f.terminalRoom and (t.kind == "wall" or f.mabelSeat and p % 8 >= 2 and p % 8 <= 4 and 1 <= p // 8 and p // 8 <= 3) or f.eyeSeat and nearby(f.eyeSeat, p) or t.openingWall or contains((f.vaultRoom or {}).reserved, p) or f.owlRoom and (p == 38 or p < 32 and p % 8 >= 4) or t.kind == "wall" and (p % 8 > 0 and g[p].kind == "door" or p % 8 < 7 and g[p + 2].kind == "door")
end

local function leavesPassage(world, p)
  local f = world:floor()
  local g = f.grid
  local t = g[p + 1]
  if t.kind == "wall" or t.carvedNook then
    return true
  end
  local sides = mouths(f, p)
  if #sides <= 1 then
    return true
  end
  
  local function clear(n)
    return n ~= p and g[n + 1].kind == "empty" and not g[n + 1].approaches and not floorEnd(f, n) and world:anchor(n) == n and not reserved(world, n) and nearby(p, n)
  end
  
  local start
  for _, q in ipairs(sides) do
    if clear(q) then
      start = q
      break
    end
  end
  if not start then
    return false
  end
  local _, region = Map.floorRegion(start, clear)
  return connected(sides, region)
end

local function firstSeat(world, origin, preferred, nearby, occupied, planning)
  local f = world:floor()
  local g = f.grid
  if contains(f.orbSeats, origin) then
    local seat = f.terminalRoom == "blood" and origin - 8 or origin == 50 and 42 or origin == 46 and 45 or origin + 8
    local t = g[seat + 1]
    if seat ~= occupied and t and t.kind == "empty" and (not occupied or leavesPassage(world, seat)) and not t.landing and world:anchor(seat) == seat and npcRoomSeat(world, seat) and fitsOthers(world, seat) then
      return seat
    end
  end
  
  local function free(p)
    local t = g[p + 1]
    return p ~= occupied and p ~= f.start and p ~= f.exit and (not occupied or leavesPassage(world, p)) and not t.landing and not t.openingWall and (not f.terminalRoom or t.kind ~= "wall") and not world:covering(p) and npcRoomSeat(world, p) and fitsOthers(world, p)
  end
  
  local function empty(p)
    return plain(g[p + 1]) and free(p)
  end
  
  local function wall(p)
    if not (planning and g[p + 1].kind == "wall" and free(p)) or f.tenthSideRooms and contains({
      40,
      47,
      50,
      53,
      58,
      61
    }, p) then
      return false
    end
    for _, n in ipairs(neighbors(p)) do
      local t = g[n + 1]
      if n // 8 == p // 8 and (t.kind == "door" or t.openGate or t.prisonGate) then
        return false
      end
    end
    return true
  end
  
  local near = neighbors(origin)
  if contains(near, preferred) and (wall(preferred) or empty(preferred)) then
    return preferred
  end
  for _, n in ipairs(near) do
    if empty(n) then
      return n
    end
  end
  for _, n in ipairs(near) do
    if wall(n) then
      return n
    end
  end
  if not nearby then
    return
  end
  local room = Map.floorRegion(origin, function(n)
    local k = g[n + 1].kind
    return not floorEnd(f, n) and not standing(world, k) and k ~= "wall" and k ~= "door" and k ~= "enemy" and k ~= "sealedChest" and world:anchor(n) == n
  end)
  for _, p in ipairs(room) do
    for _, q in ipairs(neighbors(p)) do
      if q ~= origin and (wall(q) or empty(q)) then
        return q
      end
    end
  end
end

function Lesson.echoSeat(f, preferred)
  local orb = (f.openingLessonRoute or {}).orb
  if f.index ~= 0 or type(orb) ~= "number" then
    return
  end
  if preferred == nil then
    preferred = f.grid[orb + 1].mentorSeat
  end
  if contains(neighbors(orb), preferred) and plain(f.grid[preferred + 1]) then
    return preferred
  end
end

local function seatTeacher(world, p, preferred)
  local s, f = world.state, world:floor()
  local main = (f.openingLessonRoute or {}).orb
  local echo = Lesson.echoSeat(f, main == p and preferred or nil)
  if echo and (not (echo ~= s.pos and npcRoomSeat(world, echo)) or not fitsOthers(world, echo)) then
    echo = nil
  end
  local seat = echo and contains(neighbors(p), echo) and echo or firstSeat(world, p, preferred, true, s.pos, false)
  if not seat and type(main) == "number" and main ~= p then
    seat = echo or firstSeat(world, main, f.grid[main + 1].mentorSeat, true, s.pos, false)
  end
  if seat then
    local actor = {
      kind = "livia",
      firstOrbTeacher = true,
      carvedNook = f.grid[seat + 1].kind == "wall"
    }
    if seat == echo then
      actor.echoNook = true
    end
    f.grid[seat + 1] = actor
  end
  return seat
end

function Lesson.restoreTeacher(world)
  local s = world.state
  local q = s.firstOrbLesson
  if not (s.floor == 0 and type(q) == "table" and q.floor == 0 and (q.stage == "arrived" or q.stage == "taught") and type(q.origin) == "number" and world:tile(q.origin)) or not contains(world.data.config.loot.livia.floors, 1) then
    return
  end
  local t = world:tile(q.seat)
  if t and t.kind == "livia" and t.firstOrbTeacher then
    return
  end
  for i, tile in ipairs(world:floor().grid) do
    if tile.kind == "livia" then
      if tile.firstOrbTeacher then
        q.seat = i - 1
      end
      return
    end
  end
  q.seat = seatTeacher(world, q.origin, type(q.seat) == "number" and q.seat or nil) or Data.null
end

function Lesson.begin(world, p, tile)
  local s = world.state
  local depth = s.floor + 1
  local row = (world.data.catalog.rules.npcFloorEvents.livia or {})[tostring(depth)]
  if not ((s.firstOrbLesson or {}).stage == "waiting" and row) or row.event ~= "firstOrb" or not contains(world.data.config.loot.livia.floors, depth) then
    return false
  end
  local seat = seatTeacher(world, p, tile.mentorSeat)
  s.firstOrbLesson = {
    stage = "arrived",
    floor = s.floor,
    origin = p,
    seat = seat or Data.null
  }
  if seat and s.floor == 0 then
    local dx, dy = seat % 8 - s.pos % 8, seat // 8 - s.pos // 8
    s.facing = math.abs(dx) > math.abs(dy) and {
      dx < 0 and -1 or 1,
      0
    } or {
      0,
      dy < 0 and -1 or 1
    }
  end
  return true
end

function Lesson.guidesAllowed(data, s, profile)
  if s.difficulty ~= data.catalog.rules.difficultyIds[1] then
    return false
  end
  local seeds = profile and profile.guideSeeds or {}
  return #seeds < 2 or contains(seeds, s.seed)
end

function Lesson.finish(world, guided)
  local s = world.state
  if (s.firstOrbLesson or {}).stage ~= "arrived" then
    return false
  end
  if not contains(s.learned, "spellblade") then
    s.learned[#s.learned + 1] = "spellblade"
  end
  s.magicGuidePending = guided ~= false and s.difficulty == world.data.config.difficulties[1].id
  s.firstOrbLesson.stage = "taught"
  return true
end

Lesson.firstSeat = firstSeat
Lesson.npcRoomSeat = npcRoomSeat
Lesson.fitsOthers = fitsOthers
Lesson.leavesPassage = leavesPassage
Lesson.reserved = reserved
Lesson.standing = standing
Lesson.neighbors = neighbors
Lesson.plain = plain
return Lesson
