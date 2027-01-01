local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
local skill = fk.CreateSkill { name = "ziqiao__skill_qunhan068_1" }
skill.ziqiaoImplemented = true
local D = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.delayed"
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local function indulgence(player)
  return table.find(player:getCardIds("j"), function(id)
    local c = player:getVirtualEquip(id) or Fk:getCardById(id)
    return c.trueName == "indulgence"
  end)
end
local spec = {
  can_trigger = function(self, event, target, player, data)
    return target ~= player and player:hasSkill(skill.name) and data.card.trueName == "jink"
      and not data.card:isConverted() and player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
      and (indulgence(player) or D.canPlace(player, "indulgence")
        and #Materials.current(player.room, data.card) > 0)
  end,
  on_cost = function(self, event, target, player, data)
    local choices = {}
    if D.canPlace(player, "indulgence") and #Materials.current(player.room, data.card) > 0 then
      table.insert(choices, "ziqiao_zifeng_place")
    end
    if indulgence(player) then table.insert(choices, "ziqiao_zifeng_take") end
    local choice = S.askOption(player.room, player, { choices = choices, skill_name = skill.name, buttons = true })
    if not choice then return false end
    event:setCostData(self, { choice = choice })
    return true
  end,
  on_use = function(self, event, target, player, data)
    if event:getCostData(self).choice == "ziqiao_zifeng_take" then
      local id = indulgence(player)
      if id then player.room:obtainCard(player, id, true, fk.ReasonPrey, player, skill.name) end
    else
      local id = Materials.current(player.room, data.card)[1]
      if id then D.place(player.room, player, player, id, "indulgence", skill.name) end
    end
  end,
}
skill:addEffect(fk.CardUsing, spec)
skill:addEffect(fk.CardResponding, table.simpleClone(spec))
Fk:loadTranslationTable { ziqiao_zifeng_place = "将闪置为乐不思蜀", ziqiao_zifeng_take = "获得判定区的乐不思蜀" }

return skill
