local decodeOrdered = require("BSTower/OrderedJson")
local Locale = require("BSTower/Locale")
local Data = {}
Data.__index = Data
local shape = {
  null = {},
  array = {},
  object = {}
}
Data.null = shape.null
local objectOrder = setmetatable({}, {__mode = "k"})

function shape.onObjectKey(object, key)
  local order = objectOrder[object]
  if not order then
    order = {}
    objectOrder[object] = order
  end
  order[#order + 1] = key
end

local function arrayIndex(key)
  if type(key) ~= "string" then
    return
  end
  if key == "0" then
    return 0
  end
  if 10 < #key or not key:match("^[1-9]%d*$") then
    return
  end
  local n = tonumber(key)
  if n < 4294967295 then
    return n
  end
end

function Data.objectKeys(object)
  local ints, strings, extra, seen = {}, {}, {}, {}
  
  local function add(key)
    seen[key] = true
    if arrayIndex(key) then
      ints[#ints + 1] = key
    else
      strings[#strings + 1] = key
    end
  end
  
  for _, key in ipairs(objectOrder[object] or {}) do
    if object[key] ~= nil then
      add(key)
    end
  end
  for key in pairs(object) do
    if not seen[key] then
      extra[#extra + 1] = key
    end
  end
  table.sort(extra, function(a, b)
    return tostring(a) < tostring(b)
  end)
  for _, key in ipairs(extra) do
    add(key)
  end
  table.sort(ints, function(a, b)
    return tonumber(a) < tonumber(b)
  end)
  for _, key in ipairs(strings) do
    ints[#ints + 1] = key
  end
  return ints
end

function Data.decode(text, sliced)
  if sliced == true then
    return decodeOrdered(text, setmetatable({slice = 6144}, {__index = shape}))
  end
  return decodeOrdered(text, shape)
end

function Data.jsonType(value)
  if value == shape.null then
    return "null"
  end
  if getmetatable(value) == shape.array then
    return "array"
  end
  if getmetatable(value) == shape.object then
    return "object"
  end
  return type(value)
end

local languages = {
  cn = "zh-CN",
  tw = "zh-TW",
  jp = "ja-JP",
  kr = "ko-KR",
  ja = "ja-JP",
  en = "en-US",
  ko = "ko-KR"
}

function Data.resolveLanguage(code)
  if type(code) ~= "string" then
    return nil
  end
  local tag = code:lower():gsub("_", "-"):match("^%s*(.-)%s*$")
  local base = tag:match("^[^-]+")
  if base == "zh" then
    local traditional = false
    for part in tag:gmatch("[^-]+") do
      if part == "hans" then
        return "zh-CN"
      end
      if part == "hant" or part == "tw" or part == "hk" or part == "mo" then
        traditional = true
      end
    end
    return traditional and "zh-TW" or "zh-CN"
  end
  return languages[base]
end

function Data.language(code)
  return Data.resolveLanguage(code) or "zh-CN"
end

local function readJson(path, sliced)
  local bind = xlua.get_generic_method(CS.ResManager, "GetRes")
  local getTextAsset = bind(typeof(CS.UnityEngine.TextAsset))
  local asset = getTextAsset(ResManager, "BSTower/" .. path .. ".json", nil, false)
  assert(asset, "Missing BSTower TextAsset: " .. path)
  return Data.decode(asset.text, sliced)
end

local endContacts

function Data.endContacts()
  endContacts = endContacts or readJson("config/end-contacts")
  return endContacts
end

local combatAudio

function Data:combatAudio(sliced)
  combatAudio = combatAudio or readJson("config/combat-audio", sliced)
  return combatAudio
end

function Data.open(language, config)
  local self = setmetatable({
    config = config or readJson("config/tower-config"),
    content = readJson("config/content"),
    catalog = readJson("config/factory-catalog"),
    paths = readJson("config/resource-paths"),
    chinese = readJson("config/locales/zh-CN")
  }, Data)
  if previewSessionPath and #self.config.campaign == 27 and self.catalog.rules.lastDepth ~= 26 then
    self.catalog = readJson("config/factory-catalog-27")
  end
  assert(#self.config.campaign == self.catalog.rules.lastDepth + 1, "Incompatible BSTower floor catalog")
  if config and config.monsters.miranda and config.monsters.miranda.assist == nil then
    config.monsters.miranda.assist = readJson("config/tower-config").monsters.miranda.assist
  end
  if config and (config.gearAttributeVersion or 0) < 10 then
    for _, g in ipairs((config.loot or {}).gear or {}) do
      local perk = g.combatPerk
      if perk and perk.kind == "nightSky" and perk.regenFlat == nil then
        local gear = self.catalog.rules.combatBudget.gear
        perk.regenFlat = gear.nightSkyHelm.combatPerk.regenFlat
        perk.regen, perk.cap = nil, nil
      end
    end
  end
  local tuning = self.config.portSettings or {}
  for _, key in ipairs({
    "royalBanner",
    "requiem",
    "spellHealing",
    "chaosBlast",
    "slashGear",
    "glacierLances",
    "darkArtShare"
  }) do
    local update = tuning[key]
    if type(update) == "table" then
      for field, value in pairs(update) do
        self.catalog.rules[key][field] = value
      end
    elseif update ~= nil then
      self.catalog.rules[key] = update
    end
  end
  self.binding = Locale.open(self)
  self:setLanguage(language or (self.config.localization or {}).locale)
  return self
end

function Data:prepareLanguages(codes)
  local packs = {}
  return {
    packs = packs,
    job = coroutine.create(function()
      for _, code in ipairs(codes) do
        if code ~= "zh-CN" and code ~= self.languageId then
          packs[code] = readJson("config/locales/" .. code, true)
          coroutine.yield()
        end
      end
    end)
  }
end

function Data:setLanguage(code, prepared)
  local nextLanguage = Data.language(code)
  if self.languageId == nextLanguage then
    return
  end
  local pack = nextLanguage == "zh-CN" and self.chinese or prepared and prepared.packs[nextLanguage] or readJson("config/locales/" .. nextLanguage)
  self.pack, self.languageId = pack, nextLanguage
  Locale.apply(self.binding, self, nextLanguage, pack)
end

function Data:text(id, fallback)
  return Locale.text(self.binding, id, fallback, self.chinese)
end

return Data
