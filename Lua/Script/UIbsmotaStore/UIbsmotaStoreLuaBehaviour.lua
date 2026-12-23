local View = require("UIbsmotaStore/UIbsmotaStoreView")
local StoreDataModel = require("UIStore/UIStoreDataModel")
local CommonItem = require("Common/BtnItem")
local params, shop
local offers, refreshAt, ready = {}, math.huge, false

local function balance(id)
  local item = PlayerData:GetGoodsById(id)
  return item and item.num or 0
end

local function refreshGrid()
  local grid = View.Group_Right.NewScrollGrid_CommodityList.grid.self
  if grid.DataCount ~= #offers then
    grid:SetDataCount(#offers)
    if grid.DataCount ~= #offers then
      return
    end
  end
  grid:RefreshAllElement()
end

local function refresh()
  if not shop then
    return
  end
  local serverShop = (PlayerData.ServerData.shops or {})[tostring(shop.id)]
  local purchased = {}
  for _, item in ipairs(serverShop and serverShop.items or {}) do
    purchased[tonumber(item.id)] = item.py_cnt
  end
  local now = TimeUtil:GetServerTimeStamp()
  offers, refreshAt = {}, math.huge
  for index, entry in ipairs(shop.shopList or {}) do
    local goods = PlayerData:GetFactoryData(entry.id)
    local timed = goods.isTime and not goods.isLock
    local startAt = timed and TimeUtil:TimeStamp(goods.startTime) or -1
    local endAt = timed and TimeUtil:TimeStamp(goods.endTime) or -1
    if endAt <= 0 or now < endAt then
      local offer = {
        goods = goods,
        index = index - 1,
        bought = purchased[entry.id] or 0
      }
      if goods.purchase then
        offer.limit = StoreDataModel:GetPurchaseNum(goods)
        offer.remaining = math.max(0, offer.limit - offer.bought)
      end
      if now < startAt then
        offer.hours = math.ceil((startAt - now) / 3600)
        refreshAt = math.min(refreshAt, startAt - (offer.hours - 1) * 3600)
      end
      if 0 < endAt then
        refreshAt = math.min(refreshAt, endAt)
      end
      offers[#offers + 1] = offer
    end
  end
  table.sort(offers, function(a, b)
    if a.remaining == 0 ~= (b.remaining == 0) then
      return a.remaining ~= 0
    end
    return a.index < b.index
  end)
  refreshGrid()
  View.StaticGrid_Coin.grid.self:RefreshAllElement()
end

local Behaviour = {
  deserialize = function(initParams)
    params = initParams
    ready = false
    local data = Json.decode(params)
    shop = PlayerData:GetFactoryData(data.shopId)
    if not shop then
      return
    end
    local logo = GetResPath(88300379)
    if not string.nilorempty(logo) then
      View.Img_Icon.Img.preserveAspect = true
      View.Img_Icon:SetSprite(logo)
    end
    local coins = View.StaticGrid_Coin.grid.self
    coins:SetDataCount(#(shop.currencyShow or {}))
    coins:RefreshAllElement()
    View.self:StartC(LuaUtil.cs_generator(function()
      coroutine.yield(CS.UnityEngine.WaitForEndOfFrame())
      if not shop then
        return
      end
      refresh()
      View.Group_Right.NewScrollGrid_CommodityList.grid.self:MoveToTop()
      ready = true
    end))
  end,
  serialize = function()
    return params
  end,
  update = function()
    if not ready then
      return
    end
    if refreshAt < math.huge and TimeUtil:GetServerTimeStamp() >= refreshAt then
      refresh()
    elseif View.Group_Right.NewScrollGrid_CommodityList.grid.self.DataCount ~= #offers then
      refreshGrid()
    end
  end,
  ondestroy = function()
    ready, shop, params, offers = false, nil, nil, {}
  end
}
local ViewFunction = {
  bsmotaStore_Group_Right_NewScrollGrid_CommodityList_SetGrid = function(element, index)
    local offer = offers[tonumber(index)]
    if not offer then
      return
    end
    local goods = offer.goods
    local cost = goods.moneyList[1]
    local row = element.Btn_Item
    row.self:SetClickParam(index)
    row.Txt_CommodityName:SetText(goods.commodityName)
    row.Txt_PurchaseNum.self:SetActive(offer.limit ~= nil)
    if offer.limit then
      row.Txt_PurchaseNum.Txt_Num:SetText(offer.remaining)
      row.Txt_PurchaseNum.Txt_Max:SetText(offer.limit)
    end
    local soldOut = offer.remaining == 0
    row.Group_SoldOut.self:SetActive(soldOut)
    local lock = row.Group_Lock
    local showCountdown = not soldOut and offer.hours ~= nil
    lock.self:SetActive(not soldOut and (goods.isLock == true or showCountdown))
    lock.Txt_LockTime:SetActive(showCountdown)
    if showCountdown then
      lock.Txt_LockTime:SetText(string.format(GetText(80613033), offer.hours))
    end
    local rewardId = goods.commodityItemList[1].id
    CommonItem:SetItem(row.Group_Item, {
      id = rewardId,
      num = goods.commodityNum
    })
    row.Group_Item.Btn_Item:SetClickParam(rewardId)
    row.Group_Money.Img_Money:SetSprite(PlayerData:GetFactoryData(cost.moneyID).buyPath)
    row.Group_Money.Txt_Price:SetText(cost.moneyNum)
    row.Group_Money.Txt_Price:SetColor(balance(cost.moneyID) >= cost.moneyNum and "#FFFFFF" or "#FF8B81")
  end,
  bsmotaStore_Group_Right_NewScrollGrid_CommodityList_Group_Item_Btn_Item_Click = function(btn, str)
    if not ready then
      return
    end
    if TimeUtil:GetServerTimeStamp() >= refreshAt then
      refresh()
      return
    end
    local offer = offers[tonumber(str)]
    if not offer or offer.goods.isLock or offer.hours then
      return
    end
    if offer.remaining == 0 then
      CommonTips.OpenTips(80602917)
      return
    end
    CommonTips.OpenBuyTips({
      shopid = shop.id,
      id = offer.goods.id,
      index = offer.index,
      residue = offer.remaining,
      py_cnt = offer.bought
    }, refresh)
  end,
  bsmotaStore_Group_Right_NewScrollGrid_CommodityList_Group_Item_Btn_Item_Group_Item_Btn_Item_Click = function(btn, str)
    CommonTips.OpenPreRewardDetailTips(tonumber(str))
  end,
  bsmotaStore_StaticGrid_Coin_SetGrid = function(element, index)
    local coin = shop and shop.currencyShow[tonumber(index)]
    if not coin then
      return
    end
    element.Btn_:SetClickParam(coin.id)
    element.Img_Money:SetSprite(PlayerData:GetFactoryData(coin.id).buyPath)
    element.Txt_Num:SetText(balance(coin.id))
  end,
  bsmotaStore_StaticGrid_Coin_Group_TopRight_Btn__Click = function(btn, str)
    CommonTips.OpenRewardDetail(tonumber(str))
  end,
  bsmotaStore_Group_CommonTopLeft_Btn_Return_Click = function()
    UIManager:GoBack()
  end,
  bsmotaStore_Group_CommonTopLeft_Btn_Home_Click = function()
    UIManager:GoHome()
  end
}
return {
  Behaviour,
  View,
  ViewFunction
}
