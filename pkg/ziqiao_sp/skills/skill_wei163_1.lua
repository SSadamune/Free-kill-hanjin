-- WEI163 夏侯尚 · 探锋
-- 每回合限一次，你可以将一张黑色手牌当【火攻】使用，目标角色可以多展示任意张手牌。
-- 若此牌对其造成伤害，则复原此技能（不能再选择相同角色），否则本回合其只能使用或打出此次展示的牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei163_1",
}
skill.ziqiaoImplemented = true

skill:addEffect("viewas", {
  anim_type = "offensive",
  pattern = "fire_attack",
  prompt = "#ziqiao__skill_wei163_1-use",
  handly_pile = true,
  card_filter = function(self, player, to_select, selected)
    if #selected > 0 then return false end
    local card = Fk:getCardById(to_select)
    return card ~= nil and card.color == Card.Black
      and table.contains(player:getHandlyIds(), to_select)
  end,
  view_as = function(self, player, cards)
    if #cards ~= 1 then return nil end
    local card = Fk:cloneCard("ziqiao__fire_attack")
    card:addSubcard(cards[1])
    card.skillName = skill.name
    return card
  end,
  before_use = function(self, player, use)
    use.extra_data = use.extra_data or {}
    use.extra_data.ziqiao_tanfeng = true
    use.extra_data.ziqiao_tanfeng_user = player.id
    use.extra_data.ziqiao_tanfeng_shown = {}
  end,
  enabled_at_play = function(self, player)
    return player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
  end,
  enabled_at_response = Util.FalseFunc,
})

skill:addEffect("prohibit", {
  is_prohibited = function(self, from, to, card)
    if from ~= nil and to ~= nil and card ~= nil and table.contains(card.skillNames, skill.name) then
      return table.contains(from:getTableMark(SP.TANFENG_HIT_MARK), to.id)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei163_1-use"] = "探锋：将一张黑色手牌当【火攻】使用",
  ["#ziqiao__skill_wei163_1-extra_show"] = "探锋：你可以额外展示任意张手牌（若 %src 未造成伤害，你本回合只能使用或打出本次展示的牌）",
}

return skill
