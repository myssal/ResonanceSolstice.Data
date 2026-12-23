local Data = require("BSTower/Data")
local Json = require("vendor/json")
local Network = {}
Network.__index = Network
local localActivity = "local-bstower"

local function account()
  local user = PlayerData and PlayerData.GetUserInfo and PlayerData:GetUserInfo()
  return (not user or not user.uid) and PlayerData and PlayerData.uid
end

function Network:openLocalTransport()
  local app = CS.UnityEngine.Application
  assert(app.isEditor, "Local BSTower requires the Editor")
  local path, bridge
  if self.mainGame then
    local server = CS.BSTowerLocalServer
    path = server.MainGameSession(app.dataPath)
    bridge = server.Tools(app.dataPath) .. "/editor-bridge.lua"
  else
    path, bridge = previewSessionPath, previewBridgePath
  end
  local source = CS.System.IO.File.ReadAllText(bridge)
  local connect = assert(load(source, "@BSTower/editor-bridge.lua", "t"))()
  return connect(path)
end

function Network.new(activityId, data)
  local app = CS.UnityEngine.Application
  if activityId == localActivity then
    assert(app.isEditor and previewSessionPath and previewBridgePath, "Preview requires its own VM")
    return setmetatable({editorLocal = true}, Network)
  end
  if app.isEditor and tonumber(activityId) == 86000462 then
    if CS.BSTowerLocalServer.UseLocalInMainGame == true then
      CS.UnityEngine.Debug.Log("[BSTower] \228\184\187\229\183\165\231\168\139\228\189\191\231\148\168\230\156\172\229\156\176\230\168\161\230\139\159\230\156\141\239\188\136MainGame\239\188\137\239\188\140\228\187\133\229\161\148\229\134\133\232\191\155\229\186\166\228\191\157\229\173\152\229\136\176\230\156\172\230\156\186\227\128\130")
      return setmetatable({editorLocal = true, mainGame = true}, Network)
    end
    CS.UnityEngine.Debug.Log("[BSTower] \228\184\187\229\183\165\231\168\139\228\189\191\231\148\168\233\161\185\231\155\174\230\156\141\229\138\161\229\153\168\239\188\136\229\189\147\229\137\141\231\153\187\229\189\149\230\156\141\239\188\137\239\188\140\232\175\187\229\143\150\232\180\166\229\143\183\228\186\145\230\161\163\227\128\130")
  end
  return require("BSTower/Cloud").new(activityId, data)
end

function Network:close()
  self.closed, self.starting = true, nil
  if self.transport then
    self.transport:close()
    self.transport = nil
  end
end

function Network:update()
  local job = self.starting
  if not job or self.closed then
    return
  end
  local ok, ready = pcall(function()
    return CS.BSTowerLocalServer.MainGameReady()
  end)
  if ok and not ready and CS.UnityEngine.Time.realtimeSinceStartup < job.deadline then
    return
  end
  self.starting = nil
  if ok and ready then
    return job.connect()
  end
  CS.UnityEngine.Debug.LogError("[BSTower] \230\156\172\229\156\176\230\168\161\230\139\159\230\156\141\229\144\175\229\138\168\229\164\177\232\180\165\230\136\150\232\182\133\230\151\182\239\188\140\232\175\183\230\163\128\230\159\165 MainGame/playground-service.log\227\128\130")
  job.failed()
end

