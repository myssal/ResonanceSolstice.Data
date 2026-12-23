local Field = {}
local U = CS.UnityEngine
local Absorb = require("UIBSTower/StageAbsorption")
local Loot = require("UIBSTower/KaiserLoot")
local Altar = require("UIBSTower/AltarOffering")
local hero = require("UIBSTower/PickupFlight").hero
local floor, min, max = math.floor, math.min, math.max

local function round(n)
  return floor(n + 0.5)
end

local function center(p)
  return (p % 8 + 0.5) * 72, (floor(p / 8) + 0.5) * 72
end

local gems = {
  red = "soulAttack",
  blue = "soulGuard",
  yellow = "soulCrit"
}
local bursts = {
  soulFragment = "soulLife",
  potion = "flaskPickup"
}

function Field.pickup(s, p, event)
  local id = event.kind == "gem" and gems[event.color] or bursts[event.kind]
  if id then
    Absorb.start(s, p, id)
  end
  if event.kind == "potion" then
    Field.heal(s, p, event.gain)
  end
end

function Field.heal(s, p, amount, id)
  if not amount or amount <= 0 then
    return
  end
  local drink = id == "flaskDrink" and Absorb.start(s, p, id)
  if drink then
    drink.healAge = 0
  end
  s.healFx = {
    start = s.elapsedMs,
    amount = amount,
    p = p,
    spring = id == "springDrink",
    drink = drink,
    nodes = {}
  }
end

local function backstep(w, p)
  if w.state.pos ~= p then
    return 0, 0
  end
  local d = w.state.facing or {0, 1}
  for _, dir in ipairs({
    {
      -(d[1] or 0),
      -(d[2] or 1)
    },
    {0, -1},
    {1, 0},
    {0, 1},
    {-1, 0}
  }) do
    local x, y = p % 8 + dir[1], floor(p / 8) + dir[2]
    if 0 <= x and 0 <= y and x < 8 and y < 8 and w:tile(x + y * 8).kind == "empty" then
      return dir[1], dir[2]
    end
  end
  return 0, 0
end

function Field.open(s, a, kind, requestedAt)
  local cfg = s.data.config
  local dx, dy = backstep(s.world, a.p)
  if a.kind == "openRabbitChest" then
    kind = "rabbitChest"
  end
  s:stopInput()
  s.choices, s.inspected = nil, nil
  local span = cfg.pickupFx.chestLight
  local waiting = requestedAt and max(0, U.Time.realtimeSinceStartup - requestedAt) * 1000 or 0
  local start = s.elapsedMs - min(waiting, span * 0.09)
  s.openingChest = {
    p = a.p,
    kind = kind,
    dx = dx,
    dy = dy,
    span = span,
    start = start
  }
  s.sound:play("fxUnlock", (cfg.portSettings or {}).soundGains or s.data.catalog.portDefaults.soundGains.runtime_step_fxUnlock)
  s:render()
end

function Field.chestDrops(s, state)
  local chest = s.openingChest
  if not state or state.floor ~= s.world.state.floor then
    return
  end
  local floor = state.floors[state.floor + 1]
  if not floor then
    return
  end
  local reduced = s.params and s.params.reducedMotion
  for i, tile in ipairs(floor.grid) do
    local p = i - 1
    local t = tile.visit or tile
    local old = s.world:shownTile(p)
    if t.kind == "rabbitDrop" and (old.kind ~= t.kind or old.id ~= t.id) then
      local at = max(p == chest.p and chest.span * 0.32 or 0, s.elapsedMs - chest.start)
      chest.drops = chest.drops or {}
      chest.drops[#chest.drops + 1] = {
        p = chest.p,
        seat = p,
        tile = t,
        lootAt = at
      }
      chest.duration = max(chest.duration or chest.span, at + Loot.span(reduced))
    end
  end
end

function Field.receipt(s, p, r)
  local function pickup(kind, id)
    s.sound:pickup({kind = kind, id = id}, 1, s.data.config.interface.interaction.pickupVolume)
  end
  
  if 0 < (r.souls or 0) then
    Absorb.victory(s, p)
    pickup("currency")
  end
  for _, item in ipairs(r.items or {}) do
    pickup("supply", item.id)
  end
  if type(r.spell) == "string" then
    s.sound:ui("fxSkillLearn")
  end
  if type(r.equipment) == "string" then
    pickup("gear", r.equipment)
  end
