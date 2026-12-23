local Train = {}
local U = CS.UnityEngine
local Memory = require("UIBSTower/MazeMemory")

local function round(x)
  return math.floor(x + 0.5)
end

local function clamp(x)
  return math.max(0, math.min(1, x))
end

local function noise(i)
  local n = (i + 3197) * 73244475 & 4294967295
  n = (n ~ n >> 16) * 73244475 & 4294967295
  return ((n ~ n >> 16) & 4294967295) / 4294967296
end

local function panel(screen, prefix, entry, left, top, scale, clipHeight, visibleNodes)
  return function(id, sx, sy, sw, sh, x, y, w, h, alpha)
    if w <= 0 or h <= 0 then
      return
    end
    local cut = math.min(h, math.max(0, -y))
    local visible = math.min(h - cut, clipHeight - math.max(0, y))
    if visible <= 0 then
      return
    end
    local key = prefix .. id
    screen:frame(key, entry, sx, sy + cut * sh / h, sw, visible * sh / h, left + x * scale, top + math.max(y, 0) * scale, w * scale, visible * scale)
    if visibleNodes then
      visibleNodes[key .. "Page1"] = true
    end
    if alpha then
      for i = 1, 4 do
        local n = screen.nodes[key .. "Page" .. i]
        if n then
          n.graphic.color = U.Color(1, 1, 1, alpha)
        end
      end
    end
  end
end

local function gate(draw, key, x, y, open)
  local left, top = x - 144, y - 42
  local slide = round(72 * (open or 0))
  if slide == 0 then
    draw(key, 0, 288, 288, 84, left, top, 288, 84)
    return
  end
  draw(key .. "Left", 0, 288, 72, 84, left, top, 72, 84)
  draw(key .. "Right", 216, 288, 72, 84, left + 216, top, 72, 84)
  local leaf = 72 - slide
  if 0 < leaf then
    draw(key .. "DoorL", 72 + slide, 288, leaf, 84, left + 72, top, leaf, 84)
    draw(key .. "DoorR", 144, 288, leaf, 84, left + 144 + slide, top, leaf, 84)
  end
end

local passengers = {
  {},
  {
    {
      "emmaRemnantIdle",
      -101,
      232,
      0.16
    },
    {
      "sabinaRemnantIdle",
      102,
      121,
      -0.26
    }
  },
  {
    {
      "emmaRemnantIdle",
      -98,
      80,
      -0.2
    },
    {
      "sabinaRemnantIdle",
      99,
      185,
      0.11
    }
  },
  {
    {
      "emmaRemnantIdle",
      -100,
      121,
      0.3
    },
    {
      "sabinaRemnantIdle",
      103,
      77,
      0
    }
  }
}

local function figure(screen, label, id, x, feet, t, angle, scale, visibleNodes)
  if feet < -24 or 680 < feet then
    return
  end
  local art = screen.bank:lookup("image", "loot-" .. id)
  if not art then
    return
  end
  local cycle = require("UIBSTower/StoryFilm").actorCycle(screen, id)
  local frame = math.floor(t % cycle * 48 / cycle)
  local sole = id:find("^karl") and 80 or 79
  local c, s = math.cos(angle), math.sin(angle)
  local left, top = x - 44 * c + sole * s, feet - 44 * s - sole * c
  local key = "Last" .. label
  screen:box(key .. "Shadow", (x - 16) * scale, (feet - 4) * scale, 32 * scale, 5 * scale, U.Color(0.0196078431372549, 0.00784313725490196, 0.043137254901960784, 0.7411764705882353))
  screen:frame(key, art, frame % 8 * 88, math.floor(frame / 8) * 88, 88, 88, left * scale, top * scale, 88 * scale, 88 * scale)
  screen.nodes[key .. "Page1"].rect.localEulerAngles = U.Vector3(0, 0, -angle * 180 / math.pi)
  visibleNodes[key .. "Shadow"], visibleNodes[key .. "Page1"] = true, true
end

