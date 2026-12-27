local Scry = require "packages.qiao.pkg.qiao_mode.rules.scry"
local skill = fk.CreateSkill { name = "qiao__skill_shujin083_1" }
skill.qiaoImplemented = true
local J = require "packages.qiao.pkg.qiao_generals.util.jin_adaptation"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return p:hasSkill(skill.name)
      and target.phase == Player.Start
      and target.kingdom ~= "unknown"
      and p:usedSkillTimes(skill.name, Player.HistoryRound) == 0
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    local result = room:askToGuanxing(p, { cards = Scry.cards(room, p, 4), skill_name = skill.name })
    local bottom = result.bottom or result[2] or {}
    if #bottom == 0 then return end
    room:showCards(bottom, p)
    local function damageCards()
      return table.filter(
        bottom,
        function(id) return room:getCardArea(id) == Card.DrawPile and J.isDamageCard(Fk:getCardById(id)) end
      )
    end
    if
      target.dead
      or #damageCards() == 0
      or not room:askToSkillInvoke(target, {
        skill_name = skill.name,
        prompt = "#qiao_huiming-damage:::" .. table.concat(damageCards(), "+"),
      })
    then
      return
    end
    room:damage { to = target, damage = 1, skillName = skill.name }
    local cards = damageCards()
    if not target.dead and #cards > 0 then
      room:obtainCard(target, cards, true, fk.ReasonJustMove, target, skill.name)
    end
  end,
})
Fk:loadTranslationTable {
  ["#qiao_huiming-damage"] = "汇命：是否受到1点无来源伤害，获得展示的置底伤害牌？",
}

return skill
