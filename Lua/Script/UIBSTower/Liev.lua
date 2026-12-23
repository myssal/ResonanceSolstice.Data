local Liev = {healImpact = 300, healDuration = 1200}
local Flight = require("UIBSTower/LievFlight")
local Film = require("UIBSTower/StoryFilm")
local Wine = require("UIBSTower/WineScene")

local function round(x)
  return math.floor(x + 0.5)
end

local function noise(i, n)
  local x = math.sin(i * 78.233 + n * 37.71) * 43758.5453
  return x - math.floor(x)
end

local function hover(t)
  return 2.1 * math.sin(t * math.pi / 650)
end

local function healing(screen, v, hx, hy, t, age, reduced, layout, k)
  local u = math.min(1, age / Liev.healImpact)
  local travel = u * u * (2 - u)
  local sy = v.y + (reduced and 0 or hover(t))
  local px = round(v.x + (hx - v.x) * travel)
  local py = round(sy + (hy - sy) * travel)
  local rows = Film.open(screen, "liev").rows
  local a = reduced and rows.healQuiet or rows.heal
  Film.draw(screen, "FairyHeal", a, age, layout.x + px * k, layout.y + py * k, k, a.w / 2, a.h / 2, false, layout, Liev.healImpact)
end

local function advance(v, t, x, feet, depth, m)
  local tx, ground = math.max(m and m.tumbling and 12 or 14, x - 31), feet - 2
  local ty = math.max(13, ground - 50)
  if not (v.floor == depth and v.last) or t < v.last or t - v.last > 320 or (not m or not m.direct) and (x - v.anchorX) ^ 2 + (feet - v.anchorY) ^ 2 > 12100.0 then
    v.floor, v.x, v.y, v.feet, v.last = depth, tx, ty, ground, t
    v.dust, v.serial, v.remainder = {}, 0, 0
  end
  local prevX, prevY = v.x, v.y
  local dt = t - v.last
  local follow = m and m.direct and 1 or 1 - math.exp(-dt / 95)
  v.x, v.y, v.feet = prevX + (tx - prevX) * follow, prevY + (ty - prevY) * follow, v.feet + (ground - v.feet) * follow
  local dx, dy = v.x - prevX, v.y - prevY
  local distance = (dx * dx + dy * dy) ^ 0.5
  if 0.05 < distance then
    local spacing = v.reduced and 9 or m and (m.curling and 2.6 or m.tumbling and 5) or 2.35
    for d = spacing - v.remainder, distance, spacing do
      local u, i = d / distance, v.serial
      local born = v.last + dt * u
      if not v.reduced and m and m.curling then
        v.dust[#v.dust + 1] = {
          x = prevX + dx * u,
          y = prevY + dy * u + hover(born),
          vx = (noise(i, 1) - 0.5) * 5,
          vy = noise(i, 2) * 6,
          life = 760 + noise(i, 3) * 130,
          star = i % 10 == 1,
          born = born
        }
      else
        v.dust[#v.dust + 1] = {
          x = prevX + dx * u + 3 * math.cos(i * 1.89),
          y = prevY + dy * u + (v.reduced and 0 or hover(born)) + 3 * math.sin(i * 1.89),
          vx = (noise(i, 1) - 0.5) * 15,
          vy = (noise(i, 2) - 0.45) * 17,
          life = (v.reduced and 220 or 340) + noise(i, 3) * 190,
          star = not v.reduced and i % 6 == 1,
          born = born
        }
      end
      v.serial = i + 1
    end
    v.remainder = (v.remainder + distance) % spacing
  end
  v.last, v.anchorX, v.anchorY = t, x, feet
  for i = #v.dust, 1, -1 do
    if t - v.dust[i].born >= v.dust[i].life then
      table.remove(v.dust, i)
    end
  end
end

local function frames(screen)
  return Film.open(screen, "liev")
end

