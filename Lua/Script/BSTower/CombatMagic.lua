local J = require("BSTower/CombatValues")
return function(config, rules, treasure, vitality, rollShot, rollEvade)
  local F = {}
  
  function F.recipeOrbs(s, id)
    local r = J.method_find(F.recipes, function(r)
      return r.id == id
    end)
    if J.test(J.orElse(J.orElse(J.orElse(not J.test(r), function()
      return not J.test(J.method_includes(s.learned, id))
    end), function()
      return not J.test(J.get(r.sequence, "length"))
    end), function()
      return J.gt(J.get(r.sequence, "length"), F.maxCast)
    end)) then
      return J.null
    end
    local indices = J.array({})
    local used = J.newSet()
    local counts = {}
    for _, _t112 in J.iter(r.sequence) do
      local element = _t112
      if J.test(J.orElse(not J.test(J.method_includes(F.elements, element)), function()
        return J.gt((function()
          J.set(counts, element, J.add(J.orElse(J.get(counts, element), function()
            return 0
          end), 1))
          return J.get(counts, element)
        end)(), F.maxSame)
      end)) then
        return J.null
      end
      do
        local index = J.method_findIndex(s.orbs, function(orb, i)
          return J.andThen(orb == element, function()
            return not J.test(J.method_has(used, i))
          end)
        end)
        if J.test(J.lt(index, 0)) then
          return J.null
        end
        do
          local _ = J.method_add(used, index)
        end
        local _ = J.method_push(indices, index)
      end
    end
    return indices
  end
  
  function F.recipe(s, seq)
    return J.method_find(F.recipes, function(r)
      return J.andThen(J.method_includes(s.learned, r.id), function()
        return J.method_join(r.sequence, ",") == J.method_join(seq, ",")
      end)
    end)
  end
  
  function F.weaponRate(id)
    return J.div(rules.weaponEffect(treasure.gear(id)), 100)
  end
  
  function F.loadoutPerks(s)
    local slots = J.orElse(s.equipped, function()
      return {}
    end)
    if J.test(J.andThen(J.andThen(J.andThen(F.previousLoadout.weapon == slots.weapon, function()
      return F.previousLoadout.head == slots.head
    end), function()
      return F.previousLoadout.armor == slots.armor
    end), function()
      return F.previousLoadout.ring == slots.ring
    end)) then
      return F.activePerks
    end
    F.previousLoadout = (function()
      local result = {}
      J.copyInto(result, slots)
      return result
    end)()
    F.activePerks = {}
    for _, _t131 in J.iter(J.Object_values(slots)) do
      local id = _t131
      local item = J.method_get(F.gearById, id)
      local perk = J.get(item, "combatPerk")
      if J.test(J.get(item, "combatOrbBonus")) then
        J.set(F.activePerks, "combatOrbBonus", J.add(J.orElse(F.activePerks.combatOrbBonus, function()
          return 0
        end), item.combatOrbBonus))
      end
      if J.test(perk) then
        J.set(F.activePerks, perk.kind, J.Math_max(J.orElse(J.get(F.activePerks, perk.kind), function()
          return 0
        end), perk.value))
      end
    end
    return F.activePerks
  end
  
  function F.resonance(s, owner, seq, counts)
    local steps = {}
    local previous = J.orElse(owner.refundSteps, function()
      return {}
    end)
    local bonus = 0
    local ready = false
    for _, _t133 in J.iter(J.array({"head", "ring"})) do
      local slot = _t133
      do
        local perk = J.get((function()
          local obj = F.gearById
          if J.present(obj) then
            return J.method_get(obj, J.get(J.get(s, "equipped"), slot))
          end
        end)(), "combatPerk")
        if not J.test(J.andThen(not J.test(J.get(perk, "interval")), function()
          return J.get(perk, "kind") ~= "longRefund"
        end)) then
          local kind = perk.kind
          if not J.test(not J.test(J.orElse(J.orElse(J.orElse(J.andThen(kind == "sameRefund", function()
            return J.get(counts, J.get(seq, 0)) == J.get(seq, "length")
          end), function()
            return J.andThen(kind == "mixedRefund", function()
              return J.get(counts, J.get(seq, 0)) ~= J.get(seq, "length")
            end)
          end), function()
            return J.andThen(kind == "longRefund", function()
              return J.ge(J.get(seq, "length"), 3)
            end)
          end), function()
            return J.andThen(kind == "darkRefund", function()
              return counts.dark
            end)
          end))) then
            bonus = J.add(bonus, perk.value)
            if J.test(kind == "longRefund") then
              do
                local serial = J.orElse(s.quillCastSerial, function()
                  return 0
                end)
                if J.test(J.lt(F.shotRoll(s, {shotsFired = serial}, 63577719), 0.5)) then
                  ready = true
                end
              end
            else
              local step = J.orElse(J.get(previous, kind), function()
                return 0
              end)
              if J.test(not J.test(step)) then
                ready = true
              end
              J.set(steps, kind, J.rem(J.add(step, 1), perk.interval))
            end
          end
        end
      end
    end
    return {
      bonus = bonus,
      ready = ready,
      steps = steps
    }
  end
  
  function F.skyRecovery(s)
    local perk = J.get((function()
      local obj = F.gearById
      if J.present(obj) then
        return J.method_get(obj, J.get(J.get(s, "equipped"), "head"))
      end
    end)(), "combatPerk")
    return (function()
      if J.test(J.get(perk, "kind") == "nightSky") then
        return J.coalesce(perk.regenFlat, function()
          return 10
        end)
      else
        return 0
      end
    end)()
  end
  
  function F.openingPower(s, owner)
    local head = J.get((function()
      local obj = F.gearById
      if J.present(obj) then
        return J.method_get(obj, J.get(J.get(s, "equipped"), "head"))
      end
    end)(), "combatPerk")
    return (function()
      if J.test(J.andThen(J.get(head, "kind") == "openingPower", function()
        return J.lt(J.orElse(owner.hoodRounds, function()
          return 0
        end), head.turns)
      end)) then
        return head.value
      else
        return 0
      end
    end)()
  end
  
  function F.weaponTraits(s)
    return J.orElse(J.get((function()
      local obj = F.gearById
      if J.present(obj) then
        return J.method_get(obj, J.get(J.get(s, "equipped"), "weapon"))
      end
    end)(), "traits"), function()
      return {}
    end)
  end
  
  function F.weaponRoll(s, owner, salt)
    return F.shotRoll(s, {
      shotsFired = J.orElse(owner.weaponSerial, function()
        return 0
      end)
    }, salt)
  end
  
  function F.weaponCut(s, owner, e, w)
    if J.test(J.orElse(not J.test(w.cut), function()
      return J.ge(F.weaponRoll(s, owner, 12631), J.div(w.cut, 100))
    end)) then
      return J.null
    end
    local element = J.get(F.elements, J.Math_floor(J.mul(F.weaponRoll(s, owner, 30289), J.get(F.elements, "length"))))
    return (function()
      if J.test(F.resistance(e, element) == 100) then
        return J.null
      else
        return element
      end
    end)()
  end
  
  function F.stockPower(s)
    local w = F.weaponTraits(s)
    local element = (function()
      if J.test(J.get(J.get(s, "equipped"), "weapon") == "emPistol") then
        return "lightning"
      else
        return "fire"
      end
    end)()
    return (function()
      if J.test(w.stock) then
        return J.mul(w.stock, J.get(J.method_filter(J.orElse(s.orbs, function()
          return J.array({})
        end), function(x)
          return x == element
        end), "length"))
      else
        return 0
      end
    end)()
  end
  
  function F.cutBonus(s, e)
    local w = F.weaponTraits(s)
    return J.add((function()
      if J.test(J.le(e.hp, J.div(J.coalesce(e.maxHp, function()
        return e.hp
      end), 2))) then
        return J.orElse(w.finish, function()
          return 0
        end)
      else
        return 0
      end
    end)(), (function()
      if J.test(F.intent(e) == "exposed") then
        return J.orElse(w.exposed, function()
          return 0
        end)
      else
        return 0
      end
    end)())
  end
  
  function F.stanceBonus(s, e)
    local state = F.intent(e)
    local w = F.weaponTraits(s)
    if J.test(state == "guard") then
      return J.orElse(w.stance, function()
        return 0
      end)
    end
    return (function()
      if J.test(J.orElse(state == "charge", function()
        return state == "lockedCharge"
      end)) then
        return J.add(J.orElse(w.stance, function()
          return 0
        end), J.orElse(w.chargeTarget, function()
          return 0
        end))
      else
        return 0
      end
    end)()
  end
  
  function F.refillOrb(s, owner)
    local w = F.weaponTraits(s)
    if J.test(J.orElse(J.orElse(J.orElse(not J.test(w.empty), function()
      return J.get(s.orbs, "length")
    end), function()
      return not J.test(s.orbCapacity)
    end), function()
      return J.ge(J.orElse(owner.refillUses, function()
        return 0
      end), w.empty)
    end)) then
      return nil
    end
    local orb = (function()
      if J.test(J.get(J.get(s, "equipped"), "weapon") == "moonGreatsword") then
        return "light"
      else
        return J.get(F.elements, J.Math_floor(J.mul(F.weaponRoll(s, owner, 21249), J.get(F.elements, "length"))))
      end
    end)()
    do
      local _ = J.method_push(s.orbs, orb)
    end
    J.set(s, "lastOrb", orb)
    J.set(owner, "refillUses", J.add(J.orElse(owner.refillUses, function()
      return 0
    end), 1))
  end
  
  function F.resolveBurn(s, e, owner, mode, w, r, cut, gearRate)
    local weaponBurn = (function()
      if J.test(J.andThen(J.andThen(J.andThen(mode == "slash", function()
        return w.burnChance
      end), function()
        return J.lt(F.resistance(e, "burn"), 100)
      end), function()
        return J.lt(F.weaponRoll(s, owner, 19441), J.div(w.burnChance, 100))
      end)) then
        return treasure.book("emberBolt")
      else
        return J.null
      end
    end)()
    local burnRate = (function()
      if J.test(F.resistance(e, "burn") == 100) then
        return 0
      else
        return J.Math_max(J.orElse(J.get(r, "burnRate"), function()
          return 0
        end), J.orElse(J.get(cut, "burnRate"), function()
          return 0
        end), J.orElse(J.get(weaponBurn, "burnRate"), function()
          return 0
        end))
      end
    end)()
    local burnDamage = (function()
      if J.test(burnRate) then
        return J.Math_max(J.orElse(e.burnDamage, function()
          return 0
        end), 1, J.Math_round(J.div(J.mul(J.Math_floor(J.div(J.mul(F.attackForAction(s, e), burnRate), 100)), J.add(100, gearRate)), 100)))
      else
        return J.orElse(e.burnDamage, function()
          return 0
        end)
      end
    end)()
    return {
      damage = burnDamage,
      weaponTurns = J.orElse(J.get(weaponBurn, "burnTurns"), function()
        return 0
      end)
    }
  end
  
  function F.bleedContact(e, cap, percent)
    local damage = J.Math_min(cap, J.Math_max(1, J.Math_floor(J.div(J.mul(J.coalesce(e.maxHp, function()
      return e.hp
    end), J.coalesce(J.coalesce(percent, function()
      return e.bleedPercent
    end), function()
      return 2
    end)), 100))))
    return {
      element = "physical",
      burn = true,
      bleed = true,
      damage = damage
    }
  end
  
  function F.resistance(e, key)
    local r = J.get(J.get(J.get(config, "monsters"), e.type), "resistance")
    if J.test(not J.test(r)) then
      return 0
    end
    if J.test(J.andThen(J.gt(r.below, 0), function()
      return J.le(J.mul(e.hp, 100), J.mul(J.coalesce(e.maxHp, function()
        return e.hp
      end), r.below))
    end)) then
      return J.coalesce(J.coalesce(J.get(J.get(r, "phase"), key), function()
        return J.get(r, key)
      end), function()
        return 0
      end)
    end
    return J.coalesce(J.get(r, key), function()
      return 0
    end)
  end
  
  function F.effectiveRate(e, key, rate)
    return J.div(J.mul(J.Math_min(100, rate), J.sub(100, F.resistance(e, key))), 100)
  end
  
  function F.normalGunDamage(amount, penalty)
    return (function()
      if J.test(J.andThen(J.gt(amount, 0), function()
        return penalty
      end)) then
        return J.Math_max(1, J.Math_round(J.div(J.mul(amount, J.sub(100, penalty)), 100)))
      else
        return amount
      end
    end)()
  end
  
  function F.protectedDamage(e, key, amount)
    local rate = F.resistance(e, key)
    return (function()
      if J.test(J.orElse(not J.test(rate), function()
        return not J.test(amount)
      end)) then
        return amount
      else
        return (function()
          if J.test(J.ge(rate, 100)) then
            return 0
          else
            return J.Math_max(1, J.Math_round(J.div(J.mul(amount, J.sub(100, rate)), 100)))
          end
        end)()
      end
    end)()
  end
  
  function F.resistContacts(e, hits)
    if J.test(not J.test(J.get(J.get(J.get(config, "monsters"), e.type), "resistance"))) then
      return nil
    end
    local physical = 0
    local magic = 0
    local totals = {}
    for _, _t148 in J.iter(hits) do
      local h = _t148
      if not J.test(not J.test(h.damage)) then
        if J.test(J.andThen(h.element == "physical", function()
          return not J.test(h.spellContact)
        end)) then
          local before = F.protectedDamage(e, "physical", physical)
          physical = J.add(physical, h.damage)
          J.set(h, "damage", J.sub(F.protectedDamage(e, "physical", physical), before))
        else
          local element = h.element
          if J.test(J.andThen(J.andThen(element, function()
            return element ~= "physical"
          end), function()
            return J.gt(F.resistance(e, element), 0)
          end)) then
            local prior = J.orElse(J.get(totals, element), function()
              return 0
            end)
            J.set(totals, element, J.add(prior, h.damage))
            J.set(h, "damage", J.sub(F.protectedDamage(e, element, J.get(totals, element)), F.protectedDamage(e, element, prior)))
          end
          local before = F.protectedDamage(e, "magic", magic)
          magic = J.add(magic, h.damage)
          J.set(h, "damage", J.sub(F.protectedDamage(e, "magic", magic), before))
        end
        if J.test(not J.test(h.damage)) then
          J.set(h, "critical", nil)
        end
      end
    end
  end
  
  function F.actionCritical(s, e)
    local owner = J.orElse(F.ashHost(s, e), function()
      return e
    end)
    return J.Math_min(100, J.add(J.add(J.add(treasure.stat(s, "critChance"), F.openingPower(s, owner)), J.orElse(owner.gunFocus, function()
      return 0
    end)), (function()
      if J.test(owner.oniReady) then
        return J.orElse(J.get(J.get((function()
          local obj = F.gearById
          if J.present(obj) then
            return J.method_get(obj, J.get(J.get(s, "equipped"), "head"))
          end
        end)(), "traits"), "focus"), function()
          return 0
        end)
      else
        return 0
      end
    end)()))
  end
  
  function F.attackForAction(s, e)
    local owner = J.orElse(F.ashHost(s, e), function()
      return e
    end)
    local atk = F.bonusDamage(treasure.stat(s, "atk"), F.openingPower(s, owner))
    local empowered = (function()
      if J.test(owner.nextStats) then
        return F.bonusDamage(atk, owner.nextStats)
      else
        return atk
      end
    end)()
    local current = (function()
      if J.test(J.gt(owner.meadActions, 0)) then
        return F.bonusDamage(empowered, treasure.supply("goldenMead").value)
      else
        return empowered
      end
    end)()
    return (function()
      if J.test(J.gt(owner.firebreakTurns, 0)) then
        return F.bonusDamage(current, treasure.book("firebreak").auraValue)
      else
        return current
      end
    end)()
  end
  
  function F.activeDefense(s, e, pierce, scale, book)
    if pierce == nil then
      pierce = 0
    end
    if scale == nil then
      scale = 100
    end
    local loss = (function()
      if J.test(J.orElse(J.get(book, "id") == "thornCage", function()
        return J.gt(e.thornCageTurns, 0)
      end)) then
        return treasure.book("thornCage").auraValue
      else
        return 0
      end
    end)()
    return rules.foeDefense(e, e.def, F.resistance(e, "defDown"), F.effectiveRate(e, "defDown", loss), pierce, scale, config)
  end
  
  function F.weakenedAttack(e, attack, book)
    local down = (function()
      if J.test(J.get(book, "id") == "thornCage") then
        return book.auraValue
      else
        return (function()
          if J.test(J.gt(e.thornCageTurns, 0)) then
            return treasure.book("thornCage").auraValue
          else
            return 0
          end
        end)()
      end
    end)()
    local effective = J.div(J.mul(attack, J.sub(100, F.effectiveRate(e, "atkDown", down))), 100)
    return (function()
      if J.test(rules.isBossFoe(e, config)) then
        return J.Math_round(effective)
      else
        return effective
      end
    end)()
  end
  
  function F.panelAttack(e)
    return J.div(J.Math_round(J.mul(F.weakenedAttack(e, e.atk), 100)), 100)
  end
  
  function F.woundRate(e)
    return J.Math_max(J.orElse(e.fragile, function()
      return 0
    end), (function()
      if J.test(J.gt(e.vulnerableTurns, 0)) then
        return treasure.book("darkStar").vulnerable
      else
        return 0
      end
    end)())
  end
  
  function F.wallBlocks(s, owner, r, index)
    if J.test(J.andThen(not J.test(J.get(r, "reductionTurns")), function()
      return not J.test(J.get(J.get(owner, "wallLayers"), "length"))
    end)) then
      return false
    end
    return J.lt(F.weaponRoll(s, owner, J.add(4591616, index)), J.div(treasure.book("fleshWall").wallBlockChance, 100))
  end
  
  function F.protection(owner, e, amount, r)
    if J.test(not J.test(amount)) then
      return 0
    end
    local frost = J.orElse(J.get(r, "id") == "iceRain", function()
      return J.gt(owner.iceRainTurns, 0)
    end)
    local chill = J.orElse(J.get(r, "id") == "iceLance", function()
      return J.gt(e.iceLanceTurns, 0)
    end)
    if J.test(chill) then
      amount = F.reducedDamage(amount, treasure.book("iceLance").auraValue)
    end
    if J.test(J.orElse(J.get(r, "id") == "rime", function()
      return J.gt(e.rimeTurns, 0)
    end)) then
      amount = F.reducedDamage(amount, treasure.book("rime").auraValue)
    end
    if J.test(frost) then
      amount = F.reducedDamage(amount, treasure.book("iceRain").auraValue)
    end
    if J.test(J.get(r, "counterWard")) then
      amount = F.reducedDamage(amount, r.counterWard)
    end
    if J.test(J.orElse(J.get(r, "id") == "flashCorona", function()
      return J.gt(owner.flashCoronaTurns, 0)
    end)) then
      amount = F.reducedDamage(amount, treasure.book("flashCorona").auraValue)
    end
    return amount
  end
  
  function F.persistentFire(s, e, r, bonus)
    if bonus == nil then
      bonus = 0
    end
    local id = (function()
      if J.test(J.get(r, "groundRate")) then
        return r.id
      else
        return e.groundBook
      end
    end)()
    if J.test(not J.test(id)) then
      return J.null
    end
    local spell = treasure.book(id)
    if J.test(not J.test(J.get(spell, "groundRate"))) then
      return J.null
    end
    local amount = (function()
      if J.test(J.get(r, "groundRate")) then
        return J.Math_max(1, J.Math_round(J.div(J.mul(J.Math_floor(J.div(J.mul(F.attackForAction(s, e), r.groundRate), 100)), J.add(100, bonus)), 100)))
      else
        return e.groundDamage
      end
    end)()
    return {
      element = "fire",
      burn = true,
      ground = id,
      damage = amount
    }
  end
  
  function F.physicalDamage(s, e, attack, seq, reprisalPierce)
    if attack == nil then
      attack = F.attackForAction(s, e)
    end
    if seq == nil then
      seq = J.array({})
    end
    if reprisalPierce == nil then
      reprisalPierce = 0
    end
    local weapon = J.get(J.get(s, "equipped"), "weapon")
    local scale = 1
    local aboveHalf = J.gt(e.hp, J.div(J.coalesce(e.maxHp, function()
      return e.hp
    end), 2))
    local w = F.weaponTraits(s)
    local owner = J.orElse(F.ashHost(s, e), function()
      return e
    end)
    if J.test(J.andThen(weapon == "grudgeSword", function()
      return not J.test(J.get(seq, "length"))
    end)) then
      scale = J.sub(2, J.div(s.hp, vitality.limit(s)))
    end
    local p = F.loadoutPerks(s)
    local stance = F.intent(e)
    local raised = J.method_includes(J.array({
      "guard",
      "charge",
      "lockedCharge"
    }), stance)
    local spareFire = J.andThen(p.emberPierce, function()
      return J.gt(J.get(J.method_filter(J.orElse(s.orbs, function()
        return J.array({})
      end), function(el)
        return el == "fire"
      end), "length"), J.get(J.method_filter(seq, function(el)
        return el == "fire"
      end), "length"))
    end)
    local pierce = J.Math_max(reprisalPierce, (function()
      if J.test(not J.test(J.get(seq, "length"))) then
        return J.orElse(w.open, function()
          return 0
        end)
      else
        return 0
      end
    end)(), (function()
      if J.test(raised) then
        return J.orElse(J.orElse(w.pierce, function()
          return p.stancePierce
        end), function()
          return 0
        end)
      else
        return 0
      end
    end)(), (function()
      if J.test(spareFire) then
        return p.emberPierce
      else
        return 0
      end
    end)(), (function()
      if J.test(J.andThen(not J.test(J.get(seq, "length")), function()
        return (function()
          local obj = J.get(s, "orbs")
          if J.present(obj) then
            return J.method_includes(obj, "lightning")
          end
        end)()
      end)) then
        return J.orElse(p.sparkPierce, function()
          return 0
        end)
      else
        return 0
      end
    end)())
    local defense = F.activeDefense(s, e, pierce)
    local bonus = F.stanceBonus(s, e)
    if J.test(not J.test(J.get(seq, "length"))) then
      bonus = J.add(bonus, J.add(J.add(J.add(J.orElse(w.slash, function()
        return 0
      end), F.cutBonus(s, e)), F.stockPower(s)), (function()
        if J.test(aboveHalf) then
          return J.orElse(w.hunt, function()
            return 0
          end)
        else
          return 0
        end
      end)()))
      if J.test(J.andThen(owner.knightReady, function()
        return w.answer
      end)) then
        bonus = J.add(bonus, (function()
          if J.test(w.window) then
            return J.Math_max(0, J.sub(w.answer, F.stanceBonus(s, e)))
          else
            return w.answer
          end
        end)())
      end
    end
    local opening = J.andThen(not J.test(e.firstSpent), function()
      return not J.test(e.exposed)
    end)
    if J.test(opening) then
      bonus = J.add(bonus, J.orElse(p.openingSlash, function()
        return 0
      end))
    end
    if J.test(J.orElse(J.orElse(opening, function()
      return stance == "charge"
    end), function()
      return stance == "lockedCharge"
    end)) then
      bonus = J.add(bonus, J.orElse(p.volleyPressure, function()
        return 0
      end))
    end
    if J.test(J.le(e.hp, J.div(J.coalesce(e.maxHp, function()
      return e.hp
    end), 2))) then
      bonus = J.add(bonus, J.orElse(p.finisher, function()
        return 0
      end))
    end
    if J.test(J.coalesce(s.forecastInjured, function()
      return J.le(s.hp, J.div(vitality.limit(s), 2))
    end)) then
      bonus = J.add(bonus, J.orElse(p.injuredSlash, function()
        return 0
      end))
    end
    if J.test(e.exposed) then
      bonus = J.add(bonus, J.orElse(p.pursuit, function()
        return 0
      end))
    end
    if J.test(J.andThen(p.hunt, function()
      return aboveHalf
    end)) then
      bonus = J.add(bonus, p.hunt)
    end
    if J.test(J.andThen(p.mixedBlade, function()
      return J.ge(J.get(J.newSet(seq), "size"), 2)
    end)) then
      bonus = J.add(bonus, p.mixedBlade)
    end
    return J.Math_max(1, J.Math_floor(J.mul(J.mul(J.mul(J.sub(attack, defense), config.skills.slash.power), scale), J.add(1, J.div(bonus, 100)))))
  end
  
  function F.splitDamage(total, count)
    return J.Array_from({length = count}, function(_, i)
      return J.sub(J.Math_floor(J.div(J.mul(total, J.add(i, 1)), count)), J.Math_floor(J.div(J.mul(total, i), count)))
    end)
  end
  
  function F.glacierDamage(total, count)
    if J.test(J.le(total, count)) then
      return F.splitDamage(total, count)
    end
    local shares = F.splitDamage(J.sub(total, count), J.add(count, 1))
    local extra = J.method_pop(shares)
    J.set(shares, J.sub(count, 1), J.add(J.get(shares, J.sub(count, 1)), extra))
    return J.method_map(shares, function(value)
      return J.add(value, 1)
    end)
  end
  
  function F.ashHost(s, e)
    return (function()
      if J.test(e.type == "ashMabel") then
        return e
      else
        return (function()
          if J.test(e.ashSpirit) then
            return J.get(J.get(J.get(J.get(s, "floors"), s.floor), "grid"), J.get(J.get(s, "rush"), "site"))
          else
            return J.null
          end
        end)()
      end
    end)()
  end
  
  function F.ashLiving(e, round)
    if round == nil then
      round = J.add(J.orElse(e.rounds, function()
        return 0
      end), 1)
    end
    return J.method_filter(F.spirits, function(id, i)
      return J.andThen(J.ge(round, J.mul(config.depth.summonRound, J.add(i, 1))), function()
        return J.get(J.get(J.get(e, "ashSpirits"), id), "hp") ~= 0
      end)
    end)
  end
  
  function F.ashCounterTurns(e, round)
    if round == nil then
      round = J.add(J.orElse(e.rounds, function()
        return 0
      end), 1)
    end
    if J.test(J.orElse(e.type ~= "ashMabel", function()
      return J.lt(round, 8)
    end)) then
      return 0
    end
    return J.Math_max(0, J.sub(2, J.rem(round, 8)))
  end
  
  function F.ashConcedes(e)
    return J.andThen(J.get(e, "type") == "ashMabel", function()
      return J.method_every(F.spirits, function(id)
        return J.get(J.get(J.get(e, "ashSpirits"), id), "hp") == 0
      end)
    end)
  end
  
  function F.bannerDefense(s, e, raised, book)
    if raised == nil then
      raised = false
    end
    local owner = J.orElse(F.ashHost(s, e), function()
      return e
    end)
    local shield = (function()
      if J.test(J.orElse(J.get(book, "id") == "soulShield", function()
        return J.gt(owner.soulShieldTurns, 0)
      end)) then
        return treasure.book("soulShield").auraValue
      else
        return 0
      end
    end)()
    return J.div(J.mul(treasure.stat(s, "def"), J.add(J.add(J.add(100, J.orElse(owner.nextStats, function()
      return 0
    end)), (function()
      if J.test(J.orElse(raised, function()
        return J.gt(owner.bannerTurns, 0)
      end)) then
        return J.coalesce(treasure.book("banner").bannerDefense, function()
          return rules.royalBanner.defense
        end)
      else
        return 0
      end
    end)()), shield)), 100)
  end
  
  function F.ashResponse(s, e, round, guard, fallen, raised, book, target)
    local d = config.depth
    if J.test(J.lt(round, d.summonRound)) then
      return J.array({})
    end
    return J.method_map(J.method_filter(F.ashLiving(e, round), function(id)
      return J.andThen(id ~= fallen, function()
        return not J.test(J.get(J.get(J.get(e, "ashSpirits"), id), "exposed"))
      end)
    end), function(id)
      local spirit = J.get(e.ashSpirits, id)
      local attack = spirit.atk
      return {
        id = id,
        name = J.get(config.names.characters, id),
        damage = J.Math_floor(J.mul(J.Math_max(0, J.sub(F.weakenedAttack(spirit, attack, (function()
          if J.test(target == spirit) then
            return book
          else
            return J.null
          end
        end)()), F.bannerDefense(s, e, raised, book))), guard))
      }
    end)
  end
  
  function F.bossRotation(e)
    if J.test(e.ashSpirit) then
      return J.null
    end
    local m = J.get(config.monsters, e.type)
    local moves = J.orElse(J.get(m, "bossMoves"), function()
      return (function()
        if J.test(e.guardian) then
          return J.get(m, "guardianMoves")
        else
          return J.null
        end
      end)()
    end)
    if J.test(not J.test((function()
      local obj = moves
      if J.present(obj) then
        return J.method_some(obj, function(v)
          return v.below
        end)
      end
    end)())) then
      return moves
    end
    local hp = J.div(J.mul(100, e.hp), J.orElse(J.orElse(e.maxHp, function()
      return e.hp
    end), function()
      return 1
    end))
    local band = J.Math_min(table.unpack(J.concat(J.method_filter(J.method_map(moves, function(v)
      return J.coalesce(v.below, function()
        return rules.fieldDefaults.movePhaseCeiling
      end)
    end), function(ceiling)
      return J.le(hp, ceiling)
    end))))
    return J.method_filter(moves, function(v)
      return J.coalesce(v.below, function()
        return rules.fieldDefaults.movePhaseCeiling
      end) == band
    end)
  end
  
  function F.mirrorRoom(e)
    return J.andThen(J.andThen(e.guardian, function()
      return e.type == "oldKing"
    end), function()
      return not J.test(e.ashTrial)
    end)
  end
  
  function F.mirrorHealthFloor(e)
    if J.test(e.mirrorsLeft) then
      return e.hp
    end
    if J.test(J.orElse(not J.test(F.mirrorRoom(e)), function()
      return e.mirrorsCleared
    end)) then
      return 0
    end
    local threshold = J.Math_max(1, J.Math_floor(J.div(J.orElse(e.maxHp, function()
      return e.hp
    end), 100)))
    return (function()
      if J.test(J.lt(threshold, e.hp)) then
        return threshold
      else
        return 0
      end
    end)()
  end
  
  function F.physicalHealthFloor(e)
    return J.Math_max(F.mirrorHealthFloor(e), J.orElse(e.orbWard, function()
      return 0
    end))
  end
  
  function F.updateMirrors(e)
    if J.test(J.andThen(J.andThen(J.andThen(J.andThen(F.mirrorRoom(e), function()
      return not J.test(e.mirrorsCleared)
    end), function()
      return not J.test(e.mirrorsLeft)
    end), function()
      return J.gt(e.hp, 0)
    end), function()
      return e.hp == J.Math_max(1, J.Math_floor(J.div(e.maxHp, 100)))
    end)) then
      J.set(e, "mirrorsLeft", 6)
      J.set(e, "exposed", nil)
      J.set(e, "breakWait", 0)
      J.set(e, "ordinaryBreakCooling", nil)
    end
  end
  
  function F.bossMove(e, round)
    if round == nil then
      round = J.add(J.orElse(e.rounds, function()
        return 0
      end), 1)
    end
    if J.test(J.andThen(e.mirrorsLeft, function()
      return not J.test(e.exposed)
    end)) then
      return {
        name = rules.uiMessage(config, "mirrorSword", {
          mirrorsLeft = e.mirrorsLeft
        }),
        stance = "charge",
        power = 1.55,
        strikes = 9,
        attackArt = "zexCaliber"
      }
    end
    local moves = F.bossRotation(e)
    if J.test(J.orElse(J.orElse(not J.test(J.get(moves, "length")), function()
      return e.exposed
    end), function()
      return J.andThen(not J.test(e.firstSpent), function()
        return J.gt(e.first, 0)
      end)
    end)) then
      return J.null
    end
    if J.test(e.type == "ashMabel") then
      local step = J.rem(J.sub(round, 1), 8)
      return (function()
        if J.test(step == 7) then
          return J.null
        else
          return J.get(moves, J.rem(step, J.get(moves, "length")))
        end
      end)()
    end
    local verdict = J.method_find(moves, F.isVerdictMove)
    if J.test(verdict) then
      if J.test(not J.test(e.verdictCooldown)) then
        return verdict
      end
      local other = J.method_filter(moves, function(move)
        return not J.test(F.isVerdictMove(move))
      end)
      if J.test(not J.test(J.get(other, "length"))) then
        return {
          name = verdict.name,
          stance = "waiting",
          power = 0
        }
      end
      return J.get(other, J.rem(J.orElse(e.stanceStep, function()
        return 0
      end), J.get(other, "length")))
    end
    local step = J.orElse(e.stanceStep, function()
      return 0
    end)
    if J.test(J.andThen(J.andThen(J.gt(step, 0), function()
      return J.gt(J.get(moves, "length"), 1)
    end), function()
      return J.method_has(F.introductoryActions, J.get(moves, 0).attackArt)
    end)) then
      return J.get(moves, J.add(1, J.rem(J.sub(step, 1), J.sub(J.get(moves, "length"), 1))))
    end
    local move = J.get(moves, J.rem(step, J.get(moves, "length")))
    if J.test(J.andThen(J.ge(step, J.get(moves, "length")), function()
      return move.repeatHpPercent ~= nil
    end)) then
      return (function()
        local result = {}
        J.copyInto(result, move)
        result.hpPercent = move.repeatHpPercent
        return result
      end)()
    end
    if J.test(J.andThen(J.andThen(move.attackArt == "soulLight", function()
      return e.soulLightUsed
    end), function()
      return J.gt(J.get(moves, "length"), 1)
    end)) then
      return J.get(moves, J.rem(J.add(step, 1), J.get(moves, "length")))
    end
    return move
  end
  
  function F.voltBurstThreshold(e)
    return J.Math_ceil(J.div(J.mul(J.coalesce(e.maxHp, function()
      return e.hp
    end), 2), 5))
  end
  
  function F.intent(e, move)
    if move == nil then
      move = F.bossMove(e)
    end
    local round = J.add(J.orElse(e.rounds, function()
      return 0
    end), 1)
    if J.test(e.ashSpirit) then
      return (function()
        if J.test(e.exposed) then
          return "exposed"
        else
          return "ritual"
        end
      end)()
    end
    if J.test(e.type == "ashMabel") then
      return (function()
        if J.test(F.ashCounterTurns(e, round)) then
          return "finale"
        else
          return (function()
            if J.test(J.get(F.ashLiving(e, round), "length")) then
              return "ritual"
            else
              return J.orElse(J.get(move, "stance"), function()
                return "waiting"
              end)
            end
          end)()
        end
      end)()
    end
    if J.test(e.exposed) then
      return "exposed"
    end
    if J.test(J.andThen(not J.test(e.firstSpent), function()
      return J.gt(e.first, 0)
    end)) then
      return "attack"
    end
    if J.test(move) then
      return move.stance
    end
    local monster = J.get(config.monsters, e.type)
    if J.test(J.andThen(J.get(monster, "tactic") == "voltEye", function()
      return monster.attackArt == "voltBurst"
    end)) then
      return (function()
        if J.test(J.lt(e.hp, F.voltBurstThreshold(e))) then
          return "charge"
        else
          return "attack"
        end
      end)()
    end
    local pattern = J.orElse(J.get(rules.tactics, J.get(monster, "tactic")), function()
      return J.array({"attack"})
    end)
    local stance = J.get(pattern, J.rem(J.orElse(e.stanceStep, function()
      return 0
    end), J.get(pattern, "length")))
    if J.test(J.andThen(J.andThen(J.andThen(e.type == "voltOrb", function()
      return J.get(monster, "attackArt") == "voltBurst"
    end), function()
      return J.ge(e.hp, F.voltBurstThreshold(e))
    end), function()
      return J.method_includes(J.array({
        "charge",
        "lockedCharge"
      }), stance)
    end)) then
      return "attack"
    end
    return stance
  end
  
  function F.damageTaken(e)
    if J.test(e.legacyDream) then
      return 100
    end
    local moves = F.bossRotation(e)
    local move = (function()
      if J.test(J.andThen(e.exposed, function()
        return J.get(moves, "length")
      end)) then
        return J.get(moves, J.rem(J.orElse(e.stanceStep, function()
          return 0
        end), J.get(moves, "length")))
      else
        return F.bossMove(e)
      end
    end)()
    return J.coalesce(J.get(move, "damageTaken"), function()
      return rules.fieldDefaults.moveDamageTaken
    end)
  end
  
  function F.damageScale(stance)
    return (function()
      if J.test(stance == "guard") then
        return 0.5
      else
        return (function()
          if J.test(stance == "exposed") then
            return config.skills["break"].exposure
          else
            return 1
          end
        end)()
      end
    end)()
  end
  
  function F.scaledDamage(damage, multiplier)
    return (function()
      if J.test(J.gt(damage, 0)) then
        return J.Math_max(1, J.Math_floor(J.mul(damage, multiplier)))
      else
        return 0
      end
    end)()
  end
  
  function F.openingLeft(e)
    return (function()
      if J.test(e.firstSpent) then
        return 0
      else
        return J.Math_max(0, J.sub(J.orElse(e.first, function()
          return 0
        end), J.orElse(e.openingDone, function()
          return 0
        end)))
      end
    end)()
  end
  
  function F.openingDamage(s, e, count)
    if J.test(not J.test(count)) then
      return 0
    end
    return J.add(J.mul(J.sub(count, 1), F.openingHit(s, e)), F.openingContact(s, e, s.nextDamageReduction).damage)
  end
  
  function F.landedHit(s, raw, spent)
    if spent == nil then
      spent = J.array({})
    end
    local doll = (function()
      if J.test(J.get(J.get(s, "equipped"), "armor") == "dollShield") then
        return treasure.gear("dollShield").hitReduction
      else
        return 0
      end
    end)()
    local band = (function()
      if J.test(J.get(J.get(s, "equipped"), "head") == "whiteHeadband") then
        return J.orElse(treasure.gear("whiteHeadband").hitReduction, function()
          return 0
        end)
      else
        return 0
      end
    end)()
    local padding = J.add(doll, band)
    local armor = treasure.gear(J.get(J.get(s, "equipped"), "armor"))
    local head = treasure.gear(J.get(J.get(s, "equipped"), "head"))
    local ring = treasure.gear(J.get(J.get(s, "equipped"), "ring"))
    local plate = (function()
      if J.test(J.get(armor, "id") == "dollShield") then
        return 0
      else
        return J.orElse(J.get(armor, "hitReduction"), function()
          return 0
        end)
      end
    end)()
    local ice = (function()
      if J.test(J.get(J.get(head, "combatPerk"), "kind") == "iceStock") then
        return J.Math_min(head.combatPerk.cap, J.get(J.method_filter(s.orbs, function(orb, i)
          return J.andThen(orb == "ice", function()
            return not J.test(J.method_includes(spent, i))
          end)
        end), "length"))
      else
        return 0
      end
    end)()
    local helm = (function()
      if J.test(J.get(head, "id") == "whiteHeadband") then
        return 0
      else
        return J.Math_min(100, J.add(J.orElse(J.get(head, "hitReduction"), function()
          return 0
        end), (function()
          if J.test(ice) then
            return J.mul(ice, head.combatPerk.value)
          else
            return 0
          end
        end)()))
      end
    end)()
    local jewel = J.orElse(J.get(ring, "hitReduction"), function()
      return 0
    end)
    local sword = J.orElse(J.get(treasure.gear(J.get(J.get(s, "equipped"), "weapon")), "hitReduction"), function()
      return 0
    end)
    local damage = (function()
      if J.test(J.orElse(J.orElse(J.orElse(plate, function()
        return helm
      end), function()
        return jewel
      end), function()
        return sword
      end)) then
        return J.Math_floor(J.div(J.mul(J.mul(J.mul(J.mul(J.mul(raw, J.sub(100, padding)), J.sub(100, plate)), J.sub(100, helm)), J.sub(100, jewel)), J.sub(100, sword)), 10000000000))
      else
        return F.reducedDamage(raw, padding)
      end
    end)()
    return {
      damage = J.Math_max(1, damage),
      blocked = J.le(raw, 0)
    }
  end
  
  function F.counterBase(s, e, raised, attack, book)
    if raised == nil then
      raised = false
    end
    if attack == nil then
      attack = e.atk
    end
    attack = F.weakenedAttack(e, attack, book)
    local tier = (function()
      if J.test(rules.encounterClass(config, e) == "mob") then
        return rules.difficulty(config, s.difficulty)
      else
        return J.null
      end
    end)()
    local min = (function()
      if J.test(tier) then
        return J.Math_min(attack, J.Math_max(J.coalesce(tier.mobMinBase, function()
          return 0
        end), J.Math_ceil(J.div(J.mul(attack, tier.mobMinHit), 100))))
      else
        return 0
      end
    end)()
    return J.Math_max(min, J.sub(attack, F.bannerDefense(s, e, raised, book)))
  end
  
  function F.openingContact(s, e, reduction)
    local attack = (function()
      if J.test(F.owlDuel(e)) then
        return J.Math_ceil(J.mul(e.atk, J.div(config.actionFactors.owl.opening, 100)))
      else
        return e.atk
      end
    end)()
    return F.landedHit(s, F.reducedDamage(F.counterBase(s, e, false, attack), reduction))
  end
  
  function F.mirandaAxeDamage(s, e, power, raised, noCrit, book)
    if raised == nil then
      raised = false
    end
    if noCrit == nil then
      noCrit = false
    end
    local axe = config.monsters.miranda.axe
    local base = J.Math_max(0, J.Math_floor(J.mul(J.sub(F.weakenedAttack(e, e.atk, book), J.div(J.mul(F.bannerDefense(s, e, raised, book), J.sub(100, axe.axePierce)), 100)), power)))
    local rate = (function()
      if J.test(J.le(J.mul(e.hp, 2), J.coalesce(e.maxHp, function()
        return e.hp
      end))) then
        return axe.axeCritLow
      else
        return axe.axeCrit
      end
    end)()
    local critical = J.andThen(J.andThen(J.andThen(not J.test(noCrit), function()
      return J.gt(base, 0)
    end), function()
      return J.lt(J.orElse(e.axeCritStreak, function()
        return 0
      end), axe.axeCritLimit)
    end), function()
      return F.criticalAt(s, J.orElse(e.axeRoll, function()
        return 0
      end), rate)
    end)
    return {
      damage = (function()
        if J.test(critical) then
          return J.Math_round(J.div(J.mul(base, config.actionFactors.miranda.crit), 100))
        else
          return base
        end
      end)(),
      critical = critical
    }
  end
  
  function F.openingHit(s, e)
    return F.openingContact(s, e).damage
  end
  
  function F.needsEncore(e, hp)
    return J.andThen(J.andThen(F.owlDuel(e), function()
      return not J.test(e.owlRenewed)
    end), function()
      return J.le(hp, J.div(J.coalesce(e.maxHp, function()
        return e.hp
      end), 2))
    end)
  end
  
  function F.startEncore(e)
    J.set(e, "owlRenewed", true)
    J.set(e, "hp", e.maxHp)
    J.set(e, "first", 20)
    J.set(e, "firstSpent", false)
    J.set(e, "openingDone", 0)
    J.set(e, "exposed", nil)
    J.set(e, "wineTurn", nil)
    J.set(e, "stanceStep", 0)
  end
  
  function F.counterStrike(s, e, incoming, playerHp, hpAfterAttack, bonus, minimumHp)
    if hpAfterAttack == nil then
      hpAfterAttack = e.hp
    end
    if bonus == nil then
      bonus = s.nextAttackBonus
    end
    if minimumHp == nil then
      minimumHp = 0
    end
    if J.test(J.orElse(J.le(incoming, 0), function()
      return J.le(playerHp, 0)
    end)) then
      return J.null
    end
    if J.test(J.get(J.get(s, "equipped"), "weapon") ~= "bellThorn") then
      return J.null
    end
    local target = (function()
      local result = {}
      J.copyInto(result, e)
      result.hp = hpAfterAttack
      result.maxHp = J.coalesce(e.maxHp, function()
        return e.hp
      end)
      return result
    end)()
    do
      local _ = F.updateMirrors(target)
    end
    local critical = F.criticalAt(s, J.add(J.add(J.orElse(e.riposteSerial, function()
      return 0
    end), 37), J.orElse(s.critSerial, function()
      return 0
    end)), F.effectiveRate(target, "critical", treasure.stat(s, "critChance")))
    local base = F.bonusDamage(J.Math_max(1, J.Math_floor(J.mul(F.physicalDamage(s, e, treasure.stat(s, "atk")), F.weaponRate("bellThorn")))), bonus)
    local damage = J.Math_min(J.mul(incoming, 2), F.protectedDamage(target, "physical", (function()
      if J.test(critical) then
        return J.Math_round(J.mul(base, F.criticalScale(s)))
      else
        return base
      end
    end)()), J.sub(hpAfterAttack, J.Math_max(minimumHp, F.physicalHealthFloor(target))))
    if J.test(J.le(damage, 0)) then
      return J.null
    end
    return {
      damage = damage,
      critical = critical,
      stun = false
    }
  end
  
  function F.landCounter(e, strike)
    if J.test(not J.test(strike)) then
      return nil
    end
    J.set(e, "riposteSerial", J.add(J.orElse(e.riposteSerial, function()
      return 0
    end), J.orElse(strike.count, function()
      return 1
    end)))
    J.set(e, "hp", J.Math_max(F.physicalHealthFloor(e), J.sub(e.hp, strike.damage)))
    if J.test(J.andThen(strike.stun, function()
      return e.hp
    end)) then
      J.set(e, "exposed", true)
      J.set(e, "firstSpent", true)
    end
  end
  
  function F.counterSequence(s, e, hits, playerHp, enemyHp, rescue, attackBonus, corona, detonate, protectedSong, minimumHp, reflections, allowStrike)
    if corona == nil then
      corona = false
    end
    if detonate == nil then
      detonate = false
    end
    if protectedSong == nil then
      protectedSong = false
    end
    if minimumHp == nil then
      minimumHp = 0
    end
    if reflections == nil then
      reflections = J.null
    end
    if allowStrike == nil then
      allowStrike = true
    end
    local foe = (function()
      local result = {}
      J.copyInto(result, e)
      result.hp = enemyHp
      result.maxHp = J.coalesce(e.maxHp, function()
        return e.hp
      end)
      return result
    end)()
    local landed = J.array({})
    local reactions = J.array({})
    local arcs = J.array({})
    local phaseFloor = J.Math_max(minimumHp, F.mirrorHealthFloor(e))
    local rescued = false
    for _, _t173 in J.iter(hits) do
      local amount = _t173
      local before = playerHp
      local index = J.get(landed, "length")
      playerHp = J.Math_max(0, J.sub(playerHp, amount))
      do
        local _ = J.method_push(landed, amount)
      end
      if J.test(J.andThen(rescue, function()
        return J.orElse(rescued, function()
          return playerHp == 0
        end)
      end)) then
        rescued = true
        playerHp = J.Math_max(rescue, playerHp)
      end
      if J.test(J.orElse(J.andThen(corona, function()
        return J.lt(playerHp, before)
      end), function()
        return J.get(reflections, index)
      end)) then
        local damage = J.Math_min(J.add((function()
          if J.test(corona) then
            return J.Math_max(0, J.sub(before, playerHp))
          else
            return 0
          end
        end)(), J.orElse(J.get(reflections, index), function()
          return 0
        end)), J.Math_max(0, J.sub(foe.hp, phaseFloor)))
        if J.test(damage) then
          do
            local _ = J.method_push(arcs, {index = index, damage = damage})
          end
          J.set(foe, "hp", J.sub(foe.hp, damage))
          J.set(foe, "orbWard", J.Math_max(0, J.sub(J.orElse(foe.orbWard, function()
            return 0
          end), damage)))
        end
      end
      if J.test(F.needsEncore(foe, foe.hp)) or J.test(J.orElse(J.orElse(J.andThen(not J.test(playerHp), function()
        return not J.test(protectedSong)
      end), function()
        return not J.test(foe.hp)
      end), function()
        return detonate
      end)) then
        break
      end
      if not J.test(J.orElse(not J.test(allowStrike), function()
        return J.get(reactions, "length")
      end)) then
        local response = F.counterStrike(s, foe, amount, playerHp, foe.hp, attackBonus, minimumHp)
        if not J.test(not J.test(response)) then
          attackBonus = 0
          do
            local _ = F.landCounter(foe, response)
          end
          do
            local _ = J.method_push(reactions, (function()
              local result = {}
              J.copyInto(result, response)
              result.index = J.sub(J.get(landed, "length"), 1)
              return result
            end)())
          end
          if J.test(J.orElse(J.orElse(response.stun, function()
            return not J.test(foe.hp)
          end), function()
            return F.needsEncore(foe, foe.hp)
          end)) then
            break
          end
        end
      end
    end
    local strike = (function()
      if J.test(J.get(reactions, "length")) then
        return {
          damage = J.method_reduce(reactions, function(n, r)
            return J.add(n, r.damage)
          end, 0),
          stun = J.method_some(reactions, function(r)
            return r.stun
          end),
          count = J.get(reactions, "length"),
          reactions = reactions
        }
      else
        return J.null
      end
    end)()
    return {
      playerHp = playerHp,
      landed = landed,
      strike = strike,
      arcs = arcs,
      enemyHp = foe.hp,
      ward = J.orElse(foe.orbWard, function()
        return 0
      end)
    }
  end
  
  function F.summonCounters(s, host, primary, summoned, spellHits, playerHp, enemyHp, ward, rescue, attackBonus, corona, protectedSong, reflections, allowStrike)
    if reflections == nil then
      reflections = J.null
    end
    if allowStrike == nil then
      allowStrike = true
    end
    local landed = J.array({})
    local arcs = J.array({})
    local reactions = J.array({})
    for _, _t169 in J.iter(summoned) do
      local beat = _t169
      do
        local index = J.get(landed, "length")
        local actor = J.get(J.get(host, "ashSpirits"), beat.id)
        do
          local _ = J.method_push(landed, beat.damage)
        end
        if J.test(actor) then
          local splash = J.method_reduce(spellHits, function(n, h)
            return J.add(n, J.orElse(J.get((function()
              local obj = J.get(h, "soulOthers")
              if J.present(obj) then
                return J.method_find(obj, function(v)
                  return v.id == beat.id
                end)
              end
            end)(), "damage"), function()
              return 0
            end))
          end, 0)
          local bodyHp = (function()
            if J.test(actor == primary) then
              return enemyHp
            else
              return J.Math_max(0, J.sub(actor.hp, splash))
            end
          end)()
          local bodyWard = (function()
            if J.test(actor == primary) then
              return ward
            else
              return J.Math_max(0, J.sub(J.orElse(actor.orbWard, function()
                return 0
              end), splash))
            end
          end)()
          local part = F.counterSequence(s, (function()
            local result = {}
            J.copyInto(result, actor)
            result.orbWard = bodyWard
            return result
          end)(), J.array({
            beat.damage
          }), playerHp, bodyHp, rescue, attackBonus, corona, false, protectedSong, 0, (function()
            if J.test(reflections) then
              return J.array({
                J.get(reflections, index)
              })
            else
              return J.null
            end
          end)(), allowStrike)
          playerHp = part.playerHp
          if J.test(J.orElse(J.get(part.arcs, "length"), function()
            return part.strike
          end)) then
            J.set(beat, "reactionHp", part.enemyHp)
            J.set(beat, "reactionWard", part.ward)
            J.set(beat, "reactionDamage", J.sub(bodyHp, part.enemyHp))
            if J.test(actor == primary) then
              enemyHp = part.enemyHp
              ward = part.ward
            end
            for _, _t171 in J.iter(part.arcs) do
              local arc = _t171
              do
                local _ = J.method_push(arcs, (function()
                  local result = {}
                  J.copyInto(result, arc)
                  result.index = index
                  result.targetId = beat.id
                  return result
                end)())
              end
            end
            if J.test(part.strike) then
              do
                local reaction = (function()
                  local result = {}
                  J.copyInto(result, J.get(part.strike.reactions, 0))
                  result.index = index
                  result.targetId = beat.id
                  return result
                end)()
                do
                  local _ = J.method_push(reactions, reaction)
                end
                attackBonus = 0
              end
            end
          end
        else
          playerHp = J.Math_max(rescue, J.sub(playerHp, beat.damage), 0)
        end
        if J.test(J.andThen(J.le(playerHp, 0), function()
          return not J.test(protectedSong)
        end)) then
          break
        end
      end
    end
    local strike = (function()
      if J.test(J.get(reactions, "length")) then
        return {
          damage = J.method_reduce(reactions, function(n, r)
            return J.add(n, r.damage)
          end, 0),
          stun = J.method_some(reactions, function(r)
            return r.stun
          end),
          count = J.get(reactions, "length"),
          reactions = reactions
        }
      else
        return J.null
      end
    end)()
    return {
      playerHp = playerHp,
      landed = landed,
      strike = strike,
      arcs = arcs,
      enemyHp = enemyHp,
      ward = ward
    }
  end
  
  function F.prisonBeat(s, e)
    if J.test(J.orElse(J.orElse(J.orElse(not J.test(F.owlDuel(e)), function()
      return not J.test(e.hp)
    end), function()
      return not J.test(F.openingLeft(e))
    end), function()
      return J.andThen(J.le(s.hp, 0), function()
        return not J.test(e.requiemTurns)
      end)
    end)) then
      return J.null
    end
    if not J.present(e.maxHp) then
      J.set(e, "maxHp", e.hp)
    end
    local number = J.add(J.orElse(e.openingDone, function()
      return 0
    end), 1)
    local art = F.owlArt(J.sub(number, 1))
    local contact = F.openingContact(s, e, s.nextDamageReduction)
    local ward = F.wallBlocks(s, e, J.null, J.add(256, number))
    local hit = (function()
      if J.test(ward) then
        return 0
      else
        return contact.damage
      end
    end)()
    local blocked = J.orElse(ward, function()
      return contact.blocked
    end)
    J.set(s, "nextDamageReduction", nil)
    local name = J.get(F.bossRotation(e), J.rem(J.sub(number, 1), J.get(F.bossRotation(e), "length"))).name
    J.set(s, "hp", J.Math_max(0, J.sub(s.hp, hit)))
    J.set(e, "openingDone", number)
    if J.test(number == e.first) then
      J.set(e, "firstSpent", true)
    end
    local strike = F.counterStrike(s, e, hit, s.hp)
    if J.test(strike) then
      J.set(s, "nextAttackBonus", nil)
    end
    do
      local _ = F.landCounter(e, strike)
    end
    local renewed = F.needsEncore(e, e.hp)
    if J.test(renewed) then
      local _ = F.startEncore(e)
    end
    return {
      number = number,
      art = art,
      name = name,
      hit = hit,
      blocked = blocked,
      strike = strike,
      renewed = renewed,
      victory = e.hp == 0,
      defeated = J.andThen(s.hp == 0, function()
        return not J.test(e.requiemTurns)
      end)
    }
  end
  
  function F.slashForecast(s, e)
    local accountHealth, stance, hit, counter, legacyFirst, owner, trackHealth, dummy, target, cycle, turns, counters, loss, first, defeated
    
    function accountHealth(cost, fell)
      if J.test(not J.test(trackHealth)) then
        loss = J.add(loss, cost)
        return nil
      end
      if J.test(not J.test(fell)) then
        loss = J.sub(s.hp, dummy.hp)
        return nil
      end
      defeated = true
      loss = J.Math_max(s.hp, J.add(loss, cost))
      J.set(dummy, "hp", 1000000000000)
      trackHealth = false
    end
    
    stance = F.intent(e)
    hit = J.coalesce(F.preview(s, e, "slash").total, function()
      return F.scaledDamage(F.physicalDamage(s, e), F.damageScale(stance))
    end)
    counter = F.landedHit(s, J.Math_floor(F.counterBase(s, e))).damage
    legacyFirst = (function()
      if J.test(J.andThen(J.andThen(J.andThen(not J.test(F.owlDuel(e)), function()
        return J.gt(e.hp, 0)
      end), function()
        return not J.test(e.firstSpent)
      end), function()
        return stance ~= "exposed"
      end)) then
        return F.openingDamage(s, e, F.openingLeft(e))
      else
        return 0
      end
    end)()
    if J.test(J.gt(e.orbWard, 0)) then
      return {
        hit = hit,
        counter = counter,
        first = legacyFirst,
        requiresBreak = not J.test(not J.test(e.mirrorsLeft)),
        requiresOrbs = true,
        loss = math.huge,
        lethal = false
      }
    end
    owner = J.orElse(F.ashHost(s, e), function()
      return e
    end)
    trackHealth = J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(not J.test(not J.test(J.get((function()
      local obj = F.gearById
      if J.present(obj) then
        return J.method_get(obj, J.get(J.get(s, "equipped"), "weapon"))
      end
    end)(), "traits"))), function()
      return not J.test(not J.test(owner.spellTimers))
    end), function()
      return not J.test(not J.test(e.spellTimers))
    end), function()
      return not J.test(not J.test(owner.doubleUses))
    end), function()
      return not J.test(not J.test(owner.wallLayers))
    end), function()
      return not J.test(not J.test(e.groundBook))
    end), function()
      return J.get(J.get(s, "equipped"), "weapon") == "moonGreatsword"
    end), function()
      return not J.test(not J.test(owner.bloodBlade))
    end), function()
      return J.gt(owner.bannerTurns, 0)
    end), function()
      return J.gt(owner.requiemTurns, 0)
    end)
    dummy = (function()
      local result = {}
      J.copyInto(result, s)
      result.hp = (function()
        if J.test(trackHealth) then
          return s.hp
        else
          return 1000000000000
        end
      end)()
      result.forecastInjured = J.le(s.hp, J.div(vitality.limit(s), 2))
      result.orbs = J.concat(J.orElse(s.orbs, function()
        return J.array({})
      end))
      result.learned = J.array({})
      return result
    end)()
    target = (function()
      if J.test(e.ashSpirits) then
        return J.structuredClone(e)
      else
        return (function()
          local result = {}
          J.copyInto(result, e)
          return result
        end)()
      end
    end)()
    cycle = J.newMap()
    if J.test(J.andThen(e.ashSpirit, function()
      return s.rush
    end)) then
      local floor = J.get(s.floors, s.floor)
      local boss = J.structuredClone(J.get(floor.grid, s.rush.site))
      J.set(dummy, "floors", J.method_slice(s.floors))
      J.set(dummy.floors, s.floor, (function()
        local result = {}
        J.copyInto(result, floor)
        result.grid = J.method_slice(floor.grid)
        return result
      end)())
      J.set(J.get(dummy.floors, s.floor).grid, s.rush.site, boss)
      J.set(boss.ashSpirits, e.type, target)
    end
    turns = 0
    counters = 0
    loss = 0
    first = legacyFirst
    defeated = false
    while J.test(J.gt(target.hp, 0)) do
      J.set(dummy, "forecastInjured", J.le(J.sub(s.hp, loss), J.div(vitality.limit(s), 2)))
      if J.test(target.mirrorsLeft) then
        return {
          hit = hit,
          turns = turns,
          counters = counters,
          counter = counter,
          first = first,
          loss = J.Math_max(0, loss),
          requiresBreak = true,
          lethal = J.orElse(defeated, function()
            return J.andThen(not J.test(trackHealth), function()
              return J.ge(loss, s.hp)
            end)
          end)
        }
      end
      if J.test(J.andThen(F.owlDuel(target), function()
        return F.openingLeft(target)
      end)) then
        do
          local second = target.owlRenewed
          local beat = F.prisonBeat(dummy, target)
          if J.test(not J.test(beat)) then
            break
          end
          do
            local _ = accountHealth(beat.hit, beat.defeated)
          end
          if J.test(J.andThen(second == e.owlRenewed, function()
            return F.openingLeft(e)
          end)) then
            first = J.add(first, beat.hit)
          end
        end
      else
        if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(trackHealth), function()
          return not J.test(target.oniReady)
        end), function()
          return not J.test(target.gunFocus)
        end), function()
          return not J.test(F.openingPower(dummy, target))
        end), function()
          return not J.test(dummy.wheelEcho)
        end), function()
          return not J.test(dummy.darkEcho)
        end), function()
          return not J.test(dummy.nextAttackBonus)
        end), function()
          return not J.test(dummy.nextDamageReduction)
        end), function()
          return target.soulShieldGuard == nil
        end), function()
          return not J.test(target.wallTurns)
        end), function()
          return not J.test(target.burnTurns)
        end), function()
          return not J.test(target.playerBleed)
        end), function()
          return not J.test(target.slashSealTurns)
        end), function()
          return not J.test(target.shredTurns)
        end), function()
          return not J.test(target.regenTurns)
        end), function()
          return not J.test(target.paralyzeTurns)
        end), function()
          return not J.test(target.orbTurns)
        end), function()
          return not J.test(target.bannerTurns)
        end), function()
          return not J.test(J.gt(target.meadActions, 0))
        end), function()
          return target.type ~= "ashMabel"
        end), function()
          return target.firstSpent
        end), function()
          return not J.test(target.exposed)
        end), function()
          return not J.test(target.wineTurn)
        end)) then
          local monster = J.get(config.monsters, target.type)
          local rotation = F.bossRotation(target)
          local intro = J.andThen(J.gt(J.get(rotation, "length"), 1), function()
            return J.method_has(F.introductoryActions, J.get(rotation, 0).attackArt)
          end)
          local period = (function()
            if J.test(rotation) then
              return J.Math_max(1, J.sub(J.get(J.method_filter(rotation, function(move)
                return not J.test(F.isVerdictMove(move))
              end), "length"), J.Number(intro)))
            else
              return J.orElse(J.get(J.get(J.get(rules, "tactics"), J.get(monster, "tactic")), "length"), function()
                return 1
              end)
            end
          end)()
          local key = J.method_join(J.array({
            J.andThen(intro, function()
              return not J.test(J.orElse(target.stanceStep, function()
                return 0
              end))
            end),
            J.gt(target.hp, J.div(J.coalesce(target.maxHp, function()
              return target.hp
            end), 2)),
            not J.test(not J.test(dummy.forecastInjured)),
            J.orElse(target.soulRoll, function()
              return 0
            end),
            J.orElse(target.axeRoll, function()
              return 0
            end),
            J.orElse(target.axeCritStreak, function()
              return 0
            end),
            J.orElse(target.verdictCooldown, function()
              return 0
            end),
            J.orElse(target.slowTurns, function()
              return 0
            end),
            not J.test(not J.test(target.soulLightUsed)),
            not J.test(not J.test(target.dreamWeakened)),
            J.orElse(J.get(J.get(rotation, 0), "below"), function()
              return 100
            end),
            J.rem(J.orElse(target.slashSerial, function()
              return 0
            end), 3),
            J.rem(J.orElse(target.stanceStep, function()
              return 0
            end), period),
            not J.test(not J.test(target.owlRenewed)),
            J.rem(J.orElse(target.riposteSerial, function()
              return 0
            end), 400),
            J.orElse(target.fragile, function()
              return 0
            end),
            (function()
              if J.test(J.orElse(J.orElse(J.orElse(J.gt(treasure.stat(dummy, "critChance"), 0), function()
                return F.loadoutPerks(dummy).criticalPursuit
              end), function()
                return F.loadoutPerks(dummy).repeatSlash
              end), function()
                return F.loadoutPerks(dummy).orbPursuit
              end)) then
                return J.orElse(dummy.critSerial, function()
                  return 0
                end)
              else
                return 0
              end
            end)()
          }), "/")
          local prior = J.method_get(cycle, key)
          if J.test(prior) then
            local thresholds = J.method_filter(J.method_map(J.method_filter(J.orElse(J.get(monster, "bossMoves"), function()
              return J.array({})
            end), function(v)
              return v.below
            end), function(v)
              return J.add(J.Math_floor(J.div(J.mul(target.maxHp, v.below), 100)), 1)
            end), function(n)
              return J.le(n, target.hp)
            end)
            if J.test(J.andThen(J.andThen(J.get(monster, "attackArt") == "voltBurst", function()
              return J.orElse(target.type == "voltOrb", function()
                return monster.tactic == "voltEye"
              end)
            end), function()
              return J.ge(target.hp, F.voltBurstThreshold(target))
            end)) then
              local _ = J.method_push(thresholds, F.voltBurstThreshold(target))
            end
            local perks = F.loadoutPerks(dummy)
            local finishThreshold = (function()
              if J.test(J.andThen(J.orElse(perks.finisher, function()
                return perks.hunt
              end), function()
                return J.gt(target.hp, J.div(J.coalesce(target.maxHp, function()
                  return target.hp
                end), 2))
              end)) then
                return J.add(J.Math_floor(J.div(J.coalesce(target.maxHp, function()
                  return target.hp
                end), 2)), 1)
              else
                return 1
              end
            end)()
            local boundary = J.Math_max(table.unpack(J.concat(J.array({finishThreshold}), J.array({
              J.add(F.mirrorHealthFloor(target), 1)
            }), thresholds, J.array({
              (function()
                if J.test(J.andThen(F.owlDuel(target), function()
                  return not J.test(target.owlRenewed)
                end)) then
                  return J.add(J.Math_floor(J.div(J.coalesce(target.maxHp, function()
                    return target.hp
                  end), 2)), 1)
                else
                  return 1
                end
              end)()
            }))))
            local delta = J.sub(prior.hp, target.hp)
            local cycleLoss = J.sub(loss, prior.loss)
            local repeat_ = (function()
              if J.test(J.gt(delta, 0)) then
                return J.Math_floor(J.div(J.sub(target.hp, boundary), delta))
              else
                return 0
              end
            end)()
            if J.test(J.andThen(J.andThen(not J.test(dummy.forecastInjured), function()
              return J.gt(cycleLoss, 0)
            end), function()
              return F.loadoutPerks(dummy).injuredSlash
            end)) then
              repeat_ = J.Math_min(repeat_, J.Math_max(0, J.sub(J.Math_ceil(J.div(J.sub(J.sub(s.hp, loss), J.div(vitality.limit(s), 2)), cycleLoss)), 1)))
            end
            if J.test(J.gt(repeat_, 0)) then
              J.set(target, "hp", J.sub(target.hp, J.mul(repeat_, J.sub(prior.hp, target.hp))))
              turns = J.add(turns, J.mul(repeat_, J.sub(turns, prior.turns)))
              counters = J.add(counters, J.mul(repeat_, J.sub(counters, prior.counters)))
              loss = J.add(loss, J.mul(repeat_, J.sub(loss, prior.loss)))
              do
                local _ = J.method_clear(cycle)
              end
            end
          else
            do
              local _ = J.method_set(cycle, key, {
                hp = target.hp,
                turns = turns,
                counters = counters,
                loss = loss
              })
            end
          end
        end
        local step = F.turn(dummy, target, (function()
          if J.test(J.gt(target.slashSealTurns, 0)) then
            return "defend"
          else
            return "slash"
          end
        end)(), J.array({}))
        turns = J.add(turns, 1)
        if J.test(step.error) then
          return {
            hit = hit,
            turns = turns,
            counters = counters,
            counter = counter,
            first = first,
            loss = math.huge,
            lethal = true
          }
        end
        if J.test(J.andThen(step.responds, function()
          return not J.test(step.support)
        end)) then
          counters = J.add(counters, 1)
        end
        do
          local _ = accountHealth(J.sub(step.loss, J.orElse(step.healing, function()
            return 0
          end)), step.defeated)
        end
        if J.test(step.battleEnds) or J.test(J.andThen(step.collapse, function()
          return J.orElse(step.defeated, function()
            return J.andThen(not J.test(trackHealth), function()
              return J.ge(loss, s.hp)
            end)
          end)
        end)) then
          break
        end
      end
    end
    return {
      hit = hit,
      turns = turns,
      counters = counters,
      counter = counter,
      first = first,
      loss = J.Math_max(0, loss),
      lethal = J.orElse(defeated, function()
        return J.andThen(not J.test(trackHealth), function()
          return J.ge(loss, s.hp)
        end)
      end)
    }
  end
  
  function F.rangedWeapon(s)
    local item = treasure.gear(J.get(J.get(s, "equipped"), "weapon"))
    return (function()
      if J.test(J.get(item, "attackType") == "ranged") then
        return item
      else
        return J.null
      end
    end)()
  end
  
  function F.breakGun(s)
    local gun = treasure.gear(J.get(J.get(s, "equipped"), "armor"))
    return (function()
      if J.test(J.get(gun, "gunPower")) then
        return gun
      else
        return J.null
      end
    end)()
  end
  
  function F.criticalScale(s)
    return J.add(1, J.div(treasure.stat(s, "critDamage"), 100))
  end
  
  function F.criticalAt(s, serial, chance)
    if chance == nil then
      chance = treasure.stat(s, "critChance")
    end
    if J.test(J.orElse(J.le(chance, 0), function()
      return J.ge(chance, 100)
    end)) then
      return J.ge(chance, 100)
    end
    local seed = J.ushr(J.coalesce(s.seed, function()
      return 0
    end), 0)
    if J.test(seed ~= F.ticketSeed) then
      F.ticketSeed = seed
      local x = J.ushr(J.bxor(seed, 1597463007), 0)
      F.critTickets = J.Array_from({length = 100}, function(_, i)
        return i
      end)
      do
        local i = 99
        while J.test(J.gt(i, 0)) do
          x = J.ushr(J.add(J.Math_imul(x, 1664525), 1013904223), 0)
          do
            local j = J.Math_floor(J.mul(J.div(x, 4294967296), J.add(i, 1)))
            local _t119 = J.array({
              J.get(F.critTickets, j),
              J.get(F.critTickets, i)
            })
            J.set(F.critTickets, i, J.get(_t119, 0))
            J.set(F.critTickets, j, J.get(_t119, 1))
          end
          i = J.sub(i, 1)
        end
      end
      local i = 0
      while J.test(J.lt(i, J.get(F.critTickets, "length"))) do
        x = J.ushr(J.add(J.Math_imul(x, 1664525), 1013904223), 0)
        J.set(F.critTickets, i, J.add(J.get(F.critTickets, i), J.div(x, 4294967296)))
        i = J.add(i, 1)
      end
    end
    return J.lt(J.get(F.critTickets, J.rem(serial, 100)), chance)
  end
  
  function F.advanceCritical(s)
    J.set(s, "critSerial", J.rem(J.add(J.orElse(s.critSerial, function()
      return 0
    end), 1), 100))
  end
  
  function F.shotRoll(s, e, salt)
    local x = J.bxor(J.bxor(J.orElse(s.seed, function()
      return 0
    end), J.Math_imul(J.add(J.orElse(s.floor, function()
      return 0
    end), 1), 73244475)), J.Math_imul(J.add(J.coalesce(J.coalesce(J.get(J.get(s, "activeBattle"), "p"), function()
      return s.pos
    end), function()
      return 0
    end), 1), 295559667))
    x = J.bxor(x, J.bxor(J.Math_imul(J.add(J.orElse(e.shotsFired, function()
      return 0
    end), 1), 668265261), salt))
    x = J.Math_imul(J.bxor(x, J.ushr(x, 16)), 2246822507)
    x = J.Math_imul(J.bxor(x, J.ushr(x, 13)), 3266489909)
    return J.div(J.ushr(J.bxor(x, J.ushr(x, 16)), 0), 4294967296)
  end
  
  function F.settleAttackContacts(s, e, hits, hasOrbs, floor, soulArrowContacts)
    if soulArrowContacts == nil then
      soulArrowContacts = 0
    end
    local hp = e.hp
    local ward = J.orElse(e.orbWard, function()
      return 0
    end)
    local holy = (function()
      if J.test(J.andThen(s.wheelEcho, function()
        return not J.test(s.wheelEcho.lock)
      end)) then
        return F.protectedDamage(e, "magic", F.protectedDamage(e, "light", s.wheelEcho.damage))
      else
        return 0
      end
    end)()
    local dark = (function()
      if J.test(J.andThen(s.darkEcho, function()
        return not J.test(s.darkEcho.lock)
      end)) then
        return F.protectedDamage(e, "magic", F.protectedDamage(e, "dark", s.darkEcho.damage))
      else
        return 0
      end
    end)()
    local limited = not J.test(not J.test(J.orElse(floor, function()
      return ward
    end)))
    local available = J.add(holy, dark)
    local echoKill = false
    for _, _t161 in J.iter(J.method_entries(hits)) do
      local _t162 = _t161
      local i = J.get(_t162, 0)
      local hit = J.get(_t162, 1)
      if J.test(hit.burn) then
        if J.test(hit.ground) then
          J.set(hit, "damage", F.protectedDamage(e, "fire", hit.damage))
        end
        J.set(hit, "damage", F.protectedDamage(e, (function()
          if J.test(hit.ground) then
            return "magic"
          else
            return (function()
              if J.test(hit.bleed) then
                return "bleed"
              else
                return (function()
                  if J.test(hit.poison) then
                    return "poison"
                  else
                    return "burn"
                  end
                end)()
              end
            end)()
          end
        end)(), hit.damage))
        J.set(hit, "damage", J.Math_max(0, J.Math_min(hit.damage, J.sub(hp, J.Math_max(ward, floor)))))
        hp = J.sub(hp, hit.damage)
      else
        do
          local orbHit = J.andThen(hasOrbs, function()
            return hit.element ~= "physical"
          end)
          if J.test(J.orElse(limited, function()
            return echoKill
          end)) then
            J.set(hit, "damage", J.Math_max(0, J.Math_min(hit.damage, J.sub(hp, (function()
              if J.test(orbHit) then
                return floor
              else
                return J.Math_max(ward, floor)
              end
            end)()))))
          end
          hp = J.sub(hp, hit.damage)
          if J.test(orbHit) then
            ward = J.Math_max(0, J.sub(ward, hit.damage))
            if J.test(J.andThen(ward, function()
              return J.ge(i, J.sub(J.get(hits, "length"), soulArrowContacts))
            end)) then
              J.set(hit, "extraWardDamage", J.Math_min(ward, J.mul(hit.damage, J.sub(rules.soulArrowWardRate, 1))))
              ward = J.sub(ward, hit.extraWardDamage)
            end
          end
          if not J.test(J.orElse(J.orElse(not J.test(available), function()
            return not J.test(hit.damage)
          end), function()
            return J.le(hp, floor)
          end)) then
            J.set(hit, "echoDamage", J.Math_min(available, J.sub(hp, floor)))
            if J.test(J.gt(hit.echoDamage, holy)) then
              J.set(hit, "darkEchoDamage", J.sub(hit.echoDamage, holy))
            end
            hp = J.sub(hp, hit.echoDamage)
            ward = J.Math_max(0, J.sub(ward, hit.echoDamage))
            J.set(hit, "damage", J.add(hit.damage, hit.echoDamage))
            available = 0
            echoKill = hp == 0
          end
        end
      end
    end
    return ward
  end
  
  function F.advanceEchoes(s, a, endsRound)
    if J.test(J.orElse(a.battleEnds, function()
      return a.lethal
    end)) then
      J.set(s, "wheelEcho", nil)
      J.set(s, "darkEcho", nil)
      return nil
    end
    if J.test(J.andThen(a.wheelCharge, function()
      return a.recipe == "awakening"
    end)) then
      J.set(s, "wheelEcho", {
        damage = a.wheelCharge,
        turns = a.wheelTurns
      })
    elseif J.test(J.andThen(J.andThen(s.wheelEcho, function()
      return J.method_some(a.hits, function(h)
        return J.gt(h.echoDamage, J.orElse(h.darkEchoDamage, function()
          return 0
        end))
      end)
    end), function()
      return (function()
        J.set(s.wheelEcho, "turns", J.sub(s.wheelEcho.turns, 1))
        return s.wheelEcho.turns
      end)() == 0
    end)) then
      J.set(s, "wheelEcho", nil)
    end
    if J.test(J.andThen(J.andThen(s.darkEcho, function()
      return endsRound
    end), function()
      return (function()
        J.set(s.darkEcho, "turns", J.sub(s.darkEcho.turns, 1))
        return s.darkEcho.turns
      end)() == 0
    end)) then
      J.set(s, "darkEcho", nil)
    end
  end
  
  function F.moonRecovery(s, maxHp)
    if J.test(J.get(J.get(s, "equipped"), "weapon") ~= "moonGreatsword") then
      return 0
    end
    return J.orElse(F.weaponTraits(s).heal, function()
      return 0
    end)
  end
  
  function F.incomingBleed(owner, move, landed, maxHp, hp, skip)
    if J.test(J.orElse(skip, function()
      return J.le(hp, 0)
    end)) then
      return J.null
    end
    local fresh = J.andThen(J.gt(landed, 0), function()
      return J.gt(J.get(move, "bleedRate"), 0)
    end)
    local wound = (function()
      if J.test(fresh) then
        return {
          amount = J.Math_min(move.bleedLimit, J.Math_max(1, J.Math_floor(J.div(J.mul(maxHp, move.bleedRate), 100)))),
          left = move.bleedRounds
        }
      else
        return owner.playerBleed
      end
    end)()
    if J.test(J.orElse(not J.test(wound), function()
      return not J.test(J.gt(wound.left, 0))
    end)) then
      return J.null
    end
    local amount = J.Math_min(wound.amount, rules.fieldDefaults.incomingBleedCap)
    return {
      damage = J.Math_min(hp, amount),
      amount = amount,
      left = J.sub(wound.left, 1)
    }
  end
  
  function F.breakPreview(s, e, mode, commit, minimumHp, omitCritical)
    if commit == nil then
      commit = false
    end
    if minimumHp == nil then
      minimumHp = 0
    end
    if omitCritical == nil then
      omitCritical = false
    end
    local gun = F.breakGun(s)
    local id = (function()
      if J.test(gun) then
        return "gunBreak"
      else
        return "break"
      end
    end)()
    local skill = J.get(config.skills, id)
    local stance = F.intent(e)
    if J.test(J.andThen(mode == "gunBreak", function()
      return not J.test(gun)
    end)) then
      return {
        error = "breakNeedsGun"
      }
    end
    if J.test(J.orElse(e.type == "ashMabel", function()
      return J.method_includes(J.array({
        "lockedCharge",
        "ritual",
        "finale"
      }), stance)
    end)) then
      return {
        error = "breakImmune"
      }
    end
    if J.test(J.andThen(stance ~= "guard", function()
      return stance ~= "charge"
    end)) then
      return {
        error = (function()
          if J.test(stance == "exposed") then
            return "breakExposed"
          else
            return "breakNoStance"
          end
        end)()
      }
    end
    if J.test(J.gt(e.breakWait, 0)) then
      return {
        error = "breakCooling"
      }
    end
    if J.test(J.andThen(not J.test(e.mirrorsLeft), function()
      return J.orElse(e.controlRest, function()
        return J.lt(F.spellRoll(s, e, 24970), J.div(F.resistance(e, "interrupt"), 100))
      end)
    end)) then
      return {
        error = "breakImmune"
      }
    end
    local damage = 0
    local minimum = 0
    local maximum = 0
    local critical = false
    local ignored = false
    local affinity = 1
    local perks = F.loadoutPerks(s)
    local impact = (function()
      if J.test(gun) then
        return 0
      else
        return J.orElse(perks.breakImpact, function()
          return 0
        end)
      end
    end)()
    local taken = J.mul(J.div(F.damageTaken(e), 100), J.add(1, J.div(F.woundRate(e), 100)))
    if J.test(gun) then
      local m = J.get(config.monsters, e.type)
      local element = gun.gunElement
      local magic = element ~= "physical"
      local factors = config.actionFactors.gunBreak
      if J.test(magic) then
        affinity = J.div((function()
          if J.test(element == J.orElse(e.weakness, function()
            return J.get(m, "weakness")
          end)) then
            return factors.weak
          else
            return (function()
              if J.test(J.andThen(element == J.get(m, "resist"), function()
                return not J.test(F.resistance(e, element))
              end)) then
                return factors.resist
              else
                return 100
              end
            end)()
          end
        end)(), 100)
      end
      local base = J.mul(J.mul(F.attackForAction(s, e), skill.power), gun.gunPower)
      local defense = F.activeDefense(s, e, 0, (function()
        if J.test(magic) then
          return factors.elementalDefense
        else
          return factors.physicalDefense
        end
      end)())
      local guarded = stance == "guard"
      local critMultiplier = J.add(skill.critScale, J.div(J.sub(treasure.stat(s, "critDamage"), J.coalesce(s.critDamage, function()
        return config.vitality.initialCritDamage
      end)), 100))
      
      local function calc(pierced, crit)
        return J.Math_max(1, J.Math_floor(J.mul(J.mul(J.mul(J.mul(J.Math_max(1, J.sub(base, (function()
          if J.test(pierced) then
            return 0
          else
            return defense
          end
        end)())), (function()
          if J.test(J.andThen(guarded, function()
            return not J.test(pierced)
          end)) then
            return J.div(factors.guarded, 100)
          else
            return 1
          end
        end)()), skill.sureHit), affinity), (function()
          if J.test(crit) then
            return critMultiplier
          else
            return 1
          end
        end)())))
      end
      
      local chance = (function()
        if J.test(omitCritical) then
          return 0
        else
          return F.effectiveRate(e, "critical", F.actionCritical(s, e))
        end
      end)()
      local salvo = J.mul(taken, J.add(1, J.div(J.add(J.add(J.add(F.stockPower(s), F.stanceBonus(s, e)), J.orElse(perks.breakVolley, function()
        return 0
      end)), J.orElse(perks.bloodTrade, function()
        return 0
      end)), 100)))
      minimum = F.scaledDamage(calc(J.andThen(guarded, function()
        return gun.ignoreGuard == 100
      end), chance == 100), salvo)
      maximum = F.scaledDamage(calc(J.andThen(guarded, function()
        return J.gt(gun.ignoreGuard, 0)
      end), J.gt(chance, 0)), salvo)
      ignored = J.andThen(J.andThen(commit, function()
        return guarded
      end), function()
        return J.lt(J.orElse(rollShot, function()
          return F.shotRoll
        end)(s, e, 6463), J.div(gun.ignoreGuard, 100))
      end)
      critical = J.andThen(J.orElse(commit, function()
        return chance == 100
      end), function()
        return F.criticalAt(s, J.orElse(s.critSerial, function()
          return 0
        end), chance)
      end)
      damage = F.bonusDamage((function()
        if J.test(commit) then
          return F.scaledDamage(calc(ignored, critical), salvo)
        else
          return minimum
        end
      end)(), s.nextAttackBonus)
      minimum = F.bonusDamage(minimum, s.nextAttackBonus)
      maximum = F.bonusDamage(maximum, s.nextAttackBonus)
    elseif J.test(impact) then
      local base = J.Math_max(1, J.mul(J.sub(F.attackForAction(s, e), F.activeDefense(s, e)), config.skills.slash.power))
      damage = F.bonusDamage(F.scaledDamage(base, J.mul(J.div(impact, 100), taken)), s.nextAttackBonus)
      minimum = (function()
        maximum = damage
        return maximum
      end)()
    end
    local shots = rules.gunShots(J.get(gun, "id"), id)
    if J.test(gun) then
      damage = J.Math_max(shots, damage)
      minimum = J.Math_max(shots, minimum)
      maximum = J.Math_max(shots, maximum)
    end
    local channel = (function()
      if J.test(J.andThen(gun, function()
        return gun.gunElement ~= "physical"
      end)) then
        return "magic"
      else
        return "physical"
      end
    end)()
    damage = F.protectedDamage(e, channel, damage)
    minimum = F.protectedDamage(e, channel, minimum)
    maximum = F.protectedDamage(e, channel, maximum)
    if J.test(J.andThen(gun, function()
      return channel == "magic"
    end)) then
      damage = F.protectedDamage(e, gun.gunElement, damage)
      minimum = F.protectedDamage(e, gun.gunElement, minimum)
      maximum = F.protectedDamage(e, gun.gunElement, maximum)
      if J.test(not J.test(damage)) then
        critical = false
      end
    end
    if J.test(J.andThen(gun, function()
      return perks.kingSorcery ~= nil
    end)) then
      local penalty = J.orElse(J.get(J.get((function()
        local obj = F.gearById
        if J.present(obj) then
          return J.method_get(obj, s.equipped.ring)
        end
      end)(), "traits"), "normalGunPenalty"), function()
        return 0
      end)
      damage = F.normalGunDamage(damage, penalty)
      minimum = F.normalGunDamage(minimum, penalty)
      maximum = F.normalGunDamage(maximum, penalty)
    end
    local floor = J.Math_max(minimumHp, F.physicalHealthFloor(e))
    if J.test(floor) then
      local cap = J.Math_max(0, J.sub(e.hp, floor))
      damage = J.Math_min(damage, cap)
      minimum = J.Math_min(minimum, cap)
      maximum = J.Math_min(maximum, cap)
    end
    local owner = J.orElse(F.ashHost(s, e), function()
      return e
    end)
    
    local function contacts(n)
      return J.method_map(F.splitDamage(n, shots), function(damage)
        return {
          element = "physical",
          damage = damage,
          critical = J.andThen(critical, function()
            return J.gt(damage, 0)
          end)
        }
      end)
    end
    
    local hits = contacts(damage)
    local phaseFloor = J.Math_max(minimumHp, F.mirrorHealthFloor(e))
    local ground = F.persistentFire(s, e)
    if J.test(ground) then
      local _ = J.method_push(hits, (function()
        local result = {}
        J.copyInto(result, ground)
        return result
      end)())
    end
    if J.test(J.gt(e.burnTurns, 0)) then
      local _ = J.method_push(hits, {
        element = "fire",
        burn = true,
        damage = e.burnDamage
      })
    end
    if J.test(J.gt(e.bleedTurns, 0)) then
      local _ = J.method_push(hits, F.bleedContact(e, e.bleedCap))
    end
    local orbWardAfter = F.settleAttackContacts(s, e, hits, false, phaseFloor)
    if J.test(J.orElse(J.orElse(J.orElse(J.orElse(ground, function()
      return J.gt(e.bleedTurns, 0)
    end), function()
      return J.gt(e.burnTurns, 0)
    end), function()
      return J.andThen(s.wheelEcho, function()
        return not J.test(s.wheelEcho.lock)
      end)
    end), function()
      return J.andThen(s.darkEcho, function()
        return not J.test(s.darkEcho.lock)
      end)
    end)) then
      local function withEcho(n)
        local shotHits = contacts(n)
        
        if J.test(ground) then
          local _ = J.method_push(shotHits, (function()
            local result = {}
            J.copyInto(result, ground)
            return result
          end)())
        end
        if J.test(J.gt(e.burnTurns, 0)) then
          local _ = J.method_push(shotHits, {
            element = "fire",
            burn = true,
            damage = e.burnDamage
          })
        end
        if J.test(J.gt(e.bleedTurns, 0)) then
          local _ = J.method_push(shotHits, F.bleedContact(e, e.bleedCap))
        end
        do
          local _ = F.settleAttackContacts(s, e, shotHits, false, phaseFloor)
        end
        return J.method_reduce(shotHits, function(sum, h)
          return J.add(sum, h.damage)
        end, 0)
      end
      
      minimum = withEcho(minimum)
      maximum = withEcho(maximum)
    end
    damage = J.method_reduce(hits, function(sum, h)
      return J.add(sum, h.damage)
    end, 0)
    local songLeft = (function()
      if J.test(J.andThen(J.andThen(owner == e, function()
        return J.ge(damage, e.hp)
      end), function()
        return not J.test(F.needsEncore(e, 0))
      end)) then
        return 0
      else
        return J.Math_max(0, J.sub(J.orElse(owner.requiemTurns, function()
          return 0
        end), 1))
      end
    end)()
    local bannerTurns = J.orElse(owner.bannerTurns, function()
      return 0
    end)
    local bannerPulse = J.andThen(J.gt(bannerTurns, 0), function()
      return J.orElse(J.gt(s.hp, 0), function()
        return J.gt(owner.requiemTurns, 0)
      end)
    end)
    local maxHp = vitality.limit(s)
    local leech = (function()
      if J.test(J.andThen(J.andThen(J.get(J.get(s, "equipped"), "weapon") == "stageBlade", function()
        return J.orElse(gun, function()
          return impact
        end)
      end), function()
        return J.gt(damage, 0)
      end)) then
        return F.weaponTraits(s).heal
      else
        return 0
      end
    end)()
    local healing = J.Math_min(J.Math_max(0, J.sub(maxHp, s.hp)), J.add(J.add(J.add(J.add(leech, (function()
      if J.test(bannerPulse) then
        return F.bannerHealing(maxHp)
      else
        return 0
      end
    end)()), F.moonRecovery(s, maxHp)), F.skyRecovery(s)), F.roundHeal(owner, J.null, maxHp)))
    local oniStrike = not J.test(not J.test(J.andThen(J.andThen(owner.oniReady, function()
      return perks.oniGuard
    end), function()
      return J.orElse(gun, function()
        return impact
      end)
    end)))
    local cooldown = (function()
      if J.test(J.get(J.get(gun, "combatPerk"), "kind") == "quickBreak") then
        return J.Math_max(1, J.sub(skill.cooldown, gun.combatPerk.value))
      else
        return skill.cooldown
      end
    end)()
    local wound = F.incomingBleed(owner, J.null, 0, maxHp, J.add(s.hp, healing), J.ge(damage, e.hp))
    local bloodLoss = J.orElse(J.get(wound, "damage"), function()
      return 0
    end)
    return {
      mode = id,
      stance = stance,
      oniStrike = oniStrike,
      wound = wound,
      moveName = J.get(F.bossMove(e), "name"),
      phaseBefore = J.get(J.get(F.bossRotation(e), 0), "below"),
      gun = J.get(gun, "id"),
      breakImpact = impact,
      interrupt = true,
      cooldown = cooldown,
      minimum = minimum,
      maximum = maximum,
      critical = critical,
      ignored = ignored,
      affinity = affinity,
      indices = J.array({}),
      seq = J.array({}),
      hits = hits,
      orbWardAfter = orbWardAfter,
      total = damage,
      opening = 0,
      first = 0,
      responds = false,
      counter = 0,
      loss = bloodLoss,
      healing = healing,
      remainingHp = J.sub(J.add(s.hp, healing), bloodLoss),
      bannerTurns = bannerTurns,
      bannerPulse = bannerPulse,
      songLeft = songLeft,
      songExpires = J.andThen(J.gt(owner.requiemTurns, 0), function()
        return not J.test(songLeft)
      end),
      lethal = J.andThen(J.add(s.hp, healing) == bloodLoss, function()
        return not J.test(songLeft)
      end),
      recipe = J.null
    }
  end
  
  function F.spellRoll(s, owner, salt)
    return F.shotRoll(s, {
      shotsFired = J.orElse(owner.spellSerial, function()
        return 0
      end)
    }, salt)
  end
  
  function F.roundHeal(owner, r, maxHp)
    local rate = J.orElse(J.get(r, "regenRate"), function()
      return (function()
        if J.test(J.gt(owner.regenTurns, 0)) then
          return owner.regenRate
        else
          return 0
        end
      end)()
    end)
    return (function()
      if J.test(rate) then
        return J.Math_max(1, J.Math_floor(J.div(J.mul(maxHp, rate), 100)))
      else
        return 0
      end
    end)()
  end
  
  function F.spellPierce(r)
    return (function()
      if J.test(J.get(r, "pierce")) then
        return J.coalesce(r.pierceRate, function()
          return config.skills.magic.pierceMax
        end)
      else
        return 0
      end
    end)()
  end
  
  function F.elementalHits(s, e, mode, seq, counts, r, opener)
    local weapon = J.get(J.get(s, "equipped"), "weapon")
    local magicCast = mode ~= "blade"
    local power = J.get(config.skills, (function()
      if J.test(magicCast) then
        return "magic"
      else
        return "blade"
      end
    end)()).power
    local tuning = config.skills.magic
    local w = F.weaponTraits(s)
    local slash = J.andThen(r, function()
      return J.orElse(J.get(rules.starterBooks, r.id), function()
        return r.id == "blackSlash"
      end)
    end)
    local raised = J.method_includes(J.array({
      "guard",
      "charge",
      "lockedCharge"
    }), F.intent(e))
    local defense = F.activeDefense(s, e, J.add(J.add(J.add(F.spellPierce(r), (function()
      if J.test(J.get(r, "id") == "bloodBloom") then
        return 0
      else
        return F.spellPierce(opener)
      end
    end)()), (function()
      if J.test(J.andThen(slash, function()
        return raised
      end)) then
        return J.orElse(w.pierce, function()
          return 0
        end)
      else
        return 0
      end
    end)()), (function()
      if J.test(mode == "slash") then
        return J.orElse(w.open, function()
          return 0
        end)
      else
        return 0
      end
    end)()), 100, r)
    local attack = J.div(J.mul(F.attackForAction(s, e), J.add(100, J.orElse(J.get(r, "castAttack"), function()
      return 0
    end))), 100)
    local perks = F.loadoutPerks(s)
    local allIn = (function()
      if J.test(J.andThen(J.ge(J.get(seq, "length"), 2), function()
        return J.get(seq, "length") == J.get(s.orbs, "length")
      end)) then
        return J.orElse(perks.lastCast, function()
          return 0
        end)
      else
        return 0
      end
    end)()
    local multiplier = J.add(1, J.div(allIn, 100))
    local cut = J.andThen(r, function()
      return J.get(rules.starterBooks, r.id)
    end)
    local gap = J.Math_max(0, J.sub(attack, defense))
    local base = J.mul(J.mul(gap, (function()
      if J.test(cut) then
        return config.skills.slash.power
      else
        return (function()
          if J.test(r) then
            return rules.spellScale(config)
          else
            return J.mul(J.div(tuning.gapPercent, 100), power)
          end
        end)()
      end
    end)()), multiplier)
    local hits = J.array({})
    local unrounded = 0
    local rounded = 0
    local rate = (function()
      if J.test(cut) then
        return rules.elementalCutRate(r)
      else
        return (function()
          if J.test(r) then
            return r.multiplier
          else
            return (function()
              if J.test(magicCast) then
                return J.div(J.coalesce(tuning.unlearnedPercent, function()
                  return 36
                end), 100)
              else
                return 1
              end
            end)()
          end
        end)()
      end
    end)()
    local contacts = rules.spellContributions(r, seq)
    for _, _t125 in J.iter(J.method_entries(contacts)) do
      local _t126 = _t125
      local i = J.get(_t126, 0)
      local element = J.get(_t126, 1)
      if J.test(element == "physical") then
        do
          local physicalBase = J.div(J.mul(J.Math_max(0, J.sub(attack, (function()
            if J.test(J.get(opener, "pierce")) then
              return defense
            else
              return F.activeDefense(s, e)
            end
          end)())), tuning.gapPercent), 100)
          local _ = J.method_push(hits, {
            element = element,
            spellContact = true,
            damage = J.Math_max(1, J.Math_floor(J.mul(J.mul(J.mul(physicalBase, power), r.multiplier), rules.spellContactWeight(r, counts, element, i))))
          })
        end
      else
        do
          local bonus = (function()
            if J.test(slash) then
              return J.add(1, J.div(F.cutBonus(s, e), 100))
            else
              return 1
            end
          end)()
          local damage = J.mul(J.mul(J.mul(base, bonus), rate), (function()
            if J.test(cut) then
              return 1
            else
              return rules.spellContactWeight(r, counts, element, i)
            end
          end)())
          unrounded = J.add(unrounded, damage)
          local amount = (function()
            if J.test(r) then
              return J.sub(J.Math_floor(J.add(unrounded, 1.0E-9)), rounded)
            else
              return J.Math_floor(damage)
            end
          end)()
          rounded = J.add(rounded, amount)
          do
            local _ = J.method_push(hits, {
              element = element,
              damage = J.Math_max(1, amount)
            })
          end
        end
      end
    end
    if J.test(J.andThen(J.get(r, "hpPercent"), function()
      return e.type ~= "ashMabel"
    end)) then
      local direct = J.method_reduce(hits, function(sum, hit)
        return J.add(sum, hit.damage)
      end, 0)
      local bonus = J.Math_floor(J.Math_min(J.div(J.mul(e.hp, r.hpPercent), 100), J.div(J.mul(direct, tuning.hpBonusCap), 100)))
      local portions = F.splitDamage(bonus, J.get(hits, "length"))
      do
        local _ = J.method_forEach(hits, function(hit, i)
          J.set(hit, "damage", J.add(hit.damage, J.get(portions, i)))
        end)
      end
    end
    return hits
  end
  
  function F.soulGroup(s, primary, host, r, mode, picked, hits, count, omitCritical)
    if J.test(J.orElse(not J.test(host), function()
      return J.get(r, "id") ~= "heavySoulVolley"
    end)) then
      return J.null
    end
    local roster = J.method_filter(J.concat(J.array({host}), J.method_map(F.ashLiving(host), function(id)
      return J.get(J.get(host, "ashSpirits"), id)
    end)), function(actor)
      return J.gt(J.get(actor, "hp"), 0)
    end)
    if J.test(J.lt(J.get(roster, "length"), 2)) then
      return J.null
    end
    local start = J.sub(J.get(hits, "length"), count)
    local bank = J.newMap()
    for _, _t152 in J.iter(roster) do
      local actor = _t152
      do
        local raw = (function()
          if J.test(actor == primary) then
            return hits
          else
            return F.preview(s, actor, mode, picked, true, false, false, 0, omitCritical)
          end
        end)()
        local sum = J.method_reduce(raw, function(n, h)
          return J.add(n, h.damage)
        end, 0)
        local cap = config.orbDamageCap
        local scale = (function()
          if J.test(J.andThen(J.andThen(actor ~= primary, function()
            return J.gt(cap, 0)
          end), function()
            return J.gt(sum, cap)
          end)) then
            return J.div(cap, sum)
          else
            return 1
          end
        end)()
        local floor = J.Math_max(F.mirrorHealthFloor(actor), J.Number(J.andThen(actor == host, function()
          return J.gt(F.ashCounterTurns(host), 0)
        end)))
        do
          local _ = J.method_set(bank, actor, {
            hp = actor.hp,
            floor = floor,
            body = J.method_map(J.method_slice(raw, -J.num(count)), function(h)
              return J.Math_floor(J.mul(h.damage, scale))
            end)
          })
        end
      end
    end
    local chosen = J.method_get(bank, primary)
    if J.test(not J.test(chosen)) then
      return J.null
    end
    for _, _t154 in J.iter(J.method_slice(hits, 0, start)) do
      local h = _t154
      J.set(chosen, "hp", J.Math_max(chosen.floor, J.sub(chosen.hp, h.damage)))
    end
    local falls = {}
    local round = J.add(J.orElse(host.rounds, function()
      return 0
    end), 1)
    do
      local i = 0
      while J.test(J.lt(i, count)) do
        do
          local living = J.method_filter(roster, function(a)
            return J.gt(J.method_get(bank, a).hp, 0)
          end)
          if J.test(J.orElse(not J.test(J.get(living, "length")), function()
            return J.method_get(bank, host).hp == 0
          end)) then
            J.set(hits, "length", J.add(start, i))
            break
          end
          local targets = J.array({
            J.get(living, J.Math_floor(J.mul(F.shotRoll(s, host, J.add(J.mul(round, 71), J.mul(i, 593))), J.get(living, "length"))))
          })
          local hit = J.get(hits, J.add(start, i))
          J.set(hit, "soulMiss", not J.test(J.method_includes(targets, primary)))
          J.set(hit, "soulOthers", J.array({}))
          if J.test(hit.soulMiss) then
            J.set(hit, "damage", 0)
          end
          for _, _t158 in J.iter(targets) do
            local actor = _t158
            local slot = J.method_get(bank, actor)
            local damage = J.Math_max(0, J.Math_min(J.sub(slot.hp, slot.floor), J.get(slot.body, i)))
            J.set(slot, "hp", J.sub(slot.hp, damage))
            if J.test(actor == primary) then
              J.set(hit, "damage", damage)
            else
              local _ = J.method_push(hit.soulOthers, {
                id = actor.type,
                damage = damage
              })
            end
            if J.test(slot.hp == 0) then
              J.set(falls, actor.type, true)
            end
          end
        end
        i = J.add(i, 1)
      end
    end
    return falls
  end
  
  function F.defensiveRate(s, e, key)
    local d = J.orElse(config.defensiveActions, function()
      return {
        guard = 50,
        evade = 50,
        guardCap = 75,
        evadeCap = 75
      }
    end)
    local field = J.add(key, "Bonus")
    local owner = J.orElse(F.ashHost(s, e), function()
      return e
    end)
    local equipped = J.method_reduce(J.Object_values(J.orElse(s.equipped, function()
      return {}
    end)), function(n, id)
      return J.add(n, J.orElse(J.get(treasure.gear(id), field), function()
        return 0
      end))
    end, 0)
    if J.test(J.andThen(J.andThen(key == "evade", function()
      return F.weaponTraits(s).forgeCritical ~= nil
    end), function()
      return J.ge(treasure.forgeLevel(s, s.equipped.weapon), 5)
    end)) then
      equipped = J.sub(equipped, J.Math_min(0, J.orElse(treasure.gear(s.equipped.weapon).evadeBonus, function()
        return 0
      end)))
    end
    return J.Math_min(100, J.add(J.add(J.add(J.Math_max(0, J.Math_min(J.get(d, J.add(key, "Cap")), J.add(J.get(d, key), equipped))), J.Math_max(J.orElse(J.get(owner, field), function()
      return 0
    end), (function()
      if J.test(J.andThen(J.andThen(key == "guard", function()
        return owner.guardOrb
      end), function()
        return treasure.book("iceRampart").nextActionOnly
      end)) then
        return J.orElse(treasure.book("iceRampart").guardBonus, function()
          return 0
        end)
      else
        return 0
      end
    end)())), (function()
      if J.test(J.andThen(key == "guard", function()
        return J.gt(owner.iceRainTurns, 0)
      end)) then
        return treasure.book("iceRain").iceGuard
      else
        return 0
      end
    end)()), (function()
      if J.test(J.andThen(key == "evade", function()
        return owner.jackEvade
      end)) then
        return owner.jackEvade
      else
        return 0
      end
    end)()))
  end
  
  function F.bloodBladePayment(maxHp, remainingHp)
    local cost = J.Math_max(1, J.Math_floor(J.div(J.mul(maxHp, 5), 100)))
    return (function()
      if J.test(J.gt(remainingHp, cost)) then
        return cost
      else
        return 0
      end
    end)()
  end
  
  function F.preview(s, e, mode, indices, damageOnly, commit, rankBaseline, minimumHp, omitCritical)
    if indices == nil then
      indices = J.array({})
    end
    if damageOnly == nil then
      damageOnly = false
    end
    if commit == nil then
      commit = false
    end
    if rankBaseline == nil then
      rankBaseline = false
    end
    if minimumHp == nil then
      minimumHp = 0
    end
    if omitCritical == nil then
      omitCritical = false
    end
    local defending = mode == "defend"
    local evading = mode == "evade"
    local pass = J.orElse(defending, function()
      return evading
    end)
    local actionRate = (function()
      if J.test(pass) then
        return F.defensiveRate(s, e, (function()
          if J.test(defending) then
            return "guard"
          else
            return "evade"
          end
        end)())
      else
        return 0
      end
    end)()
    local enchanted = mode == "enchanted"
    if J.test(enchanted) then
      if J.test(not J.test(J.method_includes(s.learned, "spellblade"))) then
        return {
          error = "bladeLocked"
        }
      end
      mode = "magic"
    end
    if J.test(J.andThen(F.owlDuel(e), function()
      return F.openingLeft(e)
    end)) then
      return {error = "owlActs"}
    end
    if J.test(J.andThen(mode == "slash", function()
      return J.gt(e.slashSealTurns, 0)
    end)) then
      return {
        error = "slashSealed",
        cooldown = e.slashSealTurns
      }
    end
    if J.test(J.orElse(mode == "break", function()
      return mode == "gunBreak"
    end)) then
      return F.breakPreview(s, e, mode, false, minimumHp, omitCritical)
    end
    local host = F.ashHost(s, e)
    if J.test(J.andThen(e.ashSpirit, function()
      return J.orElse(not J.test(host), function()
        return not J.test(J.method_includes(F.ashLiving(host), e.type))
      end)
    end)) then
      return {
        error = "invalidCast"
      }
    end
    local tonic = treasure.isTonic(mode)
    local box = mode == "starOrbBox"
    local supplyTurn = J.orElse(J.orElse(tonic, function()
      return box
    end), function()
      return pass
    end)
    if J.test(box) then
      if J.test(J.orElse(J.orElse(s.dead, function()
        return J.get(J.get(s, "activeBattle"), "floor") ~= s.floor
      end), function()
        return J.get(J.get(s.floors, s.floor).grid, s.activeBattle.p) ~= J.orElse(host, function()
          return e
        end)
      end)) then
        return {
          error = "invalidCast"
        }
      end
      if J.test(not J.test(J.gt(s.starOrbBoxes, 0))) then
        return {
          error = "emptyOrbBox"
        }
      end
      if J.test(J.ge(J.get(s.orbs, "length"), s.orbCapacity)) then
        return {error = "orbFull"}
      end
    end
    if J.test(J.andThen(J.orElse(box, function()
      return tonic
    end), function()
      return J.orElse(host, function()
        return e
      end).wineTurn
    end)) then
      return {
        error = "followupBusy"
      }
    end
    if J.test(J.andThen(tonic, function()
      return not J.test(J.get(s, J.get(treasure.tonicStock, mode)))
    end)) then
      return {error = "emptyTonic"}
    end
    if J.test(J.andThen(tonic, function()
      return J.ge(s.hp, vitality.limit(s))
    end)) then
      return {error = "fullHealth"}
    end
    if J.test(J.andThen(not J.test(tonic), function()
      return not J.test(J.method_includes(J.array({
        "slash",
        "magic",
        "blade",
        "starOrbBox",
        "defend",
        "evade"
      }), mode))
    end)) then
      return {
        error = "invalidCast"
      }
    end
    local picked = (function()
      if J.test(J.orElse(mode == "slash", function()
        return supplyTurn
      end)) then
        return J.array({})
      else
        return indices
      end
    end)()
    if J.test(J.andThen(J.andThen(not J.test(supplyTurn), function()
      return mode ~= "slash"
    end), function()
      return J.orElse(J.orElse(J.orElse(not J.test(J.get(picked, "length")), function()
        return J.gt(J.get(picked, "length"), F.maxCast)
      end), function()
        return J.get(J.newSet(picked), "size") ~= J.get(picked, "length")
      end), function()
        return J.method_some(picked, function(i)
          return J.orElse(not J.test(J.Number_isInteger(i)), function()
            return not J.test(J.method_includes(F.elements, J.get(s.orbs, i)))
          end)
        end)
      end)
    end)) then
      return {error = "chooseOrbs"}
    end
    if J.test(J.andThen(mode == "blade", function()
      return not J.test(J.method_includes(s.learned, "spellblade"))
    end)) then
      return {
        error = "bladeLocked"
      }
    end
    local seq = J.method_map(picked, function(i)
      return J.get(s.orbs, i)
    end)
    local counts = rules.orbCounts(seq)
    local r = (function()
      if J.test(mode == "magic") then
        return F.recipe(s, seq)
      else
        return J.null
      end
    end)()
    if J.test(J.method_some(J.Object_values(counts), function(n)
      return J.gt(n, F.maxSame)
    end)) then
      return {
        error = "sameColorLimit"
      }
    end
    local bannerCast = J.get(r, "id") == "banner"
    local owner = J.orElse(host, function()
      return e
    end)
    local openingRing = J.get((function()
      local obj = F.gearById
      if J.present(obj) then
        return J.method_get(obj, J.get(J.get(s, "equipped"), "ring"))
      end
    end)(), "combatPerk")
    local honey = (function()
      if J.test(J.andThen(J.get(openingRing, "kind") == "honeyStep", function()
        return J.lt(J.coalesce(owner.honeyRounds, function()
          return (function()
            if J.test(owner.honeySpent) then
              return 1
            else
              return 0
            end
          end)()
        end), openingRing.turns)
      end)) then
        return openingRing.value
      else
        return 0
      end
    end)()
    local dodged = J.andThen(J.andThen(J.orElse(evading, function()
      return J.gt(honey, 0)
    end), function()
      return commit
    end), function()
      return J.lt(rollEvade(s, {
        shotsFired = J.orElse(s.evadeSerial, function()
          return 0
        end)
      }, 518675), J.div(J.Math_max(honey, (function()
        if J.test(evading) then
          return actionRate
        else
          return 0
        end
      end)()), 100))
    end)
    local offensive = J.andThen(J.andThen(J.andThen(J.andThen(not J.test(rankBaseline), function()
      return r
    end), function()
      return not J.test(bannerCast)
    end), function()
      return r.id ~= "requiem"
    end), function()
      return r.id ~= "flashCorona"
    end)
    local waiting = J.andThen(J.orElse(offensive, function()
      return J.andThen(J.andThen(not J.test(rankBaseline), function()
        return mode == "blade"
      end), function()
        return J.get(J.get(owner, "links"), J.get(seq, 0)) == "rime"
      end)
    end), function()
      return J.orElse(J.get(J.get(owner, "links"), J.get(seq, 0)), function()
        return owner.relayBook
      end)
    end)
    local source = (function()
      if J.test(waiting) then
        return treasure.book(waiting)
      else
        return J.null
      end
    end)()
    local relay = (function()
      if J.test(J.andThen(J.get(source, "relay"), function()
        return source.relay.element == J.get(seq, 0)
      end)) then
        return source.relay
      else
        return J.null
      end
    end)()
    local extraThunder = not J.test(not J.test(J.andThen(J.andThen(offensive, function()
      return J.get(seq, 0) == "lightning"
    end), function()
      return owner.hongDingReady
    end)))
    local choiceRefund = not J.test(not J.test(J.andThen(J.get(r, "choiceRate"), function()
      return J.lt(F.spellRoll(s, owner, 14274), J.div(r.choiceRate, 100))
    end)))
    local requiemCast = J.get(r, "id") == "requiem"
    local protectedBefore = J.gt(owner.requiemTurns, 0)
    if J.test(J.andThen(J.andThen(requiemCast, function()
      return J.gt(owner.requiemCooldown, 0)
    end), function()
      return not J.test(damageOnly)
    end)) then
      return {
        error = "requiemCooldown",
        cooldown = owner.requiemCooldown
      }
    end
    if J.test(J.andThen(J.andThen(bannerCast, function()
      return J.gt(owner.bannerCooldown, 0)
    end), function()
      return not J.test(damageOnly)
    end)) then
      return {
        error = "bannerCooldown",
        cooldown = owner.bannerCooldown
      }
    end
    local weapon = J.get(J.get(s, "equipped"), "weapon")
    local sameColor = J.andThen(mode == "magic", function()
      return rules.sameColorCut(seq, r)
    end)
    local gift = J.andThen(mode == "magic", function()
      return rules.grantsOrbCut(seq, r)
    end)
    local w = F.weaponTraits(s)
    local transform = (function()
      if J.test(mode == "slash") then
        return F.weaponCut(s, owner, e, w)
      else
        return J.null
      end
    end)()
    local cut = (function()
      if J.test(transform) then
        return rules.openingCut(config, J.array({transform}))
      else
        return (function()
          if J.test(gift) then
            return rules.openingCut(config, seq)
          else
            return (function()
              if J.test(J.andThen(r, function()
                return J.get(rules.starterBooks, r.id)
              end)) then
                return r
              else
                return J.null
              end
            end)()
          end
        end)()
      end
    end)()
    local withSword = J.andThen(enchanted, function()
      return rules.addsWeaponSwing(r, seq)
    end)
    local elementMode = (function()
      if J.test(enchanted) then
        return "enchanted"
      else
        return mode
      end
    end)()
    local hits = J.array({})
    local spearCount = (function()
      if J.test(J.andThen(J.get(r, "id") == "runningThunder", function()
        return sameColor
      end)) then
        return r.strikes
      else
        return 0
      end
    end)()
    local budgetRecipe = (function()
      if J.test(J.gt(spearCount, 1)) then
        return (function()
          local result = {}
          J.copyInto(result, r)
          result.strikes = 1
          result.multiplier = J.mul(r.multiplier, spearCount)
          return result
        end)()
      else
        return r
      end
    end)()
    if J.test(J.get(seq, "length")) then
      local _ = J.method_push(hits, table.unpack(J.concat(F.elementalHits(s, e, elementMode, seq, counts, budgetRecipe, (function()
        if J.test(gift) then
          return cut
        else
          return J.null
        end
      end)()))))
    end
    local paidCount = J.get(hits, "length")
    local plannedMove = F.bossMove(e)
    local plannedStance = F.intent(e, plannedMove)
    local guardReaction = J.andThen(J.andThen(defending, function()
      return e.type == "ripperJack"
    end), function()
      return plannedStance ~= "exposed"
    end)
    local move = (function()
      if J.test(guardReaction) then
        return rules.jackGuardBreak(config)
      else
        return plannedMove
      end
    end)()
    local stance = (function()
      if J.test(guardReaction) then
        return move.stance
      else
        return plannedStance
      end
    end)()
    local exposed = stance == "exposed"
    local incoming = J.mul(J.div(J.mul(F.damageScale(stance), F.damageTaken(e)), 100), J.add(1, J.div(F.woundRate(e), 100)))
    if J.test(incoming ~= 1) then
      for _, _t1 in J.iter(hits) do
        local hit = _t1
        J.set(hit, "damage", F.scaledDamage(hit.damage, incoming))
      end
    end
    local perks = F.loadoutPerks(s)
    local echo = (function()
      if J.test(J.andThen(J.andThen(r, function()
        return J.ge(J.get(seq, "length"), 2)
      end), function()
        return config.gearRewardVersion
      end)) then
        return F.resonance(s, owner, seq, counts)
      else
        return J.null
      end
    end)()
    local quillBonus = (function()
      if J.test(J.andThen(echo, function()
        return J.ge(J.get(seq, "length"), 3)
      end)) then
        return J.orElse(perks.longRefund, function()
          return 0
        end)
      else
        return 0
      end
    end)()
    local bodyBonus = J.sub(J.orElse(J.get(echo, "bonus"), function()
      return 0
    end), quillBonus)
    if J.test(bodyBonus) then
      local base = 0
      for _, _t3 in J.iter(hits) do
        local hit = _t3
        local before = F.bonusDamage(base, bodyBonus)
        base = J.add(base, hit.damage)
        J.set(hit, "damage", J.sub(F.bonusDamage(base, bodyBonus), before))
      end
    end
    if J.test(J.andThen(gift, function()
      return r
    end)) then
      local opening = J.get(F.elementalHits(s, e, elementMode, J.array({
        J.get(seq, 0)
      }), rules.orbCounts(J.array({
        J.get(seq, 0)
      })), cut), 0)
      if J.test(incoming ~= 1) then
        J.set(opening, "damage", F.scaledDamage(opening.damage, incoming))
      end
      local _ = J.method_unshift(hits, opening)
    end
    local oniStrike = J.andThen(J.andThen(J.orElse(mode == "slash", function()
      return J.gt(J.get(seq, "length"), 0)
    end), function()
      return not J.test(not J.test(owner.oniReady))
    end), function()
      return not J.test(not J.test(perks.oniGuard))
    end)
    local reprisalPierce = (function()
      if J.test(J.andThen(mode == "slash", function()
        return owner.oniReady
      end)) then
        return J.orElse(perks.oniReprisal, function()
          return 0
        end)
      else
        return 0
      end
    end)()
    local melee = J.andThen(mode == "slash", function()
      return not J.test(F.rangedWeapon(s))
    end)
    local ordinarySwing = J.orElse(mode == "slash", function()
      return withSword
    end)
    local bloodBonus = (function()
      if J.test(J.andThen(melee, function()
        return owner.bloodBlade == weapon
      end)) then
        return J.orElse(perks.bloodBlade, function()
          return 0
        end)
      else
        return 0
      end
    end)()
    if J.test(J.orElse(ordinarySwing, function()
      return mode == "blade"
    end)) then
      local swing = F.physicalDamage(s, e, nil, seq, J.Math_max(reprisalPierce, (function()
        if J.test(melee) then
          return J.orElse(perks.steadySlash, function()
            return 0
          end)
        else
          return 0
        end
      end)()))
      local damage = F.scaledDamage(F.scaledDamage(swing, J.div(J.add(100, bloodBonus), 100)), incoming)
      if J.test(transform) then
        local first = J.get(F.elementalHits(s, e, "slash", J.array({transform}), rules.orbCounts(J.array({transform})), cut), 0)
        J.set(first, "damage", F.scaledDamage(first.damage, incoming))
        local _ = J.method_unshift(hits, first)
      elseif J.test(J.andThen(mode == "slash", function()
        return weapon == "maryScepter"
      end)) then
        local _ = J.method_unshift(hits, {
          element = "physical",
          damage = damage,
          sureHit = true
        })
      else
        local _ = J.method_unshift(hits, {element = "physical", damage = damage})
      end
      if J.test(J.andThen(J.andThen(melee, function()
        return w["repeat"]
      end), function()
        return J.lt(F.weaponRoll(s, owner, 30373), J.div(w["repeat"], 100))
      end)) then
        local count = (function()
          if J.test(J.lt(F.weaponRoll(s, owner, 20211), 0.5)) then
            return 1
          else
            return 2
          end
        end)()
        local i = 0
        while J.test(J.lt(i, count)) do
          do
            local _ = J.method_push(hits, {
              element = "physical",
              damage = damage,
              gearRepeat = true
            })
          end
          i = J.add(i, 1)
        end
      end
      if J.test(J.andThen(J.andThen(melee, function()
        return perks.repeatSlash
      end), function()
        return F.criticalAt(s, J.add(J.orElse(s.critSerial, function()
          return 0
        end), 31), perks.repeatSlash)
      end)) then
        local _ = J.method_push(hits, {
          element = "physical",
          damage = damage,
          gearRepeat = true
        })
      end
      local orb = J.get(J.get(s, "orbs"), 0)
      if J.test(J.andThen(J.andThen(J.andThen(melee, function()
        return perks.orbPursuit
      end), function()
        return J.method_includes(F.elements, orb)
      end), function()
        return F.criticalAt(s, J.add(J.orElse(s.critSerial, function()
          return 0
        end), 67), perks.orbPursuit)
      end)) then
        do
          local _ = J.method_push(hits, {
            element = orb,
            damage = F.scaledDamage(damage, J.div(rules.slashGear.cutPower, 100)),
            gearElement = true
          })
        end
      end
    end
    if J.test(J.andThen(mode == "slash", function()
      return J.orElse(J.gt(owner.doubleUses, 0), function()
        return J.gt(owner.doubleTurns, 0)
      end)
    end)) then
      for _, _t8 in J.iter(hits) do
        local hit = _t8
        J.set(hit, "damage", J.mul(hit.damage, 2))
      end
    end
    if J.test(J.andThen(mode == "slash", function()
      return J.gt(owner.spearTurns, 0)
    end)) then
      local spear = treasure.book("runningThunder")
      local bolt = J.get(F.elementalHits(s, e, "magic", spear.sequence, rules.orbCounts(spear.sequence), spear), 0)
      local raised = J.method_includes(J.array({
        "guard",
        "charge",
        "lockedCharge"
      }), stance)
      do
        local _ = J.method_push(hits, (function()
          local result = {}
          J.copyInto(result, bolt)
          result.spear = true
          result.damage = F.scaledDamage(bolt.damage, J.mul(incoming, (function()
            if J.test(raised) then
              return J.add(1, J.div(spear.chargeBonus, 100))
            else
              return 1
            end
          end)()))
          return result
        end)())
      end
    end
    if J.test(s.nextAttackBonus) then
      local base = 0
      for _, _t11 in J.iter(hits) do
        local hit = _t11
        local before = F.bonusDamage(base, s.nextAttackBonus)
        base = J.add(base, hit.damage)
        J.set(hit, "damage", J.sub(F.bonusDamage(base, s.nextAttackBonus), before))
      end
    end
    if J.test(J.andThen(J.andThen(mode == "slash", function()
      return owner.allyVerdictReady
    end), function()
      return J.get(hits, "length")
    end)) then
      J.set(J.get(hits, 0), "damage", F.bonusDamage(J.get(hits, 0).damage, config.monsters.miranda.assist.slashBonus))
    end
    local critical = J.andThen(J.andThen(not J.test(omitCritical), function()
      return J.method_some(hits, function(h)
        return J.gt(h.damage, 0)
      end)
    end), function()
      return F.criticalAt(s, J.orElse(s.critSerial, function()
        return 0
      end), F.effectiveRate(e, "critical", (function()
        if J.test(J.gt(reprisalPierce, 0)) then
          return 100
        else
          return J.add(J.add(F.actionCritical(s, e), bloodBonus), (function()
            if J.test(exposed) then
              return J.orElse(perks.criticalPursuit, function()
                return 0
              end)
            else
              return 0
            end
          end)())
        end
      end)()))
    end)
    if J.test(critical) then
      local base = 0
      for _, _t14 in J.iter(hits) do
        local hit = _t14
        local before = J.Math_round(J.mul(base, F.criticalScale(s)))
        base = J.add(base, hit.damage)
        J.set(hit, "damage", J.sub(J.Math_round(J.mul(base, F.criticalScale(s))), before))
        J.set(hit, "critical", J.gt(hit.damage, 0))
      end
    end
    if J.test(J.andThen(melee, function()
      return weapon == "moonGreatsword"
    end)) then
      local blade = J.method_shift(hits)
      do
        local _ = J.method_unshift(hits, table.unpack(J.concat(J.method_map(J.method_reverse(F.splitDamage(blade.damage, 3)), function(damage)
          return (function()
            local result = {}
            J.copyInto(result, blade)
            result.damage = damage
            return result
          end)()
        end))))
      end
    end
    local gun = (function()
      if J.test(J.get(J.get(hits, 0), "element") == "physical") then
        return F.rangedWeapon(s)
      else
        return J.null
      end
    end)()
    if J.test(gun) then
      local impact = J.method_shift(hits)
      local shots = rules.gunShots(gun.id)
      local burst = J.method_reverse(F.splitDamage(impact.damage, shots))
      do
        local _ = J.method_unshift(hits, table.unpack(J.concat(J.method_map(burst, function(damage)
          return (function()
            local result = {}
            J.copyInto(result, impact)
            result.damage = damage
            result.shot = true
            return result
          end)()
        end))))
      end
    end
    if J.test(J.andThen(J.andThen(J.andThen(not J.test(r), function()
      return mode == "magic"
    end), function()
      return J.gt(J.get(seq, "length"), 1)
    end), function()
      return J.get(counts, J.get(seq, 0)) == J.get(seq, "length")
    end)) then
      local neutralTarget = (function()
        local result = {}
        J.copyInto(result, e)
        result.weakness = "none"
        return result
      end)()
      local prior = F.preview(s, neutralTarget, elementMode, J.method_slice(picked, 0, -J.num(1)), true, false, true, 0, omitCritical)
      local previous = J.method_reduce(prior, function(sum, h)
        return J.add(sum, (function()
          if J.test(J.andThen(h.element == "physical", function()
            return not J.test(h.spellContact)
          end)) then
            return 0
          else
            return h.damage
          end
        end)())
      end, 0)
      local budget = J.method_reduce(hits, function(sum, h)
        return J.add(sum, h.damage)
      end, 0)
      local bonuses = config.skills.magic.weaknessBonuses
      local priorWeak = J.add(previous, J.Math_floor(J.div(J.mul(previous, J.get(bonuses, J.sub(J.get(seq, "length"), 2))), 100)))
      local weakFloor = J.Math_ceil(J.div(J.mul(J.add(priorWeak, J.Math_ceil(J.mul(priorWeak, 0.2))), 100), J.add(100, J.get(bonuses, J.sub(J.get(seq, "length"), 1)))))
      local target = J.Math_max(budget, J.add(previous, J.Math_max(1, J.Math_ceil(J.mul(previous, 0.2)))), weakFloor)
      if J.test(sameColor) then
        local single = (function()
          if J.test(J.get(seq, "length") == 2) then
            return prior
          else
            return F.preview(s, neutralTarget, elementMode, J.method_slice(picked, 0, 1), true, false, true, 0, omitCritical)
          end
        end)()
        local opener = J.method_find(single, function(hit)
          return hit.element == J.get(seq, 0)
        end)
        local remainder = J.Math_max(J.get(hits, "length"), J.sub(target, opener.damage))
        do
          local _ = J.method_forEach(F.splitDamage(remainder, J.get(hits, "length")), function(damage, i)
            J.set(J.get(hits, i), "damage", damage)
          end)
        end
        local _ = J.method_unshift(hits, opener)
      elseif J.test(J.lt(budget, target)) then
        do
          local _ = J.method_forEach(F.splitDamage(target, J.get(hits, "length")), function(damage, i)
            J.set(J.get(hits, i), "damage", damage)
          end)
        end
      end
    end
    if J.test(J.andThen(J.andThen(not J.test(r), function()
      return gift
    end), function()
      return not J.test(sameColor)
    end)) then
      local first = J.method_findIndex(hits, function(h)
        return h.element ~= "physical"
      end)
      local body = J.method_slice(hits, first)
      local budget = J.method_reduce(body, function(sum, h)
        return J.add(sum, h.damage)
      end, 0)
      local positive = J.get(J.method_filter(body, function(h)
        return J.gt(h.damage, 0)
      end), "length")
      local spare = J.sub(budget, positive)
      local damage = (function()
        if J.test(budget) then
          return J.Math_max(1, J.Math_min(spare, J.Math_round(J.mul(budget, J.Math_min(0.25, J.div(1, J.add(J.get(body, "length"), 1)))))))
        else
          return 0
        end
      end)()
      local share = J.Math_min(spare, damage)
      local weight = 0
      local deducted = 0
      for _, _t17 in J.iter(body) do
        local h = _t17
        weight = J.add(weight, J.Math_max(0, J.sub(h.damage, 1)))
        local next = (function()
          if J.test(spare) then
            return J.Math_round(J.div(J.mul(weight, share), spare))
          else
            return 0
          end
        end)()
        J.set(h, "damage", J.sub(h.damage, J.sub(next, deducted)))
        deducted = next
      end
      do
        local _ = J.method_splice(hits, first, 0, (function()
          local result = {}
          result.element = J.get(seq, 0)
          result.damage = damage
          J.copyInto(result, (function()
            if J.test(J.andThen(critical, function()
              return damage
            end)) then
              return {critical = true}
            else
              return {}
            end
          end)())
          return result
        end)())
      end
    end
    if J.test(J.andThen(J.get(r, "id") == "cure", function()
      return J.gt(paidCount, 1)
    end)) then
      local paid = J.method_splice(hits, -J.num(paidCount))
      do
        local _ = J.method_push(hits, (function()
          local result = {}
          J.copyInto(result, J.get(paid, 0))
          result.damage = J.method_reduce(paid, function(sum, hit)
            return J.add(sum, hit.damage)
          end, 0)
          J.copyInto(result, (function()
            if J.test(critical) then
              return {
                critical = J.method_some(paid, function(hit)
                  return hit.critical
                end)
              }
            else
              return {}
            end
          end)())
          return result
        end)())
      end
    end
    if J.test(J.orElse(J.get(r, "id") == "awakening", function()
      return J.get(r, "id") == "glacier"
    end)) then
      local paid = J.method_splice(hits, -J.num(paidCount))
      local total = J.method_reduce(paid, function(sum, hit)
        return J.add(sum, hit.damage)
      end, 0)
      local contacts = rules.spellContacts(r, seq)
      local budget = (function()
        if J.test(J.gt(total, 0)) then
          return J.Math_max(J.get(contacts, "length"), total)
        else
          return 0
        end
      end)()
      local parts = (function()
        if J.test(r.id == "glacier") then
          return F.glacierDamage(budget, J.get(contacts, "length"))
        else
          return F.splitDamage(budget, J.get(contacts, "length"))
        end
      end)()
      do
        local _ = J.method_forEach(contacts, function(element, i)
          return J.method_push(hits, (function()
            local result = {}
            J.copyInto(result, J.get(paid, 0))
            result.element = element
            result.damage = J.get(parts, i)
            return result
          end)())
        end)
      end
    end
    if J.test(J.gt(spearCount, 1)) then
      local impact = J.method_pop(hits)
      for _, _t21 in J.iter(F.splitDamage(impact.damage, spearCount)) do
        local damage = _t21
        do
          local _ = J.method_push(hits, (function()
            local result = {}
            J.copyInto(result, impact)
            result.damage = damage
            return result
          end)())
        end
      end
    end
    local threshold = J.div(J.coalesce(e.maxHp, function()
      return e.hp
    end), 2)
    local execution = (function()
      if J.test(J.andThen(J.get(r, "selfHighBonus"), function()
        return J.ge(s.hp, J.div(vitality.limit(s), 2))
      end)) then
        return J.div(r.selfHighBonus, 100)
      else
        return (function()
          if J.test(J.andThen(J.get(r, "selfLowBonus"), function()
            return J.le(s.hp, J.div(vitality.limit(s), 2))
          end)) then
            return J.div(r.selfLowBonus, 100)
          else
            return (function()
              if J.test(J.andThen(J.get(r, "execute"), function()
                return (function()
                  if J.test(r.strictExecute) then
                    return J.lt(e.hp, threshold)
                  else
                    return J.le(e.hp, threshold)
                  end
                end)()
              end)) then
                return r.execute
              else
                return (function()
                  if J.test(J.andThen(J.get(r, "aboveBonus"), function()
                    return J.ge(e.hp, threshold)
                  end)) then
                    return J.div(r.aboveBonus, 100)
                  else
                    return 0
                  end
                end)()
              end
            end)()
          end
        end)()
      end
    end)()
    local charge = (function()
      if J.test(J.andThen(J.get(r, "chargeBonus"), function()
        return J.orElse(J.orElse(stance == "guard", function()
          return stance == "charge"
        end), function()
          return stance == "lockedCharge"
        end)
      end)) then
        return J.div(r.chargeBonus, 100)
      else
        return 0
      end
    end)()
    if J.test(J.orElse(execution, function()
      return charge
    end)) then
      local spellHits = J.method_filter(hits, function(hit)
        return J.orElse(hit.element ~= "physical", function()
          return hit.spellContact
        end)
      end)
      local body = (function()
        if J.test(J.andThen(gift, function()
          return J.gt(J.get(spellHits, "length"), 1)
        end)) then
          return J.method_slice(spellHits, 1)
        else
          return spellHits
        end
      end)()
      local bodyDamage = J.method_reduce(body, function(n, hit)
        return J.add(n, hit.damage)
      end, 0)
      local total = bodyDamage
      local bonus = J.Math_round(J.mul(total, J.sub(J.mul(J.add(1, execution), J.add(1, charge)), 1)))
      local accumulated = 0
      local assigned = 0
      for _, _t23 in J.iter(body) do
        local hit = _t23
        accumulated = J.add(accumulated, hit.damage)
        local share = (function()
          if J.test(bodyDamage) then
            return J.Math_round(J.div(J.mul(bonus, accumulated), bodyDamage))
          else
            return 0
          end
        end)()
        if J.test(J.andThen(J.gt(charge, 0), function()
          return J.gt(share, assigned)
        end)) then
          J.set(hit, "chargeBoost", true)
        end
        J.set(hit, "damage", J.add(hit.damage, J.sub(share, assigned)))
        assigned = share
      end
    end
    if J.test(J.andThen(J.get(r, "id") == "bloodBloom", function()
      return paidCount == 2
    end)) then
      local orb = J.method_at(hits, -J.num(2))
      local thorns = J.method_at(hits, -J.num(1))
      local sum = J.add(orb.damage, thorns.damage)
      if J.test(J.andThen(J.gt(orb.damage, 0), function()
        return J.gt(thorns.damage, 0)
      end)) then
        J.set(orb, "damage", J.Math_max(1, J.Math_round(J.mul(sum, rules.darkArtShare))))
        J.set(thorns, "damage", J.sub(sum, orb.damage))
      end
    end
    if J.test(J.get(r, "doubleRate")) then
      local i = 0
      while J.test(J.lt(i, paidCount)) do
        do
          local hit = J.get(hits, J.add(J.sub(J.get(hits, "length"), paidCount), i))
          if J.test(J.lt(F.spellRoll(s, owner, J.add(29877, J.mul(i, 593))), J.div(r.doubleRate, 100))) then
            J.set(hit, "damage", J.mul(hit.damage, 2))
            J.set(hit, "doubled", true)
          end
        end
        i = J.add(i, 1)
      end
    end
    local weakElement = J.orElse(e.weakness, function()
      return J.get(F.weakness, e.type)
    end)
    local weakCount = J.orElse(J.orElse(J.get(counts, weakElement), function()
      return J.Number(transform == weakElement)
    end), function()
      return (function()
        if J.test(J.andThen(J.orElse(J.get((function()
          local obj = hits
          if J.present(obj) then
            return J.method_at(obj, -J.num(1))
          end
        end)(), "gearElement"), function()
          return J.get((function()
            local obj = hits
            if J.present(obj) then
              return J.method_at(obj, -J.num(1))
            end
          end)(), "spear")
        end), function()
          return J.method_at(hits, -J.num(1)).element == weakElement
        end)) then
          return 1
        else
          return 0
        end
      end)()
    end)
    local percent = J.get(config.skills.magic.weaknessBonuses, J.sub(weakCount, 1))
    if J.test(percent) then
      local base = 0
      local granted = 0
      for _, _t30 in J.iter(hits) do
        local hit = _t30
        if not J.test(hit.element ~= weakElement) then
          if J.test(J.andThen(J.andThen(gift, function()
            return r
          end), function()
            return hit == J.get(hits, 0)
          end)) then
            J.set(hit, "damage", J.add(hit.damage, J.Math_floor(J.div(J.mul(hit.damage, J.get(config.skills.magic.weaknessBonuses, 0)), 100))))
            J.set(hit, "weak", true)
          else
            base = J.add(base, hit.damage)
            do
              local bonus = J.Math_floor(J.div(J.mul(base, percent), 100))
              J.set(hit, "damage", J.add(hit.damage, J.sub(bonus, granted)))
              J.set(hit, "weak", true)
              granted = bonus
            end
          end
        end
      end
    end
    local powerRelay = (function()
      if J.test(relay) then
        return J.add((function()
          if J.test(relay.effect == "power") then
            return relay.value
          else
            return 0
          end
        end)(), J.orElse(perks.relayPower, function()
          return 0
        end))
      else
        return 0
      end
    end)()
    if J.test(offensive) then
      powerRelay = J.add(powerRelay, J.orElse(owner.nextSpell, function()
        return 0
      end))
      if J.test(J.andThen(J.gt(owner.cinderTurns, 0), function()
        return J.get(seq, 0) == "fire"
      end)) then
        powerRelay = J.add(powerRelay, treasure.book("cinder").auraValue)
      end
      if J.test(J.andThen(J.gt(owner.infernoCrownTurns, 0), function()
        return J.method_includes(J.array({"fire", "dark"}), J.get(seq, 0))
      end)) then
        powerRelay = J.add(powerRelay, treasure.book("infernoCrown").auraValue)
      end
    end
    if J.test(powerRelay) then
      local body = J.method_slice(J.method_filter(hits, function(h)
        return J.orElse(h.element ~= "physical", function()
          return h.spellContact
        end)
      end), (function()
        if J.test(gift) then
          return 1
        else
          return 0
        end
      end)())
      local attackRelay = (function()
        if J.test(J.andThen(J.get(source, "id") == "rime", function()
          return J.get(relay, "effect") == "power"
        end)) then
          return relay.value
        else
          return 0
        end
      end)()
      local base = 0
      local assigned = 0
      local opening = 0
      for _, _t38 in J.iter((function()
        if J.test(attackRelay) then
          return hits
        else
          return body
        end
      end)()) do
        local h = _t38
        if J.test(J.andThen(attackRelay, function()
          return not J.test(J.method_includes(body, h))
        end)) then
          opening = J.add(opening, h.damage)
        else
          base = J.add(base, h.damage)
        end
        do
          local bonus = J.Math_round(J.div(J.add(J.mul(base, powerRelay), J.mul(opening, attackRelay)), 100))
          J.set(h, "damage", J.add(h.damage, J.sub(bonus, assigned)))
          assigned = bonus
        end
      end
    end
    if J.test(extraThunder) then
      local thunder = treasure.book("hongDing")
      local copy = F.elementalHits(s, e, "magic", thunder.sequence, rules.orbCounts(thunder.sequence), thunder)
      local weak = J.orElse(e.weakness, function()
        return J.get(F.weakness, e.type)
      end)
      local factor = (function()
        if J.test(weak == "lightning") then
          return J.add(1, J.div(J.get(config.skills.magic.weaknessBonuses, 2), 100))
        else
          return 1
        end
      end)()
      for _, _t43 in J.iter(copy) do
        local h = _t43
        do
          local _ = J.method_push(hits, (function()
            local result = {}
            J.copyInto(result, h)
            result.relayHit = true
            result.thunder = true
            result.damage = F.scaledDamage(h.damage, J.mul(incoming, factor))
            return result
          end)())
        end
      end
    end
    if J.test(J.andThen(J.get(r, "lifeRate"), function()
      return e.type ~= "ashMabel"
    end)) then
      local amount = J.Math_floor(J.div(J.mul((function()
        if J.test(r.lifeSelf) then
          return s.hp
        else
          return e.hp
        end
      end)(), r.lifeRate), 100))
      do
        local _ = J.method_push(hits, {
          element = J.get(r.sequence, 0),
          lifeHit = true,
          damage = J.Math_min(amount, J.coalesce(r.lifeCap, function()
            return amount
          end))
        })
      end
    end
    local repeatSpell = J.andThen(J.andThen(not J.test(rankBaseline), function()
      return J.gt(J.get(r, "recastRate"), 0)
    end), function()
      return J.lt(F.spellRoll(s, owner, 41325), J.div(r.recastRate, 100))
    end)
    if J.test(J.andThen(not J.test(rankBaseline), function()
      return J.get(relay, "effect") == "hit"
    end)) then
      local last = J.method_at(hits, -J.num(1))
      if J.test(J.andThen(J.andThen(last, function()
        return J.gt(last.damage, 0)
      end), function()
        return J.orElse(last.element ~= "physical", function()
          return last.spellContact
        end)
      end)) then
        do
          local i = 0
          while J.test(J.lt(i, relay.value)) do
            do
              local _ = J.method_push(hits, (function()
                local result = {}
                J.copyInto(result, last)
                result.relayHit = true
                return result
              end)())
            end
            i = J.add(i, 1)
          end
        end
      end
    end
    if J.test(repeatSpell) then
      local copy = J.method_slice(J.method_filter(hits, function(h)
        return J.andThen(J.orElse(h.element ~= "physical", function()
          return h.spellContact
        end), function()
          return not J.test(h.relayHit)
        end)
      end), (function()
        if J.test(gift) then
          return 1
        else
          return 0
        end
      end)())
      for _, _t47 in J.iter(copy) do
        local h = _t47
        do
          local _ = J.method_push(hits, (function()
            local result = {}
            J.copyInto(result, h)
            result.recast = true
            return result
          end)())
        end
      end
    end
    local gearRate = 0
    if J.test(J.andThen(not J.test(rankBaseline), function()
      return J.orElse(J.get(seq, "length"), function()
        return mode == "slash"
      end)
    end)) then
      local penalty = (function()
        if J.test(J.get(seq, "length")) then
          return J.Math_max(J.orElse(w.silence, function()
            return 0
          end), (function()
            if J.test(perks.goatPact) then
              return openingRing.spellPenalty
            else
              return 0
            end
          end)())
        else
          return 0
        end
      end)()
      local school = J.add(J.add(J.add(J.add(J.add(J.orElse(w.magic, function()
        return 0
      end), (function()
        if J.test(counts.dark) then
          return J.orElse(w.darkSpell, function()
            return 0
          end)
        else
          return 0
        end
      end)()), (function()
        if J.test(counts.fire) then
          return J.orElse(w.fire, function()
            return 0
          end)
        else
          return 0
        end
      end)()), (function()
        if J.test(counts.light) then
          return J.orElse(w.light, function()
            return 0
          end)
        else
          return 0
        end
      end)()), (function()
        if J.test(J.orElse(counts.light, function()
          return counts.dark
        end)) then
          return J.orElse(w.twilight, function()
            return 0
          end)
        else
          return 0
        end
      end)()), (function()
        if J.test(counts.ice) then
          return J.add(J.orElse(w.ice, function()
            return 0
          end), J.orElse(J.get(J.get((function()
            local obj = F.gearById
            if J.present(obj) then
              return J.method_get(obj, J.get(J.get(s, "equipped"), "head"))
            end
          end)(), "traits"), "ice"), function()
            return 0
          end))
        else
          return 0
        end
      end)())
      local singleBonus = (function()
        if J.test(J.andThen(J.get(seq, "length") == 1, function()
          return perks.kingSorcery
        end)) then
          return J.orElse(J.get(J.get((function()
            local obj = F.gearById
            if J.present(obj) then
              return J.method_get(obj, s.equipped.ring)
            end
          end)(), "traits"), "singleSpell"), function()
            return 0
          end)
        else
          return 0
        end
      end)()
      local spellBonus = J.add(J.add(J.add(J.add(J.add(J.add(school, F.stanceBonus(s, e)), singleBonus), J.orElse(perks.kingSorcery, function()
        return 0
      end)), J.orElse(perks.nightSky, function()
        return 0
      end)), J.orElse(perks.spellBoost, function()
        return 0
      end)), (function()
        if J.test(J.ge(J.get(seq, "length"), 2)) then
          return J.orElse(perks.multiSpell, function()
            return 0
          end)
        else
          return 0
        end
      end)())
      local rate = J.add(J.add(J.orElse(perks.bloodTrade, function()
        return 0
      end), (function()
        if J.test(J.get(seq, "length")) then
          return spellBonus
        else
          return 0
        end
      end)()), quillBonus)
      if J.test(J.get(seq, "length")) then
        gearRate = J.sub(J.div(J.mul(J.add(J.add(100, rate), bodyBonus), J.sub(100, penalty)), 100), 100)
      end
      if J.test(J.orElse(rate, function()
        return penalty
      end)) then
        do
          local subtotal = 0
          local applied = 0
          for _, _t49 in J.iter(hits) do
            local hit = _t49
            if not J.test(J.orElse(J.le(hit.damage, 0), function()
              return hit.lifeHit
            end)) then
              subtotal = J.add(subtotal, hit.damage)
              do
                local target = J.Math_max(1, J.Math_round(J.div(J.mul(J.mul(subtotal, J.add(100, rate)), J.sub(100, penalty)), 10000)))
                J.set(hit, "damage", J.sub(target, applied))
                applied = target
              end
            end
          end
        end
      end
    end
    if J.test(not J.test(rankBaseline)) then
      local _ = F.resistContacts(e, hits)
    end
    if J.test(J.andThen(J.andThen(J.andThen(not J.test(rankBaseline), function()
      return mode == "slash"
    end), function()
      return not J.test(J.get(seq, "length"))
    end), function()
      return perks.kingSorcery ~= nil
    end)) then
      local penalty = J.orElse(J.get(J.get((function()
        local obj = F.gearById
        if J.present(obj) then
          return J.method_get(obj, s.equipped.ring)
        end
      end)(), "traits"), "normalGunPenalty"), function()
        return 0
      end)
      local subtotal = 0
      local assigned = 0
      for _, _t52 in J.iter(hits) do
        local hit = _t52
        if not J.test(J.orElse(J.le(hit.damage, 0), function()
          return hit.lifeHit
        end)) then
          subtotal = J.add(subtotal, hit.damage)
          do
            local target = F.normalGunDamage(subtotal, penalty)
            J.set(hit, "damage", J.sub(target, assigned))
            assigned = target
          end
        end
      end
    end
    if J.test(damageOnly) then
      return hits
    end
    local cap = config.orbDamageCap
    if J.test(J.andThen(J.get(seq, "length"), function()
      return J.gt(cap, 0)
    end)) then
      local elements = J.method_filter(hits, function(hit)
        return J.orElse(hit.element ~= "physical", function()
          return hit.spellContact
        end)
      end)
      local sum = J.method_reduce(elements, function(n, h)
        return J.add(n, h.damage)
      end, 0)
      if J.test(J.gt(sum, cap)) then
        do
          local available = cap
          local uncapped = sum
          if J.test(gift) then
            local first = J.method_shift(elements)
            uncapped = J.sub(uncapped, first.damage)
            local reserve = (function()
              if J.test(J.andThen(J.get(r, "id") == "glacier", function()
                return J.gt(cap, J.get(elements, "length"))
              end)) then
                return J.get(elements, "length")
              else
                return 0
              end
            end)()
            J.set(first, "damage", J.Math_min(first.damage, J.sub(cap, reserve)))
            available = J.sub(available, first.damage)
          end
          if J.test(J.get(r, "id") == "glacier") then
            local parts = F.glacierDamage(available, J.get(elements, "length"))
            do
              local _ = J.method_forEach(elements, function(hit, i)
                J.set(hit, "damage", J.get(parts, i))
              end)
            end
          else
            do
              local original = 0
              local assigned = 0
              for _, _t57 in J.iter(elements) do
                local hit = _t57
                original = J.add(original, hit.damage)
                local share = (function()
                  if J.test(uncapped) then
                    return J.Math_round(J.div(J.mul(original, available), uncapped))
                  else
                    return 0
                  end
                end)()
                J.set(hit, "damage", J.sub(share, assigned))
                assigned = share
              end
            end
          end
        end
      end
    end
    local soulFallen = F.soulGroup(s, e, host, r, elementMode, picked, hits, paidCount, omitCritical)
    local touchesHost = J.andThen(soulFallen, function()
      return J.method_some(hits, function(h)
        return (function()
          local obj = J.get(h, "soulOthers")
          if J.present(obj) then
            return J.method_some(obj, function(v)
              return J.andThen(v.id == host.type, function()
                return J.gt(v.damage, 0)
              end)
            end)
          end
        end)()
      end)
    end)
    local armed = J.orElse(J.andThen(J.gt(F.ashCounterTurns(e), 0), function()
      return J.method_some(hits, function(hit)
        return J.gt(hit.damage, 0)
      end)
    end), function()
      return J.andThen(touchesHost, function()
        return J.gt(F.ashCounterTurns(host), 0)
      end)
    end)
    local floor = J.Math_max(minimumHp, J.Number(not J.test(not J.test(armed))), F.mirrorHealthFloor(e))
    local pulseCount = (function()
      if J.test(J.get(r, "echoTurns")) then
        return J.get(rules.spellContacts(r, seq), "length")
      else
        return 0
      end
    end)()
    local wheelCharge = (function()
      if J.test(pulseCount) then
        return J.Math_round(J.div(J.method_reduce(J.method_slice(hits, -J.num(pulseCount)), function(sum, h)
          return J.add(sum, h.damage)
        end, 0), pulseCount))
      else
        return 0
      end
    end)()
    local bleed = (function()
      if J.test(J.andThen(J.andThen(J.andThen(mode == "slash", function()
        return w.bleed
      end), function()
        return J.lt(F.resistance(e, "bleed"), 100)
      end), function()
        return J.lt(F.weaponRoll(s, owner, 10150), J.div(w.bleed, 100))
      end)) then
        return w.bleedCap
      else
        return 0
      end
    end)()
    local curse = (function()
      if J.test(J.andThen(J.andThen(mode == "slash", function()
        return w.curse
      end), function()
        return J.lt(F.weaponRoll(s, owner, 8481), J.div(w.curse, 100))
      end)) then
        return (function()
          if J.test(J.lt(F.weaponRoll(s, owner, 10625), 0.5)) then
            return "shred"
          else
            return "fragile"
          end
        end)()
      else
        return J.null
      end
    end)()
    if J.test(J.andThen(J.orElse(bleed, function()
      return J.gt(e.bleedTurns, 0)
    end), function()
      return owner.wineTurn ~= "ready"
    end)) then
      local _ = J.method_push(hits, F.bleedContact(e, J.orElse(bleed, function()
        return e.bleedCap
      end), (function()
        if J.test(bleed) then
          return J.coalesce(w.bleedPercent, function()
            return 2
          end)
        else
          return e.bleedPercent
        end
      end)()))
    end
    local burn = F.resolveBurn(s, e, owner, mode, w, r, cut, gearRate)
    local burnDamage = burn.damage
    if J.test(J.andThen(burnDamage, function()
      return owner.wineTurn ~= "ready"
    end)) then
      local _ = J.method_push(hits, {
        element = "fire",
        burn = true,
        damage = burnDamage
      })
    end
    local ground = F.persistentFire(s, e, r, gearRate)
    local groundAmount = J.orElse(J.get(ground, "damage"), function()
      return 0
    end)
    if J.test(J.andThen(ground, function()
      return owner.wineTurn ~= "ready"
    end)) then
      local _ = J.method_push(hits, ground)
    end
    local damaging = J.method_some(hits, function(hit)
      return J.gt(hit.damage, 0)
    end)
    local soulArrowContacts = (function()
      if J.test(J.andThen(exposed, function()
        return J.method_includes(rules.soulArrowBooks, J.get(r, "id"))
      end)) then
        return paidCount
      else
        return 0
      end
    end)()
    local ward = F.settleAttackContacts(s, e, hits, not J.test(not J.test(J.get(seq, "length"))), floor, soulArrowContacts)
    local damageBlock
    local aliveHp = e.hp
    do
      local i = 0
      while J.test(J.lt(i, J.get(hits, "length"))) do
        if J.test(J.andThen(J.le(aliveHp, 0), function()
          return J.orElse(J.orElse(J.get(hits, i).gearRepeat, function()
            return J.get(hits, i).gearElement
          end), function()
            return J.get(hits, i).spear
          end)
        end)) then
          J.set(hits, "length", i)
          break
        end
        aliveHp = J.sub(aliveHp, J.get(hits, i).damage)
        i = J.add(i, 1)
      end
    end
    local gearCut = (function()
      if J.test(J.get((function()
        local obj = hits
        if J.present(obj) then
          return J.method_at(obj, -J.num(1))
        end
      end)(), "gearElement")) then
        return J.method_at(hits, -J.num(1))
      else
        return J.null
      end
    end)()
    local gearWound = (function()
      if J.test(J.andThen(J.andThen(J.andThen(gearCut, function()
        return gearCut.element == weakElement
      end), function()
        return J.gt(gearCut.damage, J.orElse(gearCut.echoDamage, function()
          return 0
        end))
      end), function()
        return J.gt(aliveHp, 0)
      end)) then
        return rules.slashGear.weakWound
      else
        return 0
      end
    end)()
    if J.test(J.andThen(damaging, function()
      return not J.test(J.method_some(hits, function(hit)
        return J.gt(hit.damage, 0)
      end))
    end)) then
      if J.test(e.mirrorsLeft) then
        damageBlock = "mirrorGuardActive"
      elseif J.test(J.andThen(ward, function()
        return J.le(e.hp, ward)
      end)) then
        damageBlock = "orbWardActive"
      end
    end
    local monster = J.get(config.monsters, e.type)
    local selectedArt = (function()
      if J.test(F.owlDuel(e)) then
        return F.owlArt(e.stanceStep)
      else
        return rules.enemyAttackArt(monster, stance, J.get(move, "attackArt"))
      end
    end)()
    local verdict = J.andThen(selectedArt == "executionVerdict", function()
      return J.orElse(J.orElse(stance == "verdict", function()
        return J.get(move, "attackArt") == "executionVerdict"
      end), function()
        return not J.test(rules.passiveStance(stance))
      end)
    end)
    local axe = selectedArt == "mirandaAxe"
    local extra = J.andThen(not J.test(supplyTurn), function()
      return J.orElse(host, function()
        return e
      end).wineTurn == "ready"
    end)
    local purified = J.andThen(not J.test(not J.test(J.get(r, "purify"))), function()
      return J.orElse(J.orElse(J.gt(e.slowTurns, 0), function()
        return not J.test(not J.test(e.dreamWeakened))
      end), function()
        return J.gt(e.slashSealTurns, 0)
      end)
    end)
    local preempt = J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(axe, function()
      return J.gt(e.slowTurns, 0)
    end), function()
      return not J.test(purified)
    end), function()
      return not J.test(extra)
    end), function()
      return not J.test(exposed)
    end), function()
      return not J.test(rules.passiveStance(stance))
    end)
    local opening = (function()
      if J.test(J.orElse(host, function()
        return exposed
      end)) then
        return 0
      else
        return (function()
          if J.test(preempt) then
            return 1
          else
            return F.openingLeft(e)
          end
        end)()
      end
    end)()
    local openingArt = (function()
      if J.test(J.andThen(opening, function()
        return guardReaction
      end)) then
        return rules.enemyAttackArt(monster, plannedStance, J.get(plannedMove, "attackArt"))
      else
        return nil
      end
    end)()
    local _t63 = (function()
      if J.test(axe) then
        return F.mirandaAxeDamage(s, e, J.coalesce(J.get(move, "power"), function()
          return 1
        end), false, J.andThen(pass, function()
          return J.orElse(defending, function()
            return dodged
          end)
        end), (function()
          if J.test(preempt) then
            return J.null
          else
            return r
          end
        end)())
      else
        return {damage = 0, critical = false}
      end
    end)()
    local axeDamage = J.get(_t63, "damage")
    local axeCritical = J.get(_t63, "critical")
    local total = J.method_reduce(hits, function(n, h)
      return J.add(n, h.damage)
    end, 0)
    local rawFirst = (function()
      if J.test(J.andThen(opening, function()
        return axe
      end)) then
        return F.landedHit(s, F.reducedDamage(axeDamage, J.orElse(s.nextDamageReduction, function()
          return 0
        end))).damage
      else
        return F.openingDamage(s, e, opening)
      end
    end)()
    local fullGuard = J.andThen(defending, function()
      return actionRate == 100
    end)
    local protectedNow = J.gt(owner.immuneTurns, 0)
    local openingTaken = (function()
      if J.test(J.orElse(dodged, function()
        return fullGuard
      end)) then
        return 0
      else
        return (function()
          if J.test(J.andThen(defending, function()
            return rawFirst
          end)) then
            return J.Math_max(opening, J.Math_floor(J.div(J.mul(rawFirst, J.sub(100, actionRate)), 100)))
          else
            return rawFirst
          end
        end)()
      end
    end)()
    local first = (function()
      if J.test(protectedNow) then
        return 0
      else
        return F.protection(owner, e, openingTaken, J.null)
      end
    end)()
    if J.test(J.andThen(J.gt(first, 0), function()
      return J.get(J.get(owner, "wallLayers"), "length")
    end)) then
      local amount = first
      first = 0
      local i = 0
      while J.test(J.lt(i, opening)) do
        if J.test(not J.test(F.wallBlocks(s, owner, J.null, J.add(256, i)))) then
          first = J.add(first, J.add(J.Math_floor(J.div(amount, opening)), J.Number(J.lt(i, J.rem(amount, opening)))))
        end
        i = J.add(i, 1)
      end
    end
    local openingBlocked = J.andThen(J.gt(opening, 0), function()
      return J.orElse(J.andThen(J.andThen(J.gt(openingTaken, 0), function()
        return not J.test(protectedNow)
      end), function()
        return first == 0
      end), function()
        return (function()
          if J.test(axe) then
            return J.le(F.reducedDamage(axeDamage, J.orElse(s.nextDamageReduction, function()
              return 0
            end)), 0)
          else
            return F.openingContact(s, e, (function()
              if J.test(opening == 1) then
                return s.nextDamageReduction
              else
                return 0
              end
            end)()).blocked
          end
        end)()
      end)
    end)
    local nextAttackBonus = (function()
      if J.test(J.andThen(J.get(r, "choiceRate"), function()
        return not J.test(choiceRefund)
      end)) then
        return 100
      else
        return J.coalesce(J.get(r, "nextAttackBonus"), function()
          return (function()
            if J.test(J.method_some(hits, function(h)
              return not J.test(h.burn)
            end)) then
              return 0
            else
              return J.orElse(s.nextAttackBonus, function()
                return 0
              end)
            end
          end)()
        end)
      end
    end)()
    local nextDamageReduction = J.Math_max(J.orElse(J.get(r, "nextDamageReduction"), function()
      return 0
    end), J.orElse(J.get(cut, "nextDamageReduction"), function()
      return 0
    end), (function()
      if J.test(J.andThen(opening, function()
        return not J.test(dodged)
      end)) then
        return 0
      else
        return J.orElse(s.nextDamageReduction, function()
          return 0
        end)
      end
    end)())
    local castGuard = (function()
      if J.test(J.orElse(J.orElse(J.get(r, "reviewed"), function()
        return bannerCast
      end), function()
        return J.get(r, "reductionTurns")
      end)) then
        return 1
      else
        return J.coalesce(J.get(r, "guard"), function()
          return (function()
            if J.test(J.andThen(J.andThen(counts.ice, function()
              return not J.test(J.get(cut, "nextDamageReduction"))
            end), function()
              return J.get(r, "nextDamageReduction") == nil
            end)) then
              return J.Math_max(0.4, J.sub(1, J.mul(0.2, counts.ice)))
            else
              return 1
            end
          end)()
        end)
      end
    end)()
    local guard = J.Math_min(castGuard, J.coalesce(owner.soulShieldGuard, function()
      return 1
    end))
    local round = J.add(J.orElse(J.orElse(host, function()
      return e
    end).rounds, function()
      return 0
    end), 1)
    local collapse = not J.test(not J.test(armed))
    local controlled = J.andThen(not J.test(not J.test(J.get(monster, "bossMoves"))), function()
      return not J.test(not J.test(monster.resistance))
    end)
    local canDisable = J.andThen(J.andThen(J.andThen(not J.test(exposed), function()
      return not J.test(e.controlRest)
    end), function()
      return e.type ~= "ashMabel"
    end), function()
      return not J.test(J.method_includes(J.array({
        "lockedCharge",
        "ritual",
        "finale"
      }), stance))
    end)
    local spellStun = J.andThen(canDisable, function()
      return J.orElse(J.andThen(J.gt(J.get(r, "stunChance"), 0), function()
        return J.lt(F.spellRoll(s, owner, 6186), J.div(F.effectiveRate(e, "stun", r.stunChance), 100))
      end), function()
        return J.andThen(J.andThen(J.andThen(not J.test(pass), function()
          return J.method_some(hits, function(h)
            return J.gt(h.damage, 0)
          end)
        end), function()
          return J.gt(F.weaponTraits(s).stun, 0)
        end), function()
          return J.lt(F.weaponRoll(s, owner, 10273), J.div(F.effectiveRate(e, "stun", F.weaponTraits(s).stun), 100))
        end)
      end)
    end)
    local paralyze = J.orElse(J.get(r, "paralyzeRate"), function()
      return (function()
        if J.test(J.gt(e.paralyzeTurns, 0)) then
          return e.paralyzeRate
        else
          return 0
        end
      end)()
    end)
    local stopped = J.andThen(J.andThen(not J.test(extra), function()
      return not J.test(collapse)
    end), function()
      return J.orElse(spellStun, function()
        return J.andThen(J.andThen(J.orElse(not J.test(controlled), function()
          return canDisable
        end), function()
          return J.gt(paralyze, 0)
        end), function()
          return J.lt(F.spellRoll(s, owner, 18859), J.div(F.effectiveRate(e, "paralyze", paralyze), 100))
        end)
      end)
    end)
    local summoned = (function()
      if J.test(J.andThen(J.andThen(J.andThen(J.andThen(host, function()
        return not J.test(extra)
      end), function()
        return not J.test(collapse)
      end), function()
        return not J.test(J.get(soulFallen, host.type))
      end), function()
        return J.orElse(host ~= e, function()
          return J.lt(total, e.hp)
        end)
      end)) then
        return J.method_filter(F.ashResponse(s, host, round, guard, (function()
          if J.test(J.andThen(e.ashSpirit, function()
            return J.ge(total, e.hp)
          end)) then
            return e.type
          else
            return J.null
          end
        end)(), bannerCast, r, e), function(v)
          return J.andThen(not J.test(J.get(soulFallen, v.id)), function()
            return J.orElse(not J.test(stopped), function()
              return v.id ~= e.type
            end)
          end)
        end)
      else
        return J.array({})
      end
    end)()
    local canAct = J.orElse(J.lt(first, s.hp), function()
      return protectedBefore
    end)
    local reflection = {
      rate = (function()
        if J.test(J.andThen(defending, function()
          return not J.test(collapse)
        end)) then
          return J.orElse(J.get(J.get(treasure.gear(J.get(J.get(s, "equipped"), "armor")), "traits"), "guardReflect"), function()
            return 0
          end)
        else
          return 0
        end
      end)()
    }
    J.set(reflection, "openingSpell", (function()
      if J.test(J.gt(owner.flashCoronaTurns, 0)) then
        return J.Math_min(first, s.hp)
      else
        return 0
      end
    end)())
    J.set(reflection, "first", (function()
      if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.orElse(reflection.rate, function()
        return reflection.openingSpell
      end), function()
        return opening
      end), function()
        return not J.test(protectedNow)
      end), function()
        return not J.test(dodged)
      end), function()
        return canAct
      end)) then
        return J.Math_min(J.add(reflection.openingSpell, J.Math_floor(J.div(J.mul(rawFirst, reflection.rate), 100))), J.Math_max(0, J.sub(J.sub(e.hp, total), J.Math_max(minimumHp, F.mirrorHealthFloor(e)))))
      else
        return 0
      end
    end)())
    if J.test(reflection.first) then
      ward = J.Math_max(0, J.sub(ward, reflection.first))
    end
    local reply = (function()
      if J.test(host) then
        return J.orElse(collapse, function()
          return J.gt(J.get(summoned, "length"), 0)
        end)
      else
        return J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(stopped), function()
          return not J.test(F.needsEncore(e, J.sub(J.sub(e.hp, total), reflection.first)))
        end), function()
          return not J.test(extra)
        end), function()
          return not J.test(preempt)
        end), function()
          return J.lt(J.add(total, reflection.first), J.sub(e.hp, minimumHp))
        end), function()
          return canAct
        end), function()
          return not J.test(exposed)
        end), function()
          return J.orElse(J.orElse(verdict, function()
            return rules.sourceSupport(J.get(move, "attackArt"))
          end), function()
            return not J.test(rules.passiveStance(stance))
          end)
        end)
      end
    end)()
    local attackArt = (function()
      if J.test(host) then
        return nil
      else
        return (function()
          if J.test(J.andThen(J.andThen(e.type == "voltOrb", function()
            return selectedArt == "voltBurst"
          end), function()
            return J.ge(e.hp, F.voltBurstThreshold(e))
          end)) then
            return "eyeBolt"
          else
            return selectedArt
          end
        end)()
      end
    end)()
    local support = J.andThen(reply, function()
      return rules.sourceSupport(J.get(move, "attackArt"))
    end)
    local ownHp = J.sub(J.sub(e.hp, total), reflection.first)
    local selfLoss = (function()
      if J.test(not J.test(support)) then
        return 0
      else
        return (function()
          if J.test(attackArt == "selfBurst") then
            return J.Math_min(ownHp, J.Math_max(1, e.atk))
          else
            return (function()
              if J.test(attackArt == "selfBlade") then
                return ownHp
              else
                return 0
              end
            end)()
          end
        end)()
      end
    end)()
    local selfHeal = (function()
      if J.test(J.andThen(J.andThen(support, function()
        return attackArt == "soulLight"
      end), function()
        return J.get(r, "id") ~= "queenMask"
      end)) then
        return J.Math_min(J.sub(J.orElse(e.maxHp, function()
          return e.hp
        end), ownHp), J.Math_max(1, J.Math_round(J.div(J.mul(e.atk, config.actionFactors.worm.heal), 100))))
      else
        return 0
      end
    end)()
    local detonate = J.andThen(J.andThen(J.andThen(reply, function()
      return J.method_includes(J.array({"burst", "voltBurst"}), attackArt)
    end), function()
      return not J.test(F.bossRotation(e))
    end), function()
      return not J.test(ward)
    end)
    local charged = J.orElse(stance == "charge", function()
      return stance == "lockedCharge"
    end)
    local playerBroken = J.andThen(J.andThen(J.andThen(reply, function()
      return stance == "breaker"
    end), function()
      return not J.test(dodged)
    end), function()
      return J.orElse(J.orElse(defending, function()
        return J.lt(J.get(r, "guard"), 1)
      end), function()
        return J.lt(owner.soulShieldGuard, 1)
      end)
    end)
    local responseScale = J.mul((function()
      if J.test(playerBroken) then
        return config.skills["break"].exposure
      else
        return guard
      end
    end)(), J.coalesce(J.get(move, "power"), function()
      return (function()
        if J.test(charged) then
          return J.div(config.actionFactors.ordinaryCharge.power, 100)
        else
          return 1
        end
      end)()
    end))
    local counter = (function()
      if J.test(reply) then
        return J.Math_floor(J.add(J.mul(F.counterBase(s, e, bannerCast, e.atk, r), responseScale), J.mul(J.div(J.mul(vitality.limit(s), J.orElse(J.get(move, "hpPercent"), function()
          return rules.fieldDefaults.moveHealthDamage
        end)), 100), guard)))
      else
        return 0
      end
    end)()
    if J.test(J.andThen(axe, function()
      return reply
    end)) then
      local hit = (function()
        if J.test(bannerCast) then
          return F.mirandaAxeDamage(s, e, J.coalesce(J.get(move, "power"), function()
            return 1
          end), true, false, r).damage
        else
          return axeDamage
        end
      end)()
      counter = J.Math_floor(J.mul(hit, guard))
    end
    if J.test(J.andThen(J.andThen(J.andThen(e.dreamWeakened, function()
      return not J.test(purified)
    end), function()
      return reply
    end), function()
      return not J.test(support)
    end)) then
      counter = J.Math_round(J.mul(counter, J.div(J.add(100, config.actionFactors.sleepGod.bonus), 100)))
    end
    if J.test(J.orElse(verdict, function()
      return support
    end)) then
      counter = 0
    end
    local counterCritical = J.andThen(J.andThen(J.andThen(J.andThen(J.orElse(not J.test(axe), function()
      return J.gt(guard, 0)
    end), function()
      return not J.test(defending)
    end), function()
      return not J.test(dodged)
    end), function()
      return reply
    end), function()
      return (function()
        if J.test(axe) then
          return axeCritical
        else
          return J.andThen(J.andThen(e.type == "yellowSoul", function()
            return J.gt(counter, 0)
          end), function()
            return F.criticalAt(s, J.coalesce(e.soulRoll, function()
              return 0
            end), config.actionFactors.yellowSoul.chance)
          end)
        end
      end)()
    end)
    if J.test(J.andThen(counterCritical, function()
      return not J.test(axe)
    end)) then
      counter = J.Math_round(J.div(J.mul(counter, config.actionFactors.yellowSoul.crit), 100))
    end
    if J.test(J.get(summoned, "length")) then
      counter = J.method_reduce(summoned, function(sum, spirit)
        return J.add(sum, spirit.damage)
      end, 0)
    end
    local beforeHeal = J.Math_max(0, J.sub(s.hp, first))
    local maxHp = vitality.limit(s)
    local moonHeal = (function()
      if J.test(extra) then
        return 0
      else
        return F.moonRecovery(s, maxHp)
      end
    end)()
    local leech = (function()
      if J.test(J.andThen(weapon == "stageBlade", function()
        return J.method_some(hits, function(h)
          return J.andThen(not J.test(h.burn), function()
            return J.gt(h.damage, 0)
          end)
        end)
      end)) then
        return w.heal
      else
        return 0
      end
    end)()
    local cutHeal = (function()
      if J.test(J.andThen(J.orElse(gift, function()
        return transform
      end), function()
        return J.get(cut, "healPercent")
      end)) then
        return J.Math_floor(J.div(J.mul(maxHp, cut.healPercent), 100))
      else
        return 0
      end
    end)()
    local spellHeal = J.add(J.add(J.add(cutHeal, J.orElse(J.get(r, "heal"), function()
      return 0
    end)), (function()
      if J.test(J.get(r, "healPercent")) then
        return J.Math_floor(J.div(J.mul(maxHp, r.healPercent), 100))
      else
        return 0
      end
    end)()), (function()
      if J.test(extra) then
        return 0
      else
        return F.roundHeal(owner, r, maxHp)
      end
    end)())
    local bannerTurns = (function()
      if J.test(bannerCast) then
        return rules.royalBanner.turns
      else
        return J.orElse(owner.bannerTurns, function()
          return 0
        end)
      end
    end)()
    local bannerPulse = J.andThen(J.andThen(J.gt(bannerTurns, 0), function()
      return not J.test(extra)
    end), function()
      return canAct
    end)
    local lightMend = (function()
      if J.test(J.andThen(J.andThen(J.ge(J.get(seq, "length"), 2), function()
        return counts.light
      end), function()
        return perks.lightMend
      end)) then
        return J.Math_floor(J.div(J.mul(maxHp, perks.lightMend), 100))
      else
        return 0
      end
    end)()
    local relayHeal = (function()
      if J.test(relay) then
        return J.add((function()
          if J.test(relay.effect == "mend") then
            return relay.value
          else
            return 0
          end
        end)(), J.orElse(perks.relayMend, function()
          return 0
        end))
      else
        return 0
      end
    end)()
    local directHeal = J.add(J.add(J.add(lightMend, relayHeal), (function()
      if J.test(tonic) then
        return treasure.tonicHealing(s, mode)
      else
        return spellHeal
      end
    end)()), (function()
      if J.test(bannerPulse) then
        return F.bannerHealing(maxHp)
      else
        return 0
      end
    end)())
    local echoDamage = J.orElse(J.get((function()
      local obj = hits
      if J.present(obj) then
        return J.method_find(obj, function(h)
          return h.echoDamage
        end)
      end
    end)(), "echoDamage"), function()
      return 0
    end)
    local beforeDrain = (function()
      if J.test(J.andThen(J.get(r, "id") == "margielaDrain", function()
        return gift
      end)) then
        return J.get(hits, 0).damage
      else
        return 0
      end
    end)()
    local drainDamage = J.Math_max(0, J.sub(J.sub(J.Math_min(total, e.hp), J.Math_min(beforeDrain, e.hp)), (function()
      if J.test(J.andThen(J.andThen(J.get(r, "id") == "margielaDrain", function()
        return gift
      end), function()
        return J.get(hits, 0).echoDamage
      end)) then
        return 0
      else
        return echoDamage
      end
    end)()))
    local spellDrain = J.Math_min(J.mul(drainDamage, J.orElse(J.get(r, "drain"), function()
      return 0
    end)), J.Math_floor(J.div(J.mul(maxHp, rules.spellHealing.drainCap), 100)))
    local drained = J.Math_floor(spellDrain)
    local healing = (function()
      if J.test(canAct) then
        return J.Math_min(J.Math_max(0, J.sub(maxHp, beforeHeal)), J.add(J.add(J.add(J.add(directHeal, drained), leech), moonHeal), (function()
          if J.test(extra) then
            return 0
          else
            return F.skyRecovery(s)
          end
        end)()))
      else
        return 0
      end
    end)()
    if J.test(collapse) then
      counter = 1000000000
    end
    local replyHits = (function()
      if J.test(collapse) then
        return J.get(rules.mabelPopTimes, "length")
      else
        return J.orElse(J.get(move, "strikes"), function()
          return rules.enemyAttackStrikes(attackArt)
        end)
      end
    end)()
    local counterHits = (function()
      if J.test(J.orElse(verdict, function()
        return support
      end)) then
        return J.array({})
      else
        return (function()
          if J.test(J.get(summoned, "length")) then
            return J.method_map(summoned, function(spirit)
              return spirit.damage
            end)
          else
            return F.splitDamage(counter, replyHits)
          end
        end)()
      end
    end)()
    local strike = J.null
    if J.test(collapse) then
      counterHits = F.splitDamage(J.Math_min(counter, J.add(beforeHeal, healing)), replyHits)
      J.set(counterHits, J.sub(J.get(counterHits, "length"), 1), J.add(J.get(counterHits, J.sub(J.get(counterHits, "length"), 1)), J.Math_max(0, J.sub(J.sub(counter, beforeHeal), healing))))
    end
    local ordinaryReply = J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(reply, function()
      return not J.test(axe)
    end), function()
      return not J.test(verdict)
    end), function()
      return not J.test(support)
    end), function()
      return not J.test(playerBroken)
    end), function()
      return not J.test(collapse)
    end), function()
      return not J.test(detonate)
    end), function()
      return not J.test(J.get(summoned, "length"))
    end)
    if J.test(J.andThen(ordinaryReply, function()
      return J.get(relay, "effect") == "guard"
    end)) then
      counter = F.reducedDamage(counter, relay.value)
      counterHits = F.splitDamage(counter, replyHits)
    end
    local whisperSpent = J.andThen(J.andThen(J.andThen(ordinaryReply, function()
      return not J.test(dodged)
    end), function()
      return guard ~= 0
    end), function()
      return not J.test(not J.test(e.jackWhisper))
    end)
    local missed = J.andThen(whisperSpent, function()
      return J.lt(F.shotRoll(s, e, J.bxor(213, J.orElse(e.stanceStep, function()
        return 0
      end))), 0.23)
    end)
    local evadeSuccess = J.andThen(J.andThen(dodged, function()
      return not J.test(collapse)
    end), function()
      return J.orElse(J.gt(opening, 0), function()
        return J.andThen(reply, function()
          return J.orElse(not J.test(support), function()
            return attackArt == "nightmare"
          end)
        end)
      end)
    end)
    local immune = J.andThen(J.andThen(J.andThen(not J.test(collapse), function()
      return not J.test(verdict)
    end), function()
      return not J.test(support)
    end), function()
      return J.orElse(J.orElse(J.orElse(protectedNow, function()
        return J.gt(J.get(r, "immuneTurns"), 0)
      end), function()
        return J.get(r, "counterImmune")
      end), function()
        return J.andThen(J.andThen(J.andThen(J.get(r, "normalImmune"), function()
          return ordinaryReply
        end), function()
          return not J.test(charged)
        end), function()
          return stance ~= "breaker"
        end)
      end)
    end)
    local sealed = J.orElse(J.orElse(J.orElse(J.andThen(evadeSuccess, function()
      return not J.test(support)
    end), function()
      return missed
    end), function()
      return J.andThen(J.andThen(J.andThen(J.andThen(guard == 0, function()
        return not J.test(verdict)
      end), function()
        return not J.test(support)
      end), function()
        return not J.test(playerBroken)
      end), function()
        return not J.test(collapse)
      end)
    end), function()
      return not J.test(not J.test(immune))
    end)
    if J.test(J.orElse(J.orElse(missed, function()
      return evadeSuccess
    end), function()
      return immune
    end)) then
      for _, _t68 in J.iter(summoned) do
        local spirit = _t68
        J.set(spirit, "damage", 0)
      end
      counter = 0
      counterHits = J.method_map(counterHits, function()
        return 0
      end)
    end
    local counterBlocked = J.array({})
    J.set(reflection, "hits", (function()
      if J.test(J.andThen(reflection.rate, function()
        return not J.test(playerBroken)
      end)) then
        return J.array({})
      else
        return J.null
      end
    end)())
    if J.test(J.andThen(J.andThen(J.andThen(J.andThen(reply, function()
      return not J.test(verdict)
    end), function()
      return not J.test(support)
    end), function()
      return not J.test(sealed)
    end), function()
      return not J.test(collapse)
    end)) then
      counter = 0
      local bankedIce = J.andThen(perks.iceReserve, function()
        return J.method_some(s.orbs, function(orb, i)
          return J.andThen(orb == "ice", function()
            return not J.test(J.method_includes(picked, i))
          end)
        end)
      end)
      local ward = J.Math_max((function()
        if J.test(charged) then
          return J.orElse(perks.chargeWard, function()
            return 0
          end)
        else
          return 0
        end
      end)(), (function()
        if J.test(J.ge(J.get(counterHits, "length"), 2)) then
          return J.orElse(perks.multiWard, function()
            return 0
          end)
        else
          return 0
        end
      end)(), (function()
        if J.test(bankedIce) then
          return perks.iceReserve
        else
          return 0
        end
      end)())
      counterHits = J.method_map(counterHits, function(raw, i)
        local hit = F.landedHit(s, (function()
          if J.test(i == 0) then
            return F.reducedDamage(raw, nextDamageReduction)
          else
            return raw
          end
        end)(), picked)
        if J.test(ward) then
          J.set(hit, "damage", J.Math_max(1, F.reducedDamage(hit.damage, ward)))
        end
        if J.test(reflection.hits) then
          local _ = J.method_push(reflection.hits, J.Math_floor(J.div(J.mul(hit.damage, reflection.rate), 100)))
        end
        if J.test(J.andThen(defending, function()
          return not J.test(playerBroken)
        end)) then
          J.set(hit, "damage", (function()
            if J.test(fullGuard) then
              return 0
            else
              return J.Math_max(1, J.Math_floor(J.div(J.mul(hit.damage, J.sub(100, actionRate)), 100)))
            end
          end)())
        end
        J.set(hit, "damage", F.protection(owner, (function()
          if J.test(J.get(summoned, "length")) then
            return J.get(host.ashSpirits, J.get(summoned, i).id)
          else
            return e
          end
        end)(), hit.damage, r))
        if J.test(J.andThen(J.gt(hit.damage, 0), function()
          return F.wallBlocks(s, owner, r, i)
        end)) then
          J.set(hit, "damage", 0)
          J.set(hit, "blocked", true)
        end
        do
          local _ = J.method_push(counterBlocked, hit.blocked)
        end
        if J.test(J.get(summoned, "length")) then
          J.set(J.get(summoned, i), "damage", hit.damage)
        end
        counter = J.add(counter, hit.damage)
        return hit.damage
      end)
      nextDamageReduction = 0
    end
    local blockedAll = J.andThen(J.andThen(fullGuard, function()
      return not J.test(dodged)
    end), function()
      return J.orElse(J.gt(rawFirst, 0), function()
        return J.andThen(J.andThen(J.andThen(J.andThen(reply, function()
          return not J.test(sealed)
        end), function()
          return not J.test(verdict)
        end), function()
          return not J.test(support)
        end), function()
          return J.gt(J.get(counterHits, "length"), 0)
        end)
      end)
    end)
    local heldGuard = J.andThen(J.andThen(J.andThen(J.andThen(defending, function()
      return J.orElse(J.orElse(J.gt(counter, 0), function()
        return J.gt(first, 0)
      end), function()
        return blockedAll
      end)
    end), function()
      return not J.test(playerBroken)
    end), function()
      return not J.test(collapse)
    end), function()
      return canAct
    end)
    local answer = (function()
      if J.test(heldGuard) then
        return perks.guardAnswer
      else
        return (function()
          if J.test(evadeSuccess) then
            return perks.evadeAnswer
          else
            return 0
          end
        end)()
      end
    end)()
    local timed = J.andThen(J.andThen(J.andThen(answer, function()
      return config.gearRewardVersion
    end), function()
      return reply
    end), function()
      return J.orElse(charged, function()
        return (function()
          if J.test(heldGuard) then
            return J.gt(J.get(counterHits, "length"), 1)
          else
            return stance == "breaker"
          end
        end)()
      end)
    end)
    local followup = (function()
      if J.test(timed) then
        return J.Math_min(100, (function()
          if J.test(heldGuard) then
            return J.Math_round(J.mul(answer, 1.5))
          else
            return J.add(answer, J.coalesce(J.get(openingRing, "timedBonus"), function()
              return 0
            end))
          end
        end)())
      else
        return answer
      end
    end)()
    local gearFollowup = (function()
      if J.test(J.gt(followup, nextAttackBonus)) then
        return followup
      else
        return 0
      end
    end)()
    if J.test(gearFollowup) then
      nextAttackBonus = gearFollowup
    end
    local evadeCooldown = (function()
      if J.test(evadeSuccess) then
        return J.Math_min(J.orElse(perks.evadeCooldown, function()
          return 0
        end), J.Math_max(0, J.sub(J.orElse(e.breakWait, function()
          return 0
        end), J.Number(not J.test(extra)))))
      else
        return 0
      end
    end)()
    local rescue = (function()
      if J.test(J.andThen(J.andThen(not J.test(collapse), function()
        return J.gt(beforeHeal, 0)
      end), function()
        return J.le(J.add(beforeHeal, healing), counter)
      end)) then
        return J.Math_min(J.orElse(J.get(r, "rescue"), function()
          return 0
        end), vitality.limit(s))
      else
        return 0
      end
    end)()
    local remainingHp = (function()
      if J.test(canAct) then
        return J.Math_max(rescue, J.sub(J.add(beforeHeal, healing), counter), 0)
      else
        return 0
      end
    end)()
    local corona = J.orElse(J.get(r, "id") == "flashCorona", function()
      return J.gt(owner.flashCoronaTurns, 0)
    end)
    local coronaResult, reactionHp
    if J.test(reflection.first) then
      coronaResult = {
        arcs = J.array({
          {
            index = 0,
            opening = true,
            damage = reflection.first
          }
        }),
        enemyHp = J.add(J.sub(ownHp, selfLoss), selfHeal)
      }
    end
    J.set(reflection, "active", J.andThen(reflection.hits, function()
      return J.method_some(reflection.hits, function(n)
        return J.gt(n, 0)
      end)
    end))
    J.set(reflection, "allowStrike", J.andThen(J.andThen(not J.test(pass), function()
      return not J.test(bannerCast)
    end), function()
      return not J.test(detonate)
    end))
    if J.test(J.orElse(reflection.active, function()
      return J.andThen(J.andThen(J.andThen(reply, function()
        return J.gt(counter, 0)
      end), function()
        return not J.test(collapse)
      end), function()
        return J.orElse(corona, function()
          return J.andThen(reflection.allowStrike, function()
            return J.get(J.get(s, "equipped"), "weapon") == "bellThorn"
          end)
        end)
      end)
    end)) then
      local hp = J.add(beforeHeal, healing)
      local enemyHp = J.Math_max(0, ownHp)
      local song = J.orElse(protectedBefore, function()
        return requiemCast
      end)
      local result = (function()
        if J.test(J.get(summoned, "length")) then
          return F.summonCounters(s, host, e, summoned, hits, hp, enemyHp, ward, rescue, nextAttackBonus, corona, song, reflection.hits, reflection.allowStrike)
        else
          return F.counterSequence(s, (function()
            if J.test(e.orbWard) then
              return (function()
                local result = {}
                J.copyInto(result, e)
                result.orbWard = ward
                return result
              end)()
            else
              return e
            end
          end)(), counterHits, hp, enemyHp, rescue, nextAttackBonus, corona, detonate, song, minimumHp, reflection.hits, reflection.allowStrike)
        end
      end)()
      if J.test(J.get(summoned, "length")) then
        reactionHp = result.enemyHp
      end
      if J.test(J.orElse(corona, function()
        return reflection.active
      end)) then
        local arcs = (function()
          if J.test(coronaResult) then
            return coronaResult.arcs
          else
            return J.array({})
          end
        end)()
        for _, _t71 in J.iter(result.arcs) do
          local arc = _t71
          local _ = J.method_push(arcs, arc)
        end
        coronaResult = {
          arcs = arcs,
          enemyHp = result.enemyHp
        }
        ward = result.ward
      end
      counterHits = result.landed
      counter = J.method_reduce(counterHits, function(n, damage)
        return J.add(n, damage)
      end, 0)
      remainingHp = result.playerHp
      strike = result.strike
      if J.test(strike) then
        nextAttackBonus = 0
      end
      J.set(counterBlocked, "length", J.get(counterHits, "length"))
      if J.test(J.gt(J.get(summoned, "length"), J.get(counterHits, "length"))) then
        J.set(summoned, "length", J.get(counterHits, "length"))
      end
    end
    local hpUntilRescue = J.add(beforeHeal, healing)
    local rescueBeat = (function()
      if J.test(rescue) then
        return J.method_findIndex(counterHits, function(damage)
          return J.le((function()
            hpUntilRescue = J.sub(hpUntilRescue, damage)
            return hpUntilRescue
          end)(), 0)
        end)
      else
        return -J.num(1)
      end
    end)()
    local orbCut = J.andThen(J.andThen(mode == "magic", function()
      return J.gt(J.get(seq, "length"), 0)
    end), function()
      return J.orElse(J.orElse(not J.test(r), function()
        return not J.test(not J.test(J.get(rules.starterBooks, r.id)))
      end), function()
        return J.andThen(r.id == "flashCorona", function()
          return J.get(seq, "length") == 1
        end)
      end)
    end)
    local staffRefund = not J.test(not J.test(J.andThen(J.andThen(J.andThen(J.andThen(w.refund, function()
      return J.get(picked, "length")
    end), function()
      return not J.test(J.get(r, "returnOrb"))
    end), function()
      return not J.test(choiceRefund)
    end), function()
      return J.lt(F.weaponRoll(s, owner, 13265), J.div(w.refund, 100))
    end)))
    local freeReturn = J.orElse(J.orElse(not J.test(not J.test(J.get(r, "returnOrb"))), function()
      return choiceRefund
    end), function()
      return staffRefund
    end)
    local gearRefund = (function()
      if J.test(echo) then
        return J.andThen(not J.test(freeReturn), function()
          return echo.ready
        end)
      else
        return J.andThen(J.andThen(J.andThen(J.andThen(not J.test(freeReturn), function()
          return not J.test(not J.test(r))
        end), function()
          return J.ge(J.get(picked, "length"), 2)
        end), function()
          return not J.test(owner.gearRefundUsed)
        end), function()
          return not J.test(not J.test(J.orElse(J.orElse(J.orElse(J.andThen(perks.sameRefund, function()
            return J.get(counts, J.get(seq, 0)) == J.get(seq, "length")
          end), function()
            return J.andThen(perks.mixedRefund, function()
              return J.get(counts, J.get(seq, 0)) ~= J.get(seq, "length")
            end)
          end), function()
            return J.andThen(perks.longRefund, function()
              return J.ge(J.get(seq, "length"), 3)
            end)
          end), function()
            return J.andThen(perks.darkRefund, function()
              return counts.dark
            end)
          end)))
        end)
      end
    end)()
    local returnOrb = J.orElse(freeReturn, function()
      return gearRefund
    end)
    local anchorWound = (function()
      if J.test(curse == "fragile") then
        return 20
      else
        return 0
      end
    end)()
    local spent = (function()
      if J.test(returnOrb) then
        return J.method_slice(picked, 0, -J.num(1))
      else
        return picked
      end
    end)()
    local songTurns = (function()
      if J.test(requiemCast) then
        return rules.requiem.turns
      else
        return J.orElse(owner.requiemTurns, function()
          return 0
        end)
      end
    end)()
    local songLeft = J.Math_max(0, J.sub(songTurns, J.Number(not J.test(extra))))
    local foeAfter = (function()
      if J.test(detonate) then
        return 0
      else
        return J.coalesce(J.coalesce(reactionHp, function()
          return J.get(coronaResult, "enemyHp")
        end), function()
          return J.Math_max(0, J.sub(J.add(J.sub(J.sub(e.hp, total), selfLoss), selfHeal), J.orElse(J.get(strike, "damage"), function()
            return 0
          end)))
        end)
      end
    end)()
    local concession = J.andThen(host, function()
      return J.method_every(F.spirits, function(id)
        return J.orElse(J.orElse(J.orElse(J.get(J.get(J.get(owner, "ashSpirits"), id), "hp") == 0, function()
          return J.get(soulFallen, id)
        end), function()
          return J.andThen(id == e.type, function()
            return foeAfter == 0
          end)
        end), function()
          return J.method_some(summoned, function(beat)
            return J.andThen(beat.id == id, function()
              return beat.reactionHp == 0
            end)
          end)
        end)
      end)
    end)
    local battleEnds = not J.test(not J.test(J.orElse(J.orElse(concession, function()
      return J.get(soulFallen, owner.type)
    end), function()
      return J.andThen(J.andThen(foeAfter == 0, function()
        return owner == e
      end), function()
        return not J.test(F.needsEncore(e, 0))
      end)
    end)))
    local wound = F.incomingBleed(owner, move, counter, maxHp, remainingHp, J.orElse(battleEnds, function()
      return extra
    end))
    if J.test(wound) then
      remainingHp = J.sub(remainingHp, wound.damage)
    end
    local survives = J.orElse(J.gt(remainingHp, 0), function()
      return J.andThen(not J.test(battleEnds), function()
        return J.gt(songLeft, 0)
      end)
    end)
    local guardIce = not J.test(not J.test(J.andThen(J.andThen(survives, function()
      return J.lt(J.get(s.orbs, "length"), s.orbCapacity)
    end), function()
      return J.orElse(J.andThen(J.andThen(defending, function()
        return perks.guardFrost
      end), function()
        return J.lt(J.coalesce(owner.frostUses, function()
          return (function()
            if J.test(owner.guardIceUsed) then
              return 1
            else
              return 0
            end
          end)()
        end), perks.guardFrost)
      end), function()
        return J.andThen(J.andThen(heldGuard, function()
          return perks.guardIce
        end), function()
          return not J.test(owner.guardIceUsed)
        end)
      end)
    end)))
    local oniReadied = not J.test(not J.test(J.andThen(J.andThen(J.andThen(not J.test(owner.oniReady), function()
      return not J.test(battleEnds)
    end), function()
      return survives
    end), function()
      return J.orElse(J.andThen(perks.oniGuard, function()
        return defending
      end), function()
        return J.andThen(perks.oniReprisal, function()
          return J.orElse(heldGuard, function()
            return J.andThen(evadeSuccess, function()
              return J.le(s.hp, J.div(maxHp, 2))
            end)
          end)
        end)
      end)
    end)))
    local paid = (function()
      if J.test(J.andThen(J.andThen(J.andThen(defending, function()
        return not J.test(battleEnds)
      end), function()
        return perks.bloodBlade
      end), function()
        return not J.test(owner.bloodBlade)
      end)) then
        return F.bloodBladePayment(maxHp, remainingHp)
      else
        return 0
      end
    end)()
    remainingHp = J.sub(remainingHp, paid)
    local bloodStun = not J.test(not J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(melee, function()
      return perks.bloodBlade
    end), function()
      return J.gt(total, 0)
    end), function()
      return not J.test(J.get(monster, "bossMoves"))
    end), function()
      return not J.test(e.guardian)
    end), function()
      return not J.test(host)
    end), function()
      return not J.test(e.mirrorsLeft)
    end), function()
      return canDisable
    end), function()
      return F.criticalAt(s, J.add(J.orElse(s.critSerial, function()
        return 0
      end), 43), F.effectiveRate(e, "stun", 5))
    end)))
    local slashSealApplied = (function()
      if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(reply, function()
        return (function()
          if J.test(attackArt == "nightmare") then
            return J.andThen(support, function()
              return not J.test(evadeSuccess)
            end)
          else
            return J.gt(counter, 0)
          end
        end)()
      end), function()
        return not J.test(battleEnds)
      end), function()
        return survives
      end), function()
        return not J.test(extra)
      end), function()
        return J.gt(J.get(move, "slashSealTurns"), 0)
      end), function()
        return J.orElse(move.slashSealChance == nil, function()
          return J.lt(F.spellRoll(s, owner, 335521), J.div(move.slashSealChance, 100))
        end)
      end)) then
        return move.slashSealTurns
      else
        return 0
      end
    end)()
    local result = (function()
      local result = {}
      result.oniStrike = oniStrike
      result.wound = wound
      result.slashSealApplied = slashSealApplied
      result.groundAmount = groundAmount
      result.burnDamage = burnDamage
      result.weaponBurnTurns = burn.weaponTurns
      result.spellStun = spellStun
      result.stopped = stopped
      result.repeatSpell = repeatSpell
      result.paid = paid
      result.bloodBonus = bloodBonus
      result.bleed = bleed
      result.bleedPercent = (function()
        if J.test(bleed) then
          return J.coalesce(w.bleedPercent, function()
            return 2
          end)
        else
          return 0
        end
      end)()
      result.curse = curse
      result.transform = transform
      result.bloodStun = bloodStun
      result.honey = honey
      result.heldGuard = heldGuard
      result.gearWound = gearWound
      result.oniReadied = oniReadied
      result.reprisalPierce = reprisalPierce
      result.guardIce = guardIce
      result.evadeCooldown = evadeCooldown
      result.gearFollowup = gearFollowup
      result.actionRate = actionRate
      result.evadeSuccess = evadeSuccess
      result.verdictBlocked = J.andThen(J.andThen(verdict, function()
        return reply
      end), function()
        return J.orElse(defending, function()
          return evadeSuccess
        end)
      end)
      J.copyInto(result, (function()
        if J.test(soulFallen) then
          return {soulFallen = soulFallen}
        else
          return {}
        end
      end)())
      result.songExpires = J.andThen(J.gt(songTurns, 0), function()
        return J.orElse(battleEnds, function()
          return not J.test(songLeft)
        end)
      end)
      result.songLeft = (function()
        if J.test(battleEnds) then
          return 0
        else
          return songLeft
        end
      end)()
      result.purified = J.andThen(purified, function()
        return canAct
      end)
      result.bannerPulse = bannerPulse
      result.bannerTurns = bannerTurns
      result.coronaResult = coronaResult
      result.damageBlock = damageBlock
      result.support = support
      result.selfLoss = selfLoss
      result.selfHeal = selfHeal
      result.verdict = J.andThen(verdict, function()
        return reply
      end)
      result.openingCritical = J.andThen(J.gt(opening, 0), function()
        return axeCritical
      end)
      result.recipeOpener = gift
      result.orbCut = orbCut
      result.swingHits = (function()
        if J.test(gearCut) then
          return J.sub(J.get(hits, "length"), 1)
        else
          return (function()
            if J.test(withSword) then
              return J.get(J.method_filter(hits, function(h)
                return J.andThen(h.element == "physical", function()
                  return not J.test(h.spellContact)
                end)
              end), "length")
            else
              return 0
            end
          end)()
        end
      end)()
      result.gun = J.get(gun, "id")
      result.critical = critical
      result.counterCritical = counterCritical
      result.orbWardAfter = ward
      result.nextAttackBonus = nextAttackBonus
      result.nextDamageReduction = nextDamageReduction
      result.strike = strike
      result.extra = extra
      result.round = round
      result.summoned = summoned
      result.collapse = collapse
      result.stance = stance
      result.moveName = J.get(move, "name")
      result.attackArt = attackArt
      result.detonate = detonate
      result.exposed = exposed
      result.charged = charged
      result.playerBroken = playerBroken
      result.phaseBefore = J.coalesce(J.get(J.get(F.bossRotation(e), 0), "below"), function()
        return rules.fieldDefaults.movePhaseCeiling
      end)
      J.copyInto(result, (function()
        if J.test(attackArt == "everNight") then
          return {plannedCounterHits = replyHits}
        else
          return {}
        end
      end)())
      result.battleEnds = battleEnds
      result.whisperSpent = whisperSpent
      result.counterHits = counterHits
      result.counterBlocked = counterBlocked
      result.openingArt = openingArt
      result.remainingHp = remainingHp
      result.rescue = (function()
        if J.test(J.ge(rescueBeat, 0)) then
          return rescue
        else
          return 0
        end
      end)()
      result.rescueBeat = rescueBeat
      result.opening = opening
      result.openingBlocked = openingBlocked
      result.responds = reply
      result.sealed = sealed
      result.healing = healing
      result.mode = mode
      result.indices = spent
      result.seq = seq
      result.hits = hits
      result.total = total
      result.first = first
      result.counter = counter
      result.loss = J.add(J.add(J.add(first, counter), paid), J.orElse(J.get(wound, "damage"), function()
        return 0
      end))
      result.recipe = J.orElse(J.get(r, "id"), function()
        return J.null
      end)
      result.returnOrb = returnOrb
      result.staffRefund = staffRefund
      result.gearRefund = gearRefund
      result.anchorWound = anchorWound
      result.fxPower = (function()
        if J.test(r) then
          return r.multiplier
        else
          return 1
        end
      end)()
      result.lethal = not J.test(survives)
      result.error = (function()
        if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(not J.test(requiemCast), function()
          return not J.test(bannerCast)
        end), function()
          return not J.test(supplyTurn)
        end), function()
          return not J.test(collapse)
        end), function()
          return J.le(total, 0)
        end), function()
          return not J.test(J.method_some(hits, function(h)
            return (function()
              local obj = J.get(h, "soulOthers")
              if J.present(obj) then
                return J.method_some(obj, function(v)
                  return J.gt(v.damage, 0)
                end)
              end
            end)()
          end))
        end), function()
          return not J.test(e.orbWard)
        end), function()
          return not J.test(e.mirrorsLeft)
        end), function()
          return J.gt(e.hp, minimumHp)
        end)) then
          return "unbeatable"
        else
          return J.null
        end
      end)()
      return result
    end)()
    if J.test(J.andThen(opening, function()
      return not J.test(canAct)
    end)) then
      return (function()
        local result_ = {}
        J.copyInto(result_, result)
        result_.oniStrike = false
        result_.gearWound = 0
        result_.reprisalPierce = 0
        result_.oniReadied = false
        result_.damageBlock = nil
        result_.hits = J.array({})
        result_.seq = J.array({})
        result_.indices = J.array({})
        result_.returnOrb = false
        result_.gearRefund = false
        result_.total = 0
        result_.swingHits = 0
        result_.recipeOpener = false
        result_.recipe = J.null
        result_.fxPower = 1
        result_.critical = false
        result_.orbWardAfter = J.orElse(e.orbWard, function()
          return 0
        end)
        result_.nextAttackBonus = J.orElse(s.nextAttackBonus, function()
          return 0
        end)
        result_.nextDamageReduction = 0
        result_.remainingHp = 0
        result_.lethal = true
        result_.error = J.null
        return result_
      end)()
    end
    if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(result.error == "unbeatable", function()
      return J.get(seq, "length")
    end), function()
      return J.get(hits, "length")
    end), function()
      return J.get(hits, 0).element ~= "physical"
    end), function()
      return F.resistance(e, J.get(hits, 0).element) == 100
    end), function()
      return J.method_every(hits, function(h)
        return h.element == J.get(hits, 0).element
      end)
    end)) then
      J.set(result, "immuneElement", J.get(hits, 0).element)
    end
    if J.test(J.get(echo, "bonus")) then
      J.set(result, "refundSteps", echo.steps)
      J.set(result, "resonanceBonus", echo.bonus)
    end
    if J.test(J.andThen(J.andThen(J.andThen(J.andThen(weapon == "moonGreatsword", function()
      return s.orbCapacity
    end), function()
      return J.get(spent, "length") == J.get(s.orbs, "length")
    end), function()
      return J.lt(J.orElse(owner.refillUses, function()
        return 0
      end), w.empty)
    end), function()
      return not J.test(guardIce)
    end)) then
      J.set(result, "moonOrb", true)
    end
    if J.test(J.andThen(relay, function()
      return J.orElse(J.orElse(relay.effect ~= "power", function()
        return powerRelay
      end), function()
        return perks.relayMend
      end)
    end)) then
      J.set(result, "relayFrom", source.id)
    end
    if J.test(offensive) then
      J.set(result, "spellSpent", true)
    end
    if J.test(extraThunder) then
      J.set(result, "extraThunder", true)
    end
    if J.test(choiceRefund) then
      J.set(result, "choiceRefund", true)
    end
    if J.test(wheelCharge) then
      J.set(result, "wheelCharge", wheelCharge)
      J.set(result, "wheelTurns", r.echoTurns)
    end
    return result
  end
  
  function F.grantCombatOrb(s, a, defeated, owner)
    local perk = J.get((function()
      local obj = F.gearById
      if J.present(obj) then
        return J.method_get(obj, J.get(J.get(s, "equipped"), "head"))
      end
    end)(), "combatPerk")
    if J.test(J.andThen(J.andThen(J.get(perk, "kind") == "nightSky", function()
      return not J.test(a.extra)
    end), function()
      return not J.test(defeated)
    end)) then
      local ticket = {
        shotsFired = J.orElse(owner.skyRounds, function()
          return 0
        end)
      }
      J.set(owner, "skyRounds", J.add(ticket.shotsFired, 1))
      if J.test(J.andThen(J.andThen(J.get(J.get(s, "firstOrbLesson"), "stage") == "taught", function()
        return J.lt(J.get(s.orbs, "length"), s.orbCapacity)
      end), function()
        return J.lt(F.shotRoll(s, ticket, 49264668), J.div(perk.orbChance, 100))
      end)) then
        do
          local element = J.get(F.elements, J.Math_floor(J.mul(F.shotRoll(s, ticket, 43900385), J.get(F.elements, "length"))))
          J.set(a, "skyOrb", {
            element = element,
            slot = J.get(s.orbs, "length")
          })
          do
            local _ = J.method_push(s.orbs, element)
          end
          J.set(s, "lastOrb", element)
        end
      end
    end
    do
      local _ = F.grantActionOrb(s, a, defeated, owner)
    end
    if J.test(a.skyOrb) then
      if J.test(not J.test(a.combatOrb)) then
        J.set(a, "combatOrb", a.skyOrb)
      else
        J.set(a, "orbsGained", J.orElse(a.orbsGained, function()
          return J.array({})
        end))
        local _ = J.method_push(a.orbsGained, a.skyOrb.element)
      end
    end
  end
  
  function F.grantActionOrb(s, a, defeated, owner)
    local guaranteed = J.andThen(a.mode == "slash", function()
      return owner.primeOrb
    end)
    if J.test(guaranteed) then
      J.set(owner, "primeOrb", nil)
    end
    if J.test(J.andThen(J.andThen(J.andThen(a.recipe, function()
      return J.get(treasure.book(a.recipe), "primeOrb")
    end), function()
      return not J.test(a.battleEnds)
    end), function()
      return not J.test(defeated)
    end)) then
      J.set(owner, "primeOrb", true)
    end
    if J.test(J.orElse(J.orElse(defeated, function()
      return J.get(J.get(s, "firstOrbLesson"), "stage") ~= "taught"
    end), function()
      return J.ge(J.get(s.orbs, "length"), s.orbCapacity)
    end)) then
      return nil
    end
    local perks = F.loadoutPerks(s)
    local rates = J.orElse(config.combatOrbRates, function()
      return {slash = 20, interrupt = 20}
    end)
    local chance
    if J.test(J.orElse(a.mode == "slash", function()
      return a.interrupt
    end)) then
      chance = J.add(J.add((function()
        if J.test(a.interrupt) then
          return rates.interrupt
        else
          return rates.slash
        end
      end)(), J.orElse(perks.attackOrbBonus, function()
        return 0
      end)), (function()
        if J.test(a.interrupt) then
          return J.orElse(perks.breakOrbBonus, function()
            return 0
          end)
        else
          return 0
        end
      end)())
    elseif J.test(a.mode == "defend") then
      chance = J.coalesce(rates.guard, function()
        return 10
      end)
    elseif J.test(a.mode == "evade") then
      chance = J.add(J.coalesce(rates.evade, function()
        return 10
      end), (function()
        if J.test(a.evadeSuccess) then
          return J.orElse(perks.evadeOrb, function()
            return 0
          end)
        else
          return 0
        end
      end)())
    else
      return nil
    end
    if J.test(J.orElse(a.mode == "evade", function()
      return a.mode == "defend"
    end)) then
      chance = J.add(chance, J.orElse(perks.defenseOrb, function()
        return 0
      end))
    end
    for _, _t199 in J.iter(J.Object_values(J.orElse(s.equipped, function()
      return {}
    end))) do
      local id = _t199
      local t = J.get(treasure.gear(id), "traits")
      if J.test(t) then
        chance = J.add(chance, (function()
          if J.test(a.mode == "defend") then
            return J.add(J.orElse(t.defendOrb, function()
              return 0
            end), J.orElse(t.defensiveOrb, function()
              return 0
            end))
          else
            return (function()
              if J.test(a.mode == "evade") then
                return J.add(J.orElse(t.evadeOrbGain, function()
                  return 0
                end), J.orElse(t.defensiveOrb, function()
                  return 0
                end))
              else
                return J.orElse(t.attackOrb, function()
                  return 0
                end)
              end
            end)()
          end
        end)())
      end
    end
    chance = J.add(chance, J.orElse(perks.cloverLuck, function()
      return 0
    end))
    chance = (function()
      if J.test(guaranteed) then
        return 100
      else
        return J.add(chance, J.orElse(perks.combatOrbBonus, function()
          return 0
        end))
      end
    end)()
    if J.test(J.andThen(a.cutOrbRate, function()
      return J.lt(chance, 100)
    end)) then
      J.set(a, "cutOrbGain", J.div(J.Math_min(J.sub(100, chance), a.cutOrbRate), 100))
      chance = J.add(chance, a.cutOrbRate)
    end
    if J.test(not J.test(chance)) then
      return nil
    end
    local serial = {
      shotsFired = J.orElse(s.combatOrbSerial, function()
        return 0
      end)
    }
    J.set(s, "combatOrbSerial", J.ushr(J.add(serial.shotsFired, 1), 0))
    if J.test(J.ge(F.shotRoll(s, serial, 65083353), J.div(J.Math_min(100, chance), 100))) then
      return nil
    end
    local element = J.get(F.elements, J.Math_floor(J.mul(F.shotRoll(s, serial, 128080987), J.get(F.elements, "length"))))
    J.set(a, "combatOrb", {
      element = element,
      slot = J.get(s.orbs, "length")
    })
    do
      local _ = J.method_push(s.orbs, element)
    end
    J.set(s, "lastOrb", element)
  end
  
  function F.updateSpellEffects(s, e, owner, book, a, ended)
    J.set(owner, "nextStats", nil)
    if J.test(owner.links) then
      for _, _t190 in J.iter(rules.elements) do
        local el = _t190
        local id = J.get(owner.links, el)
        if J.test(J.andThen(id, function()
          return J.get(treasure.book(id), "nextActionOnly")
        end)) then
          J.set(owner.links, el, nil)
        end
      end
    end
    if J.test(J.andThen(J.andThen(owner.guardOrb, function()
      return a.mode ~= "defend"
    end), function()
      return treasure.book("iceRampart").nextActionOnly
    end)) then
      J.set(owner, "guardOrb", nil)
    end
    for _, _t192 in J.iter(J.array({
      "firebreak",
      "soulShield",
      "iceRain",
      "cinder",
      "infernoCrown",
      "bloodBloom",
      "flashCorona",
      "double",
      "spear",
      "immune",
      "iceLance",
      "rime",
      "thornCage",
      "vulnerable",
      "ground"
    })) do
      local field = _t192
      do
        local who = (function()
          if J.test(J.method_includes(J.array({
            "iceLance",
            "rime",
            "thornCage",
            "vulnerable",
            "ground"
          }), field)) then
            return e
          else
            return owner
          end
        end)()
        local key = J.add(field, "Turns")
        if J.test(ended) then
          J.set(who, key, nil)
        elseif J.test(J.andThen(J.andThen(not J.test(a.extra), function()
          return J.gt(J.get(who, key), 0)
        end), function()
          return (function()
            J.set(who, key, J.sub(J.get(who, key), 1))
            return J.get(who, key)
          end)() == 0
        end)) then
          J.set(who, key, nil)
        end
      end
    end
    if J.test(not J.test(e.groundTurns)) then
      J.set(e, "groundBook", nil)
      J.set(e, "groundDamage", nil)
    end
    if J.test(ended) then
      for _, _t195 in J.iter(J.array({
        "links",
        "hongDingReady",
        "nextSpell",
        "doubleUses",
        "jackEvade",
        "guardOrb",
        "rainOrbReady",
        "wallLayers",
        "spellTimers",
        "primeOrb",
        "relayBook"
      })) do
        local key = _t195
        J.set(owner, key, nil)
      end
      J.set(e, "spellTimers", nil)
      return nil
    end
    if J.test(J.andThen(a.mode == "defend", function()
      return owner.rainOrbReady
    end)) then
      J.set(owner, "rainOrbReady", nil)
      if J.test(J.andThen(not J.test(a.lethal), function()
        return J.lt(J.get(s.orbs, "length"), s.orbCapacity)
      end)) then
        do
          local _ = J.method_push(s.orbs, "ice")
        end
        J.set(s, "lastOrb", "ice")
        J.set(a, "rainIce", true)
      end
    end
    if J.test(not J.test(owner.iceRainTurns)) then
      J.set(owner, "rainOrbReady", nil)
    end
    if J.test(J.andThen(owner.wallLayers, function()
      return not J.test(a.extra)
    end)) then
      J.set(owner, "wallLayers", J.method_filter(J.method_map(owner.wallLayers, function(n)
        return J.sub(n, 1)
      end), function(n)
        return J.gt(n, 0)
      end))
      if J.test(not J.test(J.get(owner.wallLayers, "length"))) then
        J.set(owner, "wallLayers", nil)
      end
    end
    if J.test(owner.relayBook) then
      local old = treasure.book(owner.relayBook)
      if J.test(J.get(old, "relay")) then
        J.set(owner, "links", J.orElse(owner.links, function()
          return {}
        end))
        J.set(owner.links, old.relay.element, old.id)
      end
      J.set(owner, "relayBook", nil)
    end
    if J.test(a.spellSpent) then
      J.set(owner, "nextSpell", nil)
      if J.test(owner.links) then
        J.set(owner.links, J.get(a.seq, 0), nil)
      end
      if J.test(a.extraThunder) then
        J.set(owner, "hongDingReady", nil)
      end
    end
    if J.test(J.andThen(J.andThen(a.mode == "slash", function()
      return J.gt(owner.doubleUses, 0)
    end), function()
      return (function()
        J.set(owner, "doubleUses", J.sub(owner.doubleUses, 1))
        return owner.doubleUses
      end)() == 0
    end)) then
      J.set(owner, "doubleUses", nil)
    end
    if J.test(a.mode == "evade") then
      J.set(owner, "jackEvade", nil)
    end
    if J.test(J.andThen(a.mode == "defend", function()
      return owner.guardOrb
    end)) then
      J.set(owner, "guardOrb", nil)
      if J.test(J.andThen(not J.test(a.lethal), function()
        return J.lt(J.get(s.orbs, "length"), s.orbCapacity)
      end)) then
        do
          local _ = J.method_push(s.orbs, "ice")
        end
        J.set(s, "lastOrb", "ice")
        J.set(a, "rampartIce", true)
      end
    end
    if J.test(not J.test(book)) then
      return nil
    end
    if J.test(J.orElse(book.reviewed, function()
      return book.id == "flashCorona"
    end)) then
      J.set(owner, "spellTimers", true)
      J.set(e, "spellTimers", true)
    end
    if J.test(book.id == "jackMask") then
      J.set(owner, "jackEvade", book.evadeBonus)
    end
    if J.test(book.nextStats) then
      J.set(owner, "nextStats", book.nextStats)
    end
    if J.test(book.nextSpell) then
      J.set(owner, "nextSpell", J.Math_max(J.orElse(owner.nextSpell, function()
        return 0
      end), book.nextSpell))
    end
    if J.test(book.doubleUses) then
      J.set(owner, "doubleUses", book.doubleUses)
    end
    if J.test(book.guardOrb) then
      J.set(owner, "guardOrb", true)
    end
    if J.test(book.repeatLightning) then
      J.set(owner, "hongDingReady", true)
    end
    if J.test(book.relay) then
      J.set(owner, "links", J.orElse(owner.links, function()
        return {}
      end))
      J.set(owner.links, book.relay.element, book.id)
    end
    if J.test(book.reductionTurns) then
      J.set(owner, "wallLayers", J.array({}))
      local left = J.sub(book.reductionTurns, J.Number(not J.test(a.extra)))
      if J.test(J.gt(left, 0)) then
        local _ = J.method_push(owner.wallLayers, left)
      else
        J.set(owner, "wallLayers", nil)
      end
    end
    if J.test(book.auraTurns) then
      local target = (function()
        if J.test(J.method_includes(J.array({
          "iceLance",
          "rime",
          "thornCage"
        }), book.id)) then
          return e
        else
          return owner
        end
      end)()
      local include = J.method_includes(J.array({
        "iceLance",
        "rime",
        "thornCage",
        "soulShield",
        "iceRain",
        "flashCorona"
      }), book.id)
      J.set(target, J.add(book.id, "Turns"), J.sub(book.auraTurns, J.Number(J.andThen(include, function()
        return not J.test(a.extra)
      end))))
      if J.test(J.andThen(book.rainOrb, function()
        return J.gt(owner.iceRainTurns, 0)
      end)) then
        J.set(owner, "rainOrbReady", true)
      end
    end
    if J.test(book.groundRate) then
      J.set(e, "groundBook", book.id)
      J.set(e, "groundDamage", a.groundAmount)
      J.set(e, "groundTurns", J.sub(book.groundTurns, J.Number(not J.test(a.extra))))
    end
    if J.test(book.vulnerableTurns) then
      J.set(e, "vulnerableTurns", book.vulnerableTurns)
    end
    if J.test(book.immuneTurns) then
      J.set(owner, "immuneTurns", J.sub(book.immuneTurns, J.Number(not J.test(a.extra))))
    end
    if J.test(book.doubleTurns) then
      J.set(owner, "doubleTurns", book.doubleTurns)
    end
    if J.test(book.spearTurns) then
      J.set(owner, "spearTurns", book.spearTurns)
    end
  end
  
  function F.settleSpellRound(s, e, owner, book, a, ended)
    do
      local _ = F.updateSpellEffects(s, e, owner, book, a, ended)
    end
    if J.test(ended) then
      for _, _t180 in J.iter(J.array({
        "regenPool",
        "regenRate",
        "regenTurns",
        "orbRate",
        "orbTurns",
        "cutOrbRate",
        "cutOrbTurns",
        "evadeTurns",
        "evadeBonus",
        "spellSerial"
      })) do
        local k = _t180
        J.set(owner, k, nil)
      end
      for _, _t182 in J.iter(J.array({
        "burnTurns",
        "burnDamage",
        "paralyzeRate",
        "paralyzeTurns",
        "shredRate",
        "shredTurns"
      })) do
        local k = _t182
        J.set(e, k, nil)
      end
      return nil
    end
    local cut = (function()
      if J.test(a.transform) then
        return rules.openingCut(config, J.array({
          a.transform
        }))
      else
        return (function()
          if J.test(a.recipeOpener) then
            return rules.openingCut(config, a.seq)
          else
            return (function()
              if J.test(J.andThen(book, function()
                return J.get(rules.starterBooks, book.id)
              end)) then
                return book
              else
                return J.null
              end
            end)()
          end
        end)()
      end
    end)()
    local burnTurns = J.Math_max(J.orElse(J.get(book, "burnTurns"), function()
      return 0
    end), J.orElse(J.get(cut, "burnTurns"), function()
      return 0
    end), J.orElse(a.weaponBurnTurns, function()
      return 0
    end))
    if J.test(J.andThen(burnTurns, function()
      return a.burnDamage
    end)) then
      J.set(e, "burnTurns", J.Math_max(J.orElse(e.burnTurns, function()
        return 0
      end), burnTurns))
      J.set(e, "burnDamage", a.burnDamage)
    end
    if J.test(J.gt(owner.cutOrbTurns, 0)) then
      J.set(a, "cutOrbRate", owner.cutOrbRate)
    end
    if J.test(J.andThen(J.get(book, "paralyzeRate"), function()
      return J.lt(F.resistance(e, "paralyze"), 100)
    end)) then
      J.set(e, "paralyzeTurns", book.paralyzeTurns)
      J.set(e, "paralyzeRate", book.paralyzeRate)
    end
    if J.test(J.get(book, "orbRate")) then
      J.set(owner, "orbTurns", book.orbTurns)
      J.set(owner, "orbRate", book.orbRate)
    end
    if J.test(J.get(book, "regenRate")) then
      J.set(owner, "regenTurns", book.regenTurns)
      J.set(owner, "regenRate", book.regenRate)
      J.set(owner, "regenPool", J.method_slice(a.seq, 0, J.get(a.indices, "length")))
    end
    if J.test(not J.test(a.extra)) then
      if J.test(J.andThen(J.andThen(owner.regenTurns == 1, function()
        return J.get(J.get(owner, "regenPool"), "length")
      end), function()
        return J.lt(J.get(s.orbs, "length"), s.orbCapacity)
      end)) then
        local at = J.Math_floor(J.mul(F.spellRoll(s, owner, 50607), J.get(owner.regenPool, "length")))
        local orb = J.get(owner.regenPool, at)
        J.set(owner, "regenPool", J.method_filter(owner.regenPool, function(v, i)
          return i ~= at
        end))
        J.set(a, "recoveredOrb", orb)
        do
          local _ = J.method_push(s.orbs, orb)
        end
        J.set(s, "lastOrb", orb)
      end
      if J.test(J.andThen(J.andThen(J.gt(owner.orbTurns, 0), function()
        return J.lt(J.get(s.orbs, "length"), s.orbCapacity)
      end), function()
        return J.lt(F.spellRoll(s, owner, 14951), J.div(owner.orbRate, 100))
      end)) then
        local orb = J.get(F.elements, J.Math_floor(J.mul(F.spellRoll(s, owner, 39476), J.get(F.elements, "length"))))
        J.set(a, "randomOrb", orb)
        do
          local _ = J.method_push(s.orbs, orb)
        end
        J.set(s, "lastOrb", orb)
      end
      for _, _t184 in J.iter(J.array({
        "burn",
        "paralyze",
        "shred"
      })) do
        local k = _t184
        if J.test(J.gt(J.get(e, J.add(k, "Turns")), 0)) then
          J.set(e, J.add(k, "Turns"), J.sub(J.get(e, J.add(k, "Turns")), 1))
          if J.test(not J.test(J.get(e, J.add(k, "Turns")))) then
            J.set(e, J.add(k, "Turns"), nil)
            J.set(e, (function()
              if J.test(k == "burn") then
                return "burnDamage"
              else
                return J.add(k, "Rate")
              end
            end)(), nil)
          end
        end
      end
      for _, _t187 in J.iter(J.array({
        "regen",
        "orb",
        "cutOrb"
      })) do
        local k = _t187
        if J.test(J.gt(J.get(owner, J.add(k, "Turns")), 0)) then
          J.set(owner, J.add(k, "Turns"), J.sub(J.get(owner, J.add(k, "Turns")), 1))
          if J.test(not J.test(J.get(owner, J.add(k, "Turns")))) then
            J.set(owner, J.add(k, "Turns"), nil)
            J.set(owner, J.add(k, "Rate"), nil)
            if J.test(k == "regen") then
              J.set(owner, "regenPool", nil)
            end
          end
        end
      end
    end
    if J.test(J.get(cut, "cutOrbRate")) then
      J.set(owner, "cutOrbTurns", cut.cutOrbTurns)
      J.set(owner, "cutOrbRate", cut.cutOrbRate)
    end
    if J.test(a.curse == "shred") then
      J.set(e, "shredTurns", 3)
      J.set(e, "shredRate", 30)
    end
    if J.test(J.get(book, "shredRate")) then
      J.set(e, "shredTurns", book.shredTurns)
      J.set(e, "shredRate", book.shredRate)
    end
    J.set(owner, "spellSerial", J.ushr(J.add(J.orElse(owner.spellSerial, function()
      return 0
    end), 1), 0))
  end
  
  function F.turn(s, e, mode, indices, minimumHp)
    if minimumHp == nil then
      minimumHp = 0
    end
    if J.test(J.andThen(F.owlDuel(e), function()
      return F.openingLeft(e)
    end)) then
      return {error = "owlActs"}
    end
    local a = (function()
      if J.test(J.orElse(mode == "break", function()
        return mode == "gunBreak"
      end)) then
        return F.breakPreview(s, e, mode, true, minimumHp)
      else
        return F.preview(s, e, mode, indices, false, true, false, minimumHp)
      end
    end)()
    if J.test(a.error) then
      return a
    end
    local actionsOwner = J.orElse(F.ashHost(s, e), function()
      return e
    end)
    if J.test(J.orElse(a.lethal, function()
      return a.battleEnds
    end)) then
      J.set(e, "slashSealTurns", nil)
    elseif J.test(J.gt(a.slashSealApplied, 0)) then
      J.set(e, "slashSealTurns", a.slashSealApplied)
    elseif J.test(a.purified) then
      J.set(e, "slashSealTurns", nil)
    elseif J.test(J.andThen(J.andThen(not J.test(a.extra), function()
      return J.gt(e.slashSealTurns, 0)
    end), function()
      return (function()
        J.set(e, "slashSealTurns", J.sub(e.slashSealTurns, 1))
        return e.slashSealTurns
      end)() == 0
    end)) then
      J.set(e, "slashSealTurns", nil)
    end
    if J.test(not J.test(a.extra)) then
      if J.test(J.andThen(J.gt(J.get(J.get(a, "wound"), "left"), 0), function()
        return not J.test(a.lethal)
      end)) then
        J.set(actionsOwner, "playerBleed", {
          amount = a.wound.amount,
          left = a.wound.left
        })
      else
        J.set(actionsOwner, "playerBleed", nil)
      end
    end
    if J.test(J.andThen(J.andThen(J.get(J.get(J.get(config, "monsters"), e.type), "bossMoves"), function()
      return J.get(config.monsters, e.type).resistance
    end), function()
      return not J.test(a.extra)
    end)) then
      if J.test(J.orElse(J.orElse(J.orElse(a.exposed, function()
        return a.stopped
      end), function()
        return a.interrupt
      end), function()
        return a.bloodStun
      end)) then
        J.set(e, "controlRest", true)
      else
        J.set(e, "controlRest", nil)
      end
    end
    J.set(actionsOwner, "weaponSerial", J.ushr(J.add(J.orElse(actionsOwner.weaponSerial, function()
      return 0
    end), 1), 0))
    if J.test(a.bleed) then
      J.set(e, "bleedTurns", 3)
      J.set(e, "bleedCap", a.bleed)
      J.set(e, "bleedPercent", a.bleedPercent)
    end
    if J.test(J.andThen(J.andThen(not J.test(a.extra), function()
      return J.gt(e.bleedTurns, 0)
    end), function()
      return (function()
        J.set(e, "bleedTurns", J.sub(e.bleedTurns, 1))
        return e.bleedTurns
      end)() == 0
    end)) then
      J.set(e, "bleedTurns", nil)
      J.set(e, "bleedCap", nil)
      J.set(e, "bleedPercent", nil)
    end
    if J.test(a.oniStrike) then
      J.set(actionsOwner, "oniReady", nil)
    end
    if J.test(mode == "slash") then
      J.set(actionsOwner, "knightReady", nil)
      J.set(actionsOwner, "allyVerdictReady", nil)
    elseif J.test(J.andThen(mode == "defend", function()
      return F.weaponTraits(s).answer
    end)) then
      J.set(actionsOwner, "knightReady", J.orElse(F.weaponTraits(s).window, function()
        return -J.num(1)
      end))
    elseif J.test(J.andThen(not J.test(a.extra), function()
      return J.gt(actionsOwner.knightReady, 0)
    end)) then
      J.set(actionsOwner, "knightReady", J.sub(actionsOwner.knightReady, 1))
    end
    if J.test(J.andThen(not J.test(a.extra), function()
      return F.loadoutPerks(s).openingPower
    end)) then
      J.set(actionsOwner, "hoodRounds", J.add(J.orElse(actionsOwner.hoodRounds, function()
        return 0
      end), 1))
    end
    if J.test(J.orElse(a.gun, function()
      return J.method_some(a.hits, function(h)
        return J.andThen(J.gt(h.damage, 0), function()
          return not J.test(h.burn)
        end)
      end)
    end)) then
      J.set(actionsOwner, "gunFocus", nil)
    end
    if J.test(J.andThen(J.andThen(a.interrupt, function()
      return a.gun
    end), function()
      return F.loadoutPerks(s).gunFocus
    end)) then
      J.set(actionsOwner, "gunFocus", F.loadoutPerks(s).gunFocus)
    end
    if J.test(J.andThen(J.gt(actionsOwner.meadActions, 0), function()
      return (function()
        if J.test(a.interrupt) then
          return J.orElse(a.gun, function()
            return a.breakImpact
          end)
        else
          return J.orElse(J.get(a.hits, "length"), function()
            return a.recipe
          end)
        end
      end)()
    end)) then
      J.set(actionsOwner, "meadActions", J.sub(actionsOwner.meadActions, 1))
    end
    if J.test(J.andThen(not J.test(a.extra), function()
      return F.loadoutPerks(s).honeyStep
    end)) then
      J.set(actionsOwner, "honeyRounds", J.add(J.coalesce(actionsOwner.honeyRounds, function()
        return (function()
          if J.test(actionsOwner.honeySpent) then
            return 1
          else
            return 0
          end
        end)()
      end), 1))
      J.set(actionsOwner, "honeySpent", true)
    end
    if J.test(J.orElse(mode == "evade", function()
      return a.honey
    end)) then
      J.set(s, "evadeSerial", J.ushr(J.add(J.orElse(s.evadeSerial, function()
        return 0
      end), 1), 0))
    end
    if J.test(mode == "defend") then
      J.set(actionsOwner, "guardBonus", nil)
    end
    if J.test(J.andThen(not J.test(a.extra), function()
      return J.gt(actionsOwner.evadeTurns, 0)
    end)) then
      J.set(actionsOwner, "evadeTurns", J.sub(actionsOwner.evadeTurns, 1))
      if J.test(not J.test(actionsOwner.evadeTurns)) then
        J.set(actionsOwner, "evadeTurns", nil)
        J.set(actionsOwner, "evadeBonus", nil)
      end
    elseif J.test(J.andThen(mode == "evade", function()
      return not J.test(actionsOwner.evadeTurns)
    end)) then
      J.set(actionsOwner, "evadeBonus", nil)
    end
    local book = J.andThen(a.recipe, function()
      return J.method_find(F.recipes, function(r)
        return r.id == a.recipe
      end)
    end)
    if J.test(book) then
      if J.test(book.evadeTurns) then
        J.set(actionsOwner, "evadeTurns", book.evadeTurns)
      end
      for _, _t81 in J.iter(J.array({"guardBonus", "evadeBonus"})) do
        local k = _t81
        if J.test(J.andThen(J.andThen(J.get(book, k), function()
          return book.id ~= "jackMask"
        end), function()
          return not J.test(J.andThen(J.andThen(k == "guardBonus", function()
            return book.guardOrb
          end), function()
            return book.nextActionOnly
          end))
        end)) then
          J.set(actionsOwner, k, J.Math_max(J.orElse(J.get(actionsOwner, k), function()
            return 0
          end), J.get(book, k)))
        end
      end
    end
    if J.test(J.andThen(J.andThen(J.andThen(J.andThen(J.andThen(a.responds, function()
      return not J.test(a.support)
    end), function()
      return not J.test(a.verdict)
    end), function()
      return not J.test(a.evadeSuccess)
    end), function()
      return not J.test(J.andThen(a.whisperSpent, function()
        return a.sealed
      end))
    end), function()
      return J.get(J.get(a, "counterHits"), "length")
    end)) then
      J.set(actionsOwner, "soulShieldGuard", nil)
    end
    if not J.present(e.maxHp) then
      J.set(e, "maxHp", e.hp)
    end
    if J.test(a.interrupt) then
      do
        local _ = F.refillOrb(s, actionsOwner)
      end
      if J.test(J.gt(e.orbWard, 0)) then
        J.set(e, "orbWard", a.orbWardAfter)
      end
      J.set(e, "hp", J.Math_max(0, J.sub(e.hp, a.total)))
      J.set(e, "exposed", true)
      J.set(e, "breakWait", a.cooldown)
      if J.test(J.andThen(not J.test(a.gun), function()
        return J.gt(a.cooldown, 0)
      end)) then
        J.set(e, "ordinaryBreakCooling", true)
      else
        J.set(e, "ordinaryBreakCooling", nil)
      end
      if J.test(J.andThen(e.mirrorsLeft, function()
        return (function()
          J.set(e, "mirrorsLeft", J.sub(e.mirrorsLeft, 1))
          return e.mirrorsLeft
        end)() == 0
      end)) then
        J.set(e, "mirrorsCleared", true)
      end
      do
        local _ = F.updateMirrors(e)
      end
      if J.test(J.andThen(J.andThen(J.get(J.get(F.bossRotation(e), 0), "below") ~= a.phaseBefore, function()
        return J.gt(e.hp, 0)
      end), function()
        return (function()
          local obj = J.get(J.get(J.get(config, "monsters"), e.type), "bossMoves")
          if J.present(obj) then
            return J.method_some(obj, function(v)
              return v.below
            end)
          end
        end)()
      end)) then
        J.set(e, "stanceStep", 0)
      end
      if J.test(J.gt(a.total, 0)) then
        J.set(e, "fragile", nil)
        J.set(e, "ravenSunder", nil)
      end
      if J.test(J.orElse(a.gun, function()
        return a.breakImpact
      end)) then
        J.set(s, "nextAttackBonus", nil)
      end
      if J.test(a.gun) then
        do
          local _ = F.advanceCritical(s)
        end
        J.set(e, "shotsFired", J.add(J.orElse(e.shotsFired, function()
          return 0
        end), 1))
      end
      local renewed = F.needsEncore(e, e.hp)
      if J.test(renewed) then
        local _ = F.startEncore(e)
      end
      local owner = J.orElse(F.ashHost(s, e), function()
        return e
      end)
      J.set(s, "hp", a.remainingHp)
      do
        local _ = F.settleBanner(owner, a)
      end
      do
        local _ = F.settleRequiem(owner, a)
      end
      local defeated = J.andThen(s.hp == 0, function()
        return not J.test(owner.requiemTurns)
      end)
      if J.test(J.orElse(defeated, function()
        return owner.hp == 0
      end)) then
        J.set(owner, "bloodBlade", nil)
        J.set(owner, "deadWait", nil)
        J.set(owner, "oniReady", nil)
        J.set(owner, "relayBook", nil)
        J.set(owner, "bannerTurns", nil)
        J.set(owner, "bannerCooldown", nil)
      end
      if J.test(J.orElse(defeated, function()
        return owner.hp == 0
      end)) then
        J.set(owner, "soulShieldGuard", nil)
        J.set(owner, "wallTurns", nil)
      end
      do
        local _ = F.advanceEchoes(s, a, true)
      end
      do
        local _ = F.settleSpellRound(s, e, actionsOwner, J.null, a, J.orElse(defeated, function()
          return J.le(actionsOwner.hp, 0)
        end))
      end
      do
        local _ = F.grantCombatOrb(s, a, defeated, actionsOwner)
      end
      return (function()
        local result = {}
        J.copyInto(result, a)
        result.renewed = renewed
        result.victory = J.andThen(e.hp == 0, function()
          return not J.test(defeated)
        end)
        result.defeated = defeated
        return result
      end)()
    end
    if J.test(J.andThen(a.attackArt == "mirandaAxe", function()
      return J.orElse(a.opening, function()
        return a.responds
      end)
    end)) then
      J.set(e, "axeRoll", J.rem(J.add(J.orElse(e.axeRoll, function()
        return 0
      end), 1), 100))
      J.set(e, "axeCritStreak", (function()
        if J.test(J.orElse(a.openingCritical, function()
          return a.counterCritical
        end)) then
          return J.add(J.orElse(e.axeCritStreak, function()
            return 0
          end), 1)
        else
          return 0
        end
      end)())
    end
    if J.test(J.andThen(a.support, function()
      return a.attackArt == "soulLight"
    end)) then
      J.set(e, "soulLightUsed", true)
    end
    if J.test(a.purified) then
      J.set(e, "slowTurns", nil)
      J.set(e, "dreamWeakened", nil)
    end
    if J.test(J.andThen(J.andThen(a.support, function()
      return not J.test(a.evadeSuccess)
    end), function()
      return a.attackArt == "nightmare"
    end)) then
      J.set(e, "dreamWeakened", true)
    elseif J.test(J.andThen(a.responds, function()
      return not J.test(a.support)
    end)) then
      J.set(e, "dreamWeakened", nil)
    end
    if J.test(a.verdict) then
      if J.test(not J.test(a.verdictBlocked)) then
        J.set(e, "slowTurns", 2)
      end
      J.set(e, "verdictCooldown", 30)
    elseif J.test(not J.test(a.extra)) then
      if J.test(J.gt(e.slowTurns, 0)) then
        J.set(e, "slowTurns", J.sub(e.slowTurns, 1))
      end
      if J.test(J.gt(e.verdictCooldown, 0)) then
        J.set(e, "verdictCooldown", J.sub(e.verdictCooldown, 1))
      end
    end
    if J.test(J.andThen(e.type == "yellowSoul", function()
      return a.responds
    end)) then
      J.set(e, "soulRoll", J.rem(J.add(J.orElse(e.soulRoll, function()
        return 0
      end), 1), 100))
    end
    if J.test(J.orElse(not J.test(a.extra), function()
      return a.exposed
    end)) then
      J.set(e, "stanceStep", J.add(J.orElse(e.stanceStep, function()
        return 0
      end), 1))
    end
    if J.test(a.exposed) then
      J.set(e, "exposed", nil)
    end
    if J.test(J.andThen(J.andThen(not J.test(a.extra), function()
      return J.gt(e.breakWait, 0)
    end), function()
      return not J.test(J.andThen(e.ordinaryBreakCooling, function()
        return a.exposed
      end))
    end)) then
      J.set(e, "breakWait", J.sub(e.breakWait, 1))
    end
    if J.test(a.evadeCooldown) then
      J.set(e, "breakWait", J.sub(e.breakWait, a.evadeCooldown))
    end
    if J.test(not J.test(e.breakWait)) then
      J.set(e, "ordinaryBreakCooling", nil)
    end
    J.set(e, "firstSpent", true)
    J.set(s, "hp", J.Math_max(0, J.sub(s.hp, a.first)))
    if J.test(not J.test(s.hp)) then
      J.set(s, "nextDamageReduction", nil)
    end
    if J.test(J.andThen(not J.test(s.hp), function()
      return not J.test(J.orElse(F.ashHost(s, e), function()
        return e
      end).requiemTurns)
    end)) then
      J.set(actionsOwner, "bloodBlade", nil)
      J.set(actionsOwner, "deadWait", nil)
      J.set(actionsOwner, "oniReady", nil)
      J.set(actionsOwner, "relayBook", nil)
      J.set(actionsOwner, "soulShieldGuard", nil)
      J.set(actionsOwner, "wallTurns", nil)
      return (function()
        local result = {}
        J.copyInto(result, a)
        result.defeated = true
        result.victory = false
        return result
      end)()
    end
    for _, _t88 in J.iter(J.array({
      "nextAttackBonus",
      "nextDamageReduction"
    })) do
      local key = _t88
      if J.test(J.get(a, key)) then
        J.set(s, key, J.get(a, key))
      else
        J.set(s, key, nil)
      end
    end
    local host = F.ashHost(s, e)
    if J.test(J.andThen(host, function()
      return not J.test(a.extra)
    end)) then
      J.set(host, "rounds", a.round)
      if J.test(not J.test(a.collapse)) then
        for _, _t90 in J.iter(F.ashLiving(host, a.round)) do
          local id = _t90
          if J.test(J.get(J.get(J.get(host, "ashSpirits"), id), "exposed")) then
            J.set(J.get(host.ashSpirits, id), "exposed", nil)
          end
        end
      end
    end
    if J.test(J.gt(a.total, 0)) then
      J.set(e, "ravenSunder", nil)
      if J.test(J.method_some(a.hits, function(h)
        return J.andThen(not J.test(h.burn), function()
          return J.gt(h.damage, 0)
        end)
      end)) then
        J.set(e, "fragile", nil)
      end
      local spellWound = J.get(book, "fragile")
      local fragility = J.Math_max(J.orElse(a.anchorWound, function()
        return 0
      end), J.orElse(a.gearWound, function()
        return 0
      end), J.orElse(spellWound, function()
        return 0
      end))
      if J.test(fragility) then
        J.set(e, "fragile", fragility)
      end
    end
    if J.test(a.soulFallen) then
      for _, _t92 in J.iter(a.hits) do
        local hit = _t92
        for _, _t94 in J.iter(J.orElse(hit.soulOthers, function()
          return J.array({})
        end)) do
          local _t95 = _t94
          local id = J.get(_t95, "id")
          local damage = J.get(_t95, "damage")
          do
            local actor = (function()
              if J.test(id == host.type) then
                return host
              else
                return J.get(host.ashSpirits, id)
              end
            end)()
            J.set(actor, "hp", J.Math_max(0, J.sub(actor.hp, damage)))
            if J.test(actor.orbWard) then
              J.set(actor, "orbWard", J.Math_max(0, J.sub(actor.orbWard, damage)))
            end
            if J.test(damage) then
              J.set(actor, "fragile", nil)
              J.set(actor, "ravenSunder", nil)
            end
          end
        end
      end
    end
    if J.test(J.method_some(a.hits, function(h)
      return J.orElse(J.gt(h.damage, 0), function()
        return (function()
          local obj = J.get(h, "soulOthers")
          if J.present(obj) then
            return J.method_some(obj, function(v)
              return J.gt(v.damage, 0)
            end)
          end
        end)()
      end)
    end)) then
      local _ = F.advanceCritical(s)
    end
    if J.test(a.whisperSpent) then
      J.set(e, "jackWhisper", nil)
    end
    if J.test(treasure.isTonic(mode)) then
      J.set(s, J.get(treasure.tonicStock, mode), J.sub(J.get(s, J.get(treasure.tonicStock, mode)), 1))
    end
    if J.test(mode == "starOrbBox") then
      local box = treasure.supply("starOrbBox")
      local count = J.Math_min(J.sub(s.orbCapacity, J.get(s.orbs, "length")), J.add(box.orbMin, J.Math_floor(J.mul(J.Math_random(), J.add(J.sub(box.orbMax, box.orbMin), 1)))))
      J.set(a, "orbsGained", J.Array_from({length = count}, function()
        return rules.weightedChoice(F.elements, function(id)
          return J.get(config.distribution.rewards.orbBox, id)
        end, J.Math.random)
      end))
      do
        local _ = J.method_push(s.orbs, table.unpack(J.concat(a.orbsGained)))
      end
      J.set(s, "lastOrb", J.method_at(a.orbsGained, -J.num(1)))
      J.set(s, "starOrbBoxes", J.sub(s.starOrbBoxes, 1))
    end
    local wineOwner = J.orElse(host, function()
      return e
    end)
    do
      local _ = F.settleRequiem(wineOwner, a)
    end
    do
      local _ = F.settleBanner(wineOwner, a)
    end
    if J.test(J.andThen(wineOwner.wineTurn, function()
      return wineOwner.wineUses == nil
    end)) then
      J.set(wineOwner, "wineUses", 1)
    end
    if J.test(a.extra) then
      J.set(wineOwner, "wineTurn", "followup")
    elseif J.test(J.orElse(wineOwner.wineTurn == "followup", function()
      return treasure.isTonic(mode)
    end)) then
      J.set(wineOwner, "wineTurn", nil)
    end
    if J.test(J.gt(e.orbWard, 0)) then
      J.set(e, "orbWard", a.orbWardAfter)
    end
    J.set(s, "orbs", J.method_filter(s.orbs, function(_, i)
      return not J.test(J.method_includes(a.indices, i))
    end))
    J.set(e, "hp", (function()
      if J.test(a.detonate) then
        return 0
      else
        return J.Math_max(0, J.add(J.sub(J.sub(e.hp, a.total), a.selfLoss), a.selfHeal))
      end
    end)())
    J.set(s, "hp", a.remainingHp)
    if J.test(a.paid) then
      J.set(wineOwner, "bloodBlade", s.equipped.weapon)
    end
    if J.test(a.bloodBonus) then
      J.set(wineOwner, "bloodBlade", nil)
    end
    if J.test(J.andThen(J.orElse(a.bloodStun, function()
      return a.spellStun
    end), function()
      return J.gt(e.hp, 0)
    end)) then
      J.set(e, "exposed", true)
    end
    if J.test(a.oniReadied) then
      J.set(wineOwner, "oniReady", true)
    end
    if J.test(J.orElse(a.oniStrike, function()
      return a.reprisalPierce
    end)) then
      J.set(wineOwner, "oniReady", nil)
    end
    if J.test(J.andThen(J.andThen(a.resonanceBonus, function()
      return J.ge(J.get(a.seq, "length"), 3)
    end), function()
      return F.loadoutPerks(s).longRefund
    end)) then
      J.set(s, "quillCastSerial", J.ushr(J.add(J.orElse(s.quillCastSerial, function()
        return 0
      end), 1), 0))
    end
    if J.test(a.refundSteps) then
      J.set(wineOwner, "refundSteps", (function()
        local result = {}
        J.copyInto(result, wineOwner.refundSteps)
        J.copyInto(result, a.refundSteps)
        return result
      end)())
    elseif J.test(a.gearRefund) then
      J.set(wineOwner, "gearRefundUsed", true)
    end
    if J.test(a.guardIce) then
      do
        local _ = J.method_push(s.orbs, "ice")
      end
      J.set(s, "lastOrb", "ice")
      J.set(wineOwner, "frostUses", J.add(J.coalesce(wineOwner.frostUses, function()
        return (function()
          if J.test(wineOwner.guardIceUsed) then
            return 1
          else
            return 0
          end
        end)()
      end), 1))
      J.set(wineOwner, "guardIceUsed", true)
    end
    do
      local _ = F.refillOrb(s, wineOwner)
    end
    if J.test(J.andThen(J.andThen(J.gt(e.hp, 0), function()
      return a.support
    end), function()
      return a.attackArt == "selfBurst"
    end)) then
      J.set(e, "exposed", true)
    end
    if J.test(J.get(a.summoned, "length")) then
      for _, _t99 in J.iter(a.summoned) do
        local beat = _t99
        if not J.test(beat.reactionHp == nil) then
          local actor = J.get(host.ashSpirits, beat.id)
          J.set(actor, "hp", beat.reactionHp)
          if J.test(actor.orbWard) then
            J.set(actor, "orbWard", beat.reactionWard)
          end
        end
      end
      for _, _t101 in J.iter(J.orElse(J.get(J.get(a, "strike"), "reactions"), function()
        return J.array({})
      end)) do
        local hit = _t101
        do
          local _ = F.landCounter(J.get(host.ashSpirits, hit.targetId), (function()
            local result = {}
            J.copyInto(result, hit)
            result.damage = 0
            return result
          end)())
        end
      end
    elseif J.test(J.andThen(a.coronaResult, function()
      return not J.test(a.detonate)
    end)) then
      J.set(e, "hp", a.coronaResult.enemyHp)
    end
    if J.test(J.andThen(J.gt(e.hp, 0), function()
      return not J.test(J.get(a.summoned, "length"))
    end)) then
      local _ = F.landCounter(e, (function()
        if J.test(J.andThen(a.coronaResult, function()
          return a.strike
        end)) then
          return (function()
            local result = {}
            J.copyInto(result, a.strike)
            result.damage = 0
            return result
          end)()
        else
          return a.strike
        end
      end)())
    end
    if J.test(J.andThen(J.gt(e.hp, 0), function()
      return a.phaseBefore ~= J.coalesce(J.get(J.get(F.bossRotation(e), 0), "below"), function()
        return rules.fieldDefaults.movePhaseCeiling
      end)
    end)) then
      J.set(e, "stanceStep", 0)
    end
    do
      local _ = F.updateMirrors(e)
    end
    local renewed = J.andThen(F.needsEncore(e, e.hp), function()
      return J.orElse(J.gt(s.hp, 0), function()
        return J.gt(wineOwner.requiemTurns, 0)
      end)
    end)
    if J.test(renewed) then
      local _ = F.startEncore(e)
    end
    if J.test(J.orElse(a.battleEnds, function()
      return J.andThen(not J.test(s.hp), function()
        return not J.test(wineOwner.requiemTurns)
      end)
    end)) then
      J.set(wineOwner, "soulShieldGuard", nil)
      J.set(wineOwner, "wallTurns", nil)
    end
    local defeated = J.andThen(s.hp == 0, function()
      return J.orElse(not J.test(wineOwner.requiemTurns), function()
        return J.le(wineOwner.hp, 0)
      end)
    end)
    if J.test(J.orElse(J.orElse(defeated, function()
      return J.le(wineOwner.hp, 0)
    end), function()
      return J.andThen(host, function()
        return F.ashConcedes(host)
      end)
    end)) then
      J.set(wineOwner, "relayBook", nil)
    end
    do
      local _ = F.advanceEchoes(s, a, J.orElse(J.orElse(not J.test(a.extra), function()
        return defeated
      end), function()
        return a.battleEnds
      end))
    end
    if J.test(J.orElse(defeated, function()
      return J.le(wineOwner.hp, 0)
    end)) then
      J.set(wineOwner, "bloodBlade", nil)
      J.set(wineOwner, "deadWait", nil)
      J.set(wineOwner, "oniReady", nil)
      J.set(wineOwner, "bannerTurns", nil)
      J.set(wineOwner, "bannerCooldown", nil)
      J.set(wineOwner, "requiemTurns", nil)
      J.set(wineOwner, "requiemCooldown", nil)
    end
    do
      local _ = F.settleSpellRound(s, e, actionsOwner, book, a, J.orElse(J.orElse(defeated, function()
        return a.battleEnds
      end), function()
        return J.le(wineOwner.hp, 0)
      end))
    end
    do
      local _ = F.grantCombatOrb(s, a, defeated, actionsOwner)
    end
    return (function()
      local result = {}
      J.copyInto(result, a)
      result.renewed = renewed
      result.victory = J.andThen(e.hp == 0, function()
        return not J.test(defeated)
      end)
      result.defeated = defeated
      return result
    end)()
  end
  
  function F.bannerHealing(maxHp)
    local rate = J.coalesce(J.get(J.get(J.get(config, "portSettings"), "royalBanner"), "heal"), function()
      return rules.royalBanner.heal
    end)
    return (function()
      if J.test(J.gt(rate, 0)) then
        return J.Math_max(1, J.Math_floor(J.div(J.mul(maxHp, rate), 100)))
      else
        return 0
      end
    end)()
  end
  
  function F.settleBanner(owner, action)
    if J.test(action.recipe == "banner") then
      J.set(owner, "bannerCooldown", rules.royalBanner.cd)
    elseif J.test(J.andThen(J.andThen(not J.test(action.extra), function()
      return J.gt(owner.bannerCooldown, 0)
    end), function()
      return (function()
        J.set(owner, "bannerCooldown", J.sub(owner.bannerCooldown, 1))
        return owner.bannerCooldown
      end)() == 0
    end)) then
      J.set(owner, "bannerCooldown", nil)
    end
    if J.test(action.bannerTurns) then
      local left = J.sub(action.bannerTurns, J.Number(action.bannerPulse))
      if J.test(J.gt(left, 0)) then
        J.set(owner, "bannerTurns", left)
      else
        J.set(owner, "bannerTurns", nil)
      end
    end
  end
  
  function F.settleRequiem(owner, action)
    if J.test(J.gt(action.songLeft, 0)) then
      J.set(owner, "requiemTurns", action.songLeft)
    else
      J.set(owner, "requiemTurns", nil)
    end
    if J.test(action.recipe == "requiem") then
      J.set(owner, "requiemCooldown", rules.requiem.cd)
    elseif J.test(J.andThen(J.andThen(not J.test(action.extra), function()
      return J.gt(owner.requiemCooldown, 0)
    end), function()
      return (function()
        J.set(owner, "requiemCooldown", J.sub(owner.requiemCooldown, 1))
        return owner.requiemCooldown
      end)() == 0
    end)) then
      J.set(owner, "requiemCooldown", nil)
    end
  end
  
  function F.meadCost(s)
    return J.Math_max(1, J.Math_ceil(J.div(J.mul(vitality.limit(s), treasure.supply("goldenMead").hpCostPercent), 100)))
  end
  
  function F.drinkMead(s, p)
    local e = J.get(J.get(s.floors, s.floor).grid, p)
    local cost = F.meadCost(s)
    if J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(s.dead, function()
      return J.get(J.get(s, "activeBattle"), "floor") ~= s.floor
    end), function()
      return s.activeBattle.p ~= p
    end), function()
      return J.get(e, "kind") ~= "enemy"
    end), function()
      return not J.test(s.goldenMead)
    end), function()
      return e.meadActions ~= nil
    end), function()
      return J.le(s.hp, cost)
    end), function()
      return J.andThen(F.owlDuel(e), function()
        return F.openingLeft(e)
      end)
    end)) then
      return false
    end
    J.set(s, "hp", J.sub(s.hp, cost))
    J.set(e, "meadActions", treasure.supply("goldenMead").actions)
    return true
  end
  
  function F.remainingUses(e, id)
    local used = (function()
      if J.test(id == "wine") then
        return J.coalesce(e.wineUses, function()
          return (function()
            if J.test(e.wineTurn) then
              return 1
            else
              return 0
            end
          end)()
        end)
      else
        return J.orElse(e.watchUses, function()
          return 0
        end)
      end
    end)()
    return J.Math_max(0, J.sub(J.coalesce(treasure.supply(id).battleUses, function()
      return 5
    end), used))
  end
  
  function F.primeWine(s, p)
    local e = J.get(J.get(s.floors, s.floor).grid, p)
    if J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(s.dead, function()
      return J.get(J.get(s, "activeBattle"), "floor") ~= s.floor
    end), function()
      return s.activeBattle.p ~= p
    end), function()
      return J.get(e, "kind") ~= "enemy"
    end), function()
      return J.andThen(F.owlDuel(e), function()
        return F.openingLeft(e)
      end)
    end), function()
      return e.wineTurn
    end), function()
      return not J.test(J.gt(s.wines, 0))
    end), function()
      return not J.test(F.remainingUses(e, "wine"))
    end)) then
      return false
    end
    J.set(e, "wineUses", J.add(J.orElse(e.wineUses, function()
      return 0
    end), 1))
    J.set(e, "wineTurn", "ready")
    return true
  end
  
  function F.watchCanReset(e)
    return J.andThen(J.gt(J.get(e, "breakWait"), 0), function()
      return J.gt(F.remainingUses(e, "rabbitWatch"), 0)
    end)
  end
  
  function F.useWatch(s, p)
    local e = J.get(J.get(s.floors, s.floor).grid, p)
    if J.test(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(J.orElse(s.dead, function()
      return J.get(J.get(s, "activeBattle"), "floor") ~= s.floor
    end), function()
      return s.activeBattle.p ~= p
    end), function()
      return J.get(e, "kind") ~= "enemy"
    end), function()
      return J.andThen(F.owlDuel(e), function()
        return F.openingLeft(e)
      end)
    end), function()
      return not J.test(F.watchCanReset(e))
    end), function()
      return not J.test(J.gt(s.watches, 0))
    end)) then
      return false
    end
    J.set(e, "watchUses", J.add(J.orElse(e.watchUses, function()
      return 0
    end), 1))
    J.set(e, "breakWait", 0)
    J.set(e, "ordinaryBreakCooling", nil)
    return true
  end
  
  function F.encounterHealthFloor(s, e)
    local room = J.get(J.get(s, "floors"), s.floor)
    return J.Number(J.andThen(J.andThen(J.andThen(e.type == "abyssEye", function()
      return J.get(room, "terminalRoom") == "blood"
    end), function()
      return not J.test(room.rescued)
    end), function()
      return J.get(room.grid, room.eyeSeat) == e
    end))
  end
  
  function F.encounterPreview(s, e, mode, indices)
    return F.preview(s, e, mode, indices, false, false, false, F.encounterHealthFloor(s, e))
  end
  
  function F.displayPreview(s, e, mode, indices)
    return F.preview(s, e, mode, indices, false, false, false, F.encounterHealthFloor(s, e), true)
  end
  
  function F.encounterTurn(s, e, mode, indices)
    return F.turn(s, e, mode, indices, F.encounterHealthFloor(s, e))
  end
  
  F.elements = rules.elements
  F.maxCast = rules.maxCast
  F.maxSame = rules.maxSame
  F.recipes = config.recipes
  F.weakness = J.Object_fromEntries(J.method_map(J.Object_entries(config.monsters), function(_t146)
    local _t147 = _t146
    local id = J.get(_t147, 0)
    local m = J.get(_t147, 1)
    return J.array({
      id,
      m.weakness
    })
  end))
  F.gearById = J.newMap(J.method_map(config.loot.gear, function(g)
    return J.array({
      g.id,
      g
    })
  end))
  F.previousLoadout = {}
  F.activePerks = {}
  F.spirits = J.array({
    "sleepGod",
    "lakeGod",
    "blackGoat"
  })
  F.introductoryActions = J.newSet(J.array({"birdShout", "eightWays"}))
  
  function F.isVerdictMove(move)
    return J.orElse(move.stance == "verdict", function()
      return move.attackArt == "executionVerdict"
    end)
  end
  
  function F.owlDuel(e)
    return not J.test(not J.test(J.orElse(e.prisonLord, function()
      return J.andThen(e.ashTrial, function()
        return e.type == "owl"
      end)
    end)))
  end
  
  F.owlArt = rules.owlArt
  
  function F.bonusDamage(amount, bonus)
    if bonus == nil then
      bonus = 0
    end
    return J.Math_floor(J.div(J.mul(amount, J.add(100, bonus)), 100))
  end
  
  function F.reducedDamage(amount, reduction)
    if reduction == nil then
      reduction = 0
    end
    return J.Math_floor(J.div(J.mul(amount, J.sub(100, reduction)), 100))
  end
  
  F.ticketSeed = nil
  F.critTickets = nil
  rollEvade = rollEvade or F.shotRoll
  return F
end
