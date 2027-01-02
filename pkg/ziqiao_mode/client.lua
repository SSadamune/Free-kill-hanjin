-- 汉晋使用引擎的客户端注册接口提供技能交互，不修改本体请求处理类。
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local BaseClient = require "ltk.client.client"
local AbstractRoom = require "ltk.core.room.abstract_room"
local ReqPlayCard = require "ltk.core.request_type.play_card"
local ReqUseCard = require "ltk.core.request_type.use_card"
local ReqResponseCard = require "ltk.core.request_type.response_card"
local ReqActiveSkill = require "ltk.core.request_type.active_skill"
local RemovedTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local ActiveSkillLimits = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.active_skill_limits"
local SkillPrelight = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_prelight"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.request_selection"
local CardSelectionDialog = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.card_selection_dialog"
local TargetRoles = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.target_roles"
local SkillButtons = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_buttons"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local SlashTiming = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
local Distance = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.distance_corrections"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local History = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_history"
local PromptSkip = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prompt_skip"
local SkillSources = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_sources"
local SkillSourceLabels = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_source_labels"
local Han = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han"
local Ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"
local Deck = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_deck"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local FaqRules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faq_core_rules"
local OnlyAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
local MountDistance = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.mount_distance"
local Retinues = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Heg = require "packages.hegemony.util"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local LtkUI = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
local GeneralMetadata = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.general_metadata"

local function checkSelectedTargets(request, targetValidity)
  local selected = request.selected_targets
  if #selected == 0 then return true end
  -- 同一次用牌的所有目标必须能用同一张武将牌支付代价。按原选择顺序复核。
  local prefix = {}
  request.selected_targets = prefix
  local ok, valid = pcall(function()
    for _, id in ipairs(selected) do
      if not targetValidity(request, id) then return false end
      table.insert(prefix, id)
    end
    return true
  end)
  request.selected_targets = selected
  if not ok then error(valid, 0) end
  return valid
end

local function checkCommanderCost(request, targetValidity, check)
  if request.skill_name == Commander.ABILITY_SKILL and Modes.inRoom(Fk:currentRoom()) then
    local card = request:getUsingCard()
    if card then
      return Commander.clientHasLegalCost(request.player, card, function()
        return checkSelectedTargets(request, targetValidity) and check()
      end)
    end
  end
  return check()
end

local ZiqiaoPlayCard = ReqPlayCard:subclass("ZiqiaoPlayCard")
-- 锁定本体按 class.name 识别「使用牌」请求，例如禁止用牌的界面提示。
local ZiqiaoUseCard = ReqUseCard:subclass(ReqUseCard.name)
local ZiqiaoActiveSkill = ReqActiveSkill:subclass("ZiqiaoActiveSkill")
-- The server's AI uses the shared equipment-response handler as well.
local ResponseCard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.response_card"
local ZiqiaoResponseCard = ResponseCard:subclass(ReqResponseCard.name)

-- 取消转化后，selectSkill 会重新展开木牛等牌堆。由 UpdateRequestUI 统一发送
-- 这批变化，避免原生响应处理器提前再发一次，导致同一实体牌留下第二个界面项。
local function cancelCardRequest(self)
  if not self.skill_name then return ReqResponseCard.doCancelButton(self) end
  self:selectSkill(self.skill_name, { selected = false })
end

ZiqiaoUseCard.doCancelButton = cancelCardRequest
ZiqiaoResponseCard.doCancelButton = cancelCardRequest

function ZiqiaoPlayCard:targetValidity(pid)
  return checkCommanderCost(self, ReqPlayCard.targetValidity, function() return ReqPlayCard.targetValidity(self, pid) end)
end

function ZiqiaoUseCard:targetValidity(pid)
  return checkCommanderCost(self, ReqUseCard.targetValidity, function() return ReqUseCard.targetValidity(self, pid) end)
end

--- virtual_viewas 的候选牌名可用性要按当前请求的 extra_data 复核。
--- 上游刷新只调用 canUseOrResponseInCurrent(card)，正常出杀后再由仁德等
--- 视为使用【杀】时 bypass_times 未进入次数判断，候选【杀】因此被置灰。
--- 只在本模式的 virtual_viewas 请求上补 extra_data；服务端 choices 仍是
--- 候选上限，canUse 仍保留客户端已知的禁止使用判断，其他请求沿用原行为。
function ZiqiaoActiveSkill:refreshInteraction()
  if self.skill_name ~= "virtual_viewas" or not Modes.inRoom(self.room) then
    return ReqActiveSkill.refreshInteraction(self)
  end

  local skill = Fk.skills.virtual_viewas
  if not (skill and skill.interaction and skill.refresh_interaction) then return end
  local extra_data = self.extra_data or {}
  local refresh_data = skill:refresh_interaction(
    self.player, self.pendings or {},
    table.map(self.selected_targets, Util.Id2PlayerMapper),
    extra_data)
  if refresh_data == nil then return end

  if refresh_data.expandItems and extra_data.choices then
    for _, item in ipairs(refresh_data.expandItems) do
      local prop = item.prop
      if prop and prop.card and prop.additional_prop then
        prop.additional_prop.selectable = table.contains(extra_data.choices, item.name)
          and not not self.player:canUseOrResponseInCurrent(prop.card, extra_data)
      end
    end
  end

  self.scene:update("Interaction", "1", { refresh_data = refresh_data })
end

local ZiqiaoClient = BaseClient:subclass("ZiqiaoClient")

-- Lobby 固定创建原生 RoomPage，桌游的 page 到开局才加载。进房成功后先压入
-- 汉晋 RoomPage，由它接收紧随其后的原生 EnterRoom，保留邀请、旁观及重连流程。
-- 首次进房的大厅 Client 在扩展加载后重新 include ClientBase，后续使用 ZiqiaoClient。
local enterRoom = Fk.Base.ClientBase.enterRoom
function ZiqiaoClient:enterRoom(data)
  enterRoom(self, data)
  if self.replaying or not Modes.isHanjin(data[3].gameMode) then return end
  local page = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoRoomPage.qml"
  if not FileIO.exists(page) then return end
  local path = FileIO.pwd():gsub("\\", "/") .. "/" .. page
  if path:sub(1, 1) ~= "/" then path = "/" .. path end
  path = path:gsub("[%%#?]", function(c) return string.format("%%%02X", c:byte()) end)
  self.client:notifyUI("PushPage", { component = "file://" .. path })
end
Fk.Base.ClientBase.enterRoom = ZiqiaoClient.enterRoom

local hiddenGeneralMarks = { __heg_general = true, __heg_deputy = true }

local function canViewOwnHidden(client, playerId)
  return not client.observing and not client.replaying and Self and Self.id == playerId
end

function ZiqiaoClient:ownHiddenGenerals(playerId)
  if not canViewOwnHidden(self, playerId) then return false end
  local main = Self.general == "anjiang" and Self:getMark("__heg_general")
  local deputy = Self.deputyGeneral == "anjiang" and Self:getMark("__heg_deputy")
  main = Fk.generals[main] and main or false
  deputy = Fk.generals[deputy] and deputy or false
  return (main or deputy) and { main, deputy } or false
end

