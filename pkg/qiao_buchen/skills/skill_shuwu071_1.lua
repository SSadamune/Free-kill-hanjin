local skill = fk.CreateSkill { name = "qiao__skill_shuwu071_1" }
skill.qiaoImplemented = true
local function available(holder, owner)
  return table.filter(owner:getCardIds("he"), function(id)
    return owner ~= holder or not holder:prohibitDiscard(id)
  end)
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
    return player.room:askToSkillInvoke(data.from, { skill_name = skill.name, prompt = "#qiao-fengshi::" .. player.id })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    for _, owner in ipairs({ data.from, data.to }) do
      if player.dead or owner.dead or #available(player, owner) == 0 then return end
      if owner == player then
        if #room:askToDiscard(player, {
          min_num = 1, max_num = 1, include_equip = true, cancelable = false, skill_name = skill.name,
          prompt = "#qiao_fengshi-self",
        }) == 0 then return end
      else
        room:throwCard(room:askToChooseCard(player, {
          target = owner, flag = "he", skill_name = skill.name,
          prompt = "#qiao_fengshi-other::" .. owner.id .. ":" .. skill.name,
        }), skill.name, owner, player)
      end
    end
    data.use.additionalDamage = (data.use.additionalDamage or 0) + 1
  end,
}
skill:addEffect(fk.TargetSpecified, effect)
skill:addEffect(fk.TargetConfirmed, effect)
Fk:loadTranslationTable { ["#qiao-fengshi"] = "锋势：是否令 %dest 弃置双方各一张牌，使此牌伤害+1？" }

return skill