local function send(self, method, args, onResult, onError, deferSnapshot)
  if self.closed then
    return
  end
  local uid = account()
  
  local function failed(record)
    if self.closed then
      return
    end
    if self.transport then
      self.transport:close()
      self.transport = nil
    end
    onError("transport", record)
  end
  
  local function receive(response)
    if self.closed then
      return
    end
    if account() ~= uid then
      return onError("accountChanged")
    end
    local record = type(response) == "table" and response.bstower
    if type(record) ~= "table" then
      return onError("invalidReply")
    end
    if method ~= "info" and (record.status == "saved" or record.status == "ready") and (record.requestId ~= args.requestId or record.revision ~= args.baseRevision + 1 or method == "checkpoint" and record.runId ~= args.runId) then
      return onError("invalidReply")
    end
    if record.status == "ready" then
      if type(record.snapshotJson) ~= "string" then
        return onError("invalidReply")
      end
      
      local function decoded(ok, run)
        if account() ~= uid then
          return onError("accountChanged")
        end
        if not ok or type(run) ~= "table" or type(run.seed) ~= "number" or run.seed ~= record.seed or Data.jsonType(run.floors) ~= "array" or #run.floors ~= 27 and #run.floors ~= 28 and #run.floors ~= 30 or type(run.floor) ~= "number" or run.floor % 1 ~= 0 or run.floor < 0 or run.floor >= #run.floors then
          return onError("invalidReply")
        end
        record.snapshot = run
        if record.profileJson then
          local valid, profile = pcall(Data.decode, record.profileJson)
          if not valid or Data.jsonType(profile) ~= "object" then
            return onError("invalidReply")
          end
          record.profile = profile
        end
        onResult(record)
      end
      
      if deferSnapshot then
        return deferSnapshot(record.snapshotJson, decoded)
      end
      return decoded(pcall(Data.decode, record.snapshotJson))
    elseif record.status ~= "empty" and record.status ~= "unavailable" and record.status ~= "incompatible" and record.status ~= "saved" then
      return onError(record.status or "invalidReply", record)
    end
    onResult(record)
  end
  
  local function connect()
    if self.closed then
      return
    end
    if account() ~= uid then
      return onError("accountChanged")
    end
    if not self.transport then
      local ok, transport = pcall(self.openLocalTransport, self)
      if not ok or not transport then
        CS.UnityEngine.Debug.LogError("[BSTower] \230\156\172\229\156\176\230\168\161\230\139\159\230\156\141\228\188\154\232\175\157\228\184\141\229\143\175\231\148\168\239\188\140\232\175\183\233\135\141\232\175\149\227\128\130")
        return failed()
      end
      self.transport = transport
    end
    args.activityId = localActivity
    self.transport:send("bstower." .. method, args, receive, failed)
  end
  
  if not self.mainGame or self.transport then
    return connect()
  end
  if self.starting then
    return onError("busy")
  end
  local ok = pcall(function()
    CS.BSTowerLocalServer.StartMainGame(CS.UnityEngine.Application.dataPath)
  end)
  if not ok then
    CS.UnityEngine.Debug.LogError("[BSTower] \230\151\160\230\179\149\229\144\175\229\138\168\230\156\172\229\156\176\230\168\161\230\139\159\230\156\141\239\188\140\232\175\183\230\163\128\230\159\165\231\188\150\232\190\145\229\153\168\231\188\150\232\175\145\231\187\147\230\158\156\227\128\130")
    return failed()
  end
  self.starting = {
    connect = connect,
    failed = failed,
    deadline = CS.UnityEngine.Time.realtimeSinceStartup + 65
  }
end

function Network:info(onResult, onError, knownConfigVersion, deferSnapshot)
  local args = {}
  if type(knownConfigVersion) == "string" then
    args.knownConfigVersion = knownConfigVersion
  end
  send(self, "info", args, onResult, onError, deferSnapshot)
end

function Network:start(requestId, previousRunId, baseRevision, difficulty, onResult, onError)
  send(self, "start", {
    requestId = requestId,
    runId = previousRunId or "",
    baseRevision = baseRevision,
    difficulty = difficulty
  }, onResult, onError)
end

function Network:checkpoint(requestId, runId, baseRevision, actions, onResult, onError)
  local ok, encoded = pcall(Json.encode, actions)
  if not ok then
    return onError("invalidActions")
  end
  send(self, "checkpoint", {
    requestId = requestId,
    runId = runId,
    baseRevision = baseRevision,
    actionsJson = encoded
  }, onResult, onError)
end

return Network
