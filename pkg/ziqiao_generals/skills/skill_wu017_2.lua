-- WU017 蒋钦 · 鸟翔
--
-- 规则依据：docs/rules/generals/wu017-jiangqin.md。阵法技：自己是围攻角色时，
-- 本围攻关系中的围攻角色（可为自己或另一围攻者）使用【杀】指定被围攻角色后，
-- 该角色的响应需求在原有基础上 +1 张【闪】；不固定为2，不限红色【杀】。
-- 围攻关系只经 hegemony public relation 判断。
local H = require "packages.hegemony.util"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu017_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true
-- TargetSpecified 承载响应数量修正；暗置时阵法仍不生效。
skill.ziqiaoCanPrelight = false

local function canAffect(owner, to, card, _, actor)
  return to ~= nil and card ~= nil and card.trueName == "slash"
    and owner:hasShownSkill(skill.name) and H.inSiegeRelation(actor, owner, to)
end
skill.ziqiaoTargetPreview = canAffect
skill.ziqiaoTargetPreviewFromOthers = canAffect

skill:addEffect(fk.TargetSpecified, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if target == nil or data == nil or data.card == nil or data.to == nil then
      return false
    end
    return canAffect(player, data.to, data.card, nil, target)
  end,
  on_use = function(self, event, target, player, data)
    local to = data.to
    if to == nil or to.dead then return end
    -- 在已有响应次数上追加一张【闪】，不覆盖其他技能已设置的要求。
    data:setResponseTimes(data:getResponseTimes(to) + 1, to)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_wu017_2"] = "鸟翔",
  [":ziqiao__skill_wu017_2"] =
    "阵法技，若你是围攻角色，被你围攻的角色需多一张【闪】才能抵消围攻角色的【杀】。",
}

return skill
