local Map = {}
local width = 8
local mask = 4294967295

function Map.rng(seed)
  local state = seed & mask
  return function()
    state = state + 1831565813 & mask
    local t = (state ~ state >> 15) * (state | 1) & mask
    t = (t ~ t + ((t ~ t >> 7) * (t | 61) & mask)) & mask
    return ((t ~ t >> 14) & mask) / 4.294967296E9
  end
end

local pathNeighbors = {}
local regionNeighbors = {}

local function compact(a, b, c, d)
  local result = {}
  for i = 1, 4 do
    local v = select(i, a, b, c, d)
    if v then
      result[#result + 1] = v
    end
  end
  return result
end

for p = 0, 63 do
  local x = p % width
  local n, e, s, w
  if p >= width then
    n = p - width
  end
  if x < width - 1 then
    e = p + 1
  end
  if p < 64 - width then
    s = p + width
  end
  if 0 < x then
    w = p - 1
  end
  pathNeighbors[p] = compact(n, e, s, w)
  regionNeighbors[p] = compact(n, s, w, e)
end

local function walkable(tile)
  return tile.kind ~= "wall"
end

function Map.path(grid, start, goal, pass)
  pass = pass or walkable
  local queue, previous = {start}, {
    [start] = start
  }
  local head = 1
  while head <= #queue do
    local p = queue[head]
    if p == goal then
      local result = {p}
      while p ~= start do
        p = previous[p]
        table.insert(result, 1, p)
      end
      return result
    end
    for _, nextPos in ipairs(pathNeighbors[p]) do
      if previous[nextPos] == nil and pass(grid[nextPos + 1], nextPos, p) then
        previous[nextPos] = p
        queue[#queue + 1] = nextPos
      end
    end
    head = head + 1
  end
end

function Map.floorRegion(start, pass)
  local order, reached = {start}, {
    [start] = true
  }
  local i = 1
  while i <= #order do
    local p = order[i]
    for _, nextPos in ipairs(regionNeighbors[p]) do
      if not reached[nextPos] and pass(nextPos, p) then
        reached[nextPos] = true
        order[#order + 1] = nextPos
      end
    end
    i = i + 1
  end
  return order, reached
end

function Map.gemGain(config, state, color, p)
  local floor = state.floor or 0
  local row = config.campaign[floor + 1]
  local minimum, maximum = row[color], row[color .. "Max"] or row[color]
  if color == "yellow" then
    local range = config.vitality.yellowGem
    minimum, maximum = range and range.min or 1, range and range.max or 1
  end
  if minimum == maximum then
    return minimum
  end
  local slot = p or state.pos or 0
  local roll = Map.rng((state.seed or 0) ~ (floor + 1) * 65537 ~ (slot + 1) * 131 ~ (color == "red" and 5399908 or color == "yellow" and 5858668 or 4353141))
  return minimum + math.floor(roll() * (maximum - minimum + 1))
end

function Map.applyGem(config, state, color, p)
  if color == "yellow" then
    return 0
  end
  local gain = Map.gemGain(config, state, color, p)
  local stat = color == "red" and "atk" or "def"
  state[stat] = state[stat] + gain
  return gain
end

return Map
