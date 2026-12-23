local J = require("BSTower/WorldValues")
return function(H)
  local F = {}
  
  function F.isClosedMimic(tile)
    return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.get(tile, "kind") == "enemy", function()
      return tile.type == "mimic"
    end), function()
      return not J.test(tile.revealed)
    end), function()
      return not J.test(tile.drop)
    end), function()
      return not J.test(tile.maxHp)
    end), function()
      return not J.test(tile.firstSpent)
    end)
  end
  
  function F.stockEntranceKey(f)
    local g = f.grid
    local start = J.get(f.route, 1)
    local front = H.floorRegion(start, function(p, from)
      local t = J.get(g, p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(H.floorEnd(f, p)), function()
        return p ~= f.start
      end), function()
        return not J.test(J.method_has(H.standingActors, t.kind))
      end), function()
        return not J.test(J.method_includes(J.array({
          "wall",
          "door",
          "enemy"
        }), t.kind))
      end), function()
        return not J.test(t.mimicGear)
      end), function()
        return not J.test(t.mimicAmbush)
      end), function()
        return not J.test(t.prisonLoot)
      end), function()
        return not J.test(t.vaultLoot)
      end), function()
        return H.actorAnchor(g, p) == p
      end), function()
        return J.orElse(not J.test(t.approaches), function()
          return J.method_includes(t.approaches, from)
        end)
      end), function()
        return J.orElse(not J.test(J.get(g, from).approaches), function()
          return J.method_includes(J.get(g, from).approaches, p)
        end)
      end)
    end)
    for _, _t57 in J.iter(front) do
      local p = _t57
      for _, _t59 in J.iter(H.neighbors(p)) do
        local n = _t59
        do
          local t = J.get(g, n)
          if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(t.kind == "enemy", function()
            return not J.test(t.guardian)
          end), function()
            return not J.test(t.bellGuard)
          end), function()
            return not J.test(t.roomGuard)
          end), function()
            return not J.test(t.prisonLord)
          end), function()
            return not J.test(t.exit)
          end), function()
            return not J.test(t.portalChallenge)
          end), function()
            return not J.test(t.ashTrial)
          end), function()
            return not J.test(t.lootClaimed)
          end), function()
            return not J.test(t.mimicGear)
          end), function()
            return t.type ~= "mimic"
          end), function()
            return t.type ~= "yellowSoul"
          end), function()
            return not J.test(J.get(H.Magic.config.monsters, t.type).bossMoves)
          end), function()
            return H.actorAnchor(g, n) == n
          end)) then
            J.set(t, "returnKey", true)
            return n
          end
        end
      end
    end
    
    local function free(p)
      return J.andThen(J.andThen(J.andThen(J.get(g, p).kind == "empty", function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end), function()
        return not J.test(H.treasure.reserved(f, p))
      end), function()
        return H.actorAnchor(g, p) == p
      end)
    end
    
    local spot = J.method_find(J.concat(front), free)
    if J.test(spot == nil) then
      spot = J.method_find(J.concat(front), function(p)
        return J.andThen(J.andThen(J.andThen(J.andThen(J.method_includes(J.array({"gem", "potion"}), J.get(g, p).kind), function()
          return not J.test(J.get(g, p).guardSupply)
        end), function()
          return not J.test(J.get(g, p).landing)
        end), function()
          return not J.test(J.get(g, p).branchCache)
        end), function()
          return not J.test(H.treasure.reserved(f, p))
        end)
      end)
      if J.test(spot == nil) then
        if J.test(J.orElse(J.get(g, start).kind ~= "empty", function()
          return not J.test(J.get(g, start).landing)
        end)) then
          return -J.num(1)
        end
        J.set(g, start, (function()
          local result = {}
          J.copyInto(result, J.get(g, start))
          result.kind = "key"
          result.color = "blue"
          result.returnKey = true
          return result
        end)())
        return start
      end
      local unlocked = H.floorRegion(start, function(p)
        return J.andThen(J.andThen(J.andThen(J.andThen(not J.test(H.floorEnd(f, p)), function()
          return p ~= f.start
        end), function()
          return not J.test(J.method_includes(J.array({"door", "wall"}), J.get(g, p).kind))
        end), function()
          return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
        end), function()
          return J.lt(H.rules.coveringBoss(g, p), 0)
        end)
      end)
      local dest = J.method_find(J.concat(unlocked), free)
      if J.test(dest == nil) then
        return -J.num(1)
      end
      J.set(g, dest, J.get(g, spot))
    end
    J.set(g, spot, {
      kind = "key",
      color = "blue",
      returnKey = true
    })
    return spot
  end
  
  function F.placeCompanionSoul(f, origin, color, occupied)
    local g = f.grid
    local room = H.floorRegion(origin, function(p, from)
      local t = J.get(g, p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(p ~= f.start, function()
        return not J.test(H.floorEnd(f, p))
      end), function()
        return not J.test(t.openGate)
      end), function()
        return not J.test(t.prisonGate)
      end), function()
        return not J.test(t.mimicAmbush)
      end), function()
        return not J.test(t.mimicGear)
      end), function()
        return not J.test(J.method_includes(J.array({
          "wall",
          "door",
          "enemy"
        }), t.kind))
      end), function()
        return not J.test(J.method_has(H.standingActors, t.kind))
      end), function()
        return J.lt(H.rules.coveringBoss(g, p), 0)
      end), function()
        return J.orElse(not J.test(t.approaches), function()
          return J.method_includes(t.approaches, from)
        end)
      end), function()
        return J.orElse(not J.test(J.get(g, from).approaches), function()
          return J.method_includes(J.get(g, from).approaches, p)
        end)
      end)
    end)
    local site = J.method_find(J.concat(room), function(p)
      return J.andThen(J.andThen(p ~= occupied, function()
        return J.get(g, p).kind == "empty"
      end), function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end)
    end)
    if J.test(J.andThen(site == nil, function()
      return H.planningLayout()
    end)) then
      for _, _t61 in J.iter(room) do
        local p = _t61
        site = J.method_find(H.neighbors(p), function(n)
          return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.get(g, n).kind == "wall", function()
            return J.get(J.Object_keys(J.get(g, n)), "length") == 1
          end), function()
            return not J.test((function()
              local obj = J.get(f, "jackArena")
              if J.present(obj) then
                return J.method_includes(obj, n)
              end
            end)())
          end), function()
            return not J.test((function()
              local obj = J.get(J.get(f, "vaultRoom"), "soloCells")
              if J.present(obj) then
                return J.method_includes(obj, n)
              end
            end)())
          end), function()
            return J.lt(H.rules.coveringBoss(g, n), 0)
          end), function()
            return J.method_every(H.neighbors(n), function(q)
              return J.orElse(q == p, function()
                return J.get(g, q).kind == "wall"
              end)
            end)
          end)
        end)
        if J.test(site ~= nil) then
          break
        end
      end
    end
    if J.test(site ~= nil) then
      J.set(g, site, {kind = "gem", color = color})
    else
      local _ = J.method_push((function()
        if not J.present(f.pendingFloorDrops) then
          J.set(f, "pendingFloorDrops", J.array({}))
        end
        return f.pendingFloorDrops
      end)(), {
        origin = origin,
        item = {kind = "gem", color = color}
      })
    end
  end
  
  function F.migrateDoubledSouls(s)
    for _, _t52 in J.iter(s.floors) do
      local f = _t52
      for _, _t54 in J.iter(J.method_entries(f.grid)) do
        local _t55 = _t54
        local p = J.get(_t55, 0)
        local t = J.get(_t55, 1)
        J.set(t, "returnSoul", nil)
        do
          local gem = (function()
            if J.test(t.kind == "enemy") then
              return t.drop
            else
              return t
            end
          end)()
          if not J.test(J.orElse(J.get(gem, "kind") ~= "gem", function()
            return not J.test(gem.branchCache)
          end)) then
            J.set(gem, "branchCache", nil)
            do
              local _ = F.placeCompanionSoul(f, p, gem.color, (function()
                if J.test(s.floor == f.index) then
                  return s.pos
                else
                  return -J.num(1)
                end
              end)())
            end
          end
        end
      end
    end
    J.set(s, "keyReturnVersion", 2)
  end
  
  function F.prepareReturnKeys(s, visited)
    if J.test(J.ge(s.keyReturnVersion, 2)) then
      return nil
    end
    if J.test(s.keyReturnVersion == 1) then
      do
        local _ = F.migrateDoubledSouls(s)
      end
      return nil
    end
    for _, _t38 in J.iter(s.floors) do
      local f = _t38
      do
        local v = f.branchVault
        if not J.test(not J.test(v)) then
          local tile = J.get(f.grid, v.keySite)
          if J.test(J.get(tile, "passage")) then
            J.set(f.grid, v.keySite, {kind = "empty"})
          elseif J.test(J.andThen(J.andThen(J.get(tile, "kind") == "key", function()
            return tile.branchCache
          end), function()
            return J.get(J.get(J.get(f, "grid"), v.keyGate), "kind") == "door"
          end)) then
            J.set(f.grid, v.keySite, {kind = "gem", color = "blue"})
          end
          J.set(f, "branchVault", nil)
        end
      end
    end
    J.set(s, "branchVaultVersion", nil)
    for _, _t40 in J.iter(F.returnKeyFloors) do
      local depth = _t40
      local lower = J.get(s.floors, J.sub(depth, 1))
      local upper = J.get(s.floors, depth)
      if not J.test(J.orElse(J.orElse(J.orElse(not J.test(lower), function()
        return not J.test(upper)
      end), function()
        return J.le(upper.index, visited)
      end), function()
        return not J.test(lower.bossRoom)
      end)) then
        local g = lower.grid
        local gates = J.method_flatMap(g, function(t, p)
          return (function()
            if J.test(J.andThen(J.andThen(J.andThen(t.kind == "door", function()
              return not J.test(t.routeLock)
            end), function()
              return not J.test(t.prisonGate)
            end), function()
              return not J.test(J.method_includes(lower.route, p))
            end)) then
              return J.array({p})
            else
              return J.array({})
            end
          end)()
        end)
        if not J.test(not J.test(J.get(gates, "length"))) then
          local site = F.stockEntranceKey(upper)
          if not J.test(J.lt(site, 0)) then
            J.set(lower, "returnKeySite", site)
            for _, _t42 in J.iter(gates) do
              local p = _t42
              do
                local gate = J.get(g, p)
                J.set(gate, "color", "blue")
                J.set(gate, "returnLock", true)
                local outside = H.floorRegion(J.get(lower.route, 1), function(n)
                  return J.andThen(J.andThen(J.andThen(n ~= p, function()
                    return not J.test(H.floorEnd(lower, n))
                  end), function()
                    return J.get(g, n).kind ~= "wall"
                  end), function()
                    return not J.test(J.method_has(H.standingActors, J.get(g, n).kind))
                  end)
                end)
                local inside = J.method_find(H.neighbors(p), function(n)
                  return J.andThen(not J.test(J.method_has(outside, n)), function()
                    return J.get(g, n).kind ~= "wall"
                  end)
                end)
                if not J.test(inside == nil) then
                  local room = H.floorRegion(inside, function(n)
                    return J.andThen(J.andThen(J.andThen(n ~= p, function()
                      return not J.test(J.method_has(outside, n))
                    end), function()
                      return J.get(g, n).kind ~= "wall"
                    end), function()
                      return not J.test(H.floorEnd(lower, n))
                    end)
                  end)
                  local soul = J.method_find(J.concat(room), function(n)
                    return J.andThen(J.get(g, n).kind == "gem", function()
                      return J.method_includes(J.array({"red", "blue"}), J.get(g, n).color)
                    end)
                  end)
                  if J.test(J.andThen(soul ~= nil, function()
                    return not J.test(J.get(g, soul).branchCache)
                  end)) then
                    do
                      local _ = F.placeCompanionSoul(lower, soul, J.get(g, soul).color, (function()
                        if J.test(s.floor == lower.index) then
                          return s.pos
                        else
                          return -J.num(1)
                        end
                      end)())
                    end
                  end
                end
              end
            end
            for _, _t44 in J.iter(g) do
              local t = _t44
              if J.test(J.andThen(J.andThen(J.andThen(t.kind == "enemy", function()
                return not J.test(t.lootClaimed)
              end), function()
                return J.orElse(t.guardian, function()
                  return t.gateKey == "blue"
                end)
              end), function()
                return H.treasure.prizeKey({
                  floor = lower.index
                }, t) == "blue"
              end)) then
                J.set(t, "deferMasterKey", true)
              end
            end
          end
        end
      end
    end
    do
      local _ = F.migrateDoubledSouls(s)
    end
  end
  
  function F.isSoulGuard(tile)
    return J.andThen(tile.kind == "enemy", function()
      return tile.type == "yellowSoul"
    end)
  end
  
  function F.trailPockets(cells)
    local left = J.newSet(cells)
    local groups = J.array({})
    for _, _t46 in J.iter(left) do
      local start = _t46
      do
        local _ = J.method_delete(left, start)
      end
      local group = J.array({start})
      for _, _t48 in J.iter(group) do
        local p = _t48
        for _, _t50 in J.iter(H.neighbors(p)) do
          local n = _t50
          local _ = J.test(J.method_delete(left, n)) and J.method_push(group, n)
        end
      end
      local _ = J.method_push(groups, group)
    end
    return groups
  end
  
  function F.stockBossForecourt(f)
    local stockEastNiche, fits, types, mentors, free, wide
    
    function stockEastNiche(seat)
      local g = f.grid
      if J.test(J.orElse(not J.test(wide), function()
        return not J.test(free(63))
      end)) then
        return nil
      end
      
      local function walk(p)
        return J.andThen(J.andThen(p ~= seat, function()
          return not J.test(H.floorEnd(f, p))
        end), function()
          return J.get(g, p).kind ~= "wall"
        end)
      end
      
      if J.test(J.method_has(H.floorRegion(J.get(f.route, 1), walk), 63)) then
        return nil
      end
      local wing = H.floorRegion(38, function(p)
        return J.andThen(J.andThen(p ~= 46, function()
          return not J.test(H.floorEnd(f, p))
        end), function()
          return J.get(g, p).kind ~= "wall"
        end)
      end)
      local src = J.method_find(J.concat(wing), function(p)
        return J.andThen(J.andThen(J.andThen(J.get(g, p).kind == "orb", function()
          return not J.test(J.get(g, p).vaultLoot)
        end), function()
          return not J.test(J.get(g, p).prisonLoot)
        end), function()
          return not J.test(J.get(g, p).guardSupply)
        end)
      end)
      if J.test(J.orElse(src == nil, function()
        return not J.test(J.method_some(J.concat(wing), function(p)
          return J.andThen(p ~= src, function()
            return J.orElse(J.method_has(F.prizeKinds, J.get(g, p).kind), function()
              return J.get(g, p).kind == "orb"
            end)
          end)
        end))
      end)) then
        return nil
      end
      local mentor = H.firstOrbSeat(f, 63, nil, true)
      if J.test(mentor == nil) then
        return nil
      end
      J.set(g, 63, (function()
        local result = {}
        J.copyInto(result, J.get(g, src))
        result.mentorSeat = mentor
        return result
      end)())
      J.set(g, src, {kind = "empty"})
    end
    
    function fits()
      local g = f.grid
      local reached = H.floorAccess(f)
      local doll = J.method_findIndex(g, function(t)
        return t.kind == "doll"
      end)
      if J.test(J.orElse(J.get(H.strandedSites(f, reached), "length"), function()
        return J.method_some(g, function(t, p)
          return J.andThen(J.method_has(H.standingActors, t.kind), function()
            return not J.test(H.npcRoomSeat(f, p))
          end)
        end)
      end)) then
        return false
      end
      if J.test(J.andThen(J.ge(doll, 0), function()
        return not J.test(H.dollKickPlan(f, doll, 1, 0, doll))
      end)) then
        return false
      end
      
      local function walk(p)
        return J.andThen(J.andThen(J.get(g, p).kind ~= "wall", function()
          return not J.test(H.floorEnd(f, p))
        end), function()
          return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
        end)
      end
      
      local safe = H.localLeverAccess(f, walk)
      local lever = J.method_findIndex(g, function(t)
        return t.kind == "lever"
      end)
      return J.andThen(J.method_has(safe, f.vaultRoom.guard), function()
        return J.orElse(J.lt(lever, 0), function()
          return J.method_has(safe, lever)
        end)
      end)
    end
    
    if J.test(J.orElse(J.orElse(f.bossRoom ~= "centralPrison", function()
      return f.start ~= 59
    end), function()
      return J.get(J.get(f, "vaultRoom"), "gate") ~= 35
    end)) then
      return nil
    end
    types = J.get(H.Magic.config.distribution.encounters.forecourt, J.get(J.get(J.get(f, "grid"), f.vaultRoom.guard), "type"))
    if J.test(not J.test(types)) then
      return nil
    end
    mentors = J.newSet(J.method_flatMap(f.grid, function(t)
      return (function()
        if J.test(J.Number_isInteger(t.mentorSeat)) then
          return J.array({
            t.mentorSeat
          })
        else
          return J.array({})
        end
      end)()
    end))
    
    function free(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.get(f.grid, p).kind == "empty", function()
        return J.get(J.Object_keys(J.get(f.grid, p)), "length") == 1
      end), function()
        return not J.test(J.method_has(mentors, p))
      end), function()
        return not J.test(H.treasure.reserved(f, p))
      end), function()
        return not J.test(J.method_includes(f.route, p))
      end)
    end
    
    wide = J.andThen(J.get(f.grid, 41).kind == "door", function()
      return J.get(f.grid, 46).kind == "door"
    end)
    for _, _t24 in J.iter(J.method_entries(J.array({
      J.array({
        48,
        49,
        50,
        56,
        57,
        58
      }),
      J.array({
        53,
        54,
        55,
        61,
        62,
        63
      })
    }))) do
      local _t25 = _t24
      local side = J.get(_t25, 0)
      local wing = J.get(_t25, 1)
      if not J.test(J.orElse(J.lt(J.get(J.method_filter(wing, free), "length"), 2), function()
        return J.method_some(wing, function(p)
          return J.andThen(J.get(f.grid, p).kind == "enemy", function()
            return not J.test(F.isClosedMimic(J.get(f.grid, p)))
          end)
        end)
      end)) then
        do
          local base = f.grid
          local seats = (function()
            if J.test(side == 0) then
              return J.array({49, 50})
            else
              return (function()
                if J.test(J.andThen(wide, function()
                  return free(53)
                end)) then
                  return J.array({
                    61,
                    62,
                    54
                  })
                else
                  return J.array({54, 61})
                end
              end)()
            end
          end)()
          for _, _t27 in J.iter(seats) do
            local seat = _t27
            J.set(f, "grid", J.method_slice(base))
            if J.test(J.andThen(seat == 49, function()
              return J.get(base, seat).kind == "key"
            end)) then
              local shelf = J.method_find(J.array({
                56,
                57,
                48
              }), free)
              if J.test(shelf ~= nil) then
                J.set(f.grid, shelf, J.get(base, seat))
                J.set(f.grid, seat, {kind = "empty"})
              end
            end
            if J.test(J.orElse(not J.test(free(seat)), function()
              return not J.test(H.rules.enemyFits(f.grid, seat, J.get(types, side), seat))
            end)) then
              J.set(f, "grid", base)
            else
              J.set(f.grid, seat, H.enemy(J.get(types, side), f.index))
              do
                local pier = (function()
                  if J.test(side == 0) then
                    return 58
                  else
                    return 53
                  end
                end)()
                if J.test(J.andThen(not J.test(f.tenthSideRooms), function()
                  return free(pier)
                end)) then
                  J.set(f.grid, pier, {kind = "wall"})
                end
                if J.test(not J.test(fits())) then
                  J.set(f.grid, pier, J.get(base, pier))
                  if J.test(not J.test(fits())) then
                    J.set(f, "grid", base)
                end
                else
                  if J.test(side == 1) then
                    local _ = stockEastNiche(seat)
                  end
                  goto lbl_286
                end
              end
            end
          end
        end
      end
      ::lbl_286::
    end
  end
  
  function F.finishPrisonApproaches(f, seed)
    local swap, g, neighborsOpen, roll, compartment, fixed, movable, loose, empty, lever, walk, from, back, area, ends, nooks, deepestFirst, nook
    
    function swap(a, b)
      local first = J.get(g, a)
      local second = J.get(g, b)
      J.set(g, a, second)
      J.set(g, b, first)
      local p = (function()
        if J.test(first.kind == "orb") then
          return b
        else
          return (function()
            if J.test(second.kind == "orb") then
              return a
            else
              return -J.num(1)
            end
          end)()
        end
      end)()
      if J.test(J.ge(p, 0)) then
        local mentor = H.firstOrbSeat(f, p, nil, true)
        if J.test(mentor == nil) then
          J.set(g, a, first)
          J.set(g, b, second)
          return false
        end
        J.set(g, p, (function()
          local result = {}
          J.copyInto(result, J.get(g, p))
          result.mentorSeat = mentor
          return result
        end)())
        do
          local _ = J.method_add(fixed, mentor)
        end
      end
      return true
    end
    
    if J.test(J.orElse(J.orElse(not J.test(f.index), function()
      return f.terminalRoom
    end), function()
      return f.index == H.LAST_DEPTH
    end)) then
      return nil
    end
    g = f.grid
    
    function neighborsOpen(p)
      return J.method_filter(H.neighbors(p), function(n)
        return J.get(g, n).kind ~= "wall"
      end)
    end
    
    function roll(p)
      return H.rng(J.bxor(J.bxor(seed, J.Math_imul(J.add(f.index, 1), 2654435761)), J.Math_imul(J.add(p, 1), 2246822507)))()
    end
    
    function compartment(start)
      return H.floorRegion(start, function(n)
        return J.andThen(J.andThen(not J.test(H.floorEnd(f, n)), function()
          return not J.test(J.method_includes(J.array({"wall", "door"}), J.get(g, n).kind))
        end), function()
          return not J.test(J.method_has(H.standingActors, J.get(g, n).kind))
        end)
      end)
    end
    
    fixed = J.newSet(J.concat(J.array({
      f.start
    }), J.array({
      f.exit
    }), J.method_slice(f.route, 0, 2), J.array({
      J.method_at(f.route, -J.num(2))
    }), J.array({
      J.get(J.get(f, "vaultRoom"), "guard")
    }), J.array({
      J.get(J.get(f, "owlRoom"), "boss")
    })))
    for _, _t29 in J.iter(g) do
      local t = _t29
      local _ = J.test(J.Number_isInteger(t.mentorSeat)) and J.method_add(fixed, t.mentorSeat)
    end
    
    function movable(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(J.method_has(fixed, p)), function()
        return not J.test(J.get(g, p).landing)
      end), function()
        return not J.test(J.get(g, p).openGate)
      end), function()
        return not J.test(J.get(g, p).prisonGate)
      end), function()
        return not J.test(J.get(g, p).approaches)
      end), function()
        return not J.test(J.get(g, p).guardSupply)
      end), function()
        return not J.test(J.get(g, p).prisonLoot)
      end), function()
        return not J.test(J.get(g, p).vaultLoot)
      end), function()
        return not J.test(H.treasure.reserved(f, p))
      end), function()
        return J.lt(H.rules.coveringBoss(g, p), 0)
      end)
    end
    
    function loose(t)
      return J.method_includes(J.array({
        "orb",
        "potion",
        "gem",
        "key",
        "soulFragment",
        "book",
        "orbCase"
      }), t.kind)
    end
    
    function empty(p)
      return J.andThen(J.get(g, p).kind == "empty", function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end)
    end
    
    for _, _t31 in J.iter(J.method_entries(g)) do
      local _t32 = _t31
      local gate = J.get(_t32, 0)
      local door = J.get(_t32, 1)
      if not J.test(J.orElse(J.orElse(J.orElse(door.kind ~= "door", function()
        return gate == J.get(J.get(f, "vaultRoom"), "gate")
      end), function()
        return gate == J.get(J.get(f, "owlRoom"), "gate")
      end), function()
        return J.ge(J.mul(roll(gate), 100), H.Magic.config.distribution.encounters.doorGuardPercent)
      end)) then
        do
          local outside = H.floorRegion(J.get(f.route, 1), function(n)
            return J.andThen(n ~= gate, function()
              return J.get(g, n).kind ~= "wall"
            end)
          end)
          local entry = J.method_find(neighborsOpen(gate), function(n)
            return not J.test(J.method_has(outside, n))
          end)
          if not J.test(J.orElse(J.orElse(entry == nil, function()
            return not J.test(movable(entry))
          end), function()
            return not J.test(J.orElse(empty(entry), function()
              return loose(J.get(g, entry))
            end))
          end)) then
            local room = J.concat(compartment(entry))
            local main = J.method_includes(f.route, gate)
            local donor = J.method_find(room, function(p)
              return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(movable(p), function()
                return J.orElse(not J.test(main), function()
                  return not J.test(J.method_includes(f.route, p))
                end)
              end), function()
                return J.get(g, p).kind == "enemy"
              end), function()
                return not J.test(J.get(g, p).guardian)
              end), function()
                return not J.test(J.get(g, p).exit)
              end), function()
                return not J.test(J.get(g, p).drop)
              end), function()
                return not J.test(F.isSoulGuard(J.get(g, p)))
              end), function()
                return not J.test(F.isClosedMimic(J.get(g, p)))
              end), function()
                return J.get(H.rules.enemyFootprint(J.get(g, p).type).body, "length") == 1
              end)
            end)
            local spare = J.coalesce(donor, function()
              return J.method_find(room, function(p)
                return J.andThen(J.andThen(p ~= entry, function()
                  return movable(p)
                end), function()
                  return empty(p)
                end)
              end)
            end)
            if not J.test(J.andThen(donor == nil, function()
              return J.orElse(main, function()
                return J.andThen(spare == nil, function()
                  return not J.test(empty(entry))
                end)
              end)
            end)) then
              local old = J.get(g, entry)
              local other = J.get(g, spare)
              local guard = (function()
                if J.test(donor == nil) then
                  return H.enemy(J.get(H.Magic.config.distribution.floors, f.index).doorGuard, f.index)
                else
                  return J.get(g, donor)
                end
              end)()
              J.set(g, entry, guard)
              if J.test(spare ~= nil) then
                J.set(g, spare, old)
              end
              local doll = J.method_findIndex(g, function(t)
                return t.kind == "doll"
              end)
              local safe = J.andThen(J.method_every(g, function(t, p)
                return J.orElse(not J.test(J.method_has(H.standingActors, t.kind)), function()
                  return H.npcRoomSeat(f, p)
                end)
              end), function()
                return J.orElse(J.lt(doll, 0), function()
                  return H.dollKickPlan(f, doll, 1, 0, doll)
                end)
              end)
              J.set(g, entry, old)
              if J.test(spare ~= nil) then
                J.set(g, spare, other)
              end
              if not J.test(not J.test(safe)) and not J.test(J.andThen(spare ~= nil, function()
                return not J.test(swap(entry, spare))
              end)) then
                J.set(g, entry, guard)
              end
            end
          end
        end
      end
    end
    lever = J.method_findIndex(g, function(t)
      return t.kind == "lever"
    end)
    if J.test(J.orElse(J.orElse(J.lt(lever, 0), function()
      return J.get(neighborsOpen(lever), "length") == 1
    end), function()
      return J.ge(roll(lever), 0.9)
    end)) then
      return nil
    end
    
    function walk(p)
      return J.andThen(J.andThen(not J.test(H.floorEnd(f, p)), function()
        return J.get(g, p).kind ~= "wall"
      end), function()
        return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
      end)
    end
    
    from = H.leverDistances(J.get(f.route, 1), walk)
    back = H.leverDistances(J.method_at(f.route, -J.num(2)), walk)
    area = compartment(lever)
    ends = J.array({})
    nooks = J.array({})
    do
      local p = 0
      while J.test(J.lt(p, J.get(g, "length"))) do
        if not J.test(J.orElse(not J.test(movable(p)), function()
          return J.method_includes(f.route, p)
        end)) then
          local mouths = neighborsOpen(p)
          if not J.test(J.get(mouths, "length") ~= 1) then
            local q = J.get(mouths, 0)
            if not J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(not J.test(J.method_has(area, q)), function()
              return not J.test(walk(q))
            end), function()
              return J.method_includes(f.route, q)
            end), function()
              return J.get(g, q).kind == "door"
            end), function()
              return J.lt(J.get(from, q), 4)
            end), function()
              return J.lt(J.get(back, q), 0)
            end), function()
              return J.lt(J.sub(J.add(J.get(from, q), J.get(back, q)), J.get(from, J.method_at(f.route, -J.num(2)))), 2)
            end)) then
              if J.test(J.andThen(J.method_has(area, p), function()
                return J.orElse(empty(p), function()
                  return loose(J.get(g, p))
                end)
              end)) then
                local _ = J.method_push(ends, p)
              elseif J.test(J.andThen(J.andThen(H.plannedWall(J.get(g, p)), function()
                return J.get(J.Object_keys(J.get(g, p)), "length") == 1
              end), function()
                return not J.test(J.get(g, q).approaches)
              end)) then
                do
                  local _ = J.method_push(nooks, p)
                end
              end
            end
          end
        end
        p = J.add(p, 1)
      end
    end
    
    function deepestFirst(a, b)
      return J.sub(J.get(from, J.get(neighborsOpen(b), 0)), J.get(from, J.get(neighborsOpen(a), 0)))
    end
    
    for _, _t36 in J.iter(J.method_sort(ends, deepestFirst)) do
      local p = _t36
      if J.test(swap(lever, p)) then
        return nil
      end
    end
    nook = J.get(J.method_sort(nooks, deepestFirst), 0)
    if J.test(nook ~= nil) then
      J.set(g, nook, J.get(g, lever))
      J.set(g, lever, {kind = "empty"})
    end
  end
  
  function F.stockTrailGuards(f)
    if J.test(f.terminalRoom) then
      return nil
    end
    local g = f.grid
    local start = J.get(f.route, 1)
    
    local function loot(p)
      return J.orElse(J.method_has(F.trailLoot, J.get(g, p).kind), function()
        return F.isClosedMimic(J.get(g, p))
      end)
    end
    
    local function walk(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(not J.test(H.floorEnd(f, p)), function()
        return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
      end), function()
        return not J.test(J.method_includes(J.array({"wall", "ironMaiden"}), J.get(g, p).kind))
      end), function()
        return J.orElse(J.get(g, p).kind ~= "enemy", function()
          return F.isClosedMimic(J.get(g, p))
        end)
      end), function()
        return H.actorAnchor(g, p) == p
      end)
    end
    
    local cells = J.method_flatMap(g, function(t, p)
      return (function()
        if J.test(J.andThen(J.andThen(walk(p), function()
          return not J.test(t.prisonLoot)
        end), function()
          return not J.test(J.andThen(f.bossRoom, function()
            return (function()
              local obj = J.get(J.get(f, "vaultRoom"), "reserved")
              if J.present(obj) then
                return J.method_includes(obj, p)
              end
            end)()
          end))
        end)) then
          return J.array({p})
        else
          return J.array({})
        end
      end)()
    end)
    local fixed = J.newSet(J.array({
      f.start,
      f.exit,
      start,
      J.method_at(f.route, -J.num(2))
    }))
    local doll = J.method_findIndex(g, function(t)
      return t.kind == "doll"
    end)
    for _, _t1 in J.iter(g) do
      local t = _t1
      local _ = J.test(J.Number_isInteger(t.mentorSeat)) and J.method_add(fixed, t.mentorSeat)
    end
    
    local function reservePath(from, to, pass)
      for _, _t3 in J.iter(J.orElse(H.path(g, from, to, pass), function()
        return J.array({})
      end)) do
        local p = _t3
        local _ = J.method_add(fixed, p)
      end
    end
    
    if J.test(f.openingLessonRoute) then
      local _t5 = f.openingLessonRoute
      local orb = J.get(_t5, "orb")
      local guard = J.get(_t5, "guard")
      for _, _t6 in J.iter(J.method_slice(f.route, 0, J.add(J.method_indexOf(f.route, guard), 1))) do
        local p = _t6
        local _ = J.method_add(fixed, p)
      end
      do
        local _ = reservePath(start, orb, function(t, n)
          return J.orElse(n == J.get(f.route, 3), function()
            return J.andThen(walk(n), function()
              return t.kind ~= "door"
            end)
          end)
        end)
      end
      local mainGate = J.method_findIndex(f.route, function(p)
        return J.get(g, p).kind == "door"
      end)
      local corpse = J.method_findIndex(g, function(t)
        return t.kind == "fallenHero"
      end)
      if J.test(J.andThen(J.ge(mainGate, 0), function()
        return J.ge(corpse, 0)
      end)) then
        do
          local _ = reservePath(J.get(f.route, J.add(mainGate, 1)), corpse, function(t, n)
            return J.andThen(walk(n), function()
              return t.kind ~= "door"
            end)
          end)
        end
      end
    else
      local corpse = J.method_findIndex(g, function(t)
        return t.kind == "fallenHero"
      end)
      local _ = J.test(J.ge(corpse, 0)) and reservePath(f.start, corpse, function(t, n)
        return J.andThen(walk(n), function()
          return t.kind ~= "door"
        end)
      end)
    end
    local supply = J.method_findIndex(g, function(t)
      return t.guardSupply
    end)
    if J.test(J.ge(supply, 0)) then
      local route = J.orElse(H.path(g, start, supply, function(t, n)
        return J.andThen(J.andThen(walk(n), function()
          return t.kind ~= "door"
        end), function()
          return t.kind ~= "sealedChest"
        end)
      end), function()
        return J.array({})
      end)
      if J.test(J.gt(J.get(J.method_filter(route, loot), "length"), 2)) then
        local dest = J.method_find(route, function(p)
          return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(J.method_has(fixed, p)), function()
            return not J.test(J.get(g, p).landing)
          end), function()
            return not J.test(J.get(g, p).openGate)
          end), function()
            return not J.test(J.get(g, p).approaches)
          end), function()
            return not J.test(H.treasure.reserved(f, p))
          end), function()
            return J.orElse(J.get(g, p).kind ~= "empty", function()
              return J.get(J.Object_keys(J.get(g, p)), "length") == 1
            end)
          end), function()
            return J.method_includes(J.array({
              "gem",
              "potion",
              "empty",
              "orb"
            }), J.get(g, p).kind)
          end), function()
            return H.firstOrbSeat(f, p, nil, true) ~= nil
          end)
        end)
        if J.test(dest ~= nil) then
          local _t8 = J.array({
            J.get(g, supply),
            J.get(g, dest)
          })
          J.set(g, dest, J.get(_t8, 0))
          J.set(g, supply, J.get(_t8, 1))
          for _, _t9 in J.iter(J.array({dest, supply})) do
            local p = _t9
            if J.test(J.get(g, p).kind == "orb") then
              local seat = H.firstOrbSeat(f, p, nil, true)
              if J.test(seat ~= nil) then
                J.set(J.get(g, p), "mentorSeat", seat)
                local _ = J.method_add(fixed, seat)
              else
                J.set(J.get(g, p), "mentorSeat", nil)
              end
            end
          end
          local _ = J.method_splice(route, J.add(J.method_indexOf(route, dest), 1))
        end
      end
      for _, _t11 in J.iter(route) do
        local p = _t11
        local _ = J.method_add(fixed, p)
      end
    end
    local types = J.get(H.Magic.config.distribution.floors, f.index).trail
    local distance = H.leverDistances(start, function(p)
      return J.andThen(J.andThen(J.get(g, p).kind ~= "wall", function()
        return not J.test(H.floorEnd(f, p))
      end), function()
        return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
      end)
    end)
    local npcs = J.method_flatMap(g, function(t, p)
      return (function()
        if J.test(J.method_has(H.standingActors, t.kind)) then
          return J.array({p})
        else
          return J.array({})
        end
      end)()
    end)
    
    local function seat(p)
      local t = J.get(g, p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(J.method_has(fixed, p)), function()
        return not J.test(t.landing)
      end), function()
        return not J.test(t.openGate)
      end), function()
        return not J.test(t.approaches)
      end), function()
        return not J.test(t.guardSupply)
      end), function()
        return not J.test(t.vaultLoot)
      end), function()
        return not J.test(t.prisonLoot)
      end), function()
        return not J.test(H.treasure.reserved(f, p))
      end), function()
        return J.method_includes(J.array({
          "empty",
          "gem",
          "potion",
          "orb"
        }), t.kind)
      end), function()
        return J.orElse(t.kind ~= "empty", function()
          return J.get(J.Object_keys(t), "length") == 1
        end)
      end)
    end
    
    local pending = F.trailPockets(cells)
    while J.test(J.get(pending, "length")) do
      local group = J.method_pop(pending)
      local prizes = J.method_filter(group, loot)
      if not J.test(J.le(J.get(prizes, "length"), F.trailLootLimit)) then
        local candidates = J.method_filter(group, seat)
        local nearest = J.method_reduce(group, function(a, b)
          return (function()
            if J.test(J.le(J.get(distance, a), J.get(distance, b))) then
              return a
            else
              return b
            end
          end)()
        end)
        local options = J.array({})
        
        local function offer(spots)
          local parts = F.trailPockets(J.method_filter(group, function(p)
            return not J.test(J.method_includes(spots, p))
          end))
          local counts = J.method_map(parts, function(part)
            return J.get(J.method_filter(part, loot), "length")
          end)
          if J.test(J.lt(J.get(J.method_filter(counts, function(n)
            return J.gt(n, 0)
          end), "length"), 2)) then
            return nil
          end
          local front = J.orElse(J.get(counts, J.method_findIndex(parts, function(part)
            return J.method_includes(part, nearest)
          end)), function()
            return 0
          end)
          local score = J.add(J.add(J.add(J.add(J.mul(J.Math_max(table.unpack(J.concat(counts))), 10), J.mul(J.Math_abs(J.sub(front, 2)), 2)), J.mul(J.get(spots, "length"), 3)), J.get(J.method_filter(spots, loot), "length")), J.get(J.method_filter(spots, function(p)
            return J.method_some(H.neighbors(p), function(n)
              return J.get(g, n).kind == "enemy"
            end)
          end), "length"))
          do
            local _ = J.method_push(options, {
              score = score,
              spots = spots,
              parts = parts
            })
          end
        end
        
        for _, _t14 in J.iter(candidates) do
          local p = _t14
          local _ = offer(J.array({p}))
        end
        
        local function viable(option)
          local original = J.method_map(option.spots, function(p)
            return J.get(g, p)
          end)
          for _, _t16 in J.iter(option.spots) do
            local p = _t16
            J.set(g, p, {kind = "enemy"})
          end
          local ok = J.andThen(J.method_every(npcs, function(p)
            return H.npcRoomSeat(f, p)
          end), function()
            return J.orElse(J.lt(doll, 0), function()
              return not J.test(not J.test(H.dollKickPlan(f, doll, 1, 0, doll)))
            end)
          end)
          do
            local _ = J.method_forEach(option.spots, function(p, i)
              J.set(g, p, J.get(original, i))
            end)
          end
          return ok
        end
        
        local function choose()
          return J.method_find(J.method_sort(options, function(a, b)
            return J.sub(a.score, b.score)
          end), viable)
        end
        
        local best = choose()
        if J.test(not J.test(best)) then
          J.set(options, "length", 0)
          do
            local i = 0
            while J.test(J.lt(i, J.get(candidates, "length"))) do
              for _, _t20 in J.iter(J.method_slice(candidates, J.add(i, 1))) do
                local q = _t20
                local _ = offer(J.array({
                  J.get(candidates, i),
                  q
                }))
              end
              i = J.add(i, 1)
            end
          end
          best = choose()
        end
        if J.test(not J.test(best)) then
          local ends = J.method_sort(J.method_filter(candidates, loot), function(a, b)
            return J.sub(J.get(distance, b), J.get(distance, a))
          end)
          local p = J.method_find(ends, function(p)
            return viable({
              spots = J.array({p})
            })
          end)
          if J.test(p == nil) then
            goto lbl_536
          end
          best = {
            spots = J.array({p}),
            parts = F.trailPockets(J.method_filter(group, function(n)
              return n ~= p
            end))
          }
        end
        for _, _t22 in J.iter(best.spots) do
          local p = _t22
          local t = J.get(g, p)
          local foe = H.enemy(J.get(types, J.rem(J.add(p, f.index), J.get(types, "length"))), f.index)
          if J.test(t.kind ~= "empty") then
            J.set(foe, "drop", t)
          end
          J.set(g, p, foe)
        end
        do
          local _ = J.method_push(pending, table.unpack(J.concat(best.parts)))
        end
      end
      ::lbl_536::
    end
  end
  
  F.returnKeyFloors = J.array({
    5,
    9,
    14,
    20
  })
  F.prizeKinds = J.newSet(J.array({
    "book",
    "orbCase",
    "gem",
    "soulFragment",
    "goldChest",
    "woodChest",
    "sealedChest"
  }))
  F.trailLoot = J.newSet(J.concat(F.prizeKinds, J.array({"key"}), J.array({"orb"}), J.array({"potion"})))
  F.trailLootLimit = 3
  return F
end
