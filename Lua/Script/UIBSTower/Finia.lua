local Finia = {}
local Film = require("UIBSTower/StoryFilm")

function Finia.guest(screen, f, p, id, x, y, k, beat)
  local v = f.eighthVisit
  local phase = v and v.seat == p and v.phase
  if beat and (phase == "arrival" or phase == "call") then
    local entries = Film.open(screen, "finia")
    local part = phase == "arrival" and "arrival" or math.floor(p / 8) == 0 and (p % 8 < 4 and "topLeft" or "topRight") or "normal"
    local dx = part == "arrival" and 80 or part == "topLeft" and 70 or 90
    local dy = part == "arrival" and 132 or 126
    
    local function paint()
      Film.draw(screen, id, entries[part], beat.age, x + 36 * k, y + 70 * k, k, dx, dy)
    end
    
    screen.animations[#screen.animations + 1] = paint
    paint()
  elseif phase == "remnant" or phase == "arrival" then
    return Film.remnant(screen, id, "sabinaRemnant", "idle", x + 36 * k, y + 70 * k, k)
  else
    local actor = screen.bank:lookup("image", "loot-finia")
    if not actor then
      return false
    end
    screen:frame(id, actor, 0, 0, actor.w, actor.h, x, y - 1 * k, 72 * k, 72 * k)
  end
  return true
end

function Finia.startShift(s, previous)
  local v = s.world:floor().eighthVisit
  local old = previous and previous.floor == 7 and previous.floors[8].eighthVisit
  local cue = s.opening and s.opening.cue
  if type(old) ~= "table" or cue ~= "toKarl" and cue ~= "toGrimm" or (old.form or "hero") == v.form then
    return
  end
  local cfg = s.data.config.cinematics.finiaEight
  local facing = s.world.state.facing or {0, 1}
  local view = 0 > facing[2] and "Back" or 0 < facing[2] and "Front" or 0 < facing[1] and "Right" or "Left"
  local entry = Film.open(s.screen, "finia-shifts")[s.data.config.heroes.active .. view .. cue]
  s.finiaShift = {
    age = 0,
    span = cue == "toKarl" and entry.duration or cfg.shiftMs,
    entry = entry
  }
  Finia.signal(s, cfg)
end

function Finia.signal(s, cfg)
  s.storySignal = {
    voice = s.sound:play(cfg.noise, cfg.gain, 1, true),
    untilMs = s.elapsedMs + cfg.noiseMs
  }
end

function Finia.clearSignal(s)
  if s.storySignal and s.storySignal.voice then
    s.sound:stopVoice(s.storySignal.voice)
  end
  s.storySignal = nil
end

function Finia.hero(screen, world, state, walking, x, feet, k)
  local shift = screen.finiaShift
  if shift then
    local function paint()
      Film.draw(screen, "FiniaShift", shift.entry, shift.age / shift.span * shift.entry.duration, x, feet, k, 60, 96)
    end
    
    screen.animations[#screen.animations + 1] = paint
    paint()
    return true
  end
  local room = world:floor()
  local fifth = room.fifthKarl and type(room.fifthPage) == "number" and not room.fifthDone
  if not fifth and (not (world.state.floor == 7 and room.eighthVisit) or room.eighthVisit.form ~= "karlGlitch") then
    return false
  end
  local facing = state.facing or world.state.facing
  local view = facing[2] < 0 and "Back" or facing[2] > 0 and "Front" or facing[1] > 0 and "Right" or "Left"
  local sheet = screen.bank:lookup("image", "loot-karlGlitch" .. (walking and "Walk" or "") .. view)
  if not sheet then
    return false
  end
  local pose = screen.eighthPose
  if not pose then
    pose = {}
    screen.eighthPose = pose
    
    local function paint(t)
      local settings = screen.data.config.heroes.conductor
      local f = math.floor(t / 70) % 48
      local stride = pose.walking and math.floor(t / settings.walkStepMs * settings.framesPerStep) % 8 or 0
      local art = pose.sheet
      for i = 1, pose.pages or 0 do
        local old = screen.nodes["EighthKarlPage" .. i]
        if old then
          old.go:SetActive(false)
        end
      end
      screen:frame("EighthKarl", art, (stride % 2 * 8 + f % 8) * 88, (math.floor(stride / 2) * 6 + math.floor(f / 8)) * 88, 88, 88, pose.x - 44 * k, pose.feet - 80 * k, 88 * k, 88 * k, pose.mirror)
      pose.pages = #art.pages
    end
    
    pose.paint = paint
    screen.animations[#screen.animations + 1] = paint
  end
  pose.walking, pose.sheet, pose.x, pose.feet, pose.mirror = walking, sheet, x, feet, view == "Right"
  pose.paint(screen.clock or 0)
  return true
end

return Finia
