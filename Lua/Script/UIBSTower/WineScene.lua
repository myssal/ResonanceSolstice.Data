local BoardFilm = require("UIBSTower/BoardFilm")
local StoryFilm = require("UIBSTower/StoryFilm")
local Wine = {}

local function hide(ui, id)
  local node = ui.nodes[id]
  if node then
    node.go:SetActive(false)
  end
end

function Wine.perch(world)
  local v = world:floor().wineStory
  local qx, qy = v.seat % 8 * 72 + 36, math.floor(v.seat / 8) * 72 + 36
  local x = qx + (qx < 288 and 55 or -55)
  local y = math.max(22, qy - 22)
  local p = world.state.pos
  local low = 36 > math.abs(p % 8 * 72 + 36 - x) and math.abs(math.floor(p / 8) * 72 + 36 - y) < 45
  return x, low and math.min(550, qy + 26) or y, qx, qy, low
end

local function draw(ui, id, name, ms, x, y, alpha)
  ui.wineLayers = ui.wineLayers or {}
  BoardFilm.draw(ui, ui.wineLayers, id, "BSTower/art/scene-fx/wine-" .. name .. ".bytes", ms, x, y, alpha)
end

function Wine.close(ui)
  BoardFilm.release(ui, ui.wineLayers)
  ui.wineLayers = nil
end

function Wine.tracePortrait(ui, x, y, size)
  local k = size / 144
  local anchorX, anchorY = x + 72 * k, y + 87 * k
  
  local function layer(id, name)
    local film = ui.wineLayers and ui.wineLayers["BSTower/art/scene-fx/wine-" .. name .. ".bytes"]
    if film then
      ui:image(id, film.tex, anchorX + film.x * k, anchorY + film.y * k, film.w * k, film.h * k, nil, nil, nil, nil, false, film.premultiplied)
    end
  end
  
  layer("TargetTrace", "pool")
  layer("TargetTraceMist", StoryFilm.open(ui, "wine").mist)
end

