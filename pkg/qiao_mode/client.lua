-- 汉晋使用引擎的客户端注册接口提供技能交互，不修改本体请求处理类。
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local BaseClient = require "ltk.client.client"
local AbstractRoom = require "ltk.core.room.abstract_room"
local ReqPlayCard = require "ltk.core.request_type.play_card"
local ReqUseCard = require "ltk.core.request_type.use_card"
local ReqResponseCard = require "ltk.core.request_type.response_card"
local ReqActiveSkill = require "ltk.core.request_type.active_skill"
local RemovedTargets = require "packages.qiao.pkg.qiao_mode.rules.removed_targets"
local ActiveSkillLimits = require "packages.qiao.pkg.qiao_mode.rules.active_skill_limits"
local SkillPrelight = require "packages.qiao.pkg.qiao_mode.rules.skill_prelight"
local TriggerSelection = require "packages.qiao.pkg.qiao_mode.rules.trigger_selection"
local SkillButtons = require "packages.qiao.pkg.qiao_mode.rules.skill_buttons"
local SkillStatus = require "packages.qiao.pkg.qiao_mode.skill_status"
local SkillSources = require "packages.qiao.pkg.qiao_mode.rules.skill_sources"
local SkillSourceLabels = require "packages.qiao.pkg.qiao_mode.rules.skill_source_labels"
local Han = require "packages.qiao.pkg.qiao_generals.util.zhen_shi_lord_han"
local Ci = require "packages.qiao.pkg.qiao_generals.util.jin_ci"
local Deck = require "packages.qiao.pkg.qiao_generals.util.jin_deck"
local Adaptation = require "packages.qiao.pkg.qiao_mode.rules.adaptation"
local Ascension = require "packages.qiao.pkg.qiao_mode.rules.ascension"
local Cards = require "packages.qiao.pkg.qiao_mode.rules.cards"
local FaqRules = require "packages.qiao.pkg.qiao_mode.rules.faq_core_rules"
local OnlyAs = require "packages.qiao.pkg.qiao_mode.rules.only_as"
local Ban = require "packages.qiao.pkg.qiao_mode.rules.faction_ban"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local Versions = require "packages.qiao.pkg.qiao_mode.rules.general_versions"
local MountDistance = require "packages.qiao.pkg.qiao_cards.mount_distance"
local Retinues = require "packages.qiao.pkg.qiao_generals.util.retinue_instances"
local Commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
local LtkUI = require "packages.freekill-core.ltk.client.util"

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

local function activeSelectionSkill(request)
  if not Modes.inRoom(request.room) or request.sub_selection_flag
    or not TriggerSelection.applies(request.skill_name, request.extra_data) then return end
  local skill = Fk.skills[request.skill_name]
  if skill:isInstanceOf(ActiveSkill) then return skill end
end

local function canReplaceTarget(request)
  local skill = activeSelectionSkill(request)
  return skill ~= nil and skill:getMaxTargetNum(request.player) == 1
end

local function skillTargetRequest(base, name)
  local request = base:subclass(name)

  function request:targetValidity(pid)
    if RemovedTargets.inMode(self.room)
      and RemovedTargets.isRemoved(self.room:getPlayerById(pid)) then return false end
    if self.selected_targets and #self.selected_targets > 0 and canReplaceTarget(self) then
      -- 目标上限为一时，以替换后的空列表判断候选，保留技能原有的目标筛选。
      local previous = self.selected_targets
      self.selected_targets = {}
      local ok, valid = pcall(base.targetValidity, self, pid)
      self.selected_targets = previous
      if not ok then error(valid, 0) end
      return valid
    end
    return checkCommanderCost(self, base.targetValidity, function() return base.targetValidity(self, pid) end)
  end

  function request:selectCard(cid, data)
    local skill = activeSelectionSkill(self)
    if data.selected and skill and skill:getMaxCardNum(self.player) == 0 then return end
    return base.selectCard(self, cid, data)
  end

  function request:selectTarget(pid, data)
    if data.selected and canReplaceTarget(self) then
      if table.contains(self.selected_targets, pid) or not self:targetValidity(pid) then return end
      self.selected_targets = {}
      self.scene:unselectAllTargets()
    end
    return base.selectTarget(self, pid, data)
  end

  return request
