-- WU003 吕蒙 · 克己
--
-- 锁定技，弃牌阶段开始时，若你未于出牌阶段使用过两种颜色的牌，你本回合
-- 手牌上限+4。
--
-- 只统计真实出牌阶段内、由自己使用的牌；使用纯“打出”的响应牌不算使用。
-- 颜色使用引擎卡牌的有效颜色；无色牌不计入任一颜色。效果通过引擎
-- AddMaxCardsInTurn 标记实现，随回合结束自动清除。
local AttributeMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.attribute_marks"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu003_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local W = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.wu_phases"

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) then return false end
    if data.phase ~= Player.Discard or data.skipped then return false end
    local colors = {}
    for _, record in ipairs(W.playPhaseUsed(player)) do
      if record.color == Card.Red or record.color == Card.Black then
        colors[record.color] = true
      end
    end
    return not (colors[Card.Red] and colors[Card.Black])
  end,
  on_use = function(self, event, target, player)
    AttributeMarks.addHandLimit(player.room, player, skill.name, 4)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_wu003_1"] = "克己",
}

return skill
