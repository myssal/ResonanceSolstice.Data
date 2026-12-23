local J = require("BSTower/CombatValues")
return function(config, rules, vitality)
  local F = {}
  
  function F.forgeLevel(state, id)
    local level = J.get(J.get(state, "forged"), id)
    return (function()
      if J.test(J.Number_isSafeInteger(level)) then
        return J.Math_max(0, J.Math_min(J.orElse(J.get(F.gear(id), "forgeLimit"), function()
          return 0
        end), level))
      else
        return 0
      end
    end)()
  end
  
  function F.stat(state, key)
    if J.test(key == "maxHp") then
      return vitality.limit(state)
    end
    if J.test(J.orElse(key == "critChance", function()
      return key == "critDamage"
    end)) then
      local base = J.coalesce(J.get(state, key), function()
        return (function()
          if J.test(key == "critChance") then
            return config.vitality.initialCrit
          else
            return config.vitality.initialCritDamage
          end
        end)()
      end)
      local ring = F.gear(J.get(J.get(state, "equipped"), "ring"))
      local weapon = J.get(F.gear(J.get(J.get(state, "equipped"), "weapon")), "traits")
      if J.test(J.andThen(key == "critChance", function()
        return J.get(weapon, "perfect")
      end)) then
        return 100
      end
      if J.test(J.andThen(key == "critChance", function()
        return J.get(J.get(ring, "combatPerk"), "kind") == "bearResolve"
      end)) then
        return ring.combatPerk.value
      end
      local bonus = (function()
        if J.test(J.andThen(key == "critChance", function()
          return J.method_includes(J.array({"keenEye", "reckless"}), J.get(J.get(ring, "combatPerk"), "kind"))
        end)) then
          return ring.combatPerk.value
        else
          return 0
        end
      end)()
      local head = J.get(F.gear(J.get(J.get(state, "equipped"), "head")), "combatPerk")
      local mastered = J.andThen(J.get(weapon, "forgeCritical") ~= nil, function()
        return J.ge(F.forgeLevel(state, state.equipped.weapon), 5)
      end)
      local loadoutPower = (function()
        if J.test(key == "critDamage") then
          return J.add(J.method_reduce(J.Object_values(J.orElse(state.equipped, function()
            return {}
          end)), function(n, id)
            return J.add(n, J.orElse(J.get(J.get(F.gear(id), "traits"), "criticalPower"), function()
              return 0
            end))
          end, 0), (function()
            if J.test(mastered) then
              return weapon.forgeCritical
            else
              return 0
            end
          end)())
        else
          return 0
        end
      end)()
      local shieldCrit = (function()
        if J.test(key == "critChance") then
          return J.orElse(J.get(J.get(F.gear(J.get(J.get(state, "equipped"), "armor")), "traits"), "crit"), function()
            return 0
          end)
        else
          return 0
        end
      end)()
      local total = J.add(J.add(J.add(J.add(J.add(J.add(base, loadoutPower), shieldCrit), (function()
        if J.test(J.andThen(key == "critChance", function()
          return not J.test(mastered)
        end)) then
          return J.orElse(J.get(weapon, "crit"), function()
            return 0
          end)
        else
          return 0
        end
      end)()), J.orElse(J.get(ring, key), function()
        return 0
      end)), bonus), (function()
        if J.test(J.andThen(key == "critChance", function()
          return J.get(head, "kind") == "oniGuard"
        end)) then
          return head.value
        else
          return 0
        end
      end)())
      return (function()
        if J.test(key == "critChance") then
          return J.Math_max(0, J.Math_min(100, total))
        else
          return total
        end
      end)()
    end
    local result = J.get(state, key)
    for _, _t1 in J.iter(J.Object_values(J.orElse(state.equipped, function()
      return {}
    end))) do
      local id = _t1
      result = J.add(result, J.orElse(J.get(F.gear(id), key), function()
        return 0
      end))
    end
    if J.test(J.andThen(key == "atk", function()
      return J.get(J.get(state, "equipped"), "weapon")
    end)) then
      result = J.add(result, J.mul(F.forgeLevel(state, state.equipped.weapon), config.depth.forgeGain))
    end
    if J.test(J.orElse(key == "atk", function()
      return key == "def"
    end)) then
      local permanent = J.method_reduce(J.Object_values(J.coalesce(state.outsiderGifts, function()
        return {}
      end)), function(sum, g)
        return J.add(sum, J.get(g, key))
      end, 0)
      local adjusted = J.add(J.Math_round(J.div(J.mul(J.sub(result, permanent), J.get(rules.difficulty(config, state.difficulty), key)), 100)), permanent)
      local pact = J.get(F.gear(J.get(J.get(state, "equipped"), "ring")), "combatPerk")
      if J.test(J.andThen(J.get(pact, "kind") == "reckless", function()
        return key == "def"
      end)) then
        return J.Math_floor(J.div(J.mul(adjusted, J.coalesce(J.get(J.get(F.gear(state.equipped.ring), "traits"), "defenseKeep"), function()
          return 50
        end)), 100))
      end
      if J.test(key == "atk") then
        local head = J.get(F.gear(J.get(J.get(state, "equipped"), "head")), "combatPerk")
        local rate = J.add(J.add(J.add(J.orElse(J.get(J.get(F.gear(J.get(J.get(state, "equipped"), "weapon")), "traits"), "attack"), function()
          return 0
        end), J.orElse(J.get(J.get(F.gear(J.get(J.get(state, "equipped"), "ring")), "traits"), "attack"), function()
          return 0
        end)), (function()
          if J.test(J.get(pact, "kind") == "goatPact") then
            return pact.value
          else
            return 0
          end
        end)()), (function()
          if J.test(J.get(head, "kind") == "maskPower") then
            return head.value
          else
            return 0
          end
        end)())
        if J.test(rate) then
          return J.Math_round(J.div(J.mul(adjusted, J.add(100, rate)), 100))
        end
      end
      return adjusted
    end
    return result
  end
  
  function F.tonicHealPercent(s, id)
    if id == nil then
      id = "tonic"
    end
    local weakened = J.method_some(J.Object_values(J.orElse(s.equipped, function()
      return {}
    end)), function(id)
      return J.get(J.get(F.gear(id), "combatPerk"), "kind") == "bloodTrade"
    end)
    return J.div(F.supply(id).healPercent, (function()
      if J.test(weakened) then
        return 2
      else
        return 1
      end
    end)())
  end
  
  function F.tonicHealing(s, id)
    if id == nil then
      id = "tonic"
    end
    return J.Math_max(1, J.Math_floor(J.div(J.mul(vitality.limit(s), F.tonicHealPercent(s, id)), 100)))
  end
  
  F.layoutGear = nil
  F.catalog = config.loot
  
  function F.gear(id)
    return (function()
      if J.test(F.layoutGear) then
        return J.method_get(F.layoutGear, id)
      else
        return J.method_find(F.catalog.gear, function(g)
          return g.id == id
        end)
      end
    end)()
  end
  
  function F.supply(id)
    return J.method_find(config.loot.supplies, function(item)
      return item.id == id
    end)
  end
  
  F.tonicStock = J.Object_freeze({
    tonic = "tonics",
    largeTonic = "largeTonics"
  })
  
  function F.isTonic(id)
    return J.Object_hasOwn(F.tonicStock, id)
  end
  
  function F.book(id)
    return (function()
      if J.test(id == "spellblade") then
        return F.catalog.spellblade
      else
        return J.method_find(config.recipes, function(r)
          return r.id == id
        end)
      end
    end)()
  end
  
  return F
end
