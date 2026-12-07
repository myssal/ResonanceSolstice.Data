local DataModel = {
  Data = {},
  SelectTop = EnumDefine.Depot.Item
}

function DataModel.SetData(Type, data, factory)
  local items = data
  if Type == EnumDefine.Depot.Item then
    items = {}
    for id, stack in pairs(data) do
      items[id] = stack
    end
    for _, item in pairs(PlayerData:GetLimitedItems()) do
      local id = tostring(item.id)
      local itemCA = factory[tonumber(id)]
      if itemCA and itemCA.mod == "\229\159\186\231\161\128\233\129\147\229\133\183" and not items[id] then
        items[id] = {num = 0, dead_line = ""}
      end
    end
  end
  for k, v in pairs(items) do
    local id = tonumber(k)
    local data = factory[id]
    if Type == EnumDefine.Depot.Item and data.mod == "\229\159\186\231\161\128\233\129\147\229\133\183" and data.saletype == "Sale" and (not string.nilorempty(data.endTime) or PlayerData:GetBasicItemInventory(id, data)) then
      local sale = PlayerData:GetSaleItem(id, Type)[1]
      if sale then
        sale.data = sale.factoryData
        table.insert(DataModel.Data[Type], sale)
      end
    elseif data.saletypeInt == 1 then
      if v.num > 0 then
        table.insert(DataModel.Data[Type], {
          server = v,
          id = id,
          data = data,
          isDue = false
        })
      end
    elseif data.saletypeInt == 2 and v.dead_line ~= "" and v.num > 0 then
      local currentTime = TimeUtil:GetServerTimeStamp()
      local deadTime = TimeUtil:TimeStamp(v.dead_line)
      if currentTime > deadTime then
        table.insert(DataModel.Data[Type], {
          server = v,
          id = id,
          data = data,
          isDue = true
        })
      end
    end
  end
  table.sort(DataModel.Data[Type], function(a, b)
    if a.data.qualityInt ~= b.data.qualityInt then
      return a.data.qualityInt < b.data.qualityInt
    end
    return a.data.sort < b.data.sort
  end)
end

return DataModel
