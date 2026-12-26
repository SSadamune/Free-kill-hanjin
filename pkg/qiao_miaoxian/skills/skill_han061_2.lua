local Present = require "packages.qiao.pkg.qiao_mode.rules.removed_targets"
local skill = fk.CreateSkill { name = "qiao__skill_han061_2", max_phase_use_time = 1 }
local spells = { [Card.Diamond] = "qiao__fire_attack", [Card.Club] = "qiao__drowning" }

local function convert(player, id)
  if not table.contains(player:getHandlyIds(), id) then return end
  local name = spells[Fk:getCardById(id).suit]
  if not name then return end
  local card = Fk:cloneCard(name)
  card:addSubcard(id)
  card.skillName = skill.name
  return card
end

skill:addEffect("viewas", {
  anim_type = "offensive",
  pattern = "fire_attack,drowning", handly_pile = true,
  prompt = "#qiao-daofa",
  card_filter = function(self, player, id, selected)
    if #selected > 0 then return false end
    local card = convert(player, id)
    return card and player:canUseOrResponseInCurrent(card)
  end,
  view_as = function(self, player, cards)
    if #cards == 1 then return convert(player, cards[1]) end
  end,
  enabled_at_play = function(self, player)
    return player.phase == Player.Play and player:usedSkillTimes(skill.name, Player.HistoryPhase) == 0
  end,
  enabled_at_response = Util.FalseFunc,
})

-- 只认牌效技能直接产生的移牌。嵌套的伤害、响应牌、〖恪守〗等各有自己的父事件。
skill:addEffect(fk.AfterCardsMove, {
  global = true,
  can_refresh = function(self, event, target, player, moves)
    local move = player.room.logic:getCurrentEvent()
    local action = move and move.parent
    if not action or action.event ~= GameEvent.SkillEffect then return false end
    local effect = action.parent
    if not effect or effect.event ~= GameEvent.CardEffect then return false end
    local data = effect.data
    if data.from ~= player or not data.use or not table.contains(data.card.skillNames, skill.name)
      or (data.card.trueName ~= "fire_attack" and data.card.trueName ~= "drowning") then return false end
    return table.find(moves, function(item)
      return item.moveReason == fk.ReasonDiscard and item.toArea == Card.DiscardPile and #item.moveInfo > 0
    end) ~= nil
  end,
  on_refresh = function(self, event, target, player)
    local use = player.room.logic:getCurrentEvent().parent.parent.data.use
    use.qiao_daofa = true
  end,
})

skill:addEffect(fk.CardUseFinished, {
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data.qiao_daofa and Present.isPresent(player)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    player.room:useVirtualCard("ex_nihilo", nil, player, { player }, skill.name, true)
  end,
})

Fk:loadTranslationTable { ["#qiao-daofa"] = "道法：将方片手牌当【火攻】或梅花手牌当【水淹七军】使用" }
return skill
