local Aim = {}
local vectors = {
  right = {72, 0},
  left = {-72, 0},
  up = {0, -72},
  down = {0, 72},
  upRight = {72, -72},
  downRight = {72, 72},
  upLeft = {-72, -72},
  downLeft = {-72, 72}
}

local function mark(set, ids)
  for id in ids:gmatch("%S+") do
    set["recipe-" .. id] = true
  end
  return set
end

local selfOnly = mark({}, "soulShield banner requiem")
local path = mark({}, [[
plasma shatter lantern calamityMoon margielaDrain nova blackSlash swiftDance ashenCrown
    nocturneRed nocturneBlue nocturneGreen liviaWaltz winningFlare darkVortex
    rollingThunder butterflyDance natureEcho dragonAria returnCloud kingMask
    queenMask jackMask bloodBloom soulArrow soulVolley soulStream heavySoulArrow heavySoulVolley]])
local groundPath = mark({}, "bloodBloom dragonAria")
local sideOnly = mark({}, [[
iceRain iceRampart glacier frostfall firePillar runningThunder
    runningThunder-single collapsingThunder thornCage starRain]])

function Aim.vector(hx, hy, ex, ey)
  local x, y = ex - hx, ey - hy
  return {
    hx = hx,
    dx = x,
    dy = y,
    seat = string.format("cast%s%d%s%d", x < 0 and "L" or "R", math.abs(x), y < 0 and "U" or "D", math.abs(y))
  }
end

function Aim.resolve(bank, v, key, dir, corner, floor)
  local base = (floor and "floor-" or "") .. key .. "-"
  if bank[base .. v.seat] then
    return base .. v.seat
  end
  if key == "recipe-banner" then
    local side = v.dx < 0 and 1 or -1
    if 0 > v.hx + side * 90 or v.hx + side * 90 > 576 then
      side = -side
    end
    dir = 0 < side and "left" or "right"
  elseif sideOnly[key] and v.dx ~= 0 then
    dir = v.dx < 0 and "left" or "right"
  end
  if corner and bank[base .. corner] then
    dir = corner
  end
  local name = base .. dir
  local offset = vectors[dir]
  if not offset then
    return name
  end
  local bx, by = offset[1], offset[2]
  local x, y = bx - v.dx, by - v.dy
  if x == 0 and y == 0 then
    return name
  end
  if selfOnly[key] or floor and key == "recipe-butterflyDance" then
    return name, {
      x = x,
      y = y,
      rigid = true
    }
  end
  if floor then
    if not groundPath[key] then
      return name
    end
  elseif not path[key] and not key:match("^weapon%-") and not key:match("^shot%-") and not key:match("^orb%-") then
    return name
  end
  local ax, ay = -bx / 72, -by / 72
  local span = -(ax * v.dx + ay * v.dy)
  if span <= 0 then
    return name
  end
  local edge = math.min(18, span * 0.25)
  return name, {
    x = x,
    y = y,
    ax = ax,
    ay = ay,
    edge = edge,
    gap = span - 2 * edge
  }
end

return Aim
