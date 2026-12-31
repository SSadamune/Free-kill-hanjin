local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_shuhan053_1" }
skill.ziqiaoImplemented = true

skill:addEffect("viewas", {
  card_num = 1,
  prompt = "#ziqiao_xuming-activate",
  pattern = "befriend_attacking",
  card_filter = function(self, p, id, selected)
    return #selected == 0 and M.own(p, id) and Fk:getCardById(id).type == Card.TypeTrick
  end,
  view_as = function(self, p, ids)
    if #ids == 1 then
      return M.card("befriend_attacking", skill.name, ids)
    end
  end,
  enabled_at_play = function(self, p)
    return p:usedSkillTimes(skill.name, Player.HistoryPhase) == 0
  end,
  enabled_at_response = Util.FalseFunc,
})
skill:addEffect(fk.CardUseFinished, {
  global = true,
  is_delay_effect = true,
  mute = true,
  can_trigger = function(self, event, target, p, data)
    return target == p and M.present(p) and table.contains(data.card.skillNames, skill.name)
      and table.find(data.tos, function(to) return to ~= p and M.present(to) end) ~= nil
  end,
  on_trigger = function(self, event, target, p, data)
    local room = p.room
    local targets = table.filter(data.tos, function(to) return to ~= p and M.present(to) end)
    -- 唯一目标直接采用，不再弹出选人框；仍排除许靖自己。
    local to = #targets == 1 and targets[1] or M.choose(p, targets, skill.name, "#ziqiao_xuming-target", true)
    if not to or to == p then
      return
    end
    local nextTo, lastTo = p:getNextAlive(), p:getLastAlive()
    local dirs = { nextTo }
    table.insertIfNeed(dirs, lastTo)
    local dir = M.choose(p, dirs, skill.name, "#ziqiao_xuming-direction:" .. to.id, true)
    local step = dir == nextTo and Player.getNextAlive or Player.getLastAlive
    local between = {}
    local cursor = step(p)
    while cursor ~= to and cursor ~= p do
      table.insert(between, cursor)
      cursor = step(cursor)
    end
    for _, other in ipairs(between) do
      if M.present(other) then
        other:drawCards(1, skill.name)
      end
    end
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_xuming-direction"] = "许名：选择上家或下家，沿此方向到 %src 之间的角色各摸一张牌",
}

return skill
