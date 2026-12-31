local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_jin101_1" }
local reduction, bonus, pending = "ziqiao_dujie-turn", "ziqiao_xundao-turn", "ziqiao_dujie-phase"

-- 三次选择之间没有结算或新信息，合并列出全部组合，避免连问三遍。
local choices = { "ziqiao-dujie-0", "ziqiao-dujie-1", "ziqiao-dujie-2", "ziqiao-dujie-3", "Cancel" }
skill:addEffect(fk.EventPhaseStart, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player)
    return target == player and player.phase == Player.Judge and player:hasSkill(skill.name)
  end,
  on_cost = function(self, event, target, player)
    local choice = player.room:askToChoice(player, {
      choices = choices, skill_name = skill.name, prompt = "#ziqiao-dujie",
    })
    local n = tonumber(choice:match("^ziqiao%-dujie%-(%d)$"))
    if not n or n > 3 then return false end
    event:setCostData(self, { n = n })
    return true
  end,
  on_use = function(self, event, target, player)
    local room, n = player.room, event:getCostData(self).n
    if n < 3 then room:addPlayerMark(player, reduction, 3 - n) end
    if n > 0 then
      room:addPlayerMark(player, bonus, n)
      room:addPlayerMark(player, pending, n)
    end
  end,
})

skill:addEffect(fk.DamageInflicted, {
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, player)
    return target == player and player:getMark(reduction) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data:changeDamage(-player:getMark(reduction))
  end,
})

skill:addEffect(fk.EventPhaseEnd, {
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, player)
    return target == player and player.phase == Player.Judge and player:getMark(pending) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    local room, n = player.room, player:getMark(pending)
    room:setPlayerMark(player, pending, 0)
    for _ = 1, n do
      if not Present.isPresent(player) then break end
      local judge = { who = player, reason = "lightning", pattern = ".|2~9|spade" }
      room:judge(judge)
      if judge:matchPattern() and Present.isPresent(player) then
        room:damage { to = player, damage = 3, damageType = fk.ThunderDamage, skillName = skill.name }
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao-dujie"] = "渡劫：分配三次选择，每次判定【闪电】令本回合〖寻道〗数值+1",
  ["ziqiao-dujie-0"] = "伤害-3，不判定",
  ["ziqiao-dujie-1"] = "伤害-2，判定一次",
  ["ziqiao-dujie-2"] = "伤害-1，判定两次",
  ["ziqiao-dujie-3"] = "不减伤，判定三次",
}
return skill
