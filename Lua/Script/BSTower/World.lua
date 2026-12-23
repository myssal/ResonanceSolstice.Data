local Map = require("BSTower/Map")
local Data = require("BSTower/Data")
local Lesson = require("BSTower/WorldLesson")
local Generation = require("BSTower/WorldGeneration")
local Fixtures = require("BSTower/WorldFixtures")
local World = {}
World.__index = World

local function set(list)
  local result = {}
  for _, value in ipairs(list) do
    result[value] = true
  end
  return result
end

local fixtures = set({
  "orb",
  "gearDrop",
  "fallenHero",
  "bloodWriting",
  "karlLetter",
  "lievBear",
  "nordenWatch",
  "rabbitDrop",
  "book",
  "lever",
  "altar",
  "spring",
  "doll",
  "woodChest",
  "goldChest",
  "sealedChest"
})
local stop = set({
  "enemy",
  "door",
  "merchant",
  "livia",
  "mabelRest",
  "mabel",
  "ironMaiden",
  "sanctumClot"
})
local transit = set({
  "empty",
  "key",
  "gem",
  "potion",
  "soulFragment",
  "orbCase",
  "orb"
})
local sceneOnly = set({
  "fallenHero",
  "bloodWriting",
  "karlLetter",
  "lievBear",
  "rabbitDrop",
  "gearDrop"
})
local dreamGuards = set({
  "sleepGod",
  "blackGoat",
  "lakeGod",
  "oniWarrior",
  "oldKing"
})

local function integer(v)
  return type(v) == "number" and v % 1 == 0
end

local function present(value)
  return value and value ~= Data.null
end

local function cell(p)
  return integer(p) and 0 <= p and p < 64
end

local function near(a, b)
  return cell(a) and cell(b) and math.abs(a % 8 - b % 8) + math.abs(math.floor(a / 8) - math.floor(b / 8)) == 1
end

local function hasBear(t)
  t = t.visit or t
  return t.decoration == "memoryBear" or t.decoration == "greenBear" or t.kind == "lievBear"
end

local function mimic(t)
  return t.kind == "enemy" and t.type == "mimic" and not t.revealed and not t.drop and not t.maxHp and not t.firstSpent
end

local function footprints(monsters)
  local shapes = {}
  for id, monster in pairs(monsters) do
    local rows = monster.footprint
    if rows then
      local ax, ay
      for y, row in ipairs(rows) do
        local x = row:find("@", 1, true)
        if x then
          ax, ay = x, y
          break
        end
      end
      if ax then
        local points = {}
        for y, row in ipairs(rows) do
          for x = 1, #row do
            local mark = row:sub(x, x)
            if mark ~= "." then
              points[#points + 1] = {
                x - ax,
                y - ay,
                mark ~= "B" or y == ay,
                mark ~= "B"
              }
            end
          end
        end
        shapes[id] = points
      end
    end
  end
  return shapes
end

function World.fresh(data, seed, difficulty)
  return require("BSTower/WorldNewRun").fresh(data, seed, difficulty)
end

