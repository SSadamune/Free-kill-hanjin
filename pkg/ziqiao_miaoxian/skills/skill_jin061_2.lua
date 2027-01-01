local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_jin061_2" }

local function cost(player)
  local n = player:getHandcardNum() - math.max(0, player.hp)
  return {
    min_num = n, max_num = n, include_equip = false, skill_name = skill.name,
    prompt = "#ziqiao-cunsi:::" .. n, cancelable = true, skip = true,
  }
end

skill:addEffect(fk.DamageInflicted, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) or data.damage < 1
      or player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then return false end
    local params = cost(player)
    return params.min_num > 0 and Discard.check(player, params).executable
  end,
  on_cost = function(self, event, target, player)
    local params = cost(player)
    local ids = player.room:askToDiscard(player, params)
    if #ids ~= params.min_num then return false end
    event:setCostData(self, { cards = ids, params = params })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local paid = event:getCostData(self)
    if Discard.payDiscardCost(player, paid.cards, paid.params) then
      data:changeDamage(-1)
    end
  end,
})

Fk:loadTranslationTable { ["#ziqiao-cunsi"] = "存思：你可以弃置 %arg 张手牌，令此伤害-1" }
return skill
