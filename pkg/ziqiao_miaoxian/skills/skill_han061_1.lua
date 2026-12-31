local Slash = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_han061_1" }

skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, player)
    return Present.isPresent(target) and target.phase == Player.Play and target:getHandcardNum() == target.maxHp
      and player:hasSkill(skill.name) and player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
  end,
  on_cost = function(self, event, target, player)
    local choice = player.room:askToChoice(player, {
      skill_name = skill.name, prompt = "#ziqiao-zhengyi::" .. target.id,
      choices = { "ziqiao-zhengyi-reset", "ziqiao-zhengyi-consume", "Cancel" },
    })
    if choice == "Cancel" then return false end
    event:setCostData(self, { tos = { target }, choice = choice })
    return true
  end,
  on_use = function(self, event, target, player)
    -- 原生 setCardUseHistory 只写已建表的牌名。首次消耗时用成对增减同步建表，
    -- 随后只改阶段历史，保留本回合真正用过的【杀】次数。
    local consume = event:getCostData(self).choice == "ziqiao-zhengyi-consume"
    local used = target:usedCardTimes("slash", Player.HistoryPhase)
    if consume and not target.cardUsedHistory.slash then
      target:addCardUseHistory("slash", 1)
      target:addCardUseHistory("slash", -1)
    end
    local adjusted = consume and math.max(used, Slash.regularLimit(target)) or 0
    target:setCardUseHistory("slash", adjusted, Player.HistoryPhase)
    if adjusted ~= used then
      player.room:setPlayerMark(target, Slash.zhengyiDelta, adjusted - used)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao-zhengyi"] = "正一：你可以调整 %dest 此阶段的出杀次数",
  ["ziqiao-zhengyi-reset"] = "重置已用次数",
  ["ziqiao-zhengyi-consume"] = "用尽剩余次数",
}
return skill
