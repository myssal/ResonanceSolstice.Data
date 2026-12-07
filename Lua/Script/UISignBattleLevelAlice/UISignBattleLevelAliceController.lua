local View = require("UISignBattleLevelAlice/UISignBattleLevelAliceView")
local DataModel = require("UISignBattleLevelAlice/UISignBattleLevelAliceDataModel")
local Controller = {}

function Controller:Init()
  View.ScrollGrid_Map.grid.self:SetActive(true)
  View.Group_SpLevelDetails.self:SetActive(false)
  View.ScrollGrid_Map.grid.self:SetDataCount(DataModel.listCount)
  View.ScrollGrid_Map.grid.self:RefreshAllElement()
  View.ScrollGrid_Map.grid.self:MoveToPos(DataModel.GetCurrentIndex())
  local cur = 0
  local cs_activity = DataModel.signBattleData
  local data = cs_activity[tostring(DataModel.activityCA.id)]
  if data then
    cur = #data.pass_level_index
  end
  local progress = cur / #DataModel.activityCA.signLevelList
  progress = 1 < progress and 1 or progress
  View.TMP_Progress:SetText(PlayerData:GetPreciseDecimalFloor(progress * 100, 0) .. "%")
  View.Img_Bg2.Img_P:SetFilledImgAmount(progress)
  local ActivityMainDataModel = require("UIActivityMain/UIActivityMainDataModel")
  local isQuestFinish = DataModel.activityCA.questId ~= -1 and ActivityMainDataModel:QuestIsFinish(DataModel.activityCA.questId) == true or DataModel.activityCA.questId == -1
  View.Btn_Gacha:SetActive(isQuestFinish and TimeUtil:IsActive(DataModel.activityCA.startTime, DataModel.activityCA.endTime))
  View.Img_BG:SetActive(true)
  View.Img_BG2:SetActive(false)
end

function Controller:SetElement(element, elementIndex)
  local index = elementIndex
  element.Group_Level.Group_Current.Btn_Level:SetClickParam(index - 1)
  local isFinish = DataModel.GetFinishIndex(index - 1)
  element.Group_Level:SetActive(1 < index and index < DataModel.listCount)
  element.Group_Level.Img_Arrow:SetActive(index ~= DataModel.listCount - 1)
  local isUnLock = index <= DataModel.GetUnlockIndex() + 2 and not isFinish
  local isCurrent = isUnLock and index == DataModel.GetCurrentIndex() + 2
  local isLock = index > DataModel.GetUnlockIndex() + 2
  element.Group_Level.Group_Current:SetActive(isCurrent)
  element.Group_Level.Group_Current.Txt_T:SetActive(not isFinish)
  element.Group_Level.Group_Current.Txt_T2:SetActive(isFinish)
  element.Group_Level.Group_UnLock:SetActive(isUnLock and not isCurrent)
  element.Group_Level.Group_Finish:SetActive(isFinish)
  element.Group_Level.Group_Lock:SetActive(isLock)
  element.Group_Level.Group_Lock.Txt_T:SetActive(index == DataModel.GetUnlockIndex() + 3)
  element.Group_Level.Group_Lock.Txt_T2:SetActive(index ~= DataModel.GetUnlockIndex() + 3)
  if 1 < index and index < DataModel.listCount then
    element.Group_Level.Img_Index:SetSprite(DataModel.imgPath .. index - 1)
    element.Group_Level.Img_Index:SetColor(isFinish and "#A1B399" or "#324D20")
  end
  if isCurrent then
    element.Group_Level.Img_Index:SetLocalPositionX(-2, 0)
    element.Group_Level.Img_Index:SetLocalPositionY(42, 0)
  else
    element.Group_Level.Img_Index:SetLocalPositionX(56, 0)
    element.Group_Level.Img_Index:SetLocalPositionY(50, 0)
  end
  local y = 0
  if (index - 1) % 2 == 1 then
    y = 80
  else
    y = -120
  end
  element.self:SetLocalPositionY(y)
