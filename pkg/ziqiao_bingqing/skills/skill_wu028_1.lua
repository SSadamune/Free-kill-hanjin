local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.nu"
local skill = fk.CreateSkill { name = "ziqiao__skill_wu028_1" }
local payment = {include_equip = true, skill_name = skill.name}
skill:addEffect("active", {
  include_equip = true, expand_pile = Discard.discardSkillPile,
  card_num = 1, target_num = 0, max_phase_use_time = 1,
  card_filter = function(self, p, id, selected)
    return #selected == 0 and table.contains(Discard.discardableCards(p, payment), id)
  end,
  on_use = function(self, room, effect)
    local p, id = effect.from, effect.cards[1]
    if #effect.cards ~= 1 or not Discard.canPay(p, effect.cards, payment) then return end
    local equip = Fk:getCardById(id).type == Card.TypeEquip
    room:throwCard(id, skill.name, p, p)
    room:addPlayerMark(p, "@ziqiao_gongqi-turn", 4)
    if not equip or not S.present(p) then return end
    local targets = table.filter(room:getPresentPlayers(), function(to) return to ~= p and not to:isNude() end)
    local to = S.choose(p, targets, skill.name)[1]
    if to and table.contains(targets, to) and S.present(to) then
      local id = room:askToChooseCard(p, { target = to, flag = "he", skill_name = skill.name,
        prompt = "#ziqiao_gongqi-discard::" .. to.id })
      if table.contains(to:getCardIds("he"), id) then room:throwCard(id, skill.name, to, p) end
    end
  end,
})
skill:addEffect("atkrange", { correct_func = function(self, p) return p:getMark("@ziqiao_gongqi-turn") end })
Fk:loadTranslationTable { ["@ziqiao_gongqi-turn"] = "弓骑", ["#ziqiao_gongqi-discard"] = "弓骑：选择并弃置 %dest 的一张牌" }
return skill
