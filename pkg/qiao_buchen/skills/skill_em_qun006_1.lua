local createLordSkill = require "packages.qiao.pkg.qiao_mode.rules.lord_skill"
local skill = createLordSkill { name = "qiao__skill_em_qun006_1" }
skill.qiaoImplemented = true
local M = require "packages.qiao.pkg.qiao_buchen.upper.dongzhuo"
local H = require "packages.hegemony.util"
skill.derived_piles = { M.pile }
skill:addEffect(fk.Damage, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name)
      and target
      and target.kingdom == "qun"
      and data.card
      and (data.card.trueName == "slash" or data.card.trueName == "duel")
      and not data.to.dead
      and not data.to:isNude()
  end,
  on_cost = function(self, event, target, p, data)
    local victim = data.to
    local ids = p.room:askToChooseCards(
      p,
      {
        target = victim,
        flag = "he",
        min = 1,
        max = 1,
        cancelable = true,
        skill_name = skill.name,
        prompt = "#qiao_haojie-loot::" .. victim.id,
      }
    )
    if #ids > 0 then
      event:setCostData(self, { cards = ids })
      return true
    end
  end,
  on_use = function(self, event, target, p) p:addToPile(M.pile, event:getCostData(self).cards, true, skill.name, p) end,
})
for _, e in ipairs({
  fk.GameStart,
  fk.GeneralRevealed,
  fk.GeneralHidden,
  fk.AfterPropertyChange,
  fk.Death,
  H.PlayerRemoved,
  fk.EventAcquireSkill,
  fk.EventLoseSkill,
}) do
  skill:addEffect(e, {
    global = true,
    can_refresh = function(self, event, target, p, data)
      return p == p.room.players[1]
        and (e ~= fk.EventAcquireSkill and e ~= fk.EventLoseSkill or data.skill and data.skill.name == skill.name)
    end,
    on_refresh = function(self, event, target, p) M.sync(p.room) end,
  })
end
Fk:loadTranslationTable {
  ["qiao_qizhen"] = "奇珍",
  ["#qiao_haojie-loot"] = "魔军洗劫令：将 %dest 的一张牌置于旗上，称为“奇珍”",
}

return skill
