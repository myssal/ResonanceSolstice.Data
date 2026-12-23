local Data = require("BSTower/Data")
local J = {
  null = Data.null
}
local arrayMeta = getmetatable(Data.decode("[]"))
local nan = 0 / 0

function J.present(v)
  return v ~= nil and v ~= J.null
end

function J.looseEqual(a, b)
  if a == b then
    return true
  end
  if not J.present(a) or not J.present(b) then
    return not J.present(a) and not J.present(b)
  end
  local l, r = type(a), type(b)
  if l == "boolean" or r == "boolean" or l == "number" and r == "string" or l == "string" and r == "number" then
    return J.num(a) == J.num(b)
  end
  return false
end

function J.test(v)
  return J.present(v) and v ~= false and v ~= "" and v ~= 0 and v == v
end

function J.orElse(v, f)
  if J.test(v) then
    return v
  end
  return f()
end

function J.andThen(v, f)
  if J.test(v) then
    return f()
  end
  return v
end

function J.coalesce(v, f)
  if J.present(v) then
    return v
  end
  return f()
end

function J.str(v)
  if v == nil then
    return "undefined"
  end
  if v == J.null then
    return "null"
  end
  if type(v) == "number" and v == math.floor(v) then
    return string.format("%.0f", v)
  end
  return tostring(v)
end

function J.num(v)
  if v == nil then
    return nan
  end
  if v == J.null or v == false or v == "" then
    return 0
  end
  if v == true then
    return 1
  end
  return tonumber(v) or nan
end

J.Number = J.num

function J.add(a, b)
  if type(a) == "string" or type(b) == "string" then
    return J.str(a) .. J.str(b)
  end
  return J.num(a) + J.num(b)
end

function J.sub(a, b)
  return J.num(a) - J.num(b)
end

function J.mul(a, b)
  return J.num(a) * J.num(b)
end

function J.div(a, b)
  return J.num(a) / J.num(b)
end

function J.pow(a, b)
  return J.num(a) ^ J.num(b)
end

function J.rem(a, b)
  return math.fmod(J.num(a) + 0.0, J.num(b) + 0.0)
end

local function comparable(a, b)
  if type(a) == "string" and type(b) == "string" then
    return a, b
  end
  return J.num(a), J.num(b)
end

function J.lt(a, b)
  a, b = comparable(a, b)
  return a < b
end

function J.le(a, b)
  a, b = comparable(a, b)
  return a <= b
end

function J.gt(a, b)
  return J.lt(b, a)
end

function J.ge(a, b)
  return J.le(b, a)
end

local function uint(v)
  local n = J.num(v)
  if n ~= n or math.abs(n) == math.huge then
    return 0
  end
  return math.modf(n) % 4294967296
end

local function signed(n)
  n = n & 4294967295
  if 2147483648 <= n then
    return n - 4294967296
  end
  return n
end

function J.bxor(a, b)
  return signed(uint(a) ~ uint(b))
end

function J.band(a, b)
  return signed(uint(a) & uint(b))
end

function J.ushr(a, b)
  return uint(a) >> (uint(b) & 31)
end

function J.Math_imul(a, b)
  return signed(uint(a) * uint(b))
end

function J.Number_isInteger(v)
  return type(v) == "number" and v == math.floor(v) and math.abs(v) < math.huge
end

function J.Number_isSafeInteger(v)
  return J.Number_isInteger(v) and math.abs(v) <= 9007199254740991
end

function J.Math_floor(v)
  return math.floor(J.num(v))
end

function J.Math_ceil(v)
  return math.ceil(J.num(v))
end

function J.Math_round(v)
  return math.floor(J.num(v) + 0.5)
end

local function extrema(combine, value, ...)
  for i = 1, select("#", ...) do
    local n = J.num(select(i, ...))
    if n ~= n then
      return n
    end
    value = combine(value, n)
  end
  return value
end

function J.Math_min(...)
  return extrema(math.min, math.huge, ...)
end

function J.Math_max(...)
  return extrema(math.max, -math.huge, ...)
end

J.Math_random = math.random
J.Math = {
  random = function()
    return J.Math_random()
  end
}

function J.array(t)
  return setmetatable(t, arrayMeta)
end

function J.Array(count)
  local t = J.array({})
  for i = 1, count do
    t[i] = J.null
  end
  return t
end

local function isArray(v)
  return type(v) == "table" and (getmetatable(v) == arrayMeta or getmetatable(v) == nil and v[1] ~= nil)
end

local function property(v, k)
  if type(k) == "number" then
    if isArray(v) then
      return k + 1
    end
    return J.str(k)
  end
  return k
end

function J.get(v, k)
  if not J.present(v) then
    return nil
  end
  if k == "length" and (type(v) == "string" or isArray(v)) then
    return #v
  end
  if type(v) ~= "table" then
    return nil
  end
  return v[property(v, k)]
end

function J.set(v, k, value)
  if k == "length" and isArray(v) then
    for i = #v, value + 1, -1 do
      v[i] = nil
    end
    return value
  end
  v[property(v, k)] = value
  return value
end

function J.Array_from(input, callback)
  local result = J.array({})
  for i = 0, (J.get(input, "length") or 0) - 1 do
    local v = J.get(input, i)
    if callback then
      v = callback(v, i)
    end
    result[i + 1] = v
  end
  return result
end

function J.copyInto(to, from)
  if J.present(from) then
    for k, v in pairs(from) do
      to[k] = v
    end
  end
  return to
end

