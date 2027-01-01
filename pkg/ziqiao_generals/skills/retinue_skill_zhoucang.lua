local skill = fk.CreateSkill {
  name = "ziqiao__retinue_skill_zhoucang",
}
skill.ziqiaoImplemented = true

local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"
local areas = { Card.DiscardPile, Card.Processing }

local function triggerEach(self, event, target, player, data)
  if #R.instancesForSkill(player, skill.name) == 0 then
    return self:doCost(event, target, player, data)
  end
  return R.triggerEach(self, event, target, player, data)
end

Fk:loadTranslationTable {
  ["ziqiao__retinue_skill_zhoucang"] = "周仓",
  [":ziqiao__retinue_skill_zhoucang"] = "当你使用【杀】后，你可以将此【杀】或目标角色使用的【闪】交给另一名其他角色，若其以此法获得红色牌，其可以对你攻击范围内的一名角色使用一张【杀】。",
  ["#ziqiao__retinue_skill_zhoucang-give"] = "周仓：选择本次的【杀】或【闪】及收牌角色",
  ["#ziqiao__retinue_skill_zhoucang-use"] = "周仓：是否对你攻击范围内的一名角色使用【杀】？",
  ["#ziqiao__retinue_skill_zhoucang-kind"] = "周仓：选择要交给其他角色的牌或标记",
  ["#ziqiao__retinue_skill_zhoucang-recipient"] = "周仓：选择获得殿后标记的角色",
  ["ziqiao_zhoucang_materials"] = "【杀】或【闪】的实体牌",
  ["ziqiao_zhoucang_mark_slash"] = "【杀】对应的殿后标记",
  ["ziqiao_zhoucang_mark_jink"] = "【闪】对应的殿后标记",
}

skill:addEffect(fk.CardUseFinished, {
  anim_type = "support",
  on_trigger = triggerEach,
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
      and data.card ~= nil and data.card.trueName == "slash"
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local ids, groups, marks, choices = {}, {}, {}, {}
    local function addCard(card)
      if MarkCards.availableMark(room, card) then
        local key = "ziqiao_zhoucang_mark_" .. card.trueName
        if not marks[key] then
          table.insert(choices, key)
          marks[key] = card
        end
        return
      end
      for _, id in ipairs(MarkCards.materials(room, card, { areas = areas, historical = card ~= data.card })) do
        if groups[id] == nil then
          table.insert(ids, id)
          groups[id] = card
        end
      end
    end
    addCard(data.card)
    for _, card in ipairs(data.cardsResponded or {}) do
      if card.trueName == "jink" then addCard(card) end
    end
    if #ids > 0 then table.insert(choices, "ziqiao_zhoucang_materials") end
    if #choices == 0 then return false end
    local targets = {}
    for _, p in ipairs(room:getPresentPlayers()) do
      if p ~= player and not table.contains(data.tos, p) and not p:isRemoved() then
        table.insert(targets, p)
      end
    end
    if #targets == 0 then return false end
    local choice = choices[1]
    if #choices > 1 then
      table.insert(choices, "Cancel")
      choice = room:askToChoice(player, {
        choices = choices, skill_name = skill.name, prompt = "#ziqiao__retinue_skill_zhoucang-kind",
      })
    end
    if marks[choice] then
      local tos = room:askToChoosePlayers(player, {
        targets = targets, min_num = 1, max_num = 1, cancelable = true,
        skill_name = skill.name, prompt = "#ziqiao__retinue_skill_zhoucang-recipient",
      })
      if #tos ~= 1 or not table.contains(targets, tos[1]) then return false end
      event:setCostData(self, { card = marks[choice], to = tos[1] })
      return true
    end
    if choice ~= "ziqiao_zhoucang_materials" then return false end
    local tos, cards = room:askToChooseCardsAndPlayers(player, {
      min_num = 1,
      max_num = 1,
      min_card_num = 1,
      max_card_num = 1,
      targets = targets,
      expand_pile = ids,
      pattern = tostring(Exppattern { id = ids }),
      skill_name = skill.name,
      prompt = "#ziqiao__retinue_skill_zhoucang-give",
      cancelable = true,
    })
    if #tos ~= 1 or #cards ~= 1 or not table.contains(targets, tos[1]) or groups[cards[1]] == nil then
      return false
    end
    event:setCostData(self, { card = groups[cards[1]], to = tos[1] })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self)
    local to = cost.to
    local obtained, cards = MarkCards.obtain(room, to, cost.card, {
      areas = areas, historical = cost.card ~= data.card, reason = fk.ReasonGive, proposer = player,
    })
    if not obtained or to.dead or not table.find(cards, function(id)
      return room:getCardOwner(id) == to and Fk:getCardById(id).color == Card.Red
    end) then return end
    local policy = C.explicit({ other_roles = true, in_attack_range_of = player.id },
      { min_targets = 1, max_targets = 1 })
    local use = C.askToUseCard(room, to, {
      names = C.concreteNames("slash"),
      pattern = "slash",
      skill_name = skill.name,
      prompt = "#ziqiao__retinue_skill_zhoucang-use",
      cancelable = true,
      policy = policy,
      extra_data = { ziqiao_trigger_use = true },
    })
    if use == nil or use.card == nil then return end
    C.useCard(room, to, use, policy)
  end,
})

return skill
