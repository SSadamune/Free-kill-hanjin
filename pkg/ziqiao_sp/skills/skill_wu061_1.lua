-- WU061 凌操 · 独进
-- 锁定技，摸牌阶段，你多摸X张牌（X为你装备区牌副类别数的一半，向上取整）；
-- 此武将牌首次明置后，若你<孤军>，你获得一枚先驱标记。
local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local GENERAL = "ziqiao_heg__wu061"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu061_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

SP.firstReveal.register(GENERAL, skill.name, function(room, player)
  return SP.isGujun(room, player)
end)

skill:addEffect(fk.DrawNCards, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.equipSubtypeCount(player) > 0
  end,
  on_use = function(self, event, target, player, data)
    local bonus = math.ceil(SP.equipSubtypeCount(player) / 2)
    if bonus > 0 then
      DrawCount.set(player, data, skill.name, data.n + bonus)
    end
  end,
})

skill:addEffect(fk.GeneralRevealed, {
  global = true,
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return target == player and SP.firstReveal.isPending(player, GENERAL, skill.name)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    if SP.firstReveal.consume(player, GENERAL, skill.name) then
      H.addHegMark(player, "vanguard")
    end
  end,
})

return skill
