local H = require "packages.hegemony.util"
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_wu081_2", max_turn_use_time = 1 }

local function eligible(player, other)
  return player ~= other and Present.isPresent(other) and not other:isNude() and H.compareKingdomWith(player, other)
end

local function available(player)
  return player:hasSkill(skill.name) and player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
    and table.find(Fk:currentRoom():getPresentPlayers(), function(to) return eligible(player, to) end) ~= nil
end

local function request(room, player)
  local others = room:getPresentPlayers()
  room:sortByAction(others)
  for _, to in ipairs(others) do
    if not Present.isPresent(player) then break end
    if eligible(player, to) then
      local id = room:askToCards(to, {
        min_num = 1, max_num = 1, include_equip = true, cancelable = true, skill_name = skill.name,
        prompt = "#ziqiao-huiling-give::" .. player.id,
      })[1]
      if id and table.contains(to:getCardIds("he"), id) then
        room:moveCardTo(id, Card.PlayerHand, player, fk.ReasonGive, skill.name, nil, false, to)
      end
    end
  end
end

skill:addEffect("active", {
  card_num = 0, target_num = 0, prompt = "#ziqiao-huiling",
  card_filter = Util.FalseFunc, target_filter = Util.FalseFunc,
  can_use = function(self, player) return player.phase == Player.Play and available(player) end,
  on_use = function(self, room, effect) request(room, effect.from) end,
})

local function ask(self, event, target, player)
  return player.room:askToSkillInvoke(player, { skill_name = skill.name, prompt = "#ziqiao-huiling" })
end

local function collect(self, event, target, player)
  request(player.room, player)
end

skill:addEffect(fk.AskForCardUse, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return target == player and not data.result and available(player)
  end,
  on_cost = ask,
  on_use = collect,
})

-- 锦囊的无懈窗口直接发起多人竞答。须在引擎筛选应答者前交牌，
-- 才能按新的手牌数复核〖冲虚〗，也能使用刚刚取得的【无懈可击】。
skill:addEffect(fk.PreCardEffect, {
  anim_type = "support", priority = -1,
  can_trigger = function(self, event, target, player, data)
    if not data or not data.card or data.card.type ~= Card.TypeTrick or data.isCancellOut or data.offsetFunc
      or not Present.isPresent(player) or not available(player) or data:isNullified()
      or data:isDisresponsive(player) or data:isUnoffsetable(player)
      or table.contains(data.prohibitedCardNames or {}, "nullification") then return false end
    local card = Fk:cloneCard("nullification")
    card:setVSPattern(nil, nil, ".")
    return not player:prohibitUse(card)
  end,
  on_cost = ask,
  on_use = collect,
})

Fk:loadTranslationTable {
  ["#ziqiao-huiling"] = "汇灵：你可以令其他同势力角色依次选择是否交给你一张牌",
  ["#ziqiao-huiling-give"] = "汇灵：你可以交给 %dest 一张牌",
}
return skill
