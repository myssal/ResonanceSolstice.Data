local Data = require("BSTower/Data")
local RunItems = require("BSTower/RunItems")
local World = require("BSTower/World")
local Music = require("BSTower/Music")
local Sound = require("BSTower/Sound")
local BattlePlayback = require("UIBSTower/BattlePlayback")
local KaiserFlow = require("UIBSTower/KaiserFlow")
local OwlOpening = require("UIBSTower/OwlOpening")
local Endgame = require("UIBSTower/Endgame")
local GearReward = require("UIBSTower/GearReward")
local Early = require("UIBSTower/EarlyInteractions")
local Field = require("UIBSTower/FieldFeedback")
local Orbs = require("BSTower/Orbs")
local Combat = require("BSTower/Combat")
local Network = require("BSTower/Network")
local Board = require("UIBSTower/Board")
local Screen = require("UIBSTower/Screen")
local Records = require("UIBSTower/Records")
local Widgets = require("UIBSTower/Widgets")
local Spellbook = require("UIBSTower/Spellbook")
local Inventory = require("UIBSTower/Inventory")
local DollFlight = require("UIBSTower/DollFlight")
local MimicReveal = require("UIBSTower/MimicReveal")
local Opening = require("UIBSTower/Opening")
local Shelf = require("UIBSTower/Shelf")
local Story = require("UIBSTower/Story")
local Journal = require("UIBSTower/Journal")
local Session = {}
Session.__index = Session
local U = CS.UnityEngine
local muteKey = "BSTower.AudioMuted"
local languageKey = "BSTower.Language"
Session.languageChoices = {
  {
    id = "menuChinese",
    code = "zh-CN",
    key = "languageChinese",
    preference = 1
  },
  {
    id = "menuTraditional",
    code = "zh-TW",
    key = "languageTraditional",
    preference = 3
  },
  {
    id = "menuJapanese",
    code = "ja-JP",
    key = "languageJapanese",
    preference = 2
  },
  {
    id = "menuEnglish",
    code = "en-US",
    key = "languageEnglish",
    preference = 4
  },
  {
    id = "menuKorean",
    code = "ko-KR",
    key = "languageKorean",
    preference = 5
  }
}
local languages, languageOptions = {}, {}
for _, option in ipairs(Session.languageChoices) do
  languages[option.preference] = option.code
  languageOptions[option.id] = option.preference
end

local function isSettingsPage(menu)
  return menu == "settings" or menu == "languages" or menu == "restart"
end

local keys = U.KeyCode
local walkKeys = {
  {
    keys.LeftArrow,
    -1,
    0
  },
  {
    keys.A,
    -1,
    0
  },
  {
    keys.RightArrow,
    1,
    0
  },
  {
    keys.D,
    1,
    0
  },
  {
    keys.UpArrow,
    0,
    -1
  },
  {
    keys.W,
    0,
    -1
  },
  {
    keys.DownArrow,
    0,
    1
  },
  {
    keys.S,
    0,
    1
  }
}

local function requestId()
  return CS.System.Guid.NewGuid():ToString("N")
end

local function findRow(rows, id)
  for _, r in ipairs(rows) do
    if r.id == id then
      return r
    end
  end
end

local SpellPreview = require("UIBSTower/SpellPreview")

function Session:showLootReceipt(enemy, drops, ack)
  self:stopInput()
  self.choices, self.choiceDetail, self.storyCopy, self.storyOffset = nil, nil, nil, 0
  local names, rows = {}, {}
  for i, item in ipairs(drops) do
    names[i] = Journal.lootName(self.screen, item)
    rows[i] = {
      art = type(item) == "table" and Journal.iconId(self.data, item) or nil,
      text = self.screen:format("storedLoot", {
        items = names[i]
      })
    }
  end
  self.clueReading = {
    loot = true,
    rows = rows,
    title = self.screen:format("lootTitle", {
      enemy = self.data.config.names.monsters[enemy]
    }),
    body = self.screen:format("storedLoot", {
      items = table.concat(names, self.screen:text("listSeparator"))
    })
  }
  self.nextAction = ack
end

local function victoryReceipt(self, receipt, index, presented)
  self.opening, self.dialogId, self.storyPage, self.nextAction = nil, nil, nil, nil
  self.choices, self.choiceDetail, self.storyCopy, self.storyOffset = nil, nil, nil, 0
  self:stopInput()
  for i = index, #receipt.learned do
    local recipe = findRow(self.data.config.recipes, receipt.learned[i])
    if recipe then
      if not presented then
        self.mirandaStudy = SpellPreview.beginStudy(self.screen, self, recipe)
        if self.mirandaStudy then
          self.mirandaStudy.receipt, self.mirandaStudy.index = receipt, i
          self:render()
          return
        end
      end
      Early.learnedBook(self, recipe, nil, not presented)
      self.choices[1].victoryReceipt = receipt
      self.choices[1].nextBook = i + 1
      self:render()
      return
    end
  end
  if #receipt.items == 0 then
    if not receipt.enemy then
      self:checkpoint({kind = "bossNext"}, function()
        self:load({})
      end)
    else
      self:render()
    end
    return
  end
  self:showLootReceipt(receipt.enemy or "miranda", receipt.items, not receipt.enemy and "bossNext" or nil)
  self:render()
end

local function shopReceiptSound(self, item, a)
  local config = self.data.config
  local gains = (config.portSettings or {}).soundGains or self.data.catalog.portDefaults.soundGains
  if item.confirmService then
    self.sound:ui(item.forge and "fxShopForge" or a.kind == "rest" and "fxShopSpring" or "fxShopVitality", 0.82)
    return
  end
  if a.kind == "trade" then
    self.sound:ui("fxShopBuy", gains["treasure-ui_playPurchase_fxShopBuy"])
    return
  end
  local book = findRow(config.recipes, a.id)
  if item.product.price > 0 then
    self.sound:ui("fxShopBuy", gains["treasure-ui_playPurchase_fxShopBuy"])
  elseif not book then
    local supply = findRow(Shelf.supplies(self.data), a.id)
    local pickup = supply and supply.pickup or {
      kind = supply and "supply" or "gear",
      id = a.id
    }
    self.sound:pickup(pickup, 1, config.interface.interaction.pickupVolume)
  end
end

