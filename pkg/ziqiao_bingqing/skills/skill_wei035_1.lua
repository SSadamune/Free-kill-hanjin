local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.shi"
local skill = fk.CreateSkill { name = "ziqiao__skill_wei035_1" }
local types, targets = "ziqiao_pindi_types-turn", "ziqiao_pindi_targets-turn"
skill.ziqiao_exchange_marks = { types, targets }
local payment = {include_equip = true, skill_name = skill.name}
local function unusedType(p, id)
  return not table.contains(p:getTableMark(types), Fk:getCardById(id).type)
end
local function cardOK(p, id)
  return table.contains(Discard.discardableCards(p, payment), id) and unusedType(p, id)
end
local function targetOK(p, to)
  return S.present(to) and p ~= to and not table.contains(p:getTableMark(targets), to.id)
end
local function resolve(room, p, id, to)
  if not cardOK(p, id) or not targetOK(p, to) then return end
  room:addTableMarkIfNeed(p, types, Fk:getCardById(id).type)
  room:addTableMarkIfNeed(p, targets, to.id)
  local count = #p:getTableMark(types)
  room:throwCard(id, skill.name, p, p)
  if not S.present(to) then return end
  local discard = {min_num = count, max_num = count, discard_mode = "cost",
    include_equip = true, skill_name = skill.name, cancelable = false, prompt = "#ziqiao_pindi-discard:::" .. count}
  local canDiscard = Discard.check(to, discard).executable
  local choice = canDiscard and room:askToChoice(p, { choices = { "ziqiao_pindi_draw:::" .. count, "ziqiao_pindi_discard:::" .. count }, skill_name = skill.name })
  if choice == "ziqiao_pindi_discard:::" .. count then
    room:askToDiscard(to, discard)
  else
    to:drawCards(count, skill.name)
  end
  if S.present(p) and S.present(to) and to:isWounded() and not p.chained then p:setChainState(true) end
end
local selector = {
  include_equip = true, expand_pile = Discard.discardSkillPile,
  card_num = 1, target_num = 1,
  card_filter = function(self, p, id, selected) return #selected == 0 and cardOK(p, id) end,
  target_filter = function(self, p, to, selected) return #selected == 0 and targetOK(p, to) end,
}
local active = table.simpleClone(selector)
active.on_use = function(self, room, effect) resolve(room, effect.from, effect.cards[1], effect.tos[1]) end
skill:addEffect("active", active)
skill:addAuxActiveSkill("#ziqiao_shi_pindi_select", selector)
skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p)
    return target == p and p:hasSkill(skill.name)
      and (not p:isKongcheng() or table.find(Discard.discardableCards(p, payment), function(id) return unusedType(p, id) end))
      and table.find(p.room:getPresentPlayers(), function(to) return targetOK(p, to) end)
  end,
  on_cost = function(self, event, target, p)
    local ok, ret = p.room:askToUseActiveSkill(p, { skill_name = "#ziqiao_shi_pindi_select", cancelable = true,
      extra_data = { skillName = skill.name }, prompt = "#ziqiao_shi_pindi" })
    if not ok or #ret.cards ~= 1 or #ret.targets ~= 1
      or not cardOK(p, ret.cards[1]) or not targetOK(p, ret.targets[1]) then return false end
    event:setCostData(self, ret)
    return true
  end,
  on_use = function(self, event, target, p)
    local ret = event:getCostData(self)
    resolve(p.room, p, ret.cards[1], ret.targets[1])
  end,
})
Fk:loadTranslationTable { ziqiao_pindi_draw = "令其摸%arg张牌", ziqiao_pindi_discard = "令其弃置%arg张牌",
  ["#ziqiao_shi_pindi"] = "品第：弃置一张本回合未选过类别的牌，选择一名未选过的其他角色",
  ["#ziqiao_pindi-discard"] = "品第：弃置%arg张牌" }
return skill
