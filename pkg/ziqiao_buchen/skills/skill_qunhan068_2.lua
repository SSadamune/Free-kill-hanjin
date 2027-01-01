local skill = fk.CreateSkill { name = "ziqiao__skill_qunhan068_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
skill:addEffect(fk.StartJudge, {
  can_trigger = function(self, event, target, player, data)
    if player ~= target or not player:hasSkill(skill.name) then return false end
    local effect = player.room.logic:getCurrentEvent():findParent(GameEvent.CardEffect)
    return effect and effect.data.to == player and effect.data.card.sub_type == Card.SubtypeDelayedTrick
      and (effect.data.card.trueName == data.reason or effect.data.card.name == data.reason)
  end,
  on_use = function(self, event, target, player, data)
    data:reversePattern()
  end,
})
skill:addEffect(fk.CardEffectFinished, {
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and data.card.sub_type == Card.SubtypeDelayedTrick
  end,
  on_use = function(self, event, target, player)
    local room = player.room
    local others = table.filter(room:getPresentPlayers(), function(p) return p ~= player end)
    if #others > 0 and not player:isNude() then
      local targets, cards = room:askToChooseCardsAndPlayers(player, {
        targets = others, min_card_num = 1, max_card_num = 1, min_num = 1, max_num = 1,
        will_throw = true, include_equip = true, skill_name = skill.name, cancelable = true,
        prompt = "#ziqiao_juxian-damage",
      })
      if #targets > 0 and #cards > 0 then
        room:throwCard(cards, skill.name, player, player)
        if not targets[1].dead then room:damage { from = player, to = targets[1], damage = 1, skillName = skill.name } end
        return
      end
    end
    player:drawCards(1, skill.name)
  end,
})
Fk:loadTranslationTable { ["#ziqiao_juxian-damage"] = "据险：弃置一张牌并造成1点伤害，或取消并摸一张牌" }

return skill
