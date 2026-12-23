local J = require("BSTower/CombatValues")
local Early = require("UIBSTower/EarlyInteractions")
local Controls = {}

local function bookName(ui, id)
  for _, book in ipairs(ui.data.config.recipes) do
    if book.id == id then
      return book.name
    end
  end
  return ui:name(id)
end

local function castName(ui, a)
  if a.mode == "tonic" or a.mode == "largeTonic" or a.mode == "starOrbBox" then
    for _, item in ipairs(ui.data.config.loot.supplies) do
      if item.id == a.mode then
        return item.name
      end
    end
  end
  if J.test(a.recipe) then
    return bookName(ui, a.recipe)
  end
  if a.mode == "slash" then
    return ui:text("physical")
  end
  if a.mode == "blade" then
    return ui:text("enchantedStrike")
  end
  if a.mode == "break" or a.mode == "gunBreak" then
    return ui.data.config.skills[a.mode].name
  end
  if a.mode ~= "magic" then
    return ui:text(a.mode)
  end
  local seq = a.seq or {}
  if J.test(a.orbCut) and seq[1] then
    local names = {}
    for id, element in pairs(ui.data.catalog.rules.starterBooks) do
      if element == seq[1] then
        names[1] = bookName(ui, id)
        break
      end
    end
    for i = J.test(a.recipeOpener) and 1 or 2, #seq do
      names[#names + 1] = ui:format("orbFollowup", {
        element = ui:name(seq[i])
      })
    end
    return table.concat(names, " \226\134\146 ")
  end
  local rank = ui.data.config.names.ranks[seq[1]]
  for _, element in ipairs(seq) do
    if element ~= seq[1] then
      rank = nil
      break
    end
  end
  return rank and rank[#seq] or ui:text("castNormal")
end

function Controls.bindCastName(ui, effect)
  local a = effect.score
  if a.mode ~= "magic" or #(a.hits or {}) == 0 and a.recipe ~= "banner" then
    return
  end
  local start, stop = a.playerStart or 0, a.replyStart or a.duration
  if not stop or start >= stop then
    return
  end
  local name = castName(ui, a)
  if not name or name == "" then
    return
  end
  local l = ui.layout
  local size = math.floor(math.max(20 / l.scale, math.min(36 / l.scale, 32)) + 0.5)
  local inset = size * 0.72
  local width = math.min(l.size * 0.92, math.ceil(ui:textWidth(name, size)) + 2 * inset + 2)
  local x, y = l.x + (l.size - width) / 2, l.y + l.size * 0.03
  local edge = 2 / l.scale
  ui:label("CastTitle", name, x + inset, y, width - 2 * inset, 64, size, true, CS.UnityEngine.Color(1, 0.8745098039215686, 0.6352941176470588, 1))
  local text = ui.nodes.CastTitle.graphic
  local height = math.max(size * 1.14, text.preferredHeight or 0) + size * 0.32 + edge * 2
  local line = CS.UnityEngine.Color(0.6627450980392157, 0.5372549019607843, 0.3764705882352941, 1)
  ui:box("CastBackground", x, y, width, height, CS.UnityEngine.Color(0.11372549019607843, 0.07058823529411765, 0.1607843137254902, 0.9294117647058824))
  ui:box("CastUpper", x, y, width, edge, line)
  ui:box("CastLower", x, y + height - edge, width, edge, line)
  ui:node("CastTitle", "Text", x + inset, y, width - 2 * inset, height)
  local timing = {start = start, stop = stop}
  for _, id in ipairs({
    "CastBackground",
    "CastUpper",
    "CastLower",
    "CastTitle"
  }) do
    effect.nodes[id] = timing
    ui.nodes[id].go:SetActive(false)
  end
end

function Controls.damageTotal(a)
  local total = a.total
  for _, hit in ipairs(a.hits or {}) do
    for _, other in ipairs(hit.soulOthers or {}) do
      total = total + other.damage
    end
  end
  if J.present(a.coronaResult) then
    for _, arc in ipairs(a.coronaResult.arcs) do
      total = total + arc.damage
    end
  end
  return total
end

function Controls.castErrorText(ui, a, fallback)
  if a.error == "slashSealed" then
    return ui:format(a.error, {
      n = a.cooldown
    })
  end
  if J.present(a.immuneElement) then
    return ui:format("castElementImmune", {
      element = ui.data.config.names.elements[a.immuneElement]
    })
  end
  if fallback then
    return ui:text(fallback)
  end
  return ui:format(a.error, {
    n = a.cooldown
  })
end

local function attackLines(ui, session, mode, a)
  if session.playback then
    return castName(ui, session.playback.score), ui:text("casting")
  end
  if a.error == "requiemCooldown" or a.error == "bannerCooldown" then
    return bookName(ui, a.error == "requiemCooldown" and "requiem" or "banner"), ui:format(a.error, {
      n = a.cooldown
    })
  end
  if a.recipe == "requiem" then
    return bookName(ui, "requiem"), ui:format(a.lethal and "deathRisk" or "requiemActive", {
      n = ui.data.catalog.rules.requiem.turns
    })
  end
  if a.error then
    return mode == "slash" and ui:text("physical") or ui.data.config.skills.magic.name, Controls.castErrorText(ui, a, "castInvalid")
  end
  if a.recipe == "banner" then
    return ui:text("bannerRaise"), ui:format(a.lethal and "deathRisk" or "bannerActive", {
      n = a.bannerTurns
    })
  end
  if J.test(a.interrupt) then
    return ui.data.config.skills[a.mode].name, ui:text(a.stance == "guard" and "breakReadyGuard" or "breakReadyCharge")
  end
  local total = Controls.damageTotal(a)
  local key = a.lethal and "castLethal" or mode == "slash" and "castSlash" or mode == "blade" and "castBlade" or "cast"
  local copy = ui:format(key, {n = total})
  local legacy = not copy:find("\n", 1, true)
  local separator = legacy and " \194\183 " or "\n"
  local split = copy:find(separator, 1, true)
  local first, second = copy
  if split then
    first = copy:sub(1, split - 1)
    second = copy:sub(split + #separator):gsub("\n", " \194\183 ")
  end
  if legacy and a.lethal and second and second ~= "" then
    first, second = second, first
  end
  if J.test(a.reprisalPierce) and not a.lethal then
    first = ui:format("oniAttack", {action = first})
  end
  if not second or second == "" then
    second = ui:format(a.lethal and "deathRisk" or "totalDamage", {total = total})
  end
  return first, second
end

local function breakStatus(ui, session, e, a)
  if a.error == "owlActs" then
    return ui:text("breakEnemyActing")
  end
  if session.playback then
    return ui:text("casting")
  end
  if not a.error then
    return ui:text(a.stance == "guard" and "breakReadyGuard" or "breakReadyCharge")
  end
  if a.error == "breakExposed" then
    return ui:text("breakFollowUp")
  end
  if a.error == "breakImmune" then
    return ui:text("breakBlocked")
  end
  if 0 < (e.breakWait or 0) then
    return ui:format("breakCooldownCount", {
      n = e.breakWait
    })
  end
  return ui:text(a.error == "breakNoStance" and "breakWaitStance" or a.error)
end

local function pendingStats(ui, s, e, host, rules)
  local rows = {}
  
  local function add(id, args)
    rows[#rows + 1] = ui:format(id, args or {})
  end
  
  for _, key in ipairs({
    "nextAttackBonus",
    "nextDamageReduction"
  }) do
    if J.test(s[key]) then
      add(key, {
        value = s[key]
      })
    end
  end
  if J.test(s.darkEcho) then
    add("darkEchoActive", {
      name = bookName(ui, "bloodBloom"),
      n = s.darkEcho.turns,
      damage = s.darkEcho.damage
    })
  end
  if J.test(s.wheelEcho) then
    add("wheelEchoActive", {
      n = s.wheelEcho.turns,
      damage = s.wheelEcho.damage
    })
  end
  for _, elem in ipairs({
    "ice",
    "fire",
    "lightning",
    "light",
    "dark"
  }) do
    local id = host.links and host.links[elem]
    if id then
      for _, book in ipairs(ui.data.config.recipes) do
        if book.id == id and book.relay then
          if book.nextActionOnly and book.relay.effect == "power" then
            add("reviewNextOrb", {
              element = ui.data.config.names.elements[elem],
              value = book.relay.value
            })
          else
            add(({
              fire = "reviewFire",
              lightning = "reviewBolt",
              light = "reviewLight"
            })[elem] or "reviewNext", {
              value = book.relay.value
            })
          end
        end
      end
    end
  end
  if host.nextSpell then
    add("reviewNext", {
      value = host.nextSpell
    })
  end
  if host.jackEvade then
    add("spell_evadeBonus", {
      value = host.jackEvade
    })
  end
  if host.nextStats then
    add("reviewNextStats", {
      value = host.nextStats
    })
  end
  if host.guardOrb then
    for _, book in ipairs(ui.data.config.recipes) do
      if book.id == "iceRampart" then
        add(book.nextActionOnly and "reviewNextIce" or "reviewIce", {
          value = book.guardBonus or 0
        })
      end
    end
  end
  if host.doubleUses then
    add("reviewJack", {
      n = host.doubleUses
    })
  end
  if host.hongDingReady then
    add("reviewThunder", {
      name = bookName(ui, "hongDing")
    })
  end
  for _, spec in ipairs({
    {
      e,
      "ground",
      e.groundBook
    },
    {e, "iceLance"},
    {e, "rime"},
    {e, "thornCage"},
    {
      e,
      "vulnerable",
      "darkStar"
    },
    {
      host,
      "spear",
      "runningThunder"
    },
    {
      host,
      "double",
      "liviaWaltz"
    },
    {
      host,
      "immune",
      "awakening"
    },
    {host, "soulShield"},
    {host, "iceRain"},
    {
      host,
      "flashCorona"
    },
    {host, "cinder"},
    {
      host,
      "infernoCrown"
    },
    {host, "bloodBloom"},
    {host, "firebreak"}
  }) do
    local n = spec[1][spec[2] .. "Turns"] or 0
    if 0 < n then
      add("spellActiveTurns", {
        name = bookName(ui, spec[3] or spec[2]),
        n = n
      })
    end
  end
  for _, n in ipairs(host.wallLayers or {}) do
    for _, book in ipairs(ui.data.config.recipes) do
      if book.id == "fleshWall" then
        add("wallActive", {
          value = book.wallBlockChance,
          n = n
        })
        break
      end
    end
  end
  if J.test(host.bloodBlade) and host.bloodBlade == s.equipped.weapon then
    add("bloodBladeReady")
  end
  if J.test(host.oniReady) and s.equipped.head == "oniHelm" then
    add("oniReady")
  end
  for _, pair in ipairs({
    {
      "requiemTurns",
      "requiemActive"
    },
    {
      "requiemCooldown",
      "requiemCooldown"
    },
    {
      "bannerTurns",
      "bannerActive"
    },
    {
      "bannerCooldown",
      "bannerCooldown"
    }
  }) do
    local n = host[pair[1]] or 0
    if 0 < n then
      add(pair[2], {n = n})
    end
  end
  if J.test(e.ravenSunder) then
    add("spellRavenSunder", {
      value = rules.ravenSunder
    })
  end
  if J.test(e.fragile) then
    add("spellFragile", {
      value = e.fragile
    })
  end
  for _, spec in ipairs({
    {
      e,
      "burn",
      "emberBolt"
    },
    {
      e,
      "shred",
      "cure"
    },
    {
      e,
      "paralyze",
      "nova"
    },
    {
      host,
      "evade",
      "swiftDance"
    },
    {
      host,
      "regen",
      "butterflyDance"
    },
    {
      host,
      "orb",
      "natureEcho"
    }
  }) do
    local turns = spec[1][spec[2] .. "Turns"] or 0
    if 0 < turns then
      add("spellActiveTurns", {
        name = bookName(ui, spec[3]),
        n = turns
      })
    end
  end
  if 0 < (host.wallTurns or 0) then
    for _, book in ipairs(ui.data.config.recipes) do
      if book.id == "fleshWall" then
        add("wallActive", {
          value = book.wallBlockChance,
          n = host.wallTurns
        })
        break
      end
    end
  end
  if J.present(host.soulShieldGuard) then
    add("soulShieldRemaining", {
      value = J.str(tonumber(string.format("%.8f", 100 * (1 - host.soulShieldGuard))))
    })
  end
  if J.test(e.playerBleed) then
    add("playerBleedStatus", e.playerBleed)
  end
  if J.test(e.dreamWeakened) then
    add("nightmareStatus", ui.data.config.actionFactors.sleepGod)
  end
  if 0 < (e.slowTurns or 0) then
    add("verdictSlow", {
      turns = e.slowTurns
    })
  end
  if J.test(host.allyVerdictReady) then
    add("allyVerdictActive", {
      value = ui.data.config.monsters.miranda.assist.slashBonus
    })
  end
  return rows
end

local stanceKeys = {
  attack = "stanceAttack",
  charge = "stanceCharge",
  guard = "stanceGuard",
  waiting = "stanceWaiting",
  verdict = "stanceVerdict",
  ritual = "stanceRitual",
  finale = "stanceFinale",
  lockedCharge = "stanceLocked",
  breaker = "stanceBreaker"
}

function Controls.replyName(ui, score, reply, enemyType, move)
  if reply and reply.art then
    if J.present(move) and move.attackArt == reply.art and J.present(move.name) and move.name ~= "" then
      return move.name
    end
    local monster = ui.data.config.monsters[enemyType]
    for _, move in ipairs(monster and monster.bossMoves or {}) do
      if move.attackArt == reply.art and J.present(move.name) then
        return move.name
      end
    end
    return ui.data:text("ui.move_" .. reply.art, J.present(score.moveName) and score.moveName or "")
  end
  return score.moveName
end

function Controls.details(ui, session)
  local e = session:battleTarget()
  if not e or e.kind ~= "enemy" then
    return
  end
  local _, _, rules = require("UIBSTower/Inventory").rules(session)
  local s, combat, cfg = session.world.state, session.combat, ui.data.config
  local fx = session.playback and session.playback.score
  local target = fx and fx.targetStats or e
  local element = e.weakness or combat.weakness[e.type]
  local bonuses = {}
  for i, rate in ipairs(cfg.skills.magic.weaknessBonuses) do
    bonuses[i] = rate .. "%"
  end
  local weakness = ui:format("weakness", {
    element = "\239\191\188" .. ui:name(element),
    bonuses = table.concat(bonuses, "\239\188\143")
  })
  local atk = J.str(combat.panelAttack(target))
  local def = J.str(tonumber(string.format("%.2f", combat.activeDefense(nil, target))))
  local stats = ui:format("battleAttributes", {atk = atk, def = def}) .. "\n" .. weakness
  local host = J.test(s.rush) and session.world:tile(session.battle.p) or e
  local move = combat.bossMove(e)
  if not session.playback then
    ui.pendingEffects = pendingStats(ui, s, e, host, rules)
    if J.present(move) and 0 < (move.slashSealTurns or 0) then
      if move.attackArt ~= "nightmare" then
        table.insert(ui.pendingEffects, 1, ui:format("slashSealWarning", {
          n = move.slashSealTurns
        }))
      elseif 0 < (move.slashSealChance or 0) then
        table.insert(ui.pendingEffects, 1, ui:format("nightmareSealWarning", {
          n = move.slashSealTurns,
          rate = move.slashSealChance
        }))
      end
    end
    if 0 < (e.slashSealTurns or 0) then
      table.insert(ui.pendingEffects, 1, ui:format("slashSealed", {
        n = e.slashSealTurns
      }))
    end
  end
  local stance = fx and fx.stance or combat.intent(e)
  local cooling = not fx and 0 < (e.breakWait or 0)
  local key = cooling and stance == "guard" and "guardOnCooldown" or cooling and stance == "charge" and "chargeOnCooldown" or stanceKeys[stance]
  local label = key and ui:text(key) or ui:format("exposedDamage", {
    exposure = cfg.skills["break"].exposure
  })
  local reply = fx and fx.replies and fx.replies[#fx.replies]
  local named = fx and J.present(fx.moveName) and fx.moveName ~= ""
  local moveName = e.type ~= "ashMabel" and (named and Controls.replyName(ui, fx, reply, e.type, move) or J.present(move) and move.name) or ""
  if not J.present(moveName) then
    moveName = ""
  end
  local attack = 0 < #session.orbs.chosen and "enchanted" or "slash"
  local forecast = fx or session:preview(attack)
  local strikes = fx and fx.counterCount or J.present(move) and move.strikes or rules.enemyAttackStrikes(forecast.attackArt)
  if 1 < strikes then
    moveName = moveName .. ui:format("multiHitCount", {count = strikes})
  end
  local vulnerability = combat.damageTaken(e)
  if not fx and vulnerability ~= 100 then
    moveName = (moveName ~= "" and moveName .. " \194\183 " or "") .. ui:format("bossDamageTaken", {percent = vulnerability})
  end
  if moveName ~= "" and moveName ~= label then
    label = moveName .. " \194\183 " .. label
  end
  local marker = stats:find("\239\191\188", 1, true)
  return {
    stats = stats,
    stance = label,
    intent = stance,
    cooling = cooling,
    attack = attack,
    forecast = forecast,
    strikes = strikes,
    element = element,
    beforeIcon = marker and stats:sub(1, marker - 1)
  }
end

function Controls.geometry(ui)
  local l, cfg = ui.layout, ui.data.config.interface.battleOrbs
  local touch = CS.UnityEngine.Application and CS.UnityEngine.Application.isMobilePlatform
  local h = cfg.castButtonHeight
  if touch and ui.width <= 1200 then
    h = math.max(h, 44 / l.scale)
  end
  local bottom = l.height - 36
  return l.right, 36 + math.max(90, 44 / l.scale), l.side, bottom, bottom - 35 - 3 * h - 16, h
end

local function color(hex)
  local n = tonumber(hex:sub(2), 16)
  return CS.UnityEngine.Color((n >> 16 & 255) / 255, (n >> 8 & 255) / 255, (n & 255) / 255, 1)
end

local U = CS.UnityEngine
local stops = {
  {
    0,
    255,
    183,
    173,
    36
  },
  {
    0.13,
    0,
    0,
    0,
    0
  },
  {
    0.42,
    48,
    4,
    21,
    153
  },
  {
    0.62,
    48,
    4,
    21,
    153
  },
  {
    0.9,
    0,
    0,
    0,
    0
  },
  {
    1,
    50,
    7,
    20,
    102
  }
}

local function gradient(ui)
  if ui.battleButtonGradient then
    return ui.battleButtonGradient
  end
  local height, rows, segment = 256, {}, 1
  for y = 0, height - 1 do
    local t = (y + 0.5) / height
    while t > stops[segment + 1][1] do
      segment = segment + 1
    end
    local a, b = stops[segment], stops[segment + 1]
    local k = (t - a[1]) / (b[1] - a[1])
    local alpha = a[5] * (1 - k) + b[5] * k
    
    local function channel(i)
      return alpha == 0 and 0 or math.floor((a[i] * a[5] * (1 - k) + b[i] * b[5] * k) / alpha + 0.5)
    end
    
    rows[height - y] = string.char(channel(2), channel(3), channel(4), math.floor(alpha + 0.5))
  end
  local tex = U.Texture2D(1, height, U.TextureFormat.RGBA32, false)
  tex.wrapMode = U.TextureWrapMode.Clamp
  tex.filterMode = U.FilterMode.Bilinear
  tex:LoadRawTextureData(table.concat(rows))
  tex:Apply(false, true)
  ui.battleButtonGradient = tex
  return tex
end

function Controls.actionFace(ui, id, x, y, w, h, enabled, isBreak)
  local cfg = ui.data.config.interface.battleOrbs
  local hex = isBreak and cfg.breakFill or cfg.castFill
  local edge = enabled and (isBreak and "#edbc70" or "#87384e") or "#67515d"
  local rim = enabled and (isBreak and "#9b6949" or "#cd8395") or "#3e303b"
  ui:box(id .. "Frame", x, y, w, h, color(edge))
  ui:box(id .. "Rim", x + 2, y + 2, w - 4, h - 4, color(rim))
  local inset = enabled and (isBreak and 4 or 6) or 3
  if enabled and not isBreak then
    ui:box(id .. "Inset", x + 3, y + 3, w - 6, h - 6, color("#421125"))
  end
  local fx, fy, fw, fh = x + inset, y + inset, w - 2 * inset, h - 2 * inset
  ui:box(id .. "Fill", fx, fy, fw, fh, color(hex))
  if enabled then
    local tex = gradient(ui)
    ui:image(id .. "Shade", tex, fx, fy, fw, fh, 0, (inset - 2) * tex.height / (h - 4), 1, fh * tex.height / (h - 4))
  else
    ui:box(id .. "Dim", fx, fy, fw, fh, U.Color(0.14901960784313725, 0.08235294117647059, 0.10980392156862745, 0.72))
  end
  local entry = ui.bank:lookup("ui", "__UI_TRIM__")
  local texture = entry and ui:sourceTexture(entry.pages[1][5])
  if texture then
    texture.wrapModeU = U.TextureWrapMode.Repeat
    local span = (w - 8) * texture.width / 16
    ui:image(id .. "TrimTop", texture, x + 4, y + 2, w - 8, 6, 0, 0, span, texture.height)
    ui:image(id .. "TrimBottom", texture, x + 4, y + h - 8, w - 8, 6, 0, texture.height, span, -texture.height)
    local tint = U.Color(1, 1, 1, enabled and 1 or 0.23)
    ui.nodes[id .. "TrimTop"].graphic.color = tint
    ui.nodes[id .. "TrimBottom"].graphic.color = tint
  end
  return color(enabled and cfg.actionInk or cfg.inactiveActionInk)
end

local function actionLine(ui, id, value, x, y, w, h, size, ink, style)
  ui:label(id, value, x, y, w, h, size, true, ink, style)
  local g = ui.nodes[id].graphic
  g.horizontalOverflow = U.HorizontalWrapMode.Overflow
  local full = g.text
  
  local function fits()
    local width = g.preferredWidth
    if not width or width <= 0 then
      width = 0
      for _, cp in utf8.codes(g.text) do
        width = width + (cp == 32 and 0.25 or cp < 128 and 0.63 or 1) * size
      end
    end
    return width <= w
  end
  
  if fits() then
    return
  end
  if (style == "button" or style == "guide") and w < (g.preferredWidth or 0) then
    local px = math.max(13, math.ceil(size * w / g.preferredWidth))
    g.fontSize = px
    while 13 < px and not fits() do
      px = px - 1
      g.fontSize = px
    end
    if fits() then
      return
    end
  end
  local lo, hi = 0, utf8.len(full) - 1
  
  local function clipped(n)
    return full:sub(1, utf8.offset(full, n + 1) - 1) .. "\226\128\166"
  end
  
  while lo < hi do
    local n = (lo + hi + 1) // 2
    g.text = clipped(n)
    if fits() then
      lo = n
    else
      hi = n - 1
    end
  end
  g.text = clipped(lo)
end

local function button(ui, id, label, status, enabled, x, y, w, h)
  local cfg = ui.data.config.interface.battleOrbs
  local ink = Controls.actionFace(ui, id, x, y, w, h, enabled, id == "turn.break")
  if enabled then
    ui:pointerFocus(id, x, y, w, h)
  end
  local font = math.min(math.max(cfg.actionFontSize, 16 / ui.layout.scale), (h - 10) / 1.85)
  local large = math.min(font, (w - 16) * 0.24)
  local small = status and math.min(font * 0.6, (w - 16) * 0.12) or 0
  local top = y + (h - large * 1.08 - (status and 2 + small * 1.1 or 0)) / 2
  actionLine(ui, id .. "Label", label, x + 8, top, w - 16, large * 1.08, math.floor(large + 0.5), ink, "button")
  if status then
    actionLine(ui, id .. "Status", status, x + 8, top + large * 1.08 + 2, w - 16, small * 1.1, math.floor(small + 0.5), ink, "buttonSmall")
  end
  if enabled then
    ui.hits[#ui.hits + 1] = {
      id = id,
      x = x,
      y = y,
      w = w,
      h = h
    }
  end
end

function Controls.draw(ui, session, e, attack, forecast)
  local x, _, w, _, top, h = Controls.geometry(ui)
  local width = (w - 42) / 2
  if ui.guideAvoid then
    ui.guideAvoid[#ui.guideAvoid + 1] = {
      x = x + 17,
      y = top,
      w = w - 34,
      h = 3 * h + 16
    }
  end
  local counter
  for i, mode in ipairs({
    attack,
    "break",
    "defend",
    "evade"
  }) do
    local a = mode == attack and forecast or mode == "break" and session.playback and session.playback.score or session:preview(mode)
    local label, status
    if mode == attack then
      label, status = attackLines(ui, session, mode, a)
    elseif mode == "break" then
      counter = a
      local gun = J.test(session.combat.breakGun(session.world.state))
      label = ui.data.config.skills[gun and "gunBreak" or "break"].name
      status = breakStatus(ui, session, e, a)
    else
      label = ui:text(mode)
      status = a.error and ui:text(a.error) or ui:format(mode == "defend" and a.playerBroken and "defendBreak" or mode .. "Label", {
        rate = a.actionRate
      })
      if a.playerBroken and a.attackArt == "jackGunBreak" then
        status = a.moveName .. " \194\183 " .. status
      end
    end
    local enabled = not session.playback and not a.error and not Early.needsOrb(session, e, mode)
    button(ui, "turn." .. mode, label, status, enabled, x + 17 + (i - 1) % 2 * (width + 8), top + (2 < i and 2 or 0) * (h + 8), width, h)
  end
  button(ui, "book.open", ui:text("magic"), nil, not session.playback, x + 17, top + h + 8, width, h)
  button(ui, "inv.battle", ui:text("itemCommand"), nil, not session.playback, x + 25 + width, top + h + 8, width, h)
  local fx = session.playback
  local spell = fx and fx.score or forecast
  local name = not session.menu and not session.confirm and not session.choices and not spell.error and spell.mode == "magic" and (fx or 0 < #session.orbs.chosen) and castName(ui, spell)
  if ui.guideBag then
    ui.guideBag.spell, ui.guideBag.castCenter = name, x + 17 + width / 2
    local excess = not (not name or fx or Early.needsOrb(session, e, attack)) and forecast.total - e.hp or 0
    ui.guideBag.overflow = 0 < excess and ui:format("castOverflow", {n = excess}) or nil
  end
  return counter
end

function Controls.spellHint(ui, session)
  local bag = ui.guideBag
  if bag and bag.spell then
    require("UIBSTower/Guide").spell(ui, bag.spell, bag.castCenter, session.playback, actionLine)
  end
end

return Controls
