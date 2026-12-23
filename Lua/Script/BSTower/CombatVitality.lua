local J = require("BSTower/CombatValues")
return function(config, rules)
  local F = {}
  
  function F.limit(s)
    local permanent = J.coalesce(s.maxHp, function()
      return J.Math_max(F.settings().initialHp, s.hp)
    end)
    local helm = J.method_find(config.loot.gear, function(g)
      return g.id == J.get(J.get(s, "equipped"), "head")
    end)
    local head = J.get(helm, "combatPerk")
    local cost = J.orElse(J.get(J.get((function()
      local obj = J.get(J.get(config, "loot"), "gear")
      if J.present(obj) then
        return J.method_find(obj, function(g)
          return g.id == J.get(J.get(s, "equipped"), "weapon")
        end)
      end
    end)(), "traits"), "hpCost"), function()
      return 0
    end)
    local life = (function()
      if J.test(J.get(head, "kind") == "haloLife") then
        return head.value
      else
        return J.orElse(J.get(J.get(helm, "traits"), "life"), function()
          return 0
        end)
      end
    end)()
    local boosted = (function()
      if J.test(life) then
        return J.Math_floor(J.div(J.mul(permanent, J.add(100, life)), 100))
      else
        return permanent
      end
    end)()
    local base = J.Math_max(1, J.Math_floor(J.div(J.mul(boosted, J.sub(100, cost)), 100)))
    if J.test(J.get(J.get(s, "equipped"), "ring") == "blackGoatRing") then
      local ring = J.method_find(config.loot.gear, function(g)
        return g.id == "blackGoatRing"
      end)
      return J.Math_floor(J.div(J.mul(base, J.add(100, J.coalesce(J.get(J.get(ring, "combatPerk"), "hpBonus"), function()
        return 0
      end))), 100))
    end
    local bear = (function()
      if J.test(J.get(J.get(s, "equipped"), "ring") == "polarBearRing") then
        return J.method_find(config.loot.gear, function(g)
          return g.id == "polarBearRing"
        end)
      else
        return J.null
      end
    end)()
    return (function()
      if J.test(bear) then
        return J.Math_max(1, J.Math_floor(J.div(J.mul(base, J.sub(100, J.coalesce(J.get(J.get(bear, "traits"), "hpCost"), function()
          return 50
        end))), 100)))
      else
        return base
      end
    end)()
  end
  
  function F.settings()
    return J.orElse(config.vitality, function()
      return rules.defaultVitality
    end)
  end
  
  return F
end
