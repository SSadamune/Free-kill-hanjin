local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_qunwu254_1" }
skill.ziqiaoImplemented = true

local function lostCards(p)
  return #p.room.logic:getEventsOfScope(GameEvent.MoveCards, 1, function(e)
    return table.find(e.data, function(move)
      return move.from == p
        and table.find(move.moveInfo, function(info)
          return info.fromArea == Card.PlayerHand
            or info.fromArea == Card.PlayerEquip
            or info.fromArea == Card.PlayerJudge
        end)
    end) ~= nil
  end, Player.HistoryTurn) > 0
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return p:hasSkill(skill.name)
      and target.phase == Player.Finish
      and target ~= p
      and p:usedSkillTimes(skill.name, Player.HistoryRound) < 2
      and not lostCards(p)
      and not p:prohibitUse(M.card("slash", skill.name))
      and not p:isProhibited(target, M.card("slash", skill.name))
  end,
  on_use = function(self, event, target, p)
    C.useVirtualCard(p.room, p, "ziqiao__slash", nil, { target }, skill.name, true, nil, C.explicit({}))
  end,
})

return skill
