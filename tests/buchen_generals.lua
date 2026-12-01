local support = __dofile("../../../tests/support/hegemony.lua")
local T = __dofile("../../../tests/support/skill_test.lua")
local data = require "packages.qiao.pkg.qiao_buchen.data"
Testqiao_buchen = { setup = support.initQiaoRoom, tearDown = support.clearRoom }

local function play(code, fn)
  local room = FkTest.room
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, {"wei","wei","shu","wu","han","jin","qun","qun"})
    local p = room.players[1]
    local name = "qiao_heg__" .. code
    T.installDualGenerals(room, p, { main = name, deputy = "qiao_test__wei_2", kingdom = Fk.generals[name].kingdom })
    room.current, p.phase = p, Player.Play
    fn(room, p, room.players[2], room.players[3])
  end)
end

local function give(room, p, name)
  local card = room:printCard("qiao__" .. name, Card.Heart, 5)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card
end

function Testqiao_buchen:testZhiyanGuianWenjiPromptsDescribeTheEffect()
  local cases = {
    { "wuhan030", "qiao__skill_wuhan030_2", "摸一张牌并展示" },
    { "qunwei048", "qiao__skill_qunwei048_2", "各摸一张牌" },
    { "qunshu072", "qiao__skill_qunshu072_1", "展示并交给你一张牌" },
  }
  for _, item in ipairs(cases) do
    play(item[1], function(room, player, other)
      give(room, other, "slash")
      local seen = false
      FkTest.setRoomBreakpoint(player, "AskForUseActiveSkill", function(request)
        if request[1] == "choose_players_skill" and request[4].skillName == item[2] then
          lu.assertStrContains(Fk:translate(request[2]), item[3])
          seen = true
        end
        return false
      end)
      FkTest.setNextReplies(player, { "" })
      Fk.skills[item[2]]:cost({}, player, player, {})
      lu.assertTrue(seen)
    end)
  end
end

function Testqiao_buchen:testRegisteredSkillsAreImplemented()
  lu.assertEquals(#data, 79)
  local count = 0
  for _, row in ipairs(data) do
    local g = assert(Fk.generals["qiao_heg__" .. row.code])
    lu.assertEquals(g.kingdom, row.kingdoms[1])
    count = count + #row.skills
    for _, name in ipairs(row.skills) do
      lu.assertTrue(table.contains(g:getSkillNameList(), name), name)
      lu.assertTrue(Fk.skills[name]:getSkeleton().qiaoImplemented, name)
      lu.assertNotEquals(Fk:translate(":" .. name), ":" .. name)
    end
  end
  lu.assertEquals(count, 142)
end

function Testqiao_buchen:testZongxuanOrdersOnlyOwnDiscardsWithinRemainingQuota()
  play("wuhan030", function(room, p, other)
    local cards = {}
    for i = 1, 5 do cards[i] = give(room, p, "slash").id end
    local calls = 0
    T.withSkillRequests(room, "qiao__skill_wuhan030_1", {
      askToArrangeCards = function(_, who, params)
        calls = calls + 1
        lu.assertIs(who, p)
        if calls == 1 then
          lu.assertEquals(params.max_limit[2], 3)
          return { { cards[2] }, { cards[3], cards[1] } }
        end
        lu.assertEquals(params.max_limit[2], 1)
        return { { cards[4] }, { cards[5] } }
      end,
    }, function()
      room:throwCard({cards[1],cards[2],cards[3]}, "test", p, p)
      lu.assertEquals({room.draw_pile[1],room.draw_pile[2]}, {cards[3],cards[1]})
      lu.assertEquals(room:getCardArea(cards[2]), Card.DiscardPile)
      room:throwCard({cards[4],cards[5]}, "test", p, p)
      room:throwCard(give(room, other, "jink"), "test", other, other)
      room:throwCard(give(room, p, "jink"), "test", p, p)
    end)
    lu.assertEquals(calls, 2)
    lu.assertEquals(room.draw_pile[1], cards[5])
  end)
end

function Testqiao_buchen:testQiuanRequiresPhysicalCardAndLiangfanRetrievesIt()
  play("weishu079", function(room, p, attacker)
    local skill = "qiao__skill_weishu079_1"
    local slash = give(room, attacker, "slash")
    local hp = p.hp
    T.withSkillRequests(room, skill, { askToSkillInvoke = function() return true end }, function()
      room:moveCardTo(slash, Card.Processing, nil, fk.ReasonUse, "test")
      room:damage { from = attacker, to = p, damage = 1, card = slash }
      lu.assertEquals(p.hp, hp)
      lu.assertEquals(p:getPile("qiao_mengda_letter"), { slash.id })
      room:damage { from = attacker, to = p, damage = 1 }
      lu.assertEquals(p.hp, hp-1)
      p.phase = Player.Start
      room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start })
      lu.assertEquals(p.hp, hp-2)
      lu.assertTrue(table.contains(p:getCardIds("h"), slash.id))
      local count = attacker:getHandcardNum()
      give(room, attacker, "jink")
      room:damage { from = p, to = attacker, damage = 1, card = slash }
      lu.assertEquals(attacker:getHandcardNum(), count)
    end)
  end)
end

function Testqiao_buchen:testZhuliuRestartsAfterEachPairAndRecoveryCard()
  play("weiqun112", function(room,p)
    p.hp = 1
    local function use(name)
      room.logic:trigger(fk.CardUsing,p, { from = p, tos = {}, card = Fk:cloneCard("qiao__" .. name) })
    end
    use("slash")
    use("peach")
    use("slash")
    lu.assertEquals(p.hp, 1)
    use("duel")
    lu.assertEquals(p.hp, 2)
    use("duel")
    use("slash")
    lu.assertEquals(p.hp, 3)
    for _ = 1, 3 do use("jink") end
    lu.assertEquals(p.hp, 2)
  end)
end

function Testqiao_buchen:testShicaiTreatsTwoSeparateHitsIndependently()
  play("qunwei066", function(room,p,source)
    p.maxHp, p.hp = 8, 8
    local count = p:getHandcardNum()
    room:damage { from = source, to = p, damage = 1 }
    room:damage { from = source, to = p, damage = 1 }
    lu.assertEquals(p:getHandcardNum(), count + 4)
    room:damage { from = source, to = p, damage = 2 }
    lu.assertEquals(p:getHandcardNum(), 0)
  end)
end

return { name = "qiao_buchen" }
