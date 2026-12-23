local XLuaHookMain = {}

local function LoadHook(path)
  local success, err = pcall(require, path)
  if not success then
    print("[XLuaHookMain] Failed to load " .. path .. ": " .. tostring(err))
  end
end

LoadHook("XLuaHook/UILogin/XLuaHookUILogin")
return XLuaHookMain
