local View = require("UISetting/UISettingView")
local CtrlCdk = require("UISetting/Cdk/UISettingCdkController")
local LanguageContrl = require("UISetting/UISettingLanguageController")
local CtrlGraphics = require("UISetting/Graphics/UISetting_GraphicsController")
local CtrlGraphics = require("UISetting/Graphics/UISetting_GraphicsController")
local CtrlPcGraphics = require("UISetting/PcGraphics/UISetting_PcGraphicsController")
local SwitchText = require("UISetting/SwitchText/UISettingSwitchTextController")
local DataModel = {Now_DamageFigure = 0, Now_BattleVideo = 0}
DataModel.TopRightConfig = {
  [1] = {
    txt = GetText(80606072),
    on_img = "UI/Setting/resource/Image_B",
    off_img = "UI/Setting/resource/Image_W",
    ui = "Group_Image"
  },
  [2] = {
    txt = GetText(80606093),
    on_img = "UI/Setting/resource/Sound_B",
    off_img = "UI/Setting/resource/Sound_W",
    ui = "Group_Sound"
  },
  [3] = {
    txt = GetText(80606130),
    on_img = "UI/Setting/resource/Other_B",
    off_img = "UI/Setting/resource/Other_W",
    ui = "Group_Cdk",
    init = function()
      CtrlCdk:Init()
    end
  }
}

function DataModel:GetTopRightConfigs()
  local t = {
    [1] = {
      txt = GetText(80606072),
      on_img = "UI/Setting/resource/Image_B",
      off_img = "UI/Setting/resource/Image_W",
      ui = "Group_Image"
    },
    [2] = {
      txt = GetText(80606093),
      on_img = "UI/Setting/resource/Sound_B",
      off_img = "UI/Setting/resource/Sound_W",
      ui = "Group_Sound"
    },
    [3] = {
      txt = GetText(80606130),
      on_img = "UI/Setting/resource/Other_B",
      off_img = "UI/Setting/resource/Other_W",
      ui = "Group_Cdk",
      init = function()
        CtrlCdk:Init()
      end
    }
  }
  if PlatformHelper.IsPC() then
    t[4] = {
      txt = GetText(80609345),
      on_img = "UI/Setting/resource/SettingPC_B",
      off_img = "UI/Setting/resource/SettingPC_W",
      ui = "Group_PC",
      init = function()
        CtrlPcGraphics:InitView()
      end
    }
  end
  if CommonTips.IsResEN() or GameSetting.fromRes == "JP" and GameSetting.platform == "StandaloneWindows64" then
    t[#t + 1] = {
      txt = GetText(80607148),
      on_img = "UI/Setting/LanguageOptions/Icon_Language_B",
      off_img = "UI/Setting/LanguageOptions/Icon_Language_W",
      ui = "Group_Language",
      init = function()
        SwitchText:Init()
      end
    }
  end
  return t
end

