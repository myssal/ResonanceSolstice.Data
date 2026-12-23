local U = CS.UnityEngine
local Data = require("BSTower/Data")
local Film = require("UIBSTower/CombatFilm")
local Masonry = require("UIBSTower/Masonry")
local Wall = require("UIBSTower/KaiserWallBlood")
local M = {}
local floor, min, max = math.floor, math.min, math.max

local function catalog(ui)
  if not ui.bossDeathCatalog then
    local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    ui.bossDeathCatalog = Data.decode(assert(read(ResManager, "BSTower/config/boss-deaths.json", nil, false)).text)
  end
  return ui.bossDeathCatalog
end

function M.open(ui, id)
  local rows = catalog(ui).films
  local desc = rows[id]
  if not desc then
    return
  end
  local path = "BSTower/art/spell-fx/seq-boss-death-" .. id .. ".bytes"
  local film = assert(Film.openPath(path, ui.key, nil, true), path)
  film.fps, film.duration = desc.fps, desc.duration
  return film
end

local function texture(w, h)
  local tex = U.Texture2D(w, h, U.TextureFormat.RGBA32, false)
  tex.filterMode = U.FilterMode.Point
  tex.wrapMode = U.TextureWrapMode.Clamp
  return tex
end

function M.disposeFilm(ui, film)
  film:closeReader()
  if film.texture then
    U.Object.Destroy(film.texture)
  end
  ResManager:UnloadRes(film.path, false, ui.key)
end

local function hide(ui, id)
  local node = ui.nodes[id]
  if node then
    node.go:SetActive(false)
  end
end

local function plane(ui, id, tex, x, y, mirror, premultiplied)
  local left, top = max(0, x), max(0, y)
  local width, height = min(576, x + tex.width) - left, min(576, y + tex.height) - top
  if width <= 0 or height <= 0 then
    hide(ui, id)
    return
  end
  local l = ui.layout
  local k = l.size / 576
  ui:image(id, tex, l.x + left * k, l.y + top * k, width * k, height * k, mirror and tex.width - left + x - width or left - x, top - y, width, height, mirror, premultiplied)
end

function M.frame(ui, id, film, age, x, y, mirror)
  if not film or age < 0 or age >= film.duration then
    hide(ui, id)
    return
  end
  if not film.texture then
    film.texture = texture(film.w, film.h)
  end
  film:upload(film.texture, min(film.count - 1, floor(age * film.fps / 1000)))
  local left = mirror and x - film.x - film.w or x + film.x
  plane(ui, id, film.texture, left, y + film.y, mirror, film.premultiplied)
end

local function round(x)
  return floor(x + 0.5)
end

local function clamp(x)
  return max(0, min(1, x))
end

local ink = {
  string.char(102, 22, 42, 255),
  string.char(149, 28, 50, 255),
  string.char(179, 43, 64, 255)
}
local wet = {
  string.char(202, 59, 75, 255),
  string.char(230, 91, 98, 255)
}
local clear = string.rep("\000", 2304)

