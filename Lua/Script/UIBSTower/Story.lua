local Story = {}
local Sound = require("BSTower/Sound")
local Film = require("UIBSTower/StoryFilm")
local Data = require("BSTower/Data")
local Stage = require("UIBSTower/StageStory")
local Flight = require("UIBSTower/LievFlight")
local Stock = require("BSTower/WorldStock")
local trainDialogues = {
  [5] = "sixthTrain",
  [8] = "ninthTrain",
  [11] = "twelfthTrain",
  [17] = "eighteenthTrain",
  [18] = "nineteenthTrain",
  [19] = "twentiethTrain",
  [20] = "twentyFirstTrain"
}
local fairyPages = {
  lievSixteen = true,
  lievBarrier = true,
  lievSeventeen = true,
  lievEighteen = true,
  lievTwentyThree = true,
  lievTwentyFour = true,
  lievAfterGoat = true
}
local fairyBeats = {
  lievDeparture = true,
  wineStrike = true,
  wineExit = true,
  goatArrival = true,
  goatDeparture = true
}

function Story.nordenMotion(beat)
  return beat and (beat.id == "nordenArrival" or beat.id == "nordenDeparture")
end

function Story.presentationDelta(session, ms)
  if Story.nordenMotion(session.storyBeat) then
    if session.storyBeat.firstFrame then
      return 0
    end
    return math.min(50, ms)
  end
  if session.trainIntro or session.dialogId == "sixthTrain" and session.storyPage == 0 or fairyPages[session.dialogId] or session.storyBeat and fairyBeats[session.storyBeat.id] then
    return math.min(60, ms)
  end
  return ms
end

function Story.canSkipTrain(session)
  local id = session.dialogId
  return session.opening and not session.trainIntro and (id == "sixthTrain" or id == "ninthTrain" or id == "eighteenthTrain" or id == "nineteenthTrain")
end