function DataModel:SelectRightTop(index)
  if DataModel.TopRightIndex then
    if index == DataModel.TopRightIndex then
      return
    end
    local config = DataModel:GetTopRightConfigs()[index]
    local old_element = View.Group_Tabs.StaticGrid_Tabs.grid[DataModel.TopRightIndex]
    old_element.Img_On:SetActive(false)
    View[DataModel:GetTopRightConfigs()[DataModel.TopRightIndex].ui]:SetActive(false)
    if config ~= nil then
      local funcInit = config.init
      if funcInit ~= nil then
        pcall(funcInit)
      end
    end
  end
  self:HideAllTaps()
  local element = View.Group_Tabs.StaticGrid_Tabs.grid[index]
  element.Img_On:SetActive(true)
  View[DataModel:GetTopRightConfigs()[index].ui]:SetActive(true)
  DataModel.TopRightIndex = index
  if index == 1 then
    CtrlGraphics:InitView()
    View.Group_Image.ScrollView_Image.Viewport.Content.self:SetLocalPositionY(0)
    View.Group_Image.ScrollView_Image.Viewport.Content.Group_PictureQuality.StaticGrid_Quality.grid.self:SetDataCount(table.count(DataModel.CA.resolutionList))
    View.Group_Image.ScrollView_Image.Viewport.Content.Group_PictureQuality.StaticGrid_Quality.grid.self:RefreshAllElement()
    DataModel:SetNewImageQuality(GameSetting.currentVisualQuality, 1)
    DataModel:InitBattleDisplay()
    DataModel:SetCityFPS(GameSetting.currentVisualFPS)
    DataModel:SetTrainMapFPS(GameSetting.currentVisualTrainFPS)
    View.Group_Image.ScrollView_Image.Viewport.Content.Group_DriveHorizon.Img_Box.StaticGrid_DriveHorizon.grid.self:SetDataCount(table.count(DataModel.CA.driveHorizonList))
    View.Group_Image.ScrollView_Image.Viewport.Content.Group_DriveHorizon.Img_Box.StaticGrid_DriveHorizon.grid.self:RefreshAllElement()
    DataModel:SetNewFar(GameSetting.currentVisualFar, 1)
    DataModel:SetShadow(GameSetting.currentVisualShadow, 1)
    DataModel:SetBloom(GraphicsSettingPrefsHelper.GetBloom(), 1)
    View.Group_Image.ScrollView_Image.Viewport.Content.Group_TextureQuality.Img_Box.StaticGrid_TextureQuality.grid.self:SetDataCount(table.count(DataModel.CA.textureQualityList))
    View.Group_Image.ScrollView_Image.Viewport.Content.Group_TextureQuality.Img_Box.StaticGrid_TextureQuality.grid.self:RefreshAllElement()
    DataModel:SetNewTextureLimit(GameSetting.currentTextureLimit, 1)
    DataModel:SetDamageFigure(DataModel.Now_DamageFigure, 1)
    DataModel:SetBattleVideo(DataModel.Now_BattleVideo, 1)
    if GameSetting.platform == "StandaloneWindows64" or GameSetting.platform == "StandaloneWindows" or GameSetting.platform == "WIN_DB" then
      View.Group_Image.ScrollView_Image.Viewport.Content.Group_MSAA.self:SetActive(false)
    else
      View.Group_Image.ScrollView_Image.Viewport.Content.Group_MSAA.self:SetActive(false)
    end
  end
end

function DataModel:SetImageQuality(quality)
  if quality == 0 then
    View.Group_ImageQuality.Btn_VeryLow:SetColor("#FFFFFF")
    View.Group_ImageQuality.Btn_Low:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_Medium:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_High:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_VeryHigh:SetColor("#6F6F6F")
  elseif quality == 1 then
    View.Group_ImageQuality.Btn_VeryLow:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_Low:SetColor("#FFFFFF")
    View.Group_ImageQuality.Btn_Medium:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_High:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_VeryHigh:SetColor("#6F6F6F")
  elseif quality == 2 then
    View.Group_ImageQuality.Btn_VeryLow:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_Low:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_Medium:SetColor("#FFFFFF")
    View.Group_ImageQuality.Btn_High:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_VeryHigh:SetColor("#6F6F6F")
  elseif quality == 3 then
    View.Group_ImageQuality.Btn_VeryLow:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_Low:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_Medium:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_High:SetColor("#FFFFFF")
    View.Group_ImageQuality.Btn_VeryHigh:SetColor("#6F6F6F")
  else
    View.Group_ImageQuality.Btn_VeryLow:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_Low:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_Medium:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_High:SetColor("#6F6F6F")
    View.Group_ImageQuality.Btn_VeryHigh:SetColor("#FFFFFF")
  end
end

local effectQualityKey = "battleEffectQuality"
local rolePriorityKey = "battleRolePriority"

local function effectLevel(value)
  if value and 0 <= value and value <= 4 then
    return value
  end
  return 2
end