end

function Controller:OpenRightPage(index)
  if index == 0 or index == DataModel.listCount - 1 then
    return
  end
  local data = DataModel.signBattleLevelList[index]
  if data == nil or DataModel.GetFinishIndex(index) then
    return
  end
  local lastIndex = DataModel.openIndex
  DataModel.openIndex = index
  if index == lastIndex then
    return
  end
  View.ScrollGrid_Map.grid.self:RefreshAllElement()
  View.Group_SpLevelDetails.self:SetActive(true)
  local levelData = PlayerData:GetFactoryData(data.id)
  DataModel.chooseLevelData = levelData
  View.Group_SpLevelDetails.Txt_Name:SetText(levelData.levelName)
  View.Group_SpLevelDetails.Txt_Grade:SetText(string.format(GetText(80609197), levelData.recomGrade))
  View.Group_SpLevelDetails.Txt_Des:SetText(levelData.description)
  DataModel:SetDropList(levelData)
  if table.count(DataModel.dropList) ~= 0 then
    View.Group_SpLevelDetails.ScrollGrid_Reward.self:SetActive(true)
    View.Group_SpLevelDetails.ScrollGrid_Reward.grid.self:SetDataCount(table.count(DataModel.dropList))
    View.Group_SpLevelDetails.ScrollGrid_Reward.grid.self:RefreshAllElement()
    View.Group_SpLevelDetails.ScrollGrid_Reward.grid.self:MoveToTop()
  else
    View.Group_SpLevelDetails.ScrollGrid_Reward.self:SetActive(false)
  end
  View.Img_BG:SetActive(false)
  View.Img_BG2:SetActive(true)
end

function Controller:TryBattle()
  if not DataModel.openIndex or DataModel.GetFinishIndex(DataModel.openIndex) then
    return
  end
  local info = DataModel.chooseLevelData
  local levelId = info.id
  local levelCA = info
  local levelDifficulty = PlayerData:GetLevelDifficulty(levelId)
  
  local function doSquad()
    if CommonTips.OpenBuyEnergyTips(levelId, nil, nil, nil, levelDifficulty) then
      return
    end
    local status = {
      Current = "Chapter",
      squadIndex = PlayerData.BattleInfo.squadIndex,
      hasOpenThreeView = false,
      difficulty = levelDifficulty,
      isAutoBattle = false,
      csActivityId = DataModel.activityCA.id,
      csIndex = DataModel.GetCurrentIndex()
    }
    local t = {}
    t.activityId = DataModel.activityCA.id
    t.mainActivityId = DataModel.mainActivityId
    t.index = DataModel.openIndex
    t.isBattleReturn = true
    status.extraUIParamData = t
    PlayerData.BattleInfo.battleStageId = levelId
    PlayerData.BattleCallBackPage = "UI/Activity/ActivitySignBattle/SignBattleLevelAlice"
    UIManager:Open("UI/Squads/Squads", Json.encode(status))
  end
  
  if not levelCA.isEnemyLvEquilsPlayer and levelCA.recomGrade + levelCA.extraLevelOffset * (levelDifficulty - 1) - PlayerData:GetPlayerLevel() >= 5 then
    local checkTipParam = {}
    checkTipParam.isCheckTip = true
    checkTipParam.checkTipKey = "SignBattleLevelAliceTip"
    checkTipParam.checkTipType = 1
    checkTipParam.showDanger = true
    checkTipParam.showSafe = true
    CommonTips.OnPrompt(80601227, nil, nil, doSquad, nil, nil, nil, nil, checkTipParam)
  else
    doSquad()
  end
end

function Controller:CloseChoose()
  View.Img_BG:SetActive(true)
  View.Img_BG2:SetActive(false)
  View.Group_SpLevelDetails.self:SetActive(false)
  View.ScrollGrid_Map.grid.self:RefreshAllElement()
  DataModel.openIndex = nil
end

return Controller
