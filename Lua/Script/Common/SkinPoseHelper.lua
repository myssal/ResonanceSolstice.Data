local SkinPoseHelper = {}
local PlayerPrefsKey = "SkinPoseIndex"

local function GetExtraSpineList(viewId)
  local viewCA = PlayerData:GetFactoryData(viewId, "UnitViewFactory")
  return viewCA and viewCA.extraSpineList or {}
end

function SkinPoseHelper.GetPoseIndex(viewId)
  local extraSpineList = GetExtraSpineList(viewId)
  local poseIndex = tonumber(PlayerData:GetPlayerPrefs("int", PlayerPrefsKey .. viewId)) or 0
  if poseIndex < 0 or poseIndex > #extraSpineList then
    return 0
  end
  return poseIndex
end

function SkinPoseHelper.SetPoseIndex(viewId, poseIndex)
  local extraSpineList = GetExtraSpineList(viewId)
  poseIndex = tonumber(poseIndex) or 0
  if poseIndex < 0 or poseIndex > #extraSpineList then
    poseIndex = 0
  end
  PlayerData:SetPlayerPrefs("int", PlayerPrefsKey .. viewId, poseIndex)
  return poseIndex
end

function SkinPoseHelper.NextPoseIndex(viewId)
  local extraSpineList = GetExtraSpineList(viewId)
  local poseIndex = SkinPoseHelper.GetPoseIndex(viewId) + 1
  if poseIndex > #extraSpineList then
    poseIndex = 0
  end
  return SkinPoseHelper.SetPoseIndex(viewId, poseIndex)
end

function SkinPoseHelper.GetViewId(viewId, isSpine2)
  if isSpine2 == true or tonumber(isSpine2) == 1 then
    return viewId
  end
  local poseIndex = SkinPoseHelper.GetPoseIndex(viewId)
  if 0 < poseIndex then
    return GetExtraSpineList(viewId)[poseIndex].id
  end
  return viewId
end

function SkinPoseHelper.GetDefaultIdleName(viewCA)
  local idleName = "idle"
  local idleListId = viewCA and viewCA.SpineIdleListId
  if idleListId and 0 < idleListId then
    local idleListCA = PlayerData:GetFactoryData(idleListId, "ListFactory")
    local idleInfo = idleListCA and idleListCA.posterGirlIdleList and idleListCA.posterGirlIdleList[1]
    if idleInfo and idleInfo.idleName and idleInfo.idleName ~= "" then
      idleName = idleInfo.idleName
    end
  end
  return idleName
end

function SkinPoseHelper.GetDisplayPose(viewCA, poseIndex)
  local pose = viewCA.extraSpineList and viewCA.extraSpineList[poseIndex]
  local poseCA = pose and PlayerData:GetFactoryData(pose.id, "UnitViewFactory") or viewCA
  return poseCA, not (not pose or string.nilorempty(pose.prefabUrl)) and pose.prefabUrl or poseCA.prefabUrl
end

function SkinPoseHelper.GetPosterGirlPose(viewCA, poseIndex, slotIndex)
  local poseCA, prefabUrl = SkinPoseHelper.GetDisplayPose(viewCA, poseIndex)
  return poseCA, slotIndex == 1 and prefabUrl or nil
end

local PrefabSpine = {}
PrefabSpine.__index = PrefabSpine

function PrefabSpine:IsCurrent()
  return not self.instance:IsNull() and self.instance.activeSelf
end

function PrefabSpine:SetAction(name, loop)
  local function play()
    local skeleton = self.animation.skeleton
    
    if skeleton and skeleton.Data:FindAnimation(name) then
      self.animation.AnimationState:SetAnimation(0, name, loop)
    end
  end
  
  if self.animation.AnimationState then
    play()
  else
    self.waitingForIdle = true
    self.owner:StartC(LuaUtil.cs_generator(function()
      repeat
        coroutine.yield(nil)
        if not self:IsCurrent() then
          return
        end
      until self.animation.AnimationState
      play()
      self.waitingForIdle = false
    end))
  end
end

function PrefabSpine:SetClickAction(name, onComplete)
  if self.waitingForIdle or self.clickEntry or not self:IsCurrent() then
    return false
  end
  local animation = self.animation
  local tracks = animation.AnimationState
  if not (tracks and animation.skeleton) or not animation.skeleton.Data:FindAnimation(name) then
    return false
  end
  local entry = tracks:SetAnimation(0, name, false)
  self.clickEntry = entry
  self.owner:StartC(LuaUtil.cs_generator(function()
    repeat
      coroutine.yield(nil)
      if not self:IsCurrent() or tracks:GetCurrent(0) ~= entry then
        self.clickEntry = nil
        return
      end
    until entry.IsComplete
    self.clickEntry = nil
    onComplete()
  end))
  return true
