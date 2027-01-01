local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local RemovedTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local CardTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local ViewAsSkill = require "ltk.core.skill_type.view_as"

local M = {}

local function withState(request, state, check)
  local saved = {}
  for key, value in pairs(state) do
    saved[key] = request[key]
    request[key] = value
  end
  local ok, result = pcall(check)
  for key in pairs(state) do request[key] = saved[key] end
  if not ok then error(result, 0) end
  return result
end

local function cardBounds(request, skill)
  if request.sub_selection_flag then
    if not skill or skill.subCardFilter == ViewAsSkill.subCardFilter or not skill.subCardFilter then return 1, 1 end
    return 1, #request.sub_cards
  end
  if request.selected_card or not skill then return 0, 0 end
  local player = request.player
  local extra = request.extra_data
  if skill.name == "virtual_viewas" then
    if #extra.subcards > 0 then return 0, 0 end
    return table.unpack(extra.card_filter.n)
  end
  local min, max = skill:getMinCardNum(player), skill:getMaxCardNum(player)
  if skill:isInstanceOf(ViewAsSkill) and skill.filterPattern then
    local choice = skill.interaction and skill.interaction.data
    local pattern = skill:filterPattern(player, type(choice) == "string" and choice or nil, request.pendings)
    if pattern and not pattern.subcards then return pattern.min_num or min, pattern.max_num or max end
  end
  return min or 0, type(max) == "table" and max[2] or max or 0
end

local function usingCard(request, skill)
  if not (skill and skill:isInstanceOf(ActiveSkill)) then return request:getUsingCard() end
end

local function cardUser(request)
  local fixedUser = request.extra_data and request.extra_data.fix_user
  return fixedUser and request.room:getPlayerById(fixedUser) or request.player
end

local function targetBounds(request, skill, response)
  if response then return 0, 0 end
  local card = usingCard(request, skill)
  local player = request.player
  if card then
    player = cardUser(request)
    if card.is_passive then return 0, 0 end
    skill = card:getSkill(player)
    if skill:getMinTargetNum(player) == 0 and card:getFixedTargets(player, request.extra_data) then
      return 0, 0
    end
  end
  if not skill then return 0, 0 end
  return skill:getMinTargetNum(player) or 0, skill:getMaxTargetNum(player, card) or 0
end

local function validTargetList(request, targets, allows)
  local prefix = {}
  return withState(request, { selected_targets = prefix }, function()
    for _, id in ipairs(targets) do
      if table.contains(prefix, id) or not allows(request, id) then return false end
      table.insert(prefix, id)
    end
    return true
  end)
end

local function cardTargetValidity(request, id, targetValidity)
  local card = usingCard(request, Fk.skills[request.skill_name])
  if not card or card.is_passive then return targetValidity(request, id) end

  local target = request.room:getPlayerById(id)
  if not RemovedTargets.isPresent(target) then return false end
  local user, selected, extra = cardUser(request), request.selected_targets, request.extra_data
  if not ExtraTargets.meetsIntrinsicTargetRequirements(user, card, target)
    or user:isProhibited(target, card) or not CardTargets.selectionTargetAllowed(id, selected, extra) then
    return false
  end
  local policy = CardTargets.activePolicy(request.room, user, card)
  if policy and policy.fixed_targets and id ~= policy.fixed_targets[#selected + 1] then return false end
  local fixed = card:getFixedTargets(user, extra)
  if fixed and (card:getSkill(user):getMinTargetNum(user) == 0 or not table.contains(fixed, target)) then
    return false
  end
  local context = CardTargets.targetFilterContext(selected, extra)
  if context ~= extra then
    return withState(request, { extra_data = context }, function() return targetValidity(request, id) end)
  end
  return targetValidity(request, id)
end

local function cardTargetsFeasible(request, card, allows)
  local user, ids, extra = cardUser(request), request.selected_targets, request.extra_data
  local policy = CardTargets.activePolicy(request.room, user, card)
  if policy and policy.fixed_targets and #ids ~= #policy.fixed_targets then return false end
  if not validTargetList(request, ids, allows) then return false end

  if card:getFixedTargets(user, extra) then
    if #ids == 0 and not (policy or extra and (extra.fix_targets or extra.exclusive_targets
      or extra.must_targets or extra.include_targets)) then return true end
    local expected = table.map(card:getAvailableTargets(user, extra), Util.IdMapper)
    if #expected == 0 then return false end
    if #ids == 0 then
      ids = expected
    elseif #ids ~= #expected or not table.every(ids, function(id) return table.contains(expected, id) end) then
      return false
    end
  end
  return CardTargets.selectionRequirementsMet(ids, extra)
