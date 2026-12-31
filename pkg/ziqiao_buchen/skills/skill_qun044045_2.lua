local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_qun044045_2" }
skill.ziqiaoImplemented = true

skill:addEffect(fk.TurnEnd, {
  can_trigger = function(self, event, target, p)
    if not p:hasSkill(skill.name) then
      return false
    end
    local n = 0
    p.room.logic:getActualDamageEvents(1, function(e)
      if e.data.damageType ~= fk.NormalDamage then
        n = n + e.data.damage
      end
      return n >= 3
    end, Player.HistoryTurn)
    return n >= 3
  end,
  on_cost = function(self, event, target, p)
    local use =
      C.selectVirtualCard(p.room, p, { name = "ziqiao__slash", skill_name = skill.name, prompt = "#ziqiao_yibian-slash", cancelable = true })
    if use then
      event:setCostData(self, { use = use })
      return true
    end
  end,
  on_use = function(self, event, target, p)
    C.useCard(p.room, p, event:getCostData(self).use)
  end,
})
skill:addEffect("targetmod", {
  extra_target_func = function(self, p, cs, card)
    if card and table.contains(card.skillNames, skill.name) then
      return #table.filter(Fk:currentRoom():getPresentPlayers(), function(to)
        return M.same(to, p)
      end)
    end
  end,
})

return skill