local function station(screen, art, t)
  local l = screen.layout
  local scale = l.height / 540
  local draw = panel(screen, "LastStation", art, 0, 0, scale, 540)
  local x = round(l.width / (2 * scale)) + round(1.7 * math.sin(t * 0.0031) + 0.6 * math.sin(t * 0.012))
  local top = -153 + round(1.3 * math.sin(t * 0.006))
  for i = 0, 2 do
    local y = top + i * 288
    draw("Car" .. i, i % 2 * 288, 0, 288, 288, x - 144, y, 288, 288)
    draw("Light" .. i, (2 + i % 2) * 288, 0, 288, 288, x - 144, y, 288, 288, 0.76 + 0.14 * math.sin(t * 9.0E-4 + i * 0.3) + 0.07 * math.sin(t * 0.0021))
  end
  for car = 0, 2 do
    for _, bay in ipairs({39, 155}) do
      for i = 0, 8 do
        local n = car * 131 + bay * 17 + i * 29
        local life = (noise(n) + t * 0.001 * (0.035 + 0.017 * noise(n + 3))) % 1
        local d = 68 + noise(n + 9) * 107 + life * 12
        local px = round(x + 132 - d)
        local py = round(top + car * 288 + bay + 16 + d * 0.245 + noise(n + 8) * 14 + life * 4)
        if 0 < py and py < 540 then
          screen:box("LastDust" .. n, px * scale, py * scale, (i == 4 and 2 or 1) * scale, scale, U.Color(1, 0.949, 0.796, math.sin(life * math.pi) * (0.18 + 0.46 * noise(n + 2))))
        end
      end
    end
  end
  gate(draw, "Link1", x, top + 288)
  gate(draw, "Link2", x, top + 576)
end

local function coachLayer(screen, id)
  local l = screen.layout
  screen:box(id, l.x, l.y, l.size, l.size, U.Color(0, 0, 0, 0))
  local layer = screen.nodes[id]
  if not layer.mask then
    layer.mask = layer.go:AddComponent(typeof(U.UI.RectMask2D))
  end
  screen.clipParent = layer.rect
end

local function exposure(clock)
  if 1.22 <= clock and clock < 1.62 or 4.57 <= clock and clock < 5.1 then
    return 2
  end
  if 2.73 <= clock and clock < 3.01 or 6.65 <= clock and clock < 7.02 then
    return 3
  end
  return 1
end