end

local function directOption(request)
  local item = request.scene:getAllItems("Interaction")["1"]
  if item and item.spec.type == "optionbox" and item.spec.direct_send then return item end
end

local function canContinue(request)
  if request:feasible() then return true end
  local skill = Fk.skills[request.skill_name]
  local item = directOption(request)
  -- Option-only view-as effects use the native direct-send list to determine
  -- which choices can be submitted from the current selection.
  return skill and skill:isInstanceOf(ViewAsSkill) and not request:getUsingCard()
    and item and table.contains(item.refresh_data or item.spec.options, skill.interaction.data)
end

local function selectionMissing(request, options)
  if request.finished or request:feasible() then return 0, 0 end

  local skill = Fk.skills[request.skill_name]
  local minCards = cardBounds(request, skill)
  local cards = request.sub_selection_flag and request.sub_pendings or request.pendings
  local targets = request.selected_targets
  local skeleton = skill and skill:getSkeleton()
  if not request.sub_selection_flag and skeleton and skeleton.ziqiaoSelectionCardMinimum then
    minCards = skeleton.ziqiaoSelectionCardMinimum(request.player, targets)
  end
  if options.cardRequest and not (skill or request.selected_card) then minCards = 1 end
  local missingCards = math.max(0, (minCards or 0) - #(cards or {}))

  local minTargets, maxTargets = targetBounds(request, skill, options.response)
  local card = usingCard(request, skill)
  if skill and (skill.name == "ziqiao__skill_jin011_1"
    or skill.name == "ex__choose_skill" and request.extra_data and request.extra_data.equal) then
    missingCards = math.max(missingCards, #targets - #(cards or {}))
    minTargets = math.max(minTargets, #(cards or {}))
  end
  if maxTargets > 0 and card then
    local extra = request.extra_data
    local policy = CardTargets.activePolicy(request.room, cardUser(request), card)
    minTargets = math.max(minTargets, #(extra and extra.must_targets or {}),
      #(policy and policy.fixed_targets or {}), extra and extra.include_targets and 1 or 0)
  end
  local missingTargets = math.max(0, minTargets - #targets)
  -- Some cards require a second role only after the first role is identified.
  if card and #targets > 0 and #targets < maxTargets and missingTargets == 0
    and missingCards == 0 and table.find(request.room.alive_players, function(player)
      return not table.contains(targets, player.id) and request:targetValidity(player.id)
    end) then
    missingTargets = 1
  end
  return missingCards, missingTargets
end

local function requiredCandidate(request, element, missing, tried)
  if missing <= 0 then return end
  local ids = {}
  for id, item in pairs(request.scene:getAllItems(element)) do
    if item.enabled and not item.selected then
      table.insert(ids, id)
      if #ids > missing then return end
    end
  end
  table.sort(ids)
  return table.find(ids, function(id) return not tried[id] end)
end

function M.install(class, options)
  local setup, update, updateButtons = class.setup, class.update, class.updateButtons
  local selectSkill, selectCard, selectTarget = class.selectSkill, class.selectCard, class.selectTarget
  local cardValidity, targetValidity, feasible = class.cardValidity, class.targetValidity, class.feasible

  local function selectRequired(request)
    if request.ziqiaoSelectingRequired or not Modes.inRoom(request.room) then return end
    request.ziqiaoSelectingRequired = true
    local triedCards, triedTargets = {}, {}
    while not request.finished do
      local missingCards, missingTargets = selectionMissing(request, options)
      local card = requiredCandidate(request, "CardItem", missingCards, triedCards)
      if card then
        triedCards[card] = true
        update(request, "CardItem", card, "click", { selected = true })
      else
        local target = requiredCandidate(request, "Photo", missingTargets, triedTargets)
        if not target then break end
        triedTargets[target] = true
        update(request, "Photo", target, "click", { selected = true })
      end
    end
    request.ziqiaoSelectingRequired = nil
  end

  local function allowsTarget(request, id)
    if options.response then return targetValidity(request, id) end
    return cardTargetValidity(request, id, targetValidity)
  end

  function class:feasible()
    if not feasible(self) then return false end
    if not options.response and Modes.inRoom(self.room) then
      local card = usingCard(self, Fk.skills[self.skill_name])
      if card and not card.is_passive then return cardTargetsFeasible(self, card, allowsTarget) end
    end
    return true
  end

  function class:setup(ignoreInteraction, data)
    if not Modes.inRoom(self.room) then return setup(self, ignoreInteraction, data) end
    local firstSetup = not self.ziqiaoSelectionSetup
    local result = setup(self, ignoreInteraction)
    self.ziqiaoSelectionSetup = true
    if firstSetup or self.sub_selection_flag then selectRequired(self) end
    return result
  end

  function class:updateButtons()
    updateButtons(self)
    if self.change and Modes.inRoom(self.room) then
      local cards, targets = selectionMissing(self, options)
      self.change.ziqiaoSelectionMissing = { cards, targets }
    end
  end

  function class:cardValidity(id)
    if Modes.inRoom(self.room) and self.pendings and not self.selected_card then
      local skill = Fk.skills[self.skill_name]
      local _, max = cardBounds(self, skill)
      if skill and max == 0 then return false end
      if max == 1 and #self.pendings > 0 then
        return withState(self, { pendings = {}, sub_pendings = {} }, function() return cardValidity(self, id) end)
      end
    end
    return cardValidity(self, id)
  end

  function class:targetValidity(id)
    if Modes.inRoom(self.room) then
      if RemovedTargets.isRemoved(self.room:getPlayerById(id)) then return false end
      if self.selected_targets and #self.selected_targets > 0 then
        local _, max = targetBounds(self, Fk.skills[self.skill_name], options.response)
        if max == 1 then
          return withState(self, { selected_targets = {} }, function() return allowsTarget(self, id) end)
        end
      end
      return allowsTarget(self, id)
    end
    return targetValidity(self, id)
  end

  function class:selectCard(id, data)
    if Modes.inRoom(self.room) and data.selected and not self.selected_card and self.pendings then
      local skill = Fk.skills[self.skill_name]
      if skill then
        local _, max = cardBounds(self, skill)
        if max == 0 or table.contains(self.pendings, id) then return end
        if max == 1 and #self.pendings > 0 then
          if not self:cardValidity(id) then return end
          self.pendings, self.sub_pendings = {}, {}
          self.scene:unselectAllCards()
        end
      end
    end
    return selectCard(self, id, data)
  end

  function class:selectTarget(id, data)
    if Modes.inRoom(self.room) and data.selected then
      if table.contains(self.selected_targets, id) or not self:targetValidity(id) then return end
      local _, max = targetBounds(self, Fk.skills[self.skill_name], options.response)
      if max == 1 and #self.selected_targets > 0 then
        self.selected_targets = {}
        self.scene:unselectAllTargets()
      end
    end
    return selectTarget(self, id, data)
  end

  if selectSkill then
    function class:selectSkill(name, data)
      local result = selectSkill(self, name, data)
      if data.selected then selectRequired(self) end
      return result
    end
  end

  function class:update(element, id, action, data)
    if not Modes.inRoom(self.room) then return update(self, element, id, action, data) end
    if element == "Button" and id == "OK" and not canContinue(self) then
      self:updateButtons()
      return false
    end
    if element == "CardItem" or element == "Photo" then
      local item = self.scene:getAllItems(element)[id]
      if not item or (data.selected and not item.enabled and not item.selected) then return false end
    end
    if type(data) == "table" and data.autoTarget then
      data = table.simpleClone(data)
      data.autoTarget = false
    end
    local result = update(self, element, id, action, data)
    if element == "Interaction" and action == "finish" and #self.selected_targets > 0 and directOption(self) then
      local _, max = targetBounds(self, Fk.skills[self.skill_name], options.response)
      if max == 0 then
        self.selected_targets = {}
        self.scene:unselectAllTargets()
        self:updateUnselectedTargets()
        self:refreshInteraction()
        self:updateButtons()
        self:updatePrompt()
      end
    end
    if element == "SpecialSkills" or (element == "Interaction" and action ~= "finish")
      or ((element == "CardItem" or element == "Photo") and data.selected) then
      selectRequired(self)
    end
    return result
  end
end

return M
