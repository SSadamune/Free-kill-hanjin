local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_jinqun079_2" }
skill.ziqiaoImplemented = true

local function enoughClubs(room)
  local ids = {}
  M.events(room, GameEvent.MoveCards, Player.HistoryTurn, function(moves)
    for _, move in ipairs(moves) do
      if move.toArea == Card.DiscardPile then
        for _, info in ipairs(move.moveInfo) do
          if Fk:getCardById(info.cardId).suit == Card.Club then
            table.insertIfNeed(ids, info.cardId)
          end
        end
      end
    end
  end)
  return #ids > 1
end
skill:addEffect(fk.TargetSpecifying, {
  can_trigger = function(self, event, target, p, data)
    return data.firstTarget and p:hasSkill(skill.name) and J.isDamageCard(data.card) and enoughClubs(p.room)
  end,
  on_use = function(self, event, target, p, data)
    local tos = data:getAllTargets()
    local canceled = p.room:askToChoosePlayers(
      p,
      { targets = tos, min_num = 0, max_num = #tos, cancelable = true, skill_name = skill.name, prompt = "#ziqiao_lishang-cancel" }
    )
    for _, to in ipairs(canceled) do
      data:cancelTarget(to)
    end
    local current = p.room.current
    if
      M.present(current)
      and M.present(p)
      and current ~= p
      and p.hp > 0
      and M.invoke(current, skill.name, "#ziqiao_lishang-remove:" .. p.id)
    then
      M.removeForTurn(p)
    end
  end,
})
Fk:loadTranslationTable { ["#ziqiao_lishang-remove"] = "离伤：是否令 %src 本回合移出游戏？" }

return skill
