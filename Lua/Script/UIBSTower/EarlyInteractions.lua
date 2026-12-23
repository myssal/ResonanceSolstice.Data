local Early = {}
local Lesson = require("BSTower/WorldLesson")
local Flight = require("UIBSTower/PickupFlight")
local Loot = require("UIBSTower/KaiserLoot")
local U = CS.UnityEngine

function Early.searchBear(session, before, id, origin)
  local world = session.world
  local cell = before and origin and before[origin + 1]
  if not cell then
    return
  end
  local prior = cell.visit or cell
  local art = prior.decoration or prior.kind == "lievBear" and "greenBear"
  if art ~= "memoryBear" and art ~= "greenBear" then
    return
  end
  if (prior.fragment or art == "memoryBear" and "mabelMemory1" or "lievMemory11") ~= id then
    return
  end
  local tile = world:shownTile(origin)
  if tile.kind ~= "bearDrop" or not tile.onBearCell then
    return
  end
  if origin == world.state.pos and (tile.id == "tonic" or tile.id == "largeTonic" or tile.id == "starOrbBox" or tile.id == "wine") then
    session.bearPickup = {p = origin, tile = tile}
  end
  local reduced = session.params and session.params.reducedMotion
  local dissolve = reduced and 460 or 820
  local release = dissolve * session.data.config.bearDropPercent / 100
  session.bearSearch = {
    p = origin,
    art = art,
    seat = origin,
    age = 0,
    start = session.screen.clock or 0,
    dissolve = dissolve,
    lootAt = release,
    span = math.max(dissolve, release + Loot.span(reduced))
  }
end

function Early.drawSearch(ui, session)
  local v = session.bearSearch
  local x, y = v.p % 8 * 72 + 36, math.floor(v.p / 8) * 72 + 36
  local height = session.data.config.interface.sceneShadow.idleLiftPx
  local lift = session.params.reducedMotion and 0 or math.floor(2 + height * (1 - math.cos(v.start * 2 * math.pi / 2400 + x * 0.037 + y * 0.018)) + 0.5)
  ui.searchFilm = ui.searchFilm or {}
  
  local function paint()
    if v.age < v.dissolve then
      require("UIBSTower/BoardFilm").draw(ui, ui.searchFilm, "SearchBear", "BSTower/art/scene-fx/search-" .. v.art .. ".bytes", v.age * 820 / v.dissolve, x, y - lift)
    elseif ui.nodes.SearchBear then
      ui.nodes.SearchBear.go:SetActive(false)
    end
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint()
end

local function prizeShadow(ui, p, v)
  return ui.nodes[(v.playback and "BoardShadowPrize" or "BoardShadow") .. p]
end

function Early.fallingPrize(ui, session, p, area, cols, rows, cycle, size, v, key, offsetY, groundLift, phase)
  local l, k = ui.layout, ui.layout.size / 576
  local x, y = p % 8 * 72 + 36, math.floor(p / 8) * 72 + 36
  local shadow = prizeShadow(ui, p, v)
  
  local function project(ms)
    if v.playback then
      v.age = v.playback.age
    end
    if v == session.courtPrize or v.pending then
      v.age = math.max(0, ms - v.start)
    end
    local dx, dy, sx, sy = Loot.pose(session, p, v)
    if shadow and shadow.used then
      if shadow.go.activeSelf ~= (dx ~= false) then
        shadow.go:SetActive(dx ~= false)
      end
      shadow.rect.anchoredPosition = U.Vector2(shadow.baseX + (sx or 0) * k, shadow.baseY - (sy or 0) * k)
    end
    if dx == false then
      return false
    end
    if dx == true then
      if session.fieldFalls and session.fieldFalls[p] == v then
        session.fieldFalls[p] = nil
      end
      return 0, groundLift and -groundLift(ms) or 0
    end
    return dx * k, dy * k
  end
  
  ui:flipbook(key, area, cols, rows, cycle, l.x + (x - size / 2) * k, l.y + (y + offsetY - size / 2) * k, size * k, size * k, false, phase, nil, nil, project)
end

local function leverArc(s, drop)
  local cfg = s.data.config.cinematics.firstBearDrop
  local reduced = s.params and s.params.reducedMotion
  drop.skyLift = reduced and cfg.reducedLiftPx or cfg.liftPx
  drop.lootAt = reduced and cfg.reducedDelayMs or cfg.delayMs
end

local function matches(a, b)
  return a.kind == b.kind and a.id == b.id and a.fragment == b.fragment and a.color == b.color and a.decoration == b.decoration and (a.kind ~= "gearDrop" or a.gear[1] == b.gear[1])
end

