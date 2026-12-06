local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local RemovedTargets = require "packages.qiao.pkg.qiao_mode.rules.removed_targets"
local CardTargets = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"
local ExtraTargets = require "packages.qiao.pkg.qiao_mode.rules.extra_targets"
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
    if skill.subCardFilter == ViewAsSkill.subCardFilter or not skill.subCardFilter then return 1, 1 end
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

local function pendingChoice(request, skill, minCards)
  if not skill or not skill.interaction or skill.interaction.data ~= nil then return false end
  if skill.name == "virtual_viewas" then return minCards > 0 end
  return directOption(request) ~= nil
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

local function cardIds(request)
  local items = request.scene:getAllItems("CardItem")
  local shown = request.change and request.change.visible_cards
  if not shown or #shown == 0 then shown = request.visible_pile end
  if shown and #shown > 0 then return table.filter(shown, function(id) return items[id] ~= nil end) end

  local ids, other = {}, {}
  for _, id in ipairs(request.player:getCardIds("h")) do
    if items[id] then table.insert(ids, id) end
  end
  for id in pairs(items) do
    if not table.contains(ids, id) then table.insert(other, id) end
  end
  table.sort(other)
  table.insertTable(ids, other)
  return ids
end

local function physicalCardState(request, card)
  local state = { selected_card = card }
  -- This is the same default use method chosen by ReqResponseCard:selectCard.
  for _, name in ipairs(card.special_skills or {}) do
    local skill = Fk.skills[name]
    if skill:isInstanceOf(ViewAsSkill) and table.contains(request.player:getHandlyIds(), card.id)
      and skill:enabledAtResponse(request.player, true) then
      state.skill_name = name
      state.pendings = Card:getIdList(card)
      break
    end
  end
  return state
end

