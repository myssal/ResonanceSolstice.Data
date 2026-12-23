local C = require("BSTower/CloudCodec")
local H = require("BSTower/CloudHttp")
local Data = require("BSTower/Data")
local Cloud = {}
Cloud.__index = Cloud

local function now()
  return CS.UnityEngine.Time.realtimeSinceStartup
end

local function id()
  return CS.System.Guid.NewGuid():ToString("N")
end

local function tip(msg)
  if CommonTips then
    CommonTips.OpenTips(msg, true)
  end
end

local function unsaved()
  tip("\229\134\172\228\185\139\229\161\148\229\173\152\230\161\163\231\148\159\230\136\144\229\164\177\232\180\165\239\188\140\229\189\147\229\137\141\232\191\155\229\186\166\229\176\154\230\156\170\228\191\157\229\173\152\227\128\130")
end

local function fields(s)
  return {
    floor = s.floor,
    pos = s.pos
  }
end

local reading = setmetatable({}, {__mode = "k"})

local function confirmedRevision(self, revision)
  if type(revision) ~= "number" then
    return
  end
  for other, minimum in pairs(reading) do
    if other.key == self.key and minimum < revision then
      reading[other] = revision
    end
  end
end

function Cloud:staleInfo(doc)
  local minimum = reading[self]
  local start = self.pendingStart
  if start and doc.status ~= "ready" and minimum > start.baseRevision then
    return true
  end
  if start and doc.status == "ready" and (doc.requestId ~= start.requestId or doc.revision ~= start.baseRevision + 1 or type(doc.runId) ~= "string" or doc.runId == "" or doc.runId == start.runId) then
    return true
  end
  return minimum and 0 < minimum and (doc.status == "empty" or doc.status == "ready" and (type(doc.revision) ~= "number" or minimum > doc.revision))
end

function Cloud.new(activityId, data)
  local owner = assert(H.account(), "BSTower needs an authenticated account")
  local self = setmetatable({
    activityId = tostring(activityId),
    data = data,
    owner = owner,
    key = "BSTower.pending." .. owner .. "." .. activityId,
    queue = {},
    rooms = {},
    base = {},
    last = now()
  }, Cloud)
  Cloud.bindRules(self, data)
  return self
end

function Cloud:bindRules(data)
  self.data = data
  local rules = require("BSTower/CombatRules")(data)
  self.treasure = require("BSTower/CombatTreasure")(data.config, rules, require("BSTower/CombatVitality")(data.config, rules))
  self.combat = require("BSTower/Combat").new(data)
end

function Cloud:send(method, args, callback)
  if self.closed or self.owner ~= H.account() then
    return callback({
      status = "accountChanged"
    })
  end
  local raw = C.encode(args)
  local limit = ({
    info = 256,
    start = 512,
    position = 256
  })[method] or (args.reason == "exit" or args.reason == "finish" or args.reason == "collect") and 32768 or 8192
  if limit < #raw then
    return callback({status = "tooLarge"})
  end
  local delivered = false
  local ok, err = pcall(H.send, self, method, raw, function(result)
    if self.closed or delivered then
      return
    end
    delivered = true
    if self.owner ~= H.account() then
      result = {
        status = "accountChanged"
      }
    end
    if result and result.status == "configInvalid" then
      result = {
        status = "incompatible"
      }
    end
    callback(result or {status = "transport"})
  end)
  if not ok then
    if delivered then
      error(err, 0)
    end
    delivered = true
    H.cancel(self)
    print("BSTower request failed", method, tostring(err))
    callback({status = "transport"})
  end
end

function Cloud:present()
  local s = self.run
  return {
    status = "ready",
    canStart = true,
    revision = self.sequence,
    runId = self.runId,
    seed = s.seed,
    startClarityCost = self.startClarityCost,
    profile = self.profile,
    snapshot = s
  }
end

local function journalReplaced(self)
  if self.replaced then
    return true
  end
  local raw = CS.UnityEngine.PlayerPrefs.GetString(self.key, "")
  if raw ~= (self.journalRaw or "") then
    self.replaced = true
  end
  return self.replaced
end