function Early.fieldDrops(s, prior, resume)
  local claimed = {}
  local changed = false
  for i, cell in ipairs(s.world:floor().grid) do
    local t = cell.visit or cell
    local old = prior.grid[i].visit or prior.grid[i]
    if not matches(old, t) and (resume.lootKind ~= "openChest" or t.kind ~= "rabbitDrop") then
      local origin = resume.lever
      for j, row in ipairs(prior.pendingFloorDrops or {}) do
        if not claimed[j] and matches(row.item, t) then
          origin = row.origin
          claimed[j] = true
          break
        end
      end
      if origin and t.kind == "rabbitDrop" and t.id == "candy" and prior.grid[origin + 1].kind == "lever" then
        local drop = {
          p = i - 1,
          run = s.record.runId,
          floor = s.world.state.floor,
          start = s.screen.clock or 0
        }
        leverArc(s, drop)
        s.candyFalls = s.candyFalls or {}
        s.candyFalls[i - 1] = drop
        changed = true
      elseif origin and origin ~= resume.lever then
        s.fieldFalls = s.fieldFalls or {}
        s.fieldFalls[i - 1] = {
          p = origin,
          seat = i - 1,
          tile = t,
          start = s.screen.clock or 0,
          lootAt = 0,
          pending = true,
          run = s.record.runId,
          floor = s.world.state.floor
        }
        changed = true
      end
    end
  end
  if changed then
    s:render()
  end
end

function Early.fallingCandy(ui, s, p, key, x, y, k, groundLift)
  local drop = s and s.candyFalls and s.candyFalls[p]
  if not drop or drop.run ~= s.record.runId or drop.floor ~= s.world.state.floor then
    return false
  end
  local sheet = ui.bank:lookup("sheet", "cut-candy")
  local cols, rows = 8, 6
  if not sheet or ui.data.config.loot.sprites.candy then
    sheet = ui.bank:lookup("image", "loot-candy")
    cols, rows = 1, 1
  end
  if not sheet then
    return false
  end
  local w, h = sheet.w / cols, sheet.h / rows
  local shadow = ui.nodes["BoardShadow" .. p]
  ui:reservePages(key, sheet)
  
  local function paint(ms)
    drop.age = ms - drop.start
    local dx, dy = Loot.pose(s, p, drop)
    if shadow and shadow.used then
      shadow.go:SetActive(dx ~= false)
    end
    for i = 1, #sheet.pages do
      ui.nodes[key .. "Page" .. i].go:SetActive(false)
    end
    if dx == false then
      return
    end
    if dx == true then
      s.candyFalls[p] = nil
    end
    local top = y + 12 * k + (dx == true and -groundLift(ms) or dy * k)
    local cut = math.max(0, ui.layout.y - top)
    if cut >= 48 * k then
      return
    end
    local index = math.floor(ms % 2400 * cols * rows / 2400)
    local crop = h * cut / (48 * k)
    ui:frame(key, sheet, index % cols * w, math.floor(index / cols) * h + crop, w, h - crop, x + 12 * k, top + cut, 48 * k, 48 * k - cut)
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint(ui.clock or 0)
  return true
end

local keyArt = {
  gold = "brassKey",
  blood = "keyBlood",
  blue = "keyBlue"
}

