-- WU041 祖茂 · 引兵
-- 结束阶段，你可以失去体力至1点，将牌堆顶等同以此法失去体力数的牌置于武将牌上，称为“帻”，
-- 然后选择一名角色：当其受到伤害时，你移去一张“帻”并防止此伤害；准备阶段，你获得所有“帻”并回复等量的体力。
local Markers = require "packages.qiao.pkg.qiao_mode.rules.marker_cards"
local SP = require "packages.qiao.pkg.qiao_sp.common"
local PublicState = require "packages.qiao.pkg.qiao_mode.rules.public_state"

local PILE = "qiao_sp_ze"

local skill = fk.CreateSkill {
  name = "qiao__skill_wu041_1",
  derived_piles = PILE,
}
skill.qiaoImplemented = true
Markers.register(skill.name, PILE)

local function syncProtection(room, holder)
  local targets = {}
  local counts = {}
  for _, id in ipairs(holder:getPile(PILE)) do
    local source = Markers.sourceOf(room, id)
    local target = source and source.protectedPlayer
    if target and not source.ended then
      if not counts[target] then table.insert(targets, target) end
      counts[target] = (counts[target] or 0) + 1
    end
  end
  local entries = table.map(targets, function(id) return { target = id, count = counts[id] } end)
  PublicState.setPlayerMark(room, holder, "qiao_yinbing_protection", #entries > 0 and entries or 0)
end

skill:addEffect(fk.AfterCardsMove, {
  global = true, late_refresh = true,
  can_refresh = function(self, event, target, player, moves)
    return player == player.room.players[1] and table.find(moves, function(move)
      return move.specialName == PILE or table.find(move.moveInfo, function(info)
        return info.fromSpecialName == PILE
      end)
    end)
  end,
  on_refresh = function(self, event, target, player)
    local room = player.room
    for _, holder in ipairs(room.players) do syncProtection(room, holder) end
  end,
})

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.phase == Player.Finish
      and player:hasSkill(skill.name) and player.hp > 1
  end,
  on_cost = function(self, event, target, player, data)
    local loss = player.hp - 1
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#qiao__skill_wu041_1-invoke:::" .. loss,
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local loss = player.hp - 1
    if loss <= 0 then return end
    local before = room.logic.current_event_id
    local parent = room.logic:getCurrentEvent()
    local ok = room:loseHp(player, loss, skill.name)
    if not ok then return end
    local actualLost = 0
    room.logic:getEventsByRule(GameEvent.LoseHp, 1, function(e)
      if e.parent == parent and not e.interrupted and e.data
        and e.data.who == player and e.data.skillName == skill.name then
        actualLost = e.data.num or 0
        return true
      end
      return false
    end, before)
    if actualLost <= 0 or not SP.present(player) then return end
    local source = Markers.chooseForSkill(player, self, skill.name)
    if not source then return end
    if #Markers.cards(player, source, PILE) == 0 then source.protectedPlayer = nil end
    local cards = room:getNCards(actualLost)
    if #cards > 0 then
      Markers.put(player, source, skill.name, cards, true)
    end
    if not SP.present(player) or #Markers.cards(source.holder or player, source, PILE) == 0 then return end
    local targets = room:getPresentPlayers()
    if #targets == 0 then return end
    local chosen = room:askToChoosePlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      cancelable = false,
      prompt = "#qiao__skill_wu041_1-protect",
    })
    local to = chosen and chosen[1]
    if to then
      source.protectedPlayer = to.id
      syncProtection(room, source.holder or player)
    end
  end,
})

local function protectingCards(player, target)
  return table.filter(player:getPile(PILE), function(id)
    local source = Markers.sourceOf(player.room, id)
    return source and source.protectedPlayer == target.id
  end)
end

skill:addEffect(fk.DamageInflicted, {
  global = true,
  is_delay_effect = true,
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    return SP.present(player) and #protectingCards(player, target) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local pile = protectingCards(player, target)
    if #pile == 0 then return end
    local id = pile[1]
    if #pile > 1 then
      local chosen = room:askToChooseCard(player, {
        target = player,
        flag = { card_data = { { PILE, pile } } },
        skill_name = skill.name,
        prompt = "#qiao__skill_wu041_1-remove::" .. target.id,
      })
      if table.contains(pile, chosen) then id = chosen end
    end
    room:moveCardTo({ id }, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, skill.name, nil, true, player)
    data:preventDamage()
  end,
})

skill:addEffect(fk.EventPhaseStart, {
  global = true,
  is_delay_effect = true,
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.phase == Player.Start
      and SP.present(player) and #player:getPile(PILE) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local pile = table.simpleClone(player:getPile(PILE))
    local n = #pile
    if n == 0 then return end
    room:obtainCard(player, pile, true, fk.ReasonJustMove, player, skill.name)
    if SP.present(player) and player:isWounded() then
      room:recover {
        who = player,
        num = n,
        recoverBy = player,
        skillName = skill.name,
      }
    end
  end,
})

Fk:loadTranslationTable {
  [PILE] = "帻",
  ["#qiao__skill_wu041_1-invoke"] = "引兵：你可以失去 %arg 点体力（至1点），将牌堆顶等量的牌置为“帻”并选择一名角色保护",
  ["#qiao__skill_wu041_1-protect"] = "引兵：选择一名角色，当其受到伤害时你移去一张“帻”防止此伤害",
  ["#qiao__skill_wu041_1-remove"] = "引兵：选择移去一张“帻”，防止 %dest 受到的此次伤害",
}

return skill
