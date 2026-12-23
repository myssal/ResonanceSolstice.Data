local J = require("BSTower/WorldValues")
local Data = require("BSTower/Data")
local Map = require("BSTower/Map")
local Gen = require("BSTower/WorldGeneration")
local Lesson = require("BSTower/WorldLesson")
local Fixtures = require("BSTower/WorldFixtures")
local Sites = require("BSTower/WorldSites")
local loadRules = require("BSTower/WorldLate")
return function(w, loader, restoring)
  local H = {
    Magic = {
      config = w.data.config
    },
    rules = {},
    treasure = {},
    LAST_DEPTH = #w.data.config.campaign - 1
  }
  H.mabelBattleFloor = w.data.catalog.rules.trialFloor or H.LAST_DEPTH - 1
  
  local function vw(f)
    return setmetatable({
      floor = function()
        return f
      end
    }, {__index = w})
  end
  
  local function grid(g)
    return vw({grid = g})
  end
  
  local function box(list)
    return J.newSet(J.array(list))
  end
  
  H.standingActors = box({
    "merchant",
    "livia",
    "mabelRest",
    "mabel",
    table.unpack(w.data.catalog.rules.extraNpcIds)
  })
  
  function H.planningLayout()
    return not restoring
  end
  
  function H.plannedWall(t)
    return t and t.kind == "wall"
  end
  
  function H.neighbors(p)
    return J.array(Lesson.neighbors(p))
  end
  
  function H.floorRegion(start, pass)
    local ordered = Map.floorRegion(start, function(n, p)
      return J.test(pass(n, p))
    end)
    return box(ordered)
  end
  
  H.rng = Map.rng
  
  function H.path(g, start, goal, pass)
    local p = Map.path(g, start, goal, pass and function(t, q, from)
      return J.test(pass(t, q, from))
    end)
    return p and J.array(p)
  end
  
  function H.enemy(id, index, guard)
    return Gen.enemy(w.data.config, index, id, guard)
  end
  
  function H.floorEnd(f, p)
    local t = f.grid[p + 1]
    return p == f.exit or t.kind == "up" or t.kind == "down" and f.index ~= 0
  end
  
  function H.actorAnchor(g, p)
    return grid(g):anchor(p)
  end
  
  function H.firstOrbSeat(f, p, preferred, nearby, occupied)
    return Lesson.firstSeat(vw(f), p, preferred, nearby, occupied, true)
  end
  
  function H.npcRoomSeat(f, p)
    return Lesson.npcRoomSeat(vw(f), p)
  end
  
  function H.dollKickPlan(f, p, dx, dy, occupied)
    return Sites.dollKickPlan(vw(f), f, p, dx, dy, occupied)
  end
  
  function H.floorAccess(f, closed)
    local ordered = Fixtures.floorAccess(vw(f), closed)
    return box(ordered)
  end
  
  function H.strandedSites(f)
    local list = Sites.stranded(vw(f), f)
    return J.array(list)
  end
  
  function H.leverDistances(start, pass)
    local out = J.array({})
    for i = 1, 64 do
      out[i] = -1
    end
    out[start + 1] = 0
    Map.floorRegion(start, function(q, p)
      if J.test(pass(q)) then
        out[q + 1] = out[p + 1] + 1
        return true
      end
    end)
    return out
  end
  
  function H.localLeverAccess(f, pass, budget)
    local reached = Gen.localLeverAccess(w.data, f, function(p)
      return J.test(pass(p))
    end, budget or {})
    local list = {}
    for p = 0, 63 do
      if reached[p] then
        list[#list + 1] = p
      end
    end
    return box(list)
  end
  
  function H.treasure.reserved(f, p, kind)
    return Lesson.reserved(vw(f), p, kind)
  end
  
  function H.treasure.prizeKey(s, t)
    return t.gateKey or not (not t.guardian or t.ashTrial) and w.data.config.campaign[s.floor + 1].bossKey or t.type == "knight" and "blood" or "blue"
  end
  
  function H.rules.coveringBoss(g, p, ignore)
    return grid(g):covering(p, false, ignore) or -1
  end
  
  function H.rules.enemyFits(g, p, id, ignore)
    return grid(g):enemyFits(p, id, ignore)
  end
  
  function H.rules.enemyFootprint(id)
    local body = J.array({})
    for _, pt in ipairs(w.shapes[id] or {
      {
        0,
        0,
        true,
        true
      }
    }) do
      body[#body + 1] = {
        dx = pt[1],
        dy = pt[2],
        foot = pt[4]
      }
    end
    return {body = body}
  end
  
  if loader then
    local Campaign = require("BSTower/WorldCampaign")
    H.root = {
      TowerFactoryCatalog = w.data.catalog
    }
    
    function H.prepareTwentySecondGuest()
      return Campaign.prepareTwentySecondGuest(w)
    end
    
    function H.fitsOtherNpcs(f, p)
      return Lesson.fitsOthers(vw(f), p)
    end
    
    function H.stairLanding(f, p, avoid)
      return Fixtures.stairLanding(vw(f), f, p, avoid)
    end
    
    function H.createFloorBlood(seed, f)
      return Campaign.createFloorBlood(w, seed, f)
    end
    
    function H.rules.depthIndex(depth)
      return tonumber(depth) - 1
    end
    
    function H.rules.npcOnFloor(cfg, id, depth)
      return J.method_includes(cfg.loot[id].floors, depth)
    end
    
    function H.rules.npcEventEnabled(cfg, id, depth, event)
      local row = (w.data.catalog.rules.npcFloorEvents[id] or {})[tostring(depth)]
      return H.rules.npcOnFloor(cfg, id, depth) and row and row.event == event or false
    end
    
    function H.rules.sealedStats(mon, depth, t)
      local fixed = (mon.fixedStats or {})[tostring(depth)] or {}
      return {
        hp = fixed.sealedHp or t.hp,
        atk = fixed.sealedAtk or t.atk,
        def = fixed.sealedDef or t.def
      }
    end
    
    function H.rules.weightedChoice(rows, weight, random)
      local total = 0
      for _, row in ipairs(rows) do
        total = total + weight(row)
      end
      if 0 < total then
        local remainder = total * random()
        for _, row in ipairs(rows) do
          remainder = remainder - weight(row)
          if remainder < 0 then
            return row
          end
        end
      end
      return Data.null
    end
    
    local Prison = require("BSTower/WorldPrison")
    
    function H.treasure.worldRecipe(spell)
      return Prison.worldRecipe(w.data, spell)
    end
    
    function H.treasure.bookFloor(spell)
      return #spell.sequence <= 3 and 0 or Prison.bookDepth(w.data, spell) - 1
    end
    
    function H.treasure.gear(id)
      for _, g in ipairs(w.data.config.loot.gear) do
        if g.id == id then
          return g
        end
      end
    end
    
    H.treasure.lowerClotSeats = J.array({
      49,
      41,
      50,
      42,
      33
    })
    
    function H.treasure.finalClotRole(f, p)
      if f.index ~= H.LAST_DEPTH or f.terminalRoom ~= "blood" or f.grid[p + 1].kind ~= "sanctumClot" then
        return Data.null
      end
      return f.grid[p + 1].clotReward or J.method_includes(H.treasure.lowerClotSeats, p) and "potion" or "gear"
    end
    
    function H.treasure.routePossible(f, keys)
      return Gen.routePossible(w.data, f, keys)
    end
    
    local dropKinds = box({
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
    })
    
    function H.treasure.placeMonsterGear(s, origin, ids)
      local f = s.floors[s.floor + 1]
      local v = vw(f)
      
      local function reachable(p)
        local t = f.grid[p + 1]
        return J.method_has(dropKinds, t.kind) and not t.visit and not t.inspectOnly and not v:covering(p) and not v:guard(t, p)
      end
      
      local area = Map.floorRegion(s.pos, function(p, prev)
        local a, b = f.grid[p + 1].approaches, f.grid[prev + 1].approaches
        return reachable(p) and (not a or J.method_includes(a, prev)) and (not b or J.method_includes(b, p))
      end)
      local seats = {}
      for _, p in ipairs(area) do
        if p ~= s.pos and p ~= f.start and p ~= f.exit and Lesson.plain(f.grid[p + 1]) and reachable(p) then
          seats[#seats + 1] = p
        end
      end
      
      local function dist(p)
        return (p % 8 - origin % 8) ^ 2 + (p // 8 - origin // 8) ^ 2
      end
      
      table.sort(seats, function(a, b)
        if dist(a) ~= dist(b) then
          return dist(a) < dist(b)
        end
        return a < b
      end)
      local added, i = {}, 1
      for _, id in ipairs(ids) do
        if not added[id] then
          local item, p = {
            kind = "gearDrop",
            gear = J.array({id})
          }, seats[i]
          if p then
            item.under = f.grid[p + 1]
            f.grid[p + 1] = item
          else
            f.pendingFloorDrops = f.pendingFloorDrops or J.array({})
            table.insert(f.pendingFloorDrops, {origin = origin, item = item})
          end
          added[id], i = true, i + 1
        end
      end
      return seats[1]
    end
  end
  local rules = (loader or loadRules)(H)
  local yieldBuild = w.data.yieldBuild
  if yieldBuild and not restoring then
    for _, name in ipairs({
      "stockTrailGuards",
      "stockBossForecourt",
      "finishPrisonApproaches",
      "prepareReturnKeys",
      "guardSealedRooms",
      "repairStoryDrops",
      "prepareTenthClues",
      "prepareEighthFloor",
      "seventhFloorClues",
      "prepareTwelfthGuest",
      "prepareThirteenthStory",
      "prepareMiddleStories",
      "prepareLateTrain",
      "planKeyRooms",
      "prepareMemoryBear",
      "prepareStageStories",
      "placeSanctumClots",
      "placeDeepLoot"
    }) do
      local pass = rules[name]
      if pass then
        rules[name] = function(...)
          yieldBuild()
          return pass(...)
        end
      end
    end
  end
  return rules
end