local function fan(ui, id, field, age)
  if age < 0 or 1540 < age then
    hide(ui, id)
    return
  end
  local tick = floor(age * 60 / 1000 + 1.0E-6)
  if tick ~= field.fanTick then
    local mark, gravity, plate = field.mark, field.gravity, field.plate
    field.fanTick = tick
    local rows = {}
    
    local function dab(x, y, w, h, color)
      local left, right = max(0, x), min(576, x + w)
      if left >= right then
        return
      end
      local run = string.rep(color, right - left)
      for yy = max(0, y), min(576, y + h) - 1 do
        local index = 576 - yy
        local row = rows[index] or clear
        rows[index] = row:sub(1, left * 4) .. run .. row:sub(right * 4 + 1)
      end
    end
    
    local function capsule(points, color)
      local top, bottom = 576, 0
      for _, p in ipairs(points) do
        top = min(top, p[2])
        bottom = max(bottom, p[2])
      end
      for y = max(0, floor(top)), min(575, floor(bottom)) do
        local line = y + 0.5
        local left, right = math.huge, -math.huge
        local a = points[#points]
        for _, b in ipairs(points) do
          if line >= a[2] ~= (line >= b[2]) then
            local x = a[1] + (b[1] - a[1]) * (line - a[2]) / (b[2] - a[2])
            left = min(left, x)
            right = max(right, x)
          end
          a = b
        end
        if left < right then
          local x = math.ceil(left - 0.5)
          dab(x, y, math.ceil(right - 0.5) - x, 1, color)
        end
      end
    end
    
    for i, p in ipairs(field.jets) do
      local ox, oy, vx, vy, drag, life, birth, r, trail, tone, shine = table.unpack(p)
      local t = (tick * 1000 / 60 - birth) / 1000
      if 0 <= t and t <= life + 0.2 and (not plate.hits[i] or t < plate.hits[i]) then
        do
          local x0, y0 = mark.x + mark.dir * ox, mark.y + oy
          vx = vx * mark.dir
          
          local function at(ms)
            return x0 + vx * ms / (1 + drag * ms), y0 + vy * ms + 0.5 * gravity * ms * ms
          end
          
          if life <= t then
            if 2 <= r then
              local u = (t - life) / 0.2
              local spread = 1 - math.exp(-5 * u)
              local x, y = at(life)
              local rx = round(r * (0.65 + 0.72 * spread))
              local tone = string.char(123, 28, 49, round(194 * (1 - u)))
              x, y = round(x), round(y)
              dab(x - rx, y, rx * 2 + 1, 2, tone)
              dab(x + (0 <= vx and 1 or -1) * round((3 + r) * spread), round(y - 10.8 * u * (1 - u)), 2, 1, tone)
            end
          else
            do
              local flow = 1 - clamp((t - 0.065) / 0.29)
              local prev = max(0, t - trail * (0.35 + 0.65 * flow))
              local x, y = at(t)
              local xx, yy = at(prev)
              local dx, dy = x - xx, y - yy
              local length = max(1.0E-5, math.sqrt(dx * dx + dy * dy))
              dx, dy = dx / length, dy / length
              r = r * (0.69 + 0.31 * flow)
              local nx, ny = -dy * r, dx * r
              x, y, xx, yy = round(x), round(y), round(xx), round(yy)
              local color = ink[tone < 0.22 and 1 or tone < 0.72 and 2 or 3]
              capsule({
                {
                  xx + nx * 0.39,
                  yy + ny * 0.39
                },
                {
                  x + nx,
                  y + ny
                },
                {
                  x + dx * r * 0.675,
                  y + dy * r * 0.675
                },
                {
                  x - nx,
                  y - ny
                },
                {
                  xx - nx * 0.39,
                  yy - ny * 0.39
                }
              }, color)
              local w, h = max(1, round(r * 1.37)), max(1, round(r * 1.19))
              dab(x - floor(w / 2), y - floor(h / 2), w, h, color)
              if 0.68 < shine and 1.65 <= r then
                dab(x - 1, y - 1, max(1, floor(r * 0.64)), 1, wet[0.9 < shine and 2 or 1])
              end
            end
          end
        end
      end
    end
    for y = 1, 576 do
      rows[y] = rows[y] or clear
    end
    field.fan = field.fan or texture(576, 576)
    field.fan:LoadRawTextureData(table.concat(rows))
    field.fan:Apply(false, false)
  end
  plane(ui, id, field.fan, 0, 0, false)
end

local function discard(ui, state)
  if state.plate.texture then
    U.Object.Destroy(state.plate.texture)
  end
  if state.fan then
    U.Object.Destroy(state.fan)
  end
  for _, film in pairs(state.films) do
    M.disposeFilm(ui, film)
  end
end

local function receivingWalls(ui, f, mark)
  local large = mark.type == "oldKing" or mark.type == "abyssEye"
  if not large or f.terminalRoom ~= "blood" then
    return Masonry.layout(f.grid)
  end
  if not ui.bossSanctumWalls then
    local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    local packed = assert(read(ResManager, "BSTower/art/scene-fx/sanctum-boss-wall-mask.bytes", nil, false)).bytes
    local body, pitch = {}, 578
    for y = 0, 575 do
      local row = (y + 1) * pitch
      for i = 0, 71 do
        local bits = packed:byte(y * 72 + i + 1)
        if bits ~= 0 then
          for x = 0, 7 do
            if bits & 1 << x ~= 0 then
              body[row + i * 8 + x + 1] = true
            end
          end
        end
      end
    end
    ui.bossSanctumWalls = {body = body, pitch = pitch}
  end
  return ui.bossSanctumWalls
end

local function effectState(ui, session, seat, mark, layout, live)
  local states = ui.bossDeathFields or {}
  ui.bossDeathFields = states
  local key = tostring(session.record and session.record.runId) .. "/" .. session.world.state.floor .. "/" .. seat
  local d = catalog(ui)
  local jets = d.jets[mark.type]
  if not jets then
    return
  end
  local field = states[key]
  local now = ui.clock or 0
  local start = live and now - (session.playback.age - live.at) or now - d.mistSettle
  local same = field and field.mark.type == mark.type and field.mark.x == mark.x and field.mark.y == mark.y and field.mark.dir == mark.dir and field.mark.footY == mark.footY
  if same and field.plate.layout ~= layout then
    if field.plate.texture then
      U.Object.Destroy(field.plate.texture)
    end
    field.plate = Wall.project(mark, jets, d.gravity, layout)
    field.fanTick = nil
  elseif not same then
    if field then
      discard(ui, field)
    end
    field = {
      mark = mark,
      jets = jets,
      gravity = d.gravity,
      plate = Wall.project(mark, jets, d.gravity, layout),
      films = {},
      start = start
    }
    states[key] = field
  end
  field.used = ui.bossDraw
  return field
end

local function filmFor(ui, field, kind)
  if not field.films[kind] then
    field.films[kind] = M.open(ui, kind .. "-" .. field.mark.type)
  end
  return field.films[kind]
end

local function mist(ui, id, field, age)
  if age < 54 then
    hide(ui, id)
    return
  end
  local film = filmFor(ui, field, "mist")
  local settle = catalog(ui).mistSettle
  if age >= film.duration then
    local interval = (film.count - 1) * 1000 / film.fps - settle
    age = settle + interval - math.abs((age - settle) % (interval * 2) - interval)
  end
  local mark = field.mark
  M.frame(ui, id, film, age, mark.mistX or mark.x, mark.footY, mark.dir < 0)
end

local function floorEffects(ui, session, foreground)
  local f = session.world:floor()
  local playback = session.playback
  local live = playback and (playback.score.bossBlood or playback.score.edithBlood)
  local marks = type(f.bossBlood) == "table" and f.bossBlood or {}
  local edith = type(f.edithMist) == "table" and f.edithMist
  local edithMark = edith and type(edith.mark) == "table" and edith.mark
  if not live and not next(marks) and not edithMark then
    return
  end
  local entries = {}
  for p, mark in pairs(marks) do
    local seat = tonumber(p)
    if seat and seat % 1 == 0 and 0 <= seat and seat < 64 and type(mark) == "table" and type(mark.x) == "number" and type(mark.y) == "number" and type(mark.footY) == "number" and (mark.dir == 1 or mark.dir == -1) then
      entries[seat] = mark
    end
  end
  if edithMark and type(edith.p) == "number" and type(edithMark.x) == "number" and type(edithMark.y) == "number" and (edithMark.dir == 1 or edithMark.dir == -1) then
    local p = edith.p
    local x = type(edith.x) == "number" and edith.x or (p % 8 + 0.5 + session.world:centerOffset("dullEagle")) * 72
    local y = type(edith.y) == "number" and edith.y or (floor(p / 8) + 0.5) * 72
    entries[p] = {
      type = "dullEagle",
      x = edithMark.x,
      y = edithMark.y,
      dir = edithMark.dir,
      mistX = x,
      footY = y
    }
  end
  if live then
    entries[playback.receipt.p] = live.mark
  end
  for p, mark in pairs(entries) do
    local active = live and p == playback.receipt.p and live or nil
    local field = effectState(ui, session, p, mark, receivingWalls(ui, f, mark), active)
    if field then
      do
        local function register(id, paint)
          ui:node(id, "RawImage", 0, 0, 0, 0)
          
          local function draw(clock)
            local age = active and playback.age - active.at or clock - field.start
            paint(age)
          end
          
          draw(ui.clock or 0)
          ui.animations[#ui.animations + 1] = draw
        end
        
        if not foreground then
          local id = "BossWallBlood" .. p
          register(id, function(age)
            if 0 <= age and Wall.uploadProjection(field.plate, active and age or math.huge) then
              plane(ui, id, field.plate.texture, field.plate.x, field.plate.y, false)
            else
              hide(ui, id)
            end
          end)
        end
        if foreground == (mark.type == "abyssEye") then
          local id = "BossBloodMist" .. p
          register(id, function(age)
            mist(ui, id, field, age)
          end)
        end
      end
    end
  end
end

function M.floor(ui, session)
  floorEffects(ui, session, false)
end

function M.foreground(ui, session)
  floorEffects(ui, session, true)
end

function M.air(ui, playback, pose)
  local cue = playback.score.bossBlood or playback.score.edithBlood
  if not cue then
    return
  end
  local mark = cue.mark
  local field = effectState(ui, playback.session, playback.receipt.p, mark, receivingWalls(ui, playback.session.world:floor(), mark), cue)
  if not field then
    return
  end
  playback.bossBloodField = field
  local age = playback.age - cue.at
  if mark.type == "dullEagle" then
    local burst = 0 <= age and age < 930 and filmFor(ui, field, "burst") or nil
    fan(ui, "BossBloodFan", field, burst and age < burst.duration and age or -1)
    M.frame(ui, "BossBloodGlint", burst, age, mark.x, mark.y, 0 > mark.dir)
    return
  end
  fan(ui, "BossBloodFan", field, age)
  local charging = age < 0
  local film = charging and age >= -cue.windup and filmFor(ui, field, "charge") or not charging and age < 330 and filmFor(ui, field, "glint") or nil
  M.frame(ui, "BossBloodGlint", film, charging and age + cue.windup or age, mark.x + (charging and pose[2] or 0), mark.y + (charging and pose[3] or 0), 0 > mark.dir)
end

function M.finishAir(ui, playback)
  local field = playback.bossBloodField
  if not field then
    return
  end
  if field.fan then
    U.Object.Destroy(field.fan)
    field.fan = nil
  end
  field.fanTick = nil
  for _, kind in ipairs({
    "charge",
    "glint",
    "burst"
  }) do
    if field.films[kind] then
      M.disposeFilm(ui, field.films[kind])
      field.films[kind] = nil
    end
  end
end

function M.release(ui, all)
  local states = ui.bossDeathFields
  if not states then
    return
  end
  for key, field in pairs(states) do
    if all or field.used ~= ui.bossDraw then
      discard(ui, field)
      states[key] = nil
    end
  end
end

return M
