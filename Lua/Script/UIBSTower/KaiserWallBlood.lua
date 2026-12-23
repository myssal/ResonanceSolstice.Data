local U = CS.UnityEngine
local Masonry = require("UIBSTower/Masonry")
local M = {}
local floor, min, max, ceil = math.floor, math.min, math.max, math.ceil

local function round(x)
  return floor(x + 0.5)
end

local function noise(x, y, k)
  local a, b, c = (x + 47) * 668265261, (y + 79) * 374761393, ((k or 0) + 17) * 2246822507
  local v = (a ~ b ~ c) & 4294967295
  v = (v ~ v >> 15) * 2246822507 & 4294967295
  return (v ~ v >> 13) / 4294967296
end

local tones = {
  string.char(94, 25, 40, 255),
  string.char(120, 28, 45, 255),
  string.char(173, 52, 66, 255)
}

local function patches(blots, id, x, y, vx, vy, r, birth, solid)
  local speed = math.sqrt(vx * vx + vy * vy)
  local dx, dy = vx / speed, vy / speed
  local inset = 2 + r * noise(id, 84)
  local cx, cy = round(x + dx * inset), round(y + dy * inset)
  
  local function dab(runs, x0, y0, w, h, tone)
    for row = y0, y0 + h - 1 do
      local first
      for col = x0, x0 + w do
        if col < x0 + w and solid(col, row) then
          first = first or col
        elseif first then
          runs[#runs + 1] = {
            first,
            row,
            col - first,
            tone
          }
          first = nil
        end
      end
    end
  end
  
  local flecks = {}
  for k = 0, 21 do
    local t = noise(id, k, 87)
    local v = (noise(id, k, 88) - 0.5) * (5 + r * 1.8) * (1 - t * 0.45)
    local f = (t - 0.35) * (11 + r * 3.2)
    local z = max(1, round(r * (1 - t) * (0.3 + noise(id, k, 91) * 0.6)))
    dab(flecks, round(cx + dx * f - dy * v), round(cy + dy * f + dx * v), z + 1, max(1, ceil(z * 0.65)), k % 7 == 0 and 3 or k % 3 == 1 and 2 or 1)
  end
  blots[#blots + 1] = {
    at = birth,
    runs = flecks,
    order = id * 2
  }
  local drip = {}
  local len = floor(3 + r * (0.65 + noise(id, 89) * 1.25))
  for j = 0, len - 1 do
    dab(drip, cx + (j > len * 0.65 and 1 or 0), cy + j, max(1, ceil(r * 0.35 * (1 - j / len))), 1, 2)
  end
  blots[#blots + 1] = {
    at = birth + 170 + noise(id, 90) * 210,
    runs = drip,
    order = id * 2 + 1
  }
end

local function build(f, cfg, x, y, dir, layout)
  local body, pitch = Masonry.bodyMask(layout)
  local left, top = max(0, floor(x - 255)), max(0, floor(y - 151))
  local width, height = min(510, 576 - left), min(427, 576 - top)
  
  local function solid(px, py)
    return px >= left and px < left + width and py >= top and py < top + height and body[(py + 1) * pitch + px + 1]
  end
  
  local blots, id = {}, 0
  for row, wound in ipairs(cfg.wounds) do
    local j = row - 1
    local ox, oy, side, depth, up, elevation = table.unpack(wound)
    for group = 0, 2 do
      local n = 11 - group * 2
      local release = 19 + noise(j, 7) * 75 + group * (119 + noise(j, 22) * 51)
      local vx = side * (1 - group * 0.14) + (noise(j, group, 20) - 0.5) * 92
      local vy = depth - up + (noise(j, group, 23) - 0.5) * 74
      local radius = 2.8 + 2.8 * noise(j, group, 24)
      for k = 0, n - 1 do
        local ratio = k / n
        local scatter = 0.23 + 0.77 * ratio
        local launch = up + (noise(id, 25) - 0.5) * 90 * scatter
        local life = (launch + math.sqrt(launch ^ 2 + 1540 * elevation)) / 770
        local px, py = ox + (noise(id, 26) - 0.5) * 8, oy + (noise(id, 27) - 0.5) * 7
        local ax = vx * (1 + 0.31 * (noise(id, 28) - 0.5)) + scatter * (noise(id, 29) - 0.5) * 76
        local ay = vy + up - launch + (noise(id, 30) - 0.5) * scatter * 80
        local drag = 0.16 + 0.42 * ratio
        local t = 0.035
        while life > t do
          local tx = round(x + dir * (px + ax * t / (1 + drag * t)))
          local ty = round(y + py + ay * t + 385 * t * t)
          if 0 <= tx and 0 <= ty and tx < 576 and ty < 576 and body[(ty + 1) * pitch + tx + 1] then
            local r = min(7, 0.7 + 1.25 * radius * (1 - 0.71 * ratio) * (0.68 + 0.66 * noise(id, 32)))
            local birth = release + ratio * (96 - group * 11) + noise(id, 31) * 13 + 1000 * t
            patches(blots, id, tx, ty, dir * ax / (1 + drag * t) ^ 2, ay + 770 * t, r, birth, solid)
            break
          end
          t = t + 0.012
        end
        id = id + 1
      end
    end
  end
  table.sort(blots, function(a, b)
    return a.at < b.at or a.at == b.at and a.order < b.order
  end)
  local tex = U.Texture2D(width, height, U.TextureFormat.RGBA32, false)
  tex.filterMode = U.FilterMode.Point
  tex.wrapMode = U.TextureWrapMode.Clamp
  return {
    p = f.kaiserMistSeat,
    dir = dir,
    layout = layout,
    x = left,
    y = top,
    w = width,
    h = height,
    texture = tex,
    blots = blots,
    blank = string.rep("\000", width * 4),
    rows = {},
    cursor = 1
  }
