-- JIN044 裴秀 · 通形
-- 每回合限一次，你距离1以内的角色受到伤害后，你可以令其摸一张牌并交给你一张手牌。
-- 若如此做，你计算与其他角色的距离-1，直到你下回合开始。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin044_2",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.Damaged, {
  global = true,
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return player ~= nil and player:hasSkill(skill.name) and SP.present(player)
      and player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
      and target ~= nil and SP.present(target)
      and (target == player or player:distanceTo(target) <= 1)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin044_2-invoke::" .. target.id,
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    if not SP.present(target) then return end
    target:drawCards(1, skill.name)
    if not SP.present(player) or not SP.present(target) or target:isKongcheng() then return end
    local gave = false
    if target == player then
      -- 自己距离自己为 0，若发动则选一张手牌展示或视作交给自己不移动。
      local pick = room:askToCards(target, {
        min_num = 1,
        max_num = 1,
        include_equip = false,
        skill_name = skill.name,
        cancelable = false,
        prompt = "#ziqiao__skill_jin044_2-give:" .. player.id,
      })
      gave = pick and #pick == 1
    else
      local pick = room:askToCards(target, {
        min_num = 1,
        max_num = 1,
        include_equip = false,
        skill_name = skill.name,
        cancelable = false,
        prompt = "#ziqiao__skill_jin044_2-give:" .. player.id,
      })
      if pick and #pick == 1 then
        room:obtainCard(player, pick, false, fk.ReasonGive, target, skill.name)
        gave = true
      end
    end
    if gave and SP.present(player) then
      room:addPlayerMark(player, SP.TONGXING_MARK, 1)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin044_2-invoke"] = "通形：你可以令 %dest 摸一张牌并交给你一张手牌，然后你与其他角色距离-1",
  ["#ziqiao__skill_jin044_2-give"] = "通形：选择一张手牌交给 %src",
}

return skill