end

local QiaoPlayCard = skillTargetRequest(ReqPlayCard, "QiaoPlayCard")
-- 锁定本体按 class.name 识别「使用牌」请求，例如禁止用牌的界面提示。
local QiaoUseCard = skillTargetRequest(ReqUseCard, ReqUseCard.name)
local QiaoActiveSkill = skillTargetRequest(ReqActiveSkill, "QiaoActiveSkill")

local function usesTriggerSelection(request)
  return Modes.inRoom(request.room) and not request.sub_selection_flag
    and TriggerSelection.applies(request.skill_name, request.extra_data, request.cancelable)
end

local function uniqueItem(items, valid)
  local found
  for id, item in pairs(items) do
    if item.enabled and valid(id) then
      if found ~= nil then return nil end
      found = id
    end
  end
  return found
end

local function selectUniqueTarget(request, skill, user)
  if #request.selected_targets ~= 0 or skill:getMinTargetNum(user) ~= 1 then return false end
  local id = uniqueItem(request.scene:getAllItems("Photo"), function(id) return request:targetValidity(id) end)
  if id == nil then return false end
  request:selectTarget(id, { selected = true })
  return true
end

local function withoutAutoTarget(data)
  if type(data) ~= "table" or not data.autoTarget then return data end
  data = table.simpleClone(data)
  data.autoTarget = false
  return data
end

function QiaoActiveSkill:selectUniqueCandidates()
  local skill = Fk.skills[self.skill_name]
  local function selectCard()
    if #self.pendings ~= 0 or skill:getMinCardNum(self.player) ~= 1 then return end
    local id = uniqueItem(self.scene:getAllItems("CardItem"), function(id) return self:cardValidity(id) end)
    if id ~= nil then
      self:selectCard(id, { selected = true })
      self:initiateTargets()
      return true
    end
  end

  local cardSelected = selectCard()
  local card = self:getUsingCard()
  local user = self.player
  if card and self.extra_data and self.extra_data.fix_user then
    user = self.room:getPlayerById(self.extra_data.fix_user) or user
  end
  local targetSkill = card and card:getSkill(user) or skill
  if selectUniqueTarget(self, targetSkill, user) then
    selectCard()
    return true
  end
  return cardSelected
end

function QiaoActiveSkill:refreshAfterUniqueSelection()
  -- Refresh only after an actual automatic selection. View-as interactions
  -- send incremental UI data, so a redundant refresh can discard new entries.
  if self:selectUniqueCandidates() then
    self:refreshInteraction()
    self:updateButtons()
    self:updatePrompt()
  end
end

function QiaoActiveSkill:setup(ignoreInteraction, data)
  if not usesTriggerSelection(self) then return ReqActiveSkill.setup(self, ignoreInteraction, data) end
  ReqActiveSkill.setup(self, ignoreInteraction)
  self:refreshAfterUniqueSelection()
end

function QiaoActiveSkill:update(elemType, id, action, data)
  if not usesTriggerSelection(self) then return ReqActiveSkill.update(self, elemType, id, action, data) end
  if elemType == "Button" and id == "OK" and not self:feasible() then return false end
  local result = ReqActiveSkill.update(self, elemType, id, action, withoutAutoTarget(data))
  if elemType == "Interaction" or ((elemType == "CardItem" or elemType == "Photo") and data.selected) then
    self:refreshAfterUniqueSelection()
  end
  return result
end

local function usesTriggerCard(request)
  return Modes.inRoom(request.room) and request.extra_data and request.extra_data.qiao_trigger_use
end

function QiaoUseCard:selectTriggerTarget()
  local card = self:getUsingCard()
  if card then
    selectUniqueTarget(self, card:getSkill(self.player), self.player)
    self:updateButtons()
    self:updatePrompt()
  end
