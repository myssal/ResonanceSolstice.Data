local DataModel = {}
local shopConfig
local nextShopListRefresh = math.huge
local secondsPerHour = 3600
DataModel.NPCDialogEnum = {
  talkText = "talkText",
  enterText = "enterText",
  ItemText = "ItemText",
  saleOutText = "saleOutText",
  buySuccessText = "buySuccessText"
}

function DataModel.initPurchaseDic(shopId)
  DataModel.purchaseDic = {}
  if not PlayerData.ServerData or not PlayerData.ServerData.shops then
    return
  end
  local serverData = PlayerData.ServerData.shops[tostring(shopId)] or {}
  local nowData = serverData.items or {}
  for _, v in ipairs(nowData) do
    DataModel.purchaseDic[tonumber(v.id)] = v.py_cnt
  end
end

local function RefreshShopList(now)
  local StoreDataModel = require("UIStore/UIStoreDataModel")
  local shopList = {}
  nextShopListRefresh = math.huge
  for index, entry in ipairs(shopConfig.shopList) do
    local cfg = PlayerData:GetFactoryData(entry.id)
    local isLock = cfg.isLock == true
    local isTimed = not isLock and cfg.isTime == true
    local startAt = isTimed and TimeUtil:TimeStamp(cfg.startTime) or -1
    local endAt = isTimed and TimeUtil:TimeStamp(cfg.endTime) or -1
    if endAt <= 0 or now < endAt then
      local hoursUntilStart
      if now < startAt then
        hoursUntilStart = math.ceil((startAt - now) / secondsPerHour)
        local nextCountdownChange = startAt - (hoursUntilStart - 1) * secondsPerHour
        nextShopListRefresh = math.min(nextShopListRefresh, nextCountdownChange)
      end
      if 0 < endAt then
        nextShopListRefresh = math.min(nextShopListRefresh, endAt)
      end
      shopList[#shopList + 1] = {
        id = entry.id,
        idx = index,
        limitBuy = cfg.purchase,
        maxBuyCnt = StoreDataModel:GetPurchaseNum(cfg),
        isLock = isLock,
        startAt = startAt,
        endAt = endAt,
        hoursUntilStart = hoursUntilStart
      }
    end
  end
  DataModel.shopList = shopList
  DataModel.SortShopList()
end

function DataModel.init(activityId, shopId)
  local activityCfg = PlayerData:GetFactoryData(activityId)
  shopConfig = PlayerData:GetFactoryData(shopId)
  if not activityCfg or not shopConfig then
    return false
  end
  DataModel.npcId = activityCfg.npcId
  DataModel.shopId = shopId
  DataModel.initPurchaseDic(shopId)
  RefreshShopList(TimeUtil:GetServerTimeStamp())
  DataModel.coinList = shopConfig.currencyShow or {}
  return true
end

function DataModel.UpdateShopList()
  if nextShopListRefresh == math.huge then
    return false
  end
  local now = TimeUtil:GetServerTimeStamp()
  if now < nextShopListRefresh then
    return false
  end
  RefreshShopList(now)
  return true
end

function DataModel.SortShopList()
  table.sort(DataModel.shopList, function(t1, t2)
    local canBuy1 = false
    local canBuy2 = false
    if not t1.limitBuy then
      canBuy1 = true
    else
      canBuy1 = 0 < t1.maxBuyCnt - (DataModel.purchaseDic[t1.id] or 0)
    end
    if not t2.limitBuy then
      canBuy2 = true
    else
      canBuy2 = 0 < t2.maxBuyCnt - (DataModel.purchaseDic[t2.id] or 0)
    end
    if canBuy1 == canBuy2 then
      return t1.idx < t2.idx
    end
    return canBuy1
  end)
end

return DataModel