local function queueGain(s, p, art, text, flight)
  local list = s.pickupGains or {}
  list[#list + 1] = {
    p = p,
    art = art,
    text = text,
    flight = flight
  }
  s.pickupGains = list
  return list[#list]
end

local function rowFor(rows, id)
  for _, row in ipairs(rows) do
    if row.id == id then
      return row
    end
  end
end

local function keyGain(s, p, color, count)
  local ui = s.screen
  local text = ui:format("keyGain", {
    key = ui:keyName(color)
  })
  if 1 < count then
    text = ui:format("itemQuantity", {item = text, count = count})
  end
  queueGain(s, p, keyArt[color], text, color).cue = {kind = "key"}
end

local function supplyFlight(id)
  if id == "brassKey" then
    return "gold"
  end
  if id == "candy" or id == "starOrbBox" or id == "tonic" or id == "largeTonic" then
    return "bag"
  end
end

local function supplyGain(s, p, id, count)
  local ui = s.screen
  local row = rowFor(ui.data.config.loot.supplies, id)
  local name = id == "candy" and ui:text("candyName") or row and ui.data:text("cfg.loot.supplies." .. id .. ".name", row.name)
  if not name then
    return
  end
  if 1 < count then
    name = ui:format("itemQuantity", {item = name, count = count})
  end
  local gain = queueGain(s, p, row and row.art or id, ui:format("gearReceivedName", {item = name}), supplyFlight(id))
  gain.supplyId = id
  gain.cue = {kind = "supply", id = id}
  return gain
end

Early.supplyGain = supplyGain

function Early.groundNotice(s, p, art, key)
  queueGain(s, p, art, s.screen:text(key))
end

function Early.springReceipt(s, healed)
  local cfg, ui = s.data.config, s.screen
  local tile = s.world:shownTile(s.healFx.p)
  local left = math.max(0, cfg.depth.springUses - (tile.usesSpent or 0))
  local suffix = 0 < left and ui:format("springUsesLeft", {remaining = left}) or ui:text("springSpent")
  local text = ui:format("springReceipt", {
    name = ui:name("spring"),
    healed = healed,
    cost = require("BSTower/RunItems").springTerms(s.world, tile),
    after = suffix
  })
  queueGain(s, s.world.state.pos, nil, text)
end

function Early.groundGain(s, p, item, deferPaint)
  if s.candyFalls and item.id == "candy" then
    s.candyFalls[p] = nil
  end
  local ui = s.screen
  if item.kind == "gem" then
    local art = require("UIBSTower/StatSouls").art(item)
    if art then
      queueGain(s, p, art, ui:name(item.color .. "Gem") .. " \194\183 " .. ui:format(art, {
        n = item.gain
      }))
    end
  elseif item.kind == "potion" then
    queueGain(s, p, item.kind, ui:text("potion") .. " \194\183 " .. ui:format("potionGain", {
      n = item.gain
    }))
  elseif item.kind == "soulFragment" then
    queueGain(s, p, item.kind, ui:name("fragment") .. " \194\183 " .. ui:format("fragmentGain", {
      n = item.gain
    }))
  elseif item.kind == "orbCase" then
    local n = s.world.state.orbCapacity
    queueGain(s, p, item.kind, ui:format("orbCaseGain", {
      before = n - 1,
      n = n
    }))
  elseif item.kind == "key" and item.gain == 2 then
    queueGain(s, p, keyArt[item.color], ui:text("vaultKeyBundle"), item.color)
  elseif item.kind == "key" then
    keyGain(s, p, item.color, item.gain)
  else
    supplyGain(s, p, item.id, 1)
  end
  if not deferPaint then
    s:render()
  end
end

function Early.rewardGains(s, before, p, kind)
  local ui, state = s.screen, s.world.state
  if not before or before.floor ~= state.floor then
    return
  end
  
  local function coins()
    local n = state.gold - before.gold
    if 0 < n then
      local text = kind == "battle" and ui:name("gold") .. " +" .. n or ui:format("corpseSouls", {coins = n})
      local gain = queueGain(s, p, "soul", text)
      if kind == "searchCorpse" then
        gain.corpseSouls = n
      end
    end
  end
  
  local chest = kind == "openChest" and type(state.pendingChestReward) == "table" and state.pendingChestReward.receipt
  
  local function receivedKeys()
    for _, color in ipairs({
      "gold",
      "blood",
      "blue"
    }) do
      local delta = state.keys[color] - before.keys[color]
      if 0 < delta then
        keyGain(s, p, color, delta)
      end
    end
  end
  
  if kind == "buy" or kind == "writingKey" then
    receivedKeys()
    if kind == "writingKey" and state.gold > before.gold then
      local souls = state.gold - before.gold
      queueGain(s, state.pos, "soul", ui:format("encounterSouls", {
        n = "+" .. souls
      }))
    end
    return
  end
  if chest then
    require("UIBSTower/FieldFeedback").receipt(s, p, chest)
    if 0 < (chest.souls or 0) then
      queueGain(s, p, "soul", ui:format("chestCoins", {
        coins = chest.souls
      }))
    end
    for _, item in ipairs(chest.items or {}) do
      local row = rowFor(ui.data.config.loot.supplies, item.id)
      if row then
        local name = ui:format("itemQuantity", {
          item = row.name,
          count = item.quantity
        })
        queueGain(s, p, row.art or item.id, ui:format("chestFound", {name = name}), supplyFlight(item.id)).supplyId = item.id
      end
    end
  else
    coins()
    receivedKeys()
    local countKeys = {
      tonic = "tonics",
      largeTonic = "largeTonics",
      starOrbBox = "starOrbBoxes",
      mysteryMeat = "mysteryMeats",
      wine = "wines",
      goldenMead = "goldenMead",
      rabbitWatch = "watches",
      outsiderSoul = "outsiderSouls"
    }
    for _, row in ipairs(ui.data.config.loot.supplies) do
      local key = countKeys[row.id]
      if key and type(state[key]) == "number" then
        local n = state[key] - (before[key] or 0)
        if 0 < n then
          supplyGain(s, p, row.id, n)
        end
      end
    end
  end
  
  local function additions(old, new, callback)
    local owned = {}
    for _, id in ipairs(old) do
      owned[id] = (owned[id] or 0) + 1
    end
    for _, id in ipairs(new) do
      if 0 < (owned[id] or 0) then
        owned[id] = owned[id] - 1
      else
        callback(id)
      end
    end
  end
  
  local function book(id)
    local recipe = id == "spellblade" and ui.data.config.loot.spellblade or rowFor(ui.data.config.recipes, id)
    if recipe then
      local title = recipe.name
      if kind ~= "battle" and recipe.category then
        title = ui:format("bookTitle", {
          category = ui:text(recipe.category),
          name = recipe.name
        })
      end
      if kind == "searchCorpse" then
        s.sound:pickup("Book", 1, ui.data.config.interface.interaction.pickupVolume)
      end
      queueGain(s, p, recipe.category == "holyBooks" and "holyBook" or "grimoire", ui:format("learned", {name = title}))
    end
  end
  
  additions(before.gearBag, state.gearBag, function(id)
    local row = rowFor(ui.data.config.loot.gear, id)
    if row then
      if kind == "takeGear" then
        s.sound:pickup({kind = "gear", id = id}, 1, ui.data.config.interface.interaction.pickupVolume)
      end
      local rank = require("UIBSTower/GearCatalog").rank(ui, row.qualityStars)
      local name = ui:format("rankedName", {
        item = row.name,
        rank = rank
      })
      local text = chest and ui:format("chestFound", {name = name}) or ui:format("gearReceivedName", {item = name})
      queueGain(s, p, row.art or id, text).cue = {kind = "gear"}
    end
  end)
  if chest and type(chest.spell) == "string" then
    book(chest.spell)
  else
    additions(before.learned, state.learned, book)
  end
end

local function unit(v)
  return math.max(0, math.min(1, v))
end

function Early.updateGains(s)
  local list = s.pickupGains
  local v = list and list[1]
  if v and v.dialogue and s.dialogId ~= v.dialogue then
    table.remove(list, 1)
    if #list == 0 then
      s.pickupGains = nil
    end
    s:render()
    return
  end
  if not (v and v.start) or v.hiddenAt then
    return
  end
  local duration = (list[2] or s.corpseSequence) and v.beat or math.max(v.beat, s.data.config.interface.interaction.noticeMs)
  if duration <= (s.screen.clock or 0) - v.start then
    table.remove(list, 1)
    if not list[1] then
      s.pickupGains = nil
      if s.corpseSequence then
        local finish = s.corpseSequence
        s.corpseSequence = nil
        finish()
      end
    end
    s:render()
  end
end

local function drawGain(ui, s, v, id, offset)
  if s.choices or s.clueReading or s.opening and s.dialogId ~= v.dialogue or s.storyBeat or s.inventory or s.battle or s.confirm then
    if v.start then
      v.hiddenAt = v.hiddenAt or ui.clock or 0
    end
    return
  end
  if v.hiddenAt then
    v.start = v.start + (ui.clock or 0) - v.hiddenAt
    v.hiddenAt = nil
  end
  local l, cfg = ui.layout, ui.data.config
  local k, duration, hold = l.size / 576, cfg.interface.orbs.pickupFlightMs, cfg.pickupFx.orbBling
  if s.corpseSequence and v.cue and not v.start then
    s.sound:pickup(v.cue, 1, cfg.interface.interaction.pickupVolume)
  end
  v.start = v.start or ui.clock or 0
  local reduced = s.params and s.params.reducedMotion
  v.beat = v.corpseSouls and math.max(850, cfg.pickupFx.soulCurrency) or not (not v.flight or reduced) and math.ceil(duration * 1.15 + hold) or 850
  local sheet = v.art and not cfg.loot.sprites[v.art] and require("UIBSTower/ExploreHud").iconSheet(ui, v.art)
  local art = sheet or not v.art or ui.bank:lookup("image", "loot-icon-" .. v.art) or ui.bank:lookup("image", "loot-" .. v.art)
  local cycle = v.art == "candy" and 2400 or 2800
  
  local function icon(name, x, y, size, height)
    if not art then
      return
    end
    if not x then
      for i = 1, #art.pages do
        local n = ui.nodes[id .. name .. "Page" .. i]
        if n and n.go.activeSelf then
          n.go:SetActive(false)
        end
      end
      return
    end
    local w, h = sheet and art.w / 8 or art.w, sheet and art.h / 6 or art.h
    local f = sheet and math.floor((ui.clock or v.start) % cycle * 48 / cycle) or 0
    ui:frame(id .. name, art, f % 8 * w, math.floor(f / 8) * h, w, h, x, y, size, height or size)
  end
  
  local fs = cfg.interface.layout.journalFontSize
  local stamp = art and 1.45 * fs or 0
  local inset = v.notice and 12 or 14 + stamp + (art and 0.4 * fs or 0)
  local measure = ui:textWidth(v.text, fs) + 6
  local width = math.min(l.size - 16, math.ceil(inset + 12 + measure))
  local height = 12 + math.max(stamp, math.ceil(measure / (width - inset - 12)) * 1.25 * fs)
  
  local function label(ms)
    local x, y = Flight.hero(s)
    if v.dialogue then
      x = (v.p % 8 + 0.5) * 72
      y = math.min(y, v.p // 8 * 72)
    end
    local t = (ms - v.start) / math.max(v.beat, cfg.interface.interaction.noticeMs)
    local intro, outro = unit(1 - t / 0.08), unit((t - 0.86) / 0.14)
    if reduced then
      intro, outro = 0, 0
    end
    local alpha = 1 - 0.35 * intro - outro
    local tx = math.max(l.x + 8, math.min(l.x + l.size - width - 8, l.x + x * k - width / 2))
    local keyInView = not reduced and (v.flight or v.corpseSouls)
    local ty = math.max(8, l.y + (y - (keyInView and 82 or 36)) * k - height - 8) - offset + 4 * intro - 3 * outro
    
    local function color(rgb)
      return U.Color((rgb >> 16) / 255, (rgb >> 8 & 255) / 255, (rgb & 255) / 255, alpha)
    end
    
    ui:box(id .. "Edge", tx, ty, width, height, color(9926237))
    ui:box(id .. "Panel", tx + 2, ty + 2, width - 4, height - 4, color(v.notice and 2168098 or 3153963))
    if not v.notice then
      ui:box(id .. "Accent", tx, ty, 4, height, color(16041345))
    end
    icon("Stamp", tx + 14, ty + (height - stamp) / 2, stamp)
    if art then
      for i = 1, #art.pages do
        local node = ui.nodes[id .. "StampPage" .. i]
        if node then
          node.graphic.color = U.Color(1, 1, 1, alpha)
        end
      end
    end
    ui:label(id .. "Text", v.text, tx + inset, ty, width - inset - (v.notice and 12 or 10), height, fs, v.notice == true, color(16770224), "mapNotice")
  end
  
  ui.animations[#ui.animations + 1] = label
  label(ui.clock or 0)
  if v.flight and not reduced then
    Flight.start(ui, s, v, id, icon)
  end
  if not reduced and not v.notice and (v.flight == "bag" or ui.bagPulse) then
    Flight.button(ui)
  end
  return height
end

function Early.drawPickupGain(ui, s)
  local offset = 0
  if s.wallHint and s.wallHint.text == s.hintText then
    local height = drawGain(ui, s, s.wallHint, "ActionHint", 0)
    if height then
      offset = height + 4
    end
  end
  local gain = s.pickupGains and s.pickupGains[1]
  if gain then
    drawGain(ui, s, gain, "CandyGain1", offset)
  end
end

function Early.startBear(session)
  local world = session.world
  local floor = world:floor()
  local drop = {
    run = session.record.runId,
    floor = world.state.floor,
    age = 0,
    start = session.screen.clock or 0
  }
  if drop.floor == 0 or drop.floor == 3 then
    drop.p = floor[drop.floor == 0 and "firstBearSeat" or "leverMemorySeat"]
    if type(drop.p) ~= "number" or world:shownTile(drop.p).decoration ~= "memoryBear" then
      return
    end
    leverArc(session, drop)
  elseif drop.floor == 10 or drop.floor == 23 then
    drop.p = floor.exit + 1
    local id = drop.floor == 10 and "lievMemory11" or "lievMemory24"
    for i, t in ipairs(floor.grid) do
      if (t.visit or t).fragment == id then
        drop.p = i - 1
        break
      end
    end
    local bear = world:shownTile(drop.p)
    if not bear or bear.fragment ~= id then
      return
    end
    if drop.floor == 10 then
      local reduced = session.params and session.params.reducedMotion
      drop.skyLift, drop.lootAt = reduced and 30 or 62, reduced and 60 or 210
    else
      drop.fromY, drop.lootAt = -54, 0
    end
  else
    return
  end
  session.firstBearDrop = drop
  session:render()
end

function Early.animateBear(screen, session, p, key, art, prize, groundLift)
  local slot = prize and "courtPrize" or "firstBearDrop"
  local drop = prize or session[slot]
  if drop and (p ~= (drop.seat or drop.p) or not drop.playback and (session.record.runId ~= drop.run or session.world.state.floor ~= drop.floor)) then
    drop = nil
  end
  local pieces = {}
  for i = 1, #art.pages do
    local n = screen.nodes[key .. "Page" .. i]
    if n and n.used then
      pieces[#pieces + 1] = {
        node = n,
        uv = n.graphic.uvRect,
        x = n.baseX,
        y = -n.baseY,
        w = n.rect.sizeDelta.x,
        h = n.rect.sizeDelta.y
      }
    end
  end
  local shadow = drop and prizeShadow(screen, p, drop)
  local l = screen.layout
  
  local function paint(clock)
    local dx, dy, sx, sy = true
    if drop then
      drop.age = drop.playback and drop.playback.age or clock - drop.start
      dx, dy, sx, sy = Loot.pose(session, p, drop)
    end
    local visible = dx ~= false
    local scale = l.size / 576
    if shadow and shadow.used then
      shadow.go:SetActive(visible and 0 <= math.floor(p / 8) * 72 + 55 + (sy or 0))
      shadow.rect.anchoredPosition = U.Vector2(shadow.baseX + (sx or 0) * scale, shadow.baseY - (sy or 0) * scale)
    end
    for _, part in ipairs(pieces) do
      local n = part.node
      local top = part.y + (dy or 0) * scale - (dx == true and groundLift(clock) or 0)
      local clipped = math.max(0, l.y - top)
      n.go:SetActive(visible and clipped < part.h)
      if visible and clipped < part.h then
        n.rect.anchoredPosition = U.Vector2(part.x + (dx == true and 0 or dx) * scale, -(top + clipped))
        n.rect.sizeDelta = U.Vector2(part.w, part.h - clipped)
        local uv = part.uv
        n.graphic.uvRect = U.Rect(uv.x, uv.y, uv.width, uv.height * (1 - clipped / part.h))
      end
    end
    if drop and dx == true then
      if session.fieldFalls and session.fieldFalls[p] == drop then
        session.fieldFalls[p] = nil
      end
      if session[slot] == drop then
        session[slot] = nil
      end
      drop, shadow = nil, nil
    end
  end
  
  screen.animations[#screen.animations + 1] = paint
  paint(screen.clock or 0)
end

local function includes(values, wanted)
  for _, value in ipairs(values or {}) do
    if value == wanted then
      return true
    end
  end
  return false
end

local function guidesAllowed(session)
  return Lesson.guidesAllowed(session.data, session.world.state, session.record.profile)
end

function Early.needsOrb(session, enemy, mode)
  local s = session.world.state
  return enemy.orbLessonGuard and s.magicGuidePending and #s.orbs > 0 and (mode == "slash" or mode == "break") and guidesAllowed(session)
end

local function battleHint(session, enemy, mode, forecast, counter)
  if not guidesAllowed(session) or session.confirm or session.playback then
    return
  end
  local s = session.world.state
  if s.magicGuidePending and #s.orbs > 0 and includes(s.learned, "spellblade") then
    if #session.orbs.chosen == 0 then
      local weak = enemy.weakness or session.data.config.monsters[enemy.type].weakness
      for i, orb in ipairs(s.orbs) do
        if orb == weak then
          return "orb" .. i - 1, "magicGuideOrb"
        end
      end
      return "orb0", "magicGuideOrb"
    end
    if forecast and not forecast.error then
      return "turn.enchanted", "magicGuideCast"
    end
  end
  if forecast and not forecast.error and not forecast.lethal then
    if enemy.breakGuideFollowUp and enemy.exposed then
      return "turn." .. mode, "breakGuideFollow"
    end
    if s.slashGuidePending and s.kills == 0 and mode == "slash" then
      return "turn.slash", "slashGuide"
    end
  end
  if s.breakGuidePending and mode == "slash" and counter and counter.interrupt and not counter.error then
    return "turn.break", counter.stance == "guard" and "breakGuideGuard" or "breakGuideCharge"
  end
end

local Guide = require("UIBSTower/Guide")

function Early.drawBattleGuide(screen, session, enemy, mode, forecast, counter)
  local target, key = battleHint(session, enemy, mode, forecast, counter)
  if target then
    for _, hit in ipairs(screen.hits) do
      if hit.id == target then
        local button = screen.nodes["turn.breakLabel"]
        Guide.battle(screen, hit, screen:format(key, {
          action = button and button.graphic.text
        }))
        return
      end
    end
  end
  screen.controlGuide = nil
end

local safeGround = {
  empty = true,
  key = true,
  gem = true,
  potion = true,
  soulFragment = true,
  orbCase = true
}

local function nearestGround(world)
  local origin = world.state.pos
  local queue, seen = {
    {origin}
  }, {
    [origin] = true
  }
  local i = 1
  while i <= #queue do
    local path = queue[i]
    i = i + 1
    local p = path[#path]
    local pickup
    for _, q in ipairs({
      p - 8,
      p + 1,
      p + 8,
      p - 1
    }) do
      if 0 <= q and q < 64 and 1 >= math.abs(q % 8 - p % 8) and not seen[q] then
        local t = world:tile(q)
        if world:canTransit(t, q) then
          seen[q] = true
          local route = {
            table.unpack(path)
          }
          route[#route + 1] = q
          if t.kind == "empty" then
            return route
          end
          if safeGround[t.kind] then
            pickup = pickup or route
          else
            queue[#queue + 1] = route
          end
        end
      end
    end
    if pickup then
      return pickup
    end
  end
  return {origin}
end

function Early.canDrawMoveGuide(screen, session)
  local world = session.world
  local s = world.state
  local covered = session.menu and (not screen.walkGuide or session.menu ~= "settings" and session.menu ~= "restart")
  if not (s.moveGuidePending and s.floor == 0 and s.steps == 0 and not covered and not session.opening and not session.status and not session.choices and not session.encounter and not session.door and not s.dead and not session.clueReading and not world.pending and world:tile(s.pos).landing) or not guidesAllowed(session) then
    return
  end
  local start = world:floor().start
  if math.abs(s.pos % 8 - start % 8) + math.abs(math.floor(s.pos / 8) - math.floor(start / 8)) ~= 1 then
    return
  end
  if session.destination or session.movement or session.playback or session.bearSearch then
    return
  end
  return true
end

function Early.drawMoveGuide(screen, session)
  Guide.walk(screen, session, nearestGround(session.world))
end

local function rewardsText(screen, tile)
  local rows = {}
  for index, reward in ipairs(tile.rewards or {}) do
    local stat = screen:text(reward.stat == "maxHp" and "altarMaxHp" or reward.stat)
    local amount = tostring(reward.amount) .. (reward.stat == "critChance" and "%" or "")
    local effect = screen:format("altarGainValue", {stat = stat, amount = amount})
    rows[index] = index == 3 and screen:format("altarBonus", {effect = effect}) or effect
  end
  return table.concat(rows, "\n")
end

function Early.learnedBook(session, recipe, action, play)
  if play then
    local gains = (session.data.config.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
    session.sound:ui("fxSkillLearn", gains["treasure-ui_learnedSpellPanel_fxSkillLearn"])
  end
  session.choices = {
    {
      label = "continue",
      learnedBook = recipe,
      action = action
    }
  }
  session.choiceDetail = require("UIBSTower/Spellbook").description(session, recipe)
  session.choicePage, session.storyOffset = 1, 0
end

function Early.readBook(session, recipe, action, first)
  if first then
    session.inspected = nil
    session:stopInput()
    local study = require("UIBSTower/SpellPreview").beginStudy(session.screen, session, recipe)
    if study then
      study.readSpell, study.readAction = recipe, action
      session.mirandaStudy = study
      return
    end
  end
  Early.learnedBook(session, recipe, action, first)
end

function Early.pendingCorpseReward(session, drops, first)
  if type(drops.equipment) == "string" then
    local reward = require("UIBSTower/GearReward")
    reward.open(session, drops.equipment, "corpseReward", reward.extras(session, drops))
  elseif drops.bonus and drops.bonus.kind == "book" then
    for _, recipe in ipairs(session.data.config.recipes) do
      if recipe.id == drops.bonus.id then
        Early.readBook(session, recipe, {
          kind = "corpseReward",
          equip = false
        }, first)
        return
      end
    end
  end
end

function Early.corpseReward(session, before, beforeReceiptShown)
  local state, ui = session.world.state, session.screen
  local extras = {}
  if state.gold > before.gold then
    extras[#extras + 1] = ui:format("corpseSouls", {
      coins = state.gold - before.gold
    })
  end
  for _, key in ipairs({
    "blood",
    "blue",
    "gold"
  }) do
    local delta = state.keys[key] - before.keys[key]
    if 0 < delta then
      local label = ui:text(({
        blood = "keyBlood",
        blue = "keyBlue",
        gold = "keyGold"
      })[key])
      extras[#extras + 1] = ui:format("keyGain", {key = label}) .. (1 < delta and " \195\151" .. delta or "")
    end
  end
  for _, id in ipairs(state.gearBag) do
    if not includes(before.gearBag, id) then
      require("UIBSTower/GearReward").open(session, id, nil, table.concat(extras, "\227\128\128"))
      session:render()
      return
    end
  end
  for _, recipe in ipairs(session.data.config.recipes) do
    if includes(state.learned, recipe.id) and not includes(before.learned, recipe.id) then
      Early.readBook(session, recipe, nil, true)
      session:render()
      return
    end
  end
  if 0 < #extras and not session.pickupGains and not beforeReceiptShown then
    session.hintText = table.concat(extras, "\227\128\128")
    session.hintUntil = session.elapsedMs + session.data.config.interface.interaction.noticeMs
    session:render()
  end
end

function Early.drawLearnedBook(screen, session, recipe)
  local l = screen.layout
  local w = math.min(l.width - 32, l.size + 26)
  local left = (w - 66) * 0.425
  local copyWidth = w - 66 - left
  local formula = recipe.sequence and #recipe.sequence > 0
  local offset = formula and 213 or 92
  local widgets = require("UIBSTower/Widgets")
  local body = widgets.block(screen, "StudyMeasure", session.choiceDetail, 0, -4096, copyWidth, 31, 1.4)
  local h = math.min(l.height - 32, math.max(470, offset + body + 104))
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  local right = x + 24 + left + 18
  local name = session.data:text("cfg.recipes." .. recipe.id .. ".name", recipe.name)
  screen:box("LearnedSpellShade", 0, 0, l.width, l.height, U.Color(0, 0, 0, 0.73))
  screen:popupCard("CorpseSpell", x, y, w, h)
  screen:modalTitle("CorpseSpellName", screen:format("learned", {name = name}), x + 24, y + 17, w - 48, 60, "choice1", 52)
  local ph = math.min(h - 188, left * 4 / 9)
  local pw = ph * 9 / 4
  local px = x + 24 + (left - pw) / 2
  local top = y + (h - ph) / 2
  screen:box("StudyFrame", px - 1, top - 1, pw + 2, ph + 2, U.Color(0.46, 0.34, 0.4, 1))
  require("UIBSTower/SpellPreview").draw(screen, session, recipe.id, px, top, pw, ph)
  if formula then
    screen:label("CorpseSpellFormula", screen:text("bookStudy"), right, y + 92, copyWidth, 44, 32, false, U.Color(0.96, 0.84, 0.59, 1))
    require("UIBSTower/Spellbook").sequence(screen, "StudyFormula", recipe, right, y + 157, 42, copyWidth)
  end
  screen:scrollText(session, "CorpseSpellBody", session.choiceDetail, right, y + offset, copyWidth, h - offset - 91, 31)
  screen:button("choice1", screen:text("continue"), x + w - 247, y + h - 82, 222, 58, 32, true)
end

function Early.altar(session, p, receipt)
  local w, screen, cfg = session.world, session.screen, session.data.config
  local s, t = w.state, w:shownTile(p)
  if t.kind ~= "altar" then
    return
  end
  local altar = cfg.vitality.altar
  local title = session.data:text("cfg.vitality.altar.name", altar.name)
  local body, choices
  if t.used then
    local rewards = rewardsText(screen, t)
    if receipt then
      title = screen:text("altarDone")
      body = screen:format("altarResult", {
        hp = s.hp,
        maxHp = w:maxHp(),
        rewards = rewards
      })
    else
      body = screen:text("altarSpent") .. "\n" .. rewards
    end
    choices = {
      {label = "leave"}
    }
  else
    local cost = math.ceil(s.hp / 2)
    local room = false
    for _, stat in ipairs({
      "maxHp",
      "atk",
      "def",
      "critChance"
    }) do
      local current = s[stat] or stat == "critChance" and cfg.vitality.initialCrit or math.max(cfg.vitality.initialHp, s.hp)
      if 0 < (cfg.distribution.rewards.altar[stat] or 0) and current < (stat == "critChance" and 100 or 9007199254740991) then
        room = true
      end
    end
    local reason = not room and "altarNoRewards" or s.hp <= 1 and "altarLow"
    body = session.data:text("cfg.objectText.altar.description", cfg.objectText.altar.description)
    choices = {
      {
        label = "confirmAltar",
        action = {kind = "sacrifice", p = p},
        disabled = not not reason
      },
      {label = "altarLeave"}
    }
    choices[1].rows = {
      {
        "altarCurrent",
        s.hp .. "\239\188\143" .. w:maxHp()
      },
      {
        "altarCost",
        screen:format("altarCostValue", {n = cost})
      },
      {
        "altarAfter",
        screen:format("altarAfterValue", {
          hp = s.hp - cost
        })
      }
    }
    choices[1].note = screen:text(reason or "altarDesc")
  end
  choices[1].altarTitle = title
  choices[1].summary = body
  session.choicePage, session.choiceDetail, session.choices, session.storyOffset = 1, body, choices, 0
  session:render()
end

local Widgets = require("UIBSTower/Widgets")

function Early.drawAltar(ui, s)
  local l, opt = ui.layout, Widgets.popup(ui)
  local list = s.choices
  local v = list[1]
  local pad, gap, meta, fs = opt.pad, opt.gap, opt.popupMetaSize, opt.popupBodySize
  local width = math.min(l.width - 2 * pad, math.max(opt.modalWidth, 28 * fs))
  local inner = width - 2 * pad
  local side = math.ceil(fs * 3)
  local textW = inner - side - 2 * gap
  
  local function height(text, w, size)
    local n = 0
    for line in (text .. "\n"):gmatch("(.-)\n") do
      n = n + math.max(1, math.ceil(ui:textWidth(line, size) / w))
    end
    return math.ceil(n * size * 1.5)
  end
  
  local titleH = math.max(opt.menuTouch, opt.popupTitleSize * 1.3)
  local headH = math.max(side, height(v.altarTitle, textW, fs) + height(v.summary, textW, meta) + gap)
  local rowH = fs * 2
  local quoteH = v.rows and 3 * rowH + height(v.note, inner, meta) + gap or 0
  local h = pad * 2 + titleH + headH + quoteH + gap * 6 + opt.footer
  local x, y = (l.width - width) / 2, (l.height - h) / 2
  local left, top = x + pad, y + pad
  ui:modalBackdrop("AltarShade", true)
  ui:popupCard("AltarPanel", x, y, width, h)
  ui:modalTitle("AltarTitle", v.altarTitle, left, top, inner, titleH, "choice0", 48)
  top = top + titleH + gap
  local iy = top + (headH - side) / 2
  if v.rows then
    local eye = ui.bank:lookup("sheet", "altar-eye")
    if eye then
      ui:flipbook("AltarEye", eye, 8, 12, s.data.config.vitality.altar.cycleMs, left, iy, side, side)
    end
  else
    local art = ui.bank:lookup("image", "loot-altarSpent")
    if art then
      ui:frame("AltarSpent", art, 0, 0, art.w, art.h, left, iy, side, side)
    end
  end
  local tx = left + inner - textW
  local nameH = Widgets.block(ui, "AltarName", v.altarTitle, tx, top, textW, fs, 1.3)
  Widgets.block(ui, "AltarSummary", v.summary, tx, top + nameH + gap, textW, meta, 1.4, U.Color(0.89, 0.8, 0.84, 1))
  top = top + headH + gap * 2
  ui:box("AltarRule", left, top, inner, 2, U.Color(0.39, 0.24, 0.3, 1))
  if v.rows then
    top = top + gap
    for i, row in ipairs(v.rows) do
      local valueW = ui:textWidth(row[2], fs) + 12
      ui:label("AltarKey" .. i, ui:text(row[1]), left, top, inner - valueW - gap, rowH, fs)
      local id = "AltarValue" .. i
      ui:label(id, row[2], left + inner - valueW, top, valueW, rowH, fs, false, i == 2 and U.Color(1, 0.65, 0.72, 1) or U.Color(1, 0.88, 0.75, 1))
      ui.nodes[id].graphic.alignment = U.TextAnchor.MiddleRight
      top = top + rowH
    end
    Widgets.block(ui, "AltarNote", v.note, left, top + gap, inner, meta, 1.4, U.Color(0.77, 0.64, 0.72, 1))
  end
  local right, fy = left + inner, y + h - pad - opt.footer
  for i = #list, 1, -1 do
    local c = list[i]
    local id, label = "choice" .. i, ui:text(c.label)
    local w = Widgets.footerWidth(ui, label, (inner - gap * (#list - 1)) / #list, opt)
    right = right - w
    if c.disabled then
      ui:card(id, right, fy, w, opt.footer, "button", false, true)
      ui:label(id .. "Label", label, right, fy, w, opt.footer, opt.popupActionSize, true, U.Color(0.65, 0.57, 0.61, 1))
    else
      ui:button(id, label, right, fy, w, opt.footer, opt.popupActionSize, false, nil, i == #list and "exit" or nil)
    end
    right = right - gap
  end
end

return Early