end

function QiaoUseCard:setup()
  ReqUseCard.setup(self)
  if not usesTriggerCard(self) then return end
  for _, item in pairs(self.scene:getAllItems("SkillButton")) do
    if item.enabled then return end
  end
  local id = uniqueItem(self.scene:getAllItems("CardItem"), function(id) return self:cardValidity(id) end)
  if id ~= nil and #(Fk:getCardById(id).special_skills or {}) == 0 then
    self:selectCard(id, { selected = true })
    self:initiateTargets()
    self:selectTriggerTarget()
  end
end

function QiaoUseCard:update(elemType, id, action, data)
  if not usesTriggerCard(self) or self.sub_selection_flag then
    return ReqUseCard.update(self, elemType, id, action, data)
  end
  if elemType == "Button" and id == "OK" and not self:feasible() then return false end
  local result = ReqUseCard.update(self, elemType, id, action, withoutAutoTarget(data))
  if elemType == "CardItem" and data.selected and not self.sub_selection_flag then self:selectTriggerTarget() end
  return result
end

--- virtual_viewas 的候选牌名可用性要按当前请求的 extra_data 复核。
--- 上游刷新只调用 canUseOrResponseInCurrent(card)，正常出杀后再由仁德等
--- 视为使用【杀】时 bypass_times 未进入次数判断，候选【杀】因此被置灰。
--- 只在本模式的 virtual_viewas 请求上补 extra_data；服务端 choices 仍是
--- 候选上限，canUse 仍保留客户端已知的禁止使用判断，其他请求沿用原行为。
function QiaoActiveSkill:refreshInteraction()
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

local QiaoClient = BaseClient:subclass("QiaoClient")

local hiddenGeneralMarks = { __heg_general = true, __heg_deputy = true }

local function canViewOwnHidden(client, playerId)
  return not client.observing and not client.replaying and Self and Self.id == playerId
end

function QiaoClient:ownHiddenGenerals(playerId)
  if not canViewOwnHidden(self, playerId) then return false end
  local main = Self.general == "anjiang" and Self:getMark("__heg_general")
  local deputy = Self.deputyGeneral == "anjiang" and Self:getMark("__heg_deputy")
  main = Fk.generals[main] and main or false
  deputy = Fk.generals[deputy] and deputy or false
  return (main or deputy) and { main, deputy } or false
end

function QiaoClient:playerDetailSkills(playerId)
  local player = self:getPlayerById(playerId)
  if not player then return {} end
  local own = canViewOwnHidden(self, playerId)
  local public = player.qiaoPublicDetailSkills or Util.DummyTable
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
  return skills
end

function QiaoClient:playerDetailData(playerId)
  local player = self:getPlayerById(playerId)
  return { skills = self:playerDetailSkills(playerId),
    commanders = player and player:getTableMark(Commander.DESCRIPTION_MARK) or {} }
end

-- Observer clients can receive a second, private skill notification. Record
-- the public source separately because the native client merges both lists.
function QiaoClient:addSkill(data)
  if not data[3] then
    local player = self:getPlayerById(data[1])
    player.qiaoPublicDetailSkills = player.qiaoPublicDetailSkills or {}
    player.qiaoPublicDetailSkills[data[2]] = true
  end
  BaseClient.addSkill(self, data)
end

function QiaoClient:loseSkill(data)
  if not data[3] then
    local player = self:getPlayerById(data[1])
    if player.qiaoPublicDetailSkills then player.qiaoPublicDetailSkills[data[2]] = nil end
  end
  BaseClient.loseSkill(self, data)
end

function QiaoClient:handleSetPlayerMark(data)
  BaseClient.handleSetPlayerMark(self, data)
  if SkillStatus.watches(data[2]) or data[2] == Han.MARK then
    self:notifyUI("QiaoSkillStatusChanged", {})
  end
  if data[2] == Commander.DESCRIPTION_MARK then self:notifyUI("QiaoPlayerDetailSkillsChanged", {}) end
  if hiddenGeneralMarks[data[2]] and Self and data[1] == Self.id then
    self:notifyUI("QiaoOwnHiddenGeneralsChanged", {})
  end