local function showEffectLevel(group, level)
  local grid = group.StaticGrid_Quality.grid
  for i = 1, 5 do
    grid[i].Img_Selection:SetActive(i == level + 1)
  end
end

function DataModel:SetEffectQuality(level)
  local group = View.Group_Image.ScrollView_Image.Viewport.Content.Group_EffectQuality
  if not (group and group.self and level) or level < 0 or 4 < level or level % 1 ~= 0 then
    return
  end
  showEffectLevel(group, level)
  if PlayerPrefs.GetInt(effectQualityKey, -1) ~= level then
    PlayerPrefs.SetInt(effectQualityKey, level)
    PlayerPrefs.Save()
  end
end

function DataModel:StopPriorityTween()
  if self.priorityTween then
    DOTweenTools.KillTween(self.priorityTween)
    self.priorityTween = nil
  end
end

function DataModel:SetRolePriority(enabled, animate)
  local group = View.Group_Image.ScrollView_Image.Viewport.Content.Group_RolePriority
  if not group or not group.self then
    return
  end
  self:StopPriorityTween()
  self.rolePriority = enabled
  local value = enabled and 1 or 0
  if PlayerPrefs.GetInt(rolePriorityKey, 0) ~= value then
    PlayerPrefs.SetInt(rolePriorityKey, value)
    PlayerPrefs.Save()
  end
  local switch = group.Img_Switch
  switch:SetSprite(enabled and "UI/Setting/resource/slide_on" or "UI/Setting/resource/slide_off")
  local x = enabled and 43 or -43
  if animate then
    self.priorityTween = DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, x, 0.25, nil, function()
      self.priorityTween = nil
    end)
  else
    switch.Img_On:SetLocalPositionX(x)
  end
end

function DataModel:InitBattleDisplay()
  local content = View.Group_Image.ScrollView_Image.Viewport.Content
  local group = content.Group_EffectQuality
  if group and group.self then
    local grid = group.StaticGrid_Quality.grid.self
    grid:SetDataCount(5)
    grid:RefreshAllElement()
    local level = PlayerPrefs.GetInt(effectQualityKey, -1)
    if level < 0 or 4 < level then
      level = effectLevel(GameSetting.currentVisualQuality)
    end
    self:SetEffectQuality(level)
  end
  self:SetRolePriority(PlayerPrefs.GetInt(rolePriorityKey, 0) == 1, false)
end

function DataModel:SetNewImageQuality(index, isFirst)
  local num
  if isFirst then
    num = index
    local element = View.Group_Image.ScrollView_Image.Viewport.Content.Group_PictureQuality.StaticGrid_Quality.grid[index + 1]
    element.Img_Selection:SetActive(true)
  else
    num = index - 1
    if DataModel.IsGrey == true and num > DataModel.greyQualityMin then
      CommonTips.OpenTips(80601958)
      return
    end
    if GameSetting.currentVisualQuality then
      if num == GameSetting.currentVisualQuality then
        return
      end
      if PlayerData:GetHomeInfo().station_info.is_arrived ~= 2 then
        CommonTips.OpenTips(80608658)
        return
      end
      local old_element = View.Group_Image.ScrollView_Image.Viewport.Content.Group_PictureQuality.StaticGrid_Quality.grid[GameSetting.currentVisualQuality + 1]
      old_element.Img_Selection:SetActive(false)
    end
    local element = View.Group_Image.ScrollView_Image.Viewport.Content.Group_PictureQuality.StaticGrid_Quality.grid[index]
    element.Img_Selection:SetActive(true)
  end
  GameSetting:SetVisualQuality(num)
end

function DataModel:SetCityFPS(fps)
  local cityFPS = View.Group_Image.ScrollView_Image.Viewport.Content.Group_CityFPS.Img_Box
  if fps == 0 then
    cityFPS.Group_30Fps.Img_On.self:SetActive(true)
    cityFPS.Group_60Fps.Img_On.self:SetActive(false)
  elseif fps == 1 then
    cityFPS.Group_30Fps.Img_On.self:SetActive(false)
    cityFPS.Group_60Fps.Img_On.self:SetActive(true)
  end
  GraphicsSettingHelper.SetVisualFPS(fps)
