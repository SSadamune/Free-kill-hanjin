local skill = fk.CreateSkill { name = "ziqiao__skill_wuhan062_1" }
skill.ziqiaoImplemented = true
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local function names(room)
  local list = {}
  room.logic:getEventsOfScope(GameEvent.UseCard, math.huge, function(e)
    local use = e.data
    if J.isDamageCard(use.card) and #(use.cardsResponded or {}) > 0 then table.insertIfNeed(list, use.card.name) end
    return false
  end, Player.HistoryTurn)
  return list
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target ~= p and target.phase == Player.Finish and p:hasSkill(skill.name) and not p:isNude() and #names(p.room) > 0
  end,
  on_cost = function(self, event, target, p)
    local readable = table.map(names(p.room), function(name) return Fk:translate(name) end)
    return p.room:askToSkillInvoke(p, {
      skill_name = skill.name,
      prompt = "#ziqiao_zhongyi-invoke:::" .. table.concat(readable, "、"),
    })
  end,
  on_use = function(self, event, target, p)
    local room, choices = p.room, names(p.room)
    room:loseHp(p, 1, skill.name)
    if p.dead or p:isNude() then return end
    C.askToUseVirtualCard(room, p, {name = choices, skill_name = skill.name, prompt = "#ziqiao_zhongyi-use", card_filter = {n = 1, cards = p:getCardIds("he")}, cancelable = false})
  end,
})
skill:addEffect(fk.CardUseFinished, {
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    return target == p and table.contains(data.card.skillNames, skill.name) and p:isWounded() and J.dealtDamage(data)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p) p.room:recover {who = p, num = 1, recoverBy = p, skillName = skill.name} end,
})

Fk:loadTranslationTable {
  ["#ziqiao_zhongyi-invoke"] = "踵乂：是否失去1点体力，将一张牌当本回合被响应过的一种伤害牌使用？可转化：%arg",
}

return skill
