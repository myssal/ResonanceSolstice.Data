local Data = require("BSTower/Data")
local World = require("BSTower/World")
local C = require("BSTower/CloudCodec")
local Items = require("BSTower/RunItems")
local Run = {}
local trains = {
  [5] = "sixthTrain",
  [8] = "ninthTrain",
  [11] = "twelfthTrain",
  [17] = "eighteenthTrain",
  [18] = "nineteenthTrain",
  [19] = "twentiethTrain",
  [20] = "twentyFirstTrain"
}

function Run.bossIntro(s, e)
  if e.portalChallenge or e.guardian and e.type == "miranda" then
    return "mirandaIntro"
  end
  if e.type == "owl" then
    if not e.prisonLord then
      return "owl"
    end
    return e.sevenSpoke and "owlSevenFight" or "owlSevenOpening"
  end
  if not e.guardian then
    return
  end
  if e.type == "dullEagle" then
    return "dullEagleIntro"
  end
  if e.type == "ripperJack" then
    return s.equipped.ring == "wingRing" and "ripperJackRingIntro" or "ripperJackIntro"
  end
end

local arrivalFull = {
  duration = 3200,
  name = "fxEyeArrival",
  gain = 0.76
}
local arrivalShort = {
  duration = 1150,
  name = "fxEyeArrivalShort",
  gain = 0.7
}

function Run.eyeArrivalCue(reduced)
  return reduced and arrivalShort or arrivalFull
end

local finale = {
  won = {
    "mabelTrialWon",
    "burst"
  },
  burst = {2110, "silence"},
  silence = {
    "lastSilence",
    "return"
  },
  ["return"] = {2620, "gift"},
  gift = {"lastGift", "mystery"},
  mystery = {
    "mabelMystery",
    "vertigo"
  },
  vertigo = {
    "lastVertigo",
    "flood"
  },
  flood = {2350, "calm"},
  calm = {"lastCalm", "fall"},
  fall = {2680},
  car = {9230, "pain"},
  pain = {3200, "collapse"},
  collapse = {1900, "eyeArrival"},
  eyeArrival = {
    arrivalFull.duration,
    "wake"
  },
  wake = {"lastWake", "bloom"},
  bloom = {1750, "arrival"},
  arrival = {
    "lastArrival"
  },
  assistArrival = {1550, "assist"},
  assist = {
    "lastHelp",
    "allyVerdict"
  },
  allyVerdict = {2140},
  axe = {640},
  allyRend = {1800},
  frenzy = {3520, "wait"},
  wait = {"lastWait", "hood"},
  hood = {5137, "hoodCall"},
  hoodCall = {"lastWatch", "watch"},
  watch = {1590, "farewell"},
  farewell = {
    "lastFarewell",
    "dark"
  },
  dark = {"lastDark", "again"},
  again = {"lastAgain", "resume"},
  resume = {1480},
  thanks = {"lastThanks", "names"},
  names = {2100, "repeat"},
  ["repeat"] = {"lastRepeat"},
  white = {1900, "station"},
  station = {
    "lastStation"
  }
}
local drainMs, cutAt, cutGap = 3200, 3407, 750
local allyMoves = {
  allyVerdict = true,
  axe = true,
  allyRend = true
}

local function allyStep(f)
  return f.allyStep or f.lastAllySkill == "axe" and 2 or f.lastAllySkill == "allyVerdict" and 1 or 0
end

function Run.allyLoss(key, i, damage, hp)
  if key ~= "axe" and key ~= "allyRend" then
    return 0
  end
  local loss = damage[key]
  if key == "allyRend" then
    local budget, count = loss, Data.endContacts().allyRend.count
    loss = math.floor(budget * i / count + 0.5) - math.floor(budget * (i - 1) / count + 0.5)
  end
  return math.min(loss, math.max(0, hp - 1))
end