end

function DataModel:SetTrainMapFPS(fps)
  local trainMapFPS = View.Group_Image.ScrollView_Image.Viewport.Content.Group_DriveFPS.Img_Box
  if fps == 0 then
    trainMapFPS.Group_30Fps.Img_On.self:SetActive(true)
    trainMapFPS.Group_60Fps.Img_On.self:SetActive(false)
  elseif fps == 1 then
    trainMapFPS.Group_30Fps.Img_On.self:SetActive(false)
    trainMapFPS.Group_60Fps.Img_On.self:SetActive(true)
  end
  GraphicsSettingHelper.SetVisualFPS(fps, false, true)
end

function DataModel:SetShadow(isShadow, isFirst)
  local switch = View.Group_Image.ScrollView_Image.Viewport.Content.Group_DriveShadow.Img_Switch
  if isFirst then
    if isShadow == 0 then
      switch:SetSprite("UI/Setting/resource/slide_off")
      switch.Img_On:SetLocalPositionX(-43)
    elseif isShadow == 1 then
      switch:SetSprite("UI/Setting/resource/slide_on")
      switch.Img_On:SetLocalPositionX(43)
    end
    return
  end
  if isShadow == 0 then
    DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, -43, 0.25, function()
      switch:SetSprite("UI/Setting/resource/slide_off")
      GraphicsSettingHelper.SetShadowQuality(isShadow)
    end)
  elseif isShadow == 1 then
    DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, 43, 0.25, function()
      switch:SetSprite("UI/Setting/resource/slide_on")
      GraphicsSettingHelper.SetShadowQuality(isShadow)
    end)
  end
end

function DataModel:SetBloom(isBloom, isFirst)
  local switch = View.Group_Image.ScrollView_Image.Viewport.Content.Group_Bloom.Img_Switch
  if isFirst then
    if isBloom == 0 then
      switch:SetSprite("UI/Setting/resource/slide_off")
      switch.Img_On:SetLocalPositionX(-43)
    elseif isBloom == 1 then
      switch:SetSprite("UI/Setting/resource/slide_on")
      switch.Img_On:SetLocalPositionX(43)
    end
    return
  end
  if isBloom == 0 then
    DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, -43, 0.25, function()
      switch:SetSprite("UI/Setting/resource/slide_off")
      GraphicsSettingHelper.SetVisualBloom(isBloom)
    end)
  elseif isBloom == 1 then
    DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, 43, 0.25, function()
      switch:SetSprite("UI/Setting/resource/slide_on")
      GraphicsSettingHelper.SetVisualBloom(isBloom)
    end)
  end
end

function DataModel:SetMSAA(isMSAA, isFirst)
  local switch = View.Group_Image.ScrollView_Image.Viewport.Content.Group_MSAA.Img_Switch
  if isFirst then
    if isMSAA == 0 then
      switch:SetSprite("UI/Setting/resource/slide_off")
      switch.Img_On:SetLocalPositionX(-43)
    elseif isMSAA == 1 then
      switch:SetSprite("UI/Setting/resource/slide_on")
      switch.Img_On:SetLocalPositionX(43)
    end
    return
  end
  if isMSAA == 0 then
    DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, -43, 0.25, function()
      switch:SetSprite("UI/Setting/resource/slide_off")
      local qs = CS.UnityEngine.QualitySettings
      local antiAliasing = GameSetting.SetAntiAliasing
      if antiAliasing ~= nil then
        GraphicsSettingHelper.SetMSAA(0)
        local cam = DataModel:FindCamera()
        if cam ~= nil then
          local MSAAProperty = CS.FRef.getProperty(TrainManager, "InternalTrainManager")
          if MSAAProperty ~= nil then
            cam.allowMSAA = false
          end
        end
      end
    end)
  elseif isMSAA == 1 then
    DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, 43, 0.25, function()
      switch:SetSprite("UI/Setting/resource/slide_on")
      local qs = CS.UnityEngine.QualitySettings
      local antiAliasing = GameSetting.SetAntiAliasing
      if antiAliasing ~= nil then
        GraphicsSettingHelper.SetMSAA(1)
        local cam = DataModel:FindCamera()
        if cam ~= nil and cam.allowMSAA ~= nil then
          cam.allowMSAA = true
        end
      end
    end)
  end
