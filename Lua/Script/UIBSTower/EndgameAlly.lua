local Arena = require("UIBSTower/EndgameArena")
local Shadows = require("UIBSTower/BoardShadows")
local Ally = {}
local assist = {
  assistArrival = true,
  assist = true,
  allyVerdict = true,
  axe = true,
  allyRend = true
}
local stay = {
  frenzy = true,
  wait = true,
  hood = true
}

local function position(session)
  local world = session.world
  local hero = world.state.pos
  local col = hero % 8
  for _, p in ipairs({
    0 < col and hero - 1 or -1,
    col < 7 and hero + 1 or -1,
    hero + 8,
    hero - 8
  }) do
    local t = world:tile(p)
    if t and t.kind == "empty" and not t.visit and not t.decoration and world:anchor(p) == p then
      return Arena.point(session, p)
    end
  end
  local x, y = Arena.point(session, hero)
  return x + (col < 4 and 1 or -1) * 72 * 0.43, y + 8
end

function Ally.board(screen, session, layers)
  local f = session.world:floor()
  local key = f.lastCue
  local battling = not key and session.battle and session.battle.p == f.eyeSeat
  if not assist[key] and (not f.helped or not stay[key] and not battling) then
    return
  end
  local x, y = position(session)
  local l = screen.layout
  local k = l.size / 576
  screen.boardLayer = layers and layers.rows[math.floor(y / 72)]
  local playback = session.playback
  local departing = playback and (playback.score.victory or playback.score.defeated)
  
  local function exitTime()
    return playback.age - math.max(0, playback.score.duration - 1710)
  end
  
  local function shade()
    local r = 1
    if key == "assistArrival" then
      r = math.min(1, session.storyBeat.age / 900)
    elseif departing then
      r = math.max(0, math.min(1, (710 - exitTime()) / 325))
    end
    if r < 0.08 then
      local shadow = screen.nodes.BoardShadowLastAlly
      if shadow then
        shadow.go:SetActive(false)
      end
    else
      Shadows.lastAlly(screen, x, y, r)
    end
  end
  
  if key == "assistArrival" or departing then
    screen:node("BoardShadowLastAlly", "RawImage", 0, 0, 0, 0)
    screen.animations[#screen.animations + 1] = shade
  end
  shade()
  if key == "assistArrival" then
    Arena.challenger(screen, "LastAllyMist", session.storyBeat, x, y)
  else
    local body = screen.bank:lookup("image", "loot-miranda")
    screen:frame("LastAlly", body, 0, 0, body.w, body.h, l.x + (x - 36) * k, l.y + (y - 37) * k, 72 * k, 72 * k)
    if departing then
      local function exit()
        local age = exitTime()
        
        screen.nodes.LastAllyPage1.go:SetActive(age < 160)
        return 160 <= age and age or -1
      end
      
      Arena.stream(screen, "assist-exit", exit, x, y, "LastAllyExit", "BSTower/art/spell-fx/seq-departure-miranda-up.bytes")
    end
  end
  screen.boardLayer = nil
end

local function moveName(session, art)
  for _, move in ipairs(session.data.config.monsters.miranda.bossMoves or {}) do
    if move.attackArt == art then
      return move.name
    end
  end
end

function Ally.sequence(f, score, damage)
  local done = f.lastContact or 0
  local seq = {
    count = done,
    actions = {},
    loss = {}
  }
  local foe = f.grid[f.eyeSeat + 1]
  local hp = foe.hp
  local loss = require("BSTower/RunActions").allyLoss
  for i = done + 1, #score.hits do
    seq.loss[i] = loss(f.lastCue, i, damage, hp)
    hp = hp - seq.loss[i]
    seq.actions[#seq.actions + 1] = {kind = "storyNext"}
  end
  seq.actions[#seq.actions + 1] = {kind = "storyNext"}
  return seq
end

function Ally.strike(screen, session, score)
  local beat, f = session.storyBeat, session.world:floor()
  local x, y = position(session)
  local tx, ty = Arena.point(session, f.eyeSeat)
  local dx, dy = math.floor((x - tx) / 72 + 0.5), math.floor((y - ty + Arena.rowOffset("abyssEye")) / 72 + 0.5)
  local facing
  if math.abs(dx) > math.abs(dy) then
    facing = 0 < dx and "left" or "right"
  else
    facing = 0 < dy and "up" or "down"
  end
  local suffix = score.art .. "-" .. score.count .. "-" .. facing
  local id = beat.id .. "-" .. dx .. "_" .. dy
  local path = "BSTower/art/scene-fx/end-" .. id .. ".bytes"
  local distance = math.abs(dx) + math.abs(dy)
  if distance == 0 or 3 < distance or math.abs(dy) > 2 then
    path = "BSTower/art/spell-fx/seq-foe-" .. suffix .. ".bytes"
  end
  
  local function clock()
    if beat.ally and beat.age >= beat.span then
      return -1
    end
    return math.max(beat.age, math.ceil((f.lastElapsed or 0) * 0.06) / 0.06)
  end
  
  Arena.stream(screen, id, clock, tx, ty, "LastAllyMove", path)
  local progress = beat.ally
  
  local function caption()
    local name = moveName(session, score.art)
    if not name then
      return
    end
    local nodes = require("UIBSTower/Guide").captionAt(screen, "LastAllyName", x, y, tx, ty, name, "bossMove")
    
    local function title()
      local visible = beat.age >= 0 and beat.age < beat.span
      for _, node in ipairs(nodes) do
        screen.nodes[node].go:SetActive(visible)
      end
    end
    
    title()
    screen.animations[#screen.animations + 1] = title
  end
  
  if beat.id == "allyVerdict" then
    caption()
    return
  end
  
  local function latest()
    local i = progress and progress.count or f.lastContact or 0
    return progress and (progress.loss[i] or 0) or beat.loss or 0, score.hits[i]
  end
  
  Arena.stream(screen, "impact-" .. suffix, function()
    local loss = latest()
    return 0 < loss and clock() or -1
  end, tx, ty, "LastAllyImpact", "BSTower/art/spell-fx/seq-hit-" .. suffix .. ".bytes")
  local Playback = require("UIBSTower/BattlePlayback")
  local track = {
    session = session,
    numberStyles = {},
    nodes = {}
  }
  local tint = {
    1,
    0.8980392156862745,
    0.7372549019607844
  }
  local first = progress and (f.lastContact or 0) + 1 or math.max(1, f.lastContact or 0)
  local last = progress and #score.hits or f.lastContact or 0
  for i = first, last do
    local id = "LastAllyLoss" .. i
    screen:node(id, "Text", 0, 0, 0, 0)
    local loss = progress and progress.loss[i] or beat.loss or 0
    
    local function amount()
      local t = (beat.age - score.hits[i].at) / 420
      if loss <= 0 or t < 0 or 1 <= t then
        screen.nodes[id].go:SetActive(false)
        return
      end
      Playback.number(track, screen, id, tostring(loss), f.eyeSeat, t, tint, 0, false)
    end
    
    amount()
    screen.animations[#screen.animations + 1] = amount
  end
  caption()
end

return Ally
