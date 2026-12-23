local J = require("BSTower/WorldValues")
return function(H)
  local F = {}
  
  function F.placeFallenHero(f, legacy)
    if legacy == nil then
      legacy = false
    end
    local g = f.grid
    local queue = J.array({
      f.start
    })
    local dist = J.newMap(J.array({
      J.array({
        f.start,
        0
      })
    }))
    local pass = J.newSet(J.array({
      "empty",
      "key",
      "gem",
      "orb",
      "potion",
      "spring",
      "lever",
      "book",
      "orbCase",
      "soulFragment",
      "campfire",
      "woodChest",
      "goldChest",
      "sealedChest",
      "altar"
    }))
    local niches = J.array({})
    for _, _t159 in J.iter(queue) do
      local at = _t159
      do
        local d = J.method_get(dist, at)
        if not J.test(J.ge(d, 5)) then
          for _, _t161 in J.iter(H.neighbors(at)) do
            local n = _t161
            if not J.test(J.method_has(dist, n)) then
              do
                local t = J.get(g, n)
                if J.test(t.kind == "wall") then
                  if J.test(J.andThen(H.planningLayout(), function()
                    return J.orElse(not J.test(H.treasure.reserved(f, n)), function()
                      return t.openingWall
                    end)
                  end)) then
                    local mouths = J.method_filter(H.neighbors(n), function(p)
                      return J.get(g, p).kind ~= "wall"
                    end)
                    if J.test(J.andThen(J.andThen(J.get(mouths, "length") == 1, function()
                      return J.get(mouths, 0) == at
                    end), function()
                      return at ~= f.start
                    end)) then
                      do
                        local _ = J.method_push(niches, n)
                      end
                    end
                  end
                elseif J.test(J.method_has(pass, t.kind)) then
                  do
                    local _ = J.method_set(dist, n, J.add(d, 1))
                  end
                  do
                    local _ = J.method_push(queue, n)
                  end
                end
              end
            end
          end
        end
      end
    end
    local near = J.method_filter(queue, function(p)
      return J.andThen(J.andThen(J.andThen(p ~= f.start, function()
        return J.get(g, p).kind == "empty"
      end), function()
        return not J.test(J.get(g, p).landing)
      end), function()
        return not J.test(H.treasure.reserved(f, p))
      end)
    end)
    local pockets = J.method_filter(near, function(p)
      return J.andThen(not J.test(J.method_includes(f.route, p)), function()
        return J.get(J.method_filter(H.neighbors(p), function(n)
          return J.get(g, n).kind ~= "wall"
        end), "length") == 1
      end)
    end)
    local landing = (function()
      if J.test(legacy) then
        return J.method_find(queue, function(p)
          return J.andThen(J.get(g, p).kind == "empty", function()
            return J.get(g, p).landing
          end)
        end)
      else
        return nil
      end
    end)()
    local seats = J.concat(pockets, niches, near)
    local spot = J.coalesce(J.coalesce(J.method_find(seats, function(p)
      return J.method_every(H.neighbors(p), function(n)
        return J.andThen(J.get(g, n).kind ~= "door", function()
          return not J.test(J.get(g, n).openGate)
        end)
      end)
    end), function()
      return J.get(seats, 0)
    end), function()
      return landing
    end)
    if J.test(spot == nil) then
      return false
    end
    J.set(g, spot, (function()
      local result = {}
      result.kind = "fallenHero"
      J.copyInto(result, (function()
        if J.test(J.get(g, spot).landing) then
          return {landing = true}
        else
          return {}
        end
      end)())
      return result
    end)())
    return true
  end
  
  function F.terminalGrid(rows)
    return J.method_map(J.concat(J.method_join(rows, "")), function(c)
      return (function()
        if J.test(c == "#") then
          return {kind = "wall"}
        else
          return (function()
            if J.test(J.orElse(c == "-", function()
              return c == "|"
            end)) then
              return {
                kind = "wall",
                rail = (function()
                  if J.test(c == "-") then
                    return "across"
                  else
                    return "along"
                  end
                end)()
              }
            else
              return {kind = "empty"}
            end
          end)()
        end
      end)()
    end)
  end
  
  function F.fitSanctumGateWalls(s, f)
    local g = f.grid
    local exit = f.exit
    if J.test(J.orElse(J.lt(exit, 1), function()
      return J.gt(exit, J.sub(F.N, 2))
    end)) then
      return nil
    end
    local jambs = J.array({
      J.sub(exit, 1),
      J.add(exit, 1)
    })
    local front = J.add(exit, F.N)
    for _, _t148 in J.iter(jambs) do
      local p = _t148
      do
        local tile = J.get(g, p)
        local occupied = J.andThen(s.floor == f.index, function()
          return s.pos == p
        end)
        if not J.test(J.andThen(tile.kind == "wall", function()
          return not J.test(occupied)
        end)) then
          local loose = J.andThen(tile.kind ~= "wall", function()
            return J.orElse(J.orElse(tile.kind ~= "empty", function()
              return tile.visit
            end), function()
              return tile.decoration
            end)
          end)
          if J.test(J.orElse(occupied, function()
            return loose
          end)) then
            local dest = J.get(J.method_sort(J.method_filter(J.method_map(g, function(t, q)
              return q
            end), function(q)
              return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.ge(q, F.N), function()
                return q ~= front
              end), function()
                return J.get(g, q).kind == "empty"
              end), function()
                return not J.test(J.get(g, q).visit)
              end), function()
                return not J.test(J.get(g, q).decoration)
              end), function()
                return not J.test(J.get(g, q).landing)
              end), function()
                return H.actorAnchor(g, q) == q
              end), function()
                return not J.test(J.andThen(s.floor == f.index, function()
                  return s.pos == q
                end))
              end)
            end), function(a, b)
              return J.sub(J.sub(J.add(J.Math_abs(J.sub(J.rem(a, F.N), p)), J.Math_floor(J.div(a, F.N))), J.Math_abs(J.sub(J.rem(b, F.N), p))), J.Math_floor(J.div(b, F.N)))
            end), 0)
            if J.test(dest == nil) then
              goto lbl_161
            end
            if J.test(loose) then
              J.set(g, dest, tile)
              J.set(tile, "landing", nil)
            end
            if J.test(occupied) then
              J.set(s, "pos", dest)
            end
            for _, _t150 in J.iter(J.array({
              s.activeBattle,
              s.failedGuardian
            })) do
              local event = _t150
              if J.test(J.andThen(J.andThen(loose, function()
                return J.get(event, "floor") == f.index
              end), function()
                return event.p == p
              end)) then
                J.set(event, "p", dest)
              end
            end
          end
          J.set(g, p, {kind = "wall"})
        end
      end
      ::lbl_161::
    end
    if J.test(J.andThen(J.method_at(f.route, -J.num(2)) ~= front, function()
      return J.method_every(jambs, function(p)
        return J.get(g, p).kind == "wall"
      end)
    end)) then
      local route = H.path(g, f.start, exit)
      if J.test(route) then
        J.set(f, "route", route)
        J.set(J.get(g, front), "landing", true)
      end
    end
  end
  
  function F.placeFinalClots(s, f)
    local catalog = (function()
      if J.test(J.typeof(J.module) ~= "undefined") then
        return J.require("./config/factory-catalog.json")
      else
        return H.root.TowerFactoryCatalog
      end
    end)()
    local g = f.grid
    local scene = catalog.scene
    
    local function free(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.get(g, p).kind == "empty", function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end), function()
        return not J.test(J.method_includes(F.finalOrbSeats, p))
      end), function()
        return not J.test(J.method_includes(f.route, p))
      end), function()
        return H.actorAnchor(g, p) == p
      end), function()
        return p ~= f.farewellSeat
      end), function()
        return not J.test(J.andThen(s.floor == f.index, function()
          return s.pos == p
        end))
      end)
    end
    
    for _, _t152 in J.iter(J.array({"potion", "gear"})) do
      local role = _t152
      do
        local potion = role == "potion"
        local target = (function()
          if J.test(potion) then
            return scene.sanctumPotionClotSeat
          else
            return scene.sanctumGearClotSeat
          end
        end)()
        local existing = J.method_findIndex(g, function(tile, p)
          return J.andThen(tile.kind == "sanctumClot", function()
            return H.treasure.finalClotRole(f, p) == role
          end)
        end)
        if J.test(J.ge(existing, 0)) then
          J.set(J.get(g, existing), "clotReward", role)
          if J.test(J.andThen(existing ~= target, function()
            return free(target)
          end)) then
            local _t154 = J.array({
              J.get(g, existing),
              J.get(g, target)
            })
            J.set(g, target, J.get(_t154, 0))
            J.set(g, existing, J.get(_t154, 1))
          end
        elseif not J.test((function()
          if J.test(potion) then
            return f.lowerClotPlaced
          else
            return f.clotsPlaced
          end
        end)()) then
          local seat = J.method_find(J.array({
            target,
            45,
            30,
            13,
            10
          }), free)
          if not J.test(seat == nil) then
            J.set(g, seat, {
              kind = "sanctumClot",
              clotReward = role
            })
            if J.test(potion) then
              J.set(f, "lowerClotPlaced", true)
            else
              J.set(f, "clotsPlaced", true)
            end
          end
        end
      end
    end
    for _, _t155 in J.iter(F.finalOrbSeats) do
      local p = _t155
      local t = J.get(g, p)
      if J.test(J.andThen(t.kind == "orb", function()
        return J.get(J.get(g, t.mentorSeat), "kind") == "sanctumClot"
      end)) then
        do
          local seat = H.firstOrbSeat(f, p, nil, true)
          if J.test(seat == nil) then
            J.set(t, "mentorSeat", nil)
          else
            J.set(t, "mentorSeat", seat)
          end
        end
      end
    end
  end
  
  function F.placeDeepLoot(s)
    local cfg = H.Magic.config
    for _, _t56 in J.iter(s.floors) do
      local f = _t56
      do
        local row = J.get(cfg.distribution.floors, f.index)
        if not J.test(J.orElse(J.orElse(J.orElse(not J.test(row), function()
          return row.roadBook == nil
        end), function()
          return f.terminalRoom
        end), function()
          return f.deepLootPlaced
        end)) then
          local g = f.grid
          local sites = J.array({})
          local body = J.andThen(row.remains ~= "none", function()
            return not J.test(J.method_some(g, function(t)
              return J.orElse(t.kind == row.remains, function()
                return J.get(J.get(t, "visit"), "kind") == row.remains
              end)
            end))
          end)
          local books = J.get(J.method_filter(g, function(t)
            return J.orElse(t.kind == "book", function()
              return J.get(J.get(t, "drop"), "kind") == "book"
            end)
          end), "length")
          local spell = J.andThen(J.andThen(J.andThen(row.roadBook, function()
            return not J.test(books)
          end), function()
            return J.lt(J.orElse(f.booksFound, function()
              return 0
            end), cfg.depth.floorBookLimit)
          end), function()
            return J.method_find(cfg.recipes, function(r)
              return J.andThen(J.andThen(J.gt(J.get(cfg.distribution.rewards.bookWeight, r.id), 0), function()
                return J.le(H.treasure.bookFloor(r), f.index)
              end), function()
                return H.treasure.worldRecipe(r)
              end)
            end)
          end)
          do
            local p = 0
            while J.test(J.lt(p, 64)) do
              do
                local t = J.get(g, p)
                if not J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(t.kind ~= "empty", function()
                  return J.get(J.Object_keys(t), "length") ~= 1
                end), function()
                  return p == f.start
                end), function()
                  return p == f.exit
                end), function()
                  return J.andThen(s.floor == f.index, function()
                    return s.pos == p
                  end)
                end), function()
                  return H.actorAnchor(g, p) ~= p
                end), function()
                  return J.ge(H.rules.coveringBoss(g, p), 0)
                end), function()
                  return H.treasure.reserved(f, p)
                end), function()
                  return J.method_some(g, function(o)
                    return o.mentorSeat == p
                  end)
                end)) then
                  local sides = H.neighbors(p)
                  local score = J.add(J.add((function()
                    if J.test((function()
                      local obj = J.get(f, "route")
                      if J.present(obj) then
                        return J.method_includes(obj, p)
                      end
                    end)()) then
                      return 0
                    else
                      return 100
                    end
                  end)(), (function()
                    if J.test(J.method_some(sides, function(n)
                      return J.orElse(J.orElse(J.get(g, n).kind == "door", function()
                        return J.get(g, n).kind == "up"
                      end), function()
                        return J.get(g, n).kind == "down"
                      end)
                    end)) then
                      return 0
                    else
                      return 40
                    end
                  end)()), J.rem(J.add(J.add(J.mul(p, 37), J.mul(f.index, 17)), s.seed), 31))
                  do
                    local _ = J.method_push(sites, {p = p, score = score})
                  end
                end
              end
              p = J.add(p, 1)
            end
          end
          do
            local _ = J.method_sort(sites, function(a, b)
              return J.sub(b.score, a.score)
            end)
          end
          if J.test(body) then
            if J.test(not J.test(J.get(sites, "length"))) then
              goto lbl_240
            end
            local pos = J.method_shift(sites).p
            J.set(g, pos, (function()
              if J.test(row.remains == "karlLetter") then
                return {kind = "karlLetter", lootOnly = true}
              else
                return {kind = "fallenHero"}
              end
            end)())
            for _, _t60 in J.iter(sites) do
              local site = _t60
              if J.test(J.method_includes(H.neighbors(pos), site.p)) then
                J.set(site, "score", J.sub(site.score, 200))
              end
            end
            local _ = J.method_sort(sites, function(a, b)
              return J.sub(b.score, a.score)
            end)
          end
          if J.test(spell) then
            if J.test(not J.test(J.get(sites, "length"))) then
              goto lbl_240
            end
            J.set(g, J.get(sites, 0).p, {
              kind = "book",
              book = spell.id
            })
          end
          J.set(f, "deepLootPlaced", true)
        end
      end
      ::lbl_240::
    end
  end
  
  function F.placeSanctumClots(s)
    for _, _t49 in J.iter(s.floors) do
      local f = _t49
      if J.test(f.terminalRoom == "blood") then
        do
          local _ = F.fitSanctumGateWalls(s, f)
        end
        local _ = F.placeFinalClots(s, f)
      else
        do
          local deep = J.method_includes(J.array({
            25,
            27,
            28
          }), f.index)
          local restore = J.andThen(deep, function()
            return not J.test(H.planningLayout())
          end)
          if not J.test(J.orElse(J.orElse(J.orElse(f.clotsPlaced, function()
            return f.twinGallery
          end), function()
            return f.terminalRoom
          end), function()
            return not J.test(J.orElse(deep, function()
              return J.andThen(J.ge(f.index, 20), function()
                return J.le(f.index, 23)
              end)
            end))
          end)) then
            local g = f.grid
            local sites = J.array({})
            local picked = J.array({})
            local random = H.rng(J.add(s.seed, J.mul(f.index, 7919)))
            
            local function near(a, b)
              return J.add(J.Math_abs(J.sub(J.rem(a, 8), J.rem(b, 8))), J.Math_abs(J.sub(J.shr(a, 3), J.shr(b, 3))))
            end
            
            local function passage(t)
              return not J.test(J.method_includes(J.array({
                "wall",
                "door",
                "sanctumClot",
                "ironMaiden"
              }), t.kind))
            end
            
            do
              local p = (function()
                if J.test(restore) then
                  return 0
                else
                  return 9
                end
              end)()
              while J.test(J.lt(p, (function()
                if J.test(restore) then
                  return 64
                else
                  return 55
                end
              end)())) do
                do
                  local t = J.get(g, p)
                  if not J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.andThen(not J.test(restore), function()
                    return J.orElse(not J.test(J.rem(p, 8)), function()
                      return J.rem(p, 8) == 7
                    end)
                  end), function()
                    return J.lt(near(p, f.start), 2)
                  end), function()
                    return J.lt(near(p, f.exit), 2)
                  end), function()
                    return J.get(J.Object_keys(t), "length") ~= 1
                  end), function()
                    return J.andThen(s.floor == f.index, function()
                      return s.pos == p
                    end)
                  end), function()
                    return J.ge(H.rules.coveringBoss(g, p), 0)
                  end)) then
                    local sides = H.neighbors(p)
                    if not J.test(J.method_some(sides, function(n)
                      return J.orElse(J.orElse(J.orElse(J.get(g, n).rail, function()
                        return J.get(g, n).kind == "door"
                      end), function()
                        return J.get(g, n).openGate
                      end), function()
                        return J.get(g, n).prisonGate
                      end)
                    end)) and not J.test(J.andThen(deep, function()
                      return J.orElse(H.treasure.reserved(f, p), function()
                        return J.method_some(g, function(o)
                          return o.mentorSeat == p
                        end)
                      end)
                    end)) then
                      local mouths = J.method_filter(sides, function(n)
                        return passage(J.get(g, n))
                      end)
                      if not J.test(J.orElse(not J.test(J.get(mouths, "length")), function()
                        return not J.test(J.method_some(mouths, function(n)
                          return J.andThen(H.actorAnchor(g, n) == n, function()
                            return not J.test(J.method_has(H.standingActors, J.get(g, n).kind))
                          end)
                        end))
                      end)) then
                        if J.test(t.kind == "wall") then
                          if J.test(not J.test(H.planningLayout())) or J.test(J.orElse(not J.test(F.keepsDoorsClosed(f, p)), function()
                            return J.method_some(sides, function(n)
                              return J.method_some(H.neighbors(n), function(q)
                                return J.andThen(J.andThen(J.get(g, q).kind == "door", function()
                                  return J.shr(q, 3) == J.shr(n, 3)
                                end), function()
                                  return J.get(g, n).kind == "wall"
                                end)
                              end)
                            end)
                          end)) then
                            goto lbl_221
                          end
                        else
                        end
                        if not J.test(J.orElse(J.orElse(J.orElse(t.kind ~= "empty", function()
                          return (function()
                            local obj = J.get(f, "route")
                            if J.present(obj) then
                              return J.method_includes(obj, p)
                            end
                          end)()
                        end), function()
                          return H.treasure.reserved(f, p)
                        end), function()
                          return J.andThen(not J.test(restore), function()
                            return J.lt(J.get(mouths, "length"), 2)
                          end)
                        end)) and not J.test(J.andThen(deep, function()
                          return not J.test(J.method_some(mouths, function(n)
                            return J.andThen(J.andThen(not J.test(J.method_includes(J.array({
                              "up",
                              "down",
                              "enemy",
                              "sealedChest"
                            }), J.get(g, n).kind)), function()
                              return not J.test(J.method_has(H.standingActors, J.get(g, n).kind))
                            end), function()
                              return H.actorAnchor(g, n) == n
                            end)
                          end))
                        end)) then
                          local weight = (function()
                            if J.test(deep) then
                              return J.Math_floor(J.mul(random(), 512))
                            else
                              return J.add(J.mul(J.get(mouths, "length"), 100), J.rem(J.add(J.mul(p, 37), J.mul(f.index, 23)), 71))
                            end
                          end)()
                          do
                            local _ = J.method_push(sites, {
                              p = p,
                              score = J.add((function()
                                if J.test(t.kind == "wall") then
                                  return 1000
                                else
                                  return 0
                                end
                              end)(), weight)
                            })
                          end
                        end
                      end
                    end
                  end
                end
                ::lbl_221::
                p = J.add(p, 1)
              end
            end
            for _, _t53 in J.iter(J.method_sort(sites, function(a, b)
              return J.sub(b.score, a.score)
            end)) do
              local _t54 = _t53
              local p = J.get(_t54, "p")
              if not J.test(J.method_some(picked, function(q)
                return J.lt(near(p, q), 3)
              end)) then
                J.set(g, p, {
                  kind = "sanctumClot"
                })
                do
                  local _ = J.method_push(picked, p)
                end
                if J.test(J.get(picked, "length") == 2) then
                  break
                end
              end
            end
            J.set(f, "clotsPlaced", true)
          end
        end
      end
    end
  end
  
  function F.placeGrimmWriting(s)
    local f = J.get(s.floors, 0)
    local g = f.grid
    local body = J.method_findIndex(g, function(t)
      return t.kind == "fallenHero"
    end)
    if J.test(J.lt(body, 0)) then
      return false
    end
    local near = H.neighbors(body)
    local existing = J.method_find(near, function(p)
      return J.get(g, p).kind == "bloodWriting"
    end)
    local saved = J.method_find(g, function(t)
      return t.kind == "bloodWriting"
    end)
    if J.test(J.andThen(existing ~= nil, function()
      return J.get(J.get(J.get(f, "groundBlood"), 0), "p") == existing
    end)) then
      return true
    end
    local protectedSeats = J.newSet(J.concat(J.array({
      f.start
    }), J.array({
      f.exit
    }), J.array({
      f.encounterEntry
    }), J.array({
      J.get(J.get(f, "openingLessonRoute"), "orb")
    }), J.method_map(g, function(t)
      return t.mentorSeat
    end), J.method_slice(f.route, 0, 3)))
    
    local function free(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(J.method_has(protectedSeats, p)), function()
        return not J.test(H.treasure.reserved(f, p))
      end), function()
        return not J.test(J.get(g, p).decoration)
      end), function()
        return not J.test(J.get(g, p).landing)
      end), function()
        return not J.test(J.get(g, p).openGate)
      end), function()
        return not J.test(J.get(g, p).approaches)
      end), function()
        return not J.test(J.get(g, p).prisonGate)
      end), function()
        return not J.test(J.get(g, p).rail)
      end)
    end
    
    local function plain(p)
      return J.andThen(free(p), function()
        return J.get(g, p).kind == "empty"
      end)
    end
    
    local function loose(p)
      return J.andThen(free(p), function()
        return J.method_includes(J.array({
          "orb",
          "potion",
          "gem",
          "book",
          "woodChest",
          "goldChest",
          "sealedChest",
          "soulFragment",
          "key",
          "orbCase"
        }), J.get(g, p).kind)
      end)
    end
    
    local function pass(p)
      return J.andThen(not J.test(J.method_includes(J.array({
        "wall",
        "door",
        "enemy",
        "up",
        "down"
      }), J.get(g, p).kind)), function()
        return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
      end)
    end
    
    local room = H.floorRegion(body, pass)
    
    local function shelf(p)
      return J.andThen(J.andThen(free(p), function()
        return H.plannedWall(J.get(g, p))
      end), function()
        return J.get(J.method_filter(H.neighbors(p), function(n)
          return J.get(g, n).kind ~= "wall"
        end), "length") == 1
      end)
    end
    
    local seat = J.coalesce(existing, function()
      return J.method_find(near, plain)
    end)
    if J.test(seat == nil) then
      local from = J.method_find(near, loose)
      if J.test(from ~= nil) then
        local function safe(p)
          return J.orElse(J.orElse(p ~= s.pos, function()
            return s.floor ~= 0
          end), function()
            return s.inOwlPrison
          end)
        end
        
        local area = H.floorRegion(body, function(p)
          return J.orElse(pass(p), function()
            return J.get(g, p).kind == "enemy"
          end)
        end)
        
        local function spare(region)
          return J.coalesce(J.method_find(J.concat(region), function(p)
            return J.andThen(safe(p), function()
              return plain(p)
            end)
          end), function()
            return J.method_find(J.method_flatMap(J.concat(region), H.neighbors), function(p)
              return J.andThen(safe(p), function()
                return shelf(p)
              end)
            end)
          end)
        end
        
        local function back()
          return H.floorRegion(body, function(p)
            return J.andThen(p ~= J.get(J.get(f, "openingLessonRoute"), "guard"), function()
              return J.orElse(J.orElse(pass(p), function()
                return J.get(g, p).kind == "enemy"
              end), function()
                return J.andThen(J.get(g, p).kind == "door", function()
                  return J.method_includes(f.route, p)
                end)
              end)
            end)
          end)
        end
        
        local place = J.coalesce(J.coalesce(spare(room), function()
          return spare(area)
        end), function()
          return spare(back())
        end)
        if J.test(place ~= nil) then
          J.set(g, place, J.get(g, from))
          seat = from
        end
      end
    end
    if not J.present(seat) then
      seat = J.method_find(near, shelf)
    end
    if J.test(seat == nil) then
      return false
    end
    for _, _t1 in J.iter(J.method_entries(g)) do
      local _t2 = _t1
      local p = J.get(_t2, 0)
      local t = J.get(_t2, 1)
      if J.test(J.andThen(t.kind == "bloodWriting", function()
        return p ~= seat
      end)) then
        J.set(g, p, {kind = "empty"})
      end
    end
    J.set(g, seat, (function()
      if J.test(existing == seat) then
        return J.get(g, seat)
      else
        return J.coalesce(saved, function()
          return {
            kind = "bloodWriting"
          }
        end)
      end
    end)())
    local marks = J.coalesce(f.groundBlood, function()
      return H.createFloorBlood(s.seed, f)
    end)
    J.set(f, "groundBlood", J.concat(J.array({
      (function()
        local result = {}
        J.copyInto(result, J.orElse(J.get(marks, 0), function()
          return {art = 0, flip = false}
        end))
        result.p = seat
        result.dx = 36
        result.dy = 36
        return result
      end)()
    }), J.method_filter(J.method_slice(marks, 1), function(m)
      return m.p ~= seat
    end)))
    return true
  end
  
  function F.planKeyRooms(f)
    local depth = J.add(f.index, 1)
    local g = f.grid
    local doors = J.method_flatMap(g, function(t, p)
      return (function()
        if J.test(t.kind == "door") then
          return J.array({p})
        else
          return J.array({})
        end
      end)()
    end)
    local sides = J.method_filter(doors, function(p)
      return J.andThen(not J.test(J.get(g, p).routeLock), function()
        return not J.test(J.get(g, p).prisonGate)
      end)
    end)
    local main = J.method_filter(doors, function(p)
      return J.get(g, p).routeLock
    end)
    
    local function region(open)
      return H.floorRegion(J.get(f.route, 1), function(p)
        return J.andThen(J.andThen(J.andThen(not J.test(H.floorEnd(f, p)), function()
          return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
        end), function()
          return J.get(g, p).kind ~= "wall"
        end), function()
          return J.orElse(J.get(g, p).kind ~= "door", function()
            return p == open
          end)
        end)
      end)
    end
    
    local front = region(-J.num(1))
    
    local function behind(p)
      return J.method_filter(J.concat(region(p)), function(n)
        return J.andThen(n ~= p, function()
          return not J.test(J.method_has(front, n))
        end)
      end)
    end
    
    local fixed = J.newSet(J.method_map(g, function(t)
      return t.mentorSeat
    end))
    
    local function loose(p)
      return J.andThen(J.andThen(not J.test(J.method_has(fixed, p)), function()
        return J.lt(H.rules.coveringBoss(g, p), 0)
      end), function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end)
    end
    
    local function empty(p)
      return J.andThen(loose(p), function()
        return J.get(g, p).kind == "empty"
      end)
    end
    
    local function seats(room)
      return J.method_concat(J.method_filter(room, empty), J.method_filter(room, function(p)
        return J.andThen(loose(p), function()
          return J.get(g, p).kind == "potion"
        end)
      end))
    end
    
    if J.test(J.andThen(J.andThen(J.andThen(J.method_includes(J.array({
      4,
      10,
      16
    }), depth), function()
      return J.get(sides, "length") == 2
    end), function()
      return J.get(main, "length") == 1
    end), function()
      return J.method_every(sides, function(p)
        return not J.test(J.get(g, p).returnLock)
      end)
    end)) then
      for _, _t136 in J.iter(sides) do
        local p = _t136
        J.set(g, p, (function()
          local result = {}
          J.copyInto(result, J.get(g, p))
          result.color = "gold"
          return result
        end)())
      end
    end
    if J.test(J.andThen(J.method_includes(J.array({
      2,
      6,
      9,
      14,
      20,
      22,
      24
    }), depth), function()
      return J.get(main, "length") == 2
    end)) then
      local first = J.coalesce(J.method_find(main, function(p)
        return J.method_some(behind(p), function(n)
          return J.get(g, n).kind == "lever"
        end)
      end), function()
        return J.method_find(main, function(p)
          return J.method_some(main, function(q)
            return J.andThen(J.andThen(q ~= p, function()
              return J.method_some(H.neighbors(q), function(n)
                return J.method_has(region(p), n)
              end)
            end), function()
              return not J.test(J.method_some(H.neighbors(q), function(n)
                return J.method_has(front, n)
              end))
            end)
          end)
        end)
      end)
      local second = J.method_find(main, function(p)
        return p ~= first
      end)
      local keys = J.method_filter(J.concat(front), function(p)
        return J.andThen(J.andThen(J.get(g, p).kind == "key", function()
          return J.get(g, p).color == "gold"
        end), function()
          return J.get(J.Object_keys(J.get(g, p)), "length") == 2
        end)
      end)
      local target = (function()
        if J.test(first == nil) then
          return nil
        else
          return J.method_at(seats(behind(first)), 0)
        end
      end)()
      if J.test(J.andThen(J.andThen(target ~= nil, function()
        return J.ge(J.get(keys, "length"), 2)
      end), function()
        return J.method_every(main, function(p)
          return J.get(g, p).color == "gold"
        end)
      end)) then
        do
          local color = (function()
            if J.test(J.method_includes(J.array({9, 20}), depth)) then
              return "gold"
            else
              return "blood"
            end
          end)()
          J.set(g, J.method_at(keys, -J.num(1)), J.get(g, target))
          J.set(g, target, {kind = "key", color = color})
          J.set(g, second, (function()
            local result = {}
            J.copyInto(result, J.get(g, second))
            result.color = color
            return result
          end)())
        end
      end
    end
    if J.test(J.orElse(not J.test(J.method_includes(J.array({
      9,
      20,
      H.mabelBattleFloor
    }), depth)), function()
      return J.lt(J.get(J.method_filter(doors, function(p)
        return J.get(g, p).color == "gold"
      end), "length"), 2)
    end)) then
      return nil
    end
    local gate = J.method_find(sides, function(p)
      return (function()
        if J.test(depth == H.mabelBattleFloor) then
          return J.get(g, p).color == "blood"
        else
          return J.get(g, p).returnLock
        end
      end)()
    end)
    if J.test(gate == nil) then
      return nil
    end
    local room = behind(gate)
    local spots = J.method_slice(seats(room), 0, 2)
    local space = J.method_filter(J.concat(front), empty)
    if J.test(not J.test(J.get(spots, "length"))) then
      local orb = J.method_find(room, function(p)
        return J.andThen(J.andThen(J.andThen(J.get(g, p).kind == "orb", function()
          return not J.test(J.get(g, p).guardSupply)
        end), function()
          return not J.test(J.get(g, p).vaultLoot)
        end), function()
          return not J.test(J.get(g, p).prisonLoot)
        end)
      end)
      if J.test(orb == nil) then
        return nil
      end
      local to = J.method_find(space, function(p)
        return H.firstOrbSeat(f, p, nil, true) ~= nil
      end)
      if J.test(to == nil) then
        return nil
      end
      J.set(g, to, (function()
        local result = {}
        J.copyInto(result, J.get(g, orb))
        result.mentorSeat = H.firstOrbSeat(f, to, nil, true)
        return result
      end)())
      do
        local _ = J.method_push(spots, orb)
      end
    end
    if J.test(J.gt(J.get(J.method_filter(spots, function(p)
      return J.get(g, p).kind == "potion"
    end), "length"), J.get(space, "length"))) then
      return nil
    end
    J.set(g, gate, (function()
      local result = {}
      J.copyInto(result, J.get(g, gate))
      result.color = "blue"
      result.keyExchange = true
      return result
    end)())
    if J.test(J.get(spots, "length") == 1) then
      J.set(J.get(g, gate), "spareKeyOrigin", J.get(spots, 0))
    end
    for _, _t138 in J.iter(spots) do
      local p = _t138
      if J.test(J.get(g, p).kind == "potion") then
        J.set(g, J.method_shift(space), J.get(g, p))
      end
      J.set(g, p, {kind = "key", color = "gold"})
    end
  end
  
  function F.prepareKeyRooms(s, visited)
    if J.test(s.keyRoomVersion) then
      return nil
    end
    for _, _t24 in J.iter(s.floors) do
      local f = _t24
      if not J.test(J.orElse(J.orElse(J.orElse(J.le(f.index, visited), function()
        return f.gateOpen
      end), function()
        return f.campLit
      end), function()
        return not J.test(J.method_includes(J.array({
          2,
          4,
          6,
          9,
          10,
          14,
          16,
          20,
          22,
          24,
          25
        }), J.add(f.index, 1)))
      end)) then
        do
          local candidate = (function()
            local result = {}
            J.copyInto(result, f)
            result.grid = J.method_slice(f.grid)
            return result
          end)()
          do
            local _ = F.planKeyRooms(candidate)
          end
          if J.test(H.treasure.routePossible(candidate, {})) then
            J.set(f, "grid", candidate.grid)
          end
        end
      end
    end
    J.set(s, "keyRoomVersion", 1)
  end
  
  function F.keepsDoorsClosed(f, p)
    local mouths = J.method_filter(H.neighbors(p), function(n)
      return not J.test(J.method_includes(J.array({"wall", "door"}), J.get(f.grid, n).kind))
    end)
    return J.method_every(J.method_slice(mouths, 1), function(n)
      return H.path(f.grid, J.get(mouths, 0), n, function(t)
        return J.andThen(t.kind ~= "wall", function()
          return t.kind ~= "door"
        end)
      end)
    end)
  end
  
  function F.npcTerrainSeat(f, p, near)
    if near == nil then
      near = J.method_filter(H.neighbors(p), function(n)
        return J.get(f.grid, n).kind ~= "wall"
      end)
    end
    local g = f.grid
    
    local function floor(n)
      return J.andThen(J.andThen(J.andThen(not J.test(H.floorEnd(f, n)), function()
        return J.get(g, n).kind ~= "door"
      end), function()
        return not J.test(J.get(g, n).prisonGate)
      end), function()
        return not J.test(J.get(g, n).openGate)
      end)
    end
    
    if J.test(J.orElse(not J.test(J.get(near, "length")), function()
      return J.method_some(near, function(n)
        return not J.test(floor(n))
      end)
    end)) then
      return false
    end
    if J.test(J.get(near, "length") == 1) then
      return true
    end
    local room = H.floorRegion(J.get(near, 0), function(n)
      return J.andThen(J.andThen(J.andThen(J.andThen(n ~= p, function()
        return J.le(J.Math_abs(J.sub(J.rem(n, F.N), J.rem(p, F.N))), 1)
      end), function()
        return J.le(J.Math_abs(J.sub(J.shr(n, 3), J.shr(p, 3))), 1)
      end), function()
        return J.get(g, n).kind ~= "wall"
      end), function()
        return floor(n)
      end)
    end)
    return J.method_every(near, function(n)
      return J.method_has(room, n)
    end)
  end
  
  function F.isSoulGuard(tile)
    return J.andThen(tile.kind == "enemy", function()
      return tile.type == "yellowSoul"
    end)
  end
  
  function F.shapeTwentyThirdFloor(s)
    local put, seat, f, old, locks, main, side, g, route, moved, stock, next
    
    function put(p, q)
      if J.test(J.looseEqual(p, J.null)) then
        return nil
      end
      local t = (function()
        J.set(g, q, (function()
          local result = {}
          J.copyInto(result, J.get(old, p))
          return result
        end)())
        return J.get(g, q)
      end)()
      J.set(t, "landing", nil)
      J.set(t, "carved", nil)
      J.set(t, "mentorSeat", nil)
      do
        local _ = J.method_set(moved, p, q)
      end
    end
    
    function seat(test, spots)
      for _, _t32 in J.iter(stock) do
        local p = _t32
        if not J.test(J.orElse(J.method_has(moved, p), function()
          return not J.test(test(J.get(old, p)))
        end)) then
          do
            local q = J.method_find(spots, function(n)
              return J.andThen(J.andThen(J.get(g, n).kind == "empty", function()
                return not J.test(J.get(g, n).landing)
              end), function()
                return not J.test(J.get(g, n).openGate)
              end)
            end)
            if J.test(q == nil) then
              break
            end
            local _ = put(p, q)
          end
        end
      end
    end
    
    f = J.get(s.floors, 22)
    if J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(not J.test(f), function()
      return f.twinGallery
    end), function()
      return f.wineStory
    end), function()
      return f.terminalRoom
    end), function()
      return f.bossRoom
    end), function()
      return f.vaultRoom
    end), function()
      return J.get(J.get(s, "activeBattle"), "floor") == 22
    end), function()
      return J.andThen(s.floor == 22, function()
        return s.pendingChestReward
      end)
    end)) then
      return nil
    end
    old = f.grid
    if J.test(J.orElse(J.orElse(J.get(old, f.start).kind ~= "down", function()
      return J.get(old, f.exit).kind ~= "up"
    end), function()
      return J.method_some(old, function(t)
        return J.orElse(J.orElse(t.visit, function()
          return t.guardian
        end), function()
          return J.method_has(H.standingActors, t.kind)
        end)
      end)
    end)) then
      return nil
    end
    locks = J.method_flatMap(old, function(t, p)
      return (function()
        if J.test(J.orElse(t.kind == "door", function()
          return t.openGate
        end)) then
          return J.array({p})
        else
          return J.array({})
        end
      end)()
    end)
    main = J.method_find(locks, function(p)
      return J.orElse(J.get(old, p).routeLock, function()
        return J.method_includes(f.route, p)
      end)
    end)
    side = J.method_find(locks, function(p)
      return p ~= main
    end)
    if J.test(J.gt(J.get(locks, "length"), 2)) then
      return nil
    end
    g = F.terminalGrid(J.array({
      "........",
      "#.#.##.#",
      "..#..#..",
      "#.#..#.#",
      "..#..#..",
      "#.####.#",
      "...##...",
      "..####.."
    }))
    route = J.array({
      0,
      1,
      9,
      17,
      25,
      33,
      41,
      49,
      57,
      56
    })
    J.set(J.get(g, 1), "landing", (function()
      J.set(J.get(g, 57), "landing", true)
      return J.get(g, 57).landing
    end)())
    moved = J.newMap()
    stock = J.method_flatMap(old, function(t, p)
      return (function()
        if J.test(J.orElse(t.kind == "wall", function()
          return J.andThen(t.kind == "empty", function()
            return not J.test(t.openGate)
          end)
        end)) then
          return J.array({})
        else
          return J.array({p})
        end
      end)()
    end)
    do
      local _ = put(f.start, 0)
    end
    do
      local _ = put(f.exit, 56)
    end
    do
      local _ = put(main, 25)
    end
    do
      local _ = put(side, 11)
    end
    do
      local _ = seat(function(t)
        return t.kind == "campfire"
      end, J.array({7}))
    end
    do
      local _ = seat(function(t)
        return t.kind == "lever"
      end, J.array({63}))
    end
    do
      local _ = seat(function(t)
        return J.orElse(J.orElse(t.gateKey, function()
          return t.kind == "key"
        end), function()
          return J.get(J.get(t, "drop"), "kind") == "key"
        end)
      end, J.array({
        30,
        14,
        17,
        6,
        2
      }))
    end
    do
      local _ = seat(function(t)
        return t.kind == "enemy"
      end, J.array({
        19,
        33,
        46,
        27,
        9,
        14,
        41,
        22
      }))
    end
    do
      local _ = seat(function(t)
        return J.orElse(J.orElse(J.method_endsWith(t.kind, "Chest"), function()
          return t.kind == "book"
        end), function()
          return t.kind == "orbCase"
        end)
      end, J.array({
        35,
        36,
        28,
        20
      }))
    end
    do
      local _ = seat(function(t)
        return t.kind == "gem"
      end, J.array({
        36,
        28,
        50,
        53
      }))
    end
    do
      local _ = seat(function(t)
        return t.kind == "potion"
      end, J.array({
        16,
        23,
        55
      }))
    end
    do
      local _ = seat(function()
        return true
      end, J.array({
        20,
        2,
        5,
        32,
        39,
        17,
        22,
        48,
        54,
        4,
        3,
        6,
        9,
        14,
        41,
        49,
        38,
        50,
        53,
        27,
        28,
        35,
        36,
        16,
        23,
        55,
        7,
        63
      }))
    end
    if J.test(J.orElse(J.get(moved, "size") ~= J.get(stock, "length"), function()
      return J.method_some(g, function(t, p)
        return J.andThen(t.kind == "enemy", function()
          return not J.test(H.rules.enemyFits(g, p, t.type, p))
        end)
      end)
    end)) then
      return nil
    end
    next = (function()
      local result = {}
      J.copyInto(result, f)
      result.grid = g
      result.start = 0
      result.exit = 56
      result.route = route
      result.leverBranch = true
      result.twinGallery = true
      return result
    end)()
    for _, _t35 in J.iter(J.method_entries(g)) do
      local _t36 = _t35
      local p = J.get(_t36, 0)
      local t = J.get(_t36, 1)
      if J.test(t.kind == "orb") then
        J.set(t, "mentorSeat", H.firstOrbSeat(next, p, nil, true))
      end
      if J.test(J.get(J.get(t, "drop"), "kind") == "orb") then
        J.set(t, "drop", (function()
          local result = {}
          J.copyInto(result, t.drop)
          result.mentorSeat = H.firstOrbSeat(next, p, nil, true)
          return result
        end)())
      end
    end
    if J.test(s.floor == 22) then
      J.set(s, "pos", J.coalesce(J.method_get(moved, s.pos), function()
        return (function()
          if J.test(s.pos == J.method_at(f.route, -J.num(2))) then
            return 57
          else
            return 1
          end
        end)()
      end))
    end
    J.set(next, "groundBlood", J.method_filter(J.orElse(f.groundBlood, function()
      return J.array({})
    end), function(mark)
      return J.get(J.get(g, mark.p), "kind") ~= "wall"
    end))
    do
      local _ = J.Object_assign(f, next)
    end
  end
  
  function F.prepareFifthHall(s, f)
    local assign, old, moved, g, guest, writing, gates, main, side, inventory, put, lever, seats
    
    function assign(test, choices)
      for _, _t96 in J.iter(inventory) do
        local p = _t96
        if not J.test(J.orElse(J.method_has(moved, p), function()
          return not J.test(test(J.get(old, p)))
        end)) then
          do
            local at = J.method_find(choices, function(q)
              return J.andThen(J.andThen(J.get(g, q).kind == "empty", function()
                return not J.test(J.get(g, q).decoration)
              end), function()
                return not J.test(J.get(g, q).visit)
              end)
            end)
            if J.test(J.looseEqual(at, J.null)) then
              break
            end
            local _ = put(p, at)
          end
        end
      end
    end
    
    if J.test(J.orElse(J.orElse(f.fifthHall, function()
      return f.terminalRoom
    end), function()
      return f.bossRoom
    end)) then
      return nil
    end
    if J.test(J.orElse(J.get(J.get(s, "activeBattle"), "floor") == f.index, function()
      return J.andThen(s.floor == f.index, function()
        return s.pendingChestReward
      end)
    end)) then
      return nil
    end
    old = f.grid
    moved = J.newMap()
    g = J.Array_from(F.fifthPlan, function(c)
      return {
        kind = (function()
          if J.test(c == "#") then
            return "wall"
          else
            return "empty"
          end
        end)()
      }
    end)
    guest = J.method_findIndex(old, function(t)
      return t.fifthVisit
    end)
    writing = J.method_findIndex(old, function(t)
      return J.orElse(t.visit, function()
        return t
      end).fragment == "warning5"
    end)
    gates = J.method_flatMap(old, function(t, p)
      return (function()
        if J.test(J.orElse(t.kind == "door", function()
          return t.openGate
        end)) then
          return J.array({p})
        else
          return J.array({})
        end
      end)()
    end)
    main = J.coalesce(J.coalesce(J.method_find(gates, function(p)
      return J.method_includes(f.route, p)
    end), function()
      return J.method_find(gates, function(p)
        return J.get(old, p).routeLock
      end)
    end), function()
      return J.get(gates, 0)
    end)
    side = J.method_find(gates, function(p)
      return p ~= main
    end)
    inventory = J.method_flatMap(old, function(t, p)
      return (function()
        if J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(p == f.start, function()
          return p == f.exit
        end), function()
          return p == guest
        end), function()
          return p == writing
        end), function()
          return J.method_includes(gates, p)
        end), function()
          return t.kind == "wall"
        end), function()
          return J.andThen(J.andThen(t.kind == "empty", function()
            return not J.test(t.decoration)
          end), function()
            return not J.test(t.visit)
          end)
        end)) then
          return J.array({})
        else
          return J.array({p})
        end
      end)()
    end)
    if J.test(J.orElse(J.gt(J.get(gates, "length"), 2), function()
      return J.get(J.get(old, f.exit), "kind") ~= "up"
    end)) then
      return nil
    end
    
    function put(from, to)
      if J.test(J.orElse(J.looseEqual(from, J.null), function()
        return J.lt(from, 0)
      end)) then
        return nil
      end
      J.set(g, to, (function()
        local result = {}
        J.copyInto(result, J.get(old, from))
        return result
      end)())
      J.set(J.get(g, to), "landing", nil)
      J.set(J.get(g, to), "mentorSeat", nil)
      do
        local _ = J.method_set(moved, from, to)
      end
    end
    
    do
      local _ = put(f.start, 0)
    end
    do
      local _ = put(f.exit, 47)
    end
    do
      local _ = put(main, 34)
    end
    do
      local _ = put(side, 22)
    end
    J.set(J.get(g, 1), "landing", (function()
      J.set(J.get(g, 46), "landing", true)
      return J.get(g, 46).landing
    end)())
    if J.test(H.rules.npcEventEnabled(H.Magic.config, "mabelRest", J.add(f.index, 1), "mabelFive")) then
      J.set(g, 51, {kind = "mabelRest", fifthVisit = true})
    end
    J.set(g, 54, {
      kind = "bloodWriting",
      fragment = "warning5",
      inspectOnly = true,
      writingRead = not J.test(not J.test(J.get(J.orElse(J.get(J.get(old, writing), "visit"), function()
        return J.get(old, writing)
      end), "writingRead")))
    })
    lever = (function()
      if J.test(J.get(J.get(old, side), "routeLock")) then
        return 5
      else
        return 56
      end
    end)()
    seats = J.array({
      10,
      24,
      18,
      26,
      30,
      14,
      7,
      56,
      5,
      31,
      13,
      15,
      16,
      40,
      2,
      11,
      17,
      27,
      32,
      48,
      3,
      28,
      29,
      6,
      9
    })
    do
      local _ = assign(F.isSoulGuard, J.array({61}))
    end
    do
      local _ = assign(function(t)
        return J.andThen(t.kind == "orb", function()
          return not J.test(t.guardSupply)
        end)
      end, J.array({45}))
    end
    do
      local _ = assign(function(t)
        return J.andThen(J.andThen(t.kind == "orb", function()
          return not J.test(t.guardSupply)
        end), function()
          return t.element ~= J.get(g, 45).element
        end)
      end, J.array({58}))
    end
    do
      local _ = assign(function(t)
        return J.andThen(t.kind == "orb", function()
          return not J.test(t.guardSupply)
        end)
      end, J.array({58}))
    end
    if J.test(J.method_some(inventory, function(p)
      return J.get(old, p).kind == "woodChest"
    end)) then
      J.set(g, 62, {kind = "empty"})
      local _ = assign(function(t)
        return t.kind == "woodChest"
      end, J.array({62}))
    end
    do
      local _ = assign(function(t)
        return t.kind == "lever"
      end, J.array({lever}))
    end
    do
      local _ = assign(function(t)
        return J.orElse(J.orElse(t.gateKey, function()
          return t.kind == "key"
        end), function()
          return J.get(J.get(t, "drop"), "kind") == "key"
        end)
      end, J.array({
        10,
        24,
        27,
        18,
        16,
        32
      }))
    end
    do
      local _ = assign(function(t)
        return t.kind == "spring"
      end, J.array({31}))
    end
    do
      local _ = assign(function(t)
        return t.kind == "sealedChest"
      end, J.array({7}))
    end
    do
      local _ = assign(function(t)
        return t.kind == "goldChest"
      end, J.array({
        (function()
          if J.test(lever == 5) then
            return 56
          else
            return 5
          end
        end)()
      }))
    end
    do
      local _ = assign(function(t)
        return t.sealedGuard
      end, J.array({14}))
    end
    do
      local _ = assign(function(t)
        return t.storyEye
      end, J.array({26}))
    end
    do
      local _ = assign(function(t)
        return t.kind == "enemy"
      end, J.array({
        30,
        18,
        40,
        11,
        16,
        14,
        29,
        48,
        3,
        6
      }))
    end
    do
      local _ = assign(function()
        return true
      end, seats)
    end
    if J.test(J.method_some(inventory, function(p)
      return not J.test(J.method_has(moved, p))
    end)) then
      return nil
    end
    for _, _t99 in J.iter(g) do
      local tile = _t99
      if J.test(not J.looseEqual(tile.afterGate, J.null)) then
        J.set(tile, "afterGate", J.method_get(moved, tile.afterGate))
      end
    end
    if J.test(s.floor == f.index) then
      if J.test(J.orElse(J.Number_isInteger(f.fifthPage), function()
        return s.pos == guest
      end)) then
        J.set(s, "pos", 50)
      elseif J.test(J.orElse(s.pos == writing, function()
        return s.pos == J.method_at(f.route, -J.num(2))
      end)) then
        J.set(s, "pos", 46)
      elseif J.test(J.method_has(moved, s.pos)) then
        J.set(s, "pos", J.method_get(moved, s.pos))
      else
        J.set(s, "pos", 1)
      end
    end
    if J.test(J.andThen(J.get(J.get(s, "failedGuardian"), "floor") == f.index, function()
      return J.method_has(moved, s.failedGuardian.p)
    end)) then
      J.set(s.failedGuardian, "p", J.method_get(moved, s.failedGuardian.p))
    end
    J.set(f, "grid", g)
    J.set(f, "start", 0)
    J.set(f, "exit", 47)
    J.set(f, "route", J.array({
      0,
      1,
      2,
      10,
      18,
      26,
      34,
      42,
      43,
      44,
      45,
      46,
      47
    }))
    J.set(f, "fifthHall", true)
    J.set(f, "groundBlood", J.array({}))
  end
  
  function F.fifthRoadSoul()
    local _t23 = H.Magic.config.distribution.encounters
    local yellowLimit = J.get(_t23, "yellowLimit")
    local yellowPrison = J.get(_t23, "yellowPrison")
    return J.andThen(J.get(H.Magic.config.campaign, 4).yellow, function()
      return J.gt(yellowLimit, yellowPrison)
    end)
  end
  
  function F.stockFifthHall(s, f)
    if J.test(J.orElse(J.orElse(J.orElse(not J.test(f.fifthHall), function()
      return f.fifthSupplies
    end), function()
      return J.get(J.get(s, "activeBattle"), "floor") == f.index
    end), function()
      return J.andThen(s.floor == f.index, function()
        return s.pendingChestReward
      end)
    end)) then
      return nil
    end
    local g = f.grid
    local wood = H.Magic.config.loot.chests.woodChest
    
    local function empty(p)
      return J.andThen(J.andThen(J.get(g, p).kind == "empty", function()
        return not J.test(J.get(g, p).visit)
      end), function()
        return not J.test(J.get(g, p).decoration)
      end)
    end
    
    local function move(from, to)
      if J.test(J.orElse(J.orElse(J.lt(from, 0), function()
        return from == to
      end), function()
        return not J.test(empty(to))
      end)) then
        return nil
      end
      local t = J.get(g, from)
      J.set(g, from, {kind = "empty"})
      J.set(g, to, t)
      J.set(t, "mentorSeat", nil)
    end
    
    if J.test(J.andThen(J.andThen(J.andThen(F.fifthRoadSoul(), function()
      return not J.test(f.soulWins)
    end), function()
      return not J.test(J.method_some(g, F.isSoulGuard))
    end), function()
      return empty(61)
    end)) then
      local donor = J.get(s.floors, 6)
      local p = (function()
        local obj = J.get(donor, "grid")
        if J.present(obj) then
          return J.method_findIndex(obj, function(t)
            return J.andThen(F.isSoulGuard(t), function()
              return not J.test(t.soulInPrison)
            end)
          end)
        end
      end)()
      if J.test(J.andThen(J.andThen(J.ge(p, 0), function()
        return J.lt(J.Math_max(s.floor, J.coalesce(s.deepest, function()
          return 0
        end)), 6)
      end), function()
        return not J.test(donor.gateOpen)
      end)) then
        do
          local guard = J.get(donor.grid, p)
          J.set(donor.grid, p, J.orElse(guard.drop, function()
            return {kind = "empty"}
          end))
          J.set(g, 61, (function()
            local result = {}
            J.copyInto(result, H.enemy("yellowSoul", f.index))
            result.gold = 0
            result.soulRoll = guard.soulRoll
            result.soulInPrison = false
            return result
          end)())
        end
      end
    end
    do
      local _ = move(J.method_findIndex(g, F.isSoulGuard), 61)
    end
    if J.test(F.isSoulGuard(J.get(g, 61))) then
      J.set(J.get(g, 61), "soulInPrison", false)
    end
    if J.test(J.andThen(H.planningLayout(), function()
      return empty(60)
    end)) then
      J.set(g, 60, {kind = "wall"})
    end
    if J.test(H.plannedWall(J.get(g, 62))) then
      J.set(g, 62, {kind = "empty"})
    end
    do
      local _ = move(J.method_findIndex(g, function(t)
        return t.kind == "woodChest"
      end), 62)
    end
    if J.test(J.andThen(empty(62), function()
      return J.method_includes(wood.floors, 5)
    end)) then
      J.set(g, 62, {kind = "woodChest"})
    else
      local _ = J.test(J.andThen(J.andThen(J.get(g, 62).kind == "wall", function()
        return J.method_includes(wood.floors, 5)
      end), function()
        return not J.test(J.method_some(g, function(t)
          return t.kind == "woodChest"
        end))
      end)) and F.putStoryProp(s, f, 61, {kind = "woodChest"})
    end
    if J.test(empty(44)) then
      J.set(g, 44, {kind = "key", color = "gold"})
    end
    
    local function loose(t, p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.lt(p, 40), function()
        return t.kind == "orb"
      end), function()
        return not J.test(t.guardSupply)
      end), function()
        return not J.test(t.prisonLoot)
      end), function()
        return not J.test(t.vaultLoot)
      end)
    end
    
    do
      local _ = move(J.method_findIndex(g, loose), 45)
    end
    do
      local _ = move(J.method_findIndex(g, function(t, p)
        return J.andThen(loose(t, p), function()
          return t.element ~= J.get(g, 45).element
        end)
      end), 58)
    end
    do
      local _ = move(J.method_findIndex(g, loose), 58)
    end
    if J.test(J.andThen(J.andThen(s.floor == f.index, function()
      return J.method_includes(J.array({
        44,
        45,
        58,
        60,
        61,
        62
      }), s.pos)
    end), function()
      return not J.test(empty(s.pos))
    end)) then
      J.set(s, "pos", (function()
        if J.test(s.pos == 58) then
          return 50
        else
          return (function()
            if J.test(J.lt(s.pos, 50)) then
              return 43
            else
              return 53
            end
          end)()
        end
      end)())
    end
    J.set(f, "fifthSupplies", true)
  end
  
  function F.prepareSixthWing(s)
    local f = J.get(s.floors, H.rules.depthIndex(6))
    local oldSeat = J.get(J.get(f, "vaultRoom"), "guard")
    if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.get(f, "sixthWing"), function()
      return f.dragonWingStocked
    end), function()
      return f.bossRoom == "centralPrison"
    end), function()
      return J.Number_isInteger(oldSeat)
    end), function()
      return J.looseEqual(f.kaiserMistSeat, J.null)
    end), function()
      return J.get(J.get(J.get(f, "grid"), oldSeat), "kind") == "empty"
    end), function()
      return not J.test(J.method_some(f.grid, function(t)
        return J.andThen(t.type == "kaiser", function()
          return t.guardian
        end)
      end))
    end)) then
      J.set(f, "kaiserMistSeat", oldSeat)
    end
    if J.test(J.orElse(J.orElse(J.orElse(J.orElse(not J.test(f), function()
      return f.sixthWing
    end), function()
      return f.bossRoom ~= "centralPrison"
    end), function()
      return J.get(f.grid, 0).kind ~= "wall"
    end), function()
      return J.get(f.grid, 1).kind ~= "wall"
    end)) then
      return nil
    end
    local g = f.grid
    local seat = J.method_find(J.array({
      33,
      32,
      24,
      16,
      8
    }), function(p)
      return J.get(g, p).type == "fireImp"
    end)
    if J.test(J.andThen(seat ~= nil, function()
      return not J.test(J.andThen(s.floor == f.index, function()
        return J.get(J.get(s, "activeBattle"), "p") == seat
      end))
    end)) then
      local previous = J.get(g, seat)
      local guard = H.enemy("knight", f.index)
      local health = J.Math_min(1, J.div(previous.hp, H.enemy("fireImp", f.index).hp))
      J.set(g, seat, (function()
        local result = {}
        J.copyInto(result, previous)
        J.copyInto(result, guard)
        result.hp = J.Math_max(1, J.Math_round(J.mul(guard.hp, health)))
        return result
      end)())
    end
    local bear = {
      kind = "lievBear",
      decoration = "greenBear",
      fragment = "lievMemory6"
    }
    if J.test(H.planningLayout()) then
      J.set(g, 0, bear)
    else
      local _ = F.putStoryProp(s, f, J.coalesce(seat, function()
        return f.start
      end), bear)
    end
    J.set(f, "sixthWing", true)
  end
  
  function F.placeFloorWriting(s, f, anchor, ink, old)
    if old == nil then
      old = -J.num(1)
    end
    local g = f.grid
    
    local function plain(p)
      return J.andThen(J.get(g, p).kind == "empty", function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end)
    end
    
    local gateApproach = (function()
      if J.test(f.owlRoom) then
        return J.add(f.owlRoom.gate, 8)
      else
        return -J.num(1)
      end
    end)()
    
    local function protectedSeat(p)
      return J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(p == f.start, function()
        return p == f.exit
      end), function()
        return p == f.mentorSeat
      end), function()
        return J.method_some(g, function(t)
          return t.mentorSeat == p
        end)
      end), function()
        return J.ge(H.rules.coveringBoss(g, p), 0)
      end), function()
        return J.andThen(s.floor == f.index, function()
          return J.orElse(p == s.pos, function()
            return p == J.get(J.get(s, "activeBattle"), "p")
          end)
        end)
      end), function()
        return J.andThen(p ~= gateApproach, function()
          return H.treasure.reserved(f, p)
        end)
      end)
    end
    
    local function walk(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(p ~= f.start, function()
        return p ~= f.exit
      end), function()
        return not J.test(J.method_includes(J.array({"wall", "door"}), J.get(g, p).kind))
      end), function()
        return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
      end), function()
        return not J.test(J.andThen(f.owlRoom, function()
          return J.method_includes(F.chamberCells, p)
        end))
      end)
    end
    
    local room = J.concat(H.floorRegion(anchor, walk))
    local ground = J.method_find(room, function(p)
      return J.andThen(plain(p), function()
        return not J.test(protectedSeat(p))
      end)
    end)
    if J.test(J.andThen(J.get(g, anchor).kind == "fallenHero", function()
      return not J.test(J.method_includes(H.neighbors(anchor), ground))
    end)) then
      for _, _t102 in J.iter(H.neighbors(anchor)) do
        local p = _t102
        if not J.test(J.orElse(J.orElse(not J.test(J.method_includes(J.array({"gem", "potion"}), J.get(g, p).kind)), function()
          return J.method_some(J.Object_keys(J.get(g, p)), function(k)
            return J.andThen(k ~= "kind", function()
              return k ~= "color"
            end)
          end)
        end), function()
          return protectedSeat(p)
        end)) then
          do
            local side = H.floorRegion(p, function(n)
              return J.andThen(J.andThen(J.andThen(walk(n), function()
                return not J.test(J.get(g, n).visit)
              end), function()
                return not J.test(J.get(g, n).decoration)
              end), function()
                return J.method_includes(J.array({
                  "empty",
                  "gem",
                  "potion",
                  "key",
                  "orb",
                  "orbCase",
                  "soulFragment",
                  "bloodWriting"
                }), J.get(g, n).kind)
              end)
            end)
            local spare = J.method_find(J.concat(side), function(n)
              return J.andThen(plain(n), function()
                return not J.test(protectedSeat(n))
              end)
            end)
            if not J.test(spare == nil) then
              J.set(g, spare, J.get(g, p))
              ground = p
              break
            end
          end
        end
      end
    end
    
    local function close(p)
      return J.le(J.add(J.Math_abs(J.sub(J.rem(anchor, 8), J.rem(p, 8))), J.Math_abs(J.sub(J.shr(anchor, 3), J.shr(p, 3)))), 2)
    end
    
    local dest = ground
    if J.test(J.andThen(H.planningLayout(), function()
      return J.orElse(dest == nil, function()
        return not J.test(close(dest))
      end)
    end)) then
      for _, _t104 in J.iter(room) do
        local p = _t104
        if not J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(not J.test(J.method_includes(J.array({
          "empty",
          "key",
          "gem",
          "potion",
          "orb",
          "orbCase",
          "soulFragment",
          "fallenHero",
          "bloodWriting"
        }), J.get(g, p).kind)), function()
          return J.get(g, p).rail
        end), function()
          return J.get(g, p).visit
        end), function()
          return J.get(g, p).decoration
        end), function()
          return J.get(g, p).openGate
        end), function()
          return J.get(g, p).prisonGate
        end), function()
          return J.get(g, p).inspectOnly
        end)) then
          do
            local wall = J.method_find(H.neighbors(p), function(n)
              return J.andThen(J.andThen(J.andThen(J.andThen(J.get(g, n).kind == "wall", function()
                return J.get(J.Object_keys(J.get(g, n)), "length") == 1
              end), function()
                return not J.test(protectedSeat(n))
              end), function()
                return J.method_every(H.neighbors(n), function(q)
                  return J.orElse(q == p, function()
                    return J.get(g, q).kind == "wall"
                  end)
                end)
              end), function()
                return J.orElse(ground == nil, function()
                  return close(n)
                end)
              end)
            end)
            if J.test(wall ~= nil) then
              dest = wall
              break
            end
          end
        end
      end
    end
    if J.test(J.andThen(J.andThen(f.owlRoom, function()
      return ink.fragment == "grimmWill7Body"
    end), function()
      return J.orElse(dest == nil, function()
        return not J.test(close(dest))
      end)
    end)) then
      local gem = J.method_find(room, function(p)
        return J.andThen(J.andThen(J.andThen(J.andThen(J.orElse(dest == nil, function()
          return close(p)
        end), function()
          return not J.test(protectedSeat(p))
        end), function()
          return J.get(g, p).kind == "gem"
        end), function()
          return J.method_includes(J.array({
            "red",
            "blue",
            "yellow"
          }), J.get(g, p).color)
        end), function()
          return J.method_every(J.Object_keys(J.get(g, p)), function(k)
            return J.orElse(k == "kind", function()
              return k == "color"
            end)
          end)
        end)
      end)
      if J.test(gem ~= nil) then
        if J.test(dest ~= nil) then
          J.set(g, dest, J.get(g, gem))
        else
          local _ = J.method_push((function()
            if not J.present(f.pendingFloorDrops) then
              J.set(f, "pendingFloorDrops", J.array({}))
            end
            return f.pendingFloorDrops
          end)(), {
            origin = gem,
            item = J.get(g, gem)
          })
        end
        dest = gem
      end
    end
    if J.test(dest == nil) then
      return false
    end
    if J.test(J.ge(old, 0)) then
      local cell = J.get(g, old)
      if J.test(cell.visit) then
        J.set(cell, "visit", nil)
        J.set(cell, "decoration", nil)
      else
        J.set(g, old, {kind = "empty", landing = true})
      end
    end
    J.set(g, dest, ink)
    return true
  end
  
  function F.placeMapProp(s, f, origin, item, eligible)
    local seat = F.storyGroundSeat(s, f, origin)
    if J.test(J.andThen(seat ~= nil, function()
      return eligible(seat)
    end)) then
      J.set(f.grid, seat, item)
      return nil
    end
    local road = J.method_filter(J.concat(H.floorAccess(f)), eligible)
    local empty = J.method_find(road, function(p)
      return J.andThen(J.andThen(F.plainStoryGround(J.get(f.grid, p)), function()
        return not J.test(J.andThen(s.floor == f.index, function()
          return s.pos == p
        end))
      end), function()
        return H.actorAnchor(f.grid, p) == p
      end)
    end)
    if J.test(empty ~= nil) then
      J.set(f.grid, empty, item)
      return nil
    end
    if J.test(H.planningLayout()) then
      local wall = J.method_find(J.method_flatMap(road, H.neighbors), function(p)
        return J.andThen(J.andThen(J.andThen(eligible(p), function()
          return F.plainMasonry(J.get(f.grid, p))
        end), function()
          return not J.test(H.treasure.reserved(f, p))
        end), function()
          return J.get(J.method_filter(H.neighbors(p), function(n)
            return J.get(f.grid, n).kind ~= "wall"
          end), "length") == 1
        end)
      end)
      if J.test(wall ~= nil) then
        J.set(f.grid, wall, item)
        return nil
      end
    end
    do
      local _ = F.putStoryProp(s, f, origin, item)
    end
  end
  
  function F.plainMasonry(tile)
    return J.andThen(J.get(tile, "kind") == "wall", function()
      return J.get(J.Object_keys(tile), "length") == 1
    end)
  end
  
  function F.seventhFloorClues(s)
    local f = J.get(s.floors, 6)
    if J.test(not J.test(J.get(f, "owlRoom"))) then
      return true
    end
    local g = f.grid
    local body = J.method_findIndex(g, function(t)
      return t.kind == "fallenHero"
    end)
    if J.test(J.lt(body, 0)) then
      return false
    end
    local ready = true
    for _, _t90 in J.iter(J.array({
      J.array({
        "grimmWill7Gate",
        J.add(f.owlRoom.gate, 8)
      }),
      J.array({
        "grimmWill7Body",
        body
      })
    })) do
      local _t91 = _t90
      local fragment = J.get(_t91, 0)
      local anchor = J.get(_t91, 1)
      do
        local p = J.method_findIndex(g, function(t)
          return J.orElse(t.visit, function()
            return t
          end).fragment == fragment
        end)
        if not J.test(J.andThen(J.ge(p, 0), function()
          return J.get(g, p).kind == "bloodWriting"
        end)) then
          local pending = (function()
            local obj = J.get(f, "pendingFloorDrops")
            if J.present(obj) then
              return J.method_find(obj, function(row)
                return row.item.fragment == fragment
              end)
            end
          end)()
          local ink = (function()
            if J.test(J.ge(p, 0)) then
              return J.get(g, p).visit
            else
              return J.coalesce(J.get(pending, "item"), function()
                return {
                  kind = "bloodWriting",
                  fragment = fragment
                }
              end)
            end
          end)()
          if J.test((function()
            local obj = J.get(s, "clues")
            if J.present(obj) then
              return J.method_includes(obj, fragment)
            end
          end)()) then
            J.set(ink, "writingRead", true)
          end
          if J.test(F.placeFloorWriting(s, f, anchor, ink, p)) then
            if J.test(pending) then
              J.set(f, "pendingFloorDrops", J.method_filter(f.pendingFloorDrops, function(row)
                return row ~= pending
              end))
              if J.test(not J.test(J.get(f.pendingFloorDrops, "length"))) then
                J.set(f, "pendingFloorDrops", nil)
              end
            end
          else
            ready = false
            if J.test(J.andThen(J.andThen(not J.test(H.planningLayout()), function()
              return J.lt(p, 0)
            end), function()
              return not J.test(pending)
            end)) then
              do
                local _ = J.method_push((function()
                  if not J.present(f.pendingFloorDrops) then
                    J.set(f, "pendingFloorDrops", J.array({}))
                  end
                  return f.pendingFloorDrops
                end)(), {origin = anchor, item = ink})
              end
            end
          end
        end
      end
    end
    if J.test(f.seventhClues) then
      return ready
    end
    
    local function outer(p)
      return J.andThen(J.andThen(J.orElse(J.ge(p, 32), function()
        return J.lt(J.rem(p, 8), 4)
      end), function()
        return p ~= f.start
      end), function()
        return p ~= f.exit
      end)
    end
    
    local targets = J.array({
      J.array({
        J.get(f.route, J.Math_floor(J.mul(J.get(f.route, "length"), 0.38))),
        {
          kind = "karlLetter",
          fragment = "sabinaLetter7"
        }
      }),
      J.array({
        J.get(f.route, J.Math_floor(J.mul(J.get(f.route, "length"), 0.7))),
        {
          kind = "empty",
          decoration = "memoryBear",
          fragment = "mabelMemory7"
        }
      })
    })
    for _, _t93 in J.iter(targets) do
      local _t94 = _t93
      local anchor = J.get(_t94, 0)
      local item = J.get(_t94, 1)
      local _ = F.placeMapProp(s, f, anchor, item, outer)
    end
    J.set(J.get(g, body), "diaryFragment", "sabinaDiary7")
    J.set(f, "seventhClues", true)
    return ready
  end
  
  function F.repairWritingFloor(s, f)
    local p = J.method_findIndex(f.grid, function(t)
      return J.orElse(J.get(J.get(t, "visit"), "kind") == "bloodWriting", function()
        return J.andThen(t.kind == "bloodWriting", function()
          return t.landing
        end)
      end)
    end)
    if J.test(J.lt(p, 0)) then
      return nil
    end
    local _t101 = J.orElse(J.get(f.grid, p).visit, function()
      return J.get(f.grid, p)
    end)
    local landing = J.get(_t101, "landing")
    local ink = J.without(_t101, {"landing"})
    if J.test(not J.test(F.placeFloorWriting(s, f, J.method_at(f.route, -J.num(2)), ink, p))) then
      local cell = J.get(f.grid, p)
      if J.test(cell.visit) then
        J.set(cell, "visit", nil)
        J.set(cell, "decoration", nil)
      else
        J.set(f.grid, p, {kind = "empty", landing = true})
      end
      local _ = F.putStoryProp(s, f, J.method_at(f.route, -J.num(2)), ink)
    end
  end
  
  function F.eighthGuestSeats(s, f)
    local g = f.grid
    local old = J.get(J.get(f, "eighthVisit"), "seat")
    local reached = H.floorRegion(J.get(f.route, 1), function(n)
      return J.andThen(J.get(g, n).kind ~= "wall", function()
        return not J.test(J.method_has(H.standingActors, J.get(g, n).kind))
      end)
    end)
    
    local function distance(a, b)
      return J.add(J.Math_abs(J.sub(J.rem(a, 8), J.rem(b, 8))), J.Math_abs(J.sub(J.shr(a, 3), J.shr(b, 3))))
    end
    
    local candidates = J.array({})
    do
      local p = 0
      while J.test(J.lt(p, J.get(g, "length"))) do
        if not J.test(J.andThen(not J.test(J.andThen(p == old, function()
          return J.get(g, p).eighthGuest
        end)), function()
          return not J.test(J.orElse(F.plainStoryGround(J.get(g, p)), function()
            return J.andThen(H.planningLayout(), function()
              return F.plainMasonry(J.get(g, p))
            end)
          end))
        end)) and not J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.method_includes(f.route, p), function()
          return H.treasure.reserved(f, p)
        end), function()
          return J.andThen(s.floor == 7, function()
            return p == s.pos
          end)
        end), function()
          return not J.test(H.npcRoomSeat(f, p))
        end), function()
          return not J.test(H.fitsOtherNpcs(f, p))
        end)) then
          local steps = distance(p, f.start)
          if not J.test(J.orElse(J.orElse(J.lt(steps, 4), function()
            return J.lt(distance(p, f.exit), 4)
          end), function()
            return J.lt(distance(p, J.get(f.route, 1)), 3)
          end)) then
            local approaches = J.method_filter(H.neighbors(p), function(n)
              return J.andThen(J.andThen(J.method_has(reached, n), function()
                return not J.test(J.method_includes(J.array({
                  "up",
                  "down",
                  "door"
                }), J.get(g, n).kind))
              end), function()
                return not J.test(J.get(g, n).visit)
              end)
            end)
            if not J.test(not J.test(J.get(approaches, "length"))) then
              local mouths = J.get(J.method_filter(H.neighbors(p), function(n)
                return J.andThen(J.get(g, n).kind ~= "wall", function()
                  return n ~= old
                end)
              end), "length")
              local junction = J.method_every(approaches, function(n)
                return J.ge(J.get(J.method_filter(H.neighbors(n), function(i)
                  return J.andThen(J.get(g, i).kind ~= "wall", function()
                    return i ~= old
                  end)
                end), "length"), 3)
              end)
              local _ = J.method_push(candidates, {
                p = p,
                approaches = approaches,
                score = J.add(J.add(J.mul(J.sub(mouths, 1), 2), J.mul(J.Number(junction), 5)), J.mul(J.Math_abs(J.sub(steps, 5)), 9))
              })
            end
          end
        end
        p = J.add(p, 1)
      end
    end
    return J.method_sort(candidates, function(a, b)
      return J.orElse(J.sub(a.score, b.score), function()
        return J.sub(a.p, b.p)
      end)
    end)
  end
  
  function F.prepareEighthFloor(s)
    local f = J.get(s.floors, 7)
    if J.test(J.orElse(J.orElse(J.orElse(not J.test(J.get(f, "route")), function()
      return f.terminalRoom
    end), function()
      return f.bossRoom
    end), function()
      return f.owlRoom
    end)) then
      return nil
    end
    local g = f.grid
    local enabled = H.rules.npcEventEnabled(H.Magic.config, "merchant", 8, "finiaEight")
    if J.test(not J.test(f.eighthVisit)) then
      local install, protectedCell, ordinary, loose, seatsNear, road, front, candidates, recesses, pairs, letter
      
      function install(p, type, fragment)
        local old = J.get(g, p)
        local foe = (function()
          if J.test(ordinary(old)) then
            return (function()
              local result = {}
              J.copyInto(result, old)
              J.copyInto(result, (function()
                if J.test(old.type == type) then
                  return {}
                else
                  return H.enemy(type, 7)
                end
              end)())
              return result
            end)()
          else
            return H.enemy(type, 7)
          end
        end)()
        if J.test(J.andThen(old.kind ~= "enemy", function()
          return old.kind ~= "empty"
        end)) then
          J.set(foe, "drop", old)
        end
        J.set(g, p, (function()
          local result = {}
          J.copyInto(result, foe)
          result.storyDiaryDrop = fragment
          return result
        end)())
      end
      
      function protectedCell(p)
        return J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(p == f.start, function()
          return p == f.exit
        end), function()
          return J.get(g, p).landing
        end), function()
          return J.get(g, p).openGate
        end), function()
          return H.treasure.reserved(f, p)
        end), function()
          return J.andThen(s.floor == 7, function()
            return J.orElse(p == s.pos, function()
              return p == J.get(J.get(s, "activeBattle"), "p")
            end)
          end)
        end)
      end
      
      function ordinary(t)
        return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(t.kind == "enemy", function()
          return not J.test(t.guardian)
        end), function()
          return not J.test(t.prisonLord)
        end), function()
          return not J.test(t.sealedGuard)
        end), function()
          return not J.test(t.exit)
        end), function()
          return not J.test(F.isSoulGuard(t))
        end), function()
          return not J.test(t.portalChallenge)
        end)
      end
      
      function loose(t)
        return J.andThen(J.andThen(J.method_includes(J.array({
          "empty",
          "potion",
          "orb",
          "gem"
        }), t.kind), function()
          return not J.test(t.visit)
        end), function()
          return not J.test(t.decoration)
        end)
      end
      
      function seatsNear(p)
        return J.method_filter(H.neighbors(p), function(n)
          return J.andThen(J.andThen(F.plainStoryGround(J.get(g, n)), function()
            return not J.test(protectedCell(n))
          end), function()
            return H.actorAnchor(g, n) == n
          end)
        end)
      end
      
      road = J.method_slice(f.route, 2, -J.num(2))
      front = H.floorRegion(J.get(f.route, 1), function(n)
        return J.andThen(J.get(g, n).kind ~= "wall", function()
          return not J.test(J.method_has(H.standingActors, J.get(g, n).kind))
        end)
      end)
      candidates = J.method_filter(road, function(p)
        return J.andThen(not J.test(protectedCell(p)), function()
          return J.orElse(ordinary(J.get(g, p)), function()
            return loose(J.get(g, p))
          end)
        end)
      end)
      do
        local _ = J.method_sort(candidates, function(a, b)
          return J.sub(J.Number(ordinary(J.get(g, b))), J.Number(ordinary(J.get(g, a))))
        end)
      end
      recesses = F.eighthGuestSeats(s, f)
      pairs = J.array({})
      for _, _t85 in J.iter(candidates) do
        local p = _t85
        do
          local others = J.method_filter(J.concat(front), function(n)
            return J.andThen(J.andThen(n ~= p, function()
              return not J.test(protectedCell(n))
            end), function()
              return J.orElse(ordinary(J.get(g, n)), function()
                return J.andThen(J.method_includes(road, n), function()
                  return loose(J.get(g, n))
                end)
              end)
            end)
          end)
          do
            local _ = J.method_sort(others, function(a, b)
              return J.orElse(J.sub(J.Number(ordinary(J.get(g, b))), J.Number(ordinary(J.get(g, a)))), function()
                return J.sub(J.sub(J.add(J.Math_abs(J.sub(J.rem(b, 8), J.rem(p, 8))), J.Math_abs(J.sub(J.shr(b, 3), J.shr(p, 3)))), J.Math_abs(J.sub(J.rem(a, 8), J.rem(p, 8)))), J.Math_abs(J.sub(J.shr(a, 3), J.shr(p, 3))))
              end)
            end)
          end
          for _, _t87 in J.iter(others) do
            local n = _t87
            do
              local function seats(q)
                return J.concat(J.newSet(J.method_flatMap(J.concat(J.array({q}), J.method_filter(H.neighbors(q), function(t)
                  return J.andThen(J.method_has(front, t), function()
                    return not J.test(J.method_includes(J.array({
                      "door",
                      
                      "up",
                      "down"
                    }), J.get(g, t).kind))
                  end)
                end)), seatsNear)))
              end
              
              local near = J.newSet(seats(p))
              local bodies = J.method_filter(seats(n), function(b)
                return J.andThen(b ~= p, function()
                  return b ~= n
                end)
              end)
              
              local function fits(r)
                return J.andThen(r.p ~= p, function()
                  return r.p ~= n
                end)
              end
              
              local recess = J.coalesce(J.method_find(recesses, function(r)
                return J.andThen(J.method_has(near, r.p), function()
                  return fits(r)
                end)
              end), function()
                return J.method_find(recesses, fits)
              end)
              if J.test(recess) then
                do
                  local _ = J.method_push(pairs, J.array({
                    p,
                    n,
                    recess.p,
                    J.method_find(bodies, function(b)
                      return b ~= recess.p
                    end),
                    J.add(recess.score, (function()
                      if J.test(ordinary(J.get(g, p))) then
                        return 0
                      else
                        return 4
                      end
                    end)())
                  }))
                end
                break
              end
            end
          end
        end
      end
      if J.test(not J.test(J.get(pairs, "length"))) then
        return false
      end
      do
        local _ = J.method_sort(pairs, function(a, b)
          return J.sub(J.get(a, 4), J.get(b, 4))
        end)
      end
      local _t89 = J.get(pairs, 0)
      local main = J.get(_t89, 0)
      local guard = J.get(_t89, 1)
      local seat = J.get(_t89, 2)
      local body = J.get(_t89, 3)
      do
        local _ = install(main, "sleeperLost", "sabinaDiary8")
      end
      do
        local _ = install(guard, (function()
          if J.test(ordinary(J.get(g, guard))) then
            return J.get(g, guard).type
          else
            return "skeleton"
          end
        end)(), "emmaDiary8")
      end
      J.set(f, "eighthVisit", {
        seat = seat,
        phase = "remnant",
        page = 0,
        recessVersion = 1
      })
      if J.test(enabled) then
        J.set(g, seat, {kind = "merchant", eighthGuest = true})
      end
      letter = {
        kind = "karlLetter",
        fragment = "sabinaLetter8"
      }
      if J.test(body ~= nil) then
        J.set(g, body, letter)
      else
        do
          local _ = F.placeMapProp(s, f, guard, letter, function(p)
            return J.andThen(J.andThen(p ~= seat, function()
              return p ~= main
            end), function()
              return p ~= guard
            end)
          end)
        end
      end
    end
    local v = f.eighthVisit
    if J.test(v.form == "karl") then
      J.set(v, "form", "karlGlitch")
    end
    if J.test(J.orElse(J.orElse(J.orElse(J.andThen(J.get(g, v.seat).kind == "wall", function()
      return not J.test(H.planningLayout())
    end), function()
      return not J.test(v.recessVersion)
    end), function()
      return not J.test(H.npcRoomSeat(f, v.seat))
    end), function()
      return not J.test(H.fitsOtherNpcs(f, v.seat))
    end)) then
      local guard = J.method_findIndex(g, function(t)
        return J.orElse(t.storyDiaryDrop == "sabinaDiary8", function()
          return t.fragment == "sabinaDiary8"
        end)
      end)
      local previous = J.get(g, v.seat)
      if J.test(previous.eighthGuest) then
        J.set(g, v.seat, {
          kind = (function()
            if J.test(previous.carvedNook) then
              return "wall"
            else
              return "empty"
            end
          end)()
        })
      end
      local seats = F.eighthGuestSeats(s, f)
      if J.test(not J.test(J.get(seats, "length"))) then
        J.set(g, v.seat, previous)
        return false
      end
      
      local function distance(p)
        return (function()
          if J.test(J.lt(guard, 0)) then
            return 0
          else
            return J.add(J.Math_abs(J.sub(J.rem(p, 8), J.rem(guard, 8))), J.Math_abs(J.sub(J.shr(p, 3), J.shr(guard, 3))))
          end
        end)()
      end
      
      do
        local _ = J.method_sort(seats, function(a, b)
          return J.sub(J.add(J.mul(J.sub(J.Math_max(0, J.sub(distance(a.p), 2)), J.Math_max(0, J.sub(distance(b.p), 2))), 32), a.score), b.score)
        end)
      end
      J.set(v, "seat", J.get(seats, 0).p)
      J.set(v, "recessVersion", 1)
    end
    if J.test(J.andThen(enabled, function()
      return J.orElse(F.plainStoryGround(J.get(g, v.seat)), function()
        return H.plannedWall(J.get(g, v.seat))
      end)
    end)) then
      J.set(g, v.seat, {kind = "merchant", eighthGuest = true})
    end
    if J.test(J.andThen(not J.test(enabled), function()
      return J.get(g, v.seat).eighthGuest
    end)) then
      J.set(g, v.seat, {
        kind = (function()
          if J.test(J.get(g, v.seat).carvedNook) then
            return "wall"
          else
            return "empty"
          end
        end)()
      })
    end
  end
  
  function F.placeEdithDiary(s, f, guard)
    local above = J.sub(guard, F.N)
    local origin = (function()
      if J.test(F.plainStoryGround(J.get(f.grid, above))) then
        return above
      else
        return guard
      end
    end)()
    do
      local _ = F.placeStoryDiary(s, f, origin, "sabinaDiary9")
    end
    J.set(f, "edithDiaryDropped", true)
  end
  
  function F.prepareNinthFloor(s)
    local f = J.get(s.floors, 8)
    if J.test(not J.test(J.get(J.get(f, "route"), "length"))) then
      return nil
    end
    local g = f.grid
    local guard = J.get(J.get(f, "vaultRoom"), "guard")
    if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(f.edithDiaryDropped), function()
      return J.get(J.get(J.get(J.get(J.get(H.Magic, "config"), "campaign"), 8), "boss"), "type") == "dullEagle"
    end), function()
      return J.Number_isInteger(guard)
    end), function()
      return not J.test(J.method_some(g, function(t)
        return t.guardian
      end))
    end), function()
      return not J.test((function()
        local obj = J.get(s, "clues")
        if J.present(obj) then
          return J.method_includes(obj, "sabinaDiary9")
        end
      end)())
    end), function()
      return J.method_includes(J.array({
        "empty",
        "key",
        "book",
        "up"
      }), J.get(g, guard).kind)
    end)) then
      local _ = F.placeEdithDiary(s, f, guard)
    end
    if J.test(J.andThen(J.andThen(J.Number_isInteger(guard), function()
      return J.orElse(J.orElse(f.edithDiaryDropped, function()
        return (function()
          local obj = J.get(s, "clues")
          if J.present(obj) then
            return J.method_includes(obj, "sabinaDiary9")
          end
        end)()
      end), function()
        return f.edithMist
      end)
    end), function()
      return not J.test(J.method_some(g, function(t)
        return J.andThen(J.andThen(t.kind == "enemy", function()
          return t.type == "dullEagle"
        end), function()
          return t.guardian
        end)
      end))
    end)) then
      if not J.present(f.edithMist) then
        J.set(f, "edithMist", {p = guard})
      end
      if J.test(J.andThen(not J.test(f.edithRingPlaced), function()
        return J.get(H.treasure.gear("wingRing"), "boss") == "dullEagle"
      end)) then
        if J.test(J.andThen(not J.test((function()
          local obj = J.get(s, "gearBag")
          if J.present(obj) then
            return J.method_includes(obj, "wingRing")
          end
        end)()), function()
          return not J.test(J.method_some(g, function(t)
            return J.andThen(t.kind == "gearDrop", function()
              return J.method_includes(t.gear, "wingRing")
            end)
          end))
        end)) then
          local _ = H.treasure.placeMonsterGear((function()
            local result = {}
            J.copyInto(result, s)
            result.floor = f.index
            result.pos = guard
            return result
          end)(), guard, J.array({"wingRing"}))
        end
        J.set(f, "edithRingPlaced", true)
      end
    end
    if J.test(J.method_some(g, function(t)
      return t.fragment == "grimmWill9"
    end)) then
      return nil
    end
    local landing = J.get(f.route, 1)
    local inside = J.newSet(J.orElse(J.get(J.get(f, "vaultRoom"), "soloCells"), function()
      return J.array({})
    end))
    local road = J.concat(H.floorRegion(landing, function(p)
      return J.andThen(J.andThen(not J.test(J.method_has(inside, p)), function()
        return J.get(g, p).kind ~= "wall"
      end), function()
        return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
      end)
    end))
    
    local function free(p, reserve)
      if reserve == nil then
        reserve = true
      end
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test((function()
        local obj = J.get(f, "trainSeats")
        if J.present(obj) then
          return J.method_includes(obj, p)
        end
      end)()), function()
        return J.get(g, p).kind == "empty"
      end), function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end), function()
        return p ~= f.start
      end), function()
        return p ~= f.exit
      end), function()
        return p ~= guard
      end), function()
        return p ~= J.get(J.get(f, "vaultRoom"), "shelf")
      end), function()
        return not J.test(J.andThen(s.floor == 8, function()
          return p == s.pos
        end))
      end), function()
        return J.orElse(not J.test(reserve), function()
          return not J.test(H.treasure.reserved(f, p))
        end)
      end), function()
        return J.lt(H.rules.coveringBoss(g, p), 0)
      end)
    end
    
    local existing = J.method_findIndex(g, function(t)
      return t.kind == "fallenHero"
    end)
    local accessible = J.concat(H.floorRegion(landing, function(p)
      return J.andThen(J.get(g, p).kind ~= "wall", function()
        return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
      end)
    end))
    local candidates = J.concat(J.newSet(J.concat((function()
      if J.test(J.ge(existing, 0)) then
        return J.array({existing})
      else
        return J.array({})
      end
    end)(), J.method_filter(road, function(p)
      return free(p)
    end), J.method_filter(accessible, function(p)
      return free(p, false)
    end))))
    for _, _t81 in J.iter(candidates) do
      local p = _t81
      do
        local near = J.method_sort(J.method_slice(H.neighbors(p)), function(a, b)
          return J.sub(J.Number(a == J.sub(p, 8)), J.Number(b == J.sub(p, 8)))
        end)
        local n = J.coalesce(J.coalesce(J.method_find(near, function(q)
          return J.andThen(free(q), function()
            return J.method_includes(road, q)
          end)
        end), function()
          return J.method_find(near, function(q)
            return J.andThen(free(q, false), function()
              return J.method_includes(accessible, q)
            end)
          end)
        end), function()
          return J.method_find(near, function(q)
            return J.andThen(J.andThen(J.andThen(H.plannedWall(J.get(g, q)), function()
              return J.get(J.Object_keys(J.get(g, q)), "length") == 1
            end), function()
              return not J.test(H.treasure.reserved(f, q))
            end), function()
              return J.method_every(H.neighbors(q), function(k)
                return J.orElse(k == p, function()
                  return J.get(g, k).kind == "wall"
                end)
              end)
            end)
          end)
        end)
        if J.test(n == nil) then
          for _, _t83 in J.iter(near) do
            local q = _t83
            if not J.test(J.orElse(J.orElse(J.orElse(not J.test(J.method_includes(J.array({
              "potion",
              "gem",
              "orb",
              "soulFragment",
              "key"
            }), J.get(g, q).kind)), function()
              return J.method_some(J.Object_keys(J.get(g, q)), function(k)
                return not J.test(J.method_includes(J.array({
                  "kind",
                  "color",
                  "amount",
                  "element"
                }), k))
              end)
            end), function()
              return H.treasure.reserved(f, q)
            end), function()
              return J.ge(H.rules.coveringBoss(g, q), 0)
            end)) then
              do
                local pocket = H.floorRegion(q, function(k)
                  return J.andThen(J.andThen(not J.test(J.method_has(H.standingActors, J.get(g, k).kind)), function()
                    return not J.test(J.method_includes(J.array({
                      "enemy",
                      "wall",
                      "door",
                      "up",
                      "down"
                    }), J.get(g, k).kind))
                  end), function()
                    return J.lt(H.rules.coveringBoss(g, k), 0)
                  end)
                end)
                local spare = J.method_find(J.concat(pocket), function(k)
                  return J.andThen(J.andThen(k ~= p, function()
                    return k ~= existing
                  end), function()
                    return free(k)
                  end)
                end)
                if J.test(spare ~= nil) then
                  J.set(g, spare, J.get(g, q))
                  n = q
                  break
                end
              end
            end
          end
        end
        if not J.test(n == nil) then
          if J.test(p ~= existing) then
            J.set(g, p, (function()
              if J.test(J.lt(existing, 0)) then
                return {kind = "fallenHero"}
              else
                return (function()
                  local result = {}
                  J.copyInto(result, J.get(g, existing))
                  return result
                end)()
              end
            end)())
            if J.test(J.ge(existing, 0)) then
              J.set(g, existing, (function()
                if J.test(J.get(g, p).landing) then
                  return {kind = "empty", landing = true}
                else
                  return {kind = "empty"}
                end
              end)())
              J.set(J.get(g, p), "landing", nil)
            end
          end
          J.set(g, n, {
            kind = "bloodWriting",
            fragment = "grimmWill9"
          })
          return nil
        end
      end
    end
    if J.test(J.lt(existing, 0)) then
      local _ = F.placeFallenHero(f)
    end
    local body = J.method_findIndex(g, function(t)
      return t.kind == "fallenHero"
    end)
    if J.test(J.ge(body, 0)) then
      local _ = F.placeFloorWriting(s, f, body, {
        kind = "bloodWriting",
        fragment = "grimmWill9"
      })
    end
  end
  
  function F.tenthPrize(s, f, p, id)
    local under = J.get(f.grid, p)
    if J.test(id == "sabinaDiary10") then
      local _ = F.placeStoryDiary(s, f, p, id)
    elseif J.test(under.kind == "wall") then
      local _ = F.putStoryProp(s, f, p, (function()
        if J.test(id == "lievMemory10") then
          return {
            kind = "lievBear",
            decoration = "greenBear",
            fragment = id
          }
        else
          return {
            kind = "empty",
            decoration = "memoryBear",
            fragment = id
          }
        end
      end)())
    elseif J.test(id == "lievMemory10") then
      J.set(f.grid, p, {
        kind = "lievBear",
        decoration = "greenBear",
        fragment = id,
        under = under
      })
    else
      J.set(f.grid, p, (function()
        local result = {}
        result.kind = "empty"
        result.decoration = "memoryBear"
        result.fragment = id
        J.copyInto(result, (function()
          if J.test(under.kind == "empty") then
            return {}
          else
            return {under = under}
          end
        end)())
        return result
      end)())
    end
  end
  
  function F.prepareTenthClues(s)
    local f = J.get(s.floors, 9)
    if J.test(J.orElse(J.orElse(not J.test(J.get(f, "tenthSideRooms")), function()
      return f.tenthCluesReady
    end), function()
      return F.campaignBoss(9) ~= "infernal"
    end)) then
      return nil
    end
    if J.test(J.ge(J.coalesce(s.deepest, function()
      return s.floor
    end), 9)) then
      for _, _t78 in J.iter(J.array({
        J.array({
          "sabinaDiary10",
          "fireImp",
          J.array({
            25,
            17,
            9
          })
        }),
        J.array({
          "lievMemory10",
          "fireImp",
          J.array({
            30,
            22,
            14
          })
        }),
        J.array({
          "mabelMemory10",
          "infernal",
          J.array({
            f.vaultRoom.guard
          })
        })
      })) do
        local _t79 = _t78
        local id = J.get(_t79, 0)
        local type = J.get(_t79, 1)
        local seats = J.get(_t79, 2)
        if not J.test(J.orElse((function()
          local obj = J.get(s, "clues")
          if J.present(obj) then
            return J.method_includes(obj, id)
          end
        end)(), function()
          return J.method_some(seats, function(p)
            return J.orElse(J.get(f.grid, p).type == type, function()
              return J.get(f.grid, p).fragment == id
            end)
          end)
        end)) then
          do
            local p = J.method_find(seats, function(p)
              return J.andThen(J.andThen(J.get(f.grid, p).kind == "empty", function()
                return not J.test(J.get(f.grid, p).visit)
              end), function()
                return not J.test(J.get(f.grid, p).decoration)
              end)
            end)
            local _ = J.test(p ~= nil) and F.tenthPrize(s, f, p, id)
          end
        end
      end
    end
    J.set(f, "tenthCluesReady", true)
  end
  
  function F.retireEarlierMabel(s)
    J.set(s, "mabelLost", true)
    local away = (function()
      if not J.present(s.mabelAway) then
        J.set(s, "mabelAway", J.array({}))
      end
      return s.mabelAway
    end)()
    for _, _t143 in J.iter(J.method_slice(s.floors, 0, 22)) do
      local room = _t143
      for _, _t145 in J.iter(J.method_entries(room.grid)) do
        local _t146 = _t145
        local p = J.get(_t146, 0)
        local t = J.get(_t146, 1)
        do
          local visit = t.kind ~= "mabelRest"
          local npc = (function()
            if J.test(visit) then
              return t.visit
            else
              return t
            end
          end)()
          if not J.test(J.get(npc, "kind") ~= "mabelRest") then
            if J.test(not J.test(J.method_some(away, function(a)
              return J.andThen(a.floor == room.index, function()
                return a.p == p
              end)
            end))) then
              local _ = J.method_push(away, {
                floor = room.index,
                p = p,
                visit = visit,
                npc = npc
              })
            end
            if J.test(visit) then
              J.set(t, "visit", nil)
            else
              J.set(room.grid, p, {kind = "empty"})
            end
          end
        end
      end
    end
  end
  
  function F.restoreEarlierMabel(s)
    local stage = J.get(s.floors, 24)
    if J.test(J.orElse(J.orElse(J.orElse(not J.test(s.mabelLost), function()
      return J.get(stage, "terminalRoom") ~= "mary"
    end), function()
      return J.get(J.get(J.get(stage, "grid"), stage.marySeat), "kind") == "enemy"
    end), function()
      return not J.test(J.orElse(stage.gateOpen, function()
        return stage.stageStory == "farewell"
      end))
    end)) then
      return false
    end
    J.set(s, "mabelLost", nil)
    for _, _t45 in J.iter(J.orElse(s.mabelAway, function()
      return J.array({})
    end)) do
      local a = _t45
      do
        local f = J.get(s.floors, a.floor)
        local p = a.p
        if not J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(not J.test(f), function()
          return J.ge(a.floor, 22)
        end), function()
          return not J.test(H.rules.npcOnFloor(H.Magic.config, "mabelRest", J.add(a.floor, 1)))
        end), function()
          return J.andThen(a.floor == 21, function()
            return J.get(J.get(f, "twentySecondVisit"), "phase") == "done"
          end)
        end), function()
          return J.andThen(s.floor == a.floor, function()
            return s.pos == p
          end)
        end), function()
          return J.method_some(f.grid, function(t)
            return J.orElse(t.kind == "mabelRest", function()
              return J.get(J.get(t, "visit"), "kind") == "mabelRest"
            end)
          end)
        end)) then
          local t = J.get(f.grid, p)
          if J.test(a.visit) then
            if J.test(J.andThen(t, function()
              return not J.test(t.visit)
            end)) then
              J.set(t, "visit", a.npc)
            end
          elseif J.test(F.plainStoryGround(t)) then
            J.set(f.grid, p, a.npc)
          end
        end
      end
    end
    J.set(s, "mabelAway", nil)
    local hall = J.get(s.floors, 4)
    if J.test(J.andThen(J.andThen(J.get(hall, "fifthHall"), function()
      return H.rules.npcEventEnabled(H.Magic.config, "mabelRest", 5, "mabelFive")
    end), function()
      return not J.test(J.method_some(hall.grid, function(t)
        return J.orElse(t.kind == "mabelRest", function()
          return J.get(J.get(t, "visit"), "kind") == "mabelRest"
        end)
      end))
    end)) then
      local seat = J.method_find(J.array({
        51,
        50,
        52
      }), function(p)
        return J.andThen(F.plainStoryGround(J.get(hall.grid, p)), function()
          return not J.test(J.andThen(s.floor == 4, function()
            return s.pos == p
          end))
        end)
      end)
      if J.test(seat ~= nil) then
        J.set(hall.grid, seat, {kind = "mabelRest", fifthVisit = true})
      end
    end
    do
      local _ = F.prepareThirteenthStory(s)
    end
    do
      local _ = H.prepareTwentySecondGuest(s)
    end
    return true
  end
  
  function F.dropLeverBear(s, f)
    if J.test(J.orElse(J.orElse(not J.test(f.gateOpen), function()
      return f.leverBearDropped
    end), function()
      return (function()
        local obj = J.get(s, "clues")
        if J.present(obj) then
          return J.method_includes(obj, "lievMemory24")
        end
      end)()
    end)) then
      return nil
    end
    do
      local _ = F.putStoryProp(s, f, f.exit, {
        kind = "lievBear",
        decoration = "greenBear",
        fragment = "lievMemory24"
      })
    end
    J.set(f, "leverBearDropped", true)
  end
  
  function F.prepareStageStories(s)
    local pen = J.get(s.floors, 23)
    local room = J.get(s.floors, 24)
    if J.test(J.andThen(J.get(pen, "vaultRoom"), function()
      return F.campaignBoss(23) == "blackGoat"
    end)) then
      local guard = pen.vaultRoom.guard
      local alive = J.get(J.get(J.get(pen, "grid"), guard), "type") == "blackGoat"
      if not J.present(pen.goatStory) then
        J.set(pen, "goatStory", (function()
          if J.test(alive) then
            return "arrive"
          else
            return "done"
          end
        end)())
      end
      do
        local _ = F.dropLeverBear(s, pen)
      end
      if J.test(J.andThen(J.andThen(J.andThen(not J.test(alive), function()
        return not J.test((function()
          local obj = J.get(s, "clues")
          if J.present(obj) then
            return J.method_includes(obj, "mabelMemory24")
          end
        end)())
      end), function()
        return not J.test(J.method_some(pen.grid, function(t)
          return F.bearFragment(t) == "mabelMemory24"
        end))
      end), function()
        return J.get(J.get(J.get(pen, "grid"), guard), "kind") == "empty"
      end)) then
        do
          local _ = F.tenthPrize(s, pen, guard, "mabelMemory24")
        end
      end
    end
    if J.test(J.get(room, "terminalRoom") ~= "mary") then
      return nil
    end
    local g = room.grid
    if not J.present(room.stageStory) then
      J.set(room, "stageStory", (function()
        if J.test(J.get(g, room.marySeat).type == "worm") then
          return "ready"
        else
          return "done"
        end
      end)())
    end
    if J.test(room.stageWriting) then
      return nil
    end
    
    local function free(p)
      return J.andThen(J.andThen(J.andThen(J.get(g, p).kind == "empty", function()
        return not J.test(J.get(g, p).landing)
      end), function()
        return not J.test(J.get(g, p).decoration)
      end), function()
        return not J.test(J.andThen(s.floor == 24, function()
          return s.pos == p
        end))
      end)
    end
    
    local pair = J.method_find(J.array({
      J.array({44, 45}),
      J.array({45, 44}),
      J.array({42, 50}),
      J.array({60, 61}),
      J.array({20, 21})
    }), function(_t47)
      local _t48 = _t47
      local body = J.get(_t48, 0)
      local ink = J.get(_t48, 1)
      return J.andThen(free(body), function()
        return free(ink)
      end)
    end)
    local gate = J.method_find(H.neighbors(room.exit), free)
    if J.test(J.orElse(not J.test(pair), function()
      return J.looseEqual(gate, J.null)
    end)) then
      return nil
    end
    J.set(g, J.get(pair, 0), {kind = "fallenHero"})
    J.set(g, J.get(pair, 1), {
      kind = "bloodWriting",
      fragment = "grimmWill25Body"
    })
    J.set(g, gate, {
      kind = "bloodWriting",
      fragment = "grimmWill25Gate"
    })
    J.set(room, "stageWriting", true)
  end
  
  function F.prepareTwentyThirdStory(s)
    local f = J.get(s.floors, 22)
    if J.test(not J.test(J.get(J.get(f, "route"), "length"))) then
      return true
    end
    if J.test(s.mabelLost) then
      local _ = F.retireEarlierMabel(s)
    end
    if J.test(f.wineStory) then
      if J.test(J.orElse(s.mabelLost, function()
        return f.wineStory.phase == "done"
      end)) then
        J.set(J.get(f.grid, f.wineStory.seat), "decoration", "mabelTrace")
      end
      do
        local _ = F.revealTraceWine(s)
      end
      return true
    end
    local g = f.grid
    local landing = H.stairLanding(f, f.start)
    local all = J.concat(H.floorAccess(f))
    
    local function dist(a, b)
      return J.add(J.Math_abs(J.sub(J.rem(a, F.N), J.rem(b, F.N))), J.Math_abs(J.sub(J.shr(a, 3), J.shr(b, 3))))
    end
    
    local function safe(p)
      return J.andThen(J.andThen(J.andThen(not J.test(J.andThen(s.floor == 22, function()
        return J.orElse(p == s.pos, function()
          return p == J.get(J.get(s, "activeBattle"), "p")
        end)
      end)), function()
        return not J.test(H.treasure.reserved(f, p))
      end), function()
        return not J.test(J.method_some(g, function(t)
          return J.orElse(t.mentorSeat == p, function()
            return J.get(J.get(t, "drop"), "mentorSeat") == p
          end)
        end))
      end), function()
        return H.actorAnchor(g, p) == p
      end)
    end
    
    local free = J.method_filter(all, function(p)
      return J.andThen(J.andThen(safe(p), function()
        return J.get(g, p).kind == "empty"
      end), function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end)
    end)
    local enabled = H.rules.npcEventEnabled(H.Magic.config, "mabelRest", 23, "mabelTwentyThree")
    local front = H.floorAccess(f, true)
    do
      local _ = J.method_sort(free, function(a, b)
        return J.orElse(J.sub(J.Number(J.method_has(front, b)), J.Number(J.method_has(front, a))), function()
          return J.sub(dist(a, landing), dist(b, landing))
        end)
      end)
    end
    local seat, body, writing
    for _, _t38 in J.iter(free) do
      local p = _t38
      do
        local rest = J.method_filter(free, function(n)
          return n ~= p
        end)
        local pairs = J.method_flatMap(rest, function(n)
          return J.method_map(J.method_filter(H.neighbors(n), function(k)
            return J.method_includes(rest, k)
          end), function(k)
            return J.array({n, k})
          end)
        end)
        do
          local _ = J.method_sort(pairs, function(_t40, _t42)
            local _t41 = _t40
            local a = J.get(_t41, 0)
            local b = J.get(_t41, 1)
            local _t43 = _t42
            local c = J.get(_t43, 0)
            local d = J.get(_t43, 1)
            return J.orElse(J.sub(J.Number(J.gt(J.Math_abs(J.sub(a, b)), 1)), J.Number(J.gt(J.Math_abs(J.sub(c, d)), 1))), function()
              return J.sub(dist(c, p), dist(a, p))
            end)
          end)
        end
        if J.test(J.get(pairs, "length")) then
          seat = p
          do
            local _t44 = J.get(pairs, 0)
            body = J.get(_t44, 0)
            writing = J.get(_t44, 1)
            break
          end
        end
      end
    end
    if J.test(seat == nil) then
      return false
    end
    if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(enabled, function()
      return f.twinGallery
    end), function()
      return seat == 17
    end), function()
      return J.get(g, 9).kind == "enemy"
    end), function()
      return not J.test(J.get(g, 9).drop)
    end), function()
      return not J.test(J.get(g, 9).gateKey)
    end), function()
      return safe(9)
    end), function()
      return not J.test(J.get(g, 9).guardian)
    end), function()
      return H.rules.enemyFits(g, 17, J.get(g, 9).type, 9)
    end)) then
      J.set(g, 17, J.get(g, 9))
      J.set(g, 9, {kind = "empty"})
      seat = 9
    end
    local spare = J.method_filter(free, function(n)
      return J.andThen(J.get(g, n).kind == "empty", function()
        return not J.test(J.method_includes(J.array({
          seat,
          body,
          writing
        }), n))
      end)
    end)
    local chest = J.coalesce(J.method_find(all, function(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.get(g, p).kind == "woodChest", function()
        return not J.test(J.get(g, p).visit)
      end), function()
        return not J.test(J.get(g, p).ambushDrop)
      end), function()
        return not J.test(J.get(g, p).mimicGear)
      end), function()
        return safe(p)
      end)
    end), function()
      return J.method_pop(spare)
    end)
    if J.test(chest == nil) then
      return false
    end
    local existing = J.method_find(all, function(p)
      return J.andThen(J.andThen(J.andThen(J.get(g, p).type == "fireImp", function()
        return not J.test(J.get(g, p).guardian)
      end), function()
        return not J.test(J.get(g, p).drop)
      end), function()
        return safe(p)
      end)
    end)
    local eye = J.coalesce(J.coalesce(existing, function()
      return J.method_find(spare, function(p)
        return not J.test(J.method_includes(f.route, p))
      end)
    end), function()
      return J.get(spare, 0)
    end)
    if J.test(eye == nil) then
      return false
    end
    J.set(g, body, {kind = "fallenHero"})
    J.set(g, writing, {
      kind = "bloodWriting",
      fragment = "grimmWill23"
    })
    if J.test(not J.test((function()
      local obj = J.get(s, "clues")
      if J.present(obj) then
        return J.method_includes(obj, "lievMemory23")
      end
    end)())) then
      local under = (function()
        if J.test(J.get(g, chest).kind == "woodChest") then
          return (function()
            local result = {}
            J.copyInto(result, J.get(g, chest))
            result.mimicAmbush = false
            result.ambushCleared = true
            return result
          end)()
        else
          return J.null
        end
      end)()
      J.set(g, chest, {
        kind = "woodChest",
        mimicAmbush = true,
        ambushDrop = (function()
          local result = {}
          result.kind = "lievBear"
          result.decoration = "greenBear"
          result.fragment = "lievMemory23"
          J.copyInto(result, (function()
            if J.test(under) then
              return {under = under}
            else
              return {}
            end
          end)())
          return result
        end)()
      })
    end
    if J.test(not J.test((function()
      local obj = J.get(s, "clues")
      if J.present(obj) then
        return J.method_includes(obj, "mabelMemory23")
      end
    end)())) then
      if J.test(existing == nil) then
        J.set(g, eye, H.enemy("fireImp", 22))
      end
      J.set(J.get(g, eye), "wineEye", true)
    end
    J.set(f, "wineStory", {
      seat = seat,
      phase = (function()
        if J.test(enabled) then
          return "wine"
        else
          return "off"
        end
      end)(),
      page = 0
    })
    if J.test(enabled) then
      J.set(g, seat, {kind = "empty", decoration = "wineSeat"})
    end
    return true
  end
  
  function F.prepareThirteenthStory(s)
    local f = J.get(s.floors, 12)
    if J.test(not J.test(J.get(J.get(f, "route"), "length"))) then
      return true
    end
    local g = f.grid
    local occupied = (function()
      if J.test(s.floor == 12) then
        return s.pos
      else
        return -J.num(1)
      end
    end)()
    local guest = J.andThen(not J.test(s.mabelLost), function()
      return H.rules.npcEventEnabled(H.Magic.config, "mabelRest", 13, "mabelThirteen")
    end)
    local old = J.method_findIndex(g, function(t)
      return t.thirteenthGuest
    end)
    local road = H.floorAccess(f)
    
    local function center(p)
      return J.add(J.Math_abs(J.sub(J.rem(p, F.N), 3.5)), J.Math_abs(J.sub(J.shr(p, 3), 3.5)))
    end
    
    local middle = J.method_sort(J.method_map(g, function(_, p)
      return p
    end), function(a, b)
      return J.orElse(J.sub(center(a), center(b)), function()
        return J.sub(a, b)
      end)
    end)
    
    local function free(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(p ~= occupied, function()
        return not J.test(H.floorEnd(f, p))
      end), function()
        return not J.test(H.treasure.reserved(f, p))
      end), function()
        return not J.test(J.get(g, p).landing)
      end), function()
        return H.actorAnchor(g, p) == p
      end)
    end
    
    if J.test(not J.test(f.thirteenthSleepersReady)) then
      local missing = J.method_filter(F.thirteenthSleepers, function(type)
        return not J.test(J.method_some(g, function(t)
          return t.type == type
        end))
      end)
      local seats = J.method_filter(middle, function(p)
        return J.andThen(J.andThen(J.andThen(free(p), function()
          return J.method_has(road, p)
        end), function()
          return J.get(g, p).kind == "empty"
        end), function()
          return J.get(J.Object_keys(J.get(g, p)), "length") == 1
        end)
      end)
      if J.test(J.lt(J.get(seats, "length"), J.get(missing, "length"))) then
        return false
      end
      for _, _t112 in J.iter(missing) do
        local type = _t112
        local others = J.method_filter(middle, function(p)
          return J.method_includes(F.thirteenthSleepers, J.get(g, p).type)
        end)
        
        local function gap(p)
          return J.Math_min(table.unpack(J.concat(J.method_map(others, function(n)
            return J.add(J.Math_abs(J.sub(J.rem(n, F.N), J.rem(p, F.N))), J.Math_abs(J.sub(J.shr(n, 3), J.shr(p, 3))))
          end))))
        end
        
        do
          local _ = J.method_sort(seats, function(a, b)
            return J.sub(gap(b), gap(a))
          end)
        end
        J.set(g, J.method_shift(seats), H.enemy(type, 12))
      end
      J.set(f, "thirteenthSleepersReady", true)
    end
    if J.test(not J.test(guest)) then
      return true
    end
    local landing = H.stairLanding(f, f.start)
    
    local function usable(p)
      return J.andThen(J.andThen(J.andThen(not J.test(J.method_includes(f.route, p)), function()
        return not J.test(J.method_some(H.neighbors(p), function(n)
          return J.orElse(J.orElse(J.orElse(J.orElse(H.floorEnd(f, n), function()
            return n == landing
          end), function()
            return J.get(g, n).kind == "door"
          end), function()
            return J.get(g, n).openGate
          end), function()
            return J.get(g, n).prisonGate
          end)
        end))
      end), function()
        return H.npcRoomSeat(f, p)
      end), function()
        return H.fitsOtherNpcs(f, p)
      end)
    end
    
    if J.test(J.andThen(J.andThen(J.ge(old, 0), function()
      return usable(old)
    end), function()
      return J.method_some(H.neighbors(old), function(n)
        return J.method_has(road, n)
      end)
    end)) then
      return true
    end
    local visitor = (function()
      if J.test(J.ge(old, 0)) then
        return J.get(g, old)
      else
        return {kind = "mabelRest", thirteenthGuest = true}
      end
    end)()
    if J.test(J.ge(old, 0)) then
      J.set(g, old, {
        kind = (function()
          if J.test(J.andThen(J.andThen(visitor.carvedNook, function()
            return not J.test(J.method_includes(f.route, old))
          end), function()
            return old ~= occupied
          end)) then
            return "wall"
          else
            return "empty"
          end
        end)()
      })
    end
    local reached = H.floorAccess(f)
    local open = H.floorAccess(f, true)
    local seats = J.method_filter(middle, function(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(p ~= old, function()
        return free(p)
      end), function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end), function()
        return J.orElse(H.plannedWall(J.get(g, p)), function()
          return J.get(g, p).kind == "empty"
        end)
      end), function()
        return usable(p)
      end), function()
        return J.method_some(H.neighbors(p), function(n)
          return J.method_has(reached, n)
        end)
      end)
    end)
    local nearest = J.get(seats, 0)
    local seat = J.coalesce(J.method_find(seats, function(p)
      return J.andThen(center(p) == center(nearest), function()
        return J.method_some(H.neighbors(p), function(n)
          return J.method_has(open, n)
        end)
      end)
    end), function()
      return nearest
    end)
    if J.test(seat == nil) then
      if J.test(J.ge(old, 0)) then
        J.set(g, old, visitor)
      end
      return false
    end
    J.set(visitor, "carvedNook", J.get(g, seat).kind == "wall")
    J.set(g, seat, visitor)
    return true
  end
  
  function F.prepareTwelfthGuest(s)
    local placeInRoom, clearApproach, f, g, old, guest, landing, occupied, walk, reachable, safe, install, reserved, fixed, bare, shops, masonry, front, cells, mentorSeats, chamber, frontSite, distance, close
    
    function placeInRoom()
      local seat = shops()
      if J.test(seat ~= nil) then
        return install(seat)
      end
      local approach = reachable()
      for _, _t106 in J.iter(close) do
        local p = _t106
        do
          local t = J.get(g, p)
          local resident = J.andThen(t.kind == "mabelRest", function()
            return not J.test(t.fifthVisit)
          end)
          if not J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.andThen(not J.test(resident), function()
            return not J.test(J.method_includes(J.array({
              "gem",
              "key",
              "potion",
              "campfire"
            }), t.kind))
          end), function()
            return fixed(p)
          end), function()
            return J.method_includes(f.route, p)
          end), function()
            return not J.test(J.method_some(H.neighbors(p), function(n)
              return J.method_has(approach, n)
            end))
          end), function()
            return not J.test(safe(p))
          end)) then
            local candidates = J.method_filter(close, function(n)
              return J.andThen(J.andThen(J.andThen(n ~= p, function()
                return not J.test(J.method_includes(f.route, n))
              end), function()
                return chamber(n)
              end), function()
                return (function()
                  if J.test(resident) then
                    return J.andThen(H.npcRoomSeat(f, n), function()
                      return H.fitsOtherNpcs(f, n)
                    end)
                  else
                    return frontSite(n)
                  end
                end)()
              end)
            end)
            local destination = J.coalesce(J.method_find(candidates, frontSite), function()
              return (function()
                if J.test(resident) then
                  return J.method_find(candidates, function(n)
                    return J.method_some(H.neighbors(n), function(q)
                      return J.method_has(H.floorAccess(f), q)
                    end)
                  end)
                else
                  return nil
                end
              end)()
            end)
            if not J.test(destination == nil) then
              if J.test(resident) then
                J.set(t, "carvedNook", J.get(g, destination).kind == "wall")
              end
              J.set(g, destination, t)
              J.set(g, p, {kind = "empty"})
              return install(p)
            end
          end
        end
      end
      return false
    end
    
    function clearApproach(remaining, movedFrom, movedTo)
      if movedFrom == nil then
        movedFrom = -J.num(1)
      end
      if movedTo == nil then
        movedTo = -J.num(1)
      end
      local approach = reachable()
      for _, _t108 in J.iter(front) do
        local p = _t108
        if not J.test(p == movedTo) then
          do
            local foe = J.get(g, p)
            if not J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(not J.test(J.method_includes(J.array({"enemy", "orb"}), foe.kind)), function()
              return foe.guardian
            end), function()
              return foe.exit
            end), function()
              return foe.gateKey
            end), function()
              return foe.prisonLord
            end), function()
              return foe.sealedGuard
            end), function()
              return foe.vaultLoot
            end), function()
              return foe.prisonLoot
            end), function()
              return foe.portalChallenge
            end), function()
              return fixed(p)
            end), function()
              return not J.test(J.method_some(H.neighbors(p), function(n)
                return J.method_has(approach, n)
              end))
            end), function()
              return J.andThen(foe.kind == "enemy", function()
                return J.get(H.rules.enemyFootprint(foe.type).body, "length") ~= 1
              end)
            end)) then
              for _, _t110 in J.iter(close) do
                local n = _t110
                if not J.test(J.orElse(J.orElse(J.orElse(n == p, function()
                  return n == movedFrom
                end), function()
                  return fixed(n)
                end), function()
                  return not J.test(frontSite(n))
                end)) then
                  do
                    local t = J.get(g, n)
                    local nook = J.andThen(t.kind == "wall", function()
                      return chamber(n)
                    end)
                    if not J.test(J.andThen(J.andThen(foe.kind == "orb", function()
                      return J.Number_isInteger(foe.mentorSeat)
                    end), function()
                      return H.firstOrbSeat(f, n, foe.mentorSeat, true) == nil
                    end)) and not J.test(J.andThen(not J.test(nook), function()
                      return J.orElse(J.orElse(J.orElse(J.orElse(not J.test(J.method_has(front, n)), function()
                        return not J.test(J.method_includes(J.array({
                          "empty",
                          "key",
                          "potion",
                          "gem",
                          "campfire"
                        }), t.kind))
                      end), function()
                        return t.visit
                      end), function()
                        return t.vaultLoot
                      end), function()
                        return t.prisonLoot
                      end)
                    end)) then
                      J.set(g, n, foe)
                      J.set(g, p, (function()
                        if J.test(nook) then
                          return {kind = "empty"}
                        else
                          return t
                        end
                      end)())
                      if J.test(J.orElse(placeInRoom(), function()
                        return J.andThen(J.gt(remaining, 1), function()
                          return clearApproach(J.sub(remaining, 1), p, n)
                        end)
                      end)) then
                        if J.test(J.andThen(foe.kind == "orb", function()
                          return J.Number_isInteger(foe.mentorSeat)
                        end)) then
                          J.set(foe, "mentorSeat", H.firstOrbSeat(f, n, foe.mentorSeat, true))
                        end
                        return true
                      end
                      J.set(g, n, t)
                      J.set(g, p, foe)
                    end
                  end
                end
              end
            end
          end
        end
      end
      return false
    end
    
    f = J.get(s.floors, 11)
    if J.test(J.orElse(not J.test(J.get(J.get(f, "route"), "length")), function()
      return not J.test(H.rules.npcEventEnabled(H.Magic.config, "merchant", 12, "twelfthTrain"))
    end)) then
      return true
    end
    g = f.grid
    old = J.method_findIndex(g, function(t)
      return t.twelfthGuest
    end)
    guest = J.orElse(J.get(g, old), function()
      return {kind = "merchant", twelfthGuest = true}
    end)
    landing = H.stairLanding(f, f.start)
    occupied = (function()
      if J.test(s.floor == 11) then
        return s.pos
      else
        return -J.num(1)
      end
    end)()
    
    function walk(n)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(H.floorEnd(f, n)), function()
        return not J.test(J.get(g, n).visit)
      end), function()
        return not J.test(J.get(g, n).inspectOnly)
      end), function()
        return not J.test(J.get(g, n).vaultLoot)
      end), function()
        return not J.test(J.get(g, n).prisonLoot)
      end), function()
        return H.actorAnchor(g, n) == n
      end), function()
        return J.method_includes(J.array({
          "empty",
          "gem",
          "potion",
          "key",
          "soulFragment",
          "campfire"
        }), J.get(g, n).kind)
      end)
    end
    
    function reachable()
      return H.floorRegion(landing, function(n, from)
        return J.andThen(J.andThen(walk(n), function()
          return J.orElse(not J.test(J.get(g, n).approaches), function()
            return J.method_includes(J.get(g, n).approaches, from)
          end)
        end), function()
          return J.orElse(not J.test(J.get(g, from).approaches), function()
            return J.method_includes(J.get(g, from).approaches, n)
          end)
        end)
      end)
    end
    
    function safe(p)
      return J.andThen(J.gt(J.get(H.neighbors(p), "length"), 2), function()
        return H.npcRoomSeat(f, p)
      end)
    end
    
    if J.test(J.andThen(J.ge(old, 0), function()
      return safe(old)
    end)) then
      local road = reachable()
      if J.test(J.method_some(H.neighbors(old), function(n)
        return J.method_has(road, n)
      end)) then
        return true
      end
    end
    if J.test(J.ge(old, 0)) then
      J.set(g, old, {
        kind = (function()
          if J.test(guest.carvedNook) then
            return "wall"
          else
            return "empty"
          end
        end)()
      })
    end
    
    function install(p)
      J.set(guest, "carvedNook", J.get(g, p).kind == "wall")
      J.set(g, p, guest)
      return true
    end
    
    reserved = f.twelfthShopSeat
    if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.Number_isInteger(reserved), function()
      return reserved ~= occupied
    end), function()
      return J.orElse(J.get(g, reserved).kind == "empty", function()
        return H.plannedWall(J.get(g, reserved))
      end)
    end), function()
      return safe(reserved)
    end), function()
      return J.method_includes(H.neighbors(reserved), landing)
    end)) then
      return install(reserved)
    end
    
    function fixed(p)
      return J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(p == occupied, function()
        return p == f.start
      end), function()
        return p == f.exit
      end), function()
        return J.get(g, p).landing
      end), function()
        return H.treasure.reserved(f, p)
      end), function()
        return J.ge(H.rules.coveringBoss(g, p), 0)
      end), function()
        return J.andThen(s.floor == 11, function()
          return J.orElse(p == J.get(J.get(s, "activeBattle"), "p"), function()
            return p == J.get(J.get(s, "failedGuardian"), "p")
          end)
        end)
      end)
    end
    
    function bare(p)
      return J.andThen(J.orElse(H.plannedWall(J.get(g, p)), function()
        return J.get(g, p).kind == "empty"
      end), function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end)
    end
    
    function shops()
      local road = reachable()
      return J.method_find(J.method_flatMap(J.concat(road), H.neighbors), function(p)
        return J.andThen(J.andThen(J.andThen(J.andThen(not J.test(fixed(p)), function()
          return not J.test(J.method_includes(f.route, p))
        end), function()
          return bare(p)
        end), function()
          return safe(p)
        end), function()
          return H.fitsOtherNpcs(f, p)
        end)
      end)
    end
    
    function masonry(n)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.get(g, n).kind ~= "wall", function()
        return J.get(g, n).kind ~= "door"
      end), function()
        return not J.test(J.get(g, n).openGate)
      end), function()
        return not J.test(J.get(g, n).prisonGate)
      end), function()
        return not J.test(H.floorEnd(f, n))
      end)
    end
    
    front = H.floorRegion(landing, masonry)
    cells = J.method_map(g, function(_, p)
      return p
    end)
    mentorSeats = J.newSet(J.method_filter(J.method_flatMap(g, function(t)
      return J.array({
        t.mentorSeat,
        J.get(J.get(t, "drop"), "mentorSeat")
      })
    end), J.Number.isInteger))
    
    function chamber(p)
      return J.andThen(J.andThen(J.andThen(not J.test(J.method_has(mentorSeats, p)), function()
        return not J.test(fixed(p))
      end), function()
        return bare(p)
      end), function()
        return F.npcTerrainSeat(f, p)
      end)
    end
    
    function frontSite(p)
      return J.orElse(J.method_has(front, p), function()
        return J.method_some(H.neighbors(p), function(n)
          return J.method_has(front, n)
        end)
      end)
    end
    
    function distance(p)
      return J.add(J.Math_abs(J.sub(J.rem(p, F.N), J.rem(landing, F.N))), J.Math_abs(J.sub(J.shr(p, 3), J.shr(landing, 3))))
    end
    
    close = J.method_sort(J.method_slice(cells), function(a, b)
      return J.sub(distance(a), distance(b))
    end)
    if J.test(placeInRoom()) then
      return true
    end
    if J.test(clearApproach(2)) then
      return true
    end
    return false
  end
  
  function F.prepareLateTrain(s, depth)
    local f = J.get(s.floors, J.sub(depth, 1))
    if J.test(J.orElse(not J.test(J.get(J.get(f, "route"), "length")), function()
      return f.lateTrainReady
    end)) then
      return true
    end
    local g = f.grid
    local home = J.get(f.route, 1)
    local occupied = (function()
      if J.test(s.floor == f.index) then
        return s.pos
      else
        return -J.num(1)
      end
    end)()
    
    local function dist(p, q)
      return J.add(J.Math_abs(J.sub(J.rem(p, F.N), J.rem(q, F.N))), J.Math_abs(J.sub(J.shr(p, 3), J.shr(q, 3))))
    end
    
    local road = J.concat(H.floorAccess(f))
    local open = H.floorAccess(f, true)
    
    local function plain(p)
      return J.andThen(J.andThen(J.andThen(J.get(g, p).kind == "empty", function()
        return J.get(J.Object_keys(J.get(g, p)), "length") == 1
      end), function()
        return p ~= occupied
      end), function()
        return H.actorAnchor(g, p) == p
      end)
    end
    
    local seats = J.array({})
    
    local function usable(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(p ~= home, function()
        return p ~= occupied
      end), function()
        return J.method_has(open, p)
      end), function()
        return H.actorAnchor(g, p) == p
      end), function()
        return not J.test(J.get(g, p).landing)
      end), function()
        return not J.test(J.get(g, p).guardian)
      end), function()
        return not J.test(J.get(g, p).sealedGuard)
      end), function()
        return not J.test(J.get(g, p).drop)
      end), function()
        return not J.test(J.get(g, p).visit)
      end), function()
        return not J.test(J.get(g, p).decoration)
      end), function()
        return not J.test(J.get(g, p).rounds)
      end), function()
        return J.orElse(plain(p), function()
          return J.method_includes(J.array({
            "orb",
            "gem",
            "potion",
            "enemy"
          }), J.get(g, p).kind)
        end)
      end)
    end
    
    local options = J.method_sort(J.method_filter(road, usable), function(a, b)
      return J.orElse(J.sub(dist(a, home), dist(b, home)), function()
        return J.sub(J.Number(not J.test(plain(a))), J.Number(not J.test(plain(b))))
      end)
    end)
    if J.test(depth == 19) then
      local pairs = J.method_flatMap(options, function(p)
        return J.method_map(J.method_filter(options, function(q)
          return J.andThen(q == J.add(p, 1), function()
            return J.shr(q, 3) == J.shr(p, 3)
          end)
        end), function(q)
          return J.array({p, q})
        end)
      end)
      
      local function cost(pair)
        return J.method_reduce(pair, function(v, p)
          return J.add(J.add(v, J.mul(dist(p, home), 4)), J.Number(not J.test(plain(p))))
        end, 0)
      end
      
      do
        local _ = J.method_push(seats, table.unpack(J.concat(J.orElse(J.get(J.method_sort(pairs, function(a, b)
          return J.sub(cost(a), cost(b))
        end), 0), function()
          return J.method_slice(options, 0, 2)
        end))))
      end
    else
      local _ = J.method_push(seats, table.unpack(J.concat(J.method_slice(options, 0, 1))))
    end
    if J.test(J.get(seats, "length") ~= J.sub(depth, 17)) then
      return false
    end
    
    local function outside(p)
      return J.andThen(not J.test((function()
        local obj = J.get(J.get(f, "vaultRoom"), "soloCells")
        if J.present(obj) then
          return J.method_includes(obj, p)
        end
      end)()), function()
        return not J.test(H.treasure.reserved(f, p))
      end)
    end
    
    local free = J.method_sort(J.method_filter(road, function(p)
      return J.andThen(J.andThen(plain(p), function()
        return not J.test(J.method_includes(seats, p))
      end), function()
        return outside(p)
      end)
    end), function(a, b)
      return J.sub(dist(b, home), dist(a, home))
    end)
    local moves = J.array({})
    for _, _t123 in J.iter(seats) do
      local p = _t123
      if not J.test(plain(p)) then
        local q = J.method_findIndex(free, function(n)
          return J.andThen(J.method_has(open, n), function()
            return J.gt(J.get(free, "length"), (function()
              if J.test(depth == 18) then
                return 1
              else
                return 2
              end
            end)())
          end)
        end)
        local _ = J.test(J.ge(q, 0)) and J.method_push(moves, J.array({
          p,
          J.get(J.method_splice(free, q, 1), 0)
        }))
      end
    end
    local carriers = J.array({})
    for _, _t125 in J.iter(J.array({
      J.array({"voltOrb", "sabina"}),
      J.array({"frostEye", "emma"})
    })) do
      local _t126 = _t125
      local type = J.get(_t126, 0)
      local author = J.get(_t126, 1)
      do
        local id = J.add(J.add(author, "Diary"), depth)
        if not J.test(J.orElse(J.method_some(g, function(t)
          return t.fragment == id
        end), function()
          return (function()
            local obj = J.get(s, "clues")
            if J.present(obj) then
              return J.method_includes(obj, id)
            end
          end)()
        end)) then
          local function eligible(p)
            return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(outside(p), function()
              return not J.test(J.method_includes(seats, p))
            end), function()
              return p ~= occupied
            end), function()
              return J.get(g, p).kind == "enemy"
            end), function()
              return not J.test(J.get(g, p).guardian)
            end), function()
              return not J.test(J.get(g, p).ashTrial)
            end), function()
              return not J.test(J.get(g, p).sealedGuard)
            end), function()
              return not J.test(F.isSoulGuard(J.get(g, p)))
            end), function()
              return not J.test(J.get(g, p).drop)
            end), function()
              return not J.test(J.get(g, p).rounds)
            end), function()
              return not J.test(J.get(g, p).storyDiaryDrop)
            end), function()
              return not J.test(J.method_some(carriers, function(_t128)
                local _t129 = _t128
                local q = J.get(_t129, 0)
                return p == q
              end))
            end)
          end
          
          local at = J.method_find(road, function(p)
            return J.andThen(J.get(g, p).type == type, function()
              return eligible(p)
            end)
          end)
          local swap = J.get(J.method_sort(J.method_filter(road, function(p)
            return J.andThen(eligible(p), function()
              return not J.test(J.method_includes(J.array({"voltOrb", "frostEye"}), J.get(g, p).type))
            end)
          end), function(a, b)
            return J.sub(dist(b, J.coalesce(J.get(J.get(carriers, 0), 0), function()
              return home
            end)), dist(a, J.coalesce(J.get(J.get(carriers, 0), 0), function()
              return home
            end)))
          end), 0)
          local p = J.coalesce(J.coalesce(at, function()
            return swap
          end), function()
            return (function()
              if J.test(J.gt(J.get(free, "length"), (function()
                if J.test(depth == 18) then
                  return 1
                else
                  return 0
                end
              end)())) then
                return J.method_shift(free)
              else
                return nil
              end
            end)()
          end)
          if J.test(p == nil) then
            return false
          end
          do
            local _ = J.method_push(carriers, J.array({
              p,
              (function()
                if J.test(J.looseEqual(at, J.null)) then
                  return H.enemy(type, f.index)
                else
                  return J.get(g, p)
                end
              end)(),
              id
            }))
          end
        end
      end
    end
    local letter = J.andThen(J.andThen(depth == 18, function()
      return not J.test((function()
        local obj = J.get(s, "clues")
        if J.present(obj) then
          return J.method_includes(obj, "sabinaLetter18")
        end
      end)())
    end), function()
      return not J.test(J.method_some(g, function(t)
        return t.fragment == "sabinaLetter18"
      end))
    end)
    if J.test(J.andThen(letter, function()
      return not J.test(J.get(free, "length"))
    end)) then
      return false
    end
    for _, _t130 in J.iter(moves) do
      local _t131 = _t130
      local p = J.get(_t131, 0)
      local q = J.get(_t131, 1)
      J.set(g, q, J.get(g, p))
      J.set(g, p, {kind = "empty"})
    end
    for _, _t133 in J.iter(carriers) do
      local _t134 = _t133
      local p = J.get(_t134, 0)
      local e = J.get(_t134, 1)
      local id = J.get(_t134, 2)
      J.set(g, p, (function()
        local result = {}
        J.copyInto(result, e)
        result.storyDiaryDrop = id
        return result
      end)())
    end
    if J.test(letter) then
      J.set(g, J.method_pop(free), {
        kind = "karlLetter",
        fragment = "sabinaLetter18"
      })
    end
    J.set(f, "trainSeats", seats)
    J.set(f, "lateTrainReady", true)
    return true
  end
  
  function F.prepareNineteenthKey(s)
    local f = J.get(s.floors, 18)
    if J.test(J.orElse(not J.test(J.get(f, "lateTrainReady")), function()
      return f.trainKeyChecked
    end)) then
      return true
    end
    local carried = (function()
      if J.test(J.Math_max(s.floor, J.coalesce(s.deepest, function()
        return 0
      end)) == f.index) then
        return s.keys
      else
        return {}
      end
    end)()
    if J.test(J.andThen(J.andThen(J.method_some(f.grid, function(t)
      return J.andThen(J.andThen(t.kind == "door", function()
        return t.routeLock
      end), function()
        return t.color == "gold"
      end)
    end), function()
      return not J.test(H.treasure.routePossible(f, carried))
    end), function()
      return H.treasure.routePossible(f, (function()
        local result = {}
        J.copyInto(result, carried)
        result.gold = J.add(J.orElse(carried.gold, function()
          return 0
        end), 1)
        return result
      end)())
    end)) then
      local front = H.floorAccess(f, true)
      local seat = J.method_find(J.concat(front), function(p)
        local tile = J.get(f.grid, p)
        return J.andThen(J.andThen(J.andThen(J.andThen(tile.kind == "empty", function()
          return J.get(J.Object_keys(tile), "length") == 1
        end), function()
          return not J.test((function()
            local obj = J.get(f, "trainSeats")
            if J.present(obj) then
              return J.method_includes(obj, p)
            end
          end)())
        end), function()
          return not J.test(H.treasure.reserved(f, p, "key"))
        end), function()
          return not J.test(J.andThen(s.floor == f.index, function()
            return p == s.pos
          end))
        end)
      end)
      local p = J.coalesce(seat, function()
        return J.get(f.route, 1)
      end)
      local tile = J.get(f.grid, p)
      if J.test(J.orElse(J.orElse(not J.test(J.method_has(front, p)), function()
        return tile.kind ~= "empty"
      end), function()
        return J.method_some(J.Object_keys(tile), function(k)
          return J.andThen(k ~= "kind", function()
            return k ~= "landing"
          end)
        end)
      end)) then
        return false
      end
      J.set(f.grid, p, (function()
        local result = {}
        J.copyInto(result, tile)
        result.kind = "key"
        result.color = "gold"
        return result
      end)())
    end
    J.set(f, "trainKeyChecked", true)
    return true
  end
  
  function F.prepareMiddleStories(s)
    for _, _t114 in J.iter(J.array({
      14,
      15,
      16,
      17
    })) do
      local depth = _t114
      do
        local f = J.get(s.floors, J.sub(depth, 1))
        if not J.test(J.orElse(not J.test(J.get(J.get(f, "route"), "length")), function()
          return J.andThen(f.middleStoryReady, function()
            return J.orElse(depth ~= 14, function()
              return f.iceDiaryReady
            end)
          end)
        end)) then
          local g = f.grid
          local access = J.concat(H.floorAccess(f))
          local occupied = (function()
            if J.test(s.floor == f.index) then
              return s.pos
            else
              return -J.num(1)
            end
          end)()
          
          local function plain(p)
            return J.andThen(J.andThen(J.andThen(p ~= occupied, function()
              return J.get(g, p).kind == "empty"
            end), function()
              return J.get(J.Object_keys(J.get(g, p)), "length") == 1
            end), function()
              return H.actorAnchor(g, p) == p
            end)
          end
          
          local function distance(a, b)
            return J.add(J.Math_abs(J.sub(J.rem(a, F.N), J.rem(b, F.N))), J.Math_abs(J.sub(J.shr(a, 3), J.shr(b, 3))))
          end
          
          local function near(list, p)
            return J.method_sort(J.concat(list), function(a, b)
              return J.sub(distance(a, p), distance(b, p))
            end)
          end
          
          local free = J.method_filter(access, plain)
          if J.test(depth == 14) then
            if J.test(J.andThen(J.andThen(J.andThen(not J.test(f.iceDiaryReady), function()
              return not J.test(f.emmaDiaryDropped)
            end), function()
              return not J.test((function()
                local obj = J.get(s, "clues")
                if J.present(obj) then
                  return J.method_includes(obj, "emmaDiary14")
                end
              end)())
            end), function()
              return not J.test(J.method_some(g, function(t)
                return J.orElse(t.fragment == "emmaDiary14", function()
                  return t.type == "frostEye"
                end)
              end))
            end)) then
              local site = J.get(near(J.method_filter(free, function(p)
                return not J.test((function()
                  local obj = J.get(J.get(f, "vaultRoom"), "soloCells")
                  if J.present(obj) then
                    return J.method_includes(obj, p)
                  end
                end)())
              end), f.start), 0)
              if J.test(site == nil) then
                return false
              end
              J.set(g, site, H.enemy("frostEye", f.index))
            end
            J.set(f, "iceDiaryReady", true)
            if J.test(f.middleStoryReady) then
              goto lbl_626
            end
            local treasureSeat = J.get(near(J.method_filter(access, function(p)
              return J.andThen(J.lt(H.rules.coveringBoss(g, p), 0), function()
                return J.orElse(J.andThen(J.get(g, p).kind == "woodChest", function()
                  return not J.test(J.get(g, p).mimicGear)
                end), function()
                  return plain(p)
                end)
              end)
            end), f.exit), 0)
            if J.test(treasureSeat == nil) then
              return false
            end
            local under = J.get(g, treasureSeat)
            J.set(g, treasureSeat, {
              kind = "woodChest",
              vaultLoot = under.vaultLoot,
              mimicAmbush = true,
              ambushDrop = {
                kind = "lievBear",
                decoration = "greenBear",
                fragment = "lievMemory14",
                under = (function()
                  local result = {}
                  J.copyInto(result, under)
                  result.mimicAmbush = false
                  result.ambushCleared = true
                  return result
                end)()
              }
            })
            local guard = J.get(J.get(f, "vaultRoom"), "guard")
            if J.test(J.andThen(J.andThen(J.Number_isInteger(guard), function()
              return J.get(g, guard).kind == "empty"
            end), function()
              return not J.test((function()
                local obj = J.get(s, "clues")
                if J.present(obj) then
                  return J.method_includes(obj, "mabelMemory14")
                end
              end)())
            end)) then
              do
                local _ = F.tenthPrize(s, f, guard, "mabelMemory14")
              end
            end
          elseif J.test(depth == 15) then
            local gates = J.method_sort(J.method_flatMap(g, function(t, p)
              return (function()
                if J.test(J.orElse(J.andThen(t.color == "blood", function()
                  return t.kind == "door"
                end), function()
                  return t.openGate
                end)) then
                  return J.array({p})
                else
                  return J.array({})
                end
              end)()
            end), function(a, b)
              return J.sub(J.Number(not J.test(not J.test(J.get(g, a).openGate))), J.Number(not J.test(not J.test(J.get(g, b).openGate))))
            end)
            local chest, bear, inside
            for _, _t116 in J.iter(gates) do
              local gate = _t116
              do
                local outside = H.floorRegion(f.start, function(p)
                  return J.andThen(p ~= gate, function()
                    return J.get(g, p).kind ~= "wall"
                  end)
                end)
                inside = J.method_filter(access, function(p)
                  return J.andThen(p ~= gate, function()
                    return not J.test(J.method_has(outside, p))
                  end)
                end)
                local candidates = J.method_sort(J.method_filter(inside, function(p)
                  return J.orElse(J.method_includes(J.array({
                    "woodChest",
                    "goldChest",
                    "sealedChest"
                  }), J.get(g, p).kind), function()
                    return plain(p)
                  end)
                end), function(a, b)
                  return J.sub(J.Number(plain(a)), J.Number(plain(b)))
                end)
                for _, _t118 in J.iter(candidates) do
                  local p = _t118
                  do
                    local q = J.coalesce(J.method_find(H.neighbors(p), function(n)
                      return J.andThen(J.method_includes(inside, n), function()
                        return plain(n)
                      end)
                    end), function()
                      return J.method_find(H.neighbors(p), function(n)
                        return J.andThen(H.plannedWall(J.get(g, n)), function()
                          return J.method_every(H.neighbors(n), function(k)
                            return J.orElse(J.get(g, k).kind == "wall", function()
                              return J.method_includes(inside, k)
                            end)
                          end)
                        end)
                      end)
                    end)
                    if J.test(q ~= nil) then
                      chest = p
                      bear = q
                      break
                    end
                  end
                end
                if J.test(chest ~= nil) then
                  break
                end
              end
            end
            local sites = near(J.method_filter(free, function(p)
              return not J.test((function()
                local obj = inside
                if J.present(obj) then
                  return J.method_includes(obj, p)
                end
              end)())
            end), f.start)
            local corpse = J.coalesce(J.method_find(sites, function(p)
              return J.method_some(H.neighbors(p), function(n)
                return J.method_includes(J.array({
                  "empty",
                  "gem",
                  "potion",
                  "key",
                  "orb"
                }), J.get(g, n).kind)
              end)
            end), function()
              return J.get(sites, 0)
            end)
            if J.test(J.orElse(chest == nil, function()
              return corpse == nil
            end)) then
              return false
            end
            if J.test(plain(chest)) then
              J.set(g, chest, {kind = "woodChest"})
            end
            J.set(g, bear, {
              kind = "lievBear",
              decoration = "greenBear",
              fragment = "lievMemory15"
            })
            J.set(g, corpse, {
              kind = "karlLetter",
              fragment = "sabinaDiary15",
              searchDiary = true
            })
          elseif J.test(depth == 17) then
            local road = J.newSet(f.route)
            local sites = near(free, f.start)
            
            local function firstGuard()
              return J.method_find(f.route, function(p)
                return J.andThen(J.andThen(J.get(g, p).kind == "enemy", function()
                  return not J.test(J.get(g, p).guardian)
                end), function()
                  return not J.test(J.get(g, p).ashTrial)
                end)
              end)
            end
            
            local added = J.array({})
            for _, _t120 in J.iter(J.array({
              J.array({
                "voltOrb",
                "sabinaDiary17"
              }),
              J.array({
                "frostEye",
                "emmaDiary17"
              })
            })) do
              local _t121 = _t120
              local type = J.get(_t121, 0)
              local fragment = J.get(_t121, 1)
              if not J.test(J.orElse(J.method_some(g, function(t)
                return t.fragment == fragment
              end), function()
                return (function()
                  local obj = J.get(s, "clues")
                  if J.present(obj) then
                    return J.method_includes(obj, fragment)
                  end
                end)()
              end)) then
                do
                  local existing = J.method_find(access, function(p)
                    return J.andThen(J.andThen(J.get(g, p).type == type, function()
                      return not J.test(J.get(g, p).guardian)
                    end), function()
                      return not J.test(J.get(g, p).ashTrial)
                    end)
                  end)
                  local slot = J.coalesce(J.coalesce(J.coalesce(J.coalesce(existing, function()
                    return (function()
                      if J.test(firstGuard() == nil) then
                        return J.method_find(f.route, plain)
                      else
                        return nil
                      end
                    end)()
                  end), function()
                    return J.method_find(sites, function(p)
                      return J.andThen(J.andThen(plain(p), function()
                        return not J.test(J.method_has(road, p))
                      end), function()
                        return J.method_every(added, function(q)
                          return J.gt(distance(p, q), 2)
                        end)
                      end)
                    end)
                  end), function()
                    return J.method_find(sites, function(p)
                      return J.andThen(plain(p), function()
                        return not J.test(J.method_has(road, p))
                      end)
                    end)
                  end), function()
                    return J.method_find(sites, plain)
                  end)
                  if J.test(slot == nil) then
                    return false
                  end
                  if J.test(existing == nil) then
                    J.set(g, slot, H.enemy(type, f.index))
                  end
                  J.set(J.get(g, slot), "storyDiaryDrop", fragment)
                  local _ = J.method_push(added, slot)
                end
              end
            end
            local first = J.coalesce(firstGuard(), function()
              return J.method_find(f.route, plain)
            end)
            if J.test(first == nil) then
              return false
            end
            if J.test(plain(first)) then
              J.set(g, first, H.enemy("voltOrb", f.index))
            end
            J.set(J.get(g, first), "lievQuestion", true)
            if J.test(J.andThen(not J.test(J.method_some(g, function(t)
              return t.fragment == "sabinaLetter17"
            end)), function()
              return not J.test((function()
                local obj = J.get(s, "clues")
                if J.present(obj) then
                  return J.method_includes(obj, "sabinaLetter17")
                end
              end)())
            end)) then
              do
                local body = J.coalesce(J.method_find(sites, function(p)
                  return J.andThen(J.andThen(plain(p), function()
                    return not J.test(J.method_has(road, p))
                  end), function()
                    return J.method_every(added, function(q)
                      return J.gt(distance(p, q), 1)
                    end)
                  end)
                end), function()
                  return J.method_find(sites, plain)
                end)
                if J.test(body == nil) then
                  return false
                end
                J.set(g, body, {
                  kind = "karlLetter",
                  fragment = "sabinaLetter17"
                })
              end
            end
          else
            local entry = J.get(f.route, 1)
            local open = H.floorAccess(f, true)
            local spare = J.get(near(J.method_filter(free, function(p)
              return J.method_has(open, p)
            end), entry), 0)
            if J.test(spare == nil) then
              return false
            end
            local gateTile = J.method_find(J.method_slice(f.route, 2), function(p)
              return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(p ~= occupied, function()
                return J.method_has(open, p)
              end), function()
                return H.actorAnchor(g, p) == p
              end), function()
                return not J.test(J.get(g, p).decoration)
              end), function()
                return not J.test(J.get(g, p).visit)
              end), function()
                return not J.test(J.get(g, p).openGate)
              end), function()
                return not J.test(J.get(g, p).landing)
              end), function()
                return J.orElse(J.orElse(plain(p), function()
                  return J.andThen(J.get(g, p).kind == "enemy", function()
                    return not J.test(J.get(g, p).guardian)
                  end)
                end), function()
                  return J.method_includes(J.array({
                    "key",
                    "potion",
                    "gem",
                    "orb"
                  }), J.get(g, p).kind)
                end)
              end)
            end)
            local guardSeat = J.coalesce(gateTile, function()
              return spare
            end)
            local writing = J.get(near(J.method_filter(free, function(p)
              return J.andThen(J.andThen(p ~= guardSeat, function()
                return p ~= spare
              end), function()
                return J.method_some(H.neighbors(p), function(n)
                  return J.andThen(J.andThen(n ~= guardSeat, function()
                    return n ~= spare
                  end), function()
                    return plain(n)
                  end)
                end)
              end)
            end), entry), 0)
            if J.test(writing == nil) then
              return false
            end
            local corpse = J.method_find(H.neighbors(writing), function(n)
              return J.andThen(J.andThen(n ~= guardSeat, function()
                return n ~= spare
              end), function()
                return plain(n)
              end)
            end)
            if J.test(J.andThen(not J.test(plain(guardSeat)), function()
              return J.get(g, guardSeat).kind ~= "enemy"
            end)) then
              J.set(g, spare, J.get(g, guardSeat))
            end
            J.set(g, writing, {
              kind = "bloodWriting",
              fragment = "grimmWill16"
            })
            J.set(g, corpse, {kind = "fallenHero"})
            J.set(g, guardSeat, (function()
              local result = {}
              J.copyInto(result, (function()
                if J.test(J.get(g, guardSeat).kind == "enemy") then
                  return J.get(g, guardSeat)
                else
                  return H.enemy("sleeperTrace", f.index)
                end
              end)())
              result.lievGateGuard = true
              return result
            end)())
          end
          J.set(f, "middleStoryReady", true)
        end
      end
      ::lbl_626::
    end
    return true
  end
  
  function F.plainStoryGround(tile)
    return J.andThen(J.get(tile, "kind") == "empty", function()
      return J.get(J.Object_keys(tile), "length") == 1
    end)
  end
  
  function F.storyGroundSeat(s, f, origin)
    local g = f.grid
    local accessible = H.floorAccess(f)
    local nearby = H.floorRegion(origin, function(n)
      return J.method_has(accessible, n)
    end)
    
    local function vacant(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.method_has(accessible, p), function()
        return F.plainStoryGround(J.get(g, p))
      end), function()
        return p ~= f.start
      end), function()
        return p ~= f.exit
      end), function()
        return not J.test(J.andThen(s.floor == f.index, function()
          return p == s.pos
        end))
      end), function()
        return H.actorAnchor(g, p) == p
      end), function()
        return J.lt(H.rules.coveringBoss(g, p), 0)
      end)
    end
    
    return J.coalesce(J.method_find(J.concat(nearby), vacant), function()
      return J.method_find(J.concat(accessible), vacant)
    end)
  end
  
  function F.placeStoryDiary(s, f, origin, fragment)
    local g = f.grid
    if J.test(J.orElse(J.orElse((function()
      local obj = J.get(s, "clues")
      if J.present(obj) then
        return J.method_includes(obj, fragment)
      end
    end)(), function()
      return J.method_some(g, function(t)
        return J.coalesce(t.visit, function()
          return t
        end).fragment == fragment
      end)
    end), function()
      return (function()
        local obj = J.get(f, "pendingFloorDrops")
        if J.present(obj) then
          return J.method_some(obj, function(row)
            return row.item.fragment == fragment
          end)
        end
      end)()
    end)) then
      return nil
    end
    local p = F.storyGroundSeat(s, f, origin)
    local item = {kind = "storyDiary", fragment = fragment}
    if J.test(p == nil) then
      do
        local _ = J.method_push((function()
          if not J.present(f.pendingFloorDrops) then
            J.set(f, "pendingFloorDrops", J.array({}))
          end
          return f.pendingFloorDrops
        end)(), {origin = origin, item = item})
      end
      return nil
    end
    J.set(g, p, item)
    return p
  end
  
  function F.putStoryProp(s, f, origin, item)
    local seat = F.storyGroundSeat(s, f, origin)
    if J.test(seat ~= nil) then
      J.set(f.grid, seat, item)
      return seat
    end
    local pending = (function()
      if not J.present(f.pendingFloorDrops) then
        J.set(f, "pendingFloorDrops", J.array({}))
      end
      return f.pendingFloorDrops
    end)()
    if J.test(not J.test(J.method_some(pending, function(r)
      return J.andThen(J.andThen(r.origin == origin, function()
        return r.item.kind == item.kind
      end), function()
        return r.item.fragment == item.fragment
      end)
    end))) then
      local _ = J.method_push(pending, {origin = origin, item = item})
    end
  end
  
  function F.repairStoryDrops(s)
    for _, _t69 in J.iter(s.floors) do
      local f = _t69
      for _, _t71 in J.iter(J.method_entries(f.grid)) do
        local _t72 = _t71
        local p = J.get(_t72, 0)
        local tile = J.get(_t72, 1)
        if J.test(J.andThen(J.get(J.get(tile, "under"), "kind") == "wall", function()
          return J.orElse(tile.kind == "lievBear", function()
            return tile.decoration == "memoryBear"
          end)
        end)) then
          do
            local _t74 = tile
            local under = J.get(_t74, "under")
            local bear = J.without(_t74, {"under"})
            J.set(f.grid, p, under)
            local _ = F.putStoryProp(s, f, p, bear)
          end
        else
          if J.test(J.andThen(J.andThen(tile.kind == "wall", function()
            return J.get(J.get(tile, "visit"), "kind") == "bearDrop"
          end), function()
            return not J.test(tile.visit.onBearCell)
          end)) then
            local _t75 = tile.visit
            local underVisit = J.get(_t75, "underVisit")
            local reward = J.without(_t75, {"underVisit"})
            if J.test(underVisit) then
              J.set(tile, "visit", underVisit)
            else
              J.set(tile, "visit", nil)
              if J.test(J.method_includes(J.array({
                "memoryBear",
                "greenBear",
                "lievBear",
                "bearDrop"
              }), tile.decoration)) then
                J.set(tile, "decoration", nil)
              end
            end
            local seat = F.storyGroundSeat(s, f, p)
            if J.test(seat == nil) then
              local _ = J.method_push((function()
                if not J.present(f.pendingFloorDrops) then
                  J.set(f, "pendingFloorDrops", J.array({}))
                end
                return f.pendingFloorDrops
              end)(), {origin = p, item = reward})
            else
              J.set(J.get(f.grid, seat), "visit", reward)
            end
            if J.test(not J.test(underVisit)) then
              goto lbl_322
            end
          end
          if J.test(J.andThen(J.andThen(tile.kind == "wall", function()
            return tile.visit
          end), function()
            return J.orElse(J.method_includes(J.array({
              "karlLetter",
              "bloodWriting",
              "lievBear",
              "nordenWatch"
            }), tile.visit.kind), function()
              return tile.visit.decoration == "memoryBear"
            end)
          end)) then
            local _t76 = tile
            local visit = J.get(_t76, "visit")
            local decoration = J.get(_t76, "decoration")
            local wall = J.without(_t76, {"visit", "decoration"})
            if J.test(J.andThen(J.andThen(decoration, function()
              return decoration ~= visit.kind
            end), function()
              return decoration ~= visit.decoration
            end)) then
              J.set(wall, "decoration", decoration)
            end
            J.set(f.grid, p, wall)
            if J.test(visit.kind == "bloodWriting") then
              local anchor = (function()
                if J.test(J.andThen(visit.fragment == "grimmWill7Gate", function()
                  return f.owlRoom
                end)) then
                  return J.add(f.owlRoom.gate, 8)
                else
                  return (function()
                    if J.test(visit.fragment == "grimmWill7Body") then
                      return J.method_findIndex(f.grid, function(t)
                        return t.kind == "fallenHero"
                      end)
                    else
                      return p
                    end
                  end)()
                end
              end)()
              if J.test(J.andThen(J.ge(anchor, 0), function()
                return F.placeFloorWriting(s, f, anchor, visit)
              end)) then
                goto lbl_322
              end
            end
            do
              local _ = F.putStoryProp(s, f, p, visit)
            end
            goto lbl_322
          end
          do
            local diary = J.coalesce(tile.visit, function()
              return tile
            end)
            if not J.test(diary.kind ~= "storyDiary") and not J.test(J.andThen(not J.test(tile.visit), function()
              return J.orElse(not J.test(diary.under), function()
                return F.plainStoryGround(diary.under)
              end)
            end)) then
              if J.test(tile.visit) then
                local _t77 = tile
                local visit = J.get(_t77, "visit")
                local decoration = J.get(_t77, "decoration")
                local base = J.without(_t77, {"visit", "decoration"})
                if J.test(J.andThen(decoration, function()
                  return decoration ~= "storyDiary"
                end)) then
                  J.set(base, "decoration", decoration)
                end
                J.set(f.grid, p, base)
              else
                J.set(f.grid, p, diary.under)
              end
              do
                local _ = F.placeStoryDiary(s, f, p, diary.fragment)
              end
            end
          end
        end
        ::lbl_322::
      end
    end
  end
  
  function F.finishTrainDiary(s, index)
    if index == nil then
      index = s.floor
    end
    if J.test(J.andThen(index ~= 19, function()
      return index ~= 20
    end)) then
      return nil
    end
    local f = J.get(s.floors, index)
    if J.test(J.orElse(J.orElse(not J.test(J.get(f, "trainDone")), function()
      return f.trainDiaryDropped
    end), function()
      return f.twentiethDiaryDropped
    end)) then
      return nil
    end
    local p = F.placeStoryDiary(s, f, f.exit, J.add("sabinaDiary", J.add(index, 1)))
    J.set(f, "trainDiaryDropped", true)
    return p
  end
  
  function F.prepareEarlyStories(s)
    do
      local _ = F.repairStoryDrops(s)
    end
    do
      local _ = F.finishTrainDiary(s, 19)
    end
    do
      local _ = F.finishTrainDiary(s, 20)
    end
    local lake = J.get(s.floors, 19)
    local guard = J.get(J.get(lake, "vaultRoom"), "guard")
    if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.Number_isInteger(guard), function()
      return J.get(lake.grid, guard).kind == "empty"
    end), function()
      return not J.test(J.get(lake.grid, guard).decoration)
    end), function()
      return not J.test(J.method_some(lake.grid, function(t)
        return J.orElse(t.guardian, function()
          return t.fragment == "mabelMemory20"
        end)
      end))
    end), function()
      return not J.test((function()
        local obj = J.get(s, "clues")
        if J.present(obj) then
          return J.method_includes(obj, "mabelMemory20")
        end
      end)())
    end)) then
      local _ = F.tenthPrize(s, lake, guard, "mabelMemory20")
    end
    do
      local _ = F.prepareTenthClues(s)
    end
    do
      local _ = F.prepareNinthFloor(s)
    end
    local eighthReady = F.prepareEighthFloor(s) ~= false
    if J.test(J.andThen(not J.test(F.seventhFloorClues(s)), function()
      return H.planningLayout()
    end)) then
      return false
    end
    do
      local _ = F.prepareSixthWing(s)
    end
    for _, _t21 in J.iter(J.array({
      2,
      4,
      5
    })) do
      local depth = _t21
      do
        local seat, f, g, landing, inside, road, distance, near, free, spare
        
        function seat(anchor, item)
          if J.test(item.kind == "storyDiary") then
            return F.placeStoryDiary(s, f, anchor, item.fragment)
          end
          do
            local _ = F.placeMapProp(s, f, anchor, item, function(p)
              return J.andThen(free(p), function()
                return J.method_includes(road, p)
              end)
            end)
          end
        end
        
        f = J.get(s.floors, H.rules.depthIndex(depth))
        if not J.test(J.orElse(not J.test(f), function()
          return not J.test(J.get(J.get(f, "route"), "length"))
        end)) then
          if J.test(depth == 5) then
            do
              local _ = F.prepareFifthHall(s, f)
            end
            local _ = F.stockFifthHall(s, f)
          end
          if J.test(depth == 2) then
            local _ = F.repairWritingFloor(s, f)
          end
          if not J.test(f.fragmentsPlaced) then
            g = f.grid
            landing = J.method_at(f.route, -J.num(2))
            inside = J.newSet(J.orElse(J.get(J.get(f, "vaultRoom"), "soloCells"), function()
              return J.array({})
            end))
            road = J.concat(H.floorRegion(J.get(f.route, 1), function(p)
              return J.andThen(J.andThen(not J.test(J.method_has(inside, p)), function()
                return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
              end), function()
                return J.get(g, p).kind ~= "wall"
              end)
            end))
            
            function distance(a, b)
              return J.add(J.Math_abs(J.sub(J.rem(a, F.N), J.rem(b, F.N))), J.Math_abs(J.sub(J.Math_floor(J.div(a, F.N)), J.Math_floor(J.div(b, F.N)))))
            end
            
            function near(list, anchor)
              return J.method_sort(J.method_slice(list), function(a, b)
                return J.sub(distance(a, anchor), distance(b, anchor))
              end)
            end
            
            function free(p)
              return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(p ~= f.start, function()
                return p ~= f.exit
              end), function()
                return p ~= f.mentorSeat
              end), function()
                return not J.test(J.method_has(inside, p))
              end), function()
                return not J.test(J.get(g, p).visit)
              end), function()
                return not J.test(J.get(g, p).decoration)
              end), function()
                return not J.test(J.get(g, p).rail)
              end), function()
                return not J.test(J.get(g, p).prisonGate)
              end), function()
                return not J.test(J.get(g, p).openGate)
              end), function()
                return J.lt(H.rules.coveringBoss(g, p), 0)
              end)
            end
            
            function spare()
              return J.method_filter(road, function(p)
                return J.andThen(J.andThen(free(p), function()
                  return J.get(g, p).kind == "empty"
                end), function()
                  return not J.test(J.andThen(s.floor == f.index, function()
                    return s.pos == p
                  end))
                end)
              end)
            end
            
            if J.test(J.orElse(depth == 2, function()
              return J.andThen(depth == 5, function()
                return not J.test(f.fifthHall)
              end)
            end)) then
              local p = J.get(near(J.method_filter(spare(), function(n)
                return J.andThen(J.get(J.Object_keys(J.get(g, n)), "length") == 1, function()
                  return not J.test(J.get(g, n).landing)
                end)
              end), landing), 0)
              local fragment = (function()
                if J.test(depth == 2) then
                  return "grimmWill2"
                else
                  return "warning5"
                end
              end)()
              if J.test(not J.looseEqual(p, J.null)) then
                J.set(g, p, {
                  kind = "bloodWriting",
                  fragment = fragment
                })
              else
                local _ = F.placeFloorWriting(s, f, landing, {
                  kind = "bloodWriting",
                  fragment = fragment
                })
              end
            end
            if J.test(depth == 2) then
              local _ = seat(J.get(f.route, J.Math_floor(J.div(J.get(f.route, "length"), 2))), {
                kind = "empty",
                decoration = "memoryBear",
                fragment = "mabelMemory2"
              })
            end
            if J.test(depth == 4) then
              local chests = J.method_filter(J.method_map(g, function(t, p)
                return p
              end), function(p)
                return J.andThen(J.andThen(J.method_includes(J.array({
                  "woodChest",
                  "goldChest",
                  "sealedChest"
                }), J.get(g, p).kind), function()
                  return not J.test(J.get(g, p).mimicGear)
                end), function()
                  return not J.test(J.get(g, p).ambushCleared)
                end)
              end)
              
              local function rank(p)
                return J.add(J.add((function()
                  if J.test(J.get(g, p).vaultLoot) then
                    return 4
                  else
                    return 0
                  end
                end)(), (function()
                  if J.test(J.get(g, p).kind == "woodChest") then
                    return 0
                  else
                    return 2
                  end
                end)()), (function()
                  if J.test(J.get(g, p).mimicAmbush) then
                    return 0
                  else
                    return 1
                  end
                end)())
              end
              
              local chest = J.get(J.method_sort(chests, function(a, b)
                return J.sub(rank(a), rank(b))
              end), 0)
              if J.test(not J.looseEqual(chest, J.null)) then
                local _ = J.Object_assign(J.get(g, chest), {mimicAmbush = true, storyMimic = true})
              else
                local _ = seat(landing, {
                  kind = "lievBear",
                  decoration = "greenBear",
                  fragment = "lievMemory4"
                })
              end
              if J.test(not J.test(J.method_some(g, function(t)
                return t.type == "stormLord"
              end))) then
                do
                  local _ = seat(landing, {
                    kind = "storyDiary",
                    fragment = "sabinaDiary4"
                  })
                end
              end
            end
            if J.test(depth == 5) then
              local seat = J.get(near(J.method_filter(spare(), function(p)
                return J.andThen(J.andThen(F.plainStoryGround(J.get(g, p)), function()
                  return H.npcRoomSeat(f, p)
                end), function()
                  return H.fitsOtherNpcs(f, p)
                end)
              end), landing), 0)
              if J.test(J.andThen(J.andThen(not J.test(f.fifthHall), function()
                return not J.looseEqual(seat, J.null)
              end), function()
                return H.rules.npcEventEnabled(H.Magic.config, "mabelRest", depth, "mabelFive")
              end)) then
                J.set(g, seat, {kind = "mabelRest", fifthVisit = true})
              end
              local eye = J.coalesce(J.method_find(road, function(p)
                return J.get(g, p).type == "voltOrb"
              end), function()
                return J.method_find(road, function(p)
                  return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.get(g, p).kind == "enemy", function()
                    return not J.test(J.get(g, p).gateKey)
                  end), function()
                    return not J.test(J.get(g, p).vaultLoot)
                  end), function()
                    return not J.test(J.get(g, p).prisonLoot)
                  end), function()
                    return not J.test(J.get(g, p).guardian)
                  end), function()
                    return not J.test(J.get(g, p).exit)
                  end), function()
                    return not J.test(J.get(g, p).drop)
                  end), function()
                    return not J.test(J.get(g, p).prisonLord)
                  end), function()
                    return not J.test(J.get(g, p).portalChallenge)
                  end), function()
                    return not J.test(J.get(J.get(J.get(J.get(H.Magic, "config"), "monsters"), J.get(g, p).type), "bossMoves"))
                  end), function()
                    return not J.test(J.andThen(s.floor == f.index, function()
                      return J.get(J.get(s, "activeBattle"), "p") == p
                    end))
                  end)
                end)
              end)
              if J.test(not J.looseEqual(eye, J.null)) then
                if J.test(J.get(g, eye).type ~= "voltOrb") then
                  J.set(g, eye, (function()
                    local result = {}
                    J.copyInto(result, H.enemy("voltOrb", f.index, false))
                    result.observerSource = J.get(g, eye).observerSource
                    return result
                  end)())
                end
                J.set(J.get(g, eye), "storyEye", true)
              else
                do
                  local pos = J.method_find(spare(), function(p)
                    return J.andThen(not J.test(J.get(g, p).landing), function()
                      return not J.test(J.method_includes(f.route, p))
                    end)
                  end)
                  if J.test(not J.looseEqual(pos, J.null)) then
                    J.set(g, pos, (function()
                      local result = {}
                      J.copyInto(result, H.enemy("voltOrb", f.index, false))
                      result.storyEye = true
                      return result
                    end)())
                  else
                    local _ = seat(landing, {
                      kind = "storyDiary",
                      fragment = "sabinaDiary5"
                    })
                  end
                end
              end
            end
            J.set(f, "fragmentsPlaced", true)
          end
        end
      end
    end
    local twelfthReady = F.prepareTwelfthGuest(s)
    local thirteenthReady = F.prepareThirteenthStory(s)
    return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(F.prepareMiddleStories(s), function()
      return F.prepareLateTrain(s, 18)
    end), function()
      return F.prepareLateTrain(s, 19)
    end), function()
      return eighthReady
    end), function()
      return twelfthReady
    end), function()
      return thirteenthReady
    end)
  end
  
  function F.restoreLibraryWindows(s, f)
    if J.test(not J.test(J.get(f, "library"))) then
      return nil
    end
    for _, _t157 in J.iter(f.grid) do
      local cell = _t157
      if not J.test(J.orElse(cell.kind ~= "wall", function()
        return cell.surface ~= "window"
      end)) then
        J.set(cell, "leverBearSeat", nil)
        do
          local item = cell.visit
          if not J.test(not J.test(item)) then
            J.set(cell, "visit", nil)
            if J.test(J.orElse(cell.decoration == item.decoration, function()
              return cell.decoration == item.kind
            end)) then
              J.set(cell, "decoration", nil)
            end
            if J.test(item.kind == "bearDrop") then
              local p = F.storyGroundSeat(s, f, f.exit)
              if J.test(p == nil) then
                local _ = J.method_push((function()
                  if not J.present(f.pendingFloorDrops) then
                    J.set(f, "pendingFloorDrops", J.array({}))
                  end
                  return f.pendingFloorDrops
                end)(), {
                  origin = f.exit,
                  item = item
                })
              else
                J.set(J.get(f.grid, p), "visit", item)
              end
            else
              do
                local id = F.bearFragment(item)
                if not J.test(J.andThen(id, function()
                  return J.orElse(J.orElse(J.orElse(J.get(J.get(s, "investigatedBears"), id), function()
                    return J.andThen(not J.test(s.investigatedBears), function()
                      return (function()
                        local obj = J.get(s, "clues")
                        if J.present(obj) then
                          return J.method_includes(obj, id)
                        end
                      end)()
                    end)
                  end), function()
                    return J.method_some(f.grid, function(t)
                      return F.bearFragment(t) == id
                    end)
                  end), function()
                    return (function()
                      local obj = J.get(f, "pendingFloorDrops")
                      if J.present(obj) then
                        return J.method_some(obj, function(row)
                          return row.item.fragment == id
                        end)
                      end
                    end)()
                  end)
                end)) then
                  do
                    local _ = F.putStoryProp(s, f, f.exit, item)
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  
  function F.preparePortalBear(s, f)
    local g = f.grid
    local id = "lievMemory11"
    do
      local _ = F.restoreLibraryWindows(s, f)
    end
    local bear = {
      kind = "lievBear",
      decoration = "greenBear",
      fragment = id
    }
    if J.test(not J.test(f.library)) then
      for _, _t63 in J.iter(J.method_entries(g)) do
        local _t64 = _t63
        local q = J.get(_t64, 0)
        local t = J.get(_t64, 1)
        if J.test(J.get(J.get(t, "ambushDrop"), "fragment") == id) then
          J.set(g, q, J.coalesce(t.ambushDrop.under, function()
            return {kind = "empty"}
          end))
        elseif J.test(J.get(J.get(t, "drop"), "fragment") == id) then
          J.set(t, "drop", J.coalesce(t.drop.under, function()
            return {kind = "empty"}
          end))
        end
      end
    end
    if J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(not J.test(f.gateOpen), function()
      return f.portalBearRead
    end), function()
      return J.get(J.get(s, "investigatedBears"), id)
    end), function()
      return J.andThen(not J.test(s.investigatedBears), function()
        return (function()
          local obj = J.get(s, "clues")
          if J.present(obj) then
            return J.method_includes(obj, id)
          end
        end)()
      end)
    end), function()
      return J.method_some(g, function(t)
        return F.bearFragment(t) == id
      end)
    end), function()
      return (function()
        local obj = J.get(f, "pendingFloorDrops")
        if J.present(obj) then
          return J.method_some(obj, function(r)
            return r.item.fragment == id
          end)
        end
      end)()
    end)) then
      return nil
    end
    do
      local _ = F.putStoryProp(s, f, f.exit, bear)
    end
  end
  
  function F.nordenHoleSeat(f)
    local function free(p)
      local tile = J.get(f.grid, p)
      
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.get(tile, "kind") == "empty", function()
        return not J.test(tile.visit)
      end), function()
        return not J.test(tile.decoration)
      end), function()
        return not J.test(tile.prisonGate)
      end), function()
        return not J.test(tile.openGate)
      end), function()
        return not J.test(tile.landing)
      end)
    end
    
    return J.method_find(J.concat(J.array({
      f.nordenHoleSeat
    }), J.array({
      J.get(J.get(f, "nordenEntry"), 0)
    }), H.neighbors(f.start), f.route), free)
  end
  
  function F.uncoverNordenHole(f)
    if J.test(not J.test(f.nordenDone)) then
      return nil
    end
    local seat = F.nordenHoleSeat(f)
    if J.test(seat == nil) then
      return nil
    end
    J.set(f, "nordenHoleSeat", seat)
    J.set(J.get(f.grid, seat), "nordenHole", true)
  end
  
  function F.prepareNordenFloor(s)
    local hasVisit = H.rules.npcOnFloor(H.Magic.config, "norden", 11)
    local f = J.get(s.floors, H.rules.depthIndex(11))
    if J.test(not J.test(f)) then
      return nil
    end
    if J.test(F.preparePortalBear(s, f) == false) then
      return false
    end
    for _, _t4 in J.iter(J.method_entries(f.grid)) do
      local _t5 = _t4
      local p = J.get(_t5, 0)
      local tile = J.get(_t5, 1)
      if not J.test(J.orElse(tile.kind ~= "wall", function()
        return not J.test(J.method_includes(J.array({
          "nordenWatch",
          "rabbitDrop"
        }), J.get(J.get(tile, "visit"), "kind")))
      end)) then
        do
          local _t7 = tile
          local visit = J.get(_t7, "visit")
          local decoration = J.get(_t7, "decoration")
          local wall = J.without(_t7, {"visit", "decoration"})
          local ground = F.storyGroundSeat(s, f, p)
          J.set(f.grid, p, wall)
          if J.test(ground == nil) then
            local _ = J.method_push((function()
              if not J.present(f.pendingFloorDrops) then
                J.set(f, "pendingFloorDrops", J.array({}))
              end
              return f.pendingFloorDrops
            end)(), {origin = p, item = visit})
          else
            J.set(f.grid, ground, visit)
          end
        end
      end
    end
    if J.test(f.nordenPlaced) then
      if J.test(f.nordenDone) then
        local _ = F.uncoverNordenHole(f)
      end
      if J.test(J.andThen(not J.test(f.nordenDone), function()
        return f.nordenEntry
      end)) then
        local _t8 = f.nordenEntry
        local shell = J.get(_t8, 0)
        local guest = J.get(_t8, 1)
        local g = f.grid
        if J.test(J.andThen(J.andThen(J.andThen(shell == J.sub(J.get(f.route, 1), F.N), function()
          return J.get(g, shell).kind == "empty"
        end), function()
          return J.get(g, shell).openingWall
        end), function()
          return J.get(g, guest).kind == "nordenWatch"
        end)) then
          do
            local _t9 = J.array({
              J.get(g, guest),
              J.get(g, shell)
            })
            J.set(g, shell, J.get(_t9, 0))
            J.set(g, guest, J.get(_t9, 1))
            local _t10 = J.array({guest, shell})
            J.set(f.nordenEntry, 0, J.get(_t10, 0))
            J.set(f.nordenEntry, 1, J.get(_t10, 1))
          end
        end
      end
      return nil
    end
    local g = f.grid
    local start = J.get(f.route, 1)
    local inside = J.newSet(J.orElse(J.get(J.get(f, "vaultRoom"), "soloCells"), function()
      return J.array({})
    end))
    
    local function open(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(p ~= f.start, function()
        return p ~= f.exit
      end), function()
        return not J.test(J.method_has(inside, p))
      end), function()
        return not J.test(J.method_has(H.standingActors, J.get(g, p).kind))
      end), function()
        return J.get(g, p).kind ~= "wall"
      end)
    end
    
    local road = J.concat(H.floorRegion(start, open))
    
    local function free(p)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(J.get(g, p).openingWall), function()
        return not J.test(J.get(g, p).landing)
      end), function()
        return not J.test(J.get(g, p).decoration)
      end), function()
        return not J.test(J.get(g, p).openGate)
      end), function()
        return not J.test(J.get(g, p).prisonGate)
      end), function()
        return not J.test(J.get(g, p).rail)
      end), function()
        return not J.test(J.method_has(inside, p))
      end), function()
        return p ~= f.mentorSeat
      end), function()
        return p ~= J.method_at(f.route, -J.num(2))
      end), function()
        return p ~= start
      end), function()
        return J.lt(H.rules.coveringBoss(g, p), 0)
      end)
    end
    
    local function empty(p)
      return J.andThen(free(p), function()
        return J.get(g, p).kind == "empty"
      end)
    end
    
    local near = H.floorRegion(start, function(p)
      return J.andThen(open(p), function()
        return not J.test(J.method_includes(J.array({
          "door",
          "enemy",
          "sealedChest",
          "woodChest",
          "goldChest"
        }), J.get(g, p).kind))
      end)
    end)
    local original = J.method_slice(g)
    if J.test(J.andThen(f.nordenEntry, function()
      return J.orElse(f.library, function()
        return H.planningLayout()
      end)
    end)) then
      if J.test(J.method_some(f.nordenEntry, function(p)
        return J.orElse(J.get(g, p).kind ~= (function()
          if J.test(f.library) then
            return "empty"
          else
            return "wall"
          end
        end)(), function()
          return J.get(g, p).decoration
        end)
      end)) then
        return false
      end
      local _t11 = f.nordenEntry
      local shell = J.get(_t11, 0)
      local guest = J.get(_t11, 1)
      local space = J.get(_t11, 2)
      for _, _t12 in J.iter(J.array({shell, space})) do
        local p = _t12
        J.set(g, p, {kind = "empty", openingWall = true})
      end
      if J.test(hasVisit) then
        J.set(g, guest, {
          kind = "nordenWatch"
        })
      end
    end
    for _, _t14 in J.iter(J.array({
      "nordenWatch",
      "karlLetter"
    })) do
      local kind = _t14
      if not J.test(J.andThen(kind == "nordenWatch", function()
        return not J.test(hasVisit)
      end)) and not J.test(J.orElse(J.method_some(g, function(t)
        return J.orElse(t.visit, function()
          return t
        end).kind == kind
      end), function()
        return J.andThen(kind == "nordenWatch", function()
          return J.orElse(J.orElse(f.watchTaken, function()
            return f.rabbitChestOpened
          end), function()
            return (function()
              local obj = J.get(f, "pendingFloorDrops")
              if J.present(obj) then
                return J.method_some(obj, function(row)
                  return row.item.kind == kind
                end)
              end
            end)()
          end)
        end)
      end)) then
        do
          local p
          if J.test(kind == "nordenWatch") then
            for _, _t16 in J.iter(near) do
              local n = _t16
              p = J.method_find(H.neighbors(n), function(q)
                return J.andThen(J.andThen(empty(q), function()
                  return F.plainStoryGround(J.get(g, q))
                end), function()
                  return not J.test(J.andThen(s.floor == f.index, function()
                    return s.pos == q
                  end))
                end)
              end)
              if J.test(p ~= nil) then
                break
              end
            end
          end
          if not J.present(p) then
            p = (function()
              if J.test(kind == "nordenWatch") then
                return F.storyGroundSeat(s, f, start)
              else
                return J.method_find(road, function(q)
                  return J.andThen(empty(q), function()
                    return F.plainStoryGround(J.get(g, q))
                  end)
                end)
              end
            end)()
          end
          if J.test(p == nil) then
            J.set(f, "grid", original)
            return false
          end
          local item = {kind = kind}
          J.set(g, p, item)
        end
      end
    end
    J.set(f, "nordenPlaced", true)
    return true
  end
  
  function F.bearFragment(cell)
    local tile = J.coalesce(J.get(cell, "visit"), function()
      return cell
    end)
    if J.test(J.get(tile, "decoration") == "memoryBear") then
      return J.orElse(tile.fragment, function()
        return "mabelMemory1"
      end)
    end
    if J.test(J.orElse(J.get(tile, "decoration") == "greenBear", function()
      return J.get(tile, "kind") == "lievBear"
    end)) then
      return J.orElse(tile.fragment, function()
        return "lievMemory11"
      end)
    end
    return J.null
  end
  
  function F.uncoverBear(f, p)
    local cell = J.get(f.grid, p)
    local bear = J.coalesce(cell.visit, function()
      return cell
    end)
    if J.test(cell.visit) then
      J.set(cell, "visit", nil)
      if J.test(J.orElse(cell.decoration == bear.decoration, function()
        return cell.decoration == bear.kind
      end)) then
        J.set(cell, "decoration", nil)
      end
    elseif J.test(bear.under) then
      J.set(f.grid, p, bear.under)
    else
      J.set(cell, "decoration", nil)
      J.set(cell, "fragment", nil)
      J.set(cell, "inspectOnly", nil)
      if J.test(cell.kind == "lievBear") then
        J.set(cell, "kind", "empty")
      end
    end
  end
  
  function F.revealTraceWine(s)
    local f = J.get(s.floors, 22)
    local p = J.get(J.get(f, "wineStory"), "seat")
    local cell = J.get(J.get(f, "grid"), p)
    if J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(not J.test(cell), function()
      return cell.decoration ~= "mabelTrace"
    end), function()
      return not J.test(cell.traceRead)
    end), function()
      return cell.visit
    end), function()
      return f.wineTaken
    end), function()
      return s.wines
    end), function()
      return s.pendingCorpseClue == "mabelTrace23"
    end)) then
      return false
    end
    J.set(cell, "visit", {
      kind = "bearDrop",
      id = "wine",
      traceWine = true
    })
    return true
  end
  
  function F.prepareMemoryBear(s)
    if J.test(not J.test(s.investigatedBears)) then
      J.set(s, "investigatedBears", {})
      for _, _t26 in J.iter(s.floors) do
        local f = _t26
        for _, _t28 in J.iter(J.method_entries(f.grid)) do
          local _t29 = _t28
          local p = J.get(_t29, 0)
          local cell = J.get(_t29, 1)
          local id = F.bearFragment(cell)
          if J.test(J.andThen(id, function()
            return (function()
              local obj = J.get(s, "clues")
              if J.present(obj) then
                return J.method_includes(obj, id)
              end
            end)()
          end)) then
            J.set(s.investigatedBears, id, true)
            do
              local _ = F.uncoverBear(f, p)
            end
          end
        end
      end
    end
    do
      local _ = F.prepareLeverMemory(s, J.get(s.floors, 0), "mabelMemory1")
    end
    do
      local _ = F.prepareLeverMemory(s, J.get(s.floors, 3), "mabelMemory4")
    end
  end
  
  function F.prepareLeverMemory(s, floor, id)
    if J.test(not J.test(floor)) then
      return nil
    end
    local seatKey = (function()
      if J.test(floor.index == 0) then
        return "firstBearSeat"
      else
        return "leverMemorySeat"
      end
    end)()
    local cells = floor.grid
    local read = J.orElse(J.get(J.get(s, "investigatedBears"), id), function()
      return J.andThen(not J.test(s.investigatedBears), function()
        return (function()
          local obj = J.get(s, "clues")
          if J.present(obj) then
            return J.method_includes(obj, id)
          end
        end)()
      end)
    end)
    for _, _t140 in J.iter(J.method_entries(cells)) do
      local _t141 = _t140
      local p = J.get(_t141, 0)
      local tile = J.get(_t141, 1)
      if J.test(J.andThen(floor.index == 0, function()
        return tile.memoryBear
      end)) then
        J.set(tile, "memoryBear", nil)
      end
      if J.test(J.andThen(F.bearFragment(tile) == id, function()
        return J.orElse(J.orElse(read, function()
          return not J.test(floor.gateOpen)
        end), function()
          return p ~= J.get(floor, seatKey)
        end)
      end)) then
        do
          local _ = F.uncoverBear(floor, p)
        end
      end
    end
    if J.test(J.orElse(J.orElse(read, function()
      return not J.test(floor.gateOpen)
    end), function()
      return F.bearFragment(J.get(cells, J.get(floor, seatKey))) == id
    end)) then
      return nil
    end
    
    local function vacant(p)
      local tile = J.get(cells, p)
      return J.andThen(J.andThen(J.andThen(J.andThen(tile.kind == "empty", function()
        return J.method_every(J.Object_keys(tile), function(key)
          return J.orElse(key == "kind", function()
            return key == "landing"
          end)
        end)
      end), function()
        return not J.test(J.andThen(s.floor == floor.index, function()
          return s.pos == p
        end))
      end), function()
        return H.actorAnchor(cells, p) == p
      end), function()
        return J.lt(H.rules.coveringBoss(cells, p), 0)
      end)
    end
    
    local seat = J.coalesce(J.method_find(H.neighbors(floor.exit), vacant), function()
      return F.storyGroundSeat(s, floor, floor.exit)
    end)
    if J.test(seat == nil) then
      return nil
    end
    do
      local _ = J.Object_assign(J.get(cells, seat), {decoration = "memoryBear", fragment = id})
    end
    J.set(floor, seatKey, seat)
  end
  
  function F.sideRooms(f)
    return J.generator(function()
      local g = f.grid
      for _, _t66 in J.iter(J.method_entries(g)) do
        local _t67 = _t66
        local gate = J.get(_t67, 0)
        local tile = J.get(_t67, 1)
        if not J.test(J.orElse(J.orElse(J.orElse(tile.kind ~= "door", function()
          return J.method_includes(f.route, gate)
        end), function()
          return gate == J.get(J.get(f, "owlRoom"), "gate")
        end), function()
          return J.andThen(f.bossRoom, function()
            return gate == J.get(J.get(f, "vaultRoom"), "gate")
          end)
        end)) then
          do
            local front = H.floorRegion(f.start, function(n)
              return J.andThen(n ~= gate, function()
                return J.get(g, n).kind ~= "wall"
              end)
            end)
            local entry = J.method_find(H.neighbors(gate), function(n)
              return J.andThen(J.get(g, n).kind ~= "wall", function()
                return not J.test(J.method_has(front, n))
              end)
            end)
            if not J.test(entry == nil) then
              local room = H.floorRegion(entry, function(n)
                return J.andThen(n ~= gate, function()
                  return J.get(g, n).kind ~= "wall"
                end)
              end)
              do
                local _ = coroutine.yield({
                  gate = gate,
                  entry = entry,
                  room = room
                })
              end
            end
          end
        end
      end
    end)
  end
  
  function F.guardSealedRooms(f, seed)
    if J.test(J.orElse(not J.test(f.index), function()
      return f.terminalRoom
    end)) then
      return nil
    end
    local g = f.grid
    local guards = H.Magic.config.distribution.encounters.sealed
    local depth = H.Magic.config.depth
    for _, _t18 in J.iter(F.sideRooms(f)) do
      local _t19 = _t18
      local gate = J.get(_t19, "gate")
      local entry = J.get(_t19, "entry")
      local room = J.get(_t19, "room")
      if not J.test(J.orElse(gate == J.get(J.get(f, "vaultRoom"), "gate"), function()
        return not J.test(J.method_some(J.concat(room), function(p)
          return J.orElse(J.get(g, p).kind == "sealedChest", function()
            return J.get(J.get(J.get(g, p), "drop"), "kind") == "sealedChest"
          end)
        end))
      end)) then
        do
          local t = J.get(g, entry)
          if not J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(t.kind ~= "enemy", function()
            return t.sealedGuard
          end), function()
            return t.guardian
          end), function()
            return t.exit
          end), function()
            return t.bellGuard
          end), function()
            return t.roomGuard
          end), function()
            return t.prisonLord
          end), function()
            return t.type == "mimic"
          end), function()
            return t.returnKey
          end), function()
            return t.gateKey
          end), function()
            return t.lootClaimed
          end), function()
            return t.rounds
          end), function()
            return t.maxHp
          end), function()
            return t.firstSpent
          end), function()
            return t.exposed
          end), function()
            return t.openingDone
          end), function()
            return J.get(H.Magic.config.monsters, t.type).bossMoves
          end)) then
            local stock = H.enemy(t.type, f.index)
            if not J.test(J.orElse(J.orElse(t.hp ~= stock.hp, function()
              return t.atk ~= stock.atk
            end), function()
              return t.def ~= stock.def
            end)) then
              if J.test(J.andThen(not J.test(F.isSoulGuard(t)), function()
                return not J.test(J.method_some(guards, function(v)
                  return v.type == t.type
                end))
              end)) then
                local roll = H.rng(J.bxor(J.bxor(seed, J.Math_imul(J.add(f.index, 1), 1373943833)), J.Math_imul(J.add(gate, 1), 2246822507)))
                if J.test(J.ge(J.mul(roll(), 100), J.coalesce(J.get(H.Magic.config.distribution.floors, f.index).sealedGuardPercent, function()
                  return depth.sealedGuardPercent
                end))) then
                  goto lbl_257
                end
                local pool = J.method_filter(guards, function(v)
                  return J.andThen(J.le(v.minDepth, J.add(f.index, 1)), function()
                    return H.rules.enemyFits(g, entry, v.type, entry)
                  end)
                end)
                if J.test(not J.test(J.get(pool, "length"))) then
                  goto lbl_257
                end
                local chosen = H.rules.weightedChoice(pool, function(v)
                  return v.weight
                end, roll)
                if J.test(not J.test(chosen)) then
                  goto lbl_257
                end
                local _ = J.Object_assign(t, H.enemy(chosen.type, f.index))
              end
              do
                local _ = J.Object_assign(t, H.rules.sealedStats(J.get(H.Magic.config.monsters, t.type), J.add(f.index, 1), t))
              end
              J.set(t, "sealedGuard", true)
            end
          end
        end
      end
      ::lbl_257::
    end
  end
  
  function F.campaignBoss(index)
    return J.orElse(J.get(J.get(J.get(J.get(J.get(H.Magic, "config"), "campaign"), index), "boss"), "type"), function()
      return J.null
    end)
  end
  
  F.N = 8
  F.chamberCells = J.method_filter(J.Array_from({length = 32}, function(_, i)
    return i
  end), function(p)
    return J.ge(J.rem(p, 8), 4)
  end)
  F.finalOrbSeats = J.array({
    50,
    52,
    42,
    44,
    43
  })
  F.fifthPlan = J.method_join(J.array({
    "D...#...",
    "#...#...",
    "...###|#",
    ".#......",
    ".#|#####",
    ".#.....U",
    ".#.M..B#",
    ".#....##"
  }), "")
  F.thirteenthSleepers = J.array({
    "sleeperLost",
    "sleeperTrace",
    "sleeperWard"
  })
  return F
end