end

local function sheet(ui, key, id, x, y, u, reduced)
  local tex = ui:sourceTexture("BSTower/art/spell-fx/event-" .. id)
  if not tex then
    return
  end
  local side = tex.width / 8
  local chest = id:sub(1, 10) == "chestLight"
  local count = tex.height / side * 8
  local still = id == "altarIris" and floor(count * 0.4) or id:find("chest") and 8 or 10
  local frame = reduced and still or min(count - 1, floor(u * count))
  local l = ui.layout
  local k = l.size / 576
  local sx, sy = frame % 8 * side, floor(frame / 8) * side
  if id == "altarIris" then
    Altar.image(ui, key, tex, round(x - side / 2), round(y - side / 2), side, side, sx, sy, false)
  else
    ui:image(key, tex, l.x + round(x - side / 2) * k, l.y + round(y - side / 2) * k, side * k, side * k, sx, sy, side, side)
  end
  local graphic = ui.nodes[key].graphic
  if chest then
    if not ui.fieldScreen then
      local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.Material))
      ui.fieldScreen = get(ResManager, "BSTower/art/scene-fx/SanctumBloom", ui.key, false)
    end
    graphic.material = ui.fieldScreen
  else
    local alpha = reduced and 0.72 or id == "dazed" and min(1, (1 - u) / 0.14) or 1
    graphic.color = U.Color(1, 1, 1, alpha)
  end
end

local light = {
  woodChest = "chestLightWood",
  sealedChest = "chestLightSealed"
}

function Field.chest(ui, s)
  local v = s.openingChest
  local reduced = s.params and s.params.reducedMotion
  local x, y = center(v.p)
  local l = ui.layout
  local k = l.size / 576
  local art = ui.bank:lookup("image", "loot-" .. v.kind)
  ui:boardMotion(v, function()
    local u = min(1, (s.elapsedMs - v.start) / v.span)
    local step = reduced and 34 or 42 * max(0, min(1, u / 0.22, (1 - u) / 0.19))
    if art and (not v.drops or u < 0.55) then
      local open = reduced and 0.8 or 1 - (1 - min(1, max(0, (u - 0.09) / 0.23))) ^ 3
      local lift, trim, split = round(open * 9), round(open * 4), round(art.h * 0.48)
      local left, seam = l.x + (x - 24) * k, l.y + (y - 1) * k
      ui:frame("VaultBase", art, 0, split, art.w, art.h - split, left, seam, 48 * k, 25 * k)
      if 0 < lift then
        ui:box("VaultGap", left + 7 * k, seam - lift * k, 34 * k, lift * k, U.Color(0.2784313725490196, 0.19607843137254902, 0.25882352941176473, 1))
        ui:box("VaultGold", left + 8 * k, seam - 2 * k, 32 * k, 2 * k, U.Color(0.8627450980392157, 0.5882352941176471, 0.24313725490196078, 1))
      end
      ui:frame("VaultLid", art, 0, 0, art.w, split, left, seam + (-23 - lift + trim) * k, 48 * k, (23 - trim) * k)
      sheet(ui, "VaultLight", light[v.kind] or "chestLight", x, y, u, reduced)
    end
    for _, drop in ipairs(v.drops or {}) do
      drop.age = s.elapsedMs - v.start
      local dx, dy, sx, sy = Loot.pose(s, drop.seat, drop)
      local shadow = ui.nodes["BoardShadow" .. drop.seat]
      if shadow and shadow.used then
        shadow.rect.anchoredPosition = U.Vector2(shadow.baseX + (sx or 0) * k, shadow.baseY - (sy or 0) * k)
      end
      if dx ~= false then
        local ms = ui.clock or 0
        local x, y = center(drop.seat)
        if dx == true then
          local height = ui.data.config.interface.sceneShadow.idleLiftPx
          dx, dy = 0, reduced and 0 or -round(2 + height * (1 - math.cos(ms * 2 * math.pi / 2400 + x * 0.037 + y * 0.018)))
        end
        local id = drop.tile.id
        local watch = id == "rabbitWatch"
        local key = watch and "VaultWatch" or "VaultPrize" .. drop.seat
        local half = watch and 23 or 24
        local size = 2 * half * k
        local left, top = l.x + (x + dx - half) * k, l.y + (y + dy - half + (watch and 1 or 0)) * k
        if not watch or not require("UIBSTower/Norden").item(ui, key, id, left, top, size, nil, nil, ms) then
          local sheet = not ui.data.config.loot.sprites[id] and not watch and ui.bank:lookup("sheet", "cut-" .. id)
          if sheet then
            local index = floor(ms % 2400 * 48 / 2400)
            local w, h = sheet.w / 8, sheet.h / 6
            ui:frame(key, sheet, index % 8 * w, floor(index / 8) * h, w, h, left, top, size, size)
          else
            local face = ui.bank:lookup("image", "loot-" .. id)
            if face then
              ui:frame(key, face, 0, 0, face.w, face.h, left, top, size, size)
            end
          end
        end
      end
    end
    ui:hero(s.world, nil, nil, nil, {
      facing = s.world.state.facing,
      ox = v.dx * step,
      oy = v.dy * step
    })
  end, v.p)
