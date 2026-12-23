local M = {}
local masonry = require("UIBSTower/Masonry")
local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local recessed = {
  [5713977] = 4400944,
  [7744054] = 6365742,
  [4856875] = 3873060,
  [3152163] = 2758432,
  [9778241] = 7809077,
  [12144976] = 9846594
}

local function sample(tex)
  if type(tex) == "function" then
    return tex
  end
  local raw, fmt, channels = masonry.rawPixels(tex)
  local w, h = tex.width, tex.height
  if fmt == CS.UnityEngine.TextureFormat.ARGB32 then
    return function(x, y)
      local n = ((h - y - 1) * w + x) * 4 + 1
      local a, r, g, b = raw:byte(n, n + 3)
      return r, g, b, a
    end
  elseif fmt == CS.UnityEngine.TextureFormat.BGRA32 then
    return function(x, y)
      local n = ((h - y - 1) * w + x) * 4 + 1
      local b, g, r, a = raw:byte(n, n + 3)
      return r, g, b, a
    end
  end
  return function(x, y)
    local n = ((h - y - 1) * w + x) * channels + 1
    local r, g, b, a = raw:byte(n, n + channels - 1)
    return r, g, b, a or 255
  end
end

function M.tiledStone(ui, depth, field)
  local board = require("UIBSTower/Board")
  local scene = masonry.stoneKey(field)
  local profile = scene ~= "" and ui.data.catalog.scene.lighting[scene]
  
  local function reader(id)
    local material = ui.materials and ui.materials[id .. scene]
    if material then
      local rows = material.rows
      return function(x, y)
        return rows[y + 1]:byte(x * 4 + 1, x * 4 + 3)
      end
    end
    local read = sample(ui:texture(id))
    local kind = (id == "deepFloorDark" or id == "floorDark") and "floorDark" or "floorLight"
    local grade = masonry.paletteReader(kind, ui.data.config.interface.boardPalette[kind], profile and profile.stone)
    return function(x, y)
      return grade(read(x, y))
    end
  end
  
  local tiles, readers = {}, {}
  return function(x, y)
    local p = y // 72 * 8 + x // 72
    local tile = tiles[p]
    if not tile then
      local id, sx, sy = board.ground(p, depth, false)
      readers[id] = readers[id] or reader(id)
      tile = {
        readers[id],
        sx,
        sy
      }
      tiles[p] = tile
    end
    return tile[1](tile[2] + x % 72, tile[3] + y % 72)
  end
end

