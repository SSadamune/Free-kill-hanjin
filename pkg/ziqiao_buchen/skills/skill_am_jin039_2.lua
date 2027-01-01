local skill = fk.CreateSkill { name = "ziqiao__skill_am_jin039_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local mark = "@ziqiao_huilun-round"
skill:addEffect(fk.RoundStart, {
  can_trigger = function(self, event, target, player)
    return player:hasSkill(skill.name) and #player:getPile("ziqiao_wu") >= 4 and #player.room:getPresentPlayers() > 1
  end,
  on_use = function(self, event, target, player)
    local room, ids = player.room, player:getPile("ziqiao_wu")
    local targets = table.filter(room:getPresentPlayers(), function(p) return p ~= player end)
    local given = room:askToYiji(player, { cards = ids, targets = targets, min_num = #ids, max_num = #ids,
      expand_pile = "ziqiao_wu", skill_name = skill.name })
    for _, to in ipairs(targets) do
      if #(given[to.id] or {}) == 0 then room:addPlayerMark(to, mark, 1) end
    end
  end,
})
skill:addEffect(fk.DamageCaused, {
  global = true, mute = true, is_delay_effect = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and player:getMark(mark) > 0 and data.card and data.card.trueName == "slash"
      and player:distanceTo(data.to) == 1
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data) data:changeDamage(player:getMark(mark)) end,
})
Fk:loadTranslationTable { [mark] = "隳伦" }

return skill
