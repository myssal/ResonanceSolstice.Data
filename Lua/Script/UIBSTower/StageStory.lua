local Stage = {}
local Flight = require("UIBSTower/LievFlight")
local stageLines = {
  lievTwentyFour = true,
  lievAfterGoat = true,
  maryTwentyFive = true,
  mabelAfterMary = true
}

function Stage.maryApproach(world, seat, pos)
  if not (world.state.floor == 24 and seat) or world:floor().marySeat ~= seat then
    return false
  end
  local t = world:tile(seat)
  pos = pos or world.state.pos
  return (pos == seat + 7 or pos == seat + 8) and t.kind == "enemy" and t.type == "worm" and t.guardian and not t.ashTrial
end

function Stage.maryArrival(world, pos)
  if world.state.floor ~= 24 then
    return false
  end
  local f = world:floor()
  if f.stageStory ~= "ready" or not Stage.maryApproach(world, f.marySeat, pos) then
    return false
  end
  local row = world.data.catalog.rules.npcFloorEvents.mabelRest["25"]
  if row and row.event == "maryTwentyFive" then
    for _, depth in ipairs(world.data.config.loot.mabelRest.floors) do
      if depth == 25 then
        return true
      end
    end
  end
  return false
end

function Stage.canSkip(session)
  return session.opening and stageLines[session.dialogId] and session.data.config.dialogueModes[session.dialogId] == "story"
end

