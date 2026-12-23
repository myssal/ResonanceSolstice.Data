local Board = {}
local orders = {}

function Board.onGroundPlane(world, t)
  local kind = t.kind
  return world.floorLoot[kind] or world:isFixture(t) or kind == "down" or kind == "fallenHero" or kind == "karlLetter" or kind == "bloodWriting" or kind == "storyDiary" or kind == "bearDrop" or kind == "lievBear" or kind == "nordenWatch" or t.decoration == "memoryBear" or t.decoration == "greenBear" or t.decoration == "whiteBear" or t.decoration and t.decoration:sub(1, 5) == "court" and not world:isCourtProp(t)
end

function Board.waitingObject(f, session, p, shown)
  local t = f.grid[p + 1]
  if session and session.trainSeats and not session.menu then
    if p == session.world.state.pos then
      return true
    end
    for _, seat in ipairs(session.trainSeats) do
      if p == seat then
        return true
      end
      if session.data.catalog.scene.npcTalk[t.kind] and math.abs(p % 8 - seat % 8) + math.abs(p // 8 - seat // 8) == 1 then
        return true
      end
    end
  end
  if session and session.maidenBreak and session.maidenBreak.p == p then
    return not session.maidenBreak.released
  end
  if session and session.mimicReveal and session.mimicReveal.p == p then
    return true
  end
  if p == f.mabelSeat and (f.lastCue == "burst" or f.lastCue == "silence" or f.lastCue == "return") then
    return true
  end
  if t.twentySecondGuest and type(f.twentySecondVisit) == "table" and f.twentySecondVisit.phase ~= "done" then
    return true
  end
  return session and session.dollFlight and session.dollFlight.dest == p or t.twelfthGuest and not f.trainDone or session and session.dialogId == "firstEncounter" and session.opening and p == f.route[3] and shown.kind == "key"
end

function Board.layout(width, height, options)
  local scale = math.min(height / 1080, width / 1440)
  if scale <= 0 then
    return
  end
  local w, h = width / scale, 1080
  local inset = options.boardVerticalInset + 8
  local available = w - 2 * (options.edgeInset + options.columnGap)
  local frame = math.min(options.boardSize, h - 2 * inset, available - 2 * options.panelWidth * 0.68)
  local size = frame - 2
  return {
    scale = scale,
    width = w,
    height = h,
    offsetY = (height - h * scale) / 2,
    normalSize = size,
    boardTop = inset,
    size = size,
    x = (w - size) / 2,
    y = (h - size) / 2,
    side = (available - frame) / 2,
    left = options.edgeInset,
    right = (w + frame) / 2 + options.columnGap
  }
end

function Board.fullscreen(layout)
  layout.size = math.min(layout.width, layout.height * 0.98)
  layout.x = (layout.width - layout.size) / 2
  layout.y = (layout.height - layout.size) / 2
end

function Board.presentation(layout, config, story)
  local dialogue = math.max(config.interface.windows.dialogueHeight, 158 / layout.scale)
  layout.dialogueHeight = dialogue
  layout.storySide = layout.height - 24 - dialogue - config.interface.cinematic.cgGap - layout.boardTop
  layout.size = story and layout.storySide - 2 or layout.normalSize
  layout.x = (layout.width - layout.size) / 2
  layout.y = story and layout.boardTop + 1 or (layout.height - layout.size) / 2
end

local function order(depth, tone)
  local key = depth * 2 + tone
  if orders[key] then
    return orders[key]
  end
  local a, seed = {}, (key + 1) * 2246822507 & 4294967295
  for i = 1, 64 do
    a[i] = i - 1
  end
  for i = 64, 2, -1 do
    seed = seed * 1664525 + 1013904223 & 4294967295
    local j = 1 + math.floor(seed / 4294967296 * i)
    a[i], a[j] = a[j], a[i]
  end
  orders[key] = a
  return a
end

function Board.ground(p, depth, parlor)
  return Board.groundAt(p % 8, math.floor(p / 8), depth, parlor)
end

function Board.groundAt(x, y, depth, parlor)
  local tone, group = (x + y) % 2, y * 4 + math.floor(x / 2)
  local deep = 10 <= depth and not parlor
  local id
  if deep then
    id = tone == 1 and "deepFloorDark" or "deepFloorLight"
  else
    id = tone == 1 and "floorDark" or "floorLight"
  end
  local columns = deep and 16 or 8
  local frame = deep and order(depth, tone)[group % 64 + 1] or (group * 13 + depth * 11 + 7) % 32
  return id, frame % columns * 72, math.floor(frame / columns) * 72, 72, 72
end

local keys = {
  gold = "brassKey",
  blue = "keyBlue",
  blood = "keyBlood"
}
local gems = {
  red = "gemRed",
  blue = "gemBlue",
  yellow = "gemYellow"
}
local fixtures = {
  up = "magicGate",
  down = "stairsDown",
  door = "prisonGate",
  book = "holyBook",
  fallenHero = "grimmFallen",
  mabelRest = "mabel",
  campfire = "campCold"
}

function Board.returnStair(data, f)
  if f.library then
    return data.catalog.library.returnStair
  end
  local masonry = require("UIBSTower/Masonry")
  local art
  if f.terminalRoom == "arena" then
    art = "courtStair"
  elseif f.terminalRoom == "blood" or masonry.randomSanctum(f) then
    art = masonry.usesOssuary(f) and "ossuaryStair" or f.index % 2 == 1 and "sanctumStairGarnet" or "sanctumStairSlate"
  else
    return "stairsDown"
  end
  local sprites = data.config.loot.sprites or {}
  return not (not sprites.stairsDown or sprites[art]) and "stairsDown" or art
end

function Board.entity(tile, floor)
  local kind = tile.kind
  if kind == "wall" or kind == "empty" then
    return
  end
  if kind == "enemy" then
    if tile.type == "mimic" and not tile.revealed and not tile.drop and not tile.maxHp and not tile.firstSpent then
      return "sealedChest"
    end
    return tile.type
  end
  if kind == "key" then
    return keys[tile.color]
  end
  if kind == "gem" then
    return gems[tile.color]
  end
  if kind == "orb" then
    return "orb-" .. tile.element
  end
  if kind == "lever" then
    return floor.gateOpen and "leverOn" or "lever"
  end
  if (kind == "campfire" or kind == "down" and floor.index == 0) and floor.campLit then
    return "campfireLoop"
  end
  return fixtures[kind] or kind
end

function Board.battleFacing(from, target, fallback)
  if not target or target == from then
    return fallback
  end
  local dx, dy = target % 8 - from % 8, math.floor(target / 8) - math.floor(from / 8)
  return {
    math.max(-1, math.min(1, dx)),
    math.max(-1, math.min(1, dy))
  }
end

function Board.hero(data, state, frame, walking, room)
  local hero = data.config.heroes.active
  local facing = state.facing or {0, 1}
  local battle = state.activeBattle
  if type(battle) == "table" and battle.floor == state.floor and not battle.openingDialogue then
    facing = Board.battleFacing(state.pos, battle.p, facing)
  elseif room and room.eyeSeat and (room.lastCue == "frenzy" or room.lastCue == "wait" or room.lastCue == "hood" or room.lastCue == "hoodCall") then
    facing = Board.battleFacing(state.pos, room.eyeSeat, facing)
  end
  local view = 0 > facing[2] and "Back" or 0 < facing[2] and "Front" or "Side"
  if hero == "conductor" then
    local pose = frame == 0 and walking and view ~= "Side" and "Step0" or tostring(frame)
    return hero .. view .. pose, 0 < facing[1]
  end
  return "grimm" .. view, 0 < facing[1], 8 + frame % 4 * 80, 44 + math.floor(frame / 4) * 130, 64, 80
end

local contactColumns = {
  grimmFront = 0,
  grimmBack = 64,
  grimmSide = 128
}
local contactRows = {
  dreamFall = 1,
  everNight = 1,
  lucidDream = 1,
  stormDischarge = 2,
  stormRings = 2,
  quillSickle = 3,
  bloodBriar = 1,
  bloodCrown = 1,
  bloodSpine = 1,
  oniFlash = 1,
  dissolvingCloud = 6,
  anchorSlam = 5,
  bodyCrash = 5,
  boneCut = 5,
  burst = 5,
  cinderSpit = 5,
  cleave = 5,
  dive = 5,
  emberKnife = 5,
  eyeBolt = 5,
  frostNeedle = 5,
  infernalClaw = 5,
  jackCarve = 5,
  jackSpin = 5,
  jackThroat = 5,
  kaiserClaw = 5,
  mirandaAxe = 5,
  mistCuts = 5,
  owlFlame = 5,
  owlKnife = 5,
  owlTongue = 5,
  owlWhip = 5,
  prismBloom = 5,
  rake = 5,
  royalScythe = 5,
  sandBreach = 5,
  spit = 5,
  tendrilThrust = 5,
  tideSickle = 5,
  voltBurst = 5,
  warKatana = 5,
  wardBash = 5,
  wireThrust = 5,
  goatLaugh = 6,
  torrent = 7,
  avalon = 8
}

function Board.grimmContact(screen, id, art, texture, sx, sy)
  if art ~= "soulRam" and art ~= "kaiserBreath" then
    local sheet = screen:sourceTexture("BSTower/art/scene-fx/grimm-contact")
    if sheet then
      return sheet, contactColumns[id], (contactRows[art] or 0) * 80
    end
  end
  return texture, sx, sy
end

function Board.cell(layout, x, y)
  local col = math.floor((x - layout.x) * 8 / layout.size)
  local row = math.floor((y - layout.y) * 8 / layout.size)
  if 0 <= col and 0 <= row and col < 8 and row < 8 then
    return row * 8 + col
  end
end

return Board
