-- JIN035 任恺 · 朋争
-- 出牌阶段限一次，你可以将一张锦囊牌当【勠力同心】使用，
-- 然后若你以此法横置，你可以对一名未横置的角色造成1点伤害。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin035_2",
}
skill.ziqiaoImplemented = true

local function makeFightTogether(id)
  local card = Fk:cloneCard("ziqiao__fight_together")
  card:addSubcard(id)
  card.skillName = skill.name
  return card
end

local function isTrickInHand(player, id)
  if not table.contains(player:getCardIds("h"), id) then return false end
  local card = Fk:getCardById(id)
  return card ~= nil and card.type == Card.TypeTrick
end

skill:addEffect("active", {
  anim_type = "offensive",
  prompt = "#ziqiao__skill_jin035_2-prompt",
  max_phase_use_time = 1,
  card_num = 1,
  card_filter = function(self, player, to_select, selected)
    return #selected == 0 and isTrickInHand(player, to_select)
  end,
  target_filter = function(self, player, to_select, selected, selected_cards)
    if #selected_cards ~= 1 then return false end
    local card = makeFightTogether(selected_cards[1])
    return card.skill:targetFilter(player, to_select, selected, selected_cards, card)
  end,
  feasible = function(self, player, targets, cards)
    if #cards ~= 1 then return false end
    local card = makeFightTogether(cards[1])
    return not player:prohibitUse(card) and card.skill:feasible(player, targets, cards, card)
  end,
  can_use = function(self, player)
    if player:usedSkillTimes(skill.name, Player.HistoryPhase) > 0 then return false end
    return table.find(player:getCardIds("h"), function(id)
      if not isTrickInHand(player, id) then return false end
      local card = makeFightTogether(id)
      return not player:prohibitUse(card) and player:canUse(card)
    end) ~= nil
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local id = effect.cards and effect.cards[1]
    if not SP.present(player) or not id or not isTrickInHand(player, id) then return end
    local wasChained = player.chained
    local card = makeFightTogether(id)
    room:useCard {
      from = player,
      tos = effect.tos or {},
      card = card,
    }
    if not wasChained and SP.present(player) and player.chained then
      local targets = table.filter(room:getPresentPlayers(), function(p)
        return not p.chained
      end)
      if #targets == 0 then return end
      local chosen = room:askToChoosePlayers(player, {
        targets = targets,
        min_num = 1,
        max_num = 1,
        skill_name = skill.name,
        cancelable = true,
        prompt = "#ziqiao__skill_jin035_2-damage",
        extra_data = { ziqiao_ai_target_effect = { kind = "damage" } },
      })
      local to = chosen and chosen[1]
      if to and SP.present(to) then
        room:damage {
          from = player,
          to = to,
          damage = 1,
          skillName = skill.name,
        }
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin035_2-prompt"] = "朋争：将一张锦囊牌当【勠力同心】使用，若你因此横置则可对一名未横置角色造成1点伤害",
  ["#ziqiao__skill_jin035_2-damage"] = "朋争：你可以对一名未横置的角色造成1点伤害",
}

return skill
