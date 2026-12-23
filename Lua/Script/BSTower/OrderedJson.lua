local escape_char_map = {
  ["\\"] = "\\",
  ["\""] = "\"",
  ["\b"] = "b",
  ["\f"] = "f",
  ["\n"] = "n",
  ["\r"] = "r",
  ["\t"] = "t"
}
local escape_char_map_inv = {
  ["/"] = "/"
}
for k, v in pairs(escape_char_map) do
  escape_char_map_inv[v] = k
end
local parse

local function create_set(...)
  local res = {}
  for i = 1, select("#", ...) do
    res[select(i, ...)] = true
  end
  return res
end

local escape_chars = create_set("\\", "/", "\"", "b", "f", "n", "r", "t", "u")
local literals = create_set("true", "false", "null")
local literal_map = {
  ["true"] = true,
  ["false"] = false,
  null = nil
}

local function skip_space(str, idx)
  local b = str:byte(idx)
  if b ~= 32 and b ~= 9 and b ~= 13 and b ~= 10 then
    return idx
  end
  return str:find("[^ \t\r\n]", idx + 1) or #str + 1
end

local function token_end(str, idx)
  return str:find("[ \t\r\n%]},]", idx) or #str + 1
end

local function decode_error(str, idx, msg)
  local line_count = 1
  local col_count = 1
  for i = 1, idx - 1 do
    col_count = col_count + 1
    if str:sub(i, i) == "\n" then
      line_count = line_count + 1
      col_count = 1
    end
  end
  error(string.format("%s at line %d col %d.detail:%s", msg, line_count, col_count, str))
end

local function codepoint_to_utf8(n)
  local f = math.floor
  if n <= 127 then
    return string.char(n)
  elseif n <= 2047 then
    return string.char(f(n / 64) + 192, n % 64 + 128)
  elseif n <= 65535 then
    return string.char(f(n / 4096) + 224, f(n % 4096 / 64) + 128, n % 64 + 128)
  elseif n <= 1114111 then
    return string.char(f(n / 262144) + 240, f(n % 262144 / 4096) + 128, f(n % 4096 / 64) + 128, n % 64 + 128)
  end
  error(string.format("invalid unicode codepoint '%x'", n))
end

local function parse_unicode_escape(s)
  local n1 = tonumber(s:sub(1, 4), 16)
  local n2 = tonumber(s:sub(7, 10), 16)
  if n2 then
    return codepoint_to_utf8((n1 - 55296) * 1024 + (n2 - 56320) + 65536)
  else
    return codepoint_to_utf8(n1)
  end
end

local function parse_string(str, i)
  local parts
  local k = i + 1
  while true do
    local j = str:find("[%z\001-\031\"\\]", k)
    if not j then
      decode_error(str, i, "expected closing quote for string")
    end
    local x = str:byte(j)
    if x == 34 then
      if not parts then
        return str:sub(k, j - 1), j + 1
      end
      parts[#parts + 1] = str:sub(k, j - 1)
      return table.concat(parts), j + 1
    elseif x < 32 then
      decode_error(str, j, "control character in string")
    end
    parts = parts or {}
    if k < j then
      parts[#parts + 1] = str:sub(k, j - 1)
    end
    local c = str:sub(j + 1, j + 1)
    if c == "u" then
      local hex = str:match("^[dD][89aAbB]%x%x\\u%x%x%x%x", j + 2) or str:match("^%x%x%x%x", j + 2) or decode_error(str, j, "invalid unicode escape in string")
      parts[#parts + 1] = parse_unicode_escape(hex)
      k = j + 2 + #hex
    else
      if not escape_chars[c] then
        decode_error(str, j, "invalid escape char '" .. c .. "' in string")
      end
      parts[#parts + 1] = escape_char_map_inv[c]
      k = j + 2
    end
  end
end

local function parse_number(str, i)
  local x = token_end(str, i)
  local s = str:sub(i, x - 1)
  local n = tonumber(s)
  if not n then
    decode_error(str, i, "invalid number '" .. s .. "'")
  end
  return n, x
end

local function parse_literal(str, i, shape)
  local x = token_end(str, i)
  local word = str:sub(i, x - 1)
  if not literals[word] then
    decode_error(str, i, "invalid literal '" .. word .. "'")
  end
  if shape and word == "null" then
    return shape.null, x
  end
  return literal_map[word], x
end

local function parse_array(str, i, shape)
  if shape.slice then
    local page, x, y, w, h, dx, dy, after = str:match("^%[(%d+),(%d+),(%d+),(%d+),(%d+),(%-?%d+),(%-?%d+)%]()", i)
    if page then
      return setmetatable({
        tonumber(page),
        tonumber(x),
        tonumber(y),
        tonumber(w),
        tonumber(h),
        tonumber(dx),
        tonumber(dy)
      }, shape.array), after
    end
  end
  local res = shape and setmetatable({}, shape.array) or {}
  local n = 1
  i = i + 1
  while true do
    local x
    i = skip_space(str, i)
    if str:sub(i, i) == "]" then
      i = i + 1
      break
    end
    x, i = parse(str, i, shape)
    res[n] = x
    n = n + 1
    i = skip_space(str, i)
    local chr = str:sub(i, i)
    i = i + 1
    if chr == "]" then
      break
    end
    if chr ~= "," then
      decode_error(str, i, "expected ']' or ','")
    end
  end
  return res, i
end

local function parse_object(str, i, shape)
  local res = shape and setmetatable({}, shape.object) or {}
  i = i + 1
  while true do
    local key, val
    i = skip_space(str, i)
    if str:sub(i, i) == "}" then
      i = i + 1
      break
    end
    if str:sub(i, i) ~= "\"" then
      decode_error(str, i, "expected string for key")
    end
    key, i = parse_string(str, i)
    i = skip_space(str, i)
    if str:sub(i, i) ~= ":" then
      decode_error(str, i, "expected ':' after key")
    end
    i = skip_space(str, i + 1)
    val, i = parse(str, i, shape)
    if shape and shape.onObjectKey and res[key] == nil then
      shape.onObjectKey(res, key)
    end
    res[key] = val
    i = skip_space(str, i)
    local chr = str:sub(i, i)
    i = i + 1
    if chr == "}" then
      break
    end
    if chr ~= "," then
      decode_error(str, i, "expected '}' or ','")
    end
  end
  return res, i
end

local char_func_map = {
  ["\""] = parse_string,
  ["0"] = parse_number,
  ["1"] = parse_number,
  ["2"] = parse_number,
  ["3"] = parse_number,
  ["4"] = parse_number,
  ["5"] = parse_number,
  ["6"] = parse_number,
  ["7"] = parse_number,
  ["8"] = parse_number,
  ["9"] = parse_number,
  ["-"] = parse_number,
  t = parse_literal,
  f = parse_literal,
  n = parse_literal,
  ["["] = parse_array,
  ["{"] = parse_object
}

function parse(str, idx, shape)
  if shape.slice and idx >= shape.slice then
    shape.slice = idx + 6144
    coroutine.yield()
  end
  local chr = str:sub(idx, idx)
  local f = char_func_map[chr]
  if f then
    return f(str, idx, shape)
  end
  decode_error(str, idx, "unexpected character '" .. chr .. "'")
end

return function(str, shape)
  assert(shape and shape.null ~= nil and shape.array and shape.object)
  if type(str) ~= "string" then
    error("expected argument of type string, got " .. type(str))
  end
  local res, idx = parse(str, skip_space(str, 1), shape)
  idx = skip_space(str, idx)
  if idx <= #str then
    decode_error(str, idx, "trailing garbage")
  end
  return res
end
