local H = require "packages.hegemony.util"
local OnlyAs = require "packages.qiao.pkg.qiao_mode.rules.only_as"
local skill = fk.CreateSkill {name = "qiao__tuidao"}
local state = "qiao__tuidao_cards"
OnlyAs.define("tuidao", {
  prohibit_label = skill.name, direct_zones = "any",
  conversions = {
    {name = "qiao__slash", modes = {"use", "response"}, order = 1},
    {name = "qiao__jink", modes = {"use", "response"}, order = 2},
  },
})

local function candidates(p)
  return table.filter(p.room:getPresentPlayers(), function(to)
    return H.compareKingdomWith(p, to) and #to:getCardIds(to == p and "e" or "he") >= 2
  end)
end

skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and p:usedSkillTimes(skill.name, Player.HistoryRound) == 0
      and (data.card.trueName == "slash" or data.card.trueName == "duel") and #candidates(p) > 0
  end,
  on_cost = function(self, event, target, p)
    local tos = p.room:askToChoosePlayers(p, {targets = candidates(p), min_num = 1, max_num = 1,
      skill_name = skill.name, prompt = "#qiao__tuidao-take", cancelable = true})
    if #tos == 0 then return false end
    event:setCostData(self, {tos = tos})
    return true
  end,
  on_use = function(self, event, target, p)
    local room, to = p.room, event:getCostData(self).tos[1]
    if not table.contains(candidates(p), to) then return end
    local zone = to == p and "e" or "he"
    local ids = room:askToChooseCards(p, {target = to, min = 2, max = 2, flag = zone, skill_name = skill.name})
    local available = to:getCardIds(zone)
    if #ids ~= 2 or ids[1] == ids[2] or not table.every(ids, function(id) return table.contains(available, id) end) then return end
    room:obtainCard(p, ids, false, fk.ReasonPrey, p, skill.name)
    OnlyAs.addSource(room, {def = "tuidao", holder = p, cards = ids, duration = "turn", reason = skill.name})
    room:handleAddLoseSkills(p, state, nil, false, true)
  end,
})
return skill
