local B = require("BSTower/CombatValues")
local Data = require("BSTower/Data")
local J = setmetatable({}, {__index = B})
local tombstone = {}
local undefinedKey = {}
local arrayLength = setmetatable({}, {__mode = "k"})

local function length(t)
  return arrayLength[t] or #t
end

local function collection(kind)
  return {
    kind = kind,
    size = 0,
    order = {},
    position = {},
    items = {}
  }
end

function J.method_has(t, k)
  return t.position[k == nil and undefinedKey or k] ~= nil
end

function J.method_get(t, k)
  return t.items[k == nil and undefinedKey or k]
end

function J.method_set(t, k, v)
  if k == nil then
    k = undefinedKey
  end
  if not t.position[k] then
    local i = #t.order + 1
    t.order[i], t.position[k], t.size = k, i, t.size + 1
  end
  t.items[k] = v
  return t
end

function J.method_add(t, k)
  return J.method_set(t, k, k)
end

function J.method_delete(t, k)
  if k == nil then
    k = undefinedKey
  end
  local i = t.position[k]
  if not i then
    return false
  end
  t.order[i], t.position[k], t.items[k], t.size = tombstone, nil, nil, t.size - 1
  return true
end

function J.method_clear(t)
  for _, k in ipairs(t.order) do
    if k ~= tombstone then
      J.method_delete(t, k)
    end
  end
end

function J.generator(f)
  return {
    kind = "generator",
    thread = coroutine.create(f)
  }
end

function J.iter(t)
  if type(t) == "string" then
    local chars = utf8.codes(t)
    local byte, index = 0, 0
    return function()
      local nextByte, c = chars(t, byte)
      if nextByte then
        byte, index = nextByte, index + 1
        return index, utf8.char(c)
      end
    end
  end
  if t.kind == "generator" then
    local i = 0
    return function()
      if coroutine.status(t.thread) == "dead" then
        return
      end
      local ok, v = coroutine.resume(t.thread)
      if not ok then
        error(v, 0)
      end
      if coroutine.status(t.thread) ~= "dead" then
        i = i + 1
        return i, v
      end
    end
  end
  if t.kind == "map" or t.kind == "set" then
    local i = 0
    return function()
      repeat
        i = i + 1
      until t.order[i] ~= tombstone
      local k = t.order[i]
      if k ~= nil then
        if k == undefinedKey then
          return i, nil
        end
        if t.kind == "map" then
          return i, J.array({
            k,
            t.items[k]
          })
        end
        return i, k
      end
    end
  end
  if arrayLength[t] then
    local i = 0
    return function()
      i = i + 1
      if i <= length(t) then
        return i, t[i]
      end
    end
  end
  return ipairs(t)
end

function J.newMap(rows)
  local t = collection("map")
  for _, p in J.iter(rows or {}) do
    J.method_set(t, p[1], p[2])
  end
  return t
end

function J.newSet(rows)
  local t = collection("set")
  for _, v in J.iter(rows or {}) do
    J.method_add(t, v)
  end
  return t
end

function J.concat(...)
  local out = J.array({})
  local n, sparse = 0, false
  for i = 1, select("#", ...) do
    for _, v in J.iter((select(i, ...))) do
      n = n + 1
      if v == nil then
        sparse = true
      else
        out[n] = v
      end
    end
  end
  if sparse then
    arrayLength[out] = n
  end
  return out
end

function J.method_map(t, fn)
  local out = J.array({})
  local sparse = false
  for i = 1, length(t) do
    local value = fn(t[i], i - 1, t)
    out[i] = value
    if value == nil then
      sparse = true
    end
  end
  if sparse then
    arrayLength[out] = length(t)
  end
  return out
end

function J.Array_from(t, f)
  if type(t) ~= "string" and t.kind ~= "map" and t.kind ~= "set" and t.kind ~= "generator" then
    return B.Array_from(t, f)
  end
  local a = J.array({})
  for _, v in J.iter(t) do
    local i = #a + 1
    if f then
      v = f(v, i - 1)
    end
    a[i] = v
  end
  return a
end

function J.method_findLastIndex(t, f)
  for i = #t, 1, -1 do
    if J.test(f(t[i], i - 1, t)) then
      return i - 1
    end
  end
  return -1
end

function J.method_findLast(t, f)
  local i = J.method_findLastIndex(t, f)
  if 0 <= i then
    return t[i + 1]
  end
end

