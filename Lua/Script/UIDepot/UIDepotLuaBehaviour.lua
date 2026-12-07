local View = require("UIDepot/UIDepotView")
local DataModel = require("UIDepot/UIDepotDataModel")
local ViewFunction = require("UIDepot/UIDepotViewFunction")
local Controller = require("UIDepot/UIDepotController")
local Luabehaviour = {
  serialize = function()
    return DataModel.Index
  end,
  deserialize = function(initParams)
    local tab = tonumber(initParams)
    DataModel.isBack = tab ~= nil
    View.self:PlayAnim("In", function()
      View.self:SetEnableAnimator(false)
    end)
    Controller.Init()
    DataModel:Reset()
    if PlayerData.DepotSort == nil then
      PlayerData.DepotSort = EnumDefine.Sort.Level
    end
    DataModel.Sort = PlayerData.DepotSort
    Controller:SortRefresh()
    DataModel:InitRoleTrustData()
    Controller:ChangeTab(tab or EnumDefine.Depot.Item, true)
    Controller:FilterButtonType()
  end,
  awake = function()
  end,
  start = function()
  end,
  update = function()
    local tab = DataModel.Index
    if (tab == EnumDefine.Depot.Item or tab == EnumDefine.Depot.Key) and TimeUtil:GetServerTimeStamp() >= DataModel.NextRefreshLimitedItemTime then
      Controller:ChangeTab(tab, true)
    end
  end,
  ondestroy = function()
  end
}
return {
  Luabehaviour,
  View,
  ViewFunction
}
