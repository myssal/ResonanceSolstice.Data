local ArtBank = {}
ArtBank.__index = ArtBank

function ArtBank.open(data)
  local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(CS.UnityEngine.TextAsset))
  local asset = assert(get(ResManager, "BSTower/config/art-index.json", nil, false))
  return setmetatable(data.decode(asset.text), ArtBank)
end

function ArtBank:lookup(group, id)
  local key = self.ids[group] and self.ids[group][id]
  local entry = key and self.textures[key]
  if entry or type(id) ~= "string" then
    return entry
  end
  if group == "sheet" and id:sub(1, 4) == "cut-" then
    return self.textures["equipment-fx/" .. id]
  elseif group == "image" and id:sub(1, 5) == "loot-" then
    return self.textures["user-art/equipment/" .. id:sub(6)]
  end
  return nil
end

function ArtBank.draw(image, sx, sy, sw, sh, dx, dy, dw, dh, flipX, emit)
  sw, sh = sw or image.w, sh or image.h
  sx, sy = sx or 0, sy or 0
  if sw <= 0 or sh <= 0 or dw <= 0 or dh <= 0 then
    return
  end
  local scaleX, scaleY = dw / sw, dh / sh
  for i, page in ipairs(image.pages) do
    local px, py, pw, ph = page[1], page[2], page[3], page[4]
    local x, y = math.max(sx, px), math.max(sy, py)
    local right, bottom = math.min(sx + sw, px + pw), math.min(sy + sh, py + ph)
    if x < right and y < bottom then
      local u, v = (x - px) / pw, 1 - (bottom - py) / ph
      local uw, vh = (right - x) / pw, (bottom - y) / ph
      local left = x - sx
      if flipX then
        left = sw - (right - sx)
        u, uw = u + uw, -uw
      end
      emit(i, page[5], dx + left * scaleX, dy + (y - sy) * scaleY, (right - x) * scaleX, (bottom - y) * scaleY, u, v, uw, vh)
    end
  end
end

return ArtBank
