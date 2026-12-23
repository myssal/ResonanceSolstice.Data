local U = CS.UnityEngine
local M = {}
local fieldPath = "BSTower/art/scene-fx/kaiser-residue-mask.bytes"
local poolPath = "BSTower/art/scene-fx/kaiser-residue-ground"
local W, H = 188, 134
local floor, min, max = math.floor, math.min, math.max

local function clamp(x)
  return min(1, max(0, x))
end

local function round(x)
  return floor(x + 0.5)
end

local function prepare(ui)
  local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
  local raw = read(ResManager, fieldPath, ui.key, false).bytes
  assert(#raw == W * H * 4 + 16384, "Unexpected Kaiser field dimensions")
  local noise = {}
  for y = 0, 127 do
    local row = {
      raw:byte(W * H * 4 + y * 128 + 1, W * H * 4 + (y + 1) * 128)
    }
    for i, v in ipairs(row) do
      noise[y * 128 + i] = v
    end
  end
  local opacity = {}
  for i = 0, 1024 do
    opacity[i] = round(235 * (i / 1024) ^ 0.86 * 0.66)
  end
  local segments, active = {}, {}
  local blanks = 0
  for y = H - 1, 0, -1 do
    for x = 0, W - 1 do
      local i = y * W + x
      local mass, soot = 0, 0
      if 15 <= y then
        local j = (i - 15 * W) * 4
        local spread, low
        spread, low, soot = raw:byte(j + 2, j + 4)
        mass = (raw:byte(i * 4 + 1) * 0.52 + spread * 0.61 + low * 0.54) / 255
      end
      if mass == 0 then
        blanks = blanks + 1
      else
        if 0 < blanks then
          segments[#segments + 1] = string.rep("\000", blanks * 4)
          blanks = 0
        end
        local slot = #segments + 1
        segments[slot] = ""
        active[#active + 1] = {
          slot,
          x,
          y,
          mass,
          soot / 255
        }
      end
    end
  end
  if 0 < blanks then
    segments[#segments + 1] = string.rep("\000", blanks * 4)
  end
  local tex = U.Texture2D(W, H, U.TextureFormat.RGBA32, false)
  tex.filterMode = U.FilterMode.Point
  tex.wrapMode = U.TextureWrapMode.Clamp
  return {
    texture = tex,
    noise = noise,
    opacity = opacity,
    active = active,
    segments = segments
  }
end

local function upload(f, tick, driftRate)
  if f.tick == tick and f.rate == driftRate then
    return
  end
  f.tick, f.rate = tick, driftRate
  local drift = (tick - 2600) * 0.001 * driftRate
  local time = 2.6 + drift * 0.41
  local windX = drift * 2.6 + 1.7 * math.sin(drift * 0.43)
  local windY = (1 - math.exp(-5.252525252525253)) * 20 + 5 - drift * 0.71 + 0.9 * math.sin(drift * 0.34)
  
  local function noise(x, y)
    return f.noise[floor(y) % 128 * 128 + floor(x) % 128 + 1] / 255
  end
  
  for _, cell in ipairs(f.active) do
    local slot, x, y, mass, soot = table.unpack(cell)
    local roll = noise(x * 0.78 - windX * 0.65 + 3 * time, y * 0.72 - windY * 0.6 - 3 * time)
    local cx = 16 * (roll - 0.5)
    local cy = 12 * (noise(76 + x * 0.58 + 4 * time, 29 + y * 0.67) - 0.5)
    local n = noise(x * 1.42 + cx - windX - 4 * time, y * 1.42 + cy - windY + 2 * time)
    local fine = noise(x * 3.6 + 78 + cy - 6 * time, y * 3.6 + cx + 8 * time)
    local grain = (0.56 * n + 0.3 * roll + 0.14 * fine - 0.5) * 0.57
    local density = clamp((mass * (0.71 + 0.55 * n) + grain * clamp(mass * 6) - 0.09) * 1.1)
    if density <= 0 then
      f.segments[slot] = "\000\000\000\000"
    else
      local black = soot * clamp((0.55 - n) * 5.6)
      local fold = clamp(0.21 + 1.05 * (n - 0.29) + 0.44 * (fine - 0.5) + 0.31 * (roll - 0.5))
      f.segments[slot] = string.char(round((107 + 92 * fold) * (1 - black * 0.66)), round(12 + 39 * fold + 4 * black), round(31 + 35 * fold + 4 * black), f.opacity[round(density * 1024)])
    end
  end
  f.texture:LoadRawTextureData(table.concat(f.segments))
  f.texture:Apply(false, false)
end

local function plane(ui, id, texture, px, py, dw, dh, flip, alpha)
  local x, y = max(0, px), max(0, py)
  local w, h = min(576, px + dw) - x, min(576, py + dh) - y
  if w <= 0 or h <= 0 then
    return
  end
  local l = ui.layout
  local k = l.size / 576
  ui:image(id, texture, l.x + x * k, l.y + y * k, w * k, h * k, (flip and px + dw - x - w or x - px) * texture.width / dw, (y - py) * texture.height / dh, w * texture.width / dw, h * texture.height / dh, flip)
  ui.nodes[id].graphic.color = U.Color(1, 1, 1, alpha)
end

function M.ground(ui, session)
  local world = session.world
  local f = world:floor()
  local p = f.kaiserMistSeat
  if world.state.floor ~= 5 or type(p) ~= "number" or p % 1 ~= 0 or p < 0 or 63 < p or session.kaiserFarewell or session.battle and session.battle.p == p or session.playback and session.playback.receipt.p == p then
    return
  end
  if not ui.kaiserField then
    ui.kaiserField = prepare(ui)
  end
  local fx = ui.kaiserField
  fx.used = ui.bossDraw
  local now = ui.clock or 0
  local run = session.record.runId
  if run ~= ui.kaiserOriginRun then
    ui.kaiserOriginRun = run
    ui.kaiserOrigin = now
  end
  local start = ui.kaiserOrigin or now
  local cfg = ui.data.config.cinematics.kaiserFarewell
  local ageAtEnd = math.max(cfg.bloodTravelMs + cfg.guardHoldMs + cfg.recallMs, 2620) + cfg.endHoldMs
  local flip = f.kaiserMistFlip == true
  local x = (p % 8 + 0.5 + world:centerOffset("kaiser")) * 72
  local top = floor(p / 8) * 72 + 70 - 226
  plane(ui, "KaiserPool", ui:sourceTexture(poolPath), x - (flip and 196 or 188), top - 10, 384, 280, flip, 1)
  
  local function paint(ms)
    local age = ageAtEnd + max(0, ms - start)
    local tick = 2600 + floor((age - 2600) / 80) * 80
    upload(fx, tick, cfg.fogDrift)
    plane(ui, "KaiserVapor", fx.texture, x - 188, top + 18, W * 2, H * 2, flip, cfg.fogOpacity)
  end
  
  paint(now)
  ui.animations[#ui.animations + 1] = paint
end

function M.release(ui, all)
  local f = ui.kaiserField
  if f and (all or f.used ~= ui.bossDraw) then
    U.Object.Destroy(f.texture)
    ResManager:UnloadRes(fieldPath, false, ui.key)
    ui.kaiserField = nil
  end
end

return M
