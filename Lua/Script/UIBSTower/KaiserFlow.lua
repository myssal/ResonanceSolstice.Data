local Flow = {}

function Flow.close(s)
  local v = s.kaiserFarewell
  if not v then
    return
  end
  if v.voice then
    s.sound:stopVoice(v.voice)
  end
  require("UIBSTower/KaiserFarewell").release(s.screen)
  s.kaiserFarewell = nil
end

local function playCue(s, v)
  local c = s.data.config.cinematics.kaiserFarewell
  v.voice = s.sound:play(c.sound, c.gain, 1, true)
  if not v.voice or v.age <= 0 then
    return
  end
  local clip = v.voice.source.clip
  if clip and clip.length and clip.length <= v.age / 1000 then
    s.sound:stopVoice(v.voice)
    v.voice = nil
  else
    v.voice.source.time = v.age / 1000
  end
end

function Flow.restore(s, receipt, previous)
  local state = s.world.state
  local saved = state.pendingKaiserFarewell
  if state.floor ~= 5 or state.dead or type(saved) ~= "table" or not saved.phase then
    return
  end
  if saved.phase == "book" then
    local id = saved.reward.learned[saved.book + 1]
    for _, row in ipairs(s.data.config.recipes) do
      if row.id == id then
        s.choiceDetail = s.screen:format("learned", {
          name = row.name
        }) .. "\n" .. (row.description or "")
        break
      end
    end
    s.choices = {
      {
        label = "continue",
        action = {kind = "storyNext"}
      }
    }
    return
  end
  if saved.phase == "reward" then
    s:showLootReceipt("kaiser", saved.reward.drops, "storyNext")
    return
  end
  if saved.phase ~= "scene" then
    return
  end
  local source = receipt and receipt.kaiserFarewell or saved
  if receipt and (receipt.runId ~= s.record.runId or receipt.revision ~= s.record.revision or source.p ~= saved.p) then
    source = saved
  end
  local v = {}
  for key, value in pairs(source) do
    v[key] = value
  end
  s.kaiserFarewell = v
  if receipt and previous and previous.floor == state.floor and previous.kills < state.kills then
    v.beforeLoot = previous
  end
  v.age = saved.age or 0
  v.baseVolume = s.music.volume
  if not s:isForeground() then
    v.waitingForFocus = true
    Flow.visibility(s, false)
  end
  s:stopInput()
end

function Flow.start(s)
  local v = s.kaiserFarewell
  if v and not v.waitingForFocus and not v.voice then
    playCue(s, v)
  end
end

function Flow.finish(s)
  local v = s.kaiserFarewell
  if not v or s.busy or s.status then
    return
  end
  if v.voice then
    s.sound:stopVoice(v.voice)
    v.voice = nil
  end
  s:checkpoint({kind = "storyNext"}, function()
    local drops, learned = v.reward.drops, v.reward.learned
    local cue
    if 0 < #drops then
      if 0 < #v.reward.equipment then
        cue = "gear"
      else
        for _, d in ipairs(drops) do
          if d.kind == "key" then
            cue = "key"
            break
          end
        end
        if not cue and #learned == 0 then
          cue = "book"
        end
      end
    elseif 0 < v.gold then
      cue = "currency"
    end
    Flow.close(s)
    if v.beforeLoot then
      require("UIBSTower/EarlyInteractions").rewardGains(s, v.beforeLoot, v.p, "battle")
    end
    if cue then
      s.sound:pickup({kind = cue}, 1, s.data.config.interface.interaction.pickupVolume)
    end
    s:load({})
  end)
end

function Flow.visibility(s, visible)
  local v = s.kaiserFarewell
  local pause = not visible
  if not v or v.suspended == true == pause then
    return
  end
  v.suspended = pause
  if visible and v.waitingForFocus then
    v.waitingForFocus = nil
    playCue(s, v)
  else
    s.sound:pauseVoice(v.voice, pause)
  end
  s:syncMusic()
end

return Flow
