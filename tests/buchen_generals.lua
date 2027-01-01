local support = __dofile("../../../tests/support/hegemony.lua")
local T = __dofile("../../../tests/support/skill_test.lua")
local data = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.data"
Testziqiao_buchen = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function play(code, fn)
  local room = FkTest.room
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, {"wei","wei","shu","wu","han","jin","qun","qun"})
    local p = room.players[1]
    local name = "ziqiao_heg__" .. code
    T.installDualGenerals(room, p, { main = name, deputy = "ziqiao_test__wei_2", kingdom = Fk.generals[name].kingdom })
    room.current, p.phase = p, Player.Play
    fn(room, p, room.players[2], room.players[3])
  end)
end

local function give(room, p, name)
  local card = room:printCard("ziqiao__" .. name, Card.Heart, 5)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card
end

function Testziqiao_buchen:testZhiyanGuianWenjiPromptsDescribeTheEffect()
  local cases = {
    { "wuhan030", "ziqiao__skill_wuhan030_2", "摸一张牌并展示" },
    { "qunwei048", "ziqiao__skill_qunwei048_2", "各摸一张牌" },
    { "qunshu072", "ziqiao__skill_qunshu072_1", "展示并交给你一张牌" },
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

Testziqiao_buchen_metadata = {}

function Testziqiao_buchen_metadata:testRegisteredSkillsAreImplemented()
  lu.assertEquals(#data, 79)
  local count = 0
  local sectionCounts = {
    ["不臣·上"] = 0,
    ["不臣·中"] = 0,
    ["不臣·下"] = 0,
  }
  for _, row in ipairs(data) do
    local g = assert(Fk.generals["ziqiao_heg__" .. row.code])
    lu.assertEquals(g.kingdom, row.kingdoms[1])
    local prefixLabel = Fk:translate(g.prefix)
    lu.assertNotNil(sectionCounts[prefixLabel], row.code .. " 角标异常：" .. tostring(prefixLabel))
    sectionCounts[prefixLabel] = sectionCounts[prefixLabel] + 1
    count = count + #row.skills
    for _, name in ipairs(row.skills) do
      lu.assertTrue(table.contains(g:getSkillNameList(), name), name)
      lu.assertTrue(Fk.skills[name]:getSkeleton().ziqiaoImplemented, name)
      lu.assertNotEquals(Fk:translate(":" .. name), ":" .. name)
    end
  end
  lu.assertEquals(count, 142)
  lu.assertEquals(sectionCounts["不臣·上"], 21)
  lu.assertEquals(sectionCounts["不臣·中"], 22)
  lu.assertEquals(sectionCounts["不臣·下"], 36)
  lu.assertEquals(Fk:translate(Fk.generals["ziqiao_heg__hanwei032"].prefix), "不臣·上")
  lu.assertEquals(Fk:translate(Fk.generals["ziqiao_heg__weihan088"].prefix), "不臣·中")
  lu.assertEquals(Fk:translate(Fk.generals["ziqiao_heg__em_qun006"].prefix), "不臣·中")
  lu.assertEquals(Fk:translate(Fk.generals["ziqiao_heg__retinue_wunan_jun"].prefix), "不臣·中")
  lu.assertEquals(Fk:translate(Fk.generals["ziqiao_heg__hanwei031"].prefix), "不臣·下")
  lu.assertEquals(Fk:translate(Fk.generals["ziqiao_heg__am_qunhan068"].prefix), "不臣·下")
  lu.assertEquals(Fk:translate(Fk.generals["ziqiao_heg__qunhan068"].prefix), "不臣·下")
  lu.assertEquals(Fk:translate(Fk.generals["ziqiao_heg__am_qunweiwu035"].prefix), "不臣·下")
  lu.assertEquals(Fk:translate(Fk.generals["ziqiao_heg__qunweiwu035"].prefix), "不臣·下")
end

function Testziqiao_buchen_metadata:testLordDongzhuoUsesLordDisplayName()
  local g = assert(Fk.generals["ziqiao_heg__em_qun006"])
  lu.assertEquals(g.trueName, "董卓", "配对与来源仍使用真名")
  lu.assertEquals(Fk:translate("ziqiao_heg__em_qun006"),
    '<font color="#FFFF00">君</font>董卓', "武将一览应显示君董卓")
end

function Testziqiao_buchen:testZongxuanOrdersOnlyOwnDiscardsWithinRemainingQuota()
  play("wuhan030", function(room, p, other)
    local cards = {}
    for i = 1, 5 do cards[i] = give(room, p, "slash").id end
    local calls = 0
    T.withSkillRequests(room, "ziqiao__skill_wuhan030_1", {
      askToArrangeCards = function(_, who, params)
        calls = calls + 1
        lu.assertIs(who, p)
        lu.assertEquals(params.names, { "pile_discard", "Top" })
        lu.assertEquals(Fk:translate(params.names[1]), "弃牌堆")
        lu.assertEquals(Fk:translate(params.names[2]), "牌堆顶")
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

function Testziqiao_buchen:testQiuanRequiresPhysicalCardAndLiangfanRetrievesIt()
  play("weishu079", function(room, p, attacker, bystander)
    local CardMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.card_marks"
    local skill = "ziqiao__skill_weishu079_1"
    local normalSlash = give(room, p, "slash")
    local slash = give(room, attacker, "slash")
    local hp = p.hp
    local markEvents = {}
    local broadcast = room.doBroadcastNotify
    room.doBroadcastNotify = function(self, cmd, payload, recipients, ...)
      if cmd == "SetCardMark" and payload[2] == CardMarks.LIANGFAN_DISPLAY then
        table.insert(markEvents, {
          card = payload[1],
          val = payload[3],
          ids = table.map(recipients or self.players, function(pl) return pl.id end),
        })
      end
      return broadcast(self, cmd, payload, recipients, ...)
    end
    local ok, err = pcall(function()
      T.withSkillRequests(room, skill, { askToSkillInvoke = function() return true end }, function()
        room:moveCardTo(slash, Card.Processing, nil, fk.ReasonUse, "test")
        room:damage { from = attacker, to = p, damage = 1, card = slash }
        lu.assertEquals(p.hp, hp)
        lu.assertEquals(p:getPile("ziqiao_mengda_letter"), { slash.id })
        room:damage { from = attacker, to = p, damage = 1 }
        lu.assertEquals(p.hp, hp-1)
        p.phase = Player.Start
        room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start })
        lu.assertEquals(p.hp, hp-2)
        lu.assertTrue(table.contains(p:getCardIds("h"), slash.id))
        -- 仅从“函”获得的实体牌带“量反”标记，同名普通【杀】无标记；且仅通知牌主，不向其他席位广播。
        lu.assertEquals(Fk:translate(CardMarks.LIANGFAN_DISPLAY), "量反")
        lu.assertEquals(slash:getMark(CardMarks.LIANGFAN_DISPLAY), 1)
        lu.assertEquals(normalSlash:getMark(CardMarks.LIANGFAN_DISPLAY), 0)
        lu.assertEquals(markEvents, { { card = slash.id, val = 1, ids = { p.id } } })
        lu.assertFalse(bystander:cardVisible(slash.id))

        local Visibility = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_visibility"
        local function snapshotMark(viewer)
          local summary = room:serialize(viewer)
          local marks = summary.card_manager.card_marks
          local onCard = marks and cbor.decode(marks)[slash.id] or {}
          lu.assertNil(cbor.decode(summary.players[p.id].mark)[CardMarks.LIANGFAN_SOURCE])
          return onCard[CardMarks.LIANGFAN_DISPLAY]
        end
        lu.assertEquals(snapshotMark(p), 1)
        lu.assertNil(snapshotMark(bystander))
        bystander:addBuddy(p)
        lu.assertEquals(snapshotMark(bystander), 1)
        lu.assertEquals(markEvents[#markEvents], {card = slash.id, val = 1, ids = {bystander.id}})
        bystander:removeBuddy(p)
        lu.assertNil(snapshotMark(bystander))
        lu.assertEquals(markEvents[#markEvents], {card = slash.id, val = 0, ids = {bystander.id}})
        for _, public in ipairs({ Visibility.WUDU_OPEN, Visibility.ZHAORAN_OPEN }) do
          room:setPlayerMark(p, public, 1)
          lu.assertTrue(bystander:cardVisible(slash.id))
          lu.assertEquals(snapshotMark(bystander), 1)
          lu.assertTrue(table.contains(markEvents[#markEvents].ids, bystander.id))
          lu.assertEquals(markEvents[#markEvents].val, 1)
          room:setPlayerMark(p, public, 0)
          lu.assertFalse(bystander:cardVisible(slash.id))
          lu.assertNil(snapshotMark(bystander))
          lu.assertTrue(table.contains(markEvents[#markEvents].ids, bystander.id))
          lu.assertEquals(markEvents[#markEvents].val, 0)
        end

        local count = attacker:getHandcardNum()
        give(room, attacker, "jink")
        room:damage { from = p, to = attacker, damage = 1, card = slash }
        lu.assertEquals(attacker:getHandcardNum(), count)

        -- 回合结束清除该实体牌的“量反”显示标记。
        room.logic:trigger(fk.TurnEnd, p, {})
        lu.assertEquals(slash:getMark(CardMarks.LIANGFAN_DISPLAY), 0)
        lu.assertEquals(markEvents[#markEvents], { card = slash.id, val = 0, ids = { p.id } })
      end)
    end)
    room.doBroadcastNotify = broadcast
    if not ok then error(err, 0) end
  end)
end

function Testziqiao_buchen:testWenjiMarkedHandRespectsObserverViewSettingOnJoinAndUpdates()
  play("weishu079", function(room, owner)
    local marks = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.card_marks"
    local card = give(room, owner, "jink")
    local observed, updates = {}, {}
    local observer = {
      getId = function() return 677 end,
      getScreenName = function() return "spectator" end,
      getState = function() return fk.Player_Online end,
      doNotify = function(_, cmd, bytes)
        if cmd == "Observe" then
          local snapshot = cbor.decode(bytes)
          local raw = snapshot.card_manager.card_marks
          observed = raw and cbor.decode(raw)[card.id] or {}
        elseif cmd == "SetCardMark" then
          local msg = cbor.decode(bytes)
          if msg[1] == card.id and msg[2] == marks.WENJI_DISPLAY then table.insert(updates, msg[3]) end
        end
      end,
    }
    local settings, hasObserver = room.getSettings, room.room.hasObserver
    local allow = false
    function room:getSettings(key, ...)
      if key == "enableObserverViewCard" then return allow end
      return settings(self, key, ...)
    end
    room.room.hasObserver = function(_, who) return who == observer end
    for _, enabled in ipairs({false, true}) do
      allow = enabled
      marks.trackTurnCard(room, owner, marks.WENJI_SOURCE, card.id)
      room:tellRoomToObserver(observer)
      lu.assertEquals(observed[marks.WENJI_DISPLAY], enabled and 1 or nil)
      marks.refreshTracked(room, true)
      marks.trackTurnCard(room, owner, marks.WENJI_SOURCE, card.id)
      lu.assertEquals(updates, enabled and {0, 1} or {})
      room:removeObserver(observer:getId())
    end
    room.room.hasObserver, room.getSettings = hasObserver, settings
  end)
end

function Testziqiao_buchen:testZhuliuRestartsAfterEachPairAndRecoveryCard()
  play("weiqun112", function(room,p)
    p.hp = 1
    local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local function state()
      return table.find(Status.forPlayer(p), function(s) return s.id == "ziqiao_zhuliu_run-turn" end)
    end
    local function use(name)
      room.logic:trigger(fk.CardUsing,p, { from = p, tos = {}, card = Fk:cloneCard("ziqiao__" .. name) })
    end
    use("slash")
    lu.assertEquals(state().value, "伤害1")
    use("peach")
    lu.assertNil(state(), "回复牌应清除逐流计数")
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

function Testziqiao_buchen:testShicaiTreatsTwoSeparateHitsIndependently()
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

return { name = "ziqiao_buchen" }, { name = "ziqiao_buchen_metadata" }