end

function QiaoClient:sendDataToUI(data)
  BaseClient.sendDataToUI(self, data)
  for _, player in ipairs(self.players) do
    player.qiaoPublicDetailSkills = {}
    for _, skill in ipairs(player.player_skills) do player.qiaoPublicDetailSkills[skill.name] = true end
  end
  self:notifyUI("QiaoSkillStatusChanged", {})
  self:notifyUI("QiaoGuestFactionsChanged", {})
  self:notifyUI("QiaoOwnHiddenGeneralsChanged", {})
  self:notifyUI("QiaoDiscardChanged", {})
  self:notifyUI("QiaoSelectionFinished", {})
  self:notifyUI("QiaoNewGame", {})
end

function QiaoClient:skillStates(playerId)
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

function QiaoPlayCard:edictHolder()
  local player = self.player
  local banner = Fk.skills[Han.BANNER]
  if self.finished or not Modes.inRoom(self.room) or player.phase ~= Player.Play
    or not player:hasSkill(banner) or not banner:isEffectable(player) then return end
  return Han.availableHolder(self.room, player)
end

function QiaoPlayCard:skillButtonValidity(name)
  if name == Han.BANNER and Modes.inRoom(self.room) then
    return not self.sub_selection_flag and self:edictHolder() ~= nil
  end
  if exhaustedActiveSkill(self, name) then return false end
  return ReqPlayCard.skillButtonValidity(self, name)
end

function QiaoPlayCard:feasible()
  if self.skill_name and exhaustedActiveSkill(self, self.skill_name) then
    return false
  end
  return checkCommanderCost(self, ReqPlayCard.targetValidity, function() return ReqPlayCard.feasible(self) end)
end

function QiaoUseCard:feasible()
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

function QiaoPlayCard:edictPanelState(holderId)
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

function QiaoPlayCard:cardValidity(id)
  if self.edictSelection then
    local holder = self:edictHolder()
    if not holder or holder.id ~= self.edictSelection or exhaustedActiveSkill(self, Han.BANNER) then
      return false
    end
  end
  return ReqPlayCard.cardValidity(self, id)
end

function QiaoPlayCard:setSkillPrompt(skill, selectedCards)
  if self.edictSelection and skill.name == Han.BANNER and exhaustedActiveSkill(self, Han.BANNER) then
    return self:setPrompt("#qiao__han001_zhaoshu-placed")
  end
  return ReqPlayCard.setSkillPrompt(self, skill, selectedCards)
end

function QiaoPlayCard:updateButtons()
  ReqPlayCard.updateButtons(self)
  if self.edictSelection then self.scene:update("Button", "OK", { enabled = false }) end
end

function QiaoPlayCard:closeEdictSelection()
  self.edictSelection = nil
  if self.skill_name == Han.BANNER then
    self:selectSkill(Han.BANNER, { selected = false })
  end
end

function QiaoPlayCard:doCancelButton()
  if self.edictSelection then return self:closeEdictSelection() end
  return ReqPlayCard.doCancelButton(self)
end

function QiaoPlayCard:updateEdict(holderId, action)
  if self.finished then return false end
  local state = self:edictPanelState(holderId)
  if action == "open" and state.canOpen then
    if not ClientInstance or ClientInstance.observing or ClientInstance.replaying then return false end
    self.edictSelection = holderId
    self:selectSkill(Han.BANNER, { selected = true })
    ClientInstance:notifyUI("QiaoOpenEdict", { holderId })
  elseif action == "cancel" and self.edictSelection == holderId then
    -- Opening and closing the pile only change this request's selection.
    self:closeEdictSelection()
  elseif (action == "place" and state.canPlace) or (action == "take" and state.canTake) then
    if action == "take" then
      self:closeEdictSelection()
      self:selectSkill(Han.CONSUME, { selected = true })
    end
    self.edictSelection = nil
    ReqPlayCard.update(self, "Button", "OK", action, {})
    return true
  end
  return false