function ZiqiaoClient:playerDetailSkills(playerId)
  local player = self:getPlayerById(playerId)
  if not player then return {} end
  local own = canViewOwnHidden(self, playerId)
  local public = player.ziqiaoPublicDetailSkills or Util.DummyTable
  local listed = {}
  local skills = table.filter(LtkUI:getPlayerSkills(playerId), function(entry)
    local name = entry.orig_name
    if listed[name] or (not own and not public[name] and player:isFakeSkill(name)) then return false end
    listed[name] = true
    return true
  end)
  local function append(skill)
    local skel = skill:getSkeleton()
    if not skill.visible or not skel or listed[skel.name] then return end
    listed[skel.name] = true
    table.insert(skills, {
      orig_name = skel.name,
      name = Fk:getSkillName(skel.name, nil, player, true),
      description = Fk:getDescription(skill.name, nil, player),
      related_skills = skel.related_skills or {},
    })
  end
  -- The engine removes the merged row when its fake source is withdrawn.
  for name in pairs(public) do
    local skill = Fk.skills[name]
    if skill and (player == Self or not (skill.attached_equip or name:endsWith("&"))) then append(skill) end
  end
  if own then
    for _, skill in ipairs(player._fake_skills) do
      if SkillSources.isGeneralSkill(skill, player) then append(skill) end
    end
  end
  -- 只补可见武将牌上另一位置的印刷技能。实际持有的同名技能优先，
  -- 预览不套用当前角色的动态描述，也不写入角色技能或预亮列表。
  local function preview(generalName, tag, position)
    local general = Fk.generals[generalName]
    if not general or generalName == "anjiang" then return end
    for _, name in ipairs(general:getSkillNameList()) do
      local skill = Fk.skills[name]
      if skill and skill.visible and skill:hasTag(tag) and not listed[name] then
        listed[name] = true
        table.insert(skills, {
          orig_name = name, name = Fk:translate(name), description = Fk:getDescription(name),
          preview_position = position, preview_general = generalName,
        })
      end
    end
  end
  local hidden = self:ownHiddenGenerals(playerId)
  preview(hidden and hidden[1] or player.general, Skill.DeputyPlace, "deputy")
  preview(hidden and hidden[2] or player.deputyGeneral, Skill.MainPlace, "main")
  return skills
end

function ZiqiaoClient:playerDetailData(playerId)
  local player = self:getPlayerById(playerId)
  return { skills = self:playerDetailSkills(playerId),
    commanders = player and player:getTableMark(Commander.DESCRIPTION_MARK) or {} }
end

-- Observer clients can receive a second, private skill notification. Record
-- the public source separately because the native client merges both lists.
function ZiqiaoClient:addSkill(data)
  if not data[3] then
    local player = self:getPlayerById(data[1])
    player.ziqiaoPublicDetailSkills = player.ziqiaoPublicDetailSkills or {}
    player.ziqiaoPublicDetailSkills[data[2]] = true
  end
  BaseClient.addSkill(self, data)
end

function ZiqiaoClient:loseSkill(data)
  local player = self:getPlayerById(data[1])
  if not data[3] then
    if player.ziqiaoPublicDetailSkills then player.ziqiaoPublicDetailSkills[data[2]] = nil end
  end
  BaseClient.loseSkill(self, data)
  -- 原生客户端合并同名的明暗技能，撤回暗将通知时可能一并删掉明将条目。
  -- 仅在公开来源仍在且条目确实消失时恢复，避免重复注册或泄露暗将技能。
  if data[3] and player.ziqiaoPublicDetailSkills and player.ziqiaoPublicDetailSkills[data[2]]
    and not table.contains(player.player_skills, Fk.skills[data[2]]) then
    BaseClient.addSkill(self, { data[1], data[2] })
  end
end

local QIAN_SEEN = "ziqiao_qiuqian-round"

-- 这些标记只改变本席显示。配对进度另行通知双方；涉及全桌的状态沿用整桌刷新。
local seatStatusMarks = {
  [require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.derived_skills").MARK] = true,
  [SlashTiming.zhengyiDelta] = true,
  [Distance.LANGJI_TARGETED] = true,
  [SP.TONGXING_MARK] = true,
  [Han.USED_TRICKS] = true,
  [History.USE_COUNT] = true,
  [History.PHASE_USE_COUNT] = true,
  [History.USE_OR_RESPOND_COUNT] = true,
  [SP.KUAIJIAN_MARK] = true,
  [SP.QIMEI_OWNER] = true,
}

local function isNativeTextMark(mark)
  return mark:startsWith("@") and not mark:startsWith("@!") and mark ~= "@seat"
    and mark ~= Ci.MARK and mark ~= Retinues.PUBLIC_MARK
end

function ZiqiaoClient:handleSetPlayerMark(data)
  local playerId, mark = data[1], data[2]
  if mark == SP.QIMEI_PARTNER or mark == SP.QIMEI_HAND_DONE or mark == SP.QIMEI_HP_DONE then
    local owner = self:getPlayerById(playerId)
    local oldPartner = owner:getMark(SP.QIMEI_PARTNER)
    BaseClient.handleSetPlayerMark(self, data)
    local partner = owner:getMark(SP.QIMEI_PARTNER)
    self:notifyUI("ZiqiaoSeatStatusChanged", { playerId })
    if oldPartner ~= 0 and oldPartner ~= partner then self:notifyUI("ZiqiaoSeatStatusChanged", { oldPartner }) end
    if partner ~= 0 then self:notifyUI("ZiqiaoSeatStatusChanged", { partner }) end
    return
  end
  BaseClient.handleSetPlayerMark(self, data)
  if mark == "@@ziqiao_renwo" then self:notifyUI("ZiqiaoGuestFactionsChanged", {}) end
  if mark == QIAN_SEEN then self:notifyUI("ZiqiaoSeatStatusChanged", { playerId }) end
  if mark == Ci.MARK or mark == Ci.SKILL then self:notifyUI("ZiqiaoCiChanged", { playerId }) end
  if SkillStatus.watches(mark) or mark == Han.MARK or isNativeTextMark(mark) then
    if seatStatusMarks[mark] or SkillStatus.generalPileMarks[mark] then
      self:notifyUI("ZiqiaoSeatStatusChanged", { data[1] })
    else
      self:notifyUI("ZiqiaoSkillStatusChanged", {})
    end
  end
  if data[2] == Commander.DESCRIPTION_MARK then self:notifyUI("ZiqiaoPlayerDetailSkillsChanged", {}) end
  if hiddenGeneralMarks[data[2]] and Self and data[1] == Self.id then
    self:notifyUI("ZiqiaoOwnHiddenGeneralsChanged", {})
  end
end

function ZiqiaoClient:sendDataToUI(data)
  BaseClient.sendDataToUI(self, data)
  for _, player in ipairs(self.players) do
    player.ziqiaoPublicDetailSkills = {}
    for _, skill in ipairs(player.player_skills) do player.ziqiaoPublicDetailSkills[skill.name] = true end
  end
  self:notifyUI("ZiqiaoSkillStatusChanged", {})
  self:notifyUI("ZiqiaoCiChanged", {})
  self:notifyUI("ZiqiaoGuestFactionsChanged", {})
  self:notifyUI("ZiqiaoOwnHiddenGeneralsChanged", {})
  self:notifyUI("ZiqiaoDiscardChanged", {})
  self:notifyUI("ZiqiaoSelectionFinished", {})
  self:notifyUI("ZiqiaoRobotNamesChanged", {})
  self:notifyUI("ZiqiaoNewGame", {})
  -- 重连和中途旁观由房间摘要恢复，未必再收到单独的 SetBanner。
  local pending = self:getBanner("ziqiao_yingyan_pending")
  if pending then self:notifyUI("ZiqiaoYingyan", { pending }) end
end

function ZiqiaoClient:jiupinSummary()
  return require("packages.ziqiao_hanjin.pkg.ziqiao_mode.portrait_effects").jiupinSummary(Fk:currentRoom())
end

function ZiqiaoClient:skillStates(playerId)
  local player = self:getPlayerById(playerId)
  local states = SkillStatus.forPlayer(player, canViewOwnHidden(self, playerId))
  if not player or player.dead then return states end
  local scars = player:getPile("创")
  if #scars > 0 then
    local ids, suits = {}, {}
    for _, id in ipairs(scars) do
      local card = Fk:getCardById(id)
      if card and Self:cardVisible(id) then
        table.insert(ids, id)
        table.insertIfNeed(suits, card.suit)
      end
    end
    local value = Deck.suitSymbols(suits)
    if table.contains(suits, Card.NoSuit) then value = value == "" and "无花色" or value .. "／无花色" end
    table.insert(states, {
      id = "创", title = Fk:translate("创"), value = value,
      qml = #ids > 0 and {
        uri = "LunarLtk.Pages.InfoPopups", name = "ViewPile", prop = { name = "创", ids = ids },
      } or nil,
    })
  end
  local edict = self:edictCardsForDisplay(playerId)
  if edict then
    table.insert(states, {
      id = Han.PILE, title = Fk:translate(Han.BANNER), value = Han.pileLabelValue(Han.count(player), edict),
      action = "edict", cards = edict,
    })
  end
  return states
