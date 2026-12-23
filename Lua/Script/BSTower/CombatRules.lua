local J = require("BSTower/CombatValues")
return function(data)
  local F = {}
  
  function F.owlArt(step)
    return J.get(F.owlArts, J.rem(J.orElse(step, function()
      return 0
    end), J.get(F.owlArts, "length")))
  end
  
  function F.enemyAttackArt(monster, stance, override)
    if J.test(stance == "verdict") then
      return "executionVerdict"
    end
    if J.test(J.andThen(J.andThen(J.andThen(not J.test(override), function()
      return J.get(monster, "tactic") == "watch"
    end), function()
      return monster.attackArt == "burst"
    end), function()
      return stance == "attack"
    end)) then
      return "rake"
    end
    if J.test(J.andThen(J.andThen(J.andThen(not J.test(override), function()
      return J.get(monster, "tactic") == "stormCircuit"
    end), function()
      return monster.attackArt == "stormDischarge"
    end), function()
      return stance == "charge"
    end)) then
      return "stormRings"
    end
    return J.coalesce(override, function()
      return (function()
        if J.test(J.andThen(J.andThen(J.get(monster, "tactic") == "voltEye", function()
          return monster.attackArt == "voltBurst"
        end), function()
          return stance == "attack"
        end)) then
          return "eyeBolt"
        else
          return J.get(monster, "attackArt")
        end
      end)()
    end)
  end
  
  function F.enemyAttackStrikes(art)
    return (function()
      if J.test(art == "jackGunBreak") then
        return F.gunShots("jackGun", "gunBreak")
      else
        return (function()
          if J.test(art == "stormRings") then
            return 4
          else
            return (function()
              if J.test(art == "mirandaRend") then
                return 5
              else
                return 1
              end
            end)()
          end
        end)()
      end
    end)()
  end
  
  function F.jackGuardBreak(config)
    local gun = J.method_find(config.loot.gear, function(item)
      return item.id == "jackGun"
    end)
    return {
      name = config.skills.gunBreak.name,
      stance = "breaker",
      attackArt = "jackGunBreak",
      power = J.mul(J.coalesce(J.get(gun, "gunPower"), function()
        return 1
      end), config.skills.gunBreak.power),
      strikes = F.enemyAttackStrikes("jackGunBreak")
    }
  end
  
  function F.isBossFoe(e, config)
    return not J.test(not J.test(J.orElse(J.orElse(J.orElse(e.guardian, function()
      return e.ashTrial
    end), function()
      return e.ashSpirit
    end), function()
      return J.andThen(config, function()
        return F.encounterClass(config, e) == "boss"
      end)
    end)))
  end
  
  function F.encounterClass(config, t)
    if J.test(J.orElse(J.orElse(J.orElse(t.kind ~= "enemy", function()
      return t.bellGuard
    end), function()
      return t.type == "yellowSoul"
    end), function()
      return t.type == "mimic"
    end)) then
      return J.null
    end
    return (function()
      if J.test(J.orElse(J.orElse(J.orElse(t.guardian, function()
        return t.ashTrial
      end), function()
        return t.ashSpirit
      end), function()
        return J.get(J.get(J.get(config, "monsters"), t.type), "bossMoves")
      end)) then
        return "boss"
      else
        return "mob"
      end
    end)()
  end
  
  function F.difficulty(config, id)
    return J.orElse(J.method_find(config.difficulties, function(row)
      return row.id == id
    end), function()
      return J.get(config.difficulties, 0)
    end)
  end
  
  function F.weightedChoice(rows, weight, random)
    local total = J.method_reduce(rows, function(sum, row)
      return J.add(sum, weight(row))
    end, 0)
    if J.test(not J.test(total)) then
      return J.null
    end
    local remaining = J.mul(random(), total)
    for _, _t1 in J.iter(rows) do
      local row = _t1
      if J.test(J.lt((function()
        remaining = J.sub(remaining, weight(row))
        return remaining
      end)(), 0)) then
        return row
      end
    end
    return J.null
  end
  
  function F.uiMessage(config, key, values)
    local template = (config.uiText or {})[key] or data.content.ui[key]
    return (template:gsub("{([%w_]+)}", function(name)
      local value = (values or {})[name]
      if J.present(value) then
        return J.str(value)
      end
    end))
  end
  
  function F.weaponEffect(g)
    return J.coalesce(J.coalesce(J.get(g, "effectPercent"), function()
      return J.get(J.get(F.weaponEffects, J.get(g, "id")), 1)
    end), function()
      return 0
    end)
  end
  
  function F.gunShots(id, mode)
    if J.test(id == "hellfireGun") then
      return 4
    end
    return (function()
      if J.test(J.andThen(id, function()
        return mode == "gunBreak"
      end)) then
        return 3
      else
        return (function()
          if J.test(id == "hansGun") then
            return 12
          else
            return 1
          end
        end)()
      end
    end)()
  end
  
  function F.orbCounts(sequence)
    return J.Object_fromEntries(J.method_map(F.elements, function(element)
      return J.array({
        element,
        J.get(J.method_filter(sequence, function(e)
          return e == element
        end), "length")
      })
    end))
  end
  
  function F.orbResonance(count)
    return J.add(1, J.mul(0.15, J.sub(count, 1)))
  end
  
  function F.elementalCutRate(recipe)
    return J.add(1, recipe.multiplier)
  end
  
  function F.addsWeaponSwing(recipe, sequence)
    return J.andThen(not J.test(recipe), function()
      return not J.test(F.sameColorCut(sequence, recipe))
    end)
  end
  
  function F.openingCut(config, sequence)
    return J.method_find(config.recipes, function(book)
      return J.get(F.starterBooks, book.id) == J.get(sequence, 0)
    end)
  end
  
  function F.spellScale(config)
    return J.mul(J.div(config.skills.magic.gapPercent, 100), config.skills.magic.power)
  end
  
  function F.grantsOrbCut(sequence, recipe)
    return J.andThen(J.get(recipe, "id") ~= "banner", function()
      return J.ge(J.get(sequence, "length"), 2)
    end)
  end
  
  function F.sameColorCut(sequence, recipe)
    return J.andThen(J.andThen(J.andThen(J.get(recipe, "id") ~= "banner", function()
      return J.gt(J.get(sequence, "length"), 1)
    end), function()
      return not J.test(J.get(recipe, "swordArt"))
    end), function()
      return J.method_every(sequence, function(element)
        return element == J.get(sequence, 0)
      end)
    end)
  end
  
  function F.spellContributions(recipe, elements)
    if J.test(J.andThen(recipe, function()
      return J.get(F.starterBooks, recipe.id)
    end)) then
      return J.array({
        J.get(F.starterBooks, recipe.id)
      })
    end
    if J.test(J.orElse(J.get(recipe, "id") == "requiem", function()
      return J.get(recipe, "id") == "banner"
    end)) then
      return J.array({})
    end
    if J.test(J.get(recipe, "id") == "flashCorona") then
      return (function()
        if J.test(J.get(elements, "length") == 1) then
          return J.array({
            J.get(elements, 0)
          })
        else
          return J.array({})
        end
      end)()
    end
    local count = (function()
      if J.test(J.get(recipe, "id") == "blackSlash") then
        return 4
      else
        return J.get(recipe, "strikes")
      end
    end)()
    if J.test(J.method_includes(J.array({
      "hongDing",
      "rollingThunder"
    }), J.get(recipe, "id"))) then
      return J.method_fill(J.Array(J.orElse(count, function()
        return J.get(elements, "length")
      end)), "lightning")
    end
    if J.test(J.method_includes(F.soulArrowBooks, J.get(recipe, "id"))) then
      return J.method_fill(J.Array(J.orElse(count, function()
        return 1
      end)), "light")
    end
    if J.test(J.get(recipe, "id") == "shadowEyes") then
      return J.method_fill(J.Array(J.orElse(count, function()
        return 5
      end)), "dark")
    end
    if J.test(J.get(recipe, "id") == "frostfall") then
      local contacts = J.method_fill(J.Array(J.orElse(count, function()
        return 3
      end)), "ice")
      J.set(contacts, J.sub(J.get(contacts, "length"), 1), "lightning")
      return contacts
    end
    if J.test(J.orElse(J.get(recipe, "id") == "returnCloud", function()
      return J.get(recipe, "id") == "thornCage"
    end)) then
      return J.method_fill(J.Array(J.get(F.maskCloudStrikes, recipe.id)), "dark")
    end
    if J.test(J.get(recipe, "id") == "kingMask") then
      return J.method_fill(J.Array(F.maskCloudStrikes.kingMask), "fire")
    end
    if J.test(J.get(recipe, "id") == "queenMask") then
      return J.array({"dark"})
    end
    if J.test(J.get(recipe, "id") == "jackMask") then
      return J.array({"light"})
    end
    if J.test(J.get(recipe, "id") == "cinderRift") then
      return J.method_fill(J.Array(J.orElse(count, function()
        return J.get(elements, "length")
      end)), "fire")
    end
    if J.test(J.get(recipe, "id") == "cinder") then
      return J.method_fill(J.Array(J.orElse(count, function()
        return 1
      end)), "fire")
    end
    return (function()
      if J.test(count) then
        return J.Array_from({length = count}, function(_, i)
          return J.get(elements, J.rem(i, J.get(elements, "length")))
        end)
      else
        return elements
      end
    end)()
  end
  
  function F.spellContacts(recipe, elements)
    if J.test(J.get(recipe, "id") == "glacier") then
      return J.method_fill(J.Array(F.glacierLances), "ice")
    end
    if J.test(J.get(recipe, "id") == "awakening") then
      return J.method_fill(J.Array(7), "light")
    end
    local parts = F.spellContributions(recipe, elements)
    return (function()
      if J.test(J.get(recipe, "id") == "cure") then
        return J.method_slice(parts, 0, 1)
      else
        return parts
      end
    end)()
  end
  
  function F.spellContactWeight(recipe, counts, element, index)
    local resonance = F.orbResonance(J.coalesce(J.get(counts, element), function()
      return 1
    end))
    if J.test(J.get(recipe, "id") == "starRain") then
      local period = J.get(recipe.sequence, "length")
      local slot = J.rem(index, period)
      local last = J.sub(recipe.strikes, 1)
      local oldBeats = J.Math_ceil(J.div(J.sub(7, slot), period))
      local beats = J.Math_ceil(J.div(J.sub(recipe.strikes, slot), period))
      local accented = J.andThen(slot == J.rem(last, period), function()
        return J.gt(beats, 1)
      end)
      return J.div(J.mul(J.mul(resonance, oldBeats), (function()
        if J.test(J.andThen(accented, function()
          return index == last
        end)) then
          return 1.5
        else
          return 1
        end
      end)()), J.add(beats, (function()
        if J.test(accented) then
          return 0.5
        else
          return 0
        end
      end)()))
    end
    if J.test(J.get(recipe, "id") == "kingMask") then
      return J.div(J.mul(resonance, 6.22), F.maskCloudStrikes.kingMask)
    end
    if J.test(J.andThen(J.get(recipe, "id") == "frostfall", function()
      return J.gt(recipe.strikes, 1)
    end)) then
      return J.mul(resonance, (function()
        if J.test(index == 0) then
          return 0.75
        else
          return (function()
            if J.test(index == J.sub(recipe.strikes, 1)) then
              return 1.25
            else
              return 1
            end
          end)()
        end
      end)())
    end
    return resonance
  end
  
  F.fieldDefaults = data.catalog.fieldDefaults
  F.elements = data.catalog.rules.elements
  F.sourceBossArt = data.catalog.rules.sourceBossArt
  
  function F.sourceSupport(art)
    return not J.test(not J.test(J.get(J.get(F.sourceBossArt, art), "role")))
  end
  
  F.soulArrowBooks = data.catalog.rules.soulArrowBooks
  F.maskCloudStrikes = data.catalog.rules.maskCloudStrikes
  F.starterBooks = data.catalog.rules.starterBooks
  F.tactics = data.catalog.rules.tactics
  F.orbColumns = data.catalog.rules.orbColumns
  F.startingCapacity = F.orbColumns
  F.maxCapacity = J.pow(F.orbColumns, 2)
  
  function F.passiveStance(stance)
    return J.orElse(J.orElse(stance == "guard", function()
      return stance == "waiting"
    end), function()
      return stance == "verdict"
    end)
  end
  
  F.owlArts = data.catalog.rules.owlArts
  F.defaultVitality = data.catalog.rules.defaultVitality
  F.maxCast = 5
  F.maxSame = data.catalog.rules.maxSame
  F.weaponEffects = data.catalog.rules.weaponEffects
  F.slashGear = data.catalog.rules.slashGear
  F.requiem = data.catalog.rules.requiem
  F.royalBanner = data.catalog.rules.royalBanner
  F.glacierLances = data.catalog.rules.glacierLances
  F.darkArtShare = data.catalog.rules.darkArtShare
  F.chaosBlast = data.catalog.rules.chaosBlast
  F.mabelPopTimes = J.Object_freeze(J.array({
    1480,
    1650,
    1760,
    1900,
    1990,
    2110,
    2260,
    2345,
    2480,
    2580,
    2735,
    2855,
    2950,
    3100,
    3185,
    3300,
    3445,
    3550,
    3670,
    3770,
    3910,
    4025,
    4145,
    4340
  }))
  F.spellHealing = data.catalog.rules.spellHealing
  F.ravenSunder = 20
  F.soulArrowWardRate = 3
  F.vorpalWound = 20
  F.moonPursuitHeal = 5
  
  function F.foeDefense(e, base, protection, loss, pierce, scale, config)
    if base == nil then
      base = e.def
    end
    if protection == nil then
      protection = 0
    end
    if loss == nil then
      loss = 0
    end
    if pierce == nil then
      pierce = 0
    end
    if scale == nil then
      scale = 100
    end
    local armor = (function()
      if J.test(J.andThen(e.ravenSunder, function()
        return J.gt(base, 0)
      end)) then
        return J.div(J.mul(base, J.sub(100, J.div(J.mul(F.ravenSunder, J.sub(100, protection)), 100))), 100)
      else
        return base
      end
    end)()
    local shredded = (function()
      if J.test(J.gt(e.shredTurns, 0)) then
        return J.div(J.mul(armor, J.sub(100, J.div(J.mul(e.shredRate, J.sub(100, protection)), 100))), 100)
      else
        return armor
      end
    end)()
    local defense = J.div(J.mul(J.div(J.mul(shredded, J.sub(100, loss)), 100), J.sub(100, J.Math_min(100, pierce))), 100)
    local effective = (function()
      if J.test(scale == 100) then
        return defense
      else
        return J.div(J.mul(defense, scale), 100)
      end
    end)()
    return (function()
      if J.test(F.isBossFoe(e, config)) then
        return J.Math_round(effective)
      else
        return effective
      end
    end)()
  end
  
  return F
end
