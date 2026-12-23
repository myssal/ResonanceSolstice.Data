local Data = require("BSTower/Data")

local function value(x)
  if x ~= Data.null then
    return x
  end
end

local function yes(x)
  return x ~= nil and x ~= false and x ~= 0 and x ~= Data.null
end

local function positive(n)
  return type(n) == "number" and 0 < n
end

local function damaged(h)
  if positive(h.damage) then
    return true
  end
  for _, v in ipairs(value(h.soulOthers) or {}) do
    if positive(v.damage) then
      return true
    end
  end
end

local function eagleDeath(score, before)
  local column = before.seat % 8 + (before.centerOffset or 0)
  local x, y = (column + 0.5) * 72, (math.floor(before.seat / 8) + 0.5) * 72
  local flip = column > before.from % 8
  local dir = flip and -1 or 1
  local at = score.defeatContact
  local mark = {
    type = before.id,
    dir = dir,
    mistX = x,
    footY = y,
    x = x + dir * 3.5 * 210 / 349,
    y = y - 154 + 57.6
  }
  score.edithBlood = {
    at = at,
    windup = 0,
    mark = mark
  }
  score.hideAt = at + 54
  score.deathBody = {
    at = score.hideAt,
    id = "death-" .. before.id .. "-burst-" .. (flip and "flip" or "plain")
  }
  return at + 1660
end

local rupture = {
  oldKing = {
    windup = 525,
    x = -11,
    y = -48,
    profile = true
  },
  ripperJack = {
    windup = 460,
    x = 4,
    y = -30
  },
  abyssEye = {
    windup = 530,
    x = 0,
    y = -6,
    row = -36,
    foot = 19
  },
  oniWarrior = {
    windup = 450,
    x = 2,
    y = -68,
    profile = true
  }
}

local function bossDeath(score, before, body)
  local seat, id = before.seat, before.id
  local column = seat % 8 + (before.centerOffset or 0)
  local x, y = (column + 0.5) * 72, (math.floor(seat / 8) + 0.5) * 72 + (body.row or 0)
  local flip = body.profile and column < before.from % 8
  local dir = body.profile and (flip and 1 or -1) or column < before.from % 8 and -1 or 1
  local oni = id == "oniWarrior"
  local rite = oni and score.oniSelfBladeDeath
  local variant = oni and (rite and "rite" or "soul") or "burst"
  local at = score.defeatContact
  if not oni or rite then
    at = at + body.windup
    local offset = body.profile and (flip and -body.x or body.x) or dir * body.x
    score.bossBlood = {
      at = at,
      windup = body.windup,
      persist = not before.arena,
      mark = {
        type = id,
        x = x + offset,
        y = y + body.y,
        dir = dir,
        footY = y + (body.foot or 28)
      }
    }
  end
  score.floorRelease = at + 145
  score.hideAt = at + (oni and 0 or 54)
  score.deathBody = {
    at = score.hideAt,
    id = "death-" .. id .. "-" .. variant .. (flip and "-flip" or "-plain")
  }
  return at + (variant == "soul" and 3180 or 1660)
end

local function dissolveDeath(score, before, config)
  local id = before.id
  local monster = config and config.monsters and config.monsters[id]
  if not monster then
    return 0
  end
  local boss = yes(before.boss) or yes(monster.bossMoves)
  local seat, from, offset = before.seat, before.from, before.centerOffset or 0
  local dx, dy = seat % 8 + offset - from % 8, math.floor(seat / 8) - math.floor(from / 8)
  local distance = math.sqrt(dx * dx + dy * dy)
  if distance == 0 then
    distance = 1
  end
  score.hideAt = score.defeatContact + 54
  score.dissolve = {
    at = score.hideAt,
    id = id,
    boss = boss,
    dx = dx / distance,
    dy = dy / distance,
    offset = offset,
    fragments = config.strikeFx.fragments,
    seed = 47 + seat * 3
  }
  return score.hideAt + (boss and 740 or 522)
end

