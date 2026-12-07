local View = require("UIActivityWorldBoss/UIActivityWorldBossView")
local DataModel = require("UIActivityWorldBoss/UIActivityWorldBossDataModel")
local ViewFunction = require("UIActivityWorldBoss/UIActivityWorldBossViewFunction")
local Controller = require("UIActivityWorldBoss/UIActivityWorldBossController")
local uiData
local Luabehaviour = {
  serialize = function()
    return Json.encode(uiData)
  end,
  deserialize = function(initParams)
    local data = Json.decode(initParams)
    uiData = data
    DataModel.awaitingBossInfo = true
    View.Group_Main.Btn_Reward.Img_Red:SetActive(false)
    Net:SendProto("activity.get_boss_info", function(json)
      if not (uiData == data and json.activity) or not UIManager:IsPanelOpened("UI/Activity/ActivityWorldBoss/ActivityWorldBoss") then
        return
      end
      json.activity.world_bosses = json.world_bosses
      PlayerData.ServerData.all_activities.ing[tostring(data.activityId)] = json.activity
      DataModel.InitData(data)
      DataModel.awaitingBossInfo = false
      Controller.ShowPanel()
    end, data.activityId)
    View.Group_Bg.SoftMask_Role.self:MaskAllManaged()
  end,
  awake = function()
  end,
  start = function()
  end,
  perupdate = function()
  end,
  update = function()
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
