-- WU010 孙策·魂殇的回合结束清理。
--
-- 回合结束时移除以本技能为来源的临时副本，保留其他独立来源。
local sources = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local SKILL_NAME = "ziqiao__wu010_hunshang_cleanup"
local SOURCE = "ziqiao__skill_wu010_3"
local MARK = SOURCE .. "-cleanup-granted"
local YINGHUN = "ziqiao__skill_wu009_1"
local YINGZI = "ziqiao__skill_wu005_1"

local skill = fk.CreateSkill {
  name = SKILL_NAME,
}

skill:addEffect(fk.TurnEnd, {
  global = true,
  can_refresh = function(self, event, target, player)
    return player ~= nil and player:getMark(MARK) > 0
  end,
  on_refresh = function(self, event, target, player)
    local room = player.room
    for _, name in ipairs({ YINGHUN, YINGZI }) do
      sources.detachSource(room, player, name, Fk.skills[SKILL_NAME], true)
    end
    room:setPlayerMark(player, MARK, 0)
  end,
})

return skill
