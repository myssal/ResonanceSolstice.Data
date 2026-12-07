local View = require("UIChoseBP/UIChoseBPView")
local DataModel = require("UIChoseBP/UIChoseBPDataModel")
local ViewFunction = require("UIChoseBP/UIChoseBPViewFunction")
local Luabehaviour = {
  serialize = function()
    return Json.encode({
      itemId = DataModel.ItemId,
      BattlePassType = DataModel.BattlePassType
    })
  end,
  deserialize = function(initParams)
    if initParams == nil or initParams == "" then
      DataModel.Init({})
      return
    end
    DataModel.Init(Json.decode(initParams))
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
