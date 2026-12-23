local Bank = require("BSTower/ArtBank")
local U = CS.UnityEngine
local Eye = {}

local function axis(start, size, core)
  if 2 <= start and start + size <= 574 then
    return {
      {
        0,
        size,
        start,
        size
      }
    }
  end
  local inset = math.floor((size - core) / 2 + 0.5)
  local inner = math.max(2, math.min(574 - core, start + inset))
  local left, right = math.max(2, start), math.min(574, start + size)
  return {
    {
      0,
      inset,
      left,
      inner - left
    },
    {
      inset,
      core,
      inner,
      core
    },
    {
      inset + core,
      size - inset - core,
      inner + core,
      right - inner - core
    }
  }
end

local function pieces(ui, id, count)
  local names = {}
  for i = 1, count do
    names[i] = id .. "Part" .. i
    ui:node(names[i], "RawImage", 0, 0, 0, 0)
    ui.nodes[names[i]].go:SetActive(false)
  end
  local index = 0
  local l, k = ui.layout, ui.layout.size / 576
  return function(entry, sx, sy, sw, sh, x, y, w, h)
    Bank.draw(entry, sx, sy, sw, sh, x, y, w, h, false, function(_, path, px, py, pw, ph, u, v, uw, vh)
      index = index + 1
      local g = ui:node(names[index], "RawImage", l.x + px * k, l.y + py * k, pw * k, ph * k)
      g.texture = ui:sourceTexture(path)
      g.uvRect = U.Rect(u, v, uw, vh)
    end)
  end, function()
    for i = index + 1, count do
      ui.nodes[names[i]].go:SetActive(false)
    end
    index = 0
  end
end

function Eye.draw(ui, p, lift, playback, front, beat, duration, cue)
  local frenzy = beat and beat.id == "frenzy" and beat
  local center = math.floor(p / 8) * 72 + 36 + require("UIBSTower/EndgameArena").rowOffset("abyssEye")
  local body = ui.bank:lookup("sheet", "body-abyssEye")
  local face = ui.bank:lookup("sheet", "body-abyssEye-face")
  local w, h, fw, fh = body.w / 48, body.h, face.w / 48, face.h / 7
  local k = ui.layout.size / 576
  
  local function geometry(ms)
    local x, y = p % 8 * 72 + 36, center + 40 - lift(ms) / k
    local eyeRow = 0
    if playback and playback.receipt.p == p then
      local score = playback.score
      if score.hideAt and playback.age >= score.hideAt then
        return
      end
      local i = playback.poseIndex or 1
      while score.poses[i + 1] and score.poses[i + 1][1] <= math.floor(playback.age * 0.06) do
        i = i + 1
      end
      local pose = score.poses[i]
      if pose then
        x, y, eyeRow = x + pose[2], y + pose[3], pose[9] or 0
      end
    elseif frenzy and duration and 0 < duration then
      local u = frenzy.age / duration
      local swell = math.max(0, math.min(1, u / 0.36, (1 - u) / 0.27))
      eyeRow = math.floor(6 * swell * swell * (3 - 2 * swell) + 0.5)
    end
    local left, top = math.floor(x - w / 2 + 0.5), math.floor(y - (h / 2 + 40) + 0.5)
    return math.floor(ms / 50) % 48, left, top, eyeRow
  end
  
  local function layer(isFace)
    if isFace and (cue == "eyeArrival" or cue == "wake" or cue == "bloom") then
      local lids = require("UIBSTower/EndgameArena").openFilm(ui, "eyeBloom", "BSTower/art/scene-fx/end-eye-bloom.bytes")
      if lids.count == 129 then
        do
          local function paint(ms)
            local age = beat and beat.age or 0
            
            local index = 24
            if cue == "eyeArrival" then
              index = math.floor((age / (duration or 3200) - 0.875) * 192)
            elseif cue == "bloom" then
              index = 24 + math.floor(age * 0.06)
            end
            lids:upload(lids.texture, math.max(0, math.min(lids.count - 1, index)))
            local l = ui.layout
            local x = p % 8 * 72 + 36 + lids.x
            local y = center - math.floor(lift(ms) / k + 0.5) + lids.y
            ui:image("LastEyeLids", lids.texture, l.x + x * k, l.y + y * k, lids.w * k, lids.h * k, 0, 0, lids.w, lids.h, false, lids.premultiplied)
          end
          
          paint(ui.clock or 0)
          ui.animations[#ui.animations + 1] = paint
          return
        end
      end
    end
    local emit, finish = pieces(ui, "FoeEye" .. p .. (isFace and "Face" or "Mist"), isFace and 2 or 18)
    local frame, x, y, pose
    
    local function paint(ms)
      local index, left, top, row = geometry(ms)
      if index == frame and left == x and top == y and row == pose then
        return
      end
      frame, x, y, pose = index, left, top, row
      if index then
        local xs, ys = axis(left, w, 112), axis(top, h, 52)
        if isFace then
          local cx = #xs == 1 and xs[1][3] + w / 2 or xs[2][3] + 56
          local cy = #ys == 1 and ys[1][3] + h / 2 or ys[2][3] + 26
          emit(face, index * fw, row * fh, fw, fh, cx - fw / 2, cy - fh / 2, fw, fh)
        else
          for _, col in ipairs(xs) do
            for _, r in ipairs(ys) do
              if col[4] > 0 and r[4] > 0 then
                emit(body, index * w + col[1], r[1], col[2], r[2], col[3], r[3], col[4], r[4])
              end
            end
          end
        end
      end
      finish()
    end
    
    paint(ui.clock or 0)
    ui.animations[#ui.animations + 1] = paint
  end
  
  layer(false)
  if front then
    ui.eyeFaces[#ui.eyeFaces + 1] = function()
      layer(true)
    end
  else
    layer(true)
  end
end

return Eye
