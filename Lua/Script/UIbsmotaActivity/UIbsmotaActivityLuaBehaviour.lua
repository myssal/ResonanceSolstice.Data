local View = require("UIbsmotaActivity/UIbsmotaActivityView")
local getTimeList = require("UIActivityMain/ActivityTimeList")
local panelPath = "UI/Activity/bsmota/bsmotaActivity"
local towerPath = "BSTower/UI/BSTower"
local towerActivityId = 86000462
local storePath = "UI/Activity/bsmota/bsmotaStore"
local tokenId = 11401339
local trials = {
  {
    field = "signChallengeActivityId",
    group = "Group_SignBattle"
  },
  {
    field = "signBattleActivityId",
    group = "Group_SignBattle2"
  },
  {
    field = "signBattle2ActivityId",
    group = "Group_SignBattle3"
  }
}
local trialIcons = {
  ["UI/Activity/ActivitySignBattle/SignBattleLevelRedHood"] = 88300364,
  ["UI/Activity/ActivitySignBattle/SignBattleLevelAlice"] = 88300365
}
local params, activity, context, window, layoutWidth
local nextTrialChange = math.huge

local function activityWindow(entry)
  if tonumber(entry.activityId) ~= towerActivityId then
    return activity
  end
  for _, row in ipairs(getTimeList()) do
    if tonumber(row.id) == towerActivityId and row.isShow and TimeUtil:IsActive(row.startTime, row.endTime) then
      local first, last = activity.startTime, activity.endTime
      if not string.nilorempty(row.startTime) and (string.nilorempty(first) or first < row.startTime) then
        first = row.startTime
      end
      if not string.nilorempty(row.endTime) and (string.nilorempty(last) or last > row.endTime) then
        last = row.endTime
      end
      if not string.nilorempty(entry.closeTime) and (string.nilorempty(last) or last > entry.closeTime) then
        last = entry.closeTime
      end
      return {startTime = first, endTime = last}
    end
  end
end

local function canParticipate()
  return activity and (activity.questId <= 0 or PlayerData.IsQuestComplete(activity.questId))
end

local function hasHelp()
  return activity and 0 < (tonumber(activity.helpId) or 0)
end

local function unlockHint()
  local quest = PlayerData:GetFactoryData(activity.questId, "QuestFactory")
  return string.format(GetText(activity.unlockTips), quest.name)
end

local function activityTime()
  if not window or string.nilorempty(window.startTime) or string.nilorempty(window.endTime) then
    return ""
  end
  local pattern = "(%d+)-(%d+)-(%d+) (%d+:%d+):%d+"
  local startTime = window.startTime:gsub(pattern, "%2/%3 %4")
  local endTime = window.endTime:gsub(pattern, "%2/%3 %4")
  return string.format(GetText(80607096), startTime, endTime)
end

local function inPeriod(config, now)
  if not config then
    return false
  end
  local startAt = TimeUtil:TimeStamp(config.startTime)
  local endAt = TimeUtil:TimeStamp(config.endTime)
  if now < startAt then
    nextTrialChange = math.min(nextTrialChange, startAt)
    return false
  end
  if 0 < endAt then
    if now >= endAt then
      return false
    end
    nextTrialChange = math.min(nextTrialChange, endAt)
  end
  return true
end

local function trialForSlot(slot, now)
  local id = tonumber(activity[slot.field])
  if not id or id <= 0 then
    return
  end
  local trial = PlayerData:GetFactoryData(id)
  if trial and not string.nilorempty(trial.signBattleUI) and (not trial.isTime or inPeriod(trial, now)) then
    return id, trial.signBattleUI
  end
end

local function layout()
  if not context then
    return
  end
  local width = View.self.CachedTransform.rect.width
  if width == layoutWidth or width <= 0 then
    return
  end
  layoutWidth = width
  local scale = math.min(1, math.max(0.5, (width - 414) / 1536))
  for _, button in ipairs({
    View.Group_Actions.Group_Gameplay,
    View.Group_NotJoin.Group_Add,
    View.Group_Actions.Group_Store
  }) do
    button.self:SetAnchoredPositionX(-390 * scale)
    button.self:SetLocalScale(scale, scale, 1)
  end
  local space = width - 414 - 710 * scale
  local step = math.min(372, math.max(1, space / 3))
  local size = math.min(1, step / 305)
  for index, slot in ipairs(trials) do
    local group = View[slot.group].self
    group:SetAnchoredPositionX(-710 * scale - space / 2 + (2 - index) * step)
    group:SetLocalScale(size, size, 1)
  end
end

local function openTrial(slot)
  if not canParticipate() then
    return
  end
  local now = TimeUtil:GetServerTimeStamp()
  if not inPeriod(window, now) then
    return
  end
  local id, path = trialForSlot(trials[slot], now)
  if id then
    UIManager:Open(path, Json.encode({
      activityId = id,
      mainActivityId = context.activityId
    }))
  end
end

local function setImage(image, id)
  local path = GetResPath(id)
  if not string.nilorempty(path) then
    image:SetSprite(path)
  end
end

