-- HAN050 傅燮 · 壮节
-- 锁定技，与你势力相同的角色死亡时，你将奖惩改为令来源弃置一张手牌。
local H = require "packages.hegemony.util"
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han050_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.Death, {
  anim_type = "control",
  priority = 100,
  can_trigger = function(self, event, target, player, data)
    if data == nil or data.killer == nil or target == nil then return false end
    if data.extra_data and data.extra_data.ziqiao_zhuangjie_done then return false end
    if target == player then
      return player:hasShownSkill(skill.name, false, true) and player.kingdom ~= "unknown"
    end
    if not player:hasSkill(skill.name) then return false end
    return not player.dead and not player:isRemoved()
      and H.compareKingdomWith(player, target)
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    data.extra_data = data.extra_data or {}
    data.extra_data.ignorePunishment = true
    data.extra_data.ziqiao_zhuangjie_done = true
    local killer = data.killer
    if killer and not killer.dead and not killer:isRemoved()
      and SharedDiscard.discardableCount(killer, { include_equip = false, skill_name = skill.name }) > 0 then
      room:askToDiscard(killer, {
        min_num = 1,
        max_num = 1,
        include_equip = false,
        discard_mode = "effect",
        skill_name = skill.name,
        cancelable = false,
        prompt = "#ziqiao__skill_han050_2-discard",
      })
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han050_2-discard"] = "壮节：请弃置一张手牌",
}

return skill
