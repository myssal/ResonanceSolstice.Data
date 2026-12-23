local towerId = 86000462

local function towerTab()
  local localGame = CS.UnityEngine.Application.isEditor and CS.BSTowerLocalServer.UseLocalInMainGame
  if not localGame then
    local state = PlayerData.ServerData and PlayerData:GetActivityData(towerId)
    if not state or state.act ~= 1 then
      return
    end
  end
  local catalogue = PlayerData:GetFactoryData(99900220)
  for _, row in ipairs(catalogue and catalogue.activityTimeList or {}) do
    if tonumber(row.id) == towerId and row.isShow then
      local detail = PlayerData:GetFactoryData(towerId)
      if detail and detail.gameOpen and TimeUtil:IsActive(detail.startTime, detail.endTime) and TimeUtil:IsActive(row.startTime, row.endTime) then
        return row
      end
    end
  end
end

return function()
  local rows = PlayerData:GetFactoryData(99900059).activityTimeList
  for _, row in ipairs(rows) do
    if tonumber(row.id) == towerId then
      return rows
    end
  end
  local tab = towerTab()
  if not tab then
    return rows
  end
  local result = {tab}
  for i, row in ipairs(rows) do
    result[i + 1] = row
  end
  return result
end
