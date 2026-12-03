local S = require "packages.qiao.pkg.qiao_bingqing.fa_simayi"
local H = require "packages.hegemony.util"
local Trigger = require "packages.qiao.pkg.qiao_mode.rules.trigger_selection"
local createLordSkill = require "packages.qiao.pkg.qiao_mode.rules.lord_skill"
local skill = createLordSkill { name = S.flag }
skill.qiaoImplemented = true

local function activeOptions(p, payment)
  local result = {}
  for _, faction in ipairs({ "han", "wu" }) do
    local original = Fk.skills[S.gifts[faction]]
    if S.canBorrow(p, faction) and original:canUse(p) then
      local cards = p:getCardIds(faction == "han" and "h" or "he")
      if table.find(cards, function(id)
        return id ~= payment and original:cardFilter(p, id, {}, {})
      end) then table.insert(result, original.name) end
    end
  end
  return result
end

skill:addEffect("active", {
  prompt = "#qiao-fenshi-active", card_num = 1, target_num = 0,
  can_use = function(self, p)
    return p.phase == Player.Play and table.find(p:getCardIds("h"), function(id) return #activeOptions(p, id) > 0 end) ~= nil
  end,
  card_filter = function(self, p, id, selected)
    return #selected == 0 and table.contains(p:getCardIds("h"), id) and #activeOptions(p, id) > 0
  end,
  on_use = function(self, room, effect)
    local p, cost = effect.from, effect.cards[1]
    if p.phase ~= Player.Play or room.current ~= p or not cost then return end
    local choices = activeOptions(p, cost)
    if #choices == 0 then return end
    local chosen = #choices == 1 and choices[1] or room:askToChoice(p, {choices = choices, skill_name = skill.name})
    if not table.contains(choices, chosen) then return end
    local original = Fk.skills[chosen]
    if not original:canUse(p) then return end
    local ok, picked = room:askToUseActiveSkill(p, {skill_name = "qiao__fenshi_selection", cancelable = true,
      skip = true, prompt = "#qiao-fenshi-select:::" .. chosen, extra_data = {source = chosen, payment = cost}})
    if not ok or not original:feasible(p, picked.targets, picked.cards) then return end
    local selected = {}
    for _, id in ipairs(picked.cards) do
      if id == cost or not table.contains(p:getCardIds("he"), id) or table.contains(selected, id)
        or not original:cardFilter(p, id, selected, {}) then return end
      table.insert(selected, id)
    end
    local tos = {}
    for _, to in ipairs(picked.targets) do
      if not original:targetFilter(p, to, tos, selected) then return end
      table.insert(tos, to)
    end
    local use = {from = p, cards = selected, tos = tos}
    if not table.contains(activeOptions(p, cost), chosen) or not S.pay(room, p, cost) or p.dead then return end
    if not table.every(selected, function(id) return table.contains(p:getCardIds("he"), id) end) then return end
    room:useSkill(p, original, function() original:onUse(room, use) end, use)
  end,
})

local function triggerEligible(key, target, p, data)
  if key == "wei" then return target == p and #p.room:getPresentPlayers() > 1 end
  if key == "hidden" then
    return target == p and data.from and not data.from.dead
      and (data.from == p and #p:getCardIds("e") > 0 or data.from ~= p and not data.from:isNude())
  end
  if key == "shu" then
    return target == p and data.card.type == Card.TypeTrick and not data.card:isConverted() and not data.card:isRuleVirtual()
  end
  if key == "qun" then return target ~= p and not target.dead and p.room.current == p end
  if key == "jin" then
    return target ~= p and table.find(target:getCardIds("e"), function(id) return target:canMoveCardInBoardTo(p, id) end)
  end
  return not data.__qiao_wei002_2_retrial and table.find(p:getCardIds("he"), function(id)
    return not p:prohibitResponse(Fk:getCardById(id))
  end)
end

for _, entry in ipairs({
  {"wei", fk.Damaged, "放逐"}, {"hidden", fk.Damaged, "狼顾"}, {"shu", fk.CardUsing, "集智"},
  {"qun", fk.EnterDying, "完杀"}, {"jin", fk.EnterDying, "垂统"}, {"shown", fk.AskForRetrial, "鹰视"},
}) do
  local key, timing = entry[1], entry[2]
  Trigger.addNamedTrigger(skill, timing, "天下纷势录·" .. entry[3], {
    can_trigger = function(self, event, target, p, data)
      return S.canBorrow(p, key) and triggerEligible(key, target, p, data)
    end,
    on_cost = function(self, event, target, p, data)
      local ids = p:getCardIds("h")
      if key == "shown" then
        ids = table.filter(ids, function(payment)
          return table.find(p:getCardIds("he"), function(id)
            return id ~= payment and not p:prohibitResponse(Fk:getCardById(id))
          end)
        end)
      end
      if #ids == 0 then return false end
      local paid = p.room:askToCards(p, { min_num = 1, max_num = 1, pattern = tostring(Exppattern{id = ids}),
        skill_name = skill.name, prompt = "#qiao-fenshi-pay:::" .. S.gifts[key], cancelable = true })
      if #paid ~= 1 or not table.contains(ids, paid[1]) then return false end
      local original = Fk.skills[S.gifts[key]]
      if key == "wei" and not original:cost(event, target, p, data) then return false end
      if key == "shown" then
        local legal = table.filter(p:getCardIds("he"), function(id)
          return id ~= paid[1] and not p:prohibitResponse(Fk:getCardById(id))
        end)
        if #legal == 0 then return false end
        local cards = p.room:askToCards(p, {min_num = 1, max_num = 1, pattern = tostring(Exppattern{id = legal}),
          expand_pile = p:getCardIds("e"), skill_name = original.name, cancelable = true})
        if #cards ~= 1 or not table.contains(legal, cards[1]) then return false end
        event:setCostData(original, {cards = cards})
      end
      event:setCostData(self, {cards = paid})
      return true
    end,
    on_use = function(self, event, target, p, data)
      if not S.canBorrow(p, key) or not S.pay(p.room, p, event:getCostData(self).cards[1])
        or p.dead or not triggerEligible(key, target, p, data) then return end
      -- 保留原技能的选目标、改判与用牌流程。旗支付后仅在当前时机借用。
      local original = Fk.skills[S.gifts[key]]
      p.room:useSkill(p, original, function() original:use(event, target, p, data) end,
        {cost_data = event:getCostData(original), trigger_event = event})
    end,
  })
end

-- 死者在 BeforeGameOverJudge 已离开 alive_players，先于继位窗口保存死亡时的势力。
skill:addEffect(fk.BeforeGameOverJudge, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return data.killer == p and p:hasShownSkill(skill.name) and target.kingdom ~= "unknown"
  end,
  on_refresh = function(self, event, target, p, data)
    local faction = H.getKingdom(target)
    data.qiao_fenshi_faction = target.kingdom
    data.qiao_fenshi_solo = not table.find(p.room:getPresentPlayers(), function(other)
      return other ~= target and H.getKingdom(other) == faction
    end)
  end,
})
skill:addEffect(fk.Death, {
  can_trigger = function(self, event, target, p, data)
    return data.killer == p and p:hasShownSkill(skill.name) and (data.qiao_fenshi_solo or data.qiao_fenshi_extinct)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    data.qiao_fenshi_rewarded = true
    S.grantSpoils(p.room, p, data.qiao_fenshi_faction)
  end,
})
Fk:loadTranslationTable {
  ["#qiao-fenshi-active"] = "天下纷势录：将一张手牌置于牌堆底，借用场上势力对应的出牌阶段技能",
  ["#qiao-fenshi-pay"] = "天下纷势录：你可以将一张手牌置于牌堆底，发动〖%arg〗",
}
return skill
