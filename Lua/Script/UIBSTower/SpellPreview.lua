local Film = require("UIBSTower/CombatFilm")
local Data = require("BSTower/Data")
local ArtBank = require("BSTower/ArtBank")
local Actors = require("UIBSTower/EnemySprites")
local Shadows = require("UIBSTower/BoardShadows")
local U = CS.UnityEngine
local Preview = {}

function Preview.release(screen)
  local view = screen.spellPreview
  if not view then
    return
  end
  for _, id in ipairs(view.body) do
    screen:enemyContact(screen.nodes[id], 0)
  end
  if view.breathTexture then
    U.Object.Destroy(view.breathTexture)
  end
  view.layers:releaseLayers(screen)
  screen.spellPreview = nil
end

local function bookCues(screen, id)
  if not screen.spellCues then
    local read = xlua.get_generic_method(CS.ResManager, "GetRes")(typeof(U.TextAsset))
    local path = "BSTower/config/spell-preview.json"
    screen.spellCues = Data.decode(read(ResManager, path, screen.key, false).text)
    ResManager:UnloadRes(path, false, screen.key)
  end
  return assert(screen.spellCues[id], "Missing preview cues " .. id)
end

function Preview.warm(screen)
  if not screen.spellCues then
    bookCues(screen, screen.data.config.recipes[1].id)
  end
end

local function newView(screen, id, cue, target, reduced)
  local playback = require("UIBSTower/BattlePlayback")
  local layers = playback.layers(screen)
  local animated = target == "frostEye" and not screen.data.config.loot.sprites[target]
  local entry = assert(screen.bank:lookup(animated and "sheet" or "image", animated and "body-" .. target or "loot-" .. target), target)
  local view = {
    id = id,
    target = target,
    cue = cue,
    reduced = reduced,
    layers = layers,
    start = screen.clock or 0,
    body = {},
    entry = entry,
    animated = animated,
    shape = Actors.geometry(screen, target),
    ground = {},
    front = {}
  }
  for i, clip in ipairs(cue.clips) do
    if clip.floor then
      view.ground[#view.ground + 1] = {
        "SpellGround" .. i,
        clip.floor,
        clip
      }
    end
    view.front[i] = {
      "SpellCast" .. i,
      clip.name,
      clip
    }
  end
  local orb
  for _, clip in ipairs(cue.clips) do
    orb = clip.name:match("^orb%-(%a+)") or clip.name:match("^meteor%-cut%-(%a+)")
    if orb then
      break
    end
  end
  if orb then
    local spells = screen.data:combatAudio().spells
    local book = spells[id] or id == "spellblade" and spells.emberBolt
    local phrase = book and book.n1
    local first = phrase and phrase.markers[1]
    if first then
      view.cutAt = first.at
      view.cutKind = orb == "light" and "mend" or orb == "ice" and "frost" or nil
      local config = screen.data.config
      local swing = playback.swingStart(config, first.at)
      local hero = config.heroes[config.heroes.active]
      if not reduced then
        function view.lunge(t)
          return playback.lunge(hero, t - swing)
        end
      end
    end
  end
  layers.viewport = {}
  return view
end

local function reserve(screen, view)
  local function node(id)
    screen:node(id, "RawImage", 0, 0, 0, 0)
    
    screen.nodes[id].go:SetActive(false)
    view.layers.nodes[id] = "image"
  end
  
  node("SpellFloor")
  if view.cue.fieldAt then
    node("SpellFieldBack")
  end
  for _, layer in ipairs(view.ground) do
    node(layer[1])
  end
  node("SpellHeroShadow")
  node("SpellFoeShadow")
  if view.target == "deepOne" then
    node("SpellBreath")
  end
  for i in ipairs(view.entry.pages) do
    view.body[i] = "SpellFoe" .. i
    node(view.body[i])
  end
  node("SpellHero")
  if view.cutKind then
    node("SpellCutParticles")
  end
  if view.cue.burnAt then
    node("SpellBodyBurn")
  end
  if view.cue.fieldAt then
    node("SpellFieldFront")
  end
  for _, layer in ipairs(view.front) do
    node(layer[1])
  end
  if view.id == "awakening" then
    node("SpellAura")
  end
end