end

local function paint(plate, age)
  if plate.age and age < plate.age then
    plate.cursor, plate.rows = 1, {}
  end
  plate.age = age
  local first = plate.cursor
  local blots = plate.blots
  while blots[plate.cursor] and age >= blots[plate.cursor].at do
    for _, run in ipairs(blots[plate.cursor].runs) do
      local i = (run[1] - plate.x) * 4
      local y = plate.h - (run[2] - plate.y)
      local row = plate.rows[y] or plate.blank
      plate.rows[y] = row:sub(1, i) .. string.rep(tones[run[4]], run[3]) .. row:sub(i + 4 * run[3] + 1)
    end
    plate.cursor = plate.cursor + 1
  end
  if plate.cursor == 1 then
    return false
  end
  if first ~= plate.cursor then
    local rows = {}
    for y = 1, plate.h do
      rows[y] = plate.rows[y] or plate.blank
    end
    plate.texture:LoadRawTextureData(table.concat(rows))
    plate.texture:Apply(false, false)
  end
  return true
end

function M.project(mark, jets, gravity, layout)
  local body, pitch
  if type(layout) == "table" then
    body, pitch = layout.body, layout.pitch
  else
    body, pitch = Masonry.bodyMask(layout)
  end
  local large = mark.type == "oldKing" or mark.type == "abyssEye"
  local extent, ceiling = large and 352 or 255, large and 218 or 151
  local left, top = max(0, floor(mark.x - extent)), max(0, floor(mark.y - ceiling))
  local width, height = min(extent * 2, 576 - left), min(large and 530 or 427, 576 - top)
  local hits, blots = {}, {}
  
  local function solid(x, y)
    return x >= left and x < left + width and y >= top and y < top + height and body[(y + 1) * pitch + x + 1]
  end
  
  for i, p in ipairs(jets) do
    local ox, oy, vx, vy, drag, life, birth, r = table.unpack(p, 1, 8)
    local t = 0.035
    while life > t do
      local x = round(mark.x + mark.dir * (ox + vx * t / (1 + drag * t)))
      local y = round(mark.y + oy + vy * t + 0.5 * gravity * t * t)
      if 0 <= x and x < 576 and 0 <= y and y < 576 and body[(y + 1) * pitch + x + 1] then
        hits[i] = t
        if solid(x, y) then
          patches(blots, i - 1, x, y, mark.dir * vx / (1 + drag * t) ^ 2, vy + gravity * t, min(7, 0.7 + 1.25 * r), birth + 1000 * t, solid)
        end
        break
      end
      t = t + 0.012
    end
  end
  table.sort(blots, function(a, b)
    return a.at < b.at or a.at == b.at and a.order < b.order
  end)
  return {
    layout = layout,
    x = left,
    y = top,
    w = width,
    h = height,
    hits = hits,
    blots = blots,
    blank = string.rep("\000", width * 4),
    rows = {},
    cursor = 1
  }
end

function M.uploadProjection(plate, age)
  if #plate.blots == 0 then
    return false
  end
  if not plate.texture then
    plate.texture = U.Texture2D(plate.w, plate.h, U.TextureFormat.RGBA32, false)
    plate.texture.filterMode = U.FilterMode.Point
    plate.texture.wrapMode = U.TextureWrapMode.Clamp
  end
  return paint(plate, age)
end

function M.draw(ui, session)
  local world = session.world
  if world.state.floor ~= 5 then
    return
  end
  local f = world:floor()
  local p = f.kaiserMistSeat
  if type(p) ~= "number" or p % 1 ~= 0 or p < 0 or 63 < p or session.battle and session.battle.p == p or session.playback and session.playback.receipt.p == p then
    return
  end
  local cfg = ui.data.config.cinematics.kaiserFarewell
  local live = session.kaiserFarewell
  local dir = f.kaiserMistFlip == true and -1 or 1
  local layout = Masonry.layout(f.grid)
  local plate = ui.kaiserWall
  if not plate or plate.p ~= p or plate.dir ~= dir or plate.layout ~= layout then
    M.release(ui, true)
    local x = (p % 8 + 0.5 + world:centerOffset("kaiser")) * 72
    plate = build(f, cfg, x + dir * 14, floor(p / 8) * 72 + 70 - 113, dir, layout)
    ui.kaiserWall = plate
  end
  plate.used = ui.bossDraw
  if #plate.blots == 0 then
    return
  end
  local l = ui.layout
  local scale = l.size / 576
  ui:image("KaiserWallStains", plate.texture, l.x + plate.x * scale, l.y + plate.y * scale, plate.w * scale, plate.h * scale)
  local node = ui.nodes.KaiserWallStains
  
  local function refresh()
    node.go:SetActive(paint(plate, live and live.age - cfg.burstMs or math.huge))
  end
  
  refresh()
  if live then
    ui.animations[#ui.animations + 1] = refresh
  end
end

function M.release(ui, all)
  local plate = ui.kaiserWall
  if plate and (all or plate.used ~= ui.bossDraw) then
    U.Object.Destroy(plate.texture)
    ui.kaiserWall = nil
  end
end

return M