end

function DataModel:FindCamera()
  if TrainManager == nil then
    return nil
  end
  if TrainManager.FreeCamera:IsNull() == true or TrainManager.FreeCamera == nil then
    return nil
  end
  local camGO = TrainManager.FreeCamera.transform:Find("Main_Camera")
  if camGO:IsNull() or camGO == nil then
    return nil
  end
  local cam = camGO:GetComponent(typeof(CS.UnityEngine.Camera))
  if cam == nil then
    return nil
  end
  return cam
end

function DataModel:SetFar(isHorizon)
  if isHorizon == 0 then
    View.Group_Horizon.Btn_VeryClose:SetColor("#FFFFFF")
    View.Group_Horizon.Btn_Close:SetColor("#6F6F6F")
    View.Group_Horizon.Btn_Medium:SetColor("#6F6F6F")
    View.Group_Horizon.Btn_Far:SetColor("#6F6F6F")
  elseif isHorizon == 1 then
    View.Group_Horizon.Btn_VeryClose:SetColor("#6F6F6F")
    View.Group_Horizon.Btn_Close:SetColor("#FFFFFF")
    View.Group_Horizon.Btn_Medium:SetColor("#6F6F6F")
    View.Group_Horizon.Btn_Far:SetColor("#6F6F6F")
  elseif isHorizon == 2 then
    View.Group_Horizon.Btn_VeryClose:SetColor("#6F6F6F")
    View.Group_Horizon.Btn_Close:SetColor("#6F6F6F")
    View.Group_Horizon.Btn_Medium:SetColor("#FFFFFF")
    View.Group_Horizon.Btn_Far:SetColor("#6F6F6F")
  elseif isHorizon == 3 then
    View.Group_Horizon.Btn_VeryClose:SetColor("#6F6F6F")
    View.Group_Horizon.Btn_Close:SetColor("#6F6F6F")
    View.Group_Horizon.Btn_Medium:SetColor("#6F6F6F")
    View.Group_Horizon.Btn_Far:SetColor("#FFFFFF")
  end
end

function DataModel:SetNewFar(index, isFirst)
  local num
  if isFirst then
    num = index
    local element = View.Group_Image.ScrollView_Image.Viewport.Content.Group_DriveHorizon.Img_Box.StaticGrid_DriveHorizon.grid[index + 1]
    element.Img_On:SetActive(true)
  else
    num = index - 1
    if DataModel.IsGrey == true and num > DataModel.greyDriveHorizonMin then
      CommonTips.OpenTips(80601958)
      return
    end
    if GameSetting.currentVisualFar then
      if num == GameSetting.currentVisualFar then
        return
      end
      local old_element = View.Group_Image.ScrollView_Image.Viewport.Content.Group_DriveHorizon.Img_Box.StaticGrid_DriveHorizon.grid[GameSetting.currentVisualFar + 1]
      old_element.Img_On:SetActive(false)
    end
    local element = View.Group_Image.ScrollView_Image.Viewport.Content.Group_DriveHorizon.Img_Box.StaticGrid_DriveHorizon.grid[index]
    element.Img_On:SetActive(true)
  end
  GraphicsSettingHelper.SetViewFarValue(num)
end

