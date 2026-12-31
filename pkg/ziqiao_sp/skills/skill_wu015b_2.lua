-- WU015B 张纮 · 柔服
-- 当你成为其他势力角色使用伤害牌的唯一目标后，你可以令其摸一张牌，然后交给你X张牌
-- （X为你本回合发动此技能的次数）。
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu015b_2",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.TargetConfirmed, {
  anim_type = "masochism",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
      and data ~= nil and data.from ~= nil and data.from ~= player and SP.present(data.from)
      and data.card ~= nil and data.card.is_damage_card
      and data:isOnlyTarget(player)
      and not H.compareKingdomWith(player, data.from)
  end,
  on_cost = function(self, event, target, player, data)
    local nextX = player:usedSkillTimes(skill.name, Player.HistoryTurn) + 1
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu015b_2-invoke::" .. data.from.id .. ":" .. nextX,
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local from = data.from
    if not SP.present(from) then return end
    from:drawCards(1, skill.name)
    if not SP.present(from) or not SP.present(player) then return end
    local x = math.max(1, player:usedSkillTimes(skill.name, Player.HistoryTurn))
    local owned = from:getCardIds("he")
    if #owned == 0 then return end
    local give
    if #owned <= x then
      give = table.simpleClone(owned)
    else
      give = room:askToCards(from, {
        min_num = x,
        max_num = x,
        include_equip = true,
        skill_name = skill.name,
        cancelable = false,
        prompt = "#ziqiao__skill_wu015b_2-give:" .. player.id .. "::" .. x,
      })
    end
    if give and #give > 0 then
      room:obtainCard(player, give, false, fk.ReasonGive, from, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu015b_2-invoke"] = "柔服：你可以令 %dest 摸一张牌，然后交给你 %arg 张牌",
  ["#ziqiao__skill_wu015b_2-give"] = "柔服：选择 %arg 张牌交给 %src",
}

return skill
