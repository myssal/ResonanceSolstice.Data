local Film = require("UIBSTower/CombatFilm")
local U = CS.UnityEngine
local Boss = {}

function Boss.draw(ui, t, p, x, y, k, flip, lift, form, reveal)
  if not ui.bossCycles then
    local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    ui.bossCycles = ui.data.decode(read(ResManager, "BSTower/config/boss-idle.json", nil, false).text)
  end
  local name = form or t.type
  if name == "oldKing" and (t.mirrorsCleared or 0 < (t.mirrorsLeft or 0) and t.hp and t.hp <= math.max(1, math.floor((t.maxHp or t.hp) / 100))) then
    name = "oldKingAwake"
  end
  local cycle = ui.bossCycles[name]
  if not cycle then
    return false
  end
  ui.bossBodies = ui.bossBodies or {}
  local film = ui.bossBodies[name]
  if not film then
    local path = "BSTower/art/pixel-refined/idle-" .. name .. ".bytes"
    film = assert(Film.openPath(path, ui.key), path)
    film.path = path
    ui.bossBodies[name] = film
    film.texture = U.Texture2D(film.w, film.h, U.TextureFormat.RGBA32, false)
    film.texture.filterMode = U.FilterMode.Point
    film.texture.wrapMode = U.TextureWrapMode.Clamp
  end
  film.drawn = ui.bossDraw
  local l = ui.layout
  local left = (x - l.x) / k + 36 + (flip and -film.x - film.w or film.x)
  
  local function paint(ms)
    local frame = math.floor(ms % cycle * film.count / cycle)
    film:upload(film.texture, frame)
    local top = (y - l.y - lift(ms)) / k + 36 + film.y
    local x0, y0 = math.max(0, left), math.max(0, top)
    local x1, y1 = math.min(576, left + film.w), math.min(576, top + film.h)
    if reveal then
      local fraction = reveal(ms)
      if fraction <= 0 then
        ui:node("Entity" .. p, "RawImage", 0, 0, 0, 0)
        return
      end
      y0 = math.max(y0, top + math.floor(film.h * (1 - fraction)))
    end
    if x0 < x1 and y1 > y0 then
      ui:image("Entity" .. p, film.texture, l.x + x0 * k, l.y + y0 * k, (x1 - x0) * k, (y1 - y0) * k, flip and film.w - (x1 - left) or x0 - left, y0 - top, x1 - x0, y1 - y0, flip, film.premultiplied)
    end
  end
  
  paint(ui.clock or 0)
  ui.animations[#ui.animations + 1] = paint
  return true
end

local slots = {
  {
    -29,
    20,
    11
  },
  {
    29,
    19,
    35
  },
  {
    67,
    -1,
    4
  },
  {
    -68,
    -3,
    27
  },
  {
    94,
    -55,
    20
  },
  {
    -95,
    -53,
    42
  }
}

function Boss.mirrors(ui, t, p, x, y, k, lift, playback)
  if not t.guardian or t.ashTrial then
    return
  end
  local before = math.min(6, t.mirrorsLeft or 0)
  local count, at = before
  if playback and playback.receipt.p == p then
    local reaction = playback.reaction
    if 0 < before and playback.score.interrupt and 0 < #reaction.hits then
      count, at = before - 1, reaction.hits[#reaction.hits].at
    elseif before == 0 and not t.mirrorsCleared then
      local hp = playback.receipt.enemyHp
      local floor = math.max(1, math.floor((t.maxHp or hp) / 100))
      for _, event in ipairs(reaction.hits) do
        hp = hp - (event.hit.damage or 0)
        if hp == floor then
          count, at = 6, event.at
          break
        end
      end
    end
  end
  local n = math.max(count, before)
  if n == 0 then
    return
  end
  local sheet = ui:sourceTexture("BSTower/art/spell-fx/king-mirrors")
  if not sheet then
    return
  end
  local reduced = ui.popupReduced
  
  local function paint(ms)
    local age = at and playback.age - at or math.huge
    local center = y + 36 * k - lift(ms)
    for i = 1, n do
      local id = "KingMirror" .. p .. "_" .. i
      local born, lost = i > before, i > count and 0 <= age
      local elapsed = age - (not (not born or reduced) and math.floor((i - 1) / 2) * 50 or 0)
      if born and elapsed < 0 or lost and elapsed >= (reduced and 150 or 480) then
        ui:node(id, "RawImage", x, y, 0, 0)
      else
        local slot = slots[i]
        local phase = (math.floor(ms / 60) + slot[3]) % 48
        local frame = reduced and slot[3] or phase
        if lost then
          frame = 56 + math.floor(elapsed / (reduced and 10 or 30))
        elseif born and not reduced and elapsed < 240 then
          frame = 48 + math.floor(elapsed / 30)
        end
        local bob = reduced and 0 or math.floor(3 * math.sin(phase * math.pi / 24) + 0.5)
        ui:image(id, sheet, x + (4 + slot[1]) * k, center + (slot[2] + bob - 32) * k, 64 * k, 64 * k, frame % 8 * 64, math.floor(frame / 8) * 64, 64, 64, slot[1] < 0)
      end
    end
  end
  
  paint(ui.clock or 0)
  ui.animations[#ui.animations + 1] = paint
end

function Boss.release(ui, all)
  for name, film in pairs(ui.bossBodies or {}) do
    if all or film.drawn ~= ui.bossDraw then
      film:closeReader()
      U.Object.Destroy(film.texture)
      ResManager:UnloadRes(film.path, false, ui.key)
      ui.bossBodies[name] = nil
    end
  end
end

return Boss
