local Board = require("UIBSTower/Board")
local Film = require("UIBSTower/CombatFilm")
local Picking = {}
local clues = {
  bearDrop = true,
  storyDiary = true,
  karlLetter = true,
  bloodWriting = true,
  fallenHero = true,
  nordenWatch = true,
  lievBear = true
}

local function target(world, t)
  return t.farewell or world.floorLoot[t.kind] or clues[t.kind] or t.nordenHole or t.decoration == "mabelTrace" or t.decoration == "memoryBear" or t.decoration == "greenBear" or t.kind == "doll" and t.dropped
end

function Picking.encounterTarget(world, p)
  local t = world:interactionTile(p)
  if t.cellarProp == 14 then
    return t
  end
  if (t.kind == "wall" or t.kind == "empty") and not world:isCourtProp(t) and not target(world, t) then
    return nil
  end
  return t
end

local function selectable(world, t, seat)
  if t.kind ~= "enemy" or t.type == "mimic" and not t.revealed and not t.drop and not t.maxHp and not t.firstSpent then
    return false
  end
  local vault = world:floor().vaultRoom
  local monster = world.data.config.monsters[t.type]
  return t.guardian or t.prisonLord or #(world.shapes[t.type] or {}) > 1 or vault and vault.guard == seat or monster and monster.bossMoves
end

local function loadMasks(ui)
  local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(CS.UnityEngine.TextAsset))
  local raw = get(ResManager, "BSTower/config/board-picking.bytes", nil, false).bytes
  local size, pos = string.unpack("<I4", raw)
  ui.pickMasks = {
    entries = ui.data.decode(raw:sub(pos, pos + size - 1)),
    raw = raw,
    base = pos + size
  }
  return ui.pickMasks
end

local function opaque(bank, clip, frame, dx, dy)
  if dx < 0 or dy < 0 or dx >= frame[3] or dy >= frame[4] then
    return false
  end
  if not clip.bits then
    local start = bank.base + clip.pos
    clip.bits = Film.inflate(bank.raw:sub(start, start + clip.len - 1))
  end
  local byte = clip.bits:byte(1 + frame[5] + dy * math.ceil(frame[3] / 8) + math.floor(dx / 8))
  return byte & 1 << dx % 8 ~= 0
end

function Picking.actorHit(ui, b, x, y)
  local bank = ui.pickMasks or loadMasks(ui)
  local clip = bank.entries[b.ashActor]
  if not clip then
    return false
  end
  local ms = ui.clock or 0
  local frame = clip.frames[clip.indices[1 + math.floor(ms % clip.cycle * #clip.indices / clip.cycle)]]
  local dx = math.floor((x - b.x) * frame[3] / b.w)
  local dy = math.floor((y - b.y) * frame[4] / b.h)
  return opaque(bank, clip, frame, dx, dy)
end

local function hits(ui, w, t, seat, x, y)
  local bank = ui.pickMasks or loadMasks(ui)
  local id = t.type
  if id == "oldKing" and (t.mirrorsCleared or 0 < (t.mirrorsLeft or 0) and t.hp and t.hp <= math.max(1, math.floor((t.maxHp or t.hp) / 100))) then
    id = "oldKingAwake"
  elseif id == "owl" and w.state.owlAwake then
    id = "owlAwake"
  end
  local clip = bank.entries[id]
  if not clip then
    return false
  end
  local ms = ui.clock or 0
  local frame = clip.frames[clip.indices[1 + math.floor(ms % clip.cycle * #clip.indices / clip.cycle)]]
  local cx, cy = (seat % 8 + 0.5 + w:centerOffset(t.type)) * 72, (math.floor(seat / 8) + 0.5) * 72
  if id ~= "ashMabel" and id ~= "miranda" and id ~= "mimic" and id ~= "yellowSoul" then
    local floats = id == "sleepGod" or id == "duskhookRaven" or id == "birchBud" or id == "fireImp"
    local amp = ui.data.config.interface.sceneShadow.idleLiftPx * (floats and 1.6 or 1)
    cy = cy - math.floor(0.5 + amp * (1 - math.cos(ms * 0.0036 + cx * 0.037 + cy * 0.018)) * 0.5)
  end
  if id == "abyssEye" then
    cx = math.max(58, math.min(518, cx))
    cy = math.max(28, math.min(548, cy + require("UIBSTower/EndgameArena").rowOffset(id))) + 6
  end
  return opaque(bank, clip, frame, x - cx - frame[1], y - cy - frame[2])
end

function Picking.target(ui, world, x, y)
  local l = ui.layout
  local p = Board.cell(l, x, y)
  if not p then
    return
  end
  local f, t = world:floor(), world:tile(p)
  local direct = "cell" .. p
  if f.terminalRoom == "arena" or f.terminalRoom == "parlor" then
    return direct
  end
  local owner = world:anchor(p)
  if owner == p and target(world, world:interactionTile(p)) and not world:guard(t, p) then
    return direct
  end
  local bx, by = math.floor((x - l.x) * 576 / l.size), math.floor((y - l.y) * 576 / l.size)
  for seat = 63, 0, -1 do
    local enemy = f.grid[seat + 1]
    if selectable(world, enemy, seat) and hits(ui, world, enemy, seat, bx, by) then
      return "cell" .. seat
    end
  end
  if world.floorLoot[t.kind] and world:covering(p, false) then
    return "look" .. p
  end
  if selectable(world, world:tile(owner), owner) then
    return "clearTarget"
  end
  return direct
end

return Picking
