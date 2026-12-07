local Timer = require("Common/Timer")
local View = require("UIStore/UIStoreView")
local DataModel = require("UIStore/UIStoreDataModel")
local Controller = require("UIStore/UIStoreDataController")
local ViewFunction = require("UIStore/UIStoreViewFunction")
local SignGiftController = require("UIStore/UIStoreController_SignGift")
local storeView
local shopIdsForEntry = {
  [80300004] = "40300012",
  [80305469] = "40300010"
}

local function jumpToGift(tabId, giftId)
  local rows, labelIndex = DataModel:JunmpStorePageData(tabId, giftId)
  local index
  for i, row in ipairs(rows) do
    if row.id == giftId or not giftId and row.id == 82100015 and not row.isMax then
      index = i
      break
    elseif not giftId and row.id == 82100021 and not row.isMax then
      index = i
    end
  end
  if not index then
    if DataModel.isMoveEnergyOpen then
      UIManager:GoBack()
    end
    return
  end
  if tabId == 80300323 or tabId == 80302554 then
    if labelIndex then
      Controller:ClickGroupGiftGroupLabelElement(labelIndex, true)
    end
    View.Group_GiftStore.NewScrollGrid_List.grid.self:MoveToPos(index)
    if not rows[index].isMax then
      Controller:ClickGiftStoreGroupGiftElement(nil, index)
    end
  elseif tabId == 80301713 then
    if labelIndex then
      Controller:ClickGroupSkinLabelElement(labelIndex, true)
    end
    View.Group_SkinPreStore.NewScrollGrid_List.grid.self:MoveToPos(index)
    if not rows[index].isMax then
      Controller:ClickSkinPreStoreGroupNewGiftElement(nil, index)
    end
  elseif tabId == 80305469 then
    for i, row in ipairs(DataModel.ExchangeStoreList) do
      if row.id == giftId then
        View.Group_Exchange.Group_Middle.ScrollGrid_List.grid.self:MoveToPos(i)
        Controller.JumpOpenExchangeTip(giftId)
        return
      end
    end
  end
end

local function refreshSaleWindows(targetTabId)
  local oldTabs = DataModel.mainStoreList
  local currentTabId = DataModel.GetStoreIdByIndex(DataModel.TopIndex)
  local tabs = DataModel.InitAllMainStoreList()
  DataModel.SetStoreRedState(tabs)
  local tabsChanged = #oldTabs ~= #tabs
  for i, tab in ipairs(tabs) do
    if not oldTabs[i] or oldTabs[i].id ~= tab.id then
      tabsChanged = true
      break
    end
  end
  DataModel.mainStoreList = tabs
  local targetIndex = DataModel.GetStoreIndexByShopId(targetTabId or currentTabId)
  if tabsChanged or targetIndex ~= DataModel.TopIndex then
    DataModel.TopIndex = targetIndex
    DataModel.RefreshState = 1
    Controller.InitTopList()
  else
    View.ScrollGrid_TopButton.grid.self:RefreshAllElement()
    Controller.OpenStorePage()
  end
end

local function startViewTimer(view)
  if View.timer then
    View.timer:Stop()
  end
  View.timer = Timer.New(1, function()
    if storeView ~= view then
      return
    end
    if DataModel.NextRefreshTime > 0 then
      DataModel.NextRefreshTime = DataModel.NextRefreshTime - 1
    elseif DataModel.IsNextRefresh and not DataModel.loadingMainStoreInfo then
      DataModel.IsNextRefresh = false
      DataModel.loadingMainStoreInfo = true
      local tabId = DataModel.GetStoreIdByIndex(DataModel.TopIndex)
      DataModel.RequestMainStoreInfo(function()
        if storeView == view then
          refreshSaleWindows()
          DataModel.loadingMainStoreInfo = false
          DataModel.SetRefreshTime()
        end
      end, shopIdsForEntry[tabId])
    end
    if DataModel.ConsumeGiftWindowChange() then
      refreshSaleWindows()
    end
  end)
  View.timer:Start()
end

local Luabehaviour = {
  serialize = function()
    return Json.encode({
      index = DataModel.TopIndex,
      restoredMainStore = true
    })
  end,
  deserialize = function(initParams)
    local view = {}
    storeView = view
    local params = initParams and initParams ~= "" and Json.decode(initParams) or {}
    local shouldRequest = not params.restoredMainStore and not params.mainStoreInfoReady
    if shouldRequest then
      DataModel.SetGiftShops()
    end
    DataModel.loadingMainStoreInfo = shouldRequest or params.mainStoreInfoReady
    SdkReporter.TrackOpenUIStore()
    DataModel.Init()
    if params.mainStoreInfoReady then
      DataModel.SetStoreRedState(DataModel.mainStoreList)
    end
    DataModel.SetRefreshTime()
    for _, panel in pairs(DataModel.TagPanel) do
      View[panel]:SetActive(false)
    end
    View.Btn_BlackMoon.Img_Red:SetActive(DataModel.GetStoreRedState(40300012))
    local jump = type(params.jumpParams) == "string" and string.split(params.jumpParams, "|") or {}
    local index = tonumber(jump[1]) or tonumber(params.index) or 1
    if params.shopId then
      index = DataModel.GetStoreIndexByShopId(params.shopId)
    end
    DataModel.TopIndex = DataModel.mainStoreList[index] and index or 1
    DataModel.RefreshState = 1
    DataModel.GetStoreIndex(params.switchParameter)
    DataModel.isMoveEnergyOpen = params.isMoveEnergyOpen
    Controller.InitTopList()
    Controller:Recharge()
    View.Group_CommonTopLeft.Btn_Home:SetActive(not WitchData.inWitchMap)
    local tabId = DataModel.GetStoreIdByIndex(DataModel.TopIndex)
    local requestedTabId = tonumber(params.shopId) or tonumber(params.switchParameter) or tabId
    local giftId = tonumber(params.subIndex) or tonumber(jump[2])
    if not params.restoredMainStore and GameSetting.AdministrationsAddictionFeature then
      local grow = PlayerData:IsCheckYearOld(PlayerData:GetUserInfo().real_info.id_card)
      if grow < 18 then
        CommonTips.OpenAntiAddiction({index = 2})
      end
    end
    
    local function jumpWhenReady()
      if giftId or DataModel.isMoveEnergyOpen then
        View.self:StartC(LuaUtil.cs_generator(function()
          coroutine.yield(CS.UnityEngine.WaitForEndOfFrame())
          if storeView == view and requestedTabId == DataModel.GetStoreIdByIndex(DataModel.TopIndex) then
            jumpToGift(requestedTabId, giftId)
          end
        end))
      end
    end
    
    if shouldRequest then
      DataModel.RequestMainStoreInfo(function()
        if storeView == view then
          local stillOnEntryTab = tabId == DataModel.GetStoreIdByIndex(DataModel.TopIndex)
          refreshSaleWindows(stillOnEntryTab and requestedTabId or nil)
          DataModel.loadingMainStoreInfo = false
          jumpWhenReady()
        end
      end, shopIdsForEntry[tabId])
    else
      DataModel.loadingMainStoreInfo = false
      jumpWhenReady()
    end
    startViewTimer(view)
  end,
  awake = function()
  end,
  start = function()
  end,
  update = function()
    if View.timer then
      View.timer:Update()
    end
  end,
  ondestroy = function()
    storeView = nil
    DataModel.loadingMainStoreInfo = false
    if View.timer then
      View.timer:Stop()
      View.timer = nil
    end
    DataModel:Clear()
    SignGiftController.Release()
  end
}
return {
  Luabehaviour,
  View,
  ViewFunction
}
