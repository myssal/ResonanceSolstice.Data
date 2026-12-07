local View = require("UIWorldBoss/UIWorldBossView")
local DataModel = require("UIWorldBoss/UIWorldBossDataModel")
local ViewFunction = require("UIWorldBoss/UIWorldBossViewFunction")
local Controller = require("UIWorldBoss/UIWorldBossController")
local updateTime = 30
local tempTime = 0
local Luabehaviour = {
  serialize = function()
    return Json.encode({
      activityId = DataModel.activityId
    })
  end,
  deserialize = function(initParams)
    local uiData = Json.decode(initParams)
    DataModel.InitData(uiData)
    DataModel.isBattleReturn = uiData.isBattleReturn
    DataModel.awaitingBossInfo = uiData.refresh
    View.Btn_Reward.Img_Red:SetActive(false)
    if uiData.refresh then
      Controller.RefreshPanel()
    else
      Controller.ShowPanel()
    end
    tempTime = 0
  end,
  awake = function()
  end,
  start = function()
  end,
  perupdate = function()
  end,
  update = function()
    tempTime = tempTime + Time.fixedDeltaTime
    if tempTime >= updateTime then
      tempTime = 0
      Controller.RefreshPanel()
    end
  end,
  ondestroy = function()
  end,
  enable = function()
  end,
  disenable = function()
  end
}
return {
  Luabehaviour,
  View,
  ViewFunction
}
