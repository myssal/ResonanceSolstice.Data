local View = require("UIBSStore/UIBSStoreView")
local DataModel = require("UIBSStore/UIBSStoreDataModel")
local ViewFunction = require("UIBSStore/UIBSStoreViewFunction")
local NPCDialog = require("Common/NPCDialog")
local params
local commodityGridReady = false

local function RefreshCommodityGrid(grid)
  local count = #DataModel.shopList
  if grid.DataCount ~= count then
    grid:SetDataCount(count)
    if grid.DataCount ~= count then
      return
    end
  end
  grid:RefreshAllElement()
end

local Luabehaviour = {
  serialize = function()
    return params
  end,
  deserialize = function(initParams)
    View.Img_Icon:SetSprite((GetResPath(88300354)))
    commodityGridReady = false
    params = initParams
    local data = Json.decode(initParams)
    if not data or not DataModel.init(data.activityId, data.shopId) then
      return
    end
    View.self:StartC(LuaUtil.cs_generator(function()
      coroutine.yield(CS.UnityEngine.WaitForEndOfFrame())
      DataModel.UpdateShopList()
      local grid = View.Group_Right.NewScrollGrid_CommodityList.grid.self
      RefreshCommodityGrid(grid)
      grid:MoveToTop()
      commodityGridReady = true
    end))
    NPCDialog.SetNPC(View.Group_NPC, DataModel.npcId)
    NPCDialog.SetNPCTextByEnum(View.Group_NPC, DataModel.NPCDialogEnum.enterText)
    View.StaticGrid_Coin.grid.self:SetDataCount(#DataModel.coinList)
    View.StaticGrid_Coin.grid.self:RefreshAllElement()
  end,
  awake = function()
  end,
  start = function()
  end,
  perupdate = function()
  end,
  update = function()
    if commodityGridReady then
      local grid = View.Group_Right.NewScrollGrid_CommodityList.grid.self
      if DataModel.UpdateShopList() or grid.DataCount ~= #DataModel.shopList then
        RefreshCommodityGrid(grid)
      end
    end
  end,
  ondestroy = function()
    commodityGridReady = false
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
