local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_shuwu071_1" }
skill.ziqiaoImplemented = true
local function available(holder, owner)
  if owner == holder then return Discard.discardableCards(holder, {include_equip = true, skill_name = skill.name}) end
  return owner:getCardIds("he")
end
local effect = {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not data.from or not data.to or data.from == data.to or not data:isOnlyTarget(data.to) then return false end
    if not player:hasSkill(skill.name) or (data.from ~= player and not player:hasShownSkill(skill.name)) then return false end
    return data.from:getHandcardNum() > data.to:getHandcardNum()
      and #available(player, data.from) > 0 and #available(player, data.to) > 0
  end,
  on_cost = function(self, event, target, player, data)
    if not player.room:askToSkillInvoke(data.from, { skill_name = skill.name, prompt = "#ziqiao-fengshi::" .. player.id }) then return false end
    event:setCostData(self, { ziqiaoInvoker = data.from.id })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    for _, owner in ipairs({ data.from, data.to }) do
      if player.dead or owner.dead or #available(player, owner) == 0 then return end
      if owner == player then
        if #room:askToDiscard(player, {
          min_num = 1, max_num = 1, include_equip = true, cancelable = false, skill_name = skill.name,
          prompt = "#ziqiao_fengshi-self",
        }) == 0 then return end
      else
        room:throwCard(room:askToChooseCard(player, {
          target = owner, flag = "he", skill_name = skill.name,
          prompt = "#ziqiao_fengshi-other::" .. owner.id .. ":" .. skill.name,
        }), skill.name, owner, player)
      end
    end
    data.use.additionalDamage = (data.use.additionalDamage or 0) + 1
  end,
}
skill:addEffect(fk.TargetSpecified, effect)
skill:addEffect(fk.TargetConfirmed, effect)
Fk:loadTranslationTable { ["#ziqiao-fengshi"] = "锋势：是否令 %dest 弃置双方各一张牌，使此牌伤害+1？" }

return skill
