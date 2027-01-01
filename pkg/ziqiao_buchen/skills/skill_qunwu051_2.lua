local skill = fk.CreateSkill { name = "ziqiao__skill_qunwu051_2" }
skill.ziqiaoImplemented = true
skill.ziqiaoCanPrelight = false
local Log = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.invocation_log"
local H = require "packages.hegemony.util"
local mark = "ziqiao_lixia-turn"
skill:addEffect(fk.EventPhaseStart, {
  mute = true,
  can_refresh = function(self, event, target, player, data)
    return data.phase == Player.Start and target and target ~= player and player:hasShownSkill(skill.name)
      and H.compareKingdomWith(target, player, true) and not target:inMyAttackRange(player)
  end,
  on_refresh = function(self, event, target, player)
    local room = player.room
    if #player:getCardIds("e") > 0 and room:askToSkillInvoke(target, { skill_name = skill.name, prompt = "#ziqiao-lixia::" .. player.id }) then
      local id = room:askToChooseCard(target, {
        target = player, flag = "e", skill_name = skill.name,
        prompt = "#ziqiao_lixia-equip::" .. player.id .. ":" .. skill.name,
      })
      room:sendLog(Log.message(target.id, player.id, skill.name))
      room:throwCard(id, skill.name, player, target)
      if not target.dead then room:loseHp(target, 1, skill.name) end
    else
      room:setPlayerMark(player, mark, target.id)
    end
  end,
})
skill:addEffect(fk.TurnEnd, {
  -- 这里只兑现准备阶段的选择，不再进入 doCost/useSkill 或明置确认。
  is_delay_effect = true,
  can_trigger = function(self, event, target, player)
    return target and not target.dead and not player.dead and not player:isRemoved()
      and player:getMark(mark) == target.id
  end,
  on_trigger = function(self, event, target, player)
    local room = player.room
    room:setPlayerMark(player, mark, 0)
    if not room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao_lixia-draw::" .. target.id,
    }) then return end
    player:drawCards(1, skill.name)
    if not target.dead then target:drawCards(1, skill.name) end
  end,
})
Fk:loadTranslationTable { ["#ziqiao-lixia"] = "礼下：是否弃置 %dest 装备区的一张牌并失去1点体力？" }

return skill