end

function QiaoPlayCard:update(elemType, id, action, data)
  if elemType == "QiaoEdict" then return self:updateEdict(id, action) end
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
      qiao_wild_count = capacity < Versions.MIN_WILD_PLAYERS,
      [FaqRules.seatLuckSetting] = capacity < FaqRules.BONUS_LUCK_MIN_PLAYERS,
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

function QiaoClient:syncStartRoster(data)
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
  self:notifyUI("QiaoNewGame", {})
end

function QiaoClient:initialize(client)
  BaseClient.initialize(self, client)
  installRoomSummary()
  self.lockedPairing = nil
  self:addCallback("QiaoStartRoster", self.syncStartRoster)
  self:addRequestHandler("PlayCard", QiaoPlayCard)
  self:addRequestHandler("AskForUseCard", QiaoUseCard)
  self:addRequestHandler("AskForResponseCard", require "packages.qiao.pkg.qiao_mode.response_card")
  self:addRequestHandler("AskForUseActiveSkill", QiaoActiveSkill)
end

function QiaoClient:startGame()
  BaseClient.startGame(self)
  self:notifyUI("QiaoNewGame", {})
end

function QiaoClient:playCard(data)
  self.qiaoCiActions = type(data) == "table" and data.qiaoCiActions or nil
  return BaseClient.playCard(self, data)
end

function QiaoClient:getSettings(key)
  if key == "enableFreeAssign" and Modes.isLocked(BaseClient.getSettings(self, "gameMode")) then
    return false
  end
  return BaseClient.getSettings(self, key)
end

function QiaoClient:edictPanelState(holderId)
  local request = self.current_request_handler
  if not self.observing and not self.replaying and request and request:isInstanceOf(QiaoPlayCard) then
    return request:edictPanelState(holderId)
  end
  return {}
end

function QiaoClient:ciCardsForDisplay(holderId)
  local holder = self:getPlayerById(holderId)
  return holder and holder:getMark(Ci.MARK) ~= 0 and Ci.cards(holder) or false
end

function QiaoClient:edictCountForDisplay(holderId)
  local holder = self:getPlayerById(holderId)
  if not holder or holder.dead or holder:getMark(Han.MARK) == 0 then return false end
  return Han.count(holder)
end

function QiaoClient:edictCardsForDisplay(holderId)
  if self:edictCountForDisplay(holderId) == false then return false end
  return table.filter(self:getPlayerById(holderId):getPile(Han.PILE), function(id) return Self:cardVisible(id) end)
end

function QiaoClient:handleSetBanner(data)
  BaseClient.handleSetBanner(self, data)
  -- The base client forwards only visible (@) banners to QML.
  if data[1] == Han.TRICK_BANNER then
    self:notifyUI("QiaoPileActionChanged", {})
  end
  if data[1] == SkillStatus.tianshuLast then
    self:notifyUI("QiaoSkillStatusChanged", {})
  end
  if data[1] == "all_kingdoms" then
    self:notifyUI("QiaoGuestFactionsChanged", {})
  end
  if data[1] == "qiao_discard_before_turn" then
    self:notifyUI("QiaoDiscardChanged", {})
  end
  if data[1] == "qiao_selection_finished" or data[1] == "RoundCount" then
    self:notifyUI("QiaoSelectionFinished", {})
  end
end

function QiaoClient:showSelectionSeats()
  return self.settings ~= nil and (Modes.isLocked(self:getSettings("gameMode"))
    or self:getBanner("qiao_selection_finished") == true or (self:getBanner("RoundCount") or 0) > 0)
end

function QiaoClient:guestIllustrationsEnabled()
  return self.settings ~= nil and Modes.inRoom(self) and Guest.replacementEnabled(self)
end

function QiaoClient:guestCardFactions()
  local allowed = self:getBanner("all_kingdoms")
  if not self:guestIllustrationsEnabled() or not allowed then return {} end
  return Guest.replacementFactionsForDisplay(allowed)