end

--- 普通出牌请求中，主动技按钮与确认键共用服务端同一份次数声明检查。
--- 辅助／额外发动与无次数声明的转化由 M.appliesTo 排除，其他模式由 M.exhausted 排除。
local function exhaustedActiveSkill(request, name)
  return ActiveSkillLimits.exhausted(Fk.skills[name], request.player, Fk:currentRoom())
end

function ZiqiaoPlayCard:edictHolder()
  local player = self.player
  local banner = Fk.skills[Han.BANNER]
  if self.finished or not Modes.inRoom(self.room) or player.phase ~= Player.Play
    or not player:hasSkill(banner) or not banner:isEffectable(player) then return end
  return Han.availableHolder(self.room, player)
end

function ZiqiaoPlayCard:skillButtonValidity(name)
  if name == Han.BANNER and Modes.inRoom(self.room) then
    return not self.sub_selection_flag and self:edictHolder() ~= nil
  end
  if exhaustedActiveSkill(self, name) then return false end
  return ReqPlayCard.skillButtonValidity(self, name)
end

function ZiqiaoPlayCard:feasible()
  if self.skill_name and exhaustedActiveSkill(self, self.skill_name) then
    return false
  end
  return checkCommanderCost(self, ReqPlayCard.targetValidity, function() return ReqPlayCard.feasible(self) end)
end

function ZiqiaoUseCard:feasible()
  return checkCommanderCost(self, ReqUseCard.targetValidity, function() return ReqUseCard.feasible(self) end)
end

local pileActionUpdates = {
  AddSkill = true,
  CancelRequest = true,
  LoseSkill = true,
  MoveCards = true,
  PlayCard = true,
  PropertyUpdate = true,
  SetPlayerMark = true,
  UpdateRequestUI = true,
}

function ZiqiaoPlayCard:edictPanelState(holderId)
  local holder = self:edictHolder()
  if not holder or holder.id ~= holderId then return {} end
  if self.edictSelection ~= holderId then
    return { canOpen = self.skill_name == nil and not self.sub_selection_flag }
  end
  local ownsEdict = self.player == holder
  return {
    selecting = true,
    maxCards = Han.maxPlacementCards(self.player),
    showTake = ownsEdict,
    canPlace = self.skill_name == Han.BANNER and self:feasible() and Han.validPlacement(self.player, self.pendings),
    canTake = ownsEdict and self.player:hasSkill(Han.CONSUME) and self:skillButtonValidity(Han.CONSUME),
  }
end

function ZiqiaoPlayCard:cardValidity(id)
  if self.edictSelection then
    local holder = self:edictHolder()
    if not holder or holder.id ~= self.edictSelection or exhaustedActiveSkill(self, Han.BANNER) then
      return false
    end
  end
  return ReqPlayCard.cardValidity(self, id)
end

function ZiqiaoPlayCard:setSkillPrompt(skill, selectedCards)
  if self.edictSelection and skill.name == Han.BANNER and exhaustedActiveSkill(self, Han.BANNER) then
    return self:setPrompt("#ziqiao__han001_zhaoshu-placed")
  end
  if #self.selected_targets > 0 and self.player:hasShownSkill("ziqiao__skill_jin046_1") then
    -- 转化牌按实际使用的【杀】判断，不读取素材的应变条目。
    local card = self:getUsingCard()
    if card and card.trueName == "slash" and Adaptation.requiredQuezuEntry(Fk:currentRoom(), {
      from = self.player, card = card, tos = table.map(self.selected_targets, Util.Id2PlayerMapper),
      extra_data = self.extra_data,
    }) then
      return self:setPrompt("#ziqiao__slash_quezu")
    end
  end
  return ReqPlayCard.setSkillPrompt(self, skill, selectedCards)
end

function ZiqiaoPlayCard:updateButtons()
  ReqPlayCard.updateButtons(self)
  if self.edictSelection then self.scene:update("Button", "OK", { enabled = false }) end
end

function ZiqiaoPlayCard:closeEdictSelection()
  self.edictSelection = nil
  if self.skill_name == Han.BANNER then
    self:selectSkill(Han.BANNER, { selected = false })
  end
end

function ZiqiaoPlayCard:doCancelButton()
  if self.edictSelection then return self:closeEdictSelection() end
  return ReqPlayCard.doCancelButton(self)
end

function ZiqiaoPlayCard:updateEdict(holderId, action)
  if self.finished then return false end
  local state = self:edictPanelState(holderId)
  if action == "open" and state.canOpen then
    if not ClientInstance or ClientInstance.observing or ClientInstance.replaying then return false end
    self.edictSelection = holderId
    self:selectSkill(Han.BANNER, { selected = true })
    ClientInstance:notifyUI("ZiqiaoOpenEdict", { holderId })
  elseif action == "cancel" and self.edictSelection == holderId then
    -- Opening and closing the pile only change this request's selection.
    self:closeEdictSelection()
  elseif (action == "place" and state.canPlace) or (action == "take" and state.canTake) then
    self.edictSelection = nil
    if action == "take" then
      -- 直接切到取锦囊。按取消处理会先重开普通出牌的木牛等牌堆，
      -- 同一批通知又收回它们，客户端先删后加便会留下副本。
      self.scene:update("SkillButton", Han.BANNER, { selected = false })
      self:selectSkill(Han.CONSUME, { selected = true })
    end
    ReqPlayCard.update(self, "Button", "OK", action, {})
    return true
  end
  return false
end

function ZiqiaoPlayCard:update(elemType, id, action, data)
  if elemType == "ZiqiaoEdict" then return self:updateEdict(id, action) end
  if elemType == "SkillButton" and id == Han.BANNER and Modes.inRoom(self.room) then
    if data.selected then
      local holder = self:edictHolder()
      if holder then return self:updateEdict(holder.id, "open") end
    elseif self.edictSelection then
      self:doCancelButton()
    end
    return false
  end
  if self.edictSelection then
    if elemType == "Button" and id == "OK" then return false end
    if elemType == "CardItem" and data.selected and not self:cardValidity(id) then return false end
  end
  if elemType == "Interaction" and self.skill_name == Ci.CONSUME then
    if action == "cancel" then
      self:doCancelButton()
    elseif action == "finish" and Ci.validAction(self.player, data) then
      self:updateInteraction(data, true)
      if self:feasible() then return ReqPlayCard.update(self, "Button", "OK", action, data) end
    end
    return false
  end
  return ReqPlayCard.update(self, elemType, id, action, data)
end

Selection.install(ZiqiaoPlayCard, {})
Selection.install(ZiqiaoUseCard, { cardRequest = true })
Selection.install(ZiqiaoActiveSkill, {})
Selection.install(ZiqiaoResponseCard, { cardRequest = true, response = true })

