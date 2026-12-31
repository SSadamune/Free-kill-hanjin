-- WEI070 曹婴 · 伏间
-- 结束阶段或当你受到伤害后，你可以将一张牌扣置于武将牌上，称为“谍”，然后摸一张牌。
local Markers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"
local Visibility = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_visibility"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei070_1",
  derived_piles = SP.DIE_PILE,
}
skill.ziqiaoImplemented = true
Markers.register(skill.name, SP.DIE_PILE)

local function spec(check)
  return {
    anim_type = "defensive",
    can_trigger = function(self, event, target, player, data)
      return target == player and player:hasSkill(skill.name) and SP.present(player)
        and not player:isNude() and check(data)
    end,
    on_cost = function(self, event, target, player, data)
      local cards = player.room:askToCards(player, {
        min_num = 1,
        max_num = 1,
        include_equip = true,
        skill_name = skill.name,
        cancelable = true,
        prompt = "#ziqiao__skill_wei070_1-put",
      })
      if cards and #cards == 1 then
        event:setCostData(self, { cards = cards })
        return true
      end
      return false
    end,
    on_use = function(self, event, target, player, data)
      local cards = (event:getCostData(self) or {}).cards or {}
      if #cards == 0 or not SP.present(player) then return end
      local source = Markers.chooseForSkill(player, self, skill.name)
      if not source then return end
      -- 扣置（visible = false）：持有者自己可见，旁观者与他人仅见张数。
      Markers.put(player, source, skill.name, cards, false)
      if SP.present(player) then
        player:drawCards(1, skill.name)
      end
    end,
  }
end

skill:addEffect(fk.EventPhaseStart, spec(function(data)
  return data ~= nil and data.phase == Player.Finish
end))

skill:addEffect(fk.Damaged, spec(function()
  return true
end))

skill:addEffect("visibility", Visibility.privatePile(SP.DIE_PILE))

Fk:loadTranslationTable {
  [SP.DIE_PILE] = "谍",
  ["#ziqiao__skill_wei070_1-put"] = "伏间：你可以将一张牌扣置于武将牌上称为“谍”，然后摸一张牌",
}

return skill
