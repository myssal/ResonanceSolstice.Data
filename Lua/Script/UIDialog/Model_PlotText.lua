local View = require("UIDialog/UIDialogView")
local base = require("UIDialog/Model_PlotBase")
local DataModel = require("UIDialog/UIDialogDataModel")
local DialogReviewDataModel = require("UIDialogReview/UIDialogReviewDataModel")
local Controller
local PlotText = Class.New("PlotText", base)

function PlotText:Ctor()
end

local plotCA, dialogObj, finish, finishTween, textList, textCount, curIndex, time, timer, pause

local function ReplaceName(content)
  if content ~= nil and plotCA.isReplaceName then
    local userInfo = PlayerData:GetUserInfo()
    local playerName = ""
    if userInfo ~= nil then
      playerName = userInfo.role_name
    end
    content = string.gsub(content, plotCA.replaceType, playerName)
  end
  return content
end

local function OpenDialogView()
  View.Btn_Dialog.self:SetActive(true)
end

function PlotText.Ctor()
  timer = 0
  pause = false
  finish = false
  finishTween = false
  View.Btn_Dialog.Img_Continue:SetActive(false)
  OpenDialogView()
  if CommonTips.IsResEN() then
    View.Btn_Dialog.Txt_Dialog:SetActive(false)
    dialogObj = View.Btn_Dialog.Txt_DialogEN
  else
    View.Btn_Dialog.Txt_DialogEN:SetActive(false)
    dialogObj = View.Btn_Dialog.Txt_Dialog
  end
  if not Controller then
    Controller = require("UIDialog/Model_PlotController")
  end
end

local portraitLoadVersion = 0

local function PlayPortraitAction(spine, ca)
  if ca.prepareAniName and ca.prepareAniName ~= "" then
    if ca.prepareAniDuration == 0 then
      local version = portraitLoadVersion
      spine:SetAction(ca.prepareAniName, false, true, function()
        if version == portraitLoadVersion then
          spine:SetAction(ca.aniName, ca.isLoop, ca.isChangeImmediately)
        end
      end)
    elseif ca.prepareAniDuration > 0 then
      spine:SetAction(ca.prepareAniName, ca.isLoop, ca.isChangeImmediately)
    end
  else
    spine:SetAction(ca.aniName, ca.isLoop, ca.isChangeImmediately)
  end
end

local function UpdatePortraitSpine(spine, animation, previousAsset, ca)
  local renderer = spine:GetComponent(typeof(CS.UnityEngine.MeshRenderer))
  local meshFilter = spine:GetComponent(typeof(CS.UnityEngine.MeshFilter))
  local asset = animation.skeletonDataAsset
  
  local function HasPortraitMesh()
    return asset and asset.IsLoaded and animation.valid and animation.skeleton and animation.skeleton.Data == asset:GetSkeletonData(true) and meshFilter.sharedMesh ~= nil
  end
  
  local changed = asset ~= previousAsset
  if asset and changed then
    PlayPortraitAction(spine, ca)
  end
  
  local function ShowReadyMesh()
    local prepare = ca.prepareAniName
    if prepare and prepare ~= "" and ca.prepareAniDuration == 0 and not animation.skeleton.Data:FindAnimation(prepare) then
      if ca.aniName and animation.skeleton.Data:FindAnimation(ca.aniName) then
        spine:SetAction(ca.aniName, ca.isLoop, ca.isChangeImmediately)
      else
        spine:SetAction("idle", true, true)
      end
    elseif not changed then
      PlayPortraitAction(spine, ca)
    end
    renderer.forceRenderingOff = false
  end
  
  if HasPortraitMesh() then
    ShowReadyMesh()
    return
  end
  renderer.forceRenderingOff = true
  if asset then
    local version = portraitLoadVersion
    View.self:StartC(LuaUtil.cs_generator(function()
      repeat
        coroutine.yield(nil)
        if version ~= portraitLoadVersion or animation.skeletonDataAsset ~= asset or not spine.gameObject.activeSelf then
          return
        end
      until HasPortraitMesh()
      ShowReadyMesh()
    end))
  end
