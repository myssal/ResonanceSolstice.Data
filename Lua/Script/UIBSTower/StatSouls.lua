local Souls = {}
local rows = {
  gemRed = 0,
  gemBlue = 1,
  gemYellow = 2,
  soulFragment = 3
}
local gems = {
  red = "gemRed",
  blue = "gemBlue",
  yellow = "gemYellow"
}

function Souls.art(tile)
  if tile.type == "yellowSoul" then
    return "gemYellow"
  end
  if tile.kind == "gem" then
    return gems[tile.color]
  end
  if tile.kind == "soulFragment" then
    return "soulFragment"
  end
end

function Souls.phase(p)
  return (p % 8 * 11 + math.floor(p / 8) * 7) % 48
end

function Souls.icon(ui, node, art, x, y, side, phase)
  if not rows[art] then
    return false
  end
  if ui.data.config.loot.sprites[art] then
    local image = ui.bank:lookup("image", "loot-" .. art)
    if not image then
      return false
    end
    ui:frame(node, image, 0, 0, image.w, image.h, x, y, side, side)
  else
    local sheet = ui.bank:lookup("sheet", "cut-" .. art)
    if not sheet then
      return false
    end
    ui:flipbook(node, sheet, 8, 6, 2800, x, y, side, side, false, phase)
  end
  return true
end

function Souls.ground(ui, world)
  local f = world:floor()
  local strength = ui.data.config.interface.sceneShadow.localLight
  if strength <= 0 or f.terminalRoom == "parlor" then
    return
  end
  local l = ui.layout
  local scale = l.size / 576
  local path = "BSTower/art/scene-fx/stat-soul-light"
  for p = 0, 63 do
    local art = Souls.art(world:shownTile(p))
    if art then
      local top = math.floor(p / 8) * 72 + 28
      local height = math.min(50, 576 - top)
      local raw = ui:node("StatSoulLight" .. p, "RawImage", l.x + (p % 8 * 72 + 2) * scale, l.y + top * scale, 68 * scale, height * scale)
      raw.texture = ui:sourceTexture(path)
      raw.uvRect = CS.UnityEngine.Rect(0, 1 - (rows[art] * 25 + height / 2) / 100, 1, height / 200)
      raw.color = CS.UnityEngine.Color(1, 1, 1, strength / 100)
    end
  end
end

return Souls