local function feedback(ctx, t, action, before)
  before = before or {}
  local bank = ctx.data:combatAudio()
  local k = bank.constants
  local mode = value(t.mode) or action.mode or "owlOpening"
  local recipe = value(t.recipe)
  local score = {
    mode = mode,
    hits = {},
    cues = {},
    clips = {},
    replies = {},
    contacts = {},
    spentSlots = action.slots,
    interrupt = t.interrupt,
    responds = t.responds,
    evadeSuccess = t.evadeSuccess,
    playerBroken = t.playerBroken,
    attackArt = value(t.attackArt),
    orbsGained = value(t.orbsGained),
    combatOrb = value(t.combatOrb),
    recipe = recipe,
    seq = value(t.seq),
    recipeOpener = yes(t.recipeOpener),
    orbCut = yes(t.orbCut),
    transform = value(t.transform),
    swingHits = value(t.swingHits),
    songExpires = t.songExpires,
    defeated = t.defeated,
    victory = t.victory,
    sealed = t.sealed
  }
  
  local function clip(at, id)
    local c = {at = at, id = id}
    score.clips[#score.clips + 1] = c
    return c
  end
  
  local function cue(at, id, gain, length)
    if not value(id) then
      return
    end
    for _, takes in ipairs(bank.takes) do
      if id == takes[1] then
        id = takes[math.random(#takes)]
        break
      end
    end
    at = math.max(0, at)
    local layer = bank.pairs[id]
    if layer then
      score.cues[#score.cues + 1] = {
        at = at,
        id = layer[1],
        gain = gain * layer[2],
        length = length
      }
    end
    score.cues[#score.cues + 1] = {
      at = at,
      id = id,
      gain = gain,
      length = length
    }
  end
  
  local function attack(id)
    return bank.attacks[value(id)] or bank.attacks.default
  end
  
  local function contact(row, i, n)
    local marks = value(row.contacts[n]) or row.contacts[#row.contacts]
    return marks[i] or marks[#marks]
  end
  
  if action.kind == "bossNext" and k.owl[t.art] then
    local times = k.owl[t.art]
    local gains = (ctx.data.config.portSettings or {}).soundGains or ctx.data.catalog.portDefaults.soundGains
    local row = attack(t.art)
    cue(0, row.swings[1], gains["combat-runtime_next_sound"])
    if t.blocked then
      cue(times.at, "shieldBlock", gains["combat-runtime_next_shieldBlock"])
    elseif before.hp > before.after then
      cue(times.at, row.hits[1], gains["combat-runtime_next_sound_0p5"])
    end
    if t.strike and positive(t.strike.damage) then
      cue(times.at, attack("owlParry").hits[1], gains["combat-runtime_next_sound_0p53"])
    end
    if t.renewed then
      cue(times.ms, attack("owlRenew").swings[1], gains["combat-runtime_playPrisonOpening_sound"])
    end
    local owl = {
      contact = times.at,
      beatMs = times.ms,
      total = before.total,
      actTwo = before.actTwo,
      hpAfter = before.after,
      enemyHpAfter = before.left,
      renewMs = t.renewed and k.owlRenew or 0
    }
    for _, field in ipairs({
      "number",
      "art",
      "blocked",
      "strike",
      "renewed",
      "defeated",
      "victory",
      "hit"
    }) do
      owl[field] = value(t[field])
    end
    score.owl, score.mode, score.playerStart, score.replyStart = owl, "owlOpening", 0, 0
    score.duration = t.defeated and times.at + 240 or times.ms + owl.renewMs
    return score
  end
  local art = score.attackArt
  local enemy = attack(art)
  local opener = attack(value(t.openingArt) or art)
  local start = yes(t.opening) and opener.ms or 0
  score.opening, score.playerStart = 0 < start, start
  local hits = value(t.hits) or {}
  local limit = #hits
  local hp = before.enemyHp
  if hp and not yes(t.soulFallen) then
    for i, h in ipairs(hits) do
      hp = hp - (h.damage or 0)
      if hp <= 0 then
        limit = i
        break
      end
    end
  end
  local direct = 0
  for i = 1, limit do
    local h = hits[i]
    if not h.spear and not h.thunder and not h.burn and not h.lifeHit then
      direct = direct + 1
    end
  end
  local weapon = not t.interrupt and hits[1] and hits[1].shot
  local key = recipe or "slash"
  if weapon then
    key = (t.interrupt and mode or "shot") .. "-" .. (value(t.gun) or "melee")
  elseif not recipe and t.seq and t.seq[1] and mode == "magic" then
    key = "orb-" .. t.seq[1]
  end
  local phrases = bank.spells[key]
  local phrase = phrases and (phrases["n" .. direct] or phrases.n0)
  local ms = phrase and (t.victory and direct == limit and phrase.killMs or phrase.ms) or 0
  if mode == "tonic" or mode == "largeTonic" then
    ms = t.defeated and 0 or 420
  end
  if score.orbsGained and #score.orbsGained > 0 then
    local cfg = ctx.data.config
    local beat = (cfg.portSettings or ctx.data.catalog.portDefaults).orbDepartureMs
    ms = math.ceil(cfg.interface.orbs.pickupFlightMs * 1.15 + cfg.pickupFx.orbBling + (#score.orbsGained - 1) * beat)
  end
  if weapon then
    clip(start, "weapon-" .. key .. "-" .. direct)
  else
    local seq = value(t.seq)
    local cut = mode == "magic" and seq and seq[1] and #seq == 1 and yes(t.orbCut)
    local opener = mode == "magic" and seq and seq[1] and yes(t.recipeOpener)
    if (cut or opener) and hits[1] then
      clip(start, "orb-" .. seq[1] .. (hits[1].damage == 0 and "-miss" or ""))
    end
    if not cut then
      if recipe then
        clip(start, "recipe-" .. recipe)
      elseif key ~= "slash" then
        clip(start, key)
      end
    end
  end
  local chase, last, body = nil, 0, 0
  local pendingDragonHit
  for i = 1, limit do
    local h = hits[i]
    local extra = h.spear or h.thunder or h.burn or h.lifeHit
    if not extra then
      body = body + 1
    end
    local marker = not extra and phrase and phrase.markers[body]
    local at
    if h.spear or h.thunder then
      if not chase then
        chase = clip(start + ms, h.spear and "recipe-runningThunder-single" or "recipe-hongDing")
        chase.contacts = {}
        ms = ms + (h.spear and 935 or 1553.333333)
      end
      local beat = h.spear and 355 or (40 + 4 * #chase.contacts) * 1000 / 60
      chase.contacts[#chase.contacts + 1] = beat
      at = chase.at - start + beat
      marker = bank.spells[h.spear and "runningThunder" or "hongDing"]
      marker = marker and marker.n1 and marker.n1.markers[1]
    elseif extra then
      at = last + (i == direct + 1 and 170 or 155)
      marker = phrases and (h.lifeHit and phrases.lifeHit or h.burn and phrases.burn)
    else
      at = marker and marker.at or (body - 1) * 210 + 73
    end
    local converted = key == "slash" and body == 1 and not extra and value(t.transform)
    if converted and h.element == converted then
      local orb = "orb-" .. converted
      if direct == 1 then
        ms = ms + 265 - at
      end
      at = 265
      marker = bank.spells[orb].n1.markers[1]
      clip(start + at - marker.at, orb .. (h.damage == 0 and "-miss" or ""))
    elseif key == "slash" and not extra then
      clip(start + (body - 1) * 210, h.damage == 0 and "slashMiss" or "slash")
    end
    last = at
    if extra then
      ms = math.max(ms, at + 550)
    end
    at = start + at
    if marker and marker.lead then
      cue(at - marker.advance, marker.lead, marker.lead == "swordSwish" and 0.36 or 0.34, marker.length)
    end
    local sound = marker and marker.hit
    if sound == "fxHayabusaDragons" then
      pendingDragonHit, sound = sound, nil
    end
    if pendingDragonHit and not extra and positive(h.damage) then
      cue(at, pendingDragonHit, 0.48)
      pendingDragonHit = nil
    elseif sound and (damaged(h) or t.interrupt or recipe == "glacier" and i > (t.recipeOpener and 1 or 0)) then
      cue(at, sound, recipe == "blackSlash" and i == (t.recipeOpener and 5 or 4) and 0.62 or 0.48)
    elseif positive(h.damage) and h.element == "physical" then
      cue(at, "foeHit", 0.57)
    end
    if positive(h.echoDamage) and h.echoDamage > (h.darkEchoDamage or 0) then
      cue(at, "fxSacredPeal1", 0.48)
    end
    if positive(h.darkEchoDamage) then
      cue(at, "fxBloodBloomSpines", 0.32)
    end
    score.hits[i] = {at = at, hit = h}
    score.contacts[i] = {
      at = at,
      foe = h.damage or 0,
      ward = h.ward or 0
    }
  end
  if recipe == "fleshWall" and t.responds and t.sealed and t.counter == 0 and limit > (t.recipeOpener and 1 or 0) then
    ms = last + k.hold
  end
  local reply = start + ms
  score.replyStart = reply
  local accent = phrase and phrase.accent
  if accent and (recipe ~= "soulShield" or accent.name ~= "fxSoulShieldDissolve") then
    cue(start + accent.at, accent.name, 0.48)
  end
  if recipe == "requiem" then
    cue(start + k.requiem.at, k.requiem.name, 0.48)
  end
  if recipe == "banner" then
    score.bannerBirthAt = start
  end
  if t.bannerPulse then
    score.bannerPulseAt = math.max(start, reply - 310)
    cue(score.bannerPulseAt, "fxSpellWard", 0.33)
  end
  local ending = 0
  if positive(t.healing) and phrase and phrase.heal then
    local heal = phrase.heal
    score.healAt = start + heal.at + (heal.at == phrase.ms - 210 and ms - phrase.ms or 0)
    cue(score.healAt, heal.name, 0.48)
  end
  local incoming = value(t.counterHits) or {}
  local blocked = value(t.counterBlocked) or {}
  local spirits = not t.collapse and value(t.summoned) or {}
  local count = math.max(1, #incoming)
  local planned = value(t.plannedCounterHits) or count
  local shown = count
  if t.defeated and not t.songExpires and before.hp then
    local rest = before.hp - (t.first or 0) + (t.healing or 0)
    for i, n in ipairs(incoming) do
      rest = rest - n
      if rest <= 0 then
        shown = i
        break
      end
    end
  end
  
  local function beat(i)
    if t.collapse then
      return k.popTimes[i] or k.popTimes[#k.popTimes]
    end
    if 0 < #spirits then
      return (i - 1) * k.replyMs + contact(bank.attacks.default, 1, 1)
    end
    return contact(enemy, i, planned)
  end
  
  if positive(t.slashSealApplied) then
    local hit = 1
    if not t.support then
      for i, n in ipairs(incoming) do
        if 0 < n then
          hit = i
          break
        end
      end
    end
    score.sealAt = reply + beat(hit)
  end
  
  local function impact(at, row, i, guard, n)
    if t.evadeSuccess then
      return
    end
    if guard or mode == "defend" and not t.playerBroken then
      cue(at, "shieldBlock", 0.5)
    elseif positive(n) then
      local hit = value(row.hits[i]) or value(row.hits[1])
      cue(at, hit or "grimmHurt", hit and 0.5 or 0.62)
    end
  end
  
  if 0 < start then
    local at = contact(opener, 1, 1)
    cue(0, opener.gather, 0.42)
    cue(opener.gather and at - opener.lead or 0, opener.swings[1], 0.42)
    impact(at, opener, 1, t.openingBlocked or mode == "defend" and art == "jackGunBreak", t.first)
    if value(t.openingArt) or art then
      score.replies[1] = {
        art = value(t.openingArt) or art,
        start = 0,
        count = 1,
        duration = start,
        opening = true,
        contacts = {
          {
            at = at,
            damage = t.first,
            blocked = t.openingBlocked
          }
        }
      }
    end
  end
  if mode == "defend" or mode == "evade" then
    local function defense(at)
      ending = math.max(ending, at + k.defenseTail)
      
      if mode == "evade" then
        cue(at - 95, "stepB", 0.44)
      end
    end
    
    if 0 < start then
      defense(contact(opener, 1, 1))
    end
    if t.responds and (not t.support or art == "nightmare") then
      for i = 1, 0 < #spirits and #spirits or shown do
        defense(reply + beat(i))
      end
    elseif start == 0 then
      defense(k.evadeLead)
    end
  end
  if t.responds and t.sealed and not t.evadeSuccess then
    if 0 < #spirits then
      for i, v in ipairs(spirits) do
        if not positive(v.damage) then
          cue(reply + beat(i), "fxCounterShackle", 0.53)
        end
      end
    elseif not positive(t.counter) then
      cue(reply + beat(1), "fxCounterShackle", 0.53)
    end
  elseif t.responds then
    local row = t.collapse and attack("ashCollapse") or enemy
    local blade = art == "selfBlade" and t.support
    if #spirits == 0 then
      cue(reply, row.gather, 0.42)
      if not blade and not row.lead then
        cue(reply, row.swings[1], 0.42)
      end
    end
    if t.verdict and not t.evadeSuccess then
      cue(reply + beat(1), t.verdictBlocked and "shieldBlock" or row.hits[1], 0.45)
    end
    if blade and positive(t.selfLoss) then
      for _, v in ipairs(t.victory and k.oniDeath or k.oni) do
        cue(reply + v.at, v.name, v.gain)
      end
    elseif t.support and not blade then
      cue(reply + beat(1), row.hits[1], 0.45)
    end
    local rep = {
      art = art,
      count = planned,
      contacts = {},
      duration = enemy.ms,
      start = reply,
      opening = false
    }
    if art and #spirits == 0 then
      score.replies[#score.replies + 1] = rep
    end
    for i = 1, shown do
      local at = reply + beat(i)
      local n = incoming[i] or t.counter
      local parent = rep
      local spirit = spirits[i]
      if spirit then
        local id = ctx.data.config.monsters[spirit.id].attackArt
        row = attack(id)
        parent = {
          art = id,
          start = reply + (i - 1) * k.replyMs,
          count = 1,
          contacts = {},
          duration = k.replyMs,
          spirit = spirit.id
        }
        score.replies[#score.replies + 1] = parent
        cue(parent.start, row.swings[1], 0.42)
      end
      parent.contacts[#parent.contacts + 1] = {
        at = at,
        damage = n,
        blocked = blocked[i]
      }
      if not t.verdict and not t.support then
        if row.lead then
          cue(at - row.lead, row.swings[i] or row.swings[1], 0.54)
        end
        if t.collapse then
          cue(at, k.popSounds[i], 0.55)
          if i == #k.popTimes then
            cue(at, row.hits[1], 0.25)
          end
        else
          impact(at, row, i, blocked[i], n)
        end
        if t.rescueBeat == i - 1 then
          cue(at, "fxRescueLife", 0.48)
        end
      end
    end
  end
  local finishing
  
  local function returningHit(at, hit)
    if t.victory and hp and 0 < hp and positive(hit.damage) and (not value(hit.targetId) or hit.targetId == before.id) then
      finishing = finishing or {}
      finishing[#finishing + 1] = {
        at = at,
        damage = hit.damage
      }
    end
  end
  
  for _, r in ipairs(t.strike and t.strike.reactions or {}) do
    local at = reply + beat(r.index + 1) + k.replyMs * 0.05
    score.ripostes = score.ripostes or {}
    score.ripostes[#score.ripostes + 1] = {
      at = at,
      untilMs = r.index + 1 < #incoming and reply + beat(r.index + 2) or nil
    }
    if positive(r.damage) then
      cue(at, attack("owlParry").hits[1], 0.53)
    end
    returningHit(at, r)
  end
  for _, arc in ipairs(t.coronaResult and t.coronaResult.arcs or {}) do
    local at = reply + beat(arc.index + 1) + k.coronaTravel
    returningHit(at, arc)
    cue(at, k.coronaHits[arc.index % #k.coronaHits + 1], 0.48)
    ending = math.max(ending, at + k.coronaTail)
  end
  local selfBurst = art == "selfBurst" and t.responds and t.support and positive(t.selfLoss)
  if selfBurst then
    score.contacts[#score.contacts + 1] = {
      at = reply + beat(1),
      foe = t.selfLoss
    }
  end
  if yes(t.detonate) then
    score.hideAt = reply + beat(1)
    score.defeatContact = score.hideAt
    score.contacts[#score.contacts + 1] = {
      at = score.hideAt,
      detonate = true
    }
    ending = math.max(ending, score.hideAt)
  elseif yes(t.victory) then
    if finishing then
      table.sort(finishing, function(a, b)
        return a.at < b.at
      end)
      for _, hit in ipairs(finishing) do
        hp = hp - hit.damage
        if hp <= 0 then
          score.defeatContact = hit.at
          break
        end
      end
    end
    if not score.defeatContact and hp and 0 < hp and positive(t.selfLoss) and t.responds then
      score.defeatContact = reply + beat(1)
      score.oniSelfBladeDeath = art == "selfBlade" or nil
    end
    score.defeatContact = score.defeatContact or start + last
    if yes(before.storyDeath) then
    elseif before.id == "miranda" then
      local at = score.defeatContact
      cue(at + k.miranda.start, k.miranda.sound, k.miranda.gain)
      clip(at, "departure-miranda").direction = "right"
      score.hideAt = at + k.miranda.start
      ending = math.max(ending, at + k.miranda.duration)
    elseif before.id == "ashMabel" then
      local at = score.defeatContact
      score.ashDepartureAt, score.hideAt = at, at
      cue(at, k.doll.sound, k.doll.gain)
      ending = math.max(ending, at + k.doll.duration)
    elseif before.id == "dullEagle" then
      if not selfBurst then
        cue(score.defeatContact, attack("selfBurst").hits[1], 0.45)
      end
      if before.seat and before.from then
        ending = math.max(ending, eagleDeath(score, before))
      end
    elseif rupture[before.id] and before.seat and before.from then
      ending = math.max(ending, bossDeath(score, before, rupture[before.id]))
      if before.id == "abyssEye" then
        cue(score.bossBlood.at, "fxSiegfriedDeath", 0.7)
      end
    elseif before.seat and before.from then
      ending = math.max(ending, dissolveDeath(score, before, ctx.data.config))
    end
  end
  local span = t.collapse and k.collapseMs or 0 < #spirits and #spirits * k.replyMs or enemy.ms
  if t.responds and not t.sealed and #spirits == 0 then
    span = math.max(span, math.ceil(beat(shown) + (enemy.tail or 0)))
  end
  ending = math.max(ending, reply + (t.responds and span or 0) + (t.strike and 280 or 0))
  local loss = t.loss or t.damage or 0
  if 0 < loss then
    table.insert(score.contacts, {
      at = reply + beat(1),
      hero = loss
    })
  end
  score.healing, score.healAt = t.healing, score.healAt or math.max(start, reply - 210)
  if t.songExpires then
    cue(ending, "fxRequiemEnd", (ctx.data.config.portSettings or {}).soundGains or ctx.data.catalog.portDefaults.soundGains["combat-runtime_performCast_fxRequiemEnd"])
  end
  if recipe == "soulShield" then
    local index = 1 + (tonumber(t.swingHits) or 0) + (yes(t.recipeOpener) and 1 or 0)
    if score.hits[index] then
      score.shieldBirthAt = score.hits[index].at - 285
    end
  end
  if before.shieldRelease then
    score.shieldReleaseAt = ending
    cue(ending, "fxSoulShieldDissolve", 0.48)
    ending = ending + k.shieldTail
  end
  if before.bannerRelease then
    score.bannerReleaseAt = ending
    cue(ending, "fxSoulShieldDissolve", 0.36)
    ending = ending + k.bannerTail
  end
  for _, v in ipairs(score.cues) do
    ending = math.max(ending, v.at)
  end
  score.duration = math.max(1, ending)
  return score
end

return feedback
