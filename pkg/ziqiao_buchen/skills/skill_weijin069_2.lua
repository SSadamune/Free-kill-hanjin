local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_weijin069_2" }
skill.ziqiaoImplemented = true

skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target == p and p:hasSkill(skill.name) and p.phase == Player.Play
  end,
  on_use = function(self, event, target, p)
    p.room:setPlayerMark(p, skill.name .. "-phase", 1)
    p:drawCards(2, skill.name)
  end,
})
skill:addEffect(fk.EventPhaseEnd, {
  global = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, p)
    return p == target and M.present(p) and p.phase == Player.Play and p:getMark(skill.name .. "-phase") ~= 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p)
    local players = p.room:getPresentPlayers()
    local n = math.min(table.unpack(table.map(players, function(to)
      return to:getHandcardNum()
    end)))
    local to = M.choose(
      p,
      table.filter(players, function(other)
        return other:getHandcardNum() == n
      end),
      skill.name,
      "#ziqiao_qingzhong-exchange",
      true
    )
    if to and to ~= p then
      p.room:swapAllCards(p, { p, to }, skill.name)
    end
  end,
})

return skill
