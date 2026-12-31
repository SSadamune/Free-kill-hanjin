local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.shi"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_shu048_1" }
local function candidates(player)
  return table.filter(player.room:getPresentPlayers(), function(p) return p:getHandcardNum() ~= p.hp end)
end
skill:addEffect(fk.TurnEnd, {
  can_trigger = function(self, event, target, p)
    return target == p and p:hasSkill(skill.name) and #candidates(p) > 0
  end,
  on_cost = function(self, event, target, p)
    local to = S.pick(p.room, p, candidates(p), skill.name, true)[1]
    event:setCostData(self, { to = to })
    return to ~= nil
  end,
  on_use = function(self, event, target, p)
    local room, to = p.room, event:getCostData(self).to
    if not S.present(to) then return end
    local payment = {min_num = 1, max_num = 1, include_equip = false, skill_name = skill.name,
      discard_mode = "cost", cancelable = false, prompt = "#ziqiao_bingzheng-discard"}
    local legal = not to:isKongcheng() and Discard.check(to, payment).executable
    if legal and room:askToChoice(p, { choices = { "draw1", "discard1" }, skill_name = skill.name }) == "discard1" then
      room:askToDiscard(to, payment)
    else
      to:drawCards(1, skill.name)
    end
    if not S.present(to) or not S.present(p) or to:getHandcardNum() ~= to.hp then return end
    p:drawCards(1, skill.name)
    if p ~= to and S.present(p) and S.present(to) and not p:isNude() then
      S.give(room, p, to, room:askToCards(p, { min_num = 1, max_num = 1, include_equip = true, skill_name = skill.name,
        cancelable = true, prompt = "#ziqiao_bingzheng-give::" .. to.id }), skill.name)
    end
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_bingzheng-discard"] = "秉正：弃置一张手牌",
  ["#ziqiao_bingzheng-give"] = "秉正：你可以交给 %dest 一张牌",
}
return skill
