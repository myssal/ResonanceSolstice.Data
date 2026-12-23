local Data = require("BSTower/Data")
local Map = require("BSTower/Map")
local Items = {}

function Items.add(list, k)
  for _, v in ipairs(list) do
    if v == k then
      return false
    end
  end
  list[#list + 1] = k
  return true
end

function Items.find(rows, id)
  for _, r in ipairs(rows or {}) do
    if r.id == id then
      return r
    end
  end
end

function Items.forgeCost(depth, weapon, level)
  return depth.forgeCost * (level + 1) * (weapon == "vorpalSword" and 2 or 1)
end

function Items.random(s, n)
  s.rng = (s.rng or s.seed) * 1664525 + 1013904223 & 4294967295
  return 1 + math.floor(s.rng / 4294967296 * n)
end

local function has(rows, id)
  for _, value in ipairs(rows or {}) do
    if value == id then
      return true
    end
  end
  return false
end

local function stream(s, p, channel)
  local seed = (s.seed ~ (s.floor + 1) * 73513 ~ (p + 1) * 2654435761 ~ channel * 1013904223) & 4294967295
  return function(n)
    seed = seed * 1664525 + 1013904223 & 4294967295
    return 1 + math.floor(seed / 4294967296 * n)
  end
end

local function draw(s, rows, allow, random, emptyWeight)
  local total = emptyWeight or 0
  for _, r in ipairs(rows or {}) do
    if allow(r) then
      total = total + r.weight
    end
  end
  if total == 0 then
    return
  end
  local n = random and random(total) or Items.random(s, total)
  for _, r in ipairs(rows) do
    if allow(r) then
      n = n - r.weight
      if n <= 0 then
        return r
      end
    end
  end
end

local stock = {
  tonic = "tonics",
  largeTonic = "largeTonics",
  starOrbBox = "starOrbBoxes",
  wine = "wines",
  goldenMead = "goldenMead",
  rabbitWatch = "watches",
  candy = "candies",
  outsiderSoul = "outsiderSouls",
  mysteryMeat = "mysteryMeats"
}

local function yellowGem(w, p)
  local s = w.state
  s.yellowSoulsCollected = (s.yellowSoulsCollected or 0) + 1
  s.critChance = math.min(100, (s.critChance or w.data.config.vitality.initialCrit) + Map.gemGain(w.data.config, s, "yellow", p))
end

local function supply(w, id, n, pickup, slot)
  local s = w.state
  local k = stock[id]
  if k then
    s[k] = (s[k] or 0) + n
    return
  end
  local entry = w.data.catalog.rules.pickupStock[id == "masterKey" and "keyBlue" or id]
  local row = pickup or entry and entry[3] or {}
  if id == "brassKey" or row.kind == "key" then
    local color = row.color or "gold"
    local units = id == "brassKey" and Items.find(w.data.config.loot.supplies, id).value or 1
    s.keys[color] = s.keys[color] + n * units
  elseif row.kind == "gem" and row.color == "yellow" then
    assert((s.yellowSoulsCollected or 0) < w.data.catalog.rules.yellowSoulLimit and s.critChance < 100)
    yellowGem(w, slot)
  elseif row.kind == "gem" then
    Map.applyGem(w.data.config, s, row.color, slot)
  elseif row.kind == "soulFragment" then
    s.maxHp = s.maxHp + w.data.config.vitality.fragment.gain
  elseif row.kind == "orbCase" then
    s.orbCapacity = s.orbCapacity + n
  elseif row.kind == "orb" then
    assert(#s.orbs < s.orbCapacity)
    s.lastOrb = row.element or id:match("^orb%-(.+)")
    s.orbs[#s.orbs + 1] = s.lastOrb
  else
    error("unknown supply " .. tostring(id))
  end
end

local function amount(s, p, e, id, row, default)
  if not row then
    return default or 0
  end
  local channel = 173
  for i = 1, #id do
    channel = channel * 31 + id:byte(i) & 4294967295
  end
  local roll = stream(s, e.ashTrial and 0 or p, channel + (e.rematch and s.bellWins or 0))
  return roll(100) <= row.chance and row.min + roll(row.max - row.min + 1) - 1 or 0
end

function Items.candy(w, source, p)
  local quota = w:floor().candyPlan
  if not quota or (quota[source] or 0) <= 0 then
    return
  end
  quota[source] = quota[source] - 1
  local pick = source == "lever" and stream(w.state, p, 832)
  require("BSTower/WorldFixtures").drop(w, p, {kind = "rabbitDrop", id = "candy"}, pick)
end

local function pendingGear(s, id)
  for _, f in ipairs(s.floors) do
    for _, t in ipairs(f.grid) do
      if t.kind == "gearDrop" and has(t.gear, id) then
        return true
      end
    end
    for _, row in ipairs(f.pendingFloorDrops or {}) do
      if row.item.kind == "gearDrop" and has(row.item.gear, id) then
        return true
      end
    end
  end
end

local function randomSpellAwards(w, site, m, awards)
  if not m.prizeSpells or not m.randomPrizeSpells then
    return
  end
  local s, cfg = w.state, w.data.config
  local prison = require("BSTower/WorldPrison")
  local pool = {}
  for _, spell in ipairs(cfg.recipes) do
    local weight = cfg.distribution.rewards.bookWeight[spell.id] or 0
    if 0 < weight and prison.worldRecipe(w.data, spell) and prison.bookDepth(w.data, spell) <= s.floor + 1 then
      pool[#pool + 1] = {
        id = spell.id,
        weight = weight
      }
    end
  end
  local random = stream(s, site, 129)
  
  local function available(r)
    return not has(awards, r.id)
  end
  
  for _ = 1, m.randomPrizeSpells do
    local row = draw(s, pool, function(r)
      return available(r) and not has(s.learned, r.id)
    end, random) or draw(s, pool, available, random)
    if row then
      Items.add(awards, row.id)
    end
  end
end

local function exchange(s, amount, items, name)
  s.gold = s.gold + amount
  if items and 0 < amount then
    items[#items + 1] = {
      kind = "currency",
      message = {
        key = "repeatBossPrize",
        params = {name = name, souls = amount}
      }
    }
  end
end

local function giveSpells(w, awards, items)
  local s, f, cfg = w.state, w:floor(), w.data.config
  for _, id in ipairs(awards) do
    if Items.add(s.learned, id) then
      f.booksFound = math.min(cfg.depth.floorBookLimit, (f.booksFound or 0) + 1)
    else
      local spell = Items.find(cfg.recipes, id)
      exchange(s, cfg.distribution.rewards.repeatPerRank * math.max(1, #spell.sequence), items, {key = id})
    end
  end
end

function Items.grantEmma(w)
  local s, f = w.state, w:floor()
  if s.floor ~= 1 or f.emmaFound then
    return false
  end
  f.emmaFound, s.pendingEmma = true, true
  Items.add(s.clues, "emmaDiary2")
  return true
end

function Items.enemyKey(cfg, floor, e)
  local monster = cfg.monsters[e.type]
  if monster.noLoot or e.ashSpirit or e.noKeyDrop or e.bellGuard and e.rematch then
    return
  end
  local color = not e.gateKey and (not e.guardian or not cfg.campaign[floor + 1].bossKey and not "blue") and (e.type ~= "knight" or not "blood") and (monster.bossMoves or e.ashTrial) and "blue"
  if color and color ~= Data.null and (not e.deferMasterKey or color ~= "blue") and (floor ~= 2 or color ~= "blood") then
    return color
  end
end

function Items.victory(w, e, p)
  local cfg, s = w.data.config, w.state
  local monster, r = cfg.monsters[e.type], cfg.distribution.rewards
  local ground = {}
  if e.type == "yellowSoul" and not e.soulClaimed and not s.dead then
    local f = w:floor()
    e.soulClaimed = true
    f.soulWins = (f.soulWins or 0) + 1
    if e.soulInPrison then
      s.prisonSoulWins = (s.prisonSoulWins or 0) + 1
    end
    local n = amount(s, p, e, "yellowGem", monster.yellowDrop or r.yellowDrop, 1)
    local gain = math.min(n, math.max(0, w.data.catalog.rules.yellowSoulLimit - (s.yellowSoulsCollected or 0)))
    for i = 0, gain - 1 do
      yellowGem(w, p + 64 * i)
    end
  end
  if monster.noLoot or e.ashSpirit then
    return ground
  end
  local items, learned = Data.decode("[]"), Data.decode("[]")
  local oldKeys, spellCount = {
    gold = s.keys.gold,
    blood = s.keys.blood,
    blue = s.keys.blue
  }, #s.learned
  Items.candy(w, "battle", p)
  
  local function drop(id)
    local item = Items.find(cfg.loot.gear, id)
    if item and not item.upgradeFrom and not has(s.gearBag, id) and not pendingGear(s, id) then
      Items.add(ground, id)
    end
  end
  
  local loot = monster.soulDrop or {
    chance = r.soulChance,
    min = e.gold or 0,
    max = e.gold or 0
  }
  s.gold = s.gold + amount(s, p, e, "souls", loot)
  local boss = e.guardian or monster.bossMoves or e.ashTrial
  local color = Items.enemyKey(cfg, s.floor, e)
  if e.returnKey then
    s.keys.blue = s.keys.blue + 1
    if color == "blue" then
      color = nil
    end
  end
  if color then
    s.keys[color] = s.keys[color] + amount(s, p, e, "gateKey", monster.keyDrop or r.keyDrop)
  end
  
  local function named(id)
    if has(monster.prizeGear, id) or has(monster.prizeSpells, id) then
      return true
    end
    return amount(s, p, e, "named-" .. id, {
      chance = (monster.namedDropChances or {})[id] or r.namedChance,
      min = 1,
      max = 1
    }) > 0
  end
  
  local fallbackGear, hasNewGear
  if e.type == "mimic" and (not e.drop or not e.drop.ambushCleared) then
    local id = e.mimicGear == "knightSword" and r.openingMimicGear or r.mimicGear
    if id and Items.find(cfg.loot.gear, id) and named(id) then
      drop(id)
    end
  elseif boss and monster.prizeGear then
    local function grantRank(id)
      local item = Items.find(cfg.loot.gear, id)
      
      if has(s.gearBag, id) or pendingGear(s, id) then
        exchange(s, r.repeatPerRank * math.max(1, item.qualityStars), items, {
          ref = "cfg.loot.gear." .. id .. ".name"
        })
      else
        drop(id)
      end
    end
    
    for _, id in ipairs(monster.prizeGear) do
      if (monster.randomPrizeGear or 0) == 0 then
        drop(id)
      else
        local fixed = Items.find(cfg.loot.gear, id)
        local best
        if has(s.gearBag, id) or pendingGear(s, id) then
          local pool = {}
          for _, row in ipairs(cfg.loot.chests.woodChest.equipmentPool) do
            pool[row.id] = true
          end
          for _, g in ipairs(cfg.loot.gear) do
            local same = g.slot == fixed.slot
            local cap = (g.strictDropFloor and s.floor or math.max(s.deepest or 0, s.floor)) + 1
            if pool[g.id] and not g.upgradeFrom and not g.boss and not g.shopOnly and not g.corpseOnly and cap >= g.floor and g.qualityStars <= fixed.qualityStars and not has(monster.prizeGear, g.id) and not has(s.gearBag, g.id) and not pendingGear(s, g.id) and (not best or g.qualityStars > best.qualityStars or g.qualityStars == best.qualityStars and (same and best.slot ~= fixed.slot or same == (best.slot == fixed.slot) and g.floor > best.floor)) then
              best = g
            end
          end
        end
        grantRank(best and best.id or id)
      end
    end
    if 0 < (monster.randomPrizeGear or 0) then
      local pool = {}
      local hasWeapon = false
      for _, id in ipairs(ground) do
        if Items.find(cfg.loot.gear, id).slot == "weapon" then
          hasWeapon = true
          break
        end
      end
      for _, r0 in ipairs(cfg.loot.chests.goldChest.equipmentPool) do
        local g = Items.find(cfg.loot.gear, r0.id)
        if 0 < r0.weight and g and g.floor <= s.floor + 1 and g.qualityStars >= 3 and not g.boss and not g.upgradeFrom and (not hasWeapon or g.slot ~= "weapon") and not g.shopOnly and not g.corpseOnly and not has(monster.prizeGear, r0.id) and not has(ground, r0.id) then
          pool[#pool + 1] = r0
        end
      end
      local pick = draw(s, pool, function(row)
        return not has(s.gearBag, row.id) and not pendingGear(s, row.id)
      end, stream(s, p, 131))
      pick = pick or draw(s, pool, function()
        return true
      end, stream(s, p, 131))
      if pick then
        grantRank(pick.id)
      end
    end
  elseif e.bellGuard and not cfg.guardLootVersion then
    local cycle, wins = r.bellCycle, s.bellWins or 0
    if (wins >= cycle - 1 or ((s.seed * 1664525 & 4294967295) % cycle + wins) % cycle == 0) and named("bellThorn") then
      drop("bellThorn")
    end
    s.bellWins = wins + 1
  elseif not e.ashTrial then
    for _, g in ipairs(cfg.loot.gear) do
      local prize = boss and g.boss == e.type and (g.id ~= "lastQuill" or e.prisonLord and s.floor >= 14)
      local enemyDrop = not e.bellGuard and g.enemyDrop == e.type and (g.floor == s.floor + 1 or g.dropFromFloor and g.floor <= s.floor + 1)
      if (prize or enemyDrop) and not g.upgradeFrom and not g.shopOnly then
        if prize then
          fallbackGear = fallbackGear or g
          if not has(s.gearBag, g.id) then
            hasNewGear = true
          end
        end
        if named(g.id) then
          drop(g.id)
        end
      end
    end
  end
  local awards = {}
  local books = require("BSTower/WorldStock").victoryBookPool(w, w:floor(), e)
  for _, book in ipairs(books) do
    if (monster.prizeSpells or monster.fixedBook == book.id or not has(s.learned, book.id)) and named(book.id) then
      Items.add(awards, book.id)
    end
  end
  if boss and #ground == 0 and #awards == 0 and books[1] and named(books[1].id) then
    awards[1] = books[1].id
  end
  if fallbackGear and not hasNewGear and not books[1] and #ground == 0 and named(fallbackGear.id) then
    exchange(s, r.repeatPerRank * math.max(1, fallbackGear.qualityStars), items, {
      ref = "cfg.loot.gear." .. fallbackGear.id .. ".name"
    })
  end
  if boss then
    randomSpellAwards(w, p, monster, awards)
  end
  giveSpells(w, awards, items)
  for _, row in ipairs(monster.extraDrops or {}) do
    local n = (row.minDepth or 1) <= s.floor + 1 and amount(s, p, e, row.id, row) or 0
    if 0 < n then
      if Items.find(cfg.loot.gear, row.id) then
        if boss or #ground == 0 then
          drop(row.id)
        end
      elseif Items.find(cfg.recipes, row.id) then
        Items.add(s.learned, row.id)
      elseif (row.id == "masterKey" or row.id == "brassKey" or stock[row.id] or w.data.catalog.rules.pickupStock[row.id]) and (not row.id:match("^orb%-") or #s.orbs < s.orbCapacity) then
        supply(w, row.id, n)
        if stock[row.id] then
          items[#items + 1] = {
            kind = "item",
            id = row.id,
            quantity = n,
            message = {
              key = "itemQuantity",
              params = {
                item = {
                  ref = "cfg.loot.supplies." .. row.id .. ".name"
                },
                count = n
              }
            }
          }
        end
      end
    end
  end
  for i = spellCount + 1, #s.learned do
    learned[#learned + 1] = s.learned[i]
  end
  for _, color in ipairs({
    "gold",
    "blood",
    "blue"
  }) do
    local n = s.keys[color] - oldKeys[color]
    if 0 < n then
      local key = ({
        gold = "keyGold",
        blood = "keyBlood",
        blue = "keyBlue"
      })[color]
      items[#items + 1] = {
        kind = "key",
        color = color,
        quantity = n,
        message = {
          key = "itemQuantity",
          params = {
            item = {key = key},
            count = n
          }
        }
      }
    end
  end
  return ground, {items = items, learned = learned}
end

function Items.trialReward(w, site)
  local s, cfg, f = w.state, w.data.config, w:floor()
  local e = f.grid[site + 1]
  if not (e and e.type == "ashMabel" and e.ashTrial) or e.lootClaimed then
    return
  end
  e.lootClaimed = true
  s.ashPrizes = s.ashPrizes or Data.decode("[]")
  if not Items.add(s.ashPrizes, e.type) then
    return
  end
  local m = cfg.monsters[e.type]
  s.gold = s.gold + amount(s, site, e, "souls", m.soulDrop or {
    chance = 100,
    min = e.gold,
    max = e.gold
  })
  local awards = {}
  for _, id in ipairs(m.prizeSpells or {}) do
    Items.add(awards, id)
  end
  randomSpellAwards(w, site, m, awards)
  giveSpells(w, awards)
end

function Items.inheritSouls(s, cfg, history)
  local item = Items.find(cfg.loot.supplies, "outsiderSoul")
  local ledger = Data.decode("{}")
  for id, g in pairs(history or {}) do
    ledger[id] = g
  end
  local atk, def, life = 0, 0, 0
  for id, g in pairs(s.outsiderGifts or {}) do
    ledger[id] = g
    atk, def, life = atk + g.atk, def + g.def, life + g.maxHp
  end
  local keys = {}
  for id in pairs(ledger) do
    keys[#keys + 1] = id
  end
  table.sort(keys)
  local n = 0
  for _, id in ipairs(keys) do
    local g = ledger[id]
    local add = math.min(4 - n, g.count)
    ledger[id] = {
      journey = g.journey,
      count = g.count,
      used = add,
      atk = add * item.atkGain,
      def = add * item.defGain,
      maxHp = add * item.hpGain
    }
    n = n + add
  end
  s.atk, s.def = s.atk - atk + n * item.atkGain, s.def - def + n * item.defGain
  local delta = n * item.hpGain - life
  s.maxHp = s.maxHp + delta
  if delta ~= 0 and not s.dead and 0 < s.hp then
    local limit = require("BSTower/CombatVitality")(cfg).limit(s)
    if 0 < delta then
      s.hp = s.hp + math.max(0, math.min(delta, limit - s.hp))
    else
      s.hp = math.min(s.hp, limit)
    end
  end
  s.outsiderGifts, s.outsiderSouls = ledger, n
end

function Items.trialGift(w)
  local s, cfg = w.state, w.data.config
  if not (s.floor == (w.data.catalog.rules.trialFloor or #cfg.campaign - 2) and s.rushCleared) or s.dead or s.activeBattle or s.mabelGiftOffered or s.mabelVictory ~= "concession" and s.mabelVictory ~= "defeat" then
    return
  end
  local tier = s.difficulty or cfg.difficulties[1].id
  local rows = {}
  s.mabelGiftOffered, s.mabelGift = true, "received"
  if tier == cfg.difficulties[1].id and Items.add(s.gearBag, "nightSkyHelm") then
    s.mabelGift = "mystery"
    rows[1] = {
      kind = "gear",
      id = "nightSkyHelm"
    }
  end
  Items.inheritSouls(s, cfg)
  if s.outsiderSouls >= 4 then
    return rows
  end
  s.outsiderJourney = tostring(s.outsiderJourney or s.accountRun or (s.observer or {}).run or (s.localObserver or {}).run or s.seed)
  for key in pairs(s.outsiderGifts) do
    local source = key:gsub("#%d+$", "")
    if source == tier or source == tier .. "-defeat" then
      return rows
    end
  end
  local count = Items.find(cfg.loot.supplies, "outsiderSoul").defeatCount
  s.outsiderGifts[tier .. "-defeat"] = {
    journey = s.outsiderJourney,
    count = count,
    used = 0,
    atk = 0,
    def = 0,
    maxHp = 0
  }
  Items.inheritSouls(s, cfg)
  if Items.find(cfg.loot.supplies, "outsiderSoul").healMode == "full" then
    s.hp = w:maxHp()
  end
  rows[#rows + 1] = {
    kind = "supply",
    id = "outsiderSoul",
    count = count
  }
  return rows
end

function Items.searchCourt(w, p)
  local f, s, cfg = w:floor(), w.state, w.data.config
  local prop = f.grid[p + 1]
  if not (not s.dead and not s.activeBattle and w:isCourtProp(prop)) or prop.searched or math.abs(s.pos % 8 - p % 8) + math.abs(s.pos // 8 - p // 8) ~= 1 then
    return
  end
  local seat = require("BSTower/WorldFixtures").courtSeat(w, p)
  if not seat then
    return
  end
  if prop.decoration == "courtMourner" then
    f.grid[seat + 1].visit = p == 25 and {
      kind = "empty",
      decoration = "memoryBear",
      fragment = "mabelMemory26",
      inspectOnly = true
    } or {kind = "bearDrop", id = "largeTonic"}
  else
    local bowls = {}
    for i, t in ipairs(f.grid) do
      if t.decoration == "courtBrazier" then
        bowls[#bowls + 1] = i - 1
      end
    end
    local pick = stream(s, 0, 115)
    pick(1)
    local role
    for _, v in ipairs({
      "book",
      "gearDrop",
      "red",
      "blue"
    }) do
      if #bowls == 0 then
        return
      end
      if table.remove(bowls, pick(#bowls)) == p then
        role = v
        break
      end
    end
    if not role then
      return
    end
    local random = stream(s, p, 116)
    random(1)
    local reward = {courtOrigin = p}
    
    local function any()
      return true
    end
    
    if role == "book" then
      local pool, first = {}
      local prison = require("BSTower/WorldPrison")
      for _, spell in ipairs(cfg.recipes) do
        if prison.worldRecipe(w.data, spell) then
          first = first or spell.id
          local weight = cfg.distribution.rewards.bookWeight[spell.id] or 0
          if 0 < weight and prison.bookDepth(w.data, spell) <= s.floor + 1 and not has(s.learned, spell.id) then
            pool[#pool + 1] = {
              id = spell.id,
              weight = weight
            }
          end
        end
      end
      local book = draw(s, pool, any, random)
      reward.kind, reward.book, reward.choices = "book", book and book.id or first, Data.decode("[]")
      if book then
        reward.choices[1] = book.id
      end
    elseif role == "gearDrop" then
      local pool = {}
      for _, row in ipairs(cfg.loot.chests.goldChest.equipmentPool) do
        local g = Items.find(cfg.loot.gear, row.id)
        if g and not g.upgradeFrom and g.floor <= s.floor + 1 and 0 < row.weight then
          pool[#pool + 1] = row
        end
      end
      local item = draw(s, pool, function(row)
        return not has(s.gearBag, row.id) and not pendingGear(s, row.id)
      end, random) or draw(s, pool, any, random)
      if not item then
        return
      end
      reward.kind, reward.gear = "gearDrop", Data.decode("[]")
      reward.gear[1] = item.id
    else
      reward.kind, reward.color = "gem", role
    end
    f.grid[seat + 1] = reward
  end
  prop.searched = true
  return seat
end

local function allowsBook(w, index)
  local random = stream(w.state, 0, 78)
  random(1)
  return random(100) <= (w.data.config.depth.randomBookFloorPercent or 100) and 0 < #require("BSTower/WorldStock").randomBookPool(w, w:floor(), index)
end

local function equip(w, id, slot)
  local item = Items.find(w.data.config.loot.gear, id)
  local s = w.state
  if id == "" then
    local current = Items.find(w.data.config.loot.gear, s.equipped[slot])
    assert(current and current.slot == slot, "invalid unequip")
  else
    assert(item and (not slot or item.slot == slot) and has(s.gearBag, id), "invalid equipment")
    slot = item.slot
  end
  s.equipped[slot] = item and item.id or Data.null
  s.hp = math.min(s.hp, w:maxHp())
end

local function revealMimic(w, t, p)
  local f, s, cfg = w:floor(), w.state, w.data.config
  local dx, dy = s.pos % 8 - p % 8, s.pos // 8 - p // 8
  if s.dead or s.activeBattle or math.abs(dx) + math.abs(dy) > 1 then
    return
  end
  local enemy = t
  if t.kind == "enemy" then
    if t.revealed or t.drop or t.maxHp or t.firstSpent then
      return
    end
  else
    local cost = cfg.loot.chests[t.kind]
    if not cost or not t.mimicAmbush and (t.kind ~= "goldChest" or t.mimicGear ~= "knightSword") then
      return
    end
    if cost.keyCount > 0 and not t.ambushCleared then
      if (s.keys[cost.key] or 0) < cost.keyCount then
        return
      end
      s.keys[cost.key] = s.keys[cost.key] - cost.keyCount
    end
    enemy = require("BSTower/WorldGeneration").enemy(cfg, t.mimicAmbush and s.floor or 1, "mimic")
    enemy.observerSource = t.observerSource
    if t.mimicAmbush then
      local reward = t.ambushDrop or t
      reward.mimicAmbush, reward.ambushDrop, reward.ambushCleared = nil, nil, true
      enemy.drop, enemy.gold = reward, 0
    else
      enemy.mimicGear, enemy.gold = t.mimicGear, cfg.distribution.encounters.openingMimicSouls
    end
    f.grid[p + 1] = enemy
  end
  enemy.revealed = true
  if s.pos == p then
    local options = require("BSTower/WorldLesson").neighbors(p)
    local facing = s.facing or {0, 0}
    local back = p - facing[1] - 8 * facing[2]
    if has(options, back) then
      table.insert(options, 1, back)
    end
    for _, n in ipairs(options) do
      local tile = f.grid[n + 1]
      if w:canTransit(tile, n) or (tile.kind == "up" or tile.kind == "down") and not w:roomBlocked(n) then
        s.pos, s.facing = n, {
          p % 8 - n % 8,
          p // 8 - n // 8
        }
        break
      end
    end
  end
  s.activeBattle = {
    floor = s.floor,
    p = p
  }
end

local function chest(w, t, p)
  local s, cfg = w.state, w.data.config
  local f = w:floor()
  if t.type == "mimic" or t.mimicGear or t.mimicAmbush then
    return revealMimic(w, t, p)
  end
  local r = assert(cfg.loot.chests[t.kind])
  if r.keyCount > 0 and not t.ambushCleared then
    assert(s.keys[r.key] >= r.keyCount)
    s.keys[r.key] = s.keys[r.key] - r.keyCount
  end
  local source = tonumber(t.observerSource) or p
  local rates = cfg.distribution.rewards
  local random = stream(s, source, ({
    woodChest = 1,
    goldChest = 2,
    sealedChest = 3
  })[t.kind])
  
  local function chance(rate, index)
    return rate >= stream(s, source, index)(100)
  end
  
  local prison = require("BSTower/WorldPrison")
  local depth = prison.rewardFloor(w.data, f, p, t) + 1
  local receipt = {
    kind = "chestReward",
    chest = t.kind,
    items = Data.decode("[]"),
    souls = r.soulsMin + random(r.soulsMax - r.soulsMin + 1) - 1 + (depth - 1) * r.soulsPerDepth
  }
  if not chance(rates.chestSouls[t.kind], 81) then
    receipt.souls = 0
  end
  local sealed = t.kind == "sealedChest"
  local early = depth <= cfg.loot.chests.sealedChest.earlyGearEnd
  
  local function selectPrize(spell)
    local pool = sealed and early and cfg.loot.chests.goldChest or r
    local cap = depth + (spell and 0 or pool.equipmentDepthBonus)
    local list = spell and r.spellPool or pool.equipmentPool
    local owned = spell and s.learned or s.gearBag
    local eligible, recent = {}, {}
    if spell and not allowsBook(w, depth - 1) then
      return
    end
    for _, row in ipairs(list or {}) do
      local item = Items.find(spell and cfg.recipes or cfg.loot.gear, row.id)
      if item and 0 < row.weight and (not sealed or not has(owned, row.id)) then
        local level = spell and prison.bookDepth(w.data, item) or item.floor
        local valid = spell and 8 <= level and prison.worldRecipe(w.data, item) or not spell and not item.upgradeFrom and not item.shopOnly and not item.corpseOnly and not item.boss and (not early or item.qualityStars <= 2) and (not sealed or early or 8 <= level)
        if valid and cap >= level and (not (not spell and item.strictDropFloor) or level <= depth) then
          eligible[#eligible + 1] = row
          if level >= cap - r.equipmentDepthWindow then
            recent[#recent + 1] = row
          end
        end
      end
    end
    if sealed and early and not spell then
      local starred = {}
      for _, row in ipairs(eligible) do
        if Items.find(cfg.loot.gear, row.id).qualityStars == 2 then
          starred[#starred + 1] = row
        end
      end
      if 0 < #starred then
        eligible, recent = starred, {}
        for _, row in ipairs(eligible) do
          if Items.find(cfg.loot.gear, row.id).floor >= cap - r.equipmentDepthWindow then
            recent[#recent + 1] = row
          end
        end
      end
    end
    if 0 < #recent and (#recent ~= 1 or recent[1].id ~= "recklessRing") then
      eligible = recent
    end
    local new = draw(s, eligible, function(row)
      return not has(owned, row.id)
    end, random)
    local row = new or draw(s, eligible, function()
      return true
    end, random)
    if row and spell then
      Items.add(s.learned, row.id)
      f.booksFound = (f.booksFound or 0) + 1
      receipt.spell = row.id
    elseif row and Items.add(s.gearBag, row.id) then
      receipt.equipment = row.id
    elseif row then
      receipt.duplicate = row.id
      receipt.souls = receipt.souls + r.duplicateSouls
    end
    return row
  end
  
  if sealed then
    if chance(rates.sealedBonusChance, 82) then
      local roll = random(10000) - 1
      local preferSpell = roll >= 100 * r.equipmentChance
      local boundary = 0
      for _, id in ipairs(Data.objectKeys(r.rareEquipmentRates or {})) do
        boundary = boundary + r.equipmentChance * r.rareEquipmentRates[id]
        if roll < boundary then
          local item = Items.find(cfg.loot.gear, id)
          if item and depth >= item.floor and (not early or item.qualityStars <= 2) and not item.upgradeFrom and Items.add(s.gearBag, id) then
            receipt.equipment = id
          end
          break
        end
      end
      if not receipt.equipment and not selectPrize(preferSpell) and not selectPrize(not preferSpell) then
        receipt.souls = receipt.souls + r.duplicateSouls
      end
    end
  else
    local special = t.prisonLoot and t.reward == "lastQuill" and Items.find(cfg.loot.gear, rates.prisonChestGear)
    if special and not special.boss and not special.shopOnly and not special.corpseOnly and not special.upgradeFrom then
      if chance(rates.prisonChestChance, 83) then
        if Items.add(s.gearBag, rates.prisonChestGear) then
          receipt.equipment = rates.prisonChestGear
        else
          receipt.souls = receipt.souls + r.duplicateSouls
        end
      end
    elseif random(100) <= r.equipmentChance and not selectPrize(false) then
      receipt.souls = receipt.souls + r.duplicateSouls
    end
    if random(100) <= r.itemChance then
      local item = draw(s, r.itemPool, function(row)
        local v = Items.find(cfg.loot.supplies, row.id)
        return v and (v.chestMinDepth or 1) <= depth
      end, random, r.emptyItemWeight)
      if item then
        local n = item.min + random(item.max - item.min + 1) - 1
        if item.id == "brassKey" and s.chestBrassRemaining ~= nil then
          local units = Items.find(cfg.loot.supplies, item.id).value
          n = math.min(n, math.floor(s.chestBrassRemaining / units))
          s.chestBrassRemaining = s.chestBrassRemaining - n * units
        end
        if 0 < n then
          supply(w, item.id, n)
          receipt.items[1] = {
            id = item.id,
            quantity = n
          }
        end
      end
    end
  end
  s.gold = s.gold + receipt.souls
  Items.grantEmma(w)
  s.pendingChestReward = {receipt = receipt, p = p}
  local key = sealed and t.rabbitKey and s.floor == 20 and not s.rabbitKey and not f.rabbitKeyTaken and not s.floors[11].watchTaken and not s.floors[11].rabbitChestOpened
  f.grid[p + 1] = key and {kind = "rabbitDrop", id = "rabbitKey"} or t.visit or {kind = "empty"}
  Items.candy(w, "chest", p)
end

local function canUseFixture(s, p)
  return p and math.abs(s.pos % 8 - p % 8) + math.abs(s.pos // 8 - p // 8) == 1 and not s.dead and not s.inOwlPrison and (not s.activeBattle or s.activeBattle == Data.null) and (not s.ending or s.ending == Data.null) and (not s.pendingChestReward or s.pendingChestReward == Data.null)
end

local function cellRoll(seed, p)
  local n = (seed ~ (p + 1) * 2654435761) & 4294967295
  n = (n ~ n >> 16) * 2146121005 & 4294967295
  n = (n ~ n >> 15) * 2221713035 & 4294967295
  return n ~ n >> 16
end

local function cellarSouls(seed, p)
  return math.max(0, cellRoll(seed, p) % 5 - 1)
end

function Items.assignSpringTiers(s)
  for _, f in ipairs(s.floors) do
    for i, t in ipairs(f.grid) do
      if t.kind == "spring" and t.springTier ~= 1 and t.springTier ~= 2 then
        t.springTier = 1 + cellRoll(s.seed ~ 1397772871, f.index * 64 + i - 1) % 2
      end
    end
  end
end

function Items.mabelHealTerms(w)
  local d, n = w.data.config.depth, w.state.mabelHealsUsed or 0
  assert(type(n) == "number" and n % 1 == 0 and 0 <= n and n <= 999)
  return (d.mabelHealCost or 40) + n * (d.mabelHealStep or 10), math.max(0, (d.mabelHealLimit or 5) - n)
end

function Items.springTerms(w, t)
  local d, large = w.data.config.depth, t.springTier == 2
  local cost = large and d.springLargeCost or d.springCost
  local percent = large and d.springLargeHealPercent or d.springHealPercent
  local max = w:maxHp()
  return cost, percent, math.max(0, math.min(max - w.state.hp, math.max(1, math.floor(max * percent / 100))))
end

local function finalClot(w, p, role)
  local s, cfg = w.state, w.data.config
  local settings = cfg.distribution.rewards.finalClots
  local random = stream(s, p, 90)
  local receipt = {
    kind = "chestReward",
    chest = "sanctumClot",
    items = Data.decode("[]"),
    souls = settings.soulsMin + random(1 + settings.soulsMax - settings.soulsMin) - 1
  }
  if role == "potion" then
    supply(w, settings.potion, 1)
    receipt.items[1] = {
      id = settings.potion,
      quantity = 1
    }
  else
    local allowed, rows, fallback = {}, {}, {}
    for _, row in ipairs(cfg.loot.chests.woodChest.equipmentPool) do
      allowed[row.id] = true
    end
    for index, g in ipairs(cfg.loot.gear) do
      if allowed[g.id] and not g.upgradeFrom and g.floor <= #cfg.campaign then
        local weight = settings.gearWeights[g.id] or 0
        if 0 < weight then
          rows[#rows + 1] = {
            id = g.id,
            weight = weight
          }
        end
        fallback[#fallback + 1] = {
          id = g.id,
          weight = 1,
          floor = g.floor,
          index = index
        }
      end
    end
    if #rows == 0 then
      table.sort(fallback, function(a, b)
        if a.floor == b.floor then
          return a.index < b.index
        end
        return a.floor > b.floor
      end)
      for i = 1, math.min(7, #fallback) do
        rows[i] = fallback[i]
      end
    end
    local row = draw(s, rows, function(item)
      return not has(s.gearBag, item.id)
    end, random) or draw(s, rows, function()
      return true
    end, random)
    if row then
      receipt.equipment = row.id
      Items.add(s.gearBag, row.id)
    end
  end
  w:floor().grid[p + 1] = {kind = "empty"}
  s.gold = s.gold + receipt.souls
  s.pendingChestReward = {receipt = receipt, p = p}
end

local function fixture(w, p, drink)
  local s, f, t = w.state, w:floor(), w:tile(p)
  if not t or not canUseFixture(s, p) then
    return
  end
  if drink then
    if not f.cellar or t.kind ~= "wall" or t.cellarProp ~= 14 or t.drained or t.visit then
      return
    end
    local gain = w.data.config.wineCellar.beerGain or 1
    t.drained = true
    s.hp, s.atk, s.def = w:maxHp(), s.atk + gain, s.def + gain
    return
  end
  if t.kind == "ironMaiden" then
    if f.terminalRoom ~= "blood" or w:maidenAwaitsRescue() then
      return
    end
    w:faceContact(p)
    local give = w.data.config.earlyLootVersion and s.floor == #s.floors - 1 and not s.starRainInherited and not has(s.learned, "starRain")
    f.grid[p + 1] = give and {
      kind = "book",
      book = "starRain",
      maidenBook = true,
      landing = true
    } or {kind = "empty", landing = true}
  elseif t.kind == "sanctumClot" then
    local prop = t.cellarProp
    if prop then
      if not f.cellar or prop ~= 12 and prop ~= 13 and prop ~= 20 then
        return
      end
      w:faceContact(p)
      f.brokenProps = f.brokenProps or Data.decode("[]")
      if Items.add(f.brokenProps, p) then
        s.gold = s.gold + cellarSouls(s.seed, p)
      end
      f.grid[p + 1] = {kind = "empty"}
    elseif s.floor == #s.floors - 1 and f.terminalRoom == "blood" then
      w:faceContact(p)
      local lower = p == 49 or p == 41 or p == 50 or p == 42 or p == 33
      finalClot(w, p, t.clotReward or lower and "potion" or "gear")
    elseif t.barrel or not f.cellar then
      w:faceContact(p)
      chest(w, {
        kind = "woodChest",
        observerSource = t.observerSource
      }, p)
    end
  end
end

local function purchase(w, a, vendor)
  local s = w.state
  local shelf = require("UIBSTower/Shelf")
  for _, kind in ipairs({
    "magic",
    "gear",
    "supply"
  }) do
    local row = Items.find(shelf.rows(w.data, s, vendor, kind), a.id)
    if row and not row.known and not row.locked and not row.owned and not row.reason and row.remaining ~= 0 then
      local money = row.candy and "candies" or "gold"
      assert(s[money] >= row.price)
      if row.randomLesson then
        local random = stream({
          seed = s.seed,
          floor = 0
        }, row.count, 173)
        random(1)
        local spell = row.options[random(row.remaining)]
        assert(Items.find(w.data.config.recipes, spell) and Items.add(s.learned, spell))
        s.shopPurchases = s.shopPurchases or {}
        local ledger = s.shopPurchases.merchant or {}
        ledger.randomLesson = row.count + 1
        s.shopPurchases.merchant = ledger
      elseif kind == "magic" then
        assert(Items.add(s.learned, a.id))
      elseif kind == "gear" then
        assert(Items.add(s.gearBag, a.id))
      else
        supply(w, a.id, 1, row.item.pickup, row.gemSlot)
        if row.keyCountAfter then
          s.shopKeyCounts = s.shopKeyCounts or {}
          s.shopKeyCounts[vendor] = row.keyCountAfter
        end
        if vendor == "mabelRest" and (a.id == "masterKey" or row.pickupKind == "orb") then
          local key = a.id == "masterKey" and "masterKey" or "orbs"
          s.mabelPurchases = s.mabelPurchases or {}
          s.mabelPurchases[key] = (s.mabelPurchases[key] or 0) + 1
        end
        if vendor ~= "mabelRest" or a.id ~= "masterKey" then
          s.shopPurchases = s.shopPurchases or {}
          local bought = s.shopPurchases[vendor] or {}
          bought[a.id] = (bought[a.id] or 0) + 1
          s.shopPurchases[vendor] = bought
        end
      end
      s[money] = s[money] - row.price
      return
    end
  end
  error("invalid shop item")
end

local function corpseClue(t)
  if t.lootOnly then
    return
  end
  if t.kind == "karlLetter" then
    return t.fragment or "sabinaLetter11"
  end
  return t.diaryFragment
end

local function starterGear(w, t)
  if not w or w.state.floor ~= 0 or t.kind ~= "fallenHero" or t.bloodKey or t.corpseSpell == "soulArrow" or t.starterSwordClaimed or t.starterSwordConfirmed or w.state.starterSwordConfirmed then
    return
  end
  local s, cfg = w.state, w.data.config
  local r = cfg.distribution.rewards.corpse
  local gear = Items.find(cfg.loot.gear, r.starterGear)
  if not (not (0 >= r.starterChance) and gear and not gear.upgradeFrom and not gear.shopOnly and (gear.corpseOnly or Items.find(cfg.loot.chests.woodChest.equipmentPool, gear.id))) or has(s.gearBag, gear.id) then
    return
  end
  for _, g in ipairs(cfg.loot.gear) do
    if g.upgradeFrom == gear.id and has(s.gearBag, g.id) then
      return
    end
  end
  return gear
end

function Items.corpseSpent(t, w)
  if t.kind ~= "fallenHero" and t.kind ~= "karlLetter" then
    return false
  end
  local clue = corpseClue(t)
  if clue and t.searchedClue ~= clue then
    return false
  end
  if t.searched and starterGear(w, t) then
    return false
  end
  return t.searched or t.kind == "karlLetter" and clue ~= nil
end

local function readCorpse(w, t)
  local clue = corpseClue(t)
  if not clue or t.searchedClue == clue or not w.data.config.clues[clue] then
    return
  end
  t.searchedClue = clue
  Items.add(w.state.clues, clue)
  w.state.pendingCorpseClue = clue
end

local function corpseBonus(w, p, t)
  local s, cfg = w.state, w.data.config
  local r = cfg.distribution.rewards.corpse
  local fixed = t.corpseSpell == "soulArrow" and t.corpseSpell
  if not fixed and t.kind == "karlLetter" then
    for _, b in ipairs(cfg.recipes) do
      if b.karlOnly and s.floor >= b.floor and (not b.karlThroughDepth or s.floor + 1 <= b.karlThroughDepth) and not has(s.learned, b.id) then
        fixed = b.id
        break
      end
    end
  end
  if fixed then
    if Items.add(s.learned, fixed) then
      return {kind = "book", id = fixed}
    end
    return
  end
  local rows = {}
  
  local function add(kind, pool)
    local weight = r.kinds[kind]
    if weight and 0 < weight and 0 < #pool then
      rows[#rows + 1] = {
        kind = kind,
        weight = weight,
        pool = pool
      }
    end
  end
  
  if s.floor > 0 then
    local gear, books = {}, {}
    
    local function offer(g)
      if g and not g.upgradeFrom and not g.boss and g.id ~= "brokenSword" and g.id ~= "knightSword" and g.floor <= s.floor + 1 and not has(s.gearBag, g.id) and 0 < (r.gear[g.id] or 0) then
        gear[#gear + 1] = {
          id = g.id,
          weight = r.gear[g.id]
        }
      end
    end
    
    local allowed = {}
    for _, row in ipairs(cfg.loot.chests.woodChest.equipmentPool) do
      allowed[row.id] = true
    end
    for _, g in ipairs(cfg.loot.gear) do
      if allowed[g.id] then
        offer(g)
      end
    end
    if t.kind == "fallenHero" then
      for _, g in ipairs(cfg.loot.gear) do
        if g.corpseOnly and g.id ~= r.starterGear and not g.shopOnly then
          offer(g)
        end
      end
    end
    add("gear", gear)
    local random = stream(s, 0, 78)
    random(1)
    if random(100) <= (cfg.depth.randomBookFloorPercent or 100) then
      books = require("BSTower/WorldStock").randomBookPool(w, w:floor())
    end
    add("book", books)
  end
  if #rows == 0 then
    local supplies = {}
    for _, id in ipairs(Data.objectKeys(r.supply)) do
      local item = Items.find(cfg.loot.supplies, id)
      if id ~= "brassKey" and (not (item and item.pickup) or item.pickup.kind ~= "key") and 0 < r.supply[id] then
        supplies[#supplies + 1] = {
          id = id,
          weight = r.supply[id]
        }
      end
    end
    add("supply", supplies)
  end
  local random = stream(s, p, 6)
  
  local function any()
    return true
  end
  
  local row = draw(s, rows, any, random)
  if not row or stream(s, p, 76)(100) > r.bonusChance then
    return
  end
  local id = draw(s, row.pool, any, random).id
  if row.kind == "gear" then
    Items.add(s.gearBag, id)
  elseif row.kind == "supply" then
    supply(w, id, 1)
  else
    Items.add(s.learned, id)
    local f = w:floor()
    f.booksFound = (f.booksFound or 0) + 1
  end
  return {
    kind = row.kind,
    id = id
  }
end

function Items.searchCorpse(w, p)
  local s, f, cfg = w.state, w:floor(), w.data.config
  local cell = w:tile(p)
  local t = cell and (cell.visit or cell)
  if not t or t.kind ~= "fallenHero" and t.kind ~= "karlLetter" or s.dead or s.activeBattle or s.pendingCorpseReward or s.pendingCorpseClue or s.pendingStarterSword or math.abs(s.pos % 8 - p % 8) + math.abs(s.pos // 8 - p // 8) > 1 then
    return
  end
  local karl = t.kind == "karlLetter"
  local clue = corpseClue(t)
  local starter = starterGear(w, t)
  if not (not t.searched or starter) or karl and clue and t.searchedClue == clue then
    readCorpse(w, t)
    return
  end
  if s.pos ~= p then
    w:faceContact(p)
  end
  local searched = t.searched
  t.searched = true
  if t.bloodKey then
    s.keys.blood = s.keys.blood + 1
    return
  end
  local r = cfg.distribution.rewards.corpse
  local drops = {
    souls = 0,
    keys = Data.decode("[]")
  }
  if not searched then
    local souls = s.floor == 0 and r.openingSouls or f.owlRoom and r.prisonSouls or r.souls
    drops.souls = karl and math.max(1, souls) or souls
    drops.bonus = corpseBonus(w, p, t)
    if drops.bonus and drops.bonus.kind == "gear" then
      drops.equipment = drops.bonus.id
    end
    if not t.noKeyDrop and (s.floor == 0 or karl or t.corpseSpell == "soulArrow" or 0 < r.bloodKeys) then
      s.keys.blood = s.keys.blood + 1
      drops.keys[1] = "blood"
    end
    s.gold = s.gold + drops.souls
  end
  if s.floor == 0 and not karl and t.corpseSpell ~= "soulArrow" then
    if starter and stream(s, p, 77)(100) <= r.starterChance and Items.add(s.gearBag, starter.id) then
      drops.equipment = starter.id
      s.pendingStarterSword = drops
    end
    t.starterSwordClaimed = true
  end
  if clue and t.searchedClue ~= clue then
    if drops.equipment or drops.bonus and drops.bonus.kind == "book" then
      s.pendingCorpseReward = {
        floor = s.floor,
        p = p,
        drops = drops
      }
    else
      readCorpse(w, t)
    end
  end
end

function Items.apply(ctx, w, a)
  local s, f, cfg = w.state, w:floor(), w.data.config
  local k, p, id = a.kind, a.p, a.id
  local tile = p and w:tile(p)
  local t = tile and (tile.visit or tile)
  
  local function canReach()
    return t and not s.dead and (not s.activeBattle or s.activeBattle == Data.null) and math.abs(s.pos % 8 - p % 8) + math.abs(s.pos // 8 - p // 8) <= 1
  end
  
  local function clear()
    if tile.visit then
      tile.visit = t.underVisit
    else
      f.grid[p + 1] = t.under or {
        kind = "empty",
        landing = t.landing
      }
    end
  end
  
  if k == "buy" then
    purchase(w, a, tile.kind)
  elseif k == "trade" then
    local d = cfg.depth
    if id == "level" then
      local n = (s.levelUps or 0) + 1
      assert(n <= d.levelLimit and s.gold >= d.levelCost * n)
      s.levelUps, s.gold, s.maxHp = n, s.gold - d.levelCost * n, s.maxHp + d.levelGain
    elseif id == "forge" then
      local weapon = s.equipped.weapon
      s.forged = s.forged or {}
      local n = (s.forged[weapon] or 0) + 1
      assert(has(s.gearBag, weapon), "missing weapon")
      local limit = Items.find(cfg.loot.gear, weapon).forgeLimit or 0
      local cost = Items.forgeCost(d, weapon, n - 1)
      assert(n <= limit and cost <= s.gold)
      s.forged[weapon], s.gold = n, s.gold - cost
      if n == limit then
        for _, item in ipairs(cfg.loot.gear) do
          if item.upgradeFrom == weapon then
            local seen = false
            if not has(s.gearBag, item.id) then
              s.forged[item.id] = nil
            end
            for i, v in ipairs(s.gearBag) do
              if v == weapon or v == item.id then
                if seen then
                  table.remove(s.gearBag, i)
                  break
                end
                s.gearBag[i], seen = item.id, true
              end
            end
            s.equipped.weapon, s.forged[weapon] = item.id, nil
            break
          end
        end
      end
    else
      purchase(w, {
        id = id == "masterKey" and id or "orb-" .. id
      }, tile.kind)
    end
  elseif k == "rest" then
    local d = cfg.depth
    local royal = t.kind == "mabelRest"
    local cost, gain
    if royal then
      local price, remaining = Items.mabelHealTerms(w)
      assert(canReach() and not t.cellar and 0 < remaining)
      cost, gain = price, w:maxHp() - s.hp
    else
      assert(t.kind == "spring" and (t.usesSpent or 0) < d.springUses)
      local price, _, amount = Items.springTerms(w, t)
      cost, gain = price, amount
    end
    assert(0 < gain and s.hp < w:maxHp() and cost <= s.gold)
    s.gold = s.gold - cost
    s.hp = s.hp + gain
    if royal then
      s.mabelHealsUsed = (s.mabelHealsUsed or 0) + 1
    else
      t.usesSpent = (t.usesSpent or 0) + 1
    end
  elseif k == "sacrifice" then
    local r = cfg.vitality.altar
    assert(t.kind == "altar" and not t.used and 1 < s.hp)
    local choices = {}
    for _, stat in ipairs({
      "maxHp",
      "atk",
      "def",
      "critChance"
    }) do
      local weight = cfg.distribution.rewards.altar[stat] or 0
      if 0 < weight and (stat ~= "critChance" or s.critChance < 100) then
        choices[#choices + 1] = {id = stat, weight = weight}
      end
    end
    assert(0 < #choices)
    local threshold = Items.random(s, 100)
    local count = math.min(#choices, threshold <= r.singleChance and 1 or threshold <= 100 - r.tripleChance and 2 or 3)
    t.used, t.rewards, s.hp = true, {}, math.floor(s.hp / 2)
    local gain = {
      maxHp = t.gain or r.gain,
      atk = r.atkGain,
      def = r.defGain,
      critChance = r.critGain
    }
    for i = 1, count do
      local choice = draw(s, choices, function(c)
        return c.weight > 0
      end)
      choice.weight = 0
      local key = choice.id
      local n = (count == 1 or i == 3) and gain[key] or math.ceil(gain[key] / 2)
      if key == "critChance" then
        n = math.min(n, 100 - s[key])
      end
      s[key] = s[key] + n
      t.rewards[i] = {stat = key, amount = n}
    end
  elseif k == "equip" then
    assert(a.slot and not s.dead and (not s.activeBattle or s.activeBattle == Data.null))
    equip(w, id, a.slot)
  elseif k == "drinkBeer" or k == "breakFixture" then
    fixture(w, p, k == "drinkBeer")
  elseif k == "openChest" then
    chest(w, tile, p)
  elseif k == "claimChest" then
    if not s.pendingChestReward then
      return true
    end
    if a.equip then
      equip(w, s.pendingChestReward.receipt.equipment)
    end
    s.pendingChestReward = nil
  elseif k == "takeGear" then
    if not canReach() or t.kind ~= "gearDrop" then
      return true
    end
    for _, key in ipairs(type(t.gear) == "table" and t.gear or {
      t.id or t.gear
    }) do
      local item = Items.find(w.data.config.loot.gear, key)
      if item and not item.upgradeFrom then
        Items.add(s.gearBag, key)
      end
    end
    clear()
  elseif k == "readBook" then
    if not canReach() or tile.kind ~= "book" or w:guard(tile, p) then
      return true
    end
    local offers = require("BSTower/WorldStock").bookChoices(w.data, w, p)
    if id and id ~= "" then
      if not has(offers, id) then
        return true
      end
      assert(Items.add(s.learned, id))
      if t.maidenBook then
        s.starRainInherited = true
      else
        f.booksFound = (f.booksFound or 0) + 1
      end
      clear()
    else
      if 0 < #offers then
        return true
      end
      f.grid[p + 1] = require("BSTower/WorldStock").replacementOrb(w, f, t, p)
    end
  elseif k == "starterSword" then
    if not s.pendingStarterSword then
      return true
    end
    if a.equip then
      equip(w, s.pendingStarterSword.equipment or "brokenSword")
    end
    for _, body in ipairs(f.grid) do
      if body.kind == "fallenHero" and body.starterSwordClaimed then
        body.starterSwordConfirmed = true
        break
      end
    end
    s.pendingStarterSword = nil
  elseif k == "corpseReward" then
    local reward = s.pendingCorpseReward
    if not reward or reward.floor ~= s.floor or type(a.equip) ~= "boolean" then
      return true
    end
    local cell = w:tile(reward.p)
    local target = cell and (cell.visit or cell)
    if not (target and target.searched) or s.dead or s.activeBattle then
      return true
    end
    if a.equip and reward.drops.equipment then
      equip(w, reward.drops.equipment)
    end
    if s.pendingStarterSword and reward.drops.equipment and target.starterSwordClaimed then
      target.starterSwordConfirmed = true
      s.pendingStarterSword = nil
    end
    s.pendingCorpseReward = nil
    readCorpse(w, target)
  elseif k == "searchCorpse" then
    Items.searchCorpse(w, p)
  elseif k == "takeBearDrop" then
    if not tile.visit or t.kind ~= "bearDrop" or s.dead or s.activeBattle and s.activeBattle ~= Data.null or 1 < math.abs(s.pos % 8 - p % 8) + math.abs(s.pos // 8 - p // 8) then
      return true
    end
    if t.traceWine then
      if not (s.floor == 22 and f.wineStory) or f.wineStory.seat ~= p or f.wineTaken or 0 < (s.wines or 0) then
        return true
      end
      f.wineTaken = true
    end
    if s.pos ~= p then
      w:faceContact(p)
    end
    supply(w, t.id, 1)
    clear()
  elseif k == "takeRabbitDrop" then
    if not canReach() or t.kind ~= "rabbitDrop" then
      return true
    end
    if t.id == "rabbitKey" and s.floor == 20 and not s.rabbitKey and not f.rabbitKeyTaken then
      f.rabbitKeyTaken, s.rabbitKey = true, true
    elseif t.id == "rabbitWatch" and s.floor == 10 and f.rabbitChestOpened and not f.watchTaken then
      f.watchTaken, s.watches = true, math.max(1, s.watches or 0)
    else
      return true
    end
    if tile.visit then
      tile.decoration = nil
    end
    clear()
  elseif k == "openRabbitChest" then
    if not (canReach() and t.kind == "nordenWatch" and s.floor == 10 and f.nordenDone) or f.watchTaken or f.rabbitChestOpened or s.rabbitKey ~= true then
      return true
    end
    s.rabbitKey, f.rabbitChestOpened = false, true
    local drop = {
      kind = "rabbitDrop",
      id = "rabbitWatch"
    }
    if tile.visit then
      tile.visit = drop
    else
      f.grid[p + 1] = drop
    end
  elseif k == "useItem" then
    if id == "takeDoll" or id == "kickDoll" then
      if not canReach() or tile.kind ~= "doll" then
        return true
      end
      local firstKick = id == "kickDoll" and not tile.kicked
      local destination
      if id == "takeDoll" then
        if not tile.kicked then
          return true
        end
        Items.add(s.gearBag, "dollShield")
        if not tile.dropped then
          f.dollTaken = true
        end
      else
        local plan = require("UIBSTower/DollFlight").plan(w, p)
        if not plan then
          return true
        end
        destination = f.grid[plan.dest + 1]
        if not tile.dropped then
          destination = {
            landing = destination.landing
          }
          f.grid[plan.dest + 1] = destination
        end
        destination.kind, destination.kicked, destination.dropped = "doll", true, tile.dropped
      end
      if tile.dropped then
        tile.kind, tile.kicked, tile.dropped = "empty", nil, nil
      else
        f.grid[p + 1] = {
          kind = "empty",
          landing = tile.landing
        }
      end
      if firstKick then
        return true, "dollKicked"
      end
    elseif id == "dollShield" then
      local spot = require("BSTower/WorldSites").dollDropSpot(w)
      if not spot or not has(s.gearBag, id) then
        return
      end
      for i, v in ipairs(s.gearBag) do
        if v == id then
          table.remove(s.gearBag, i)
          break
        end
      end
      if s.equipped.armor == id then
        s.equipped.armor = Data.null
      end
      local ground = f.grid[spot + 1]
      ground.kind, ground.kicked, ground.dropped = "doll", true, true
    elseif id == "outsiderSoul" then
      return false
    elseif id == "goldenMead" then
      assert(ctx.combat.drinkMead(s, p))
    elseif id == "wine" then
      assert(ctx.combat.primeWine(s, p))
    elseif id == "rabbitWatch" then
      assert(ctx.combat.useWatch(s, p))
    else
      local name = assert(stock[id])
      assert(0 < (s[name] or 0))
      if id == "tonic" or id == "largeTonic" then
        assert(not s.dead and s.hp < w:maxHp(), "no healing needed")
        local gain = ctx.treasure.tonicHealing(s, id)
        s.hp = math.min(w:maxHp(), s.hp + gain)
      else
        local row = assert(Items.find(cfg.loot.supplies, id))
        s.maxHp = s.maxHp + (row.hpGain or 0)
        s.atk = s.atk + (row.atkGain or 0)
        s.def = s.def + (row.defGain or 0)
        if id ~= "mysteryMeat" then
          s.hp = w:maxHp()
        end
      end
      s[name] = s[name] - 1
    end
  else
    return false
  end
  return true
end

return Items
