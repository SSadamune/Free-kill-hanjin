-- QUN094 刘璋 · 徇仁
-- 每回合限一次，当你需要于回合外使用或打出任意一种基本牌时，
-- 你可以将两张牌交给一名其他角色，然后视为使用或打出之。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun094_2",
}
skill.ziqiaoImplemented = true

local BASE_BASICS = { "ziqiao__slash", "ziqiao__jink", "ziqiao__peach", "ziqiao__analeptic" }
local ELEM_SLASHES = { "ziqiao__fire__slash", "ziqiao__thunder__slash", "ziqiao__ice__slash" }

local function useTargetsFor(room, player, card, data)
  if card.trueName == "jink" then
    return {}, true
  end
  local extra = data and data.extraData or {}
  if type(extra.fix_targets) == "table" and #extra.fix_targets > 0 then
    local fixed = {}
    for _, pid in ipairs(extra.fix_targets) do
      local t = room:getPlayerById(pid)
      if t and not t.dead and not t:isRemoved() and not player:isProhibited(t, card) then
        table.insert(fixed, t)
      end
    end
    return fixed, #fixed > 0
  end
  if type(extra.must_targets) == "table" and #extra.must_targets > 0 then
    local must = {}
    for _, pid in ipairs(extra.must_targets) do
      local t = room:getPlayerById(pid)
      if t and SP.present(t) and player:canUseTo(card, t, { bypass_times = true, bypass_distances = extra.bypass_distances }) then
        table.insert(must, t)
      end
    end
    return must, #must > 0
  end
  local fixed = card:getFixedTargets(player, extra)
  if fixed ~= nil then
    local legal = table.filter(fixed, function(t)
      return t and not t.dead and not t:isRemoved() and not player:isProhibited(t, card)
    end)
    return legal, #legal > 0
  end
  local candidates = table.filter(room:getPresentPlayers(), function(t)
    return player:canUseTo(card, t, { bypass_times = true, bypass_distances = extra.bypass_distances })
  end)
  return candidates, #candidates > 0
end

local function matchedBasics(room, player, data, isUse)
  if data == nil or data.result ~= nil or not data.pattern or data.pattern == "" then
    return {}
  end
  local pat = Exppattern:Parse(data.pattern)
  local options = {}
  local function checkName(name)
    local c = Fk:cloneCard(name)
    c.skillName = skill.name
    if not pat:match(c) then return end
    if isUse then
      if player:prohibitUse(c) then return end
      local _, ok = useTargetsFor(room, player, c, data)
      if not ok then return end
    else
      if player:prohibitResponse(c) then return end
    end
    table.insert(options, name)
  end
  for _, name in ipairs(BASE_BASICS) do
    checkName(name)
  end
  if not table.contains(options, "ziqiao__slash") then
    for _, name in ipairs(ELEM_SLASHES) do
      checkName(name)
    end
  end
  return options
end

local function addXunrenTiming(timing, isUse)
  skill:addEffect(timing, {
    anim_type = "defensive",
    can_trigger = function(self, event, target, player, data)
      if target ~= player or not player:hasSkill(skill.name) or not SP.present(player) then
        return false
      end
      local room = player.room
      if player.phase ~= Player.NotActive or room.current == player then return false end
      if player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then return false end
      if #player:getCardIds("he") < 2 then return false end
      local others = room:getOtherPlayers(player, false)
      if #others == 0 then return false end
      return #matchedBasics(room, player, data, isUse) > 0
    end,
    on_cost = function(self, event, target, player, data)
      local room = player.room
      local others = room:getOtherPlayers(player, false)
      if #others == 0 or #player:getCardIds("he") < 2 then return false end
      local tos, cards = room:askToChooseCardsAndPlayers(player, {
        min_num = 1,
        max_num = 1,
        min_card_num = 2,
        max_card_num = 2,
        targets = others,
        pattern = ".",
        skill_name = skill.name,
        cancelable = true,
        prompt = "#ziqiao__skill_qun094_2-give",
      })
      if tos and tos[1] and cards and #cards == 2 then
        event:setCostData(self, { to = tos[1], cards = cards })
        return true
      end
      return false
    end,
    on_use = function(self, event, target, player, data)
      local room = player.room
      local cost = event:getCostData(self) or {}
      local receiver, cards = cost.to, cost.cards
      if not receiver or not cards or #cards ~= 2 then return end
      room:obtainCard(receiver, cards, false, fk.ReasonGive, player, skill.name)
      local options = matchedBasics(room, player, data, isUse)
      if #options == 0 then return end
      local chosenName = options[1]
      if #options > 1 then
        chosenName = room:askToChoice(player, {
          choices = options,
          skill_name = skill.name,
          cancelable = false,
          prompt = "#ziqiao__skill_qun094_2-card",
        })
      end
      local virt = Fk:cloneCard(chosenName)
      virt.skillName = skill.name
      if not isUse then
        data.result = {
          from = player,
          card = virt,
          responseToEvent = data.eventData,
        }
        return true
      end
      local candidates = useTargetsFor(room, player, virt, data)
      local tos = {}
      if virt.trueName == "jink" then
        tos = {}
      elseif data.extraData and type(data.extraData.fix_targets) == "table" and #data.extraData.fix_targets > 0 then
        tos = { candidates[1] }
      elseif virt:getFixedTargets(player, data.extraData) ~= nil then
        tos = candidates
      elseif #candidates == 1 then
        tos = { candidates[1] }
      elseif #candidates > 1 then
        local picked = room:askToChoosePlayers(player, {
          min_num = 1,
          max_num = 1,
          targets = candidates,
          skill_name = skill.name,
          cancelable = false,
          prompt = "#ziqiao__skill_qun094_2-target:::" .. virt:toLogString(),
        })
        tos = (picked and #picked > 0) and picked or { candidates[1] }
      end
      data.result = {
        from = player,
        card = virt,
        tos = tos,
        responseToEvent = data.eventData,
      }
      return true
    end,
  })
end

addXunrenTiming(fk.AskForCardUse, true)
addXunrenTiming(fk.AskForCardResponse, false)

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun094_2-give"] = "徇仁：选择两张牌交给一名其他角色，视为使用或打出所需基本牌",
  ["#ziqiao__skill_qun094_2-card"] = "徇仁：选择视为使用或打出的基本牌",
  ["#ziqiao__skill_qun094_2-target"] = "徇仁：选择 %arg 的目标",
}

return skill
