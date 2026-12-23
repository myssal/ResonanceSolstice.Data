local Glyph = {chineseStyle = "serif"}
local U = CS.UnityEngine
local Film = require("UIBSTower/CombatFilm")

function Glyph.close(ui)
  if ui.trainAtlas then
    if ui.trainAtlas.code then
      U.Object.Destroy(ui.trainAtlas.code)
    end
    U.Object.Destroy(ui.trainAtlas.tex)
    ui.trainAtlas = nil
  end
end

function Glyph.style(ui)
  local lang = ui.data.languageId
  if lang == "zh-CN" or lang == "zh-TW" then
    return Glyph.chineseStyle
  end
  return "ja"
end

function Glyph.open(ui)
  local style = Glyph.style(ui)
  local lang = style == "serif" and "zh" or style
  if ui.trainAtlas and ui.trainAtlas.lang == lang then
    return ui.trainAtlas
  end
  Glyph.close(ui)
  local path = "BSTower/art/scene-fx/train-ink-" .. lang .. ".bytes"
  local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
  local bytes = Film.inflate(assert(read(ResManager, path, ui.key, false)).bytes)
  ResManager:UnloadRes(path, false, ui.key)
  local cut = assert(bytes:find("\n", 1, true))
  local header = ui.data.decode(bytes:sub(1, cut - 1))
  local names = header.chars
  local index, n = {}, 0
  for _, cp in utf8.codes(names) do
    index[utf8.char(cp)] = {
      x = n % 16 * 32,
      y = n // 16 * 32
    }
    n = n + 1
  end
  local h, strips = math.ceil(n / 16) * 32, {}
  for _, entry in ipairs(header.strips) do
    strips[entry[1]] = {
      y = h,
      w = entry[2]
    }
    h = h + 32
  end
  assert(#bytes - cut == 512 * h * 4)
  local tex = U.Texture2D(512, h, U.TextureFormat.RGBA32, false)
  tex.filterMode = U.FilterMode.Point
  tex.wrapMode = U.TextureWrapMode.Clamp
  tex:LoadRawTextureData(bytes:sub(cut + 1))
  tex:Apply(false, true)
  ui.trainAtlas = {
    tex = tex,
    index = index,
    strips = strips,
    lang = lang,
    h = h
  }
  return ui.trainAtlas
end

function Glyph.courtCode(ui)
  local atlas = Glyph.open(ui)
  if atlas.code then
    return atlas.code
  end
  local path = "BSTower/art/scene-fx/train-court-code.bytes"
  local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
  local bytes = Film.inflate(assert(read(ResManager, path, ui.key, false)).bytes)
  ResManager:UnloadRes(path, false, ui.key)
  assert(#bytes == 1499136)
  local tex = U.Texture2D(256, 1464, U.TextureFormat.RGBA32, false)
  tex.filterMode = U.FilterMode.Point
  tex.wrapMode = U.TextureWrapMode.Clamp
  tex:LoadRawTextureData(bytes)
  tex:Apply(false, true)
  atlas.code = tex
  return tex
end

function Glyph.strip(ui, id, text, x, y, scale, height, color, a, b, useUI, right)
  local atlas = Glyph.open(ui)
  local line = useUI and atlas.strips["ui:" .. ui.data.languageId .. ":" .. text] or atlas.strips[text]
  a, b = a or 0, b or 32
  local n = utf8.len(text)
  local advance = math.min(25, 480 / math.max(1, n))
  local w = math.max(1, math.floor((line and line.w or math.ceil((n + 1) * advance) + 2) * scale + 0.5))
  local left = math.floor(x - w / 2 + 0.5)
  local y0 = math.floor(a * height / 32 + 0.5)
  local y1 = math.floor(b * height / 32 + 0.5)
  local top = math.floor(y + 0.5) + y0
  local visible = right and math.max(0, math.min(w, right - left)) or w
  local node = ui.nodes[id]
  if node and node.draftInk then
    for _, child in ipairs(node.draftInk) do
      child.go:SetActive(false)
    end
    node.draftInk = nil
  end
  if not line then
    ui:image(id, atlas.tex, left, top, visible, y1 - y0, 0, 0, 1, 1)
    node = ui.nodes[id]
    node.graphic.color = U.Color(0, 0, 0, 0)
    if right and not node.mask then
      node.mask = node.go:AddComponent(typeof(U.UI.RectMask2D))
    end
    node.draftInk = {}
    local previous = ui.clipParent
    ui.clipParent = node.rect
    local j = 0
    for _, cp in utf8.codes(text) do
      local ch = utf8.char(cp)
      local tile = atlas.index[ch]
      local key = id .. "Draft" .. j
      local cx = w / 2 + (j - (n - 1) / 2) * advance * scale
      local width = advance * scale * 32 / 26
      if tile then
        ui:image(key, atlas.tex, cx - width / 2, 0, width, y1 - y0, tile.x, tile.y + a, 32, b - a)
        ui.nodes[key].graphic.color = color
      else
        if not node.mask then
          node.mask = node.go:AddComponent(typeof(U.UI.RectMask2D))
        end
        key = key .. "Text"
        ui:label(key, ch, cx - width, -y0 - height / 2, 2 * width, 2 * height, math.max(1, math.floor(25 * scale + 0.5)), true, color)
      end
      node.draftInk[j + 1] = ui.nodes[key]
      j = j + 1
    end
    ui.clipParent = previous
    return
  end
  ui:image(id, atlas.tex, left, top, visible, y1 - y0, 0, line.y + a, line.w * visible / w, b - a)
  ui.nodes[id].graphic.color = color
end

return Glyph