local function shopReceipt(self, resume, studied)
  if resume.purchaseKind == "magic" then
    if resume.randomLesson then
      local learned = self.world.state.learned
      resume.purchaseId = learned[#learned]
      resume.randomLesson = nil
    end
    local recipe = findRow(self.data.config.recipes, resume.purchaseId)
    if recipe then
      if not studied then
        local study = SpellPreview.beginStudy(self.screen, self, recipe)
        if study then
          study.shopResume = resume
          self.mirandaStudy = study
          self:stopInput()
          self:render()
          return
        end
      end
      Early.learnedBook(self, recipe, nil, not studied)
    end
  elseif resume.purchaseKind == "gear" then
    GearReward.open(self, resume.purchaseId)
  end
  if not self.choices then
    self:shop(resume.shop, resume.tab, resume.shopOffset, Shelf.receipt(self, resume))
    return
  end
  self.choices.shopReceipt = true
  self.choices.offset = resume.shopOffset
  for _, choice in ipairs(self.choices) do
    choice.returnShop, choice.tab = resume.shop, resume.tab
  end
  self:render()
end

local sections = {
  {
    "magicStudyMenu",
    "magic"
  },
  {
    "buySupplies",
    "supply"
  },
  {"shopGear", "gear"}
}
local royal = sections

local function exchangeRows(session, vendor)
  local result, products = {}, {}
  for _, group in ipairs({
    "gear",
    "magic",
    "supply"
  }) do
    for _, row in ipairs(Shelf.rows(session.data, session.world.state, vendor, group)) do
      if row.candy then
        products[row.id] = row
      end
    end
  end
  for _, id in ipairs(session.data.config.loot[vendor].candyGoods or {}) do
    if products[id] then
      result[#result + 1] = products[id]
    end
  end
  return result
end

function Session:applyNpcMenuLabels(vendor, choices)
  local actors = self.data.config.npcMenuLabels
  local id = vendor == "mabel" and "mabelRest" or vendor
  local labels = actors and actors[id]
  if not labels then
    return
  end
  for _, choice in ipairs(choices) do
    local key = choice.label
    if labels[key] then
      choice.title = self.data:text("cfg.npcMenuLabels." .. id .. "." .. key, labels[key])
    end
  end
end

local function levelTerms(world)
  local depth = world.data.config.depth
  local count = world.state.levelUps or 0
  return depth.levelCost * (count + 1), math.max(0, (depth.levelLimit or 10) - count)
end

local function serviceAvailable(world, choice)
  local tile = world:shownTile(choice.returnShop)
  if choice.forge then
    local f, state = choice.forge, world.state
    local id = state.equipped.weapon
    return tile and (tile.kind == "polarBear" or tile.kind == "mabelRest") and id == f.weapon.id and ((state.forged or {})[id] or 0) == f.level and f.level < f.limit and state.gold >= choice.cost and RunItems.forgeCost(world.data.config.depth, id, f.level) == choice.cost
  end
  if not tile or tile.kind ~= "mabelRest" or world.state.gold < choice.cost then
    return false
  end
  local heal = choice.action.kind == "rest"
  if heal and (tile.cellar or world.state.hp >= world:maxHp()) then
    return false
  end
  local terms = heal and RunItems.mabelHealTerms or levelTerms
  local cost, remaining = terms(world)
  return cost == choice.cost and 0 < remaining
end

function Session:shop(p, tab, offset, receipt)
  local state = self.world.state
  local vendor = self.world:shownTile(p).kind
  if tab == "forge" and vendor ~= "polarBear" and vendor ~= "mabelRest" then
    return
  end
  local randomStudy = vendor == "merchant" and self.data.config.loot.merchant.randomLesson
  local list = {}
  if not tab and vendor ~= "mabelRest" then
    local profile = self.data.catalog.scene.npcTalk[vendor]
    local eighth = self.world:shownTile(p).eighthGuest
    local id = eighth and "finiaEightMenu" or vendor == "livia" and state.floor == 0 and "liviaFirstTalk" or profile and profile.id or vendor
    local lines = self.data.config.dialogues[id] or self.data.config.dialoguePages[id]
    if lines and 0 < #lines then
      list[#list + 1] = {
        label = "speak",
        action = {kind = "greet", p = p}
      }
    end
  end
  local detail = Story.speaker(self.screen, self, vendor) .. "\n" .. self.screen:format("serviceBalance", {
    amount = state.gold
  })
  local depth = self.data.config.depth
  
  local function service(label, cost, action, available)
    list[#list + 1] = {
      title = self.screen:text(label) .. "  " .. self.screen:format("servicePrice", {cost = cost}),
      action = action,
      cost = cost,
      disabled = not available or cost > state.gold,
      returnShop = p,
      tab = tab
    }
  end
  
  if vendor == "mabelRest" and tab == "buySupplies" then
    local cost, remaining = RunItems.mabelHealTerms(self.world)
    service("innPrice", cost, {kind = "rest", p = p}, 0 < remaining and state.hp < self.world:maxHp() and not self.world:shownTile(p).cellar)
    list[#list].healRemaining = remaining
    list[#list].confirmService = true
    local price, left = levelTerms(self.world)
    if 0 < left then
      service("raiseMaxHp", price, {
        kind = "trade",
        p = p,
        id = "level"
      }, true)
      list[#list].confirmService = true
    else
      list[#list + 1] = {
        title = self.screen:text("raiseMaxHp") .. "  " .. self.screen:text("forgeMaxed"),
        disabled = true
      }
    end
  elseif tab == "forge" then
    local id = state.equipped.weapon
    local weapon = findRow(self.data.config.loot.gear, id)
    local limit = weapon and weapon.forgeLimit or 0
    local level = math.max(0, math.min(limit, (state.forged or {})[id] or 0))
    detail = detail .. "\n" .. (weapon and weapon.name or self.screen:text("forgeNeedsWeapon"))
    detail = detail .. "\n" .. (0 < limit and self.screen:format("forgeProgress", {level = level, limit = limit}) or self.screen:text("forgeLocked"))
    if limit > level then
      service("strengthenAction", RunItems.forgeCost(depth, id, level), {
        kind = "trade",
        p = p,
        id = "forge"
      }, true)
      list[1].confirmService = true
    else
      list[1] = {disabled = true, title = detail}
    end
    list[1].forge = {
      weapon = weapon,
      level = level,
      limit = limit
    }
  end
  for _, section in ipairs(sections) do
    local label, kind = section[1], section[2]
    if not tab or tab == label then
      local found = false
      for _, row in ipairs(Shelf.rows(self.data, state, vendor, kind)) do
        if not row.candy then
          found = true
          if row.randomLesson then
            row.name = self.screen:text("sothLesson")
          end
          if tab then
            local status = row.known and "skillKnown" or row.owned and "permanentOwned" or row.remaining == 0 and "shopSoldOut" or row.reason or row.locked and "shopDepthLocked" or state.gold < row.price and "poor"
            local note = status and self.screen:format(status, {
              depth = row.depth
            }) or row.price == 0 and kind == "magic" and self.screen:text("learnFree") or self.screen:format("servicePrice", {
              cost = row.price
            })
            local action = {
              kind = "buy",
              p = p,
              id = row.id
            }
            list[#list + 1] = {
              title = row.name .. "  " .. note,
              product = row,
              status = status,
              disabled = not not status,
              action = action,
              returnShop = p,
              tab = tab
            }
          end
        end
      end
      if found and not tab then
        local random = kind == "magic" and randomStudy
        list[#list + 1] = {
          label = random and "sothLesson" or label,
          shop = p,
          tab = label
        }
      end
    end
  end
  if vendor == "whiteCrow" and (not tab or tab == "candyExchange") then
    local rows = exchangeRows(self, vendor)
    if tab then
      local balance = state.candies or 0
      detail = self.screen:name(vendor) .. " \194\183 " .. self.screen:text(tab) .. "\n" .. self.screen:format("candyBalance", {amount = balance})
      for _, row in ipairs(rows) do
        local status = row.known and "skillKnown" or row.owned and "permanentOwned" or row.locked and "shopDepthLocked" or row.remaining == 0 and "shopSoldOut" or row.reason or balance < row.price and "needCandy"
        local note = self.screen:format("candyPrice", {
          cost = row.price
        })
        if status then
          note = note .. " \194\183 " .. self.screen:format(status, {
            depth = row.depth
          })
        end
        list[#list + 1] = {
          title = row.name .. "  " .. note,
          product = row,
          status = status,
          disabled = not not status,
          action = {
            kind = "buy",
            p = p,
            id = row.id
          },
          returnShop = p,
          tab = tab
        }
      end
    elseif 0 < #rows then
      list[#list + 1] = {
        label = "candyExchange",
        shop = p,
        tab = "candyExchange"
      }
    end
  end
  if not tab and vendor == "polarBear" then
    list[#list + 1] = {
      label = "forgeMenu",
      shop = p,
      tab = "forge"
    }
  end
  if tab then
    list[#list + 1] = vendor == "mabelRest" and {label = "back", visit = p} or {label = "back", shop = p}
  end
  list[#list + 1] = {
    label = "leave",
    farewell = vendor == "polarBear" and "polarBearLeave" or nil
  }
  list.shopSeat = p
  if tab then
    local header = {
      label = tab == "magicStudyMenu" and randomStudy and "sothLesson" or tab == "forge" and "forgeMenu" or tab
    }
    self:applyNpcMenuLabels(vendor, {header})
    list.vendor, list.serviceTab, list.offset = vendor, tab, offset or 0
    if type(receipt) == "table" then
      list.purchase = receipt
    else
      list.receipt = receipt
    end
    list.heading = header.title or self.screen:text(header.label)
  else
    self:applyNpcMenuLabels(vendor, list)
  end
  self.choices, self.choicePage = list, 1
  self.encounterFocus, self.encounterHighlight = 1, not tab and 1 or nil
  self.inspected = p
  self.choiceDetail = tab and detail or nil
  self:render()
end

local function startupLanguage()
  local prefs = U.PlayerPrefs
  if previewLocale then
    local key = languageKey .. ".Preview." .. previewLocale
    return languages[prefs.GetInt(key, 0)] or previewLocale, key
  end
  local packageLocale = Data.resolveLanguage(GameSetting and GameSetting.fromRes)
  local key = packageLocale and languageKey .. ".Package." .. packageLocale or languageKey
  local preferred = languages[prefs.GetInt(key, 0)]
  if packageLocale and not preferred and prefs.GetInt(languageKey .. ".Migrated", 0) == 0 then
    local old = prefs.GetInt(languageKey, 0)
    if languages[old] then
      prefs.SetInt(key, old)
      prefs.SetInt(languageKey .. ".Migrated", 1)
      prefs.Save()
      preferred = languages[old]
    end
  end
  return preferred or packageLocale or Data.resolveLanguage(GameSetting and GameSetting.defaultLanguage) or Data.resolveLanguage(TranslateManager and TranslateManager.languagePackDir), key
end

function Session.new(behaviour, params)
  local locale, preference = startupLanguage()
  local data = Data.open(locale)
  local self = setmetatable({
    data = data,
    params = params,
    behaviour = behaviour,
    languageKey = preference,
    alive = true,
    orbs = Orbs.new(data),
    combat = Combat.new(data),
    pointers = {},
    requestNumber = 0,
    localVersion = params.activityId == "local-bstower" and Data.installedVersion or nil,
    elapsedMs = 0,
    scheduled = {},
    hitVariants = {foeHit = 0, grimmHurt = 0}
  }, Session)
  self.network = Network.new(params.activityId, data)
  self.screen = Screen.new(behaviour, data)
  if self.network.mark then
    self.network.screen = self.screen
    self.network.combat = self.combat
  end
  self.screen.localResources = params.activityId == "local-bstower" and U.Application and U.Application.isEditor == false and U.Resources and U.Resources.LoadAsync
  self.sound = Sound.open(data, behaviour.gameObject)
  self.sound:setMuted(U.PlayerPrefs.GetInt(muteKey, 0) == 1)
  if params.fromTowerActivity then
    params.fromTowerActivity = nil
    self.sound:ui("confirm")
  end
  self:load()
  return self
end

function Session:stopInput()
  self.keyWalk = nil
  self.route = nil
  self.destination = nil
  self.pointers = {}
  if self.encounterPress then
    self.encounterHighlight = nil
  end
  self.encounterPress = nil
  self.orbLit = nil
  self.orbs.focus = nil
  self.orbs:cancel()
end

function Session:suspendInput()
  if self.desktopPacing then
    local prior = self.desktopPacing
    self.desktopPacing = nil
    if U.Application.targetFrameRate == prior.appliedRate then
      U.Application.targetFrameRate = prior.rate
    end
    if U.QualitySettings.vSyncCount == prior.appliedSync then
      U.QualitySettings.vSyncCount = prior.sync
    end
  end
  if self.previousMultiTouch ~= nil then
    if U.Input.multiTouchEnabled ~= self.previousMultiTouch then
      U.Input.multiTouchEnabled = self.previousMultiTouch
    end
    self.previousMultiTouch = nil
  end
  if next(self.pointers) or self.orbs.gesture or self.route or self.destination or self.keyWalk or self.encounterPress or self.orbLit ~= nil or self.orbs.focus ~= nil then
    self:stopInput()
    self.refreshAfterInput = true
  end
  self.hadTouches = true
end

local capturePath = rawget(_G, "previewSessionPath")
local backgroundCapture = rawget(_G, "towerRead") ~= nil and type(capturePath) == "string" and capturePath:gsub(string.char(92), "/"):match("/TestData/local%-session%.json$") ~= nil

function Session:isForeground()
  return self.alive and not self.leaving and not self.panelDisabled and (not (not backgroundCapture and U.Application) or U.Application.isFocused ~= false) and UIManager:GetCurrentPanelURL(true) == "BSTower/UI/BSTower"
end

local function desktopPacing(self)
  if not (U.Application and U.RuntimePlatform and U.RuntimePlatform.WindowsPlayer) or U.Application.platform ~= U.RuntimePlatform.WindowsPlayer then
    return
  end
  local prior = self.desktopPacing
  local full = U.Screen.fullScreen
  if prior and prior.full == full and prior.width == U.Screen.width and prior.height == U.Screen.height then
    return
  end
  prior = prior or {
    rate = U.Application.targetFrameRate,
    sync = U.QualitySettings.vSyncCount
  }
  prior.full, prior.width, prior.height = full, U.Screen.width, U.Screen.height
  local hz = U.Screen.currentResolution.refreshRate
  local interval = math.floor(hz / 120 + 0.5)
  prior.appliedSync = full and 1 <= interval and interval <= 4 and 1 >= math.abs(hz - interval * 120) and interval or 0
  prior.appliedRate = prior.appliedSync > 0 and 120 or 122
  U.QualitySettings.vSyncCount = prior.appliedSync
  U.Application.targetFrameRate = prior.appliedRate
  self.desktopPacing = prior
end

function Session:syncForeground(enabled)
  if enabled ~= nil then
    self.panelDisabled = not enabled
  end
  local active = self:isForeground() and not self.exitReady
  local net = self.network
  if self.hadTowerFocus and not active and self.alive and not self.leaving and not self.exitReady and net and net.rememberLocal and self.record and self.record.runId == net.runId then
    net:rememberLocal(self.clockMs)
  end
  self.hadTowerFocus = active
  self.sound:setSuspended(not active)
  if active then
    desktopPacing(self)
    if self.previousMultiTouch == nil then
      self.previousMultiTouch = U.Input.multiTouchEnabled
    end
    if not U.Input.multiTouchEnabled then
      U.Input.multiTouchEnabled = true
    end
  else
    self:suspendInput()
  end
  if self.kaiserFarewell then
    KaiserFlow.visibility(self, active and not self.status)
  end
  if self.audioFocused ~= active then
    self:syncMusic(active)
  end
  return active
end

function Session:render()
  self.renderRevision = (self.renderRevision or 0) + 1
  if self.focusReading ~= self.clueReading then
    self.focusReading, self.hoveredButton = self.clueReading, nil
    for key, press in pairs(self.pointers or {}) do
      if press.id == "next" or press.id == "clueClose" then
        self.pointers[key] = nil
      end
    end
  end
  if self.menu ~= "languages" then
    self.languageWarm = nil
  end
  local panel = self.status == "newGame" and "entry" or self.menu
  if not panel and not self.status and self:endingMenu() then
    panel = "ending"
  end
  local record = self.menu == "records" and self.records
  if record then
    panel = "records." .. record.section .. (record.detail and ".detail" or "")
  end
  if self.focusPanel ~= panel then
    local previous = self.focusPanel or ""
    self.focusPanel, self.panelFocus = panel, nil
    if panel == "ending" then
      self.panelFocus, self.hoveredButton = "endingActions", nil
    elseif panel == "entry" or isSettingsPage(panel) or record then
      local touch = self.focusPointer == "touch" and panel ~= "restart" and panel ~= "entry"
      self.hoveredButton, self.focusPointer = nil, touch and "touch" or nil
      if record then
        self.panelFocus = not record.detail and record.returnRow or "rec.back"
      elseif panel == "languages" then
        for _, option in ipairs(self.languageChoices) do
          if option.code == self.data.languageId then
            self.panelFocus = option.id
          end
        end
      elseif panel == "settings" then
        local source = previous:match("^records%.(%w+)")
        self.panelFocus = source and "rec." .. source or previous == "languages" and "menuLanguage" or "resume"
      elseif panel == "restart" then
        self.panelFocus = 1 < self:tierLimit() and "difficulty" .. (self.difficultyIndex or 1) or "cancelRestart"
      else
        self.panelFocus = "start"
      end
    end
  end
  self.screen:render(self)
  if self.mirandaStudy and not self.status and not self.menu then
    SpellPreview.drawStudy(self.screen, self.mirandaStudy, self.world.state.pos)
  end
  local m = self.movement
  if m and self.world and not self.status and not self.menu then
    self.screen:hero(self.world, m.result.from, m.result.p, m.fraction or 0)
  end
end

function Session:syncMusic(active)
  if active == nil then
    active = self:isForeground() and not self.exitReady
  end
  self.audioFocused = active
  local hidden = not self.audioFocused or self.kaiserFarewell and self.kaiserFarewell.suspended
  local train = Story.trainAudio(self, hidden)
  local floor = self.world and self.world:floor()
  Endgame.syncAmbience(self, floor and (floor.lastCue or floor.courtPhase), hidden)
  if not self.music then
    return
  end
  if not floor then
    if self.startingScore then
      self.music:sync(nil, {
        hidden = hidden,
        muted = self.sound.muted,
        cue = self.data.catalog.rules.storyMusic.scenes.firstEncounter
      })
    end
    return
  end
  local playback = self.playback
  local target = playback and self:battleTarget()
  local host = self.battle and self.world:tile(self.battle.p)
  self.music:sync(self.world.state, {
    battle = self.battle,
    muted = self.sound.muted,
    hidden = hidden,
    cue = self.music:storyCue(self, floor),
    returning = train and self.storyBeat and self.storyBeat.id == "trainReturn",
    train = train and (not self.storyBeat or self.storyBeat.id ~= "trainReturn"),
    lastShot = floor.lastCue or self.storyBeat and self.storyBeat.id == "fall" and "fall" or nil,
    ashHost = host and host.ashTrial and host or nil,
    farewell = self.opening and self.dialogId == "mirandaVictory" and self.storySpeaker or nil,
    target = target,
    shownEnemyHp = playback and playback.shownEnemyHp
  })
  if train then
    Story.mixTrainReturn(self)
  end
end

local function showSearchResult(self, s, old, live)
  if type(s.pendingCorpseClue) == "string" then
    if live then
      self.sound:pickup({kind = "book"}, 1, self.data.config.interface.interaction.pickupVolume)
    end
    self.clueReading = Story.clue(self.data, self.screen, s.pendingCorpseClue)
    self.nextAction = "storyNext"
    if old and old.floor == s.floor then
      require("UIBSTower/LateTrain").beginLetter(self, old, s.pendingCorpseClue)
    end
  elseif s.pendingCorpseReward and s.pendingCorpseReward ~= Data.null then
    Early.pendingCorpseReward(self, s.pendingCorpseReward.drops, live)
  elseif s.pendingStarterSword and s.pendingStarterSword ~= Data.null then
    GearReward.open(self, s.pendingStarterSword.equipment or "brokenSword", "starterSword", GearReward.extras(self, s.pendingStarterSword))
  elseif live then
    Early.corpseReward(self, old, true)
  end
end

function Session:apply(record, search, resume)
  if self.network.mark and self.network.closed then
    self.busy, self.clockOnly = false, nil
    self.startId, self.startDifficulty, self.startPrevious = nil, nil, nil
    self.pendingArrival, self.pendingDecode = nil, nil
    Field.clearOffering(self)
  end
  self.healReceipt = nil
  local firstPagePlayed = self.startingPage and record.status == "ready" and record.runId ~= self.startPrevious
  self.startingPage, self.startingScore = nil, nil
  self.leverPull = nil
  self.corpseSequence = nil
  SpellPreview.endStudy(self.screen, self.mirandaStudy)
  self.mirandaStudy = nil
  if self.choices and (self.choices.road or self.choices[1] and self.choices[1].learnedBook) then
    SpellPreview.release(self.screen)
  end
  self.finaleReplaying = nil
  MimicReveal.close(self)
  KaiserFlow.close(self)
  local previousArrival = self.gateArrival
  self.gateArrival = nil
  local old = self.world and self.world.state
  local sameRun = self.record and self.record.runId == record.runId
  local awaitingOrb = sameRun and self.awaitingFirstOrb
  self.awaitingFirstOrb = nil
  if not (resume and sameRun and old and record.snapshot) or old.floor ~= record.snapshot.floor then
    self.fieldFalls, self.candyFalls, self.firstBearDrop = nil, nil, nil
    self.lievHeal = nil
  end
  if not sameRun then
    self.orbEtch, self.floorToast = nil, nil
  end
  if not (sameRun and old and record.snapshot) or old.floor ~= record.snapshot.floor then
    self.pickupGains, self.killSoul, self.pickupBursts, self.healFx, self.openingChest = nil, nil, nil, nil, nil
    self.heroDaze, self.foeDaze = nil, nil
    self.sanctumDripStart, self.sanctumDripIndex = nil, nil
  end
  local walkTiles = sameRun and old and self.world.walkTiles
  if record.status == "ready" then
    if not self.record or self.record.runId ~= record.runId then
      self.clockMs = nil
    end
    self.clockSaved = record.snapshot.playTimeMs or 0
    self.clockMs = math.max(self.clockSaved, self.clockMs or 0)
    if old and old.floor ~= record.snapshot.floor then
      self.inspected = nil
    end
  end
  if self.startId and record.status == "ready" and record.runId ~= self.startPrevious then
    self.startId, self.startDifficulty, self.startPrevious = nil, nil, nil
  end
  self.record = record
  BattlePlayback.cancelWarm(self)
  if self.fifthCut then
    Story.clearStrike(self.screen, self.fifthCut)
    self.fifthCut = nil
  end
  self.opening, self.dialogId = nil, nil
  self.gearReward = nil
  self.dollFlight, self.dollReading = nil, nil
  Endgame.releaseBreakCue(self)
  self.maidenBreak = nil
  self.clueReading, self.storySpeaker, self.storyPortrait, self.storyPage, self.returnVisit = nil, nil, nil, nil, nil
  require("UIBSTower/Finia").clearSignal(self)
  self.finiaShift = nil
  self.trainIntro = nil
  self.letterFlight = nil
  self.bearSearch, self.bearPickup = nil, nil
  local previousBeat = self.storyBeat
  self.storyBeat, self.storyCopy, self.lineStarted = nil, nil, self.elapsedMs
  self.storyOffset = 0
  self.stagePlay = nil
  if self.playback then
    self.playback:release()
    self.playback = nil
  end
  self.menu, self.library, self.inventory = nil, nil, nil
  self.encounter, self.battle, self.confirm, self.door, self.choices = nil, nil, nil, nil, nil
  self.encounterSource = nil
  self.doorSource = nil
  self.nextAction, self.choiceDetail, self.choicePage = nil, nil, 1
  self.world = nil
  self.movement = nil
  self:stopInput()
  self.orbs.chosen = {}
  if record.status == "ready" and self.network.editorLocal and self.localVersion ~= record.configVersion then
    local ok, config = pcall(Data.decode, record.localConfigJson)
    if not (ok and type(config) == "table" and config.skills) or type(config.campaign) ~= "table" or #config.campaign ~= #record.snapshot.floors then
      self.status = "incompatible"
      self:render()
      return
    end
    local data = Data.open(self.data.languageId, config)
    self.data, self.screen.data = data, data
    self.orbs, self.combat = Orbs.new(data), Combat.new(data)
    self.sound.defaults, self.sound.settings = data.catalog.portDefaults, data.config.portSettings or {}
    if self.music then
      self.music:close()
      self.music = nil
    end
    self.localVersion = record.configVersion
  end
  record.localConfigJson = nil
  if record.status == "ready" then
    self.world = World.restore(self.data, record.snapshot)
    if not (sameRun and self.world) or type(self.world.state.rush) ~= "table" then
      self.ashCue = nil
    end
    if self.world then
      self.status = nil
      local s = self.world.state
      if walkTiles and old.floor == s.floor and old.steps == s.steps then
        self.world.walkTiles = walkTiles
      end
      self.awaitingFirstOrb = s.floor == 0 and type(s.firstOrbLesson) == "table" and s.firstOrbLesson.stage == "waiting"
      if sameRun and old then
        local function knowsBlade(state)
          for _, id in ipairs(state.learned or {}) do
            if id == "spellblade" then
              return true
            end
          end
        end
        
        if type(old.firstOrbLesson) == "table" and old.firstOrbLesson.stage == "arrived" and not knowsBlade(old) and knowsBlade(s) then
          self.sound:ui("fxSkillLearn")
        end
        local room = self.world:floor()
        local prior = old.floor == s.floor and old.floors[old.floor + 1]
        if prior and room.terminalRoom == "blood" and room.eyeSeat and prior.eyeSeat == room.eyeSeat and prior.grid[room.eyeSeat + 1].type == "abyssEye" and room.grid[room.eyeSeat + 1].type ~= "abyssEye" and not self.params.reducedMotion then
          self.sound:play("fxThornShatter", 0.58)
        end
      end
      if s.activeBattle ~= Data.null and type(s.activeBattle) == "table" and s.activeBattle.floor == s.floor then
        self.battle = s.activeBattle
      end
      if s.floor == 0 and type(s.openingPage) == "number" and type(self.world:floor().encounterEntry) == "number" then
        local lines = self.data.config.dialogues.firstEncounter
        self.opening = lines[math.min(#lines, s.openingPage + 1)]
        self.dialogId = "firstEncounter"
        self.nextAction = "openingNext"
        self.storyPage = s.openingPage
        local cfg = self.data.config.cinematics.firstEncounter
        local page = math.min(#lines - 1, math.max(0, s.openingPage))
        self.stagePlay = Opening.new(cfg, self.world:floor(), lines, page, self.screen:named(self.opening.text))
        if self.opening then
          if self.opening.cue == "appear" then
            self.sound:play(cfg.enterSound, cfg.enterGain)
          elseif self.opening.cue == "intercept" then
            self.sound:play(cfg.stepSound, cfg.stepGain)
          end
          if page ~= 0 or not firstPagePlayed then
            self.sound:play(cfg.pageSound, cfg.pageGain)
          end
        end
      elseif s.firstOrbLesson and s.firstOrbLesson.stage == "arrived" then
        Story.lesson(self, awaitingOrb, sameRun and previousBeat)
      end
      
      local function story(id, index, action, actor)
        local lines = self.data.config.dialogues[id]
        self.dialogId, self.nextAction = id, action
        self.storySpeaker = actor or Story.bossDialogue[id] or Story.dialogueActor[id]
        self.opening = lines and lines[(index or 0) + 1]
        self.storyPage = index or 0
      end
      
      local farewell = s.floor == 1 and type(s.pendingBossStory) == "table" and s.pendingBossStory.id == "mirandaVictory"
      if not farewell or not sameRun then
        self.farewellPickup = nil
      end
      if s.pendingEmma == true and not farewell then
        story("emmaDiary2", 0, "dismissEmma")
        self.clueReading = Story.clue(self.data, self.screen, "emmaDiary2")
      end
      local floor = self.world:floor()
      if type(floor.fifthPage) == "number" and not floor.fifthDone then
        story("mabelFive", floor.fifthPage, "storyNext")
        for i, tile in ipairs(floor.grid) do
          if tile.fifthVisit then
            self.returnVisit = i - 1
            break
          end
        end
      end
      if type(s.pendingBossStory) == "table" and s.pendingBossStory.id then
        story(s.pendingBossStory.id, s.pendingBossStory.page, "bossNext")
        local prior = sameRun and old and old.pendingBossStory
        if self.opening and (self.lastCombat or type(prior) == "table" and prior.id == self.dialogId and (prior.page or 0) ~= self.storyPage) then
          local gains = (self.data.config.portSettings or {}).soundGains or self.data.catalog.portDefaults.soundGains
          self.sound:play("cursor", gains.runtime_lineChanged_cursor)
        end
      end
      if self.battle then
        local enemy = self.world:tile(self.battle.p)
        local intro = self.battle.dialogueId
        if self.battle.openingDialogue and not intro then
          intro = require("BSTower/RunActions").bossIntro(s, enemy)
        end
        if self.battle.openingDialogue and intro then
          if enemy.portalChallenge then
            self.inspected = self.battle.p
          end
          story(intro, self.battle.dialoguePage, "bossNext", enemy.type)
        elseif enemy.portalChallenge == "arriving" then
          self.inspected = nil
          if sameRun and previousArrival and previousArrival.p == self.battle.p and previousArrival.floor == s.floor then
            self.gateArrival = previousArrival
          else
            self.gateArrival = {
              floor = s.floor,
              p = self.battle.p,
              age = 0
            }
          end
        elseif enemy.portalChallenge == "arrived" then
          self.inspected = self.battle.p
          self.encounterFocus, self.encounterHighlight = 1, 1
          self.choices = {
            requiredSeat = self.battle.p,
            {
              label = "acceptChallenge",
              action = {
                kind = "acceptChallenge",
                p = self.battle.p
              }
            }
          }
        end
      end
      Story.restore(self, story, old, sameRun)
      local visit = s.campConversation or s.npcGreeting
      if self.world:cellarReunion() and type(visit) == "table" and visit.floor == s.floor and visit.p == self.world:floor().mabelSeat then
        self.inspected = visit.p
      elseif not s.dead and self.world:inFinalSanctum() and s.pos == self.world:campPosition() and (not old or old.dead or old.floor ~= s.floor) then
        self.inspected = s.pos
      end
      if sameRun and old and s.floor == 10 and old.floor == s.floor and self.world:floor().nordenDone and not old.floors[s.floor + 1].nordenDone then
        self.inspected = require("UIBSTower/Norden").guestSeat(self.world)
      end
      self.wineRise = nil
      if sameRun and old and s.floor == 22 and old.pendingCorpseClue == "mabelTrace23" and not s.pendingCorpseClue then
        local p = floor.wineStory.seat
        if (floor.grid[p + 1].visit or {}).traceWine then
          self.wineRise = {
            seat = p,
            start = self.elapsedMs
          }
        end
      end
      Endgame.restore(self, story, sameRun and old, previousBeat)
      if self.opening and not self.stagePlay and not self.clueReading and (not self.storyBeat or not self.storyBeat.ink) then
        local wine = s.floor == 22 and floor.wineStory
        self.storyCopy = Story.typeLine(self.screen, self.dialogId, self.opening, type(wine) == "table" and wine.offset)
        if self:endingMenu() and self.storyCopy then
          self.storyCopy.age = #self.storyCopy.ends * 20
        end
      end
      if sameRun and s.dead and old and not old.dead then
        self.sound:play("death", (self.data.config.portSettings or {}).deathVolume or self.data.catalog.portDefaults.deathVolume)
      elseif old and old.dead and (not s.dead or not sameRun) then
        self.sound:stop("death")
      end
      if s.dead then
        self.choices = {
          {
            label = "campReturn",
            action = {kind = "revive"}
          }
        }
      elseif search and sameRun and old and old.floor == s.floor and s.pos == search.p then
        self:stopInput()
        Early.rewardGains(self, old, search.gainAt, "searchCorpse")
        if self.pickupGains then
          function self.corpseSequence()
            showSearchResult(self, s, old, true)
          end
        else
          showSearchResult(self, s, old, true)
        end
      elseif type(s.pendingCorpseClue) == "string" or type(s.pendingCorpseReward) == "table" or type(s.pendingStarterSword) == "table" then
        showSearchResult(self, s, sameRun and old)
      elseif s.pendingChestReward and s.pendingChestReward ~= Data.null then
        self.choices = {
          {
            label = "pickup",
            action = {kind = "claimChest"}
          }
        }
        local r = s.pendingChestReward.receipt or {}
        local entries = {}
        if 0 < (r.souls or 0) then
          entries[#entries + 1] = self.screen:format("chestCoins", {
            coins = r.souls
          })
        end
        for _, item in ipairs(r.items or {}) do
          local id = item.id
          local row = findRow(self.data.config.loot.supplies, id)
          if row then
            entries[#entries + 1] = self.data:text("cfg.loot.supplies." .. id .. ".name", row.name) .. " \195\151" .. item.quantity
          end
        end
        local gear = r.equipment and findRow(self.data.config.loot.gear, r.equipment)
        self.choiceDetail = table.concat(entries, "\n")
        if gear then
          GearReward.open(self, gear.id, "claimChest", GearReward.extras(self, r))
        end
      end
      local receipt = self.lastCombat
      self.lastCombat = nil
      if receipt then
        local healed = sameRun and old and old.floor == s.floor and receipt.kills < s.kills and resume and resume.floor == s.floor and resume.lievHeal
        if type(healed) == "number" and 0 < healed then
          self.lievHeal = {
            amount = healed,
            start = self.elapsedMs,
            floor = s.floor
          }
          self.sound:play("fxSpellHeal", 0.8)
        end
        local farewell = type(s.pendingKaiserFarewell) == "table" and s.pendingKaiserFarewell.phase
        if sameRun and old and old.floor == s.floor and not farewell and not receipt.kaiserFarewell and receipt.kills < s.kills then
          Early.rewardGains(self, old, receipt.p, "battle")
          if (s.yellowSoulsCollected or 0) > (old.yellowSoulsCollected or 0) then
            local gem = {kind = "gem", color = "yellow"}
            Field.pickup(self, receipt.p, gem)
            self.sound:pickup(gem, 1, self.data.config.interface.interaction.pickupVolume)
          end
          local loot = receipt.loot
          local cue = s.gold > receipt.gold and "currency" or nil
          if cue then
            require("UIBSTower/StageAbsorption").victory(self, receipt.p, receipt.enemyType)
          end
          local hasReward = loot and loot.items and (0 < #loot.items or 0 < #loot.learned)
          if hasReward then
            cue = #loot.learned == 0 and "book" or nil
            for _, row in ipairs(loot.items) do
              if row.kind == "key" then
                cue = "key"
                break
              end
            end
          end
          if farewell and s.pendingBossStory.receipt then
            self.farewellPickup = nil
            for color, count in pairs(s.keys or {}) do
              if type(count) == "number" and count > ((old.keys or {})[color] or 0) then
                self.farewellPickup = "key"
                break
              end
            end
          elseif cue then
            self.sound:pickup({kind = cue}, 1, self.data.config.interface.interaction.pickupVolume)
          end
          if hasReward and not self.opening and not self.storyBeat and not self.clueReading and not self.choices and not self.battle and (not s.ending or s.ending == Data.null) then
            if type(healed) == "number" and 0 < healed then
              self:stopInput()
              self.healReceipt = {
                state = s,
                loot = loot,
                untilMs = self.elapsedMs + require("UIBSTower/Liev").healDuration
              }
            else
              victoryReceipt(self, loot, 1)
            end
          end
        end
      end
      if not self.music then
        self.music = Music.open(self.data, self.behaviour.gameObject)
      end
      self:syncMusic()
      KaiserFlow.restore(self, receipt, sameRun and old or nil)
    else
      self.status = "incompatible"
    end
  elseif record.status == "empty" then
    self.status = record.canStart and "newGame" or "unavailable"
  elseif record.status == "incompatible" then
    self.status = "incompatible"
  else
    self.status = "unavailable"
  end
  if not self.world then
    self:syncMusic()
    if self.music then
      self.music:close()
      self.music = nil
    end
  elseif resume and resume.dollFlight and not self.opening and not self.storyBeat and self.world.state.floor == resume.floor and self.world.state.pos == resume.p then
    local target = self.world:tile(resume.dollFlight.dest)
    if target.kind == "doll" and target.kicked then
      self.dollFlight = resume.dollFlight
      self.destination, self.route = nil, nil
    end
  end
  if resume and self.world and not self.status and not self.opening and not self.storyBeat and self.world.state.floor == resume.floor and self.world.state.pos == resume.p then
    if resume.maiden then
      Endgame.startMaiden(self, resume.maiden)
    end
    if resume.clot then
      Endgame.startClot(self, resume.clot, resume.cellarProp, resume.goldBefore)
    end
    if resume.drinkBeer then
      Endgame.startDrink(self, resume.drinkBeer)
    end
    if resume.readSpell and not self.choices and not self.battle then
      local recipe = findRow(self.data.config.recipes, resume.readSpell)
      if recipe then
        Early.readBook(self, recipe, nil, true)
      end
    end
  end
  if self.world and not self.status then
    local run = self.world.state
    local entering = not resume and (not old or not sameRun or old.floor ~= run.floor)
    local stairs = resume and resume.continueWalk and math.abs(run.floor - resume.floor) == 1
    if (stairs or entering) and not self.trainIntro and not self.storyBeat and not self.opening and not self.battle and not run.moveGuidePending and (run.floor ~= 6 or not not self.world:floor().seventhPainSeen) then
      self.floorToast = {
        floor = run.floor,
        start = self.screen.clock or 0
      }
    end
  end
  if resume and self.world and self.world.state.floor == resume.floor and self.world.state.pos == resume.p and not self.status and not self.opening and not self.choices and not self.battle and not self.menu and not self.storyBeat and not self.trainIntro and not self.kaiserFarewell and not self.stagePlay and (resume.bag or resume.shop and resume.tab or resume.continueWalk and (resume.groundGain or resume.route and 0 < #resume.route)) then
    return true
  end
  if self:settleEnding() then
    return
  end
  self:render()
  KaiserFlow.start(self)
end

local function movementHint(self, text)
  self.hintText, self.hintUntil = text, self.elapsedMs + self.data.config.interface.interaction.noticeMs
  self.wallHint = {
    text = text,
    start = self.screen.clock or 0,
    notice = true
  }
end

local function showWallHint(self, t, p)
  local keys = self.data.catalog.blockedTerrainText or {}
  local id = t.surface or t.decoration or t.kind
  if self.world:floor().cellar then
    local prop = t.cellarProp
    if not prop and p < 8 then
      for _, item in ipairs(self.data.config.wineCellar.props) do
        if item[1] == p then
          prop = item[2]
          break
        end
      end
    end
    if prop then
      id = string.format("cellar:%d", prop)
    end
  end
  movementHint(self, self.screen:text(keys[id] or keys.wall or "wallBlocked"))
end

local function leverNotice(self)
  self.gateNotice = {
    floor = self.world.state.floor,
    expires = self.elapsedMs + self.data.config.interface.interaction.noticeMs
  }
end

function Session:inspect(p, contact, landing)
  if self.maidenBreak then
    return false
  end
  local w = self.world
  if not w or not p then
    return false
  end
  local s = w.state
  local distance = math.abs(s.pos % 8 - p % 8) + math.abs(math.floor(s.pos / 8) - math.floor(p / 8))
  local t = w:interactionTile(p)
  if RunItems.corpseSpent(t, w) or Story.sidebarReview(self.data.config, t) then
    self:stopInput()
    self.inspected = p
    self:render()
    return true
  end
  local boss = Story.challengeTarget(w, p)
  if boss then
    self:stopInput()
    self.inspected = boss
    self.hintText, self.hintUntil = nil, nil
    self.choices = {
      {
        label = "fight",
        challenge = boss,
        floor = s.floor,
        enemy = w:tile(boss),
        contact = w:faceContact(boss, contact)
      },
      {label = "leave"}
    }
    self.encounterFocus, self.encounterHighlight = 1, 1
    self.choiceDetail, self.choicePage = nil, 1
    self:render()
    return true
  end
  local landed = landing and landing.dest == p and w:tile(p).kind == "doll" and w:tile(p).kicked
  if 1 < distance and not landed and (w:tile(p).kind ~= "enemy" or not w:contactCell(p)) then
    return false
  end
  if Endgame.inspect(self, p) then
    return true
  end
  local f = w:floor()
  local list = {}
  local coveredChest
  self.choiceDetail = nil
  if w:isChestTarget(t) then
    self:stopInput()
    if distance == 1 then
      w:faceContact(p)
    end
  end
  local guard = w:guard(t, p)
  if guard then
    local enemy = w:tile(guard)
    local name = require("UIBSTower/Bestiary").enemyName(self, enemy)
    if enemy.prisonLord and name ~= self.screen:text("bestiaryUnknown") then
      name = self.screen:text("prisonLordName")
    end
    self.choices = {
      {
        label = "guardUnlock",
        vars = {enemy = name},
        disabled = true
      },
      {label = "leave"}
    }
    self.choicePage = 1
    self:render()
    return true
  end
  if t == w:tile(p) and w:anchor(p) ~= p then
    return false
  end
  if distance == 1 and s.floor == 6 and f.owlRoom and f.owlRoom.gate == p and t.kind == "door" and not f.owlGateWarned then
    local key = w:doorKey(p) or t.color
    if key then
      self:checkpoint({
        kind = "openDoor",
        p = p,
        key = key
      }, function()
        self:load({
          floor = s.floor,
          p = s.pos,
          owlWarning = p
        })
      end)
      return true
    end
  elseif distance == 1 and t.kind == "door" then
    local key = w:doorKey(p)
    s.facing = {
      p % 8 - s.pos % 8,
      math.floor(p / 8) - math.floor(s.pos / 8)
    }
    self.inspected = p
    if key then
      self:stopInput()
      self.door = p
      self.doorSource = {
        floor = s.floor,
        tile = t,
        key = key
      }
      self.encounterFocus, self.encounterHighlight = 1, 1
      self.hintText, self.hintUntil = nil, nil
    else
      local text
      if t.afterGate ~= nil and w:tile(t.afterGate).kind == "door" then
        text = self.screen:text("ashLinkedGate")
      elseif t.prisonGate then
        text = self.screen:text("prisonKeyRequired")
      else
        text = self.screen:format("locked", {
          key = self.screen:keyName(t.color)
        })
      end
      movementHint(self, text)
      local gains = (self.data.config.portSettings or {}).soundGains or self.data.catalog.portDefaults.soundGains
      if not t.prisonGate then
        self.sound:play("fxLockRattle", gains.runtime_step_fxLockRattle)
      end
    end
    self:render()
    return true
  elseif distance == 1 and s.floor == 1 and p == f.exit and not f.emmaFound and t.kind == "up" and w:tile(p).portalChallenge ~= "waiting" then
    self:checkpoint({
      kind = "inspectClue",
      p = p
    }, function()
      self:load({})
    end)
    return true
  elseif t.kind == "emmaRemnant" then
    self.inspected = p
    self:render()
    return true
  elseif w:waitingChallenge(p) then
    self:stopInput()
    self:checkpoint({
      kind = "approachChallenge",
      p = p
    }, function()
      self:load({})
    end)
    return true
  elseif t.decoration == "memoryBear" or t.decoration == "greenBear" or t.kind == "lievBear" then
    local mabel = t.decoration == "memoryBear"
    list[1] = {
      label = mabel and "inspectMemoryBear" or "clueInspect",
      action = {
        kind = "inspectBear",
        p = p
      },
      read = t.fragment or mabel and "mabelMemory1" or "lievMemory11"
    }
    local under = w:tile(p)
    if under.visit == t and self.data.config.loot.chests[under.kind] then
      coveredChest = under
    end
  elseif distance == 1 and t.twentySecondGuest then
    self:checkpoint({kind = "talk", p = p}, function()
      self:load({})
    end)
    return true
  elseif t.nordenHole or t.decoration == "mabelTrace" or w:isCourtProp(t) then
    list[1] = {
      label = "clueInspect",
      action = {
        kind = "inspectClue",
        p = p
      }
    }
  elseif t.kind == "rabbitDrop" and t.id == "candy" then
    return false
  elseif t.kind == "rabbitDrop" then
    list[1] = {
      label = "pickup",
      action = {
        kind = "takeRabbitDrop",
        p = p
      }
    }
  elseif t.kind == "nordenWatch" and f.nordenDone then
    local vars = {
      key = self.screen:name("rabbitKey"),
      count = 1
    }
    if s.rabbitKey and s.rabbitKey ~= Data.null then
      list[1] = {
        label = "openVault",
        suffix = self.screen:format("chestKeyCost", vars),
        action = {
          kind = "openRabbitChest",
          p = p
        }
      }
    else
      list[1] = {
        label = "chestKeyMissing",
        vars = vars,
        disabled = true
      }
    end
  elseif t.kind == "bearDrop" then
    if t.traceWine and self.wineRise and self.elapsedMs - self.wineRise.start < 1750 then
      return true
    end
    if 0 < distance and w:canTransit(w:tile(p), p) then
      return false
    end
    if w:guard(w:tile(p), p) then
      return true
    end
    if distance == 1 then
      w:faceContact(p)
    end
    self:stopInput()
    self:checkpoint({
      kind = "takeBearDrop",
      p = p
    }, function()
      self.sound:pickup({
        kind = "supply",
        id = t.id
      }, 1, self.data.config.interface.interaction.pickupVolume)
      self:load({
        floor = s.floor,
        p = s.pos,
        gainAt = p,
        groundGain = {
          kind = "supply",
          id = t.id
        }
      })
    end)
    return true
  elseif t.kind == "fallenHero" or t.kind == "karlLetter" or t.kind == "storyDiary" or t.kind == "bloodWriting" then
    list[1] = Story.clueChoice(self.screen, t, p)
  elseif t.kind == "orb" and distance == 0 and #s.orbs >= s.orbCapacity then
    local function orbName(element)
      return self.data:text("cfg.names.orbs." .. element, self.data.config.names.orbs[element])
    end
    
    list.incomingOrb = {
      element = t.element,
      name = orbName(t.element)
    }
    for index, element in ipairs(s.orbs) do
      list[#list + 1] = {
        label = "replaceSlot",
        vars = {
          n = index,
          element = orbName(element)
        },
        orb = element,
        action = {
          kind = "replaceGroundOrb",
          p = p,
          slot = index - 1,
          expected = element
        }
      }
    end
    list[#list + 1] = {label = "leaveOrb"}
    self.choices, self.choicePage = list, 1
    self:render()
    return true
  elseif t.kind == "mabel" then
    list[1] = {
      label = "speak",
      action = {kind = "talk", p = p}
    }
  elseif t.kind == "mabelRest" then
    if t.fifthVisit and not f.fifthDone then
      self:checkpoint({kind = "talk", p = p}, function()
        self:load({})
      end)
      return true
    end
    list[1] = t.fifthVisit and {
      label = "speak",
      action = {kind = "greet", p = p}
    } or {
      label = "speak",
      action = {kind = "talk", p = p}
    }
    for _, tab in ipairs(royal) do
      if tab[1] == "buySupplies" then
      elseif tab[1] == "shopGear" then
        list[#list + 1] = {
          label = "forgeMenu",
          shop = p,
          tab = "forge"
        }
        if f.terminalRoom == "ash" and f.mabelSeat == p and (f.courtTalked or f.gateOpen) and not s.rushCleared and not s.rush and not s.activeBattle and distance == 1 then
          list[#list + 1] = {
            label = "rush",
            title = self.screen:name("rush"),
            action = {kind = "offerCourt", p = p}
          }
        end
      end
      local rows = Shelf.rows(self.data, s, "mabelRest", tab[2])
      local visible = tab[1] == "buySupplies" or 0 < #rows
      if visible then
        list[#list + 1] = {
          label = tab[1],
          shop = p,
          tab = tab[1]
        }
      end
    end
  elseif t.kind == "doll" and not t.kicked then
    self:stopInput()
    if distance == 1 then
      w:faceContact(p)
    end
    self.dollReading = {p = p, page = 0}
    self:nextDollPage()
    return true
  elseif t.kind == "doll" and t.kicked then
    list = {
      {
        label = "pickup",
        action = {
          kind = "useItem",
          id = "takeDoll",
          p = p
        }
      },
      {
        label = "kickDoll",
        action = {
          kind = "useItem",
          id = "kickDoll",
          p = p
        }
      }
    }
  elseif t.kind == "gearDrop" then
    list[1] = {
      label = "pickup",
      action = {kind = "takeGear", p = p},
      gear = t.gear and #t.gear == 1 and t.gear[1]
    }
  elseif t.kind == "book" then
    if 0 < distance and w:canTransit(w:tile(p), p) then
      return false
    end
    local offers = Story.books(self.data, w, p)
    if #offers < 2 then
      self:checkpoint({
        kind = "readBook",
        p = p,
        id = offers[1] or ""
      }, function()
        self:load({
          floor = s.floor,
          p = s.pos,
          readSpell = offers[1]
        })
      end)
      return true
    end
    list.road = {}
    self.sound:ui("fxBookOpen")
    self.choiceDetail = self.screen:text("roadBookHint")
    for _, id in ipairs(offers) do
      local book = findRow(self.data.config.recipes, id)
      list[#list + 1] = {
        title = self.screen:format("bookTitle", {
          category = self.screen:text(book.category),
          name = book.name
        }),
        recipe = book,
        action = {
          kind = "readBook",
          p = p,
          id = id
        }
      }
    end
  elseif t.kind == "lever" and f.gateOpen then
    self.inspected = p
    leverNotice(self)
    self:render()
    return true
  elseif t.kind == "lever" and not w:openingLessonBlock() then
    if distance == 1 then
      w:faceContact(p)
    end
    list[1] = {
      label = "pullLever",
      action = {kind = "pullLever", p = p}
    }
  elseif distance == 0 and w:campPosition() == p then
    if not f.campLit then
      list[1] = {
        label = "campLight",
        action = {kind = "lightCamp"}
      }
    end
    for _, depth in ipairs(w:campDestinations()) do
      list[#list + 1] = {
        label = "campTravel",
        vars = {
          n = depth + 1
        },
        action = {kind = "campTravel", floor = depth}
      }
    end
  elseif t.kind == "spring" then
    local cfg = self.data.config
    local remaining = math.max(0, cfg.depth.springUses - (t.usesSpent or 0))
    local cost, _, gain = require("BSTower/RunItems").springTerms(self.world, t)
    if remaining == 0 then
      movementHint(self, self.screen:text("springDried"))
      self:render()
      return true
    end
    local poor = cost > s.gold
    list[1] = {
      label = "useSpring",
      vars = {cost = cost},
      disabled = poor,
      reason = gain <= 0 and "springNotNeeded" or nil,
      action = {kind = "rest", p = p}
    }
    if 0 < gain then
      list.targetDetail = self.screen:format("springOffer", {gain = gain, cost = cost})
    end
    if poor then
      self.hintText, self.hintUntil = self.screen:text("poor"), self.elapsedMs + cfg.interface.interaction.noticeMs
    end
  elseif t.kind == "altar" then
    list[1] = {
      label = t.used and "inspectAltar" or "offerAltar",
      altar = p
    }
  elseif t.kind ~= "mabelRest" and t.kind ~= "mabel" and self.data.catalog.rules.vendorKeys[t.kind] and (not t.eighthGuest or f.eighthVisit and (f.eighthVisit.phase == "shop" or f.eighthVisit.phase == "done")) and (t.kind ~= "livia" or s.floor ~= 0 or s.firstOrbLesson and s.firstOrbLesson.stage == "taught") then
    self:shop(p)
    return true
  end
  if coveredChest then
    t = coveredChest
  end
  local concealed = t.kind == "enemy" and t.type == "mimic" and not t.revealed and not t.drop and not t.maxHp and not t.firstSpent
  if #list == 0 and concealed then
    list[1] = {
      label = "openVault",
      action = {kind = "openChest", p = p},
      mimic = "sealedChest"
    }
  elseif (#list == 0 or coveredChest) and self.data.config.loot.chests[t.kind] then
    local row = self.data.config.loot.chests[t.kind]
    local price = t.ambushCleared and 0 or row.keyCount
    local keyLabel = ({
      gold = "keyGold",
      blood = "keyBlood",
      blue = "keyBlue"
    })[row.key]
    local vars = {
      count = price,
      key = keyLabel and self.screen:text(keyLabel)
    }
    local cost = 0 < price and keyLabel and self.screen:format("chestKeyCost", vars) or ""
    local index = #list + 1
    list[index] = {
      label = "openVault",
      suffix = cost,
      action = {kind = "openChest", p = p}
    }
    if t.mimicGear or t.mimicAmbush then
      list[index].mimic = t.kind
    end
    if 0 < price and price > (s.keys[row.key] or 0) then
      list[index] = {
        label = "chestKeyMissing",
        vars = vars,
        disabled = true
      }
    end
  end
  if #list == 0 then
    if t.kind ~= "enemy" or t ~= w:tile(p) or t.portalChallenge or t.ashTrial or s.dead or s.activeBattle and s.activeBattle ~= Data.null then
      return false
    end
    local q = w:faceContact(p, contact)
    if not q and (s.pos ~= p or t.type ~= "mimic") then
      return false
    end
    self:stopInput()
    self.inspected, self.encounter = p, p
    self.encounterSource = {
      floor = s.floor,
      enemy = t,
      contact = q
    }
    self.encounterFocus, self.encounterHighlight = 1, 1
    self.hintText, self.hintUntil = nil, nil
    self:render()
    return true
  end
  list[#list + 1] = {label = "leave"}
  self:applyNpcMenuLabels(t.kind, list)
  if distance == 1 and (t.kind == "karlLetter" or t.kind == "fallenHero" or t.kind == "bloodWriting" or t.kind == "storyDiary" or t.kind == "lievBear" or t.decoration == "memoryBear" or t.decoration == "greenBear") then
    w:faceContact(p)
  end
  list.fieldSeat = p
  self.inspected = p
  local first
  for i, row in ipairs(list) do
    if not row.disabled then
      first = i
      break
    end
  end
  self.encounterFocus, self.encounterHighlight = first, first
  self.choices = list
  self.choicePage = 1
  self:render()
  return true
end

function Session:gear(slot)
  Inventory.open(self, slot, true)
end

local function showTurnWarning(self, mode)
  self:stopInput()
  self.confirm, self.pendingTurn = mode, nil
  self.encounterFocus, self.encounterHighlight = 1, 1
  self.storyOffset = 0
end

function Session:request(send, onResult, prepareFloor, clockOnly)
  self.pendingArrival, self.pendingDecode = nil, nil
  self.requestNumber = self.requestNumber + 1
  local number = self.requestNumber
  self.clockOnly = clockOnly
  self.busy = true
  
  local function current()
    return self.alive and number == self.requestNumber
  end
  
  local deferSnapshot
  if prepareFloor and (self.world or self.screen.localResources) and self.network.editorLocal and type(U.Time.frameCount) == "number" then
    function deferSnapshot(text, done)
      if not current() then
        return
      end
      self.pendingDecode = {
        received = U.Time.frameCount,
        done = done,
        thread = coroutine.create(function()
          return Data.decode(text, true)
        end)
      }
    end
  end
  send(function(record)
    if not current() then
      return
    end
    self.clockOnly = nil
    if not self:isForeground() then
      self:syncForeground()
    end
    local state = prepareFloor and record.snapshot
    if not self.world and self.screen.localResources and record.status == "ready" and self.localVersion and record.configVersion == self.localVersion and record.snapshot then
      local job = self.screen:prepareEntry(record.snapshot)
      if job then
        self.pendingArrival = {
          job = job,
          number = number,
          apply = onResult,
          record = record
        }
        return
      end
    end
    if state and state ~= Data.null and state.floor and self.world and self.world.state.floor ~= state.floor then
      local job = self.screen:prepareArrival(state)
      if job then
        self.pendingArrival = {
          job = job,
          number = number,
          apply = onResult,
          record = record
        }
        return
      end
    end
    local chest = self.openingChest
    if prepareFloor and chest then
      Field.chestDrops(self, state)
      
      function chest.reveal()
        if not current() then
          return
        end
        self.busy = false
        onResult(record)
      end
      
      return
    end
    if state and state ~= Data.null and self.world and self.network.editorLocal and not self.network.mark and type(U.Time.frameCount) == "number" then
      self.pendingArrival = {
        received = U.Time.frameCount,
        number = number,
        apply = onResult,
        record = record
      }
      return
    end
    self.busy = false
    onResult(record)
  end, function(reason)
    if not current() then
      return
    end
    self.clockOnly = nil
    self.busy = false
    self.openingChest = nil
    if self.startingScore and self.music then
      self.music:close()
      self.music = nil
    end
    self.startingPage, self.startingScore = nil, nil
    BattlePlayback.cancelWarm(self)
    self.exitWanted = nil
    if self.world then
      self.world:cancelStep()
    end
    self.movement = nil
    self:stopInput()
    if reason == "unavailable" or reason == "accountChanged" and self.network.mark or reason == "incompatible" then
      self.startId, self.startDifficulty, self.startPrevious = nil, nil, nil
      self:apply({
        status = reason == "incompatible" and "incompatible" or "unavailable"
      })
      return
    end
    if reason == "accountChanged" then
      self.startId, self.startDifficulty, self.startPrevious, self.lastCombat = nil, nil, nil, nil
      self:apply({
        status = "unavailable"
      })
      self:load()
      return
    end
    if reason == "insufficientClarity" or reason == "priceChanged" then
      self.startId, self.startDifficulty, self.startPrevious = nil, nil, nil
      if reason == "priceChanged" then
        self.menu = nil
        self:load()
        return
      end
      self.status = self.record.status == "empty" and "newGame" or nil
      CommonTips.OpenTips(self.screen:format("journeyClarityLow", {
        n = self.record.startClarityCost
      }), true)
      self:render()
      return
    end
    self.menu = nil
    if reason == "conflict" then
      if self.network.mark then
        self.startId, self.startDifficulty, self.startPrevious = nil, nil, nil
      end
      self:load()
      return
    end
    if reason == "requiresConfirmation" and self.pendingTurn then
      showTurnWarning(self, self.pendingTurn)
      self.status = nil
    elseif (reason == "configOutOfSync" or reason == "configInvalid") and self.network.editorLocal then
      self.startId, self.startDifficulty, self.startPrevious = nil, nil, nil
      self.status = reason
    elseif reason == "unsupported" or reason == "unsupportedAction" then
      self.status = "unsupported"
    else
      self.status = "network"
    end
    self:render()
  end, deferSnapshot)
end

function Session:battleTarget()
  local p = self.battle and self.battle.p or self.encounter
  return p and Endgame.target(self, self.world:tile(p))
end

function Session:preview(mode)
  local foe = self:battleTarget()
  if not foe or foe.kind ~= "enemy" then
    return
  end
  local result = self.combat.displayPreview(self.world.state, foe, mode, self.orbs.chosen)
  if result.error == Data.null then
    result.error = nil
  end
  return result
end

function Session:confirmedTurn(action, mode)
  self.pendingTurn = mode
  self.confirm = nil
  local s, foe = self.world.state, self:battleTarget()
  local receipt = {
    p = self.battle.p,
    mode = mode,
    enemyType = foe.type,
    enemyHp = foe.hp,
    kills = s.kills,
    gold = s.gold,
    ashSite = type(s.rush) == "table" and s.rush.site or nil
  }
  self:checkpoint(action, function(reply)
    self.pendingTurn = nil
    self.lastCombat = receipt
    local turns = reply.combatTurnsJson and Data.decode(reply.combatTurnsJson)
    if turns and turns[1] then
      receipt.kaiserFarewell = turns[1].kaiserFarewell
      receipt.loot = turns[1].loot
      receipt.runId, receipt.revision = reply.runId, reply.revision
      require("UIBSTower/KaiserLoot").prepare(self, receipt, turns[1])
      self.playback = BattlePlayback.new(self, receipt, turns[1])
      local gained = turns[1].orbsGained
      if (mode == "tonic" or mode == "largeTonic") and 0 < (turns[1].healing or 0) or mode == "starOrbBox" and gained and 0 < #gained then
        Inventory.playUse(self, mode)
      end
      if gained and 0 < #gained then
        require("UIBSTower/PickupFlight").receive(self, gained, #self.playback.shownOrbs - #gained, self.playback)
      end
      local orbAt = turns[1].combatOrbAt
      if type(orbAt) == "number" then
        self:pickupAt(orbAt + self.data.config.pickupFx.combatOrb * 0.72, "OrbSeat")
      end
      self:stopInput()
      if not turns[1].interrupt and mode ~= "owlOpening" then
        self.orbs.chosen = {}
      end
      self:render()
    else
      BattlePlayback.cancelWarm(self)
      self:load({})
    end
  end)
end

function Session:turn(mode, confirmed)
  if self.orbs.gesture or self.playback or OwlOpening.pending(self) then
    return
  end
  local enemy = self:battleTarget()
  if not enemy or Early.needsOrb(self, enemy, mode) then
    return
  end
  local result = self:preview(mode)
  if not result or result.error then
    return
  end
  if result.lethal and not confirmed then
    showTurnWarning(self, mode)
    self:render()
    return
  end
  local slots = {}
  if mode == "enchanted" then
    for i, v in ipairs(self.orbs.chosen) do
      slots[i] = v
    end
  end
  BattlePlayback.plan(self, result.recipe)
  self:confirmedTurn({
    kind = "battleTurn",
    mode = mode,
    slots = slots,
    confirmLethal = confirmed == true
  }, mode)
end

function Session:pickupAt(delay, name)
  self.scheduled[#self.scheduled + 1] = {
    at = self.elapsedMs + delay,
    pickup = name,
    run = self.record.runId,
    floor = self.world.state.floor
  }
end

function Session:cue(delay, id, gain)
  if delay <= 0 then
    self.sound:play(id, gain)
    return
  end
  self.scheduled[#self.scheduled + 1] = {
    at = self.elapsedMs + delay,
    id = id,
    gain = gain
  }
end

function Session:refreshStoryPage()
  if self.screen.refreshDialogueLine and self.screen.refreshDialogueLine() then
    return
  end
  self:render()
end

function Session:nextDollPage()
  local d = self.dollReading
  d.page = d.page + 1
  local line = self.data.config.dialoguePages.doll[d.page]
  if not line then
    self.dollReading, self.opening, self.storyCopy, self.dialogId = nil, nil, nil, nil
    self:kickDoll(d.p)
    return
  end
  self.dialogId = "doll"
  self.opening = {
    textId = line.textId,
    narration = true,
    text = self.data:text("cfg.dialoguePages.doll." .. line.textId .. ".text", line.text)
  }
  self.storyCopy = Story.typeLine(self.screen, self.dialogId, self.opening)
  self:refreshStoryPage()
end

function Session:useGroundDoll(action)
  local w, p = self.world, action.p
  local t = w:interactionTile(p)
  if t.kind ~= "doll" or not t.kicked then
    return
  end
  local pos = w.state.pos
  if math.abs(pos % 8 - p % 8) + math.abs(pos // 8 - p // 8) > 1 then
    self.choices, self.choiceDetail = nil, nil
    self:boardTarget("cell" .. p, action)
    return
  end
  if action.id == "kickDoll" then
    self:kickDoll(p)
    return
  end
  self:checkpoint(action, function()
    self.sound:play("confirm")
    self:load({
      floor = w.state.floor,
      p = pos,
      gear = "dollShield"
    })
  end)
end

function Session:kickDoll(p)
  local w = self.world
  local plan = DollFlight.plan(w, p)
  if not plan then
    self.choices = {
      {label = "leave"}
    }
    self.choiceDetail = self.screen:text("dollNoLanding")
    self:render()
    return
  end
  self:checkpoint({
    kind = "useItem",
    id = "kickDoll",
    p = p
  }, function()
    self:load({
      floor = w.state.floor,
      p = plan.approach and p or w.state.pos,
      dollFlight = plan
    })
  end)
end

local function landingKind(self, p)
  local t = self.world:interactionTile(p)
  if self.world:isFixture(t) then
    return t.kind
  end
end

local function interactOnArrival(self, p, kind, dollAction)
  if not kind or self.choices or self.battle or self.status or self.menu or self.opening or self.storyBeat or self.encounter or self.door or self.clueReading or self.world.state.pos ~= p or landingKind(self, p) ~= kind then
    return
  end
  if dollAction then
    self:useGroundDoll(dollAction)
  else
    self:inspect(p)
  end
end

function Session:load(resume)
  Field.clearOffering(self)
  if not resume then
    self.screen.hudValues = nil
  end
  if not resume then
    self.sanctumDripStart, self.sanctumDripIndex = nil, nil
    self.heroDaze, self.foeDaze = nil, nil
    self.orbFlights = nil
    self.pickupGains, self.killSoul, self.pickupBursts, self.healFx, self.openingChest = nil, nil, nil, nil, nil
    self.status = "loading"
    self:render()
  end
  if self.params.activityId == nil then
    self:apply({
      status = "unavailable"
    })
    return
  end
  local prior = self.record
  local revision = prior and prior.revision
  self:request(function(ok, fail, defer)
    self.network:info(ok, fail, self.localVersion, defer)
  end, function(record)
    if not prior or record.runId ~= prior.runId or record.revision ~= revision then
      resume = nil
    end
    if not resume then
      self.inspected = nil
    end
    local keyWalk = resume and resume.continueWalk and self.keyWalk
    local priorFloor = resume and self.world and self.world:floor()
    local beforeSearch = resume and resume.read and self.world and self.world:floor().grid
    local search = resume and resume.lootKind == "searchCorpse" and resume
    local beforeGain = resume and not search and resume.lootKind and self.world and self.world.state
    if resume and resume.orbSlot and record.snapshot and record.snapshot.orbCapacity == resume.orbSlot + 1 then
      self.orbEtch = {
        index = resume.orbSlot,
        start = self.screen.clock or 0
      }
    elseif not (resume and record.snapshot) or resume.floor ~= record.snapshot.floor then
      self.orbEtch = nil
    end
    if resume and resume.continueWalk and record.snapshot and type(record.snapshot.floor) == "number" and math.abs(record.snapshot.floor - resume.floor) == 1 then
      local gains = (self.data.config.portSettings or {}).soundGains or self.data.catalog.portDefaults.soundGains
      self.sound:play("fxStair", gains.runtime_changeFloor_fxStair)
    end
    local deferPaint = self:apply(record, search, resume)
    local renderBefore = self.renderRevision
    self.maxHpBloom = nil
    if resume and resume.healFrom and self.world and (resume.revive or self.world.state.floor == resume.floor) then
      local gained = self.world.state.hp - resume.healFrom
      Field.heal(self, resume.revive and self.world.state.pos or resume.gainAt or resume.p, gained, resume.drinkFx)
      if 0 < gained and resume.drinkFx == "springDrink" then
        Early.springReceipt(self, gained)
      end
      if 0 < gained and resume.drinkFx == "flaskDrink" and not resume.bag then
        self.sound:pickup("CrimsonHeal", 1, self.data.config.interface.interaction.pickupVolume)
      end
      if not deferPaint then
        self:render()
      end
    end
    if resume and resume.maxHpBefore and self.world and self.world.state.floor == resume.floor then
      local gain = self.world.state.maxHp - resume.maxHpBefore
      if 0 < gain then
        self.maxHpBloom = {
          amount = gain,
          start = self.elapsedMs,
          floor = resume.floor
        }
        if not deferPaint then
          self:render()
        end
      end
    end
    if resume and resume.continueWalk and self.world and not self.status and not self.opening and not self.storyBeat and not self.trainIntro and not self.battle and not self.choices then
      local state, floor = self.world.state, self.world:floor()
      if math.abs(state.floor - resume.floor) == 1 and state.facing then
        local stair = state.pos - state.facing[1] - 8 * state.facing[2]
        if stair ~= state.pos and (stair == floor.start or stair == floor.exit) then
          self.movement = {
            arrival = true,
            accepted = true,
            elapsed = 0,
            result = {
              from = stair,
              p = state.pos
            }
          }
          self.screen:hero(self.world, stair, state.pos, 0)
        end
      end
    end
    if resume and resume.mimic and self.world and self.battle and self.battle.p == resume.cell and self.world.state.floor == resume.floor then
      MimicReveal.open(self, resume.cell, resume.mimic)
    end
    if resume and self.world and not self.opening and not self.storyBeat and self.world.state.floor == resume.floor and self.world.state.pos == resume.p then
      self.route = resume.route
      if not self.battle and not self.choices and not self.status then
        self.keyWalk = keyWalk
        if resume.continueWalk and self.route and 0 < #self.route then
          self.destination = resume.destination
        end
      end
      if priorFloor and (resume.lever or priorFloor.pendingFloorDrops) then
        Early.fieldDrops(self, priorFloor, resume)
      end
      if resume.lever and self.world:floor().gateOpen then
        self.inspected = resume.lever
        self.leverPull = {
          tile = self.world:tile(resume.lever),
          start = self.screen.clock or 0
        }
        leverNotice(self)
        self:render()
      end
      if resume.firstBear then
        Early.startBear(self)
      end
      if beforeGain then
        Early.rewardGains(self, beforeGain, resume.gainAt or resume.p, resume.lootKind)
      end
      if resume.groundGain then
        Early.groundGain(self, resume.gainAt or resume.p, resume.groundGain, deferPaint)
      end
      interactOnArrival(self, resume.p, resume.landingKind, resume.dollAction)
      if resume.lessonVisit and not self.status and not self.choices and not self.battle then
        local lesson = self.world.state.firstOrbLesson
        local seat = lesson and lesson.stage == "taught" and lesson.floor == 0 and lesson.seat
        if type(seat) == "number" and self.world:tile(seat) and self.world:tile(seat).firstOrbTeacher and math.abs(seat % 8 - resume.p % 8) + math.abs(seat // 8 - resume.p // 8) == 1 then
          self:inspect(seat)
        end
      end
      if resume.visit and not self.choices and not self.battle then
        self:inspect(resume.visit)
      end
      if resume.altar and not self.choices and not self.battle then
        Field.offer(self, resume.altar, resume.altarHp)
      end
      if beforeGain and not deferPaint and (resume.lootKind == "openChest" or self.pickupGains and not self.choices) then
        self:render()
      end
      if resume.openedDoor and not self.choices and not self.battle then
        local p = resume.p
        self:direction(resume.openedDoor % 8 - p % 8, math.floor(resume.openedDoor / 8) - math.floor(p / 8))
      end
      if resume.shop and not self.choices and not self.battle then
        shopReceipt(self, resume, false)
      end
      if resume.bag and not self.choices and not self.battle then
        Inventory.open(self, resume.bag, resume.bagKeys, resume.bagOffset, resume.bagRarity)
      end
      if resume.gear and not self.choices and not self.battle then
        GearReward.open(self, resume.gear)
        self:render()
      end
      if resume.dollBoard and not self.choices and not self.battle then
        for i, t in ipairs(self.world:floor().grid) do
          if t.kind == "doll" and t.dropped and resume.dollBoard[i].kind ~= "doll" then
            self:inspect(i - 1)
            break
          end
        end
      end
      if resume.owlWarning and self.world:floor().owlGateWarned and self.world:tile(resume.owlWarning).kind == "door" then
        local key = self.world:doorKey(resume.owlWarning)
        self.choiceDetail = self.screen:text("owlGateWarning")
        self.inspected = resume.owlWarning
        self.choices = {
          {
            label = "leave",
            prisonWarning = resume.owlWarning
          }
        }
        self.doorSource = {
          floor = resume.floor,
          tile = self.world:tile(resume.owlWarning),
          key = key
        }
        self.encounterFocus, self.encounterHighlight = 1, 1
        if key then
          self.choices[2] = {
            label = "useKey",
            vars = {
              key = self.screen:keyName(key)
            },
            action = {
              kind = "openDoor",
              p = resume.owlWarning,
              key = key
            }
          }
        end
        self:render()
      end
      if resume.read and not self.choices and not self.battle then
        for _, id in ipairs(self.world.state.clues or {}) do
          if id == resume.read then
            self.clueReading = Story.clue(self.data, self.screen, id)
            Early.searchBear(self, beforeSearch, id, resume.gainAt)
            self.nextAction = nil
            self:render()
            break
          end
        end
      end
      if resume.continueWalk and self.destination and self.route and 0 < #self.route and not self.busy and not self.movement and not self.menu and not self.status and not self.choices and not self.battle and not self.opening and not self.storyBeat and not self.clueReading and not self.encounter and not self.door then
        self:walk(0)
      end
    end
    if deferPaint and self.renderRevision == renderBefore then
      self:render()
    end
  end, true)
end

function Session:tierLimit()
  local known = {}
  for _, id in ipairs((self.record.profile or {}).clearedDifficulties or {}) do
    known[id] = true
  end
  local limit = 1
  local rows = self.data.config.difficulties
  while limit < #rows and known[rows[limit].id] do
    limit = limit + 1
  end
  return limit
end

function Session:endingMenu()
  local s = self.world and self.world.state
  if not s or s.ending ~= "lastSquare" or self.finaleReplaying then
    return false
  end
  if self.dialogId ~= (s.stationEnding == true and "lastStation" or "ending") then
    return false
  end
  local count = #self.data.config.dialogues[self.dialogId]
  return count == 0 or self.opening ~= nil and (self.storyPage or 0) + 1 == count
end

function Session:canRestart()
  local s = self.world and self.world.state
  if self.screen and self.screen.localResources and self.network.editorLocal and (self.menu == "settings" or self.menu == "restart") then
    return self.record and self.record.canStart and s and not s.dead or false
  end
  return self.record and self.record.canStart and s and s.dead ~= true and (type(s.activeBattle) ~= "table" or s.activeBattle == Data.null) and not self.battle or false
end

function Session:openRestart()
  local s = self.world.state
  local parent = self.menu
  if parent == "settings" then
    self.sound:play("confirm")
  end
  
  local function show()
    if not (not self.leaving and not self.exitWanted and self.menu == parent and self:canRestart()) or self.world.state ~= s then
      return
    end
    self.restartFrom, self.menuOffset = parent, 0
    self.difficultyIndex = 1
    for i, row in ipairs(self.data.config.difficulties) do
      if row.id == s.difficulty then
        self.difficultyIndex = math.min(self:tierLimit(), i + (s.ending == "lastSquare" and 1 or 0))
        break
      end
    end
    self.menu = "restart"
    self:render()
  end
  
  local net = self.network
  if net.pendingFinish and net:pendingFinish() then
    self:request(function(ok, fail)
      net:flush("exit", function(saved, denied)
        if saved then
          ok(net:present())
        else
          fail(denied or net.conflicted and "conflict" or "transport")
        end
      end)
    end, function(record)
      if self.record and self.record.runId == record.runId then
        self.record.profile = record.profile
        show()
      end
    end)
  else
    show()
  end
end

function Session:start()
  local r = self.record
  if not (not self.busy and r) or not r.canStart then
    return
  end
  if r.status ~= "empty" and (r.status ~= "ready" or self.menu ~= "restart" or not self:canRestart()) then
    return
  end
  local index = self.difficultyIndex or 1
  if index < 1 or index > self:tierLimit() then
    return
  end
  local difficulty = self.data.config.difficulties[index].id
  if self.startDifficulty and self.startDifficulty ~= difficulty then
    return
  end
  if self.menu == "restart" then
    self.sound:play("confirm")
  end
  self.startDifficulty = difficulty
  self.startPrevious = r.runId or ""
  if r.status == "empty" and not self.world and self:isForeground() then
    local cfg = self.data.config.cinematics.firstEncounter
    self.startingPage = self.sound:play(cfg.pageSound, cfg.pageGain) ~= nil
    if #self.data.config.campaign[1].music == 1 and not self.sound.muted then
      self.music = self.music or Music.open(self.data, self.behaviour.gameObject)
      self.startingScore = true
      self:syncMusic()
    end
  end
  self.startId = self.startId or requestId()
  self:request(function(ok, fail)
    self.network:start(self.startId, r.runId, r.revision or 0, difficulty, ok, fail)
  end, function(record)
    self.startId, self.startDifficulty, self.difficultyIndex = nil, nil, nil
    self:apply(record)
  end)
end

function Session:checkpoint(action, acknowledge)
  self:checkpointActions({action}, acknowledge)
end

function Session:finishNinthMemory()
  local actions = {}
  for i = self.storyPage + 1, #self.data.config.dialogues.ninthTrain do
    actions[#actions + 1] = {kind = "storyNext"}
  end
  self.opening, self.storyCopy, self.nextAction = nil, nil, nil
  self.storyBeat = {
    id = "trainReturn",
    age = 0,
    span = self.data.config.cinematics.ninthTrain.returnMs,
    ninthPages = actions
  }
  self:syncMusic()
  self:render()
end

function Session:checkpointActions(actions, acknowledge, clockOnly)
  if self.finaleReplaying then
    require("UIBSTower/FinalReplay").step(self, actions[1])
    return
  end
  local r = self.record
  local id = requestId()
  local total = math.floor(self.clockMs or 0)
  if total > (self.clockSaved or 0) and actions[#actions].kind ~= "journeyTime" then
    actions[#actions + 1] = {
      kind = "journeyTime",
      totalMs = total
    }
  end
  self:request(function(ok, fail)
    self.network:checkpoint(id, r.runId, r.revision, actions, ok, fail, self.world)
  end, function(reply)
    if reply.status ~= "saved" or reply.runId ~= r.runId or reply.seed ~= self.world.state.seed or reply.revision ~= r.revision + 1 then
      self:load()
      return
    end
    r.revision = reply.revision
    if type(reply.playTimeMs) == "number" then
      self.clockSaved = reply.playTimeMs
      self.clockMs = reply.playTimeMs + math.max(0, (self.clockMs or 0) - total)
      self.world.state.playTimeMs = reply.playTimeMs
    end
    acknowledge(reply)
  end, nil, clockOnly)
end

function Session:direction(dx, dy, through)
  if self.openingChest then
    return
  end
  if self.maidenBreak then
    return
  end
  local world = self.world
  if self.busy or self.movement or self.opening or self.storyBeat or self.clueReading or self.status or self.menu or self.battle or self.encounter or self.door or self.choices or not world then
    return
  end
  local route = self.route
  local target = route and (route[#route] or self.destination)
  local result = world:step(dx, dy, target and {through = through, target = target} or nil)
  if result.kind ~= "move" then
    self.route = nil
    if result.reason == "wall" then
      showWallHint(self, result.tile, result.p)
    end
    if result.reason == "closedGate" and (world:courtLocked() or world:leverGuarded()) then
      leverNotice(self)
    end
    if result.kind == "interact" then
      local p = result.target or result.p
      if self:inspect(p, result.p) then
        return
      else
        self.status = "unsupported"
      end
    end
    self:render()
    return
  end
  if self.wallHint then
    if self.hintText == self.wallHint.text then
      self.hintText, self.hintUntil = nil, nil
    end
    self.wallHint = nil
  end
  local motion = {
    result = result,
    elapsed = 0,
    accepted = false
  }
  self.movement = motion
  local focus = self.destination and world:tile(self.destination).kind == "up" and self.destination or result.p
  if (self.destination or self.keyWalk) and self.screen.reuseWalkTarget and self.screen:reuseWalkTarget(self, focus) then
    self.inspected = focus
    self.screen:hero(world, result.from, result.p, 0)
  elseif self.inspected ~= focus or self.destination then
    self.inspected = focus
    self:render()
  else
    self.screen:hero(world, result.from, result.p, 0)
  end
  local entersStory = Story.entersSixthTrain(world, result.p) or Story.entersMaryStage(world, result.p) or world:arrivalVisit(result.p) ~= nil
  if self.network.mark then
    motion.accepted = true
    motion.needsInfo = entersStory
    return
  end
  local action = {
    kind = "move",
    dx = dx,
    dy = dy
  }
  if self.network.editorLocal and route and #route == 1 and target and not entersStory and result.tile.kind == "empty" and not result.tile.visit and world:tile(target).kind == "door" then
    action.faceDoor = target
  end
  self:checkpoint(action, function(reply)
    local ack = type(reply.ack) == "table" and reply.ack or reply
    motion.needsInfo = reply.needsInfo or ack.needsInfo or entersStory or ack.pos ~= nil and ack.pos ~= result.p or ack.floor ~= nil and ack.floor ~= result.floor
    motion.accepted = true
  end)
end

local function nextKeyStep(self)
  local walk = self.keyWalk
  if not walk or self.busy or self.movement then
    return
  end
  local dir = walk.queued or walk.held[#walk.held]
  if not dir then
    self.keyWalk = nil
    return
  end
  walk.queued = nil
  if walk.blocked == dir and walk.at == self.world.state.pos then
    return
  end
  self:direction(dir[2], dir[3])
  if not self.movement then
    walk.blocked, walk.at = dir, self.world.state.pos
  end
end

local function readWalkKeys(self, input)
  if self.battle or self.encounter or self.choices or self.confirm or self.door or self.storyBeat or self.clueReading then
    self.keyWalk = nil
    return
  end
  if not self.keyWalk and (input.anyKeyDown == false or self.busy and not self.movement) then
    return
  end
  for _, dir in ipairs(walkKeys) do
    if input.GetKeyDown(dir[1]) then
      local walk = self.keyWalk or {
        held = {}
      }
      self.keyWalk = walk
      walk.held[#walk.held + 1] = dir
      walk.blocked = nil
      if self.movement then
        walk.queued = dir
      end
      self.route, self.destination = nil, nil
    elseif self.keyWalk and input.GetKeyUp(dir[1]) then
      local held = self.keyWalk.held
      for i = #held, 1, -1 do
        if held[i] == dir then
          table.remove(held, i)
          break
        end
      end
      self.keyWalk.blocked = nil
    end
  end
  nextKeyStep(self)
end

function Session:walk(delta)
  local carry = 0
  local m = self.movement
  if m then
    local hero = self.data.config.heroes
    local duration = hero[hero.active].walkStepMs / 1000
    if m.accepted and duration > m.elapsed then
      carry = math.max(0, math.min(m.elapsed + delta - duration, duration / 4))
    end
    m.elapsed = math.min(m.elapsed + delta, duration)
    local fraction = m.elapsed * 1000 / hero[hero.active].walkStepMs
    if 0.9999 <= fraction and m.accepted then
      self.movement = nil
      if m.arrival then
        self.world.walkTiles = 1
        local gains = (self.data.config.portSettings or {}).soundGains or self.data.catalog.portDefaults.soundGains
        self.sound:play("stepA", gains and gains.runtime_updateMovement_stepA)
        if self.destination == m.result.p then
          self.destination, self.route = nil, nil
          interactOnArrival(self, m.result.p, landingKind(self, m.result.p))
          self:render()
        elseif self.screen.sortBoard and not self.destination and not self.screen.layoutDirty then
          self.screen:hero(self.world)
        else
          self:render()
        end
        nextKeyStep(self)
        return
      end
      local moved, event = self.world:arrive(m.result)
      if not moved then
        self:load()
        return
      end
      if self.network.mark then
        self.world.state.playTimeMs = math.floor(self.clockMs or 0)
        m.needsInfo = require("BSTower/RunActions").walk(self.network, self.world, event) or m.needsInfo
      end
      self.world.walkTiles = (self.world.walkTiles or 0) + 1
      local gains = (self.data.config.portSettings or {}).soundGains or self.data.catalog.portDefaults.soundGains
      self.sound:play(event.sound, gains and gains.runtime_updateMovement_sound)
      if event.notice then
        Early.groundNotice(self, event.p, m.result.tile.kind, event.notice)
      end
      local last = not self.route or #self.route == 0
      local readHere = self.keyWalk and not self.route and m.result.tile.kind == "book"
      local operate = last and event.kind == "move" and (self.destination == m.result.p or readHere or m.result.tile.kind == "lever" and not self.world:floor().gateOpen)
      local kind = operate and landingKind(self, m.result.p)
      if kind == "book" then
        self.keyWalk = nil
      end
      local dollAction = operate and self.route and self.route.dollAction
      if dollAction and dollAction.p ~= m.result.p then
        dollAction = nil
      end
      if m.needsInfo or self.world:arrivalVisit() or event.kind ~= "move" or m.result.tile.kind == "up" or m.result.tile.kind == "down" and 0 < m.result.floor then
        self.sound:pickup(event, nil, self.data.config.interface.interaction.pickupVolume)
        Field.pickup(self, m.result.p, event)
        if event.kind == "orb" then
          require("UIBSTower/PickupFlight").receive(self, {
            event.element
          }, event.slot)
        end
        self:load({
          p = m.result.p,
          floor = m.result.floor,
          route = self.route,
          destination = self.destination,
          landingKind = kind,
          dollAction = dollAction,
          continueWalk = true,
          orbSlot = event.kind == "orbCase" and self.world.state.orbCapacity - 1 or nil,
          groundGain = (event.kind == "candy" or event.kind == "supply" or event.kind == "key" or event.kind == "gem" or event.kind == "potion" or event.kind == "soulFragment" or event.kind == "orbCase") and event or nil
        })
        return
      end
      if last then
        self.destination = nil
      end
      if dollAction then
        self.route = nil
      end
      interactOnArrival(self, m.result.p, kind, dollAction)
      if dollAction then
        return
      end
      if not event.notice and (not (not (not last and self.destination) or self.keyWalk or self.busy) or last and (operate or self.keyWalk) and self.screen.reuseWalkTarget and self.screen:reuseWalkTarget(self, m.result.p)) then
        self.screen:hero(self.world)
      else
        self:render()
      end
      nextKeyStep(self)
    else
      m.fraction = math.min(0.9999, fraction)
      self.screen:hero(self.world, m.result.from, m.result.p, m.fraction)
      return
    end
  end
  if self.route and not self.busy and not self.movement then
    local p = table.remove(self.route, 1)
    if p == nil then
      self.route = nil
      return
    end
    local pos = self.world.state.pos
    if #self.route == 0 and self.world:shownTile(p).kind == "lever" and self:inspect(p) then
      return
    end
    self:direction(p % 8 - pos % 8, math.floor(p / 8) - math.floor(pos / 8), 0 < #self.route)
  end
  local nextMove = self.movement
  if 0 < carry and nextMove and nextMove.elapsed == 0 and not nextMove.arrival then
    local heroes = self.data.config.heroes
    nextMove.elapsed = carry
    nextMove.fraction = carry * 1000 / heroes[heroes.active].walkStepMs
    self.screen:hero(self.world, nextMove.result.from, nextMove.result.p, nextMove.fraction)
  end
end

local function activeInteraction(self, forNavigation)
  local box = self.screen.interactionBounds
  if not box or self.busy or self.status or self.opening or self.menu or self.confirm or self.battle then
    return
  end
  if box.choices and box.choices ~= self.choices then
    return
  end
  if not forNavigation and (box.required or self.choices and self.choices.requiredSeat) then
    return
  end
  if Story.challengeChoice(self.choices) and box.action ~= "challengeClose" then
    return
  end
  return box
end

local function outsidePanel(self)
  if self.busy or self.playback or self.startId then
    return
  end
  local sheet = self.screen.dismissBounds
  if not sheet or sheet.panel == "ServicePanel" then
    return activeInteraction(self)
  end
  if not sheet.action or not self.menu and self.choices and self.choices.requiredSeat then
    return
  end
  return sheet
end

local function dismissInteraction(self, box)
  if box.action then
    self:activate(box.action)
    return
  end
  self:stopInput()
  self.choices, self.choiceDetail, self.choicePage, self.inspected = nil, nil, nil, nil
  self.encounterFocus, self.encounterHighlight = nil, nil
  self:render()
end

local linearScenes = {
  mabelIntro = "storyNext",
  mabelFinal = "storyNext",
  mabelTrialOffer = "storyNext",
  lastDecline = "storyNext",
  mabelTrialAccept = "storyNext",
  firstEncounter = "openingNext",
  liviaFirst = "lessonNext",
  mabelFive = "storyNext",
  nordenVisit = "storyNext",
  mabelTen = "storyNext",
  twelfthTrain = "storyNext",
  twentiethTrain = "storyNext",
  twentyFirstTrain = "storyNext",
  lievBarrier = "storyNext",
  lievSixteen = "storyNext",
  lievSeventeen = "storyNext",
  lievEighteen = "storyNext"
}

local function dialogueSkipCount(self)
  if not self.world or self.menu or self.status or self.confirm or self.choices or self.clueReading or self.finaleReplaying or self.battle then
    return
  end
  if Story.nordenMotion(self.storyBeat) then
    local count = self.storyBeat.id == "nordenArrival" and #self.data.config.dialogues.nordenVisit + 2 or 1
    if count <= 31 then
      return count
    end
    return
  end
  if not self.opening or self.storyBeat then
    return
  end
  local id = self.dialogId
  if not (id and self.data.config.dialogueModes[id] == "story" and linearScenes[id]) or linearScenes[id] ~= self.nextAction or self.world.state.lievReunion == true then
    return
  end
  local lines = self.data.config.dialogues[id]
  local page = self.storyPage
  if lines and type(page) == "number" and lines[page + 1] == self.opening then
    local count = #lines - page + (id == "nordenVisit" and 1 or 0)
    if count <= 31 then
      return count
    end
  end
end

function Session:canSkipDialogue()
  return dialogueSkipCount(self) ~= nil
end

local function skipDialogue(self)
  local count = dialogueSkipCount(self)
  if not count then
    return
  end
  local actions, restore = {}, Story.afterDialogue(self)
  local kind = Story.nordenMotion(self.storyBeat) and "storyNext" or self.nextAction
  for i = 1, count do
    actions[i] = {kind = kind}
  end
  if Story.nordenMotion(self.storyBeat) then
    local c = self.data.config.cinematics.nordenVisit
    for _, sound in ipairs({
      c.sinkSound,
      c.sealSound,
      c.travelSound,
      c.burrowSound,
      c.landSound
    }) do
      self.sound:stop(sound)
      for i = #self.scheduled, 1, -1 do
        if self.scheduled[i].id == sound then
          table.remove(self.scheduled, i)
        end
      end
    end
  end
  if self.dialogId == "mabelFive" and self.returnVisit then
    restore = {
      p = self.world.state.pos,
      floor = self.world.state.floor,
      visit = self.returnVisit
    }
    if self.fifthCut then
      for _, cue in ipairs(self.fifthCut.frames.cues) do
        self.sound:stop(cue.id)
      end
    end
  end
  if self.stagePlay then
    local cfg = self.stagePlay.cfg
    for _, clip in ipairs({
      cfg.enterSound,
      cfg.stepSound,
      cfg.pageSound,
      cfg.exitSound
    }) do
      self.sound:stop(clip)
    end
  end
  self:stopInput()
  self:checkpointActions(actions, function()
    self:load(restore)
  end)
end

function Session:target(x, y)
  if self.healReceipt then
    return
  end
  if self.mirandaStudy then
    return
  end
  local screen = self.screen
  local id = screen:hit(x, y)
  if self.menu == "observerExit" then
    return id == "observerReturn" and id or nil
  end
  local box = outsidePanel(self)
  if box and (x < box.x or y < box.y or x >= box.x + box.w or y >= box.y + box.h) then
    if self.menu == "inventory" and not self.battle and id and (id == "inv.bag" or id == "settings" or id:match("^gear%.")) then
      return id
    end
    return "outsideInteraction"
  end
  if self.status == "newGame" then
    if not self.busy and not self.startId and (id == "start" or id == "exit") then
      return id
    end
    return
  end
  if self.mimicReveal then
    return id == "exit" and id or nil
  end
  if self.status == "network" or self.status == "configOutOfSync" or self.status == "configInvalid" then
    return (id == "exit" or id == "retry") and id or nil
  end
  if self.kaiserFarewell then
    return (id == "exit" or id == "skipKaiser" and self.params.kaiserPreviewSkip == true) and id or nil
  end
  if self.menu then
    if self.menu == "inventory" then
      return (id == "exit" or id and id:match("^inv%.")) and id or nil
    end
    if self.menu == "spellbook" then
      return (id == "exit" or id == "rec.scroll" or id and id:match("^book%.")) and id or nil
    end
    if id and id:match("^rec%.") then
      return id
    end
    return (id == "exit" or id == "menuClose" or id == "menuScroll" or id == "resume" or id == "restart" or id == "menuSound" or id == "menuLanguage" or id == "language.back" or languageOptions[id] or id == "cancelRestart" or id == "start" or id and id:match("^difficulty%d+$")) and id or nil
  end
  if self.world and self.world.state.dead and not self.status then
    return (id == "exit" or id == "settings" or id == "choice1") and id or nil
  end
  if self.confirm then
    return (id == "cancelTurn" or id == "turnItems" or id == "confirmTurn" or id == "turnClose" or id == "turnBackdrop" or id == "storyScroll") and id or nil
  end
  if id == "skipDialogue" and self:canSkipDialogue() then
    return id
  end
  if id == "skipGuest" and Story.canSkipGuest(self) then
    return id
  end
  if id == "skipVisit" and Story.canSkipTrain(self) then
    return id
  end
  if self.storyBeat or self.fifthCut then
    return (id == "exit" or id == "settings") and id or nil
  end
  if self.clueReading then
    return (id == "exit" or id == "next" or id == "clueClose" or id == "storyScroll") and id or nil
  end
  if self:endingMenu() and (id == "restart" or id == "replayFinal") then
    return id
  end
  if self.opening and (id == "storyScroll" or id == "skipVisit" and self.dialogId == "mabelThirteen" or id == "skipLast" and Endgame.canSkip(self)) then
    return id
  end
  if self.encounter and not self.status then
    return (id == "fight" or id == "retreat" or id == "exit") and id or nil
  end
  if self.door and not self.status then
    return (id == "openDoor" or id == "leaveDoor" or id == "exit") and id or nil
  end
  if self.choices and not self.status and not self.opening then
    if self.choices.road then
      return id and (id:match("^choice%d+$") or id:match("^road%.") or id == "book.back" or id == "book.return" or id == "rec.scroll" and self.choices.road.zoom) and id or nil
    end
    if self.choices.serviceTab then
      if self.choices.purchase then
        return id and id:match("^purchase%.") and id or nil
      end
      return (id == "service.scroll" or id and id:match("^choice%d+$")) and id or nil
    end
    if self.choices[1].prisonWarning or self.choices[2] and self.choices[2].challenge then
      return (id == "challengeClose" or id == "challengeBackdrop" or id == "storyScroll" or id == "choice1" or id == "choice2") and id or nil
    end
    if id == "storyScroll" and self.choices[1] and (self.gearReward or self.choices[1].altarTitle or self.choices[1].learnedBook) then
      return id
    end
    return (id == "exit" or id == "settings" or id == "pagePrev" or id == "pageNext" or id and id:match("^choice%d+$")) and id or nil
  end
  if id and (not (self.status or self.opening) or id == "exit" or id == "settings" or id == "retry" or id == "dismiss" or id == "start" or id == "next") then
    return id
  end
  if self.opening and not self.status and not self.choices and not self:endingMenu() then
    return "next"
  end
  if self.status or self.opening or self.encounter or self.battle or self.confirm or self.door or self.choices or not self.world then
    return
  end
  return require("UIBSTower/BoardPicking").target(screen, self.world, x, y)
end

function Session:finishExit()
  self.exitWanted = nil
  if not self:isForeground() then
    self.exitReady = true
    self:syncForeground()
    return
  end
  self.exitReady, self.leaving = nil, true
  self:suspendInput()
  UIManager:GoBack()
end

local function retryPlaybackRead(session, id)
  return session.playback and session.playback.awaitingRecord and session.status and (id == "retry" or id == "dismiss")
end

local function rememberCloudExit(self)
  local cloud = self.network
  if not (cloud.flush and cloud.run and not cloud.refresh and not cloud.build and not cloud.recover and self.record) or self.record.runId ~= cloud.runId then
    return
  end
  local s = cloud.run
  s.playTimeMs = math.max(s.playTimeMs or 0, math.floor(self.clockMs or 0))
  local v = self.kaiserFarewell
  if v and not self.status and require("BSTower/RunActions").pauseKaiser(s, math.min(math.floor(v.age), v.span - 1)) then
    cloud:mark(s.floor, true)
  end
end

function Session:settleEnding()
  local record = self.record
  if not (self.world and not self.status and record) or not record.runId then
    return false
  end
  if self.world.state.ending ~= "lastSquare" then
    self.playingRun = record.runId
    return false
  end
  if not self:endingMenu() or self.receiptedRun == record.runId then
    return false
  end
  if self.collecting or self.retryCollection then
    return true
  end
  local fresh = self.playingRun == record.runId
  self.playingRun = nil
  local net = self.network
  if fresh or net.pendingFinish and net:pendingFinish() or require("UIBSTower/ExploreHud").observerBalance(self) > 0 then
    self:collectObserver(true)
    return true
  end
  self.receiptedRun = record.runId
  return false
end

function Session:exitReceipt(gain, completion)
  if not self.alive or self.leaving then
    return
  end
  self.busy, self.exitWanted, self.collecting = false, nil, nil
  self.completionReceipt, self.observerBonus = completion, nil
  if completion then
    self.receiptedRun = self.record.runId
    if self.network.sequence then
      self.record.revision = self.network.sequence
    end
    local receipts = self.record.profile.observerFirstClears
    local award = receipts and receipts[self.world.state.difficulty]
    if gain and award and award.runId == self.record.runId and type(award.amount) == "number" and gain >= award.amount then
      self.observerBonus = award.amount
    end
  end
  self:stopInput()
  self.menu, self.observerGain, self.panelFocus = "observerExit", gain, "observerReturn"
  self:render()
end

function Session:collectObserver(completion)
  if self.network.flush then
    local collect = self.world and self.network.run and not self.network.refresh
    self.busy, self.collecting = true, true
    
    local function leave()
      if not self.alive then
        return
      end
      self.busy, self.collecting = false, nil
      self:finishExit()
    end
    
    local function save()
      if not self.alive then
        return
      end
      rememberCloudExit(self)
      self.network:flush(collect and "collect" or "exit", function(done, _, _, gain)
        if not self.alive then
          return
        end
        if done and collect then
          return self:exitReceipt(gain, completion)
        end
        if done or self.network.conflicted or self.network.closed then
          return leave()
        end
        if self.network.editorLocal or completion and (self.network.failed == "encodeError" or self.network.localSaveFailed) then
          self.busy, self.exitWanted, self.collecting = false, nil, nil
          self.status, self.retryCollection = "network", save
          self:render()
          return
        end
        if self.network.failed == "encodeError" or self.network.localSaveFailed then
          self.busy, self.exitWanted, self.collecting = false, nil, nil
          return
        end
        CommonTips.OnPrompt("\232\191\155\229\186\166\229\176\154\230\156\170\229\144\140\230\173\165\229\136\176\228\186\145\231\171\175\227\128\130\228\191\157\231\149\153\229\156\168\230\156\172\230\156\186\229\144\142\239\188\140\229\143\175\229\156\168\230\173\164\232\174\190\229\164\135\233\135\141\230\150\176\232\191\155\229\133\165\230\151\182\232\161\165\228\188\160\227\128\130", "\233\135\141\232\175\149", "\228\191\157\231\149\153\229\185\182\233\128\128\229\135\186", save, leave, true)
      end)
    end
    
    save()
    return
  end
  if not self.world or self.status then
    return self:finishExit()
  end
  local actions = {
    {
      kind = "observerExit"
    }
  }
  local v = self.kaiserFarewell
  if v then
    actions[#actions + 1] = {
      kind = "kaiserPause",
      ageMs = math.min(math.floor(v.age), v.span - 1)
    }
  end
  self:checkpointActions(actions, function(reply)
    self.record.profile.observerOffset = reply.observerOffset
    self:exitReceipt(reply.observerGain, completion)
  end)
end

function Session:activate(id)
  if self.leaving or self.collecting then
    return
  end
  if self.retryCollection then
    if id == "retry" or id == "exit" then
      local retry = self.retryCollection
      self.status, self.retryCollection = nil, nil
      self.busy, self.collecting = true, true
      retry()
    end
    return
  end
  if self.menu == "observerExit" then
    if id ~= "observerReturn" then
      return
    end
    if not self.completionReceipt then
      return self:finishExit()
    end
    self.menu, self.completionReceipt, self.observerGain, self.observerBonus = nil, nil, nil, nil
    self:render()
    return
  end
  if self.offering then
    return
  end
  if id == "choice0" and self.choices and self.choices[1] and self.choices[1].altarTitle then
    id = "choice" .. #self.choices
  end
  if self.openingChest then
    return
  end
  if self.healReceipt then
    return
  end
  if not self.alive or self.leaving or self.exitReady then
    return
  end
  self.panelRevision = (self.panelRevision or 0) + 1
  self.orbLit = nil
  self.orbs.focus = nil
  local purchase = self.choices and self.choices.purchase
  if purchase and not self.status and not self.menu and id ~= "exit" then
    if self.busy then
      return
    end
    if purchase.paid then
      if id ~= "purchase.done" or self.elapsedMs - purchase.started < 235 then
        return
      end
    elseif id == "purchase.plus" or id == "purchase.minus" or id == "purchase.five" or id == "purchase.max" then
      if 1 >= purchase.limit then
        return
      end
      local q = id == "purchase.max" and purchase.limit or id == "purchase.five" and 5 or purchase.quantity + (id == "purchase.plus" and 1 or -1)
      purchase.quantity = math.min(purchase.limit, math.max(1, q))
      purchase.cost = purchase.quantity * purchase.choice.product.price
      self:render()
      return
    elseif id == "purchase.ok" and self.choices[purchase.index] == purchase.choice then
      local row = purchase.choice.product
      if not (not purchase.choice.confirmService or serviceAvailable(self.world, purchase.choice)) or row and purchase.quantity > Shelf.purchaseLimit(self.data, self.world.state, row) then
        self.choices.purchase = nil
        self:shop(purchase.choice.returnShop, purchase.choice.tab, self.choices.offset)
        self:render()
        return
      end
      id = "choice" .. purchase.index
    elseif id ~= "purchase.cancel" then
      return
    end
    self.choices.purchase = nil
    if purchase.paid or id == "purchase.cancel" then
      self:render()
      return
    end
  end
  local dismissChallenge = id == "challengeClose" or id == "challengeBackdrop"
  if dismissChallenge then
    if not Story.challengeChoice(self.choices) then
      return
    end
    id = self.choices[1].challenge and "choice2" or "choice1"
  end
  if id == "exit" then
    if self.network.mark and self.network.closed then
      return self:finishExit()
    end
    if self.network.starting then
      self.network:close()
      self.busy = false
      return self:finishExit()
    end
    if self.busy then
      self.exitWanted = true
      return
    end
    if self.finaleReplaying then
      self:finishExit()
      return
    end
    if self.record and self.record.runId and self.receiptedRun == self.record.runId then
      return self:finishExit()
    end
    return self:collectObserver(false)
  end
  if self.busy and (not self.clockOnly or self.exitWanted or id ~= "settings" and id ~= "resume" and id ~= "menuClose" and id ~= "menuLanguage" and id ~= "language.back") then
    return
  end
  if retryPlaybackRead(self, id) then
    self:load(self.playback.awaitingRecord)
    return
  end
  if self.trainIntro or self.finiaShift or self.playback or OwlOpening.pending(self) then
    return
  end
  if self.kaiserFarewell and id ~= "retry" then
    if id == "skipKaiser" and self.params.kaiserPreviewSkip then
      KaiserFlow.finish(self)
    end
    return
  end
  if self.battle and self.battle.openingDialogue and self.world:tile(self.battle.p).type == "owl" and id ~= "next" then
    return
  end
  if id == "skipDialogue" then
    skipDialogue(self)
    return
  end
  if id == "skipVisit" and Story.canSkipTrain(self) then
    if self.dialogId == "ninthTrain" then
      self:finishNinthMemory()
      return
    end
    self:checkpoint({kind = "skipLast"}, function()
      self:load({})
    end)
    return
  end
  if id == "skipVisit" and self.opening and self.dialogId == "mabelThirteen" then
    local actions = {}
    for i = self.storyPage + 1, #self.data.config.dialogues.mabelThirteen do
      actions[#actions + 1] = {kind = "storyNext"}
    end
    self:checkpointActions(actions, function()
      self:load({})
    end)
    return
  end
  if id == "skipGuest" and Story.canSkipGuest(self) then
    local resume = Story.afterDialogue(self)
    self:checkpoint({kind = "skipLast"}, function()
      self.inspected = nil
      local cfg = self.data.config.cinematics
      local wine = cfg.wineAmbush
      local clips = {
        cfg.mabelTen.exitSound,
        cfg.lievDeparture.flightSound,
        cfg.lievDeparture.shortSound,
        "fxMabelFilmLow",
        wine.flightSound,
        wine.chargeSound,
        wine.castSound,
        wine.deathSound,
        wine.fallSound
      }
      if self.world.state.floor >= 23 then
        clips = {
          cfg.firstEncounter.enterSound,
          "fxMabelFilmMid",
          "fxMabelBlink",
          cfg.lievDeparture.shortSound,
          cfg.lievDeparture.flightSound
        }
      end
      for _, clip in ipairs(clips) do
        self.sound:stop(clip)
        for i = #self.scheduled, 1, -1 do
          if self.scheduled[i].id == clip then
            table.remove(self.scheduled, i)
          end
        end
      end
      self:load(resume)
    end)
    return
  end
  if Endgame.activate(self, id) then
    return
  end
  if self.choices and self.choices.road then
    id = Spellbook.roadAction(self, id)
    if not id then
      return
    end
  end
  if Spellbook.act(self, id) then
    return
  end
  if Inventory.act(self, id) then
    return
  end
  if id == "sortOrbs" then
    if not self.world or self.movement or self.opening or self.choices or self.menu or self.status or self.confirm or self.encounter or self.door or self.orbs.gesture then
      return
    end
    local state = self.world.state
    if #state.orbs == 0 or not self.orbs:canArrange(state, self.battle) then
      return
    end
    self:checkpoint({kind = "sortOrbs"}, function()
      local map = self.orbs:arrange(state)
      for i, slot in ipairs(self.orbs.chosen) do
        self.orbs.chosen[i] = map[slot + 1]
      end
      local gains = (self.data.config.portSettings or {}).soundGains or self.data.catalog.portDefaults.soundGains
      self.sound:ui("fxOrbSort", gains["combat-runtime_event_fxOrbSort"])
      self:render()
    end)
    return
  end
  if Records.act(self, id) then
    return
  end
  if id == "settings" then
    if not self.world or self.movement or self.status then
      return
    end
    self:stopInput()
    self.inventory = nil
    self.menu, self.menuOffset = "settings", 0
    self:render()
    return
  elseif id == "resume" or id == "menuClose" and self.menu == "settings" then
    if id == "resume" then
      self.sound:play("confirm")
    end
    self.menu = nil
    self:render()
    return
  elseif self.menu == "settings" and id == "menuLanguage" then
    self.menu, self.menuOffset = "languages", 0
    self:render()
    return
  elseif self.menu == "languages" and (id == "menuClose" or id == "language.back") then
    self.menu, self.menuOffset = "settings", 0
    self:render()
    return
  elseif self.menu == "languages" and languageOptions[id] then
    self.menu, self.menuOffset = "settings", 0
    local index = languageOptions[id]
    if self.data.languageId ~= languages[index] then
      self.data:setLanguage(languages[index], self.languageWarm)
      self.screen:refreshLanguage()
      if self.stagePlay then
        local play = self.stagePlay
        local fresh = Opening.new(play.cfg, self.world:floor(), self.data.config.dialogues.firstEncounter, play.page, self.screen:named(self.opening.text))
        play.text, play.words = fresh.text, fresh.words
      elseif self.opening and self.storyCopy then
        local old = self.storyCopy
        self.storyCopy = Story.typeLine(self.screen, self.dialogId, self.opening)
        self.storyCopy.age = math.min(1, old.age / (20 * math.max(1, #old.ends - 1))) * 20 * (#self.storyCopy.ends - 1)
      end
      self.storyOffset = 0
    end
    self:render()
    U.PlayerPrefs.SetInt(self.languageKey, index)
    U.PlayerPrefs.Save()
    return
  elseif id == "menuSound" then
    local muted = not self.sound.muted
    self.sound:setMuted(muted)
    self:syncMusic()
    if not muted then
      self.sound:play("confirm")
    end
    U.PlayerPrefs.SetInt(muteKey, muted and 1 or 0)
    U.PlayerPrefs.Save()
    self:render()
    return
  elseif id == "replayFinal" and not self.menu and self:endingMenu() then
    Endgame.replay(self)
    return
  elseif id == "restart" and (self.menu == "settings" or not self.menu and self:endingMenu()) and self:canRestart() then
    self:openRestart()
    return
  elseif (id == "cancelRestart" or id == "menuClose") and self.menu == "restart" then
    if id == "cancelRestart" then
      self.sound:play("confirm")
    end
    self.menu, self.restartFrom, self.menuOffset = self.restartFrom, nil, 0
    self:render()
    return
  end
  local index = tonumber(id:match("^difficulty(%d+)$"))
  if index and 1 <= index and self.menu == "restart" and index <= self:tierLimit() and not self.startId then
    self.difficultyIndex, self.panelFocus = index, id
    self:render()
    return
  end
  if id == "pagePrev" or id == "pageNext" then
    self.choicePage = self.choicePage + (id == "pageNext" and 1 or -1)
    self:render()
    return
  end
  local slot = id:match("^gear%.(%a+)$")
  if slot then
    self:gear(slot)
    return
  end
  local choice = tonumber(id:match("^choice(%d+)$"))
  if choice and self.choices and self.choices[choice] then
    local item = self.choices[choice]
    local shopOffset = self.choices.offset
    if item.disabled then
      return
    end
    if item.confirmService or self.choices.serviceTab == "buySupplies" and item.product and item.product.kind == "supply" then
      if self.busy or self.status then
        return
      end
      if not purchase then
        local limit = item.confirmService and 1 or Shelf.purchaseLimit(self.data, self.world.state, item.product)
        if limit < 1 then
          return
        end
        self.choices.purchase = {
          choice = item,
          index = choice,
          cost = item.confirmService and item.cost or item.product.price,
          before = self.world.state.gold,
          quantity = 1,
          limit = limit
        }
        self:render()
        return
      end
    end
    if item.reason and item.label == "useSpring" then
      self.hintText, self.hintUntil = self.screen:text(item.reason), self.elapsedMs + self.data.config.interface.interaction.noticeMs
      self:render()
      return
    end
    if item.learnedBook then
      require("UIBSTower/SpellPreview").release(self.screen)
    end
    if item.victoryReceipt then
      victoryReceipt(self, item.victoryReceipt, item.nextBook)
      return
    end
    if self.choices.shopReceipt and not item.action then
      self.sound:play("confirm")
      self.gearReward = nil
      self:shop(item.returnShop, item.tab, shopOffset)
      return
    end
    if item.challenge then
      if self.world.state.floor ~= item.floor or self.world:tile(item.challenge) ~= item.enemy or Story.challengeTarget(self.world, item.challenge) ~= item.challenge then
        self.choices, self.choiceDetail = nil, nil
        self:render()
        return
      end
      if not item.action then
        self:stopInput()
        self.choices = {
          {label = "cancel"},
          {
            label = "confirmBossChallenge",
            challenge = item.challenge,
            floor = item.floor,
            enemy = item.enemy,
            action = {
              kind = "acceptChallenge",
              p = item.challenge,
              contact = item.contact
            }
          }
        }
        self.choiceDetail = self.screen:text("bossChallengeWarning")
        self.encounterFocus, self.encounterHighlight = 1, 1
        self.storyOffset = 0
        self.sound:play("confirm")
        self.choicePage = 1
        self:render()
        return
      end
    end
    if item.altar then
      Early.altar(self, item.altar)
      return
    end
    if item.visit then
      self:inspect(item.visit)
      return
    end
    if item.shop then
      if item.tab == "magicStudyMenu" then
        self.sound:ui("fxBookPage")
      else
        self.sound:play("confirm")
      end
      self:shop(item.shop, item.tab)
      return
    end
    if item.farewell then
      self.choices, self.choiceDetail, self.storyCopy = nil, nil, nil
      self.dialogId, self.storyPage, self.storyOffset = item.farewell, 0, 0
      self.opening, self.nextAction = self.data.config.dialogues[item.farewell][1], "dismissFarewell"
      self.storySpeaker, self.storyPortrait = "polarBear", "polarBear"
      self.storyCopy = Story.typeLine(self.screen, self.dialogId, self.opening)
      self:render()
      return
    end
    local a = item.action
    if not a then
      if Story.challengeChoice(self.choices) then
        self:stopInput()
        if self.choices[1].challenge then
          self.hintText = self.screen:text("leftEncounter")
          self.hintUntil = self.elapsedMs + self.data.config.interface.interaction.noticeMs
        end
        if not dismissChallenge then
          self.sound:play("confirm")
        end
      end
      self.choices, self.choiceDetail, self.gearReward = nil, nil, nil
      self:render()
      return
    end
    if a.kind == "openDoor" then
      self:openDoor(a.p)
      return
    end
    if a.kind == "inspectClue" then
      local writing = require("UIBSTower/StageWriting")
      if writing.begin(self, a) then
        self.sound:play("confirm")
        return
      end
    end
    if a.kind == "useItem" and (a.id == "kickDoll" or a.id == "takeDoll") then
      self:useGroundDoll(a)
      return
    end
    local altarHp = a.kind == "sacrifice" and self.world.state.hp
    local chest = not item.mimic and (a.kind == "openChest" or a.kind == "openRabbitChest")
    local requestedAt = chest and U.Time.realtimeSinceStartup
    local field = activeInteraction(self)
    if field and field.choices and field.first then
      dismissInteraction(self, field)
    end
    local chestKind = chest and self.world:tile(a.p).kind
    local spring = a.kind == "rest" and not item.returnShop and self.world:shownTile(a.p).kind == "spring"
    local restores = a.kind == "rest" or a.kind == "lightCamp" or a.kind == "drinkBeer" or a.kind == "revive"
    local healFrom = restores and self.world.state.hp or nil
    local shopBefore = item.returnShop and {
      hp = self.world.state.hp,
      maxHp = self.world:maxHp(),
      gold = self.world.state.gold,
      gear = item.forge and self.world.state.gearBag
    }
    local actions = {a}
    if purchase and a.kind == "buy" then
      shopBefore.quantity = purchase.quantity
      for i = 2, purchase.quantity do
        actions[i] = {
          kind = a.kind,
          p = a.p,
          id = a.id
        }
      end
    end
    self:checkpointActions(actions, function()
      if item.mimic then
        self:load({
          mimic = item.mimic,
          cell = a.p,
          floor = self.world.state.floor
        })
        return
      end
      if spring then
        self.sound:play("confirm")
      end
      if item.confirmService or a.kind == "buy" or a.kind == "trade" then
        shopReceiptSound(self, item, a)
      elseif a.kind == "pullLever" then
        local gains = (self.data.config.portSettings or {}).soundGains or self.data.catalog.portDefaults.soundGains
        self.sound:play("gateSlam", gains.runtime_operateLever_gateSlam)
        self.sound:play("confirm")
      elseif a.kind ~= "takeGear" and a.kind ~= "searchCorpse" and a.kind ~= "breakFixture" and a.kind ~= "drinkBeer" then
        self.sound:play("confirm")
      end
      
      local function reveal()
        self:load({
          floor = self.world.state.floor,
          p = self.world.state.pos,
          shop = item.returnShop,
          tab = item.tab,
          shopOffset = shopOffset,
          visit = a.kind == "lightCamp" and self.world.state.pos or nil,
          healFrom = healFrom,
          revive = a.kind == "revive",
          drinkFx = spring and "springDrink" or a.kind == "lightCamp" and "flaskDrink" or nil,
          shopChoice = item.returnShop and item,
          shopBefore = shopBefore,
          randomLesson = item.product and item.product.randomLesson,
          purchaseKind = item.product and item.product.kind,
          purchaseId = item.product and item.product.id,
          maiden = a.kind == "breakFixture" and self.world:tile(a.p).kind == "ironMaiden" and a.p or nil,
          drinkBeer = a.kind == "drinkBeer" and a.p or nil,
          goldBefore = a.kind == "breakFixture" and self.world.state.gold or nil,
          cellarProp = a.kind == "breakFixture" and self.world:tile(a.p).cellarProp or nil,
          clot = a.kind == "breakFixture" and self.world:tile(a.p).kind == "sanctumClot" and a.p or nil,
          lever = a.kind == "pullLever" and a.p or nil,
          firstBear = a.kind == "pullLever" and not self.world:floor().gateOpen and (self.world.state.floor == 0 or self.world.state.floor == 3 or self.world.state.floor == 10 or self.world.state.floor == 23),
          gainAt = a.p,
          lootKind = a.kind == "inspectClue" and self.world:shownTile(a.p).kind == "bloodWriting" and "writingKey" or (a.kind == "searchCorpse" or a.kind == "inspectClue" or a.kind == "openChest" or a.kind == "takeGear" or a.kind == "buy") and a.kind or nil,
          readSpell = a.kind == "readBook" and a.id or nil,
          read = item.read,
          gear = item.gear,
          altar = altarHp and a.p or nil,
          altarHp = altarHp
        })
      end
      
      if chest then
        Field.open(self, a, chestKind, requestedAt)
      end
      reveal()
    end)
    return
  end
  if id == "retry" then
    if self.startId and self.network.mark then
      if self.record and self.record.status == "ready" then
        self.menu = "restart"
      end
      self:start()
    else
      self:load()
    end
    return
  end
  if id == "openDoor" and self.door then
    self:openDoor(self.door)
    return
  end
  if (id == "leaveDoor" or id == "dismissDoor") and self.door then
    self:stopInput()
    self.door, self.doorSource = nil, nil
    if id == "leaveDoor" then
      self.sound:play("confirm")
    end
    self:render()
    return
  end
  if id == "dismiss" then
    self.status = nil
    self:render()
    return
  end
  if id == "start" then
    self:start()
    return
  end
  if self.confirm then
    if id == "confirmTurn" then
      self:stopInput()
      self:turn(self.confirm, true)
    elseif id == "turnItems" then
      self:stopInput()
      self.confirm = nil
      self.sound:play("confirm")
      Inventory.open(self, "supplies", false)
    elseif id == "cancelTurn" or id == "turnClose" or id == "turnBackdrop" then
      self:stopInput()
      self.confirm = nil
      if id == "cancelTurn" then
        self.sound:play("confirm")
      end
      self:render()
    end
    return
  end
  if (id == "retreat" or id == "dismissEncounter") and self.encounter then
    self:stopInput()
    self.encounter, self.encounterSource = nil, nil
    self.hintText = self.screen:text("leftEncounter")
    self.hintUntil = self.elapsedMs + self.data.config.interface.interaction.noticeMs
    if id == "retreat" then
      self.sound:play("confirm")
    end
    self:render()
    return
  end
  if id == "fight" and self.encounter then
    local p, w, source = self.encounter, self.world, self.encounterSource
    local enemy = w:tile(p)
    if not source or source.floor ~= w.state.floor or source.enemy ~= enemy or w.state.dead or w.state.activeBattle and w.state.activeBattle ~= Data.null or not w:contactCell(p) and (w.state.pos ~= p or enemy.type ~= "mimic") then
      self.encounter, self.encounterSource = nil, nil
      self:render()
      return
    end
    if enemy.orbLessonGuard and (not w.state.firstOrbLesson or w.state.firstOrbLesson.stage ~= "taught") then
      self.encounter, self.encounterSource = nil, nil
      self.hintText = self.screen:text("openingLessonOrb")
      self.hintUntil = self.elapsedMs + self.data.config.interface.interaction.noticeMs
      self.sound:play("confirm")
      self:render()
      return
    end
    self:checkpoint({
      kind = "battleStart",
      p = p,
      contact = w:faceContact(p, source.contact)
    }, function()
      self.sound:play("confirm")
      self:load({})
    end)
    return
  end
  local mode = id:match("^turn%.(%a+)$")
  if mode and self.battle and not self.confirm then
    self:turn(mode, false)
    return
  end
  if id == "next" and (self.opening or self.clueReading) or id == "clueClose" and self.clueReading then
    if self.letterFlight or self.bearSearch or self.storyBeat and self.storyBeat.id == "trainFlash" then
      return
    end
    if self.world.state.stationEnding and self.dialogId == "lastStation" and not self.finaleReplaying then
      return
    end
    if self.lievCue and require("UIBSTower/Liev").holds(self) then
      return
    end
    if self.clueReading and not self.nextAction then
      local drop = self.bearPickup
      if not drop then
        self.sound:play("confirm")
      end
      self.clueReading, self.bearPickup = nil, nil
      self:render()
      if drop and self.world.state.pos == drop.p and self.world:shownTile(drop.p) == drop.tile then
        self:inspect(drop.p)
      end
      return
    end
    if self.fifthCut then
      return
    end
    if self.storyCopy and self.storyCopy.age < (#self.storyCopy.ends - 1) * 20 then
      self.storyCopy.age = (#self.storyCopy.ends - 1) * 20
      self:refreshStoryPage()
      return
    end
    if self.storyCopy and Story.advancePage(self) then
      self:refreshStoryPage()
      return
    end
    if self.dialogId == "mirandaVictory" and self.nextAction == "bossNext" and self.storyPage + 1 == #self.data.config.dialogues.mirandaVictory then
      local story = self.world.state.pendingBossStory
      if story and story.receipt then
        if self.farewellPickup then
          self.sound:pickup({
            kind = self.farewellPickup
          }, 1, self.data.config.interface.interaction.pickupVolume)
          self.farewellPickup = nil
        end
        victoryReceipt(self, story.receipt, 1)
        self:syncMusic()
        return
      end
    end
    if self.nextAction == "dismissFarewell" then
      local following = self.data.config.dialogues[self.dialogId][self.storyPage + 2]
      self.storyCopy, self.storyOffset = nil, 0
      if following then
        self.storyPage, self.opening = self.storyPage + 1, following
        self.storyCopy = Story.typeLine(self.screen, self.dialogId, following)
      else
        self.opening, self.dialogId, self.nextAction, self.storyPage = nil, nil, nil, nil
        self.storySpeaker, self.storyPortrait = nil, nil
      end
      self:render()
      return
    end
    if self.dollReading then
      self:nextDollPage()
      return
    end
    if self.dialogId == "ninthTrain" and self.storyPage + 1 == #self.data.config.dialogues.ninthTrain then
      self:finishNinthMemory()
      return
    end
    if self.dialogId == "mabelFive" and self.returnVisit then
      local following = self.data.config.dialogues.mabelFive[self.storyPage + 2]
      if following and following.cue == "strike" then
        self.fifthCut = Story.strike(self)
        self:render()
        return
      end
    end
    if self.stagePlay then
      local action = self.stagePlay:advance()
      if action == "leave" then
        local cfg = self.stagePlay.cfg
        if self.stagePlay.position ~= "absent" then
          self.sound:play(cfg.exitSound, cfg.exitGain)
        end
        self:render()
      end
      if action ~= "next" then
        return
      end
    end
    local resume = Story.afterDialogue(self)
    local greeting = self.world.state.npcGreeting
    if type(greeting) == "table" and greeting.returnMenu then
      resume = {
        p = self.world.state.pos,
        floor = self.world.state.floor,
        visit = greeting.p
      }
    end
    if self.dialogId == "mabelFive" and self.returnVisit and self.storyPage + 1 == #self.data.config.dialogues.mabelFive then
      resume = {
        p = self.world.state.pos,
        floor = self.world.state.floor,
        visit = self.returnVisit
      }
    end
    if self.clueReading and self.nextAction == "storyNext" then
      self.sound:play("confirm")
    end
    local continuation = self.storyCopy and self.storyCopy.nextOffset
    local action = continuation and {
      kind = "wineOffset",
      language = self.data.languageId,
      offset = continuation
    } or {
      kind = self.nextAction
    }
    self:checkpoint(action, function()
      self:load(resume)
    end)
    return
  end
  self:boardTarget(id)
end

function Session:openDoor(p)
  local w, source = self.world, self.doorSource
  local s = w.state
  local distance = math.abs(s.pos % 8 - p % 8) + math.abs(math.floor(s.pos / 8) - math.floor(p / 8))
  if not (source and source.key) or distance ~= 1 or s.floor ~= source.floor or w:tile(p) ~= source.tile or w:doorKey(p) ~= source.key then
    self:stopInput()
    self.door, self.doorSource, self.choices, self.choiceDetail = nil, nil, nil, nil
    self:render()
    return
  end
  self:checkpoint({
    kind = "openDoor",
    p = p,
    key = source.key
  }, function()
    if not source.tile.prisonGate then
      local gains = (self.data.config.portSettings or {}).soundGains or self.data.catalog.portDefaults.soundGains
      self.sound:play("fxUnlock", gains.runtime_step_fxUnlock)
    end
    self.sound:play("confirm")
    self:load({
      floor = s.floor,
      p = s.pos,
      openedDoor = p
    })
  end)
end

function Session:boardTarget(id, dollAction)
  if self.maidenBreak then
    return
  end
  local inspectOnly = tonumber(id:match("^look(%d+)$"))
  if id == "clearTarget" or inspectOnly then
    self.keyWalk = nil
    self.route, self.destination, self.inspected = nil, nil, inspectOnly
    self:render()
    return
  end
  if self.opening or self.status then
    return
  end
  local p = tonumber(id:match("^cell(%d+)$"))
  if p then
    self.keyWalk = nil
    self.inspected = self.world:anchor(p)
    local t = self.world:shownTile(p)
    local visit = (t.kind == "spring" or t.kind == "altar" or t.kind == "book" and self.world:canTransit(self.world:tile(p), p)) and p ~= self.world.state.pos
    local arriving = self.movement and self.movement.result.p
    local route = t.fifthVisit and self.world:routeTo(p, arriving)
    if not arriving and not visit and (not route or not (2 < #route)) and self:inspect(p) then
      return
    end
    route = route or self.world:routeTo(p, arriving)
    if not route and t.kind == "wall" and not t.inspectOnly and not arriving then
      showWallHint(self, t, p)
    end
    if not route and t.kind == "up" and (self.world:courtLocked() or self.world:leverGuarded()) then
      leverNotice(self)
    end
    if route then
      table.remove(route, 1)
      route.dollAction = dollAction
    end
    self.route = route
    self.destination = route and (0 < #route or arriving == p and landingKind(self, p)) and p or nil
    if self.destination and self.screen.reuseWalkTarget and self.screen:reuseWalkTarget(self, p) then
      return
    end
    self:render()
  end
end

local function encounterControls(self)
  if self.menu or self.status or self.opening then
    return
  end
  if self.confirm then
    return "cancelTurn", "turnItems", true, "turnClose", nil, "confirmTurn"
  end
  local box = activeInteraction(self, true)
  if box and box.first then
    return "choice" .. box.first, nil, false, nil, box
  end
  if self.encounter then
    return "fight", "retreat"
  end
  if self.door then
    return "openDoor", "leaveDoor"
  end
  if Story.challengeChoice(self.choices) then
    local second = self.choices[2]
    return "choice1", second and "choice2", self.choices[1].prisonWarning or second and second.challenge ~= nil
  end
end

function Session:encounterKeys(input, k)
  local first, second, warning, close, box, third = encounterControls(self)
  if not first then
    return false
  end
  if self.busy then
    return true
  end
  local selected = self.encounterFocus
  if box then
    local function enabled(i)
      return i and i >= box.first and i <= box.last and not self.choices[i].disabled
    end
    
    if not enabled(selected) then
      for i = box.first, box.last do
        if enabled(i) then
          selected = i
          break
        end
      end
    end
    local step
    if input.GetKeyDown(k.Tab) then
      step = (input.GetKey(k.LeftShift) or input.GetKey(k.RightShift)) and -1 or 1
    elseif input.GetKeyDown(k.UpArrow) then
      step = -1
    elseif input.GetKeyDown(k.DownArrow) then
      step = 1
    end
    if step then
      local len = box.last - box.first + 1
      for offset = 1, len do
        local i = box.first + (selected - box.first + step * offset) % len
        if enabled(i) then
          self.encounterFocus, self.encounterHighlight = i, i
          self:render()
          break
        end
      end
    elseif input.GetKeyDown(k.Return) or input.GetKeyDown(k.KeypadEnter) or input.GetKeyDown(k.Space) then
      if enabled(selected) then
        self:activate("choice" .. selected)
      end
    else
      for i = 1, math.min(9, box.last - box.first + 1) do
        local a, b = k["Alpha" .. i], k["Keypad" .. i]
        if (a and input.GetKeyDown(a) or b and input.GetKeyDown(b)) and enabled(box.first + i - 1) then
          self:activate("choice" .. box.first + i - 1)
          break
        end
      end
    end
    return true
  end
  local delta
  if input.GetKeyDown(k.Tab) then
    delta = (input.GetKey(k.LeftShift) or input.GetKey(k.RightShift)) and -1 or 1
  elseif not warning and input.GetKeyDown(k.UpArrow) then
    delta = -1
  elseif not warning and input.GetKeyDown(k.DownArrow) then
    delta = 1
  end
  if delta then
    selected = warning and (selected + delta) % (third and 4 or second and 3 or 2) or 1 + (selected - 1 + delta) % 2
    self.encounterFocus, self.encounterHighlight = selected, selected
    self:render()
  elseif not warning and (input.GetKeyDown(k.Alpha1) or input.GetKeyDown(k.Keypad1)) then
    self:activate(first)
  elseif not warning and (input.GetKeyDown(k.Alpha2) or input.GetKeyDown(k.Keypad2)) then
    self:activate(second)
  elseif input.GetKeyDown(k.Return) or input.GetKeyDown(k.KeypadEnter) or input.GetKeyDown(k.Space) then
    if selected == 0 then
    end
    self:activate(close or "challengeClose" or selected == 1 and first or selected == 3 and third or second)
  end
  return true
end

local function hoverButton(self, x, y, silent)
  local id = x and not self.playback and not self.busy and self.screen:hit(x, y)
  if id and (id:match("^cell%d+$") or id:match("^look%d+$") or id:match("^orb%d+$") or id:match("[Ss]croll$") or id:match("Backdrop$") or self:target(x, y) ~= id) then
    id = nil
  end
  local choice = id and self.choices and self.choices[tonumber(id:match("^choice(%d+)$"))]
  if choice and choice.disabled then
    id = nil
  end
  if not silent and id and id ~= self.hoveredButton then
    local gains = (self.data.config.portSettings or {}).soundGains or self.data.catalog.portDefaults.soundGains
    self.sound:play("cursor", gains.runtime_event_cursor)
  end
  if silent and id ~= self.hoveredButton then
    id = nil
  end
  self.hoveredButton = id
end

local function pointEncounter(self, id, mouse)
  local first, second, warning, close, box, third = encounterControls(self)
  if not first then
    return
  end
  local index
  if box then
    index = id and tonumber(id:match("^choice(%d+)$"))
  elseif id == first then
    index = 1
  elseif second and id == second then
    index = 2
  elseif third and id == third then
    index = 3
  elseif warning and id == (close or "challengeClose") then
    index = 0
  end
  if mouse and index and not warning then
    self.encounterFocus = index
  end
  if index ~= self.encounterHighlight then
    self.encounterHighlight = index
    self:render()
  end
  return index ~= nil
end

local function orbHint(self, reason)
  if not reason then
    return
  end
  self.hintText = self.screen:text(reason)
  self.hintUntil = self.elapsedMs + self.data.config.interface.interaction.noticeMs
end

local function lightOrb(self, slot)
  if self.orbLit ~= slot then
    self.orbLit = slot
    self:render()
  end
end

local function orbKeys(self, input, k)
  local bag = self.orbs
  if not self.battle or self.busy or self.confirm or self.choices or bag.gesture or bag.focus == nil then
    return
  end
  local delta = (not input.GetKeyDown(k.LeftArrow) or not -1) and input.GetKeyDown(k.RightArrow) and 1
  if delta then
    local moved = bag:shiftFocus(delta)
    if moved or self.orbLit ~= bag.focus then
      self.orbLit = bag.focus
      self:render()
    end
  elseif input.GetKeyDown(k.Space) or input.GetKeyDown(k.Return) or input.GetKeyDown(k.KeypadEnter) then
    self.orbLit = bag.focus
    orbHint(self, bag:tap(self.world.state, bag.focus))
    self:render()
  else
    return
  end
  return true
end

function Session:pointer(key, phase, x, y, screenPosition)
  if self.openingChest then
    return
  end
  if phase == "begin" then
    hoverButton(self, x, y)
  elseif key == "mouse" and self.clueReading then
    if phase == "cancel" then
      self.hoveredButton = nil
    else
      hoverButton(self, x, y)
    end
  end
  local id = self:target(x, y)
  if phase == "begin" and not self.orbs.gesture and (not id or not id:match("^orb%d+$")) then
    lightOrb(self, nil)
  end
  local menu = self.screen.menuViewport
  local track = self.pointers[key]
  if track and track.outside then
    local box = outsidePanel(self)
    local dx = (screenPosition and screenPosition.x or x) - track.x
    local dy = (screenPosition and screenPosition.y or y) - track.y
    if not (id == "outsideInteraction" and not (64 < dx * dx + dy * dy) and box) or box.panel ~= track.outside.panel or box.page ~= track.outside.page or box.action ~= track.outside.action or box.choices ~= track.outside.choices or self.panelRevision ~= track.revision or self.menu ~= track.menu or self.choices ~= track.choices or self.confirm ~= track.confirm or self.clueReading ~= track.clue then
      track.cancelled = true
    end
    if phase ~= "move" then
      self.pointers[key] = nil
      if phase == "end" and not track.cancelled then
        self:stopInput()
        dismissInteraction(self, box)
      end
    end
    return
  elseif phase == "begin" and id == "outsideInteraction" then
    self.pointers[key] = {
      outside = outsidePanel(self),
      revision = self.panelRevision,
      menu = self.menu,
      choices = self.choices,
      confirm = self.confirm,
      clue = self.clueReading,
      x = screenPosition and screenPosition.x or x,
      y = screenPosition and screenPosition.y or y
    }
    return
  end
  if encounterControls(self) then
    if key == "mouse" then
      if track or phase == "begin" or phase == "move" then
        pointEncounter(self, id, true)
      end
    elseif phase == "begin" and not self.encounterPress then
      if pointEncounter(self, id, false) then
        self.encounterPress = key
      end
    elseif self.encounterPress == key then
      if phase == "move" then
        pointEncounter(self, track and track.id == id and id, false)
      else
        self.encounterPress = nil
        pointEncounter(self, nil, false)
      end
    end
  end
  if track and track.menuY then
    if phase == "move" then
      track.outsideButton = track.id ~= id
      if math.abs(y - track.startY) > 8 then
        track.moved = true
      end
      if track.moved then
        Widgets.scrollSettings(self, track.menuY - y)
      end
      track.menuY = y
    else
      self.pointers[key] = nil
      if phase == "end" and not track.moved and id and id == track.id and id ~= "menuScroll" then
        self:activate(id)
      end
    end
    return
  end
  if phase == "begin" and isSettingsPage(self.menu) and 0 < (self.menuRange or 0) and menu and x >= menu.x and x < menu.x + menu.w and y >= menu.y and y < menu.y + menu.h then
    self.pointers[key] = {
      id = id,
      menuY = y,
      startY = y
    }
    return
  end
  if phase == "begin" and id and (id:match("^cell%d+$") or id:match("^look%d+$") or id == "clearTarget") then
    if self.movement then
      self:boardTarget(id)
    else
      self:activate(id)
    end
    return
  end
  if track and track.hudY then
    if phase == "move" then
      Journal.scroll(self.screen, track.id, track.hudY - y)
      track.hudY = y
    else
      self.pointers[key] = nil
    end
    return
  elseif phase == "begin" and Journal.scrollable(self.screen, id) then
    self.pointers[key] = {id = id, hudY = y}
    return
  end
  if phase == "begin" and id == "storyScroll" then
    self.pointers[key] = {storyY = y, startY = y}
    return
  end
  local scroll = self.pointers[key]
  if scroll and scroll.storyY then
    if phase == "move" then
      if math.abs(y - scroll.startY) > 8 then
        scroll.moved = true
      end
      if scroll.moved then
        self.screen:scrollStory(self, scroll.storyY - y)
      end
      scroll.storyY = y
    else
      self.pointers[key] = nil
      if phase == "end" and id == "storyScroll" and not scroll.moved and self.opening then
        self:activate("next")
      end
    end
    return
  end
  local service = self.choices and self.choices.serviceTab and id and (id == "service.scroll" or (tonumber(id:match("^choice(%d+)$")) or math.huge) <= #self.choices - 2)
  if phase == "begin" and (service or self.menu == "inventory" and (id == "inv.scroll" or id and (id:match("^inv%.use%.") or id:match("^inv%.drop%.")))) then
    self.pointers[key] = {
      bagRow = id,
      bagY = y,
      startY = y,
      service = service
    }
    return
  end
  if scroll and scroll.bagRow then
    if phase == "move" then
      if math.abs(y - scroll.startY) > 8 then
        scroll.moved = true
      end
      if scroll.moved then
        if scroll.service then
          Shelf.scroll(self, scroll.bagY - y)
        else
          Inventory.scroll(self, scroll.bagY - y)
        end
        scroll.bagY = y
      end
    else
      self.pointers[key] = nil
      if phase == "end" and not scroll.moved and id == scroll.bagRow and id ~= "service.scroll" then
        self:activate(id)
      end
    end
    return
  end
  if phase == "begin" and Spellbook.filterStrip(self, id) then
    self.pointers[key] = {
      tab = id,
      tabX = x,
      startX = x
    }
    return
  end
  if scroll and scroll.tab then
    if phase == "move" then
      if 8 < math.abs(x - scroll.startX) then
        scroll.moved = true
      end
      if scroll.moved then
        Spellbook.scrollFilters(self, scroll.tabX - x)
        scroll.tabX = x
      end
    else
      self.pointers[key] = nil
      if phase == "end" and not scroll.moved and id == scroll.tab and id ~= "book.tabs" then
        self:activate(id)
      end
    end
    return
  end
  local tabs = self.menu == "records" and id and (id == "rec.tabs" or id:match("^rec%.tab%d+$"))
  local bookGrid = self.menu == "spellbook" and id and (id == "book.grid" or id:match("^book%.row%.%d+$"))
  if phase == "begin" and (tabs or bookGrid or self.menu == "records" and self.records and not self.records.detail and (id == "rec.grid" or id and id:match("^rec%.row%d+$") and self.records.gridMax)) then
    self.pointers[key] = {
      id = id,
      gridRow = id,
      gridY = y,
      startY = y,
      bookGrid = bookGrid,
      tabs = tabs
    }
    return
  end
  if scroll and scroll.gridRow then
    if phase == "move" then
      if math.abs(y - scroll.startY) > 8 then
        scroll.moved = true
      end
      scroll.outsideButton = id ~= scroll.gridRow
      if scroll.moved then
        Records.scroll(self, scroll.gridY - y, scroll.bookGrid, scroll.tabs)
        scroll.gridY = y
      end
    else
      self.pointers[key] = nil
      if phase == "end" and not scroll.moved and id == scroll.gridRow and id ~= "rec.tabs" and id ~= "rec.grid" and id ~= "book.grid" then
        self:activate(id)
      end
    end
    return
  end
  if id == "rec.scroll" and phase == "begin" then
    self.pointers[key] = {scrollY = y}
    return
  end
  local drag = self.pointers[key]
  if drag and drag.scrollY then
    if phase == "move" then
      Records.scroll(self, drag.scrollY - y)
      drag.scrollY = y
    else
      self.pointers[key] = nil
    end
    return
  end
  if self.playback and id ~= "exit" and not retryPlaybackRead(self, id) then
    return
  end
  local mode = self.battle and "battle" or "explore"
  
  local function hit(px, py)
    local target = self:target(px, py)
    return target and tonumber(target:match("^orb(%d+)$"))
  end
  
  if phase == "begin" then
    if not id then
      return
    end
    if self.orbs.gesture and id:match("^turn%.") then
      return
    end
    local slot = hit(x, y)
    if slot and (self.busy or self.confirm or self.encounter or not self.orbs:begin(key, self.world.state, mode, self.battle, slot, x, y, screenPosition)) then
      return
    end
    self.pointers[key] = {id = id, slot = slot}
    if slot ~= nil then
      lightOrb(self, slot)
    end
    return
  end
  local owned = self.pointers[key]
  if not owned then
    return
  end
  if phase == "move" then
    owned.outsideButton = owned.id ~= id
    if owned.slot then
      local previous = self.orbs.chosen
      local gesture = self.orbs.gesture
      local over = gesture and gesture.over
      self.orbs:move(key, mode, x, y, hit, screenPosition)
      local chosen = self.orbs.chosen
      local lit = hit(x, y) == owned.slot and owned.slot or nil
      local changed = #previous ~= #chosen or gesture and over ~= gesture.over or self.orbLit ~= lit
      self.orbLit = lit
      if not changed then
        for i, slot in ipairs(chosen) do
          if previous[i] ~= slot then
            changed = true
            break
          end
        end
      end
      if changed then
        self:render()
      else
        self.screen:orbTrace(self.orbs.gesture)
      end
    end
    return
  end
  self.pointers[key] = nil
  if owned.slot then
    local canceled = phase == "cancel" or self.busy or self.status ~= nil or self.opening ~= nil
    local reason, target = self.orbs:finish(key, mode, self.battle, x, y, hit, canceled, screenPosition)
    self.orbLit = not canceled and key == "mouse" and hit(x, y) or nil
    orbHint(self, reason)
    if target ~= nil then
      self:checkpoint({
        kind = "swapOrbs",
        from = owned.slot,
        to = target
      }, function()
        self.orbs:swap(self.world.state, owned.slot, target)
        self:render()
      end)
    end
    self:render()
  elseif phase ~= "cancel" and id == owned.id then
    self:activate(id)
  end
end

local function advanceWalk(self, input)
  if not (self.alive and self.world) or self.playback or self.kaiserFarewell then
    return
  end
  if self.opening or self.status or self.menu then
    return
  end
  if input then
    local k = U.KeyCode
    if self:encounterKeys(input, k) then
      return
    end
    if orbKeys(self, input, k) then
      return
    end
    readWalkKeys(self, input)
  end
  self:walk(U.Time.unscaledDeltaTime)
end

function Session:update()
  if not self.alive or self.leaving then
    return
  end
  if self.exitReady then
    self:finishExit()
    return
  end
  if self.network.update then
    self.network:update(self)
  end
  local run = self.world and self.world.state
  local active = self:syncForeground()
  if active then
    self.screen:tickPopup(U.Time.unscaledDeltaTime)
  end
  local pending = self.pendingDecode
  if pending then
    if not active then
      self.sound:update()
      return
    end
    if pending.received ~= U.Time.frameCount then
      local deadline = U.Time.realtimeSinceStartup + (self.desktopPacing and 0.002 or 0.004)
      for _ = 1, 12 do
        local ok, value = coroutine.resume(pending.thread)
        if not ok or coroutine.status(pending.thread) == "dead" then
          self.pendingDecode = nil
          pending.done(ok, value)
          break
        end
        if deadline <= U.Time.realtimeSinceStartup then
          break
        end
      end
    end
    if not self.openingChest then
      self.screen:animate(U.Time.unscaledDeltaTime)
      self.sound:update()
      return
    end
  end
  local arrival = self.pendingArrival
  if arrival then
    if not active then
      self.sound:update()
      return
    end
    if arrival.received and arrival.received == U.Time.frameCount then
      self.screen:animate(U.Time.unscaledDeltaTime)
      self.sound:update()
      return
    end
    if arrival.job and arrival.job.thread then
      require("UIBSTower/Sanctum").step(arrival.job, arrival.job.entry and 0.005 or self.desktopPacing and 0.002 or 0.008)
      self.screen:animate(U.Time.unscaledDeltaTime)
      self.sound:update()
      return
    end
    local films = self.pendingFilms
    if arrival.number == self.requestNumber and films and films.async and #films.queue > 0 then
      BattlePlayback.warmPending(self)
      self.screen:animate(U.Time.unscaledDeltaTime)
      self.sound:update()
      return
    end
    self.screen:animate(U.Time.unscaledDeltaTime)
    self.sound:update()
    self.pendingArrival = nil
    if arrival.number == self.requestNumber then
      self.busy = false
      arrival.apply(arrival.record)
    end
    return
  end
  if self.keyWalk and (self.menu or self.opening or self.choices or self.door or self.battle or self.status) then
    self.keyWalk = nil
  end
  local resized = self.screen:resize()
  if resized and (next(self.pointers) or self.orbs.gesture) then
    self:stopInput()
    self.hadTouches = true
  end
  if resized or self.screen.layoutDirty or self.refreshAfterInput then
    self.refreshAfterInput = nil
    self:render()
  end
  if self.collecting then
    return
  end
  local running = run and not run.dead and (not run.ending or run.ending == Data.null) and active and not self.menu and not self.status
  if active and self.exitWanted and not self.busy then
    self.exitWanted = nil
    self:activate("exit")
    return
  end
  local inStory = self.opening or self.stagePlay or self.fifthCut or self.trainIntro or self.gateArrival or self.finaleReplaying or self.storyBeat and self.storyBeat.id ~= "writingRelease"
  if running and not inStory then
    self.clockMs = (self.clockMs or 0) + U.Time.unscaledDeltaTime * 1000
  end
  local unsaved = (self.clockMs or 0) - (self.clockSaved or 0)
  local pauseSave = self.clockWasRunning and not running and 1000 <= unsaved
  if not self.network.mark and run and not self.openingChest and not self.status and not self.busy and not self.movement and not self.playback and not self.battle and not self.choices and not next(self.pointers) and (pauseSave or active and not self.clueReading and 30000 <= unsaved) and (not active or U.Input.touchCount == 0 and not U.Input.GetMouseButton(0) and not U.Input.anyKeyDown) then
    self:checkpointActions({
      {
        kind = "journeyTime",
        totalMs = math.floor(self.clockMs)
      }
    }, function()
    end, true)
  end
  self.clockWasRunning = running
  if not active then
    self.sound:update()
    return
  end
  if self.pendingFilms and self.busy and not resized then
    BattlePlayback.warmPending(self)
  elseif self.menu == "languages" and not resized then
    local warm = self.languageWarm or self.data:prepareLanguages(languages)
    self.languageWarm = warm
    if warm.job and not next(self.pointers) and not U.Input.anyKeyDown then
      local untilTime = U.Time.realtimeSinceStartup + 0.001
      for i = 1, 3 do
        local ok = coroutine.resume(warm.job)
        if not ok or coroutine.status(warm.job) == "dead" then
          warm.job = nil
          break
        end
        if untilTime <= U.Time.realtimeSinceStartup then
          break
        end
      end
    end
  elseif not self.screen.combatFrames and not self.playback and not resized then
    BattlePlayback.warm(self.screen)
  elseif self.battle and self.desktopPacing and not self.playback and not self.busy and not resized and not next(self.pointers) then
    BattlePlayback.warmNumbers(self.screen)
    if not self.menu and not self.confirm and not self.status and not self.opening and not U.Input.anyKeyDown then
      BattlePlayback.warmCommands(self)
    end
  end
  if running and not resized and not self.battle and not self.playback and not next(self.pointers) and (not self.movement or self.screen.warmSanctum and self.screen.warmSanctum.thread or self.screen.warmCorridor and self.screen.warmCorridor.thread) then
    self.screen:warmWalls(run.floors[run.floor + 2], run.floor, run.seed)
    if self.desktopPacing and not self.movement and not self.busy and not self.choices and not self.opening then
      self.screen:warmControls()
    end
  end
  local presentationMs = Story.presentationDelta(self, U.Time.unscaledDeltaTime * 1000)
  self.elapsedMs = self.elapsedMs + presentationMs
  if self.music then
    self.music:step(U.Time.unscaledDeltaTime * 1000)
  end
  if Field.step(self, presentationMs) then
    return
  end
  if self.floorToast and (self.screen.clock or 0) - self.floorToast.start >= 1700 then
    self.floorToast = nil
  end
  if self.orbEtch then
    local cfg = self.data.config.interface
    local age = (self.screen.clock or 0) - self.orbEtch.start
    if age >= cfg.orbUnlock.durationMs * 0.51 and not self.orbEtch.sealed then
      self.orbEtch.sealed = true
      local gain = cfg.interaction.pickupVolume
      if gain and 0 < gain then
        self.sound:play("fxOrbCaseSeal", gain / 100)
      end
    end
    if age >= cfg.orbUnlock.durationMs then
      self.orbEtch = nil
    end
  end
  if self.lastJourneySound == "white" or self.lastJourneySound == "station" or self.lastJourneySound and self.data.catalog.rules.mabelAftermath.cues[self.lastJourneySound] then
    Endgame.mixJourney(self, self.lastJourneySound)
  end
  if self.maxHpBloom and self.elapsedMs - self.maxHpBloom.start >= 1500 then
    self.maxHpBloom = nil
    self:render()
  end
  if self.storySignal and self.elapsedMs >= self.storySignal.untilMs then
    require("UIBSTower/Finia").clearSignal(self)
  end
  if self.gateNotice and self.elapsedMs >= self.gateNotice.expires then
    self.gateNotice = nil
    self:render()
  end
  if self.maidenBreak then
    if running then
      Endgame.stepMaiden(self, U.Time.unscaledDeltaTime)
    end
    return
  end
  if self.corpseSequence then
    self.screen:animate(U.Time.unscaledDeltaTime)
    Early.updateGains(self)
    return
  end
  if self.pickupGains then
    Early.updateGains(self)
  end
  if self.hintUntil and self.elapsedMs >= self.hintUntil then
    self.hintUntil, self.hintText, self.wallHint = nil, nil, nil
    self:render()
  end
  for i = #self.scheduled, 1, -1 do
    local cue = self.scheduled[i]
    if cue.at <= self.elapsedMs then
      if cue.pickup then
        if self.world and self.record and self.record.runId == cue.run and self.world.state.floor == cue.floor then
          self.sound:pickup(cue.pickup, 1, self.data.config.interface.interaction.pickupVolume)
        end
      else
        self.sound:play(cue.id, cue.gain)
      end
      table.remove(self.scheduled, i)
    end
  end
  self.sound:update()
  if not self.screen.layout then
    return
  end
  if self.gateArrival then
    local gate = self.gateArrival
    if running and not self.busy then
      local dt = gate.started and U.Time.unscaledDeltaTime or 0
      if not gate.started then
        gate.started = true
        self.sound:play("fxMirandaArrival", 0.62)
      end
      gate.age = gate.age + dt * 1000
      self.screen:animate(dt)
      if gate.age >= 1730 then
        self:checkpoint({kind = "bossNext"}, function()
          self:load({})
        end)
      end
    end
    return
  end
  if self.mirandaStudy then
    local study = self.mirandaStudy
    study.age = study.age + U.Time.unscaledDeltaTime * 1000
    if study.age >= study.span then
      SpellPreview.endStudy(self.screen, study)
      self.mirandaStudy = nil
      if study.shopResume then
        shopReceipt(self, study.shopResume, true)
      elseif study.readSpell then
        Early.learnedBook(self, study.readSpell, study.readAction, false)
        self:render()
      else
        victoryReceipt(self, study.receipt, study.index, true)
      end
    else
      self.screen:animate(U.Time.unscaledDeltaTime)
    end
    return
  end
  MimicReveal.step(self, U.Time.unscaledDeltaTime * 1000)
  if self.dollFlight then
    self.screen.clock = (self.screen.clock or 0) + U.Time.unscaledDeltaTime * 1000
    DollFlight.step(self, U.Time.unscaledDeltaTime * 1000)
    return
  end
  if not self.playback and not self.busy and OwlOpening.pending(self) then
    self:stopInput()
    self:confirmedTurn({kind = "bossNext"}, "owlOpening")
    return
  end
  if not self.menu then
    if self.wineRise and self.elapsedMs - self.wineRise.start >= 1750 then
      self.wineRise = nil
      self:render()
    end
    if self.bearSearch and not self.status then
      local v = self.bearSearch
      v.age = v.age + U.Time.unscaledDeltaTime * 1000
      if v.age >= v.span then
        self.bearSearch = nil
        self:render()
      end
    end
    if self.letterFlight and not self.status then
      require("UIBSTower/LateTrain").stepLetter(self, U.Time.unscaledDeltaTime * 1000)
    end
    if self.kaiserFarewell and not self.busy and not self.status then
      local v = self.kaiserFarewell
      v.age = math.min(v.span, v.age + math.min(100, U.Time.unscaledDeltaTime * 1000))
      if v.age >= v.span then
        KaiserFlow.finish(self)
      end
    end
    if self.finiaShift then
      local shift = self.finiaShift
      shift.age = shift.age + U.Time.unscaledDeltaTime * 1000
      if shift.age >= shift.span then
        self.finiaShift = nil
        self.lineStarted = self.elapsedMs
        self:render()
      end
    elseif self.storyCopy and not self.trainIntro then
      self.storyCopy.age = self.storyCopy.age + presentationMs
    end
    if self.fifthCut and not self.busy and not self.status and Story.stepStrike(self, U.Time.unscaledDeltaTime * 1000) then
      self:checkpoint({kind = "storyNext"}, function()
        self:load({})
      end)
    end
    if self.trainIntro and self.screen.mazeMemory and (self.screen.clock or 0) - self.screen.mazeMemory.start >= self.trainIntro.duration then
      self.trainIntro = nil
      if self.storyCopy then
        self.storyCopy.age = 0
      end
      self:render()
    end
    if self.storyBeat and self.busy and not self.status and not self.trainIntro then
      Endgame.followThrough(self, self.storyBeat, U.Time.unscaledDeltaTime * 1000)
    end
    if self.storyBeat and (not self.busy or self.storyBeat.sequence) and not self.status and not self.trainIntro then
      local before = self.storyBeat.age
      local delta = presentationMs
      if self.storyBeat.firstFrame then
        self.storyBeat.firstFrame = nil
        self.storyBeat.afterLoad = true
        delta = 0
      elseif self.storyBeat.afterLoad then
        self.storyBeat.afterLoad = nil
        delta = math.min(50, delta)
      end
      if self.storyBeat.ally then
        delta = math.min(50, delta)
      end
      self.storyBeat.age = before + (self.storyBeat.ink and math.min(delta, 100) or delta)
      if self.storyBeat.id == "trainReturn" then
        Story.mixTrainReturn(self)
      end
      if self.storyBeat.ink then
        require("UIBSTower/TrainInk").sync(self, self.trainVoices, false)
      end
      local launch = self.storyBeat.launch
      if launch and before < launch.at and self.storyBeat.age >= launch.at then
        self.sound:play(launch.id, launch.gain)
      end
      if self.storyBeat.id == "owlWalk" then
        local step = self.data.config.cinematics.seventh.stepMs
        for i = 0, #self.world:floor().owlDeparture.route - 2, 3 do
          local hit = (i + 0.08) * step + (i % 2 == 0 and 185 or 145)
          if before < hit and hit <= self.storyBeat.age and 100 > self.storyBeat.age - hit then
            self.sound:play("fxBloodMistFall", 0.13, i % 2 == 1 and 1.12 or 1.02)
          end
        end
      end
      Endgame.contacts(self, self.storyBeat, before)
      local sequence = self.storyBeat.sequence
      if sequence then
        if not sequence.sent and not self.busy then
          sequence.sent = true
          self:checkpointActions(sequence.actions, function()
            sequence.saved = true
          end)
        elseif sequence.saved and not self.busy and self.storyBeat.age >= self.storyBeat.span then
          sequence.saved = false
          self:load({})
        end
      elseif self.storyBeat.id == "liviaArrival" and self.storyBeat.age >= self.storyBeat.span then
        self.storyBeat = nil
        Story.lesson(self)
        self.lineStarted = self.elapsedMs
        self.storyCopy = Story.typeLine(self.screen, self.dialogId, self.opening)
        self:render()
      elseif self.storyBeat.age >= self.storyBeat.span and not Endgame.confirmConcession(self) then
        do
          local writing = self.storyBeat.id == "writingRelease" and self.storyBeat.action
          local pages = self.storyBeat.ninthPages
          self:checkpointActions(pages or {
            writing or {kind = "storyNext"}
          }, function()
            if writing then
              self.sound:pickup({kind = "currency"}, 1, self.data.config.interface.interaction.pickupVolume)
            end
            self:load(writing and {
              floor = self.world.state.floor,
              p = self.world.state.pos,
              gainAt = writing.p,
              lootKind = "writingKey"
            } or {})
          end)
        end
      end
    end
    local turn = self.playback
    if turn and not turn.awaitingRecord and turn:update(U.Time.unscaledDeltaTime * 1000) then
      local resume = {
        floor = self.world.state.floor,
        lievHeal = turn.score.lievHeal
      }
      if turn.score.hideAt then
        turn.awaitingRecord = resume
      else
        turn:restOrder()
        turn:release()
        self.playback = nil
      end
      self:load(resume)
    end
    if self.stagePlay and not self.busy and self.stagePlay:update(U.Time.unscaledDeltaTime * 1000, function(id, gain)
      self.sound:play(id, gain)
    end) then
      self:checkpoint({
        kind = "openingNext"
      }, function()
        self:load({})
      end)
    end
    self.screen:animate(presentationMs / 1000)
    if self.playback and self.playback.headerChanged then
      self.playback.headerChanged = nil
      self:render()
    end
  elseif self.menu == "inventory" and self.inventory or self.menu == "spellbook" then
    self.screen:animate(presentationMs / 1000)
  end
  Shelf.tick(self)
  local receipt = self.healReceipt
  if receipt then
    if self.elapsedMs >= receipt.untilMs then
      self.healReceipt = nil
      if self.world and self.world.state == receipt.state and not self.status then
        self:stopInput()
        victoryReceipt(self, receipt.loot, 1)
        self:render()
      end
    end
    return
  end
  if backgroundCapture then
    return advanceWalk(self)
  end
  local input = U.Input
  if not self.menu and not self.opening and not self.choices and not self.confirm and not self.playback and not self.status and self.screen.layout and input.mousePosition and input.mouseScrollDelta and input.mouseScrollDelta.y ~= 0 then
    local x, y = self.screen:point(input.mousePosition)
    local id = x and self:target(x, y)
    if Journal.scrollable(self.screen, id) then
      Journal.scroll(self.screen, id, -input.mouseScrollDelta.y * 60)
    elseif id == "storyScroll" and (self.battle or self.clueReading) then
      self.screen:scrollStory(self, -input.mouseScrollDelta.y * 60)
    end
  end
  if self.choices and self.choices.serviceTab and not self.menu and input.mouseScrollDelta and input.mouseScrollDelta.y ~= 0 then
    Shelf.scroll(self, -input.mouseScrollDelta.y * 64)
  end
  local search = self.menu == "records" and self.screen.nodes.RecordsSearch
  local keyboardReady = not self.busy and not next(self.pointers) and input.touchCount == 0 and not input.GetMouseButton(0) and (not search or not search.used or not search.field or not search.field.isFocused)
  local readingKey = self.clueReading and not self.menu and not self.status and (input.GetKeyDown(U.KeyCode.Return) or input.GetKeyDown(U.KeyCode.KeypadEnter) or input.GetKeyDown(U.KeyCode.Escape))
  if keyboardReady and not self.menu and not self.status and not self.choices and (self.opening or self.clueReading) and not self:endingMenu() and (readingKey or input.GetKeyDown(U.KeyCode.Space)) then
    for _, hit in ipairs(self.screen.hits) do
      if hit.id == "next" and self:target(hit.x + hit.w / 2, hit.y + hit.h / 2) == "next" then
        self:activate("next")
        return
      end
    end
  end
  if readingKey then
    return
  end
  if self.panelFocus and keyboardReady then
    local k = U.KeyCode
    local endingArrow = self.focusPanel == "ending" and (input.GetKeyDown(k.LeftArrow) or input.GetKeyDown(k.RightArrow))
    if input.GetKeyDown(k.Tab) or endingArrow then
      local order, current = {}
      for _, hit in ipairs(self.screen.hits) do
        local id = hit.id
        if self.screen.focusTargets and self.screen.focusTargets[id] and self:target(hit.x + hit.w / 2, hit.y + hit.h / 2) == id then
          order[#order + 1] = id
          if id == self.panelFocus then
            current = #order
          end
        end
      end
      if 0 < #order then
        local backwards = not endingArrow and (input.GetKey(k.LeftShift) or input.GetKey(k.RightShift))
        local dir = backwards and -1 or 1
        self.panelFocus, self.focusPointer = order[((current or backwards and 1 or 0) - 1 + dir) % #order + 1], nil
      end
    elseif input.GetKeyDown(k.Return) or input.GetKeyDown(k.KeypadEnter) or input.GetKeyDown(k.Space) then
      for _, hit in ipairs(self.screen.hits) do
        if hit.id == self.panelFocus and self:target(hit.x + hit.w / 2, hit.y + hit.h / 2) == hit.id then
          self:activate(hit.id)
          return
        end
      end
    end
  end
  if input.GetKeyDown(U.KeyCode.Escape) then
    if self.status == "newGame" then
      if keyboardReady and not self.startId then
        self:activate("exit")
      end
      return
    elseif self.status == "unsupported" then
      self:activate("dismiss")
      return
    elseif self.confirm then
      self:activate("turnClose")
      self.hadTouches = 0 < input.touchCount
      return
    elseif self.choices and self.choices.road and not self.menu then
      self:stopInput()
      local road = self.choices.road
      self:activate(road.zoom and "book.back" or "choice" .. #self.choices)
      self.hadTouches = 0 < input.touchCount
      return
    elseif self.menu == "inventory" or self.menu == "spellbook" then
      self:stopInput()
      self:activate(self.menu == "inventory" and "inv.close" or "book.back")
      self.hadTouches = 0 < input.touchCount
      return
    elseif self.menu == "records" then
      self:stopInput()
      self:activate("rec.close")
    elseif isSettingsPage(self.menu) then
      self:activate("menuClose")
    elseif not self.menu and self.choices and self.choices.shopReceipt then
      self:activate("choice" .. #self.choices)
    elseif not self.menu and self.choices and self.choices.purchase then
      self:activate(self.choices.purchase.paid and "purchase.done" or "purchase.cancel")
    elseif not self.menu and self.choices and self.choices.serviceTab then
      self:activate("choice" .. #self.choices - 1)
    elseif activeInteraction(self) and self.screen.interactionBounds.first then
      dismissInteraction(self, self.screen.interactionBounds)
    elseif not self.menu and self.encounter then
      self:activate("dismissEncounter")
    elseif not self.menu and self.door then
      self:activate("dismissDoor")
    elseif not self.menu and Story.challengeChoice(self.choices) then
      self:activate("challengeClose")
    elseif not self.menu and not self.battle and not self.confirm then
      self:activate("settings")
    end
  end
  if isSettingsPage(self.menu) then
    if input.mouseScrollDelta and input.mouseScrollDelta.y ~= 0 and 0 < (self.menuRange or 0) then
      Widgets.scrollSettings(self, -input.mouseScrollDelta.y * 60)
    end
    local k = U.KeyCode
    if self.menu == "restart" and self:tierLimit() > 1 then
      local dir = (input.GetKeyDown(k.LeftArrow) or input.GetKeyDown(k.UpArrow)) and -1 or (input.GetKeyDown(k.RightArrow) or input.GetKeyDown(k.DownArrow)) and 1 or 0
      if dir ~= 0 then
        self:activate("difficulty" .. 1 + (self.difficultyIndex - 1 + dir) % self:tierLimit())
      end
    end
  end
  if self.menu == "records" then
    Records.update(self)
  end
  if self.menu == "inventory" and input.mouseScrollDelta and input.mouseScrollDelta.y ~= 0 then
    Inventory.scroll(self, -input.mouseScrollDelta.y * 60)
  end
  local roadPreview = not self.menu and self.choices and self.choices.road and self.choices.road.zoom
  if (self.menu == "records" or self.menu == "spellbook" or roadPreview) and input.mouseScrollDelta then
    local dy = input.mouseScrollDelta.y or 0
    local dx = input.mouseScrollDelta.x or 0
    if dy ~= 0 or dx ~= 0 then
      local id
      if input.mousePosition then
        local x, y = self.screen:point(input.mousePosition)
        id = x and self.screen:hit(x, y)
      end
      if Spellbook.filterStrip(self, id) then
        Spellbook.scrollFilters(self, (dx ~= 0 and dx or -dy) * 60)
      elseif dy ~= 0 then
        local grid = id and (id == "book.grid" or id:match("^book%.row%.%d+$"))
        local tabs = id and (id == "rec.tabs" or id:match("^rec%.tab%d+$"))
        Records.scroll(self, -dy * 60, grid, tabs)
      end
    end
  end
  local phase = U.TouchPhase
  local count = input.touchCount
  if 0 < count then
    self.hoveredButton = nil
    self.focusPointer = "touch"
  end
  if count > 1 and outsidePanel(self) then
    self:stopInput()
    self.hadTouches = true
    return
  end
  if 0 < count and self.pointers.mouse then
    self:pointer("mouse", "cancel", -1, -1)
  end
  local warning = self.confirm
  local held = next(self.pointers) and {} or nil
  for i = 0, count - 1 do
    local t = input.GetTouch(i)
    local action = t.phase == phase.Began and "begin" or t.phase == phase.Ended and "end" or t.phase == phase.Canceled and "cancel" or "move"
    local x, y = self.screen:point(t.position)
    if x then
      if held then
        held[t.fingerId] = true
      end
      self:pointer(t.fingerId, action, x, y, t.position)
      if warning and not self.confirm then
        self.hadTouches = true
        return
      end
    end
    if not self.alive then
      return
    end
  end
  if held then
    for id in pairs(self.pointers) do
      if type(id) == "number" and not held[id] then
        self:pointer(id, "cancel", -1, -1)
      end
    end
  end
  if count == 0 and not self.hadTouches then
    local down, up = input.GetMouseButtonDown(0), input.GetMouseButtonUp(0)
    local action = (not down or up and self.pointers.mouse or not "begin") and (not up or not "end") and input.GetMouseButton(0) and "move"
    local pos = input.mousePosition
    if action then
      self.focusPointer = "mouse"
    elseif input.anyKeyDown then
      self.focusPointer = nil
    end
    if action and pos then
      local x, y = self.screen:point(pos)
      if x then
        self:pointer("mouse", action, x, y, pos)
        if action == "begin" and up and not input.GetMouseButton(0) and self.pointers.mouse then
          self:pointer("mouse", "end", x, y, pos)
        end
      elseif self.pointers.mouse then
        self:pointer("mouse", "cancel", -1, -1)
      end
    elseif self.pointers.mouse then
      self:pointer("mouse", "cancel", -1, -1)
    elseif pos and self.lastMouseX and (pos.x ~= self.lastMouseX or pos.y ~= self.lastMouseY) then
      local x, y = self.screen:point(pos)
      self.focusPointer = "mouse"
      hoverButton(self, x, y)
      if encounterControls(self) then
        pointEncounter(self, x and self:target(x, y), true)
      elseif not self.orbs.gesture then
        local id = x and not self.playback and not self.busy and self.screen:hit(x, y)
        local slot = id and tonumber(id:match("^orb(%d+)$"))
        lightOrb(self, slot and self:target(x, y) == id and slot or nil)
      end
    end
    local blocked = self.busy or not not self.playback
    if self.screen.hoverDirty or blocked ~= self.hoverBlocked then
      self.screen.hoverDirty = nil
      self.hoverBlocked = blocked
      if pos and self.focusPointer == "mouse" and not self.pointers.mouse then
        local x, y = self.screen:point(pos)
        hoverButton(self, x, y, true)
      end
    end
    if pos then
      self.lastMouseX, self.lastMouseY = pos.x, pos.y
    end
  end
  if self.screen.focusUpdates then
    for _, update in ipairs(self.screen.focusUpdates) do
      update()
    end
  end
  self.hadTouches = 0 < count
  advanceWalk(self, input)
end

function Session:close()
  rememberCloudExit(self)
  Field.clearOffering(self)
  self.network:close()
  BattlePlayback.cancelWarm(self)
  self.pendingDecode = nil
  SpellPreview.endStudy(self.screen, self.mirandaStudy)
  self.mirandaStudy = nil
  self:suspendInput()
  MimicReveal.close(self)
  KaiserFlow.close(self)
  self.alive = false
  if self.playback then
    self.playback:release()
    self.playback = nil
  end
  self:stopInput()
  if self.world then
    self.world:cancelStep()
  end
  if self.music then
    self.music:close()
  end
  Endgame.releaseAllyCues(self)
  Endgame.releaseBreakCue(self)
  self.sound:close()
  self.screen:close()
end

return Session
