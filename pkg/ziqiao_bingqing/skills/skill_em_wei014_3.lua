local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.wei_phases"
local Bian = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.bian_common"
local skill = fk.CreateSkill { name = "ziqiao__skill_em_wei014_3" }
skill.ziqiaoImplemented = true
local seal = "ziqiao__zhoujun_lingbingyin"
local function available(room)
  if table.find(room.discard_pile, function(id) return Fk:getCardById(id, true).name == seal end) then return true end
  return table.find(room:getPresentPlayers(), function(p)
    return table.find(p:getCardIds("ej"), function(id)
      return (p:getVirtualEquip(id) or Fk:getCardById(id)).name == seal
    end)
  end) ~= nil
end
local function movable(p)
  return function(from, to, id)
    return (from:getVirtualEquip(id) or Fk:getCardById(id)).sub_type == Card.SubtypeTreasure
      and Bian.canMoveEquipTo(from, to, id, p)
  end
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p, data)
    return p == target and data.phase == Player.Start and p:hasSkill(skill.name) and available(p.room)
      and #Board.boardMoveParticipants(p.room, "e", movable(p)) > 0
  end,
  on_cost = function(self, event, target, p)
    return p.room:askToSkillInvoke(p, {skill_name = skill.name, prompt = "#ziqiao-huandou"})
  end,
  on_use = function(self, event, target, p)
    if available(p.room) then
      Board.moveCardInBoard(p.room, p, skill.name, "e", "#ziqiao-huandou", {allowed = movable(p), cancelable = false})
    end
  end,
})
Fk:loadTranslationTable { ["#ziqiao-huandou"] = "换斗：移动场上的一张宝物牌" }
return skill