function DataModel:SetTextureLimit(limit)
  if limit == 0 then
    View.Group_TextureQuality.Btn_Low:SetColor("#FFFFFF")
    View.Group_TextureQuality.Btn_Medium:SetColor("#6F6F6F")
    View.Group_TextureQuality.Btn_High:SetColor("#6F6F6F")
  elseif limit == 1 then
    View.Group_TextureQuality.Btn_Low:SetColor("#6F6F6F")
    View.Group_TextureQuality.Btn_Medium:SetColor("#FFFFFF")
    View.Group_TextureQuality.Btn_High:SetColor("#6F6F6F")
  elseif limit == 2 then
    View.Group_TextureQuality.Btn_Low:SetColor("#6F6F6F")
    View.Group_TextureQuality.Btn_Medium:SetColor("#6F6F6F")
    View.Group_TextureQuality.Btn_High:SetColor("#FFFFFF")
  end
end

function DataModel:SetNewTextureLimit(index, isFirst)
  local num
  if isFirst then
    num = index
    local element = View.Group_Image.ScrollView_Image.Viewport.Content.Group_TextureQuality.Img_Box.StaticGrid_TextureQuality.grid[index + 1]
    element.Img_On:SetActive(true)
  else
    num = index - 1
    if DataModel.IsGrey == true and num > DataModel.greyTextureQualityMin then
      CommonTips.OpenTips(80601958)
      return
    end
    if GameSetting.currentTextureLimit then
      if num == GameSetting.currentTextureLimit then
        return
      end
      if PlayerData:GetHomeInfo().station_info.is_arrived ~= 2 then
        CommonTips.OpenTips(80608113)
        return
      end
      local old_element = View.Group_Image.ScrollView_Image.Viewport.Content.Group_TextureQuality.Img_Box.StaticGrid_TextureQuality.grid[GameSetting.currentTextureLimit + 1]
      old_element.Img_On:SetActive(false)
    end
    local element = View.Group_Image.ScrollView_Image.Viewport.Content.Group_TextureQuality.Img_Box.StaticGrid_TextureQuality.grid[index]
    element.Img_On:SetActive(true)
  end
  GameSetting:SetTextureLimit(num)
end

function DataModel:SetDamageFigure(isDamage, isFirst)
  local switch = View.Group_Image.ScrollView_Image.Viewport.Content.Group_DamageFigure.Img_Switch
  if isFirst then
    if isDamage == 1 then
      switch:SetSprite("UI/Setting/resource/slide_off")
      switch.Img_On:SetLocalPositionX(-43)
    elseif isDamage == 0 then
      switch:SetSprite("UI/Setting/resource/slide_on")
      switch.Img_On:SetLocalPositionX(43)
    end
    return
  end
  if isDamage == 0 then
    DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, -43, 0.25, function()
      switch:SetSprite("UI/Setting/resource/slide_off")
      PlayerPrefs.SetInt("damageFigue", 1)
      DataModel.Now_DamageFigure = 1
    end)
  elseif isDamage == 1 then
    DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, 43, 0.25, function()
      switch:SetSprite("UI/Setting/resource/slide_on")
      PlayerPrefs.SetInt("damageFigue", 0)
      DataModel.Now_DamageFigure = 0
    end)
  end
end

function DataModel:SetBattleVideo(isOpen, isFirst)
  local switch = View.Group_Image.ScrollView_Image.Viewport.Content.Group_BattleVideo.Img_Switch
  if isFirst then
    if isOpen == 1 then
      switch:SetSprite("UI/Setting/resource/slide_off")
      switch.Img_On:SetLocalPositionX(-43)
    elseif isOpen == 0 then
      switch:SetSprite("UI/Setting/resource/slide_on")
      switch.Img_On:SetLocalPositionX(43)
    end
    return
  end
  if isOpen == 0 then
    DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, -43, 0.25, function()
      switch:SetSprite("UI/Setting/resource/slide_off")
      PlayerPrefs.SetInt("battleVideo", 1)
      DataModel.Now_BattleVideo = 1
    end)
  elseif isOpen == 1 then
    DOTweenTools.DOLocalMoveXCallback(switch.Img_On.transform, 43, 0.25, function()
      switch:SetSprite("UI/Setting/resource/slide_on")
      PlayerPrefs.SetInt("battleVideo", 0)
      DataModel.Now_BattleVideo = 0
    end)
  end
