local DataModel = require("UIChoseBP/UIChoseBPDataModel")
local pendingRequest

local function IsRequestPending()
  return pendingRequest and pendingRequest.playerData == PlayerData.ServerData
end

local function Close()
  if not IsRequestPending() then
    UIManager:GoBack(false)
  end
end

local function IsPassStillActive(selectedPass)
  local isActive, activeId = PlayerData:GetNowPassData(selectedPass.kind)
  if not isActive then
    return false
  end
  if tostring(activeId) == tostring(selectedPass.id) then
    return true
  end
  for _, pass in ipairs(PlayerData:GetActiveBattlePassList()) do
    if pass.kind == selectedPass.kind and tostring(pass.id) == tostring(selectedPass.id) then
      return true
    end
  end
  return false
end

local function UseBattlePassItem()
  local itemId = DataModel.ItemId
  if IsRequestPending() or itemId == nil then
    return
  end
  local selectedPass = DataModel.GetSelectedPass()
  if not selectedPass or not IsPassStillActive(selectedPass) then
    CommonTips.OpenTips(80602313)
    return
  end
  local passData = PlayerData:GetBattlePass(selectedPass.kind)
  if not passData or next(passData) == nil then
    CommonTips.OpenTips(80602313)
    return
  end
  if tonumber(passData.pass_type) ~= 0 then
    CommonTips.OpenTips(80602307)
    return
  end
  local itemKey = tostring(itemId)
  local passType = DataModel.BattlePassType == "Low" and 1 or 2
  local request = {
    playerData = PlayerData.ServerData,
    passList = DataModel.PassList
  }
  pendingRequest = request
  Net:SendProto("item.use_pass_rebate", function(json)
    if pendingRequest ~= request then
      return
    end
    pendingRequest = nil
    if request.playerData ~= PlayerData.ServerData then
      return
    end
    if not json.multi_battle_pass and PlayerData:GetBattlePass(selectedPass.kind) == passData then
      passData.pass_type = passType
    end
    local usedItems = json.consumables and json.consumables.item
    if (not json.items or not json.items[itemKey]) and (not usedItems or not usedItems[itemKey]) then
      PlayerData:RefreshUseItems({
        [itemId] = 1
      })
    end
    if request.passList == DataModel.PassList and UIManager:GetCurrentPanelURL() == "UI/BP_Quest/ChoseBP" then
      UIManager:GoBack(false)
      if UIManager:GetCurrentPanelURL() == "UI/Common/ItemTips" then
        UIManager:GoBack()
      end
      local rewardItems = json.reward and json.reward.item
      if type(rewardItems) ~= "table" or next(rewardItems) == nil then
        rewardItems = json.item
      end
      if type(rewardItems) == "table" and next(rewardItems) ~= nil then
        CommonTips.OpenShowItem({item = rewardItems})
      end
    end
  end, itemKey, selectedPass.id, function()
    if pendingRequest == request then
      pendingRequest = nil
    end
  end)
end

local ViewFunction = {
  ChoseBP_Btn_BG_Click = function(btn, str)
    Close()
  end,
  ChoseBP_Btn_Cancel_Click = function(btn, str)
    Close()
  end,
  ChoseBP_Btn_Sale_Click = function(btn, str)
    UseBattlePassItem()
  end,
  ChoseBP_Group_Show_Btn_Check_Click = function(btn, str)
  end,
  ChoseBP_ScrollGrid_List_SetGrid = function(element, elementIndex)
  end,
  ChoseBP_ScrollGrid_List_Group_Item_Group_Item_Btn_Item_Click = function(btn, str)
  end,
  ChoseBP_Group_SkinCho_ScrollGrid_List_SetGrid = function(element, elementIndex)
    local passInfo = DataModel.PassList[elementIndex]
    if passInfo == nil then
      return
    end
    local cfg = PlayerData:GetFactoryData(passInfo.id, "BattlePassFactory")
    element.Txt_Name:SetText(cfg.topicName)
    element.Group_Tab.Img_Unselected:SetSprite(cfg.recommendStoreTabImg)
    element.Img_cho:SetActive(elementIndex == DataModel.SelectIndex)
    element.Btn_:SetClickParam(elementIndex)
  end,
  ChoseBP_Group_SkinCho_ScrollGrid_List_Group_Item_Group_Tab_Btn_Tab_Click = function(btn, str)
  end,
  ChoseBP_Group_SkinCho_ScrollGrid_List_Group_Item_Btn__Click = function(btn, str)
    if not IsRequestPending() then
      DataModel.Select(tonumber(str))
    end
  end,
  ChoseBP_ScrollGrid_Time_SetGrid = function(element, elementIndex)
  end,
  ChoseBP_ScrollGrid_Time_Group_Tab_Btn_Tab_Click = function(btn, str)
  end
}
return ViewFunction