end

--- 牌面势力字与阴阳鱼只按本局可用势力绘制，不受客将插画开关影响。
function QiaoClient:displayCardFactions()
  local allowed = self:getBanner("all_kingdoms")
  if type(allowed) ~= "table" or #allowed == 0 then return {} end
  local result = {}
  local replacement = Guest.replacementEnabled(self)
  for name in pairs(Fk.generals) do
    local display = Guest.resolvedFactions(Guest.resolve(name, allowed, replacement))
    if display ~= nil then result[name] = display end
  end
  return result
end

function QiaoClient:guessableKingdoms()
  local allowed = self:getBanner("all_kingdoms")
  if type(allowed) ~= "table" or #allowed == 0 then return {} end
  local result = { "unknown" }
  for _, kingdom in ipairs(allowed) do
    if Ban.isKnown(kingdom) then table.insertIfNeed(result, kingdom) end
  end
  table.insert(result, "wild")
  return result
end

-- 读取客户端同步的实体弃牌堆。桌面动画消失时，这些牌可能仍在堆中。
function QiaoClient:discardCardsForDisplay()
  local cards = {}
  local lordEquipment = Fk.packages.qiao_cards.qiao.lordEquipment
  local beforeTurn = self:getBanner("qiao_discard_before_turn")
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
function QiaoClient:cardDisplayMarks(id)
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
    and Self and Self:hasShownSkill("qiao__skill_wu054_2")
    and table.contains(Self:getCardIds(Player.Hand), id) then
    local viewCard = Fk:getCardById(id)
    if viewCard and viewCard.color == Card.Red then
      table.insert(marks, { k = Cards.ALLIANCE_PUBLIC, v = 1 })
    end
  end
  return marks
end

function QiaoClient:setCardMark(data)
  BaseClient.setCardMark(self, data)
  if data[2]:startsWith("@") and self:getCardArea(data[1]) == Card.DiscardPile then
    self:notifyUI("QiaoDiscardChanged", {})
  end
end

function QiaoClient:handleShuffleDrawPile(data)
  BaseClient.handleShuffleDrawPile(self, data)
  if Modes.inRoom(self) then self:notifyUI("QiaoDiscardChanged", {}) end
end

function QiaoClient:handleChangeCardArea(data)
  BaseClient.handleChangeCardArea(self, data)
  if Modes.inRoom(self) then self:notifyUI("QiaoDiscardChanged", {}) end
end

function QiaoClient:mountDistanceLabels()
  return MountDistance.labels(self.players)
end

-- ClientBase.serialize assumes the concrete class is a direct Client subclass and
-- forwards to `self.class.super`.  For this extension subclass that would call
-- back into ClientBase.serialize and recurse; forward to the base room method.
function QiaoClient:serialize()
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

local function isQiaoMode()
  local room = Fk:currentRoom()
  if room == nil or type(room.getSettings) ~= "function" then return false end
  return Modes.inRoom(room)
end

function QiaoClient:addCardUseHistory(data)
  BaseClient.addCardUseHistory(self, data)
  if isQiaoMode() then
    self:notifyUI("QiaoSkillStatusChanged", {})
  end
end

function QiaoClient:setCardUseHistory(data)
  BaseClient.setCardUseHistory(self, data)
  if isQiaoMode() then
    self:notifyUI("QiaoSkillStatusChanged", {})
  end
end

function QiaoClient:handleSetCurrent(data)
  BaseClient.handleSetCurrent(self, data)
  if isQiaoMode() then
    self:notifyUI("QiaoSkillStatusChanged", {})
  end
end