end

function DataModel:ResetImgValue()
  local function callback()
    DataModel:SetNewImageQuality(GameSetting.defaultQuality + 1)
    
    DataModel:SetEffectQuality(effectLevel(GameSetting.defaultQuality))
    DataModel:SetRolePriority(false, false)
    DataModel:SetCityFPS(1)
    DataModel:SetTrainMapFPS(1)
    DataModel:SetNewFar(GameSetting.defaultDriveHorizon + 1)
    DataModel:SetShadow(GameSetting.defaultShadow)
    DataModel:SetBloom(GameSetting.defaultBloom)
    DataModel:SetNewTextureLimit(GameSetting.defaultTextureQuality + 1)
    DataModel:SetDamageFigure(1)
  end
  
  CommonTips.OnPrompt(GetText(80607633), nil, nil, callback)
end

function DataModel:ResetMusicValue()
  DataModel:SetSliderBG(8)
  DataModel:SetSliderMusic(8)
  DataModel:SetSliderRoleCV(8)
end

function DataModel:SetSliderBG(value)
  DataModel.Now_Bg = value
  View.Group_Sound.Group_MusicVolume.Img_Box.Slider_MusicVolume:SetSliderValue(DataModel.Now_Bg)
  View.Group_Sound.Group_MusicVolume.Img_Box.Slider_MusicVolume.Group_Base.Img_SoundValue.Txt_:SetText(math.floor(DataModel.Now_Bg))
end

function DataModel:SetSliderMusic(value)
  DataModel.Now_Music = value
  View.Group_Sound.Group_EffectVolume.Img_Box.Slider_MusicVolume:SetSliderValue(DataModel.Now_Music)
  View.Group_Sound.Group_EffectVolume.Img_Box.Slider_MusicVolume.Group_Base.Img_SoundValue.Txt_:SetText(math.floor(DataModel.Now_Music))
end

function DataModel:SetSliderRoleCV(value)
  DataModel.Now_RoleCV = value
  View.Group_Sound.Group_CvVolume.Img_Box.Slider_MusicVolume:SetSliderValue(DataModel.Now_RoleCV)
  View.Group_Sound.Group_CvVolume.Img_Box.Slider_MusicVolume.Group_Base.Img_SoundValue.Txt_:SetText(math.floor(DataModel.Now_RoleCV))
end

function DataModel:UpdateSound(index)
  if index == 1 then
    local value = DataModel.SoundList[DataModel.Now_Bg]
    SoundManager:SetBGMVolumePercent(value)
    DataModel.lastBg = DataModel.Now_Bg
    PlayerPrefs.SetInt("bg", DataModel.Now_Bg)
  end
  if index == 2 then
    local value = DataModel.SoundList[DataModel.Now_Music]
    SoundManager:SetSoundVolumePercent(value)
    DataModel.lastMusic = DataModel.Now_Music
    PlayerPrefs.SetInt("music", DataModel.Now_Music)
  end
  if index == 3 then
    local value = DataModel.SoundList[DataModel.Now_RoleCV]
    SoundManager:SetRoleVolumePercent(value)
    DataModel.lastRoleCV = DataModel.Now_RoleCV
    PlayerPrefs.SetInt("roleCV", DataModel.Now_RoleCV)
  end
end

function DataModel:GetTapUI(index)
  return View[DataModel:GetTopRightConfigs()[index].ui]
end

function DataModel:HideAllTaps()
  for k, v in pairs(DataModel:GetTopRightConfigs()) do
    self:GetTapUI(k):SetActive(false)
  end
end

return DataModel