local function drawClips(screen, view, list, t)
  for _, layer in ipairs(list) do
    local id, name, c = layer[1], layer[2], layer[3]
    local x = c.anchor == "hero" and 144 or 288
    local age = t - c.at
    if c.caster or c.casterUntil and not name:match("^floor%-") and age < c.casterUntil then
      x = 216
    end
    if c.holdUntil and t < c.holdUntil then
      age = math.min(age, screen.combatBank[name] - 1)
    end
    if view.id == "banner" then
      local pulse = t - (3360 <= t and 3360 or 1940 <= t and 1940 or 520)
      screen:bannerCel(id, view.layers.viewport, 144, 96, false, list == view.front, t, t - 3950, pulse, view.reduced)
    elseif c["until"] and t >= c["until"] or not view.layers:frameAt(screen, id, name, age, x, 96, c.contacts, nil, nil, c.span and 2) then
      local go = screen.nodes[id].go
      if go.activeSelf then
        go:SetActive(false)
      end
    end
  end
end

local function enemy(screen, view, t, pose, k)
  local l = view.layers.viewport
  local entry, shape = view.entry, view.shape
  local sw, sh = entry.w / (view.animated and 48 or 1), entry.h
  local sx = view.animated and math.floor(t / 50) % 48 * sw or 0
  local dx, dy, w, h = shape[4], shape[5], shape[6], shape[7]
  if view.animated then
    dx, dy, w, h = -sw / 2, -72, sw, sh
  end
  local x, y = l.x + (288 + pose[3] + dx) * k, l.y + (130 + pose[4] + dy) * k
  if view.target == "deepOne" then
    screen:image("SpellBreath", Actors.breathing(view, t), x - 20 * k, y - 16 * k, 96 * k, 96 * k)
  end
  for _, id in ipairs(view.body) do
    local go = screen.nodes[id].go
    if 1 < #view.body and go.activeSelf then
      go:SetActive(false)
    end
  end
  ArtBank.draw(entry, sx, 0, sw, sh, x, y, w * k, h * k, false, function(i, path, px, py, pw, ph, u, v, uw, vh)
    local id = view.body[i]
    local tex = screen:sourceTexture(path)
    screen:image(id, tex, px, py, pw, ph, u * tex.width, (1 - v - vh) * tex.height, uw * tex.width, vh * tex.height)
    screen:enemyContact(screen.nodes[id], pose[5])
  end)
end

local function fireCel(screen, view, id, kind, t, contact, pose, front)
  if t < contact then
    screen.nodes[id].go:SetActive(false)
    return
  end
  local l = view.layers.viewport
  local k = l.size / 576
  screen:spellCel(id, kind, t, l.x + (288 + (pose and pose[3] or 0)) * k, l.y + (96 + (pose and pose[4] or 0)) * k, k, view.reduced, front)
end

local function paint(screen, view, ms)
  local cue = view.cue
  local t = view.reduced and cue.still or math.max(0, ms - view.start) % cue.duration
  local frame = math.floor(t * 60 / 1000 + 1.0E-7)
  if frame == view.frame then
    return
  end
  view.frame = frame
  local pose = cue.stillPose
  if not view.reduced then
    local n = view.pose or 1
    if frame < cue.indices[n] then
      n = 1
    end
    while cue.indices[n + 1] and frame >= cue.indices[n + 1] do
      n = n + 1
    end
    view.pose = n
    pose = cue.poses[n]
  end
  local camera = cue.camera
  local zoom = camera and camera[1] or 1
  local left = -(pose[1] + (camera and camera[2] or 0)) / zoom
  local top = -(pose[2] + (camera and camera[3] or 0)) / zoom
  local l, k = view.layers.viewport, view.scale * zoom
  l.x, l.y, l.size = view.x - left * k, view.y - top * k, 576 * k
  l.left, l.top, l.right, l.bottom = left, top, left + 432 / zoom, top + 192 / zoom
  local order, clip = screen.fixedOrder, screen.clipParent
  screen.fixedOrder, screen.clipParent = true, view.clip
  local floor = screen:spellFloor()
  local sx = (floor.width - 432) / 2 + (view.left - l.x) / k
  local sy = (floor.height - 192) / 2 + (view.top - l.y) / k
  screen:image("SpellFloor", floor, view.left, view.top, view.w, view.h, sx, sy, view.w / k, view.h / k)
  local field = cue.fieldAt and screen:spellFireKind(view.id)
  if cue.fieldAt then
    fireCel(screen, view, "SpellFieldBack", field, t, cue.fieldAt)
  end
  drawClips(screen, view, view.ground, t)
  local step = view.lunge and view.lunge(t) or 0
  Shadows.preview(screen, l, step)
  enemy(screen, view, t, pose, k)
  screen:image("SpellHero", screen:texture("grimmSide"), l.x + (112 + step) * k, l.y + 54 * k, 64 * k, 80 * k, 8, 44, 64, 80, true)
  if view.cutKind then
    local dt = t - view.cutAt
    if 0 <= dt and dt < 800 then
      screen:spellCel("SpellCutParticles", view.cutKind, dt, l.x + (144 + step) * k, l.y + 96 * k, k, view.reduced)
    else
      screen.nodes.SpellCutParticles.go:SetActive(false)
    end
  end
  if cue.burnAt then
    fireCel(screen, view, "SpellBodyBurn", "burn", t, cue.burnAt, pose)
  end
  if cue.fieldAt then
    fireCel(screen, view, "SpellFieldFront", field, t, cue.fieldAt, nil, true)
  end
  drawClips(screen, view, view.front, t)
  if view.id == "awakening" then
    if t > cue.duration * 0.62 then
      screen:spellCel("SpellAura", "gold", t, l.x + 144 * k, l.y + 96 * k, k, view.reduced)
    else
      screen.nodes.SpellAura.go:SetActive(false)
    end
  end
  screen.fixedOrder, screen.clipParent = order, clip
