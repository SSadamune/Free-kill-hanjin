local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local clientRoom = __dofile("../../../tests/support/client_room.lua")

local caorui = "ziqiao_heg__wei037"
local xinggong = "ziqiao__skill_wei037_1"
local huikuo = "ziqiao__skill_wei037_2"

local function run(fn)
  local finished = false
  FkTest.runInRoom(function()
    local room = FkTest.room
    fn(room, table.unpack(room.players))
    finished = true
  end)
  lu.assertTrue(finished)
end

Testziqiao_fa = {
  setup = function()
    rooms.createRoom { mode = "ziqiao_heg_mode", realSelection = true,
      settings = { ziqiao_faction_ban_enabled = false } }
    run(function(room, cao)
      fixture.installBlankGenerals(room, { "wei", "wei", "wei", "wei", "shu" })
      fixture.installDualGenerals(room, cao, { main = caorui, deputy = "ziqiao_test__wei_2" })
      room.current, cao.phase = cao, Player.Play
    end)
  end,
  tearDown = rooms.clearRoom,
}
local T = Testziqiao_fa

function T:testCaoruiRegistration()
  run(function(room, cao)
    local g = Fk.generals[caorui]
    lu.assertEquals({ g.package.name, g.prefix, g.trueName, g.kingdom, g.hp },
      { "ziqiao_bingqing", "ziqiao_prefix_fa", "曹叡", "wei", 3 })
    lu.assertEquals(Fk:translate(g.prefix), "发")
    lu.assertFalse(table.contains(room.disabled_packs, g.package.name))
    lu.assertTrue(Fk:canUseGeneral(caorui))
    lu.assertTrue(cao:hasSkill(xinggong))
    lu.assertTrue(cao:hasSkill(huikuo))
  end)
end

local function chooseXinggong(room, choice)
  local reply
  clientRoom.run(room, function(players)
    local board = Fk:getBoardGame("ziqiao_heg_mode")
    local client = board.client_klass:new(ClientInstance.client)
    local handler = client.request_handlers.PlayCard:new(players[1])
    handler:setup()
    lu.assertTrue(handler:skillButtonValidity(xinggong))
    handler:selectSkill(xinggong, { selected = true })
    local spec = handler.scene:getAllItems("Interaction")["1"].spec
    lu.assertTrue(table.contains(spec.options, choice))
    local notify = ClientInstance.notifyUI
    ClientInstance.notifyUI = function(_, command, data)
      if command == "ReplyToServer" then reply = data end
    end
    local ok, err = pcall(function()
      handler:update("Interaction", "1", "finish", choice)
      handler:doOKButton()
    end)
    ClientInstance.notifyUI = notify
    handler:_finish()
    assert(ok, err)
  end)
  lu.assertEquals(reply.interaction_data, choice)
  room:handleUseCardReply(room.players[1], reply)
end

function T:testXinggongAsksEachEligibleAllyIncludingSelf()
  run(function(room, cao, accepts, declines, chained)
    chained:setChainState(true)
    local hands = table.map(room.players, function(p) return p:getHandcardNum() end)
    local asked = {}
    fixture.withSkillRequests(room, xinggong, {
      askToSkillInvoke = function(_, who)
        table.insert(asked, who.id)
        return who ~= declines
      end,
    }, function() chooseXinggong(room, "ziqiao-xinggong-chain") end)
    lu.assertEquals(asked, { cao.id, accepts.id, declines.id })
    lu.assertTrue(cao.chained and accepts.chained and chained.chained)
    lu.assertFalse(declines.chained)
    lu.assertEquals(cao:getHandcardNum(), hands[1] + 3)
    lu.assertEquals(accepts:getHandcardNum(), hands[2] + 1)
    for i = 3, #room.players do
      lu.assertEquals(room.players[i]:getHandcardNum(), hands[i])
    end
    lu.assertEquals(cao:usedSkillTimes(xinggong, Player.HistoryPhase), 1)
    lu.assertFalse(Fk.skills[xinggong]:canUse(cao))
  end)
end

function T:testXinggongResetsOnlyChain()
  run(function(room, cao)
    cao:setChainState(true)
    cao:turnOver()
    local hand = cao:getHandcardNum()
    chooseXinggong(room, "ziqiao-xinggong-reset")
    lu.assertFalse(cao.chained)
    lu.assertFalse(cao.faceup)
    lu.assertEquals(cao:getHandcardNum(), hand)
  end)
end