local roomSummaryInstalled = false
local function installRoomSummary()
  if roomSummaryInstalled or not GetUIDataOfSettings then return end
  roomSummaryInstalled = true
  local getUIData = GetUIDataOfSettings
  function GetUIDataOfSettings(mode, settings, isBoardGame)
    local groups = getUIData(mode, settings, isBoardGame)
    -- The native summary passes room settings, including disabledPack. The
    -- native editor passes an unsubmitted config and needs all of its controls.
    if isBoardGame or not Modes.isHanjin(mode) or settings.disabledPack == nil then return groups end
    local room = ClientInstance
    local capacity = room and room.capacity
    if not capacity then return groups end

    local hidden = {
      [Ascension.lordSetting] = capacity < FaqRules.MIN_LORD_PLAYERS,
      ziqiao_wild_count = capacity < Versions.MIN_WILD_PLAYERS,
      [FaqRules.seatLuckSetting] = capacity < FaqRules.MIN_COMPENSATION_SEAT,
      watchNextDeputy = room:getSettings("revealAllOnStart") == true,
    }
    return table.map(groups, function(group)
      local result = table.simpleClone(group)
      result._children = table.filter(group._children, function(row)
        return not hidden[row._settingsKey]
      end)
      return result
    end)
  end
end

function ZiqiaoClient:syncStartRoster(data)
  if not Self or not self.settings or self.gameStarted or self.observing or self.replaying
    or not Modes.inRoom(self) then return end
  local ids = {}
  for _, player in ipairs(data) do ids[player[1]] = true end
  if not ids[Self.id] then return end

  for _, player in ipairs(table.simpleClone(self.players)) do
    if not ids[player.id] then self:removePlayer({ player.id }) end
  end
  local players = { Self }
  for _, setup in ipairs(data) do
    local id = setup[1]
    if id ~= Self.id then
      if not self:getPlayerById(id) then self:addPlayer(setup) end
      table.insert(players, self:getPlayerById(id))
    end
  end
  -- 对局页面在 ArrangeSeats 前按名单顺序建立头像，本人先占右下角。
  self.players = players
  self.alive_players = table.simpleClone(players)
  self:notifyUI("ZiqiaoNewGame", {})
end

function ZiqiaoClient:arrangeSeats(circle)
  BaseClient.arrangeSeats(self, circle)
  -- 引擎只重排 players 与 next。选将期间〖肇始〗还要同步按存活座次取人的查询。
  if self.settings and Modes.inRoom(self) and not self:getBanner("ziqiao_selection_finished") then
    self.alive_players = table.filter(self.players, function(player) return not player.dead end)
  end
end

-- 切换前的私有快照只补技能差量。沿用得失技能入口，保留同名公开来源和主动请求。
function ZiqiaoClient:syncSeatSkills(data)
  if self.observing or self.replaying then return end
  local id, entries = data[1], data[2]
  local player = self:getPlayerById(id)
  if not player then return end
  local wanted = {}
  for _, entry in ipairs(entries) do wanted[entry[1]] = true end
  for _, skill in ipairs(table.simpleClone(player._fake_skills)) do
    if skill.visible and not wanted[skill.name] and player:isFakeSkill(skill) then
      self:loseSkill({ id, skill.name, true })
    end
  end
  player.prelighted_skills = {}
  for _, entry in ipairs(entries) do
    local skill = Fk.skills[entry[1]]
    if skill then
      if not player:isFakeSkill(skill) then self:addSkill({ id, skill.name, true }) end
      if entry[2] then
        table.insertIfNeed(player.prelighted_skills, skill)
        table.insertTableIfNeed(player.prelighted_skills, skill.related_skills)
      end
    end
  end
end

-- 退出对局旁观时，服务端先用 Setup 恢复本人，再发 EnterLobby。此时原生
-- setup 已将玩家名单缩为本人，旧房间的增量通知不能再交给任一局内回调。
-- 仅处理网络 Setup。Observe / Reconnect 内部直接调用 setup 来重建快照。
local lobbyCallbacks = {
  NetworkDelayTest = true, Setup = true, Heartbeat = true, Chat = true,
  UpdateGameData = true, AddTotalGameTime = true, EnterLobby = true,
  EnterRoom = true, Observe = true, Reconnect = true,
}

local function handleSetup(self, data)
  local observer = self.observer_setup_data
  if observer and observer[1] == data[1] and not self.replaying and Modes.inRoom(self) then
    self:stopRecording("")
    self.observer_setup_data, self.observer_player = nil, nil
    self.observers = {}
    -- 只停用旧实例的房间回调。设为 nil 会让 ClientCallback 转发给 UI。
    -- 下次进房由 enterRoom 新建客户端，重新注册完整回调。
    for command in pairs(self.callbacks) do
      if not lobbyCallbacks[command] then self.callbacks[command] = Util.DummyFunc end
    end
  end
  self:setup(data)
end

function ZiqiaoClient:initialize(client)
  BaseClient.initialize(self, client)
  self:addCallback("Setup", handleSetup)
  installRoomSummary()
  self.selectionPairing = nil
  self:addCallback("ZiqiaoStartRoster", self.syncStartRoster)
  self:addCallback("ZiqiaoSeatSkills", self.syncSeatSkills)
  self:addRequestHandler("PlayCard", ZiqiaoPlayCard)
  self:addRequestHandler("AskForUseCard", ZiqiaoUseCard)
  self:addRequestHandler("AskForResponseCard", ZiqiaoResponseCard)
  self:addRequestHandler("AskForUseActiveSkill", ZiqiaoActiveSkill)
end

function ZiqiaoClient:startGame()
  BaseClient.startGame(self)
  self:notifyUI("ZiqiaoNewGame", {})
end

function ZiqiaoClient:playCard(data)
  self.ziqiaoCiActions = type(data) == "table" and data.ziqiaoCiActions or nil
  return BaseClient.playCard(self, data)
end

function ZiqiaoClient:getSettings(key)
  if key == "enableFreeAssign" and Modes.isHanjin(BaseClient.getSettings(self, "gameMode")) then
    return Modes.debugEnabled(self) and not Modes.locksSelection(self)
  end
  return BaseClient.getSettings(self, key)
end

function ZiqiaoClient:edictPanelState(holderId)
  local request = self.current_request_handler
  if not self.observing and not self.replaying and request and request:isInstanceOf(ZiqiaoPlayCard) then
    return request:edictPanelState(holderId)
  end
  return {}
end

function ZiqiaoClient:qianCardsForDisplay(holderId)
  local holder = self:getPlayerById(holderId)
  if not holder or holder.dead or not Self or self.observing then return {} end
  local seen = holder:getTableMark(QIAN_SEEN)
  local cards = {}
  for _, id in ipairs(holder:getPile("$ziqiao_qian")) do
    if Self:cardVisible(id) then
      local card = Fk:getCardById(id, true)
      if card then
        table.insert(cards, { id = id, shown = table.contains(seen, card.trueName) })
      end
    end
  end
  return cards
end

function ZiqiaoClient:ciCardsForDisplay(holderId)
  local holder = self:getPlayerById(holderId)
  return holder and holder:getMark(Ci.MARK) ~= 0 and Ci.cards(holder) or false
end

function ZiqiaoClient:edictCountForDisplay(holderId)
  local holder = self:getPlayerById(holderId)
  if not holder or holder.dead or holder:getMark(Han.MARK) == 0 then return false end
  return Han.count(holder)
end

function ZiqiaoClient:edictCardsForDisplay(holderId)
  if self:edictCountForDisplay(holderId) == false then return false end
  return table.filter(self:getPlayerById(holderId):getPile(Han.PILE), function(id) return Self:cardVisible(id) end)
end