end

local portraitSpeaker, paintOrigin

function PlotText.ClearPortrait()
  portraitLoadVersion = portraitLoadVersion + 1
  portraitSpeaker = nil
  local face = View.Img_Face
  face.SpineAnimation_Role:SetActive(false)
  face.Img_Paint:SetActive(false)
  face:SetActive(false)
  if paintOrigin then
    face.Img_Paint:SetLocalPosition(paintOrigin)
    paintOrigin = nil
  end
end

local function ShowSpine(portrait)
  local ca = PlayerData:GetFactoryData(portrait.roleSpine, "PlotFactory")
  local data = ca and ca.unitViewID and ca.unitViewID > 0 and PlayerData:GetFactoryData(ca.unitViewID, "UnitViewFactory")
  if not (data and data.spineUrl) or data.spineUrl == "" then
    return false
  end
  local spine = View.Img_Face.SpineAnimation_Role
  View.Img_Face.Img_Paint:SetActive(false)
  local animation = spine:GetComponent(typeof(CS.Spine.Unity.SkeletonAnimation))
  local previousAsset = animation.skeletonDataAsset
  spine:SetData(data.spineUrl)
  spine:SetLocalScale(Vector3(portrait.scaleX, portrait.scaleY, 1))
  spine:SetLocalPosition(Vector3(portrait.offsetX, portrait.offsetY, spine.transform.localPosition.z))
  spine:SetActive(true)
  View.Img_Face:SetActive(true)
  UpdatePortraitSpine(spine, animation, previousAsset, ca)
  return true
end

