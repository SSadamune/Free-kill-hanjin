-- SHU027 廖化 · 当先
-- 锁定技，此武将牌首次明置后，你获得一枚先驱标记；回合开始时，你获得一个额外的出牌阶段。
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local GENERAL = "ziqiao_heg__shu027"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu027_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

SP.firstReveal.register(GENERAL, skill.name)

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

skill:addEffect(fk.TurnStart, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, player, data)
    player:gainAnExtraPhase(Player.Play, skill.name)
  end,
})

return skill
