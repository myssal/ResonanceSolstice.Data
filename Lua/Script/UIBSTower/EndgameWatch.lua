local U = CS.UnityEngine
local Watch = {}
local outside = U.Color(0.03529411764705882, 0.023529411764705882, 0.06666666666666667, 1)

function Watch.stain(screen, f, vapor, portraitX, portraitY, side)
  local p = f.farewellSeat
  local l = screen.layout
  local k = l.size / 576
  local key = vapor and "stain-vapor" or "stain"
  local film = require("UIBSTower/EndgameArena").openFilm(screen, key, "BSTower/art/scene-fx/end-" .. key .. ".bytes")
  local cx, cy = l.x + (p % 8 * 72 + 36) * k, l.y + (math.floor(p / 8) * 72 + 36) * k
  local name = vapor and "LastStainVapor" or "LastStain"
  if side then
    k = side / 144
    cx, cy = portraitX + 72 * k, portraitY + 97 * k
    name = "Target" .. name
    screen:image(name, film.texture, cx + film.x * k, cy + film.y * k, film.w * k, film.h * k, nil, nil, nil, nil, false, film.premultiplied)
    return
  end
  
  local function paint(time)
    local n = math.floor(math.max(0, time) % 3200 * film.count / 3200)
    film:upload(film.texture, n)
    screen:image(name, film.texture, cx + film.x * k, cy + film.y * k, film.w * k, film.h * k, nil, nil, nil, nil, false, film.premultiplied)
  end
  
  paint(screen.clock or 0)
  if film.count > 1 then
    screen.animations[#screen.animations + 1] = paint
  end
end

function Watch.sanctum(screen, f)
  local p = f.farewellSeat
  if f.terminalRoom ~= "blood" or type(p) ~= "number" then
    return
  end
  if type(f.lastBlood) == "number" then
    Watch.stain(screen, f, false)
    if f.lastCue ~= "again" then
      Watch.stain(screen, f, true)
    end
  else
    local l = screen.layout
    local k = l.size / 576
    screen:image("LastMabel", screen:texture("mabel"), l.x + p % 8 * 72 * k, l.y + (math.floor(p / 8) * 72 - 1) * k, 72 * k, 72 * k)
  end
end

function Watch.board(screen, opacity)
  local l = screen.layout
  
  local function edge(id, x, y, w, h)
    if 0 < w and 0 < h then
      screen:box("LastOuter" .. id, x, y, w, h, outside)
    end
  end
  
  edge("Left", 0, 0, l.x, l.height)
  edge("Right", l.x + l.size, 0, l.width - l.x - l.size, l.height)
  edge("Top", l.x, 0, l.size, l.y)
  edge("Bottom", l.x, l.y + l.size, l.size, l.height - l.y - l.size)
  screen:box("LastBoardShade", 0, 0, l.width, l.height, U.Color(0.0196078431372549, 0.00784313725490196, 0.0392156862745098, opacity))
end

function Watch.draw(screen, session, key)
  local l = screen.layout
  local film = require("UIBSTower/EndgameArena").openFilm(screen, key, "BSTower/art/scene-fx/end-" .. key .. ".bytes")
  local times = key == "watch" and {
    175,
    403,
    784
  } or {
    540,
    998,
    1230
  }
  local k = l.size / 430
  
  local function paint()
    local t = session.storyBeat.age
    local u = math.min(1, t / session.storyBeat.span)
    Watch.board(screen, key == "watch" and 0.7 or 0.3 * (1 - u))
    film:upload(film.texture, math.min(film.count - 1, math.floor(t * 0.03 + 1.0E-7)))
    screen:image("LastWatch", film.texture, l.x + l.size / 2 + film.x * k, l.y + l.size / 2 + film.y * k, film.w * k, film.h * k, nil, nil, nil, nil, false, film.premultiplied)
    for i, at in ipairs(times) do
      if t >= at and not session.journeyMarks[i] then
        session.journeyMarks[i] = true
        session.sound:play("fxWatchLand", 0.25)
      end
    end
  end
  
  paint()
  screen.animations[#screen.animations + 1] = paint
end

return Watch