local function partNumber(part, numerals)
  local digits = {}
  for _, cp in utf8.codes(numerals) do
    digits[#digits + 1] = utf8.char(cp)
  end
  if #digits == 10 then
    return tostring(part)
  end
  if part < 10 then
    return digits[part + 1]
  end
  if 100 <= part then
    return tostring(part)
  end
  local tens, ones = math.floor(part / 10), part % 10
  return (tens == 1 and "" or digits[tens + 1]) .. digits[11] .. (ones == 0 and "" or digits[ones + 1])
end

function Story.sidebarReview(config, t)
  if not t then
    return
  end
  local id = t.nordenHole and t.holeRead and "nordenHole11" or t.decoration == "mabelTrace" and t.traceRead and (t.traceId or "mabelTrace23") or t.kind == "bloodWriting" and t.writingRead and (t.fragment or "grimmWill1")
  if id == "mabelTraceLast" and config.investigationRevisit[id] == nil then
    return id
  end
  if id and config.investigationRevisit[id] == "sidebar" then
    return id
  end
end

function Story.canSkipGuest(s)
  if not s.world or s.menu or s.status or s.clueReading then
    return false
  end
  local depth = s.world.state.floor
  if depth == 23 or depth == 24 then
    return Stage.canSkip(s)
  end
  local beat = s.storyBeat and s.storyBeat.id
  if depth == 21 then
    return s.opening and s.dialogId == "mabelTwentyTwo" or beat == "mabelDeparture"
  end
  return depth == 22 and (s.opening and (s.dialogId == "mabelTwentyThree" or s.dialogId == "lievTwentyThree") or beat == "wineStrike" or beat == "wineExit")
end

function Story.clue(data, screen, id)
  local cfg = data.config
  local entry = cfg.clues[id]
  local lines = cfg.dialogues[id]
  if not lines and id == "mabelTraceLast" then
    lines = {
      {textId = "line1"}
    }
  end
  if not lines then
    return
  end
  local copy = {}
  for i, line in ipairs(lines) do
    copy[i] = screen:named(data:text("cfg.dialogues." .. id .. "." .. line.textId .. ".text", line.text))
  end
  local body = table.concat(copy, "\n")
  if not entry then
    local trace = id == "mabelTrace23" or id == "mabelTraceLast"
    local title = id == "nordenHole11" and screen:text("nordenHoleTitle") or trace and screen:text("mabelTraceTitle") or screen:name("bloodWriting")
    return {
      title = title,
      body = body,
      compact = trace
    }
  end
  local part = 1
  for otherId, other in pairs(cfg.clues) do
    if other.category == entry.category and (other.floor < entry.floor or other.floor == entry.floor and id > otherId) then
      part = part + 1
    end
  end
  local scene = data.catalog.scene
  return {
    title = screen:format("clueTitle", {
      series = screen:text(entry.category),
      n = partNumber(part, screen:text("cluePartNumerals"))
    }),
    body = body,
    art = scene.clueIcons[entry.category],
    author = scene.clueAuthors[entry.author]
  }
end

function Story.challengeTarget(world, p)
  local anchor = world:anchor(p)
  local t = world:tile(anchor)
  if not t or t.kind ~= "enemy" or t.portalChallenge or t.ashTrial then
    return
  end
  local battle = world.state.activeBattle
  if world.state.dead or battle and battle ~= Data.null then
    return
  end
  local monster = world.data.config.monsters[t.type]
  local moves = monster and monster.bossMoves
  if not t.guardian and not t.prisonLord and not t.exit and (type(moves) ~= "table" or moves == Data.null) then
    return
  end
  if world:contactCell(anchor) or Stage.maryApproach(world, anchor) then
    return anchor
  end
end

function Story.challengeChoice(choices)
  if not choices or not choices[1] then
    return
  end
  if choices[1].challenge or choices[1].prisonWarning then
    return choices[1]
  end
  if choices[2] and choices[2].challenge then
    return choices[2]
  end
end

function Story.clueChoice(screen, t, p)
  if t.kind == "fallenHero" or t.kind == "karlLetter" then
    return {
      label = "searchCorpse",
      action = {
        kind = "searchCorpse",
        p = p
      }
    }
  elseif t.kind == "bloodWriting" or t.kind == "storyDiary" and t.fragment then
    return {
      label = "clueInspect",
      action = {
        kind = "inspectClue",
        p = p
      }
    }
  end
end

function Story.books(data, world, p)
  return Stock.bookChoices(data, world, p)
end

local portraitFilms = {
  ["loot-abyssEye"] = {
    scale = 0.82,
    columns = 48,
    cycle = 2400,
    layers = {
      {
        sheet = "body-abyssEye",
        rows = 1
      },
      {
        sheet = "body-abyssEye-face",
        rows = 7
      }
    }
  }
}

local function paintPortraitFilm(screen, id, film, x, y, size)
  local textures = {}
  for i, layer in ipairs(film.layers) do
    textures[i] = screen.bank:lookup("sheet", layer.sheet)
    if not textures[i] then
      return false
    end
  end
  local k = size * film.scale / 180
  local step = film.cycle / film.columns
  
  local function clock()
    return (math.floor((screen.clock or 0) % film.cycle / step) + 0.5) * step
  end
  
  for i, layer in ipairs(film.layers) do
    local image = textures[i]
    local w, h = image.w / film.columns * k, image.h / layer.rows * k
    screen:flipbook(id .. "Layer" .. i, image, film.columns, layer.rows, film.cycle * layer.rows, x + (size - w) / 2, y + (size - h) / 2, w, h, false, (layer.row or 0) * film.columns, nil, clock)
  end
  return true
end

function Story.face(screen, author, id, x, y, size)
  if not author then
    return
  end
  local film = portraitFilms[author.portrait]
  if film and paintPortraitFilm(screen, id, film, x, y, size) then
    return
  end
  local image = screen.bank:lookup("image", author.portrait)
  if not image then
    return
  end
  if author.animated then
    screen:flipbook(id, image, 8, 6, author.cycle, x, y, size, size)
    return
  end
  local face = author.face or {
    0,
    0,
    image.w,
    image.h
  }
  local w, h = face[3], face[4]
  if author.owl then
    local height = size * 150 / 180
    local width = height * w / h
    screen:frame(id, image, face[1], face[2], w, h, x + (size - width) / 2, y + size * 22 / 180, width, height)
    return
  end
  local side = math.max(w, h)
  screen:frame(id, image, face[1], face[2], w, h, x + math.floor((side - w) / 2) * size / side, y + math.floor((side - h) / 2) * size / side, w * size / side, h * size / side)
end

function Story.cluePortrait(screen, author, id, x, y, side, body)
  if not author then
    return
  end
  local color = CS.UnityEngine.Color
  screen:box(id .. "Edge", x, y, side, side, color(0.5686274509803921, 0.3764705882352941, 0.44313725490196076, 1))
  screen:box(id .. "Portrait", x + 2, y + 2, side - 4, side - 4, color(0.18823529411764706, 0.1411764705882353, 0.19607843137254902, 1))
  local inset = 2 + (author.face and 0.14 * body or 0)
  Story.face(screen, author, id .. "Face", x + inset, y + inset, side - 2 * inset)
end

function Story.clueIcon(screen, id, art, x, y, side)
  local icon = art and screen.bank:lookup("image", art)
  if not icon then
    return false
  end
  local scale = math.min(side / icon.w, side / icon.h)
  if art == "memoryBear" or art == "greenBear" then
    scale = scale * 1.3
  end
  local w, h = icon.w * scale, icon.h * scale
  screen:frame(id, icon, 0, 0, icon.w, icon.h, x + (side - w) / 2, y + (side - h) / 2, w, h)
  return true
end

local function receiptRows(ui, rows, w, em, draw)
  local Widgets = require("UIBSTower/Widgets")
  local Hud = require("UIBSTower/ExploreHud")
  local side, gap = 1.75 * em, 0.35 * em
  local top = 0
  for i, row in ipairs(rows) do
    local left = row.art and side + 0.45 * em or 0
    local id = draw and "LootText" .. i or "LootMeasure"
    local lines = Widgets.block(ui, id, row.text, left, top, w - left, em, 1.4, nil, false, "reading")
    local height = math.max(row.art and side or 0, lines)
    if draw then
      ui.nodes[id].rect.anchoredPosition = CS.UnityEngine.Vector2(left, -top - (height - lines) / 2)
      if row.art then
        Hud.icon(ui, "LootIcon" .. i, row.art, 0, top + (height - side) / 2, side, side)
      end
    else
      ui.nodes[id].go:SetActive(false)
    end
    top = top + height + gap
  end
  return top - gap
end

local function drawReading(screen, entry, session, controls)
  local Widgets = require("UIBSTower/Widgets")
  local l = screen.layout
  local em, title = controls.popupBodySize, controls.popupTitleSize
  local inset, gap, close, w = math.max(36, 14 / l.scale) + 3, 0.35 * em, controls.menuTouch
  if entry.author then
    w = math.min((l.width - 60) * 0.78, 38 * em)
  elseif entry.compact then
    w = math.min(l.width - 60, math.max(controls.modalWidth, 346 / l.scale))
    gap = math.max(18, 8 / l.scale)
  else
    inset, gap, close = 3 + math.max(22, 9 / l.scale), 12, math.max(48, 44 / l.scale)
    local button = math.min(screen.data.config.interface.interaction.choiceWidth, l.size * 0.48) - 30
    w = math.min(l.width - 60, math.max(23 * em, 2 * (button + inset - 3) + 14, 410 / l.scale))
  end
  local side = entry.author and math.min((w - 2 * inset) * 0.2, 4.6 * em) or 0
  local left = inset + (entry.author and side + 0.8 * em or 0)
  local textW = w - left - inset
  local iconSize = entry.art and 1.35 * title or 0
  local indent = entry.art and iconSize + 0.28 * title or 0
  local lineHeight = 1.4
  local wanted
  if entry.rows then
    wanted = receiptRows(screen, entry.rows, textW, em, false)
  else
    local measure = Widgets.block(screen, "ClueMeasure", entry.body, 0, 0, textW, em, lineHeight, nil, false, "reading")
    if screen.nodes.ClueMeasure then
      screen.nodes.ClueMeasure.go:SetActive(false)
    end
    wanted = math.max(1, math.floor(measure / (lineHeight * em) + 0.5)) * lineHeight * em
  end
  local titleW = textW - indent - close - 8
  local titleH = Widgets.block(screen, "ClueHeadingMeasure", entry.title, 0, -4096, titleW, title, 1.2)
  if screen.nodes.ClueHeadingMeasure then
    screen.nodes.ClueHeadingMeasure.go:SetActive(false)
  end
  local head = math.max(close, iconSize, titleH)
  local fixed = 2 * inset + head + controls.footer + 2 * gap
  local h = math.min(l.height - 60, math.max(side + 2 * inset, fixed) + wanted)
  local air = math.max(0, h - fixed - wanted) / 2
  local x, y = (l.width - w) / 2, (l.height - h) / 2
  local top = y + inset
  local tx = x + left
  screen:popupCard("ClueReading", x, y, w, h, nil, entry)
  Story.cluePortrait(screen, entry.author, "ClueAuthor", x + inset, top, side, em)
  Story.clueIcon(screen, "ClueIcon", entry.art, tx, top + (head + air - iconSize) / 2, iconSize)
  screen:modalTitle("ClueTitle", entry.title, tx + indent, top, textW - indent, head + air, "clueClose", close, nil, 0)
  local heading = screen.nodes.ClueTitle.graphic
  if entry.author then
    heading.color = CS.UnityEngine.Color(0.8980392156862745, 0.7411764705882353, 0.796078431372549, 1)
  end
  heading.lineSpacing = Widgets.leading(screen, heading.font, 1.2)
  local bodyY = top + head + air + gap
  local height = h - fixed - 2 * air
  if entry.rows then
    Widgets.viewport(screen, "LootClip", tx, bodyY, textW, height, function()
      screen:box("LootContent", 0, 0, textW, wanted, CS.UnityEngine.Color(0, 0, 0, 0))
      local node = screen.nodes.LootContent
      screen.clipParent = node.rect
      receiptRows(screen, entry.rows, textW, em, true)
      screen.storyTextRegion = {
        node = node,
        width = textW,
        height = wanted,
        range = math.max(0, wanted - height)
      }
      screen:scrollStory(session, 0)
    end)
    screen.hits[#screen.hits + 1] = {
      id = "storyScroll",
      x = tx,
      y = bodyY,
      w = textW,
      h = height
    }
  else
    screen:scrollText(session, "ClueBody", entry.body, tx, bodyY, textW, height, em, nil, lineHeight)
  end
  Widgets.footer(screen, "next", screen:text("leave"), x + w - inset, bodyY + height + gap, textW, controls, session, "exit")
end

function Story.reading(screen, entry, session)
  drawReading(screen, entry, session, require("UIBSTower/Widgets").popup(screen))
end

function Story.lesson(session, awaitingOrb, beat)
  local lesson = session.world.state.firstOrbLesson
  local seat = lesson.seat
  if (lesson.page or 0) == 0 and type(seat) == "number" and session.world.state.floor == 0 then
    if beat and beat.id == "liviaArrival" and beat.seat == seat then
      session.storyBeat = beat
      return
    end
    if awaitingOrb then
      local cfg = session.data.config
      local reduced = session.params.reducedMotion
      local cue = cfg.cinematics.livia
      session.storyBeat = {
        id = "liviaArrival",
        seat = seat,
        age = 0,
        firstFrame = true,
        reduced = reduced,
        span = reduced and cue.reducedMs or cfg.loot.livia.resonanceMs
      }
      session.sound:play(cue.leadSound, cue.gain)
      return
    end
  end
  session.dialogId, session.nextAction = "liviaFirst", "lessonNext"
  session.storyPage = lesson.page or 0
  local lines = session.data.config.dialogues.liviaFirst
  session.opening = lines[math.min(#lines, session.storyPage + 1)]
end

local liviaArrival = {
  w = 192,
  h = 224,
  count = 126,
  film = "BSTower/art/scene-fx/livia-arrival.bytes"
}
local liviaReduced = {
  w = 192,
  h = 224,
  count = 24,
  film = "BSTower/art/scene-fx/livia-reduced.bytes"
}

function Story.drawLesson(screen, beat, key, x, y, k)
  local clip = beat.reduced and liviaReduced or liviaArrival
  
  local function paint()
    local ms = beat.age / math.max(1, beat.span) * clip.count * 1000 / 60
    Film.draw(screen, key, clip, ms, x + 36 * k, y + 36 * k, k, 96, 142, false, screen.layout)
  end
  
  screen.animations[#screen.animations + 1] = paint
  paint()
  return true
end

function Story.restore(session, page, previous, sameRun)
  session.trainSeats = nil
  local world = session.world
  local floor, s = world:floor(), world.state
  local prior = sameRun and previous and previous.floor == s.floor and previous.floors[s.floor + 1]
  if not prior then
    session.lievEntryAt = nil
    session.fairy = nil
    session.lievCue = nil
  end
  if s.dead then
    return
  end
  local cfg = session.data.config.cinematics
  
  local function beat(id, span, sound, gain)
    session.storyBeat = {
      id = id,
      age = 0,
      span = span
    }
    if id == "seventhPain" or id == "trainFlash" or Story.nordenMotion(session.storyBeat) then
      session.storyBeat.firstFrame = true
    end
    if sound then
      session.sound:play(sound, gain)
    end
  end
  
  if Stage.restore(session, page, beat, sameRun and previous) or session.battle then
    return
  end
  if s.lievWaiting then
    require("BSTower/RunActions").resumeLiev(world)
  end
  local riding = type(floor.trainPage) == "number" and not floor.trainDone
  local greeting = s.npcGreeting
  if type(greeting) == "table" and greeting.id then
    local t = world:interactionTile(greeting.p)
    local profile = session.data.catalog.scene.npcTalk[t.kind]
    local lines = session.data.config.dialogues[greeting.id] or session.data.config.dialoguePages[greeting.id]
    page(greeting.id, greeting.page, "storyNext")
    session.opening = lines[greeting.page + 1]
    session.storySpeaker = t.kind == "mabelRest" and "mabel" or t.kind
    session.storyPortrait = (t.kind == "polarBear" or t.kind == "whiteCrow") and t.kind or t.eighthGuest and "finia" or profile and profile.art
    return
  end
  if type(s.campConversation) == "table" and s.campConversation.id then
    local visit = s.campConversation
    if visit.id == "parlorGreeting" then
      page("campTalk", 0, "storyNext")
      session.opening, session.storySpeaker = {
        textId = "parlorGreeting",
        text = session.screen:text("parlorGreeting")
      }, "mabel"
      return
    end
    local rows = visit.id == "campTalk" and session.data.config.dialoguePages.campTalk or session.data.config.dialogues[visit.id]
    local visible = 0
    for index, line in ipairs(rows) do
      if visit.id ~= "campTalk" or line.depth == visit.depth then
        if visible == visit.page then
          page(visit.id, index - 1, "storyNext")
          session.opening, session.storySpeaker = line, "mabel"
          return
        end
        visible = visible + 1
      end
    end
  end
  if s.floor == 21 and type(floor.twentySecondVisit) == "table" then
    local v = floor.twentySecondVisit
    if v.phase == "talk" then
      page("mabelTwentyTwo", v.page, "storyNext")
    elseif v.phase == "departure" then
      local live = previous and previous.floor == 21 and previous.floors[22].twentySecondVisit
      local animate = type(live) == "table" and live.phase == "talk"
      beat("mabelDeparture", animate and cfg.mabelTen.exitMs or 0, animate and cfg.mabelTen.exitSound, cfg.mabelTen.gain)
    end
  elseif s.floor == 22 and type(floor.wineStory) == "table" then
    local v = floor.wineStory
    if v.phase == "wine" or v.phase == "fairy" then
      page(v.phase == "wine" and "mabelTwentyThree" or "lievTwentyThree", v.page, "storyNext")
      local prior = previous and previous.floor == 22 and previous.floors[23].wineStory
      local priorId = type(prior) == "table" and (prior.phase == "wine" and "mabelTwentyThree" or prior.phase == "fairy" and "lievTwentyThree")
      local priorRow = priorId and session.data.config.dialogues[priorId][(prior.page or 0) + 1]
      local cg = session.opening and session.opening.cg
      if cg and (not priorRow or priorRow.cg ~= cg or prior.phase ~= v.phase) then
        session.sound:play("fxMabelFilmLow", 0.45)
      end
    elseif v.phase == "strike" or v.phase == "exit" then
      local prev = previous and previous.floor == 22 and previous.floors[23].wineStory
      local live = type(prev) == "table" and (v.phase == "strike" and prev.phase == "wine" or v.phase == "exit" and prev.phase == "fairy")
      if v.phase == "exit" then
        Flight.depart(session, beat, "wineExit", live)
      else
        local c = cfg.wineAmbush
        local charge = 310 + c.flightMs + 2260 + 240
        local release = charge + c.chargeMs
        local hit = release + c.castMs
        beat("wineStrike", live and hit + 1380 or 0)
        if live then
          session.storyBeat.hitAt = hit
          session:cue(255, c.flightSound, 0.51)
          session:cue(charge, c.chargeSound, 0.55)
          session:cue(release, c.castSound, 0.66)
          session:cue(hit, c.deathSound, 0.83)
          session:cue(hit + 345, c.fallSound, 0.54)
        end
      end
    end
  elseif not riding and type(s.lievBarrier) == "table" and s.lievBarrier.kind then
    if prior and not previous.lievBarrier and (s.lievBarrier.page or 0) == 0 then
      session.lievEntryAt = session.elapsedMs
    end
    page("lievBarrier", s.lievBarrier.page, "storyNext")
    session.storySpeaker = "liev"
  elseif not riding and s.lievReunion == true then
    if sameRun and previous and not previous.lievReunion then
      session.lievEntryAt = session.elapsedMs
      session.fairy = nil
    end
    for i, line in ipairs(session.data.config.dialogues.lievSixteen) do
      if line.cue == "follow" then
        page("lievSixteen", i - 1, "storyNext")
        session.storySpeaker = "liev"
        break
      end
    end
  elseif s.floor == 6 then
    local v = floor.owlDeparture
    if type(v) == "table" then
      if v.stage == "jealous" or v.stage == "exit" then
        page(v.stage == "jealous" and "owlSevenJealous" or "owlSevenExit", v.page, "storyNext")
        session.storySpeaker = "owl"
      elseif v.stage == "walk" then
        beat("owlWalk", (#v.route - 1) * cfg.seventh.stepMs)
      elseif v.stage == "portal" then
        beat("owlPortal", cfg.seventh.portalMs, cfg.seventh.portalSound, cfg.seventh.portalGain)
      end
    elseif floor.owlDeparted and sameRun and previous and previous.floor == 6 then
      local prior = previous.floors[7].owlDeparture
      if type(prior) == "table" and prior.stage == "portal" then
        require("UIBSTower/OwlRetreat").reward(session, prior)
      end
    elseif not floor.seventhPainSeen then
      beat("seventhPain", cfg.seventh.painMs)
      require("UIBSTower/Finia").signal(session, cfg.seventh)
    end
  elseif s.floor == 7 and type(floor.eighthVisit) == "table" then
    local v = floor.eighthVisit
    if v.phase == "intro" or v.phase == "leave" then
      page(v.phase == "intro" and "finiaEight" or "finiaEightLeave", v.page, "storyNext")
      require("UIBSTower/Finia").startShift(session, sameRun and previous)
    elseif v.phase == "arrival" then
      beat("finiaArrival", cfg.finiaEight.introMs, cfg.finiaEight.arrivalSound, cfg.finiaEight.arrivalGain)
    elseif v.phase == "call" then
      beat("finiaCall", cfg.finiaEight.callMs)
    end
  elseif type(floor.trainPage) == "number" and not floor.trainDone and trainDialogues[s.floor] then
    local id = trainDialogues[s.floor]
    local blackout = id == "twentiethTrain" or id == "twentyFirstTrain"
    if blackout then
      session.trainSeats = {}
    end
    if id == "eighteenthTrain" or id == "nineteenthTrain" then
      local seats = {}
      for i, p in ipairs(floor.trainSeats or {}) do
        seats[i] = p == s.pos and floor.route[2] or p
      end
      if #seats == 2 and seats[1] % 8 > seats[2] % 8 then
        seats[1], seats[2] = seats[2], seats[1]
      end
      session.trainSeats = seats
    end
    if id ~= "sixthTrain" and floor.trainPage == 0 and not floor.trainReturning and (not floor.trainKarl or sameRun and previous and previous.floor ~= s.floor) then
      local facing = s.facing or {1, 0}
      local view = 0 > facing[2] and "Back" or 0 < facing[2] and "Front" or facing[1] > 0 and "Right" or "Left"
      session.trainIntro = require("UIBSTower/StoryFilm").open(session.screen, "finia-shifts")[session.data.config.heroes.active .. view .. "toKarl"]
    end
    if floor.trainReturning then
      session.dialogId = id
      beat("trainReturn", cfg[id].returnMs + (cfg[id].vanishMs or 0))
      if blackout and cfg[id].exitSound and sameRun and previous and previous.floor == s.floor and not previous.floors[s.floor + 1].trainReturning then
        session.sound:play(cfg[id].exitSound, require("UIBSTower/TrainInk").gain(session, "beginTrainMemory_sound"))
      end
    else
      page(id, floor.trainPage, "storyNext")
      local prior = sameRun and previous and previous.floor == s.floor and previous.floors[s.floor + 1]
      if not blackout and session.opening and (not prior or prior.trainPage ~= floor.trainPage) then
        local gains = (session.data.config.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
        session.sound:play("cursor", gains.runtime_lineChanged_cursor)
      end
      if blackout and session.opening then
        require("UIBSTower/TrainInk").restore(session, Story.linePrefix, beat)
      elseif id == "nineteenthTrain" and session.opening and session.opening.cue == "flash" then
        beat("trainFlash", cfg[id].flashMs)
      end
    end
  elseif (s.floor == 19 or s.floor == 20) and floor.trainDiaryDropped and sameRun and previous and previous.floor == s.floor and previous.floors[s.floor + 1].trainReturning then
    session.sound:ui("fxBookPage", require("UIBSTower/TrainInk").gain(session, "updateSixthVisit_fxBookPage"))
  elseif s.floor == 9 and type(floor.tenthVisit) == "table" and floor.tenthVisit.phase ~= "done" then
    local visit = floor.tenthVisit
    if visit.phase == "talk" then
      page("mabelTen", visit.page, "storyNext")
    elseif visit.phase == "arrival" then
      beat("mabelArrival", cfg.mabelTen.enterMs, cfg.mabelTen.enterSound, cfg.mabelTen.gain)
    elseif visit.phase == "departure" then
      beat("mabelDeparture", cfg.mabelTen.exitMs, cfg.mabelTen.exitSound, cfg.mabelTen.gain)
    end
  elseif s.floor == 10 and (floor.nordenPlaced or type(floor.nordenPage) == "number") and not floor.nordenDone then
    local c, n = cfg.nordenVisit, session.data.config.loot.norden
    if floor.nordenPhase == "departure" then
      beat("nordenDeparture", math.max(n.fadeMs, c.dropAt * n.fadeMs + c.fallMs + c.settleMs))
      session:cue(0.1 * n.fadeMs, c.travelSound, c.travelGain)
      session:cue(0.58 * n.fadeMs, c.burrowSound, c.burrowGain)
      session:cue(c.dropAt * n.fadeMs + c.fallMs, c.landSound, c.landGain)
    elseif type(floor.nordenPage) == "number" then
      page("nordenVisit", floor.nordenPage, "storyNext")
      session.storySpeaker = "norden"
    else
      beat("nordenArrival", c.sinkAtMs + n.sinkMs + c.talkDelayMs)
      session:cue(c.sinkAtMs, c.sinkSound, c.sinkGain)
      session:cue(c.sinkAtMs + c.sealAt * n.sinkMs, c.sealSound, c.sealGain)
    end
  elseif s.floor == 12 then
    local seat = world:thirteenthVisitSeat()
    if seat then
      world:faceContact(seat)
      page("mabelThirteen", floor.thirteenthPage or 0, "storyNext")
    end
  elseif (s.floor == 15 or s.floor == 16) and s.floors[18] and s.floors[18].lievFarewellDone then
    return
  elseif s.floor == 15 and floor.lievIntro and not s.lievJoined then
    local oldRoom = sameRun and previous and previous.floors[s.floor + 1]
    local arriving = oldRoom and (not oldRoom.lievIntro or type(oldRoom.lievPage) ~= "number" or prior and (previous.activeBattle or previous.pendingChestReward or previous.pendingBossStory))
    if (floor.lievPage or 0) == 0 and (type(floor.lievPage) ~= "number" or arriving) then
      session.lievEntryAt = session.elapsedMs
      session.fairy = nil
    end
    page("lievSixteen", floor.lievPage, "storyNext")
    session.storySpeaker = "liev"
  elseif s.floor == 16 and floor.lievQuestionPending and not floor.lievQuestionDone then
    page("lievSeventeen", floor.lievPage, "storyNext")
    session.storySpeaker = "liev"
  elseif s.floor == 17 and floor.lievFarewellPending and not floor.lievFarewellDone then
    if floor.lievLeaving then
      Flight.depart(session, beat, "lievDeparture", true)
    else
      page("lievEighteen", floor.lievPage, "storyNext")
      session.storySpeaker = "liev"
    end
  end
end

function Story.linePrefix(data, id, line)
  local source = data.config.dialogues[id] and "cfg.dialogues." or "cfg.dialoguePages."
  return source .. id .. "." .. line.textId .. "."
end

function Story.lineText(screen, id, line)
  if not line.textId or not id then
    return screen:named(line.text or "")
  end
  return screen:named(screen.data:text(Story.linePrefix(screen.data, id, line) .. "text", line.text))
end

local function boundaries(text)
  local ends = {0}
  for i, cp in utf8.codes(text) do
    if 65535 < cp then
      ends[#ends + 1] = i - 1
    end
    ends[#ends + 1] = (utf8.offset(text, 2, i) or #text + 1) - 1
  end
  return ends
end

function Story.typeLine(screen, dialogId, line, offset)
  local text = Story.lineText(screen, dialogId, line)
  local ends = boundaries(text)
  local start = 0
  if offset and 0 < offset and offset < #ends - 1 then
    start = offset
    local cut = ends[offset + 1]
    text = text:sub(cut + 1)
    local rest = {0}
    for i = offset + 2, #ends do
      rest[#rest + 1] = ends[i] - cut
    end
    ends = rest
  end
  return {
    text = text,
    ends = ends,
    source = text,
    sourceEnds = ends,
    offset = start,
    age = 0
  }
end

function Story.displayGlyphs(text)
  if text:find("\240\166\136\144", 1, true) or text:find("\240\159\145\141", 1, true) then
    return (text:gsub("\240\166\136\144", "\238\128\128"):gsub("\240\159\145\141", "\238\128\129"))
  end
  return text
end

function Story.fitWine(copy, label, height)
  local source = copy.source
  copy.text, copy.ends, copy.nextOffset = source, copy.sourceEnds, nil
  label.text = Story.displayGlyphs(source)
  if (label.preferredHeight or height) <= height + 1 then
    return
  end
  local starts = {1}
  for pos in utf8.codes(source) do
    if 1 < pos then
      starts[#starts + 1] = pos
    end
  end
  starts[#starts + 1] = #source + 1
  local lo, hi = 1, #starts - 1
  while hi > lo + 1 do
    local mid = math.floor((lo + hi) / 2)
    label.text = Story.displayGlyphs(source:sub(1, starts[mid + 1] - 1))
    if label.preferredHeight <= height + 1 then
      lo = mid
    else
      hi = mid
    end
  end
  for i = lo, math.ceil(lo * 0.52), -1 do
    local char = source:sub(starts[i], starts[i + 1] - 1)
    if ("\227\128\130\239\188\159\239\188\129\226\128\166\226\128\166\226\128\157\226\153\170\239\188\140"):find(char, 1, true) then
      lo = i
      break
    end
  end
  local last = starts[lo + 1] - 1
  copy.text = source:sub(1, last)
  copy.ends = boundaries(copy.text)
  if last < #source then
    copy.nextOffset = copy.offset + #copy.ends - 1
  end
  label.text = Story.displayGlyphs(copy.text)
end

local scripted = {
  firstEncounter = true,
  liviaFirst = true,
  liviaFirstTalk = true,
  doll = true,
  nordenVisit = true,
  finiaEight = true,
  finiaEightLeave = true,
  finiaEightMenu = true,
  mabelFive = true,
  mabelFiveTalk = true,
  mabelTen = true,
  mabelThirteen = true,
  mabelTwentyTwo = true,
  lievSixteen = true,
  lievBarrier = true,
  lievSeventeen = true,
  lievEighteen = true,
  lievReunion = true,
  mabelTrialOffer = true,
  mabelTrialAccept = true,
  mabelTrialBattle = true
}
for _, id in pairs(trainDialogues) do
  scripted[id] = true
end
local fitted = {
  maryTwentyFive = 24,
  lievTwentyFour = 24,
  lievAfterGoat = 24,
  mabelAfterMary = 24,
  mabelTrialWon = 22,
  mabelMystery = 22
}

local function fitOrdinary(copy, label, height)
  local source = copy.source
  local first, last = source:find("[^\r\n]+", copy.pageAt or 1)
  if not first then
    return
  end
  local text = source:sub(first, last)
  label.text = Story.displayGlyphs(text)
  if (label.preferredHeight or height) > height + 1 then
    local lo, hi = 1, utf8.len(text)
    while lo < hi do
      local mid = math.ceil((lo + hi) / 2)
      label.text = Story.displayGlyphs(text:sub(1, utf8.offset(text, mid + 1) - 1))
      if label.preferredHeight <= height + 1 then
        lo = mid
      else
        hi = mid - 1
      end
    end
    text = text:sub(1, utf8.offset(text, lo + 1) - 1)
    last = first + #text - 1
    label.text = Story.displayGlyphs(text)
  end
  copy.pageNext = source:find("[^\r\n]", last + 1)
  if copy.text ~= text then
    copy.text, copy.ends = text, boundaries(text)
  end
end

function Story.advancePage(session)
  local copy = session.storyCopy
  if not copy or not copy.pageNext then
    return false
  end
  copy.pageAt, copy.pageNext, copy.age = copy.pageNext, nil, 0
  session.storyOffset, session.lineStarted = 0, session.elapsedMs
  return true
end

local function fitScripted(label, height, changed)
  local text = label.text
  local original = label.fontSize
  local minimum = math.min(original, math.max(18, math.ceil(original * 0.48)))
  local normal = label.lineSpacing
  for size = original, minimum, -1 do
    if normal and size < original * 0.68 then
      label.lineSpacing = normal * math.max(0.8000000000000002, size / (original * 0.68))
    end
    label.fontSize = size
    local needed = label.preferredHeight or height
    if changed then
      label.text = Story.displayGlyphs(changed)
      needed = math.max(needed, label.preferredHeight or height)
      label.text = text
    end
    if needed <= height + 1 then
      return
    end
  end
end

function Story.fitLine(session, label, height, dialogueId)
  local id = dialogueId or session.dialogId
  local copy = session.storyCopy
  if session.stagePlay then
    local line = session.opening
    local text = label.text
    local at = line.changeWord and text:find(line.changeWord, 1, true)
    local changed = at and line.replacement and text:sub(1, at - 1) .. line.replacement .. text:sub(at + #line.changeWord)
    fitScripted(label, height, changed)
  elseif id then
    if copy and (id == "mabelTwentyThree" or id == "lievTwentyThree") then
      Story.fitWine(copy, label, height)
    elseif not copy or scripted[id] or fitted[id] or id:match("^last") or session.world:floor().lastDialogue == id or session:endingMenu() then
      fitScripted(label, height)
    else
      fitOrdinary(copy, label, height)
    end
  end
end

function Story.typed(copy)
  local n = math.max(1, math.min(#copy.ends, 1 + math.floor(copy.age / 20)))
  return copy.text:sub(1, copy.ends[n])
end

Story.dialogueActor = {liviaFirst = "livia"}
Story.bossDialogue = {
  dullEagleIntro = "dullEagle",
  ripperJackIntro = "ripperJack",
  ripperJackRingIntro = "ripperJack",
  mirandaIntro = "miranda",
  mirandaVictory = "miranda",
  owl = "owl",
  owlSevenOpening = "owl",
  owlSevenFight = "owl",
  owlSevenJealous = "owl",
  owlSevenExit = "owl"
}

local function extraNpc(data, id)
  for _, actor in ipairs(data.catalog.rules.extraNpcIds or {}) do
    if actor == id then
      return actor
    end
  end
end

local function dialogueOwner(data, id)
  local scene = data.catalog.scene
  local owner = scene.dialogueOwners[id]
  if owner then
    return owner
  end
  for actor, talk in pairs(scene.npcTalk) do
    if talk.id == id then
      return actor
    end
  end
  if not scene.npcTalk[id] then
    return extraNpc(data, id)
  end
end

function Story.presentation(session)
  local cfg, choices = session.data.config, session.choices
  local id, line, seat = session.dialogId, session.opening
  if not line and choices and choices.fieldSeat and not session.menu and not session.status then
    local action = choices[1] and choices[1].action
    local prompt = choices.dialogueId
    if not prompt and action and action.kind == "courtChoice" and action.id == "accept" then
      prompt = "mabelTrialOffer"
    end
    local lines = prompt and cfg.dialogues[prompt]
    if lines and 0 < #lines then
      id, line, seat = prompt, lines[#lines], choices.fieldSeat
    end
  end
  local terminal = session:endingMenu()
  if not line and not terminal then
    return
  end
  return {
    id = id,
    line = line or {},
    mode = id and cfg.dialogueModes[id],
    choiceSeat = seat,
    terminal = terminal,
    receipts = id == "mabelMystery" and session.dialogueGifts or nil,
    atTop = id == "owlSevenExit" and session.world:floor().exit >= 40
  }
end

function Story.identity(screen, session, id, line)
  if line.actor == "narrator" or line.narration then
    return "", nil
  end
  local explicit = id and line.textId and screen.data:text(Story.linePrefix(screen.data, id, line) .. "speaker", line.speaker)
  local enemy = Story.bossDialogue[id]
  local actor = line.actor or enemy or dialogueOwner(screen.data, id) or session.storySpeaker or Story.dialogueActor[id]
  local owner = actor == "mabel" and "mabelRest" or actor
  local name
  if enemy then
    name = require("UIBSTower/Bestiary").enemyName(session, {type = enemy})
  elseif id == "mabelTrialBattle" and not require("UIBSTower/Bestiary").known(session, "ashMabel") then
    name = screen:text("bestiaryUnknown")
  else
    name = Story.speaker(screen, session, owner, explicit)
  end
  if id == "lastDecline" and owner == "mabelRest" and name == screen:name(owner) then
    name = screen:name("mabelName")
  end
  local portrait = Story.portrait(screen, session, line.actor or session.storyPortrait or actor)
  if id == "ending" then
    name = name or screen:text("lastSquareTitle")
    portrait = portrait or {
      portrait = "mabelPortrait"
    }
  end
  return name or "", portrait
end

function Story.portrait(screen, session, actor)
  if not actor or actor == "narrator" then
    return
  end
  if actor == "mabelRest" then
    actor = "mabel"
  end
  if session.dialogId == "maryTwentyFive" and actor == "worm" then
    actor = "liev"
  end
  local floor = session.world:floor()
  if actor == "hero" and session.dialogId == "mabelFive" and floor.fifthKarl then
    actor = "karl"
  end
  if actor == "hero" or actor == "liev" then
    return screen.data.catalog.scene.clueAuthors[actor == "hero" and "grimm" or "liev"]
  end
  if actor == "mabel" then
    local uniform = floor.terminalRoom ~= "ash" and not session.stagePlay and Stage.mabelArt(screen.data.config, session.world) == "mabelJK"
    return {
      portrait = uniform and "mabelJK" or "mabelPortrait",
      canvasSize = uniform and 144 or 180
    }
  end
  if actor == "owl" then
    return {
      portrait = "owl1",
      face = {
        58,
        58,
        63,
        81
      },
      owl = true
    }
  end
  if actor == "merchant" then
    actor = "finia"
  end
  local template = screen.data.catalog.scene.storyNpcs[actor]
  actor = template and session.dialogId ~= "sixthTrain" and (template.normal or template.idle or template.front) or actor
  local key = screen.bank:lookup("image", "loot-" .. actor) and "loot-" .. actor or actor
  local tex = screen.bank:lookup("image", key)
  local npc = template or actor == "finia" or actor == "livia" or extraNpc(screen.data, actor)
  local animated = tex and tex.w == 704 and tex.h == 528
  if tex then
    return {
      portrait = key,
      canvasSize = portraitFilms[key] and 180 or animated and 176 or npc and 144 or 160,
      animated = animated,
      canvasLift = animated and actor:match("^karlGlitch") and 2 or 0,
      cycle = Film.actorCycle(screen, actor)
    }
  end
end

function Story.entersMaryStage(world, p)
  return Stage.maryArrival(world, p)
end

function Story.afterDialogue(session)
  local w = session.world
  if session.dialogId == "maryTwentyFive" then
    return {
      floor = w.state.floor,
      p = w.state.pos,
      visit = w:floor().marySeat
    }
  end
  if session.dialogId == "liviaFirst" and w.state.floor == 0 then
    return {
      floor = 0,
      p = w.state.pos,
      lessonVisit = true
    }
  end
  return {}
end

function Story.entersSixthTrain(world, p)
  local floor = world:floor()
  if world.state.floor ~= 5 or floor.trainDone or not world:gateReady() then
    return false
  end
  local exit = floor.exit
  return math.abs(p % 8 - exit % 8) + math.abs(math.floor(p / 8) - math.floor(exit / 8)) == 1
end

function Story.trainActors(screen, session)
  local f, s = session.world:floor(), session.world.state
  local id = trainDialogues[s.floor]
  local returning = session.storyBeat and session.storyBeat.id == "trainReturn"
  if not id or session.dialogId ~= id or not session.opening and not returning then
    return
  end
  local cfg = screen.data.config.cinematics[id]
  local seats = {}
  if id == "sixthTrain" then
    local near = f.exit < 8 and f.exit + 8 or f.route[#f.route - 1]
    for _, p in ipairs({
      near - 1,
      near + 1,
      near + 8,
      near,
      near + 7,
      near + 9
    }) do
      local tile = session.world:tile(p)
      if #seats < 2 and tile and tile.kind ~= "wall" and p ~= s.pos and seats[1] ~= p and (p ~= near - 1 and p ~= near + 1 or math.floor(p / 8) == math.floor(near / 8)) then
        seats[#seats + 1] = p
      end
    end
  elseif id == "twelfthTrain" then
    for i, t in ipairs(f.grid) do
      if t.twelfthGuest then
        seats = {
          i - 1
        }
        break
      end
    end
  else
    for _, p in ipairs(f.trainSeats or {}) do
      seats[#seats + 1] = p == s.pos and f.route[2] or p
    end
    if id == "eighteenthTrain" or id == "nineteenthTrain" then
      table.sort(seats, function(a, b)
        return a % 8 < b % 8
      end)
    end
  end
  local l = screen.layout
  local k = l.size / 576
  
  local function actor(label, art, p, dy)
    if not art then
      return
    end
    local im = screen.bank:lookup("image", "loot-" .. art)
    if not im then
      return
    end
    local animated = im.w == 704 and im.h == 528
    local w, h = animated and 88 or im.w, animated and 88 or im.h
    local feet = math.floor(p / 8) * 72 + 70 + (dy or 0)
    local sole = art:match("^karlRemnant") and 80 or h == 88 and 79 or 71
    local x, y = l.x + (p % 8 * 72 + 36 - w / 2) * k, l.y + (feet - sole) * k
    if animated then
      local cycle = Film.actorCycle(screen, art)
      screen:flipbook(label, im, 8, 6, cycle, x, y, w * k, h * k, art:match("^karlRemnant.*Right$") ~= nil)
    else
      screen:frame(label, im, 0, 0, w, h, x, y, w * k, h * k)
    end
    for i = 1, #im.pages do
      local node = screen.nodes[label .. "Page" .. i]
      if node then
        node.graphic.color = CS.UnityEngine.Color(1, 1, 1, 1)
      end
    end
  end
  
  for i, p in ipairs(seats) do
    local art = (id == "twelfthTrain" or id == "eighteenthTrain" or i ~= 1) and cfg.guestArt or cfg.firstArt
    actor("TrainGuest" .. i, art, p, id == "twelfthTrain" and 0 or i == 1 and -2 or 1)
  end
  local view = 0 > s.facing[2] and "Back" or 0 < s.facing[2] and "Front" or 0 < s.facing[1] and "Right" or "Left"
  local art = id == "nineteenthTrain" and "karlRemnantIdle" or id == "sixthTrain" and "karlIdle" .. (view == "Front" and "" or view) or "karlGlitch" .. view
  if screen.nodes.Hero then
    screen.nodes.Hero.go:SetActive(false)
  end
  actor("TrainHero", art, s.pos)
end

function Story.mixTrainReturn(session)
  local beat, voices = session.storyBeat, session.trainVoices
  if not (beat and beat.id == "trainReturn" and voices and session.trainAudioID) or not session.music then
    return
  end
  local cfg = session.data.config.cinematics[session.trainAudioID]
  local k = math.max(0, math.min(1, (beat.age - (cfg.vanishMs or 0)) / cfg.returnMs))
  local u = k * k * (3 - 2 * k)
  Sound.setGain(voices.rail, cfg.railGain * (1 - u))
  Sound.setGain(voices.mic, cfg.micGain * (1 - u))
  session.music.source.volume = session.music.volume * u
end

function Story.trainAudio(session, hidden)
  local world = session.world
  local id = world and trainDialogues[world.state.floor]
  local returning = session.storyBeat and session.storyBeat.id == "trainReturn"
  local active = id and (session.opening ~= nil or returning) and session.dialogId == id and not world.state.dead
  local scene = active and id or nil
  if session.trainAudioID ~= scene then
    for _, voice in pairs(session.trainVoices or {}) do
      session.sound:stopVoice(voice)
    end
    session.trainAudioID, session.trainVoices, session.inkSound = scene, {}, nil
  end
  if scene then
    local cfg = session.data.config.cinematics[id]
    local voices = session.trainVoices
    voices.rail = session.sound:ambient(voices.rail, cfg.railSound, true, cfg.railGain, hidden)
    voices.mic = session.sound:ambient(voices.mic, cfg.micSound, true, cfg.micGain, hidden)
    if id == "twentiethTrain" or id == "twentyFirstTrain" then
      require("UIBSTower/TrainInk").sync(session, voices, hidden)
    end
  end
  return active == true
end

function Story.speaker(screen, session, actor, explicit)
  if actor == "owl" then
    return require("UIBSTower/Bestiary").enemyName(session, {type = "owl"})
  end
  if actor == "liev" and not explicit then
    return screen.data.catalog.scene.clueAuthors.liev.name
  end
  local name = explicit
  if actor then
    local state = session.world.state
    local rule = screen.data.config.npcDisplayNames[actor]
    local eighth = session.world:floor().eighthVisit
    if actor == "merchant" and (not name or name == "@unknown") and eighth and eighth.phase == "done" then
      name = "{\230\156\172\229\144\141}"
    end
    name = name or rule and ((rule.floors or {})[tostring(state.floor + 1)] or rule.default)
    if not name or name == "{\230\156\172\229\144\141}" then
      name = screen:name(actor)
    end
  end
  if name == "@unknown" or name == "\239\188\159\239\188\159\239\188\159" then
    return screen:text("unknownSpeaker")
  end
  return name and screen:named(name)
end

function Story.strike(session)
  local screen = session.screen
  if not screen.fifthFrames then
    local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(CS.UnityEngine.TextAsset))
    local asset = assert(get(ResManager, "BSTower/config/fifth-frames.json", nil, false))
    screen.fifthFrames = session.data.decode(asset.text)
  end
  local seat = session.returnVisit
  local target = seat + (session.world.state.pos == seat + 1 and -1 or 1)
  return {
    age = 0,
    cue = 1,
    frames = screen.fifthFrames,
    x = target % 8 * 72 + 36 - 180,
    y = math.floor(target / 8) * 72 + 36 - 468
  }
end

function Story.warmStrike(session)
  if not (session.dialogId == "mabelFive" and session.returnVisit) or session.fifthCut then
    return
  end
  local lines = session.data.config.dialogues.mabelFive
  local page = session.storyPage or 0
  local ahead = false
  for i = page + 2, #lines do
    if lines[i].cue == "strike" then
      ahead = true
      break
    end
  end
  if not ahead then
    return
  end
  local screen = session.screen
  local cut = Story.strike(session)
  if not cut.frames.film then
    return
  end
  local last = -1
  
  local function warm(ms)
    if ms - last < 28 or session.menu or session.status or session.busy or session.fifthCut then
      return
    end
    last = ms
    Film.preload(screen, "FifthCut", cut.frames, cut.x - 144, cut.y)
  end
  
  screen.animations[#screen.animations + 1] = warm
  local film = screen.endBodies and screen.endBodies["story/FifthCut/" .. cut.frames.film]
  if film then
    film.used = screen.bossDraw
  end
end

function Story.stepStrike(session, delta)
  local cut = session.fifthCut
  cut.age = cut.age + delta
  while cut.frames.cues[cut.cue] and cut.age >= cut.frames.cues[cut.cue].at do
    local cue = cut.frames.cues[cut.cue]
    session.sound:play(cue.id, cue.gain)
    cut.cue = cut.cue + 1
  end
  return cut.age >= cut.frames.duration
end

function Story.mabelOnBoard(screen, session)
  if session.world.state.floor == 24 then
    return Stage.mabel(screen, session)
  end
  if session.world:floor().terminalRoom == "ash" and session.storyBeat and session.storyBeat.id == "burst" then
    return Stage.courtBurst(screen, session)
  end
  if session.world:floor().terminalRoom == "ash" and session.storyBeat and session.storyBeat.id == "return" then
    return Stage.courtReturn(screen, session)
  end
  local id = session.dialogId
  local f, l = session.world:floor(), screen.layout
  local beat = session.storyBeat and session.storyBeat.id
  local depth = session.world.state.floor
  local v = depth == 9 and f.tenthVisit or depth == 21 and f.twentySecondVisit
  local visit = type(v) == "table" and v.phase
  if visit and visit ~= "done" then
    local p
    if depth == 9 then
      p = f.vaultRoom.gate + 9
    else
      for i, t in ipairs(f.grid) do
        if t.twentySecondGuest then
          p = i - 1
          break
        end
      end
    end
    if p == nil then
      return
    end
    local k = l.size / 576
    local cx, feet = l.x + (p % 8 * 72 + 36) * k, l.y + (math.floor(p / 8) * 72 + 70) * k
    if beat == "mabelArrival" or beat == "mabelDeparture" then
      local arrival = beat == "mabelArrival"
      local art = screen.bank:lookup("image", arrival and "mabelFoamIn" or "mabelFoamOut")
      if not art or session.storyBeat.span == 0 then
        return
      end
      
      local function paint()
        Stage.foam(screen, "TenthFoam", art, session.storyBeat.age / session.storyBeat.span, cx, feet, k)
      end
      
      screen.animations[#screen.animations + 1] = paint
      paint()
    elseif visit == "talk" then
      do
        local body = screen.bank:lookup("image", "mabel")
        screen:frame("TenthMabel", body, 0, 0, body.w, body.h, cx - 36 * k, feet - 71 * k, 72 * k, 72 * k)
      end
    end
  elseif id == "mabelFive" and session.opening and session.returnVisit then
    local p = session.returnVisit
    local n = screen.nodes["Entity" .. p]
    if not n then
      return
    end
    local cfg = screen.data.config.cinematics.mabelFive
    local pos = session.world.state.pos
    local sign = pos % 8 - p % 8
    local dx = sign == 0 and -cfg.dodgePx or 0 < sign and cfg.sidePx or -cfg.sidePx
    for i = 1, session.storyPage + 1 do
      if screen.data.config.dialogues.mabelFive[i].cue == "approach" then
        local base = n.rect.anchoredPosition
        
        local function paint()
          local u = i == session.storyPage + 1 and math.min(1, (session.elapsedMs - session.lineStarted) / cfg.approachMs) or 1
          local delta = math.floor(dx * (1 - (1 - u) ^ 2) + 0.5)
          n.rect.anchoredPosition = CS.UnityEngine.Vector2(base.x + delta * l.size / 576, base.y)
        end
        
        screen.animations[#screen.animations + 1] = paint
        paint()
        return
      end
    end
  end
end

function Story.clearStrike(screen, cut)
  local node = screen.nodes.FifthCut
  if node then
    node.graphic.texture = nil
    node.go:SetActive(false)
  end
  if cut and cut.texture then
    ResManager:UnloadRes(cut.texture, false, screen.key)
    screen.textures[cut.texture] = nil
    cut.texture = nil
  end
end

function Story.drawStrike(screen, cut)
  local meta = cut.frames
  local contact = screen.data.config.cinematics.mabelFive.hitAtMs
  local first = true
  if meta.film then
    local function drawBlend()
      local l, k = screen.layout, screen.layout.size / 576
      
      Film.draw(screen, "FifthCut", meta, cut.age, l.x + cut.x * k, l.y + cut.y * k, k, 144, 0, false, l, contact)
      if first and screen.nodes.FifthCut then
        screen.nodes.FifthCut.rect:SetAsLastSibling()
        first = false
      end
    end
    
    screen.animations[#screen.animations + 1] = drawBlend
    drawBlend()
    return
  end
  
  local function paint()
    local i = math.min(#meta.frames, Film.frameIndex(cut.age, contact, meta.fps) + 1)
    local f = meta.frames[i]
    if f == 0 then
      if screen.nodes.FifthCut then
        screen.nodes.FifthCut.go:SetActive(false)
      end
      return
    end
    local path = "BSTower/art/scene-fx/fifth-" .. f[1]
    if cut.texture and cut.texture ~= path then
      Story.clearStrike(screen, cut)
    end
    local l = screen.layout
    local left, top = f[6] + cut.x, f[7] + cut.y
    local x, y = math.max(0, left), math.max(0, top)
    local w, h = math.min(576, left + f[4]) - x, math.min(576, top + f[5]) - y
    if w <= 0 or h <= 0 then
      return
    end
    local k = l.size / 576
    local node = screen:node("FifthCut", "RawImage", l.x + x * k, l.y + y * k, w * k, h * k)
    if first then
      screen.nodes.FifthCut.rect:SetAsLastSibling()
      first = false
    end
    local page = meta.pages[f[1]]
    cut.texture = path
    node.texture = screen:sourceTexture(path)
    node.uvRect = CS.UnityEngine.Rect((f[2] + x - left) / page[1], 1 - (f[3] + y - top + h) / page[2], w / page[1], h / page[2])
  end
  
  screen.animations[#screen.animations + 1] = paint
  paint()
end

local Camera = require("UIBSTower/StoryCamera")

function Story.cg(screen, session, id)
  local cfg = screen.data.config
  local image = screen.bank:lookup("image", id)
  if not image then
    return
  end
  local take = screen.openingCamera
  if not take or take.key ~= id then
    take = {
      key = id,
      start = screen.clock or 0
    }
    screen.openingCamera = take
  end
  Camera.line(take, session, screen.clock or 0)
  local timing = cfg.cinematics[session.dialogId] or cfg.cinematics.mabelFive
  if not timing.pivotX then
    timing = cfg.cinematics.mabelFive
  end
  local closer
  if (id == "mabelCGFive" or session.dialogId == "mabelTen") and session.storyPage then
    for i = session.storyPage + 1, 1, -1 do
      local line = cfg.dialogues[session.dialogId][i]
      if line.cg ~= id then
        break
      end
      if line.cue == "closer" then
        closer = i
        break
      end
    end
  end
  local flash = session.dialogId == "maryTwentyFive" and session.opening.cue == "wineFlash" and screen.bank:lookup("image", "mabelCGTwentyThree")
  local previous, settled, opacity
  
  local function paint()
    if settled then
      return
    end
    local pageAge = math.max(0, session.elapsedMs - (session.lineStarted or session.elapsedMs))
    local memory = flash and pageAge < 340
    local entry = memory and flash or image
    if previous and previous ~= entry then
      for i = 1, #previous.pages do
        local node = screen.nodes["OpeningCGPage" .. i]
        if node then
          node.go:SetActive(false)
        end
      end
    end
    previous = entry
    local now = screen.clock or 0
    local shot = memory and "wineFlash" or id
    if shot ~= take.visible then
      take.resumed = take.visible == "wineFlash"
      take.visible, take.reveal = shot, now
    end
    local scale, dx, dy, done
    if memory then
      scale, dx, dy, done = Camera.pose(shot, pageAge)
    else
      scale, dx, dy, done = Camera.take(take, now)
    end
    local zoom = 1
    if closer then
      local u = closer == session.storyPage + 1 and math.min(1, pageAge / timing.zoomMs) or 1
      zoom = 1 + (timing.zoom - 1) * Camera.easeOut(u)
      done = done and u == 1
    end
    local sw, sh = entry.w, entry.h
    local cw, ch = sw / zoom, sh / zoom
    local alpha = take.resumed and 1 or Camera.opacity(shot, now - take.reveal)
    local x, y, w, h = Camera.frame(screen, entry, scale, dx, dy, alpha)
    screen:frame("OpeningCG", entry, (sw - cw) * timing.pivotX / 100, (sh - ch) * timing.pivotY / 100, cw, ch, x, y, w, h)
    if alpha ~= opacity then
      local tint = CS.UnityEngine.Color(1, 1, 1, alpha)
      for i = 1, #entry.pages do
        local node = screen.nodes["OpeningCGPage" .. i]
        if node then
          node.graphic.color = tint
        end
      end
      opacity = alpha
    end
    settled = done and not memory and alpha == 1
  end
  
  paint()
  if not settled then
    screen.animations[#screen.animations + 1] = paint
  end
end

return Story
