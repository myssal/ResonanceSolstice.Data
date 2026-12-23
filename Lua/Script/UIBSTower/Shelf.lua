local Data = require("BSTower/Data")
local Widgets = require("UIBSTower/Widgets")
local Shelf = {}
local healthArt = "soulFragment"
local permanent = {
  wine = "wines",
  goldenMead = "goldenMead",
  rabbitWatch = "watches"
}
local bossGear = {
  jackGun = true,
  playwrightHood = true,
  leafRing = true,
  wyvernSword = true,
  uchigatana = true,
  cuirass = true,
  wingRing = true,
  lastQuill = true,
  bellThorn = true,
  nightSkyHelm = true
}

local function index(rows)
  local out = {}
  for i, id in ipairs(rows or {}) do
    out[id] = i
  end
  return out
end

function Shelf.supplies(data)
  local cfg, r = data.config, data.catalog.rules
  local list = {}
  for _, item in ipairs(cfg.loot.supplies) do
    if r.shopOwners[item.id] ~= Data.null then
      list[#list + 1] = item
    end
  end
  
  local function add(id, name, art)
    local row = r.pickupStock[id]
    if not row then
      return
    end
    local master = id == "keyBlue"
    local price = row[1]
    if price == Data.null then
      price = master and cfg.depth.masterKeyCost or cfg.depth.orbCost
    end
    list[#list + 1] = {
      id = master and "masterKey" or id,
      name = name,
      art = art,
      pickup = row[3],
      price = price
    }
  end
  
  for _, object in ipairs(data.catalog.scene.objects) do
    if r.pickupStock[object[1]] then
      local group, key = object[3]:match("^([^.]+)%.(.+)$")
      local name = group == "vitality" and cfg.vitality[key].name or cfg.names[group][key]
      add(object[1], name, object[4])
    end
  end
  for _, element in ipairs(r.elements) do
    add("orb-" .. element, cfg.names.orbs[element], "orb:" .. element)
  end
  return list
end

function Shelf.rows(data, s, vendor, kind)
  local cfg, r = data.config, data.catalog.rules
  local shop = cfg.loot[vendor]
  if not shop then
    return {}
  end
  local source = kind == "supply" and Shelf.supplies(data) or kind == "magic" and cfg.recipes or cfg.loot.gear
  local pool = cfg.loot.merchant.randomLesson
  local exclusive = pool and index(pool.spells) or {}
  if kind == "magic" and vendor == "merchant" and pool then
    local count = (s.shopPurchases or {}).merchant or {}.randomLesson or 0
    local learned, options = index(s.learned), {}
    for _, id in ipairs(pool.spells) do
      if not learned[id] then
        options[#options + 1] = id
      end
    end
    return {
      {
        id = "randomLesson" .. count,
        kind = kind,
        item = {},
        randomLesson = true,
        remaining = #options,
        count = count,
        options = options,
        price = pool.basePrice + count * pool.increment,
        increment = pool.increment,
        depth = 1
      }
    }
  end
  local keyIndex = index(r.keyProducts)
  local taught, orbs, known, owned = index(shop.lessons), index(r.vendorOrbs[vendor]), index(s.learned), index(s.gearBag)
  local order = index((shop.shopOrder or {})[kind])
  local rows = {}
  for i, item in ipairs(source) do
    local id, pickup = item.id, item.pickup or {}
    local tradeable = r.shopOwners[id] ~= Data.null
    if kind == "gear" and (item.corpseOnly or item.crowOnly and vendor ~= "whiteCrow" or item.upgradeFrom or bossGear[id] or id == "dollShield") then
      tradeable = false
    end
    if kind == "magic" and (exclusive[id] or item.karlOnly or item.crowOnly and vendor ~= "whiteCrow" or item.boss or r.starterBooks[id] or id == "soulArrow" or id == "spellblade") then
      tradeable = false
    end
    local price = (shop.shop or {})[id]
    if price == nil and vendor ~= "whiteCrow" then
      if kind == "magic" and (vendor == "merchant" and item.forSale or vendor == "livia" and taught[id] or vendor == "mabelRest" and item.mabelLesson) then
        price = shop.freeLesson == id and 0 or item.price
      elseif kind == "supply" then
        if keyIndex[id] then
          if 0 < (r.vendorKeys[vendor][keyIndex[id]] or 0) then
            price = item.price
          end
        elseif pickup.kind == "orb" then
          if orbs[pickup.element] then
            price = cfg.depth.orbCost
          end
        elseif item.forSale and (id == "tonic" or (r.shopOwners[id] or r.regularSupplier) == vendor) then
          price = item.price
        end
      end
    end
    if tradeable and type(price) == "number" then
      local tier = item.sequence and #item.sequence or 1
      local tierDepth = tier <= 3 and 1 or tier == 4 and cfg.depth.bookTier4Depth or tier == 5 and cfg.depth.bookTier5Depth or math.huge
      local depth = (shop.shopUnlockDepths or {})[id] or kind == "magic" and math.max(item.floor + 1, tierDepth) or 1
      local lock = depth > math.max(s.floor, s.deepest or s.floor) + 1
      local group = kind ~= "supply" and 0 or (id == "brassKey" or pickup.kind == "key") and 0 or (pickup.kind == "gem" or pickup.kind == "soulFragment") and 2 or (pickup.kind == "orb" or pickup.kind == "orbCase") and 3 or 1
      local row = {
        item = item,
        kind = kind,
        id = id,
        name = item.name,
        candy = index(shop.candyGoods)[id] ~= nil,
        price = price,
        depth = depth,
        locked = lock,
        known = kind == "magic" and known[id] ~= nil,
        owned = kind == "gear" and owned[id] ~= nil,
        order = order[id] or math.huge,
        index = i,
        group = group,
        category = item.category,
        pickupKind = pickup.kind
      }
      if kind == "supply" then
        local ledger = (s.shopPurchases or {})[vendor] or {}
        if pickup.kind == "gem" then
          row.gemSlot = 64 + (ledger[id] or 0)
        end
        local orbLimit = vendor == "mabelRest" and cfg.depth.orbStockLimit or shop.orbStockLimit or r.vendorOrbFallback
        if pickup.kind == "orb" then
          local used = 0
          for _, el in ipairs(r.elements) do
            used = used + (ledger["orb-" .. el] or 0)
          end
          if vendor == "mabelRest" then
            used = math.max(used, (s.mabelPurchases or {}).orbs or 0)
            for _, quantity in pairs(s.orbsBought or {}) do
              used = used + quantity
            end
          end
          row.remaining = math.max(0, orbLimit - used)
          if #s.orbs >= s.orbCapacity then
            row.reason = "orbFull"
          end
        else
          local default = r.supplyLimits[id]
          if id == "tonic" then
            default = r.vendorTonicLimits[vendor]
          elseif vendor == "mabelRest" and id == "masterKey" then
            default = cfg.depth.masterKeyStockLimit
          elseif keyIndex[id] then
            local n = r.vendorKeys[vendor][keyIndex[id]]
            default = n and 0 < n and n or 1
          end
          local limit = (shop.shopLimits or {})[id] or default
          local bought = (ledger[id] or 0) + (id == "tonic" and ledger.potion or 0)
          if vendor == "mabelRest" and id == "masterKey" then
            bought = (s.mabelPurchases or {}).masterKey or 0
          end
          row.owned = permanent[id] ~= nil and 0 < (s[permanent[id]] or 0)
          row.limit = limit
          row.remaining = limit == -1 and math.huge or row.owned and 0 or math.max(0, limit - bought)
          if vendor ~= "mabelRest" and vendor ~= "polarBear" and keyIndex[id] then
            local units = 1
            for _, supply in ipairs(cfg.loot.supplies) do
              if supply.id == "brassKey" then
                units = supply.value
              end
            end
            local purchased = (s.shopKeyCounts or {})[vendor]
            if purchased == nil then
              purchased = (ledger.brassKey or 0) * units + (ledger.keyBlood or 0) + (vendor == "mabelRest" and ((s.mabelPurchases or {}).masterKey or 0) or ledger.masterKey or 0)
            end
            local keyLimit = shop.keyStockLimit
            if keyLimit == nil then
              keyLimit = 0
              for _, v in ipairs(r.vendorKeys[vendor]) do
                keyLimit = keyLimit + v
              end
            end
            row.keyCountAfter = purchased + (id == "brassKey" and units or 1)
            row.remaining = math.min(row.remaining, math.floor(math.max(0, keyLimit - purchased) / (id == "brassKey" and units or 1)))
          end
          if id == "orbCase" and s.orbCapacity >= r.orbColumns ^ 2 then
            row.reason = "caseCapacity"
          end
          if id == "yellowGem" and ((s.yellowSoulsCollected or 0) >= r.yellowSoulLimit or (s.critChance or 0) >= 100) then
            row.reason = "shopStatLimit"
          end
        end
      end
      rows[#rows + 1] = row
    end
  end
  table.sort(rows, function(a, b)
    return a.order < b.order or a.order == b.order and (a.group < b.group or a.group == b.group and a.index < b.index)
  end)
  return rows
end

function Shelf.purchaseLimit(data, s, row)
  if row.owned or row.reason or row.locked then
    return 0
  end
  local r = data.catalog.rules
  local n = math.min(31, row.remaining, 0 < row.price and math.floor(s.gold / row.price) or math.huge)
  if permanent[row.id] then
    n = math.min(n, 1)
  end
  if row.pickupKind == "orb" then
    n = math.min(n, s.orbCapacity - #s.orbs)
  end
  if row.id == "orbCase" then
    n = math.min(n, r.orbColumns ^ 2 - s.orbCapacity)
  end
  if row.id == "yellowGem" then
    local count, crit = 0, s.critChance
    n = math.min(n, r.yellowSoulLimit - (s.yellowSoulsCollected or 0))
    while count < n and crit < 100 do
      crit = crit + require("BSTower/Map").gemGain(data.config, s, "yellow", (row.gemSlot or 64) + count)
      count = count + 1
    end
    n = count
  end
  return math.max(0, math.floor(n))
end

local function ranked(ui, g)
  local Gear = require("UIBSTower/GearCatalog")
  return ui:format("rankedName", {
    item = g.name,
    rank = Gear.rank(ui, g.qualityStars)
  })
end

local function evolution(cfg, forge)
  if forge.weapon and forge.level + 1 == forge.limit then
    for _, item in ipairs(cfg.loot.gear) do
      if item.upgradeFrom == forge.weapon.id then
        return item
      end
    end
  end
end

function Shelf.receipt(session, resume)
  local choice, before = resume.shopChoice, resume.shopBefore
  if not choice or not before then
    return
  end
  local ui, cfg = session.screen, session.data.config
  local a, row = choice.action, choice.product
  local state = session.world.state
  local paid = {
    choice = choice,
    paid = true,
    quantity = before.quantity or 1,
    started = session.elapsedMs,
    before = before.gold,
    cost = before.gold - state.gold
  }
  if row and row.kind == "supply" and not row.candy then
    return paid
  end
  if choice.forge then
    local target = evolution(cfg, choice.forge)
    local weapon = target or choice.forge.weapon
    paid.heading, paid.art, paid.fx = "forgeSuccess", weapon.art or "sword", 0
    paid.name = ranked(ui, weapon) .. " +" .. ((state.forged or {})[weapon.id] or 0)
    if target then
      local owned = index(before.gear)[target.id]
      paid.detail = ui:format(owned and "forgeDuplicate" or "forgeResult", {
        name = ranked(ui, target)
      })
    else
      paid.detail = ui:format("forgeGain", {
        forgeGain = cfg.depth.forgeGain
      })
    end
  elseif a and a.kind == "rest" then
    paid.heading, paid.art, paid.fx = "healAction", healthArt, 2
    paid.name = ui:format("healed", {
      n = state.hp - before.hp
    })
    paid.detail = ui:format("hpFraction", {
      hp = state.hp,
      maxHp = session.world:maxHp()
    }) .. ui:format("springUsesLeft", {
      remaining = choice.healRemaining - 1
    })
  elseif a and a.kind == "trade" and a.id == "level" then
    paid.heading, paid.art, paid.fx = "raiseMaxHp", healthArt, 1
    paid.name = ui:format("levelGain", {
      levelGain = cfg.depth.levelGain
    })
    paid.detail = ui:format("newMaxHp", {
      maxHp = before.maxHp,
      value = session.world:maxHp()
    })
  else
    return
  end
  return paid
end

local function offer(session, choice, confirm)
  local ui, cfg, s = session.screen, session.data.config, session.world.state
  local row = choice.product
  if choice.forge then
    local f = choice.forge
    local g = f.weapon
    local lines = {}
    if g then
      lines[1] = ranked(ui, g)
      lines[2] = f.limit > 0 and ui:format("forgeProgress", f) or ui:text("forgeLocked")
      local target
      for _, other in ipairs(cfg.loot.gear) do
        if other.upgradeFrom == g.id then
          target = other
          break
        end
      end
      if target and f.level + 1 == f.limit then
        local stats = require("UIBSTower/GearCatalog").detail(session, {gear = target, inventory = true})
        lines[3] = ui:format("forgeNextEvolution", {
          name = ranked(ui, target),
          atk = stats.attack,
          def = stats.defense
        })
      elseif f.level < f.limit then
        lines[3] = ui:format("forgeNextAttack", {
          gain = cfg.depth.forgeGain
        })
        if target then
          lines[4] = ui:format("forgeRoute", {
            limit = f.limit,
            name = ranked(ui, target)
          })
        end
      elseif f.limit > 0 then
        lines[3] = ui:text("forgeMaxed")
      end
      if confirm then
        local evolves = target and f.level + 1 == f.limit
        if evolves and index(s.gearBag)[target.id] then
          lines[3] = ui:format("forgeDuplicate", {
            name = ranked(ui, target)
          })
        end
        return lines[1] .. " +" .. f.level .. (evolves and "" or " \226\134\146 +" .. f.level + 1), lines[3], g.art or "sword"
      end
    else
      lines[1] = ui:text("forgeNeedsWeapon")
    end
    return ui:text("forgeWeapon"), table.concat(lines, "\n"), g and g.art or "sword", choice.cost, "strengthenAction"
  elseif not row then
    if choice.action and choice.action.kind == "rest" then
      local hp = ui:format("hpFraction", {
        hp = s.hp,
        maxHp = session.world:maxHp()
      })
      return ui:text("innPrice"), hp .. ui:format("springUsesLeft", {
        remaining = choice.healRemaining
      }), healthArt, 0 < choice.healRemaining and choice.cost or nil, "healAction"
    end
    local remaining = math.max(0, (cfg.depth.levelLimit or 10) - (s.levelUps or 0))
    local hp = session.world:maxHp()
    local body = 0 < remaining and ui:format("newMaxHp", {
      maxHp = hp,
      value = hp + cfg.depth.levelGain
    }) or ui:text("forgeMaxed")
    return ui:text("raiseMaxHp"), body .. ui:format("springUsesLeft", {remaining = remaining}), healthArt, choice.cost, "levelAction"
  end
  if row.randomLesson then
    local body = 0 < row.remaining and ui:format("sothLessonDetail", {
      left = row.remaining,
      step = row.increment
    }) or ui:text("sothLessonComplete")
    return ui:text("sothLesson"), body, "grimoire", 0 < row.remaining and row.price or 0, choice.status or "learnAction"
  end
  local item = row.item
  local title, body, art, button = row.name, "", item.art or item.id, "buyAction"
  if row.kind == "gear" then
    local detail = require("UIBSTower/GearCatalog").detail(session, {gear = item, inventory = true})
    art = item.illustration or art
    body = detail.body
  elseif row.kind == "magic" then
    art = item.category == "holyBooks" and "holyBook" or "grimoire"
    if not row.candy then
      if session.choices.vendor == "merchant" then
        title = ui:format("bookTitle", {
          category = ui:text(item.category),
          name = row.name
        })
      end
      body = require("UIBSTower/Spellbook").description(session, item)
    end
    button = row.price == 0 and "learnFree" or "learnAction"
  else
    if item.pickup then
      local _, text, key = require("UIBSTower/ExploreHud").fieldObject(ui, session, item.pickup)
      body = (item.pickup.kind == "key" or item.pickup.kind == "orb") and text:match([[
^[^
]*]]) or text
      art = item.pickup.kind == "orb" and "orb-" .. item.pickup.element or key or art
      if item.pickup.kind == "soulFragment" then
        body = body:gsub("{gain}", tostring(cfg.vitality.fragment.gain))
      end
    else
      body = require("UIBSTower/Inventory").supplyDescription(session, item)
    end
    if session.choices.vendor == "mabelRest" and row.pickupKind == "orb" then
      button = "exchangeAction"
    elseif row.remaining and row.remaining < math.huge then
      local key = row.pickupKind == "orb" and "orbStockLeft" or row.id == "masterKey" and "masterKeyStockLeft" or "shopStockLeft"
      body = body .. (body ~= "" and "\n" or "") .. ui:format(key, row)
    end
  end
  if row.candy and row.kind ~= "magic" then
    button = "exchangeAction"
  end
  return title, body, art, row.price, choice.status or button
end

local fields = {
  tonic = "tonics",
  largeTonic = "largeTonics",
  starOrbBox = "starOrbBoxes",
  mysteryMeat = "mysteryMeats"
}
local keys = {
  brassKey = "gold",
  keyBlood = "blood",
  masterKey = "blue"
}

local function owned(s, id)
  if keys[id] then
    return s.keys[keys[id]] or 0
  end
  local field = permanent[id] or fields[id]
  if field then
    return s[field] or 0
  end
  local element = id:match("^orb%-(.+)")
  if element then
    local n = 0
    for _, orb in ipairs(s.orbs) do
      if orb == element then
        n = n + 1
      end
    end
    return n
  end
end

local function fit(ui, text, width, size)
  return math.min(size, math.floor(width / math.max(1, ui:textWidth(text, 1))))
end

local function bag(ui, s, x, y, w, h, opt, icon, gold)
  local U = CS.UnityEngine
  local size = math.min(opt.popupMetaSize, h / 5.6)
  if size < 14 then
    return
  end
  local caption = ui:text("purchaseBag")
  ui:box("PurchaseRule", x, y, w, 2, U.Color(0.46, 0.25, 0.34, 1))
  ui:label("PurchaseBag", caption, x, y, w, h * 0.3, fit(ui, caption, w, size), true, gold)
  local col, rh = (w - 12) / 2, 0.31 * h
  local side = math.min(52, rh * 0.8, col * 0.42)
  for i, id in ipairs({
    "brassKey",
    "masterKey",
    "tonic",
    "largeTonic"
  }) do
    local left = x + (i - 1) % 2 * (col + 12)
    local top = y + h * (0.31 + 0.34 * ((i - 1) // 2))
    local k = "PurchaseCell" .. i
    ui:box(k, left, top, col, rh, U.Color(0.08, 0.04, 0.09, 0.8))
    icon(ui, k .. "Art", id == "masterKey" and "keyBlue" or id, left + 0.08 * col, top + (rh - side) / 2, side, side)
    local n = tostring(owned(s, id))
    ui:label(k .. "Count", n, left + col * 0.5, top, col * 0.45, rh, fit(ui, n, 0.45 * col, size), true)
  end
end

local function animate(ui, session, p, ms)
  local U = CS.UnityEngine
  local reduced = session.params.reducedMotion
  local v = reduced and 0 or math.max(0, 1 - ms / 360)
  local gold = session.world.state.gold + math.floor(p.cost * v * v + 0.5)
  local nodes = ui.nodes
  nodes.PurchaseWallet.graphic.text = ui:format("serviceBalance", {amount = gold})
  local opacity = reduced and 0.22 or 0.16 + 0.78 * math.max(0, math.min(ms / 95, (470 - ms) / 375))
  nodes.PurchaseGlow.graphic.color = p.fx == 2 and U.Color(0.3254901960784314, 1, 0.37254901960784315, opacity) or U.Color(1, 0.7647058823529411, 0.44313725490196076, opacity)
  local sparks = nodes.PurchaseServices
  if p.fx and sparks and sparks.used then
    local frame = reduced and 16 or math.min(39, math.floor(ms * 0.03))
    local row = p.fx * 4 + math.floor(frame / 10)
    sparks.graphic.uvRect = U.Rect(frame % 10 / 10, 1 - (row + 1) / 12, 0.1, 0.08333333333333333)
  end
  if 0 < p.cost then
    local alpha = reduced and 1 or math.max(0, math.min(1, (1260 - ms) / 226))
    nodes.PurchaseDebit.graphic.color = U.Color(1, 0.58, 0.54, alpha)
    nodes.PurchaseDebitBg.graphic.color = U.Color(0.18, 0.05, 0.1, alpha)
  end
end

function Shelf.tick(session)
  local p = session.choices and session.choices.purchase
  if not (p and p.paid) or session.menu or session.status then
    return
  end
  local ms = session.elapsedMs - p.started
  if 1880 <= ms then
    session:activate("purchase.done")
  elseif session.screen.nodes.PurchaseGlow and session.screen.nodes.PurchaseGlow.used then
    animate(session.screen, session, p, ms)
  end
end

local function drawPurchase(ui, session, x, y, w, h, opt, icon, gold, meta, bx, by, bw, bar)
  local U = CS.UnityEngine
  local p, s = session.choices.purchase, session.world.state
  local row = p.choice.product
  local name, detail, art = p.name, p.detail, p.art
  if not p.heading then
    name, detail, art = offer(session, p.choice, true)
  end
  local batch = not p.paid and 1 < (p.limit or 1)
  local pw, ph = math.min(w * 0.94, 830), batch and math.min(h * 0.94, 670) or math.min(h * 0.88, 558)
  local cx, cy = x + w / 2, y + h / 2
  local ox, oy = cx - pw / 2, cy - ph / 2
  local body = math.min(opt.popupBodySize, ph * 0.064)
  local small = math.min(opt.popupMetaSize, body * 0.85)
  local aw = pw * 0.864
  local ax = cx - aw / 2
  local close = p.paid and "purchase.done" or "purchase.cancel"
  local accent = U.Color(0.47, 0.25, 0.33, 1)
  local ink = U.Color(0.1, 0.045, 0.085, 1)
  local mint = U.Color(0.47, 0.92, 0.86, 1)
  
  local function text(id, str, left, top, width, height, size, color)
    ui:label(id, str, left, top, width, height, fit(ui, str, width - 6, size), true, color)
  end
  
  ui:box("PurchaseDim", x, y, w, h, U.Color(0.04, 0.01, 0.05, 0.75))
  local balance = ui:format("serviceBalance", {
    amount = p.before
  })
  ui:box("PurchaseBalanceBg", bx - 8, by, bw + 16, bar, ink)
  text("PurchaseWallet", balance, bx, by, bw - 44, bar, opt.popupBodySize, gold)
  icon(ui, "PurchaseCurrency", "soul", bx + bw - 40, by + (bar - 40) / 2, 40, 40)
  if p.paid and p.cost > 0 then
    local debit = ui:format("purchaseDebit", {
      n = p.cost
    })
    local dw = math.min(bw, ui:textWidth(debit, small) + 36)
    ui:box("PurchaseDebitBg", bx + bw - dw, by + bar, dw, small * 1.6, ink)
    text("PurchaseDebit", debit, bx + bw - dw, by + bar, dw, small * 1.6, small)
  end
  ui:popupCard("PurchasePanel", ox, oy, pw, ph, "nested", p, close)
  local title = ui:text(p.heading or p.paid and "purchaseReceive" or p.choice.forge and "forgeConfirm" or "purchaseConfirm")
  local ty = oy + ph * (p.paid and 0.065 or batch and 0.045 or 0.095)
  if not p.paid then
    ui:modalTitle("PurchaseClose", "", ox + 16, oy + 16, pw - 32, bar, close, bar)
  else
    ui.hits[#ui.hits + 1] = {
      id = close,
      x = ox,
      y = oy,
      w = pw,
      h = ph
    }
  end
  local tw = math.min(pw * 0.65, ui:textWidth(title, opt.popupTitleSize) + 24)
  local line = math.max(0, pw * 0.36 - tw / 2)
  for i, dx in ipairs({
    -tw / 2 - line,
    tw / 2
  }) do
    ui:box("PurchaseLine" .. i, cx + dx, ty + ph * 0.06, line, 2, accent)
  end
  text("PurchaseHeading", title, cx - tw / 2, ty, tw, ph * 0.12, opt.popupTitleSize, gold)
  if row then
    local n = owned(s, row.id)
    detail = n and ui:format("purchaseOwned", {n = n}) or ""
    name = row.name .. " \195\151" .. (row.id == "brassKey" and row.item.value or 1) * (p.quantity or 1)
  end
  local price = ui:format("servicePrice", {
    cost = p.cost
  })
  local remaining = ui:format(p.paid and "purchaseBalance" or "purchaseAfter", {
    n = p.paid and s.gold or s.gold - p.cost
  })
  if p.paid then
    local side = ph * 0.345
    ui:image("PurchaseGlow", ui:purchaseGlow(), cx - side / 2, oy + ph * 0.18, side, side)
    icon(ui, "PurchaseArt", art, cx - side * 0.38, oy + ph * 0.22, side * 0.76, side * 0.76)
    if p.fx then
      local atlas = ui:sourceTexture("BSTower/art/scene-fx/shop-services")
      if atlas then
        ui:image("PurchaseServices", atlas, cx - side * 1.35, oy + ph * 0.18 - side * 0.04, side * 2.7, side * 1.08)
      end
    end
    text("PurchaseName", name, ax, oy + ph * 0.51, aw, ph * 0.11, body)
    text("PurchaseOwned", detail, ax, oy + ph * 0.62, aw, ph * 0.09, small, meta)
    ui:box("PurchaseSeparator", cx - aw * 0.34, oy + ph * 0.74, aw * 0.68, 2, accent)
    text("PurchaseCost", price, ax, oy + ph * 0.75, aw * 0.5, ph * 0.11, small, U.Color(1, 0.71, 0.63, 1))
    text("PurchaseAfter", remaining, cx, oy + ph * 0.75, aw * 0.5, ph * 0.11, small, mint)
    text("PurchaseNext", ui:text("purchaseContinue"), ax, oy + ph * 0.85, aw, ph * 0.09, small * 0.86, meta)
    animate(ui, session, p, session.elapsedMs - p.started)
  else
    if row then
      detail = detail .. (detail ~= "" and "  \194\183  " or "") .. ui:format("purchaseLeft", {
        n = p.limit
      })
    end
    local top = oy + ph * (batch and 0.19 or 0.25)
    local rowHeight = ph * (batch and 0.255 or 0.31)
    local side = rowHeight * 0.76
    ui:box("PurchaseOutline", ax, top, aw, rowHeight, accent)
    ui:box("PurchaseInset", ax + 1, top + 1, aw - 2, rowHeight - 2, ink)
    ui:box("PurchaseArtFrame", ax + 32, top + rowHeight * 0.12, side, side, accent)
    ui:box("PurchaseArtBg", ax + 34, top + rowHeight * 0.12 + 2, side - 4, side - 4, ink)
    icon(ui, "PurchaseArt", art, ax + 32 + side * 0.12, top + rowHeight * 0.21, side * 0.76, side * 0.76)
    local start = ax + side + 52
    text("PurchaseName", name, start, top + rowHeight * 0.14, ax + aw - start - 12, rowHeight * 0.38, body)
    text("PurchaseOwned", detail, start, top + rowHeight * 0.55, ax + aw - start - 12, rowHeight * 0.31, small, meta)
    if batch then
      local q = p.quantity
      local sy, sh = oy + ph * 0.47, ph * 0.11
      local unit = math.min(sh, aw * 0.123)
      local right = ax + aw
      
      local function step(id, label, width, enabled)
        right = right - width
        local size = fit(ui, label, width - 18, body)
        if enabled then
          ui:button(id, label, right, sy, width, sh, size, false)
        else
          ui:card(id, right, sy, width, sh, "button", false, true)
          text(id .. "Label", label, right, sy, width, sh, size, U.Color(0.52, 0.4, 0.42, 1))
        end
        right = right - unit * 0.16
      end
      
      step("purchase.max", ui:text("purchaseMax"), unit * 1.6, q < p.limit)
      if p.limit > 5 then
        step("purchase.five", "\195\1515", unit, q ~= 5)
      end
      step("purchase.plus", "+", unit, q < p.limit)
      right = right - unit * 1.12
      text("PurchaseQuantity", tostring(q), right, sy, unit * 1.12, sh, body, gold)
      right = right - unit * 0.16
      step("purchase.minus", "\226\136\146", unit, 1 < q)
      text("PurchaseLabel", ui:text("purchaseQuantity"), ax, sy, math.min(right - ax, unit * 2.3), sh, small, meta)
    end
    local fy = oy + ph * (batch and 0.61 or 0.58)
    
    local function amount(id, label, left, width, color)
      local size = fit(ui, label, width - 44, small)
      local lw = ui:textWidth(label, size) + 6
      text(id, label, left, fy, lw, ph * 0.12, size, color)
      icon(ui, id .. "Icon", "soul", left + lw, fy + ph * 0.06 - 18, 36, 36)
    end
    
    amount("PurchaseCost", price, ax, aw * 0.42, gold)
    amount("PurchaseAfter", remaining, ax + aw * 0.43, aw * 0.57, mint)
    local ww = (aw - 24) / 2
    
    local function action(id, str, left, kind)
      ui:button(id, str, left, oy + ph * (batch and 0.77 or 0.74), ww, ph * 0.15, fit(ui, str, ww - 24, opt.popupActionSize), false, nil, kind)
    end
    
    action(close, ui:text("cancel"), ax)
    action("purchase.ok", title, cx + 12, "action")
  end
end

function Shelf.scroll(session, delta)
  local list = session.choices
  if not (list and list.serviceTab) or list.purchase then
    return
  end
  local offset = math.max(0, math.min(list.maxOffset or 0, list.offset + delta))
  if list.offset ~= offset then
    list.offset = offset
    Widgets.scrollList(session, "ServiceList", offset)
  end
end

function Shelf.draw(ui, session)
  local U = CS.UnityEngine
  local icon = require("UIBSTower/ExploreHud").icon
  local list, s, l = session.choices, session.world.state, ui.layout
  local opt = Widgets.popup(ui)
  local cfg = ui.data.config.interface.windows
  local w, inset = require("UIBSTower/Records").catalogWidth(ui)
  local lesson = list.serviceTab == "magicStudyMenu" and list.vendor ~= "merchant"
  local candy = list.serviceTab == "candyExchange"
  local h = math.min(l.height - inset * 2, lesson and math.max(cfg.modalHeight, 450 / l.scale) or cfg.modalHeight)
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  local compact = lesson and ui.height <= 400
  local pad = math.max(26, 9 / l.scale) + 3
  local padY = compact and 9 or pad
  local left, inner = x + pad, w - 2 * pad
  local gap = compact and 3 or math.max(12, 7 / l.scale)
  local bar = opt.tap
  local top, vh = y + padY + bar + gap, h - 2 * (padY + gap) - bar - opt.footer
  local head = math.floor(inner * (lesson and (compact and 0.13 or 0.17) or ui.height <= 650 and 0.27 or 0.29))
  local colGap = lesson and 0.35 * opt.popupBodySize or ui.height <= 650 and 14 or 24
  local vx, vw = left + head + colGap, inner - head - colGap - 12
  local name = require("UIBSTower/Story").speaker(ui, session, list.vendor)
  local gold = U.Color(1, 0.86, 0.68, 1)
  local meta = U.Color(0.9, 0.8, 0.82, 1)
  ui.interactionBounds = {
    x = x,
    y = y,
    w = w,
    h = h,
    choices = list
  }
  ui:popupCard("ServicePanel", x, y, w, h)
  local title = lesson and list.heading or name .. " \194\183 " .. list.heading
  ui:modalTitle("ServiceTitle", title, left, y + padY, inner, bar, "choice" .. #list - 1, bar)
  local currency = candy and "candy" or "soul"
  local balance = ui:format(candy and "candyBalance" or "serviceBalance", {
    amount = candy and (s.candies or 0) or s.gold
  })
  local bw = math.min(0.42 * inner, ui:textWidth(balance, opt.popupBodySize) + 52)
  local titleW = inner - bar - bw - 36
  local titleNode = ui.nodes.ServiceTitle
  titleNode.rect.sizeDelta = U.Vector2(titleW, bar)
  titleNode.graphic.fontSize = math.min(opt.popupTitleSize, math.floor(titleW / math.max(1, ui:textWidth(title, 1))))
  local balanceSize = math.min(opt.popupBodySize, math.floor((bw - 46) / math.max(1, ui:textWidth(balance, 1))))
  ui:label("ServiceBalance", balance, left + inner - bar - bw - 20, y + padY, bw - 44, bar, balanceSize, true, gold)
  icon(ui, "ServiceCurrency", currency, left + inner - bar - 60, y + padY + (bar - 40) / 2, 40, 40)
  ui:box("ServicePortraitBorder", left, top, head, vh, U.Color(0.44, 0.26, 0.32, 1))
  ui:box("ServicePortraitBg", left + 2, top + 2, head - 4, vh - 4, U.Color(0.14, 0.08, 0.12, 1))
  local portrait = ({merchant = "finia", polarBear = "whiteBear"})[list.vendor] or list.vendor
  local royalSupplies = list.vendor == "mabelRest" and list.serviceTab == "buySupplies"
  if list.vendor == "mabelRest" then
    portrait = royalSupplies and "mabelPortrait" or require("UIBSTower/StageStory").mabelArt(ui.data.config, session.world)
  end
  local pw = lesson and math.min(head - 24, 216) or 100
  local py = lesson and top + (vh - pw - 64) / 2 or top + 16
  icon(ui, "ServicePortrait", portrait, left + (head - pw) / 2, py, pw, pw)
  ui:label("ServiceName", name, left + 8, py + pw + 10, head - 16, 56, math.min(opt.popupBodySize, math.floor((head - 16) / math.max(1, ui:textWidth(name, 1)))), true)
  local profile = ui.data.config.loot[list.vendor]
  local pages = ui.data.config.dialoguePages[list.vendor]
  if royalSupplies then
    local floor = session.world:floor()
    local dialogues = ui.data.config.dialogues
    pages = session.world:cellarReunion() and dialogues.mabelCellarAfter or floor.cellar and floor.terminalRoom == "ash" and dialogues.mabelCellar or dialogues.restGreeting
  end
  local line = (not (pages and pages[1]) or not pages[1].text) and profile.line and profile.line:match("[^\r\n]+")
  local textY = py + pw + 78
  if list.receipt then
    textY = textY + Widgets.block(ui, "ServiceReceipt", list.receipt, left + 16, textY, head - 32, opt.popupMetaSize, 1.4, U.Color(1, 0.8941176470588236, 0.6901960784313725, 1), true, "bold") + 8
  end
  if list.serviceTab == "buySupplies" and not list.receipt then
    bag(ui, s, left + 26, textY, head - 52, math.min(300, top + vh - textY - 20), opt, icon, gold)
  elseif not lesson and not list[1].forge and not session.world:shownTile(list.shopSeat).eighthGuest and line then
    ui:label("ServiceLine", ui:named(line), left + 16, textY, head - 32, math.max(0, top + vh - textY - 11), opt.popupMetaSize, true, meta)
    ui.nodes.ServiceLine.graphic.alignment = U.TextAnchor.UpperCenter
  end
  local view = Widgets.clip(ui, "ServiceClip", vx, top, vw, vh)
  ui.hits[#ui.hits + 1] = {
    id = "service.scroll",
    x = vx,
    y = top,
    w = vw,
    h = vh
  }
  local scroll = Widgets.beginList(ui, "ServiceList", view, vx, top, vw, vh)
  
  local function multiline(id, text, x, y, width, size, color, gear)
    local leading = size == opt.popupMetaSize and (lesson and 1.2 or 1.42) or 1.35
    local draw = gear and Widgets.orbBlock or Widgets.block
    return draw(ui, id, text, x, y, width, size, leading, color)
  end
  
  local fs = opt.popupBodySize
  local margin = lesson and 0.45 * fs or 0.6 * fs
  local rowGap = lesson and (compact and 3 or 0.2 * fs) or 10
  local rowPad = lesson and (compact and 0 or 0.2 * fs) or 0.55 * fs
  local rowSpace = lesson and (compact and 0.24 * fs or 0.4 * fs) or 0.65 * fs
  local offset = 0
  for i = 1, #list - 2 do
    local choice = list[i]
    local row = choice.product
    local title, body, art, cost, button = offer(session, choice)
    local id = "ServiceRow" .. i
    local py = offset
    local side = (lesson and 1.35 or 2.25) * fs
    local tx = margin + side + rowSpace
    local aw = math.floor(math.min(math.max(ui.data.config.interface.interaction.choiceWidth - 30, 8.6 * fs), (vw - 2 * margin) * (lesson and 0.34 or 0.44)))
    local ax = vw - margin - aw
    local tw = (cost and ax - rowSpace or vw - margin) - tx
    ui:box(id .. "Border", 0, py, vw, 1, U.Color(0.43, 0.28, 0.35, 1))
    ui:box(id .. "Fill", 2, py + 2, vw - 4, 1, U.Color(0.16, 0.08, 0.13, 1))
    local dy = rowPad + multiline(id .. "Title", title, tx, py + rowPad, tw, opt.popupBodySize)
    if row and row.kind == "gear" then
      local rank = require("UIBSTower/GearCatalog").rank(ui, row.item.qualityStars)
      dy = dy + multiline(id .. "Rank", rank .. " " .. string.rep("\226\152\133", row.item.qualityStars or 0), tx, py + dy, tw, opt.popupMetaSize, gold)
    end
    local seq = row and row.kind == "magic" and row.item.sequence
    local start = lesson and math.min(ui:textWidth(title, opt.popupBodySize) + 0.55 * fs, tw) or tw
    if seq and tw - start >= #seq * 56 then
      require("UIBSTower/Spellbook").sequence(ui, id, row.item, tx + start, py + rowPad, fs, tw - start)
      seq = nil
    end
    dy = dy + multiline(id .. "Text", body, tx, py + dy, tw, opt.popupMetaSize, meta, row and row.kind == "gear")
    if seq then
      require("UIBSTower/Spellbook").sequence(ui, id, row.item, tx, py + dy, 38, tw)
      dy = dy + 46
    end
    local bh = opt.footer
    local height = math.max(dy + rowPad, cost and bh + 48 + 2 * rowPad or 0, side + 2 * rowPad)
    ui.nodes[id .. "Border"].rect.sizeDelta = U.Vector2(vw, height)
    ui.nodes[id .. "Fill"].rect.sizeDelta = U.Vector2(vw - 4, height - 4)
    local iconSide = (lesson or row and row.item and row.item.pickup and row.item.pickup.kind == "orb") and side or 1.65 * fs
    icon(ui, id .. "Icon", art, margin + (side - iconSide) / 2, py + (height - iconSide) / 2, iconSide, iconSide)
    if cost then
      local by = py + (height - bh + 48) / 2
      local price = ui:format(candy and "candyPrice" or "servicePrice", {cost = cost})
      ui:label(id .. "Cost", price, ax, by - 50, aw - 44, 46, math.min(opt.popupMetaSize, math.floor((aw - 44) / math.max(1, ui:textWidth(price, 1)))), true, gold)
      icon(ui, id .. "Currency", currency, ax + aw - 43, by - 46, 40, 40)
      local label = ui:format(button, {
        depth = row and row.depth,
        n = s.orbCapacity
      })
      local bw = math.max(ui.data.config.interface.interaction.choiceWidth - 30, ui:textWidth(label, opt.popupActionSize) + 40)
      bw = math.min(aw, bw)
      ax = ax + (aw - bw) / 2
      aw = bw
      local size = math.min(opt.popupActionSize, math.floor((aw - 20) / math.max(1, ui:textWidth(label, 1))))
      if choice.disabled then
        ui:card(id .. "Disabled", ax, by, aw, bh, "button", false, true)
        ui:label(id .. "Reason", label, ax + 5, by, aw - 10, bh, size, true, meta, "button")
      else
        ui:button(id .. "Buy", label, ax, by, aw, bh, size, false, nil, "action")
        ui.hits[#ui.hits].id = "choice" .. i
      end
    end
    offset = offset + height + rowGap
  end
  if #list == 2 then
    ui:label("ServiceEmpty", ui:text("shopEmpty"), 10, 0, vw - 20, 62, opt.popupBodySize)
  end
  list.maxOffset = math.max(0, offset - rowGap - vh)
  list.offset = math.min(list.offset, list.maxOffset)
  Widgets.endList(scroll, list.offset, list.maxOffset)
  scroll.rail = Widgets.scrollbar(ui, "Service", vx + vw + 3, top, vh, list.offset, list.maxOffset)
  Widgets.footer(ui, "choice" .. #list, ui:text("leave"), left + inner, y + h - padY - opt.footer, inner, opt)
  if list.purchase then
    drawPurchase(ui, session, x, y, w, h, opt, icon, gold, meta, left + inner - bar - bw - 20, y + padY, bw, bar)
  end
  if (list.receipt or list.purchase and list.purchase.heading == "healAction") and session.healFx then
    require("UIBSTower/FieldFeedback").menuHeal(ui, session, x, y, w)
  end
end

return Shelf
