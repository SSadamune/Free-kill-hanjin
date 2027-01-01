-- JIN022B 牵弘：烈戎攻击范围持续、勤边最远目标静态验收。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local U = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_jin"
local DATA = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.data.zhen_shi_jin"

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function p(n) return FkTest.room.players[n] end

Testziqiao_jin022b_qianhong = {
  setup = function()
    Fk.currentResponsePattern = nil
    local room = support.initZiqiaoRoom()
    inRoom(function() skill_test.installBlankGenerals(room, { "han", "han", "han", "han", "qun", "qun", "qun", "qun" }) end)
  end,
  tearDown = function()
    Fk.currentResponsePattern = nil
    support.clearRoom()
  end,
}

function Testziqiao_jin022b_qianhong:testDataFragment()
  local qianhong
  for _, general in ipairs(DATA.generals) do
    if general.id == "ziqiao_heg__jin022b" then qianhong = general end
  end
  lu.assertNotNil(qianhong)
  lu.assertNotNil(Fk.generals["ziqiao_heg__jin022b"], "正式将池尚未合入 JIN022B")
  lu.assertEquals(qianhong.mainHpAdjust, 0)
  lu.assertEquals(#qianhong.skills, 2)
  lu.assertEquals(qianhong.skills[1].id, "ziqiao__skill_jin022b_1")
  lu.assertEquals(qianhong.skills[2].id, "ziqiao__skill_jin022b_2")
end

function Testziqiao_jin022b_qianhong:testRangeSkillAndFarthestCandidate()
  local first, second, third = p(1), p(2), p(3)
  inRoom(function()
    FkTest.room:setPlayerMark(first, U.RANGE, 1)
    lu.assertEquals(first:getAttackRange(), 2)
    lu.assertTrue(first:inMyAttackRange(third), "距离2应在+X后的攻击范围内")

    local candidates = U.farthestInRange(first)
    lu.assertTrue(table.contains(candidates, third), "距离2的third应在最远候选中")
    lu.assertFalse(table.contains(candidates, second), "距离1的second不是最远")

    FkTest.room:setPlayerMark(first, U.RANGE, 0)
    lu.assertEquals(first:getAttackRange(), 1)
  end)
end

function Testziqiao_jin022b_qianhong:testQinBianConfirmsThroughTheSameCardAndTargetRequest()
  local room, player, target = FkTest.room, p(1), p(2)
  local name = "ziqiao__skill_jin022b_2"
  local CardUse = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
  inRoom(function()
    room:setCurrent(player)
    player.phase = Player.Finish
    room:handleAddLoseSkills(player, name, nil, false, true)
  end)

  local hand = player:getCardIds(Player.Hand)
  local chosen = hand[1]
  lu.assertTrue(#hand > 1)
  local confirmed, selections, use = false, 0
  local askActive, getPresentPlayers, useCard = room.askToUseActiveSkill, room.getPresentPlayers, CardUse.useCard
  room.getPresentPlayers = function() return { player, target } end
  CardUse.useCard = function(_, _, selectedUse) use = selectedUse end
  function room:askToUseActiveSkill(who, params)
    if params.extra_data and params.extra_data.skillName == name then
      selections = selections + 1
      lu.assertEquals(params.skill_name, "ex__choose_skill")
      local reply = client_room.confirmSelection(room, who, params, { chosen }, { target }, function(handler)
        lu.assertEquals(handler.selected_targets, { target.id })
        lu.assertEquals(handler.scene:getAllItems("Photo")[target.id].selected, true)
        if #handler.pendings == 0 then
          lu.assertFalse(handler:feasible())
          handler:update("CardItem", chosen, "click", { selected = true })
        end
        lu.assertEquals(handler.pendings, { chosen })
        lu.assertTrue(handler.scene:getAllItems("Button").OK.enabled)
        if not confirmed then
          handler:update("CardItem", chosen, "click", { selected = false })
          lu.assertEquals(handler.pendings, {})
          lu.assertFalse(handler:feasible())
          lu.assertFalse(handler.scene:getAllItems("Button").OK.enabled)
          lu.assertFalse(handler:update("Button", "OK", "click", {}))
        end
        handler:update("Photo", target.id, "click", { selected = false, autoTarget = true })
        lu.assertEquals(handler.selected_targets, {})
        lu.assertFalse(handler:feasible())
      end)
      FkTest.setNextReplies(who, { confirmed and reply or "" })
    end
    return askActive(self, who, params)
  end
  local ok, err = pcall(function()
    local function finish()
      inRoom(function()
        room.logic:trigger(fk.EventPhaseStart, player, PhaseData:new(player, Player.Finish))
      end)
    end
    finish()
    lu.assertEquals(player:usedSkillTimes(name, Player.HistoryTurn), 0)
    lu.assertNil(use)
    confirmed = true
    inRoom(function()
      room:throwCard(table.filter(hand, function(id) return id ~= chosen end), "test", player, player)
    end)
    finish()
    lu.assertEquals(player:usedSkillTimes(name, Player.HistoryTurn), 1)
    lu.assertEquals(use.tos[1].id, target.id)
    lu.assertEquals(use.card.name, "ziqiao__chasing_near")
    lu.assertEquals(use.card.subcards, { chosen })
    lu.assertEquals(selections, 2)
  end)
  room.askToUseActiveSkill, room.getPresentPlayers, CardUse.useCard = askActive, getPresentPlayers, useCard
  if not ok then error(err, 0) end
end

function Testziqiao_jin022b_qianhong:testLieRongRangeAndZeroLostHpUseRealRequest()
  local room, me, adjacent, farther = FkTest.room, p(1), p(2), p(3)
  local name = "ziqiao__skill_jin022b_1"
  local healAfterCost = false
  local watcher = fk.CreateSkill { name = "#ziqiao_test_lierong_recover" }
  watcher:addEffect(fk.HpLost, {
    global = true,
    can_refresh = function(self, event, target, player, data)
      return healAfterCost and target == me and player == me and data.skillName == name
    end,
    on_refresh = function()
      room:recover { who = me, num = 1 }
    end,
  })
  inRoom(function()
    room:addSkill(watcher:createSkill())
    room.current = me
    me.phase = Player.Play
    room:handleAddLoseSkills(me, name, nil, false, true)
    for _, target in ipairs({ adjacent, farther }) do
      local hand = target:getCardIds("h")
      if #hand > 0 then room:moveCardTo(hand, Card.DiscardPile, nil, fk.ReasonJustMove) end
    end
  end)
  local function useOn(target)
    FkTest.setNextReplies(me, { {
      card = { skill = "virtual_viewas", subcards = {} },
      targets = { target.id }, interaction_data = "ziqiao__fire__slash",
    } })
    FkTest.setNextReplies(target, { "" })
    inRoom(function() Fk.skills[name]:onUse(room, { from = me }) end)
  end
  local fartherHp, adjacentHp = farther.hp, adjacent.hp
  useOn(farther)
  lu.assertEquals(me:getMark(U.RANGE), 1)
  lu.assertEquals(farther.hp, fartherHp - 1)
  inRoom(function()
    room:setPlayerMark(me, U.RANGE, 0)
    me.hp = me.maxHp
  end)
  healAfterCost = true
  useOn(adjacent)
  lu.assertEquals(me.hp, me.maxHp)
  lu.assertEquals(me:getMark(U.RANGE), 0)
  lu.assertEquals(adjacent.hp, adjacentHp - 1)
end

function Testziqiao_jin022b_qianhong:testLieRongMainFlowUsesFireSlash()
  local me, target = p(1), p(2)
  local name = "ziqiao__skill_jin022b_1"
  inRoom(function()
    local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
    FkTest.room:handleAddLoseSkills(me, name, nil, false, true)
    me.hp = me.maxHp - 1
    local oldSelect, oldUse = C.selectVirtualCard, C.useCard
    local observed, reply
    C.selectVirtualCard = function()
      return { from = me, tos = { target }, card = Fk:cloneCard("ziqiao__fire__slash"), extra_data = {} }
    end
    C.useCard = function(room, player, use, policy)
      observed = use
      return oldUse(room, player, use, policy)
    end
    local before = target.hp
    local ok, err = pcall(function()
      skill_test.withSkillRequests(FkTest.room, "spin_skill", {
        askToUseActiveSkill = function(room, who, params, original)
          lu.assertEquals(params.extra_data, { min = 1, max = 2, skillName = name })
          lu.assertFalse(params.cancelable)
          reply = client_room.confirmSelection(room, who, params, {}, {}, function(handler)
            handler:update("Interaction", "1", "update", 2)
          end)
          FkTest.setNextReplies(who, { reply })
          return original(room, who, params)
        end,
      }, function()
        Fk.skills[name]:onUse(FkTest.room, { from = me })
      end)
    end)
    C.selectVirtualCard, C.useCard = oldSelect, oldUse
    if not ok then error(err, 0) end
    lu.assertNotNil(observed)
    lu.assertEquals(observed.card.name, "ziqiao__fire__slash")
    lu.assertNotNil(reply)
    lu.assertEquals(reply.interaction_data, 2)
    lu.assertEquals(me:getMark(U.RANGE), 2)
    lu.assertTrue(target.hp < before, "真实火杀使用入口应实际结算伤害")
    lu.assertTrue(A.isAdaptationCard(observed.card, observed))
    lu.assertTrue(table.find(A.getEntries(observed.card, observed), function(entry)
      return entry.condition == "zhuzhan" and entry.effect == "damage"
    end) ~= nil)
  end)
end

function Testziqiao_jin022b_qianhong:testLieRongAddsAcrossPlayPhases()
  local room, me = FkTest.room, FkTest.room.players[1]
  local skillName = "ziqiao__skill_jin022b_1"
  local limit = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_jin"
  local used, bonus = 0
  local skeleton = fk.CreateSkill{ name = "#ziqiao_test_lierong_extra_play" }
  skeleton:addEffect(fk.EventPhaseStart, {
    global = true,
    can_refresh = function(self, event, target, player, data)
      return target == me and player == me and data.phase == Player.Play
    end,
    on_refresh = function()
      local skill = Fk.skills[skillName]
      lu.assertTrue(skill:canUse(me))
      used = used + 1
      skill:onUse(room, { from = me, tos = {} })
      if used == 2 then bonus = me:getMark(limit.RANGE) end
    end,
  })
  local timedOut = 0
  skill_test.withSkillRequests(room, "spin_skill", {
    askToUseActiveSkill = function(self, who, params, original)
      lu.assertEquals(params.extra_data.skillName, skillName)
      timedOut = timedOut + 1
      FkTest.setNextReplies(who, { "" })
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      room:handleAddLoseSkills(me, skillName, nil, false, true)
      me.hp = me.maxHp
      room:addSkill(skeleton:createSkill())
      GameEvent.Turn:create(TurnData:new(me, "game_rule", { Player.Play, Player.Play })):exec()
    end)
  end)
  lu.assertEquals(used, 2)
  lu.assertEquals(timedOut, 1)
  lu.assertEquals(bonus, 2, "同回合两次增加攻击范围应累计")
  lu.assertTrue(U.RANGE:startsWith("@"), "累计加成需通过公开标记显示")
  lu.assertEquals(me:getMark(U.RANGE), 0, "回合结束清除公开加成")
end

function Testziqiao_jin022b_qianhong:testLieRongUsesSlashAfterPayment()
  local room, me, target = FkTest.room, FkTest.room.players[1], FkTest.room.players[2]
  local name = "ziqiao__skill_jin022b_1"
  local asked, canDecline, legal, range, spent, history, slashCount
  local U = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_jin"
  local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
  skill_test.withSkillRequests(room, name, {
    askToUseVirtualCard = function(self, player, params, original)
      asked = true
      legal = C.canEffectUseTo(player, Fk:cloneCard("ziqiao__fire__slash"), target)
      canDecline = params.cancelable
      FkTest.setNextReplies(me, { "" })
      return original(self, player, params)
    end,
  }, function()
    inRoom(function()
      room:setCurrent(me)
      me.phase = Player.Play
      room:handleAddLoseSkills(me, name, nil, false, true)
      local first = room:printCard("ziqiao__slash", Card.Spade, 6)
      room:obtainCard(me, first)
      FkTest.setNextReplies(target, { "" })
      support.playCard(room, me, first, { target })
      local beforeHp = me.hp
      Fk.skills[name]:onUse(room, { from = me, tos = {} })
      spent = beforeHp - me.hp
      range = me:getMark(U.RANGE)
      history = #room.logic:getEventsOfScope(GameEvent.UseCard, 10, function(e)
        return e.data.from == me and e.data.card.name == "ziqiao__fire__slash"
      end, Player.HistoryGame)
      slashCount = me:usedCardTimes("slash", Player.HistoryPhase)
    end)
  end)
  lu.assertEquals({ asked, legal, spent, range }, { true, true, 1, 1 })
  lu.assertFalse(canDecline)
  lu.assertEquals(history, 1)
  lu.assertEquals(slashCount, 1)
end

return { name = "ziqiao_jin022b_qianhong" }
