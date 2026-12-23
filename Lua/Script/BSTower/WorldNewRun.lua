local Lesson = require("BSTower/WorldLesson")
local Campaign = require("BSTower/WorldCampaign")
local Adapter = require("BSTower/WorldLateAdapter")
local StoryLayout = require("BSTower/WorldStoryLayout")
local Data = require("BSTower/Data")
local NewRun = {}

local function candyOrder(seed, floor, p)
  local x = (seed ~ (floor + 1) * 2654435761 ~ (p + 47) * 2246822507) & 4294967295
  x = (x ~ x >> 16) * 2146121005 & 4294967295
  return x ~ x >> 15
end

function NewRun.extendLeverPlan(s)
  if not s.candyPlanVersion or #s.floors ~= 28 then
    return
  end
  for depth = 26, #s.floors - 1 do
    local f = s.floors[depth]
    if not f.terminalRoom and not f.candyPlan then
      f.candyPlan = Data.decode("{}")
      for _, tile in ipairs(f.grid) do
        if not f.gateOpen and tile.kind == "lever" then
          for j = 24, 1, -1 do
            local q = s.floors[j].candyPlan
            local event = q and (0 < (q.battle or 0) and "battle" or 0 < (q.chest or 0) and "chest")
            if event then
              q[event] = q[event] - 1
              f.candyPlan.lever = 1
              break
            end
          end
          break
        end
      end
    end
  end
end

local function planCandies(w)
  local s, cfg = w.state, w.data.config
  if not (not s.candyPlanVersion and cfg.candyVersion) or cfg.candyVersion == 0 then
    return
  end
  s.candyPlanVersion, s.candies = 1, s.candies or 0
  local left, candidates = cfg.candyBudget, {}
  for _, f in ipairs(s.floors) do
    if not f.terminalRoom then
      local view = setmetatable({
        floor = function()
          return f
        end
      }, {__index = w})
      local entry = {}
      for _, p in ipairs(f.nordenEntry or {}) do
        entry[p] = true
      end
      local echo = Lesson.echoSeat(f)
      local battle, chest, free, lowest = 0, 0
      f.candyPlan = Data.decode("{}")
      for i, t in ipairs(f.grid) do
        local p = i - 1
        if t.kind == "lever" and 0 < left and not f.gateOpen and not f.candyPlan.lever then
          f.candyPlan.lever = 1
          left = left - 1
        end
        if t.kind == "enemy" and not t.ashSpirit and not (cfg.monsters[t.type] or {}).noLoot then
          battle = battle + 1
        end
        if not (t.kind ~= "sanctumClot" or t.cellarProp) or cfg.loot.chests[t.kind] or t.drop and cfg.loot.chests[t.drop.kind] then
          chest = chest + 1
        end
        if t.kind == "empty" and next(t) == "kind" and not next(t, "kind") and p ~= echo and p ~= f.start and p ~= f.exit and p ~= f.route[2] and (s.floor ~= f.index or p ~= s.pos) and not entry[p] and not Lesson.reserved(view, p) and view:anchor(p) == p then
          local order = candyOrder(s.seed, f.index, p)
          if not lowest or lowest > order then
            free, lowest = p, order
          end
        end
      end
      
      local function offer(kind, count, salt)
        local order = candyOrder(s.seed, f.index, salt)
        for round = 1, count do
          candidates[#candidates + 1] = {
            floor = f,
            kind = kind,
            pos = free,
            round = round,
            late = f.index >= 10,
            order = order,
            sequence = #candidates + 1
          }
        end
      end
      
      offer("map", free and 1 or 0, 65)
      offer("battle", battle, 66)
      offer("chest", chest, 67)
    end
  end
  table.sort(candidates, function(a, b)
    if a.round ~= b.round then
      return a.round < b.round
    end
    if a.late ~= b.late then
      return not a.late
    end
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.sequence < b.sequence
  end)
  for _, c in ipairs(candidates) do
    if left <= 0 then
      break
    end
    local f, kind = c.floor, c.kind
    if kind == "map" then
      f.grid[c.pos + 1] = {kind = "rabbitDrop", id = "candy"}
    else
      f.candyPlan[kind] = (f.candyPlan[kind] or 0) + 1
    end
    left = left - 1
  end
end

function NewRun.finishGuards(w)
  local s = w.state
  local rules = Adapter(w)
  for _, f in ipairs(s.floors) do
    rules.stockTrailGuards(f)
  end
  s.trailGuardVersion = 1
  for _, f in ipairs(s.floors) do
    rules.stockBossForecourt(f)
  end
  s.bossForecourtVersion = 1
  for _, f in ipairs(s.floors) do
    rules.finishPrisonApproaches(f, s.seed)
  end
  s.prisonApproachVersion = 1
  rules.prepareReturnKeys(s, -1)
