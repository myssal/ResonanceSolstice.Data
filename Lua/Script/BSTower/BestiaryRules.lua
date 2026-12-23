local J = require("BSTower/WorldValues")
local Generation = require("BSTower/WorldGeneration")
return function(data, host)
  local root = {
    TowerConfig = data.config
  }
  local M = {
    view = {},
    engine = {},
    treasure = {},
    chestRules = {},
    rules = {},
    Magic = {}
  }
  setmetatable(M.rules, {
    __index = host.rules
  })
  setmetatable(M.Magic, {
    __index = host.magic
  })
  do
    local F = M.rules
    
    function F.monsterAttackNames(config)
      local include, names
      
      function include(art)
        if J.test(J.Object_hasOwn(F.legacyAttackNames, art)) then
          J.set(names, art, J.get(F.legacyAttackNames, art))
        end
      end
      
      names = (function()
        local result = {}
        J.copyInto(result, F.attackNames)
        return result
      end)()
      for _, _t1 in J.iter(J.Object_values(J.orElse(config.monsters, function()
        return {}
      end))) do
        local monster = _t1
        do
          local _ = include(monster.attackArt)
        end
        for _, _t3 in J.iter(J.concat(J.orElse(monster.bossMoves, function()
          return J.array({})
        end), J.orElse(monster.guardianMoves, function()
          return J.array({})
        end))) do
          local move = _t3
          local _ = include(move.attackArt)
        end
      end
      return names
    end
    
    function F.dropBookCandidate(spell)
      return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(not J.test(J.get(spell, "id"))), function()
        return not J.test(spell.acquisitionPending)
      end), function()
        return not J.test(spell.karlOnly)
      end), function()
        return not J.test(spell.crowOnly)
      end), function()
        return not J.test(spell.maidenOnly)
      end), function()
        return spell.id ~= "spellblade"
      end), function()
        return not J.test(J.get(F.starterBooks, spell.id))
      end), function()
        return not J.test(spell.boss)
      end)
    end
    
    function F.randomLessonMember(c, id)
      return (function()
        local obj = J.get(J.get(J.get(J.get(c, "loot"), "merchant"), "randomLesson"), "spells")
        if J.present(obj) then
          return J.method_includes(obj, id)
        end
      end)() == true
    end
    
    function F.npcLesson(config, spell)
      if J.test(F.randomLessonMember(config, J.get(spell, "id"))) then
        return true
      end
      return J.orElse(J.get(spell, "id") == "spellblade", function()
        return J.method_some(F.vendorIds, function(vendor)
          return J.andThen(J.get(config.loot, vendor), function()
            return F.shopPrice(config, vendor, "magic", spell) ~= J.null
          end)
        end)
      end)
    end
    
    function F.worldRecipe(config, spell)
      if J.test(J.orElse(J.orElse(not J.test(F.dropBookCandidate(spell)), function()
        return spell.id == F.thirdCorpseSpell
      end), function()
        return F.npcLesson(config, spell)
      end)) then
        return false
      end
      return J.andThen(not J.test(J.method_some(J.Object_values(config.monsters), function(m)
        return J.andThen(not J.test(m.noLoot), function()
          return J.orElse(m.fixedBook == spell.id, function()
            return (function()
              local obj = J.get(m, "prizeSpells")
              if J.present(obj) then
                return J.method_includes(obj, spell.id)
              end
            end)()
          end)
        end)
      end)), function()
        return not J.test(J.method_some(config.campaign, function(f)
          return J.get(J.get(f, "boss"), "fixedBook") == spell.id
        end))
      end)
    end
    
    function F.bookUnlockDepth(config, spell)
      if J.test(J.get(spell, "id") == F.thirdCorpseSpell) then
        return 3
      end
      if J.test(J.orElse(J.get(spell, "karlOnly"), function()
        return J.get(spell, "crowOnly")
      end)) then
        return J.add(spell.floor, 1)
      end
      return (function()
        if J.test(J.andThen(F.worldRecipe(config, spell), function()
          return J.le(J.get(spell.sequence, "length"), 3)
        end)) then
          return 1
        else
          return M.chestRules.bookDepth(config, spell)
        end
      end)()
    end
    
    function F.vendorCanSell(vendor, id)
      return J.andThen(J.method_includes(F.vendorIds, vendor), function()
        return F.shopkeeperFor(id) ~= J.null
      end)
    end
    
    function F.defaultShopPrice(c, vendor, kind, item)
      if J.test(vendor == "whiteCrow") then
        return J.null
      end
      local id = item.id
      local owner = J.get(c.loot, vendor)
      if J.test(kind == "supply") then
        if J.test(J.method_includes(F.keyProducts, id)) then
          return (function()
            if J.test(J.get(J.get(F.vendorKeys, vendor), J.method_indexOf(F.keyProducts, id))) then
              return item.price
            else
              return J.null
            end
          end)()
        end
        if J.test(J.get(J.get(item, "pickup"), "kind") == "orb") then
          return (function()
            if J.test((function()
              local obj = J.get(F.vendorOrbs, vendor)
              if J.present(obj) then
                return J.method_includes(obj, item.pickup.element)
              end
            end)()) then
              return c.depth.orbCost
            else
              return J.null
            end
          end)()
        end
        if J.test(id == "tonic") then
          return (function()
            if J.test(item.forSale) then
              return item.price
            else
              return J.null
            end
          end)()
        end
        return (function()
          if J.test(J.andThen(item.forSale, function()
            return F.shopkeeperFor(id) == vendor
          end)) then
            return item.price
          else
            return J.null
          end
        end)()
      end
      if J.test(kind == "magic") then
        local taught = J.orElse(J.orElse(J.andThen(vendor == "merchant", function()
          return item.forSale
        end), function()
          return J.andThen(vendor == "livia", function()
            return J.method_includes(owner.lessons, id)
          end)
        end), function()
          return J.andThen(vendor == "mabelRest", function()
            return item.mabelLesson
          end)
        end)
        if J.test(taught) then
          return (function()
            if J.test(owner.freeLesson == id) then
              return 0
            else
              return item.price
            end
          end)()
        end
      end
      return J.null
    end
    
    function F.shopPrice(c, vendor, kind, item)
      if J.test(J.andThen(J.andThen(kind == "magic", function()
        return J.get(J.get(J.get(c, "loot"), "merchant"), "randomLesson")
      end), function()
        return J.orElse(vendor == "merchant", function()
          return F.randomLessonMember(c, J.get(item, "id"))
        end)
      end)) then
        return J.null
      end
      if J.test(J.orElse(J.orElse(J.get(item, "corpseOnly"), function()
        return J.get(item, "karlOnly")
      end), function()
        return J.andThen(J.get(item, "crowOnly"), function()
          return vendor ~= "whiteCrow"
        end)
      end)) then
        return J.null
      end
      if J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(not J.test(J.method_includes(F.vendorIds, vendor)), function()
        return not J.test(item)
      end), function()
        return item.id == F.thirdCorpseSpell
      end), function()
        return not J.test(F.vendorCanSell(vendor, item.id))
      end), function()
        return item.id == "spellblade"
      end), function()
        return J.get(F.starterBooks, item.id)
      end), function()
        return J.andThen(kind == "gear", function()
          return J.orElse(item.upgradeFrom, function()
            return M.chestRules.bossOnlyGear(item.id)
          end)
        end)
      end), function()
        return J.andThen(J.orElse(item.boss, function()
          return item.maidenOnly
        end), function()
          return kind == "magic"
        end)
      end)) then
        return J.null
      end
      local changes = J.get(c.loot, vendor).shop
      return (function()
        if J.test(J.andThen(changes, function()
          return J.Object_hasOwn(changes, item.id)
        end)) then
          return J.get(changes, item.id)
        else
          return F.defaultShopPrice(c, vendor, kind, item)
        end
      end)()
    end
    
    function F.shopkeeperFor(id)
      return (function()
        if J.test(J.Object_hasOwn(data.catalog.rules.shopOwners, id)) then
          return J.get(data.catalog.rules.shopOwners, id)
        else
          return data.catalog.rules.regularSupplier
        end
      end)()
    end
    
    F.attackNames = (function()
      local result = {}
      J.copyInto(result, data.catalog.rules.attackNames)
      return result
    end)()
    F.legacyAttackNames = data.catalog.rules.legacyAttackNames
    F.thirdCorpseSpell = "soulArrow"
    F.dragonFloor = data.catalog.rules.dragonFloor
    F.lastDepth = data.catalog.rules.lastDepth
    F.trialFloor = J.coalesce(data.catalog.rules.trialFloor, function()
      return J.sub(F.lastDepth, 1)
    end)
    F.extraNpcIds = data.catalog.rules.extraNpcIds
    F.oldScript = data.catalog.migrations.beforeScriptBoss
    F.vendorIds = J.concat(J.array({"merchant"}), J.array({"livia"}), J.array({"mabelRest"}), F.extraNpcIds)
    F.keyProducts = data.catalog.rules.keyProducts
    F.vendorKeys = data.catalog.rules.vendorKeys
    F.vendorOrbs = data.catalog.rules.vendorOrbs
    F.resistanceKeys = J.array({
      "stun",
      "interrupt",
      "critical",
      "paralyze",
      "poison",
      "burn",
      "bleed",
      "atkDown",
      "defDown",
      "physical",
      "magic",
      "ice",
      "fire",
      "lightning",
      "light",
      "dark"
    })
  end
  do
    local F = M.chestRules
    
    function F.tierStartDepth(config, tier)
      return (function()
        if J.test(J.le(tier, 3)) then
          return 1
        else
          return (function()
            if J.test(J.le(tier, F.maxCast)) then
              return J.get(config.depth, J.get(F.bookTierKeys, J.sub(tier, 4)))
            else
              return math.huge
            end
          end)()
        end
      end)()
    end
    
    function F.bookDepth(config, spell)
      return J.Math_max(J.add(spell.floor, 1), F.tierStartDepth(config, J.coalesce(J.get(J.get(spell, "sequence"), "length"), function()
        return 1
      end)))
    end
    
    function F.guaranteedExtra(monster, row)
      return J.andThen(J.andThen(not J.test(not J.test(J.orElse(monster.bossMoves, function()
        return monster.catalogRole == "boss"
      end))), function()
        return row.chance == 100
      end), function()
        return J.ge(row.min, 1)
      end)
    end
    
    function F.bossPrizeIds(config)
      local ids = J.newSet(J.method_map(J.method_filter(config.loot.gear, function(g)
        return g.boss
      end), function(g)
        return g.id
      end))
      for _, _t1 in J.iter(J.Object_values(config.monsters)) do
        local m = _t1
        if not J.test(m.noLoot) then
          for _, _t3 in J.iter(J.orElse(m.prizeGear, function()
            return J.array({})
          end)) do
            local id = _t3
            local _ = J.method_add(ids, id)
          end
          for _, _t5 in J.iter(J.orElse(m.extraDrops, function()
            return J.array({})
          end)) do
            local row = _t5
            local _ = J.test(F.guaranteedExtra(m, row)) and J.method_add(ids, row.id)
          end
        end
      end
      return ids
    end
    
    function F.onShelf(config, g)
      local rules = F.towerRules()
      return J.method_some(rules.vendorIds, function(v)
        return J.andThen(J.get(config.loot, v), function()
          return rules.shopPrice(config, v, "gear", g) ~= J.null
        end)
      end)
    end
    
    function F.randomGear(config)
      local bound = F.bossPrizeIds(config)
      return J.method_filter(F.shopGear(config), function(g)
        return J.andThen(J.andThen(J.andThen(not J.test(g.corpseOnly), function()
          return not J.test(g.shopOnly)
        end), function()
          return not J.test(J.method_has(bound, g.id))
        end), function()
          return not J.test(F.onShelf(config, g))
        end)
      end)
    end
    
    function F.extraGearAllowed(config, type, row)
      local item = J.method_find(config.loot.gear, function(g)
        return g.id == row.id
      end)
      if J.test(not J.test(item)) then
        return true
      end
      if J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(item.corpseOnly, function()
        return item.shopOnly
      end), function()
        return F.onShelf(config, item)
      end), function()
        return item.upgradeFrom
      end), function()
        return F.bossOnlyGear(item.id)
      end), function()
        return item.boss
      end)) then
        return false
      end
      return J.orElse(F.guaranteedExtra(J.get(config.monsters, type), row), function()
        return not J.test(J.method_has(F.bossPrizeIds(config), row.id))
      end)
    end
    
    F.bookTierKeys = J.array({
      "bookTier4Depth",
      "bookTier5Depth"
    })
    F.maxCast = J.add(3, J.get(F.bookTierKeys, "length"))
    F.exclusiveWeapons = J.Object_freeze({
      jackGun = "ripperJack",
      playwrightHood = "owl",
      leafRing = "worm",
      wyvernSword = "kaiser",
      uchigatana = "oniWarrior"
    })
    
    function F.exclusiveWeapon(id)
      return J.Object_hasOwn(F.exclusiveWeapons, id)
    end
    
    function F.bossOnlyGear(id)
      return J.orElse(J.method_includes(J.array({
        "cuirass",
        "wingRing",
        "lastQuill",
        "bellThorn",
        "nightSkyHelm"
      }), id), function()
        return F.exclusiveWeapon(id)
      end)
    end
    
    function F.shopGear(config)
      return J.method_filter(config.loot.gear, function(g)
        return J.andThen(J.andThen(not J.test(g.upgradeFrom), function()
          return g.id ~= "dollShield"
        end), function()
          return not J.test(F.bossOnlyGear(g.id))
        end)
      end)
    end
    
    function F.rareEquipmentRates(config)
      return J.coalesce(J.get(J.get(J.get(J.get(config, "loot"), "chests"), "sealedChest"), "rareEquipmentRates"), function()
        return {}
      end)
    end
    
    function F.chestGear(config)
      return J.method_filter(F.randomGear(config), function(g)
        return not J.test(J.Object_hasOwn(F.rareEquipmentRates(config), g.id))
      end)
    end
    
    function F.towerRules()
      return M.rules
    end
  end
  do
    local F = M.treasure
    
    function F.worldRecipe(spell)
      return M.rules.worldRecipe(data.config, spell)
    end
    
    function F.encounterBook(s, e)
      local guardian = J.get(J.get(J.get(data.config, "campaign"), s.floor), "boss")
      return J.orElse(J.andThen(J.andThen(J.andThen(J.andThen(e.guardian, function()
        return e.exit
      end), function()
        return not J.test(e.ashTrial)
      end), function()
        return J.get(guardian, "type") == e.type
      end), function()
        return guardian.fixedBook
      end), function()
        return J.get(J.get(J.get(data.config, "monsters"), e.type), "fixedBook")
      end)
    end
    
    function F.bossBooks(s, e)
      local selected = J.get(data.config.monsters, e.type)
      if J.test(J.orElse(selected.noLoot, function()
        return e.ashSpirit
      end)) then
        return J.array({})
      end
      if J.test(selected.prizeSpells) then
        return J.method_map(selected.prizeSpells, function(id)
          return F.book(id)
        end)
      end
      local primary = F.bossBook(s, e)
      if J.test(not J.test(primary)) then
        return J.array({})
      end
      local fixed = (function()
        if J.test(e.type == "stormLord") then
          return J.concat(J.array({primary}), J.method_filter(data.config.recipes, function(r)
            return J.andThen(J.andThen(r.boss == e.type, function()
              return r.id ~= primary.id
            end), function()
              return r.id ~= M.rules.thirdCorpseSpell
            end)
          end))
        else
          return J.array({primary})
        end
      end)()
      return J.method_filter(fixed, function(r)
        return J.orElse(J.andThen(r == primary, function()
          return F.encounterBook(s, e)
        end), function()
          return J.andThen(J.ge(J.add(s.floor, 1), M.chestRules.tierStartDepth(data.config, J.get(r.sequence, "length"))), function()
            return J.orElse(J.orElse(J.le(J.get(r.sequence, "length"), 3), function()
              return J.get(data.config.monsters, e.type).bossMoves
            end), function()
              return e.guardian
            end)
          end)
        end)
      end)
    end
    
    function F.bossBook(s, e)
      if J.test(J.orElse(J.get(data.config.monsters, e.type).noLoot, function()
        return e.ashSpirit
      end)) then
        return J.null
      end
      if J.test(J.get(data.config.monsters, e.type).prizeSpells) then
        return F.book(J.get(J.get(data.config.monsters, e.type).prizeSpells, 0))
      end
      local fixed = F.encounterBook(s, e)
      if J.test(fixed) then
        return (function()
          if J.test(J.orElse(fixed == M.rules.thirdCorpseSpell, function()
            return M.rules.npcLesson(data.config, F.book(fixed))
          end)) then
            return F.bossPrizeBook(s, e)
          else
            return F.book(fixed)
          end
        end)()
      end
      return J.method_find(data.config.recipes, function(r)
        return J.andThen(J.andThen(r.id ~= M.rules.thirdCorpseSpell, function()
          return r.boss == e.type
        end), function()
          return J.orElse(r.id ~= "blackSlash", function()
            return J.andThen(J.andThen(e.guardian, function()
              return not J.test(e.ashTrial)
            end), function()
              return J.orElse(J.orElse(s.floor == r.floor, function()
                return J.andThen(s.bossCadenceVersion == 0, function()
                  return s.floor == 17
                end)
              end), function()
                return J.andThen(J.andThen(s.bossProgressionVersion ~= 1, function()
                  return J.method_includes(J.array({12, 13}), s.floor)
                end), function()
                  return not J.test(e.exit)
                end)
              end)
            end)
          end)
        end)
      end)
    end
    
    function F.bellDrop(s, e)
      if J.test(J.orElse(J.orElse(data.config.guardLootVersion, function()
        return not J.test(e.bellGuard)
      end), function()
        return J.method_includes(s.gearBag, "bellThorn")
      end)) then
        return false
      end
      local prior = J.orElse(s.bellWins, function()
        return 0
      end)
      local cycle = data.config.distribution.rewards.bellCycle
      return J.orElse(J.ge(prior, J.sub(cycle, 1)), function()
        return J.rem(J.add(J.rem(J.ushr(J.Math_imul(s.seed, 1664525), 0), cycle), prior), cycle) == 0
      end)
    end
    
    function F.bossEquipment(s, e)
      local m = J.get(data.config.monsters, e.type)
      if J.test(J.orElse(J.get(m, "noLoot"), function()
        return e.ashSpirit
      end)) then
        return J.array({})
      end
      if J.test(J.andThen(J.get(m, "prizeGear"), function()
        return F.isPrizeBoss(e)
      end)) then
        return J.method_filter(J.method_map(m.prizeGear, function(id)
          return F.gear(id)
        end), function(g)
          return J.andThen(g, function()
            return not J.test(g.upgradeFrom)
          end)
        end)
      end
      if J.test(J.get(J.get(e, "drop"), "ambushCleared")) then
        return J.array({})
      end
      if J.test(e.type == "mimic") then
        local r = data.config.distribution.rewards
        local item = F.directGear((function()
          if J.test(e.mimicGear == "knightSword") then
            return r.openingMimicGear
          else
            return r.mimicGear
          end
        end)())
        return (function()
          if J.test(J.andThen(J.andThen(item, function()
            return not J.test(item.shopOnly)
          end), function()
            return J.orElse(item.boss == e.type, function()
              return J.method_includes(M.chestRules.chestGear(data.config), item)
            end)
          end)) then
            return J.array({item})
          else
            return J.array({})
          end
        end)()
      end
      if J.test(e.bellGuard) then
        return (function()
          if J.test(F.bellDrop(s, e)) then
            return J.array({
              F.gear("bellThorn")
            })
          else
            return J.array({})
          end
        end)()
      end
      if J.test(J.orElse(e.type == "ashMabel", function()
        return not J.test(J.orElse(e.guardian, function()
          return J.get(J.get(J.get(data.config, "monsters"), e.type), "bossMoves")
        end))
      end)) then
        return J.array({})
      end
      local latePrison = J.andThen(e.prisonLord, function()
        return J.ge(s.floor, 14)
      end)
      return J.method_filter(F.catalog.gear, function(g)
        return J.andThen(J.andThen(J.andThen(not J.test(g.shopOnly), function()
          return not J.test(g.upgradeFrom)
        end), function()
          return g.boss == e.type
        end), function()
          return J.orElse(g.id ~= "lastQuill", function()
            return latePrison
          end)
        end)
      end)
    end
    
    function F.prizeKey(s, e)
      return J.orElse(J.orElse(e.gateKey, function()
        return (function()
          if J.test(J.andThen(e.guardian, function()
            return not J.test(e.ashTrial)
          end)) then
            return J.get(data.config.campaign, s.floor).bossKey
          else
            return (function()
              if J.test(e.type == "knight") then
                return "blood"
              else
                return "blue"
              end
            end)()
          end
        end)()
      end), function()
        return "blue"
      end)
    end
    
    function F.namedDropChance(e, id)
      local m = J.get(data.config.monsters, e.type)
      if J.test(m.noLoot) then
        return 0
      end
      if J.test(J.orElse((function()
        local obj = J.get(m, "prizeGear")
        if J.present(obj) then
          return J.method_includes(obj, id)
        end
      end)(), function()
        return (function()
          local obj = J.get(m, "prizeSpells")
          if J.present(obj) then
            return J.method_includes(obj, id)
          end
        end)()
      end)) then
        return 100
      end
      return J.coalesce(J.get(J.get(m, "namedDropChances"), id), function()
        return data.config.distribution.rewards.namedChance
      end)
    end
    
    function F.extraDropRows(type, depth)
      if J.test(J.orElse(type == "ashMabel", function()
        return J.get(data.config.monsters, type).noLoot
      end)) then
        return J.array({})
      end
      return J.method_filter(J.orElse(J.get(data.config.monsters, type).extraDrops, function()
        return J.array({})
      end), function(row)
        if J.test(J.andThen(depth ~= nil, function()
          return J.gt(row.minDepth, depth)
        end)) then
          return false
        end
        local spell = F.book(row.id)
        return J.andThen(M.chestRules.extraGearAllowed(data.config, type, row), function()
          return J.orElse(not J.test(spell), function()
            return F.worldRecipe(spell)
          end)
        end)
      end)
    end
    
    function F.elementalBookPool(s, e)
      if J.test(J.get(data.config.monsters, e.type).noLoot) then
        return J.array({})
      end
      local type = J.get(data.config.monsters, e.type)
      local cap = (function()
        if J.test(J.andThen(J.andThen(e.guardian, function()
          return type.guardianMoves
        end), function()
          return not J.test(type.bossMoves)
        end)) then
          return type.guardianBookMaxTier
        else
          return type.bookMaxTier
        end
      end)()
      local eligible = J.method_filter(data.config.recipes, function(r)
        return J.andThen(J.andThen(J.andThen(J.andThen(F.worldRecipe(r), function()
          return J.gt(J.get(data.config.distribution.rewards.bookWeight, r.id), 0)
        end), function()
          return J.get(r.sequence, 0) == type.dropElement
        end), function()
          return J.le(J.get(r.sequence, "length"), cap)
        end), function()
          return J.le(F.bookFloor(r), s.floor)
        end)
      end)
      local pure = J.method_filter(eligible, function(r)
        return J.method_every(r.sequence, function(element)
          return element == type.dropElement
        end)
      end)
      local preferred = J.method_filter(eligible, function(r)
        return (function()
          local obj = J.get(type, "preferredBooks")
          if J.present(obj) then
            return J.method_includes(obj, r.id)
          end
        end)()
      end)
      local pool = (function()
        if J.test(J.get(preferred, "length")) then
          return preferred
        else
          return (function()
            if J.test(J.get(pure, "length")) then
              return pure
            else
              return eligible
            end
          end)()
        end
      end)()
      local unknown = J.method_filter(pool, function(r)
        return not J.test(J.method_includes(s.learned, r.id))
      end)
      return (function()
        if J.test(J.get(unknown, "length")) then
          return unknown
        else
          return pool
        end
      end)()
    end
    
    function F.isPrizeBoss(e)
      return J.andThen(not J.test(e.ashSpirit), function()
        return J.orElse(J.orElse(e.guardian, function()
          return e.ashTrial
        end), function()
          return not J.test(not J.test(J.get(J.get(J.get(data.config, "monsters"), e.type), "bossMoves")))
        end)
      end)
    end
    
    function F.bossPrizeBook(s, e)
      local m = J.get(data.config.monsters, e.type)
      local tier = (function()
        if J.test(m.bossMoves) then
          return m.bookMaxTier
        else
          return J.coalesce(m.guardianBookMaxTier, function()
            return m.bookMaxTier
          end)
        end
      end)()
      local eligible = J.method_filter(data.config.recipes, function(r)
        return J.andThen(J.andThen(J.andThen(not J.test(r.randomOnly), function()
          return F.worldRecipe(r)
        end), function()
          return J.le(F.bookFloor(r), s.floor)
        end), function()
          return J.le(J.get(r.sequence, "length"), tier)
        end)
      end)
      local preferred = J.method_find(eligible, function(r)
        return r.id == m.prizeBook
      end)
      if J.test(preferred) then
        return preferred
      end
      local pool = J.method_filter(eligible, function(r)
        return J.get(r.sequence, 0) == m.dropElement
      end)
      return J.orElse(J.get(J.method_sort((function()
        if J.test(J.get(pool, "length")) then
          return pool
        else
          return eligible
        end
      end)(), function(a, b)
        return J.orElse(J.sub(J.get(b.sequence, "length"), J.get(a.sequence, "length")), function()
          return J.sub(F.bookFloor(b), F.bookFloor(a))
        end)
      end), 0), function()
        return J.method_find(data.config.recipes, function(r)
          return J.andThen(J.get(M.rules.starterBooks, r.id), function()
            return J.get(r.sequence, 0) == m.dropElement
          end)
        end)
      end)
    end
    
    function F.victoryRewards(s, e)
      local reward = F.encounterRewards(s, e)
      if J.test(J.orElse(J.orElse(e.noKeyDrop, function()
        return J.andThen(e.deferMasterKey, function()
          return reward.key == "blue"
        end)
      end), function()
        return J.andThen(J.andThen(s.floor == 2, function()
          return not J.test(e.ashTrial)
        end), function()
          return reward.key == "blood"
        end)
      end)) then
        J.set(reward, "key", J.null)
      end
      return reward
    end
    
    function F.encounterRewards(s, e)
      local m = J.get(data.config.monsters, e.type)
      if J.test(J.orElse(J.orElse(e.type == "ashMabel", function()
        return J.get(m, "noLoot")
      end), function()
        return e.ashSpirit
      end)) then
        return {
          equipment = J.null,
          equipmentDrops = J.array({}),
          spell = J.null,
          spells = J.array({}),
          key = J.null,
          guarantee = true
        }
      end
      if J.test(e.type == "mimic") then
        local equipmentDrops = J.method_filter(F.bossEquipment(s, e), function(g)
          return J.orElse(F.isPrizeBoss(e), function()
            return not J.test(J.method_includes(s.gearBag, g.id))
          end)
        end)
        return {
          equipment = J.coalesce(J.get(equipmentDrops, 0), function()
            return J.null
          end),
          equipmentDrops = equipmentDrops,
          key = J.orElse(e.gateKey, function()
            return J.null
          end)
        }
      end
      if J.test(J.andThen(J.andThen(e.bellGuard, function()
        return e.type == "knight"
      end), function()
        return not J.test(F.isPrizeBoss(e))
      end)) then
        local equipment = (function()
          if J.test(J.orElse(data.config.guardLootVersion, function()
            return J.method_includes(s.gearBag, "bellThorn")
          end)) then
            return J.null
          else
            return F.gear("bellThorn")
          end
        end)()
        return {
          equipment = equipment,
          equipmentDrops = (function()
            if J.test(equipment) then
              return J.array({equipment})
            else
              return J.array({})
            end
          end)(),
          bell = true,
          key = (function()
            if J.test(e.rematch) then
              return J.null
            else
              return F.prizeKey(s, e)
            end
          end)()
        }
      end
      local geared = J.andThen(J.orElse(e.guardian, function()
        return J.get(m, "bossMoves")
      end), function()
        return J.orElse(not J.test(not J.test(J.get(m, "prizeGear"))), function()
          return J.method_some(F.catalog.gear, function(g)
            return g.boss == e.type
          end)
        end)
      end)
      local boss = J.orElse(e.guardian, function()
        return e.ashTrial
      end)
      local gearPool = (function()
        if J.test(J.andThen(geared, function()
          return e.type ~= "knight"
        end)) then
          return F.bossEquipment(s, e)
        else
          return J.method_filter(F.catalog.gear, function(g)
            return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(g.shopOnly), function()
              return not J.test(g.upgradeFrom)
            end), function()
              return g.enemyDrop == e.type
            end), function()
              return (function()
                if J.test(g.dropFromFloor) then
                  return J.andThen(J.le(g.floor, J.add(s.floor, 1)), function()
                    return not J.test(J.method_some(s.gearBag, function(id)
                      return J.orElse(J.get(F.gear(id), "upgradeFrom") == g.id, function()
                        return J.get(F.gear(J.get(F.gear(id), "upgradeFrom")), "upgradeFrom") == g.id
                      end)
                    end))
                  end)
                else
                  return g.floor == J.add(s.floor, 1)
                end
              end)()
            end), function()
              return not J.test(M.chestRules.onShelf(data.config, g))
            end), function()
              return not J.test(J.method_has(M.chestRules.bossPrizeIds(data.config), g.id))
            end)
          end)
        end
      end)()
      local grantsBook = (function()
        if J.test(geared) then
          return e.type ~= "knight"
        else
          return J.orElse(boss, function()
            return J.get(J.get(J.get(data.config, "monsters"), e.type), "fixedBook")
          end)
        end
      end)()
      local bookPool = (function()
        if J.test(grantsBook) then
          return F.bossBooks(s, e)
        else
          return J.array({})
        end
      end)()
      local prizeBoss = F.isPrizeBoss(e)
      local guarantee = false
      if J.test(J.andThen(J.andThen(prizeBoss, function()
        return not J.test(J.get(bookPool, "length"))
      end), function()
        return J.orElse(J.orElse(not J.test(J.get(gearPool, "length")), function()
          return e.type == "dullEagle"
        end), function()
          return e.type == "sleepGod"
        end)
      end)) then
        local prize = F.bossPrizeBook(s, e)
        if J.test(prize) then
          do
            local _ = J.method_push(bookPool, prize)
          end
          guarantee = true
        end
      end
      local equipmentDrops = (function()
        if J.test(J.get(m, "prizeGear")) then
          return gearPool
        else
          return J.method_filter(gearPool, function(g)
            return not J.test(J.method_includes(s.gearBag, g.id))
          end)
        end
      end)()
      local fixedSpell = (function()
        if J.test(F.encounterBook(s, e)) then
          return J.get(J.get(bookPool, 0), "id")
        else
          return J.null
        end
      end)()
      local spells = (function()
        if J.test(J.get(m, "prizeSpells")) then
          return bookPool
        else
          return J.method_filter(bookPool, function(r)
            return J.orElse(r.id == fixedSpell, function()
              return not J.test(J.method_includes(s.learned, r.id))
            end)
          end)
        end
      end)()
      if J.test(J.andThen(J.andThen(prizeBoss, function()
        return not J.test(J.get(equipmentDrops, "length"))
      end), function()
        return not J.test(J.get(spells, "length"))
      end)) then
        if J.test(J.get(bookPool, "length")) then
          local _ = J.method_push(spells, J.get(bookPool, 0))
        else
          local _ = J.test(J.get(gearPool, "length")) and J.method_push(equipmentDrops, J.get(gearPool, 0))
        end
      end
      return {
        guarantee = guarantee,
        equipment = J.coalesce(J.get(equipmentDrops, 0), function()
          return J.null
        end),
        equipmentDrops = equipmentDrops,
        spell = J.coalesce(J.get(spells, 0), function()
          return J.null
        end),
        spells = spells,
        fixedSpell = fixedSpell,
        key = (function()
          if J.test(J.orElse(J.orElse(J.orElse(geared, function()
            return boss
          end), function()
            return e.type == "knight"
          end), function()
            return e.gateKey
          end)) then
            return F.prizeKey(s, e)
          else
            return J.null
          end
        end)()
      }
    end
    
    F.catalog = data.config.loot
    
    function F.gear(id)
      return J.method_find(F.catalog.gear, function(g)
        return g.id == id
      end)
    end
    
    function F.directGear(id)
      local item = F.gear(id)
      return (function()
        if J.test(J.andThen(item, function()
          return not J.test(item.upgradeFrom)
        end)) then
          return item
        else
          return J.null
        end
      end)()
    end
    
    F.supply = host.supply
    
    function F.book(id)
      return (function()
        if J.test(id == "spellblade") then
          return F.catalog.spellblade
        else
          return J.method_find(data.config.recipes, function(r)
            return r.id == id
          end)
        end
      end)()
    end
    
    function F.bookTitle(id)
      return M.rules.uiMessage(data.config, "bookTitle", {
        category = M.rules.uiMessage(data.config, F.book(id).category),
        name = F.book(id).name
      })
    end
    
    function F.bookFloor(spell)
      return J.sub(M.rules.bookUnlockDepth(data.config, spell), 1)
    end
  end
  do
    local F = M.Magic
    F.config = data.config
  end
  do
    local F = M.engine
    
    function F.enemy(id, floor, guard)
      return Generation.enemy(data.config, floor, id, guard)
    end
    
    function F.trialEnemy(s, floor, type, spirit)
      if spirit == nil then
        spirit = false
      end
      local foe = (function()
        local result = {}
        J.copyInto(result, F.enemy(type, floor))
        result.gold = 0
        return result
      end)()
      if J.test(spirit) then
        J.set(foe, "ashSpirit", true)
        J.set(foe, "maxHp", foe.hp)
      else
        J.set(foe, "ashTrial", true)
        J.set(foe, "rounds", 0)
      end
      do
        local _ = F.applyEncounterDifficulty(foe, M.rules.difficulty(M.Magic.config, s.difficulty), J.add(floor, 1))
      end
      return foe
    end
    
    function F.restoreOrbWard(foe)
      J.set(foe, "orbWard", J.Math_min(foe.hp, J.Math_ceil(J.div(J.coalesce(foe.maxHp, function()
        return foe.hp
      end), 5))))
    end
    
    function F.applyEncounterDifficulty(t, tier, depth)
      local group = M.rules.encounterClass(M.Magic.config, t)
      if J.test(not J.test(group)) then
        return nil
      end
      local boss = group == "boss"
      local panel = J.andThen(boss, function()
        return J.get(J.get(tier, "bossStats"), (function()
          if J.test(t.ashSpirit) then
            return t.type
          else
            return depth
          end
        end)())
      end)
      local hp = (function()
        if J.test(boss) then
          return tier.bossHp
        else
          return tier.mobHp
        end
      end)()
      local atk = (function()
        if J.test(boss) then
          return 100
        else
          return tier.mobAtk
        end
      end)()
      local def = (function()
        if J.test(boss) then
          return 100
        else
          return tier.mobDef
        end
      end)()
      local base = t.tierBase
      if J.test(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(base), function()
        return not J.test(panel)
      end), function()
        return hp == 100
      end), function()
        return atk == 100
      end), function()
        return def == 100
      end)) then
        return nil
      end
      local raw = J.coalesce(base, function()
        return {
          hp = t.hp,
          atk = t.atk,
          def = t.def
        }
      end)
      local power = (function()
        if J.test(panel) then
          return panel.atk
        else
          return J.Math_max(1, J.Math_round(J.div(J.mul(raw.atk, atk), 100)))
        end
      end)()
      local guard = (function()
        if J.test(panel) then
          return panel.def
        else
          return J.Math_round(J.div(J.mul(raw.def, def), 100))
        end
      end)()
      local health = (function()
        if J.test(J.andThen(J.andThen(J.andThen(J.andThen(panel, function()
          return t.guardian
        end), function()
          return t.type == "dullEagle"
        end), function()
          return depth == 9
        end), function()
          return raw.hp == 4480
        end)) then
          return J.get(M.Magic.config.campaign, 8).boss.maxHp
        else
          return raw.hp
        end
      end)()
      if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(base, function()
        return not J.test(not J.test(base.directStats)) == not J.test(not J.test(panel))
      end), function()
        return base.hp == health
      end), function()
        return base.hpRate == hp
      end), function()
        return base.atkRate == atk
      end), function()
        return base.defRate == def
      end), function()
        return t.atk == power
      end), function()
        return t.def == guard
      end)) then
        return nil
      end
      J.set(t, "tierBase", (function()
        local result = {}
        J.copyInto(result, raw)
        result.hp = health
        result.hpRate = hp
        result.atkRate = atk
        result.defRate = def
        result.adjust = 0
        result.directStats = not J.test(not J.test(panel))
        return result
      end)())
      J.set(t, "hp", J.Math_max(1, J.Math_round(J.div(J.mul(health, hp), 100))))
      J.set(t, "atk", power)
      J.set(t, "def", guard)
      if J.test(not J.looseEqual(t.maxHp, J.null)) then
        J.set(t, "maxHp", t.hp)
      end
      if J.test(t.orbWard ~= nil) then
        local _ = F.restoreOrbWard(t)
      end
    end
    
    F.fresh = host.fresh
    
    function F.chestAmbusher(chest, index)
      local _t1 = chest
      local mimicAmbush = J.get(_t1, "mimicAmbush")
      local ambushDrop = J.get(_t1, "ambushDrop")
      local reward = J.without(_t1, {
        "mimicAmbush",
        "ambushDrop"
      })
      return (function()
        local result = {}
        J.copyInto(result, F.enemy("mimic", index))
        result.revealed = true
        result.gold = 0
        result.drop = (function()
          local result = {}
          J.copyInto(result, J.orElse(ambushDrop, function()
            return reward
          end))
          result.ambushCleared = true
          return result
        end)()
        return result
      end)()
    end
    
    function F.openingMimic(chest)
      return (function()
        local result = {}
        J.copyInto(result, F.enemy("mimic", F.openingMimicIndex))
        result.revealed = true
        result.mimicGear = chest.mimicGear
        result.gold = M.Magic.config.distribution.encounters.openingMimicSouls
        return result
      end)()
    end
    
    function F.bestiaryEncounters(s, initialFloors)
      if J.test(not J.test(J.method_has(F.bestiaryMaps, s))) then
        local _ = J.method_set(F.bestiaryMaps, s, J.coalesce(initialFloors, function()
          return F.fresh(s.seed, s.difficulty).floors
        end))
      end
      local found = J.newMap()
      
      local function put(floor, e)
        local id = host.signature(floor, e.type, not J.test(not J.test(e.guardian)), not J.test(not J.test(e.exit)), not J.test(not J.test(e.prisonLord)), not J.test(not J.test(e.bellGuard)), not J.test(not J.test(e.rematch)), not J.test(not J.test(e.ashSpirit)), e.gateKey, e.noKeyDrop, e.mimicGear, e.gold, e.drop, e.returnKey, e.deferMasterKey, not J.test(not J.test(e.sealedGuard)))
        if J.test(not J.test(J.method_has(found, id))) then
          local _ = J.method_set(found, id, {floor = floor, e = e})
        end
      end
      
      if J.test(s.legacyDragon) then
        local _ = put(19, s.legacyDragon)
      end
      if J.test(s.legacyScriptLayout) then
        for _, _t1 in J.iter(J.Object_entries(M.rules.oldScript.rooms)) do
          local _t2 = _t1
          local depth = J.get(_t2, 0)
          local row = J.get(_t2, 1)
          local i = J.sub(J.Number(depth), 1)
          local b = row.boss
          if not J.test(J.orElse(J.orElse(not J.test(b), function()
            return J.andThen(s.legacyDragon, function()
              return b.type == "kaiser"
            end)
          end), function()
            return J.method_some(J.get(s.floors, i).grid, function(t)
              return J.andThen(t.guardian, function()
                return t.type == b.type
              end)
            end)
          end)) then
            local foe = (function()
              local result = {}
              J.copyInto(result, F.enemy(b.type, i, b))
              result.guardian = true
              result.exit = b.type ~= "owl"
              return result
            end)()
            if J.test(b.type == "owl") then
              local _ = J.Object_assign(foe, {prisonLord = true, first = 20})
            end
            if J.test(b.type == "oldKing") then
              local _ = F.restoreOrbWard(foe)
            end
            do
              local _ = put(i, foe)
            end
          end
        end
      end
      for _, _t4 in J.iter(J.newSet(J.array({
        J.method_get(F.bestiaryMaps, s),
        s.floors
      }))) do
        local floors = _t4
        do
          local _ = J.method_forEach(floors, function(f, i)
            for _, _t6 in J.iter(f.grid) do
              local tile = _t6
              if not J.test(J.andThen(J.andThen(J.orElse(s.legacyScriptLayout, function()
                return J.andThen(s.legacyJackPair, function()
                  return J.method_includes(J.array({11, 15}), i)
                end)
              end), function()
                return floors ~= s.floors
              end), function()
                return tile.guardian
              end)) and not J.test(J.andThen(J.andThen(s.legacyDragon, function()
                return i == M.rules.dragonFloor
              end), function()
                return tile.type == "kaiser"
              end)) then
                if J.test(tile.kind == "enemy") then
                  local _ = put(i, tile)
                end
                if J.test(tile.mimicAmbush) then
                  local _ = put(i, F.chestAmbusher(tile, i))
                end
                if J.test(J.andThen(tile.kind == "goldChest", function()
                  return tile.mimicGear == "knightSword"
                end)) then
                  local _ = put(i, F.openingMimic(tile))
                end
                if J.test(J.andThen(tile.kind == "mabelRest", function()
                  return i == F.mabelBattleFloor
                end)) then
                  do
                    local _ = put(i, F.trialEnemy(s, i, M.Magic.config.distribution.trialBoss))
                  end
                  for _, _t8 in J.iter(M.Magic.spirits) do
                    local type = _t8
                    local _ = put(i, F.trialEnemy(s, i, type, true))
                  end
                end
              end
            end
          end)
        end
      end
      return J.method_sort(J.concat(J.method_values(found)), function(a, b)
        return J.sub(a.floor, b.floor)
      end)
    end
    
    F.openingMimicIndex = 1
    F.mabelBattleFloor = M.rules.trialFloor
    F.bestiaryMaps = J.newMap()
  end
  do
    local F = M.view
    
    function F.bestiaryEntry(_t1)
      local _t2 = _t1
      local floor = J.get(_t2, "floor")
      local e = J.get(_t2, "e")
      local run = (function()
        local result = {}
        J.copyInto(result, host.state)
        result.floor = floor
        result.gearBag = J.array({})
        result.learned = J.array({})
        return result
      end)()
      local fixed = J.array({})
      local chance = J.array({})
      local role = (function()
        if J.test(e.ashSpirit) then
          return "bestiarySummon"
        else
          return (function()
            if J.test(e.bellGuard) then
              return "bellGuardName"
            else
              return (function()
                if J.test(J.orElse(J.orElse(e.guardian, function()
                  return e.ashTrial
                end), function()
                  return J.get(data.config.monsters, e.type).bossMoves
                end)) then
                  return "bestiaryBoss"
                else
                  return "bestiaryNormal"
                end
              end)()
            end
          end)()
        end
      end)()
      if J.test(J.andThen(not J.test(e.ashSpirit), function()
        return not J.test(J.get(data.config.monsters, e.type).noLoot)
      end)) then
        local addRate, addStack, reward, m, soul, rate
        
        function addRate(name, rate)
          if J.test(J.gt(rate, 0)) then
            local _ = J.method_push((function()
              if J.test(rate == 100) then
                return fixed
              else
                return chance
              end
            end)(), (function()
              if J.test(rate == 100) then
                return name
              else
                return J.add(J.add(J.add(name, "\239\188\136"), rate), "%\239\188\137")
              end
            end)())
          end
        end
        
        function addStack(name, rule)
          if J.test(rule) then
            local _ = addRate(host.quantity(name, J.add(rule.min, (function()
              if J.test(rule.min == rule.max) then
                return ""
              else
                return J.add("\226\128\147", rule.max)
              end
            end)())), rule.chance)
          else
            local _ = J.method_push(fixed, name)
          end
        end
        
        reward = M.treasure.victoryRewards(run, e)
        m = J.get(data.config.monsters, e.type)
        soul = m.soulDrop
        if J.test(soul) then
          if J.test(soul.max) then
            local _ = addRate(host.quantity(host.gameNames.gold, J.add(soul.min, (function()
              if J.test(soul.min == soul.max) then
                return ""
              else
                return J.add("\226\128\147", soul.max)
              end
            end)())), soul.chance)
          end
        else
          local _ = J.test(e.gold) and J.method_push(fixed, host.gameNames.gold)
        end
        for _, _t3 in J.iter(M.treasure.extraDropRows(e.type, J.add(floor, 1))) do
          local row = _t3
          do
            local name = J.orElse(J.orElse(M.treasure.gear(row.id), function()
              return M.treasure.book(row.id)
            end), function()
              return M.treasure.supply(row.id)
            end).name
            local _ = addRate(host.quantity(name, J.add(row.min, (function()
              if J.test(row.max == row.min) then
                return ""
              else
                return J.add("\226\128\147", row.max)
              end
            end)())), row.chance)
          end
        end
        for _, _t5 in J.iter(reward.equipmentDrops) do
          local gear = _t5
          local rate = M.treasure.namedDropChance(e, gear.id)
          if J.test(J.andThen(reward.bell, function()
            return rate == 100
          end)) then
            local _ = J.method_push(chance, host.ranked(gear))
          else
            do
              local _ = addRate(host.ranked(gear), rate)
            end
          end
        end
        for _, _t7 in J.iter(J.orElse(reward.spells, function()
          return J.array({})
        end)) do
          local spell = _t7
          local _ = addRate(M.treasure.bookTitle(spell.id), M.treasure.namedDropChance(e, spell.id))
        end
        if J.test(J.andThen(m.randomPrizeGear, function()
          return M.treasure.isPrizeBoss(e)
        end)) then
          local _ = J.method_push(fixed, host.text("bossRandomGear"))
        end
        if J.test(J.andThen(e.type == "ashMabel", function()
          return m.randomPrizeSpells
        end)) then
          local _ = J.method_push(fixed, host.text("trialRandomMagic", {
            n = m.randomPrizeSpells
          }))
        end
        if J.test(e.type == "yellowSoul") then
          local _ = addStack(host.gameNames.yellowGem, m.yellowDrop)
        end
        rate = J.get(data.config.monsters, e.type).bookChance
        if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.gt(rate, 0), function()
          return not J.test(e.mimicGear)
        end), function()
          return not J.test(J.get(J.get(e, "drop"), "ambushCleared"))
        end), function()
          return not J.test(reward.guarantee)
        end), function()
          return not J.test(M.treasure.bossBook(run, e))
        end)) then
          do
            local pool = J.method_map(M.treasure.elementalBookPool(run, e), function(r)
              return M.treasure.bookTitle(r.id)
            end)
            if J.test(J.andThen(rate == 100, function()
              return J.get(pool, "length")
            end)) then
              local _ = J.method_push(fixed, J.method_join(pool, host.text("beastOtherOption")))
            else
              do
                local _ = J.method_push(chance, table.unpack(J.concat(pool)))
              end
            end
          end
        end
      end
      return {
        e = e,
        role = host.text(role),
        boss = role == "bestiaryBoss",
        fixed = fixed,
        chance = chance
      }
    end
    
    function F.bestiarySkills(id, entries)
      local describe, m, skills, names, add, special, variants
      
      function describe(move, group, index)
        if group == nil then
          group = ""
        end
        if index == nil then
          index = 0
        end
        local stance = move.stance
        local art = (function()
          if J.test(J.andThen(id == "owl", function()
            return not J.test(move.attackArt)
          end)) then
            return M.Magic.owlArt(index)
          else
            return M.rules.enemyAttackArt(m, stance, move.attackArt)
          end
        end)()
        local name = J.orElse(move.name, function()
          return (function()
            if J.test(stance == "guard") then
              return host.text("defend")
            else
              return J.orElse(J.get(names, art), function()
                return host.text("physical")
              end)
            end
          end)()
        end)
        local lines = J.array({})
        local taken = J.mul(J.coalesce(move.damageTaken, function()
          return M.rules.fieldDefaults.moveDamageTaken
        end), (function()
          if J.test(stance == "guard") then
            return 0.5
          else
            return 1
          end
        end)())
        if J.test(stance == "guard") then
          local _ = J.method_push(lines, (function()
            if J.test(J.lt(taken, 100)) then
              return host.text("beastGuard", {
                n = J.sub(100, taken)
              })
            else
              return host.text("beastGuardStance")
            end
          end)())
        end
        if J.test(J.get(special, art)) then
          do
            local _ = J.method_push(lines, host.text(J.get(special, art), (function()
              if J.test(art == "soulLight") then
                return data.config.actionFactors.worm
              else
                return (function()
                  if J.test(art == "nightmare") then
                    return data.config.actionFactors.sleepGod
                  else
                    return {}
                  end
                end)()
              end
            end)()))
          end
          if J.test(J.andThen(J.andThen(art == "nightmare", function()
            return move.slashSealTurns
          end), function()
            return move.slashSealChance
          end)) then
            local _ = J.method_push(lines, host.text("beastNightmareSeal", {
              n = move.slashSealTurns,
              rate = move.slashSealChance
            }))
          end
        elseif J.test(stance == "waiting") then
          local _ = J.method_push(lines, host.text("beastWait"))
        elseif J.test(not J.test(M.rules.passiveStance(stance))) then
          local key = J.add("beastStrike_", art)
          local action = (function()
            if J.test(J.Object_hasOwn(data.content.ui, key)) then
              return host.text(key)
            else
              return ""
            end
          end)()
          local n = J.orElse(move.strikes, function()
            return M.rules.enemyAttackStrikes(art)
          end)
          do
            local _ = J.method_push(lines, host.text((function()
              if J.test(n == 1) then
                return "beastHit"
              else
                return "beastMultiHit"
              end
            end)(), {action = action, n = n}))
          end
          if J.test(move.repeatHpPercent ~= nil) then
            local _ = J.method_push(lines, host.text("beastRepeatHpHit", {
              first = J.coalesce(move.hpPercent, function()
                return 0
              end),
              ["repeat"] = move.repeatHpPercent
            }))
          else
            local _ = J.test(move.hpPercent) and J.method_push(lines, host.text("beastHpHit", {
              n = move.hpPercent
            }))
          end
          if J.test(move.slashSealTurns) then
            local _ = J.method_push(lines, host.text("beastSlashSeal", {
              n = move.slashSealTurns
            }))
          end
          if J.test(move.bleedRate) then
            local _ = J.method_push(lines, host.text("beastPlayerBleed", {
              rate = move.bleedRate,
              limit = move.bleedLimit,
              turns = move.bleedRounds
            }))
          end
          if J.test(stance == "breaker") then
            local _ = J.method_push(lines, host.text("beastBreak"))
          end
          if J.test(J.orElse(stance == "charge", function()
            return stance == "lockedCharge"
          end)) then
            local _ = J.method_push(lines, host.text((function()
              if J.test(stance == "charge") then
                return "beastCharge"
              else
                return "beastLocked"
              end
            end)()))
          end
          if J.test(J.andThen(J.andThen(J.method_includes(J.array({"burst", "voltBurst"}), art), function()
            return not J.test(m.bossMoves)
          end), function()
            return not J.test(group)
          end)) then
            local _ = J.method_push(lines, host.text("beastDetonate"))
          end
          if J.test(art == "mirandaAxe") then
            local _ = J.method_push(lines, host.text("beastAxe", data.config.monsters.miranda.axe))
          end
          if J.test(id == "yellowSoul") then
            do
              local _ = J.method_push(lines, host.text("beastCritSoul", {
                chance = data.config.actionFactors.yellowSoul.chance,
                bonus = J.sub(data.config.actionFactors.yellowSoul.crit, 100)
              }))
            end
          end
        end
        if J.test(J.gt(taken, 100)) then
          local _ = J.method_push(lines, host.text("beastVulnerable", {
            n = J.sub(taken, 100)
          }))
        end
        if J.test(J.andThen(J.lt(taken, 100), function()
          return stance ~= "guard"
        end)) then
          local _ = J.method_push(lines, host.text("beastResistant", {
            n = J.sub(100, taken)
          }))
        end
        if J.test(not J.test(J.get(lines, "length"))) then
          return nil
        end
        local threshold = J.orElse(move.below, function()
          return M.rules.fieldDefaults.movePhaseCeiling
        end)
        local signature = host.signature(name, group, lines)
        if J.test(J.orElse(not J.test(J.method_has(variants, signature)), function()
          return J.lt(J.method_get(variants, signature).threshold, threshold)
        end)) then
          local _ = J.method_set(variants, signature, {
            name = name,
            group = group,
            lines = lines,
            threshold = threshold,
            volt = J.andThen(art == "voltBurst", function()
              return m.tactic == "voltEye"
            end)
          })
        end
      end
      
      m = J.get(data.config.monsters, id)
      skills = J.newMap()
      names = M.rules.monsterAttackNames(data.config)
      
      function add(name, lines)
        if J.test(not J.test(J.method_has(skills, name))) then
          local _ = J.method_set(skills, name, J.newSet())
        end
        do
          local _ = J.method_add(J.method_get(skills, name), J.method_join(lines, "\n"))
        end
      end
      
      if J.test(m.resistance) then
        local r = m.resistance
        local lines = J.array({})
        for _, _t1 in J.iter(M.rules.resistanceKeys) do
          local key = _t1
          if not J.test(key == "poison") then
            do
              local rate = J.coalesce(J.get(r, key), function()
                return 0
              end)
              local next = (function()
                if J.test(r.below) then
                  return J.coalesce(J.get(J.get(r, "phase"), key), function()
                    return rate
                  end)
                else
                  return rate
                end
              end)()
              if not J.test(J.andThen(not J.test(rate), function()
                return not J.test(next)
              end)) then
                local value = (function()
                  if J.test(rate == 100) then
                    return host.text("enemyImmune")
                  else
                    return J.add(rate, "%")
                  end
                end)()
                local after = (function()
                  if J.test(next == 100) then
                    return host.text("enemyImmune")
                  else
                    return J.add(next, "%")
                  end
                end)()
                local label = host.text(J.add("enemyRate_", key))
                do
                  local _ = J.method_push(lines, J.add(J.add(J.add(label, " "), value), (function()
                    if J.test(rate == next) then
                      return ""
                    else
                      return J.add(J.add(J.add(J.add(" \226\134\146 ", after), " (HP\226\137\164"), r.below), "%)")
                    end
                  end)()))
                end
              end
            end
          end
        end
        if J.test(J.get(lines, "length")) then
          do
            local _ = add(host.text("enemyResistance"), lines)
          end
        end
      end
      if J.test(id == "ashMabel") then
        local gods = J.method_join(J.method_map(M.Magic.spirits, function(key)
          return host.name(key)
        end), host.text("listSeparator"))
        do
          local _ = add(host.text("beastSummon"), J.array({
            host.text("beastSummonEffect", {
              n = data.config.depth.summonRound,
              gods = gods
            })
          }))
        end
        do
          local _ = add(host.text("beastRetaliation"), J.array({
            host.text("beastRetaliationEffect")
          }))
        end
        return skills
      end
      if J.test(J.method_some(entries, function(row)
        return row.e.ashSpirit
      end)) then
        local _ = add(host.text("beastSummonAttack"), J.array({
          host.text("beastSummonAttackEffect")
        }))
      end
      if J.test(J.andThen(id == "owl", function()
        return J.method_some(entries, function(row)
          return M.Magic.owlDuel(row.e)
        end)
      end)) then
        local _ = add(host.text("beastEncore"), J.array({
          host.text("beastEncoreEffect")
        }))
      end
      if J.test(id == "ripperJack") then
        local _ = add(data.config.skills.gunBreak.name, J.array({
          host.text("beastJackGuardBreak")
        }))
      end
      if J.test(J.andThen(id == "oldKing", function()
        return J.method_some(entries, function(row)
          return J.andThen(row.e.guardian, function()
            return not J.test(row.e.ashTrial)
          end)
        end)
      end)) then
        local _ = add(host.text("beastMirrors"), J.array({
          host.text("beastMirrorsEffect")
        }))
      end
      special = {
        soulLight = "beastSoulLight",
        nightmare = "beastNightmare",
        selfBurst = "beastSelfBurst",
        selfBlade = "beastSelfBlade",
        executionVerdict = "beastVerdict"
      }
      variants = J.newMap()
      if J.test(m.bossMoves) then
        local _ = J.method_forEach(m.bossMoves, function(move, i)
          return describe(move, "", i)
        end)
      else
        local guardian = J.andThen(m.guardianMoves, function()
          return J.method_some(entries, function(row)
            return row.e.guardian
          end)
        end)
        local ordinary = J.orElse(not J.test(guardian), function()
          return J.method_some(entries, function(row)
            return not J.test(row.e.guardian)
          end)
        end)
        if J.test(ordinary) then
          for _, _t3 in J.iter(J.newSet(J.orElse(J.get(M.rules.tactics, m.tactic), function()
            return J.array({"attack"})
          end))) do
            local stance = _t3
            local base = J.get(names, M.rules.enemyAttackArt(m, stance))
            local charged = J.method_includes(J.array({
              "charge",
              "lockedCharge"
            }), stance)
            do
              local _ = describe({
                stance = stance,
                name = (function()
                  if J.test(J.andThen(charged, function()
                    return base
                  end)) then
                    return host.text("beastChargedName", {name = base})
                  else
                    return nil
                  end
                end)()
              })
            end
          end
        end
        if J.test(guardian) then
          for _, _t5 in J.iter(m.guardianMoves) do
            local move = _t5
            local _ = describe(move, (function()
              if J.test(ordinary) then
                return host.text("bestiaryBoss")
              else
                return ""
              end
            end)())
          end
        end
      end
      for _, _t7 in J.iter(J.method_values(variants)) do
        local _t8 = _t7
        local name = J.get(_t8, "name")
        local group = J.get(_t8, "group")
        local lines = J.get(_t8, "lines")
        local threshold = J.get(_t8, "threshold")
        local volt = J.get(_t8, "volt")
        do
          local trigger = (function()
            if J.test(volt) then
              return host.text("beastEyeThreshold")
            else
              return (function()
                if J.test(J.lt(threshold, 100)) then
                  return host.text("beastBelow", {hp = threshold})
                else
                  return ""
                end
              end)()
            end
          end)()
          local _ = add(name, J.concat(J.array({
            J.add(J.add((function()
              if J.test(group) then
                return J.add(group, " \194\183 ")
              else
                return ""
              end
            end)(), trigger), J.get(lines, 0))
          }), J.method_slice(lines, 1)))
        end
      end
      return skills
    end
  end
  
  local function byRecipe(resolve)
    local cache = {}
    return function(config, spell)
      if config ~= data.config or not spell then
        return resolve(config, spell)
      end
      local value = cache[spell]
      if value == nil then
        value = resolve(config, spell)
        cache[spell] = value
      end
      return value
    end
  end
  
  M.rules.npcLesson = byRecipe(M.rules.npcLesson)
  M.rules.worldRecipe = byRecipe(M.rules.worldRecipe)
  M.rules.bookUnlockDepth = byRecipe(M.rules.bookUnlockDepth)
  return M.engine.bestiaryEncounters, M.view.bestiaryEntry, M.view.bestiarySkills
end
