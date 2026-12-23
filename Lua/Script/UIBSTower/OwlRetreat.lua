local Film = require("UIBSTower/StoryFilm")
local Shadows = require("UIBSTower/BoardShadows")
local Owl = {}

local function point(p)
  return p % 8 * 72 + 36, math.floor(p / 8) * 72 + 70
end

local function round(n)
  return math.floor(n + 0.5)
end

local function clamp(n)
  return math.max(0, math.min(1, n))
end

local function mix(a, b, u)
  return a + (b - a) * u
end

local function tracks(route, f, step, h)
  local function pose(t)
    local at = math.max(0, math.min(#route - 1, t / step))
    
    local i = math.floor(at) + 1
    local x, y = point(route[i])
    local bx, by = point(route[i + 1] or route[i])
    return round(mix(x, bx, at % 1)), round(mix(y, by, at % 1))
  end
  
  local drops, feathers = {}, {}
  
  local function shed(i, gate, at, flight, dx, dy, side)
    if f.grid[route[i] + 1].kind == "bloodWriting" then
      return
    end
    local x, y = pose(gate and math.huge or at)
    local tx, ty = point(route[i])
    local u = gate and clamp(at / 575) or 0
    local depth = u * u * (3 - 2 * u)
    local seed = #feathers
    feathers[#feathers + 1] = {
      gate = gate,
      at = at,
      flight = flight,
      x = x + side * 22 * (1 - depth),
      y = y - depth * 33 - (gate and 47 or 28) * (1 - depth),
      tx = tx + dx,
      ty = ty + dy,
      side = side,
      seed = seed,
      angle = side * (0.22 + 0.46 * h[seed + 151]) + (seed % 3 == 1 and math.pi or 0)
    }
  end
  
  for i = 0, #route - 2 do
    for j = 0, 1 do
      local seed, at = i * 2 + j, (i + 0.08 + j * 0.47) * step
      local x, y = pose(at)
      local side = (i + j) % 2 == 1 and 1 or -1
      x = x + (side < 0 and -15 or 16)
      local ground = y - 4 - round(h[seed + 14] * 4)
      local tx = x + side * (4 + round(h[seed + 23] * 9))
      for _, p in ipairs(route) do
        local wx, wy = point(p)
        if f.grid[p + 1].kind == "bloodWriting" and math.abs(wy - 34 - ground) < 26 and math.abs(wx - x) < 33 then
          tx = wx + side * 25
          break
        end
      end
      drops[#drops + 1] = {
        at = at,
        flight = side < 0 and 185 or 145,
        seed = seed,
        x = x,
        y = y - (side < 0 and 29 or 16),
        tx = tx,
        ty = ground
      }
    end
    local side = i % 2 == 1 and -1 or 1
    shed(i + 1, false, (i + 0.13) * step, 515 + 90 * (i % 3), side * (13 + i % 5), -21 - i * 13 % 24, side)
  end
  local last = math.max(1, #route - 1)
  shed(last, true, 195, 865, -22, -49, -1)
  shed(last, true, 302, 953, 20, -12, 1)
  shed(last, true, 431, 1025, -8, -32, -1)
  return pose, drops, feathers
end

function Owl.board(ui, s, layers)
  local floor = s.world:floor()
  local v = floor.owlDeparture
  if type(v) ~= "table" then
    v = nil
  end
  local route = v and v.route or floor.owlBloodRoute
  if type(route) ~= "table" or #route == 0 or not layers then
    return
  end
  local cfg = ui.data.config.cinematics.seventh
  local art = Film.open(ui, "owl-retreat")
  local pose, drops, feathers = tracks(route, floor, cfg.stepMs, art.hash)
  local l, k = ui.layout, ui.layout.size / 576
  local duration = (#route - 1) * cfg.stepMs
  
  local function hide(id)
    if ui.nodes[id] then
      ui.nodes[id].go:SetActive(false)
    end
  end
  
  local function draw(id, part, t, x, y, ox, oy)
    Film.draw(ui, id, art[part], t, l.x + x * k, l.y + y * k, k, ox, oy, false, l)
  end
  
  local function row(y)
    return layers.rows[math.max(0, math.min(7, math.floor((y - 34) / 72)))]
  end
  
  local function paint(clock)
    local prior = ui.boardLayer
    local age = s.storyBeat and s.storyBeat.age or 0
    local stage = v and v.stage
    local ms = stage == "jealous" and -1 or stage == "walk" and age or math.huge
    local mist = -1
    if not v then
      mist = 1550
    elseif stage == "portal" then
      mist = age < cfg.vanishMs and 575 * age / cfg.vanishMs or 575 + 975 * clamp((age - cfg.vanishMs) / math.max(1, cfg.portalMs - cfg.vanishMs))
    end
    for i, d in ipairs(drops) do
      local u = (ms - d.at) / d.flight
      local id = "OwlBlood" .. i
      if 1 <= u then
        ui.boardLayer = layers.ground
        draw(id, "stains", (d.seed % 8 + 0.1) / 0.06, d.tx, d.ty, 14, 7)
      elseif 0 <= u then
        ui.boardLayer = row(d.ty)
        draw(id, "beads", (math.floor(4 * u) + 0.1) / 0.06, mix(d.x, d.tx, u), mix(d.y, d.ty, u * u), 10, 10)
      else
        hide(id)
      end
    end
    if v then
      local x, y = pose(ms)
      local u = clamp(mist / 575)
      local depth = u * u * (3 - 2 * u)
      ui.boardLayer = layers.ground
      if 2 <= 23 * (1 - depth) then
        Shadows.owl(ui, x, y - 2 - depth * 33, 23 * (1 - depth))
      else
        hide("OwlRetreatShadow")
      end
      ui.boardLayer = row(y)
      local part, t = "idle", clock % 960
      if stage == "walk" then
        local turn = math.min(duration, 210)
        if ms >= duration - turn and 0 < turn then
          part, t = "turn", 210 * clamp((ms - duration + turn) / turn)
        else
          part, t = "walk", clock % 960
        end
      elseif stage == "exit" then
        part = "back"
      elseif stage == "portal" then
        part, t = "portal", mist
      end
      draw("OwlRetreatBody", part, t, x, y, 92, 139)
    end
    for i, f in ipairs(feathers) do
      local u = ((f.gate and mist or ms) - f.at) / f.flight
      local id = "OwlQuill" .. i
      if 0 <= u then
        local x, y, angle, roll = f.tx, f.ty, f.angle, 0.96
        ui.boardLayer = layers.ground
        if u < 1 then
          local lift, phase = math.sin(u * math.pi), u * 7.5 + f.seed
          x = mix(f.x, x, 1 - (1 - u) ^ 2) + lift * (f.side * (f.gate and 19 or 11) + math.sin(phase) * 10)
          y = mix(f.y, y, u) - lift * (f.gate and 31 or 10) + lift * 3 * math.cos(phase * 1.4)
          angle = angle + f.side * ((1 - u) * 2.5 + lift * math.sin(phase) * 0.84)
          roll = 1 - 0.74 * lift * math.abs(math.sin(phase))
          ui.boardLayer = row(f.ty + 28)
        end
        local index = ((f.seed % 3 == 0 and 4 or 0) + f.seed % 4) * 320 + round((roll - 0.25) / 0.1875) * 64 + round(angle * 32 / math.pi) % 64
        draw(id, "plumes", (index + 0.1) / 0.06, x, y, 16, 16)
      else
        hide(id)
      end
    end
    ui.boardLayer = prior
  end
  
  paint(ui.clock or 0)
  if v then
    ui.animations[#ui.animations + 1] = paint
  end
end

function Owl.reward(s, departure)
  local reward = departure.reward
  if type(reward) ~= "table" then
    return
  end
  local screen = s.screen
  local drops = reward.drops or {}
  local names, extra = {}, {}
  local prize = type(reward.prize) == "table" and reward.prize.id
  local cue
  for i, item in ipairs(drops) do
    names[i] = require("UIBSTower/Journal").lootName(screen, item)
    if item.kind == "key" and not cue then
      cue = "Key"
    end
    if item.kind ~= "gear" or item.id ~= prize then
      extra[#extra + 1] = names[i]
    end
  end
  local volume = s.data.config.interface.interaction.pickupVolume
  if type(reward.soulGain) == "number" then
    s.sound:pickup("Yellow", nil, volume)
  end
  local gear = reward.equipment and #reward.equipment > 0
  if 0 < #drops then
    cue = gear and "Gear" or cue or (not reward.learned or #reward.learned == 0) and "Book"
  elseif departure.enemy and 0 < (departure.enemy.gold or 0) then
    cue = "Soul"
  end
  if cue then
    s.sound:pickup(cue, nil, volume)
  end
  if prize and gear then
    require("UIBSTower/GearReward").open(s, prize, nil, table.concat(extra, screen:text("listSeparator")))
  elseif 0 < #names then
    s:showLootReceipt("owl", drops)
  end
end

return Owl
