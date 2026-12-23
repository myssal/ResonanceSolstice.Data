local Film = require("UIBSTower/CombatFilm")
local U = CS.UnityEngine
local BoardFilm = {}

function BoardFilm.draw(ui, layers, id, path, ms, x, y, alpha)
  local a = layers[path]
  if not a then
    a = assert(Film.openPath(path, ui.key), path)
    a.tex = U.Texture2D(a.w, a.h, U.TextureFormat.RGBA32, false)
    a.tex.filterMode = U.FilterMode.Point
    a.tex.wrapMode = U.TextureWrapMode.Clamp
    layers[path] = a
  end
  local i = math.max(0, math.min(a.count - 1, math.floor(ms * 0.06)))
  a:upload(a.tex, i)
  local left, top = x + a.x, y + a.y
  local x0, y0 = math.max(0, left), math.max(0, top)
  local w, h = math.min(576, left + a.w) - x0, math.min(576, top + a.h) - y0
  if w <= 0 or h <= 0 then
    if ui.nodes[id] then
      ui.nodes[id].go:SetActive(false)
    end
    return
  end
  local l, k = ui.layout, ui.layout.size / 576
  ui:image(id, a.tex, l.x + x0 * k, l.y + y0 * k, w * k, h * k, x0 - left, y0 - top, w, h, false, a.premultiplied)
  ui.nodes[id].graphic.color = U.Color(1, 1, 1, alpha or 1)
end

function BoardFilm.release(ui, layers, released)
  for _, a in pairs(layers or {}) do
    local path = a.path
    a:closeReader()
    U.Object.Destroy(a.tex)
    if not released or not released[path] then
      ResManager:UnloadRes(path, false, ui.key)
      if released then
        released[path] = true
      end
    end
  end
end

return BoardFilm