function J.method_flatMap(t, f)
  local out = J.array({})
  for i, v in ipairs(t) do
    local part = f(v, i - 1, t)
    if J.Array_isArray(part) then
      for _, x in ipairs(part) do
        out[#out + 1] = x
      end
    else
      out[#out + 1] = part
    end
  end
  return out
end

function J.method_sort(t, cmp)
  local a = {}
  for i, v in ipairs(t) do
    a[i] = {v, i}
  end
  table.sort(a, function(x, y)
    if cmp then
      local d = J.num(cmp(x[1], y[1]))
      if d < 0 then
        return true
      elseif 0 < d then
        return false
      end
    else
      local u, v = J.str(x[1]), J.str(y[1])
      if u ~= v then
        return u < v
      end
    end
    return x[2] < y[2]
  end)
  for i, v in ipairs(a) do
    t[i] = v[1]
  end
  return t
end

function J.method_concat(t, ...)
  local out = J.method_slice(t)
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if J.Array_isArray(v) then
      J.method_push(out, table.unpack(v))
    else
      out[#out + 1] = v
    end
  end
  return out
end

function J.method_keys(t)
  local a = J.array({})
  if t.kind == "map" or t.kind == "set" then
    for _, k in ipairs(t.order) do
      if k ~= tombstone then
        a[#a + 1] = k
      end
    end
  else
    for i = 1, #t do
      a[i] = i - 1
    end
  end
  return a
end

function J.method_values(t)
  if t.kind ~= "map" and t.kind ~= "set" then
    return J.method_slice(t)
  end
  local a = J.array({})
  for _, k in ipairs(J.method_keys(t)) do
    a[#a + 1] = t.items[k]
  end
  return a
end

function J.without(obj, keys)
  local out = {}
  J.copyInto(out, obj)
  for _, k in ipairs(keys) do
    out[k] = nil
  end
  return out
end

function J.get(t, k)
  if type(t) == "table" and k == "length" and arrayLength[t] then
    return arrayLength[t]
  end
  if type(t) == "string" and type(k) == "number" then
    if k < 0 or k >= #t then
      return
    end
    return t:sub(k + 1, k + 1)
  end
  return B.get(t, k)
end

function J.Array_isArray(t)
  return Data.jsonType(t) == "array"
end

function J.Object_keys(t)
  if J.Array_isArray(t) then
    local a = J.array({})
    for i = 1, #t do
      a[i] = tostring(i - 1)
    end
    return a
  end
  return J.array(Data.objectKeys(t))
end

function J.Object_assign(t, ...)
  for i = 1, select("#", ...) do
    J.copyInto(t, select(i, ...))
  end
  return t
end

function J.method_endsWith(t, s)
  return s == "" or t:sub(-#s) == s
end

J.footprintPattern = {kind = "footprint"}
J.ravenNames = {kind = "ravenNames"}

function J.method_test(p, s)
  assert(p == J.footprintPattern)
  return 1 <= #s and #s <= 8 and not s:find("[^@BR.]")
end

function J.method_replace(s, p, to)
  assert(p == J.ravenNames)
  return (s:gsub("\232\180\190\229\184\131\232\180\190\229\184\131\233\184\159", function()
    return to
  end):gsub("\232\180\190\229\183\180\233\184\159", function()
    return to
  end))
end

function J.method_lastIndexOf(s, v)
  if type(s) == "string" then
    for i = #s - #v + 1, 1, -1 do
      if s:sub(i, i + #v - 1) == v then
        return i - 1
      end
    end
  else
    for i = #s, 1, -1 do
      if s[i] == v then
        return i - 1
      end
    end
  end
  return -1
end

function J.method_indexOf(s, v)
  if type(s) == "string" then
    local p = s:find(v, 1, true)
    return p and p - 1 or -1
  end
  return B.method_indexOf(s, v)
end

J.Boolean = B.test

function J.Error(message)
  return message
end

function J.typeof(v)
  if v == nil then
    return "undefined"
  end
  if type(v) == "table" then
    return "object"
  end
  return type(v)
end

function J.Number_isFinite(v)
  return type(v) == "number" and math.abs(v) < math.huge
end

function J.Math_abs(v)
  return math.abs(J.num(v))
end

local function signed(i)
  i = i & 4294967295
  return 2147483648 <= i and i - 4294967296 or i
end

function J.bor(a, b)
  return signed(J.ushr(a, 0) | J.ushr(b, 0))
end

function J.shl(a, b)
  return signed(J.ushr(a, 0) << (J.ushr(b, 0) & 31))
end

function J.shr(a, b)
  return math.floor(signed(J.ushr(a, 0)) / 2 ^ (J.ushr(b, 0) & 31))
end

return J
