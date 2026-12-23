local Json = require("vendor/json")
local Http = {}
local observerId = "11401339"

function Http.account()
  if not PlayerData or not PlayerData.ServerData then
    return
  end
  local u = PlayerData:GetUserInfo()
  local uid = u and u.uid or PlayerData.uid
  if uid == nil then
    return
  end
  return table.concat({
    tostring(PlayerData.platform),
    tostring(u and u.subarea or 1),
    tostring(uid)
  }, ".")
end

function Http.send(owner, method, payload, done)
  assert(not owner.request)
  
  local function observerStack()
    local items = PlayerData and PlayerData.ServerData and PlayerData.ServerData.items
    return items and items[observerId]
  end
  
  local initial = observerStack()
  local initialCount = initial and initial.num
  local fields = CS.System.Collections.Generic.SortedDictionary(CS.System.String, CS.System.Object)()
  fields:Add("payload", payload)
  if PlayerData.RemoteId then
    fields:Add("remote_id", PlayerData.RemoteId)
  end
  if GameSetting.RandomUID then
    fields:Add("device_id", GameSetting.RandomUID)
  end
  local time = TimeTool.UnixMillisecondsTimeStamp() - (PlayerData.serverTimeOffset or 0) * 1000
  local form = CS.ServerConnect.ServerUtil.GetData(fields, PlayerData.pid, PlayerData.platform, time, "bstower." .. method)
  local url = GameSetting.serverAdress .. ":" .. GameSetting.serverPort .. "/api/"
  local req = CS.UnityEngine.Networking.UnityWebRequest.Post(url, form)
  owner.request = req
  req.timeout = 8
  local op = req:SendWebRequest()
  CoroutineManager:StartCoroutine(LuaUtil.cs_generator(function()
    coroutine.yield(op)
    if owner.request ~= req then
      return
    end
    local rc
    local ok, result = pcall(function()
      if req.isNetworkError or req.isHttpError then
        return
      end
      local enc = req:GetResponseHeader("Content-Encoding")
      local raw = GameSetting.isUseProtocolGZip and enc and enc:lower() == "gzip" and CS.ZipTool.Decompress(req.downloadHandler.data) or req.downloadHandler.text
      local obj = Json.decode(raw)
      rc = tonumber(obj.rc)
      if tostring(obj.rc) == "80600058" or obj.user_info and obj.user_info.retry_login == 1 then
        return {
          status = "accountChanged"
        }
      end
      local minimum = tonumber(obj.resources_version)
      local current = tonumber(tostring(HotfixSetting.serverPatchVersion):match("(%d+)$"))
      if minimum and 0 <= minimum and (not current or minimum > current) then
        return {
          status = "incompatible"
        }
      end
      if type(obj.client_version) == "string" and obj.client_version ~= "" then
        local match = false
        for v in obj.client_version:gmatch("[^,]+") do
          if v == "*" or v == HotfixSetting.clientAppVersion then
            match = true
          end
        end
        if not match then
          return {
            status = "incompatible"
          }
        end
      end
      if obj.rc == "" and type(obj.bstower) == "table" then
        local info = obj.user_info
        local item = obj.bstower.observerItem
        if (method == "start" or method == "info" or item) and owner.owner == Http.account() and type(info) == "table" then
          local current = PlayerData:GetUserInfo()
          if not current or info.uid == nil or tostring(info.uid) ~= tostring(current.uid) or info.subarea ~= nil and tostring(info.subarea) ~= tostring(current.subarea or 1) then
            return {
              status = "accountChanged"
            }
          end
          if not owner:staleInfo(obj.bstower) then
            if (method == "start" or method == "info") and type(info.energy) == "number" then
              current.energy = info.energy
              current.energy_upd_time = info.energy_upd_time or current.energy_upd_time
            end
            if type(item) == "table" and type(item.num) == "number" and 0 <= item.num and observerStack() == initial and (not initial or initial.num == initialCount) then
              PlayerData:RefreshItem({
                [observerId] = item
              }, obj.server_now)
            end
          end
        end
        return obj.bstower
      end
    end)
    if CS.UnityEngine.Application.isEditor then
      local status = ok and result and result.status or "transport"
      local summary = "[BSTower] \233\161\185\231\155\174\230\156\141\229\138\161\229\153\168 bstower." .. method .. "  HTTP " .. tostring(req.responseCode) .. "  " .. tostring(status) .. (rc and "  rc=" .. rc or "")
      if status == "saved" or status == "ready" or status == "empty" or status == "unchanged" then
        CS.UnityEngine.Debug.Log(summary)
      else
        CS.UnityEngine.Debug.LogWarning(summary)
      end
    end
    owner.request = nil
    req:Dispose()
    if not owner.closed then
      done(ok and result or nil)
    end
  end))
end

function Http.cancel(owner)
  local req = owner.request
  owner.request = nil
  if req then
    req:Abort()
    req:Dispose()
  end
end

return Http
