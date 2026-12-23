local Replay = {}
local Story = require("UIBSTower/Story")

local function copy(source)
  local result = {}
  for k, v in pairs(source) do
    result[k] = v
  end
  return result
end

local function show(session)
  session.opening, session.storyBeat, session.storyCopy, session.choices = nil, nil, nil, nil
  session.dialogId, session.nextAction, session.choiceDetail = nil, nil, nil
  session.storyPage, session.storyOffset, session.lineStarted = 0, 0, session.elapsedMs
  
  local function page(id, p, action)
    session.dialogId, session.storyPage, session.nextAction = id, p or 0, action
    session.opening = session.data.config.dialogues[id][session.storyPage + 1]
  end
  
  local f = session.world:floor()
  if f.legacyFinale and f.legacyFinale.phase == "endingLines" then
    page("ending", f.legacyFinale.page, "storyNext")
  else
    require("UIBSTower/Endgame").restore(session, page)
  end
  if session.opening then
    session.storyCopy = Story.typeLine(session.screen, session.dialogId, session.opening)
  end
  session:syncMusic()
  session:render()
end

local function finish(session)
  session.finaleReplaying = nil
  session:apply(session.record)
end

function Replay.resumeIntro(state, v, rows)
  local first, retired = 0, false
  for i, row in ipairs(rows) do
    if row.stage ~= "room" and row.stage ~= "laugh" then
      break
    end
    if row.stage == "laugh" then
      retired = true
    end
    first = i
  end
  v.page = math.max(v.page or 0, retired and first or 0)
  local row = rows[v.page + 1]
  if not row then
    v.phase, v.page = "choice", 0
    return
  end
  if row.stage then
    state.mabelStage = row.stage
  end
  if row.stage == "gate" then
    state.pos = 59
  end
end

function Replay.start(session)
  local actual = session.record and session.record.snapshot
  if not (not session.finaleReplaying and actual) or actual.ending ~= "lastSquare" or actual.floor + 1 ~= #actual.floors or session.busy then
    return
  end
  local state = copy(actual)
  state.floors = copy(actual.floors)
  local slot = state.floor + 1
  local f = copy(state.floors[slot])
  state.floors[slot] = f
  local world = copy(session.world)
  world.state = state
  session.world = setmetatable(world, getmetatable(session.world))
  session.finaleReplaying = true
  session.lastJourneySound = nil
  session:stopInput()
  if state.stationEnding == true then
    f.legacyFinale = nil
    f.lastCue, f.lastDialogue, f.lastLine = "white", nil, 0
    f.lastElapsed, f.lastMs, f.nextContactMs = 0, 1900, 1900
  else
    f.lastCue, f.lastDialogue = nil, nil
    f.legacyFinale = {phase = "intro", page = 0}
    state.pos = 43
    state.mabelStage = "idle"
  end
  show(session)
end

