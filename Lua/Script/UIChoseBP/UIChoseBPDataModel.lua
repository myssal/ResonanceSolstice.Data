local View = require("UIChoseBP/UIChoseBPView")
local DataModel = {
  PassList = {}
}

local function RefreshSkin(passInfo)
  local battlePass = passInfo and PlayerData:GetFactoryData(passInfo.id, "BattlePassFactory")
  local skinId = battlePass and tonumber(battlePass.skinThisSeason)
  local skin = skinId and 0 < skinId and PlayerData:GetFactoryData(skinId, "UnitViewFactory")
  local image = View.Group_Show.Img_Gift.Img_
  local hasImage = skin and skin.resUrl and skin.resUrl ~= ""
  image:SetActive(hasImage == true)
  if hasImage then
    image:SetSprite(skin.resUrl)
    image:SetAnchoredPositionY(skin.offsetY or 0)
  end
end

function DataModel.Init(params)
  DataModel.ItemId = tonumber(params.itemId)
  DataModel.BattlePassType = params.BattlePassType
  DataModel.PassList = {}
  if DataModel.ItemId then
    DataModel.PassList = PlayerData:GetActiveBattlePassList()
  end
  DataModel.SelectIndex = DataModel.PassList[1] and 1 or nil
  local grid = View.Group_SkinCho.ScrollGrid_List.grid.self
  grid:SetDataCount(#DataModel.PassList)
  grid:RefreshAllElement()
  RefreshSkin(DataModel.GetSelectedPass())
end

function DataModel.GetSelectedPass()
  return DataModel.PassList[DataModel.SelectIndex]
end

function DataModel.Select(index)
  if index == DataModel.SelectIndex or DataModel.PassList[index] == nil then
    return
  end
  DataModel.SelectIndex = index
  View.Group_SkinCho.ScrollGrid_List.grid.self:RefreshAllElement()
  RefreshSkin(DataModel.GetSelectedPass())
end

return DataModel
