local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local skill = fk.CreateSkill { name = "ziqiao__skill_em_qun004_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local mark = "@@ziqiao_shizi_alliance-inhand"
-- 提示只发给手牌持有者。资格在正式合纵和旗转化入口按当时牌区重新判断。
local function refresh(p)
  local active = p:hasShownSkill(skill.name)
  for _, id in ipairs(p:getCardIds("h")) do
    local card = Fk:getCardById(id)
    local value = active and card.type == Card.TypeEquip and not Cards.hasAllianceMark(card)
      and not Cards.isHeji(card) and 1 or 0
    if card:getMark(mark) ~= value then
      card:setMark(mark, value)
      p.room:doBroadcastNotify("SetCardMark", {id, mark, value}, {p})
    end
  end
end
skill:addAcquireEffect(function(self, p) refresh(p) end)
skill:addLoseEffect(function(self, p) refresh(p) end)
skill:addEffect(fk.AfterCardsMove, {
  can_refresh = function(self, event, target, p, data)
    return p:hasShownSkill(skill.name) and table.find(data, function(move)
      return move.to == p and move.toArea == Card.PlayerHand
    end) ~= nil
  end,
  on_refresh = function(self, event, target, p) refresh(p) end,
})
for _, timing in ipairs({ fk.GeneralShown, fk.GeneralRevealed, fk.GeneralHidden }) do
  skill:addEffect(timing, {
    can_refresh = function(self, event, target, p)
      return target == p and (p:hasShownSkill(skill.name) or table.find(p:getCardIds("h"), function(id)
        return Fk:getCardById(id):getMark(mark) ~= 0
      end) ~= nil)
    end,
    on_refresh = function(self, event, target, p) refresh(p) end,
  })
end
Fk:loadTranslationTable{ ["@@ziqiao_shizi_alliance"] = "合纵", [mark] = "合纵" }
return skill
