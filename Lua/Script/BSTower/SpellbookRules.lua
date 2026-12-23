local J = require("BSTower/WorldValues")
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
    
    function F.compareBookRecipes(a, b)
      local function rank(book)
        local seq = book.sequence
        
        if J.test(J.orElse(not J.test(J.get(seq, "length")), function()
          return not J.test(J.method_every(seq, function(element)
            return element == J.get(seq, 0)
          end))
        end)) then
          return J.mul(J.get(F.elements, "length"), 10)
        end
        return J.add(J.mul(J.method_indexOf(F.elements, J.get(seq, 0)), 10), J.get(seq, "length"))
      end
      
      return J.sub(rank(a), rank(b))
    end
    
    F.formatItemDescription = host.tidy
    F.spellFormatter = host.formatter
    F.describeSpell = host.description
    F.formatSpell = host.description
    
    function F.refundOrbLabel(r, config, text)
      local element = J.method_at(r.sequence, -J.num(1))
      return (function()
        if J.test(element) then
          return text("orbRefundLabel", {
            element = J.get(config.names.elements, element)
          })
        else
          return ""
        end
      end)()
    end
    
    function F.spellStatusLines(r, text)
      local lines = J.array({})
      if J.test(r.healPercent) then
        local _ = J.method_push(lines, text("spellRecover", {
          value = r.healPercent
        }))
      end
      if J.test(r.burnRate) then
        local _ = J.method_push(lines, text("spellBurn", {
          value = r.burnRate,
          n = r.burnTurns
        }))
      end
      if J.test(r.shredRate) then
        local _ = J.method_push(lines, text("spellShred", {
          value = r.shredRate,
          n = r.shredTurns
        }))
      end
      if J.test(r.paralyzeRate) then
        local _ = J.method_push(lines, text("spellParalyze", {
          value = r.paralyzeRate,
          n = r.paralyzeTurns
        }))
      end
      if J.test(r.stunChance) then
        local _ = J.method_push(lines, (function()
          if J.test(r.stunChance == 100) then
            return text("spellStun")
          else
            return text("spellStunChance", {
              value = r.stunChance
            })
          end
        end)())
      end
      if J.test(r.evadeTurns) then
        local _ = J.method_push(lines, text("spellAgility", {
          value = r.evadeBonus,
          n = r.evadeTurns
        }))
      end
      if J.test(r.recastRate) then
        local _ = J.method_push(lines, text("spellRecast", {
          value = r.recastRate
        }))
      end
      if J.test(r.regenRate) then
        local _ = J.method_push(lines, text("spellRegen", {
          value = r.regenRate,
          n = r.regenTurns
        }))
      end
      if J.test(r.cutOrbRate) then
        local _ = J.method_push(lines, text("spellCutOrbBonus", {
          value = r.cutOrbRate,
          n = r.cutOrbTurns
        }))
      end
      if J.test(r.orbRate) then
        local _ = J.method_push(lines, text("spellOrbPulse", {
          value = r.orbRate,
          n = r.orbTurns
        }))
      end
      return lines
    end
    
    function F.describeSpellCard(r, config)
      if J.test(J.orElse(r.reviewed, function()
        return r.id == "requiem"
      end)) then
        return F.describeSpell(r, config)
      end
      local record = J.get(J.get(config, "objectText"), J.add("book-", r.id))
      if J.test(J.andThen(record, function()
        return J.orElse(record.effectTemplates, function()
          return not J.test(J.method_includes(record.description, "{effects}"))
        end)
      end)) then
        return F.describeSpell(r, config)
      end
      
      local function text(key, values)
        return F.uiMessage(config, key, values)
      end
      
      local function card(key, values)
        return text(J.add("card", key), values)
      end
      
      if J.test(r.id == "banner") then
        return F.formatSpell(r, config, function()
          return card("Banner", (function()
            local result = {}
            J.copyInto(result, F.royalBanner)
            J.copyInto(result, J.get(J.get(config, "portSettings"), "royalBanner"))
            result.defense = J.coalesce(r.bannerDefense, function()
              return F.royalBanner.defense
            end)
            result.turns = J.coalesce(r.bannerTurns, function()
              return F.royalBanner.turns
            end)
            return result
          end)())
        end, text)
      end
      local parts = J.array({})
      local arrowHits = (function()
        if J.test(J.orElse(J.method_includes(F.soulArrowBooks, r.id), function()
          return r.id == "cinderRift"
        end)) then
          return J.get(F.spellContacts(r, r.sequence), "length")
        else
          return 0
        end
      end)()
      if J.test(arrowHits) then
        local _ = J.method_push(parts, F.spellHitText(r, arrowHits, text))
      end
      if J.test(r.id == "requiem") then
        local _ = J.method_push(parts, card("Requiem", F.requiem))
      elseif J.test(r.id == "flashCorona") then
        local _ = J.method_push(parts, text("coronaEffect", {
          value = r.auraValue,
          n = r.auraTurns
        }))
      elseif J.test(r.id == "cinderRift") then
        local _ = J.method_push(parts, card("Blast", (function()
          local result = {}
          J.copyInto(result, F.chaosBlast)
          J.copyInto(result, J.get(J.get(config, "portSettings"), "chaosBlast"))
          return result
        end)()))
      elseif J.test(r.id == "blackSlash") then
        local _ = J.method_push(parts, text("spellFourSlash"))
      elseif J.test(r.reductionTurns) then
        local _ = J.method_push(parts, text((function()
          if J.test(r.extendWall) then
            return "wallExtend"
          else
            return "wallReduction"
          end
        end)(), {
          value = r.wallBlockChance,
          n = r.reductionTurns
        }))
      elseif J.test(r.id == "soulShield") then
        local _ = J.method_push(parts, card("SoulShield", {
          value = J.Math_round(J.mul(J.sub(1, r.guard), 100))
        }))
      elseif J.test(r.id == "queenMask") then
        local _ = J.method_push(parts, card("Seal"))
      elseif J.test(r.id == "jackMask") then
        local _ = J.method_push(parts, card("Miss"))
      elseif J.test(r.id == "returnCloud") then
        do
          local _ = J.method_push(parts, J.add(card("Raven"), F.refundOrbLabel(r, config, text)))
        end
        if J.test(r.fragile) then
          local _ = J.method_push(parts, text("ravenFragile", {
            value = r.fragile
          }))
        end
      else
        local _ = J.test(r.echoTurns) and J.method_push(parts, card((function()
          if J.test(r.id == "bloodBloom") then
            return "DarkEcho"
          else
            return "Wheel"
          end
        end)(), {
          n = r.echoTurns
        }))
      end
      if J.test(r.chargeBonus) then
        local _ = J.method_push(parts, card("Charge", {
          value = r.chargeBonus
        }))
      end
      if J.test(J.andThen(r.fragile, function()
        return r.id ~= "returnCloud"
      end)) then
        local _ = J.method_push(parts, card("Fragile", {
          value = r.fragile
        }))
      end
      if J.test(r.drain) then
        local _ = J.method_push(parts, card("Drain", {
          value = J.Math_round(J.mul(r.drain, 100)),
          cap = data.catalog.rules.spellHealing.drainCap
        }))
      end
      if J.test(r.execute) then
        local _ = J.method_push(parts, text((function()
          if J.test(r.strictExecute) then
            return "spellStrictExecute"
          else
            return "cardExecute"
          end
        end)(), {
          value = J.Math_round(J.mul(r.execute, 100))
        }))
      end
      if J.test(r.hpPercent) then
        local _ = J.method_push(parts, card("Hp", {
          value = r.hpPercent
        }))
      end
      if J.test(r.purify) then
        local _ = J.method_push(parts, text("spellPurify"))
      end
      if J.test(r.nextStats) then
        local _ = J.method_push(parts, text("reviewNextStats", {
          value = r.nextStats
        }))
      end
      if J.test(J.andThen(J.andThen(r.guard ~= nil, function()
        return J.lt(r.guard, 1)
      end), function()
        return r.id ~= "soulShield"
      end)) then
        local _ = J.method_push(parts, (function()
          if J.test(r.guard == 0) then
            return text("spellGuardAll")
          else
            return card("Guard", {
              value = J.Math_round(J.mul(J.sub(1, r.guard), 100))
            })
          end
        end)())
      end
      if J.test(r.nextDamageReduction) then
        local _ = J.method_push(parts, card("NextGuard", {
          value = r.nextDamageReduction
        }))
      end
      if J.test(r.nextAttackBonus) then
        local _ = J.method_push(parts, card("NextHit", {
          value = r.nextAttackBonus
        }))
      end
      if J.test(r.guardBonus) then
        local _ = J.method_push(parts, text("spell_guardBonus", {
          value = r.guardBonus
        }))
      end
      if J.test(J.andThen(r.evadeBonus, function()
        return not J.test(r.evadeTurns)
      end)) then
        local _ = J.method_push(parts, text("spell_evadeBonus", {
          value = r.evadeBonus
        }))
      end
      if J.test(r.returnOrb) then
        local _ = J.method_push(parts, J.add(card("Refund"), F.refundOrbLabel(r, config, text)))
      end
      if J.test(r.heal) then
        local _ = J.method_push(parts, text("spellHeal", {
          heal = r.heal
        }))
      end
      if J.test(r.rescue) then
        local _ = J.method_push(parts, card("Rescue", {
          n = r.rescue
        }))
      end
      if J.test(J.orElse(arrowHits, function()
        return J.andThen(not J.test(J.get(parts, "length")), function()
          return not J.test(J.get(F.starterBooks, r.id))
        end)
      end)) then
        local strikes = J.orElse(arrowHits, function()
          return J.get(F.spellContacts(r, r.sequence), "length")
        end)
        if J.test(J.andThen(not J.test(arrowHits), function()
          return J.gt(strikes, 1)
        end)) then
          do
            local _ = J.method_push(parts, card("Hits", {n = strikes}))
          end
        end
      end
      if J.test(r.pierce) then
        local _ = J.method_push(parts, card("Pierce", {
          n = J.coalesce(r.pierceRate, function()
            return config.skills.magic.pierceMax
          end)
        }))
      end
      do
        local _ = J.method_push(parts, table.unpack(J.concat(F.spellStatusLines(r, text))))
      end
      if J.test(r.relay) then
        local _ = J.method_push(parts, F.describeRelay(r, config, text))
      end
      if J.test(not J.test(J.get(parts, "length"))) then
        local _ = J.method_push(parts, F.spellHitText(r, J.get(F.spellContacts(r, r.sequence), "length"), text))
      end
      do
        local _ = J.method_push(parts, F.spellRateText(r, config, text))
      end
      return F.formatSpell(r, config, function()
        return J.method_join(J.method_filter(parts, J.Boolean), "\227\128\130")
      end, text)
    end
    
    function F.spellHitText(r, strikes, text)
      return (function()
        if J.test(r.id == "blackSlash") then
          return text("spellFourSlash")
        else
          return text(J.orElse(J.get(data.catalog.rules.targetText, r.id), function()
            return "spellStrikes"
          end), {strikes = strikes})
        end
      end)()
    end
    
    function F.describeOrbAction(sequence, body, config, text)
      if text == nil then
        function text(key, values)
          return F.uiMessage(config, key, values)
        end
      end
      if J.test(not J.test(F.grantsOrbCut(sequence))) then
        return body
      end
      local starter = F.openingCut(config, sequence)
      return text("spellGiftCut", {
        cut = starter.name,
        body = body
      })
    end
    
    function F.describeRelay(r, config, text)
      local link = J.get(r, "relay")
      if J.test(not J.test(link)) then
        return ""
      end
      if not J.present(text) then
        text = F.spellFormatter(r, config)
      end
      if J.test(J.andThen(r.nextActionOnly, function()
        return link.effect == "power"
      end)) then
        return text((function()
          if J.test(r.id == "rime") then
            return "reviewNextAttackOrb"
          else
            return "reviewNextOrb"
          end
        end)(), {
          element = J.get(config.names.elements, link.element),
          value = link.value
        })
      end
      local bonus = text(J.add("relay_", link.effect), {
        value = link.value
      })
      return text("spellRelay", {
        element = J.get(config.names.elements, link.element),
        bonus = bonus
      })
    end
    
    function F.spellPercent(value)
      return J.add(J.Number(string.format("%.2f", J.mul(value, 100))), "%")
    end
    
    function F.spellRates(r, config)
      local single = not J.test(not J.test(J.get(F.starterBooks, r.id)))
      local opener = (function()
        if J.test(single) then
          return r
        else
          return (function()
            if J.test(F.grantsOrbCut(r.sequence, r)) then
              return F.openingCut(config, r.sequence)
            else
              return J.null
            end
          end)()
        end
      end)()
      local cut = (function()
        if J.test(opener) then
          return F.elementalCutRate(opener)
        else
          return 0
        end
      end)()
      local counts = F.orbCounts(r.sequence)
      local contacts = (function()
        if J.test(single) then
          return J.array({})
        else
          return F.spellContributions(r, r.sequence)
        end
      end)()
      local scale = J.div(J.mul(r.multiplier, F.spellScale(config)), config.skills.slash.power)
      local base = J.method_reduce(contacts, function(sum, e, i)
        return J.add(sum, J.mul(scale, F.spellContactWeight(r, {}, e, i)))
      end, 0)
      local body = J.method_reduce(contacts, function(sum, e, i)
        return J.add(sum, J.mul(scale, F.spellContactWeight(r, counts, e, i)))
      end, 0)
      return {
        cut = cut,
        base = base,
        body = body,
        total = J.add(cut, body)
      }
    end
    
    function F.spellRateText(r, config, text)
      local rates = F.spellRates(r, config)
      local cut = J.Math_round(J.mul(rates.cut, 10000))
      local body = J.Math_round(J.mul(rates.body, 10000))
      local total = F.spellPercent(J.div(J.add(cut, body), 10000))
      return (function()
        if J.test(body) then
          return text("spellParts", {
            cut = F.spellPercent(J.div(cut, 10000)),
            body = F.spellPercent(J.div(body, 10000)),
            total = total
          })
        else
          return text("spellTotal", {total = total})
        end
      end)()
    end
    
    function F.reviewedEffects(r, config, text)
      local lines = J.array({})
      if J.test(r.id == "banner") then
        return text("reviewBanner", (function()
          local result = {}
          J.copyInto(result, F.royalBanner)
          J.copyInto(result, J.get(J.get(config, "portSettings"), "royalBanner"))
          result.defense = J.coalesce(r.bannerDefense, function()
            return F.royalBanner.defense
          end)
          return result
        end)())
      end
      if J.test(r.id == "requiem") then
        local _ = J.method_push(lines, text("reviewSong", F.requiem))
      else
        local _ = J.method_push(lines, F.spellHitText(r, J.get(F.spellContacts(r, r.sequence), "length"), text))
      end
      local aura = {
        rime = "reviewFrost",
        iceLance = "reviewFrost",
        firebreak = "reviewFlame",
        soulShield = "reviewShield",
        iceRain = "reviewRain",
        cinder = "reviewCinder",
        thornCage = "reviewThorn",
        infernoCrown = "reviewTwin",
        bloodBloom = "reviewBlood"
      }
      if J.test(r.auraTurns) then
        local _ = J.method_push(lines, text(J.get(aura, r.id), {
          value = r.auraValue,
          n = r.auraTurns,
          guard = r.iceGuard
        }))
      end
      if J.test(r.rainOrb) then
        local _ = J.method_push(lines, text("reviewRainOrb"))
      end
      if J.test(r.chargeBonus) then
        local _ = J.method_push(lines, text("reviewCharge", {
          value = r.chargeBonus
        }))
      end
      if J.test(r.selfHighBonus) then
        local _ = J.method_push(lines, text("reviewHighHp", {
          value = r.selfHighBonus
        }))
      end
      if J.test(r.selfLowBonus) then
        local _ = J.method_push(lines, text("reviewLowHp", {
          value = r.selfLowBonus
        }))
      end
      if J.test(r.castAttack) then
        local _ = J.method_push(lines, text("reviewCast", {
          value = r.castAttack
        }))
      end
      if J.test(r.lifeRate) then
        local _ = J.method_push(lines, text((function()
          if J.test(r.lifeSelf) then
            return "reviewSelf"
          else
            return "reviewTarget"
          end
        end)(), {
          value = r.lifeRate,
          cap = r.lifeCap
        }))
      end
      if J.test(r.doubleRate) then
        local _ = J.method_push(lines, text("reviewMoon", {
          value = r.doubleRate
        }))
      end
      if J.test(r.execute) then
        local _ = J.method_push(lines, text("spellExecute", {
          value = J.Math_round(J.mul(100, r.execute))
        }))
      end
      if J.test(r.aboveBonus) then
        local _ = J.method_push(lines, text("reviewAbove", {
          value = r.aboveBonus
        }))
      end
      if J.test(r.nextSpell) then
        local _ = J.method_push(lines, text("reviewNext", {
          value = r.nextSpell
        }))
      end
      if J.test(r.id == "queenMask") then
        local _ = J.method_push(lines, text("spellQueenSeal"))
      end
      if J.test(r.returnOrb) then
        local _ = J.method_push(lines, text("reviewRefund", {
          element = J.get(config.names.elements, J.method_at(r.sequence, -J.num(1)))
        }))
      end
      if J.test(r.repeatLightning) then
        local _ = J.method_push(lines, text("reviewThunder", {
          name = r.name
        }))
      end
      if J.test(r.pierce) then
        local _ = J.method_push(lines, text("spellPierce", {
          limit = J.coalesce(r.pierceRate, function()
            return config.skills.magic.pierceMax
          end)
        }))
      end
      if J.test(r.groundRate) then
        local _ = J.method_push(lines, text((function()
          if J.test(r.id == "dragonAria") then
            return "reviewAsh"
          else
            return "reviewWild"
          end
        end)(), {
          value = r.groundRate,
          n = r.groundTurns
        }))
      end
      if J.test(r.relay) then
        local link = {
          fire = "reviewFire",
          light = "reviewLight",
          lightning = "reviewBolt"
        }
        do
          local _ = J.method_push(lines, (function()
            if J.test(J.andThen(J.andThen(not J.test(r.nextActionOnly), function()
              return r.relay.effect == "power"
            end), function()
              return J.get(link, r.relay.element)
            end)) then
              return text(J.get(link, r.relay.element), {
                value = r.relay.value
              })
            else
              return F.describeRelay(r, config, text)
            end
          end)())
        end
      end
      if J.test(r.spearTurns) then
        local _ = J.method_push(lines, text("reviewSpear", {
          n = r.spearTurns
        }))
      end
      if J.test(r.doubleTurns) then
        local _ = J.method_push(lines, text("reviewDouble", {
          n = r.doubleTurns
        }))
      end
      if J.test(r.doubleUses) then
        local _ = J.method_push(lines, text("reviewJack", {
          n = r.doubleUses
        }))
      end
      if J.test(r.choiceRate) then
        local _ = J.method_push(lines, text("reviewChoice", {
          a = r.choiceRate,
          b = J.sub(100, r.choiceRate)
        }))
      end
      if J.test(J.andThen(r.guardBonus, function()
        return not J.test(r.guardOrb)
      end)) then
        local _ = J.method_push(lines, text("spell_guardBonus", {
          value = r.guardBonus
        }))
      end
      if J.test(r.evadeBonus) then
        local _ = J.method_push(lines, text("spell_evadeBonus", {
          value = r.evadeBonus
        }))
      end
      if J.test(r.counterWard) then
        local _ = J.method_push(lines, text("reviewCounter", {
          value = r.counterWard
        }))
      end
      if J.test(r.normalImmune) then
        local _ = J.method_push(lines, text("reviewNormal"))
      end
      if J.test(r.counterImmune) then
        local _ = J.method_push(lines, text("reviewImmune"))
      end
      if J.test(r.guardOrb) then
        local _ = J.method_push(lines, (function()
          if J.test(r.guardBonus) then
            return text((function()
              if J.test(r.nextActionOnly) then
                return "reviewNextIce"
              else
                return "reviewIceGuard"
              end
            end)(), {
              value = r.guardBonus
            })
          else
            return text("reviewIce")
          end
        end)())
      end
      if J.test(r.reductionTurns) then
        local _ = J.method_push(lines, text("reviewWall", {
          value = r.wallBlockChance,
          n = r.reductionTurns
        }))
      end
      if J.test(r.immuneTurns) then
        local _ = J.method_push(lines, text("reviewWheel", {
          n = r.echoTurns,
          turns = r.immuneTurns
        }))
      end
      if J.test(r.fragile) then
        local _ = J.method_push(lines, text("spellFragile", {
          value = r.fragile
        }))
      end
      do
        local _ = J.method_push(lines, table.unpack(J.concat(F.spellStatusLines(r, text))))
      end
      if J.test(r.vulnerable) then
        local _ = J.method_push(lines, text("reviewVuln", {
          value = r.vulnerable,
          n = r.vulnerableTurns
        }))
      end
      do
        local _ = J.method_push(lines, F.spellRateText(r, config, text))
      end
      return F.formatItemDescription(J.method_join(lines, "\n"))
    end
    
    function F.describeEffects(r, config, text)
      if config == nil then
        config = J.coalesce(root.TowerConfig, function()
          return J.require("./tower-config.json")
        end)
      end
      if text == nil then
        text = F.spellFormatter(r, config)
      end
      if J.test(J.orElse(r.reviewed, function()
        return r.id == "requiem"
      end)) then
        return F.reviewedEffects(r, config, text)
      end
      local tactical = J.method_map(J.method_filter(J.array({"guardBonus", "evadeBonus"}), function(k)
        return J.andThen(J.get(r, k), function()
          return J.orElse(k ~= "evadeBonus", function()
            return not J.test(r.evadeTurns)
          end)
        end)
      end), function(k)
        return text(J.add("spell_", k), {
          value = J.get(r, k)
        })
      end)
      if J.test(r.relay) then
        local _ = J.method_push(tactical, F.describeRelay(r, config, text))
      end
      
      local function special(line)
        return F.formatItemDescription(J.method_join(J.concat(J.array({line}), tactical), "\n"))
      end
      
      if J.test(r.id == "banner") then
        return special(J.add(text("cardDefense", {
          defense = J.coalesce(r.bannerDefense, function()
            return F.royalBanner.defense
          end)
        }), text("bannerEffect", (function()
          local result = {}
          J.copyInto(result, F.royalBanner)
          J.copyInto(result, J.get(J.get(config, "portSettings"), "royalBanner"))
          result.turns = J.coalesce(r.bannerTurns, function()
            return F.royalBanner.turns
          end)
          return result
        end)())))
      end
      if J.test(r.id == "flashCorona") then
        return J.add(J.add(special(text("coronaEffect", {
          value = r.auraValue,
          n = r.auraTurns
        })), "\n"), F.spellRateText(r, config, text))
      end
      local contacts = F.spellContacts(r, r.sequence)
      local attack = F.spellHitText(r, J.get(contacts, "length"), text)
      local out = J.array({attack})
      if J.test(r.id == "cinderRift") then
        local _ = J.method_push(out, text("chaosBlastHealth", (function()
          local result = {}
          J.copyInto(result, F.chaosBlast)
          J.copyInto(result, J.get(J.get(config, "portSettings"), "chaosBlast"))
          return result
        end)()))
      end
      if J.test(J.andThen(r.id == "bloodBloom", function()
        return J.get(contacts, "length") == 2
      end)) then
        local _ = J.method_push(out, text("darkArtSplit", {
          orb = F.spellPercent(F.darkArtShare),
          thorns = F.spellPercent(J.sub(1, F.darkArtShare))
        }))
      end
      if J.test(r.echoTurns) then
        local _ = J.method_push(out, text((function()
          if J.test(r.id == "bloodBloom") then
            return "darkEchoEffect"
          else
            return "wheelEchoEffect"
          end
        end)(), {
          n = r.echoTurns
        }))
      end
      if J.test(r.purify) then
        local _ = J.method_push(out, text("spellPurify"))
      end
      if J.test(r.chargeBonus) then
        local _ = J.method_push(out, text("spellChargeBonus", {
          value = r.chargeBonus
        }))
      end
      if J.test(r.id == "queenMask") then
        local _ = J.method_push(out, text("spellQueenSeal"))
      end
      if J.test(r.id == "jackMask") then
        local _ = J.method_push(out, text("spellJackMiss"))
      end
      if J.test(r.hpPercent) then
        local _ = J.method_push(out, text("spellHealthPortion", {
          value = r.hpPercent,
          limit = config.skills.magic.hpBonusCap
        }))
      end
      if J.test(r.fragile) then
        local _ = J.method_push(out, text((function()
          if J.test(r.id == "returnCloud") then
            return "ravenFragile"
          else
            return "spellFragile"
          end
        end)(), {
          value = r.fragile
        }))
      end
      if J.test(r.returnOrb) then
        local _ = J.method_push(out, J.add(text("spellRefund"), F.refundOrbLabel(r, config, text)))
      else
        local _ = J.test(r.id == "returnCloud") and J.method_push(out, text("spellRavenSunder", {
          value = M.rules.ravenSunder
        }), J.add(text("spellRavenReclaim"), F.refundOrbLabel(r, config, text)))
      end
      if J.test(r.heal) then
        local _ = J.method_push(out, text("spellHeal", {
          heal = r.heal
        }))
      end
      if J.test(r.nextAttackBonus) then
        local _ = J.method_push(out, text("nextAttackBonus", {
          value = r.nextAttackBonus
        }))
      end
      if J.test(r.nextStats) then
        local _ = J.method_push(out, text("reviewNextStats", {
          value = r.nextStats
        }))
      end
      do
        local _ = J.method_push(out, table.unpack(J.concat(tactical)))
      end
      if J.test(r.nextDamageReduction) then
        local _ = J.method_push(out, text("nextDamageReduction", {
          value = r.nextDamageReduction
        }))
      end
      if J.test(r.pierce) then
        local _ = J.method_push(out, text("spellPierce", {
          limit = J.coalesce(r.pierceRate, function()
            return config.skills.magic.pierceMax
          end)
        }))
      end
      do
        local _ = J.method_push(out, table.unpack(J.concat(F.spellStatusLines(r, text))))
      end
      if J.test(r.reductionTurns) then
        local _ = J.method_push(out, text((function()
          if J.test(r.extendWall) then
            return "wallExtend"
          else
            return "wallReduction"
          end
        end)(), {
          value = r.wallBlockChance,
          n = r.reductionTurns
        }))
      elseif J.test(r.id == "soulShield") then
        local _ = J.method_push(out, text("spellSoulShield", {
          value = J.Number(string.format("%.8f", J.mul(100, J.sub(1, r.guard))))
        }))
      else
        local _ = J.test(r.guard ~= nil) and J.method_push(out, (function()
          if J.test(r.guard == 0) then
            return text("spellGuardAll")
          else
            return text("spellGuard", {
              value = J.Number(string.format("%.8f", J.mul(100, r.guard)))
            })
          end
        end)())
      end
      if J.test(r.rescue) then
        local _ = J.method_push(out, text("spellRescue", {
          rescue = r.rescue
        }))
      end
      if J.test(r.drain) then
        local _ = J.method_push(out, J.add(J.add(text("spellDrain", {
          value = J.Number(string.format("%.8f", J.mul(100, r.drain)))
        }), "\239\188\140"), text("spellDrainCap", {
          cap = data.catalog.rules.spellHealing.drainCap
        })))
      end
      if J.test(r.execute) then
        local _ = J.method_push(out, text((function()
          if J.test(r.strictExecute) then
            return "spellStrictExecute"
          else
            return "spellExecute"
          end
        end)(), {
          value = J.Number(string.format("%.8f", J.mul(100, r.execute)))
        }))
      end
      do
        local _ = J.method_push(out, F.spellRateText(r, config, text))
      end
      return F.formatItemDescription(J.method_join(out, "\n"))
    end
  end
  return M.rules.compareBookRecipes, M.rules.describeOrbAction, M.rules.describeEffects, M.rules.describeSpellCard
end