local function initImages()
  local actions = View.Group_Actions
  View.Img_Logo.Img.preserveAspect = true
  setImage(View.Img_Logo, 88300373)
  setImage(actions.Group_Gameplay.Group_Can.Img_, 88300374)
  setImage(View.Group_NotJoin.Group_Add.Group_Quest.Img_, 88300374)
  setImage(actions.Group_Store.Img_, 88300375)
  setImage(actions.Group_Store.Img_Free, 88300376)
  for _, slot in ipairs(trials) do
    setImage(View[slot.group].Img_Locked, 88300377)
  end
end

local function refreshActivity()
  if not context then
    return
  end
  local unlocked = canParticipate()
  View.Btn_Help:SetActive(hasHelp())
  View.Group_Actions.Group_Gameplay.self:SetActive(unlocked)
  View.Group_NotJoin.self:SetActive(not unlocked)
  if context.activityId == "local-bstower" then
    return
  end
  layout()
  local now = TimeUtil:GetServerTimeStamp()
  nextTrialChange = math.huge
  local canTry = unlocked and inPeriod(window, now)
  for _, slot in ipairs(trials) do
    local group = View[slot.group]
    local id, path = trialForSlot(slot, now)
    local active = canTry and id ~= nil
    group.Img_Locked:SetActive(not active)
    group.Img_:SetActive(active)
    group.Btn_SignBattle:SetActive(active)
    if active then
      setImage(group.Img_, trialIcons[path] or 88300378)
    end
  end
  local token = PlayerData:GetGoodsById(context.tokenId)
  View.Group_Actions.Group_Store.Txt_Num:SetText(token and token.num or 0)
  if not unlocked then
    View.Group_NotJoin.Group_Add.Group_Quest.Txt_Quest:SetText(unlockHint())
  end
end

local Behaviour = {
  deserialize = function(initParams)
    layoutWidth = nil
    params = initParams
    local entry = Json.decode(params)
    local activityId = entry.activityId
    activity = PlayerData:GetFactoryData(activityId)
    window = activityWindow(entry)
    local store = activity.activityStoreList and activity.activityStoreList[1]
    context = {
      activityId = activityId,
      shopId = store and store.id,
      tokenId = tokenId
    }
    if activityId ~= "local-bstower" then
      initImages()
    end
    View.Group_Time.Txt_EndTime:SetText(activityTime())
    refreshActivity()
  end,
  serialize = function()
    return params
  end,
  refresh = refreshActivity,
  update = function()
    if nextTrialChange < math.huge and TimeUtil:GetServerTimeStamp() >= nextTrialChange then
      refreshActivity()
    else
      layout()
    end
  end,
  ondestroy = function()
    params, activity, context, window = nil, nil, nil, nil
    layoutWidth, nextTrialChange = nil, math.huge
  end
}
local ViewFunction = {
  bsmotaActivity_Btn_Help_Click = function()
    if hasHelp() then
      CommonTips.OpenHelp(activity.helpId)
    end
  end,
  bsmotaActivity_Group_NotJoin_Group_Add_Btn__Click = function()
    refreshActivity()
    if not canParticipate() then
      CommonTips.OpenTips(unlockHint())
    end
  end,
  bsmotaActivity_Group_SignBattle_Btn_SignBattle_Click = function()
    openTrial(1)
  end,
  bsmotaActivity_Group_SignBattle2_Btn_SignBattle_Click = function()
    openTrial(2)
  end,
  bsmotaActivity_Group_SignBattle3_Btn_SignBattle_Click = function()
    openTrial(3)
  end,
  bsmotaActivity_Group_Actions_Group_Gameplay_Btn__Click = function()
    if not canParticipate() then
      return
    end
    local path = activity.openUi
    if context.activityId == "local-bstower" then
      if not (CS.UnityEngine.Application.isEditor and previewSessionPath) or not previewBridgePath then
        return
      end
      path = towerPath
    elseif tonumber(context.activityId) == towerActivityId then
      if not inPeriod(window, TimeUtil:GetServerTimeStamp()) then
        CommonTips.OpenTips(80602659)
        return
      end
      if string.nilorempty(path) then
        path = towerPath
      end
    elseif string.nilorempty(path) then
      CommonTips.OpenTips(80610221)
      return
    end
    local launch = {
      activityId = context.activityId,
      shopId = context.shopId,
      tokenId = context.tokenId
    }
    if path == towerPath then
      launch.fromTowerActivity = true
    end
    UIManager:Open(path, Json.encode(launch), refreshActivity, refreshActivity)
  end,
  bsmotaActivity_Group_Actions_Group_Store_Btn__Click = function()
    if not context then
      return
    end
    if not canParticipate() then
      CommonTips.OpenTips(unlockHint())
      return
    end
    if not context.shopId or context.shopId <= 0 then
      CommonTips.OpenTips(80600410)
      return
    end
    local current = context
    local accountTower = tonumber(current.activityId) == towerActivityId and (not CS.UnityEngine.Application.isEditor or not CS.BSTowerLocalServer.UseLocalInMainGame)
    Net:SendProto("shop.info", function()
      if context == current and UIManager:GetCurrentPanelURL() == panelPath and canParticipate() then
        refreshActivity()
        local storeParams = {
          activityId = current.activityId,
          shopId = current.shopId
        }
        UIManager:Open(storePath, Json.encode(storeParams), refreshActivity, refreshActivity)
      end
    end, accountTower and tostring(current.shopId) or nil)
  end
}
return {
  Behaviour,
  View,
  ViewFunction
}