end

function NewRun.finishStories(w)
  local s = w.state
  local layout = Adapter(w, StoryLayout)
  if not layout.placeGrimmWriting(s) then
    return nil, "grimmWriting"
  end
  if layout.prepareNordenFloor(s) == false then
    return nil, "nordenFloor"
  end
  for _, f in ipairs(s.floors) do
    Campaign.finishRichRooms(w, f, true)
    layout.guardSealedRooms(f, s.seed)
  end
  s.sealedRoomGuardVersion = 1
  if not layout.prepareEarlyStories(s) then
    return nil, "earlyStories"
  end
  if not layout.prepareNineteenthKey(s) then
    return nil, "nineteenthKey"
  end
  for _, f in ipairs(s.floors) do
    Campaign.finishRichRooms(w, f, true)
  end
  local hall = s.floors[5]
  if not hall.terminalRoom and not hall.bossRoom and not w.data.config.campaign[5].boss and layout.fifthRoadSoul() and (not hall.fifthSupplies or not layout.isSoulGuard(hall.grid[62])) then
    return nil, "hallSupplies"
  end
  layout.prepareKeyRooms(s, -1)
  if not Campaign.prepareTwentySecondGuest(w) then
    return nil, "twentySecondGuest"
  end
  if not Campaign.stockEdithSupplies(w, s.floors[9]) then
    return nil, "edithSupplies"
  end
  s.openingPage = 0
  local guided = s.difficulty == w.data.config.difficulties[1].id
  s.facing, s.moveGuidePending, s.slashGuidePending, s.magicGuidePending, s.breakGuidePending = {0, 1}, guided, guided, false, guided
  layout.prepareMemoryBear(s)
  for _, f in ipairs(s.floors) do
    local view = setmetatable({
      floor = function()
        return f
      end
    }, {__index = w})
    for i, t in ipairs(f.grid) do
      if Lesson.standing(w, t.kind) and not Lesson.npcRoomSeat(view, i - 1) then
        return nil, "storyClearance"
      end
    end
  end
  if w.data.yieldBuild then
    w.data.yieldBuild()
  end
  Campaign.randomizeEncounters(w, -1)
  layout.shapeTwentyThirdFloor(s)
  if not layout.prepareTwentyThirdStory(s) then
    return nil, "twentyThirdStory"
  end
  layout.prepareStageStories(s)
  if Campaign.prepareRabbitKey(w) == false then
    return nil, "rabbitKey"
  end
  layout.placeSanctumClots(s)
  Campaign.applyMapDifficulty(w)
  if not Campaign.reserveEcho(w) or not Campaign.placeThirdGrimm(w) then
    return nil, "openingEcho"
  end
  for _, f in ipairs(s.floors) do
    for _, t in ipairs(f.grid) do
      if t.carvedNook then
        t.carvedNook = nil
      end
      if t.kind == "campfire" and t.carved then
        t.carved = nil
      end
    end
  end
  planCandies(w)
  if not require("BSTower/WorldSites").seatCrow(w) then
    return nil, "whiteCrow"
  end
  layout.placeDeepLoot(s)
  for _, f in ipairs(s.floors) do
    if w.data.config.distribution.floors[f.index + 1].roadBook ~= nil and not f.terminalRoom and not f.deepLootPlaced then
      return nil, "deepLoot"
    end
  end
  if not require("BSTower/WorldGeneration").placeOpeningSpring(s.floors[1]) then
    return nil, "openingSpring"
  end
  require("BSTower/RunItems").assignSpringTiers(s)
  require("BSTower/WorldGeneration").bindBloodKeys(w.data, s)
  w:restoreSanctum()
  require("BSTower/WorldGeneration").planKeySupply(w.data, s)
  return w
end

function NewRun.fresh(data, seed, difficulty)
  for attempt = 0, 127 do
    if data.yieldBuild then
      data.yieldBuild()
    end
    local w, reason = Campaign.prepareCandidate(data, seed, difficulty, attempt)
    if not w and reason == "layoutAttempts" then
      return nil, reason
    end
    if w then
      if data.yieldBuild then
        data.yieldBuild()
      end
      NewRun.finishGuards(w)
      if data.yieldBuild then
        data.yieldBuild()
      end
      if Campaign.prepareEncounterEntry(w) and NewRun.finishStories(w) then
        return w.state
      end
    end
  end
  return nil, "freshError"
end

return NewRun
