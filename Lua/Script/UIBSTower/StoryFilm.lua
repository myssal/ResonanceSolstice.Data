local Film = {}
local remnants = {
  emmaRemnant = true,
  sabinaRemnant = true,
  karlRemnant = true
}

function Film.isRemnant(kind)
  return remnants[kind]
end

function Film.actorCycle(screen, art)
  if art:match("^karlRemnantWalk") then
    local hero = screen.data.config.heroes.conductor
    return 48 * hero.walkStepMs / hero.framesPerStep
  end
  return art:find("Remnant", 1, true) and 3000 or 3360
end

function Film.remnant(screen, id, kind, state, cx, feet, k)
  local poses = screen.data.catalog.scene.storyNpcs[kind]
  local art = poses[state] or poses.idle
  local sheet = screen.bank:lookup("image", "loot-" .. art)
  if not sheet then
    return false
  end
  local sole = kind == "karlRemnant" and 80 or 79
  screen:flipbook(id, sheet, 8, 6, Film.actorCycle(screen, art), cx - 44 * k, feet - sole * k, 88 * k, 88 * k, art:match("Right$") ~= nil)
  return true
end

function Film.open(screen, id)
  screen.storyFilms = screen.storyFilms or {}
  if not screen.storyFilms[id] then
    local get = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(CS.UnityEngine.TextAsset))
    local asset = assert(get(ResManager, "BSTower/config/" .. id .. "-frames.json", nil, false))
    screen.storyFilms[id] = screen.data.decode(asset.text)
  end
  return screen.storyFilms[id]
end

function Film.frameIndex(ms, contact, fps)
  fps = fps or 60
  local i = math.floor(ms * fps / 1000 + 1.0E-7)
  if contact and contact <= ms then
    i = math.max(i, math.ceil(contact * fps / 1000))
  end
  return math.max(0, i)
end

local function movie(screen, id, a, needsRows)
  return require("UIBSTower/EndgameArena").openFilm(screen, "story/" .. id .. "/" .. a.film, a.film, needsRows)
end

function Film.preload(screen, id, a, left, top)
  local U = CS.UnityEngine
  if not U.SystemInfo or not U.Application then
    return
  end
  local film = movie(screen, id, a, true)
  if film.regions or film.native then
    return
  end
  if not film.storyFrames then
    film.storyFrames, film.resident, film.span, film.nextSample = {}, {}, {}, 0
    film.viewX, film.viewY = left, top
    film.budget = (not (not (U.SystemInfo.systemMemorySize >= 8192) or U.Application.isMobilePlatform) and 64 or 16) * 1024 * 1024
    return
  end
  local i = film.nextSample
  if not i or i >= film.count or film.viewX ~= left or film.viewY ~= top then
    return
  end
  local b = film.span
  local changed = film:pixels(i, true, b)
  film.nextSample = i + 1
  if not changed then
    film.storyFrames[i] = film.storyFrames[i - 1]
    return
  end
  local x0, x1 = math.max(-left, b.l), math.min(576 - left, b.r)
  local y0, y1 = math.max(film.h + top - 576, b.t), math.min(film.h + top, b.b)
  local w, h = x1 - x0, y1 - y0
  if w <= 0 or h <= 0 then
    film.storyFrames[i] = false
    return
  end
  if w * h * 4 > film.budget then
    film.nextSample = nil
    film:closeReader()
    film.block, film.frame, film.stream, film.rows = nil, nil, nil, nil
    return
  end
  local rows = {}
  for y = y0 + 1, y1 do
    rows[y - y0] = film.rows[y]:sub(4 * x0 + 1, 4 * x1)
  end
  local tex = U.Texture2D(w, h, U.TextureFormat.RGBA32, false)
  tex.filterMode = U.FilterMode.Point
  tex.wrapMode = U.TextureWrapMode.Clamp
  tex:LoadRawTextureData(table.concat(rows))
  tex:Apply(false, true)
  film.resident[#film.resident + 1] = tex
  film.storyFrames[i] = {
    tex,
    x0,
    film.h - y1,
    w,
    h
  }
  film.budget = film.budget - w * h * 4
end

function Film.draw(screen, id, a, ms, x, y, k, dx, dy, mirror, clip, contact)
  local i = math.min(a.count - 1, Film.frameIndex(ms, contact))
  local left, top = x - dx * k, y - dy * k
  local tex, sx, sy, premultiplied
  local w, h = a.w, a.h
  if a.film then
    local film = movie(screen, id, a)
    local frame = film.storyFrames and film.storyFrames[i]
    if film.storyFrames and frame ~= nil and not mirror and clip and math.abs(clip.x + film.viewX * k - left) < 0.01 and 0.01 > math.abs(clip.y + film.viewY * k - top) then
      if frame then
        screen:image(id, frame[1], left + frame[2] * k, top + frame[3] * k, frame[4] * k, frame[5] * k, 0, 0, frame[4], frame[5], false, film.premultiplied)
      else
        if not screen.fixedOrder then
          screen:node(id, "RawImage", 0, 0, 0, 0)
        end
        if screen.nodes[id] then
          screen.nodes[id].go:SetActive(false)
        end
      end
      return
    end
    if film.nextSample then
      film:closeReader()
      film.nextSample, film.block, film.frame, film.stream, film.rows = nil, nil, nil, nil, nil
    end
    film:upload(film.texture, i)
    local ox = math.floor(w / 2) + film.x
    left = left + (mirror and w - ox - film.w or ox) * k
    top = top + (math.floor(h / 2) + film.y) * k
    tex, sx, sy, premultiplied = film.texture, 0, 0, film.premultiplied
    w, h = film.w, film.h
  else
    local page = math.floor(i / a.perPage) + 1
    local cell = i % a.perPage
    tex = screen:sourceTexture(a.pages[page])
    sx, sy = cell % a.cols * w, math.floor(cell / a.cols) * h
  end
  if clip then
    local u = math.max(0, (clip.x - left) / k)
    local v = math.max(0, (clip.y - top) / k)
    local right = math.min(w, (clip.x + clip.size - left) / k)
    local bottom = math.min(h, (clip.y + clip.size - top) / k)
    if u >= right or v >= bottom then
      if screen.nodes[id] then
        screen.nodes[id].go:SetActive(false)
      end
      return
    end
    sx, sy = sx + (mirror and w - right or u), sy + v
    left, top, w, h = left + u * k, top + v * k, right - u, bottom - v
  end
  screen:image(id, tex, left, top, w * k, h * k, sx, sy, w, h, mirror, premultiplied)
end

return Film
