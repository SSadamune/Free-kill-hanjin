-- WU052 严畯 · 观潮
-- 出牌阶段开始时，你可以选择一种规律：点数严格递增或严格递减。
-- 若如此做，此阶段你只能按此规律使用牌，且使用牌时摸一张牌。
local PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu052_1",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
      and data ~= nil and data.phase == Player.Play
  end,
  on_cost = function(self, event, target, player, data)
    local choice = player.room:askToChoice(player, {
      choices = { "ziqiao_sp_guanchao_inc", "ziqiao_sp_guanchao_dec", "Cancel" },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu052_1-choose",
    })
    if choice == "ziqiao_sp_guanchao_inc" or choice == "ziqiao_sp_guanchao_dec" then
      event:setCostData(self, { dir = choice == "ziqiao_sp_guanchao_inc" and "inc" or "dec" })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local dir = (event:getCostData(self) or {}).dir
    if not dir then return end
    PublicState.setPlayerMark(player.room, player, SP.GUANCHAO_MARK, {
      dir = dir,
      last = nil,
      lastStr = nil,
      locked = false,
    })
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu052_1-choose"] = "观潮：选择本出牌阶段的用牌点数规律（使用牌时摸一张牌）",
  ["ziqiao_sp_guanchao_inc"] = "点数严格递增",
  ["ziqiao_sp_guanchao_dec"] = "点数严格递减",
}

return skill