local function migrateFinalRooms(data, s)
  local old = s.floors
  if #data.config.campaign ~= 28 or #old ~= 30 and #old ~= 27 then
    return
  end
  local legacy = #old == 27
  local fresh = require("BSTower/WorldNewRun").fresh(data, s.seed, s.difficulty)
  if not fresh then
    return
  end
  
  local function shift(i)
    if i < 25 then
      return i
    end
    return legacy and i + 1 or math.min(i, 27)
  end
  
  local court, wine, final = old[legacy and 26 or 27], fresh.floors[27], old[#old]
  local corridor = not legacy and (s.floor == 27 or s.floor == 28)
  local last = s.floor == #old - 1
  old[26], old[27], old[28], old[29], old[30] = fresh.floors[26], wine, final, nil, nil
  final.index = 27
  s.floor = shift(s.floor)
  if integer(s.deepest) then
    s.deepest = shift(s.deepest)
  end
  for _, k in ipairs({
    "activeBattle",
    "failedGuardian",
    "rush",
    "pendingCorpseReward",
    "firstOrbLesson"
  }) do
    if type(s[k]) == "table" and integer(s[k].floor) then
      s[k].floor = shift(s[k].floor)
    end
  end
  if type(s.orbsBought) == "table" then
    local bought = {}
    for i, c in pairs(s.orbsBought) do
      bought[tostring(shift(tonumber(i)))] = c
    end
    s.orbsBought = bought
  end
  local fighting = type(s.rush) == "table"
  if s.floor >= 25 and not last then
    s.pos = s.floor == 26 and wine.mabelSeat + 8 or old[s.floor + 1].route[2]
    if not fighting then
      s.activeBattle, s.failedGuardian, s.pendingCorpseReward, s.pendingChestReward = nil, nil, nil, nil
    end
  end
  if fighting then
    wine.grid[wine.mabelSeat + 1] = court.grid[s.rush.site + 1]
    s.rush.site = wine.mabelSeat
    if type(s.activeBattle) == "table" then
      s.activeBattle.p = wine.mabelSeat
    end
  end
  wine.courtTalked = court.courtTalked or court.gateOpen or fighting
  wine.gateOpen = false
  if s.rushCleared and s.floor == 26 then
    wine.lastCue = s.mabelGiftOffered and s.mabelGift ~= "pending" and "fall" or "won"
  end
  if corridor and not final.arrivedByTrain then
    s.eyeArrivalSeen = true
    final.lastCue = "car"
  end
end

local arrivalScenes = {
  car = true,
  pain = true,
  collapse = true,
  eyeArrival = true,
  wake = true,
  bloom = true,
  arrival = true
}
local departureScenes = {
  won = true,
  burst = true,
  silence = true,
  ["return"] = true,
  gift = true,
  prize = true,
  mystery = true,
  vertigo = true,
  flood = true,
  calm = true,
  fall = true
}

local function clearCue(f)
  f.lastCue, f.lastLine, f.lastDialogue, f.lastMs, f.lastElapsed, f.lastContact, f.nextContactMs = nil, nil, nil, nil, nil, nil, nil
end

function World:inFinalSanctum()
  return self.state.floor == #self.state.floors - 1 and self:floor().terminalRoom == "blood"
end

function World:cellarReunion()
  local s = self.state
  return self:floor().cellar and s.rushCleared and s.floors[#s.floors].arrivedByTrain
end

function World:restoreSanctum(migrated)
  local s = self.state
  local f = s.floors[#s.floors]
  if not f or f.terminalRoom ~= "blood" or not cell(f.start) then
    return
  end
  
  local function changed(room)
    if migrated and room.index <= math.max(s.floor, s.deepest or 0) then
      migrated[room.index] = true
    end
  end
  
  local entrance = f.grid[f.start + 1]
  if entrance.kind == "down" or entrance.decoration == "sealedReturn" then
    f.grid[f.start + 1] = {kind = "campfire"}
    changed(f)
  end
  if f.grid[f.start + 1].kind == "campfire" then
    for n, t in ipairs(f.grid) do
      if n ~= f.start + 1 and t.kind == "campfire" then
        f.grid[n] = {kind = "empty"}
        changed(f)
      end
    end
  end
  if s.floor ~= f.index and (s.deepest or 0) >= f.index and s.rushCleared and not f.lastCue then
    if not f.arrivedByTrain or not f.campLit then
      changed(f)
    end
    f.arrivedByTrain = true
    for _, tile in ipairs(f.grid) do
      if tile.kind == "campfire" then
        f.campLit = true
        break
      end
    end
  end
  if not f.arrivedByTrain and (f.campLit or f.gateOpen or f.rescued or f.helped) then
    f.arrivedByTrain = true
    changed(f)
  end
  if not f.arrivedByTrain then
    return
  end
  s.sanctumSeenTier = s.difficulty
  if arrivalScenes[f.lastCue] then
    clearCue(f)
    changed(f)
  end
  local cellar = s.floors[f.index]
  if cellar and cellar.cellar and s.mabelGiftOffered then
    if cellar.waitingGift or cellar.pendingLast == "won" or departureScenes[cellar.lastCue] then
      changed(cellar)
    end
    cellar.waitingGift = nil
    if cellar.pendingLast == "won" then
      cellar.pendingLast = nil
    end
    if departureScenes[cellar.lastCue] then
      clearCue(cellar)
    end
  end
end

function World:restoreEarlierMabel(migratedRooms)
  local s = self.state
  local room = s.floors[25]
  if not (s.mabelLost and room) or room.terminalRoom ~= "mary" or not room.gateOpen and room.stageStory ~= "farewell" or room.grid[room.marySeat + 1].kind == "enemy" then
    return
  end
  local copy = require("BSTower/CloudCodec").copy
  local rooms = {
    [5] = true,
    [13] = true,
    [22] = true
  }
  for _, a in ipairs(s.mabelAway or {}) do
    rooms[a.floor + 1] = true
  end
  for i in pairs(rooms) do
    s.floors[i] = copy(s.floors[i])
    if migratedRooms then
      migratedRooms[i - 1] = true
    end
  end
  local layout = require("BSTower/WorldLateAdapter")(self, require("BSTower/WorldStoryLayout"), true)
  layout.restoreEarlierMabel(s)
end

function World.forAction(data, source, previous, copy)
  if getmetatable(source) ~= World or source.state ~= previous or source.data ~= data then
    return World.restore(data, copy)
  end
  return setmetatable({
    state = copy,
    data = data,
    shapes = source.shapes,
    floorLoot = source.floorLoot,
    extraNpc = source.extraNpc,
    offsetSprites = source.offsetSprites
  }, World)
end

function World.restore(data, run, migratedRooms)
  if type(run) == "table" and type(run.floors) == "table" and integer(run.floor) and integer(run.seed) then
    migrateFinalRooms(data, run)
  end
  if not (type(run) == "table" and run.version == 1 and integer(run.seed) and integer(run.floor) and not (run.floor < 0) and cell(run.pos)) or type(run.floors) ~= "table" or #run.floors ~= #data.config.campaign or not run.floors[run.floor + 1] then
    return nil, "invalidJourney"
  end
  if run.clues == nil or run.clues == Data.null then
    run.clues = Data.decode("[]")
  end
  for i, f in ipairs(run.floors) do
    if type(f) ~= "table" or f.index ~= i - 1 or type(f.grid) ~= "table" or #f.grid ~= 64 then
      return nil, "invalidFloor"
    end
    if f.terminalRoom == "blood" and cell(f.farewellSeat) and (f.rescued or f.farewellDone or integer(f.lastBlood)) then
      f.lastBlood = f.farewellSeat
    end
    for _, t in ipairs(f.grid) do
      if type(t) ~= "table" or type(t.kind) ~= "string" then
        return nil, "invalidTile"
      end
      local ink = t.visit or t
      if type(ink) == "table" and ink.kind == "bloodWriting" and ink.read == true then
        if ink.bloodKey and not ink.writingRead then
          run.keys.blood = (run.keys.blood or 0) + 1
        end
        ink.writingRead, ink.read = true, nil
        if migratedRooms then
          migratedRooms[f.index] = true
        end
      end
    end
  end
  Generation.openWineBanks(run.floors[data.catalog.rules.trialFloor])
  Generation.sealCellar(run.floors[data.catalog.rules.trialFloor + 1], run, data.config.wineCellar.props)
  local library, seat = run.floors[11], data.catalog.library.polarBearSeat
  if seat and library and library.library then
    local grid = library.grid
    local old = grid[seat + 1]
    if old.kind == "wall" and old.surface == "bookPile" and not old.visit then
      for i, tile in ipairs(grid) do
        if tile.kind == "polarBear" then
          grid[seat + 1], grid[i] = tile, {kind = "empty"}
          break
        end
      end
    end
  end
  local wing = run.floors[6]
  local guard = wing and type(wing.vaultRoom) == "table" and wing.vaultRoom.guard
  if wing and wing.sixthWing and wing.dragonWingStocked and wing.bossRoom == "centralPrison" and cell(guard) and not present(wing.kaiserMistSeat) and wing.grid[guard + 1].kind == "empty" then
    local cleared = true
    for _, t in ipairs(wing.grid) do
      if t.guardian and t.type == "kaiser" then
        cleared = false
        break
      end
    end
    if cleared then
      wing.kaiserMistSeat = guard
    end
  end
  local rules = data.catalog.rules
  local world = setmetatable({
    state = run,
    data = data,
    shapes = footprints(data.config.monsters),
    floorLoot = set(rules.floorLoot),
    extraNpc = set(rules.extraNpcIds),
    offsetSprites = set(rules.offsetSprites)
  }, World)
  for _, f in ipairs(run.floors) do
    for i, t in ipairs(f.grid) do
      if t.kind == "key" and t.branchCache and t.color == "gold" then
        Fixtures.splitKeyBundle(world, f, i - 1)
        if migratedRooms then
          migratedRooms[f.index] = true
        end
      end
    end
  end
  if run.equipped and run.equipped.ring == "polarBearRing" then
    run.hp = math.min(run.hp, world:maxHp())
  end
  local library = run.floors[11]
  if library and library.library then
    for _, cell in ipairs(library.grid) do
      if cell.surface == "window" and (cell.visit or cell.leverBearSeat) then
        local layout = require("BSTower/WorldLateAdapter")(world, require("BSTower/WorldStoryLayout"), true)
        layout.restoreLibraryWindows(run, library)
        if migratedRooms then
          migratedRooms[library.index] = true
        end
        break
      end
    end
  end
  if library and library.nordenDone then
    local p = library.nordenHoleSeat
    local cell = type(p) == "number" and library.grid[p + 1]
    if not cell or not cell.nordenHole then
      world:uncoverNordenHole(library)
      if migratedRooms and library.nordenHoleSeat then
        migratedRooms[library.index] = true
      end
    end
  end
  if run.floor == 3 then
    Fixtures.memoryBear(world)
  end
  local last = run.floors[#run.floors]
  local prison = run.floors[7]
  if prison and prison.owlRoom and (prison.seventhClues or run.candyPlanVersion) then
    local body, gate = false, false
    for _, t in ipairs(prison.grid) do
      if t.kind == "bloodWriting" then
        if t.fragment == "grimmWill7Body" then
          body = true
        end
        if t.fragment == "grimmWill7Gate" then
          gate = true
        end
      end
    end
    if not body or not gate then
      require("BSTower/WorldLateAdapter")(world, require("BSTower/WorldStoryLayout"), true).seventhFloorClues(run)
    end
  end
  if run.candyPlanVersion and #run.floors == 28 then
    require("BSTower/WorldNewRun").extendLeverPlan(run)
  end
  if #run.floors == 28 and last.terminalRoom == "blood" and last.clotsPlaced and (not run.floors[26].clotsPlaced or last.grid[19].kind == "sanctumClot" or last.grid[30].kind == "sanctumClot") then
    require("BSTower/WorldLateAdapter")(world, require("BSTower/WorldStoryLayout"), true).placeSanctumClots(run)
  end
  if run.candyPlanVersion or run.floor == last.index or last.clotsPlaced then
    world:restoreSanctum(migratedRooms)
  end
  local current = world:floor()
  if (current.terminalRoom == "blood" or current.terminalRoom == "ash") and (current.lastCue or run.stationEnding == true) and require("BSTower/RunActions").restoreFinalDialogue(world) and migratedRooms then
    migratedRooms[run.floor] = true
  end
  world:repairActorOverlap()
  if run.candyPlanVersion or run.floors[1].openingLessonRoute then
    Generation.restoreOpeningSpring(run)
  end
  if run.candyPlanVersion then
    require("BSTower/WorldSites").seatCrow(world)
    local missing = {}
    for _, f in ipairs(run.floors) do
      local row = data.config.distribution.floors[f.index + 1]
      if row and row.roadBook ~= nil and not f.deepLootPlaced and not f.terminalRoom then
        missing[#missing + 1] = f
      end
    end
    if 0 < #missing then
      if run.stairLayoutVersion then
        require("BSTower/WorldCampaign").reserveOrbSeats(world, missing, true)
      end
      require("BSTower/WorldLateAdapter")(world, require("BSTower/WorldStoryLayout"), true).placeDeepLoot(run)
    end
  end
  if run.mabelLost then
    world:restoreEarlierMabel(migratedRooms)
  end
  local floor = run.floors[23]
  local seat = type(floor.wineStory) == "table" and floor.wineStory.seat
  local stain = seat and floor.grid[seat + 1]
  if stain and stain.decoration == "mabelTrace" and stain.traceRead and not stain.visit and not floor.wineTaken and (run.wines or 0) == 0 and run.pendingCorpseClue ~= "mabelTrace23" then
    stain.visit = {
      kind = "bearDrop",
      id = "wine",
      traceWine = true
    }
  end
  if run.candyPlanVersion and #run.floors == 28 and data.config.bossStatsVersion then
    Generation.restoreMirandaPortal(data.config, run)
    require("BSTower/WorldCampaign").applyMapDifficulty(world)
  end
  require("BSTower/RunItems").assignSpringTiers(run)
  Lesson.restoreTeacher(world)
  world:syncArrivalVisit()
  return world
end

function World:deathPenalty()
  local s = self.state
  local count = s.deathCount
  local n = (type(count) == "number" and 0 < count and count % 1 == 0 and count or 0) + 1
  local percent = n == 1 and 0 or n == 2 and 30 or 50
  return {
    n = n,
    percent = percent,
    loss = math.floor(s.gold * percent / 100)
  }
end

function World:maxHp()
  if not self.vitality then
    self.vitality = require("BSTower/CombatVitality")(self.data.config, self.data.catalog.rules)
  end
  return self.vitality.limit(self.state)
end

function World:centerOffset(id)
  return self.offsetSprites[id] and 0.5 or 0
end

function World:floor()
  return self.state.floors[self.state.floor + 1]
end

function World:uncoverNordenHole(f)
  require("BSTower/WorldLateAdapter")(self, require("BSTower/WorldStoryLayout"), true).uncoverNordenHole(f)
end

function World:tile(p)
  return cell(p) and self:floor().grid[p + 1] or nil
end

local function mabelEvent(data, depth, id)
  local event = data.catalog.rules.npcFloorEvents.mabelRest[tostring(depth)]
  if not event or event.event ~= id then
    return false
  end
  for _, n in ipairs(data.config.loot.mabelRest.floors) do
    if n == depth then
      return true
    end
  end
  return false
end

local function thirteenthApproach(world, pos, seat)
  if not cell(pos) then
    return false
  end
  local dx, dy = seat % 8 - pos % 8, math.floor(seat / 8) - math.floor(pos / 8)
  local distance = math.abs(dx) + math.abs(dy)
  if distance ~= 2 then
    return distance == 1
  end
  
  local function clear(p)
    local t = world:tile(p)
    return t and t.kind ~= "wall" and t.kind ~= "door" and world:canTransit(t, p)
  end
  
  return dx ~= 0 and clear(pos + (0 < dx and 1 or -1)) or dy ~= 0 and clear(pos + (0 < dy and 8 or -8))
end

function World:arrivalVisit(pos)
  local s = self.state
  if s.floor ~= 7 and s.floor ~= 9 and s.floor ~= 12 then
    return
  end
  if s.dead or present(s.ending) or present(s.activeBattle) or present(s.pendingChestReward) or present(s.pendingBossStory) or present(s.pendingCorpseClue) or present(s.pendingStarterSword) then
    return
  end
  local f = self:floor()
  if integer(f.trainPage) and not f.trainDone then
    return
  end
  pos = pos or s.pos
  if s.floor == 7 then
    local v = f.eighthVisit
    local guest = type(v) == "table" and self:tile(v.seat)
    if not guest or not guest.eighthGuest then
      return
    end
    local close = near(pos, v.seat)
    if v.phase == "remnant" and close then
      return "finiaArrival", v.seat
    end
    if v.phase == "shop" and not close then
      return "finiaCall", v.seat
    end
  elseif s.floor == 9 then
    if not (not s.mabelLost and f.tenthSideRooms and not present(f.tenthVisit) and f.vaultRoom) or not mabelEvent(self.data, 10, "mabelTen") then
      return
    end
    local seat = f.vaultRoom.gate + 8 + 1
    if pos ~= seat then
      return "mabelTen", seat
    end
  elseif not f.thirteenthDone and mabelEvent(self.data, 13, "mabelThirteen") then
    for i, t in ipairs(f.grid) do
      if t.thirteenthGuest and (integer(f.thirteenthPage) or thirteenthApproach(self, pos, i - 1)) then
        return "mabelThirteen", i - 1
      end
    end
  end
end

function World:thirteenthVisitSeat()
  if self.state.floor == 12 then
    local _, seat = self:arrivalVisit()
    return seat
  end
end

function World:syncArrivalVisit()
  local id, seat = self:arrivalVisit()
  if not id then
    return false
  end
  local f = self:floor()
  if id == "finiaArrival" or id == "finiaCall" then
    f.eighthVisit.phase = id == "finiaArrival" and "arrival" or "call"
  elseif id == "mabelTen" then
    f.tenthVisit = {phase = "arrival", page = 0}
    self:faceContact(seat)
  else
    if integer(f.thirteenthPage) then
      return false
    end
    f.thirteenthPage = 0
    self:faceContact(seat)
  end
  return true
end

local function pointAt(p, point)
  local x, y = p % 8 + point[1], math.floor(p / 8) + point[2]
  if 0 <= x and x < 8 and 0 <= y and y < 8 then
    return y * 8 + x
  end
end

function World:covering(p, contactOnly, ignore)
  for i, tile in ipairs(self:floor().grid) do
    if tile.kind == "enemy" and i - 1 ~= p and i - 1 ~= ignore then
      for _, point in ipairs(self.shapes[tile.type] or {}) do
        if (not contactOnly or point[3]) and pointAt(i - 1, point) == p then
          return i - 1
        end
      end
    end
  end
end

function World:enemyFits(pos, id, ignore)
  for _, pt in ipairs(self.shapes[id] or {
    {
      0,
      0,
      true,
      true
    }
  }) do
    local q = pointAt(pos, pt)
    if q then
      local tile = self:tile(q)
      if q ~= ignore and (tile.kind == "enemy" or pt[4] and self.floorLoot[tile.kind]) or self:covering(q, false, ignore) then
        return false
      end
    end
  end
  return true
end

function World:anchor(p)
  local owner = self:covering(p, true)
  local t = self:tile(p)
  if owner and (t.kind == "empty" or self.floorLoot[t.kind] or self:tile(owner).type == "abyssEye") then
    return owner
  end
  return p
end

function World:contactCell(p, preferred, from)
  local t = self:tile(p)
  if not t then
    return
  end
  local first
  for _, point in ipairs(self.shapes[t.type] or {
    {
      0,
      0,
      true
    }
  }) do
    local q = point[3] and pointAt(p, point)
    if q and near(from or self.state.pos, q) and self:anchor(q) == p then
      if not preferred or q == preferred then
        return q
      end
      first = first or q
    end
  end
  return first
end

function World:maidenAwaitsRescue()
  local f = self:floor()
  local eye = f.eyeSeat and f.grid[f.eyeSeat + 1]
  return f.terminalRoom == "blood" and not f.rescued and eye and eye.type == "abyssEye"
end

function World:faceContact(p, preferred)
  local q = self:contactCell(p, preferred)
  if q then
    local hero = self.state.pos
    self.state.facing = {
      q % 8 - hero % 8,
      math.floor(q / 8) - math.floor(hero / 8)
    }
  end
  return q
end

function World:repairActorOverlap()
  local s = self.state
  if present(s.inOwlPrison) then
    return
  end
  local owner = self:anchor(s.pos)
  local enemy = self:tile(owner)
  if enemy.kind ~= "enemy" or enemy.type == "mimic" then
    return
  end
  local best, rank, distance
  for i, t in ipairs(self:floor().grid) do
    local p = i - 1
    if not t.visit and not t.inspectOnly and (t.kind == "empty" or self.floorLoot[t.kind]) and self:anchor(p) == p and self:contactCell(owner, nil, p) then
      local r = (t.kind ~= "empty" and 4 or t.openGate and 0 or 1) + (self:covering(p, false) and 1 or 0)
      local d = math.abs(p % 8 - s.pos % 8) + math.abs(math.floor(p / 8) - math.floor(s.pos / 8))
      if not best or rank > r or r == rank and distance > d then
        best, rank, distance = p, r, d
      end
    end
  end
  if best then
    s.pos = best
    self:faceContact(owner)
  end
end

function World:guard(t, p)
  local f = self:floor()
  local owner = self.floorLoot[t.kind] and self:covering(p, false)
  if owner then
    return owner
  end
  if t.prisonLoot then
    owner = f.owlRoom and f.owlRoom.boss
  elseif t.vaultLoot then
    owner = f.vaultRoom and f.vaultRoom.guard
  end
  local boss = self:tile(owner)
  if boss and boss.kind == "enemy" then
    return owner
  end
end

function World:roomBlocked(p)
  local f, s = self:floor(), self.state
  if f.terminalRoom == "parlor" or s.floor == #self.data.config.campaign - 1 and (s.finaleStarted or present(s.ending)) then
    return 1 <= p and p <= 6 or p == 11 or p == 12
  end
  return false
end

function World:isChestTarget(t)
  return t.kind == "nordenWatch" or mimic(t) or self.data.config.loot.chests[t.kind] ~= nil
end

function World:isFixture(t)
  return not t.inspectOnly and (t.nordenHole or t.decoration == "mabelTrace" or t.decoration == "memoryBear" or t.kind == "campfire" or t.kind == "down" and self.state.floor == 0 and self:floor().campLit or fixtures[t.kind] or mimic(t))
end

function World:shownTile(p)
  local f, s, t = self:floor(), self.state, self:tile(p)
  if (t.visit or t).kind == "nordenWatch" and not f.nordenDone then
    return {
      kind = t.kind == "wall" and "wall" or "empty"
    }
  end
  if t.visit then
    return t.visit
  end
  if s.floor == 0 and s.firstOrbLesson and s.firstOrbLesson.stage == "waiting" then
    local orb = f.openingLessonRoute and f.openingLessonRoute.orb
    local item = self:tile(orb)
    if item and item.mentorSeat == p and near(orb, p) and t.kind == "empty" then
      local plain = true
      for k in pairs(t) do
        if k ~= "kind" then
          plain = false
          break
        end
      end
      if plain then
        return {
          kind = "emmaRemnant"
        }
      end
    end
  end
  if t.portalChallenge == "waiting" then
    return {kind = "up"}
  end
  return t
end

function World:interactionTile(p)
  local f, t = self:floor(), self:shownTile(p)
  if f.terminalRoom == "blood" and f.farewellSeat == p and t.kind == "empty" and not t.visit then
    if not integer(f.lastBlood) then
      return {kind = "mabel", farewell = true}
    end
    return {
      kind = "empty",
      decoration = "mabelTrace",
      traceId = "mabelTraceLast",
      traceRead = t.traceRead
    }
  end
  return t
end

local supplyCounters = {
  wine = "wines",
  starOrbBox = "starOrbBoxes",
  tonic = "tonics",
  largeTonic = "largeTonics"
}

local function autoSupply(t)
  return t and t.kind == "bearDrop" and supplyCounters[t.id]
end

function World:canTransit(t, p)
  local f = self:floor()
  if f.terminalRoom == "blood" and f.farewellSeat == p and not integer(f.lastBlood) then
    return false
  end
  if self:roomBlocked(p) or self:anchor(p) ~= p or self:guard(t, p) then
    return false
  end
  if t.visit and not autoSupply(t.visit) and (not hasBear(t) or t.visit.inspectOnly) then
    return false
  end
  return transit[t.kind] or self:isFixture(t) or false
end

function World:isCourtProp(t)
  return self:floor().terminalRoom == "arena" and t.kind == "wall" and (t.decoration == "courtMourner" or t.decoration == "courtBrazier")
end

function World:routeTo(p, from)
  if not cell(p) or self:roomBlocked(p) then
    return nil
  end
  local s, f = self.state, self:floor()
  from = from or s.pos
  if p == from then
    return {from}
  end
  local t = self:shownTile(p)
  if t.kind == "emmaRemnant" or t.kind == "wall" and not hasBear(t) and not self:isCourtProp(t) and (t.cellarProp ~= 14 or not not t.drained) then
    return nil
  end
  
  local function through(v, q)
    return self:canTransit(v, q)
  end
  
  local best
  if t.fifthVisit and f.fifthHall then
    for _, offset in ipairs({-1, 1}) do
      local side = p + offset
      if cell(side) then
        local path = Map.path(f.grid, from, side, through)
        if path and (not best or #path + 1 < #best) then
          path[#path + 1] = p
          best = path
        end
      end
    end
  end
  if best then
    return best
  end
  local origin = self:anchor(p)
  local points = self.shapes[self:tile(origin).type] or {
    {
      0,
      0,
      true
    }
  }
  for _, point in ipairs(points) do
    local goal = point[3] and pointAt(origin, point)
    if goal and self:anchor(goal) == origin then
      do
        local path = Map.path(f.grid, from, goal, function(v, q)
          return not self:roomBlocked(q) and (q == goal or through(v, q))
        end)
        if path and (not best or #path < #best) then
          best = path
        end
      end
    end
  end
  return best
end

function World:waitingChallenge(p)
  local f, s = self:floor(), self.state
  local t = self:tile(p)
  return p == f.exit and f.gateOpen and t and t.portalChallenge == "waiting" and not s.dead and not present(s.activeBattle) and near(s.pos, p)
end

function World:bossGuardsGate()
  local f = self:floor()
  local guard = f.bossRoom and f.vaultRoom and f.vaultRoom.guard
  local foe = guard and guard ~= f.exit and self:tile(guard)
  local dream = self:tile(f.dreamSeat)
  return foe and foe.kind == "enemy" or dream and dreamGuards[dream.type] or false
end

function World:leverGuarded()
  local f = self:floor()
  return f.gateOpen and not f.terminalRoom and self:bossGuardsGate()
end

function World:courtLocked()
  return self:floor().terminalRoom == "ash" and self.state.rushCleared ~= true
end

function World:gateReady()
  if self:floor().cellar or self:courtLocked() then
    return false
  end
  local s, f = self.state, self:floor()
  
  local function enemyAt(p)
    local t = self:tile(p)
    return t and t.kind == "enemy"
  end
  
  if s.floor == #self.data.config.campaign - 1 then
    return f.terminalRoom == "blood" and f.gateOpen == true and not enemyAt(f.eyeSeat) and not s.dead and not present(s.activeBattle)
  end
  if s.floor + 2 == #s.floors and s.floors[s.floor + 2].terminalRoom == "blood" then
    return false
  end
  if not f.gateOpen or self:tile(f.exit).kind ~= "up" or enemyAt(f.eyeSeat) or enemyAt(f.marySeat) or self:bossGuardsGate() then
    return false
  end
  if s.floor == 0 and (f.openingLessonRoute or (s.deepest or 0) == 0) then
    if not s.firstOrbLesson or s.firstOrbLesson.stage ~= "taught" then
      return false
    end
    local t = self:tile(f.openingLessonRoute and f.openingLessonRoute.guard)
    if t and t.orbLessonGuard then
      return false
    end
  end
  return true
end

function World:step(dx, dy, options)
  options = options or {}
  local s, f = self.state, self:floor()
  local move = {
    kind = "blocked",
    from = s.pos,
    floor = s.floor
  }
  if not (integer(dx) and integer(dy)) or math.abs(dx) + math.abs(dy) ~= 1 or self.pending or s.dead or present(s.activeBattle) or present(s.ending) or present(s.pendingChestReward) then
    return move
  end
  s.facing = {dx, dy}
  local p = s.pos + dy * 8 + dx
  if not near(s.pos, p) then
    move.reason = "mapEdge"
    return move
  end
  local t = self:tile(p)
  move.p, move.tile = p, t
  if self:roomBlocked(p) then
    move.reason = "room"
    return move
  end
  local a = self:anchor(p)
  local shown = self:interactionTile(p)
  if a ~= p then
    move.kind, move.target = "interact", a
    return move
  end
  if autoSupply(shown) and self:canTransit(t, p) then
    move.kind, move.shown = "move", shown
    self.pending = move
    return move
  end
  if not (t.cellarProp ~= 14 or t.drained) or self:isCourtProp(t) or hasBear(t) and (not options.through or t.kind == "wall" or shown.inspectOnly) or not hasBear(t) and t.visit or self:guard(shown, p) then
    move.kind = "interact"
    return move
  end
  if shown.kind == "wall" then
    move.reason = "wall"
    return move
  end
  if shown.kind == "up" and t.portalChallenge == "waiting" and not f.gateOpen then
    move.reason = "closedGate"
    return move
  end
  if shown.kind == "up" and (not (s.floor ~= 1 or f.emmaFound) or self:waitingChallenge(p)) then
    move.kind = "interact"
    return move
  end
  if shown.kind == "up" and not self:gateReady() then
    move.reason = "closedGate"
    return move
  end
  if not (shown.kind ~= "emmaRemnant" and shown.kind ~= "storyDiary" and shown.kind ~= "bearDrop" and (shown.kind ~= "doll" or shown.kicked)) or options.target == p and self:isChestTarget(shown) or options.target == p and shown.id ~= "candy" and (sceneOnly[shown.kind] or shown.nordenHole or shown.rabbitKey or shown.decoration == "mabelTrace") or (stop[shown.kind] or self.extraNpc[shown.kind]) and not self:isFixture(shown) then
    move.kind = "interact"
    return move
  end
  move.kind, move.shown = "move", shown
  self.pending = move
  return move
end

function World:cancelStep()
  self.pending = nil
end

local function campPosition(f)
  if f.index == 0 then
    return f.campLit == true and f.grid[f.start + 1].kind == "down" and f.start or -1
  end
  for i, t in ipairs(f.grid) do
    if t.kind == "campfire" then
      return i - 1
    end
  end
  return -1
end

local function contains(list, target)
  for _, v in ipairs(list or {}) do
    if target == v then
      return true
    end
  end
  return false
end

function World:campPosition()
  return campPosition(self:floor())
end

local function atCamp(self)
  local s = self.state
  return not s.dead and not present(s.ending) and not present(s.rush) and not present(s.activeBattle) and contains(self.data.config.depth.campFloors, s.floor + 1) and s.pos == self:campPosition()
end

function World:lightCamp()
  local s, f = self.state, self:floor()
  if not atCamp(self) or f.campLit == true then
    return false
  end
  f.campLit = true
  local limit = self:maxHp()
  local gain = s.hp <= 0 and 0 or math.max(0, math.min(math.max(1, math.floor(limit / 5)), limit - s.hp))
  s.hp = s.hp + gain
  return true, gain
end

function World:campDestinations()
  local result = {}
  if not atCamp(self) or self:floor().campLit ~= true then
    return result
  end
  for _, depth in ipairs(self.data.config.depth.campFloors) do
    local f = self.state.floors[depth]
    local trial = self.data.catalog.rules.trialFloor or #self.state.floors - 2
    local locked = trial >= self.state.floor and trial < depth - 1 and self.state.rushCleared ~= true
    if not locked and depth - 1 ~= self.state.floor and f and f.campLit == true and 0 <= campPosition(f) then
      result[#result + 1] = depth - 1
    end
  end
  table.sort(result)
  return result
end

function World:travelToCamp(index)
  if self.pending or not contains(self:campDestinations(), index) then
    return false
  end
  self.state.floor, self.state.pos = index, campPosition(self.state.floors[index + 1])
  return true
end

function World:pickOrb(p, tile, slot, expected)
  local s, f = self.state, self:floor()
  if not (cell(p) and p == s.pos and self:tile(p) == tile and tile.kind == "orb" and not self:guard(tile, p) and not s.dead and not present(s.activeBattle) and integer(s.orbCapacity)) or type(s.orbs) ~= "table" then
    return nil
  end
  local destination
  if #s.orbs < s.orbCapacity then
    destination = #s.orbs + 1
    s.orbs[destination] = tile.element
    f.grid[p + 1] = tile.landing and {kind = "empty", landing = true} or {kind = "empty"}
  elseif integer(slot) and 0 <= slot and slot < #s.orbs and expected ~= nil and s.orbs[slot + 1] == expected then
    destination = slot + 1
    local replacement = {}
    for k, v in pairs(tile) do
      replacement[k] = v
    end
    replacement.element, replacement.swapped = expected, true
    f.grid[p + 1] = replacement
    s.orbs[destination] = tile.element
  else
    return nil
  end
  local taught = Lesson.begin(self, p, tile)
  s.lastOrb = tile.element
  return {
    kind = "orb",
    p = p,
    element = tile.element,
    slot = destination - 1,
    lesson = taught
  }
end

function World:finishFirstOrbLesson(guided)
  return Lesson.finish(self, guided)
end

function World:openingLessonBlock()
  return Fixtures.openingBlock(self)
end

function World:pullLever(p)
  return Fixtures.pullLever(self, p)
end

function World:stairLanding(f, anchor, avoid)
  return Fixtures.stairLanding(self, f, anchor, avoid)
end

function World:doorKey(p)
  local f, s, t = self:floor(), self.state, self:tile(p)
  if not t or t.kind ~= "door" or t.afterGate and self:tile(t.afterGate).kind == "door" then
    return nil
  end
  local required = t.routeLock or not f.routeLocksVersion and contains(f.route, p)
  if s.keys[t.color] > 0 and (not required or t.color ~= "blue") then
    return t.color
  end
  if not required and 0 < s.keys.blue then
    return "blue"
  end
end

function World:unlock(p, key)
  local s, t = self.state, self:tile(p)
  if not (not self.pending and not s.dead and not present(s.activeBattle) and key and t and not t.prisonGate and near(s.pos, p)) or self:doorKey(p) ~= key then
    return false
  end
  s.keys[key] = s.keys[key] - 1
  self:floor().grid[p + 1] = {kind = "empty", openGate = true}
  if t.keyExchange and cell(t.spareKeyOrigin) then
    Fixtures.dropSpareKey(self, t.spareKeyOrigin)
  end
  return true
end

function World:arrive(move)
  if not move or self.pending ~= move then
    return false
  end
  self.pending = nil
  local s, f = self.state, self:floor()
  local p, t = move.p, move.tile
  if s.floor ~= move.floor or s.pos ~= move.from or self:tile(p) ~= t or s.dead or present(s.activeBattle) then
    return false
  end
  s.pos, s.steps, s.moveGuidePending = p, (s.steps or 0) + 1, false
  local event = {
    kind = "move",
    sound = s.steps % 2 == 1 and "stepA" or "stepB",
    p = p
  }
  local counter = autoSupply(move.shown)
  if counter and t.visit == move.shown then
    event.kind, event.id, event.gain = "supply", move.shown.id, 1
    s[counter] = (s[counter] or 0) + 1
    t.visit = move.shown.underVisit
    return true, event
  end
  if move.shown ~= t then
    return true, event
  end
  local gone = {kind = "empty"}
  if t.landing then
    gone.landing = true
  end
  if t.kind == "rabbitDrop" and t.id == "candy" then
    event.kind, event.id, event.gain = "candy", "candy", 1
    s.candies = (s.candies or 0) + 1
    f.grid[p + 1] = t.under or gone
  elseif t.kind == "key" then
    event.kind, event.color, event.gain = "key", t.color, 1
    s.keys[t.color] = s.keys[t.color] + event.gain
    f.grid[p + 1] = gone
  elseif t.kind == "gem" and t.color ~= "yellow" then
    event.kind, event.color, event.gain = "gem", t.color, Map.applyGem(self.data.config, s, t.color, p)
    f.grid[p + 1] = gone
  elseif t.kind == "potion" then
    local limit = self:maxHp()
    if s.hp == limit then
      event.notice = "potionFull"
    else
      local potion = self.data.config.vitality.potion
      local gain = math.max(0, math.min(potion.base + s.floor * potion.perDepth, limit - s.hp))
      if 0 < gain then
        event.kind, event.gain = "potion", gain
        s.hp = s.hp + gain
        f.grid[p + 1] = gone
      end
    end
  elseif t.kind == "soulFragment" and s.maxHp + t.gain <= 9007199254740991 then
    event.kind, event.gain = "soulFragment", t.gain
    s.maxHp = s.maxHp + t.gain
    f.grid[p + 1] = {kind = "empty"}
  elseif t.kind == "orbCase" and s.orbCapacity < self.data.catalog.rules.orbColumns ^ 2 then
    event.kind, event.gain = "orbCase", 1
    s.orbCapacity = s.orbCapacity + 1
    f.grid[p + 1] = {kind = "empty"}
  elseif t.kind == "orb" then
    local pickup = self:pickOrb(p, t)
    if pickup then
      pickup.sound = event.sound
      event = pickup
    end
  elseif t.kind == "up" or t.kind == "down" and s.floor > 0 then
    event.kind = t.kind
  end
  return true, event
end

return World
