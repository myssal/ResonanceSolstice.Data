local Film = {}
Film.__index = Film

local function u16(s, p)
  local a, b = s:byte(p, p + 1)
  return a + b * 256
end

local function signed(v)
  return 32768 <= v and v - 65536 or v
end

function Film.inflate(raw)
  local io = CS.System.IO
  local source = io.MemoryStream(raw)
  local stream = io.Compression.DeflateStream(source, io.Compression.CompressionMode.Decompress, false)
  local dest = io.MemoryStream()
  stream:CopyTo(dest)
  local data = dest:ToArray()
  stream:Dispose()
  source:Dispose()
  dest:Dispose()
  return data
end

function Film.open(raw, decoder)
  local format = raw:sub(1, 4)
  assert(format == "BFX1" or format == "BFX2" or format == "SFL1", "unsupported BSTower film")
  local self = setmetatable({
    raw = raw,
    w = u16(raw, 5),
    h = u16(raw, 7),
    x = signed(u16(raw, 9)),
    y = signed(u16(raw, 11)),
    count = u16(raw, 13),
    blockSize = u16(raw, 15),
    premultiplied = format == "BFX2",
    starts = {},
    inflate = decoder or Film.inflate
  }, Film)
  local directory = 17
  if format == "SFL1" then
    self.regions = {}
    for i = 1, self.blockSize do
      local p = directory
      self.regions[i] = {
        x = u16(raw, p),
        y = u16(raw, p + 2),
        w = u16(raw, p + 4),
        h = u16(raw, p + 6),
        sx = u16(raw, p + 8),
        sy = u16(raw, p + 10)
      }
      directory = p + 12
    end
    self.blockSize = 1
  end
  local count = math.ceil(self.count / self.blockSize)
  local start = directory + 4 * count
  for i = 1, count do
    local p = directory + (i - 1) * 4
    self.starts[i] = start
    start = start + u16(raw, p) + u16(raw, p + 2) * 65536
  end
  assert(start == #raw + 1, "truncated BSTower film")
  self.starts[count + 1] = start
  self.clear = string.rep("\000", 4 * self.w)
  return self
end

local aliases
local spellRoot = "BSTower/art/spell-fx/"

function Film.asset(path)
  if not aliases then
    if path:sub(1, #spellRoot) ~= spellRoot then
      return path
    end
    local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(CS.UnityEngine.TextAsset))
    local file = assert(read(ResManager, "BSTower/config/fx-aliases.json", nil, false), "missing spell FX aliases")
    aliases = require("BSTower/Data").decode(file.text)
  end
  return aliases[path] or path
end

function Film.openPath(path, key, pins, needsRows)
  path = Film.asset(path)
  if Film.openNative and not needsRows then
    local f = Film.openNative(path)
    if f then
      return setmetatable({
        native = f,
        w = f.Width,
        h = f.Height,
        x = f.X,
        y = f.Y,
        count = f.Count,
        blockSize = f.Step,
        premultiplied = f.Premultiplied,
        path = path
      }, Film)
    end
  end
  local raw = pins and pins[path]
  if not raw then
    local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(CS.UnityEngine.TextAsset))
    local asset = read(ResManager, path, key, false)
    if not asset then
      return
    end
    raw = asset.bytes
    if pins then
      pins[path] = raw
    end
  end
  local film = Film.open(raw)
  film.path = path
  return film
end

local window = 131072

function Film:closeReader()
  if self.native then
    self.native:Dispose()
    self.native = nil
  end
  if self.uploader then
    self.uploader:Dispose()
    self.uploader, self.uploadFrame = nil, nil
  end
  if self.reader then
    self.reader:Dispose()
    self.reader = nil
  end
end

local function refill(self, data, p)
  local part = self.reader:ReadBytes(window)
  if #part < window then
    self:closeReader()
  end
  if p > #data then
    return part, 1
  end
  return data:sub(p) .. part, 1
end

local function beginBlock(self, block)
  self:closeReader()
  local raw = self.raw:sub(self.starts[block], self.starts[block + 1] - 1)
  self.streaming = self.inflate == Film.inflate and self.w * self.h >= 65536 and 4096 <= #raw
  if not self.streaming then
    return self.inflate(raw)
  end
  local io = CS.System.IO
  local source = io.MemoryStream(raw)
  local stream = io.Compression.DeflateStream(source, io.Compression.CompressionMode.Decompress, false)
  self.reader = io.BinaryReader(stream)
  return ""
end

function Film:pixels(index, onlyChanges, bounds)
  if index < 0 or index >= self.count or self.frame == index then
    return
  end
  if self.regions then
    local data = self.inflate(self.raw:sub(self.starts[index + 1], self.starts[index + 2] - 1))
    self.frame = index
    return data
  end
  local block = math.floor(index / self.blockSize) + 1
  local reset = block ~= self.block or index < self.frame
  if reset then
    if block ~= self.block or self.streaming then
      self.stream = beginBlock(self, block)
    end
    self.block, self.frame, self.position = block, (block - 1) * self.blockSize - 1, 1
    if bounds then
      bounds.l, bounds.t, bounds.r, bounds.b = self.w, self.h, 0, 0
    end
    self.rows = self.rows or {}
    for y = 1, self.h do
      self.rows[y] = self.clear
    end
  end
  local data, p, rows = self.stream, self.position, self.rows
  local changed = reset
  for _ = self.frame + 1, index do
    if p + 1 > #data then
      data, p = refill(self, data, p)
    end
    local n = u16(data, p)
    p = p + 2
    if 0 < n then
      changed = true
    end
    for _ = 1, n do
      if self.reader and p + 5 + self.w * 4 > #data then
        data, p = refill(self, data, p)
      end
      local y, x, size, nextPos = string.unpack("<I2I2I2", data, p)
      p = nextPos + size * 4
      if bounds then
        if x < bounds.l then
          bounds.l = x
        end
        if y < bounds.t then
          bounds.t = y
        end
        if x + size > bounds.r then
          bounds.r = x + size
        end
        if y + 1 > bounds.b then
          bounds.b = y + 1
        end
      end
      local run = data:sub(nextPos, p - 1)
      if size == self.w then
        rows[y + 1] = run
      else
        local row = rows[y + 1]
        rows[y + 1] = row:sub(1, x * 4) .. run .. row:sub((x + size) * 4 + 1)
      end
    end
  end
  self.stream, self.frame, self.position = data, index, p
  if self.reader and (index + 1 == self.count or (index + 1) % self.blockSize == 0) then
    self:closeReader()
  end
  if bounds then
    return changed
  end
  if changed or not onlyChanges then
    return table.concat(rows)
  end
end

function Film:upload(texture, index)
  if self.native then
    if index < 0 or index >= self.count or self.uploadFrame == index then
      return
    end
    self.native:Show(texture, index)
    self.uploadFrame = index
    return
  end
  if Film.createUpload and not self.regions and self.inflate == Film.inflate then
    local previous = self.uploadFrame
    if index < 0 or index >= self.count or previous == index then
      return
    end
    local step = self.blockSize
    local block = index // step + 1
    local raw
    if not previous or index < previous or previous // step + 1 ~= block then
      raw = self.raw:sub(self.starts[block], self.starts[block + 1] - 1)
    end
    if not self.uploader then
      self.uploader = Film.createUpload(self.w, self.h)
    end
    self.uploader:Upload(texture, raw, index % step, index + 1 == self.count or (index + 1) % step == 0)
    self.uploadFrame = index
    return
  end
  local pixels = self:pixels(index, true)
  if pixels then
    texture:LoadRawTextureData(pixels)
    texture:Apply(false, false)
  end
end

return Film
