local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_shujin096_1", tags = {Skill.Compulsory} }
skill.ziqiaoImplemented = true
skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p)
    return target == p and p:hasSkill(skill.name) and (p.chained or not p.faceup)
      and Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) > 0
  end,
  on_use = function(self, event, target, p, data)
    local maximum = Discard.discardableCount(p, {include_equip = true, skill_name = skill.name})
    if maximum == 0 then return end
    local cards = p.room:askToDiscard(p, {
      min_num = 1, max_num = maximum, include_equip = true,
      cancelable = false, skill_name = skill.name, skip = true,
      prompt = "#ziqiao__skill_shujin096_1-discard:::" .. data.damage,
    })
    if #cards == 0 then return end
    local count = Discard.discardAndCount(p, cards, skill.name)
    if count > 0 then data:changeDamage(-math.min(data.damage, count)) end
    if not p.dead and (p:isKongcheng() or p.hp == 1) then
      if p.chained then p:setChainState(false) end
      if not p.faceup then p:turnOver() end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shujin096_1-discard"] = "忠绝：本次伤害为 %arg 点，至少弃置一张牌，每张防止1点伤害。之后若你没有手牌或体力值为1，复原武将牌",
}

return skill