end

function Preview.draw(screen, session, bookId, x, y, w, h)
  local cue = bookCues(screen, bookId)
  local target = cue.target or session.world.state.floor == 0 and "deepOne" or "slime"
  local reduced = screen.popupReduced == true or (session.params or {}).reducedMotion == true
  local view = screen.spellPreview
  if not view or view.id ~= bookId or view.target ~= target or view.reduced ~= reduced then
    Preview.release(screen)
    view = newView(screen, bookId, cue, target, reduced)
    screen.spellPreview = view
  end
  local scale = math.min(w / 432, h / 192)
  view.left, view.top, view.w, view.h = x, y, w, h
  view.x, view.y, view.scale = x + (w - 432 * scale) / 2, y + (h - 192 * scale) / 2, scale
  view.clip, view.frame = screen.clipParent, nil
  reserve(screen, view)
  
  local function update(ms)
    if screen.spellPreview ~= view or view.paint ~= update then
      return
    end
    view.clock = ms
    paint(screen, view, ms)
  end
  
  view.paint = update
  if not reduced then
    screen.animations[#screen.animations + 1] = update
  end
  update(view.clock or screen.clock or 0)
end

function Preview.tick(screen, dt)
  local view = screen.spellPreview
  if view and not view.reduced then
    view.paint(view.clock + dt * 1000)
  end
end

function Preview.beginStudy(screen, session, recipe)
  if screen.popupReduced or (session.params or {}).reducedMotion then
    return
  end
  local style = recipe.category == "holyBooks" and "holyStudy" or "magicStudy"
  local path = Film.asset("BSTower/art/spell-fx/seq-study-" .. style .. ".bytes")
  local film = Film.openPath(path, screen.key)
  if not film then
    ResManager:UnloadRes(path, false, screen.key)
    return
  end
  local tex = U.Texture2D(film.w, film.h, U.TextureFormat.RGBA32, false)
  tex.filterMode = U.FilterMode.Point
  tex.wrapMode = U.TextureWrapMode.Clamp
  local span = session.data.config.pickupFx[style]
  local gains = (session.data.config.portSettings or {}).soundGains or session.data.catalog.portDefaults.soundGains
  session.sound:ui("fxBookStudy", gains["treasure-ui_learnedSpellPanel_fxBookStudy"], 2100 / span)
  return {
    film = film,
    texture = tex,
    path = path,
    span = span,
    age = 0
  }
end

function Preview.drawStudy(screen, study, seat)
  local l = screen.layout
  if not l then
    return
  end
  local k = l.size / 576
  local film = study.film
  local x = l.x + ((seat % 8 + 0.5) * 72 + film.x) * k
  local y = math.max(-4 * k, l.y + ((math.floor(seat / 8) + 0.5) * 72 - 96) * k) + (96 + film.y) * k
  screen:image("MirandaStudy", study.texture, x, y, film.w * k, film.h * k)
  
  local function paint()
    local index = math.min(film.count - 1, math.floor(study.age * film.count / study.span))
    film:upload(study.texture, index)
  end
  
  screen.animations[#screen.animations + 1] = paint
  paint()
end

function Preview.endStudy(screen, study)
  if not study then
    return
  end
  local node = screen.nodes.MirandaStudy
  if node then
    node.go:SetActive(false)
    node.graphic.texture = nil
  end
  study.film:closeReader()
  U.Object.Destroy(study.texture)
  ResManager:UnloadRes(study.path, false, screen.key)
end

return Preview
