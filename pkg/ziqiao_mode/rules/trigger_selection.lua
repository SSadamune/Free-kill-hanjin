local Control = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.server_control"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local M = {}
local otherSelectionSources = {
  fire_attack_skill = true,
  ["#double_swords_skill"] = true,
  ["#ziqiao_adaptation_rule"] = true,
}

-- The engine initially gives every trigger in a skeleton the skeleton's label.
-- Room rules can register distinct labels while keeping their native choice IDs.
function M.addNamedTrigger(skeleton, event, label, spec)
  skeleton:addEffect(event, spec)
  Fk:addPostLoadFunc(function()
    for index, effect in ipairs(skeleton.effect_spec_list) do
      if effect[3] == spec then
        Fk:loadTranslationTable { [skeleton.effects[index].name] = label }
        return
      end
    end
  end)
end

-- 空 ID 列表序列化后会丢失限制。0 是虚拟牌的 ID，手牌、装备和代弃实体牌均不匹配。
function M.cardPattern(ids)
  return tostring(Exppattern { id = #ids > 0 and ids or { 0 } })
end

function M.confirm(room, player)
  local frame = room.ziqiaoTriggerSelection
  if frame and frame.player == player and room.current_cost_skill == frame.skill then
    frame.confirmed = true
  end
end

-- These effects have a yes/no cost and can accept the order choice as their invocation.
function M.allowOrderInvoke(skeleton)
  skeleton.extra.ziqiaoOrderInvoke = true
end

function M.askOrderInvoke(player, params)
  local room = player.room
  local frame = M.currentCost(player)
  params.ziqiao_private = frame and player:isFakeSkill(frame.skill)
  local accepted = frame and frame.orderAccepted or room:askToSkillInvoke(player, params)
  if accepted then M.confirm(room, player) end
  return accepted
end

local function orderedChoices(room, player, params)
  local groups, options = {}, {}
  local hidden, canCancel = false, true
  for index, choice in ipairs(params.choices) do
    local fields = choice:split(":")
    local multiple = fields[1] == "#skill_muti_trigger"
    local name = multiple and fields[#fields - 1] or choice
    local skill = Fk.skills[name]
    local skeleton = skill:getSkeleton()
    local label = Fk:translate(name)
    local group = groups[label] or { first = index, count = 0 }
    groups[label] = group
    group.count = group.count + 1
    hidden = hidden or player:isFakeSkill(skill)
    canCancel = canCancel and skeleton ~= nil and skeleton.extra.ziqiaoOrderInvoke == true
    table.insert(options, { raw = choice, name = name, root = skeleton and skeleton.name or name,
      group = group, index = index, times = multiple and fields[#fields] or nil })
  end
  if not table.find(options, function(option) return option.group.count > 1 end) then return end

  local main, deputy = Exchange.actualGeneral(player, false), Exchange.actualGeneral(player, true)
  for _, option in ipairs(options) do
    option.display = option.raw
    if option.group.count > 1 then
      local card = Exchange.skillOwner(player, option.root)
      local key = card and "#ziqiao_trigger_card" or "#ziqiao_trigger_player"
      if option.times then key = key .. "_times" end
      option.display = key .. ":::" .. option.name .. ":" .. (card or player.seat)
        .. (option.times and ":" .. option.times or "")
      option.position = card == main and 1 or card == deputy and 2 or 3
    end
  end
  if canCancel then
    table.sort(options, function(a, b)
      if a.group ~= b.group then return a.group.first < b.group.first end
      if a.position ~= b.position then return a.position < b.position end
      return a.index < b.index
    end)
  end
  local choices, byChoice = {}, {}
  for _, option in ipairs(options) do
    table.insert(choices, option.display)
    byChoice[option.display] = option
  end
  if canCancel then table.insert(choices, "Cancel") end
  local request = Request:new(player, "AskForChoices")
  request.focus_text = hidden and "" or params.skill_name
  request.focus_players = hidden and room.alive_players or nil
  request:setData(player, { choices, choices, { 1, 1 }, canCancel, params.skill_name, params.prompt, false, true })
  local reply = request:getResult(player)
  local selected = type(reply) == "table" and #reply == 1 and byChoice[reply[1]]
  if not selected and Control.isRobot(player) then
    return options[1].raw
  end
  if canCancel then
    local nextOption = selected or options[1]
    room.ziqiaoOrderSelection = { player = player, name = nextOption.name, cancelled = not selected, options = options }
  end
  return (selected or options[1]).raw
end

-- Native single-choice requests display every option and submit on the click.
-- Keep the visible list even when only one option is available, so the engine
-- cannot auto-return it and disabled alternatives are still explained.
function M.askOption(room, player, params)
  -- 可取消的选项栏可只显示禁用项，避免通过是否发出请求暴露手牌。
  if #params.choices == 0 and not (params.buttons and params.cancelable ~= false
    and params.all_choices and #params.all_choices > 0) then return end
  local choices = table.simpleClone(params.choices)
  local all = table.simpleClone(params.all_choices or params.choices)
  local cancelable = params.cancelable ~= false
  local choice
  if params.buttons then
    -- The option bar has its own Cancel button and returns an empty reply on cancellation.
    choice = room:askToOptions(player, {
      options = choices, all_options = all, cancelable = cancelable,
      skill_name = params.skill_name, prompt = params.prompt,
      min_num = 1, max_num = 1, single = true,
    })[1]
  else
    choice = room:askToChoice(player, {
      choices = choices, all_choices = all, detailed = params.detailed, cancelable = cancelable,
      skill_name = params.skill_name, prompt = params.prompt,
    })
  end
  if choice == "Cancel" or not table.contains(params.choices, choice) then return end
  M.confirm(room, player)
  return choice
end

-- For small sets, each permitted combination can itself be chosen in one click.
-- The order of the members follows the original option order.
function M.optionSets(all, available, max)
  local choices, allChoices, sets = {}, {}, {}
  local function add(members)
    local label
    if #members == 1 then
      label = members[1]
    elseif #members == 2 then
      label = "ziqiao_option_pair:::" .. table.concat(members, ":")
    else
      label = "ziqiao_option_triple:::" .. table.concat(members, ":")
    end
    sets[label] = members
    table.insert(allChoices, label)
    if table.every(members, function(choice) return table.contains(available, choice) end) then
      table.insert(choices, label)
    end
  end
  for _, option in ipairs(all) do add({ option }) end
  if max >= 2 then
    for i, first in ipairs(all) do
      for j = i + 1, #all do add({ first, all[j] }) end
    end
  end
  if max >= 3 then
    for i, first in ipairs(all) do
      for j = i + 1, #all do
        for k = j + 1, #all do add({ first, all[j], all[k] }) end
      end
    end
  end
  return choices, allChoices, sets
end

function M.optionButtons(skeleton, options)
  skeleton.ziqiaoDirectOptions = options
  return function(self, player)
    local available, all = options(player)
    return UI.OptionBox { options = available, all_options = all, direct_send = true }
  end
end

function M.validDirectOption(skill, player, reply)
  local skeleton = skill and skill:getSkeleton()
  local options = skeleton and skeleton.ziqiaoDirectOptions
  if options == nil then return true end
  local available = options(player)
  return table.contains(available, reply.interaction_data)
    and #(reply.card.subcards or {}) == 0 and #(reply.targets or {}) == 0
end

Fk:loadTranslationTable {
  ["ziqiao_option_pair"] = "%arg＋%arg2",
  ["ziqiao_option_triple"] = "%arg＋%arg2＋%arg3",
  ["#ziqiao_trigger_card"] = "%arg（%arg2）",
  ["#ziqiao_trigger_player"] = "%arg（%arg2号位玩家）",
  ["#ziqiao_trigger_card_times"] = "%arg（%arg2）×%arg3",
  ["#ziqiao_trigger_player_times"] = "%arg（%arg2号位玩家）×%arg3",
}

-- The native selector already enforces its own cardinality and eligibility.
-- Use it for cancellable HanJin selections, including auxiliary skill requests.
function M.applies(name, extra, cancelable)
  local source = extra and extra.skillName or name
  local skill = Fk.skills[name]
  return cancelable ~= false and type(source) == "string"
    and (source:startsWith("ziqiao__") or source:startsWith("#ziqiao__") or otherSelectionSources[source])
    and skill ~= nil and not skill.immediate_sub
    and (skill:isInstanceOf(ActiveSkill) or name == "virtual_viewas")
end

local installed = false

-- Server-side facts for a pending invocation. Keep them off the wire.
function M.currentCost(player)
  local room = player.room
  local frame = room.ziqiaoTriggerSelection
  if frame and frame.player == player and frame.skill == room.current_cost_skill then
    return frame
  end
end

function M.install(room)
  if room.ziqiaoTriggerSelectionInstalled then return end
  room.ziqiaoTriggerSelectionInstalled = true

  if not installed then
    local TriggerSkill = require "ltk.core.skill_type.trigger"
    local doCost = TriggerSkill.doCost
    function TriggerSkill:doCost(event, target, player, data)
      local current = player.room
      if not Modes.inRoom(current) then return doCost(self, event, target, player, data) end
      local previous = current.ziqiaoTriggerSelection
      local previousCost = current.current_cost_skill
      local order = current.ziqiaoOrderSelection
      local accepted
      if order and order.player == player and order.name == self.name then
        current.ziqiaoOrderSelection = nil
        if order.cancelled then
          for _, option in ipairs(order.options) do event.invoked_times[option.name] = -1 end
        end
        if order.cancelled or not self:triggerable(event, target, player, data) then
          event:setSkillData(self, "cancel_cost", true)
          return
        end
        accepted = true
      end
      current.ziqiaoTriggerSelection = { skill = self, player = player, event = event, target = target, data = data,
        orderAccepted = accepted }
      local ok, result = pcall(doCost, self, event, target, player, data)
      current.ziqiaoTriggerSelection = previous
      if (previous and previousCost == previous.skill) or not ok then
        current.current_cost_skill = previousCost
      end
      if not ok then error(result, 0) end
      return result
    end
    installed = true
  end

  local askChoice = room.askToChoice
  function room:askToChoice(player, params)
    if params.skill_name == "trigger" and params.prompt == "#choose-trigger" and #params.choices > 1 then
      local choice = orderedChoices(self, player, params)
      if choice then return choice end
    end
    return askChoice(self, player, params)
  end

  local askUseCard = room.askToUseCard
  function room:askToUseCard(player, params)
    local frame = self.ziqiaoTriggerSelection
    local use = askUseCard(self, player, params)
    if use and frame and frame.player == player and self.current_cost_skill == frame.skill
      and params.extra_data and params.extra_data.ziqiao_trigger_use then
      frame.confirmed = true
    end
    return use
  end

  local askActive = room.askToUseActiveSkill
  function room:askToUseActiveSkill(player, params)
    local frame = self.ziqiaoTriggerSelection
    local success, result = askActive(self, player, params)
    if success and frame and frame.player == player
      and self.current_cost_skill == frame.skill
      and M.applies(params.skill_name, params.extra_data, params.cancelable) then
      frame.confirmed = true
    end
    return success, result
  end

  local askInvoke = room.askToSkillInvoke
  function room:askToSkillInvoke(player, params)
    local frame = M.currentCost(player)
    -- TriggerSkill adds a second reveal confirmation for fast fake-skill costs.
    -- A confirmed selector already represents an explicit invocation.
    if frame and frame.confirmed and frame.player == player and self.current_cost_skill == frame.skill
      and params.skill_name == frame.skill.name and params.prompt == nil then
      return true
    end
    local accepted
    if params.ziqiao_private then
      local request = Request:new(player, "AskForSkillInvoke")
      request.focus_text = ""
      request.focus_players = self.alive_players
      request.receive_decode = false
      request:setData(player, { params.skill_name, params.prompt })
      accepted = request:getResult(player) ~= ""
    else
      accepted = askInvoke(self, player, params)
    end
    if accepted and frame and Control.isRobot(player) then
      local skill = Fk.skills[params.skill_name]
      if skill and skill:getSkeleton() == frame.skill:getSkeleton() then M.confirm(self, player) end
    end
    return accepted
  end
end

return M