function T:testHiddenXinggongOptionsUseCurrentAllegiance()
  rooms.clearRoom()
  local backend = FkTest.createFakeRoom({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 })
  -- 原生测试客户端默认登记八席，补同步十人房的后两席。
  for seat = 9, 10 do
    local who = backend:getPlayers():at(seat - 1)
    ClientInstance:addPlayer({ who:getId(), who:getScreenName(), who:getAvatar(), true, 0 })
  end
  rooms.createRoom { mode = "ziqiao_heg_mode", backend = backend, realSelection = true,
    settings = { ziqiao_faction_ban_enabled = false } }
  run(function(room, cao)
    fixture.installBlankGenerals(room, { "wei", "wei", "wei", "wei", "shu" })
    fixture.installDualGenerals(room, cao, { main = caorui, deputy = "ziqiao_test__wei_2" })
    cao:hideGeneral(false)
    cao:hideGeneral(true)
    room:setPlayerProperty(cao, "kingdom", "unknown")
    room.current, cao.phase = cao, Player.Play
    cao:setChainState(true)

    local function expectOptions(expected)
      clientRoom.run(room, function(players)
        local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
        local handler = client.request_handlers.PlayCard:new(players[1])
        handler:setup()
        lu.assertTrue(handler:skillButtonValidity(xinggong))
        handler:selectSkill(xinggong, { selected = true })
        lu.assertEquals(handler.scene:getAllItems("Interaction")["1"].spec.options, expected)
        handler:_finish()
      end)
    end

    -- 未定势力时，即便明置有名额也不能预先把魏角色当作同势力。
    expectOptions({ "ziqiao-xinggong-reset" })
    fixture.installDualGenerals(room, room.players[5], { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2" })
    expectOptions({ "ziqiao-xinggong-reset" })
    cao:setChainState(false)
    expectOptions({ "ziqiao-xinggong-chain" })
    cao:revealGeneral(false)
    lu.assertEquals(cao.kingdom, "wild", "四魏已明置，第五人曹叡明置时应转野")
  end)
end

-- 保留引擎的回合准备和结束结算，在中间安排确定的伤害与牌堆顶。
local function turnWith(room, current, actions)
  room.current = current
  local turn = GameEvent.Turn:create(TurnData:new(current, "game_rule", {}))
  function turn:main() actions() end
  turn:exec()
end

local function judgeForOutsider(suit)
  run(function(room, cao, ally, _, _, outsider)
    outsider.hp = outsider.maxHp - 2
    local hp, hand = outsider.hp, outsider:getHandcardNum()
    local asks = 0
    fixture.withSkillRequests(room, huikuo, {
      askToChoosePlayers = function(_, who, params)
        lu.assertIs(who, cao)
        lu.assertTrue(params.cancelable)
        lu.assertTrue(table.contains(params.targets, outsider))
        asks = asks + 1
        return { outsider }
      end,
    }, function()
      turnWith(room, outsider, function()
        if suit == Card.Spade then
          room:damage { from = outsider, to = cao, damage = 1 }
          room:damage { from = outsider, to = ally, damage = 1 }
        else
          room:damage { from = outsider, to = ally, damage = 2 }
        end
        local top = room:printCard("ziqiao__slash", suit, 7)
        room:moveCards { ids = { top.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
      end)
      lu.assertEquals(asks, 1)
      turnWith(room, outsider, function() end)
      lu.assertEquals(asks, 1, "下一个空回合不能沿用前一回合的伤害")
    end)
    lu.assertEquals(outsider:getHandcardNum(), hand + (suit == Card.Spade and 2 or 0))
    lu.assertEquals(outsider.hp, hp + (suit == Card.Heart and 1 or 0))
  end)
end

function T:testHuikuoCountsTwoWeiVictimsAndBlackJudgmentDraws()
  judgeForOutsider(Card.Spade)
end

function T:testHuikuoCountsOneTwoPointHitAndRedJudgmentHeals()
  judgeForOutsider(Card.Heart)
end

function T:testHuikuoExcludesLostHpPreventedDamageAndOtherFactions()
  run(function(room, cao, ally, _, _, outsider)
    local armor = room:printCard("ziqiao__peace_spell", Card.Heart, 3)
    room:moveCardTo(armor, Card.PlayerEquip, ally, fk.ReasonJustMove)
    local allyHp = ally.hp
    fixture.withSkillRequests(room, huikuo, {
      askToChoosePlayers = function() error("魏势力仅受到一点伤害，不应询问恢廓") end,
    }, function()
      turnWith(room, outsider, function()
        room:damage { from = outsider, to = cao, damage = 1 }
        room:damage { from = outsider, to = ally, damage = 1, damageType = fk.FireDamage }
        lu.assertEquals(ally.hp, allyHp, "太平要术应防止这次属性伤害")
        room:loseHp(ally, 1)
        room:damage { from = cao, to = outsider, damage = 1 }
      end)
    end)
    lu.assertEquals(cao:usedSkillTimes(huikuo, Player.HistoryGame), 0)
  end)
end

return { name = "ziqiao_fa" }