function Replay.step(session, a)
  local state, f = session.world.state, session.world:floor()
  local dialogues = session.data.config.dialogues
  if state.stationEnding == true then
    if a.kind ~= "storyNext" and a.kind ~= "skipLast" then
      return
    end
    if f.lastCue == "white" then
      if not session.storyBeat or session.storyBeat.age < 1900 then
        return
      end
      f.lastCue, f.lastDialogue, f.lastLine, f.lastElapsed = "station", "lastStation", 0, 0
      if #dialogues.lastStation <= 1 then
        finish(session)
        return
      end
    elseif f.lastCue == "station" then
      if a.kind == "skipLast" or f.lastLine + 2 >= #dialogues.lastStation then
        finish(session)
        return
      end
      f.lastLine = f.lastLine + 1
    end
  else
    local v = f.legacyFinale
    if v.phase == "intro" and a.kind == "skipLast" then
      local timing = session.data.config.cinematics.finale
      for _, id in ipairs({
        timing.tensionSound,
        timing.impactSound,
        timing.gateSound
      }) do
        session.sound:stop(id)
      end
      for i = v.page + 1, #dialogues.mabelIntro do
        local stage = dialogues.mabelIntro[i].stage
        if stage == "gate" then
          state.pos = 59
        end
        if stage then
          state.mabelStage = stage
        end
      end
      v.phase, v.page = "choice", 0
      session.parlorShot = {
        run = session.world,
        stage = state.mabelStage,
        start = session.elapsedMs,
        span = 0,
        width = ({
          closing = timing.closing,
          narrow = timing.narrow
        })[state.mabelStage] or 0
      }
    elseif v.phase == "choice" then
      if a.kind ~= "finalChoice" or a.id ~= "gate" and a.id ~= "hear" then
        return
      end
      v.phase = a.id == "gate" and "gate" or "final"
      v.page = 0
      if v.phase == "gate" then
        local timing = session.data.config.cinematics.finale
        session.sound:play(timing.gateSound, timing.tryGain)
      end
    elseif a.kind == "storyNext" then
      if v.phase == "gate" then
        v.phase, v.page = "final", 0
      elseif v.phase == "pull" then
        v.phase, v.page = "endingLines", 0
      else
        local key = ({
          intro = "mabelIntro",
          final = "mabelFinal",
          endingLines = "ending"
        })[v.phase]
        if not key then
          return
        end
        if v.phase == "endingLines" and v.page + 2 >= #dialogues[key] then
          finish(session)
          return
        end
        if v.page + 1 < #dialogues[key] then
          v.page = v.page + 1
        elseif v.phase == "intro" then
          v.phase, v.page = "choice", 0
        else
          v.phase, v.page = "pull", 0
        end
      end
    else
      return
    end
    if v.phase == "final" and #dialogues.mabelFinal == 0 then
      v.phase, v.page = "pull", 0
    end
    local key = ({intro = "mabelIntro", final = "mabelFinal"})[v.phase]
    local stage = key and dialogues[key][v.page + 1].stage
    if stage == "gate" then
      state.pos = 59
    end
    state.mabelStage = stage or v.phase == "pull" and "lastPull" or v.phase == "endingLines" and "lastSquare" or state.mabelStage
    if v.phase == "endingLines" and 1 >= #dialogues.ending then
      finish(session)
      return
    end
  end
  show(session)
end

local function roomShot(session, stage, timing)
  local shot = session.parlorShot
  if shot and shot.stage == stage and shot.run == session.world then
    return shot
  end
  local from = 0
  if shot and shot.run == session.world then
    from = shot.width
  end
  local width = ({
    closing = timing.closing,
    narrow = timing.narrow,
    lastPull = 1,
    lastSquare = 1
  })[stage] or 0
  local gate = stage == "gate"
  local moving = session.finaleReplaying and (gate or from < width and stage ~= "lastSquare")
  shot = {
    run = session.world,
    stage = stage,
    start = session.elapsedMs,
    from = from,
    width = width,
    gate = gate,
    span = moving and (gate and math.max(timing.walkMs, timing.gateHitMs) or timing.windupMs + timing.squeezeMs + timing.reboundMs) or 0
  }
  session.parlorShot = shot
  if moving then
    session.sound:play(timing.tensionSound, gate and timing.gateLeadGain or timing.tensionGain)
  end
  return shot
end

