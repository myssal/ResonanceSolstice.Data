local Map = require("BSTower/Map")
local Gen = require("BSTower/WorldGeneration")
local Lesson = require("BSTower/WorldLesson")
local Data = require("BSTower/Data")
local Fixtures = require("BSTower/WorldFixtures")
local World = require("BSTower/World")
local Sites = require("BSTower/WorldSites")
local Stock = require("BSTower/WorldStock")
local Campaign = {}

local function has(list, x)
  for _, v in ipairs(list or {}) do
    if x == v then
      return true
    end
  end
  return false
end

local function where(list, x)
  for i, v in ipairs(list) do
    if x == v then
      return i
    end
  end
end

local function onFloor(w, f)
  return setmetatable({
    floor = function()
      return f
    end
  }, {__index = w})
end

local function copy(t)
  local out = {}
  for k, v in pairs(t) do
    out[k] = v
  end
  return out
end

local function reaches(visited, p)
  if visited[p] then
    return true
  end
  for _, n in ipairs(Lesson.neighbors(p)) do
    if visited[n] then
      return true
    end
  end
  return false
end

local function front(f, start, block)
  local _, seen = Map.floorRegion(start, function(n)
    return n ~= block and n ~= f.exit and f.grid[n + 1].kind ~= "wall"
  end)
  return seen
end

local function difficulty(cfg, id)
  for _, r in ipairs(cfg.difficulties) do
    if r.id == id then
      return r
    end
  end
  return cfg.difficulties[1]
end

function Campaign.beginCandidate(data, seed, difficultyId, attempt)
  local cfg = data.config
  local tier = difficulty(cfg, difficultyId)
  local s, e = Gen.create(data, seed, (attempt or 0) * 7919)
  if not s then
    return nil, e
  end
  for _, k in ipairs({
    "owlChallenge",
    "campaignBossBalance",
    "weaknessCalibration",
    "bossDepthGrowth",
    "shallowBalance",
    "finalBossHealth",
    "guardianHealthCurve",
    "openingMobBalance",
    "mobPacing",
    "mobCurve",
    "healthEconomy",
    "lakeSupply",
    "hunterMob",
    "campaignCurve",
    "scriptBoss",
    "difficultyRamp"
  }) do
    s[k .. "Version"] = cfg[k .. "Version"]
  end
  for _, k in ipairs({
    "bossLoot",
    "soulEconomy",
    "enemyGrowth",
    "bossProgression",
    "bossCourt",
    "bossCadence",
    "stormOni",
    "earlyBossRoute",
    "owlPrison",
    "infernal",
    "stormBestiary",
    "abyssEye",
    "vault",
    "roster",
    "resonanceRoster",
    "portalChallenge",
    "floorRoster",
    "vanguardLayout",
    "goatCourse",
    "gateLayout",
    "rewardLayout",
    "soulGuard",
    "darkDomain"
  }) do
    s[k .. "Version"] = 1
  end
  Gen.restoreMirandaPortal(cfg, s)
  s.investigatedBears, s.resourceBudgetVersion, s.owlLateBalance, s.difficulty = Data.decode("{}"), 2, true, tier.id
  s.maxHp = math.max(1, math.floor(s.maxHp * tier.hp / 100 + 0.5))
  s.hp, s.pos = s.maxHp, s.floors[1].start
  return s
end