function Stage.restore(session, page, beat, prior)
  local state = session.world.state
  local depth = state.floor
  local enterAt = session.stageEnterAt
  session.stageEnterAt = nil
  if depth ~= 23 and depth ~= 24 then
    return false
  end
  if session.clueReading or session.opening or state.pendingChestReward or state.pendingStarterSword then
    return false
  end
  local f = session.world:floor()
  local cfg = session.data.config.cinematics
  local goat = depth == 23
  local phase = goat and f.goatStory or f.stageStory
  if session.battle and (goat or phase ~= "ready" or session.battle.p ~= f.marySeat or not session.battle.openingDialogue) then
    return false
  end
  local id
  if phase == "arrive" and goat then
    if type(f.stagePage) == "number" then
      id = "lievTwentyFour"
    else
      local timing = Flight.timing(session)
      beat("goatArrival", timing.hover + timing.approach)
      local gains = (session.data.config.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
      session.storyBeat.launch = {
        at = timing.hover,
        id = cfg.lievDeparture.shortSound,
        gain = gains["wine-visit_updateStageStory_sound"]
      }
    end
  elseif phase == "farewell" then
    id = goat and "lievAfterGoat" or "mabelAfterMary"
  elseif phase == "leave" then
    if goat then
      Flight.depart(session, beat, "goatDeparture", true)
    else
      beat("stageDeparture", cfg.firstEncounter.leaveMs, cfg.firstEncounter.exitSound, cfg.firstEncounter.exitGain)
    end
  elseif not goat and (phase == "intro" or Stage.maryArrival(session.world) or phase == "ready" and session.battle and session.battle.openingDialogue) then
    session.battle = nil
    session:stopInput()
    session.inspected = nil
    id = "maryTwentyFive"
  else
    return false
  end
  if id then
    page(id, f.stagePage, "storyNext")
    local line = session.opening
    if id == "maryTwentyFive" and line then
      local old = prior and prior.floor == 24 and prior.floors[25]
      local last = old and (old.stageStory == "intro" or old.stageStory == "ready") and type(old.stagePage) == "number" and session.data.config.dialogues[id][old.stagePage + 1]
      if session.data.config.dialogueModes[id] == "story" then
        if line.cue == "wineFlash" then
          session.sound:play("fxMabelBlink", 0.48)
        elseif line.cg and (not last or last.cg ~= line.cg) then
          session.sound:play("fxMabelFilmMid", 0.43)
        end
      end
      if line.cue == "reveal" then
        session.stageEnterAt = session.elapsedMs
        if Stage.canSkip(session) then
          session.sound:play(cfg.firstEncounter.enterSound, cfg.firstEncounter.enterGain)
        end
      elseif last and old.stagePage + 1 == session.storyPage then
        session.stageEnterAt = enterAt
      end
    end
  end
  return true
end

function Stage.costume(config, depth)
  for _, level in ipairs(config.loot.mabelRest.jkFloors) do
    if level == depth + 1 then
      return "mabelJK"
    end
  end
  return "mabel"
end

function Stage.mabelArt(config, world)
  local f = world:floor()
  if f.terminalRoom == "ash" and world.state.rushCleared and f.lastCue ~= "won" and f.lastCue ~= "burst" then
    return "mabel"
  end
  return Stage.costume(config, world.state.floor)
end

function Stage.foam(screen, id, art, progress, x, feet, k)
  local columns = art.w // 160
  local count = columns * (art.h // 128)
  local i = math.min(count - 1, math.floor(math.max(0, progress) * count))
  if 1 < #art.pages then
    for n = 1, #art.pages do
      local old = screen.nodes[id .. "Page" .. n]
      if old then
        old.go:SetActive(false)
      end
    end
  end
  screen:frame(id, art, i % columns * 160, i // columns * 128, 160, 128, x - 80 * k, feet - 96 * k, 160 * k, 128 * k)
end

function Stage.returnProgress(session)
  local beat = session.storyBeat
  if not beat or beat.id ~= "return" then
    return 0
  end
  return math.min(1, math.max(0, (beat.age - beat.launch.at) / (beat.span - beat.launch.at)))
end

function Stage.courtBurst(screen, session)
  local seat = session.world:floor().mabelSeat
  local cx, cy = seat % 8 * 72 + 36, seat // 8 * 72 + 36
  local beat = session.storyBeat
  require("UIBSTower/EndgameArena").stream(screen, "court-burst", function()
    return beat.age < beat.burstClip.duration and beat.age or -1
  end, cx, cy, "CourtBurst")
end

function Stage.courtReturn(screen, session)
  local seat = session.world:floor().mabelSeat - 8
  local l, k = screen.layout, screen.layout.size / 576
  local cx, feet = seat % 8 * 72 + 36, seat // 8 * 72 + 70
  local x, y = l.x + cx * k, l.y + feet * k
  local tex = screen:sourceTexture(screen.bank:lookup("image", "mabel").pages[1][5])
  local beat = session.storyBeat
  
  local function draw()
    local t = Stage.returnProgress(session)
    local h = math.max(0.01, 72 - math.floor(72 * (1 - t) ^ 2 + 0.5))
    screen:image("CourtRise", tex, x - 36 * k, y - h * k, 72 * k, h * k, 0, 0, tex.width, h * tex.height / 72)
  end
  
  local function splash()
    return beat.age / beat.span
  end
  
  screen:wineWake("Rise", cx, feet - 4, false, 8)
  screen:wineFilm("CourtSplashBack", x - 48 * k, y - 47 * k, k, splash, nil, "back")
  screen.animations[#screen.animations + 1] = draw
  draw()
  screen:wineFilm("CourtSplash", x - 48 * k, y - 47 * k, k, splash, nil, "front")
  screen:wineWake("Rise", cx, feet - 4, true, 8)
end

function Stage.mabel(screen, session)
  local world = session.world
  if world.state.floor ~= 24 then
    return
  end
  local f = world:floor()
  local dialogue = session.dialogId == "maryTwentyFive" and session.opening
  local leaving = session.storyBeat and session.storyBeat.id == "stageDeparture"
  local farewell = session.dialogId == "mabelAfterMary" and session.opening
  if not (leaving or farewell or dialogue) or dialogue and dialogue.cg and Stage.canSkip(session) then
    return
  end
  local reveal
  if dialogue then
    for i = 1, session.storyPage + 1 do
      if session.data.config.dialogues.maryTwentyFive[i].cue == "reveal" then
        reveal = i - 1
        break
      end
    end
    if not reveal then
      return
    end
  end
  local seat = f.marySeat
  for _, p in ipairs({
    20,
    19,
    21,
    36,
    35
  }) do
    local t = world:tile(p)
    if p ~= world.state.pos and t.kind == "empty" and not t.decoration then
      seat = p
      break
    end
  end
  local l, k = screen.layout, screen.layout.size / 576
  local x = l.x + (seat % 8 * 72 + 36) * k
  local feet = l.y + (math.floor(seat / 8) * 72 + 70) * k
  local enter = session.data.config.cinematics.firstEncounter.enterMs
  local costume = Stage.costume(session.data.config, world.state.floor)
  local artId = (leaving and "mabelFoamOut" or "mabelFoamIn") .. (costume == "mabelJK" and "JK" or "")
  local art = screen.bank:lookup("image", artId)
  
  local function paint()
    local age = session.stageEnterAt and session.elapsedMs - session.stageEnterAt
    if art and (leaving or dialogue and age and age < enter) then
      Stage.foam(screen, "StageFoam", art, leaving and session.storyBeat.age / session.storyBeat.span or age / enter, x, feet, k)
    else
      for n = 1, art and #art.pages or 0 do
        local old = screen.nodes["StageFoamPage" .. n]
        if old then
          old.go:SetActive(false)
        end
      end
      local actor = screen.bank:lookup("image", costume)
      require("UIBSTower/BoardShadows").trainGuest(screen, "StageMabelShadow", (x - l.x) / k, (feet - l.y) / k, 1)
      screen:frame("StageMabel", actor, 0, 0, actor.w, actor.h, x - 36 * k, feet - 71 * k, 72 * k, 72 * k)
    end
  end
  
  screen.animations[#screen.animations + 1] = paint
  paint()
end

return Stage