local function preselection(request, skill, response, plainCard, edited)
  local cards = table.simpleClone(request.pendings or {})
  local targets = table.simpleClone(request.selected_targets)
  local subCards = table.simpleClone(request.sub_pendings or {})
  local availableCards, availableTargets = cardIds(request), request.scene:getAllItems("Photo")
  local minCards, maxCards = cardBounds(request, skill)
  if edited == "CardItem" then maxCards = #cards end
  if skill and skill.name == "#qiao__command_world_choice" and skill.interaction.data == nil then minCards = 1 end
  if minCards > #availableCards then return end
  if skill and (skill.name == "choose_cards_skill" or skill.name == "discard_skill") and #cards == 0 then
    -- These filters use only the candidate and the count. Reject insufficient
    -- requests without searching permutations of the same set of cards.
    availableCards = table.filter(availableCards, function(id) return request:cardValidity(id) end)
    if #availableCards < minCards then return end
  end
  local optionStep = pendingChoice(request, skill, minCards)
  local extra = request.extra_data
  local equal = skill and (skill.name == "ex__choose_skill" and extra and extra.equal
    or skill.name == "qiao__skill_jin011_1")
  local custom = skill and (skill:isInstanceOf(ViewAsSkill) or skill.feasible ~= ActiveSkill.feasible)
  local function validCards()
    local prefix, subPrefix = {}, {}
    return withState(request, { pendings = prefix, sub_pendings = subPrefix }, function()
      for index, id in ipairs(cards) do
        if not request:cardValidity(id) then return false end
        table.insert(prefix, id)
        subPrefix[index] = subCards[index]
      end
      return true
    end)
  end

  -- Probe the live filters on temporary selections. The scene changes only after
  -- a complete combination is found, including pairs with a restricted second target.
  local mayExtend
  local function search(extraSlots)
    local minTargets, maxTargets = targetBounds(request, skill, response)
    if edited == "Photo" then maxTargets = #targets end
    local needCards, needTargets = minCards, minTargets
    if equal then needCards, needTargets = math.max(needCards, #targets), math.max(needTargets, #cards) end
    if #cards >= needCards and #targets >= needTargets
      and (optionStep or request:feasible()) and validCards()
      and validTargetList(request, targets, request.targetValidity) then return true end

    local function addCard(slots)
      for _, id in ipairs(availableCards) do
        if not table.contains(cards, id) and request:cardValidity(id) then
          table.insert(cards, id)
          if request.sub_selection_flag then
            subCards[#cards] = table.find(request.sub_cards, function(card) return card.virt_id == id or card.id == id end)
          end
          if search(slots) then return true end
          subCards[#cards] = nil
          table.remove(cards)
        end
      end
    end

    if #cards < maxCards and #cards < needCards and addCard(extraSlots) then return true end
    local targetSlots = #targets < needTargets and extraSlots or extraSlots - 1
    if #targets < maxTargets then
      for _, player in ipairs(request.room.alive_players) do
        local id = player.id
        if availableTargets[id] and not table.contains(targets, id) and request:targetValidity(id) then
          if targetSlots >= 0 then
            table.insert(targets, id)
            if search(targetSlots) then return true end
            table.remove(targets)
          else
            mayExtend = true
            break
          end
        end
      end
    end
    if #cards >= needCards and #cards < maxCards then
      if extraSlots > 0 then return addCard(extraSlots - 1) end
      for _, id in ipairs(availableCards) do
        if not table.contains(cards, id) and request:cardValidity(id) then
          mayExtend = true
          break
        end
      end
    end
    return false
  end

  return withState(request, { pendings = cards, selected_targets = targets, sub_pendings = subCards }, function()
    -- Native fixed-card/target selectors stop at their declared minima. Custom
    -- feasibility may require another object (for example an exact point sum).
    local function findSelection()
      local slots = 0
      local dynamic = custom or request.selected_card ~= nil
      repeat
        mayExtend = false
        if search(slots) then return { cards = cards, targets = targets, subCards = subCards } end
        slots = slots + 1
      until not dynamic or not mayExtend
    end
    if not plainCard then return findSelection() end
    for _, id in ipairs(availableCards) do
      if request:cardValidity(id) then
        local card = Fk:getCardById(id)
        local selection = withState(request, physicalCardState(request, card), findSelection)
        if selection then
          selection.card = id
          return selection
        end
      end
    end
  end)
end

local function fill(request, response, plainCard, edited)
  if not Modes.inRoom(request.room) or request.finished or request:feasible() then return end
  local skill = Fk.skills[request.skill_name]
  if not (plainCard or skill or request.selected_card) then return end
  local selection = preselection(request, skill, response, plainCard, edited)
  if not selection then return end
  if selection.card then request:selectCard(selection.card, { selected = true }) end
  if not request.selected_card then request.pendings = selection.cards end
  request.sub_pendings = selection.subCards
  request.selected_targets = selection.targets
  local scene = request.scene
  for id in pairs(scene:getAllItems("Photo")) do
    scene:update("Photo", id, { selected = table.contains(selection.targets, id) })
  end
  if not request.selected_card then
    for id in pairs(scene:getAllItems("CardItem")) do
      scene:update("CardItem", id, { selected = table.contains(selection.cards, id) })
    end
  end
  request:updateUnselectedCards()
  request:updateUnselectedTargets()
  request:refreshInteraction()
  request:updateButtons()
  request:updatePrompt()
end

function M.install(class, options)
  local setup, update = class.setup, class.update
  local selectSkill, selectCard, selectTarget = class.selectSkill, class.selectCard, class.selectTarget
  local cardValidity, targetValidity, feasible = class.cardValidity, class.targetValidity, class.feasible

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
    local inRoom = Modes.inRoom(self.room)
    local initial = not self.qiaoSelectionSetup
    local result = setup(self, ignoreInteraction, not inRoom and data or nil)
    self.qiaoSelectionSetup = true
    if inRoom and (initial or self.skill_name or self.sub_selection_flag) then
      fill(self, options.response, initial and options.cardRequest and not self.skill_name)
    end
    return result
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
      if data.selected then fill(self, options.response) end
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
      fill(self, options.response, false, element)
    end
    return result
  end
end

return M
