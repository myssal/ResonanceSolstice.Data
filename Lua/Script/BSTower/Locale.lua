local Locale = {}

local function tokens(value)
  local seen, found = {}, {}
  for k in value:gmatch("{[^{}]+}") do
    if not seen[k] then
      seen[k] = true
      found[#found + 1] = k
    end
  end
  table.sort(found)
  return table.concat(found, "|")
end

local function resolve(layers, id, original)
  for i = #layers, 1, -1 do
    local text = layers[i][id]
    if type(text) == "string" and text:match("%S") and (not original or tokens(text) == tokens(original)) then
      return text
    end
  end
  return original
end

local function bind(data, rows, node, prefix)
  if type(node) ~= "table" then
    return
  end
  local array = data.jsonType(node) == "array"
  for k, v in pairs(node) do
    local part = k
    if array then
      part = type(v) == "table" and (v.id or v.textId or k - 1) or k - 1
    end
    local id = prefix .. "." .. part
    if type(v) == "string" and data.chinese[id] then
      rows[id] = {
        owner = node,
        key = k,
        source = v
      }
    elseif type(v) == "table" and v ~= data.null then
      bind(data, rows, v, id)
    end
  end
end

function Locale.open(data)
  local rows = {}
  for _, group in ipairs({
    "names",
    "bloodInscriptions",
    "skills",
    "monsters",
    "recipes",
    "loot",
    "difficulties",
    "vitality",
    "objectText",
    "mabelLines",
    "interface",
    "dialogues",
    "mazeHallucinations",
    "cinematics",
    "npcDisplayNames",
    "npcMenuLabels",
    "dialoguePages"
  }) do
    bind(data, rows, data.config[group], "cfg." .. group)
  end
  for _, group in ipairs({
    "attackNames",
    "legacyAttackNames",
    "gearPerkText",
    "tacticNames",
    "bossStances",
    "sourceBossArt",
    "fields"
  }) do
    bind(data, rows, data.catalog.rules[group], "rules." .. group)
  end
  bind(data, rows, data.catalog.scene.clueAuthors, "author")
  bind(data, rows, data.content.ui, "ui")
  bind(data, rows, data.config.uiText, "ui")
  return {rows = rows}
end

local function englishDialogue(id, text, source)
  if not id:match("^cfg%.dialogues%..+%.text$") and not id:match("^cfg%.dialoguePages%..+%.text$") and not id:match("^cfg%.mabelLines%..+%.text$") and not id:match("^cfg%.loot%.[^.]+%.line$") and not id:match("^cfg%.loot%.[^.]+%.reveal$") then
    return text
  end
  text = text:gsub("\226\128\156", "\""):gsub("\226\128\157", "\""):gsub("\227\128\140", "\""):gsub("\227\128\141", "\""):gsub("\227\128\142", "\226\128\152"):gsub("\227\128\143", "\226\128\153")
  if source:match("^\226\128\156") and text:sub(1, 1) ~= "\"" then
    text = "\"" .. text
  end
  if source:match("\226\128\157$") and (source:match("^\226\128\156") or not source:find("\226\128\156", 1, true)) and text:sub(-1) ~= "\"" then
    text = text .. "\""
  end
  return text
end

function Locale.apply(binding, data, lang, pack)
  local drafts = (data.config.localization or {}).translations or {}
  local layers = {
    drafts["zh-CN"] or {}
  }
  if lang ~= "zh-CN" then
    layers[2], layers[3] = pack or {}, drafts[lang] or {}
  end
  binding.layers = layers
  for id, row in pairs(binding.rows) do
    local value = resolve(layers, id, row.source)
    row.owner[row.key] = lang == "en-US" and englishDialogue(id, value, row.source) or value
  end
  for id, pages in pairs(data.config.dialoguePages or {}) do
    local profile = data.config.loot[id == "reveal" and "doll" or id]
    local field = id == "reveal" and "reveal" or "line"
    if profile and type(profile[field]) == "string" and 0 < #pages then
      local aggregate = "cfg.loot." .. (id == "reveal" and "doll" or id) .. "." .. field
      local keys, changed, lines = {}, false, {}
      for i, page in ipairs(pages) do
        keys[i] = "cfg.dialoguePages." .. id .. "." .. page.textId .. ".text"
        local row = binding.rows[keys[i]]
        if row and row.source ~= page.text then
          changed = true
        end
        lines[i] = page.text
      end
      if changed then
        for i = #layers, 1, -1 do
          local hasPage = false
          for _, key in ipairs(keys) do
            if layers[i][key] then
              hasPage = true
              break
            end
          end
          if hasPage then
            profile[field] = table.concat(lines, "\n")
            break
          end
          if layers[i][aggregate] then
            break
          end
        end
      end
    end
  end
end

function Locale.text(binding, id, fallback, chinese)
  local row = binding.rows[id]
  if row then
    return row.owner[row.key]
  end
  return resolve(binding.layers, id, fallback or chinese[id])
end

return Locale
