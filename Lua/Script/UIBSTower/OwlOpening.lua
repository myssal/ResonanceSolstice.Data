local Owl = {}

function Owl.pending(s)
  if not s.battle or s.battle.openingDialogue or s.opening or s.choices or s.status or s.menu then
    return false
  end
  local e = s.world:tile(s.battle.p)
  return e and (e.prisonLord or e.type == "owl" and e.ashTrial) and not e.firstSpent and (e.first or 0) > (e.openingDone or 0)
end

function Owl.title(s, row)
  local e = s.world:tile(s.battle.p)
  local n = row and row.number or (e.openingDone or 0) + 1
  local names = s.data.config.monsters.owl.bossMoves
  local index = (n - 1) % #names + 1
  local arts = {
    "owlWhip",
    "owlKnife",
    "owlFlame",
    "owlTongue"
  }
  local name = s.data:text("ui.move_" .. (row and row.art or arts[index]), names[index].name)
  return s.screen:text((row and row.actTwo or e.owlRenewed) and "actTwo" or "actOne") .. " \194\183 " .. n .. " / " .. (row and row.total or e.first) .. " \194\183 " .. name
end

function Owl.paint(play, ui, owl, t, out, back)
  local s = play.session.world.state
  local p = play.receipt.p
  
  local function effect(id, art, phase, dir, anchor)
    local key = "prison-" .. art .. "-" .. dir
    local length = ui.combatBank[key]
    if length and 0 <= phase and phase < 1 then
      play:frame(ui, id, key, length * phase, anchor)
    end
  end
  
  local beat = owl.beatMs
  if t < beat then
    effect("OwlMove", owl.art, t / beat, back, s.pos)
    if type(owl.strike) == "table" and owl.strike.damage then
      effect("OwlParry", "owlParry", (t / beat - 0.35) / 0.6, out, p)
      if owl.strike.critical then
        play:number(ui, "OwlCounterValue", ui:format("critNumber", {
          damage = owl.strike.damage
        }), p, (t / beat - 0.35) / 0.55, {
          1,
          0.68,
          0.224
        }, 0, true)
      end
    end
  elseif owl.renewed then
    effect("OwlRenew", "owlRenew", (t - beat) / owl.renewMs, out, p)
  end
  if t >= owl.contact then
    local elapsed = t - owl.contact
    if owl.blocked or 0 < owl.hit then
      local outcome = owl.blocked and "block" or owl.defeated and "fatal" or "hit"
      local key = "prison-" .. outcome .. "-" .. owl.art .. "-" .. back
      play:frame(ui, "OwlHeroImpact", key, elapsed, s.pos)
    end
    if owl.blocked then
      play:number(ui, "OwlBlocked", ui:text("blockedHit") .. " \226\136\146" .. owl.hit, s.pos, elapsed / 320, {
        0.659,
        0.91,
        1
      }, 1)
    end
    return owl.hpAfter, owl.enemyHpAfter
  end
  return play.hp, play.enemyHp
end

return Owl
