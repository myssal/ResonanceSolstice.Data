local Loot = {}

local function round(n)
  return math.floor(n + 0.5)
end

local flightMs, firstMs, settleMs = 252, 216, 370

function Loot.span(reduced)
  return reduced and 382 or 754
end

local windup = {
  oldKing = 525,
  ripperJack = 460,
  abyssEye = 530
}
local riteParts = {
  kishinBlade = {
    116,
    57,
    820
  },
  oniHelm = {
    84,
    22,
    1150
  }
}

function Loot.prepare(session, receipt, score)
  if not score.floorPrizes then
    return
  end
  local reduced = session.params and session.params.reducedMotion
  local enemy = receipt.enemyType
  local rite = not score.oniSelfBladeDeath and score.deathBody and score.deathBody.id:find("oniWarrior%-rite%-")
  local lead = rite and 450 or windup[enemy] or 0
  local impact = score.defeatContact or score.owl and score.owl.contact or score.replyStart or 0
  local release = score.floorRelease or impact + (reduced and round(lead * 0.64) or lead) + (enemy == "dullEagle" and 300 or 145)
  local finish = release
  if rite then
    local flip = session.world.state.pos % 8 > receipt.p % 8
    for _, prize in ipairs(score.floorPrizes) do
      if prize.tile.kind == "gearDrop" then
        local part = riteParts[prize.tile.gear[1]]
        prize.release = release - 145 + (part and part[3] - 24 or 1150)
        prize.fromX = part and (receipt.p % 8 + 0.5) * 72 + (flip and -1 or 1) * (part[1] - 78)
        prize.lift = part and 151 - part[2] or reduced and 48 or 93
        finish = math.max(finish, prize.release)
      end
    end
  end
  score.floorRelease = release
  score.duration = math.max(score.duration, finish + Loot.span(reduced))
end

local samples = {
  0,
  flightMs,
  flightMs + firstMs / 2,
  flightMs + firstMs,
  flightMs + (firstMs + settleMs) / 2,
  flightMs + settleMs
}

function Loot.sampleAge(score, age, nextAge)
  for _, prize in ipairs(score.floorPrizes) do
    local release = prize.release or score.floorRelease
    for _, offset in ipairs(samples) do
      local at = release + offset
      if age < at and nextAge > at + 32 then
        nextAge = at
        break
      end
    end
  end
  return nextAge
end

function Loot.flight(ui, effect, prize)
  local p, id = effect.receipt.p, effect.receipt.enemyType
  local offset = ui.boardShadows and ui.boardShadows.catalog.centerOffsets[id] or 0
  return {
    p = p,
    seat = prize.seat,
    tile = prize.tile,
    playback = effect,
    lootAt = prize.release or effect.score.floorRelease,
    fromX = prize.fromX or (p % 8 + 0.5 + offset) * 72,
    fromY = (math.floor(p / 8) + (id == "abyssEye" and 0 or 0.5)) * 72,
    lift = prize.lift
  }
end

function Loot.pose(session, p, drop)
  local cue = drop or session.kaiserFarewell
  local age = cue.age - cue.lootAt
  if age < 0 then
    return false
  end
  local reduced = session.params and session.params.reducedMotion
  if age >= Loot.span(reduced) then
    return true
  end
  local ox = cue.fromX or (cue.p % 8 + 0.5) * 72
  local oy = cue.fromY or (math.floor(cue.p / 8) + 0.5) * 72
  local tx = (p % 8 + 0.5) * 72
  local ty = (math.floor(p / 8) + 0.5) * 72
  local flight = reduced and 194 or flightMs
  local u = math.min(1, age / flight)
  local t = u * (2 - u)
  local drift = 7 * ((tx == ox and tx < 288 or ox < tx) and 1 or -1)
  local rest = age - flight
  local settle = reduced and 148 or settleMs
  local roll = math.max(0, 1 - math.max(0, rest) / settle)
  local x = cue.skyLift and tx or ox + (tx - ox) * t + drift * u * roll * roll
  local y = oy + (ty - oy) * t
  local tile = cue.tile or session.world:tile(p)
  local heavy = (tile.visit or tile).kind:match("Chest$") ~= nil
  local lift = 0
  if rest < 0 then
    local height = cue.skyLift or cue.lift
    lift = height and height * (1 - u * u) or (1 - u) * 20 + u * (1 - u) * 148
  elseif rest < settle then
    local first = reduced and 90 or firstMs
    local beat = rest < first and rest / first or (rest - first) / (settle - first)
    local height = rest < first and (reduced and 5 or 18) or reduced and 2 or 8
    lift = height * 4 * beat * (1 - beat)
  end
  if y < 72 and not cue.skyLift then
    lift = lift * math.max(0.28, (y - 24) / 48)
  end
  if heavy then
    lift = lift * 0.72
  elseif not reduced and 622 <= age then
    local height = session.data.config.interface.sceneShadow.idleLiftPx
    local clock = session.screen.clock or 0
    lift = round(2 + height * (1 - math.cos(clock * 2 * math.pi / 2400 + tx * 0.037 + ty * 0.018))) * (age - 622) / 132
  end
  return round(x) - tx, round(y) - ty - round(lift), round(x) - tx, round(y) - ty
end

return Loot
