local OnlyAs = require "packages.qiao.pkg.qiao_mode.rules.only_as"
local Damage = require "packages.qiao.pkg.qiao_generals.util.jin_adaptation"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"

local skill = fk.CreateSkill { name = "qiao__skill_jin040_1", tags = { Skill.Compulsory } }
local usedPeach = "qiao_chunzhi_used_peach-turn"

OnlyAs.define("chunzhi", {
  skill = skill.name,
  matches_card = Damage.isDamageCard,
  active_when_shown = function(player)
    return player:isWounded() and player:getMark(usedPeach) == 0
  end,
  conversions = { { name = "qiao__peach", modes = { "use" } } },
})
OnlyAs.addViewAsEffect(skill, "chunzhi", "#qiao-chunzhi")

-- 用桃是角色本回合的事实，换入司马衷前的使用和不计次数的使用也须记入。
skill:addEffect(fk.AfterCardUseDeclared, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and data.card.trueName == "peach"
      and player:getMark(usedPeach) == 0 and Modes.inRoom(player.room)
  end,
  on_refresh = function(self, event, target, player)
    player.room:setPlayerMark(player, usedPeach, 1)
  end,
})

Fk:loadTranslationTable {
  ["#qiao-chunzhi"] = "纯质：选择一张伤害牌当【桃】使用",
}
return skill