local getTargetTip = LtkUI.getTargetTip
function LtkUI:getTargetTip(id)
  local tips = getTargetTip(self, id)
  local client = ClientInstance
  local handler = client and client.current_request_handler
  if not handler or not isQiaoMode() or client.observing or client.replaying
    or not handler:isInstanceOf(ReqActiveSkill)
    or handler:isInstanceOf(ReqResponseCard) and not handler:isInstanceOf(ReqUseCard) then return tips end

  local player = handler.player
  local fixedUser = handler.extra_data and handler.extra_data.fix_user
  if fixedUser and fixedUser ~= player.id then return tips end
  local photo = handler.scene:getAllItems("Photo")[id]
  if not photo or not (photo.enabled or photo.selected) then return tips end
  local room = Fk:currentRoom()
  local target, card = room:getPlayerById(id), handler:getUsingCard()
  if not card or not RemovedTargets.isPresent(target) then return tips end

  tips = type(tips) == "table" and tips or {}
  local seen = {}
  for _, tip in ipairs(tips) do seen[tip.content] = true end
  local function appendFrom(owner, metadata)
    for _, skill in ipairs(owner:getAllSkills()) do
      local skeleton = skill:getSkeleton()
      local check = skeleton and skeleton[metadata]
      if check and owner:hasSkill(skill) and check(owner, target, card, room, player) then
        local label = Fk:translate("qiao_can_trigger_on_target"):gsub("%%arg", function()
          return Fk:translate(skeleton.name)
        end)
        if not seen[label] then
          seen[label] = true
          table.insert(tips, { content = label, type = "warning", qiaoPreview = true })
        end
      end
    end
  end
  appendFrom(player, "qiaoTargetPreview")
  for _, owner in ipairs(room:getPresentPlayers()) do
    if owner ~= player then appendFrom(owner, "qiaoTargetPreviewFromOthers") end
  end
  return tips
end

Fk:loadTranslationTable { qiao_can_trigger_on_target = "可%arg" }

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
  if isQiaoMode() and handler and not handler.skill_name and handler:isInstanceOf(ReqResponseCard) then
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
  if filterCard and isQiaoMode() and Fk:currentRoom():getCardArea(id) == Card.PlayerHand then
    local card = Fk:getCardById(id)
    if card and card.skillName == "qiao__skill_wu011_2" then
      local printed = Fk:getCardById(id, true)
      data.suit, data.color = printed:getSuitString(), printed:getColorString()
    end
  end
  return data
end

local getSameGenerals = LtkUI.getSameGenerals
function LtkUI:getSameGenerals(name)
  local names = getSameGenerals(self, name)
  local room = Fk:currentRoom()
  local pairing = room and room.lockedPairing
  if pairing then
    return table.filter(names, function(alternative) return pairing[alternative] ~= nil end)
  end
  return names
end

function QiaoClient:virtualCardPicture(name)
  local formal = "qiao__" .. name
  if Fk.all_card_types[formal] and Fk.all_card_types[formal].package.extensionName == "qiao" then
    return formal
  end
  return name
end

function QiaoClient:canPrelightSkill(skillName)
  return SkillPrelight.canPrelight(skillName)
end

function QiaoClient:skillButtonLabel(skillName, label, prelight)
  return SkillButtons.label(Fk.skills[skillName], label, prelight, Self)
end

--- 脚注/虚拟牌提示的纯文本化：只覆盖 nocolor == true 的调用，继承
--- setCardNote 与 showVirtualCard 两条通知路径，不另写重复的脚注流程。
function QiaoClient:parseMsg(msg, nocolor, visible_data)
  local text = BaseClient.parseMsg(self, msg, nocolor, visible_data)
  if nocolor == true and isQiaoMode() then
    return stripRichText(text)
  end
  return text
end

