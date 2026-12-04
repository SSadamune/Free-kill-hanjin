-- HAN001 刘协 · 天命
--
-- 规则基线：docs/rules/generals/han001-liuxie.md 第 2 节。
-- 时机是“成为【杀】的目标后”、响应之前；弃牌是发动消耗，先弃后摸。
-- 可弃手牌不足两张时弃尽，零张时不发生弃牌移动但仍可摸两张；装备牌
-- 不能用于补足。所有【杀】类别由 trueName == "slash" 识别。
local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local skill = fk.CreateSkill {
  name = "qiao__skill_han001_1",
}

skill:addEffect(fk.TargetConfirmed, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
      and data.card ~= nil and data.card.trueName == "slash"
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local legal = Discard.discardableCards(player, {skill_name = skill.name})
    -- “不足则全弃，无牌则不弃”先按实际可弃手牌定张数，再选等量费用。
    local count = math.min(2, #table.filter(legal, function(id)
      return room:getCardArea(id) == Card.PlayerHand and room:getCardOwner(id) == player
    end))
    local chosen
    if count == 0 then
      if not room:askToSkillInvoke(player, {
        skill_name = skill.name,
        prompt = "#qiao__skill_han001_1-invoke",
      }) then return false end
      chosen = {}
    else
      -- 天命已经按可弃的实际手牌确定张数，并在仅选牌后修正异常回包。
      chosen = room:askToDiscard(player, {
        min_num = count,
        max_num = count,
        include_equip = false,
        skill_name = skill.name,
        prompt = "#qiao__skill_han001_1-discard:::" .. count,
        cancelable = true,
        skip = true,
      })
      if #chosen == 0 then return false end

      -- 用合法候选补足原来确定的费用张数。
      local ids = {}
      for _, id in ipairs(chosen) do
        if table.contains(legal, id) and not table.contains(ids, id) then
          table.insert(ids, id)
        end
      end
      for _, id in ipairs(legal) do
        if #ids >= count then break end
        if not table.contains(ids, id) then table.insert(ids, id) end
      end
      while #ids > count do table.remove(ids) end
      chosen = ids
    end
    -- Fix the exact cards before SkillEffect reveals the source general; on_use
    -- moves them after reveal/faction determination.
    event:setCostData(self, { cards = chosen })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self)
    local cards = cost and cost.cards or {}
    if #cards > 0 and not Discard.payDiscardCost(player, cards, {skill_name = skill.name}) then return end
    if player.dead then return end
    player:drawCards(2, skill.name)
  end,
})

skill:addTest(function(room, me)
  if not Modes.inRoom(room) then return end
  FkTest.runInRoom(function()
    room:handleAddLoseSkills(me, skill.name, nil, false, true)
    for _, p in ipairs(room.players) do p.hp = p.maxHp end
  end)
  local hand = me:getCardIds(Player.Hand)
  lu.assertTrue(#hand >= 2)
  local user = room.players[2]
  FkTest.setNextReplies(me, {
    FkTest.ReplyDiscard({ hand[1], hand[2] }),
    "",
  })
  FkTest.runInRoom(function()
    room:useCard {
      from = user,
      tos = { me },
      card = Fk:cloneCard("qiao__slash"),
    }
  end)
  lu.assertEquals(#me:getCardIds(Player.Hand), #hand)
end)

Fk:loadTranslationTable {
  ["qiao__skill_han001_1"] = "天命",
  [":qiao__skill_han001_1"] = "当你成为【杀】的目标后，你可以弃置两张手牌（不足则全弃，无牌则不弃），摸两张牌。",
  ["#qiao__skill_han001_1-invoke"] = "天命：你可以弃置两张手牌（不足则全弃，无牌则不弃），然后摸两张牌",
  ["#qiao__skill_han001_1-discard"] = "天命：请弃置 %arg 张手牌",
}

return skill
