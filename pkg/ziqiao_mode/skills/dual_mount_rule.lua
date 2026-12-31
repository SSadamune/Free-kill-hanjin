-- 双栏坐骑须有两个可用栏位。换装移牌由公共装备入口处理。
local skill = fk.CreateSkill { name = "ziqiao__dual_mount_rule" }

local function isDual(card)
  return Fk.packages.ziqiao_cards.ziqiao_cards.isDualMount(card)
end

local function rideSlotsAvailable(player)
  return #player:getAvailableEquipSlots(Card.SubtypeOffensiveRide) > 0
    and #player:getAvailableEquipSlots(Card.SubtypeDefensiveRide) > 0
end

skill:addEffect("prohibit", {
  prohibit_use = function(self, player, card)
    return isDual(card) and not rideSlotsAvailable(player)
  end,
  is_prohibited = function(self, from, to, card)
    return isDual(card) and not rideSlotsAvailable(to)
  end,
})

Fk:loadTranslationTable { [skill.name] = "坐骑替换" }

return skill