local function ShowPaint(portrait)
  local ca = PlayerData:GetFactoryData(portrait.role, "PlotFactory")
  local unit = ca and ca.unitID and ca.unitID > 0 and PlayerData:GetFactoryData(ca.unitID, "UnitFactory")
  local data = unit and PlayerData:GetFactoryData(unit.viewId, "UnitViewFactory")
  local images = data and data.plotResList
  local image = images and images[math.min(ca.portraitIndex, #images)]
  if not (image and image.plotResUrl) or image.plotResUrl == "" then
    return false
  end
  View.Img_Face.SpineAnimation_Role:SetActive(false)
  local role = View.Img_Face.Img_Paint
  local index = ca.faceIndex
  if 0 < index and index <= table.count(ca.faces) then
    role.Img_Face:SetPos(ca.faceX, ca.faceY)
    role.Img_Face:SetSprite(ca.faces[index].face)
  elseif ca.exchangeEffect ~= "FadeOut" then
    role.Img_Face:ClearSprite()
  end
  paintOrigin = paintOrigin or role.transform.localPosition
  role:SetSprite(image.plotResUrl)
  role:SetLocalScale(Vector3(portrait.scaleX, portrait.scaleY, 1))
  role:SetLocalPosition(Vector3(paintOrigin.x + portrait.offsetX, paintOrigin.y + portrait.offsetY, paintOrigin.z))
  role:SetActive(true)
  View.Img_Face:SetActive(true)
  return true
end

local function SetPortrait(portrait, speaker)
  if portrait then
    portraitLoadVersion = portraitLoadVersion + 1
    local shown
    if portrait.roleSpine and portrait.roleSpine > 0 then
      shown = ShowSpine(portrait)
    elseif portrait.role and 0 < portrait.role then
      shown = ShowPaint(portrait)
    end
    if shown then
      portraitSpeaker = speaker
      return
    end
  end
  PlotText.ClearPortrait()
end

local function SetSpeakerName()
  if textCount == 0 or textList[curIndex].speakerName == nil or textList[curIndex].speakerName == "" then
    View.Img_Speaker.self:SetActive(false)
  else
    View.Img_Speaker.self:SetActive(true)
    View.Img_Speaker.Txt_Speaker:SetText(ReplaceName(textList[curIndex].speakerName))
  end
end

local function SetContent()
  finishTween = false
  if textCount == 0 then
    finishTween = true
    dialogObj:SetActive(false)
    return
  end
  if not DataModel.GetIsAuto() then
    local uiSoundConfig = PlayerData:GetFactoryData(99900002, "ConfigFactory")
    local soundId = uiSoundConfig.PlotTextChange
    if 0 < soundId then
      local sound = SoundManager:CreateSound(soundId)
      if sound ~= nil then
        sound:Play()
      end
    end
  end
  dialogObj:SetActive(true)
  dialogObj:SetTweenContent(ReplaceName(textList[curIndex].content), function()
    finishTween = true
    if DataModel.plotCVSound ~= nil and DataModel.plotCVSound.audioSource ~= nil then
      local remainingTime = DataModel.plotCVSound.audioSource.clip.length - DataModel.plotCVSound.audioSource.time + 1
      if remainingTime > DataModel.intervalTime then
        time = DataModel.GetCurrentScaleValue(remainingTime)
      else
        time = DataModel.GetCurrentScaleValue(DataModel.intervalTime)
      end
    end
  end, DataModel.GetCurrentScaleValue(DataModel.perCharSpeed))
end

local function AutoFillID(productId)
  local length = #productId
  length = 8 - length
  if 0 < length then
    return tonumber("206" .. string.rep("0", length) .. productId)
  else
    return tonumber(productId)
  end
end

local DefaultCVKey = "CV"

local function HandleExtend(rows)
  for _, v in ipairs(rows) do
    if v.extend and v.extend ~= "" then
      local extendSplit = string.split(v.extend, "&&")
      local extendInfo = {}
      for _, str in pairs(extendSplit) do
        local splitStr = string.split(str, "=")
        if 0 < #splitStr then
          extendInfo[splitStr[1]] = splitStr[2]
        end
      end
      local url = extendInfo[DefaultCVKey]
      if url and not string.contains(url, "Sound") then
        v.cvPath = "Sound/CV_Japanese/" .. url
      end
      url = extendInfo.face
      if url then
        if url == "\229\133\179\233\151\173" then
          v.face = 0
        else
          v.face = AutoFillID(url)
        end
      else
        v.face = nil
      end
    end
  end
end

function PlotText.MatchesGender(ca)
  return (ca.textTypeInt ~= 1 or DataModel.isBoy ~= false) and (ca.textTypeInt ~= 2 or not DataModel.isBoy)
end

local function GetFaceID(row)
  if row.faceID == 0 then
    return 0
  end
  return row.face or row.faceID or -1
end

local function CanContinuePortrait(rows, speaker)
  local name = rows[1].speakerName
  if not (speaker and name) or name == "" then
    return false
  end
  if name == speaker then
    return true
  end
  for i = 2, #rows do
    local id = GetFaceID(rows[i])
    if id ~= -1 then
      return id == 0
    end
  end
  return false
end

local function GetPortraitChange(ca, index)
  local row = ca.contextList[index]
  if not row then
    return nil, false
  end
  local id = GetFaceID(row)
  if id == 0 then
    return nil, false
  elseif 0 < id then
    return PlayerData:GetFactoryData(id, "PlotFactory"), false
  elseif index == 1 and (ca.roleSpine and 0 < ca.roleSpine or ca.role and 0 < ca.role) then
    return ca, false
  end
  return nil, true
end

local function PlaySound()
  local cvPath = textList[curIndex] and textList[curIndex].cvPath
  DataModel.PlayPlotSound(cvPath)
end

local function SetValue()
  timer = 0
  curIndex = curIndex + 1
  DialogReviewDataModel.contentId = curIndex
  SetSpeakerName()
  PlaySound()
  SetContent()
  local row = textList[curIndex]
  local portrait, inherit = GetPortraitChange(plotCA, curIndex)
  if inherit and (1 < curIndex or CanContinuePortrait(textList, portraitSpeaker)) then
    portraitSpeaker = row.speakerName
  else
    SetPortrait(portrait, row and row.speakerName)
  end
end

function PlotText:OnStart(ca)
  time = DataModel.GetCurrentScaleValue(DataModel.intervalTime)
  plotCA = ca
  textList = plotCA.contextList
  HandleExtend(textList)
  textCount = #textList
  curIndex = 0
  if not PlotText.MatchesGender(ca) then
    finish = true
    return
  end
  dialogObj:SetAlignment(ca.alignmentInt)
  SetValue()
  if textCount == 0 then
    finish = true
  end
end

function PlotText:OnUpdate()
  if finish then
    return
  end
  DataModel.SkipCurrentNode(function()
    time = DataModel.GetCurrentScaleValue(DataModel.intervalTime)
    if dialogObj ~= nil and dialogObj:IsNull() and not finishTween then
      dialogObj:CompleteTween()
    end
  end)
  View.Btn_Dialog.Img_Continue:SetActive(DataModel.GetIsAuto() == false and finishTween)
  if DataModel.GetIsAuto() and finishTween and curIndex < textCount and not pause then
    timer = timer + Time.deltaTime
    if timer >= time then
      SetValue()
    end
  end
  if (textCount == 0 or curIndex == textCount) and finishTween then
    if 0 < plotCA.keepTime then
      timer = timer + Time.deltaTime
      if timer >= plotCA.keepTime then
      else
        return
      end
    end
    if DataModel.GetIsAuto() then
      timer = timer + Time.deltaTime
      if timer >= time then
        finish = true
      end
    end
  end
  if Input.GetMouseButtonDown(0) and not pause then
    local obj = PlotManager:GetRaycastHitObj(Input.mousePosition)
    if obj ~= nil and obj == View.Btn_Dialog.self.gameObject then
      if curIndex < textCount then
        if finishTween == false then
          dialogObj:CompleteTween()
        else
          SetValue()
        end
      elseif textCount == 0 or finishTween then
        finish = true
      else
        dialogObj:CompleteTween()
      end
    end
  end
end

function PlotText:PauseTween()
  if dialogObj ~= nil and dialogObj:IsNull() and not finishTween then
    dialogObj:PauseTween()
  end
  pause = true
end

function PlotText:ContinueTween()
  if dialogObj ~= nil and dialogObj:IsNull() and not finishTween then
    dialogObj:PlayTween()
  end
  pause = false
end

function PlotText.GetState()
  if finish then
    View.Btn_Dialog.Img_Continue:SetActive(false)
    require("UIDialogTips/UIDialogTipsController").CloseTips(1.0 / DataModel.GetCurrentScaleValue(1))
  end
  return finish
end

local function GetLastPortrait(ca, previous)
  while ca do
    local rows = ca.contextList
    if #rows == 0 then
      return nil
    end
    HandleExtend(rows)
    for index = #rows, 1, -1 do
      local portrait, inherit = GetPortraitChange(ca, index)
      if not inherit then
        return portrait
      end
    end
    if not previous then
      return nil
    end
    local priorRows = previous.ca.contextList
    if #priorRows == 0 or not CanContinuePortrait(rows, priorRows[#priorRows].speakerName) then
      return nil
    end
    ca, previous = previous.ca, previous.previous
  end
end

function PlotText.SetLastValue(ca, previous)
  plotCA = ca
  textList = ca.contextList
  textCount = #textList
  curIndex = textCount
  dialogObj:SetActive(0 < textCount)
  if 0 < textCount then
    dialogObj:SetAlignment(ca.alignmentInt)
    dialogObj:SetText(ReplaceName(textList[textCount].content))
  end
  SetSpeakerName()
  local row = textList[textCount]
  SetPortrait(GetLastPortrait(ca, previous), row and row.speakerName)
end

function PlotText:Dtor()
  DataModel.StopPlotSound()
  dialogObj = nil
end

return PlotText
