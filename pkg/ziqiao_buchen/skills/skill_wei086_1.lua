local skill = fk.CreateSkill { name = "ziqiao__skill_wei086_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local Junling = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.junling"
local mark = "ziqiao_fuxiao-phase"
skill:addEffect(fk.Damaged, {
  global = true,
  can_refresh = function(self, event, target, p)
    return target == p and p.room.current and p.room.current.phase == Player.Play and p:getMark(mark) == 0
  end,
  on_refresh = function(self, event, target, p) p.room:setPlayerMark(p, mark, 1) end,
})
skill:addEffect("active", {
  prompt = "#ziqiao_fuxiao-activate",
  card_num = 0,
  target_num = 1,
  max_phase_use_time = 1,
  target_filter = function(self, p, to, selected) return #selected == 0 and to:getMark(mark) > 0 end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos[1]
    if Junling.ask(p, to, skill.name) or p.dead then return end
    local max = 0
    for _, other in ipairs(room:getPresentPlayers()) do
      max = math.max(max, math.min(5, other:getHandcardNum()))
    end
    local chosen = B.choose(p, room:getPresentPlayers(), skill.name, "#ziqiao_fuxiao-draw", true)
    if chosen and chosen:getHandcardNum() < max then chosen:drawCards(max - chosen:getHandcardNum(), skill.name) end
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_fuxiao-draw"] = "扶霄：选择一名角色，令其将手牌补至全场最多（至多五张）",
}

return skill
