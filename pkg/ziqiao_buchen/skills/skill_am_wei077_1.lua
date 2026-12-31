local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local skill = fk.CreateSkill { name = "ziqiao__skill_am_wei077_1", dynamic_desc = require("packages.ziqiao_hanjin.pkg.ziqiao_buchen.caoshuang").description }
skill.ziqiaoImplemented = true
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.caoshuang"
skill:addEffect(fk.DrawNCards, {
  can_trigger = function(self, event, target, player)
    return player == target and player:hasSkill(skill.name) and C.matches(player, "hand")
  end,
  on_use = function(self, event, target, player, data) DrawCount.set(target, data, skill.name, data.n + 2) end,
})
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, player, data)
    return player == target and data.phase == Player.Play and player:hasSkill(skill.name) and C.matches(player, "hp")
  end,
  on_cost = function(self, event, target, player)
    local use = player.room:askToUseVirtualCard(player, { name = "ziqiao__slash", skill_name = skill.name,
      prompt = "#ziqiao_nianzeng-slash",
      extra_data = { bypass_times = true, extraUse = true, ziqiao_ai_virtual_attack = {} },
      cancelable = true, skip = true })
    if use then event:setCostData(self, { use = use }); return true end
  end,
  on_use = function(self, event, target, player)
    player.room:useCard(event:getCostData(self).use)
  end,
})
skill:addEffect(fk.EventPhaseChanging, {
  can_trigger = function(self, event, target, player, data)
    return player == target and data.phase == Player.Discard and not data.skipped
      and player:hasSkill(skill.name) and C.matches(player, "equip")
  end,
  on_use = function(self, event, target, player, data) data.skipped = true end,
})

return skill
