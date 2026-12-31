-- WEI003 夏侯惇 · 刚烈
--
-- 每点伤害均可判定。判定完成后才检查来源，来源不存在时不执行对应分支。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei003_1",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.Damaged, {
  anim_type = "masochism",
  trigger_times = function(self, event, target, player, data)
    return data.damage
  end,
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = data.from and not data.from.dead and "#ziqiao__skill_wei003_1-invoke:" .. data.from.id
        or "#ziqiao__skill_wei003_1-no-source",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local judge = {
      who = player,
      reason = skill.name,
      pattern = ".",
    }
    room:judge(judge)
    local from = data.from
    if not judge.card or not from or from.dead then return end
    if judge.card.color == Card.Red then
      room:damage {
        from = player,
        to = from,
        damage = 1,
        skillName = skill.name,
      }
    elseif judge.card.color == Card.Black then
      if #from:getCardIds("he") == 0 then return end
      local card = room:askToChooseCard(player, {
        target = from,
        flag = "he",
        skill_name = skill.name,
        prompt = "#ziqiao__skill_wei003_1-discard:" .. from.id,
      })
      if card == nil or card == -1 then return end
      if not table.contains(from:getCardIds("he"), card) then return end
      room:throwCard({ card }, skill.name, from, player)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei003_1-invoke"] = "刚烈：你可以判定，红色对 %src 造成1点伤害，黑色弃置其一张牌",
  ["#ziqiao__skill_wei003_1-no-source"] = "刚烈：此伤害没有来源，你仍可以判定",
  ["#ziqiao__skill_wei003_1-discard"] = "刚烈：弃置 %src 的一张牌",
}

return skill
