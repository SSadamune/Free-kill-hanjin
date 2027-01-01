local skill = fk.CreateSkill { name = "ziqiao__skill_am_wei077_2" }
skill.ziqiaoImplemented = true
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.caoshuang"
local D = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.delayed"
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local pending = "ziqiao_shanzhuan-phase"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, player, data)
    return target ~= player and data.phase == Player.Judge and player:hasSkill(skill.name)
      and table.find(C.keys, function(k) return not C.changed(player, k) end)
  end,
  on_cost = function(self, event, target, player)
    local choices, allChoices, options = {}, {}, {}
    for _, key in ipairs(C.keys) do
      for _, name in ipairs({"indulgence", "supply_shortage"}) do
        local label = "ziqiao_shanzhuan_" .. key .. "_" .. name
        table.insert(allChoices, label)
        if not C.changed(player, key) then
          table.insert(choices, label)
          options[label] = { key = key, name = name }
        end
      end
    end
    local choice = S.askOption(player.room, player, {
      choices = choices, all_choices = allChoices, buttons = true,
      skill_name = skill.name, prompt = "#ziqiao_shanzhuan-choice",
    })
    if choice then event:setCostData(self, options[choice]); return true end
  end,
  on_use = function(self, event, target, player)
    local chosen = event:getCostData(self)
    player.room:addTableMarkIfNeed(player, C.mark, chosen.key)
    player.room:addTableMarkIfNeed(target, pending, chosen.name)
  end,
})
skill:addEffect(fk.EventPhaseProceeding, {
  global = true, mute = true, is_delay_effect = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data.phase == Player.Judge and #player:getTableMark(pending) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    local names = player:getTableMark(pending)
    player.room:setPlayerMark(player, pending, 0)
    for i = #names, 1, -1 do
      if player.dead then return end
      if not player:hasDelayedTrick("ziqiao__" .. names[i]) and not player:hasDelayedTrick(names[i]) then
        D.resolve(player.room, player, names[i])
      end
    end
  end,
})

return skill