local function captions(session)
  local list = {}
  for i, row in ipairs(session.data.config.dialogues.lastSteps) do
    if 8 < i then
      break
    end
    local text = session.data:text("cfg.dialogues.lastSteps." .. row.textId .. ".text", row.text)
    local chars = {}
    for _, code in utf8.codes(text) do
      chars[#chars + 1] = utf8.char(code)
    end
    local cue = i - 1
    local rows = math.max(1, math.ceil(#chars / 12))
    local count = #(text:match("^([A-Za-z]+)%s") or "")
    local echo = {
      table.unpack(chars, 1, 0 < count and count or 2)
    }
    list[i] = {
      chars = chars,
      echo = echo,
      rows = rows,
      per = math.ceil(#chars / rows),
      size = 2 < rows and 26 or 32,
      start = 650 + (math.min(cue, 6) + (cue == 7 and 0.76 or 0.36)) * 1000,
      duration = cue == 6 and 400 or cue == 7 and 240 or 640
    }
  end
  return list
end

local function inkHash(i)
  i = (i ~ i >> 16) * 2146121005 & 4294967295
  i = (i ~ i >> 15) * 2221713035 & 4294967295
  return (i ~ i >> 16) / 4294967296
end

local sideInkY = {
  494,
  83,
  122,
  347,
  321,
  252,
  412,
  463,
  210,
  156,
  394,
  280,
  253,
  216
}
local sideSize = {
  18,
  27,
  21,
  34,
  24,
  30,
  16
}

local function railText(screen, rail, t, scale)
  local l = screen.layout
  local atlas = require("UIBSTower/TrainGlyph").open(screen)
  local count = 0
  
  local function stamp(ch, x, y, size, r, g, b, opacity, angle, stretch, lift)
    count = count + 1
    local id = "LastRailInk" .. count
    local tile = atlas.index[ch] or atlas.index["\226\150\160"]
    local px, py = l.x + round(x) * scale, l.y + round(y) * scale
    screen:image(id, atlas.tex, px, py, 32, 32, tile.x, tile.y, 32, 32)
    screen.nodes[id].graphic.color = U.Color(r / 255, g / 255, b / 255, opacity)
    local rect = screen.nodes[id].rect
    rect.pivot = rail.center
    rect.localEulerAngles = U.Vector3(0, 0, -math.deg(angle or 0))
    local k = round(size * 32 / 26) * scale / 32
    rect.localScale = U.Vector3(k * (stretch or 1), k * (lift or 1), 1)
    rail.live[id] = true
  end
  
  local function sideWords(chars, cue, age)
    for i = 0, 13 do
      local side, seed = i % 2 == 0 and -1 or 1, 97 * cue + 29 * i
      local rank = i // 2
      local near = rank == (side < 0 and 2 or 4)
      local second = rank == (side < 0 and 5 or 1)
      local size = near and 78 or second and 50 or sideSize[rank + 1]
      local delay = near and (cue // 2 + i) % 2 * 92 or second and 66 + noise(seed + 7) * 91 or 32 + noise(seed + 6) * 224
      local elapsed = age - delay
      local u = clamp((age - 640 - noise(seed + 1) * 165) / (950 + noise(seed + 4) * 300))
      if 0 <= elapsed and u < 1 then
        do
          local room = math.max(0, side * (((side < 0 and 0 or l.width) - l.x) / scale - 288))
          local reach = math.min(room - size * 1.1, near and 252 + noise(i + cue) * 43 or 155 + noise(i + cue) * 136)
          local x = 288 + side * math.max(114, reach)
          local y = sideInkY[i + 1] + (noise(i + cue * 51 + 65) - 0.5) * 22
          local edge = ((side < 0 and 0 or l.width) - l.x) / scale - side * size
          local ease, arc = u * u * (3 - 2 * u), math.sin(math.pi * u)
          x = x + (288 + (edge - 288) * (0.68 + 0.29 * noise(seed + 9)) - x) * ease + side * arc * 24 * math.sin(u * 7 + i)
          y = y + (32 + noise(seed + 2) * 512 - y) * ease + (noise(seed + 5) - 0.5) * 175 * arc
          local angle = side * ease * (2.5 + noise(seed + 3) * 4)
          local sx, sy, echo, hot = 0.46 + 0.54 * math.abs(math.cos(ease * (3 + i % 5))), 1, 0, false
          if elapsed < 370 then
            local p = elapsed / (near and 118 or 93 + noise(seed + 8) * 32)
            local wind, hit = math.max(0, 1 - p), math.max(0, p - 1)
            local recoil = math.exp(-hit * 2.35) * math.cos(hit * 6.6)
            local shock = math.max(0, 1 - hit * 0.58) ^ 2 * math.min(1, p * p)
            local tick = math.floor(elapsed / 31)
            sx, sy = 1 + 0.145 * recoil - 0.56 * wind * wind, 1 + 0.24 * recoil - 1.13 * wind * wind
            x = x + side * size * (-0.94 * wind * wind + 0.11 * recoil + 0.19 * shock * (noise(seed + tick + 90) - 0.5))
            y = y + size * ((i % 3 == 1 and -1 or 1) * 0.51 * wind * wind - 0.095 * recoil + 0.15 * shock * (noise(seed + tick + 130) - 0.5))
            angle = angle + side * (0.19 * wind - 0.047 * recoil)
            echo = round(size * (0.24 * wind + 0.13 * shock))
            hot = (near or second) and 0.73 < p and p < 1.18
          end
          local c, s = math.cos(angle), math.sin(angle)
          local alpha = clamp((1 - u) * 4)
          
          local function word(dx, dy, r, g, b)
            for j = 1, #chars do
              local px = (dx + (j - (#chars + 1) * 0.5) * size * 2 / #chars) * sx
              local py = dy * sy
              stamp(chars[j], x + c * px - s * py, y + s * px + c * py, size, r, g, b, alpha, angle, sx * 2 / #chars, sy)
            end
          end
          
          if 0 < echo then
            word(-side * echo, round(echo * 0.43), 142, 9, 37)
          elseif 0.06 < u then
            word(-side * round(1 + 4 * arc), round(2 * arc), 121, 21, 41)
          end
          if hot then
            word(0, 0, 255, 192, 161)
          elseif near or i % 3 == 0 then
            word(0, 0, 255, 103, 87)
          else
            word(0, 0, 148, 23, 44)
          end
        end
      end
    end
  end
  
  local function subtitle(line, cue, age)
    local size, chars = line.size, line.chars
    local pulse = clamp(age / math.min(258, line.duration * 0.62))
    local push, sign = (1 - pulse) ^ 2, cue % 2 == 1 and 1 or -1
    local cx = 288 + round(sign * push * (12 * math.cos(pulse * 17) - 4))
    local cy = 488 + round(push * (14 * math.cos(pulse * 12) - 3))
    local w, h = math.max(222, line.per * size + 60), line.rows * (size + 5) + 11
    local row, tick = 0, math.floor(math.min(age, 510) / 74)
    
    local function rand(i)
      return inkHash(cue * 97 + i)
    end
    
    local i = 0
    while h > row do
      local height = math.min(h - row, 3 + math.floor(rand(i + 51) * 6))
      local shift = round((rand(i * 31 + tick * 197) - 0.5) * 15 * (age < 170 and 1.65 or 1))
      local rim = (row < 4 or h <= row + height) and 9 or 0
      local left = cx - w / 2 + shift + rim + round(rand(i + 11) * 11)
      local right = cx + w / 2 + shift - rim - round(rand(i + 32) * 13)
      local id = "LastRailBand" .. i
      screen:box(id, l.x + left * scale, l.y + (cy - h / 2 + row) * scale, (right - left) * scale, height * scale, i % 4 == 1 and U.Color(0.094, 0.043, 0.086, 0.93) or U.Color(0.047, 0.02, 0.063, 0.91))
      rail.live[id] = true
      i, row = i + 1, row + height
    end
    local beat, stagger = math.min(215, line.duration * 0.51), math.min(46, line.duration * 0.11)
    for n = 0, line.rows - 1 do
      local len = math.min(line.per, #chars - n * line.per)
      local y = cy + (n - (line.rows - 1) / 2) * (size + 5)
      for j = 0, len - 1 do
        local ch, k = chars[n * line.per + j + 1], cue * 127 + n * 31 + j * 41
        local p = clamp((age - stagger * inkHash(k)) / beat)
        local x = cx + (j - (len - 1) / 2) * size
        local dx = round((inkHash(k + 1) < 0.5 and -1 or 1) * (1 - p) * (p < 0.32 and 5 or -2))
        local dy = round(-size * (0.5 + 0.42 * inkHash(k + 2)) * math.sin(p * 2 * math.pi) * (1 - p))
        stamp(ch, x + 2, y + 2 + round(dy * 0.35), size, 143, 11, 36, 1)
        stamp(ch, x + dx, y + dy, size, 255, 225, 203, 1)
      end
    end
  end
  
  for i, line in ipairs(rail.captions) do
    local age = t - line.start
    if 0 <= age and age < 2060 and 0 < #line.chars then
      if #line.chars > 8 then
        sideWords(line.echo, i - 1, age)
      end
      if age < line.duration then
        subtitle(line, i - 1, age)
      end
    end
  end
end

local function journey(screen, session, art, t, rail)
  local l = screen.layout
  local scale = l.size / 576
  local previous = rail.live
  rail.live = {}
  local draw = panel(screen, "LastRail", art, 0, 0, scale, 576, rail.live)
  local clock = math.max(0, t - 650) / 1000
  local beat = math.min(7, math.floor(clock))
  local progress = clamp((clamp(clock - beat) - 0.1) / 0.64)
  local walk = beat + progress * progress * (3 - 2 * progress)
  local body = (10.5 - walk) * 72
  local phase = t % 492 / 492
  local sway = round(5 * math.sin(t * 0.0063) + 2.3 * math.sin(t * 0.0124) + 3 * math.sin(t * 0.033) * math.exp(-phase * 8))
  local knock = round(2.7 * math.sin(phase * 9) * math.exp(-phase * 4) + 1.4 * math.sin(t * 0.007))
  local top = round(384 - body - 62 * walk / 8) + knock + round((1 - clamp(t / 650)) * 65)
  
  local function at(i)
    return 288 + sway + round(3 * math.sin(t * 0.0058 + i * 1.7))
  end
  
  coachLayer(screen, "LastRailDeck")
  local fixed = screen.fixedOrder
  screen.fixedOrder = false
  for i = 0, 3 do
    local y = top + i * 288
    local x = at(i)
    draw("Car" .. i, i % 2 * 288, 0, 288, 288, x - 144, y, 288, 288)
    for j, v in ipairs(passengers[i + 1]) do
      figure(screen, "Seat" .. i .. j, v[1], x + v[2], y + v[3], t + i * 311 + (0 > v[2] and 0 or 467), v[4], scale, rail.live)
    end
    if i == 0 then
      gate(draw, "End", x, y + 10)
    end
  end
  for i = 1, 2 do
    local d = clock - (i == 1 and 6.5 or 2.5)
    local u = clamp((d + 0.99) / 0.51) * clamp((1.21 - d) / 0.36)
    gate(draw, "Link" .. i, at(i), top + i * 288, u * u * (3 - 2 * u))
  end
  screen.clipParent, screen.fixedOrder = nil, fixed
  rail.paint = rail.paint or Memory.draw(screen, session, "lastRail")
  rail.paint(t, U.Vector4(at(0), at(1), at(2), at(3)), top, 0, exposure(clock))
  coachLayer(screen, "LastRailFront")
  screen.fixedOrder = false
  figure(screen, "Emma", "emmaRemnantIdle", at(0) - 36, top + 141, t, 0, scale, rail.live)
  figure(screen, "Sabina", "sabinaRemnantIdle", at(0) + 36, top + 141, t, 0, scale, rail.live)
  local walking = 0 < progress and progress < 1
  figure(screen, "Karl", walking and "karlRemnantWalkBack" or "karlRemnantIdleBack", at(math.floor(body / 288)) - 36, top + round(body) + 33 - (walking and round(math.sin(progress * math.pi) * 3) or 0), t, 0, scale, rail.live)
  screen.clipParent, screen.fixedOrder = nil, fixed
  screen:box("LastRailCaptions", 0, 0, l.width, l.height, U.Color(0, 0, 0, 0))
  screen.clipParent, screen.fixedOrder = screen.nodes.LastRailCaptions.rect, false
  railText(screen, rail, t, scale)
  screen.clipParent, screen.fixedOrder = nil, fixed
  for id in pairs(previous) do
    if not rail.live[id] then
      screen.nodes[id].go:SetActive(false)
    end
  end
end

function Train.draw(screen, session, key)
  local art = screen.bank:lookup("image", "lastStationCoachesArt")
  if not art then
    return
  end
  local l = screen.layout
  local rail = key == "car" and {
    live = {},
    center = U.Vector2(0.5, 0.5),
    captions = captions(session)
  }
  
  local function paint()
    if key == "car" then
      journey(screen, session, art, session.storyBeat.age, rail)
    else
      for id, node in pairs(screen.nodes) do
        if id:find("^LastStation") or id:find("^LastDust") then
          node.go:SetActive(false)
        end
      end
      local t = session.elapsedMs - (session.lastCueBegan or session.elapsedMs)
      station(screen, art, t)
      if session.fromDaybreak and t < 420 then
        local u = clamp(t / 420)
        screen:box("LastStationReveal", 0, 0, l.width, l.height, U.Color(1, 0.9803921568627451, 0.9254901960784314, 1 - u * u * (3 - 2 * u)))
      end
    end
  end
  
  paint()
  screen.animations[#screen.animations + 1] = paint
end

return Train
