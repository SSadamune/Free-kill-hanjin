-- JIN033 司马伷 · 避锋
-- 当你成为其他角色使用【杀】或普通锦囊牌的目标后，若此牌有未指定的合法目标，
-- 你可以令此牌对你无效，结算后，若有其他角色响应过此牌，则你摸两张牌，否则你失去1点体力。
local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin033_1",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.TargetConfirmed, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not SP.present(player) or not player:hasSkill(skill.name) then
      return false
    end
    if data == nil or data.from == nil or data.from == player or data.card == nil or data.use == nil then
      return false
    end
    if not (data.card.trueName == "slash" or data.card:isCommonTrick()) then
      return false
    end
    return #ExtraTargets.candidates(player.room, data.use) > 0
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin033_1-invoke:::" .. data.card:toLogString(),
    })
  end,
  on_use = function(self, event, target, player, data)
    data:setNullified(player)
    local extra = data.use.extra_data or data.extra_data or {}
    extra.ziqiao_bifeng_users = extra.ziqiao_bifeng_users or {}
    table.insertIfNeed(extra.ziqiao_bifeng_users, player.id)
    data.extra_data = extra
    data.use.extra_data = extra
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin033_1-invoke"] = "避锋：你可以令此 %arg 对你无效，结算后按是否有其他角色响应摸两张牌或失去1点体力",
}

return skill
