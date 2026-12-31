local H = require "packages.hegemony.util"
local Placement = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.mount_placement"
local I = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.interaction"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local skill = fk.CreateSkill { name = "ziqiao__skill_em_shu013_3" }
skill.ziqiaoImplemented = true
local take, put = "ziqiao_yixing_take", "ziqiao_yixing_put"

local function robes(p)
  local ids = {}
  for _, other in ipairs(p.room:getPresentPlayers()) do
    for _, id in ipairs(other:getCardIds("e")) do
      local c = other:getVirtualEquip(id) or Fk:getCardById(id)
      if c.name == "ziqiao__jinxiu_zhengpao" and other ~= p and other:canMoveCardInBoardTo(p, id) then
        table.insert(ids, id)
      end
    end
  end
  return ids
end

local function recipients(p, id)
  return table.filter(p.room:getPresentPlayers(), function(q) return Placement.canPut(q, id) end)
end
local function armors(p)
  return table.filter(p:getCardIds("he"), function(id)
    return Fk:getCardById(id).sub_type == Card.SubtypeArmor and #recipients(p, id) > 0
  end)
end
local function options(p)
  local choices = {}
  if #robes(p) > 0 then table.insert(choices, take) end
  if #armors(p) > 0 then table.insert(choices, put) end
  return choices
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p, data)
    return p == target and data.phase == Player.Finish and p:hasSkill(skill.name) and #options(p) > 0
  end,
  on_cost = function(self, event, target, p)
    local choice = Selection.askOption(p.room, p, { skill_name = skill.name, choices = options(p),
      all_choices = {take, put}, buttons = true })
    if choice then event:setCostData(self,choice) return true end
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    if event:getCostData(self) == take then
      local ids = robes(p)
      if #ids == 0 then return end
      local id = #ids == 1 and ids[1] or room:askToChooseCard(p, {
        target = p, flag = {card_data = {{"$Equip", ids}}}, skill_name = skill.name,
      })
      if table.contains(robes(p), id) then room:moveCardIntoEquip(p, id, skill.name, false, p) end
    else
      local ids = armors(p)
      if #ids == 0 then return end
      local id = room:askToCards(p, { min_num = 1, max_num = 1, include_equip = true,
        skill_name = skill.name, pattern = tostring(Exppattern{id = ids}), cancelable = false })[1]
      if not table.contains(armors(p), id) then return end
      local to = I.choosePlayers(room, p, recipients(p, id), skill.name, 1, false, "#ziqiao-yixing-put")[1]
      if to and table.contains(recipients(p, id), to) and table.contains(armors(p), id) then
        Placement.put(room, to, id, skill.name, p)
        if room:getCardArea(id) == Card.PlayerEquip and room:getCardOwner(id) == to and to:getMark("@!!companion") == 0 then
          H.addHegMark(to, "companion")
        end
      end
    end
  end,
})
Fk:loadTranslationTable {
  [take] = "移入场上的【锦绣征袍】", [put] = "置入防具并补充珠联璧合",
  ["#ziqiao-yixing-put"] = "义兴：选择置入该防具并补充珠联璧合标记的角色",
}
return skill
