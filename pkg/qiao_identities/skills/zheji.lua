local H = require "packages.hegemony.util"
local skill = fk.CreateSkill {name = "qiao__zheji"}
local function owners(room, from)
  return table.filter(room:getPresentPlayers(), function(p) return #p:getCardIds("e") > 0 and H.compareKingdomWith(from, p) end)
end
skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.from and #owners(p.room, data.from) > 0
      and #p.room:getPresentPlayers() > 1
  end,
  on_cost = function(self, event, target, p, data)
    local picked = p.room:askToChoosePlayers(p, {targets = owners(p.room, data.from), min_num = 1, max_num = 1,
      skill_name = skill.name, cancelable = true, prompt = "#qiao__zheji-from"})
    if #picked == 0 then return false end
    event:setCostData(self, {tos = picked})
    return true
  end,
  on_use = function(self, event, target, p, data)
    local room, owner = p.room, event:getCostData(self).tos[1]
    if not table.contains(owners(room, data.from), owner) then return end
    local id = room:askToChooseCard(p, {target = owner, flag = "e", skill_name = skill.name})
    local receiver = room:askToChoosePlayers(p, {targets = room:getOtherPlayers(owner), min_num = 1, max_num = 1,
      skill_name = skill.name, cancelable = false, prompt = "#qiao__zheji-give"})[1]
    if not receiver or room:getCardOwner(id) ~= owner or room:getCardArea(id) ~= Card.PlayerEquip then return end
    room:obtainCard(receiver, id, true, fk.ReasonGive, owner, skill.name)
    if not receiver.dead then
      local use = room:askToUseCard(receiver, {pattern = ".", skill_name = skill.name, cancelable = true,
        prompt = "#qiao__zheji-use", extra_data = {bypass_times = true}})
      if use then use.extraUse = true; room:useCard(use) end
    end
  end,
})
return skill
