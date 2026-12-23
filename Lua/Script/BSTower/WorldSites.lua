local Map = require("BSTower/Map")
local Gen = require("BSTower/WorldGeneration")
local Lesson = require("BSTower/WorldLesson")
local Fix = require("BSTower/WorldFixtures")
local Stock = require("BSTower/WorldStock")
local Data = require("BSTower/Data")
local Sites = {}

local function has(list, k)
  for _, v in ipairs(list or {}) do
    if k == v then
      return true
    end
  end
  return false
end

local function fixed(w, k)
  return k == "merchant" or k == "livia" or k == "mabelRest" or k == "altar" or k == "lever" or w.extraNpc[k]
end

local function view(w, f)
  return setmetatable({
    floor = function()
      return f
    end
  }, {__index = w})
end

local function neighbors(f, p)
  local r = {}
  for _, n in ipairs(Lesson.neighbors(p)) do
    if f.grid[n + 1].kind ~= "wall" then
      r[#r + 1] = n
    end
  end
  return r
end

local function floorEnd(f, p)
  return p == f.exit or f.grid[p + 1].kind == "up" or f.grid[p + 1].kind == "down" and f.index ~= 0
end

local function distance(a, b)
  return math.abs(a % 8 - b % 8) + math.abs(a // 8 - b // 8)
end

local function connectedDoorSides(f, p)
  local first
  for _, n in ipairs(neighbors(f, p)) do
    if f.grid[n + 1].kind ~= "door" then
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

local function nook(w, f, p, beyond, accept, fromLanding)
  local walls, seen = {}, {}
  local _, region = Map.floorRegion(p, function(n)
    local t = f.grid[n + 1]
    if Lesson.reserved(w, n) or fromLanding and (n == f.start or n == f.exit or t.kind == "doll") then
      return false
    end
    if t.kind == "wall" then
      if not seen[n] then
        walls[#walls + 1] = n
        seen[n] = true
      end
      return false
    end
    return not fixed(w, t.kind) and (beyond or not has({
      "enemy",
      "door",
      "sealedChest"
    }, t.kind))
  end)
  for _, n in ipairs(walls) do
    local own = true
    for _, q in ipairs(neighbors(f, n)) do
      if not region[q] then
        own = false
        break
      end
    end
    if own and accept(n) and (not beyond or connectedDoorSides(f, n)) then
      return n
    end
  end
  for _, n in ipairs(walls) do
    if accept(n) and connectedDoorSides(f, n) then
      return n
    end
  end
end

local function floorSites(w, f)
  if f.terminalRoom then
    return
  end
  local g = f.grid
  local initial = {
    table.unpack(g)
  }
  for i, t in ipairs(initial) do
    local p = i - 1
    if not t.fifthVisit and not t.eighthGuest and not t.twelfthGuest and not t.thirteenthGuest and not t.twentySecondGuest and fixed(w, t.kind) and t.kind ~= "whiteCrow" and (not f.library or t.kind ~= "polarBear") and (f.index ~= 0 or t.kind ~= "livia" or not has(Lesson.neighbors(f.exit), p)) and (1 < #neighbors(f, p) or w.state.floor == f.index and w.state.pos == p) then
      local function accept(n)
        return not Lesson.standing(w, t.kind) or Lesson.npcRoomSeat(w, n) and Lesson.fitsOthers(w, n)
      end
      
      local dest = nook(w, f, p, false, accept)
      if not dest and t.kind == "mabelRest" and has(f.route, p) then
        for _, n in ipairs(Lesson.neighbors(p)) do
          if g[n + 1].kind == "enemy" and not Lesson.reserved(w, n) then
            dest = nook(w, f, n, false, accept)
            break
          end
        end
        dest = dest or nook(w, f, p, true, accept)
      end
      if dest then
        g[i], g[dest + 1] = {kind = "empty"}, t
      end
    end
  end
end

local function scheduledResidents(w, f)
  if f.terminalRoom == "mary" or f.terminalRoom == "parlor" then
    return
  end
  local rules, depth = w.data.catalog.rules, f.index + 1
  for _, kind in ipairs(rules.extraNpcIds) do
    local npc = w.data.config.loot[kind]
    if kind ~= "whiteCrow" and npc and has(npc.floors, depth) and not (rules.npcFloorEvents[kind] or {})[tostring(depth)] then
      local present = false
      for _, t in ipairs(f.grid) do
        if t.kind == kind then
          present = true
          break
        end
      end
      if not present then
        local function accepts(p)
          return Lesson.npcRoomSeat(w, p) and Lesson.fitsOthers(w, p)
        end
        
        local p = nook(w, f, f.route[2], false, accepts, true) or nook(w, f, f.route[2], true, accepts, true)
        if p then
          f.grid[p + 1] = {kind = kind, carvedNook = true}
        else
          Stock.place(w, {kind = kind}, w.state.floor == f.index and w.state.pos or -1)
        end
      end
    end
  end
end

local function prepareCamp(w, f)
  local planned = has(w.data.config.depth.campFloors, f.index + 1)
  if f.index == 0 then
    f.campLit = planned or nil
    return
  end
  local present = w:campPosition()
  if not planned then
    f.campLit = nil
    if 0 <= present then
      f.grid[present + 1] = {
        kind = f.grid[present + 1].carved and "wall" or "empty"
      }
    end
    return
  end
  if 0 <= present then
    return
  end
  local g = f.grid
  local keep = {
    [f.start] = true,
    [f.exit] = true,
    [f.route[2]] = true,
    [f.route[#f.route - 1]] = true
  }
  if f.bellSite then
    keep[f.bellSite] = true
  end
  for i = 2, #f.route - 1 do
    local p = f.route[i]
    local t = g[p + 1]
    if has({
      "empty",
      "gem",
      "key",
      "potion",
      "book",
      "orb",
      "orbCase",
      "soulFragment"
    }, t.kind) and not t.approaches then
      local floor, wall
      for _, n in ipairs(Lesson.neighbors(p)) do
        local cell = g[n + 1]
        if not keep[n] and not Lesson.reserved(w, n) and not cell.landing and not cell.approaches and not cell.prisonGate then
          if not floor and Lesson.plain(cell) then
            floor = n
          end
          if not wall and cell.kind == "wall" and connectedDoorSides(f, n) then
            wall = n
          end
        end
      end
      local road = not keep[p] and not Lesson.reserved(w, p) and Lesson.plain(t) and p
      local dest = floor or road or wall
      if dest then
        g[dest + 1] = g[dest + 1].kind == "wall" and {kind = "campfire", carved = true} or {kind = "campfire"}
        return
      end
    end
  end
  local order = Fix.floorAccess(w, true)
  for _, n in ipairs(order) do
    if not keep[n] and not Lesson.reserved(w, n) and Lesson.plain(g[n + 1]) then
      g[n + 1] = {kind = "campfire"}
      return
    end
  end
end

function Sites.stranded(w, f)
  local _, reach = Fix.floorAccess(w)
  local outside, stranded = nil, {}
  for i, t in ipairs(f.grid) do
    local p = i - 1
    if t.kind == "doll" then
      if not outside then
        local _
        _, outside = Fix.floorAccess(w, true)
      end
      if not t.dropped and (not outside[p] or Lesson.reserved(w, p) or t.landing and not t.kicked) then
        stranded[#stranded + 1] = p
      end
    elseif t.kind ~= "wall" and t.kind ~= "empty" then
      local accessible = reach[p]
      if floorEnd(f, p) or Lesson.standing(w, t.kind) then
        accessible = false
        for _, n in ipairs(Lesson.neighbors(p)) do
          if reach[n] then
            accessible = true
            break
          end
        end
      end
      if not accessible then
        stranded[#stranded + 1] = p
      end
    end
  end
  return stranded, reach
end

local function repairStranded(w, f)
  local s, g = w.state, f.grid
  local stranded, reached = Sites.stranded(w, f)
  for _, p in ipairs(stranded) do
    local t = g[p + 1]
    local doll = t.kind == "doll"
    if not floorEnd(f, p) and t.kind ~= "door" and t.kind ~= "enemy" and (doll or not Lesson.reserved(w, p)) then
      local _, side
      if doll then
        _, side = Fix.floorAccess(w, true)
      else
        _, side = Map.floorRegion(p, function(n)
          local k = g[n + 1].kind
          return k ~= "wall" and (floorEnd(f, n) or k ~= "door" and k ~= "enemy" and w:anchor(n) == n)
        end)
      end
      local leaf = #neighbors(f, p) == 1 and not has(f.route, p)
      g[p + 1] = t.landing and {kind = "empty", landing = true} or {
        kind = not doll and leaf and "wall" or "empty"
      }
      
      local function clear(n)
        return reached[n] and side[n] and w:anchor(n) == n and g[n + 1].kind ~= "door" and g[n + 1].kind ~= "enemy"
      end
      
      local best, rank, dist = nil, math.huge, math.huge
      for i, cell in ipairs(g) do
        local n = i - 1
        if n ~= p and n ~= f.start and n ~= f.exit and (s.floor ~= f.index or n ~= s.pos) and not Lesson.reserved(w, n) and next(cell, next(cell)) == nil and w:anchor(n) == n and (cell.kind == "empty" or cell.kind == "wall") then
          local near = neighbors(f, n)
          local alcove = #near == 1 and clear(near[1]) and not has(f.route, n)
          local fits = (not Lesson.standing(w, t.kind) or alcove) and (cell.kind ~= "empty" or reached[n] and side[n])
          if fits and cell.kind == "wall" and not alcove then
            local mouth
            for _, q in ipairs(near) do
              if clear(q) then
                mouth = q
                break
              end
            end
            fits = 2 <= #near and mouth
            if fits then
              local _, connected = Map.floorRegion(mouth, clear)
              for _, k in ipairs(near) do
                if not connected[k] then
                  local faces = false
                  if doll and side[k] and g[k + 1].kind == "enemy" then
                    for _, v in ipairs(Lesson.neighbors(k)) do
                      if connected[v] then
                        faces = true
                        break
                      end
                    end
                  end
                  if not faces then
                    fits = false
                    break
                  end
                end
              end
            end
          end
          if fits then
            local r = alcove and 0 or cell.kind == "empty" and 1 or 2
            local d = distance(n, p)
            if rank > r or r == rank and dist > d then
              best, rank, dist = n, r, d
            end
          end
        end
      end
      if not best then
        g[p + 1] = t
      else
        do
          local carved = g[best + 1].kind == "wall"
          if t.kind == "campfire" then
            t.carved = carved or nil
          end
          if doll then
            t.landing = nil
          end
          if doll or Lesson.standing(w, t.kind) then
            t.carvedNook = carved or nil
          end
          g[best + 1] = t
          if Lesson.standing(w, t.kind) then
            reached[best] = nil
          else
            reached[best] = true
          end
          if not doll and s.floor == f.index and s.pos == p then
            s.pos = best
          end
        end
      end
    end
  end
end

local function farewell(w, f)
  local g = f.grid
  local p = 37
  
  local function empty(n)
    local t = g[n + 1]
    return t.kind == "empty" and not t.visit and not t.decoration and not t.landing and w:anchor(n) == n
  end
  
  local t = g[p + 1]
  if (w.floorLoot[t.kind] or t.kind == "sanctumClot") and w:anchor(p) == p then
    for _, q in ipairs(Lesson.neighbors(p)) do
      if empty(q) and q ~= w.state.pos and q ~= f.eyeSeat and not has(f.route, q) then
        g[p + 1], g[q + 1] = g[q + 1], t
        break
      end
    end
  end
  local seat, dist = p, math.huge
  for n = 0, 63 do
    if empty(n) and dist > distance(n, p) then
      seat, dist = n, distance(n, p)
    end
  end
  f.farewellSeat = seat
end

local function step(p, x, y)
  local col, row = p % 8 + x, p // 8 + y
  if 0 <= col and col < 8 and 0 <= row and row < 8 then
    return row * 8 + col
  end
end

function Sites.dollDropSpot(w)
  local s, f = w.state, w:floor()
  if s.dead or s.activeBattle or s.rush or s.floor == #s.floors - 1 then
    return nil, "dollDropUnavailable"
  end
  
  local function free(n)
    local t = f.grid[n + 1]
    return t.kind == "empty" and w:anchor(n) == n and not Lesson.reserved(w, n) and not t.approaches and not t.openGate and not t.prisonGate
  end
  
  local facing = s.facing or {0, -1}
  local front = s.pos + facing[1] + 8 * facing[2]
  local fallback
  for _, n in ipairs(Lesson.neighbors(s.pos)) do
    if free(n) then
      if n == front then
        return n
      end
      fallback = fallback or n
    end
  end
  if fallback then
    return fallback
  end
  if free(s.pos) then
    return s.pos
  end
  return nil, "dollNoLanding"
end

function Sites.dollKickPlan(w, f, p, dx, dy, occupied)
  local function sign(x)
    return x < 0 and -1 or 0 < x and 1 or 0
  end
  
  dx = sign(dx)
  dy = dx ~= 0 and 0 or dy ~= 0 and sign(dy) or 1
  local g = f.grid
  local _, outside
  if g[p + 1].dropped then
    _, outside = Map.floorRegion(p, function(n)
      return g[n + 1].kind ~= "wall" and not Lesson.standing(w, g[n + 1].kind)
    end)
  else
    _, outside = Fix.floorAccess(w, true)
  end
  local directions = {
    {dx, dy},
    {
      -dx,
      -dy
    },
    {
      dy,
      -dx
    },
    {
      -dy,
      dx
    }
  }
  
  local function clear(n)
    return n and outside[n] and not w:covering(n, true) and not has({
      "enemy",
      "door",
      "down",
      "up"
    }, g[n + 1].kind)
  end
  
  local function free(n)
    local t = g[n + 1]
    return clear(n) and n ~= occupied and t.kind == "empty" and not Lesson.reserved(w, n) and not t.approaches and not t.openGate and not t.prisonGate
  end
  
  local bounced = not clear(step(p, dx, dy))
  
  local function lane(x, y)
    local cells = {p}
    local last = 1
    for i = 1, 4 do
      local n = step(cells[#cells], x, y)
      if not clear(n) then
        break
      end
      cells[#cells + 1] = n
      if free(n) then
        last = #cells
      end
    end
    for i = #cells, last + 1, -1 do
      cells[i] = nil
    end
    return cells
  end
  
  local direct = lane(dx, dy)
  if bounced then
    for i = 2, #directions do
      local d = directions[i]
      local alt = lane(d[1], d[2])
      if #alt > #direct then
        direct = alt
      end
    end
  end
  local queue, parent = {p}, {
    [p] = -1
  }
  for i = 2, #direct do
    parent[direct[i]] = direct[i - 1]
  end
  local dest = 1 < #direct and direct[#direct]
  local head = 1
  while not dest and head <= #queue do
    local at = queue[head]
    for _, d in ipairs(directions) do
      local n = step(at, d[1], d[2])
      if clear(n) and not parent[n] then
        parent[n] = at
        if free(n) then
          dest = n
          break
        end
        queue[#queue + 1] = n
      end
    end
    head = head + 1
  end
  if not dest then
    return
  end
  local route = {}
  local n = dest
  while n ~= -1 do
    table.insert(route, 1, n)
    n = parent[n]
  end
  local last = route[#route - 1]
  return {
    route = route,
    dx = dx,
    dy = dy,
    bounceStart = bounced,
    bounceEnd = not clear(step(dest, dest % 8 - last % 8, dest // 8 - last // 8))
  }
end

local function dollLanding(w, f)
  local g = f.grid
  local p
  for i, t in ipairs(g) do
    if t.kind == "doll" and not t.kicked then
      p = i - 1
      break
    end
  end
  if not p or Sites.dollKickPlan(w, f, p, 1, 0, p) then
    return
  end
  local order, outside = Fix.floorAccess(w, true)
  
  local function free(n)
    local t = g[n + 1]
    return outside[n] and t.kind == "empty" and not t.openGate and not t.prisonGate and not Lesson.reserved(w, n) and not w:covering(n, true)
  end
  
  for _, at in ipairs(order) do
    if free(at) then
      for _, n in ipairs(Lesson.neighbors(at)) do
        if (w.state.floor ~= f.index or n ~= w.state.pos) and not Lesson.reserved(w, n) and not g[n + 1].landing then
          local alcove = g[n + 1].kind == "wall"
          if alcove then
            for _, q in ipairs(Lesson.neighbors(n)) do
              if q ~= at and g[q + 1].kind ~= "wall" then
                alcove = false
                break
              end
            end
          end
          if alcove or free(n) then
            local item = {}
            for k, v in pairs(g[p + 1]) do
              item[k] = v
            end
            item.carvedNook = alcove
            g[n + 1], g[p + 1] = item, {kind = "empty"}
            return
          end
        end
      end
    end
  end
end

local function allows(w, f, p, owner)
  local id = f.grid[owner + 1].type
  if id == "oldKing" or id == "oniWarrior" then
    return false
  end
  for _, pt in ipairs(w.shapes[id] or {}) do
    if pt[1] == p % 8 - owner % 8 and pt[2] == p // 8 - owner // 8 then
      return not pt[4]
    end
  end
  return true
end

local function relocateConflicts(w, f)
  local s, g = w.state, f.grid
  local guard = (f.vaultRoom or {}).guard
  if guard and g[guard + 1].type == "kaiser" and not f.dragonWingStocked then
    local from, count, under = nil, 0, false
    local avoid = s.floor == f.index and s.pos or -1
    for i, t in ipairs(g) do
      if t.vaultLoot and has({
        "woodChest",
        "goldChest",
        "sealedChest"
      }, t.kind) then
        count = count + 1
        if w:covering(i - 1) == guard then
          under = true
        end
        if not from and i - 1 ~= avoid then
          from = i - 1
        end
      end
    end
    if 1 < count and not under and from then
      for _, pt in ipairs(w.shapes.kaiser or {}) do
        local n = step(guard, pt[1], pt[2])
        if n and not pt[4] and Stock.freeSeat(w, n, "woodChest", avoid) then
          g[n + 1], g[from + 1] = g[from + 1], g[n + 1]
          break
        end
      end
    end
    f.dragonWingStocked = true
  end
  for i, t in ipairs(g) do
    local p = i - 1
    local protected = t.kind == "enemy" and (p == guard or p == (f.owlRoom or {}).boss or p == f.eyeSeat or p == f.exit)
    if not protected then
      do
        local owner = w:covering(p)
        local body = w.shapes[t.type] or {}
        if t.kind == "enemy" and 1 < #body and not owner then
          for _, pt in ipairs(body) do
            local q = step(p, pt[1], pt[2])
            if q then
              owner = q ~= p and g[q + 1].kind == "enemy" and q or w:covering(q, false, p)
            end
            if owner then
              break
            end
          end
        end
        if owner and (t.kind == "enemy" or w.floorLoot[t.kind] and (not allows(w, f, p, owner) or g[owner + 1].type == "oldKing" and has(f.route, p))) then
          local order, room = Map.floorRegion(p, function(n)
            return not has({
              "wall",
              "door",
              "up",
              "down"
            }, g[n + 1].kind)
          end)
          local access = Fix.floorAccess(w)
          
          local function choose(check)
            for _, pool in ipairs({order, access}) do
              for _, n in ipairs(pool) do
                if check(n) then
                  return n
                end
              end
            end
          end
          
          local dest = choose(function(n)
            local dst = g[n + 1]
            return (n ~= s.pos or s.floor ~= f.index) and not dst.landing and not dst.approaches and not dst.openGate and not dst.prisonGate and n ~= f.start and n ~= f.exit and not w:covering(n) and dst.kind == "empty" and (t.kind ~= "enemy" or w:enemyFits(n, t.type, p))
          end)
          if not dest and t.kind == "enemy" and #body <= 1 and allows(w, f, p, owner) then
            dest = choose(function(n)
              return w.floorLoot[g[n + 1].kind] and not g[n + 1].landing and not w:covering(n) and (s.floor ~= f.index or s.pos ~= n)
            end)
          end
          if not dest then
            for _, at in ipairs(order) do
              for _, n in ipairs(Lesson.neighbors(at)) do
                if g[n + 1].kind == "wall" and not w:covering(n) and not Lesson.reserved(w, n) and connectedDoorSides(f, n) and (t.kind ~= "enemy" or w:enemyFits(n, t.type, p)) then
                  local safe = true
                  for _, k in ipairs(neighbors(f, n)) do
                    if not room[k] then
                      safe = false
                      break
                    end
                  end
                  if safe then
                    dest = n
                    g[n + 1] = {kind = "empty"}
                    break
                  end
                end
              end
              if dest then
                break
              end
            end
          end
          if dest then
            g[i], g[dest + 1] = g[dest + 1], t
            if t.landing then
              t.landing = nil
              g[i].landing = true
            end
          end
        end
      end
    end
  end
end

function Sites.prepareOpeningKeys(w)
  local s, cfg = w.state, w.data.config
  if s.openingKeysVersion then
    return
  end
  if math.max(s.floor, s.deepest or 0) < 6 then
    s.keys.gold = s.keys.gold + cfg.depth.startingCopperKeys
  end
  local third = s.floors[3]
  local id = cfg.campaign[3].routeEnemy or "skeleton"
  if cfg.depth.thirdGuardMasterKey then
    for _, p in ipairs(third.route) do
      local t = third.grid[p + 1]
      if t.kind == "enemy" and t.type == id and not t.guardian and not t.gateKey then
        t.gateKey = "blue"
        break
      end
    end
  end
  local sixth = s.floors[6]
  for i, t in ipairs(sixth.grid) do
    if t.kind == "door" and t.color == "blue" and not t.prisonGate and not has(sixth.route, i - 1) then
      t.color = "blood"
    end
  end
  s.openingKeysVersion = 1
end

function Sites.bellGuard(w, revisit)
  local s = w.state
  local f = s.floors[4]
  if not (not w.data.config.guardLootVersion and f) or has(s.gearBag, "bellThorn") then
    return
  end
  w = view(w, f)
  if f.bellSite == nil then
    for i, t in ipairs(f.grid) do
      if t.type == "knight" and not t.guardian then
        f.bellSite = i - 1
        t.bellGuard = true
        return
      end
    end
    local t = Gen.enemy(w.data.config, 3, "knight")
    t.gold, t.bellGuard, t.rematch = 0, true, true
    Stock.place(w, t, s.floor == 3 and s.pos or -1)
    f.bellSite = -1
    for i, v in ipairs(f.grid) do
      if v == t then
        f.bellSite = i - 1
        break
      end
    end
  elseif revisit and s.floor == 3 and f.grid[f.bellSite + 1] and f.grid[f.bellSite + 1].kind == "empty" then
    local t = Gen.enemy(w.data.config, 3, "knight")
    t.gold, t.bellGuard, t.rematch = 0, true, true
    f.grid[f.bellSite + 1] = t
  end
end

Sites.floorSites = floorSites
Sites.prepareCamp = prepareCamp
Sites.repairStranded = repairStranded
Sites.farewell = farewell

function Sites.prepareCandidate(w)
  local s, cfg = w.state, w.data.config
  assert(s.vitalityVersion == 1 and not s.depthVersion and s.floor == 0 and s.steps == 0, "Expected a stocked new campaign")
  s.deepest, s.depthVersion, s.finalSanctumVersion = 0, 1, 1
  local ash, last = s.floors[#s.floors - 1], s.floors[#s.floors]
  farewell(view(w, last), last)
  ash.groundBlood, ash.leverBranch = Data.decode("[]"), nil
  Sites.prepareOpeningKeys(w)
  s.yellowSoulsCollected = 0
  Sites.bellGuard(w)
  s.vaultRoomLayout = true
  for _, f in ipairs(s.floors) do
    floorSites(view(w, f), f)
  end
  s.siteLayoutVersion = 1
  for _, f in ipairs(s.floors) do
    scheduledResidents(view(w, f), f)
  end
  s.dollShieldVersion = 1
  for _, f in ipairs(s.floors) do
    prepareCamp(view(w, f), f)
  end
  local opening = s.floors[1]
  for _, t in ipairs(opening.grid) do
    if t.kind == "enemy" and t.type == "slime" then
      local fish = Gen.enemy(cfg, 0, "deepOne")
      local max = t.maxHp or Gen.enemy(cfg, 0, "slime").hp
      t.type, t.atk, t.def = "deepOne", fish.atk, fish.def
      t.hp = math.min(fish.hp, math.ceil(t.hp * fish.hp / math.max(1, max)))
      if t.maxHp then
        t.maxHp = fish.hp
      end
    end
  end
  s.openingFishVersion = 1
  for _, f in ipairs(s.floors) do
    if f.index < #s.floors - 1 then
      local vw = view(w, f)
      repairStranded(vw, f)
      dollLanding(vw, f)
    end
  end
  for _, f in ipairs(s.floors) do
    local vw = view(w, f)
    for _, t in ipairs(f.grid) do
      if t.kind == "enemy" and 1 < #(w.shapes[t.type] or {}) then
        relocateConflicts(vw, f)
        break
      end
    end
    if f.terminalRoom == "mary" then
      f.gateOpen = f.grid[f.marySeat + 1].kind ~= "enemy"
    elseif f.terminalRoom == "blood" then
      f.gateOpen = f.grid[f.eyeSeat + 1].kind ~= "enemy"
    end
  end
  return s
end

function Sites.seatCrow(w)
  local s, profile = w.state, w.data.config.loot.whiteCrow
  if not profile then
    return true
  end
  local blocked = {
    wall = true,
    up = true,
    down = true,
    lever = true,
    sealedChest = true,
    door = true,
    altar = true,
    spring = true,
    doll = true,
    ironMaiden = true
  }
  for _, depth in ipairs(profile.floors) do
    local f = s.floors[depth]
    if f then
      local g, reserved, found = f.grid, {}, false
      for i, t in ipairs(g) do
        if t.mentorSeat and (not s.firstOrbLesson or s.firstOrbLesson.stage ~= "taught") then
          reserved[t.mentorSeat] = true
        end
        if i <= 8 and t.kind == "whiteCrow" then
          found = true
        end
      end
      if not found then
        do
          local vw = view(w, f)
          
          local function usable(p)
            local t = g[p + 1]
            return not blocked[t.kind] and not t.visit and not Lesson.standing(vw, t.kind) and vw:anchor(p) == p
          end
          
          local seat, best = nil, -1
          for p = 0, 7 do
            local t = g[p + 1]
            if t.kind == "wall" and not t.decoration and not t.visit and not t.rail and not t.surface and not reserved[p] and (s.floor ~= f.index or s.pos ~= p) then
              local solo, free, quiet, ok, ordinary = true, false, false, false, false
              for _, n in ipairs(Lesson.neighbors(p)) do
                local k = g[n + 1].kind
                if k == "wall" then
                  solo = false
                end
                if usable(n) then
                  ok = true
                  free = free or k == "empty"
                  quiet = quiet or k ~= "enemy"
                  ordinary = ordinary or k ~= "campfire"
                end
              end
              local score = (ordinary and 32 or 0) + (solo and 16 or 0) + (usable(p + 8) and 8 or 0) + (free and 4 or 0) + (quiet and 2 or 0)
              if ok and best < score then
                seat, best = p, score
              end
            end
          end
          if not seat then
            return false
          end
          g[seat + 1] = {kind = "whiteCrow"}
        end
      end
    end
  end
  return true
end

return Sites