function Wine.ground(ui, session)
  local w = session.world
  local f = w:floor()
  local burst = f.terminalRoom == "ash" and f.lastCue == "burst"
  local court = burst or f.terminalRoom == "ash" and (f.lastCue == "silence" or f.lastCue == "return")
  if w.state.floor ~= 22 and not court then
    if ui.wineLayers then
      Wine.close(ui)
    end
    return
  end
  local v = f.wineStory
  if not court and (type(v) ~= "table" or v.phase == "off" or v.phase == "wine") then
    return
  end
  local m = StoryFilm.open(ui, "wine")
  local x, y
  if court then
    x, y = f.mabelSeat % 8 * 72 + 36, f.mabelSeat // 8 * 72 + 36 + 24
  else
    local _, _, qx, qy = Wine.perch(w)
    x, y = qx, qy
  end
  local submerged = court and f.cellar and ui:wineContact(x, y + 10)
  local art
  if not submerged then
    art = ui.bank:lookup("sheet", "event-bloodMistExecution")
  end
  local k, l = ui.layout.size / 576, ui.layout
  local c = session.data.config.cinematics.wineAmbush
  local hit = burst and StoryFilm.open(ui, "endgame").rows["court-burst"].burst or 2810 + c.flightMs + c.chargeMs + c.castMs
  
  local function paint()
    local settled = not burst and (court or f.grid[v.seat + 1].decoration == "mabelTrace")
    local alpha = court and 1 - require("UIBSTower/StageStory").returnProgress(session) or 1
    local age = settled and math.huge or session.storyBeat and session.storyBeat.age - hit or -1
    if age < 0 then
      return
    end
    if submerged then
      local slot = age < 750 and math.floor(age / 25) or 30 + math.floor(session.elapsedMs % 3200 * 0.03)
      draw(ui, "WinePool", "cellarBlood", (slot + 0.1) / 0.06, x, y + 10, alpha)
    elseif 750 <= age then
      if art then
        for i = 1, #art.pages do
          hide(ui, "WineStainPage" .. i)
        end
      end
      draw(ui, "WinePool", "pool", session.elapsedMs % 3200 * 0.5, x, y, alpha)
    elseif art then
      hide(ui, "WinePool")
      local slot = 1 + math.floor(age / 25)
      local left, top = x - 49, y - 31
      local x0, y0 = math.max(0, left), math.max(0, top)
      local width, height = math.min(576, left + 124) - x0, math.min(576, top + 78) - y0
      for i = 1, #art.pages do
        hide(ui, "WineStainPage" .. i)
      end
      ui:frame("WineStain", art, slot % 3 * 152 + (x0 - left) * 152 / 124, 704 + math.floor(slot / 3) * 96 + (y0 - top) * 96 / 78, width * 152 / 124, height * 96 / 78, l.x + x0 * k, l.y + y0 * k, width * k, height * k)
      for i = 1, #art.pages do
        ui.nodes["WineStainPage" .. i].graphic.color = CS.UnityEngine.Color(1, 1, 1, alpha)
      end
    end
    local rise = math.max(0, math.min(1, (age - 290) / 780))
    if 0 < rise then
      draw(ui, "WineMist", m.mist, session.elapsedMs % 9600, x, y, alpha * rise * rise * (3 - 2 * rise))
    end
  end
  
  if art then
    for i = 1, #art.pages do
      ui:node("WineStainPage" .. i, "RawImage", 0, 0, 0, 0)
      hide(ui, "WineStainPage" .. i)
    end
  end
  ui:node("WinePool", "RawImage", 0, 0, 0, 0)
  hide(ui, "WinePool")
  ui:node("WineMist", "RawImage", 0, 0, 0, 0)
  hide(ui, "WineMist")
  ui.animations[#ui.animations + 1] = paint
  paint()
end

function Wine.actors(ui, session, foreground)
  local w = session.world
  if w.state.floor ~= 22 then
    return
  end
  local v = w:floor().wineStory
  if type(v) ~= "table" or v.phase == "off" or v.phase == "done" then
    return
  end
  local _, _, x, y, low = Wine.perch(w)
  local l, k = ui.layout, ui.layout.size / 576
  local m = StoryFilm.open(ui, "wine")
  local c = session.data.config.cinematics.wineAmbush
  local charge = 2810 + c.flightMs
  local hit = charge + c.chargeMs + c.castMs
  if foreground and v.phase ~= "strike" then
    return
  end
  if not foreground and v.phase ~= "strike" and (v.phase ~= "wine" or session.opening and session.opening.cg) then
    return
  end
  
  local function paint()
    local age = session.storyBeat and session.storyBeat.age or 0
    if not foreground then
      if age < hit then
        ui:image("WineMabel", ui:texture("mabel"), l.x + (x - 36) * k, l.y + (y + 34 - 71) * k, 72 * k, 72 * k)
      else
        hide(ui, "WineMabel")
      end
      return
    end
    if not session.storyBeat or session.storyBeat.span == 0 then
      return
    end
    local elapsed = age - charge
    if 0 <= elapsed and elapsed < c.chargeMs + c.castMs + 410 then
      draw(ui, "WineArrow", m.arrows[v.seat + 1][low and 2 or 1], elapsed, x, y)
    else
      hide(ui, "WineArrow")
    end
    if age >= hit then
      draw(ui, "WineBurst", m.bursts[x < 288 and 1 or 2], age - hit, x, y)
    end
  end
  
  if foreground then
    for _, id in ipairs({"WineArrow", "WineBurst"}) do
      ui:node(id, "RawImage", 0, 0, 0, 0)
      hide(ui, id)
    end
  end
  ui.animations[#ui.animations + 1] = paint
  paint()
end

function Wine.appear(ui, age, x, y)
  draw(ui, "WineAssemble", StoryFilm.open(ui, "wine").appear, age, x, y)
end

return Wine
