-- HanJin 【远交近攻】。
--
-- 印刷牌面：目标角色摸一张牌；若此牌对任意目标生效过，使用者摸三张牌。
-- 任一目标生效后，待整张牌所有目标和额外结算完成，使用者只摸一次。
local H = require "packages.hegemony.util"

local skill = fk.CreateSkill { name = "ziqiao__befriend_attacking_skill" }

Fk:loadTranslationTable {
  ["ziqiao__befriend_attacking_skill"] = "远交近攻",
  ["#ziqiao__befriend_attacking_skill"] = "选择一名势力与你不同的其他角色",
}

skill:addEffect("cardskill", {
  prompt = "#ziqiao__befriend_attacking_skill",
  target_num = 1,
  mod_target_filter = function(self, player, to_select, selected)
    return player ~= to_select and H.compareKingdomWith(to_select, player, true)
  end,
  target_filter = Util.CardTargetFilter,
  on_effect = function(self, room, effect)
    local from, to = effect.from, effect.to
    if from == nil or to == nil or to.dead then return end
    effect.use.ziqiao_befriend_effective = true
    to:drawCards(1, skill.name)
  end,
  on_action = function(self, room, use, finished)
    if finished and use.additionalEffect == 0 and use.ziqiao_befriend_effective and not use.from.dead then
      use.from:drawCards(3, skill.name)
    end
  end,
})

return skill
