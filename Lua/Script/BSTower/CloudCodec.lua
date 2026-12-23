local Data = require("BSTower/Data")
local json = require("vendor/json")
local World = require("BSTower/World")
local Codec = {}
local object = getmetatable(Data.decode("{}"))
local array = getmetatable(Data.decode("[]"))

local function dict()
  return setmetatable({}, object)
end

local function list()
  return setmetatable({}, array)
end

Codec.dict, Codec.list = dict, list

function Codec.copy(v)
  if type(v) ~= "table" or v == Data.null then
    return v
  end
  local out = setmetatable({}, getmetatable(v))
  for k, x in pairs(v) do
    out[k] = Codec.copy(x)
  end
  return out
end

local prefixes, count = {}, 0

local function prefix(key)
  local cached = prefixes[key]
  if cached then
    return cached
  end
  local name = tostring(key)
  local value = json.encode(name) .. ":"
  if count < 512 and type(key) == "string" and #name <= 48 then
    prefixes[key] = value
    count = count + 1
  end
  return value
end

local function encode(v)
  if v == Data.null then
    return "null"
  end
  if type(v) ~= "table" then
    return json.encode(v)
  end
  local out = {}
  local n, mt = #v, getmetatable(v)
  local isList = mt == array
  if 0 < n and mt ~= object then
    isList = true
    for k in pairs(v) do
      if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then
        isList = false
        break
      end
    end
  end
  if isList then
    for i = 1, #v do
      out[i] = encode(v[i])
    end
    return "[" .. table.concat(out, ",") .. "]"
  end
  for key, x in pairs(v) do
    out[#out + 1] = prefix(key) .. encode(x)
  end
  table.sort(out)
  return "{" .. table.concat(out, ",") .. "}"
end

Codec.encode = encode

function Codec.pack(raw)
  local io = CS.System.IO
  local sink = io.MemoryStream()
  local z = io.Compression.DeflateStream(sink, io.Compression.CompressionMode.Compress, true)
  z:Write(raw, 0, #raw)
  z:Close()
  local result = "z" .. CS.System.Convert.ToBase64String(sink:ToArray())
  sink:Close()
  return result
end

function Codec.unpack(str)
  assert(#str <= 32768 and str:sub(1, 1) == "z", "invalid save length")
  local io = CS.System.IO
  local source = io.MemoryStream(CS.System.Convert.FromBase64String(str:sub(2)))
  local z = io.Compression.DeflateStream(source, io.Compression.CompressionMode.Decompress, false)
  local reader = io.BinaryReader(z)
  local bytes = reader:ReadBytes(262145)
  reader:Close()
  assert(#bytes <= 262144, "invalid progress")
  return Data.decode(bytes)
end

local group = {}
for k in ("hp maxHp atk def critChance critDamage gold keys kills orbCapacity dead"):gmatch("%S+") do
  group[k] = "hero"
end
for k in ("orbs learned equipped gearBag tonics largeTonics watches wines starOrbBoxes candies goldenMead"):gmatch("%S+") do
  group[k] = "inventory"
end
for k in ("floors seed difficulty accountRun floor pos deepest version playTimeMs activeBattle ending log rng"):gmatch("%S+") do
  group[k] = false
end
local collections = {
  clues = "clues",
  gear = "gearBag",
  bestiary = "bestiaryDefeats",
  storyArt = "storyArt"
}

function Codec.collect(s, profile)
  local additions = dict()
  for dest, src in pairs(collections) do
    local values = profile[dest] or list()
    profile[dest] = values
    local seen = {}
    for _, key in ipairs(values) do
      seen[key] = true
    end
    for _, key in ipairs(s[src] or {}) do
      if not seen[key] then
        values[#values + 1] = key
        seen[key] = true
        additions[dest] = additions[dest] or list()
        table.insert(additions[dest], key)
      end
    end
  end
  return additions
end

local function attrs(s)
  local out = {
    hero = dict(),
    inventory = dict(),
    events = dict(),
    battle = s.activeBattle or Data.null,
    rng = s.rng or s.seed
  }
  for k, v in pairs(s) do
    local section = group[k]
    if section ~= false and not k:match("Version$") then
      local dst = out[section or "events"]
      if (k == "gearBag" or k == "learned" or k == "orbs") and #v == 0 then
        dst[k] = list()
      else
        dst[k] = v
      end
    end
  end
  return out
end

local function floorState(f)
  local result = dict()
  for k, v in pairs(f) do
    if k ~= "grid" and k ~= "dialogueGifts" then
      result[k] = v
    end
  end
  result.grid = list()
  for i, t in ipairs(f.grid) do
    if t.kind == "enemy" and t.initialLife then
      local item = Codec.copy(t)
      item.damageTaken = math.max(0, item.initialLife - item.hp)
      item.initialLife = nil
      result.grid[i] = item
    else
      result.grid[i] = t
    end
  end
  return result
end

local function diffRoom(raw, room)
  local before = Data.decode(raw)
  local cells, put, remove = dict(), dict(), list()
  for i, t in ipairs(room.grid) do
    if encode(t) ~= encode(before.grid[i]) then
      cells[tostring(i - 1)] = t
    end
  end
  for k, v in pairs(room) do
    if k ~= "grid" and encode(v) ~= encode(before[k]) then
      put[k] = v
    end
  end
  for k in pairs(before) do
    if room[k] == nil then
      remove[#remove + 1] = k
    end
  end
  local diff = dict()
  if next(cells) then
    diff.cells = cells
  end
  if next(put) then
    diff.set = put
  end
  if 0 < #remove then
    diff.remove = remove
  end
  return diff
end

function Codec.capture(s, dirty, base)
  local patch, updates = dict(), {}
  for k, v in pairs(attrs(s)) do
    local raw = encode(v)
    if base[k] ~= raw then
      updates[k] = raw
      if base[k] and (k == "hero" or k == "inventory") then
        local orig = Data.decode(base[k])
        local fields = dict()
        for key, x in pairs(v) do
          if encode(x) ~= encode(orig[key]) then
            fields[key] = x
          end
        end
        patch[k] = fields
      else
        patch[k] = v
      end
    end
  end
  for n in pairs(dirty) do
    local room = floorState(assert(s.floors[n + 1]))
    local raw = encode(room)
    if base[n] ~= raw then
      updates[n] = raw
      patch.floors = patch.floors or dict()
      patch.floors[tostring(n)] = base[n] and diffRoom(base[n], room) or room
    end
  end
  if s.ending == "lastSquare" and not base.ending then
    patch.ending = "lastSquare"
    updates.ending = true
  end
  if s.playTimeMs then
    patch.elapsed = math.floor(s.playTimeMs)
  end
  return patch, updates
end

local function contains(entries, id)
  if type(entries) ~= "table" then
    return false
  end
  for _, entry in ipairs(entries) do
    if entry == id then
      return true
    end
  end
  return false
end

function Codec.carryUnlocks(s, profile)
  Codec.collect(s, profile)
  if s.starRainInherited == true and contains(s.learned, "starRain") then
    profile.starRainInherited = true
  end
end

local function inheritUnlocks(s, profile)
  if not profile then
    return
  end
  if contains(profile.gear, "nightSkyHelm") and not contains(s.gearBag, "nightSkyHelm") then
    s.gearBag = Codec.copy(s.gearBag or list())
    table.insert(s.gearBag, "nightSkyHelm")
  end
  if profile.starRainInherited == true then
    s.starRainInherited = true
    if not contains(s.learned, "starRain") then
      s.learned = Codec.copy(s.learned or list())
      table.insert(s.learned, "starRain")
    end
  end
end

local function restoreEnemy(t, spawn, engaged)
  local damage = t.damageTaken
  local legacy = type(damage) ~= "number"
  if legacy then
    local maximum = type(t.initialLife) == "number" and t.initialLife or t.maxHp
    if type(maximum) ~= "number" then
      local fought = engaged or type(t.rounds) == "number" and t.rounds > 0 or t.firstSpent or t.openingDone
      maximum = spawn and fought and spawn.hp or t.hp
    end
    damage = maximum - t.hp
  end
  damage = math.max(0, damage)
  if spawn then
    t.atk, t.def = spawn.atk, spawn.def
    t.initialLife = spawn.hp
    t.hp = math.max(1, spawn.hp - damage)
    t.maxHp = not spawn.maxHp and t.maxHp and spawn.hp
  else
    t.initialLife = t.hp + damage
  end
  if legacy and 0 < damage and not t.maxHp then
    t.maxHp = t.initialLife
  end
  t.damageTaken = nil
end

function Codec.restore(data, doc, patch)
  local s = assert(World.fresh(data, doc.seed, doc.difficulty))
  s.accountRun = doc.runId
  s.floor, s.deepest = doc.floor or 0, doc.deepest or 0
  if type(doc.pos) == "number" then
    s.pos = doc.pos
  end
  local hero = patch.hero
  s.baseLife, s.baseAtk, s.baseDef = s.maxHp, s.atk, s.def
  if hero then
    local hpOffset = s.maxHp - (patch.events and patch.events.baseLife or s.maxHp)
    local atkOffset = s.atk - (patch.events and patch.events.baseAtk or s.atk)
    local defOffset = s.def - (patch.events and patch.events.baseDef or s.def)
    for k, v in pairs(hero) do
      s[k] = k == "keys" and Codec.copy(v) or v
    end
    s.maxHp = math.max(1, s.maxHp + hpOffset)
    s.hp = s.dead and 0 or math.max(1, s.hp + hpOffset)
    s.atk = math.max(0, s.atk + atkOffset)
    s.def = math.max(0, s.def + defOffset)
    s.openingPage = nil
  end
  for k, v in pairs(patch.inventory or {}) do
    s[k] = v
  end
  for k, v in pairs(patch.events or {}) do
    if k ~= "baseLife" and k ~= "baseAtk" and k ~= "baseDef" then
      s[k] = v
    end
  end
  local receipts = patch.profile and patch.profile.outsiderGifts
  if receipts or s.outsiderGifts then
    require("BSTower/RunItems").inheritSouls(s, data.config, receipts)
  end
  inheritUnlocks(s, patch.profile)
  if not hero and not patch.inventory and (s.equipped.head == nil or s.equipped.head == Data.null) and contains(s.gearBag, "nightSkyHelm") then
    s.equipped.head = "nightSkyHelm"
  end
  if hero then
    local vitality = require("BSTower/CombatVitality")(data.config, data.catalog.rules)
    s.hp = math.min(s.hp, vitality.limit(s))
  end
  s.activeBattle = patch.battle ~= Data.null and patch.battle or nil
  s.ending = patch.ending or Data.null
  s.rng, s.playTimeMs = patch.rng or s.seed, patch.elapsed or 0
  for i, f in ipairs(s.floors) do
    local saved = (patch.floors or {})[tostring(i - 1)]
    if saved then
      assert(saved.index == i - 1 and #saved.grid == 64)
      s.floors[i] = Codec.copy(saved)
    end
    for j, t in ipairs(s.floors[i].grid) do
      if t.kind == "enemy" then
        if saved then
          local baseline = f.grid[j]
          local spawn = baseline.kind == "enemy" and t.type == baseline.type and baseline
          local battle = s.activeBattle
          restoreEnemy(t, spawn, battle and battle.floor == i - 1 and battle.p == j - 1)
        else
          t.initialLife = t.hp
        end
      end
    end
  end
  local clues, seen = list(), {}
  for _, source in ipairs({
    s.clues or {},
    patch.profile and patch.profile.clues or {}
  }) do
    if source ~= Data.null then
      for _, id in ipairs(source) do
        if not seen[id] and data.config.clues[id] then
          clues[#clues + 1], seen[id] = id, true
        end
      end
    end
  end
  s.clues = clues
  for _, key in ipairs({
    "sanctumArrivals",
    "clearedDifficulties"
  }) do
    for _, tier in ipairs(patch.profile and patch.profile[key] or {}) do
      if tier == s.difficulty then
        s.sanctumSeenTier = tier
      end
    end
  end
  local migratedRooms = {}
  assert(World.restore(data, s, migratedRooms), "invalid save")
  for index in pairs(migratedRooms) do
    if index > s.deepest then
      migratedRooms[index] = nil
    end
  end
  return s, migratedRooms
end

return Codec