function Replay.board(ui, session, texture)
  local world = session.world
  local s, f = world.state, world:floor()
  if s.stationEnding or s.floor + 1 ~= #s.floors or s.ending ~= "lastSquare" and (type(f.legacyFinale) ~= "table" or not f.legacyFinale.phase) then
    session.parlorShot = nil
    return false
  end
  local timing = ui.data.config.cinematics.finale
  local shot = roomShot(session, s.mabelStage, timing)
  local l = ui.layout
  local k = l.size / 576
  local U = CS.UnityEngine
  local shadows = require("UIBSTower/BoardShadows")
  local lights = require("UIBSTower/BoardLights")
  local mabel = require("UIBSTower/StageStory").mabelArt(ui.data.config, world)
  local tiles = {}
  
  local function tile(id, key, x, y, w, h, flipX, flipY, crop)
    if not tiles[key] then
      tiles[key] = ui:sourceTexture(ui.bank:lookup("image", key).pages[1][5])
    end
    local tex = tiles[key]
    local size = crop or w
    ui:image("Parlor" .. id, tex, l.x + x * k, l.y + y * k, size * k, h * k, flipX and (1 - size / w) * tex.width or 0, flipY and tex.height or 0, tex.width * size / w, flipY and -tex.height or tex.height, flipX)
  end
  
  ui.sortBoard = false
  shadows.arena(ui, world)
  ui.boardShadows.localLight = false
  ui:box("ParlorVoid", l.x, l.y, l.size, l.size, U.Color(0.03529411764705882, 0.03137254901960784, 0.054901960784313725, 1))
  for row = 5, 7 do
    for col = 2, 5 do
      tile("Floor" .. row .. col, "roomFloor", 72 * col, 72 * row, 72, 72)
    end
  end
  
  local function paint()
    local ms = session.elapsedMs - shot.start
    local t = shot.span > 0 and ms or math.huge
    local width, walk, gateY = shot.width, 1, 315
    local hit = shot.gate and timing.gateHitMs or timing.windupMs + timing.squeezeMs
    if shot.gate then
      local q = math.min(1, t / timing.gateHitMs)
      gateY = 315 - 78 * (1 - q * q * q)
      walk = math.min(1, t / timing.walkMs)
    elseif t < timing.windupMs then
      width = math.max(0, shot.from - 0.008 * math.sin(t / timing.windupMs * math.pi / 2))
    elseif t < hit then
      width = shot.from + (width - shot.from) * ((t - timing.windupMs) / timing.squeezeMs) ^ 3
    elseif t < shot.span then
      width = width - 0.008 * math.sin((t - hit) / timing.reboundMs * math.pi)
    end
    if shot.span > 0 and not shot.hit and t >= hit then
      shot.hit = true
      session.sound:play(shot.gate and timing.gateSound or timing.impactSound, shot.gate and timing.gateGain or shot.width == 1 and timing.finalGain or timing.impactGain)
    end
    local left = math.floor(72 + 180 * width + 0.5)
    local right = 576 - left
    local edge = math.min(72, 288 - left)
    for x = left, right - 1, 72 do
      tile("Wall" .. (x - left) // 72, "roomWall", x, 0, 72, 39, false, false, math.min(72, right - x))
    end
    for row = 0, 4 do
      local y = 39 + 64 * row
      local cap = row == 0 or row == 4
      local side = cap and "carpetCorner" or "carpetSide"
      tile("L" .. row, side, left, y, 72, 64, true, row == 4, edge)
      for x = left + edge, right - edge - 1, 72 do
        tile("Rug" .. row .. (x - left) // 72, cap and "carpetTop" or "carpet", x, y, 72, 64, false, row == 4, math.min(72, right - edge - x))
      end
      tile("R" .. row, side, right - edge, y, 72, 64, false, row == 4, edge)
    end
    lights.sky(ui, f, texture, "ParlorLight", "parlor")
    shadows.candelabrum(ui, "ParlorTableShadow", 288, 138)
    tile("Table", "table", 263, 67, 51, 71)
    tile("Bear", "bear", 271, 64, 35, 43)
    local x = 252 + 36 * walk * walk * (3 - 2 * walk)
    shadows.trainGuest(ui, "ParlorFeet", x, 286, 1)
    tile("Guest", mabel, x - 36, 215, 72, 72)
    for x = left, right - 1, 68 do
      tile("Fence" .. (x - left) // 68, "fence", x, gateY, 68, 65, false, false, math.min(68, right - x))
    end
    ui:hero(world, nil, nil, nil, {
      facing = shot.stage == "lastSquare" and s.facing or {0, -1},
      ox = (288 - (s.pos % 8 * 72 + 36)) * width
    })
    if t >= shot.span and ui.motionOwner == shot then
      ui.motionOwner = nil
    end
  end
  
  if session.elapsedMs - shot.start < shot.span then
    ui:boardMotion(shot, paint)
  else
    paint()
  end
  return true
end

return Replay