end

local healColor = {
  0.7254901960784313,
  0.996078431372549,
  0.7490196078431373
}

local function healNumber(ui, s, v, id, elapsed, x, y, area)
  if 900 <= elapsed then
    if ui.nodes[id] then
      ui.nodes[id].go:SetActive(false)
    end
    return
  end
  local anchor = {
    x = x,
    y = y,
    area = area,
    reduced = s.params and s.params.reducedMotion
  }
  require("UIBSTower/BattlePlayback").number(v, ui, id, "+" .. v.amount, v.p, elapsed / 900, healColor, 0, false, 0, anchor)
end

local function drinkPortrait(ui, s, v, left, top, height, size)
  local id, flip, sx, sy, w, h = require("UIBSTower/Board").hero(ui.data, {
    facing = {0, 1}
  }, 0, false)
  local tex = ui:texture(id)
  if not tex then
    return
  end
  local side = 160
  local k = size / side
  w, h = w or tex.width, h or tex.height
  local sole = id:sub(1, 5) == "grimm" and 76 or h - 2
  local x, y = left, top + (height - size) / 2
  ui:image("DrinkHero", tex, x + (80 - floor(w / 2)) * k, y + (114 - sole) * k, w * k, h * k, sx, sy, w, h, flip)
  v.portrait = v.portrait or Absorb.portrait(v.drink, side / 2)
  local film = require("UIBSTower/StageWriting").surface(ui, "DrinkMotes", side, side)
  ui:image("DrinkMotes", film.texture, x, y, size, size, 0, 0, side, side)
  
  local function paint()
    local t = (s.elapsedMs - v.start) / v.drink.span
    if 1 <= t then
      ui.nodes.DrinkHero.go:SetActive(false)
      ui.nodes.DrinkMotes.go:SetActive(false)
      return
    end
    film.reset()
    Absorb.paint(film.rect, v.portrait, t)
    film.upload()
  end
  
  paint()
  ui.animations[#ui.animations + 1] = paint
end

function Field.menuHeal(ui, s, x, y, w, titleX, titleY, titleHeight, titleSize)
  local v = s.healFx
  if v.drink and titleX then
    local side = titleSize * 1.5
    local left = titleX + ui:textWidth(ui:text("equipment"), titleSize) + titleSize * 0.4
    if left + side < x + w - 204 then
      drinkPortrait(ui, s, v, left, titleY, titleHeight, side)
    end
  end
  local area = {
    x = x + w - 48 - 152,
    y = y + 14,
    size = 576
  }
  
  local function paint()
    healNumber(ui, s, v, "MenuHeal", s.elapsedMs - v.start, 98, 78, area)
  end
  
  paint()
  ui.animations[#ui.animations + 1] = paint
end

function Field.boardHealNumber(ui, s, v, id, elapsed, x, y)
  local receipt = s.pickupGains and 72 <= y
  local dx = receipt and -12 or s.playback and -18 or 0
  healNumber(ui, s, v, id, elapsed, x + dx, y + (receipt and 49 or 0))
end

function Field.drink(ui, s, behind)
  local v = s.healFx
  if not v then
    return
  end
  local reduced = s.params and s.params.reducedMotion
  
  local function paint()
    local elapsed = s.elapsedMs - v.start
    local x, y = hero(s)
    if v.spring then
      local u = elapsed / s.data.config.pickupFx.springDrink
      if behind then
        local sx, sy = center(v.p)
        sheet(ui, "FountainGround", "springDrinkGround", sx, sy, u, reduced)
        sheet(ui, "FountainBack", "springDrinkBack", x, y, u, reduced)
      else
        sheet(ui, "FountainFront", "springDrink", x, y, u, reduced)
      end
    end
    if behind then
      return
    end
    Field.boardHealNumber(ui, s, v, "HealAmount", elapsed, x, y)
  end
  
  paint()
  ui.animations[#ui.animations + 1] = paint
end

function Field.daze(ui, s, key)
  local v = s[key]
  
  local function draw()
    local x, y = center(v.p)
    if key == "heroDaze" then
      x, y = hero(s)
    end
    sheet(ui, key, "dazed", x, y - 30, (s.elapsedMs - v.start) / s.data.config.pickupFx.dazed, s.params and s.params.reducedMotion)
  end
  
  draw()
  ui.animations[#ui.animations + 1] = draw
end

function Field.clearOffering(s)
  Altar.release(s.offering)
  s.offering = nil
end

function Field.offer(s, p, hpBefore)
  Field.clearOffering(s)
  s.offering = Altar.start(s.world, p, s.elapsedMs, s.data.config.pickupFx.altarOffer, s.params and s.params.reducedMotion)
  local state = s.world.state
  if hpBefore and hpBefore > state.hp then
    local x, y = center(p)
    local hx, hy = center(state.pos)
    local to = {x = hx, y = hy}
    local burst = require("UIBSTower/CombatBlood").emit({
      damage = hpBefore - state.hp
    })
    local ui = s.screen
    ui.hitBlood = ui.hitBlood or {}
    ui.hitBlood[#ui.hitBlood + 1] = {
      start = s.elapsedMs,
      floor = state.floor,
      run = s.record.runId,
      burst = burst,
      from = {x = x, y = y},
      anchor = to,
      to = to,
      floorY = hy + 34
    }
  end
  s.sound:play("fxOffering", 0.54)
  s:render()
end

function Field.drawOffering(ui, s)
  Altar.draw(ui, s, sheet)
end

function Field.step(s, ms)
  local v = s.offering
  if v then
    local elapsed = s.elapsedMs - v.start
    if not v.bloom and elapsed >= Altar.bloom * v.span then
      v.bloom = true
      s.sound:play("fxAltarBloom", 0.46)
    end
    if not v.receive and elapsed >= Altar.first * v.span then
      v.receive = true
      s.sound:play("fxAltarReceive", 0.58)
    end
    if elapsed >= v.duration then
      Field.clearOffering(s)
      require("UIBSTower/EarlyInteractions").altar(s, v.p, true)
    else
      s.screen:animate(ms / 1000)
    end
    s.sound:update()
    return true
  end
  local chest = s.openingChest
  if chest then
    if chest.reveal and s.elapsedMs - chest.start >= (chest.duration or chest.span) then
      s.openingChest = nil
      chest.reveal()
    else
      s.screen:animate(ms / 1000)
    end
    s.sound:update()
    return true
  end
  if s.heroDaze or s.foeDaze then
    local span = s.data.config.pickupFx.dazed
    local expired = false
    if s.foeDaze and span <= s.elapsedMs - s.foeDaze.start then
      s.foeDaze = nil
      expired = true
    end
    if s.heroDaze and span <= s.elapsedMs - s.heroDaze.start then
      s.heroDaze = nil
      expired = true
    end
    if expired then
      s:render()
    end
  end
  local v = s.healFx
  if v and v.drink then
    local elapsed = s.elapsedMs - v.start
    local age = min(elapsed, v.drink.healAge + 60)
    v.drink.healAge = age
    v.start = s.elapsedMs - age
  end
  if v and s.elapsedMs - v.start >= max(900, v.spring and s.data.config.pickupFx.springDrink or v.drink and v.drink.span or 0) then
    s.healFx = nil
    s:render()
  end
end

return Field