local function writePending(self)
  if journalReplaced(self) then
    return
  end
  local prefs = CS.UnityEngine.PlayerPrefs
  local jobs = self.queue
  if self.draft then
    jobs = {}
    for i, job in ipairs(self.queue) do
      jobs[i] = job
    end
    jobs[#jobs + 1] = self.draft
  end
  if #jobs == 0 then
    if not self.conflicted and prefs.HasKey(self.key) then
      prefs.DeleteKey(self.key)
      self.journalRaw = nil
      prefs.Save()
    end
    return
  end
  local raw = C.encode({
    runId = self.runId,
    requests = jobs
  })
  prefs.SetString(self.key, raw)
  self.journalRaw = raw
  if self.recover then
    self.replayJournal.raw = raw
  end
  prefs.Save()
end

function Cloud:stash()
  if not self.run then
    return
  end
  local ok = pcall(writePending, self)
  self.localSaveFailed = not ok and (#self.queue > 0 or self.draft ~= nil) or nil
  if not ok then
    print("BSTower pending save storage unavailable")
  end
end

function Cloud:rememberArrival()
  local list = self.profile.sanctumArrivals or C.list()
  self.profile.sanctumArrivals = list
  for _, tier in ipairs(list) do
    if tier == self.run.difficulty then
      return
    end
  end
  list[#list + 1] = self.run.difficulty
end

local function rememberWalk(self, s)
  self.savedSteps, self.savedElapsed = s.steps or 0, s.playTimeMs or 0
  local facing = s.facing or {}
  self.savedX, self.savedY = facing[1], facing[2]
end

local function rememberGuide(self)
  local s = self.run
  if s.openingPage ~= nil or s.difficulty ~= self.data.catalog.rules.difficultyIds[1] then
    return
  end
  local seeds = self.profile.guideSeeds or C.list()
  if #seeds < 2 and seeds[1] ~= s.seed then
    seeds[#seeds + 1] = s.seed
    self.profile.guideSeeds = seeds
  end
end

function Cloud:install(doc, patch)
  self.run, self.rooms = C.restore(self.data, doc, patch)
  self.conflicted, self.draft, self.localSaveFailed = nil, nil, nil
  self.profile = patch.profile or C.dict()
  self.profile.observerOffset = doc.observerOffset
  if patch.hero then
    rememberGuide(self)
  end
  local f = self.run.floors[#self.run.floors]
  if f.arrivedByTrain then
    self:rememberArrival()
  end
  self.runId, self.rev, self.sequence = doc.runId, doc.revision, doc.revision
  self.base, self.last = {}, now()
  self.savedFloor, self.savedPos = self.run.floor, self.run.pos
  rememberWalk(self, self.run)
  for _, key in ipairs({
    "hero",
    "inventory",
    "events",
    "battle",
    "rng"
  }) do
    if patch[key] ~= nil then
      self.base[key] = C.encode(patch[key])
    end
  end
  for n, room in pairs(patch.floors or {}) do
    self.base[tonumber(n)] = C.encode(room)
  end
  self.base.ending = patch.ending == "lastSquare"
  local migrated = next(self.rooms) ~= nil
  self.dirty, self.changed, self.urgent, self.failed = migrated, migrated, migrated, nil
end

function Cloud:prepare(doc, patch, loaded, fail)
  local function start()
    self:install(doc, patch)
  end
  
  self.build = {
    co = coroutine.create(start),
    loaded = loaded,
    failed = fail
  }
  if CS.UnityEngine.Time.frameCount ~= nil then
    function self.build.yieldBuild()
      if os.clock() >= self.deadline then
        coroutine.yield()
      end
    end
  end
  self:stepBuild()
end

function Cloud:stepBuild()
  local job = self.build
  local previous = self.data.yieldBuild
  self.data.yieldBuild = job.yieldBuild
  self.deadline = os.clock() + 0.005
  local success, err = coroutine.resume(job.co)
  self.data.yieldBuild = previous
  if success and coroutine.status(job.co) ~= "dead" then
    return
  end
  self.build = nil
  if not success then
    print("BSTower map restore", err)
    return job.failed("incompatible")
  end
  if H.account() ~= self.owner then
    return job.failed("accountChanged")
  end
  job.loaded()
end

local function pendingWrites(raw, doc)
  local parsed, pending = pcall(Data.decode, raw)
  if not parsed or type(pending) ~= "table" or pending.runId ~= doc.runId then
    return
  end
  local jobs = pending.requests
  if type(jobs) ~= "table" or #jobs == 0 then
    return
  end
  local expected
  for _, job in ipairs(jobs) do
    if type(job) ~= "table" or job.method ~= "advance" and job.method ~= "checkpoint" and job.method ~= "position" then
      return
    end
    local args = job.args
    if type(args) ~= "table" or type(args.requestId) ~= "string" or args.runId ~= doc.runId then
      return
    end
    local base = args.baseRevision
    if type(base) ~= "number" or expected and base ~= expected or not expected and base ~= doc.revision and base + 1 ~= doc.revision then
      return
    end
    expected = base + 1
  end
  return jobs
end

function Cloud:info(ok, fail, retried)
  if self.closed or self.owner ~= H.account() then
    return fail("accountChanged")
  end
  if self.pendingStart then
    return fail("busy")
  end
  if self.run and not self.refresh then
    return ok(self:present())
  end
  if self.request or self.build or self.recover then
    return fail("busy")
  end
  self.refresh = true
  local read, issued = pcall(CS.UnityEngine.PlayerPrefs.GetString, self.key, "")
  if not read then
    return fail("transport")
  end
  reading[self] = math.max(reading[self] or 0, self.rev or 0)
  
  local function currentJournal(doc)
    local success, raw = pcall(CS.UnityEngine.PlayerPrefs.GetString, self.key, "")
    if success and raw == issued and not self:staleInfo(doc) then
      reading[self] = nil
      return true
    end
    self.run = nil
    if success and not retried then
      self:info(ok, fail, true)
    else
      fail("transport")
    end
    return false
  end
  
  self:send("info", {
    activityId = self.activityId
  }, function(doc)
    local replay = self.replayJournal
    if replay and replay.revision and (doc.status == "empty" or doc.status == "ready" and replay.runId == doc.runId and (type(doc.revision) ~= "number" or doc.revision < replay.revision)) then
      return fail("transport")
    end
    if doc.status == "empty" or doc.status == "ready" then
      if self:staleInfo(doc) then
        return currentJournal(doc)
      end
      local cost = doc.startClarityCost
      if type(cost) ~= "number" or cost <= 0 or cost % 1 ~= 0 then
        return fail("incompatible")
      end
      self.startClarityCost = cost
    end
    if doc.status == "empty" then
      if not currentJournal(doc) then
        return
      end
      if self.rev then
        return fail("transport")
      end
      if issued ~= "" and not retried then
        return self:info(ok, fail, true)
      end
      self.journalRaw = issued
      return ok(doc)
    end
    if doc.status == "unavailable" or doc.status == "incompatible" then
      return ok(doc)
    end
    if doc.status ~= "ready" then
      return fail(doc.status)
    end
    local valid, patch = pcall(C.unpack, doc.progress)
    if not valid then
      return ok({
        status = "incompatible"
      })
    end
    confirmedRevision(self, doc.revision)
    self:prepare(doc, patch, function()
      if not currentJournal(doc) then
        return
      end
      local raw = issued
      self.queue, self.nextRecovery = {}, nil
      local confirmed = replay and replay.revision and replay.runId == doc.runId and replay.raw == raw
      self.journalRaw = raw
      self.replayJournal = nil
      if raw ~= "" and not confirmed and not self.conflicted then
        local jobs = pendingWrites(raw, doc)
        if jobs then
          self.failed = nil
          self.queue = jobs
          self.replayJournal = {
            runId = doc.runId,
            raw = raw
          }
          
          function self.recover(success, denied, archived)
            if success then
              self.replayJournal.revision = self.rev
            else
              self.replayJournal = nil
            end
            if self.conflicted then
              self.failed = nil
            end
            if not success and not archived then
              self.refresh = true
              return fail(denied or "transport")
            end
            self.run = nil
            self:info(ok, fail)
          end
          
          return self:pump()
        end
        local archived = self:conflict("\230\156\172\230\156\186\229\190\133\228\188\160\232\174\176\229\189\149\228\184\142\228\186\145\230\161\163\228\184\141\229\140\185\233\133\141\239\188\140\229\183\178\229\143\166\229\173\152\229\137\175\230\156\172\227\128\130\230\156\172\230\172\161\228\189\191\231\148\168\228\186\145\231\171\175\232\191\155\229\186\166\227\128\130")
        self.conflicted = nil
        if not archived then
          self.run = nil
          return fail("transport")
        end
      end
      self.refresh = nil
      ok(self:present())
    end, fail)
  end)
end

local function retireReplaced(self, startFailure)
  local read, replaced = pcall(journalReplaced, self)
  if not read then
    if not startFailure then
      return false
    end
    startFailure("transport")
    return true
  end
  if not replaced then
    return false
  end
  self:close()
  self.run, self.nextRecovery = nil, nil
  local continuation = self.recover or self.waiting
  self.recover, self.waiting = nil, nil
  if continuation then
    continuation(false, "unavailable")
  elseif startFailure then
    startFailure("unavailable")
  else
    self.pendingStatus = "unavailable"
  end
  return true
end

local function archivePending(self)
  local prefs = CS.UnityEngine.PlayerPrefs
  assert(not journalReplaced(self))
  if prefs.HasKey(self.key) then
    prefs.SetString(self.key .. ".conflict", self.journalRaw)
    prefs.Save()
    prefs.DeleteKey(self.key)
    self.journalRaw = nil
    prefs.Save()
  end
end

function Cloud:start(requestId, runId, _, difficulty, ok, fail)
  if self.closed or self.owner ~= H.account() then
    return fail("accountChanged")
  end
  if self.pendingStart or self.waiting or self.build or self.recover or self.request and #self.queue == 0 then
    return fail("busy")
  end
  if not self.startClarityCost then
    return fail("incompatible")
  end
  if self.request or #self.queue > 0 or self.dirty then
    self:flush("exit", function(success, denied)
      if denied then
        return fail(denied)
      end
      if success then
        return self:start(requestId, runId, 0, difficulty, ok, fail)
      end
      fail(self.conflicted and "conflict" or "transport")
    end)
    return
  end
  if retireReplaced(self, fail) then
    return
  end
  if not self.run and self.journalRaw and self.journalRaw ~= "" and not pcall(archivePending, self) then
    unsaved()
    return fail("transport")
  end
  local args = {
    activityId = self.activityId,
    requestId = requestId,
    runId = runId or "",
    baseRevision = self.rev or 0,
    difficulty = difficulty,
    startClarityCost = self.startClarityCost
  }
  self.pendingStart, self.refresh = args, true
  reading[self] = math.max(reading[self] or 0, args.baseRevision)
  
  local function failed(reason)
    self.pendingStart = nil
    if reason == "insufficientClarity" then
      self.refresh = nil
    end
    if reason ~= "conflict" then
      reading[self] = nil
    end
    fail(reason)
  end
  
  local function current(doc)
    local read, raw = pcall(CS.UnityEngine.PlayerPrefs.GetString, self.key, "")
    if read and raw == (self.journalRaw or "") and not self:staleInfo(doc) then
      return true
    end
    self.run = nil
    failed("conflict")
    return false
  end
  
  self:send("start", args, function(doc)
    if doc.status ~= "ready" then
      if (doc.status == "transport" or doc.status == "insufficientClarity") and self:staleInfo(doc) then
        return failed("conflict")
      end
      return failed(doc.status)
    end
    if not current(doc) then
      return
    end
    if doc.spentClarity ~= self.startClarityCost then
      return failed("incompatible")
    end
    confirmedRevision(self, doc.revision)
    doc.difficulty = difficulty
    local profile = self.profile or C.dict()
    if doc.observerSouls then
      profile.observerSouls = doc.observerSouls
    end
    if doc.observerPastEarnings then
      profile.observerPastEarnings = doc.observerPastEarnings
    end
    if self.run then
      profile.outsiderGifts = self.run.outsiderGifts
      C.carryUnlocks(self.run, profile)
    end
    self:prepare(doc, {profile = profile}, function()
      if not current(doc) then
        return
      end
      self.pendingStart, self.refresh, reading[self] = nil, nil, nil
      ok(self:present())
    end, failed)
  end)
end

function Cloud:conflict(message)
  local archived = pcall(archivePending, self)
  self.queue, self.draft, self.nextRecovery = {}, nil, nil
  self.conflicted = true
  if not archived or self.localSaveFailed then
    unsaved()
    return false
  end
  tip(message or "\229\134\172\228\185\139\229\161\148\228\186\145\230\161\163\229\183\178\230\155\180\230\150\176\227\128\130\230\156\172\230\156\186\230\156\170\231\161\174\232\174\164\232\191\155\229\186\166\229\183\178\229\141\149\231\139\172\228\191\157\231\149\153\239\188\140\232\175\183\233\135\141\230\150\176\232\191\155\229\133\165\232\175\187\229\143\150\228\186\145\230\161\163\227\128\130")
  return true
end

local rejected = {
  invalidRequest = true,
  invalidProgress = true,
  invalidPosition = true,
  invalidFloor = true,
  lessonRequired = true,
  gateClosed = true,
  missingLanding = true,
  invalidPayload = true,
  tooLarge = true,
  noRun = true
}
local admissionLost = {
  accountChanged = "unavailable",
  unavailable = "unavailable",
  incompatible = "incompatible"
}

local function sendQueued(self, job, done)
  local a = job.args
  if not job.legacyReason then
    return self:send(job.method, a, done)
  end
  
  local function submit(offset)
    if offset == nil then
      a.reason = job.legacyReason
    end
    job.legacyReason = nil
    self:stash()
    if not retireReplaced(self) then
      self:send(job.method, a, done)
    end
  end
  
  if self.profile.observerOffset ~= nil then
    return submit(self.profile.observerOffset)
  end
  self:send("info", {
    activityId = self.activityId,
    knownRunId = a.runId,
    knownRevision = a.baseRevision
  }, function(doc)
    if retireReplaced(self) then
      return
    end
    if doc.status ~= "unchanged" and doc.status ~= "ready" then
      return done({
        status = admissionLost[doc.status] and doc.status or "transport"
      })
    end
    if type(doc.revision) ~= "number" or doc.revision < a.baseRevision or doc.observerOffset ~= nil and type(doc.observerOffset) ~= "number" then
      return done({status = "transport"})
    end
    if doc.runId ~= a.runId or doc.revision ~= a.baseRevision then
      return done({status = "conflict"})
    end
    submit(doc.observerOffset)
  end)
end

function Cloud:pump()
  if self.closed or self.request or self.failed or self.nextRecovery then
    return
  end
  if retireReplaced(self) then
    return
  end
  local job = self.queue[1]
  if not job then
    self:stash()
    local continuation = self.recover or self.waiting
    self.recover, self.waiting = nil, nil
    local gain = self.exitGain
    self.exitGain = nil
    if continuation then
      continuation(true, nil, nil, gain)
    end
    return
  end
  local a = job.args
  sendQueued(self, job, function(reply)
    if retireReplaced(self) then
      return
    end
    if a.reason == "collect" and reply.status == "saved" and (type(reply.observerGain) ~= "number" or reply.observerGain < 0 or reply.observerGain % 1 ~= 0) then
      reply = {status = "transport"}
    end
    if reply.status ~= "saved" or reply.requestId ~= a.requestId or reply.revision ~= a.baseRevision + 1 then
      self.failed = reply.status
      self:stash()
      local denied, archived = admissionLost[reply.status]
      if denied then
        self:close()
        self.run, self.nextRecovery = nil, nil
        if not self.recover and not self.waiting then
          self.pendingStatus = denied
        end
      elseif reply.status == "conflict" or reply.status == "requestIdReused" or rejected[reply.status] then
        if self.dirty then
          self:enqueue("exit")
        end
        archived = self:conflict(rejected[reply.status] and "\229\134\172\228\185\139\229\161\148\229\173\152\230\161\163\230\160\161\233\170\140\230\156\170\233\128\154\232\191\135\227\128\130\229\183\178\229\143\166\229\173\152\230\156\172\230\156\186\229\137\175\230\156\172\239\188\140\232\175\183\233\135\141\230\150\176\232\191\155\229\133\165\232\175\187\229\143\150\228\186\145\230\161\163\227\128\130" or nil)
        self.refresh = true
        self.run = nil
      elseif self.localSaveFailed then
        unsaved()
      elseif not self.waiting then
        tip("\229\134\172\228\185\139\229\161\148\232\191\155\229\186\166\230\154\130\230\156\170\229\144\140\230\173\165\239\188\140\233\128\128\229\135\186\230\151\182\229\143\175\233\135\141\232\175\149\227\128\130")
      end
      local continuation = self.recover or self.waiting
      self.recover, self.waiting = nil, nil
      if continuation then
        continuation(false, denied, archived)
      end
      return
    end
    self.rev = reply.revision
    confirmedRevision(self, self.rev)
    if reply.clearedDifficulties then
      self.profile.clearedDifficulties = reply.clearedDifficulties
    end
    if reply.bestClearMs then
      self.profile.bestClearMs = reply.bestClearMs
    end
    if reply.observerSouls then
      self.profile.observerSouls = reply.observerSouls
    end
    if reply.observerFirstClears then
      self.profile.observerFirstClears = reply.observerFirstClears
    end
    if reply.observerOffset ~= nil then
      self.profile.observerOffset = reply.observerOffset
    end
    if a.reason == "collect" then
      self.exitGain = reply.observerGain
    end
    table.remove(self.queue, 1)
    if 0 < #self.queue then
      self:stash()
    end
    if 0 < #self.queue and (self.recover or 1 < #self.queue) then
      self.nextRecovery = now() + 2
    else
      self:pump()
    end
  end)
end

function Cloud:enqueue(reason, localOnly)
  local s = self.run
  if not s or self.recover or self.build then
    return
  end
  if reason == "collect" then
    for _, job in ipairs(self.queue) do
      if job.args.reason == "collect" then
        return
      end
    end
  end
  local facing = s.facing or {}
  local walked = (s.steps or 0) ~= self.savedSteps or facing[1] ~= self.savedX or facing[2] ~= self.savedY
  local saveTime = reason == "exit" or reason == "collect" or self.draft and self.draft.method == "checkpoint"
  local timed = saveTime and (s.playTimeMs or 0) > self.savedElapsed
  if not self.dirty and not walked and not timed and reason ~= "collect" then
    return
  end
  local a = {
    requestId = id(),
    baseRevision = self.rev + #self.queue,
    runId = self.runId
  }
  local method, legacyReason = "position"
  local moved = self.savedFloor ~= s.floor or self.savedPos ~= s.pos
  if self.changed or walked or timed or reason == "advance" or reason == "finish" or reason == "collect" then
    local patch, updates = C.capture(s, self.rooms, self.base)
    local profile = C.copy(self.profile)
    local additions = C.collect(s, profile)
    if next(additions) then
      patch.profile = additions
    end
    if reason == "advance" then
      method = "advance"
      a.floor, a.pos = s.floor, s.pos
    else
      method = "checkpoint"
      a.reason = reason ~= "collect" and patch.ending and "finish" or reason
      if reason == "collect" and self.profile.observerOffset == nil then
        legacyReason = patch.ending and "finish" or "exit"
      end
      if moved then
        a.location = fields(s)
      end
    end
    a.delta = C.pack(C.encode(patch))
    if not localOnly then
      rememberWalk(self, s)
      for key, v in pairs(profile) do
        self.profile[key] = v
      end
      rememberGuide(self)
      for k, v in pairs(updates) do
        self.base[k] = v
      end
    end
  elseif moved then
    a.floor, a.pos = s.floor, s.pos
  else
    self.dirty, self.urgent = nil, nil
    if self.draft then
      self.draft = nil
      self:stash()
    end
    return
  end
  if localOnly then
    self.draft = {method = method, args = a}
    self:stash()
    return
  end
  self.draft = nil
  self.queue[#self.queue + 1] = {
    method = method,
    args = a,
    legacyReason = legacyReason
  }
  self.rooms, self.dirty, self.changed, self.urgent = {}, nil, nil, nil
  self.savedFloor, self.savedPos = s.floor, s.pos
  self.last = now()
  self:stash()
end

function Cloud:pendingFinish()
  for _, job in ipairs(self.queue) do
    if job.args.reason == "finish" then
      return true
    end
  end
  return false
end

function Cloud:flush(reason, done)
  if self.pendingStart then
    if done then
      done(false, "busy")
    end
    return
  end
  if self.closed then
    if done then
      done(false, admissionLost[self.failed] or "unavailable")
    end
    return
  end
  if self.conflicted and self.failed then
    if done then
      done(false)
    end
    return
  end
  if done then
    self.waiting = done
    self.failed = nil
  end
  local success, err = pcall(self.enqueue, self, reason)
  if not success then
    self.failed = "encodeError"
    self.waiting = nil
    print("BSTower save encoding error", tostring(err))
    unsaved()
    if done then
      done(false)
    end
    return
  end
  self:pump()
end

function Cloud:rememberLocal(clockMs)
  if not self.run or self.closed or self.replaced or self.conflicted or self.refresh or self.build or self.recover then
    return
  end
  if clockMs then
    self.run.playTimeMs = math.max(self.run.playTimeMs or 0, math.floor(clockMs))
  end
  local ok, err = pcall(self.enqueue, self, "exit", true)
  if not ok then
    self.localSaveFailed = true
    print("BSTower local recovery write failed", tostring(err))
  end
end

function Cloud:mark(oldFloor, changed, trigger)
  local s = self.run
  if s.floors[s.floor + 1].arrivedByTrain then
    self:rememberArrival()
  end
  self.dirty = true
  if changed then
    self.changed = true
    self.rooms[oldFloor] = true
    self.rooms[s.floor] = true
  end
  if s.floor > (s.deepest or 0) then
    s.deepest = s.floor
    self.rooms[oldFloor], self.rooms[s.floor] = true, true
    self:flush("advance")
  elseif s.ending == "lastSquare" and not self.base.ending then
    self:flush("finish")
  else
    if trigger or oldFloor ~= s.floor then
      self.urgent = true
    end
    if changed or oldFloor ~= s.floor then
      self:rememberLocal()
    end
  end
end

function Cloud:update(session)
  if self.pendingStatus then
    local status = self.pendingStatus
    self.pendingStatus = nil
    session:apply({status = status})
    return
  end
  if self.closed then
    return
  end
  if self.replaced or self.owner ~= H.account() then
    self:close()
    self.run, self.waiting, self.recover, self.nextRecovery = nil, nil, nil, nil
    session:apply({
      status = "unavailable"
    })
    return
  end
  if self.build then
    self:stepBuild()
    return
  end
  if self.nextRecovery and now() >= self.nextRecovery then
    self.nextRecovery = nil
    self:pump()
  end
  if self.refresh and not self.run and not self.request and self.conflicted and self.failed and not session.busy then
    self.failed = nil
    session:load()
    return
  end
  if self.run and not self.refresh and self.dirty and not self.failed and not self.request and (self.localSaveFailed or now() - self.last >= (self.urgent and 60 or 120)) then
    self.run.playTimeMs = math.max(self.run.playTimeMs or 0, math.floor(session.clockMs or 0))
    self:flush("auto")
  end
end

function Cloud:close()
  if self.closed then
    return
  end
  self.closed = true
  reading[self], self.pendingStart = nil, nil
  self.build = nil
  H.cancel(self)
  if self.run and not self.replaced and not self.conflicted and not self.refresh then
    self:enqueue("exit")
  end
end

function Cloud:checkpoint(_, run, sequence, actions, ok, fail, sourceWorld)
  if self.closed or self.owner ~= H.account() then
    return fail("accountChanged")
  end
  return Cloud.applyActions(self, run, sequence, actions, ok, fail, sourceWorld)
end

function Cloud:applyActions(run, sequence, actions, ok, fail, sourceWorld)
  if not (not self.refresh and self.run) or self.runId ~= run or self.sequence ~= sequence then
    return fail("conflict")
  end
  local k = actions[1].kind
  local prev = self.run
  local score
  local arrange = k == "swapOrbs" or k == "sortOrbs"
  if k ~= "move" and not arrange then
    local success, state, result = pcall(require("BSTower/RunActions").apply, self, prev, actions, sourceWorld)
    if not success then
      print("BSTower local action failed", k, tostring(state))
      return fail("unsupportedAction")
    end
    self.run, score = state, result
  elseif actions[#actions].kind == "journeyTime" then
    prev.playTimeMs = actions[#actions].totalMs
  end
  self.sequence = sequence + 1
  local response = {
    status = "saved",
    runId = run,
    revision = self.sequence,
    seed = self.run.seed,
    combatTurnsJson = score and C.encode({score}),
    playTimeMs = self.run.playTimeMs
  }
  if arrange then
    ok(response)
    if not self.closed and self.run == prev then
      self:mark(prev.floor, true)
    end
    return
  end
  if k ~= "move" then
    local changed = k ~= "campTravel" or self.run.floors[self.run.floor + 1].trainPage ~= nil or self.run.lievBarrier ~= prev.lievBarrier or self.run.lievWaiting ~= prev.lievWaiting or self.run.lievReunion ~= prev.lievReunion
    if k == "revive" or self.run.mabelLost ~= prev.mabelLost then
      for i, f in ipairs(self.run.floors) do
        if prev.floors[i] ~= f then
          self.rooms[i - 1] = true
        end
      end
    end
    self:mark(prev.floor, changed, prev.activeBattle and not self.run.activeBattle)
  end
  ok(response)
end

return Cloud
