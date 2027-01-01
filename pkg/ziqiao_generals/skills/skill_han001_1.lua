-- HAN001 刘协 · 天命
--
-- 规则基线：docs/rules/generals/han001-liuxie.md 第 2 节。
-- 成为【杀】的目标后选择是否发动；弃置走公共效果弃，先弃后摸。
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_han001_1",
}
local payment = {skill_name = skill.name, discard_mode = "effect"}

skill:addEffect(fk.TargetConfirmed, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
      and data.card ~= nil and data.card.trueName == "slash"
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local request = table.simpleClone(payment)
    request.min_num, request.max_num = 2, 2
    request.cancelable, request.skip = true, true
    local count = Discard.check(player, request).limits.min
    local chosen = {}
    if count == 0 then
      if not room:askToSkillInvoke(player, {
        skill_name = skill.name,
        prompt = "#ziqiao__skill_han001_1-invoke",
      }) then return false end
    else
      request.prompt = "#ziqiao__skill_han001_1-discard:::" .. count
      chosen = room:askToDiscard(player, request)
      if #chosen == 0 then return false end
    end
    -- 明置前确定所选实体，明置后按这份选择执行。
    event:setCostData(self, { cards = chosen })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self)
    if player.dead then return end
    -- 效果弃沿用明置前的选择。逐张复核，失效的选择不阻断其余弃牌和摸牌。
    local cards = {}
    for _, id in ipairs(cost and cost.cards or {}) do
      if Discard.canSelect(player, id, cards, payment) then table.insert(cards, id) end
    end
    if #cards > 0 then room:throwCard(cards, skill.name, player, player) end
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
      card = Fk:cloneCard("ziqiao__slash"),
    }
  end)
  lu.assertEquals(#me:getCardIds(Player.Hand), #hand)
end)

Fk:loadTranslationTable {
  ["ziqiao__skill_han001_1"] = "天命",
  [":ziqiao__skill_han001_1"] = "当你成为【杀】的目标后，你可以弃置两张手牌（不足则全弃，无牌则不弃），摸两张牌。",
  ["#ziqiao__skill_han001_1-invoke"] = "天命：你可以弃置两张手牌（不足则全弃，无牌则不弃），然后摸两张牌",
  ["#ziqiao__skill_han001_1-discard"] = "天命：请弃置 %arg 张手牌",
}

return skill
