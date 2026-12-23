local platform = GameSetting.platform
if platform ~= "StandaloneWindows64" and platform ~= "StandaloneWindows" and platform ~= "WIN_DB" then
  return
end

local function Trace(message)
  local line = "[LoginInput] v=1 " .. message
  local ok = pcall(function()
    CS.UnityEngine.Debug.Log(line)
  end)
  if not ok then
    pcall(print, line)
  end
end

local function HasGamepad()
  local names = CS.UnityEngine.Input.GetJoystickNames()
  for i = 0, names.Length - 1 do
    local name = names[i]
    if name and name ~= "" then
      return true
    end
  end
  return false
end

local success, connected = CommonHelper.SafeCallCsFunc(HasGamepad)
local initLog = "event=init platform=" .. platform
if not success then
  Trace(initLog .. " gamepad=unknown status=enum_error")
  return
end
if not connected then
  Trace(initLog .. " gamepad=false status=skipped")
  return
end
local ViewFunction = require("UILogin/UILoginViewFunction")
local originalClick = ViewFunction.Login_Btn_Enter_Click

local function IsGamepadSubmit()
  return CS.UnityEngine.Input.GetKeyDown(CS.UnityEngine.KeyCode.JoystickButton0)
end

local function Sample(read)
  local ok, value = CommonHelper.SafeCallCsFunc(read)
  if ok and value ~= nil then
    return tostring(value)
  end
  return "unknown"
end

local function GetSelection()
  local system = CS.UnityEngine.EventSystems.EventSystem.current
  if not system then
    return "no_system"
  end
  local selected = system.currentSelectedGameObject
  if not selected then
    return "none"
  end
  return selected.name == "Btn_Enter" and "enter" or "other"
end

local sequence = 0
local counts = {}

local function TraceEnter(reason, blocked, button0)
  sequence = sequence + 1
  local count = (counts[reason] or 0) + 1
  counts[reason] = count
  if 24 < count and count % 100 ~= 0 then
    return
  end
  local message = string.format("event=enter seq=%d action=%s reason=%s count=%d", sequence, blocked and "block" or "allow", reason, count) .. " frame=" .. Sample(function()
    return CS.UnityEngine.Time.frameCount
  end) .. " ms=" .. Sample(function()
    return math.floor(CS.UnityEngine.Time.realtimeSinceStartup * 1000)
  end)
  if reason ~= "direct" then
    message = message .. " button0=" .. button0 .. " submit=" .. Sample(function()
      return CS.UnityEngine.Input.GetButtonDown("Submit")
    end) .. " returnKey=" .. Sample(function()
      return CS.UnityEngine.Input.GetKeyDown(CS.UnityEngine.KeyCode.Return)
    end) .. " keypadEnter=" .. Sample(function()
      return CS.UnityEngine.Input.GetKeyDown(CS.UnityEngine.KeyCode.KeypadEnter)
    end) .. " space=" .. Sample(function()
      return CS.UnityEngine.Input.GetKeyDown(CS.UnityEngine.KeyCode.Space)
    end) .. " mouseUp=" .. Sample(function()
      return CS.UnityEngine.Input.GetMouseButtonUp(0)
    end) .. " selected=" .. Sample(GetSelection)
  end
  Trace(message)
end

local function OnEnterClick(btn, str)
  if not btn then
    pcall(TraceEnter, "direct", false)
  else
    local ok, pressed = CommonHelper.SafeCallCsFunc(IsGamepadSubmit)
    if ok and pressed then
      pcall(TraceEnter, "button0", true, "true")
      return
    elseif ok then
      pcall(TraceEnter, "no_button0", false, "false")
    else
      pcall(TraceEnter, "input_error", false, "unknown")
    end
  end
  return originalClick(btn, str)
end

ViewFunction.Login_Btn_Enter_Click = OnEnterClick
Trace(initLog .. " gamepad=true status=installed")
local timerName = "XLuaHookLoginInput"
local checks = 0
TimerMgr:Start(timerName, 0.25, function()
  local login = package.loaded["UILogin/UILoginLuaBehaviour"]
  checks = checks + 1
  if type(login) ~= "table" then
    if 240 <= checks then
      TimerMgr:Stop(timerName)
      Trace("event=bind status=timeout")
    end
    return
  end
  TimerMgr:Stop(timerName)
  local callbacks = login[3]
  local active = type(callbacks) == "table" and callbacks.Login_Btn_Enter_Click == OnEnterClick
  Trace("event=bind sameTable=" .. tostring(callbacks == ViewFunction) .. " hookActive=" .. tostring(active))
end)
