-- JIN023 马隆 · 锥形
-- 阵法技：只按真实围攻方向修正【杀】伤害；不按敌友或相邻猜测。
local H = require "packages.hegemony.util"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin023_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true
-- 每次对目标结算时修正伤害值基数；暗置时阵法仍不生效。
skill.ziqiaoCanPrelight = false

skill:addEffect(fk.PreCardEffect, {
  global = true,
  can_trigger = function(self, event, target, player, data)
    if target == nil or player == nil or data == nil or data.card == nil then
      return false
    end
    if player.dead or not player:hasShownSkill(skill.name) then return false end
    if data.card.trueName ~= "slash" or data.to == nil then return false end
    if target == player then
      -- 自己为被围攻者，对围攻自己的角色出杀：只有实际围攻方向成立。
      return H.inSiegeRelation(data.to, data.to, player) == true
    elseif data.to == player then
      -- 自己为围攻者，被自己围攻的角色对自己出杀。
      return H.inSiegeRelation(player, player, target) == true
    end
    return false
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data.additionalDamage = (data.additionalDamage or 0) + (target == player and 1 or -1)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_jin023_2"] = "锥形",
  [":ziqiao__skill_jin023_2"] =
    "阵法技，若你为围攻角色，被你围攻的角色对你使用【杀】伤害-1；若你为被围攻角色，你对围攻你的角色使用【杀】伤害+1。",
}

return skill