local function contactAt(key, i)
  if key ~= "frenzy" and key ~= "hood" and not allyMoves[key] then
    return
  end
  local hits = Data.endContacts()[key].hits
  if hits[i] then
    return hits[i].at
  end
  if key == "frenzy" and i == #hits + 1 then
    return drainMs
  end
  if key == "hood" and i <= #hits + 2 then
    return cutAt + cutGap * (i - #hits - 1)
  end
end

local function advanceContact(w)
  local f, s = w:floor(), w.state
  local key, i = f.lastCue, (f.lastContact or 0) + 1
  local at = contactAt(key, i)
  if not at then
    return false
  end
  if key == "axe" or key == "allyRend" then
    local eye = w:tile(f.eyeSeat)
    local pending = key == "axe" and (not f.helped or f.allyStrikeDue) or key == "allyRend" and i > (f.allyRendHits or 0)
    if pending then
      eye.maxHp = eye.maxHp or eye.hp
      local damage = w.data.config.monsters.miranda.assist.damage[s.difficulty]
      eye.hp = eye.hp - Run.allyLoss(key, i, damage, eye.hp)
      if key == "axe" then
        f.helped, f.allyStrikeDue = true, nil
      else
        f.allyRendHits = i
      end
    end
  elseif key == "frenzy" and 1 < i then
    local eye = w:tile(f.eyeSeat)
    local start = (f.drainStart or {}).hero or s.hp
    local t = at / drainMs
    eye.hp = math.max(eye.hp, math.floor((eye.maxHp or eye.initialLife or eye.hp) * (0.11 + t * 0.89) + 0.5))
    s.hp = math.min(s.hp, math.max(1, math.ceil(start * (at == drainMs and 0.04 or 1 - t * 0.96))))
  elseif key == "hood" then
    local n = #Data.endContacts().hood.hits
    if i > n then
      f.hoodCutin = i - n
    else
      local eye = w:tile(f.eyeSeat)
      f.hoodClaws = i
      eye.hp = math.max(1, math.ceil((eye.maxHp or eye.initialLife or eye.hp) * (n - i) / n))
    end
  end
  f.lastContact, f.lastElapsed, f.nextContactMs = i, at, contactAt(key, i + 1) or f.lastMs
  return true
end

local function cue(f, key)
  local row = finale[key]
  f.lastCue, f.lastLine, f.lastElapsed, f.lastContact = key, 0, 0, 0
  f.lastDialogue = row and type(row[1]) == "string" and row[1] or nil
  f.lastMs = row and (type(row[1]) == "number" and row[1] or 0) or nil
  f.nextContactMs, f.hoodCutin = contactAt(key, 1) or f.lastMs, nil
end

function Run.restoreFinalDialogue(w)
  local f, s = w:floor(), w.state
  local complete = s.ending == "lastSquare" and s.stationEnding == true and f.terminalRoom == "blood"
  local key = complete and "station" or f.lastCue
  local row = finale[key]
  local id = row and row[1]
  if type(id) ~= "string" then
    return false
  end
  local rows = w.data.config.dialogues[id]
  if not rows or #rows == 0 then
    return false
  end
  local page = complete and #rows - 1 or math.max(0, math.min(#rows - 1, math.floor(tonumber(f.lastLine) or 0)))
  if f.lastCue == key and f.lastDialogue == id and f.lastLine == page then
    return false
  end
  f.lastCue, f.lastDialogue, f.lastLine = key, id, page
  return true
end

local function eyeInterlude(w, p, turn)
  local s, f = w.state, w:floor()
  if not (f.terminalRoom == "blood" and p == f.eyeSeat and s.activeBattle) or s.dead then
    return false
  end
  local eye = w:tile(p)
  if eye.type ~= "abyssEye" then
    return false
  end
  if turn and f.helped and not turn.extra and not turn.victory and not turn.defeated then
    f.allyStrikeDue = true
  end
  if f.rescued and not f.allyStrikeDue then
    return false
  end
  eye.maxHp = eye.maxHp or eye.initialLife or eye.hp
  if not f.helped and s.hp > 0 and s.hp <= w:maxHp() * 0.36 then
    cue(f, "assistArrival")
  elseif f.allyStrikeDue then
    local step = allyStep(f)
    local key = step + 1 >= w.data.config.monsters.miranda.assist.rendEvery and "allyRend" or step % 2 == 1 and "axe" or "allyVerdict"
    f.allyInterrupted = true
    if key == "allyRend" then
      f.allyRendHits = 0
    end
    cue(f, key)
  elseif eye.hp <= math.max(1, eye.maxHp * 0.11) then
    eye.hp = math.max(1, eye.hp)
    f.drainStart = {
      hero = s.hp
    }
    cue(f, "frenzy")
  else
    return false
  end
  return true
end

local function adjacent(a, b)
  return b and math.abs(a % 8 - b % 8) + math.abs(a // 8 - b // 8) == 1
end

local function sixthTrain(w, atExit)
  local s, f = w.state, w:floor()
  if not (s.floor == 5 and not f.trainDone and not f.trainPage and not s.dead and not s.activeBattle and (atExit or adjacent(s.pos, f.exit))) or not w:gateReady() then
    return false
  end
  f.trainPage = 0
  if atExit then
    f.trainExit = true
  end
  return true
end

local function visitOnWalk(w)
  local s = w.state
  if s.dead or s.activeBattle then
    return false
  end
  if s.floor == 5 then
    return sixthTrain(w, false)
  end
  return w:syncArrivalVisit()
end

local function arrivalTrain(w)
  local s, f = w.state, w:floor()
  if not trains[s.floor] or s.floor == 5 or f.trainDone or f.trainPage then
    return
  end
  if s.floor == 11 then
    local seat
    for i, t in ipairs(f.grid) do
      if t.twelfthGuest then
        seat = i - 1
        break
      end
    end
    if not seat then
      return
    end
    w:faceContact(seat)
  elseif s.floor == 17 or s.floor == 18 then
    if not f.trainSeats or not f.trainSeats[1] then
      return
    end
    local seat
    for _, p in ipairs(f.trainSeats) do
      if p == s.pos then
        p = f.route[2]
      end
      if not seat or p % 8 < seat % 8 then
        seat = p
      end
    end
    w:faceContact(seat)
  elseif s.floor == 8 and f.trainSeats then
    s.facing = {1, 0}
  end
  f.trainPage, f.trainKarl = 0, true
end

local function stageWake(w)
  local s, f = w.state, w:floor()
  for _, p in ipairs({
    (f.farewellSeat or f.eyeSeat) - 1,
    (f.farewellSeat or f.eyeSeat) + 8,
    f.eyeSeat + 8
  }) do
    local t = w:tile(p)
    if t and t.kind == "empty" and not t.visit and not t.decoration and w:anchor(p) == p then
      s.pos, s.facing = p, {0, -1}
      break
    end
  end
end

local function pending(value)
  return value and value ~= Data.null
end

local function message(key, params)
  return {
    key = key,
    params = params or C.dict()
  }
end

local function addEntry(s, body, item)
  if not pending(s.log) then
    s.log = C.list()
  end
  table.insert(s.log, 1, {message = body, item = item})
  while #s.log > 12 do
    table.remove(s.log)
  end
end

local function arrive(w)
  local s, f = w.state, w:floor()
  if f.terminalRoom == "blood" and not f.arrivedByTrain and not f.lastCue then
    s.eyeArrivalSeen = true
    if s.difficulty and s.sanctumSeenTier == s.difficulty then
      f.arrivedByTrain = true
      stageWake(w)
    else
      cue(f, "car")
    end
  end
  arrivalTrain(w)
  w:syncArrivalVisit()
  local depth = s.floor + 1 == #s.floors and message("hiddenDepth") or s.floor + 1
  addEntry(s, message("newFloor", {
    name = message("floor", {n = depth})
  }))
end

local function lievBoundary(w, kind, to)
  local s = w.state
  if not s.lievJoined or s.floor < 15 or 15 <= to or s.lievWaiting then
    return false
  end
  if kind == "camp" then
    local allowed = false
    for _, destination in ipairs(w:campDestinations()) do
      if destination == to then
        allowed = true
        break
      end
    end
    assert(allowed)
  end
  s.lievBarrier = {
    kind = kind,
    from = s.floor,
    to = to,
    page = 0
  }
  return true
end

function Run.resumeLiev(w)
  local s, f = w.state, w:floor()
  if not s.lievWaiting or s.floor < 15 or s.lievBarrier or s.dead or pending(s.ending) or pending(s.activeBattle) or pending(s.pendingChestReward) or pending(s.pendingBossStory) or pending(s.pendingCorpseClue) or pending(s.pendingStarterSword) or type(f.trainPage) == "number" and not f.trainDone then
    return false
  end
  if s.floor == 15 and f.lievIntro and not s.lievJoined then
    return false
  end
  s.lievWaiting = nil
  if not (not (s.floor == 16 and f.lievQuestionPending) or f.lievQuestionDone) or s.floor == 17 and f.lievFarewellPending and not f.lievFarewellDone then
    s.lievJoined = true
  else
    for _, line in ipairs(w.data.config.dialogues.lievSixteen) do
      if line.cue == "follow" then
        s.lievReunion = true
        break
      end
    end
  end
  return true
end

local function branchFloors(s)
  local rooms = C.list()
  for i, f in ipairs(s.floors) do
    rooms[i] = i == s.floor + 1 and C.copy(f) or f
  end
  return rooms
end

local function landingRoom(s, n)
  local f = C.copy(assert(s.floors[n + 1]))
  s.floors[n + 1] = f
  return f
end

local function campTravel(w, to)
  if lievBoundary(w, "camp", to) then
    return
  end
  assert(w:travelToCamp(to))
  landingRoom(w.state, to)
  arrive(w)
end

local function stair(w, delta, fallen)
  local s = w.state
  if delta < 0 and w:floor().terminalRoom == "blood" then
    return false
  end
  if 0 < delta and s.floor + 2 == #s.floors then
    assert(fallen and s.rushCleared and w:floor().cellar and not s.floors[#s.floors].arrivedByTrain)
  end
  if 0 < delta and s.floor + 1 == #s.floors then
    assert(w:gateReady())
    cue(w:floor(), "white")
    return
  end
  local n = s.floor + delta
  if lievBoundary(w, "stairs", n) then
    return
  end
  local f = landingRoom(s, n)
  local seat = 0 < delta and f.start or f.exit
  local landing = assert(w:stairLanding(f, seat))
  s.floor, s.pos = n, landing
  s.facing = {
    landing % 8 - seat % 8,
    landing // 8 - seat // 8
  }
  local tile = w:tile(landing)
  if tile.kind == "key" then
    s.keys[tile.color] = s.keys[tile.color] + 1
    f.grid[landing + 1] = {kind = "empty", landing = true}
  end
  arrive(w)
end

local function approachGate(w, p)
  if not w:waitingChallenge(p) then
    return false
  end
  w:faceContact(p)
  w:tile(p).portalChallenge = "arriving"
  w.state.activeBattle = {
    floor = w.state.floor,
    p = p
  }
  return true
end

local keyNames = {
  gold = "keyGold",
  blood = "keyBlood",
  blue = "keyBlue"
}
local gemGains = {red = "gemRed", blue = "gemBlue"}

local function logWalkPickup(s, event)
  local kind = event.kind
  local body
  if kind == "gem" and gemGains[event.color] then
    body = {
      parts = {
        {
          ref = "cfg.names.items." .. event.color .. "Gem"
        },
        " \194\183 ",
        message(gemGains[event.color], {
          n = event.gain
        })
      }
    }
  elseif kind == "potion" then
    body = {
      parts = {
        message("potion"),
        " \194\183 ",
        message("potionGain", {
          n = event.gain
        })
      }
    }
  elseif kind == "soulFragment" then
    body = {
      parts = {
        {
          ref = "cfg.vitality.fragment.name"
        },
        " \194\183 ",
        message("fragmentGain", {
          n = event.gain
        })
      }
    }
  elseif kind == "key" and keyNames[event.color] then
    body = message("keyGain", {
      key = message(keyNames[event.color])
    })
  elseif kind == "candy" or kind == "supply" then
    local ref = kind == "candy" and "ui.candyName" or "cfg.loot.supplies." .. event.id .. ".name"
    body = message("gearReceivedName", {
      item = {ref = ref}
    })
  elseif kind == "orbCase" then
    body = message("orbCaseGain", {
      before = s.orbCapacity - 1,
      n = s.orbCapacity
    })
  elseif kind == "orb" then
    body = message("orbGain", {
      orb = {
        ref = "cfg.names.orbs." .. event.element
      },
      n = 1
    })
  end
  if body then
    addEntry(s, body, {
      kind = kind,
      id = event.id,
      color = event.color,
      element = event.element
    })
  end
end

function Run.walk(cloud, w, event)
  local s, f = w.state, w:floor()
  local old = s.floor
  local changed = event.kind ~= "move"
  if changed then
    logWalkPickup(s, event)
  end
  if event.kind == "up" and sixthTrain(w, true) then
    changed = true
  elseif event.kind == "up" or event.kind == "down" then
    local landing = {}
    for k, v in pairs(s) do
      landing[k] = v
    end
    landing.keys = C.copy(s.keys)
    landing.log = C.copy(s.log)
    landing.floors = branchFloors(s)
    w = assert(World.forAction(w.data, w, s, landing))
    s = landing
    local oldKeys = s.keys.blue + s.keys.gold + s.keys.blood
    stair(w, event.kind == "up" and 1 or -1)
    changed = s.lievBarrier ~= nil or s.floor > (s.deepest or 0) or w:floor().lastCue ~= nil or oldKeys ~= s.keys.blue + s.keys.gold + s.keys.blood or w:floor().trainPage ~= nil
  elseif approachGate(w, f.exit) then
    changed = true
  elseif s.floor == 24 and require("UIBSTower/StageStory").maryArrival(w, s.pos) then
    f.stageStory, f.stagePage, changed = "intro", 0, true
  elseif visitOnWalk(w) then
    changed = true
  end
  if require("BSTower/WorldFixtures").releaseDrops(w) then
    changed = true
  end
  if Run.resumeLiev(w) then
    changed = true
  end
  cloud.run = s
  cloud:mark(old, changed)
  return changed
end

local function claimWriting(w, p, ink)
  if ink.writingRead or ink.read then
    return false
  end
  local s, f = w.state, w:floor()
  local id, ordinal = ink.fragment or "grimmWill1", 0
  for i = 1, p do
    local other = f.grid[i].visit or f.grid[i]
    if other.kind == "bloodWriting" and (other.fragment or "grimmWill1") == id then
      ordinal = ordinal + 1
    end
  end
  local source = "ink:" .. id .. ":" .. ordinal
  local seed = (s.seed ~ (s.floor + 1) * 2654435761) & 4294967295
  for i = 1, #source do
    seed = (seed ~ source:byte(i)) * 16777619 & 4294967295
  end
  local rewards = w.data.config.distribution.rewards
  local roll = require("BSTower/Map").rng(seed)()
  s.gold = s.gold + rewards.writingMin + math.floor(roll * (rewards.writingMax - rewards.writingMin + 1))
  if ink.bloodKey then
    s.keys.blood = s.keys.blood + 1
  end
  ink.writingRead = true
  return true
end

local function clue(w, id)
  if not id then
    return
  end
  local s = w.state
  if w.data.config.clues[id] then
    Items.add(s.clues, id)
  end
  s.pendingCorpseClue = id
end

local function inspectTrace(w, p, t, flag, id)
  local pos = w.state.pos
  if pos ~= p and not adjacent(pos, p) then
    return
  end
  local revisit = w.data.config.investigationRevisit[id]
  if t[flag] and (revisit == "sidebar" or not revisit and id == "mabelTraceLast") then
    return
  end
  t[flag] = true
  clue(w, id)
end

local function startTrial(ctx, w)
  local s, f = w.state, w:floor()
  local site = f.mabelSeat
  local gen = require("BSTower/WorldGeneration")
  local boss = gen.enemy(w.data.config, s.floor, w.data.config.distribution.trialBoss)
  boss.ashTrial, boss.rounds, boss.gold, boss.ashSpirits = true, 0, 0, {}
  local group = {boss}
  for _, id in ipairs(ctx.combat.spirits) do
    local spirit = gen.enemy(w.data.config, s.floor, id)
    spirit.ashSpirit, spirit.gold, spirit.maxHp = true, 0, spirit.hp
    boss.ashSpirits[id] = spirit
    group[#group + 1] = spirit
  end
  require("BSTower/WorldCampaign").applyMapDifficulty({
    data = w.data,
    state = {
      difficulty = s.difficulty,
      floors = {
        {
          index = s.floor,
          grid = group
        }
      }
    }
  })
  s.rush = {
    floor = s.floor,
    site = site,
    host = w:tile(site),
    arriving = true,
    opening = true
  }
  f.grid[site + 1] = boss
  s.activeBattle = {
    floor = s.floor,
    p = site
  }
  f.courtPhase, f.courtMs = "arriving", 2300
end

local function endTrial(w, win)
  local s = w.state
  local f = w:floor()
  if win then
    Items.trialReward(w, s.rush.site)
  end
  f.grid[s.rush.site + 1] = s.rush.host
  s.rush, s.activeBattle = nil, nil
  if win then
    s.rushCleared, s.mabelVictory, s.mabelGift = true, win, "pending"
    f.courtTalked, f.gateOpen = true, not f.cellar
    cue(f, "won")
  end
end

local function kaiserFarewell(w, p, e, receipt)
  local s, f = w.state, w:floor()
  local cfg = w.data.config.cinematics.kaiserFarewell
  local span = cfg.burstMs + math.max(cfg.bloodTravelMs + cfg.guardHoldMs + cfg.recallMs, 2620) + cfg.endHoldMs
  local flip = s.pos % 8 > p % 8 + w:centerOffset(e.type)
  f.kaiserMistSeat, f.kaiserMistFlip = p, flip
  local reward = {
    learned = receipt and receipt.learned or C.list(),
    equipment = C.list(),
    drops = receipt and receipt.items or C.list()
  }
  s.pendingKaiserFarewell = {
    phase = "scene",
    p = p,
    hero = s.pos,
    flip = flip,
    age = 0,
    span = span,
    lootAt = cfg.burstMs + cfg.lootDelayMs,
    dropSeats = C.list(),
    gold = e.gold,
    reward = reward
  }
end

local function nextKaiser(shot, s)
  if shot.phase == "scene" and #shot.reward.learned > 0 then
    shot.phase, shot.book = "book", 0
  elseif shot.phase == "book" and shot.book + 1 < #shot.reward.learned then
    shot.book = shot.book + 1
  elseif shot.phase ~= "reward" and 0 < #shot.reward.drops then
    shot.phase = "reward"
  else
    s.pendingKaiserFarewell = nil
  end
end

local function traceWine(w)
  local f, s = w:floor(), w.state
  local p = f.wineStory and f.wineStory.seat
  local cell = p and f.grid[p + 1]
  if cell and cell.decoration == "mabelTrace" and cell.traceRead and not cell.visit and not f.wineTaken and (s.wines or 0) == 0 and not s.pendingCorpseClue then
    cell.visit = {
      kind = "bearDrop",
      id = "wine",
      traceWine = true
    }
  end
end

local function storyGifts(w, show)
  local rows = Items.trialGift(w)
  if not rows or #rows == 0 then
    return
  end
  for _, row in ipairs(rows) do
    local group = row.kind == "gear" and "gear" or "supplies"
    local name = {
      ref = "cfg.loot." .. group .. "." .. row.id .. ".name"
    }
    addEntry(w.state, message("gearReceivedName", {item = name}), row)
  end
  if show then
    w:floor().dialogueGifts = rows
  end
end

local function campTalk(w, p)
  local s, f, cfg = w.state, w:floor(), w.data.config
  local visit = {
    p = p,
    floor = s.floor,
    page = 0
  }
  if f.cellar and f.terminalRoom == "ash" then
    visit.id = w:cellarReunion() and "mabelCellarAfter" or "mabelCellar"
  else
    local heard, latest, unread = {}
    for _, depth in ipairs(s.campTalkHeard or {}) do
      heard[depth] = true
    end
    for _, row in ipairs(cfg.dialoguePages.campTalk) do
      local depth = row.depth
      if depth <= s.deepest then
        latest = math.max(latest or depth, depth)
        if not heard[depth] then
          unread = math.max(unread or depth, depth)
        end
      end
    end
    visit.depth = unread or latest
    visit.id = visit.depth and "campTalk" or "restGreeting"
  end
  s.campConversation = visit
end

local function nextCampPage(w, skip)
  local s, cfg = w.state, w.data.config
  local visit = s.campConversation
  local camp = visit.id == "campTalk"
  local rows = camp and cfg.dialoguePages.campTalk or cfg.dialogues[visit.id]
  local count = 0
  for _, row in ipairs(rows or {}) do
    if not camp or row.depth == visit.depth then
      count = count + 1
    end
  end
  if not skip and count > visit.page + 1 then
    visit.page = visit.page + 1
    return
  end
  if camp then
    s.campTalkHeard = s.campTalkHeard or C.list()
    Items.add(s.campTalkHeard, visit.depth)
  end
  s.campConversation = nil
end

local function story(ctx, w, a, skippedPage)
  local s, f = w.state, w:floor()
  if f.statueInspect ~= nil then
    local p = f.statueInspect
    f.statueInspect = nil
    Items.searchCourt(w, p)
    return
  end
  local lines = w.data.config.dialogues
  Run.resumeLiev(w)
  
  local function advance(obj, key, name)
    local n = (obj[key] or 0) + 1
    local row = (lines[name] or {})[n + 1]
    if not row or a.kind == "skipLast" then
      obj[key] = nil
      return true
    end
    if row.cg and not skippedPage then
      s.storyArt = s.storyArt or C.list()
      Items.add(s.storyArt, row.cg)
    end
    obj[key] = n
  end
  
  if a.kind == "openingNext" then
    if advance(s, "openingPage", "firstEncounter") then
      s.facing = {0, 1}
    end
  elseif a.kind == "lessonNext" then
    if advance(s.firstOrbLesson, "page", "liviaFirst") then
      local guided = require("BSTower/WorldLesson").guidesAllowed(w.data, s, ctx.profile)
      assert(w:finishFirstOrbLesson(guided))
    end
  elseif a.kind == "dismissEmma" then
    s.pendingEmma = nil
  elseif a.kind == "bossNext" then
    if s.pendingBossStory then
      if advance(s.pendingBossStory, "page", s.pendingBossStory.id) then
        s.pendingBossStory = nil
      end
    elseif s.activeBattle then
      local b = s.activeBattle
      local t = w:tile(b.p)
      if t.portalChallenge == "arriving" then
        t.portalChallenge = "arrived"
      else
        local intro = b.dialogueId or Run.bossIntro(s, t)
        if not intro or advance(b, "dialoguePage", intro) then
          b.openingDialogue = nil
        end
      end
    end
  elseif pending(s.campConversation) then
    nextCampPage(w, a.kind == "skipLast")
  elseif s.npcGreeting then
    local g = s.npcGreeting
    local rows = lines[g.id] or w.data.config.dialoguePages[g.id]
    g.page = g.page + 1
    if a.kind == "skipLast" or g.page >= #rows then
      s.npcGreeting = nil
    end
  elseif s.pendingKaiserFarewell then
    nextKaiser(s.pendingKaiserFarewell, s)
  elseif s.floor == 6 and f.owlDeparture then
    local v = f.owlDeparture
    if v.stage == "jealous" then
      if advance(v, "page", "owlSevenJealous") then
        v.stage = "walk"
      end
    elseif v.stage == "walk" then
      v.stage = "exit"
    elseif v.stage == "exit" then
      if advance(v, "page", "owlSevenExit") then
        v.stage = "portal"
      end
    elseif v.stage == "portal" then
      f.owlBloodRoute, f.owlDeparture, f.owlDeparted = v.route, nil, true
    end
  elseif s.pendingCorpseClue then
    local trace = s.pendingCorpseClue == "mabelTrace23"
    s.pendingCorpseClue = nil
    if trace then
      traceWine(w)
    end
  elseif f.trainPage then
    local id = trains[s.floor]
    if not f.trainReturning and a.kind ~= "skipLast" and f.trainPage + 1 < #lines[id] then
      advance(f, "trainPage", id)
    elseif not f.trainReturning and s.floor ~= 8 then
      f.trainReturning = true
    else
      local exit = f.trainExit
      f.trainDone, f.trainPage, f.trainExit, f.trainKarl, f.trainReturning, f.trainMergeAge = true, nil, nil, nil, nil, nil
      if s.floor == 19 or s.floor == 20 then
        local layout = require("BSTower/WorldLateAdapter")(w, require("BSTower/WorldStoryLayout"))
        layout.finishTrainDiary(s, s.floor)
      end
      if exit then
        stair(w, 1)
      end
    end
  elseif s.lievBarrier then
    local transit = s.lievBarrier
    if advance(transit, "page", "lievBarrier") then
      assert(transit.from == s.floor)
      s.lievBarrier, s.lievWaiting = nil, true
      if transit.kind == "camp" then
        campTravel(w, transit.to)
      else
        assert(transit.kind == "stairs" and transit.to == s.floor - 1 and s.pos == f.start)
        stair(w, -1)
      end
    end
  elseif s.lievReunion then
    s.lievReunion = nil
  elseif f.fifthPage then
    if advance(f, "fifthPage", "mabelFive") then
      f.fifthDone = true
    end
  elseif s.floor == 6 and not f.seventhPainSeen then
    f.seventhPainSeen = true
  elseif s.floor == 7 and f.eighthVisit and ({
    arrival = true,
    intro = true,
    call = true,
    leave = true
  })[f.eighthVisit.phase] then
    local v = f.eighthVisit
    if v.phase == "arrival" or v.phase == "call" then
      v.phase, v.page = v.phase == "arrival" and "intro" or "leave", 0
      w:faceContact(v.seat)
    elseif advance(v, "page", v.phase == "intro" and "finiaEight" or "finiaEightLeave") then
      local shop = v.phase == "intro"
      v.phase, v.page, v.form = shop and "shop" or "done", 0, shop and "karlGlitch" or "hero"
      return
    end
    local line = lines[v.phase == "intro" and "finiaEight" or "finiaEightLeave"][v.page + 1]
    if line.cue == "toKarl" then
      v.form = "karlGlitch"
    elseif line.cue == "toGrimm" then
      v.form = "hero"
    end
  elseif f.tenthVisit and f.tenthVisit.phase ~= "done" then
    local v = f.tenthVisit
    if v.phase == "arrival" then
      v.phase = "talk"
    elseif v.phase == "departure" then
      v.phase = "done"
    elseif advance(v, "page", "mabelTen") then
      v.phase = "departure"
    end
  elseif f.nordenPlaced and not f.nordenDone then
    if f.nordenPhase == "departure" then
      f.nordenPhase, f.nordenPage, f.nordenDone = nil, nil, true
      w:uncoverNordenHole(f)
    elseif f.nordenPage == nil then
      f.nordenPage = 0
    elseif advance(f, "nordenPage", "nordenVisit") then
      f.nordenPhase = "departure"
    end
  elseif w:thirteenthVisitSeat() then
    if advance(f, "thirteenthPage", "mabelThirteen") then
      f.thirteenthDone = true
    end
  elseif s.floor == 17 and f.lievLeaving then
    f.lievLeaving, f.lievFarewellPending, f.lievFarewellDone = nil, nil, true
    s.lievJoined, s.lievWaiting = false, nil
  elseif not (not f.lievPage and (not (s.floor == 15 and f.lievIntro) or s.lievJoined)) or s.floor == 16 and f.lievQuestionPending or s.floor == 17 and f.lievFarewellPending then
    if advance(f, "lievPage", ({
      [15] = "lievSixteen",
      [16] = "lievSeventeen",
      [17] = "lievEighteen"
    })[s.floor]) then
      f.lievDone, f.lievIntro = true, nil
      if s.floor == 15 then
        s.lievJoined = true
      elseif s.floor == 16 then
        f.lievQuestionDone = true
        f.lievQuestionPending = nil
      else
        f.lievLeaving = true
      end
    end
  elseif f.twentySecondVisit and f.twentySecondVisit.phase ~= "done" then
    local v = f.twentySecondVisit
    if v.phase == "departure" or a.kind == "skipLast" then
      for i, t in ipairs(f.grid) do
        if t.twentySecondGuest then
          f.grid[i] = {kind = "empty"}
          break
        end
      end
      v.phase, v.page, v.seat = "done", nil, nil
    elseif advance(v, "page", "mabelTwentyTwo") then
      v.phase = "departure"
    end
  elseif f.wineStory and f.wineStory.phase ~= "done" and f.wineStory.phase ~= "off" then
    local v = f.wineStory
    if v.phase == "strike" or v.phase == "exit" or a.kind == "skipLast" then
      f.grid[v.seat + 1] = {kind = "empty", decoration = "mabelTrace"}
      if not s.mabelLost then
        for i = 1, 22 do
          s.floors[i] = C.copy(s.floors[i])
        end
        local layout = require("BSTower/WorldLateAdapter")(w, require("BSTower/WorldStoryLayout"))
        layout.retireEarlierMabel(s)
      end
    end
    v.offset = nil
    if v.phase == "exit" or a.kind == "skipLast" then
      v.phase, v.page = "done", nil
    elseif v.phase == "strike" then
      v.phase = "fairy"
      v.page = 0
    elseif advance(v, "page", v.phase == "wine" and "mabelTwentyThree" or "lievTwentyThree") then
      v.phase = v.phase == "wine" and "strike" or "exit"
      v.page = 0
    end
  elseif s.floor == 23 or s.floor == 24 then
    local goat = s.floor == 23
    local key = goat and "goatStory" or "stageStory"
    local phase = f[key]
    if phase == "leave" then
      f[key] = "done"
    elseif phase == "arrive" and not f.stagePage then
      f.stagePage = 0
    elseif phase == "farewell" then
      if advance(f, "stagePage", goat and "lievAfterGoat" or "mabelAfterMary") then
        f[key] = "leave"
      end
    elseif advance(f, "stagePage", goat and "lievTwentyFour" or "maryTwentyFive") then
      f[key] = goat and "follow" or "battle"
    end
  elseif f.courtPhase == "clockwork" then
    startTrial(ctx, w)
  elseif f.courtPhase == "arriving" then
    f.courtPhase, f.courtMs = nil, nil
    s.rush.opening, s.rush.arriving = nil, nil
  elseif f.courtPhase == "concession" then
    f.courtPhase, f.courtMs = nil, nil
    endTrial(w, "concession")
  elseif f.courtDialogue then
    if advance(f, "courtPage", f.courtDialogue) then
      f.courtDialogue = nil
      if f.courtPhase == "offer" then
        f.courtPhase = "choice"
      elseif f.courtPhase == "accept" then
        f.courtPhase, f.courtMs = "clockwork", 790
      else
        f.courtPhase = nil
        f.courtTalked = true
      end
    end
  elseif f.lastCue then
    local key = f.lastCue
    f.dialogueGifts = nil
    if f.lastDialogue and not advance(f, "lastLine", f.lastDialogue) then
      if key == "mystery" and f.lastDialogue == "mabelMystery" and lines[f.lastDialogue][f.lastLine + 1].textId == "line3" then
        storyGifts(w, not skippedPage)
      end
      return
    end
    if advanceContact(w) then
      return
    end
    if key == "station" then
      s.stationEnding, s.ending = true, "lastSquare"
      f.lastLine = math.max(0, #lines.lastStation - 1)
      return
    end
    cue(f, finale[key] and finale[key][2])
    if key == "fall" then
      stair(w, 1, true)
    elseif key == "mystery" then
      storyGifts(w, false)
      if s.difficulty and s.sanctumSeenTier == s.difficulty then
        cue(f, nil)
        stair(w, 1, true)
      end
    elseif key == "collapse" or key == "eyeArrival" then
      stageWake(w)
    elseif key == "arrival" then
      f.arrivedByTrain = true
      s.sanctumSeenTier = s.difficulty
    elseif key == "frenzy" then
      local eye = w:tile(f.eyeSeat)
      local hp = (f.drainStart or {}).hero or s.hp
      s.hp = math.min(s.hp, math.max(1, math.ceil(hp * 0.04)))
      eye.hp = math.max(eye.hp, eye.maxHp or eye.initialLife or eye.hp)
      f.drainStart = nil
    elseif allyMoves[key] then
      f.allyStep = key == "allyRend" and 0 or allyStep(f) + 1
      if key == "allyVerdict" then
        w:tile(f.eyeSeat).allyVerdictReady = true
      end
      f.helped, f.lastAllySkill = true, key
      f.allyStrikeDue, f.allyRendHits, f.allyInterrupted = nil, nil, nil
      eyeInterlude(w, f.eyeSeat)
    elseif key == "resume" then
      local eye = w:tile(f.eyeSeat)
      f.rescued, f.lastBlood = true, f.farewellSeat
      eye.hp, eye.orbWard, eye.firstSpent, eye.exposed = 1, 0, true, true
    elseif key == "repeat" then
      f.farewellDone = true
    end
  elseif f.legacyFinale then
    f.legacyFinale = nil
  else
    error("unsupported story on floor " .. s.floor)
  end
end

local function present(x)
  return pending(x) and x ~= 0 and x ~= ""
end

local function counterEntry(t, enemy, locale)
  if present(t.evadeSuccess) then
    return message("evaded")
  end
  if t.verdictBlocked then
    return message("verdictBlocked")
  end
  if t.verdict then
    return message("verdictApplied")
  end
  if t.collapse then
    return message("collapseFatal")
  end
  local counter = t.counter or 0
  local flags = pending(t.counterBlocked) and t.counterBlocked or {}
  local blocked = 0 < #flags
  for _, v in ipairs(flags) do
    if not v then
      blocked = false
    end
  end
  local hits = pending(t.counterHits) and #t.counterHits or 0
  if present(t.attackArt) or present(t.moveName) then
    local art = t.attackArt
    local move
    if present(art) and locale["ui.move_" .. art] then
      move = message("move_" .. art)
    elseif present(art) and locale["rules.attackNames." .. art] then
      move = {
        ref = "rules.attackNames." .. art
      }
    elseif present(t.moveName) then
      move = t.moveName
    else
      move = enemy
    end
    if present(t.support) then
      if not present(t.selfHeal) and not present(t.selfLoss) then
        return move
      end
      return message(present(t.selfHeal) and "supportHealAmount" or "supportLossAmount", {
        name = move,
        value = present(t.selfHeal) and t.selfHeal or t.selfLoss
      })
    end
    return message("counterMoveLog", {
      move = move,
      hits = 1 < hits and message("multiHitCount", {count = hits}) or "",
      critical = t.counterCritical and message("wordPrefix", {
        word = message("critLabel")
      }) or "",
      blocked = blocked and message("wordPrefix", {
        word = message("blockedHit")
      }) or "",
      damage = t.sealed and message("sealedDamage") or message("counterDamage", {counter = counter})
    })
  end
  if blocked then
    return message("blockedAmount", {
      event = message("counterBlock", {enemy = enemy}),
      value = counter
    })
  end
  if t.charged and not t.sealed then
    return message("chargedDamage", {counter = counter})
  end
  return message(t.sealed and "counterSeal" or 0 < counter and "counterHit" or "counterBlock", {enemy = enemy, n = counter})
end

local function attackEntry(t, locale)
  local mode = t.mode
  if present(t.recipe) then
    return message(t.recipe)
  end
  if mode == "slash" then
    return message("physical")
  end
  if mode == "blade" then
    return message("enchantedStrike")
  end
  if mode ~= "magic" then
    local id = "cfg.loot.supplies." .. mode .. ".name"
    return locale[id] and {ref = id} or message(mode)
  end
  local seq = pending(t.seq) and t.seq or {}
  local el = seq[1]
  for i = 2, #seq do
    if seq[i] ~= el then
      el = nil
      break
    end
  end
  if el then
    local id = "cfg.names.ranks." .. el .. "." .. #seq - 1
    if locale[id] then
      return {ref = id}
    end
  end
  return message("castNormal")
end

function Run.recordTurn(w, t, e)
  if not present(t.mode) then
    return
  end
  local s = w.state
  local enemy = {
    ref = "cfg.names.monsters." .. e.type
  }
  local parts = C.list()
  
  local function add(v)
    parts[#parts + 1] = v
  end
  
  local function flag(condition, key, params)
    if present(condition) then
      add(message(key, params))
    end
  end
  
  if present(t.victory) and not present(e.ashSpirit) then
    local n = e.gold or 0
    local monster = w.data.config.monsters[e.type]
    addEntry(s, message(monster and monster.noLoot and "bossDefeatedNoLoot" or "kill", {enemy = enemy, n = n}), 0 < n and {kind = "currency"} or nil)
  elseif present(t.interrupt) then
    add(message(t.mode))
    add(message(t.stance == "guard" and "brokenGuard" or "interruptedCharge"))
    flag(t.total, "totalDamage", {
      total = t.total
    })
    flag(t.ignored, "ignoreGuardLabel")
    flag(t.critical, "critLabel")
    flag(t.anchorFracture, "anchorFracture", {
      value = t.anchorFracture
    })
    flag(t.anchorPurge, "anchorPurge")
    flag(not t.victory, "enemyExposed")
  else
    if t.mode == "defend" then
      add(message(t.mode))
    elseif t.mode == "evade" then
      add(message(not t.evadeSuccess and (present(t.loss) or t.verdict) and "evadeFailed" or "evade"))
    end
    flag(t.exposed, "exposedTurn")
    flag(t.playerBroken, "playerGuardBroken")
    flag(t.oniReadied, "oniReady")
    flag(t.oniStrike or t.reprisalPierce, "oniRelease")
    local repeated, element
    local hits = pending(t.hits) and t.hits or {}
    for _, h in ipairs(hits) do
      if 0 < (h.damage or 0) then
        repeated = repeated or h.gearRepeat
        if h.gearElement and not element then
          element = h.element
        end
      end
    end
    flag(repeated, "gearRepeatSlash")
    if element then
      add(message("gearOrbPursuit", {
        element = {
          ref = "cfg.names.elements." .. element
        }
      }))
    end
    flag(t.gearWound, "spellFragile", {
      value = t.gearWound
    })
    flag(t.gearFollowup, "gearFollowup", {
      n = t.gearFollowup
    })
    flag(t.guardIce, "guardIce")
    flag(t.evadeCooldown, "evadeCooldown", {
      n = t.evadeCooldown
    })
    flag(t.opening, "castFirst", {
      n = t.first
    })
    if pending(t.orbsGained) and 0 < #t.orbsGained then
      local orbs = C.list()
      for i, el in ipairs(t.orbsGained) do
        orbs[i] = {
          ref = "cfg.names.orbs." .. el
        }
      end
      add(message("orbBoxReceived", {
        name = attackEntry(t, w.data.chinese or {}),
        orbs = {
          list = orbs,
          separator = "listSeparator"
        }
      }))
    end
    local refund = present(t.gearRefund) and "gearRefund" or present(t.staffRefund) and "staffRefund" or t.recipe == "returnCloud" and present(t.returnOrb) and "ravenReclaimed"
    if refund and pending(t.seq) and 0 < #t.seq then
      add(message(refund, {
        orb = {
          ref = "cfg.names.orbs." .. t.seq[#t.seq]
        }
      }))
    end
    flag(t.moonOrb, "moonPursuitOrb")
    flag(present(t.anchorWound) and not t.victory, "spellFragile", {
      value = t.anchorWound
    })
    if present(t.healing) and (w.data.chinese or {})["cfg.loot.supplies." .. t.mode .. ".name"] then
      add({
        parts = {
          attackEntry(t, w.data.chinese),
          {
            ref = "ui.battleSeparator"
          },
          message("healCast", {
            n = t.healing
          })
        }
      })
    end
    flag(present(t.extra) and not t.victory, "extraUsed")
    if t.recipe == "banner" then
      add(attackEntry(t, w.data.chinese or {}))
    end
    local reflected = 0
    if pending(t.coronaResult) and pending(t.coronaResult.arcs) then
      for _, arc in ipairs(t.coronaResult.arcs) do
        reflected = reflected + (arc.damage or 0)
      end
    end
    if 0 < #hits then
      local damage = t.recipe == "banner" and message("bannerRaise") or message("castDamage", {
        n = t.total
      })
      local line = {
        attackEntry(t, w.data.chinese or {}),
        {
          ref = "ui.battleSeparator"
        },
        damage
      }
      if 0 < reflected then
        line[#line + 1] = {
          ref = "ui.battleSeparator"
        }
        line[#line + 1] = message("coronaNumber", {damage = reflected})
      elseif present(t.damageBlock) then
        line[#line + 1] = {
          ref = "ui.battleSeparator"
        }
        line[#line + 1] = message(t.damageBlock)
      end
      add({parts = line})
    elseif 0 < reflected then
      add(message("coronaNumber", {damage = reflected}))
    end
    if e.ashSpirit and e.hp == 0 then
      add({
        parts = {
          enemy,
          {
            ref = "ui.battleSeparator"
          },
          message("mabelGodFelled")
        }
      })
    end
    if present(t.responds) then
      if pending(t.summoned) and 0 < #t.summoned then
        for _, summon in ipairs(t.summoned) do
          add(message("supportLossAmount", {
            name = {
              ref = "cfg.names.monsters." .. summon.id
            },
            value = summon.damage
          }))
        end
      else
        add(counterEntry(t, enemy, w.data.chinese or {}))
      end
    end
    flag(t.purified, "purifiedStatus")
    flag(t.rescue, "rescueCast", {
      n = t.rescue
    })
  end
  if 0 < #parts then
    addEntry(s, #parts == 1 and parts[1] or {
      list = parts,
      separator = "battleSeparator"
    })
  end
  
  local function orb(entry)
    if pending(entry) and entry.element then
      addEntry(s, message("orbGain", {
        orb = {
          ref = "cfg.names.orbs." .. entry.element
        },
        n = 1
      }))
    end
  end
  
  orb(t.combatOrb)
  if pending(t.skyOrb) and (not pending(t.combatOrb) or t.skyOrb.slot ~= t.combatOrb.slot) then
    orb(t.skyOrb)
  end
  if pending(t.strike) then
    addEntry(s, message("riposteLog", {
      damage = t.strike.damage,
      value = t.strike.stun and message("stunnedSuffix") or ""
    }))
  end
end

local function fight(ctx, w, a)
  local s, f = w.state, w:floor()
  local p = a.p or s.activeBattle.p
  local host = w:tile(p)
  local target = s.activeBattle and s.activeBattle.target
  local e = target and host.ashSpirits and host.ashSpirits[target] or host
  if a.kind == "approachChallenge" then
    if not w:waitingChallenge(p) then
      return
    end
    if not Items.grantEmma(w) then
      approachGate(w, p)
    end
    return
  end
  if a.kind ~= "battleTurn" and a.kind ~= "bossNext" then
    local b = {
      p = p,
      floor = s.floor
    }
    s.activeBattle = b
    local intro = Run.bossIntro(s, e)
    if e.portalChallenge then
      e.portalChallenge = "accepted"
    end
    if e.type == "owl" then
      if s.owlAwake and not e.prisonLord then
        intro = nil
      end
      s.owlAwake = true
    end
    if f.eyeSeat == p then
      eyeInterlude(w, p)
    end
    if intro and w.data.config.dialogues[intro] then
      if adjacent(s.pos, p) then
        w:faceContact(p)
      end
      b.openingDialogue, b.dialogueId, b.dialoguePage = true, intro, 0
    end
    return
  end
  local owner = host.ashTrial and host or e
  local seventh = s.floor == 6 and e.type == "owl" and e.prisonLord
  local kaiser = s.floor == 5 and e.type == "kaiser" and e.guardian and not e.ashTrial
  local prior = {
    id = e.type,
    hp = s.hp,
    enemyHp = e.hp,
    total = e.first,
    actTwo = e.owlRenewed,
    from = s.pos,
    seat = p,
    centerOffset = w:centerOffset(e.type),
    boss = e.guardian or e.exit or e.prisonLord or e.ashTrial or e.ashSpirit,
    arena = host.ashTrial,
    storyDeath = seventh or kaiser
  }
  local banner = 0 < (owner.bannerTurns or 0)
  local shield = owner.soulShieldGuard ~= nil or 0 < (owner.soulShieldTurns or 0)
  local turn
  if a.kind == "bossNext" then
    turn = assert(ctx.combat.prisonBeat(s, e))
    if not turn.defeated and not turn.victory and e.prisonLord and not e.sevenSpoke and 0 < ctx.combat.openingLeft(e) then
      e.sevenSpoke = true
      s.activeBattle.openingDialogue, s.activeBattle.dialogueId, s.activeBattle.dialoguePage = true, "owlSevenFight", 0
    end
  else
    turn = ctx.combat.encounterTurn(s, e, a.mode, a.slots)
  end
  assert(not turn.error or turn.error == Data.null, tostring(turn.error))
  prior.after, prior.left = s.hp, e.hp
  prior.shieldRelease = (shield or turn.recipe == "soulShield" and #(turn.hits or {}) > (turn.recipeOpener and 1 or 0)) and owner.soulShieldGuard == nil and (owner.soulShieldTurns or 0) == 0
  prior.bannerRelease = (banner or turn.recipe == "banner") and ((owner.bannerTurns or 0) == 0 or turn.defeated or turn.victory and owner == e)
  local score = require("BSTower/RunFeedback")(ctx, turn, a, prior)
  if a.kind == "battleTurn" then
    Run.recordTurn(w, turn, e)
  end
  if turn.mode == "magic" then
    s.magicGuidePending = false
  end
  if turn.interrupt then
    s.breakGuidePending = false
  end
  s.slashGuidePending = false
  if turn.defeated then
    if s.rush then
      endTrial(w)
    end
    if e.guardian then
      s.failedGuardian = {
        floor = s.floor,
        p = p
      }
    end
    s.dead = true
    s.hp = 0
    s.activeBattle = nil
  elseif host.ashTrial then
    if e ~= host and e.hp == 0 then
      s.activeBattle.target = nil
    end
    if host.hp == 0 then
      s.kills = s.kills + 1
      endTrial(w, "defeat")
    elseif ctx.combat.ashConcedes(host) then
      f.courtPhase, f.courtMs = "concession", 1500
    end
  elseif f.eyeSeat == p and eyeInterlude(w, p, turn) then
  elseif turn.victory then
    Items.add(s.bestiaryDefeats, e.type)
    s.kills = s.kills + 1
    local ground, receipt = Items.victory(w, e, p)
    Items.grantEmma(w)
    s.activeBattle = nil
    if f.terminalRoom == "blood" and f.eyeSeat == p then
      cue(f, "thanks")
    end
    if e.portalChallenge then
      s.pendingBossStory = {
        id = "mirandaVictory",
        page = 0,
        p = p,
        receipt = receipt
      }
    elseif score and not prior.storyDeath and receipt and (0 < #receipt.items or 0 < #receipt.learned) then
      receipt.enemy = e.type
      score.loot = receipt
    end
    if p == f.exit then
      f.grid[p + 1] = {kind = "up"}
    else
      f.grid[p + 1] = e.drop or e.under or {
        kind = "empty",
        landing = e.landing
      }
    end
    local fixtures = require("BSTower/WorldFixtures")
    fixtures.storyVictory(w, p, e)
    if score and score.bossBlood and score.bossBlood.persist then
      f.bossBlood = f.bossBlood or C.dict()
      f.bossBlood[tostring(p)] = score.bossBlood.mark
    end
    local blood = score and score.edithBlood
    if blood and type(f.edithMist) == "table" and f.edithMist.p == p then
      local mark = blood.mark
      f.edithMist.x, f.edithMist.y = mark.mistX, mark.footY
      f.edithMist.mark = {
        x = mark.x,
        y = mark.y,
        dir = mark.dir
      }
    end
    fixtures.separateClue(w, p)
    local seats = C.list()
    for _, id in ipairs(ground) do
      local seat = fixtures.drop(w, p, {
        kind = "gearDrop",
        gear = {id}
      })
      if seat then
        seats[#seats + 1] = seat
      end
    end
    if kaiser then
      kaiserFarewell(w, p, e, receipt)
      s.pendingKaiserFarewell.dropSeats = seats
    elseif seventh then
      local route = require("BSTower/Map").path(f.grid, p, f.exit, function(tile)
        return tile.kind ~= "wall" and not tile.inspectOnly
      end)
      f.owlDeparture = {
        p = p,
        stage = "jealous",
        enemy = e,
        route = route or {
          p,
          f.exit
        },
        reward = receipt and {
          drops = receipt.items,
          learned = receipt.learned
        }
      }
    end
    local percent = w.data.config.depth.lievHealPercent or 5
    if s.lievJoined and not s.lievWaiting and s.floor >= 15 and not s.dead and 0 < s.hp and 0 < percent then
      local limit = w:maxHp()
      local gain = math.max(0, math.min(limit - s.hp, math.max(1, math.floor(limit * percent / 100 + 0.5))))
      s.hp = s.hp + gain
      if 0 < gain and score then
        score.lievHeal = gain
      end
    end
    if s.floor == 15 and e.lievGateGuard and not s.lievJoined then
      f.lievIntro, f.lievPage = true, 0
    elseif s.floor == 16 and e.lievQuestion and not f.lievQuestionDone then
      f.lievQuestionPending, f.lievPage = true, 0
      s.lievJoined, s.lievWaiting, s.facing = true, nil, {
        s.pos % 8 < 4 and 1 or -1,
        0
      }
    elseif s.floor == 17 and e.guardian and e.type == "oniWarrior" and not f.lievFarewellDone then
      f.lievFarewellPending, f.lievPage = true, 0
      s.lievJoined, s.lievWaiting = true, nil
    end
    if e.guardian or e.prisonLord then
      if f.goatStory and e.type == "blackGoat" then
        f.goatStory, f.stagePage = "farewell", 0
      end
      if f.stageStory and p == f.marySeat then
        f.stageStory, f.stagePage = "farewell", 0
        if s.floor == 24 and e.guardian and e.type == "worm" and not e.ashTrial then
          w:restoreEarlierMabel()
        end
      end
    end
    local seat = f.terminalRoom == "mary" and f.marySeat or f.terminalRoom == "blood" and f.eyeSeat
    if seat then
      f.gateOpen = w:tile(seat).kind ~= "enemy"
    end
  end
  return score
end

local function resetGuardian(w, depth, enemy)
  enemy.guardBonus, enemy.evadeBonus = nil, nil
  if enemy.portalChallenge then
    enemy.portalChallenge = "waiting"
    enemy.challengeLine, enemy.slowTurns, enemy.axeRoll, enemy.axeCritStreak, enemy.verdictCooldown = nil, nil, nil, nil, nil
  end
  enemy.hp = enemy.maxHp or enemy.hp
  if enemy.orbWard ~= nil then
    enemy.orbWard = math.min(enemy.hp, math.ceil(enemy.hp / 5))
  end
  local row = w.data.config.campaign[depth + 1]
  local opening
  for _, key in ipairs({"vanguard", "boss"}) do
    local boss = row[key]
    if boss and boss ~= Data.null and boss.type == enemy.type then
      opening = boss.opening
      break
    end
  end
  enemy.stanceStep = (opening or 1) - 1
  for _, key in ipairs({
    "firstSpent",
    "openingDone",
    "owlRenewed",
    "riposteSerial",
    "gearRefundUsed",
    "refundSteps",
    "guardIceUsed",
    "oniReady",
    "bloodBlade",
    "deadWait",
    "honeySpent",
    "honeyRounds",
    "skyRounds",
    "hoodRounds",
    "frostUses",
    "gunFocus",
    "exposed",
    "breakGuideFollowUp",
    "breakWait",
    "ordinaryBreakCooling",
    "shotsFired",
    "wineTurn",
    "wineUses",
    "watchUses",
    "mirrorsLeft",
    "mirrorsCleared",
    "soulLightUsed",
    "dreamWeakened",
    "slashSerial"
  }) do
    enemy[key] = nil
  end
end

local function resetEncounters(w)
  local s = w.state
  local failed = s.failedGuardian
  for i, f in ipairs(s.floors) do
    local room = i == s.floor + 1 and f or nil
    for j, e in ipairs(f.grid) do
      if e.kind == "enemy" then
        local guardian = failed and e.guardian and failed.floor == i - 1 and failed.p == j - 1
        if guardian or e.wineTurn ~= nil or e.wineUses ~= nil or e.watchUses ~= nil or e.meadActions ~= nil then
          if not room then
            room = C.copy(f)
            s.floors[i] = room
          end
          local enemy = room.grid[j]
          if guardian then
            resetGuardian(w, i - 1, enemy)
          end
          enemy.wineTurn, enemy.wineUses, enemy.watchUses, enemy.meadActions = nil, nil, nil, nil
        end
      end
    end
  end
  s.failedGuardian, s.inOwlPrison = nil, nil
  if s.rush then
    endTrial(w)
  end
end

function Run.pauseKaiser(s, ageMs)
  local shot = s.pendingKaiserFarewell
  if shot and shot.phase == "scene" and ageMs and 0 <= ageMs and ageMs < shot.span and ageMs > (shot.age or 0) then
    shot.age = ageMs
    return true
  end
end

local function act(ctx, w, a, skippedPage)
  local k, p = a.kind, a.p
  if k == "journeyTime" then
    w.state.playTimeMs = a.totalMs
    return
  end
  local s, f = w.state, w:floor()
  local t = p and w:tile(p)
  if f.statueInspect ~= nil then
    assert(k == "storyNext", "finish court investigation first")
  end
  if k == "buy" or k == "trade" then
    assert(t and (p == s.pos or adjacent(s.pos, p)) and not t.visit and not t.cellar and not s.dead and not pending(s.activeBattle) and not pending(s.ending), "shop unavailable")
    if k == "trade" then
      assert(t.kind == "mabelRest" or t.kind == "polarBear" and a.id == "forge", "service unavailable")
    end
  end
  if k == "openDoor" then
    if t.prisonGate then
      if s.floor == 6 and not f.owlGateWarned then
        f.owlGateWarned = true
        return
      end
      assert(s.keys[a.key] > 0)
      s.keys[a.key] = s.keys[a.key] - 1
      f.grid[p + 1] = {kind = "empty", openGate = true}
      f.prisonOpen = true
    else
      assert(w:unlock(p, a.key))
    end
  elseif k == "lightCamp" then
    local lit, gained = w:lightCamp()
    assert(lit)
    addEntry(s, 0 < gained and message("campOpenedHeal", {n = gained}) or message("campOpened"))
  elseif k == "campTravel" then
    campTravel(w, a.floor)
  elseif k == "pullLever" then
    assert(w:pullLever(p))
    Items.candy(w, "lever", p)
  elseif k == "revive" then
    if not s.dead then
      return
    end
    local penalty = w:deathPenalty()
    s.dead = false
    s.activeBattle = nil
    resetEncounters(w)
    if w:inFinalSanctum() then
      f.arrivedByTrain, s.eyeArrivalSeen = true, true
      local eye = w:tile(f.eyeSeat)
      if eye.kind == "enemy" and eye.type == "abyssEye" then
        for _, key in ipairs({
          "helped",
          "rescued",
          "lastBlood",
          "lastAllySkill",
          "allyStep",
          "allyStrikeDue",
          "allyInterrupted",
          "allyRendHits",
          "drainStart",
          "hoodCutin",
          "lastCue",
          "lastLine",
          "lastDialogue",
          "lastMs",
          "lastElapsed",
          "lastContact",
          "nextContactMs"
        }) do
          f[key] = nil
        end
        eye.hp = eye.maxHp or eye.initialLife or eye.hp
        for _, key in ipairs({
          "rounds",
          "firstSpent",
          "openingDone",
          "exposed",
          "orbWard",
          "breakWait",
          "ordinaryBreakCooling",
          "guardBonus",
          "evadeBonus",
          "slowTurns",
          "bannerTurns",
          "allyVerdictReady"
        }) do
          eye[key] = nil
        end
        eye.stanceStep = (w.data.config.campaign[s.floor + 1].boss.opening or 1) - 1
        f.gateOpen = false
      end
      w:restoreSanctum()
      local camp = w:campPosition()
      if 0 <= camp then
        f.campLit = true
      end
      s.pos = 0 <= camp and camp or assert(w:stairLanding(f, f.start))
      s.facing = {0, 1}
    else
      s.floor = 0
      s.pos = assert(w:stairLanding(w:floor(), w:floor().start))
    end
    s.hp = w:maxHp()
    s.gold = s.gold - penalty.loss
    s.deathCount = penalty.n
    s.nextAttackBonus, s.nextDamageReduction, s.wheelEcho, s.darkEcho = nil, nil, nil, nil
  elseif k == "ashTarget" then
    s.activeBattle.target = a.id
  elseif k == "replaceGroundOrb" then
    assert(w:pickOrb(p, t, a.slot, s.orbs[a.slot + 1]))
  elseif k == "inspectBear" then
    local id = require("BSTower/WorldFixtures").investigateBear(w, p)
    if id then
      if adjacent(s.pos, p) then
        w:faceContact(p)
      end
      Items.add(s.clues, id)
    end
  elseif k == "inspectClue" then
    if w:isCourtProp(t) then
      if adjacent(s.pos, p) and not s.dead and not s.activeBattle then
        f.statueInspect = p
      end
      return
    end
    local v = t.visit or t
    if v.kind == "karlLetter" then
      Items.searchCorpse(w, p)
      return
    end
    if v.nordenHole then
      if f.nordenDone then
        inspectTrace(w, p, v, "holeRead", "nordenHole11")
      end
      return
    end
    if f.terminalRoom == "blood" and p == f.farewellSeat and w:interactionTile(p).traceId == "mabelTraceLast" then
      inspectTrace(w, p, t, "traceRead", "mabelTraceLast")
      return
    end
    if s.floor == 22 and f.wineStory and f.wineStory.phase == "done" and p == f.wineStory.seat and v.decoration == "mabelTrace" then
      inspectTrace(w, p, v, "traceRead", "mabelTrace23")
      return
    end
    if p ~= f.exit or not Items.grantEmma(w) then
      if v.kind == "bloodWriting" and not claimWriting(w, p, v) then
        return
      end
      if (v.kind == "bloodWriting" or v.kind == "storyDiary") and adjacent(s.pos, p) then
        w:faceContact(p)
      end
      local key = v.fragment or v.diaryFragment or v.kind == "bloodWriting" and "grimmWill1"
      clue(w, key)
      if v.kind ~= "bloodWriting" then
        if t.visit then
          t.visit = v.underVisit
        else
          f.grid[p + 1] = v.under or {kind = "empty"}
        end
      end
    end
  elseif k == "bossNext" and s.activeBattle and not s.activeBattle.openingDialogue and ctx.combat.owlDuel(w:tile(s.activeBattle.p)) and 0 < ctx.combat.openingLeft(w:tile(s.activeBattle.p)) then
    return fight(ctx, w, a)
  elseif k == "battleStart" or k == "acceptChallenge" or k == "approachChallenge" or k == "battleTurn" then
    return fight(ctx, w, a)
  elseif k == "openingNext" or k == "lessonNext" or k == "storyNext" or k == "bossNext" or k == "dismissEmma" or k == "skipLast" then
    story(ctx, w, a, skippedPage)
  elseif k == "talk" or k == "greet" then
    if t.fifthVisit and not f.fifthDone then
      f.fifthPage = 0
    elseif t.thirteenthGuest and not f.thirteenthDone then
      f.thirteenthPage = 0
    elseif t.twentySecondGuest and not f.twentySecondVisit then
      f.twentySecondVisit = {
        phase = "talk",
        page = 0,
        seat = p
      }
    elseif t.kind == "nordenWatch" and not f.nordenDone then
      f.nordenPage = 0
    elseif f.terminalRoom == "blood" and p == f.farewellSeat and w:interactionTile(p).farewell then
      if adjacent(s.pos, p) then
        w:faceContact(p)
        s.npcGreeting = {
          id = "lastArrival",
          floor = s.floor,
          p = p,
          page = 0
        }
      end
    elseif f.terminalRoom == "ash" and not f.courtTalked then
      f.courtPhase, f.courtDialogue, f.courtPage = "offer", "mabelTrialOffer", 0
    elseif t.kind == "mabelRest" and not t.fifthVisit and (s.pos == p or adjacent(s.pos, p)) then
      campTalk(w, p)
    else
      local vendor = w.data.catalog.scene.npcTalk[t.kind]
      local talk = t.eighthGuest and "finiaEightMenu" or t.kind == "livia" and s.floor == 0 and "liviaFirstTalk" or vendor and vendor.id or t.kind
      if t.kind == "mabelRest" and t.fifthVisit then
        talk = "mabelFiveTalk"
      end
      local lines = w.data.config.dialogues[talk] or w.data.config.dialoguePages[talk]
      if lines and 0 < #lines then
        local reopen = t.fifthVisit or t.eighthGuest or t.kind == "polarBear" or t.kind == "whiteCrow" or t.kind == "livia" and s.floor == 0
        if adjacent(s.pos, p) then
          w:faceContact(p)
        end
        s.npcGreeting = {
          id = talk,
          page = 0,
          p = p,
          floor = s.floor,
          returnMenu = reopen
        }
      end
    end
  elseif k == "offerCourt" then
    f.courtPhase, f.courtDialogue, f.courtPage = "offer", "mabelTrialOffer", 0
  elseif k == "courtChoice" then
    f.courtPhase, f.courtPage, f.courtDialogue = nil, nil, nil
    f.courtTalked = true
    if a.id == "accept" then
      f.courtPhase, f.courtDialogue, f.courtPage = "accept", "mabelTrialAccept", 0
    elseif a.id == "decline" then
      f.courtPhase, f.courtDialogue, f.courtPage = "decline", "lastDecline", 0
    end
  elseif k == "wineOffset" then
    f.wineStory.offset = a.offset
  elseif k == "finalChoice" then
    f.legacyFinale = {
      phase = a.id == "gate" and "gate" or "final",
      page = 0
    }
  elseif k == "kaiserPause" then
    Run.pauseKaiser(s, a.ageMs)
  else
    local handled, event = Items.apply(ctx, w, a)
    if not handled then
      error("unsupported tower action " .. k)
    end
    if event == "dollKicked" then
      addEntry(s, message(event, {
        reveal = {
          ref = "cfg.loot.doll.reveal"
        },
        name = {
          ref = "cfg.loot.doll.name"
        }
      }), {kind = "doll"})
    end
  end
end

local function victoryPrizes(world, prior)
  local prizes
  for i, cell in ipairs(world:floor().grid) do
    local t = cell.visit or cell
    local old = prior[i].visit or prior[i]
    local kind = t.kind
    if (world.floorLoot[kind] or kind == "storyDiary" or kind == "bearDrop" or kind == "lievBear" or t.decoration == "memoryBear" or t.decoration == "greenBear" or t.decoration == "whiteBear" or kind == "doll" and t.dropped) and (old.kind ~= kind or old.decoration ~= t.decoration or old.fragment ~= t.fragment or old.id ~= t.id or old.dropped ~= t.dropped or old.book ~= t.book or old.color ~= t.color or old.element ~= t.element or kind == "gearDrop" and (old.gear or {})[1] ~= (t.gear or {})[1]) then
      prizes = prizes or C.list()
      prizes[#prizes + 1] = {
        seat = i - 1,
        tile = t
      }
    end
  end
  return prizes
end

function Run.apply(ctx, s, actions, sourceWorld)
  local nextState = {}
  for k, v in pairs(s) do
    if k ~= "floors" then
      nextState[k] = C.copy(v)
    end
  end
  nextState.floors = branchFloors(s)
  local w = assert(World.forAction(ctx.data, sourceWorld, s, nextState))
  local score
  for i, a in ipairs(actions) do
    local floor = nextState.floor
    local p = not a.p and nextState.activeBattle and nextState.activeBattle.p
    local before = nextState.gold
    local following = actions[i + 1]
    score = act(ctx, w, a, following and following.kind == a.kind) or score
    require("BSTower/WorldFixtures").releaseDrops(w)
    if p and before < nextState.gold then
      local log = nextState.localObserver or {
        earned = C.dict()
      }
      local row = log.earned[tostring(floor)] or C.dict()
      local cell = tostring(p)
      row[cell] = (row[cell] or 0) + (nextState.gold - before)
      log.earned[tostring(floor)] = row
      nextState.localObserver = log
    end
  end
  if score and (nextState.kills or 0) > (s.kills or 0) and nextState.floor == s.floor and not pending(nextState.pendingKaiserFarewell) then
    score.floorPrizes = victoryPrizes(w, s.floors[s.floor + 1].grid)
  end
  Run.resumeLiev(w)
  return nextState, score
end

return Run
