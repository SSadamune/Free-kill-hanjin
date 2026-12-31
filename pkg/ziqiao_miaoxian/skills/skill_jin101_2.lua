local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local FreeUse = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.free_use"
local skill = fk.CreateSkill { name = "ziqiao__skill_jin101_2" }

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player)
    return target == player and player.phase == Player.Finish and player:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, player)
    local room, n = player.room, player:getMark("ziqiao_xundao-turn")
    local ids, used = room:getNCards(3 + n), {}
    room:turnOverCardsFromDrawPile(player, ids, skill.name)
    for i = 1, math.min(3, 1 + n) do
      if not Present.isPresent(player) then break end
      local remaining = table.filter(ids, function(id)
        return room:getCardArea(id) == Card.Processing and not used[Fk:getCardById(id).type]
      end)
      local extra = { bypass_times = true, extraUse = true, not_passive = true }
      if not table.find(remaining, function(id)
        local card = Fk:getCardById(id)
        return not card.is_passive and #card:getAvailableTargets(player, extra) > 0
      end) then break end
      local use = room:askToUseRealCard(player, {
        pattern = remaining, expand_pile = remaining, skill_name = skill.name,
        prompt = "#ziqiao-xundao:::" .. (math.min(3, 1 + n) + 1 - i), cancelable = true, skip = true,
        extra_data = extra,
      })
      if not use or not use.card or not table.contains(remaining, use.card.id)
        or room:getCardArea(use.card.id) ~= Card.Processing
        or not FreeUse.validate(room, player, use, nil, extra) then break end
      used[use.card.type] = true
      room:useCard(use)
    end
    room:cleanProcessingArea(ids, skill.name)
  end,
})

Fk:loadTranslationTable { ["#ziqiao-xundao"] = "寻道：你还可以使用至多 %arg 张类别各不相同的牌" }
return skill
