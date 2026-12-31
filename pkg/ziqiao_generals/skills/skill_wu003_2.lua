-- WU003 吕蒙 · 谋断
--
-- 结束阶段，若你于本回合使用过四种花色或三种类别的牌，你可以移动场上
-- 一张牌；若两项均符合且你没有“涉猎”，你获得“涉猎”。
--
-- “本回合”是整回合，不限于出牌阶段；花色/类别只按真实 UseCard 事件统计。
-- 获得涉猎只授予技能，不在此次结算中额外发动涉猎（docs/rules/generals/
-- wu003-lvmeng.md）。授予不使用谋断作为来源，失去谋断不会回收后天技能。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu003_2",
}
skill.ziqiaoImplemented = true

local W = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.wu_phases"
local SHELIE = "ziqiao__skill_wu003_3"

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) then return false end
    if data.phase ~= Player.Finish then return false end
    local suits, types = W.mouduanConditions(player)
    return (suits and types and not player:hasSkill(SHELIE))
      or ((suits or types) and W.hasMovableBoardCard(player.room))
  end,
  on_cost = function(self, event, target, player)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu003_2-invoke",
    })
  end,
  on_use = function(self, event, target, player)
    local room = player.room
    if player.dead then return end
    -- 两项均满足时，即使场上无牌可移，仍可获得〖涉猎〗。
    if W.hasMovableBoardCard(room) then W.moveCardInBoard(room, player, skill.name) end
    if player.dead then return end

    local suits, types = W.mouduanConditions(player)
    if suits and types and not player:hasSkill(SHELIE) then
      room:handleAddLoseSkills(player, SHELIE, nil, true, false)
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_wu003_2"] = "谋断",
  ["#ziqiao__skill_wu003_2-invoke"] = "谋断：你可以移动场上一张牌；若两项均符合且没有“涉猎”，你获得“涉猎”",
}

return skill
