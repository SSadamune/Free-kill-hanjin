local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_shu037_2" }
skill.ziqiaoImplemented = true

local function times(p, source)
  local n = 0
  M.events(p.room, GameEvent.UseCard, Player.HistoryTurn, function(use)
    if use.from == source and table.contains(use.tos, p) then
      n = n + 1
    end
  end)
  return n
end
skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p, data)
    if
      target ~= p
      or not p:hasSkill(skill.name)
      or p:usedSkillTimes(skill.name, Player.HistoryTurn) > 0
      or not M.present(data.from)
    then
      return false
    end
    local n = times(p, data.from)
    return n > 0 and n <= p:getHandcardNum()
  end,
  on_cost = function(self, event, target, p, data)
    local n = times(p, data.from)
    local ids = p.room:askToCards(p, {
      min_num = n, max_num = n, skill_name = skill.name, cancelable = true,
      prompt = "#ziqiao_huisheng-show::" .. data.from.id .. ":" .. n,
    })
    if #ids == n then
      event:setCostData(self, { cards = ids })
      return true
    end
  end,
  on_use = function(self, event, target, p, data)
    local ids = event:getCostData(self).cards
    p.room:viewCards(data.from, { cards = ids, skill_name = skill.name })
    local id = p.room:askToChooseCard(
      data.from,
      { target = p, flag = { card_data = { { "$Hand", ids } } }, skill_name = skill.name, prompt = "#ziqiao_huisheng-gain::" .. p.id .. ":" .. skill.name }
    )
    if id and table.contains(ids, id) and table.contains(p:getCardIds("h"), id) then
      p.room:obtainCard(data.from, id, false, fk.ReasonPrey, data.from, skill.name)
      data:preventDamage()
    end
  end,
})

return skill
