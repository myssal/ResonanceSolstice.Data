local Norden = {}
local Film = require("UIBSTower/StoryFilm")

local function clip(x)
  return math.max(0, math.min(1, x))
end

local function definitions(screen)
  return Film.open(screen, "norden")
end

local function draw(screen, id, name, ms, x, y, k, dx, dy)
  Film.draw(screen, id, definitions(screen)[name], ms, x, y, k, dx, dy)
end

function Norden.item(screen, id, art, x, y, size, attach, lift, watchTime)
  if art == "norden-hole" then
    local cel = definitions(screen)[art]
    local tex = screen:sourceTexture(cel.pages[1])
    local h = size * cel.h / cel.w
    screen:image(id, tex, x, y + (size - h) / 2, size, h, 0, 0, cel.w, cel.h)
    return true
  end
  if art == "goldenMead" and not screen.data.config.loot.sprites[art] then
    local path = "BSTower/art/treasure/cut-goldenMead"
    if not screen:sourceTexture(path) then
      return false
    end
    local sheet = {
      w = 384,
      h = 288,
      pages = {
        {
          0,
          0,
          384,
          288,
          path
        }
      }
    }
    screen:flipbook(id, sheet, 8, 6, 2800, x, y, size, size, false, 0, lift)
    if attach then
      attach(id .. "Page1")
    end
    return true
  end
  if art ~= "rabbitWatch" and art ~= "rabbitChest" and art ~= "rabbitKey" and art ~= "candy" then
    return false
  end
  if screen.data.config.loot.sprites[art] then
    return false
  end
  local sheet = screen.bank:lookup("sheet", "cut-" .. art)
  if not sheet then
    return false
  end
  if art ~= "rabbitWatch" then
    screen:flipbook(id, sheet, 8, 6, 2400, x, y, size, size, false, 0, lift)
    if attach then
      attach(id .. "Page1")
    end
    return true
  end
  local cel = sheet.w / 8
  local previous, lastY = {}
  if not watchTime and #sheet.pages > 1 then
    for i = 1, 4 do
      screen:reservePages(id .. i, sheet)
    end
  end
  
  local function paint(ms)
    local py = y - (lift and lift(ms) or 0)
    if py ~= lastY then
      previous = {}
      lastY = py
    end
    local seconds = 36595 + math.floor(ms / 1000)
    local frames = {
      63,
      math.floor(seconds / 720) % 60,
      64 + math.floor(seconds / 60) % 60,
      128 + seconds % 60
    }
    for i, f in ipairs(frames) do
      if previous[i] ~= f then
        for page = 1, #sheet.pages do
          local old = screen.nodes[id .. i .. "Page" .. page]
          if old then
            old.go:SetActive(false)
          end
        end
        screen:frame(id .. i, sheet, f % 8 * cel, math.floor(f / 8) * cel, cel, cel, x, py, size, size)
        if attach then
          for page = 1, #sheet.pages do
            local node = id .. i .. "Page" .. page
            if screen.nodes[node] then
              attach(node)
            end
          end
        end
        previous[i] = f
      end
    end
  end
  
  if not watchTime then
    screen.animations[#screen.animations + 1] = paint
  end
  paint(watchTime or screen.clock or 0)
  local stars = screen.bank:lookup("sheet", "cut-rabbitWatchGlints")
  if stars then
    if watchTime then
      local frame = math.floor(watchTime / 2400 * 48) % 48
      local w, h = stars.w / 8, stars.h / 6
      screen:frame(id .. "Glints", stars, frame % 8 * w, math.floor(frame / 8) * h, w, h, x, y, size, size)
    else
      screen:flipbook(id .. "Glints", stars, 8, 6, 2400, x, y, size, size, false, 0, lift)
    end
    if attach then
      attach(id .. "GlintsPage1")
    end
  end
  return true
end

function Norden.guestSeat(world)
  for p = 0, 63 do
    local raw = world:tile(p)
    if (raw.visit or raw).kind == "nordenWatch" then
      return p
    end
  end
end

function Norden.board(screen, session)
  local world = session.world
  if world.state.floor ~= 10 then
    return
  end
  local f, l = world:floor(), screen.layout
  local beat = session.storyBeat and session.storyBeat.id
  local live = beat == "nordenArrival" or beat == "nordenDeparture" or session.opening and session.dialogId == "nordenVisit"
  if not live and type(f.nordenHoleSeat) ~= "number" then
    return
  end
  local shell = f.nordenHoleSeat
  if type(shell) ~= "number" then
    local layout = require("BSTower/WorldLateAdapter")(world, require("BSTower/WorldStoryLayout"), true)
    shell = layout.nordenHoleSeat(f)
  end
  if type(shell) ~= "number" then
    shell = f.start
  end
  local k = l.size / 576
  
  local function at(p)
    return l.x + (p % 8 * 72 + 36) * k, l.y + (math.floor(p / 8) * 72 + 36) * k
  end
  
  local sx, sy = at(shell)
  local guest = Norden.guestSeat(world)
  local gx, gy = at(guest or shell)
  local cfg = screen.data.config
  local c, n = cfg.cinematics.nordenVisit, cfg.loot.norden
  local visitor = screen.bank:lookup("image", "loot-norden")
  local cel = definitions(screen)["norden-hole"]
  local hole = screen:sourceTexture(cel.pages[1])
  local west = f.library and shell % 8 > 0 and world:tile(shell - 1)
  local besideShelf = west and west.surface == "bookcase"
  
  local function shaft()
    local sink = beat == "nordenArrival" and (session.storyBeat.age - c.sinkAtMs) / n.sinkMs or 1
    local u = clip((sink - 0.16) / 0.68)
    local w = 0 < u and math.max(1, math.floor(cel.w * math.sqrt(u) + 0.5)) or 0
    local h = 0 < u and math.max(1, math.floor(cel.h * u + 0.5)) or 0
    local inset = 36 - math.floor(w / 2)
    local overlap = besideShelf and math.max(0, 8 - inset - 2) or 0
    screen:image("NordenHole", hole, sx + (inset - 36) * k, sy + math.floor(18 - h / 2 + 0.5) * k, w * k, h * k, overlap * cel.w, 0, cel.w, cel.h)
    return sink
  end
  
  local initialSink = shaft()
  if not live or not guest then
    return
  end
  if session.opening then
    local frames = definitions(screen)
    screen:sourceTexture(frames["norden-jump"].pages[1])
    if 0 < (session.storyPage or 0) then
      screen:sourceTexture(frames["norden-gift"].pages[1])
    end
  end
  
  local function paint(layers, initialSink)
    local elapsed = beat and session.storyBeat.age or 0
    local sink = initialSink or beat == "nordenArrival" and shaft() or 1
    local parent = screen.boardLayer
    
    local function row(index)
      screen.boardLayer = layers and layers.rows[math.floor(index)] or parent
    end
    
    row(shell / 8)
    if beat == "nordenArrival" and sink < 1 then
      draw(screen, "NordenShell", shell == f.start and "norden-shell-stair" or "norden-shell", math.max(0, sink) * n.sinkMs, sx, sy, k, 72, 92)
    elseif screen.nodes.NordenShell then
      screen.nodes.NordenShell.go:SetActive(false)
    end
    row(guest / 8)
    if beat == "nordenDeparture" then
      local transfer = clip(elapsed / n.fadeMs)
      local u = clip((transfer - 0.1) / 0.48)
      local travel = u * u * (3 - 2 * u)
      local depth = math.floor(guest / 8) + 0.5 + (math.floor(shell / 8) - math.floor(guest / 8)) * clip(transfer / 0.58)
      row(depth)
      local x = gx + math.floor((sx - gx) * travel / k + 0.5) * k
      local y = gy + math.floor((sy - gy) * travel / k + 0.5) * k
      if transfer < 1 then
        draw(screen, "NordenJumps", "norden-jump", elapsed, x, y, k, 84, 115)
      elseif screen.nodes.NordenJumps then
        screen.nodes.NordenJumps.go:SetActive(false)
      end
      row(guest / 8)
      local fall = elapsed - c.dropAt * n.fadeMs
      if 0 <= fall then
        draw(screen, "NordenGift", "norden-gift", fall, gx, gy, k, 40, 72)
      end
    elseif session.opening and (session.storyPage or 0) >= math.min(#cfg.dialogues.nordenVisit, n.fadeLine) - 1 then
      local age = session.elapsedMs - session.lineStarted
      draw(screen, "NordenFarewell", "norden-farewell", age % 780, gx, gy, k, 56, 56)
    elseif visitor then
      screen:frame("NordenGuest", visitor, 0, 0, visitor.w, visitor.h, gx - 36 * k, gy - 41 * k, 72 * k, 72 * k)
    end
    screen.boardLayer = parent
  end
  
  return function(layers)
    local function update()
      paint(layers)
    end
    
    screen.animations[#screen.animations + 1] = update
    paint(layers, initialSink)
  end
end

return Norden
