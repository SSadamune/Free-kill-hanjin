-- JIN088 司马萱 · 快剑
-- 出牌阶段开始时，你可以选择一项：1.摸两张牌，此阶段结束时失去1点体力；
-- 2.回复1点体力，此阶段结束时弃置两张牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local OPT_DRAW = "ziqiao__skill_jin088_2_draw"
local OPT_RECOVER = "ziqiao__skill_jin088_2_recover"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin088_2",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.phase == Player.Play
      and player:hasSkill(skill.name) and SP.present(player)
  end,
  on_cost = function(self, event, target, player, data)
    local choice = player.room:askToChoice(player, {
      choices = { OPT_DRAW, OPT_RECOVER },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin088_2-choice",
      cancelable = true,
    })
    if choice == OPT_DRAW or choice == OPT_RECOVER then
      event:setCostData(self, { choice = choice })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local choice = (event:getCostData(self) or {}).choice
    if choice == OPT_DRAW then
      player:drawCards(2, skill.name)
      if SP.present(player) then
        room:setPlayerMark(player, SP.KUAIJIAN_MARK, 1)
      end
    elseif choice == OPT_RECOVER then
      if player:isWounded() then
        room:recover {
          who = player,
          num = 1,
          recoverBy = player,
          skillName = skill.name,
        }
      end
      if SP.present(player) then
        room:setPlayerMark(player, SP.KUAIJIAN_MARK, 2)
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin088_2-choice"] = "快剑：你可以选择一项执行，并在本出牌阶段结束时承担对应代价",
  [OPT_DRAW] = "摸两张牌，出牌阶段结束时失去1点体力",
  [OPT_RECOVER] = "回复1点体力，出牌阶段结束时弃置两张牌",
  ["#ziqiao__skill_jin088_2-discard"] = "快剑：弃置两张牌",
}

return skill
