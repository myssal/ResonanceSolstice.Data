local Opening = {}
Opening.__index = Opening

local function units(s)
  local count = 0
  for _, cp in utf8.codes(s) do
    count = count + (65535 < cp and 2 or 1)
  end
  return count
end

local function prefix(s, n)
  local used = 0
  for i, cp in utf8.codes(s) do
    used = used + (65535 < cp and 2 or 1)
    if n < used then
      return s:sub(1, i - 1)
    end
  end
  return s
end

function Opening.new(cfg, floor, lines, page, text)
  local line = lines[page + 1]
  local position = "absent"
  for i = 1, page + 1 do
    local cue = lines[i].cue
    if cue == "appear" then
      position = "key"
    elseif cue == "intercept" then
      position = "landing"
    end
  end
  local words = {}
  for _, field in ipairs({"flashWord", "changeWord"}) do
    local word = line[field]
    local at = word and text:find(word, 1, true)
    if at then
      words[#words + 1] = {
        at = at,
        word = word,
        swap = field == "changeWord"
      }
    end
  end
  table.sort(words, function(a, b)
    return a.at < b.at
  end)
  local lead = line.cue == "appear" and cfg.enterMs or line.cue == "intercept" and cfg.crossMs + cfg.blinkMs or 0
  return setmetatable({
    cfg = cfg,
    line = line,
    text = text,
    page = page,
    last = page + 1 == #lines,
    position = position,
    age = 0,
    lead = lead,
    words = words,
    landing = floor.route[2],
    key = floor.route[3]
  }, Opening)
end

function Opening:reading()
  if self.leaving or self.age < self.lead then
    return "", false
  end
  local cursor, elapsed = 1, self.age - self.lead
  local parts = {}
  for _, cue in ipairs(self.words) do
    local before = self.text:sub(cursor, cue.at - 1)
    local duration = self.fast and 0 or units(before .. cue.word) * self.cfg.letterMs
    if elapsed < duration then
      break
    end
    elapsed = elapsed - duration
    local hold = cue.swap and self.cfg.swapMs or self.cfg.flashMs
    local word = cue.swap and elapsed >= self.cfg.replaceAtMs and self.line.replacement or cue.word
    local flash = elapsed < hold and (cue.swap and 440 <= elapsed and elapsed < 740 or not cue.swap and elapsed < 280)
    parts[#parts + 1] = before
    parts[#parts + 1] = flash and "<color=#fff9c9>" .. word .. "</color>" or word
    cursor = cue.at + #cue.word
    if elapsed < hold then
      return table.concat(parts), false
    end
    elapsed = elapsed - hold
  end
  local tail = self.text:sub(cursor)
  local count = self.fast and math.huge or math.floor(elapsed / self.cfg.letterMs)
  parts[#parts + 1] = prefix(tail, count)
  return table.concat(parts), count >= units(tail)
end

function Opening:advance()
  if self.leaving or self.age < self.lead then
    return
  end
  local _, complete = self:reading()
  if not complete then
    if #self.words == 0 then
      self.fast = true
    end
    return
  end
  if self.last then
    self.leaving = true
    self.age = 0
    return "leave"
  end
  return "next"
end

function Opening:update(ms, play)
  self.age = self.age + ms
  if self.leaving then
    local wait = self.position ~= "absent" and self.cfg.leaveMs or 0
    if self.age >= wait + (self.position == "landing" and self.cfg.stepMs or 0) and not self.submitted then
      self.submitted = true
      return true
    end
  elseif self.line.cue == "intercept" and not self.blinked and self.age >= self.cfg.crossMs then
    self.blinked = true
    play(self.cfg.blinkSound, self.cfg.blinkGain)
  end
end

function Opening:pose(drawMabel, foam, hero)
  local cfg, age = self.cfg, self.age
  local landing, key = self.landing, self.key
  local crossed = self.position == "landing"
  local seat = crossed and landing or key
  if self.leaving then
    local wait = self.position == "absent" and 0 or cfg.leaveMs
    if age < wait then
      foam("Out", seat, age / wait)
    elseif crossed then
      hero(key, landing, math.min(1, (age - wait) / cfg.stepMs), true)
      return
    end
  elseif age < self.lead then
    if self.line.cue == "appear" then
      foam("In", key, age / cfg.enterMs)
    elseif age < cfg.crossMs then
      drawMabel(key)
      hero(landing, key, cfg.approach * age / cfg.crossMs, true)
      return
    else
      local u = (age - cfg.crossMs) / cfg.blinkMs
      foam("Out", key, math.min(1, u * 1.55))
      if 0.2 < u then
        foam("In", landing, (u - 0.2) / 0.8)
      end
      if u < 0.72 then
        hero(landing, key, cfg.approach + (1 - cfg.approach) * u / 0.72, true)
        return
      end
    end
  elseif self.position ~= "absent" then
    drawMabel(seat)
  end
  hero(crossed and key or landing, crossed and landing or key, 0, false)
end

return Opening