local function cue(session, now)
  if not session.opening or session.dialogId ~= "lievSeventeen" then
    session.lievCue = nil
    return
  end
  local prior = session.lievCue
  if prior and prior.line == session.opening then
    return prior
  end
  local kind = session.opening.cue or "talk"
  if kind == "knockback" and prior and prior.kind == "punch" then
    prior.line = session.opening
    return prior
  end
  local dizzy = kind == "return" and prior and math.max(0, now - prior.start - (prior.kind == "punch" and Flight.rebound or 0)) or 0
  local c = {
    line = session.opening,
    kind = kind,
    start = now,
    dizzy = dizzy
  }
  if kind == "return" then
    c.showAt = now + Flight.returnMs(Flight.timing(session), dizzy)
    if session.storyCopy then
      session.storyCopy.age = now - c.showAt
    end
  end
  session.lievCue = c
  return c
end

function Liev.holds(session)
  local c = session.lievCue
  if not c then
    return false
  end
  return c.showAt and session.elapsedMs < c.showAt or c.kind == "punch" and session.elapsedMs - c.start < (c.line.cue == "knockback" and Flight.rebound or 360)
end

local function strike(session, strength)
  local a = session.data.config.cinematics.doll
  session.lievKickB = not session.lievKickB
  session.sound:play(session.lievKickB and a.kickB or a.kickA, a.kickGain * strength)
end

