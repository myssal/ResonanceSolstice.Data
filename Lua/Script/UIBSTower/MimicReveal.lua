local Film = require("UIBSTower/BoardFilm")
local Index = require("UIBSTower/StoryFilm")
local U = CS.UnityEngine
local M = {}

function M.open(session, p, chest)
  local s = session.world.state
  local dx, dy = s.pos % 8 - p % 8, math.floor(s.pos / 8) - math.floor(p / 8)
  local row = Index.open(session.screen, "mimic")[chest .. "/" .. dx .. "," .. dy .. (p < 8 and "/top" or "")]
  if not row then
    return
  end
  session.mimicReveal = {
    p = p,
    age = 0,
    path = "BSTower/art/scene-fx/" .. row .. ".bytes",
    layers = {}
  }
  session:stopInput()
  session:render()
end

function M.close(session)
  local m = session.mimicReveal
  if not m then
    return
  end
  local ui = session.screen
  Film.release(ui, m.layers)
  if ui.layout then
    ui.stage.anchoredPosition = U.Vector2(0, -ui.layout.offsetY)
  end
  session.mimicReveal = nil
end

local function shake(u, start, duration, strength)
  local t = (u - start) / duration
  if t < 0 or 1 <= t then
    return 0
  end
  return strength * (1 - t) ^ 2 * math.cos(t * math.pi * 7)
end

function M.step(session, dt)
  local m = session.mimicReveal
  if not m then
    return
  end
  local cfg = session.data.config.mimicReveal
  local previous = m.age / cfg.durationMs
  m.age = m.age + dt
  local u = m.age / cfg.durationMs
  local gains = (session.data.config.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
  if previous < 0.26 and 0.26 <= u then
    session.sound:play("punch", gains["treasure-ui_updateMimicReveal_punch"])
  end
  if previous < 0.74 and 0.74 <= u then
    session.sound:play("stepB", gains["treasure-ui_updateMimicReveal_stepB"])
  end
  if 1 <= u then
    M.close(session)
    session:render()
    return
  end
  local l = session.screen.layout
  local dx = cfg.shakePx * (shake(u, 0.26, 0.3, 1) + shake(u, 0.74, 0.22, 0.62)) * l.scale
  session.screen.stage.anchoredPosition = U.Vector2(dx, -l.offsetY - dx * math.cos(u * 63) * 0.55)
end

function M.draw(ui, session)
  local m = session.mimicReveal
  if not m then
    return
  end
  local x, y = m.p % 8 * 72 + 36, math.floor(m.p / 8) * 72 + 36
  
  local function paint()
    Film.draw(ui, m.layers, "MimicReveal", m.path, m.age, x, y)
  end
  
  ui.animations[#ui.animations + 1] = paint
  paint()
end

return M