function ZiqiaoClient:handleSetBanner(data)
  BaseClient.handleSetBanner(self, data)
  -- The base client forwards only visible (@) banners to QML.
  if data[1] == "ziqiao_yingyan_pending" then self:notifyUI("ZiqiaoYingyan", { data[2] }) end
  if data[1] == Han.TRICK_BANNER then
    self:notifyUI("ZiqiaoPileActionChanged", {})
  end
  if data[1] == SkillStatus.tianshuLast then
    self:notifyUI("ZiqiaoSkillStatusChanged", {})
  end
  if data[1] == "all_kingdoms" then
    self:notifyUI("ZiqiaoGuestFactionsChanged", {})
  end
  if data[1] == "ziqiao_discard_before_turn" then
    self:notifyUI("ZiqiaoDiscardChanged", {})
  end
  if data[1] == "ziqiao_selection_finished" or data[1] == "RoundCount" then
    self.selectionPairing = nil
    self:notifyUI("ZiqiaoSelectionFinished", {})
  end
  if data[1] == Personality.nameBanner then
    self:notifyUI("ZiqiaoRobotNamesChanged", {})
  end
end

function ZiqiaoClient:robotNames()
  local names = self:getBanner(Personality.nameBanner)
  return type(names) == "table" and names or {}
end

function ZiqiaoClient:showSelectionSeats()
  return self.settings ~= nil and (Modes.locksSelection(self)
    or self:getBanner("ziqiao_selection_finished") == true or (self:getBanner("RoundCount") or 0) > 0)
end

--- 战绩与原生总结按座次对齐，包含已死亡的角色。
function ZiqiaoClient:gameOverSeats()
  local seats, robotNames = {}, self:robotNames()
  for _, player in ipairs(self.players) do
    if player.seat > 0 then
      local kingdom = Heg.getKingdom(player)
      if player.kingdom == "wild" and not table.contains(Heg.wildKingdoms, kingdom) then
        kingdom = "ziqiao_game_over_wild"
      end
      seats[tostring(player.seat)] = {
        kingdom = kingdom ~= "" and kingdom or "unknown",
        robotName = robotNames[tostring(player.id)],
      }
    end
  end
  return seats
end

function ZiqiaoClient:guestIllustrationsEnabled()
  return self.settings ~= nil and Modes.inRoom(self) and Guest.replacementEnabled(self)
end

function ZiqiaoClient:guestCardFactions()
  local allowed = self:getBanner("all_kingdoms")
  if not self:guestIllustrationsEnabled() or not allowed then return {} end
  return Guest.replacementFactionsForDisplay(allowed)
end

--- 牌面势力字与阴阳鱼只按本局可用势力绘制，不受客将插画开关影响。
function ZiqiaoClient:displayCardFactions()
  local allowed = self:getBanner("all_kingdoms")
  if type(allowed) ~= "table" then return {} end
  local result = {}
  local replacement = Guest.replacementEnabled(self)
  for name in pairs(Fk.generals) do
    local entry = Guest.resolve(name, allowed, replacement)
    -- 无可用势力的牌传空列表；野心家按印刷的“野”显示，不参与常规势力配对。
    if not (entry and entry.wild) then
      result[name] = Guest.resolvedFactions(entry) or {}
    end
  end
  return result
end

function ZiqiaoClient:guessableKingdoms(playerId)
  local allowed = self:getBanner("all_kingdoms")
  local player = playerId and self:getPlayerById(playerId)
  if Hermit.renwo(player) then allowed = Hermit.kingdoms(self) end
  if type(allowed) ~= "table" or #allowed == 0 then return {} end
  local result = { "unknown" }
  for _, kingdom in ipairs(allowed) do
    if Ban.isKnown(kingdom) then table.insertIfNeed(result, kingdom) end
  end
  table.insert(result, "wild")
  return result
end

-- 读取客户端同步的实体弃牌堆。桌面动画消失时，这些牌可能仍在堆中。
function ZiqiaoClient:discardCardsForDisplay()
  local cards = {}
  local lordEquipment = Fk.packages.ziqiao_cards.ziqiao.lordEquipment
  local beforeTurn = self:getBanner("ziqiao_discard_before_turn")
  local older = {}
  for _, id in ipairs(beforeTurn or {}) do older[id] = true end
  for index = #self.discard_pile, 1, -1 do
    local id = self.discard_pile[index]
    local card = Fk:getCardById(id, true)
    local thisTurn = beforeTurn ~= nil and not older[id]
    if card and Self:cardVisible(id) then
      local fallback = {}
      -- 直接弃置的可见牌可能未经过手牌／处理区的应变显示同步。
      for index, entry in ipairs(Adaptation.displayEntries(card)) do
        local key = Adaptation.markKey(index, entry.condition)
        if card:getMark(key) == 0 then
          table.insert(fallback, { k = key, v = Adaptation.markValue(entry) })
        end
      end
      if Cards.isHeji(card) and not Cards.hasAllianceMark(card) then
        table.insert(fallback, { k = Cards.ALLIANCE_PUBLIC, v = 1 })
      end
      table.insert(cards, {
        id = id, name = Fk:translate(card.name), markFallbacks = fallback,
        lord = lordEquipment[card.name] ~= nil,
        thisTurn = thisTurn,
      })
    else
      table.insert(cards, { name = Fk:translate("unknown_card"), thisTurn = thisTurn })
    end
  end
  return cards
end

--- 可见实体牌的应变／合纵显示标记。调用方负责只在牌面可见时使用。
function ZiqiaoClient:cardDisplayMarks(id)
  local card = Fk:getCardById(id, true)
  if not card then return {} end
  local marks = {}
  for index, entry in ipairs(Adaptation.displayEntries(card)) do
    local key = Adaptation.markKey(index, entry.condition)
    if card:getMark(key) == 0 then
      table.insert(marks, { k = key, v = Adaptation.markValue(entry) })
    end
  end
  if Cards.isHeji(card) and not Cards.hasAllianceMark(card) then
    table.insert(marks, { k = Cards.ALLIANCE_PUBLIC, v = 1 })
  elseif not Cards.hasAllianceMark(card) and not Cards.isHeji(card)
    and Self and Self:hasShownSkill("ziqiao__skill_wu054_2")
    and table.contains(Self:getCardIds(Player.Hand), id) then
    local viewCard = Fk:getCardById(id)
    if viewCard and viewCard.color == Card.Red then
      table.insert(marks, { k = Cards.ALLIANCE_PUBLIC, v = 1 })
    end
  end
  return marks
end

function ZiqiaoClient:setCardMark(data)
  BaseClient.setCardMark(self, data)
  if data[2]:startsWith("@") and self:getCardArea(data[1]) == Card.DiscardPile then
    self:notifyUI("ZiqiaoDiscardChanged", {})
  end
end

function ZiqiaoClient:handleShuffleDrawPile(data)
  BaseClient.handleShuffleDrawPile(self, data)
  if Modes.inRoom(self) then self:notifyUI("ZiqiaoDiscardChanged", {}) end
end

function ZiqiaoClient:handleChangeCardArea(data)
  BaseClient.handleChangeCardArea(self, data)
  if Modes.inRoom(self) then self:notifyUI("ZiqiaoDiscardChanged", {}) end
end

function ZiqiaoClient:mountDistanceLabels()
  return MountDistance.labels(self.players)
end

-- ClientBase.serialize assumes the concrete class is a direct Client subclass and
-- forwards to `self.class.super`.  For this extension subclass that would call
-- back into ClientBase.serialize and recurse; forward to the base room method.
function ZiqiaoClient:serialize()
  local o = AbstractRoom.serialize(self)
  o.you = Self.id
  return o
end