function M.bake(f, seed, limit, ground, small, large, sliced)
  local cells, marks = f.grid, f.groundBlood
  if type(marks) ~= "table" or #marks == 0 or limit == 0 then
    return
  end
  local pass = {}
  local body
  for i, t in ipairs(cells) do
    local p = i - 1
    pass[p] = p ~= f.start and p ~= f.exit and t.kind ~= "wall" and t.kind ~= "door" and not t.openGate and not t.prisonGate and (not f.maidenInstalled or p ~= f.exit + 8)
    if t.kind == "fallenHero" then
      body = p
    end
  end
  
  local function open(x, y)
    return 0 <= x and x < 8 and 0 <= y and y < 8 and pass[y * 8 + x]
  end
  
  local hash = (seed ~ (f.index + 1) * 199) * 73244475 & 4294967295
  hash = hash ~ hash >> 16
  local stampS, stampL, stone = sample(small), sample(large), sample(ground)
  local deposit = {}
  local rowMin, rowMax = {}, {}
  local left, top, right, bottom = 576, 576, -1, -1
  for i = 1, min(limit, #marks) do
    local m = marks[i]
    local p = m.p
    if pass[p] then
      local col, row, first = p % 8, p // 8, marks[1].p
      local major = m.writing or i == 1 or i == 3 and abs(col - first % 8) + abs(row - first // 8) >= 2
      local x, y = col * 72 + m.dx, row * 72 + m.dy
      local w, h, columns = major and 152 or 64, major and 96 or 56, major and 2 or 4
      local art, mirror, turn = m.art, m.flip, false
      if major and not m.writing then
        art = ((hash & 3) + (i == 1 and 0 or 1 + (hash >> 3) % 3)) % 4
        if i == 1 and body and abs(body % 8 - col) + abs(body // 8 - row) == 1 then
          local bx, by = body % 8 - col, body // 8 - row
          x, y = col * 72 + 36 + bx * 33, row * 72 + 36 + by * 33
          turn = by ~= 0
          mirror = 0 < (turn and by or bx)
        else
          local west, east = open(col - 1, row) or false, open(col + 1, row) or false
          local north, south = open(col, row - 1) or false, open(col, row + 1) or false
          local horizontal = (west and 1 or 0) + (east and 1 or 0)
          local vertical = (north and 1 or 0) + (south and 1 or 0)
          turn = horizontal < vertical or vertical == horizontal and hash >> 7 + i & 1 == 1
          if turn and north ~= south then
            y = row * 72 + 36 + (south and 17 or -17)
          end
          if not turn and east ~= west then
            x = col * 72 + 36 + (east and 17 or -17)
          end
        end
      end
      local sw, sh = turn and h or w, turn and w or h
      local x0, y0 = x - sw // 2, y - sh // 2
      local read = major and stampL or stampS
      for dy = max(0, y0), min(575, y0 + sh - 1) do
        if sliced and dy % 8 == 0 then
          coroutine.yield()
        end
        for dx = max(0, x0), min(575, x0 + sw - 1) do
          local cx, cy = dx // 72, dy // 72
          if abs(cx - col) <= 1 and abs(cy - row) <= 1 and open(cx, cy) and (cx == col or cy == row or open(cx, row) or open(col, cy)) then
            local u, v = dx - x0, dy - y0
            if turn then
              u, v = v, h - 1 - u
            end
            if mirror then
              u = w - 1 - u
            end
            local r, g, b, a = read(art % columns * w + u, art // columns * h + v)
            if 0 < a then
              local k = dy * 576 + dx
              deposit[k] = r << 24 | g << 16 | b << 8 | a
              if not rowMin[dy] or dx < rowMin[dy] then
                rowMin[dy] = dx
              end
              if not rowMax[dy] or dx > rowMax[dy] then
                rowMax[dy] = dx
              end
              left, right = min(left, dx - 2), max(right, dx + 2)
              top, bottom = min(top, dy - 2), max(bottom, dy + 2)
            end
          end
        end
      end
    end
  end
  if left > right then
    return
  end
  left, right = max(left, 0), min(right, 575)
  top, bottom = max(top, 0), min(bottom, 575)
  
  local function lum(x, y)
    local r, g, b = stone(x, y)
    return r + g * 2 + b >> 2
  end
  
  local rows, clear = {}, string.char(0, 0, 0, 0)
  for y = bottom, top, -1 do
    if sliced and y % 4 == 0 then
      coroutine.yield()
    end
    local uy, dy = max(0, y - 2), min(575, y + 2)
    local lo = max(left, min((rowMin[y] or 578) - 2, rowMin[uy] or 576, rowMin[dy] or 576))
    local hi = min(right, max((rowMax[y] or -3) + 2, rowMax[uy] or -1, rowMax[dy] or -1))
    if lo > hi then
      lo, hi = left, left - 1
    end
    local row = {
      clear:rep(lo - left)
    }
    for x = lo, hi do
      local k = y * 576 + x
      local lx, rx = max(0, x - 2), min(575, x + 2)
      local d = deposit[k]
      local color
      if pass[y // 72 * 8 + x // 72] and (d or deposit[y * 576 + lx] or deposit[y * 576 + rx] or deposit[uy * 576 + x] or deposit[dy * 576 + x]) then
        local l = lum(x, y)
        local relief = (lum(lx, y) + lum(rx, y) + lum(x, uy) + lum(x, dy)) * 0.25 - l
        if d then
          local alpha = d & 255
          if alpha == 255 or alpha > ((x & 1) * 2 + (y & 1)) * 64 + 31 then
            local c = d >> 8
            if -6 <= relief or c ~= 5713977 and c ~= 7744054 then
              color = (4 <= relief or l < 39) and (recessed[c] or c) or c
            end
          end
        elseif 5 <= relief then
          color = 4400944
        end
      end
      row[#row + 1] = color and string.char(color >> 16 & 255, color >> 8 & 255, color & 255, 255) or clear
    end
    row[#row + 1] = clear:rep(right - hi)
    rows[#rows + 1] = table.concat(row)
  end
  return {
    x = left,
    y = top,
    w = right - left + 1,
    h = bottom - top + 1,
    bytes = table.concat(rows)
  }
end

return M
