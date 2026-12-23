local View = require("UIBSStore/UIBSStoreView")
local DataModel = require("UIBSStore/UIBSStoreDataModel")
local CommonItem = require("Common/BtnItem")
local NPCDialog = require("Common/NPCDialog")
local ViewFunction = {
  BSStore_Group_NPC_Btn_Chat_Click = function(btn, str)
    NPCDialog.SetNPCTextByEnum(View.Group_NPC, DataModel.NPCDialogEnum.talkText)
  end,
  BSStore_Group_Right_NewScrollGrid_CommodityList_SetGrid = function(element, elementIndex)
    if not element or not elementIndex then
      return
    end
    if not DataModel.shopList then
      return
    end
    local data = DataModel.shopList[tonumber(elementIndex)]
    if not data then
      return
    end
    local cfg = PlayerData:GetFactoryData(data.id)
    local Btn_Item = element.Btn_Item
    local groupLock = Btn_Item.Group_Lock
    if groupLock then
      local showCountdown = data.hoursUntilStart ~= nil
      groupLock.self:SetActive(data.isLock or showCountdown)
      groupLock.Txt_LockTime:SetActive(showCountdown)
      if showCountdown then
        groupLock.Txt_LockTime:SetText(string.format(GetText(80613033), data.hoursUntilStart))
      end
    end
    Btn_Item.self:SetClickParam(elementIndex)
    Btn_Item.Txt_CommodityName:SetText(cfg.commodityName)
    Btn_Item.Txt_PurchaseNum:SetActive(cfg.purchase)
    local remainCnt = data.maxBuyCnt - (DataModel.purchaseDic[data.id] or 0)
    Btn_Item.Txt_PurchaseNum:SetText(remainCnt .. "/" .. data.maxBuyCnt)
    local isSoldOut = data.limitBuy and remainCnt <= 0
    if isSoldOut then
      Btn_Item.Group_SoldOut.self:SetActive(true)
      Btn_Item.Txt_PurchaseNum:SetActive(false)
    else
      Btn_Item.Group_SoldOut.self:SetActive(false)
      Btn_Item.Txt_PurchaseNum:SetActive(true)
    end
    CommonItem:SetItem(Btn_Item.Group_Item, {
      id = cfg.commodityItemList[1].id,
      num = cfg.commodityNum
    })
    local moneyCA = PlayerData:GetFactoryData(cfg.moneyList[1].moneyID) or {}
    Btn_Item.Group_Money.Img_Money:SetSprite(moneyCA.buyPath)
    Btn_Item.Group_Money.Txt_Price:SetText(cfg.moneyList[1].moneyNum)
    local canBuy = PlayerData:GetGoodsById(cfg.moneyList[1].moneyID).num >= cfg.moneyList[1].moneyNum
    local color = canBuy and "#C7C6C1" or "#FF8B81"
    Btn_Item.Group_Money.Txt_Price:SetColor(color)
  end,
  BSStore_Group_Right_NewScrollGrid_CommodityList_Group_Item_Btn_Item_Click = function(btn, str)
    local idx = tonumber(str)
    local data = DataModel.shopList[idx]
    if not data or data.isLock then
      return
    end
    local now = TimeUtil:GetServerTimeStamp()
    if now < data.startAt or data.endAt > 0 and now >= data.endAt then
      return
    end
    local remainCnt = data.maxBuyCnt - (DataModel.purchaseDic[data.id] or 0)
    local notBuy = data.limitBuy and remainCnt <= 0
    if notBuy then
      NPCDialog.SetNPCTextByEnum(View.Group_NPC, DataModel.NPCDialogEnum.saleOutText)
      CommonTips.OpenTips(80602917)
      return
    end
    local parmas = {}
    parmas.index = data.idx - 1
    parmas.shopid = DataModel.shopId
    parmas.id = data.id
    parmas.residue = remainCnt
    
    local function callBack()
      DataModel.initPurchaseDic(DataModel.shopId)
      DataModel.SortShopList()
      View.Group_Right.NewScrollGrid_CommodityList.grid.self:RefreshAllElement()
      View.StaticGrid_Coin.grid.self:RefreshAllElement()
      NPCDialog.SetNPCTextByEnum(View.Group_NPC, DataModel.NPCDialogEnum.buySuccessText)
    end
    
    CommonTips.OpenBuyTips(parmas, callBack)
  end,
  BSStore_Group_Right_NewScrollGrid_CommodityList_Group_Item_Btn_Item_Group_Item_Btn_Item_Click = function(btn, str)
  end,
  BSStore_Group_TopRight_Btn__Click = function(btn, str)
  end,
  BSStore_StaticGrid_Coin_SetGrid = function(element, elementIndex)
    if not element or not elementIndex then
      return
    end
    local data = DataModel.coinList[elementIndex]
    if not data then
      return
    end
    if data.click == "Tips" then
      element.Btn_:SetClickParam(elementIndex)
    end
    local cfg = PlayerData:GetFactoryData(data.id) or {}
    local num = PlayerData:GetGoodsById(data.id).num or 0
    element.Img_Money:SetSprite(cfg.buyPath)
    element.Txt_Num:SetText(num)
  end,
  BSStore_StaticGrid_Coin_Group_TopRight_Btn__Click = function(btn, str)
    if not DataModel.coinList then
      return
    end
    local data = DataModel.coinList[tonumber(str)]
    if not data then
      return
    end
    CommonTips.OpenRewardDetail(data.id)
  end,
  BSStore_Group_CommonTopLeft_Btn_Return_Click = function(btn, str)
    UIManager:GoBack()
  end,
  BSStore_Group_CommonTopLeft_Btn_Home_Click = function(btn, str)
    UIManager:GoHome()
  end,
  BSStore_Group_CommonTopLeft_Btn_Menu_Click = function(btn, str)
  end,
  BSStore_Group_CommonTopLeft_Btn_Help_Click = function(btn, str)
  end
}
return ViewFunction