function J.structuredClone(t, seen)
  if type(t) ~= "table" or t == J.null then
    return t
  end
  seen = seen or {}
  if seen[t] then
    return seen[t]
  end
  local out = setmetatable({}, getmetatable(t))
  seen[t] = out
  for k, v in pairs(t) do
    out[k] = J.structuredClone(v, seen)
  end
  return out
end

function J.Object_freeze(v)
  return v
end

function J.Object_hasOwn(t, k)
  return J.get(t, k) ~= nil
end

function J.Object_entries(t)
  local out = J.array({})
  if isArray(t) then
    for i, v in ipairs(t) do
      out[i] = J.array({
        tostring(i - 1),
        v
      })
    end
  else
    for _, k in ipairs(Data.objectKeys(t)) do
      out[#out + 1] = J.array({
        k,
        t[k]
      })
    end
  end
  return out
end

function J.Object_values(t)
  local out = J.array({})
  for i, p in ipairs(J.Object_entries(t)) do
    out[i] = p[2]
  end
  return out
end

function J.Object_fromEntries(rows)
  local out = {}
  for _, p in ipairs(rows) do
    out[J.str(p[1])] = p[2]
  end
  return out
end

function J.iter(rows)
  return ipairs(rows)
end

function J.concat(...)
  local out = J.array({})
  for i = 1, select("#", ...) do
    for _, v in ipairs(select(i, ...)) do
      out[#out + 1] = v
    end
  end
  return out
end

function J.method_entries(t)
  local out = J.array({})
  for i, v in ipairs(t) do
    out[i] = J.array({
      i - 1,
      v
    })
  end
  return out
end

function J.method_map(t, f)
  local out = J.array({})
  for i, v in ipairs(t) do
    out[i] = f(v, i - 1, t)
  end
  return out
end

function J.method_forEach(t, f)
  for i, v in ipairs(t) do
    f(v, i - 1, t)
  end
end

function J.method_filter(t, f)
  local out = J.array({})
  for i, v in ipairs(t) do
    if J.test(f(v, i - 1, t)) then
      out[#out + 1] = v
    end
  end
  return out
end

function J.method_findIndex(t, f)
  for i, v in ipairs(t) do
    if J.test(f(v, i - 1, t)) then
      return i - 1
    end
  end
  return -1
end

function J.method_find(t, f)
  local i = J.method_findIndex(t, f)
  if 0 <= i then
    return t[i + 1]
  end
end

function J.method_some(t, f)
  return J.method_findIndex(t, f) >= 0
end

function J.method_every(t, f)
  for i, v in ipairs(t) do
    if not J.test(f(v, i - 1, t)) then
      return false
    end
  end
  return true
end

function J.method_reduce(t, f, ...)
  local i = 1
  local value = (...)
  if select("#", ...) == 0 then
    value = t[1]
    i = 2
  end
  for k = i, #t do
    value = f(value, t[k], k - 1, t)
  end
  return value
end

function J.method_indexOf(t, v)
  for i, item in ipairs(t) do
    if item == v then
      return i - 1
    end
  end
  return -1
end

function J.method_includes(t, v)
  if type(t) == "string" then
    return t:find(v, 1, true) ~= nil
  end
  return J.method_indexOf(t, v) >= 0
end

function J.method_at(t, i)
  return t[i < 0 and #t + i + 1 or i + 1]
end

local function bound(t, i)
  if i < 0 then
    return math.max(0, #t + i)
  end
  return math.min(#t, i)
end

function J.method_slice(t, first, last)
  local out = J.array({})
  for i = bound(t, first or 0) + 1, bound(t, last or #t) do
    out[#out + 1] = t[i]
  end
  return out
end

function J.method_splice(t, start, n, ...)
  local at = bound(t, start) + 1
  local out = J.array({})
  for i = 1, math.min(n or #t, #t - at + 1) do
    out[i] = table.remove(t, at)
  end
  for i = select("#", ...), 1, -1 do
    local v = select(i, ...)
    table.insert(t, at, v)
  end
  return out
end

function J.method_push(t, ...)
  for i = 1, select("#", ...) do
    t[#t + 1] = select(i, ...)
  end
  return #t
end

function J.method_pop(t)
  return table.remove(t)
end

function J.method_shift(t)
  if 0 < #t then
    return table.remove(t, 1)
  end
end

function J.method_unshift(t, ...)
  J.method_splice(t, 0, 0, ...)
  return #t
end

function J.method_reverse(t)
  for i = 1, math.floor(#t / 2) do
    local j = #t - i + 1
    t[i], t[j] = t[j], t[i]
  end
  return t
end

function J.method_fill(t, v)
  for i = 1, #t do
    t[i] = v
  end
  return t
end

function J.method_join(t, sep)
  local parts = {}
  for i, v in ipairs(t) do
    parts[i] = J.present(v) and J.str(v) or ""
  end
  return table.concat(parts, sep or ",")
end

local function collection()
  return {
    values = {},
    size = 0
  }
end

function J.method_has(t, k)
  return t.values[k] ~= nil
end

function J.method_get(t, k)
  return t.values[k]
end

function J.method_set(t, k, v)
  if not J.method_has(t, k) then
    t.size = t.size + 1
  end
  t.values[k] = v
  return t
end

function J.method_add(t, k)
  return J.method_set(t, k, true)
end

function J.method_clear(t)
  t.values = {}
  t.size = 0
end

function J.newMap(rows)
  local t = collection()
  for _, p in ipairs(rows or {}) do
    J.method_set(t, p[1], p[2])
  end
  return t
end

function J.newSet(rows)
  local t = collection()
  for _, v in ipairs(rows or {}) do
    J.method_add(t, v)
  end
  return t
end

return J