function Liev.bind(screen, session)
  local world = session.world
  local state = world.state
  local c = cue(session, session.elapsedMs)
  local timing = Flight.timing(session)
  local f = world:floor()
  local wine = state.floor == 22 and type(f.wineStory) == "table" and f.wineStory.phase
  local visitor = wine == "strike" or wine == "fairy" or wine == "exit" or state.floor == 23 and f.goatStory and f.goatStory ~= "done"
  if state.floor < 15 or not visitor and (state.lievWaiting or not state.lievJoined and (not session.opening or session.dialogId ~= "lievSixteen")) or session.dialogId and session.dialogId:match("Train$") and (session.opening or session.storyBeat and session.storyBeat.id == "trainReturn") then
    session.fairy = nil
    return
  end
  local sheet = screen.bank:lookup("sheet", "mary-fairy")
  if not sheet then
    return
  end
  local l, k = screen.layout, screen.layout.size / 576
  screen:box("FairyLayer", 0, 0, l.width, l.height, CS.UnityEngine.Color(0, 0, 0, 0))
  local layer = screen.nodes.FairyLayer.rect
  local v = session.fairy or {}
  if v.reduced ~= timing.reduced then
    v.last = nil
  end
  v.reduced = timing.reduced
  session.fairy = v
  
  local function paint()
    local t = session.elapsedMs
    local a, b, u = state.pos, state.pos, 0
    local movement = session.movement
    if movement then
      local heroes = screen.data.config.heroes
      a, b = movement.result.from, movement.result.p
      u = math.min(1, movement.elapsed * 1000 / heroes[heroes.active].walkStepMs)
    end
    local x = 36 + (a % 8 + (b % 8 - a % 8) * u) * 72
    local feet = 70 + (math.floor(a / 8) + (math.floor(b / 8) - math.floor(a / 8)) * u) * 72
    local beat = session.storyBeat
    local wingAge, assemble, shadowCast, direct
    if state.floor == 23 and beat and beat.id == "goatArrival" then
      local age = beat.age
      local turn = math.min(1, age / timing.hover) * math.pi * 2
      local gate = f.vaultRoom.gate
      local gx = gate % 8 * 72 + 36 + 31 + (timing.reduced and 0 or 40 * math.cos(turn + 0.3))
      local gy = math.floor(gate / 8) * 72 + 36 + 48 + (timing.reduced and 0 or 8 * math.sin(turn) - 3 * math.sin(2 * turn))
      local dt = math.max(0, math.min(1, (age - timing.hover) / timing.approach))
      local v = dt * dt * (3 - 2 * dt)
      local bend = timing.reduced and 0 or math.sin(math.pi * v)
      x = gx + (x - gx) * v + 17 * bend
      feet = gy + (feet - gy) * v - 24 * bend
      direct = true
    elseif wine and visitor then
      local sx, sy, qx, qy = Wine.perch(world)
      if wine == "strike" and beat then
        local travel = session.data.config.cinematics.wineAmbush.flightMs
        local age = beat.age - 310
        wingAge = math.max(0, age)
        shadowCast = true
        if travel > age then
          local dest = f.exit
          local ox, oy = dest % 8 * 72 + 36, math.floor(dest / 8) * 72 + 36
          local u = math.max(0, math.min(1, age / travel))
          local v = u * u * (3 - 2 * u)
          sx = round(ox + (sx - ox) * v)
          sy = round(oy + (sy - oy) * v - 22 * math.sin(math.pi * u))
          if age < 0 then
            assemble = beat.age
          end
        elseif age < travel + 2260 then
          local u = (age - travel) / 2260
          local angle = u * u * (3 - 2 * u) * 4 * math.pi
          local sign = qx <= sx and 1 or -1
          local near = math.abs(sx - qx)
          local far = math.min(near, 0 < sign and qx - 14 or 562 - qx)
          local cs, sn = math.cos(angle), math.sin(angle)
          sx = round(qx + sign * (0 <= cs and near or far) * (1 - 0.14 * sn * sn) * cs)
          sy = round(math.max(14, math.min(562, qy - 8 + (sy - qy + 8) * cs + 27 * sn + 3 * math.sin(2 * angle))))
        end
      end
      x, feet = sx + 31, sy + 52
      direct = true
    elseif session.dialogId == "lievSixteen" and session.opening and session.lievEntryAt then
      local arrival = math.min(1, (t - session.lievEntryAt) / timing.entry)
      x = x + (288 < x and -1 or 1) * 112 * (1 - arrival) ^ 2
      feet = feet - 52 * (1 - arrival)
    elseif session.dialogId == "lievBarrier" and session.opening and session.lievEntryAt then
      local arc = math.sin(math.pi * math.min(1, (t - session.lievEntryAt) / timing.entry))
      x = x + 48 * arc
      feet = feet - 34 * arc
    end
    local sign = x < 288 and 1 or -1
    local motion, trip, dissolve
    if c then
      local age = math.max(0, t - c.start)
      motion = Flight.sample(c.kind, age, sign, x, feet - 34, c.dizzy, timing.reduced)
      advance(v, t, x + motion.dx, feet + motion.dy, state.floor, motion)
      local shifts = frames(screen).poses
      local ox = c.kind == "punch" and shifts[math.floor(age) + 1] or 0
      screen:hero(world, nil, nil, nil, {
        facing = {sign, 0},
        walking = false,
        ox = sign * ox
      })
      if c.kind == "punch" and age >= Flight.impact and not c.struck then
        c.struck = true
        strike(session, 1)
      end
      if 0 <= motion.wallAge and not c.bounced then
        c.bounced = true
        if motion.wallAge < 160 then
          strike(session, 0.7)
        end
      end
    elseif beat and (beat.id == "lievDeparture" or beat.id == "goatDeparture" or beat.id == "wineExit") and 0 < beat.span then
      local beat = session.storyBeat
      local u = math.min(1, beat.age / beat.span)
      if v.beat ~= beat then
        v.beat = beat
        v.trip = {
          start = t - beat.age,
          step = 0
        }
        v.last = nil
        advance(v, v.trip.start, x, feet, state.floor)
      end
      trip = v.trip
      local duration = 0.68 * beat.span
      local limit = math.min(beat.age, duration)
      local dest = world:floor().exit
      local ex, ey = dest % 8 * 72 + 36, math.floor(dest / 8) * 72 + 36
      while limit >= trip.step + 10 or limit == duration and limit > trip.step do
        trip.step = math.min(limit, trip.step + 10)
        local f = trip.step / duration
        local travel, arc = f * f * (3 - 2 * f), math.sin(math.pi * f)
        advance(v, trip.start + trip.step, x + (ex - (x - 31)) * travel + sign * arc * (timing.reduced and 7 or 34), feet + (ey - (feet - 52)) * travel - (timing.reduced and 7 or 22) * arc, state.floor, {direct = true})
      end
      if 0.68 <= u then
        local count = frames(screen).splitCount
        local idx = math.min(count - 1, math.floor((beat.age - duration) * 0.06 * Flight.normalDeparture / beat.span))
        dissolve = {
          index = idx,
          cel = timing.reduced and 0 or math.floor((trip.start + duration) / 65) % 12,
          remain = 1 - frames(screen).alpha[idx + 1]
        }
      end
    else
      advance(v, t, x, feet, state.floor, direct and {direct = true})
    end
    local cx, cy = round(v.x), round(v.y + ((timing.reduced or motion and motion.tumbling) and 0 or hover(t)))
    screen.drawingParent = layer
    if assemble then
      Wine.appear(screen, assemble, round(v.x), round(v.y))
      screen.drawingParent = nil
      return
    elseif screen.nodes.WineAssemble then
      screen.nodes.WineAssemble.go:SetActive(false)
    end
    local count = 0
    
    local function rect(px, py, w, h, r, g, b, alpha)
      count = count + 1
      screen:box("FairyPixel" .. count, l.x + px * k, l.y + py * k, w * k, h * k, CS.UnityEngine.Color(r / 255, g / 255, b / 255, alpha))
    end
    
    local function blit(id, tex, px, py, w, h)
      screen:image(id, tex, l.x + px * k, l.y + py * k, w * k, h * k)
    end
    
    for _, p in ipairs(v.dust) do
      local age = t - p.born
      local life = trip and math.min(p.life, (trip.start + session.storyBeat.span - p.born) * (0.6 + 0.38 * noise(p.life, 4))) or p.life
      local fraction = age / life
      if fraction < 1 then
        local px, py = round(p.x + p.vx * age / 1000), round(p.y + p.vy * age / 1000 - 3 * fraction * (1 - fraction))
        local glow = trip and 1 or math.min(1, (1 - fraction) * 2.1)
        if shadowCast then
          rect(px, py, 2, 2, 32, 19, 38, glow)
          if p.star then
            rect(px, py - 1, 1, 1, 152, 115, 158, glow)
          end
        else
          if not trip or fraction < 0.65 then
            rect(px - 1, py - 1, 3, 3, 68, 228, 148, glow * 0.23)
          end
          if p.star and fraction < 0.78 then
            local arm = fraction < 0.43 and 2 or 1
            rect(px - arm, py, 2 * arm + 1, 1, 137, 242, 174, glow)
            rect(px, py - arm, 1, 2 * arm + 1, 137, 242, 174, glow)
          end
          if fraction < 0.68 then
            rect(px, py, 1, 1, 228, 255, 206, glow)
          else
            rect(px, py, 1, 1, 117, 220, 145, glow)
          end
        end
      end
    end
    local remain = dissolve and dissolve.remain or 1
    local radius = round(14 * remain)
    blit("FairyGlow", screen:fairyGlow(), cx - radius, cy - radius, 2 * radius + 1, 2 * radius + 1)
    screen.nodes.FairyGlow.graphic.color = shadowCast and CS.UnityEngine.Color(0.826530612244898, 0.21138211382113822, 0.5815602836879432, 1) or CS.UnityEngine.Color(1, 1, 1, 1)
    for i = 0, (shadowCast or timing.reduced) and -1 or 2 do
      local daze = motion and motion.dizzy or 0
      local angle = t * (0 < daze and 0.011 or 0.003) + i * 2.094
      local light = 0 < daze and 0.55 + 0.4 * math.sin(angle) or 0.5 + 0.5 * math.sin(angle)
      if 0.28 <= light and remain >= i * 0.24 + 0.2 then
        local px, py = cx + round((12 + 3 * daze) * math.cos(angle)), cy + round((7 - 4 * daze) * math.sin(angle) + 2 * math.cos(angle * 2) - 16 * daze)
        rect(px - 1, py, 3, 1, 114, 233, 156, light * 0.82)
        rect(px, py - 1, 1, 3, 114, 233, 156, light * 0.82)
        rect(px, py, 1, 1, 238, 255, 212, light)
      end
    end
    local heal = session.lievHeal
    local age = heal and heal.floor == state.floor and t - heal.start or Liev.healDuration
    if 0 <= age and age < Liev.healDuration then
      healing(screen, v, x, feet - 28, t, age, timing.reduced, l, k)
    else
      session.lievHeal = nil
      if screen.nodes.FairyHeal then
        screen.nodes.FairyHeal.go:SetActive(false)
      end
    end
    for i = count + 1, v.rectCount or 0 do
      local old = screen.nodes["FairyPixel" .. i]
      if old then
        old.go:SetActive(false)
      end
    end
    v.rectCount = count
    
    local function sprite(id, a, i, px, py, mirror)
      require("UIBSTower/StoryFilm").draw(screen, id, a, (i + 0.1) / 0.06, l.x + px * k, l.y + py * k, k, a.w / 2, a.h / 2, mirror)
    end
    
    if dissolve then
      local meta = frames(screen)
      sprite("FairyDissolve", meta.rows[0 < sign and "outRight" or "outLeft"], dissolve.cel * meta.splitCount + dissolve.index, cx, cy)
      if screen.nodes.FairyBodyPage1 then
        screen.nodes.FairyBodyPage1.go:SetActive(false)
      end
    else
      local cel = motion and motion.tumbling and 3 or timing.reduced and 0 or math.floor((wingAge or t) / 65) % 12
      local squash = motion and motion.squash or 0
      screen:frame("FairyBody", sheet, cel % 6 * 24, math.floor(cel / 6) * 24, 24, 24, l.x + cx * k, l.y + cy * k, 24 * k * (1 - squash), 24 * k * (1 + 0.6 * squash))
      local body = screen.nodes.FairyBodyPage1.rect
      body.pivot = CS.UnityEngine.Vector2(0.5, 0.5)
      body.localEulerAngles = CS.UnityEngine.Vector3(0, 0, -math.deg(motion and motion.spin or 0))
      body:SetAsLastSibling()
    end
    if age >= Liev.healImpact and age < Liev.healDuration then
      heal.nodes = heal.nodes or {}
      require("UIBSTower/FieldFeedback").boardHealNumber(screen, session, heal, "FairyHealNumber", age - Liev.healImpact, x, feet - 34)
      screen.nodes.FairyHealNumber.rect:SetAsLastSibling()
    elseif screen.nodes.FairyHealNumber then
      screen.nodes.FairyHealNumber.go:SetActive(false)
    end
    if c then
      local impact = frames(screen).rows.impact
      
      local function flash(id, age, px, py, flip)
        if 0 <= age and age < impact.duration then
          sprite(id, impact, math.floor(age * 0.06), px, py, flip)
        elseif screen.nodes[id] then
          screen.nodes[id].go:SetActive(false)
        end
      end
      
      flash("FairyStrike", c.kind == "punch" and t - c.start - Flight.impact or -1, x + sign * 33, feet - 49, sign < 0)
      flash("FairyWall", motion.wallAge, motion.edge, motion.wallY, 0 < sign)
    end
    screen.drawingParent = nil
  end
  
  screen.animations[#screen.animations + 1] = paint
  paint()
end

return Liev
