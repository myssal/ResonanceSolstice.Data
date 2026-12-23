local rulesFor = require("BSTower/CombatRules")
local vitalityFor = require("BSTower/CombatVitality")
local treasureFor = require("BSTower/CombatTreasure")
local magicFor = require("BSTower/CombatMagic")
local Combat = {}

function Combat.new(data, rollShot, rollEvade)
  local rules = rulesFor(data)
  local vitality = vitalityFor(data.config, rules)
  local treasure = treasureFor(data.config, rules, vitality)
  return magicFor(data.config, rules, treasure, vitality, rollShot, rollEvade)
end

return Combat
