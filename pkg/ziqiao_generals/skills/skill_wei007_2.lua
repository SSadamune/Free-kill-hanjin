-- WEI007 甄姬 · 洛神
--
-- 规则基线：docs/rules/generals/wei007-zhenji.md、rulebook/events/judge.md。
-- 黑色判定牌留在处理区，全部判定结束后一次取得仍在处理区的牌。
--
-- room:judge 的返回值不是 JudgeData：JudgeEventWrappers:judge 用 JudgeData:new
-- 包装传入的 spec，TriggerData 以原表为 _data，因此判定结果写回传入的 judge
-- 表；result 的 exec 返回值不可依赖。与上游 luoshen 一致，调用后读原表。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei007_2",
}

local BLACK = ".|.|black"

-- 改判结束后才确定颜色。其余判定牌仍由 Judge:clear 正常处理。
skill:addEffect(fk.FinishJudge, {
  can_refresh = function(self, event, target, player, data)
    return target == player and data.reason == skill.name and data.card and data.card.color == Card.Black
  end,
  on_refresh = function(self, event, target, player, data)
    data.skipDrop = true
  end,
})

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and player.phase == Player.Start
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei007_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local blacks = {}
    -- 若甄姬死亡或后续判定中断，清理前面已保留的判定牌。
    room.logic:getCurrentEvent():addCleaner(function()
      room:cleanProcessingArea(blacks, skill.name)
    end)
    while not player.dead do
      local judge = {
        who = player,
        reason = skill.name,
        pattern = BLACK,
      }
      room:judge(judge)
      local card = judge.card
      if card == nil then break end
      if card.color ~= Card.Black then break end
      local id = card:getEffectiveId()
      if id and room:getCardArea(id) == Card.Processing then table.insert(blacks, id) end
      if player.dead then break end
      -- 黑色才可以选择重复此流程。
      if not room:askToSkillInvoke(player, {
        skill_name = skill.name,
        prompt = "#ziqiao__skill_wei007_2-repeat",
      }) then
        break
      end
    end

    if player.dead or #blacks == 0 then return end
    local ids = table.filter(blacks, function(id) return room:getCardArea(id) == Card.Processing end)
    if #ids == 0 then return end
    room:obtainCard(player, ids, true, fk.ReasonJustMove, nil, skill.name)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_wei007_2"] = "洛神",
  [":ziqiao__skill_wei007_2"] = "准备阶段，你可以判定，若为黑色，你可以重复此流程。然后你获得所有黑色的判定牌。",
  ["#ziqiao__skill_wei007_2-invoke"] = "洛神：你可以进行判定",
  ["#ziqiao__skill_wei007_2-repeat"] = "洛神：判定牌为黑色，是否重复此流程",
}

skill.ziqiaoImplemented = true

return skill