-- 实体牌和虚拟牌脚注共用 parseMsg(msg, true)，但引擎仍给玩家名加 font/b
-- 标签。汉晋脚注去除这些标签，避免标签泄漏到结算区；普通日志及其他模式沿用原格式。
local function stripRichText(text)
  if type(text) ~= "string" then return text end
  text = text:gsub("<%s*/?%s*[Bb]%s*>", "")
  text = text:gsub("<%s*/?%s*[Ff][Oo][Nn][Tt][^>]*>", "")
  return text
end

local function isZiqiaoMode()
  return Modes.inRoom(Fk:currentRoom())
end

-- 国战包可以引用未安装的扩展技能。详情和源码页都需要检查武将直接列出的技能及两层相关技能。
local function missingDetailSkill(name, depth)
  local skel = Fk.skill_skels[name]
  if not skel then return true end
  if depth > 0 then
    for _, related in ipairs(skel.related_skills) do
      if missingDetailSkill(related, depth - 1) then return true end
    end
  end
  return false
end

local function missingCatalogSkill(entry)
  return missingDetailSkill(entry[1], 2)
end

-- 搜索和技能筛选在展开相关技能时读取第一层骨架。内置核心的源码页还会直接读取
-- 返回的每个技能的 file_path，包括武将单列的相关技能和第二层相关技能。
local getSkillNameList = General.getSkillNameList
function General:getSkillNameList(includeLord, includeRelated)
  if not includeRelated or Fk:currentRoom() ~= ClientInstance or not table.find(self.all_skills, missingCatalogSkill) then
    return getSkillNameList(self, includeLord, includeRelated)
  end

  local names = {}
  local function addRegistered(ids)
    for _, id in ipairs(ids) do
      if Fk.skill_skels[id] then table.insertIfNeed(names, id) end
    end
  end
  -- 主公技取舍和主技能顺序仍由原方法决定。先列同层，再展开下一层。
  for _, name in ipairs(getSkillNameList(self, includeLord, false)) do
    local skel = Fk.skill_skels[name]
    if skel then
      table.insertIfNeed(names, name)
      addRegistered(skel.related_skills)
      for _, id in ipairs(skel.related_skills) do
        local related = Fk.skill_skels[id]
        if related then addRegistered(related.related_skills) end
      end
    end
  end
  addRegistered(self.related_other_skills)
  return names
end

