local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local skill = fk.CreateSkill { name = "ziqiao__skill_shu037_1" }
skill.ziqiaoImplemented = true

local function choices(p)
  return table.filter(p.room:getPresentPlayers(), function(to)
    return M.same(p, to) and not to:isNude()
  end)
end
skill:addEffect(fk.AfterCardsMove, {
  can_trigger = function(self, event, target, p, moves)
    return p:hasSkill(skill.name)
      and #choices(p) > 0
      and table.find(moves, function(move)
          return move.from
            and move.proposer
            and move.moveReason == fk.ReasonDiscard
            and M.same(p, move.proposer)
            and table.find(move.moveInfo, function(info)
              return info.fromArea == Card.PlayerHand
                or info.fromArea == Card.PlayerEquip
                or info.fromArea == Card.PlayerJudge
            end)
        end)
        ~= nil
  end,
  on_cost = function(self, event, target, p)
    local to = M.choose(p, choices(p), skill.name, "#ziqiao_qinqing-target")
    if to then
      event:setCostData(self, { tos = { to } })
      return true
    end
  end,
  on_use = function(self, event, target, p)
    local room, to = p.room, event:getCostData(self).tos[1]
    local ids = room:askToCards(
      to,
      { min_num = 1, max_num = 1, include_equip = true, skill_name = skill.name, cancelable = false, prompt = "#ziqiao_qinqing-recast" }
    )
    if #ids == 0 then
      return
    end
    room:recastCard(ids, to, skill.name)
    if
      M.present(to)
      and Change.canUseSkillChange(room, p, skill.name)
      and #Change.candidates(room, to, true) > 0
      and M.invoke(to, skill.name, "#ziqiao_qinqing-change")
    then
      Change.performSkillChangeDeputy(room, to, p, skill.name)
    end
  end,
})
Fk:loadTranslationTable { ["#ziqiao_qinqing-change"] = "寝情：是否变更副将？" }

return skill