local function distance(a, b)
  return math.abs(a % 8 - b % 8) + math.abs(a // 8 - b // 8)
end

local function bloodMarks(w, seed, f)
  local marks = Data.decode("[]")
  if f.terminalRoom == "ash" or f.terminalRoom == "arena" then
    return marks
  end
  local g, cfg = f.grid, w.data.config
  local row = cfg.campaign[f.index + 1]
  local boss = not row.boss and not row.vanguard and row.roomGuard and cfg.monsters[row.roomGuard].bossMoves
  local corpse
  for i, t in ipairs(g) do
    if t.kind == "fallenHero" then
      corpse = i - 1
      break
    end
  end
  if not boss and not corpse then
    return marks
  end
  local sanctum = f.terminalRoom == "blood"
  local roll = Map.rng(seed ~ (f.index + 1) * 1326813821)
  local families = {
    {0, 10},
    {1, 11},
    {2, 8},
    {3, 7},
    {4, 6},
    {5, 9}
  }
  for i = #families, 2, -1 do
    local j = math.floor(roll() * i) + 1
    families[i], families[j] = families[j], families[i]
  end
  local bossSite = f.marySeat or f.eyeSeat or (f.owlRoom or {}).boss or (f.vaultRoom or {}).guard or f.mabelSeat or f.exit
  local fromBody = {}
  if corpse then
    fromBody[corpse] = 0
    Map.floorRegion(corpse, function(p, prev)
      if g[p + 1].kind ~= "wall" then
        fromBody[p] = fromBody[prev] + 1
        return true
      end
    end)
  end
  local chosen, sites, openness = {}, {}, {}
  for i, t in ipairs(g) do
    local p = i - 1
    if p ~= f.start and p ~= f.exit and p ~= corpse and (not boss or p ~= bossSite) and (not sanctum or not has({
      11,
      18,
      19,
      20,
      25,
      26,
      27,
      28,
      30,
      33,
      34,
      35,
      36,
      38
    }, p)) and t.kind ~= "wall" and t.kind ~= "door" and not t.openGate and not t.prisonGate and t.kind ~= "lever" then
      sites[#sites + 1] = p
      openness[p] = w:covering(p) and -9 or t.kind == "empty" and 7 or has({
        "key",
        "potion",
        "gem",
        "orb"
      }, t.kind) and 1 or -3
    end
  end
  for i = 1, sanctum and 2 or boss and 6 or 3 do
    if #sites == 0 then
      break
    end
    local p, dx, dy
    if sanctum and i == 1 and has(sites, 52) then
      p, dx, dy = 52, 23, 22
    else
      local nearBody = corpse and (i == 1 or not boss)
      local best = -math.huge
      for _, q in ipairs(sites) do
        local sep = 0 < #chosen and 4 or 0
        for _, n in ipairs(chosen) do
          sep = math.min(sep, distance(n, q))
        end
        local near = nearBody or i == 1 or i == 2 and corpse
        local dist = nearBody and (fromBody[q] or 64) or distance(q, sanctum and 46 or bossSite)
        local score = roll() * (near and 1.8 or 4) + sep * (near and 0.55 or 1.65) - dist * (near and 1.85 or 0.62) + openness[q] * (nearBody and i == 1 and 0.24 or 1)
        if best < score then
          best, p = score, q
        end
      end
      dx, dy = 26 + math.floor(roll() * 20), 24 + math.floor(roll() * 23)
      if i == 1 and corpse then
        local function sign(a)
          return a < 0 and -1 or 0 < a and 1 or 0
        end
        
        dx, dy = 36 + sign(corpse % 8 - p % 8) * 10, 36 + sign(corpse // 8 - p // 8) * 10
      end
    end
    table.remove(sites, where(sites, p))
    chosen[#chosen + 1] = p
    local art = families[i][math.floor(roll() * 2) + 1]
    art = sanctum and i == 1 and ({
      [2] = 8,
      [6] = 4,
      [10] = 0
    })[art] or art
    marks[#marks + 1] = {
      p = p,
      dx = dx,
      dy = dy,
      art = art,
      flip = roll() < 0.5
    }
  end
  return marks
end

function Campaign.createFloorBlood(w, seed, f)
  return bloodMarks(onFloor(w, f), seed, f)
end

function Campaign.prepareFloorBlood(w)
  for _, f in ipairs(w.state.floors) do
    if not f.groundBlood then
      f.groundBlood = bloodMarks(onFloor(w, f), w.state.seed, f)
    end
  end
end

function Campaign.applyMapDifficulty(w)
  local s, cfg = w.state, w.data.config
  local tier = difficulty(cfg, s.difficulty)
  local migrations = w.data.catalog and w.data.catalog.migrations
  local curve = cfg.guardianHealthCurveVersion or 0
  local previous = s.guardianHealthCurveVersion or 0
  local old = 2 <= curve and previous < 2 and migrations and migrations.beforeMidGuardianHealth
  local v6 = 7 <= curve and previous < 7 and migrations and migrations.beforeGuardianHealthV7
  local v5 = 6 <= curve and previous < 6 and migrations and migrations.beforeGuardianHealthV6
  local v4 = 5 <= curve and previous < 5 and migrations and migrations.beforeGuardianHealthV5
  local owl = 4 <= curve and previous < 4 and migrations and migrations.beforeOwlHealth
  local late = 3 <= curve and previous < 3 and migrations and migrations.beforeLateGuardianHealth
  local ward = migrations and migrations.trialWard
  if ward and s.rush and 4 <= (cfg.trialWardVersion or 0) then
    local room = s.floors[s.rush.floor + 1]
    local host = room and room.grid[s.rush.site + 1]
    if host and host.type == "ashMabel" and host.ashSpirits then
      for n, id in ipairs({
        "sleepGod",
        "lakeGod",
        "blackGoat"
      }) do
        local actor = host.ashSpirits[id]
        local fixed = tier.bossStats and tier.bossStats[id]
        if actor and fixed then
          actor.atk, actor.def = fixed.atk, fixed.def
        end
        if actor and actor.hp == actor.maxHp and (actor.rounds or 0) == 0 and not actor.firstSpent and (host.rounds or 0) + 1 < cfg.depth.summonRound * n then
          local raw = actor.tierBase
          local rate = raw and raw.hpRate or tier.bossHp
          for _, v in ipairs({
            ward.spiritHp,
            ward.spiritHpV1,
            ward.spiritHpV2,
            ward.spiritHpV3,
            ward.spiritHpV4,
            ward.spiritHpV5
          }) do
            local base = v[id]
            if base and (not raw or raw.hp == base) and actor.hp == math.floor(base * rate / 100 + 0.5) then
              local hp = cfg.monsters[id].fixedStats[tostring(s.rush.floor + 1)].hp
              actor.hp = math.floor(hp * tier.bossHp / 100 + 0.5)
              actor.maxHp = actor.hp
              local panel = tier.bossStats and tier.bossStats[id]
              if panel then
                actor.atk, actor.def = panel.atk, panel.def
              end
              if raw then
                raw.hp, raw.hpRate, raw.directStats = hp, tier.bossHp, panel ~= nil
              end
              break
            end
          end
        end
      end
    end
  end
  for _, f in ipairs(s.floors) do
    for i, t in ipairs(f.grid) do
      if t.kind == "enemy" and 0 < t.hp and (t.guardian or t.ashTrial or t.ashSpirit) then
        local key = t.ashSpirit and t.type or tostring((f.index or s.floor or 0) + 1)
        local fixed = tier.bossStats and tier.bossStats[key]
        if fixed then
          t.atk, t.def = fixed.atk, fixed.def
        end
      end
      if t.kind == "enemy" and not t.bellGuard and t.type ~= "yellowSoul" and t.type ~= "mimic" and (t.rounds or 0) == 0 and not t.firstSpent and not t.openingDone and 0 < t.hp and (not t.maxHp or t.maxHp == t.hp) and (not s.activeBattle or s.activeBattle.floor ~= f.index or s.activeBattle.p ~= i - 1) then
        local boss = t.guardian or t.ashTrial or t.ashSpirit or (cfg.monsters[t.type] or {}).bossMoves
        local key = t.ashSpirit and t.type or tostring((f.index or s.floor or 0) + 1)
        local panel = boss and tier.bossStats and tier.bossStats[key]
        local hp, atk, def = boss and tier.bossHp or tier.mobHp, boss and 100 or tier.mobAtk, boss and 100 or tier.mobDef
        local base = t.tierBase
        local original = base or t
        local power = panel and panel.atk or math.max(1, math.floor(original.atk * atk / 100 + 0.5))
        local guard = panel and panel.def or math.floor(original.def * def / 100 + 0.5)
        local health = original.hp
        local prior = old and old[key]
        if late and late[key] and health == late[key][2] then
          prior = late[key]
        end
        if owl and owl[key] and health == owl[key][2] then
          prior = owl[key]
        end
        if v4 and v4[key] and health == v4[key][2] then
          prior = v4[key]
        end
        if v5 and v5[key] and health == v5[key][2] then
          prior = v5[key]
        end
        if v6 and v6[key] and health == v6[key][2] then
          prior = v6[key]
        end
        local stock = prior and cfg.campaign[f.index + 1].boss
        if prior and stock and t.guardian and t.type == prior[1] and stock.type == t.type and health == prior[2] and (not s.failedGuardian or s.failedGuardian.floor ~= f.index or s.failedGuardian.p ~= i - 1) and t.hp == math.floor(health * (original.hpRate or 100) / 100 + 0.5) and (not t.orbWard or t.orbWard == math.ceil(t.hp / 5)) then
          health = stock.maxHp
        end
        if panel and t.guardian and t.type == "dullEagle" and key == "9" and health == 4480 then
          health = cfg.campaign[9].boss.maxHp
        end
        if (base or panel or hp ~= 100 or atk ~= 100 or def ~= 100) and (not base or not not base.directStats ~= not not panel or base.hp ~= health or base.hpRate ~= hp or base.atkRate ~= atk or base.defRate ~= def or t.atk ~= power or t.def ~= guard) then
          local raw = base and copy(base) or {
            atk = t.atk,
            def = t.def
          }
          raw.directStats = not not panel
          raw.hp, raw.hpRate, raw.atkRate, raw.defRate, raw.adjust = health, hp, atk, def, 0
          t.tierBase = raw
          t.hp = math.max(1, math.floor(health * hp / 100 + 0.5))
          t.atk, t.def = power, guard
          if t.maxHp then
            t.maxHp = t.hp
          end
          if t.orbWard then
            t.orbWard = math.min(t.hp, math.ceil((t.maxHp or t.hp) / 5))
          end
        end
      end
    end
  end
  if old or late or owl or v4 or v5 or v6 then
    s.guardianHealthCurveVersion = curve
  end
end

function Campaign.arrangeOpening(w, legacy)
  local s = w.state
  local f = s.floors[1]
  w = onFloor(w, f)
  local g, road = f.grid, f.route
  local occupied = s.floor == 0 and s.pos or -1
  local engaged = type(s.activeBattle) == "table" and s.activeBattle.floor == 0 and s.activeBattle.p or -1
  
  local function loose(p)
    local t = g[p + 1]
    return not t.landing and not t.openGate and not t.prisonGate and not Lesson.reserved(w, p) and has({
      "empty",
      "gem",
      "potion",
      "orb"
    }, t.kind)
  end
  
  local function ordinary(p)
    local t = g[p + 1]
    return t.kind == "enemy" and not t.guardian and not t.gateKey and not t.drop and t.type ~= "yellowSoul" and not t.exit and not t.vaultLoot and not t.prisonLoot and p ~= road[4] and p ~= engaged and p ~= occupied
  end
  
  local _, early = Map.floorRegion(road[2], function(n)
    local t = g[n + 1]
    return n ~= f.exit and t.kind ~= "wall" and t.kind ~= "door" and not Lesson.standing(w, t.kind) and (t.kind ~= "enemy" or n == road[4])
  end)
  local waiting = s.firstOrbLesson.stage == "waiting"
  local orbSite, orbIndex
  if waiting then
    for i = legacy and 5 or 7, #road - 2 do
      local p = road[i]
      if loose(p) and early[p] and not reaches(front(f, road[2], p), f.exit) and Lesson.firstSeat(w, p, g[p + 1].mentorSeat, false, nil, true) then
        orbSite, orbIndex = p, i
        break
      end
    end
    if not orbSite then
      return false
    end
  end
  local sources, gates, lever, inside, corpse = {}, {}
  for i, t in ipairs(g) do
    local p = i - 1
    if t.kind == "orb" and not t.vaultLoot and not t.prisonLoot then
      sources[#sources + 1] = p
    end
    if t.kind == "lever" and not lever then
      lever = p
    end
    if t.kind == "door" and (not has(road, p) or p == (f.vaultRoom or {}).gate) then
      gates[p] = true
    end
    if t.kind == "fallenHero" and not corpse then
      corpse = p
    end
  end
  if not lever then
    return false
  end
  for i, p in ipairs(road) do
    if g[p + 1].kind == "door" or g[p + 1].openGate then
      inside = road[i + 1]
      break
    end
  end
  inside = inside or road[1]
  local _, outside = Map.floorRegion(f.start, function(n)
    return g[n + 1].kind ~= "wall" and not gates[n]
  end)
  for i = #road - 2, math.max(4, orbIndex or 0) + 1, -1 do
    local guard = road[i]
    if guard ~= occupied and guard ~= engaged and (loose(guard) or ordinary(guard) or legacy and g[guard + 1].kind == "spring") then
      local before = front(f, road[2], guard)
      if not reaches(before, f.exit) and (legacy or not reaches(before, lever)) then
        local donor = ordinary(guard) and guard
        if not donor then
          for k = 1, 64 do
            if ordinary(k - 1) and outside[k - 1] then
              donor = k - 1
              break
            end
          end
        end
        local spare = donor or g[guard + 1].kind == "empty" and guard
        if not spare then
          for k, t in ipairs(g) do
            local p = k - 1
            if p ~= orbSite and p ~= occupied and p ~= lever and t.kind == "empty" and loose(p) and outside[p] then
              spare = p
              break
            end
          end
        end
        if not spare then
          for k, t in ipairs(g) do
            local p = k - 1
            if t.kind == "wall" and not Lesson.reserved(w, p) then
              local count, roadMouth = 0, false
              for _, n in ipairs(Lesson.neighbors(p)) do
                if g[n + 1].kind ~= "wall" then
                  count = count + 1
                end
                if has(road, n) and n ~= f.exit and n ~= f.start and n ~= orbSite and g[n + 1].kind ~= "door" then
                  roadMouth = true
                end
              end
              if count == 1 and roadMouth then
                spare = p
                break
              end
            end
          end
        end
        if spare then
          local enemy = donor and g[donor + 1] or Gen.enemy(w.data.config, 0, "deepOne")
          local nextGrid = {
            table.unpack(g)
          }
          if waiting then
            local source = has(sources, orbSite) and orbSite
            if not source then
              for _, p in ipairs(sources) do
                if g[p + 1].element == w.data.config.monsters[enemy.type].weakness then
                  source = p
                  break
                end
              end
            end
            source = source or sources[1]
            if not source then
              return false
            end
            nextGrid[orbSite + 1], nextGrid[source + 1] = nextGrid[source + 1], nextGrid[orbSite + 1]
          end
          if spare ~= guard then
            nextGrid[spare + 1] = nextGrid[guard + 1]
          end
          local foe = copy(enemy)
          foe.orbLessonGuard = true
          nextGrid[guard + 1] = foe
          if legacy or corpse and Map.path(nextGrid, inside, corpse, function(t)
            return not has({
              "wall",
              "door",
              "enemy",
              "up"
            }, t.kind) and not Lesson.standing(w, t.kind)
          end) then
            local valid = true
            if waiting then
              local replaced = copy(f)
              replaced.grid = nextGrid
              local seat = Lesson.firstSeat(onFloor(w, replaced), orbSite, nil, false, nil, true)
              if seat then
                nextGrid[orbSite + 1] = copy(nextGrid[orbSite + 1])
                nextGrid[orbSite + 1].mentorSeat = seat
              else
                valid = false
              end
            end
            if valid then
              f.grid, f.openingLessonRoute = nextGrid, {guard = guard, orb = orbSite}
              return true
            end
          end
        end
      end
    end
  end
  return false
end

function Campaign.reserveOrbSeats(w, floors, restoring)
  local s = w.state
  if (s.firstOrbLesson or {}).stage ~= "waiting" then
    return true
  end
  for _, f in ipairs(floors or s.floors) do
    if w.data.yieldBuild then
      w.data.yieldBuild()
    end
    local g = f.grid
    local view = onFloor(w, f)
    local orbs = {}
    for _, t in ipairs(g) do
      if t.kind == "orb" then
        orbs[#orbs + 1] = t
      end
    end
    for _, tile in ipairs(orbs) do
      local p = where(g, tile) - 1
      local fixed = tile.guardSupply or tile.bookOrb or tile.vaultLoot or tile.prisonLoot or f.terminalRoom == "blood" and has(f.orbSeats, p)
      local seat = Lesson.firstSeat(view, p, tile.mentorSeat, fixed, nil, not restoring)
      if not seat and not fixed then
        local room = Map.floorRegion(p, function(n)
          local t = g[n + 1]
          local k = t.kind
          return n ~= f.exit and k ~= "up" and (k ~= "down" or f.index == 0) and view:anchor(n) == n and k ~= "wall" and k ~= "door" and k ~= "sealedChest" and not Lesson.standing(w, k)
        end)
        local dest
        for _, n in ipairs(room) do
          local t = g[n + 1]
          if not t.trainSeat and (not (f.fifthHall and 42 <= n) or not (n % 8 >= 2)) and not has(f.jackArena, n) and not t.decoration and not t.vaultLoot and not t.prisonLoot and (n ~= s.pos or s.floor ~= f.index) and has({
            "empty",
            "gem",
            "potion",
            "key",
            "book",
            "soulFragment",
            "orbCase"
          }, t.kind) and not t.landing and not t.openGate and not t.prisonGate and Lesson.firstSeat(view, n, nil, false, nil, not restoring) then
            dest = n
            break
          end
        end
        if dest then
          seat = Lesson.firstSeat(view, dest, nil, false, nil, not restoring)
          g[p + 1], g[dest + 1] = g[dest + 1], tile
        else
          seat = Lesson.firstSeat(view, p, nil, true, nil, not restoring)
        end
      end
      tile.mentorSeat = seat
    end
    for i, t in ipairs(g) do
      if t.kind == "orb" and t.mentorSeat and g[t.mentorSeat + 1].kind == "orb" then
        t.mentorSeat = Lesson.firstSeat(view, i - 1, nil, true, nil, not restoring)
      end
    end
  end
  return true
end

function Campaign.reserveEcho(w)
  local f = w.state.floors[1]
  w = onFloor(w, f)
  local g, road = f.grid, f.route
  local original, guard = f.openingLessonRoute.orb, f.openingLessonRoute.guard
  local lever
  for i, t in ipairs(g) do
    if t.kind == "lever" then
      lever = i - 1
      break
    end
  end
  local _, pre = Map.floorRegion(road[2], function(n)
    return n ~= f.exit and n ~= guard and g[n + 1].kind ~= "wall" and g[n + 1].kind ~= "door"
  end)
  local sites = {}
  local origin = where(road, original) or 0
  for i = 7, (where(road, guard) or #road + 1) - 1 do
    local p = road[i]
    local t = g[p + 1]
    if p ~= original and pre[p] and has({
      "empty",
      "orb",
      "potion",
      "gem"
    }, t.kind) and not Lesson.reserved(w, p) then
      local valid = true
      for k in pairs(t) do
        if not has({
          "kind",
          "element",
          "amount",
          "color",
          "mentorSeat"
        }, k) then
          valid = false
          break
        end
      end
      if valid then
        sites[#sites + 1] = {
          p = p,
          dist = math.abs(i - origin),
          i = i
        }
      end
    end
  end
  table.sort(sites, function(a, b)
    if a.dist ~= b.dist then
      return a.dist < b.dist
    end
    return a.i < b.i
  end)
  table.insert(sites, 1, {p = original})
  for _, choice in ipairs(sites) do
    local orb = choice.p
    local near = Lesson.neighbors(orb)
    local seats = {}
    if g[original + 1].mentorSeat then
      seats[1] = g[original + 1].mentorSeat
    end
    for _, p in ipairs(near) do
      if not has(seats, p) then
        seats[#seats + 1] = p
      end
    end
    for _, p in ipairs(seats) do
      if has(near, p) and p ~= original and not Lesson.reserved(w, p) and Lesson.npcRoomSeat(w, p) and Lesson.fitsOthers(w, p) then
        local t = g[p + 1]
        local valid = Lesson.plain(t)
        if not valid and t.kind == "wall" and next(t, next(t)) == nil then
          local first
          valid = true
          for _, n in ipairs(Lesson.neighbors(p)) do
            if g[n + 1].kind ~= "wall" and g[n + 1].kind ~= "door" then
              if not first then
                first = n
              elseif not Map.path(g, first, n, function(x)
                return x.kind ~= "wall" and x.kind ~= "door"
              end) then
                valid = false
                break
              end
            end
          end
        end
        if valid then
          g[p + 1] = {kind = "empty"}
          local after = front(f, road[2], guard)
          if not reaches(front(f, road[2], orb), guard) and not reaches(after, f.exit) and (not lever or not reaches(after, lever)) then
            g[original + 1], g[orb + 1] = g[orb + 1], g[original + 1]
            g[orb + 1].mentorSeat, f.openingLessonRoute.orb = p, orb
            return true
          end
          g[p + 1] = t
        end
      end
    end
  end
  return false
end

local function floorEnd(f, p)
  local k = f.grid[p + 1].kind
  return p == f.exit or k == "up" or k == "down" and f.index ~= 0
end

function Campaign.prepareRouteLocks(w, f, inventory, occupied, planning)
  if f.routeLocksVersion == 1 or f.index == #w.data.config.campaign - 1 or f.terminalRoom == "parlor" or f.terminalRoom == "mary" then
    return true
  end
  w = onFloor(w, f)
  local g, start = f.grid, f.route[2]
  
  local function walk(p)
    return g[p + 1].kind ~= "wall" and not floorEnd(f, p) and not Lesson.standing(w, g[p + 1].kind)
  end
  
  local goals, doors, optional = {
    f.route[#f.route - 1]
  }, {}, {}
  local lever
  for i, t in ipairs(g) do
    if t.kind == "lever" and not lever then
      lever = i - 1
    end
    if t.kind == "door" then
      doors[#doors + 1] = i - 1
    end
  end
  if lever and not f.gateOpen then
    goals[#goals + 1] = lever
  end
  if f.bossRoom then
    goals[#goals + 1] = f.vaultRoom.guard
  end
  for _, p in ipairs(f.route) do
    if g[p + 1].kind == "door" and g[p + 1].color == "blue" then
      local front = Map.floorRegion(start, function(n)
        return walk(n) and g[n + 1].kind ~= "door"
      end)
      local carrier
      for _, q in ipairs(front) do
        local t = g[q + 1]
        if t.gateKey == "blue" and (t.type == "knight" or f.bossRoom and q == 49) then
          carrier = q
          break
        end
      end
      if carrier then
        g[carrier + 1].gateKey = "gold"
        break
      end
      if f.bossRoom and g[50].kind == "key" and g[50].color == "blue" then
        g[50].color = "gold"
      end
      break
    end
  end
  for _, p in ipairs(doors) do
    local t = g[p + 1]
    if not t.prisonGate then
      local _, outside = Map.floorRegion(start, function(n)
        return n ~= p and walk(n)
      end)
      local required = has(f.route, p)
      for _, n in ipairs(goals) do
        if not outside[n] then
          required = true
        end
      end
      for _, n in ipairs(doors) do
        if n ~= p and (g[n + 1].afterGate == p or not reaches(outside, n)) then
          required = true
        end
      end
      if required then
        t.routeLock = true
        if t.color == "blue" then
          t.color = "gold"
        end
      else
        t.routeLock = nil
        if t.color ~= "blue" then
          optional[#optional + 1] = t
        end
      end
    end
  end
  inventory = inventory or {}
  local keys = {
    gold = inventory.gold or 0,
    blood = inventory.blood or 0
  }
  local limit = 0
  for _, p in ipairs(doors) do
    local t = g[p + 1]
    if t.prisonGate then
      keys[t.color] = keys[t.color] - 1
    end
    if t.routeLock or t.prisonGate then
      limit = limit + 1
    end
  end
  
  local function solvable(budget)
    local reach = Gen.localLeverAccess(w.data, f, walk, budget, true, goals)
    for _, n in ipairs(goals) do
      if not reach[n] then
        return false
      end
    end
    return true
  end
  
  if not solvable(keys) then
    local front = Map.floorRegion(start, function(n)
      return walk(n) and g[n + 1].kind ~= "door"
    end)
    local seats, last = {}, {}
    for _, p in ipairs(front) do
      local t = g[p + 1]
      if t.kind == "empty" and not t.openGate and not t.approaches and not Lesson.reserved(w, p, "key") then
        local list = (p == occupied or t.landing) and last or seats
        list[#list + 1] = p
      end
    end
    for _, p in ipairs(last) do
      seats[#seats + 1] = p
    end
    local supply
    for total = 1, limit do
      for gold = total, 0, -1 do
        local blood = total - gold
        if solvable({
          gold = keys.gold + gold,
          blood = keys.blood + blood
        }) then
          supply = {}
          for n = 1, total do
            supply[n] = n <= gold and "gold" or "blood"
          end
          break
        end
      end
      if supply then
        break
      end
    end
    if not supply then
      return false
    end
    if planning then
      for _, p in ipairs(front) do
        if #seats >= #supply then
          break
        end
        for _, q in ipairs(Lesson.neighbors(p)) do
          local t = g[q + 1]
          if t.kind == "wall" and next(t, next(t)) == nil and not has(f.nordenEntry, q) and not has(f.jackArena, q) and not has((f.vaultRoom or {}).soloCells, q) and not w:covering(q) and not Lesson.reserved(w, q, "key") then
            local alone = true
            for _, a in ipairs(Lesson.neighbors(q)) do
              if a ~= p and g[a + 1].kind ~= "wall" then
                alone = false
              end
            end
            if alone then
              g[q + 1] = {kind = "empty"}
              seats[#seats + 1] = q
              break
            end
          end
        end
      end
    end
    if #seats < #supply then
      return false
    end
    for i, color in ipairs(supply) do
      local t = copy(g[seats[i] + 1])
      t.kind, t.color = "key", color
      g[seats[i] + 1] = t
    end
  end
  for _, door in ipairs(optional) do
    local color = door.color
    keys[color] = keys[color] - 1
    if not solvable(keys) then
      keys[color] = keys[color] + 1
      door.color = "blue"
    end
  end
  f.routeLocksVersion = 1
  return true
end

function Campaign.placeGuardSupply(w, f, planning)
  local cfg = w.data.config
  local row, g = cfg.campaign[f.index + 1], f.grid
  if not row.routeGuardKey or row.guardCopper or row.routeKey ~= "gold" or row.vanguard or f.bossRoom or not (row.orbStock or {})[1] then
    return true
  end
  local id = row.routeEnemy or w.data.catalog.rules.defaultRouteGuards[f.index + 1] or "knight"
  local element, guard, source = row.orbStock[1]
  for i, t in ipairs(g) do
    if not guard and t.kind == "enemy" and t.gateKey == "gold" and t.type == id then
      guard = i - 1
    end
    if not source and t.kind == "orb" and t.element == element then
      source = i - 1
    end
  end
  if not guard then
    return true
  end
  if not source then
    return false
  end
  w = onFloor(w, f)
  local front = Map.floorRegion(f.route[2], function(n, from)
    local t, prev = g[n + 1], g[from + 1]
    return not floorEnd(f, n) and w:anchor(n) == n and not Lesson.standing(w, t.kind) and not has({
      "wall",
      "door",
      "enemy",
      "ironMaiden",
      "sealedChest"
    }, t.kind) and (not t.approaches or has(t.approaches, from)) and (not prev.approaches or has(prev.approaches, n))
  end)
  for _, n in ipairs(front) do
    if g[n + 1].kind == "orb" and g[n + 1].element == element then
      g[n + 1].guardSupply = true
      return true
    end
  end
  for _, n in ipairs(front) do
    if g[n + 1].kind == "orb" then
      g[source + 1].element, g[n + 1].element, g[n + 1].guardSupply = g[n + 1].element, element, true
      return true
    end
  end
  for _, n in ipairs(front) do
    local t = g[n + 1]
    if Lesson.plain(t) and n ~= f.start and n ~= f.exit and not Lesson.reserved(w, n, "orb") then
      local seat = Lesson.firstSeat(w, n, nil, true, nil, planning)
      if seat then
        local orb = copy(g[source + 1])
        orb.guardSupply, orb.mentorSeat = true, seat
        g[n + 1], g[source + 1] = orb, {kind = "empty"}
        return true
      end
    end
  end
  return false
end

function Campaign.balanceRouteSouls(w)
  local s, cfg = w.state, w.data.config
  local growth = {
    atk = s.atk,
    def = s.def,
    seed = s.seed
  }
  for i = 1, #s.floors - 1 do
    local f = s.floors[i]
    local view = onFloor(w, f)
    growth.floor = f.index
    for _, p in ipairs(f.route) do
      local t = f.grid[p + 1]
      if t.kind == "gem" then
        Map.applyGem(cfg, growth, t.color, p)
      end
    end
    if f.index >= cfg.depth.routeAttackStartDepth and growth.def - growth.atk >= cfg.campaign[i].red then
      local slot, source
      for _, p in ipairs(f.route) do
        if Lesson.plain(f.grid[p + 1]) and not Lesson.reserved(view, p) then
          slot = p
          break
        end
      end
      if slot then
        for j, t in ipairs(f.grid) do
          if t.kind == "gem" and t.color == "red" and not has(f.route, j - 1) and not Lesson.reserved(view, j - 1) then
            source = j - 1
            break
          end
        end
        if source then
          f.grid[slot + 1], f.grid[source + 1] = f.grid[source + 1], f.grid[slot + 1]
          Map.applyGem(cfg, growth, "red", slot)
        end
      end
    end
  end
end

local function keepsDoorsClosed(f, p)
  local first
  for _, n in ipairs(Lesson.neighbors(p)) do
    local k = f.grid[n + 1].kind
    if k ~= "wall" and k ~= "door" then
      if first and not Map.path(f.grid, first, n, function(t)
        return t.kind ~= "wall" and t.kind ~= "door"
      end) then
        return false
      end
      first = first or n
    end
  end
  return true
end

local prizeRank = {
  goldChest = 0,
  book = 1,
  orbCase = 2,
  sealedChest = 3,
  woodChest = 4,
  soulFragment = 5,
  gem = 9
}

local function prisonPlan(w, f)
  w = onFloor(w, f)
  local g = f.grid
  local gates = {}
  for i, t in ipairs(g) do
    if t.kind == "door" and (not has(f.route, i - 1) or i - 1 == (f.vaultRoom or {}).gate) then
      gates[i - 1] = true
    end
  end
  local _, outside = Map.floorRegion(f.start, function(n)
    return g[n + 1].kind ~= "wall" and not gates[n]
  end)
  local order, open = Fixtures.floorAccess(w)
  local room, interior, prizes, sources, slots, ordinary = {}, {}, {}, {}, {}, {}
  for _, p in ipairs(order) do
    if not outside[p] and not gates[p] then
      room[p] = true
      interior[#interior + 1] = p
    end
  end
  local stored = 0
  for i, t in ipairs(g) do
    if prizeRank[t.kind] then
      local p = i - 1
      prizes[#prizes + 1] = p
      if room[p] then
        stored = stored + 1
      elseif not t.vaultLoot and not t.prisonLoot and not t.landing then
        sources[#sources + 1] = p
      end
    end
  end
  table.sort(sources, function(a, b)
    if (open[a] or false) ~= (open[b] or false) then
      return not open[a]
    end
    local ar, br = prizeRank[g[a + 1].kind], prizeRank[g[b + 1].kind]
    if ar ~= br then
      return ar < br
    end
    return a < b
  end)
  for i = #interior, 1, -1 do
    local p = interior[i]
    local t = g[p + 1]
    if not has(f.jackArena, p) and (f.bossRoom ~= "cornerPrison" or not has(f.vaultRoom.reserved, p)) then
      local owner = w:covering(p)
      local shared
      if owner then
        local id = g[owner + 1].type
        shared = id ~= "oniWarrior" and id ~= "oldKing"
        if shared then
          for _, pt in ipairs(w.shapes[id] or {}) do
            if pt[1] == p % 8 - owner % 8 and pt[2] == p // 8 - owner // 8 and pt[4] then
              shared = false
              break
            end
          end
        end
      end
      if (owner and shared or not owner and not has(f.route, p) and not t.landing) and not t.approaches and (t.kind == "orb" or t.kind == "potion" or t.kind == "empty" and (Lesson.plain(t) or shared and t.landing)) then
        local target = owner and slots or ordinary
        target[#target + 1] = p
      end
    end
  end
  for _, p in ipairs(ordinary) do
    slots[#slots + 1] = p
  end
  return {
    floor = f,
    world = w,
    room = room,
    gates = gates,
    prizes = prizes,
    stored = stored,
    sources = sources,
    slots = slots,
    open = open,
    order = order
  }
end

local function stockPrisonPrize(plan, planning)
  if #plan.sources == 0 then
    return false
  end
  local f, w = plan.floor, plan.world
  local g = f.grid
  local dest = table.remove(plan.slots, 1)
  if not dest then
    if not planning then
      return false
    end
    for i, t in ipairs(g) do
      local p = i - 1
      if t.kind == "wall" and not Lesson.reserved(w, p) and keepsDoorsClosed(f, p) then
        local near, isolated = false, true
        for _, q in ipairs(Lesson.neighbors(p)) do
          if plan.room[q] then
            near = true
          end
          if g[q + 1].kind ~= "wall" and (not plan.room[q] or plan.gates[q]) then
            isolated = false
          end
        end
        if near and isolated then
          dest = p
          break
        end
      end
    end
    if not dest then
      return false
    end
    g[dest + 1] = {kind = "empty"}
    plan.room[dest] = true
  end
  local from = table.remove(plan.sources, 1)
  local old, item = g[dest + 1], g[from + 1]
  if old.landing then
    old, item = copy(old), copy(item)
    old.landing = nil
    item.landing = true
  end
  g[dest + 1], g[from + 1] = item, old
  plan.stored = plan.stored + 1
  return true
end

function Campaign.distributePrisonRewards(w, planning)
  local plans = {}
  local total, stored = 0, 0
  for i = 1, #w.state.floors - 1 do
    local plan = prisonPlan(w, w.state.floors[i])
    plans[i] = plan
    local quota = math.ceil(#plan.prizes * 618 / 1000)
    while quota > plan.stored and stockPrisonPrize(plan, planning) do
    end
    total, stored = total + #plan.prizes, stored + plan.stored
  end
  local deficit = math.ceil(total * 618 / 1000) - stored
  for _, plan in ipairs(plans) do
    while 0 < deficit and plan.stored < #plan.prizes - 1 and stockPrisonPrize(plan, planning) do
      deficit = deficit - 1
    end
  end
  if 0 < deficit then
    return false
  end
  for _, plan in ipairs(plans) do
    local f, g = plan.floor, plan.floor.grid
    for _, p in ipairs(plan.sources) do
      if not plan.open[p] then
        local dest
        for _, n in ipairs(plan.order) do
          if not plan.room[n] and not Lesson.reserved(plan.world, n, g[p + 1].kind) and Lesson.plain(g[n + 1]) then
            dest = n
            break
          end
        end
        if not dest then
          return false
        end
        g[p + 1], g[dest + 1] = g[dest + 1], g[p + 1]
      end
    end
  end
  return true
end

local function soulSites(w, plan, locked)
  local s, f = w.state, plan.floor
  local view, g = plan.world, f.grid
  local corpse, start = nil, f.start
  for i, t in ipairs(g) do
    if t.kind == "fallenHero" then
      corpse = i - 1
      break
    end
  end
  if f.index == 0 then
    for j, p in ipairs(f.route) do
      if g[p + 1].kind == "door" or g[p + 1].openGate then
        start = f.route[j + 1]
        break
      end
    end
  end
  local clear = corpse and Map.path(g, start, corpse, function(t)
    return not has({
      "wall",
      "enemy",
      "door",
      "up"
    }, t.kind) and not Lesson.standing(w, t.kind)
  end)
  local roll = Map.rng(s.seed ~ (f.index + 1) * 1540483477 ~ (locked and 73 or 117))
  local sites = {}
  for _, p in ipairs(plan.order) do
    local t = g[p + 1]
    if not has((f.vaultRoom or {}).soloCells, p) and not has(clear, p) and (plan.room[p] or false) == locked and not view:covering(p) and p ~= f.start and p ~= f.exit and (p ~= s.pos or s.floor ~= f.index) and not t.landing and not t.approaches and not t.prisonLoot and not t.vaultLoot and not t.prisonGate and not t.openGate and not t.openingWall and (Lesson.plain(t) or t.kind == "potion" or t.kind == "orb") and view:enemyFits(p, "yellowSoul", p) then
      sites[#sites + 1] = {
        p = p,
        score = (t.kind == "empty" and 0 or 2) + (not (not has(f.route, p) or locked) and -0.5 or 0) + roll()
      }
    end
  end
  table.sort(sites, function(a, b)
    return a.score < b.score
  end)
  return sites
end

function Campaign.stockSoulGuards(w, legacy, eligible)
  local s, cfg = w.state, w.data.config
  local roll = Map.rng(s.seed ~ 1504981243)
  local plans, already, imprisoned, capacity = {}, s.yellowSoulsCollected or 0, 0, 0
  local hall
  for i = 1, #s.floors - 1 do
    local f = s.floors[i]
    local plan = prisonPlan(w, f)
    local owns = 0
    for _, t in ipairs(f.grid) do
      if t.kind == "enemy" and t.type == "yellowSoul" then
        owns = owns + 1
        if t.soulInPrison then
          imprisoned = imprisoned + 1
        end
      end
    end
    already = already + owns
    local row = cfg.campaign[i]
    local space = math.max(0, math.min(row.yellow, f.index >= 10 and row.boss and 2 or 1) - (f.soulWins or 0) - owns)
    if 0 < space and (not eligible or eligible[f.index]) then
      local candidate = {
        f = f,
        capacity = space,
        inside = soulSites(w, plan, true),
        outside = soulSites(w, plan, false),
        order = roll()
      }
      plans[#plans + 1] = candidate
      capacity = capacity + space
      if f.index == 4 and not f.terminalRoom and not f.bossRoom then
        hall = candidate
      end
    end
  end
  local stock = cfg.distribution.encounters
  local remaining = math.min(stock.yellowLimit - already, capacity)
  if remaining <= 0 then
    return true
  end
  local quota = math.min(remaining, math.max(0, stock.yellowPrison - imprisoned - (s.prisonSoulWins or 0)))
  if hall and not legacy and remaining > quota then
    hall.inside, hall.order = {}, -1
  end
  table.sort(plans, function(a, b)
    return a.order < b.order
  end)
  local failed, picks = {}, {}
  
  local function choose(i, left, inside)
    if left == 0 then
      if 0 < inside then
        return false
      end
      for j = i, #picks do
        picks[j] = nil
      end
      return true
    end
    local floorsLeft = #plans - i + 1
    if i > #plans or left < inside or left > 2 * floorsLeft then
      return false
    end
    local key = i .. ":" .. left .. ":" .. inside
    if failed[key] then
      return false
    end
    local plan = plans[i]
    for _, n in ipairs(left > floorsLeft and {
      2,
      1,
      0
    } or {
      1,
      0,
      2
    }) do
      if left >= n and n <= plan.capacity and (not (not legacy and remaining > quota) or plan ~= hall or n ~= 0) then
        for k = math.min(n, inside, #plan.inside), 0, -1 do
          if n - k <= #plan.outside and (legacy or remaining < #plans or n ~= 0) then
            picks[i] = {
              k,
              n - k
            }
            if choose(i + 1, left - n, inside - k) then
              return true
            end
          end
        end
      end
    end
    failed[key] = true
    return false
  end
  
  local count, target = remaining, quota
  while not choose(1, count, target) do
    if not legacy then
      return false
    end
    if 0 < target then
      target = target - 1
    else
      count = count - 1
      target = math.min(quota, count)
    end
  end
  for i, pick in ipairs(picks) do
    local plan = plans[i]
    for j, sites in ipairs({
      plan.inside,
      plan.outside
    }) do
      for k = 1, pick[j] do
        local p = sites[k].p
        local f = plan.f
        local original = f.grid[p + 1]
        local foe = Gen.enemy(cfg, f.index, "yellowSoul")
        foe.gold, foe.soulRoll, foe.soulInPrison = 0, (p * 7 + f.index * 13) % 100, j == 1
        if original.kind ~= "empty" then
          foe.drop = original
        end
        f.grid[p + 1] = foe
      end
    end
  end
  return true
end

function Campaign.placeClearNpcs(w, f, planning)
  local s, g = w.state, f.grid
  w = onFloor(w, f)
  local occupied = s.floor == f.index and s.pos or -1
  local placed = true
  local current = {
    table.unpack(g)
  }
  for i, t in ipairs(current) do
    local p = i - 1
    if Lesson.standing(w, t.kind) and g[i] == t and not t.fifthVisit and not t.eighthGuest and not t.twelfthGuest and not t.thirteenthGuest and not t.twentySecondGuest and (not Lesson.npcRoomSeat(w, p) or t.firstOrbTeacher and not t.echoNook and not Lesson.leavesPassage(w, p)) then
      do
        local wall = t.carvedNook
        if wall == nil then
          wall = t.firstOrbTeacher and not has(f.route, p) and Lesson.leavesPassage(w, p)
        end
        g[i] = {
          kind = wall and "wall" or "empty"
        }
        local order, accessible = Fixtures.floorAccess(w)
        local search, seen = {}, {}
        for _, q in ipairs(Lesson.neighbors(p)) do
          if accessible[q] then
            search[#search + 1], seen[q] = q, true
          end
        end
        local head = 1
        while head <= #search do
          for _, q in ipairs(Lesson.neighbors(search[head])) do
            if not seen[q] and accessible[q] and not has({
              "door",
              "enemy",
              "sealedChest"
            }, g[q + 1].kind) and w:anchor(q) == q then
              search[#search + 1], seen[q] = q, true
            end
          end
          head = head + 1
        end
        
        local function from(area)
          for _, at in ipairs(area) do
            for _, q in ipairs(Lesson.neighbors(at)) do
              local seat = g[q + 1]
              if q ~= p and q ~= occupied and q ~= f.start and q ~= f.exit and not Lesson.reserved(w, q) and (planning and seat.kind == "wall" or seat.kind == "empty") and next(seat, next(seat)) == nil and Lesson.npcRoomSeat(w, q) and Lesson.fitsOthers(w, q) and (not t.firstOrbTeacher or Lesson.leavesPassage(w, q)) then
                return q
              end
            end
          end
        end
        
        local dest = from(search) or from(Fixtures.floorAccess(w, true)) or from(order)
        if dest then
          t.carvedNook = g[dest + 1].kind == "wall"
          g[dest + 1] = t
          if f.mabelSeat == p then
            f.mabelSeat = dest
          end
          if s.firstOrbLesson and s.firstOrbLesson.floor == f.index and s.firstOrbLesson.seat == p then
            s.firstOrbLesson.seat = dest
          end
        elseif t.firstOrbTeacher and s.firstOrbLesson and not wall then
          s.firstOrbLesson.floor, s.firstOrbLesson.origin, s.firstOrbLesson.seat = f.index, s.firstOrbLesson.origin or p, Data.null
        else
          g[i] = t
          placed = false
        end
      end
    end
  end
  return placed
end

function Campaign.prepareRabbitKey(w)
  local s = w.state
  local f, gift = s.floors[21], s.floors[11]
  if not (f and gift) or gift.watchTaken or gift.rabbitChestOpened or s.rabbitKey or f.rabbitKeyTaken or not has(w.data.config.loot.norden.floors, 11) then
    return
  end
  w = onFloor(w, f)
  local g, sealed = f.grid, {}
  for _, t in ipairs(g) do
    if t.kind == "rabbitDrop" and t.id == "rabbitKey" then
      return
    end
    local chest = t.kind == "sealedChest" and t or t.drop
    if chest and chest.kind == "sealedChest" and not chest.ambushDrop then
      sealed[#sealed + 1] = chest
    end
  end
  local chest
  for _, t in ipairs(sealed) do
    if t.rabbitKey then
      chest = t
      break
    end
  end
  if not chest then
    for _, t in ipairs(sealed) do
      if not t.mimicAmbush then
        chest = t
        break
      end
    end
  end
  chest = chest or sealed[1]
  if not chest then
    local order = Map.floorRegion(f.route[2], function(p)
      return g[p + 1].kind ~= "wall" and not Lesson.standing(w, g[p + 1].kind)
    end)
    for _, p in ipairs(order) do
      if p ~= f.start and p ~= f.exit and p ~= f.route[2] and (s.floor ~= 20 or s.pos ~= p) and Lesson.plain(g[p + 1]) and not w:covering(p) then
        chest = {
          kind = "sealedChest"
        }
        g[p + 1] = chest
        break
      end
    end
    if not chest then
      return false
    end
  end
  chest.rabbitKey, chest.mimicAmbush = true, nil
end

function Campaign.stockEdithSupplies(w, f)
  local room, g = f.vaultRoom, f.grid
  if f.bossRoom ~= "cornerPrison" or g[room.guard + 1].type ~= "dullEagle" then
    return true
  end
  w = onFloor(w, f)
  local free = {}
  for i, p in ipairs(room.soloCells) do
    if Lesson.plain(g[p + 1]) and not has(f.route, p) and not w:covering(p) then
      free[#free + 1] = {p = p, i = i}
    end
  end
  table.sort(free, function(a, b)
    if a.p // 8 ~= b.p // 8 then
      return a.p // 8 < b.p // 8
    end
    return a.i < b.i
  end)
  if #free < 2 then
    return false
  end
  g[free[1].p + 1] = {
    kind = "orb",
    element = w.data.config.distribution.rewards.edithOrb,
    amount = 1,
    vaultLoot = true
  }
  g[free[2].p + 1] = {kind = "potion", vaultLoot = true}
  room.edithSupplies = true
  return true
end

function Campaign.prepareTwentySecondGuest(w)
  local s = w.state
  local f = s.floors[22]
  if not (f and f.route) or #f.route == 0 then
    return true
  end
  w = onFloor(w, f)
  local g, old = f.grid
  for i, t in ipairs(g) do
    if t.twentySecondGuest then
      old = i - 1
      break
    end
  end
  local event = (w.data.catalog.rules.npcFloorEvents.mabelRest or {})["22"]
  if not (not s.mabelLost and (f.twentySecondVisit or {}).phase ~= "done" and has(w.data.config.loot.mabelRest.floors, 22) and event) or event.event ~= "mabelTwentyTwo" then
    if old then
      g[old + 1] = {kind = "empty"}
    end
    return true
  end
  if old then
    return true
  end
  local order = Fixtures.floorAccess(w, true)
  local landing = Fixtures.stairLanding(w, f, f.start)
  local site, dist = nil, math.huge
  for _, p in ipairs(order) do
    if Lesson.plain(g[p + 1]) and (s.floor ~= 21 or s.pos ~= p) and not has(f.route, p) and not Lesson.reserved(w, p) and w:anchor(p) == p and Lesson.npcRoomSeat(w, p) and Lesson.fitsOthers(w, p) then
      local d = distance(p, landing)
      if dist > d or d == dist and p < site then
        site, dist = p, d
      end
    end
  end
  if not site then
    return false
  end
  g[site + 1] = {kind = "mabelRest", twentySecondGuest = true}
  return true
end

function Campaign.placeThirdGrimm(w)
  local f = w.state.floors[3]
  if not f then
    return true
  end
  w = onFloor(w, f)
  local g, start = f.grid, f.route[2]
  for _, t in ipairs(g) do
    if t.corpseSpell == "soulArrow" then
      return true
    end
  end
  local order = Map.floorRegion(start, function(p, from)
    local t, prev = g[p + 1], g[from + 1]
    return not has({
      "wall",
      "door",
      "up",
      "down"
    }, t.kind) and not Lesson.standing(w, t.kind) and not t.inspectOnly and not t.visit and (not t.approaches or has(t.approaches, from)) and (not prev.approaches or has(prev.approaches, p))
  end)
  
  local function blood(t)
    return t and t.kind == "key" and t.color == "blood"
  end
  
  local key, side, first
  for _, p in ipairs(order) do
    if p ~= f.start and p ~= f.exit and not Lesson.reserved(w, p) and w:anchor(p) == p and (blood(g[p + 1]) or Lesson.plain(g[p + 1])) then
      first = first or p
      if not side and not has(f.route, p) then
        side = p
      end
      if blood(g[p + 1]) then
        key = p
        break
      end
    end
  end
  local site = key or side or first
  if not site and g[start + 1].kind == "empty" and g[start + 1].landing and not g[start + 1].decoration and not g[start + 1].visit then
    site = start
  end
  if not site then
    return false
  end
  for i, t in ipairs(g) do
    if blood(t) then
      g[i] = t.landing and {kind = "empty", landing = true} or {kind = "empty"}
    end
    if blood(t.drop) then
      t.drop = nil
    end
  end
  g[site + 1] = copy(g[site + 1])
  g[site + 1].kind, g[site + 1].corpseSpell = "fallenHero", "soulArrow"
  return true
end

local function shuffle(array, roll)
  for i = #array, 2, -1 do
    local j = math.floor(roll() * i) + 1
    array[i], array[j] = array[j], array[i]
  end
  return array
end

local function sideRooms(f, visit)
  local g, rooms = f.grid, {}
  for i, t in ipairs(g) do
    local p = i - 1
    if t.kind == "door" and not has(f.route, p) and p ~= (f.owlRoom or {}).gate and (not f.bossRoom or p ~= f.vaultRoom.gate) then
      do
        local _, front = Map.floorRegion(f.start, function(n)
          return n ~= p and g[n + 1].kind ~= "wall"
        end)
        for _, n in ipairs(Lesson.neighbors(p)) do
          if g[n + 1].kind ~= "wall" and not front[n] then
            local order, room = Map.floorRegion(n, function(q)
              return q ~= p and g[q + 1].kind ~= "wall"
            end)
            local pocket = {
              gate = p,
              entry = n,
              order = order,
              room = room
            }
            if visit then
              if visit(pocket) == false then
                return false
              end
              break
            end
            rooms[#rooms + 1] = pocket
            break
          end
        end
      end
    end
  end
  return visit and true or rooms
end

local function closedMimic(t)
  return t.kind == "enemy" and t.type == "mimic" and not t.revealed and not t.drop and not t.maxHp and not t.firstSpent
end

local function guardRichRoom(w, f, r, prizes, planning)
  local g, room, entry = f.grid, r.room, r.entry
  local cells = {
    table.unpack(r.order)
  }
  
  local function fits(p)
    local t = g[p + 1]
    local movable = not t.landing and not t.approaches and not t.openGate and not t.guardSupply and (prizeRank[t.kind] or has({
      "orb",
      "potion",
      "empty"
    }, t.kind))
    return not w:covering(p) and (t.kind == "enemy" and not closedMimic(t) or movable)
  end
  
  if not fits(entry) then
    return false
  end
  
  local function shelf(p)
    if not planning or g[p + 1].kind ~= "wall" or Lesson.reserved(w, p) then
      return false
    end
    for _, n in ipairs(Lesson.neighbors(p)) do
      if g[n + 1].kind ~= "wall" and not room[n] then
        return false
      end
    end
    return true
  end
  
  local function add(p)
    if not room[p] then
      room[p] = true
      r.order[#r.order + 1] = p
    end
  end
  
  local options = {}
  for i, p in ipairs(cells) do
    if p ~= entry and fits(p) then
      local _, before = Map.floorRegion(entry, function(n)
        return n ~= p and room[n]
      end)
      local deep = 0
      for _, n in ipairs(prizes) do
        if n ~= p and not before[n] then
          deep = deep + 1
        end
      end
      local recess
      if deep == 0 then
        for _, q in ipairs(Lesson.neighbors(p)) do
          if shelf(q) then
            local alone = true
            for _, n in ipairs(Lesson.neighbors(q)) do
              if n ~= p and g[n + 1].kind ~= "wall" then
                alone = false
                break
              end
            end
            if alone then
              recess = q
              break
            end
          end
        end
      end
      local carries = deep == 0 and not recess
      local prize = has(prizes, p)
      if not carries or prize and not g[p + 1].vaultLoot and not g[p + 1].prisonLoot then
        local near = #prizes - deep - (prize and 1 or 0)
        local score = (0 < deep and 0 < near and 100 or recess and 50 or 0) + math.min(deep, near) * 4 + (g[p + 1].kind == "enemy" and 2 or 0) + (prize and 0 or 1) + (carries and g[p + 1].kind:sub(-5) == "Chest" and 3 or 0)
        options[#options + 1] = {
          p = p,
          recess = recess,
          carries = carries,
          score = score,
          order = i
        }
      end
    end
  end
  table.sort(options, function(a, b)
    if a.score ~= b.score then
      return a.score > b.score
    end
    return a.order < b.order
  end)
  for _, option in ipairs(options) do
    local p = option.p
    local old = {
      table.unpack(g)
    }
    if option.recess then
      local from = has(prizes, p) and p
      if not from then
        for _, q in ipairs(prizes) do
          if q ~= entry then
            from = q
            break
          end
        end
      end
      g[option.recess + 1], g[from + 1] = g[from + 1], {kind = "empty"}
      add(option.recess)
    end
    
    local function seat(at, id)
      if g[at + 1].kind == "enemy" then
        return
      end
      local foe = Gen.enemy(w.data.config, f.index, id)
      if at == p and option.carries then
        foe.drop = g[at + 1]
        g[at + 1] = foe
        return
      end
      for _, q in ipairs(cells) do
        local t = g[q + 1]
        if q ~= p and q ~= entry and t.kind == "enemy" and not t.guardian and not t.gateKey and not t.drop and not t.exit and t.type ~= "yellowSoul" and not closedMimic(t) and 1 >= #(w.shapes[t.type] or {}) and q ~= (f.vaultRoom or {}).guard and not has(f.route, q) then
          g[at + 1], g[q + 1] = t, g[at + 1]
          return
        end
      end
      if g[at + 1].kind ~= "empty" then
        local dest
        for _, q in ipairs(cells) do
          if q ~= entry and q ~= p and Lesson.plain(g[q + 1]) then
            dest = q
            break
          end
        end
        if not dest then
          for _, cell in ipairs(cells) do
            for _, q in ipairs(Lesson.neighbors(cell)) do
              if shelf(q) then
                for _, n in ipairs(Lesson.neighbors(q)) do
                  if room[n] then
                    dest = q
                    break
                  end
                end
                if dest then
                  break
                end
              end
            end
            if dest then
              break
            end
          end
        end
        if not dest then
          foe.drop = g[at + 1]
          g[at + 1] = foe
          return
        end
        g[dest + 1] = g[at + 1]
        add(dest)
      end
      g[at + 1] = foe
    end
    
    local foes = w.data.config.distribution.floors[f.index + 1].richGuards
    seat(entry, foes[1])
    seat(p, foes[2])
    local _, reached = Map.floorRegion(entry, function(n)
      return n ~= p and room[n]
    end)
    local far = prizeRank[(g[p + 1].drop or {}).kind] ~= nil
    local near = false
    for _, q in ipairs(r.order) do
      local t = g[q + 1]
      if prizeRank[t.kind] or prizeRank[(t.drop or {}).kind] then
        if reached[q] then
          near = true
        else
          far = true
        end
      end
    end
    if far and near then
      return true
    end
    for _, q in ipairs(r.order) do
      g[q + 1] = old[q + 1]
    end
    for i = #r.order, 1, -1 do
      local q = r.order[i]
      if old[q + 1].kind == "wall" then
        room[q] = nil
        table.remove(r.order, i)
      end
    end
  end
  return false
end

function Campaign.guardRichRooms(w, f, legacy, occupied, planning)
  if f.terminalRoom == "mary" then
    return true
  end
  w = onFloor(w, f)
  return sideRooms(f, function(r)
    local prizes = {}
    for _, p in ipairs(r.order) do
      if prizeRank[f.grid[p + 1].kind] then
        prizes[#prizes + 1] = p
      end
    end
    if 4 <= #prizes and not r.room[occupied] and not guardRichRoom(w, f, r, prizes, planning) and not legacy then
      return false
    end
  end)
end

function Campaign.finishRichRooms(w, f, planning)
  w = onFloor(w, f)
  sideRooms(f, function(r)
    local prizes, guards, loose = {}, {}, {}
    local g = f.grid
    for _, p in ipairs(r.order) do
      local t = g[p + 1]
      if prizeRank[t.kind] or prizeRank[(t.drop or {}).kind] then
        prizes[#prizes + 1] = p
      end
      if prizeRank[t.kind] then
        loose[#loose + 1] = p
      end
      if p ~= r.entry and t.kind == "enemy" and not closedMimic(t) then
        guards[#guards + 1] = p
      end
    end
    if #prizes < 4 then
      return
    end
    if g[r.entry + 1].kind == "enemy" and not closedMimic(g[r.entry + 1]) then
      for _, p in ipairs(guards) do
        local _, front = Map.floorRegion(r.entry, function(n)
          return n ~= p and r.room[n]
        end)
        local inside, outside = false, false
        for _, n in ipairs(prizes) do
          if front[n] then
            outside = true
          else
            inside = true
          end
        end
        if inside and outside then
          return
        end
      end
      if 0 < #guards then
        local source
        for _, p in ipairs(prizes) do
          local t = g[p + 1]
          if has({
            "gem",
            "orbCase",
            "book"
          }, t.kind) and not t.vaultLoot and not t.prisonLoot and not t.guardSupply then
            source = p
            break
          end
        end
        if source then
          local p = guards[1]
          local _, front = Map.floorRegion(r.entry, function(n)
            return n ~= p and r.room[n]
          end)
          local at = front[source] and p or r.entry
          if not g[at + 1].drop and not g[at + 1].guardian then
            g[at + 1].drop, g[source + 1] = g[source + 1], {kind = "empty"}
            return
          end
        end
      end
    end
    if 0 < #loose then
      guardRichRoom(w, f, r, loose, planning)
    end
  end)
end

local ordinaryFields = {
  kind = true,
  type = true,
  hp = true,
  atk = true,
  def = true,
  gold = true,
  first = true,
  gateKey = true,
  noKeyDrop = true,
  deferMasterKey = true,
  drop = true,
  observerSource = true
}

function Campaign.randomizeEncounters(w, visited)
  local s, cfg = w.state, w.data.config
  local pools, settings = w.data.catalog.rules.encounterPools, cfg.distribution.encounters
  s.encounterPoolVersion = cfg.encounterPoolVersion
  local enabled = 0 < (cfg.depth.randomMobPercent or 0)
  for _, row in ipairs(cfg.distribution.floors) do
    if 0 < (row.randomMobPercent or 0) then
      enabled = true
    end
  end
  if not enabled then
    return
  end
  local roll = Map.rng(s.seed ~ 1185444307)
  local counts, slots, byType = {}, {}, {}
  for _, name in ipairs(Data.objectKeys(pools.groups)) do
    local group = pools.groups[name]
    for _, id in ipairs(group) do
      byType[id] = group
    end
  end
  for i, f in ipairs(s.floors) do
    local g, row, seen = f.grid, cfg.campaign[i], {}
    local override = cfg.distribution.floors[i]
    local chance = override.randomMobPercent or cfg.depth.randomMobPercent
    local locked = visited >= f.index or i < settings.startDepth or f.terminalRoom or (s.activeBattle or {}).floor == f.index or 0 <= visited and (f.campLit or f.gateOpen)
    local fixed = {}
    if f.vaultRoom then
      fixed[f.vaultRoom.guard] = true
    end
    if f.owlRoom then
      fixed[f.owlRoom.boss] = true
    end
    if not locked then
      for _, r in ipairs(sideRooms(f)) do
        local sealed = false
        for _, p in ipairs(r.order) do
          local t = g[p + 1]
          if t.kind == "sealedChest" or t.drop and t.drop.kind == "sealedChest" then
            sealed = true
            break
          end
        end
        if sealed then
          for _, p in ipairs(r.order) do
            fixed[p] = true
          end
        end
      end
    end
    local story = pools.fixed[tostring(i)] or {}
    for j, t in ipairs(g) do
      if t.kind == "enemy" and byType[t.type] then
        local p = j - 1
        local group = i <= settings.openingEnd and pools.opening or byType[t.type]
        local weights = override.weights or settings.pools[group == pools.opening and "opening" or group == pools.groups.ordinary and "ordinary" or "elemental"]
        local allowed = not locked and has(group, t.type) and not fixed[p] and not has(story, t.type) and row.routeEnemy ~= t.type and (not t.drop or has({
          "orb",
          "gem",
          "orbCase",
          "potion"
        }, t.drop.kind))
        if allowed then
          for k in pairs(t) do
            if not ordinaryFields[k] then
              allowed = false
              break
            end
          end
          if allowed then
            for k, v in pairs(Gen.enemy(cfg, f.index, t.type)) do
              if t[k] ~= v then
                allowed = false
                break
              end
            end
          end
        end
        if allowed and chance > roll() * 100 then
          slots[#slots + 1] = {
            f = f,
            p = p,
            t = t,
            group = group,
            weights = weights,
            story = story,
            seen = seen
          }
        else
          seen[t.type] = true
          counts[t.type] = (counts[t.type] or 0) + 1
        end
      end
    end
  end
  shuffle(slots, roll)
  for _, slot in ipairs(slots) do
    local f, t, weights, group = slot.f, slot.t, slot.weights, slot.group
    local view = onFloor(w, f)
    local candidates, total = {}, 0
    for _, id in ipairs(Data.objectKeys(weights)) do
      if 0 < weights[id] and not has(slot.story, id) and not cfg.monsters[id].bossMoves and view:enemyFits(slot.p, id, slot.p) then
        candidates[#candidates + 1] = id
        total = total + weights[id]
      end
    end
    local weighted = settings.mode == "weighted" or cfg.distribution.floors[f.index + 1].weights
    for _, id in ipairs(group) do
      if weights[id] ~= weights[group[1]] then
        weighted = true
      end
    end
    local pick = t.type
    if weighted then
      if 0 < total then
        local remaining = roll() * total
        for _, id in ipairs(candidates) do
          remaining = remaining - weights[id]
          if remaining < 0 then
            pick = id
            break
          end
        end
      end
    else
      local best = math.huge
      for _, id in ipairs(candidates) do
        local score = (counts[id] or 0) + roll() * settings.variation + (slot.seen[id] and settings.repeatPenalty or 0)
        if best > score then
          pick, best = id, score
        end
      end
    end
    if pick ~= t.type then
      for k, v in pairs(Gen.enemy(cfg, f.index, pick)) do
        t[k] = v
      end
    end
    slot.seen[pick] = true
    counts[pick] = (counts[pick] or 0) + 1
  end
end

function Campaign.stockChestAmbushes(data, seed, floors)
  local cfg = data.config
  local random = Map.rng(seed ~ 1955767745)
  local bands = {}
  for i = 1, 4 do
    bands[i] = {
      total = 0,
      fixed = 0,
      ordinary = {},
      protected = {},
      quota = 0
    }
  end
  for _, f in ipairs(floors) do
    if f.index ~= 0 and f.terminalRoom ~= "mary" then
      local band = bands[math.min(3, f.index // 6) + 1]
      local ordinary = {}
      for _, cell in ipairs(f.grid) do
        local t = cell
        while t do
          if t.kind == "enemy" and t.type == "mimic" and not t.revealed and not t.drop and not t.maxHp and not t.firstSpent then
            band.total, band.fixed = band.total + 1, band.fixed + 1
          elseif cfg.loot.chests[t.kind] and not t.ambushCleared and not t.rabbitKey then
            band.total = band.total + 1
            if t.mimicGear or t.ambushDrop then
              band.fixed = band.fixed + 1
            else
              t.mimicAmbush = nil
              local pool = (t.vaultLoot or t.prisonLoot or t.reward) and band.protected or ordinary
              pool[#pool + 1] = t
            end
          end
          t = t.drop
        end
      end
      for _, t in ipairs(shuffle(ordinary, random)) do
        band.ordinary[#band.ordinary + 1] = t
      end
    end
  end
  local total, planned, carry = 0, 0, random()
  local depth = cfg.depth
  for i, band in ipairs(bands) do
    local rate = (depth.mimicChestStartPercent * (4 - i) + depth.mimicChestPercent * (i - 1)) / 3
    local expected = band.total * rate / 100 + carry
    local quota = math.floor(expected)
    carry = expected - quota
    band.quota = math.max(band.fixed, quota)
    total, planned = total + band.total, planned + band.quota
  end
  local deficit = math.max(0, math.ceil(total * math.min(cfg.distribution.encounters.mimicMinimum, depth.mimicChestStartPercent, depth.mimicChestPercent) / 100) - planned)
  for i = 4, 1, -1 do
    if deficit <= 0 then
      break
    end
    local band = bands[i]
    local add = math.min(deficit, band.total - band.quota)
    band.quota, deficit = band.quota + add, deficit - add
  end
  for _, band in ipairs(bands) do
    local need = band.quota - band.fixed
    for _, pool in ipairs({
      band.ordinary,
      band.protected
    }) do
      local count = math.min(need, #pool)
      for i = 0, count - 1 do
        local first, last = math.floor(i * #pool / count), math.floor((i + 1) * #pool / count)
        pool[first + math.floor(random() * (last - first)) + 1].mimicAmbush = true
      end
      need = need - count
      if need == 0 then
        break
      end
    end
  end
end

function Campaign.prepareEncounterEntry(w)
  local s, cfg = w.state, w.data.config
  local first = s.floors[1]
  s.stairLayoutVersion = 1
  s.pos = Fixtures.stairLanding(w, first, first.start)
  Campaign.prepareFloorBlood(w)
  if Campaign.prepareRabbitKey(w) == false then
    return false
  end
  Campaign.stockChestAmbushes(w.data, s.seed, s.floors)
  s.chestAmbushVersion = 2
  for _, t in ipairs(first.grid) do
    if t.mimicGear then
      if Map.rng(s.seed ~ 40399521)() * 100 >= cfg.distribution.encounters.openingMimicChance then
        t.mimicGear = nil
      end
      break
    end
  end
  local shared, fragments = {}, Stock.fragmentFloors(w)
  for _, d in ipairs(cfg.vitality.altar.floors) do
    if has(fragments, d) then
      shared[#shared + 1] = d
      Stock.populateAltar(w, s.floors[d], true)
    end
  end
  for _, d in ipairs(shared) do
    local present = false
    for _, t in ipairs(s.floors[d].grid) do
      if t.kind == "altar" then
        present = true
        break
      end
    end
    if not present then
      return false
    end
  end
  local entry = first.route[3] + 8
  for i = 1, math.min(6, #first.route) do
    if first.grid[first.route[i] + 1].kind == "orb" then
      return false
    end
  end
  if first.grid[entry + 1].kind ~= "wall" then
    return false
  end
  for _, p in ipairs(Lesson.neighbors(entry)) do
    if p ~= first.start and p ~= first.route[3] and first.grid[p + 1].kind ~= "wall" then
      return false
    end
  end
  first.grid[entry + 1] = {kind = "empty", openingWall = true}
  first.encounterEntry = entry
  return true
end

function Campaign.prepareCandidate(data, seed, tier, attempt)
  local run, err = Campaign.beginCandidate(data, seed, tier, attempt)
  if not run then
    return nil, err
  end
  local w = assert(World.restore(data, run))
  if data.yieldBuild then
    data.yieldBuild()
  end
  Stock.populateMagic(w)
  if data.yieldBuild then
    data.yieldBuild()
  end
  Stock.populateTreasure(w)
  Stock.populateVitality(w)
  if data.yieldBuild then
    data.yieldBuild()
  end
  Sites.prepareCandidate(w)
  if data.yieldBuild then
    data.yieldBuild()
  end
  for _, f in ipairs(run.floors) do
    Stock.limitBooks(w, f)
  end
  Campaign.balanceRouteSouls(w)
  if not Campaign.distributePrisonRewards(w, true) then
    return nil, "prisonRewards"
  end
  if data.yieldBuild then
    data.yieldBuild()
  end
  if not Campaign.stockSoulGuards(w, false) then
    return nil, "soulGuards"
  end
  if data.yieldBuild then
    data.yieldBuild()
  end
  for _, f in ipairs(run.floors) do
    if not Campaign.placeClearNpcs(w, f, true) then
      return nil, "npcSeat"
    end
  end
  if not Campaign.arrangeOpening(w, false) then
    return nil, "openingLesson"
  end
  if not Campaign.reserveOrbSeats(w) then
    return nil, "orbSeats"
  end
  for _, f in ipairs(run.floors) do
    if data.yieldBuild then
      data.yieldBuild()
    end
    if not Gen.finishLeverLayout(data, f, nil, nil, true) then
      return nil, "leverLayout"
    end
    if not Campaign.prepareRouteLocks(w, f, nil, nil, true) then
      return nil, "routeLocks"
    end
    if not Campaign.placeGuardSupply(w, f, true) then
      return nil, "guardSupply"
    end
  end
  for _, f in ipairs(run.floors) do
    if not Campaign.guardRichRooms(w, f, false, nil, true) then
      return nil, "richRoom"
    end
  end
  run.richRoomGuardVersion = 1
  local first = run.floors[1]
  if first.grid[first.openingLessonRoute.orb + 1].kind ~= "orb" then
    return nil, "openingOrb"
  end
  for _, f in ipairs(run.floors) do
    if data.yieldBuild then
      data.yieldBuild()
    end
    local view = onFloor(w, f)
    for i, t in ipairs(f.grid) do
      if Lesson.standing(w, t.kind) and not Lesson.npcRoomSeat(view, i - 1) then
        return nil, "npcClearance"
      end
    end
    if f.index < #run.floors - 1 then
      local doll
      for i, t in ipairs(f.grid) do
        local p = i - 1
        if t.kind == "enemy" then
          if not view:enemyFits(p, t.type, p) then
            return nil, "enemyClearance"
          end
          if t.type == "ripperJack" and t.guardian then
            local above = f.grid[i - 8]
            if not above or above.landing or above.openGate or above.prisonGate or above.kind ~= "wall" and above.kind ~= "empty" then
              return nil, "guardianClearance"
            end
          end
        elseif view.floorLoot[t.kind] then
          local owner = view:covering(p)
          if owner then
            local id = f.grid[owner + 1].type
            if id == "oniWarrior" or id == "oldKing" then
              return nil, "lootClearance"
            end
            for _, pt in ipairs(view.shapes[id]) do
              if pt[1] == p % 8 - owner % 8 and pt[2] == p // 8 - owner // 8 and pt[4] then
                return nil, "lootClearance"
              end
            end
          end
        end
        if t.kind == "doll" and not doll then
          doll = p
        end
      end
      local stranded, reached = Sites.stranded(view, f)
      if not reached[f.route[#f.route - 1]] or 0 < #stranded then
        return nil, "unreachableSite"
      end
      if doll and not Sites.dollKickPlan(view, f, doll, 1, 0, doll) then
        return nil, "dollLanding"
      end
    end
  end
  return w
end

return Campaign