end

local function FitPrefabToScreen(target, baseScale, instance, owner)
  local designWidth = GameSetting.screenWidthDefault
  local designHeight = GameSetting.screenHeightDefault
  local lastWidth, lastHeight
  
  local function refresh()
    local width, height = Screen.width, Screen.height
    if width <= 0 or height <= 0 or width == lastWidth and height == lastHeight then
      return
    end
    lastWidth, lastHeight = width, height
    local widthRatio, heightRatio = width / designWidth, height / designHeight
    local scale = baseScale * math.max(widthRatio, heightRatio) / math.min(widthRatio, heightRatio)
    target:SetLocalScale(Vector3(scale, scale, 1))
  end
  
  refresh()
  owner:StartC(LuaUtil.cs_generator(function()
    while true do
      coroutine.yield(nil)
      if instance:IsNull() or not instance.activeSelf then
        return
      end
      refresh()
    end
  end))
end

function SkinPoseHelper.SetPosterGirlPrefab(host, path, owner, viewCA, group)
  host:HideDynamicGameObject()
  host:DestroyDynamicGameObject()
  if group then
    group:SetLocalScale(Vector3.one)
  end
  local show = type(path) == "string" and path ~= ""
  host:SetActive(show)
  if not show then
    return
  end
  host:Init()
  local loaded, err = pcall(function()
    host:SetDynamicGameObject(path, 0, 0)
  end)
  if not loaded then
    logError("\231\156\139\230\157\191\229\168\152\233\162\132\229\136\182\228\189\147\229\138\160\232\189\189\229\164\177\232\180\165: " .. path .. " " .. tostring(err))
    return
  end
  local instance = host.transform:GetChild(host.transform.childCount - 1).gameObject
  if viewCA then
    host:SetLocalPosition(Vector3(viewCA.spineX, viewCA.spineY, 0))
    if group then
      host:SetLocalScale(Vector3(viewCA.spineScale, viewCA.spineScale, 1))
    end
    FitPrefabToScreen(group or host, group and 1 or viewCA.spineScale, instance, owner)
  end
  local animation = instance:GetComponentInChildren(typeof(CS.Spine.Unity.SkeletonAnimation), true)
  if not animation or not animation.skeletonDataAsset then
    return nil, true
  end
  if animation.skeletonDataAsset.name == "LH_Mabel_Xmas_SkeletonData" then
    pcall(function()
      if xlua.import_type("HotUpdate.Mabel.MabelPortrait") then
        CS.HotUpdate.Mabel.MabelPortrait.Watch(animation)
      end
    end)
  end
  local driver = animation:GetComponent(typeof(CS.Seven.UISpineAnimation))
  animation.autoUpdate = not driver or not driver.enabled
  return setmetatable({
    owner = owner,
    instance = instance,
    animation = animation
  }, PrefabSpine), true
end

function SkinPoseHelper.SetDetailPrefab(spine, path, viewCA, owner, baseOrder)
  local parent = spine.transform.parent
  local anchor = parent:Find("Live2DPrefab")
  if string.nilorempty(path) then
    if anchor then
      SkinPoseHelper.SetPosterGirlPrefab(anchor:GetComponent(typeof(CS.Seven.UIGroup)), nil)
    end
    return
  end
  local host
  if anchor then
    host = anchor:GetComponent(typeof(CS.Seven.UIGroup))
  else
    local obj = CS.UnityEngine.GameObject("Live2DPrefab")
    obj.layer = spine.transform.gameObject.layer
    anchor = obj:AddComponent(typeof(CS.UnityEngine.RectTransform))
    anchor:SetParent(parent, false)
    anchor:SetSiblingIndex(spine.transform:GetSiblingIndex() + 1)
    local renderer = spine.transform:GetComponent(typeof(CS.UnityEngine.MeshRenderer))
    local sorting = obj:AddComponent(typeof(CS.UnityEngine.Rendering.SortingGroup))
    sorting.sortingLayerID = renderer.sortingLayerID
    sorting.sortingOrder = baseOrder or renderer.sortingOrder - owner.CurrOrder
    host = obj:AddComponent(typeof(CS.Seven.UIGroup))
    host.root = owner
    host:Init()
  end
  host:SetOrder(owner.CurrOrder)
  local adapter, loaded = SkinPoseHelper.SetPosterGirlPrefab(host, path, owner, viewCA)
  if not loaded then
    host:SetActive(false)
    return
  end
  if adapter then
    adapter:SetAction(SkinPoseHelper.GetDefaultIdleName(viewCA), true)
  end
  return {
    host = host,
    spine = adapter,
    restX = viewCA.spineX
  }
end

return SkinPoseHelper
