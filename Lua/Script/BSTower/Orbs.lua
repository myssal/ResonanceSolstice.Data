local Orbs = {}
Orbs.__index = Orbs

local function copy(list)
  local result = {}
  for i, v in ipairs(list) do
    result[i] = v
  end
  return result
end

local function indexOf(list, value)
  for i, v in ipairs(list) do
    if v == value then
      return i
    end
  end
end

function Orbs.new(data)
  return setmetatable({
    data = data,
    maxCast = 5,
    maxSame = data.catalog.rules.maxSame,
    chosen = {}
  }, Orbs)
end

function Orbs:arrange(state)
  local groups = {}
  for rank, element in ipairs(self.data.catalog.rules.elements) do
    local slots = {}
    for i, orb in ipairs(state.orbs) do
      if orb == element then
        slots[#slots + 1] = i
      end
    end
    groups[rank] = {rank = rank, slots = slots}
  end
  table.sort(groups, function(a, b)
    if #a.slots == #b.slots then
      return a.rank < b.rank
    end
    return #a.slots > #b.slots
  end)
  local remap, sorted = {}, {}
  for _, group in ipairs(groups) do
    for _, i in ipairs(group.slots) do
      remap[i] = #sorted
      sorted[#sorted + 1] = state.orbs[i]
    end
  end
  state.orbs = sorted
  return remap
end

function Orbs:recipe(state, sequence)
  for _, book in ipairs(self.data.config.recipes) do
    if indexOf(state.learned, book.id) and #book.sequence == #sequence then
      local matches = true
      for i, element in ipairs(sequence) do
        if book.sequence[i] ~= element then
          matches = false
          break
        end
      end
      if matches then
        return book
      end
    end
  end
end

function Orbs:recipeOrbs(state, id)
  if not indexOf(state.learned, id) then
    return
  end
  for _, book in ipairs(self.data.config.recipes) do
    if book.id == id then
      if #book.sequence == 0 or #book.sequence > self.maxCast then
        return
      end
      local indices, used, counts = {}, {}, {}
      for _, element in ipairs(book.sequence) do
        counts[element] = (counts[element] or 0) + 1
        if not indexOf(self.data.catalog.rules.elements, element) or counts[element] > self.maxSame then
          return
        end
        local slot
        for i, value in ipairs(state.orbs) do
          if value == element and not used[i] then
            slot = i
            break
          end
        end
        if not slot then
          return
        end
        used[slot] = true
        indices[#indices + 1] = slot - 1
      end
      return indices
    end
  end
end

function Orbs:selectionLimit(state, order, slot)
  if #order >= self.maxCast then
    return "castLimit"
  end
  local count = 0
  for _, chosen in ipairs(order) do
    if state.orbs[chosen + 1] == state.orbs[slot + 1] then
      count = count + 1
    end
  end
  if count >= self.maxSame then
    return "sameColorLimit"
  end
end

function Orbs:tap(state, slot)
  if not state.orbs[slot + 1] then
    return
  end
  local selected = indexOf(self.chosen, slot)
  if selected then
    table.remove(self.chosen, selected)
  else
    local limit = self:selectionLimit(state, self.chosen, slot)
    if limit then
      return limit
    end
    self.chosen[#self.chosen + 1] = slot
  end
  self.focus = slot
end

function Orbs:shiftFocus(delta)
  if self.gesture or self.focus == nil then
    return false
  end
  local from = indexOf(self.chosen, self.focus)
  if not from or self.chosen[from + delta] == nil then
    return false
  end
  table.remove(self.chosen, from)
  table.insert(self.chosen, from + delta, self.focus)
  return true
end

function Orbs:swap(state, a, b)
  local bag = state.orbs
  bag[a + 1], bag[b + 1] = bag[b + 1], bag[a + 1]
  for i, slot in ipairs(self.chosen) do
    if slot == a then
      self.chosen[i] = b
    elseif slot == b then
      self.chosen[i] = a
    end
  end
end

function Orbs:canArrange(state, battle)
  return not battle or indexOf(state.learned, "spellblade") ~= nil
end

function Orbs:begin(pointer, state, mode, battle, slot, x, y, screen)
  if self.gesture or slot == nil or not state.orbs[slot + 1] then
    return false
  end
  if mode ~= "battle" and mode ~= "explore" then
    return false
  end
  if not self:canArrange(state, battle) then
    return false
  end
  self.gesture = {
    id = pointer,
    state = state,
    mode = mode,
    battle = battle,
    slot = slot,
    x = x,
    y = y,
    path = {slot},
    original = copy(self.chosen),
    screenX = screen and screen.x or x,
    screenY = screen and screen.y or y
  }
  return true
end

function Orbs:move(pointer, mode, x, y, hit, screen)
  local g = self.gesture
  if not g or g.id ~= pointer or g.mode ~= mode then
    return
  end
  local dx, dy = x - g.x, y - g.y
  local sx, sy = screen and screen.x or x, screen and screen.y or y
  local distance = math.sqrt((sx - g.screenX) ^ 2 + (sy - g.screenY) ^ 2)
  if not g.dragging and distance < 5 then
    return
  end
  g.dragging = true
  if mode == "battle" then
    local steps = math.max(1, math.ceil(distance / 8))
    for i = 1, steps do
      local slot = hit(g.x + dx * i / steps, g.y + dy * i / steps)
      if slot ~= nil and not indexOf(g.path, slot) and not self:selectionLimit(g.state, g.path, slot) then
        g.path[#g.path + 1] = slot
      end
    end
    if 1 < #g.path then
      local from, to = indexOf(g.original, g.slot), indexOf(g.original, hit(x, y))
      if from and to then
        local order = copy(g.original)
        table.remove(order, from)
        table.insert(order, to, g.slot)
        self.chosen = order
      else
        self.chosen = copy(g.path)
      end
    end
  else
    g.over = hit(x, y)
  end
  g.x, g.y = x, y
  g.screenX, g.screenY = sx, sy
end

function Orbs:cancel()
  if self.gesture then
    self.chosen = self.gesture.original
  end
  self.gesture = nil
end

function Orbs:finish(pointer, mode, battle, x, y, hit, canceled, screen)
  local g = self.gesture
  if not g or g.id ~= pointer then
    return
  end
  if not canceled then
    self:move(pointer, mode, x, y, hit, screen)
  end
  self.gesture = nil
  if g.mode ~= mode or g.battle ~= battle then
    return
  end
  local target
  if not canceled then
    target = hit(x, y)
  end
  if target == nil then
    if g.dragging then
      self.chosen = g.original
    end
  elseif not g.dragging then
    return self:tap(g.state, g.slot)
  elseif mode == "explore" and target ~= g.slot then
    return nil, target
  end
end

return Orbs