-- 仅缺技能的武将按 v0.5.28 的详情结构组装。不要临时改写注册表或武将牌。
local function partialGeneralDetail(general)
  local skills, listed = {}, {}
  -- 武将直接列出的技能保留原位置和相关技标记。
  for _, entry in ipairs(general.all_skills) do listed[entry[1]] = true end
  local function append(name, related, depth)
    local skel = Fk.skill_skels[name]
    if not skel then return end
    table.insert(skills, {
      name = name, description = Fk:getDescription(name), is_related_skill = related,
    })
    if depth == 0 then return end
    for _, id in ipairs(skel.related_skills) do
      if not listed[id] then
        listed[id] = true
        append(id, true, depth - 1)
      end
    end
  end
  for _, entry in ipairs(general.all_skills) do append(entry[1], entry[2], 2) end

  -- 珠联璧合也包含对方单向登记的关系，同名武将只列一次。
  local companions, seen = {}, {}
  for _, id in ipairs(general.companions) do
    local parts = id:split("__")
    if table.insertIfNeed(seen, parts[#parts]) then table.insert(companions, id) end
  end
  for _, other in pairs(Fk.generals) do
    if table.contains(other.companions, general.name) and table.insertIfNeed(seen, other.trueName) then
      table.insert(companions, other.name)
    end
  end
  return {
    package = general.package.name, extension = general.package.extensionName,
    kingdom = general.kingdom, gender = general.gender, hp = general.hp, maxHp = general.maxHp,
    mainMaxHp = general.mainMaxHpAdjustedValue, deputyMaxHp = general.deputyMaxHpAdjustedValue,
    headnote = general.headnote, endnote = general.endnote,
    skill = skills, companions = companions,
  }
end

-- 选将悬浮框和原生详情都不传 player，不能仅依赖技能的 dynamic_desc。
local getGeneralDetail = LtkUI.getGeneralDetail
function LtkUI:getGeneralDetail(name)
  local general = Fk.generals[name]
  local incomplete = general and table.find(general.all_skills, missingCatalogSkill)
  local detail = incomplete and partialGeneralDetail(general) or getGeneralDetail(self, name)
  if name == Hermit.ys006 and isZiqiaoMode() and not Guest.replacementEnabled(Fk:currentRoom()) then
    for _, skill in ipairs(detail.skill) do
      if skill.name == "ziqiao__skill_ys006_1" then skill.description = Fk:translate(":" .. skill.name .. "_plain") end
    end
  end
  return detail
end

local function notifyCardUseHistory(client, data)
  if not isZiqiaoMode() then return end
  client:notifyUI("ZiqiaoSeatStatusChanged", { data[1] })
end

function ZiqiaoClient:addCardUseHistory(data)
  BaseClient.addCardUseHistory(self, data)
  notifyCardUseHistory(self, data)
end

function ZiqiaoClient:setCardUseHistory(data)
  BaseClient.setCardUseHistory(self, data)
  notifyCardUseHistory(self, data)
end

function ZiqiaoClient:handleSetCurrent(data)
  BaseClient.handleSetCurrent(self, data)
  if isZiqiaoMode() then
    self:notifyUI("ZiqiaoSkillStatusChanged", {})
  end
end

local getTargetTip = LtkUI.getTargetTip
function LtkUI:getTargetTip(id)
  local tips = getTargetTip(self, id)
  local client = ClientInstance
  local handler = client and client.current_request_handler
  if not handler or handler.finished or not isZiqiaoMode() or client.observing or client.replaying
    or not handler:isInstanceOf(ReqActiveSkill)
    or handler:isInstanceOf(ReqResponseCard) and not handler:isInstanceOf(ReqUseCard) then return tips end

  local photo = handler.scene:getAllItems("Photo")[id]
  if not photo then return tips end
  local role = TargetRoles.label(handler, id)
  local selectable = photo.enabled or photo.selected
  if not role and not selectable and #handler.selected_targets == 0 then return tips end
  local card = handler:getUsingCard()
  local groupPreview = card and (card.name == "ziqiao__fight_together" or card.name == "ziqiao__alliance_feast")
  if not role and not groupPreview and not selectable then return tips end
  local room = Fk:currentRoom()
  local target = room:getPlayerById(id)
  if not RemovedTargets.isPresent(target) then return tips end

  tips = type(tips) == "table" and tips or {}
  local seen = {}
  for _, tip in ipairs(tips) do seen[tip.content] = true end
  local function append(label)
    if not label or seen[label] then return end
    seen[label] = true
    table.insert(tips, { content = label, type = "warning", ziqiaoPreview = true })
  end
  append(role or TargetRoles.label(handler, id, card))

  local player = handler.player
  local fixedUser = handler.extra_data and handler.extra_data.fix_user
  if not card or (fixedUser and fixedUser ~= player.id) then return tips end
  -- 汉晋出牌请求与 ZiqiaoActiveSkill 是不同子类，原生提示会跳过出牌请求。
  -- 选定一个代表后，同组其余头像不可再选，仍需预览实际效果。
  if (groupPreview or card.name == "ziqiao__chasing_near") and not player:isProhibited(target, card) then
    local selected = table.map(handler.selected_targets, Util.Id2PlayerMapper)
    append(card:getSkill(player):targetTip(player, target, selected, handler.pendings, card, photo.enabled, handler.extra_data))
  end
  if not selectable then return tips end

  local function appendFrom(owner, metadata)
    for _, skill in ipairs(owner:getAllSkills()) do
      local skeleton = skill:getSkeleton()
      local check = skeleton and skeleton[metadata]
      if check and owner:hasSkill(skill) and check(owner, target, card, room, player) then
        local label = Fk:translate("ziqiao_can_trigger_on_target"):gsub("%%arg", function()
          return Fk:translate(skeleton.name)
        end)
        append(label)
      end
    end
  end
  appendFrom(player, "ziqiaoTargetPreview")
  for _, owner in ipairs(room:getPresentPlayers()) do
    if owner ~= player then appendFrom(owner, "ziqiaoTargetPreviewFromOthers") end
  end
  return tips
end

Fk:loadTranslationTable {
  ziqiao_can_trigger_on_target = "可%arg",
  ziqiao_choose_more_cards = "需要再选择%arg张牌",
  ziqiao_choose_more_targets = "再选择%arg个角色",
}

-- 原生水印依赖请求类名；汉晋子类按实际操作和执行者查询同一组禁止技。
local function cardProhibitReason(player, card, method, suffix)
  if not player then return "" end
  for _, skill in ipairs(Fk:currentRoom().status_skills[ProhibitSkill] or Util.DummyTable) do
    if skill[method](skill, player, card) then
      local name = SkillSourceLabels.prohibitionSource(skill, player)
      local label = Fk:translate(name)
      if label ~= name then return label .. suffix end
      if name:startsWith("#") and name:endsWith("_prohibit") then
        return Fk:translate(name:sub(2, -10)) .. suffix
      end
      return name
    end
  end
  return ""
end

local getCardProhibitReason = LtkUI.getCardProhibitReason
function LtkUI:getCardProhibitReason(id)
  local handler = ClientInstance.current_request_handler
  if isZiqiaoMode() and handler and not handler.skill_name and handler:isInstanceOf(ReqResponseCard) then
    local card = Fk:getCardById(id)
    local playing = handler:isInstanceOf(ReqPlayCard)
    if card and (playing or card:matchPattern(handler.pattern or ".")) then
      local player = handler.player
      local using = playing or handler:isInstanceOf(ReqUseCard)
      local fixedUser = using and handler.extra_data and handler.extra_data.fix_user
      if fixedUser then player = Fk:currentRoom():getPlayerById(fixedUser) end
      local label = OnlyAs.prohibitionLabel(player, card)
      local method = using and "method_use" or "method_response_play"
      local suffix = Fk:translate("prohibit") .. Fk:translate(method)
      if label then return label .. suffix end
      return cardProhibitReason(player, card, using and "prohibitUse" or "prohibitResponse", suffix)
    end
  end
  return getCardProhibitReason(self, id)
end

-- 上游国战红颜也通过锁视变更实体牌的有效花色。手牌面板仍显示印刷花色，
-- 判定、出牌、筛选和花色统计继续读取引擎锁视后的牌。
local getCardData = LtkUI.getCardData
function LtkUI:getCardData(id, filterCard)
  local data = getCardData(self, id, filterCard)
  if filterCard and isZiqiaoMode() and Fk:currentRoom():getCardArea(id) == Card.PlayerHand then
    local card = Fk:getCardById(id)
    if card and card.skillName == "ziqiao__skill_wu011_2" then
      local printed = Fk:getCardById(id, true)
      data.suit, data.color = printed:getSuitString(), printed:getColorString()
    end
  end
  return data
end

-- 个人头像也在大厅加载，不能依赖房间或客将替换开关。SkinBank 按原名取图，
-- 这里只指定头像所属扩展，不把头像 ID 注册为武将或同名版本。
local getGeneralData = LtkUI.getGeneralData
function LtkUI:getGeneralData(name)
  local data = getGeneralData(self, name)
  if type(name) == "string" and not Fk.generals[name] and
      name:match("^ziqiao_guest__[%w_]+$") then
    data.extension = "ziqiao_hanjin"
  end
  return data
end

-- 先由原生筛选确定可见范围和顺序。每个字段允许命中原生资料或图鉴资料，
-- 不同字段仍须同时满足，不能把补查结果直接追加到列表末尾。
local filterAllGenerals = LtkUI.filterAllGenerals
local generalFilters = {
  title = GeneralMetadata.matchesFace,
  illustrator = GeneralMetadata.matchesFace,
  audioText = GeneralMetadata.matchesTranscript,
}
function LtkUI:filterAllGenerals(filter, generals)
  local base = table.simpleClone(filter)
  for field in pairs(generalFilters) do base[field] = "" end
  local candidates = filterAllGenerals(self, base, generals)
  -- 0.5.28 内置核心忽略候选参数。按传入名单取交集，保留其顺序及显式空名单。
  if generals ~= nil then
    local matched = {}
    for _, id in ipairs(candidates) do matched[id] = true end
    candidates = table.filter(generals, function(id) return matched[id] end)
  end
  for field, matches in pairs(generalFilters) do
    local text = filter[field]
    if text ~= "" and #candidates > 0 then
      -- 核心仅台词字段直接使用 Lua 模式，转义后与图鉴同样按字面检索。
      base[field] = field == "audioText" and text:gsub("([%.%+%-%*%?%[%^%$%(%)%%])", "%%%1") or text
      local native = {}
      for _, id in ipairs(filterAllGenerals(self, base, candidates)) do native[id] = true end
      base[field] = ""
      candidates = table.filter(candidates, function(id)
        return native[id] or matches(id, field, text)
      end)
    end
  end
  return candidates
end

local getSameGenerals = LtkUI.getSameGenerals
function LtkUI:getSameGenerals(name)
  local room = Fk:currentRoom()
  local pairing = room and room.selectionPairing
  if not pairing then return getSameGenerals(self, name) end
  -- 同名弹窗按服务端给本人的配将表列出版本。发动〖任我〗后可切换到禁选势力版本，也可切回。
  local general = Fk.generals[name]
  if not general or not pairing[name] then return {} end
  return table.filter(Fk.same_generals[general.trueName] or {}, function(other)
    return other ~= name and pairing[other] ~= nil
  end)
end

function ZiqiaoClient:virtualCardPicture(name)
  local formal = "ziqiao__" .. name
  if Fk.all_card_types[formal] and Fk.all_card_types[formal].package.extensionName == "ziqiao_hanjin" then
    return formal
  end
  return name
end

function ZiqiaoClient:promptControls()
  if not Self or not canViewOwnHidden(self, Self.id) then return { seat = -1, buttons = {} } end
  local debugMode = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.debug_mode"
  return { seat = Self.id, buttons = PromptSkip.skillButtons(Self), debug = debugMode.buttons(Self) }
end

function ZiqiaoClient:seatSkillButtons(id)
  local buttons = {}
  if not Self or Self.id ~= id then return buttons end
  local own = canViewOwnHidden(self, id)
  local public = Self.ziqiaoPublicDetailSkills or Util.DummyTable
  local function active(s) return s:isInstanceOf(ActiveSkill) or s:isInstanceOf(ViewAsSkill) end
  for _, skill in ipairs(Self._fake_skills or {}) do
    if skill.visible then
      local name = skill.name
      local prelight = own and name ~= "reveal_skill&" and SkillPrelight.canPrelight(name)
      local regular = public[name] or (own and (not prelight or active(skill)
        or table.find(skill.related_skills, active) ~= nil))
      table.insert(buttons, { name, regular, prelight, prelight and table.contains(Self.prelighted_skills or {}, skill) })
    end
  end
  return buttons
end

function ZiqiaoClient:skillButtonInfo(skillName, label, prelight)
  local skill = Fk.skills[skillName]
  -- 与 Engine:getSkillName 使用同一个技能骨架；有动态名称函数时才需轮询。
  local skeleton = skill and skill.skeleton
  return {
    label = SkillButtons.label(skill, label, prelight, Self),
    dynamic = not not (skeleton and skeleton.dynamicName),
  }
end

--- 脚注/虚拟牌提示的纯文本化：只覆盖 nocolor == true 的调用，继承
--- setCardNote 与 showVirtualCard 两条通知路径，不另写重复的脚注流程。
function ZiqiaoClient:parseMsg(msg, nocolor, visible_data)
  local text = BaseClient.parseMsg(self, msg, nocolor, visible_data)
  if nocolor == true and isZiqiaoMode() then
    return stripRichText(text)
  end
  return text
end

local promptSkipClearCommands = {
  CancelRequest = true,
  GameOver = true,
  ChangeSelf = true,
  PlayCard = true,
  AskForUseCard = true,
  AskForResponseCard = true,
  AskForUseActiveSkill = true,
  AskForChoice = true,
  AskForChoices = true,
  AskForOptions = true,
  AskForCardsChosen = true,
  AskForCardChosen = true,
  AskForArrangeCards = true,
}

function ZiqiaoClient:notifyUI(command, data)
  if promptSkipClearCommands[command] and isZiqiaoMode() then
    BaseClient.notifyUI(self, "ZiqiaoPromptSkipOffer", false)
  end
  if command == "UpdateRequestUI" and data._type == "Room" then
    BaseClient.notifyUI(self, "ZiqiaoSelectionHint", data.ziqiaoSelectionMissing or { 0, 0 })
  elseif command == "CancelRequest" or command == "GameOver" or command == "ChangeSelf" then
    BaseClient.notifyUI(self, "ZiqiaoSelectionHint", { 0, 0 })
  end
  if self.settings and Modes.inRoom(self) then
    if command == "CustomDialog" then
      local model = data.component and data.component.model
      local extra = model and model.prop and model.prop.extraData
      self.selectionPairing = extra and (extra.locked or extra.yinshi) and extra.pairing or nil
    elseif command == "UpdateMiniGame" and data[1] == "yinshi" then
      self.selectionPairing = data[2].pairing
    elseif command == "CancelRequest" or command == "GameStart" or command == "GameOver"
      or command == "ChangeSelf" then
      self.selectionPairing = nil
    end
  end
  if command == "SetPlayerMark" and SkillStatus.watches(data[2]) and isZiqiaoMode() then
    return
  end
  if command == "SetPlayerMark" and data[2] == Ci.MARK and isZiqiaoMode() then
    -- The dedicated button observes the actual mark update and the room snapshot.
    return
  end
  if command == "AskForChoices" and data[8] and not data[7]
    and data[3][1] == 1 and data[3][2] == 1 and isZiqiaoMode() then
    -- Keep the server request and its AI strategy. Let the room choose where to display it.
    return BaseClient.notifyUI(self, "ZiqiaoSingleChoice", data)
  end
  if command == "AskForOptions" and data[5] == "ziqiao__skill_am_wei077_2" and isZiqiaoMode() then
    -- Keep the native AskForOptions reply format and route only its presentation to a popup.
    return BaseClient.notifyUI(self, "CustomDialog", {
      component = {
        url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ShanzhuanChoiceBox.qml",
        prop = { choices = data[1], allChoices = data[2], prompt = data[6] },
      },
    })
  end
  if self.settings and Modes.inRoom(self) then
    local selection = CardSelectionDialog.properties(command, data)
    if selection then
      return BaseClient.notifyUI(self, "CustomDialog", {
        component = { url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoCardSelectionBox.qml", prop = selection },
      })
    end
  end
  if (command == "AddSkill" or command == "LoseSkill") and data[3]
    and isZiqiaoMode() and not SkillPrelight.canPrelight(data[2]) then
    if command == "AddSkill" then
      local skill = Fk.skills[data[2]]
      if skill:isInstanceOf(ActiveSkill) or skill:isInstanceOf(ViewAsSkill) then
        -- Rejoin sends the hidden skill straight to the UI. Restore the same
        -- request-handler skill list that Client:addSkill fills during play.
        local player = self:getPlayerById(data[1])
        table.insertIfNeed(player.player_skills, skill)
      end
    end
    data = { data[1], data[2] }
  end
  if command == "SetPlayerMark" and data[2] == Retinues.PUBLIC_MARK and isZiqiaoMode() then
    return
  end
  if command == "Ltk.SkillInvoked" and isZiqiaoMode() then
    data = stripRichText(data)
  end
  if command == "CustomDialog" and data.component
    and (data.component.url == "packages/utility/qml/ChooseGeneralsAndChoiceBox.qml"
      or data.component.url == "packages/hegemony/qml/KnownBothBox.qml")
    and isZiqiaoMode() then
    data = table.simpleClone(data)
    data.component = table.simpleClone(data.component)
    data.component.url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoGeneralChoiceBox.qml"
    if data.component.model
      and data.component.model.url == "packages/utility/qml/models/ChooseGeneralsAndChoiceModel.qml" then
      data.component.model = table.simpleClone(data.component.model)
      data.component.model.url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoGeneralChoicesModel.qml"
    end
  end
  -- RoomModel registers MoveCards in its own Component.onCompleted. Route
  -- live moves and reconnect snapshots to the Han-Jin room's separate callback.
  local uiCommand = command
  if command == "MoveCards" and self.settings and Modes.inRoom(self) then
    uiCommand = "ZiqiaoMoveCards"
  end
  BaseClient.notifyUI(self, uiCommand, data)
  if command == "SetPlayerMark" and isNativeTextMark(data[2]) and isZiqiaoMode() then
    -- The native 200 ms timer re-presents visible marks, including dynamic QML marks.
    -- Their display can change in place without changing any gameplay state.
    BaseClient.notifyUI(self, "ZiqiaoNativeMarkChanged", { data[1] })
  end
  local statusPropertyChanged = command == "PropertyUpdate"
    and (data[2] == "kingdom" or data[2] == "dead" or data[2] == "phase"
      or data[2] == "hp" or data[2] == "maxHp" or data[2] == "chained" or data[2] == "general" or data[2] == "deputyGeneral")
  if (statusPropertyChanged or command == "ArrangeSeats") and isZiqiaoMode() then
    BaseClient.notifyUI(self, "ZiqiaoSkillStatusChanged", {})
  end
  if (command == "AddSkill" or command == "LoseSkill") and isZiqiaoMode() then
    BaseClient.notifyUI(self, "ZiqiaoPlayerDetailSkillsChanged", {})
    if SkillStatus.watchesSkill(data[2]) then BaseClient.notifyUI(self, "ZiqiaoSkillStatusChanged", {}) end
  end
  if command == "ChangeSelf" and isZiqiaoMode() then
    BaseClient.notifyUI(self, "ZiqiaoRefreshPrelightButtons", self:seatSkillButtons(data))
    BaseClient.notifyUI(self, "ZiqiaoOwnHiddenGeneralsChanged", {})
    BaseClient.notifyUI(self, "ZiqiaoPlayerDetailSkillsChanged", {})
    BaseClient.notifyUI(self, "ZiqiaoSkillStatusChanged", { viewChanged = true })
  end
  if pileActionUpdates[command] and isZiqiaoMode() then
    BaseClient.notifyUI(self, "ZiqiaoPileActionChanged", {})
  end
  if command == "AskForSkillInvoke" and isZiqiaoMode() then
    local offer = (not self.observing and not self.replaying)
      and PromptSkip.matchInvoke(Self, data[1], data[2]) or false
    if offer and Self then offer.targetId = Self.id end
    BaseClient.notifyUI(self, "ZiqiaoPromptSkipOffer", offer)
  end
end

return ZiqiaoClient