function QiaoClient:notifyUI(command, data)
  if self.settings and Modes.isLocked(self:getSettings("gameMode")) then
    if command == "CustomDialog" then
      local model = data.component and data.component.model
      local extra = model and model.prop and model.prop.extraData
      self.lockedPairing = extra and extra.locked and extra.pairing or nil
    elseif command == "CancelRequest" or command == "GameStart" or command == "GameOver"
      or command == "ChangeSelf" then
      self.lockedPairing = nil
    end
  end
  if command == "SetPlayerMark" and SkillStatus.watches(data[2]) and isQiaoMode() then
    return
  end
  if command == "SetPlayerMark" and data[2] == Ci.MARK and isQiaoMode() then
    -- Both live updates and the rejoin snapshot take this path. The room's
    -- picture-mark row owns the button, so omit the default text mark.
    return BaseClient.notifyUI(self, "QiaoCiChanged", { data[1] })
  end
  if command == "AskForChoices" and data[8] and not data[7]
    and data[3][1] == 1 and data[3][2] == 1 and isQiaoMode() then
    -- Keep the server request and its AI strategy. Let the room choose where to display it.
    return BaseClient.notifyUI(self, "QiaoSingleChoice", data)
  end
  if command == "AskForOptions" and data[5] == "qiao__skill_am_wei077_2" and isQiaoMode() then
    -- Keep the native AskForOptions reply format and route only its presentation to a popup.
    return BaseClient.notifyUI(self, "CustomDialog", {
      component = {
        url = "packages/qiao/pkg/qiao_mode/qml/ShanzhuanChoiceBox.qml",
        prop = { choices = data[1], allChoices = data[2], prompt = data[6] },
      },
    })
  end
  if (command == "AddSkill" or command == "LoseSkill") and data[3]
    and isQiaoMode() and not SkillPrelight.canPrelight(data[2]) then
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
  if command == "SetPlayerMark" and data[2] == Retinues.PUBLIC_MARK and isQiaoMode() then
    return
  end
  if command == "Ltk.SkillInvoked" and isQiaoMode() then
    data = stripRichText(data)
  end
  if command == "CustomDialog" and data.component
    and (data.component.url == "packages/utility/qml/ChooseGeneralsAndChoiceBox.qml"
      or data.component.url == "packages/hegemony/qml/KnownBothBox.qml")
    and isQiaoMode() then
    data = table.simpleClone(data)
    data.component = table.simpleClone(data.component)
    data.component.url = "packages/qiao/pkg/qiao_mode/qml/QiaoGeneralChoiceBox.qml"
    if data.component.model
      and data.component.model.url == "packages/utility/qml/models/ChooseGeneralsAndChoiceModel.qml" then
      data.component.model = table.simpleClone(data.component.model)
      data.component.model.url = "packages/qiao/pkg/qiao_mode/qml/QiaoGeneralChoicesModel.qml"
    end
  end
  -- RoomModel registers MoveCards in its own Component.onCompleted. Route
  -- live moves and reconnect snapshots to the Han-Jin room's separate callback.
  local uiCommand = command
  if command == "MoveCards" and self.settings and Modes.inRoom(self) then
    uiCommand = "QiaoMoveCards"
  end
  BaseClient.notifyUI(self, uiCommand, data)
  local textMark = command == "SetPlayerMark" and data[2]:startsWith("@") and not data[2]:startsWith("@!")
  local rangeChanged = command == "PropertyUpdate"
    and (data[2] == "kingdom" or data[2] == "dead" or data[2] == "phase")
  if (textMark or rangeChanged) and isQiaoMode() then
    -- A native mark can be updated in place, and attack range can depend on another seat.
    BaseClient.notifyUI(self, "QiaoSkillStatusChanged", {})
  end
  if (command == "AddSkill" or command == "LoseSkill") and isQiaoMode() then
    BaseClient.notifyUI(self, "QiaoPlayerDetailSkillsChanged", {})
    if SkillStatus.watchesSkill(data[2]) then BaseClient.notifyUI(self, "QiaoSkillStatusChanged", {}) end
  end
  if command == "ChangeSelf" and isQiaoMode() then
    BaseClient.notifyUI(self, "QiaoRefreshPrelightButtons", {})
    BaseClient.notifyUI(self, "QiaoOwnHiddenGeneralsChanged", {})
    BaseClient.notifyUI(self, "QiaoPlayerDetailSkillsChanged", {})
    BaseClient.notifyUI(self, "QiaoSkillStatusChanged", {})
  end
  if pileActionUpdates[command] and isQiaoMode() then
    BaseClient.notifyUI(self, "QiaoPileActionChanged", {})
  end
end

return QiaoClient
