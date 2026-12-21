local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local clients = __dofile("../../../tests/support/client_room.lua")
local A = require "packages.qiao.pkg.qiao_mode.rules.ascension"
local V = require "packages.qiao.pkg.qiao_mode.rules.general_versions"
local W = require "packages.qiao.pkg.qiao_mode.rules.wild_lord"
local S = require "packages.qiao.pkg.qiao_bingqing.fa_simayi"
local H = require "packages.hegemony.util"
Testqiao_fa_wild_lord = {
  setup = function()
    rooms.createRoom {mode = "qiao_heg_mode", realSelection = true,
      settings = { qiao_faction_ban_enabled = false, qiao_lord_ascension_policy = "qiao_lord_ascension_enabled" }}
  end, tearDown = rooms.clearRoom,
}

local function run(fn)
  local done = false
  FkTest.runInRoom(function()
    local room = FkTest.room
    fixture.installBlankGenerals(room, {"wei","jin","shu","wu","han","qun","shu","qun"})
    fn(room, table.unpack(room.players))
    done = true
  end)
  lu.assertTrue(done)
end

local function normal(room, p, faction)
  fixture.installDualGenerals(room, p, {main = "qiao_heg__" .. (faction == "wei" and "wei002" or "jin009"),
    deputy = "qiao_test__" .. faction .. "_2"})
end
local function ascend(room, p)
  normal(room, p, "wei")
  local oldMark = p:getMark("@!!wild")
  lu.assertTrue(A.ascend(room, p, W.general, "wei", {kind = "lord"}))
  lu.assertEquals(p.kingdom, "wild")
  lu.assertEquals(p.role, "wild")
  lu.assertEquals(p:getMark("@!!wild"), oldMark)
end

function Testqiao_fa_wild_lord:testOnlyOneVersionBothFamiliesAndNaturalWildJoins()
  run(function(room, p, jin, ally, exclusive)
    for _, name in ipairs({"wei002","jin009"}) do lu.assertEquals(V.lord_version("qiao_heg__" .. name), W.general) end
    lu.assertTrue(Fk.generals[W.general].hidden)
    ascend(room, p)
    normal(room, jin, "jin")
    lu.assertNil(A.lord_candidate(room, jin, "jin"))
    lu.assertFalse(A.ascend(room, jin, W.general, "jin", {kind = "succession"}))
    for i = 5, 8 do room:setPlayerProperty(room.players[i], "kingdom", "shu") end
    ally:hideGeneral(false)
    ally:hideGeneral(true)
    room:setPlayerProperty(ally, "kingdom", "unknown")
    room:setPlayerProperty(ally, "role_shown", false)
    ally:revealGeneral(false)
    lu.assertEquals(ally.kingdom, "wild")
    lu.assertTrue(H.compareKingdomWith(p, ally))
    -- 已加入别国的野势力成员再次明置副将，原蜀势力即便已有四人亦不改国号。
    local foreign = assert(table.find(H.wildKingdoms, function(country) return country ~= p.role end))
    fixture.installDualGenerals(room, exclusive, {main = "qiao_test__shu_3", deputy = "qiao_test__shu_4"})
    exclusive:hideGeneral(true)
    room:setPlayerProperty(exclusive, "kingdom", "wild")
    room:setPlayerProperty(exclusive, "role", foreign)
    room:setPlayerMark(exclusive, "__heg_join_wild", 1)
    exclusive:revealGeneral(true)
    lu.assertEquals(exclusive.role, foreign)
    lu.assertFalse(H.compareKingdomWith(p, exclusive))
  end)
end

function Testqiao_fa_wild_lord:testHumanVsAIBlocksWildLordAtBothWindowsAndPreservesWeiSuccession()
  run(function(room, sima, victim, caopi)
    local Modes = require "packages.qiao.pkg.qiao_mode.modes"
    room.settings.gameMode = Modes.humanVsAI
    normal(room, sima, "wei")
    sima:hideGeneral(false)
    room:setPlayerMark(sima, A.TURNS_MARK, 0)
    local prompted = false
    fixture.withSkillRequests(room, "heg_rule", {
      askToOptions = function(_, who, params)
        lu.assertIs(who, sima)
        lu.assertFalse(table.contains(params.options, A.ASCEND_ACCEPT))
        lu.assertTrue(table.contains(params.options, "revealMain:::qiao_heg__wei002"))
        prompted = true
        return {}
      end,
    }, function() A.on_turn_start(room, sima) end)
    lu.assertTrue(prompted)
    lu.assertFalse(A.ascend(room, sima, W.general, "wei", {kind = "lord"}))
    fixture.installDualGenerals(room, victim, {main = "qiao_heg__em_wei001", deputy = "qiao_test__wei_2"})
    fixture.installDualGenerals(room, caopi, {main = "qiao_heg__wei014", deputy = "qiao_test__wei_2"})
    lu.assertNil(A.lord_candidate(room, sima, "wei"))
    lu.assertFalse(A.ascend(room, sima, W.general, "wei", {kind = "succession"}))
    fixture.withSkillRequests(room, A.RULE_SKILL, {
      askToChoice = function(_, who)
        lu.assertIs(who, caopi)
        return A.ASCEND_ACCEPT
      end,
    }, function() A.on_before_game_over(room, victim, {}) end)
    lu.assertEquals(caopi.general, "qiao_heg__em_wei014")
    lu.assertEquals(caopi.kingdom, "wei")
    lu.assertEquals(A.actual_main(sima), "qiao_heg__wei002")
    lu.assertEquals(sima.kingdom, "wei")
  end)
end

function Testqiao_fa_wild_lord:testJinSuccessionAndNoConsumableWildMark()
  run(function(room, victim, candidate, member)
    fixture.installDualGenerals(room, victim, {main = "qiao_heg__em_jin001", deputy = "qiao_test__jin_2"})
    normal(room, candidate, "jin")
    room:setPlayerProperty(member, "kingdom", "jin")
    local before = candidate:getMark("@!!wild")
    fixture.withSkillRequests(room, A.RULE_SKILL, {
      askToChoice = function(_, asker) return asker == candidate and A.ASCEND_ACCEPT or "Cancel" end,
    }, function() A.on_before_game_over(room, victim, {}) end)
    lu.assertEquals(candidate.general, W.general)
    lu.assertEquals(candidate:getMark("@!!wild"), before)
    lu.assertTrue(H.compareKingdomWith(candidate, member))
  end)
end

function Testqiao_fa_wild_lord:testBottomActualUsePrivateReconnectAndResponseScope()
  run(function(room, p, other)
    ascend(room, p)
    room.current, p.phase = p, Player.Play
    room:loseHp(p, 1)
    local id = assert(table.find(room.draw_pile, function(cid) return Fk:getCardById(cid).trueName == "peach" end))
    room:moveCards {ids = {id}, toArea = Card.DrawPile, drawPilePosition = -1, moveReason = fk.ReasonPut}
    local cards = S.window(room, p)
    lu.assertEquals(#cards, 3)
    lu.assertEquals(cards[1], id)
    local private = cbor.decode(room:serialize(p).players[p.id].mark)[S.view]
    lu.assertEquals(private, cards)
    lu.assertNil(cbor.decode(room:serialize(other).players[p.id].mark)[S.view])
    local reply
    clients.run(room, function(players, client)
      local me = players[p.seat]
      me:setMark(S.view, private)
      lu.assertEquals(S.window(client, me), cards)
      lu.assertEquals(S.window(client, players[other.seat]), {})
      local board = Fk:getBoardGame("qiao_heg_mode").client_klass:new(ClientInstance.client)
      local handler = board.request_handlers.PlayCard:new(me)
      handler:setup()
      lu.assertTrue(handler:skillButtonValidity(S.bottom))
      handler:selectSkill(S.bottom, {selected = true})
      lu.assertTrue(handler:cardValidity(id))
      handler:update("CardItem", id, "click", {selected = true})
      if #handler.selected_targets == 0 and handler:targetValidity(me.id) then
        handler:update("Photo", me.id, "click", {selected = true})
      end
      lu.assertTrue(handler:feasible())
      local notify = ClientInstance.notifyUI
      ClientInstance.notifyUI = function(_, command, data)
        if command == "ReplyToServer" then reply = data end
      end
      local ok, err = pcall(handler.doOKButton, handler)
      ClientInstance.notifyUI = notify
      handler:_finish()
      assert(ok, err)
    end)
    lu.assertFalse(Fk.skills[S.bottom]:enabledAtResponse(p, true))
    lu.assertTrue(Fk.skills[S.bottom]:enabledAtResponse(p, false))
    local hp = p.hp
    room:handleUseCardReply(p, assert(reply))
    lu.assertEquals(p.hp, hp + 1)
    lu.assertEquals(room:getCardArea(id), Card.DiscardPile)
    lu.assertEquals(p:getMark(S.used), 1)
    lu.assertFalse(table.contains(S.window(room, p), id))
    room:setPlayerMark(p, S.decrease, 3)
    lu.assertEquals(S.window(room, p), {})
    lu.assertFalse(Fk.skills[S.bottom]:enabledAtPlay(p))
  end)
end

function Testqiao_fa_wild_lord:testZanshiRejectsStaleWrongPatternAndPureResponseWithoutSpending()
  run(function(room, p, other)
    ascend(room, p)
    room.current, other.phase, p.phase = other, Player.Play, Player.NotActive
    local jink = room:printCard("qiao__jink", Card.Heart, 2).id
    local function putBottom(id)
      room:moveCards {ids = {id}, toArea = Card.DrawPile, drawPilePosition = -1, moveReason = fk.ReasonPut}
    end
    putBottom(jink)
    local reply = {card = {skill = S.bottom, subcards = {jink}}, targets = {}}
    local function rejected(params)
      lu.assertEquals(room:handleUseCardReply(p, reply, params), S.bottom)
      lu.assertEquals(p:getMark(S.used), 0)
      lu.assertEquals(room:getCardArea(jink), Card.DrawPile)
    end
    rejected()
    rejected({pattern = "peach"})
    rejected({pattern = "jink", is_response = true})
    for i = 1, 3 do putBottom(room:printCard("qiao__slash", Card.Spade, i).id) end
    lu.assertFalse(table.contains(S.window(room, p), jink))
    rejected({pattern = "jink"})
  end)
end

function Testqiao_fa_wild_lord:testBorrowOnlyPresentFactionsAndPermanentGiftForLonelyEnemy()
  run(function(room, p, victim)
    ascend(room, p)
    p:drawCards(2, "test")
    room:setPlayerProperty(victim, "kingdom", "wei")
    lu.assertTrue(S.canBorrow(p, "wei"))
    lu.assertTrue(S.canBorrow(p, "shown"))
    lu.assertFalse(S.canBorrow(p, "hidden"))
    room:killPlayer {who = victim, killer = p}
    lu.assertTrue(p:hasSkill(S.gifts.wei))
    lu.assertFalse(S.canBorrow(p, "wei"))
  end)
end

-- 在死亡后技能发动前观察，避免只检查最终结果而漏掉提前发奖。
local function observeBeforeSpoils(room, p, victim, gift)
  local state = {}
  local observer = fk.CreateSkill {name = "#qiao_fenshi_death_probe"}
  observer:addEffect(fk.Deathed, {
    global = true,
    can_refresh = function(self, event, target, player) return target == victim and player == p end,
    on_refresh = function()
      state.owned = p:hasSkill(gift)
      state.hand = p:getHandcardNum()
    end,
  })
  room:addSkill(observer:createSkill())
  return state
end

local function killHiddenHan(room, p, victim, ownsLianji)
  fixture.installDualGenerals(room, p, {main = "qiao_heg__wei002", deputy = "qiao_heg__weiwu050", kingdom = "wei"})
  lu.assertTrue(A.ascend(room, p, W.general, "wei", {kind = "lord"}))
  lu.assertTrue(p:hasSkill("qiao__skill_weiwu050_1"))
  if ownsLianji then room:handleAddLoseSkills(p, S.gifts.han) end
  lu.assertEquals(p:hasSkill(S.gifts.han), ownsLianji)
  victim:hideGeneral(false)
  victim:hideGeneral(true)
  room:setPlayerProperty(victim, "kingdom", "unknown")
  room:setPlayerMark(victim, "__heg_kingdom", "han")
  lu.assertEquals({victim.general, victim.deputyGeneral}, {"anjiang", "anjiang"})
  local hand = p:getHandcardNum()
  local beforeReward = observeBeforeSpoils(room, p, victim, S.gifts.han)
  room:killPlayer {who = victim, killer = p}
  lu.assertEquals(beforeReward, {owned = ownsLianji, hand = hand}, "进入死亡后时机前不得获技或摸牌")
  lu.assertEquals(victim.kingdom, "han")
  lu.assertTrue(table.contains(p:getTableMark("qiao_gongao_dead-turn"), victim.id))
  return p:getHandcardNum() - hand
end

function Testqiao_fa_wild_lord:testHiddenSoloHanGrantsLianjiDespiteGongao()
  run(function(room, p)
    lu.assertEquals(killHiddenHan(room, p, room.players[5], false), 0)
    lu.assertTrue(p:hasSkill(S.gifts.han))
  end)
end

function Testqiao_fa_wild_lord:testHiddenSoloHanDrawsThreeForOwnedLianjiDespiteGongao()
  run(function(room, p)
    lu.assertEquals(killHiddenHan(room, p, room.players[5], true), 3)
  end)
end

function Testqiao_fa_wild_lord:testHiddenHanWithAllyOnlyTriggersGongao()
  run(function(room, p, victim)
    local ally = room.players[5]
    fixture.installDualGenerals(room, victim, {main = "qiao_test__han_3", deputy = "qiao_test__han_4"})
    local hp = ally.hp
    lu.assertEquals(killHiddenHan(room, p, victim, false), 0)
    lu.assertEquals(ally.hp, hp - 1)
    lu.assertFalse(p:hasSkill(S.gifts.han))
  end)
end

function Testqiao_fa_wild_lord:testRealDyingWindowBorrowsWanshaAndPutsPaymentOnBottom()
  local dying = require "packages.qiao.pkg.qiao_generals.util.qun_dying"
  run(function(room, p, target, witness)
    ascend(room, p)
    room.current, p.phase = p, Player.Play
    local id = p:drawCards(1, "test")[1]
    local restrictions, paid = 0, 0
    local original = room.askToUseCard
    function room:askToUseCard(asker, params)
      if params.pattern == "peach" or (params.pattern or ""):find("peach", 1, true) then
        if table.contains(target:getTableMark(dying.WANSHA_MARK), p.id) then restrictions = restrictions + 1 end
        return nil
      end
      return original(self, asker, params)
    end
    fixture.withSkillRequests(room, S.banner, {askToCards = function(_, actor, params)
      if params.prompt == "#qiao-fenshi-pay:::" .. S.gifts.qun then paid = paid + 1; return {id} end
      return {}
    end}, function()
      room:loseHp(target, target.hp)
    end)
    room.askToUseCard = original
    lu.assertEquals(paid, 1)
    lu.assertTrue(restrictions > 0)
    lu.assertEquals(room.draw_pile[#room.draw_pile], id)
    lu.assertFalse(p:hasSkill(S.gifts.qun))
  end)
end

function Testqiao_fa_wild_lord:testZhibianRequiresAnotherPlayersTurnDeathAndStillGrantsTurnWithoutCrown()
  run(function(room, p, current, victim)
    ascend(room, p)
    local name = "qiao__skill_em_am_wei002_jin009_3"
    local crown = table.find(Fk:getAllCardIds(), function(id) return Fk:getCardById(id).name == "qiao__xuwang_zhimian" end)
    room:moveCardTo(crown, Card.PlayerHand, current, fk.ReasonJustMove)
    local function turn(actor, body)
      room.current = actor
      local e = GameEvent.Turn:create(TurnData:new(actor, "game_rule", {}))
      function e:main() body() end
      e:exec()
    end
    fixture.withSkillRequests(room, name, {askToSkillInvoke = function() return true end}, function()
      turn(current, function() end)
      lu.assertEquals(S.limit(p), 3)
      turn(current, function()
        current:gainAnExtraTurn(true, "qiao__threaten_emperor")
        room:killPlayer{who = victim}
      end)
      lu.assertEquals(S.limit(p), 2)
      lu.assertEquals(room:getCardOwner(crown).id, current.id)
      lu.assertEquals(room.extra_turn_list[1].reason, name)
      lu.assertEquals(room.extra_turn_list[2].reason, "qiao__threaten_emperor")
    end)
  end)
end

function Testqiao_fa_wild_lord:testZhibianKeepsBothTreasuresWhenJubaoProtectsCrown()
  run(function(room, p, sunquan, victim)
    ascend(room, p)
    fixture.installDualGenerals(room, sunquan, {main = "qiao_heg__em_wu001", deputy = "qiao_test__wu_2"})
    local crown = assert(table.find(Fk:getAllCardIds(), function(id) return Fk:getCardById(id).name == "qiao__xuwang_zhimian" end))
    local old = room:printCard("qiao__bronze_sparrow", Card.Heart, 2).id
    room:moveCardTo(old, Card.PlayerEquip, p, fk.ReasonJustMove)
    room:moveCardTo(crown, Card.PlayerEquip, sunquan, fk.ReasonJustMove)
    local name = "qiao__skill_em_am_wei002_jin009_3"
    room.current = sunquan
    local turn = GameEvent.Turn:create(TurnData:new(sunquan, "game_rule", {}))
    function turn:main() room:killPlayer{who = victim} end
    fixture.withSkillRequests(room, name, {askToSkillInvoke = function() return true end}, function() turn:exec() end)
    lu.assertEquals(p:getEquipments(Card.SubtypeTreasure), {old})
    lu.assertEquals(sunquan:getEquipments(Card.SubtypeTreasure), {crown})
    lu.assertEquals(S.limit(p), 2)
    lu.assertEquals(room.extra_turn_list[1].reason, name)
  end)
end

function Testqiao_fa_wild_lord:testUsesARealBottomJinkDuringAnotherPlayersTurn()
  run(function(room, p, attacker)
    ascend(room, p)
    room.current, attacker.phase = attacker, Player.Play
    local id = room:printCard("qiao__jink", Card.Heart, 2).id
    room:moveCards {ids = {id}, toArea = Card.DrawPile, drawPilePosition = -1, moveReason = fk.ReasonPut}
    local hp = p.hp
    FkTest.setNextReplies(p, {{card = {skill = S.bottom, subcards = {id}}, targets = {}}})
    room:useVirtualCard("slash", nil, attacker, p)
    lu.assertEquals(p.hp, hp)
    lu.assertEquals(room:getCardArea(id), Card.DiscardPile)
    lu.assertEquals(p:getMark(S.used), 1)
  end)
end

function Testqiao_fa_wild_lord:testBorrowLianjiUsesTwoDifferentCardsAndKeepsItsDamageRule()
  run(function(room, p, target, attacker)
    ascend(room, p)
    room.current, p.phase = p, Player.Play
    local cards = p:drawCards(2, "test")
    fixture.withSkillRequests(room, S.banner, {askToChoice = function() return S.gifts.han end}, function()
      fixture.withSkillRequests(room, "qiao__fenshi_selection", {
        askToUseActiveSkill = function(r, who, params, original)
          lu.assertEquals(params.extra_data.source, S.gifts.han)
          local reply = clients.confirmSelection(r, who, params, {cards[2]}, {target}, function(handler)
            lu.assertFalse(handler:cardValidity(cards[1]))
          end)
          FkTest.setNextReplies(who, {reply})
          return original(r, who, params)
        end,
      }, function()
        room:handleUseCardReply(p, {card = {skill = S.banner, subcards = {cards[1]}}, targets = {}})
      end)
    end)
    lu.assertEquals(room:getCardOwner(cards[2]).id, target.id)
    lu.assertEquals(room.draw_pile[#room.draw_pile], cards[1])
    local hp = target.hp
    room:damage{from = attacker, to = target, damage = 1}
    lu.assertEquals(target.hp, hp - 2)
    lu.assertFalse(p:hasSkill(S.gifts.han))
  end)
end

function Testqiao_fa_wild_lord:testBorrowCancellationPreservesBothCards()
  run(function(room, p)
    ascend(room, p)
    room.current, p.phase = p, Player.Play
    p:throwAllCards("h")
    local payment = p:drawCards(1, "test")[1]
    lu.assertFalse(Fk.skills[S.banner]:canUse(p))
    local material = p:drawCards(1, "test")[1]
    lu.assertTrue(Fk.skills[S.banner]:canUse(p))
    local requests = 0
    fixture.withSkillRequests(room, S.banner, {askToChoice = function() return S.gifts.han end}, function()
      fixture.withSkillRequests(room, "qiao__fenshi_selection", {
        askToUseActiveSkill = function(r, who, params, original)
          requests = requests + 1
          lu.assertTrue(params.cancelable)
          FkTest.setNextReplies(who, {""})
          return original(r, who, params)
        end,
      }, function()
        room:handleUseCardReply(p, {card = {skill = S.banner, subcards = {payment}}, targets = {}})
      end)
    end)
    lu.assertEquals(requests, 1)
    lu.assertEquals(room:getCardArea(payment), Card.PlayerHand)
    lu.assertEquals(room:getCardArea(material), Card.PlayerHand)
    lu.assertEquals(room:getCardOwner(payment).id, p.id)
    lu.assertEquals(room:getCardOwner(material).id, p.id)
  end)
end

local function shuSuccession(keep)
  local shu = require "packages.qiao.pkg.qiao_bingqing.fa_shu"
  run(function(room, p, victim, member)
    ascend(room, p)
    fixture.installDualGenerals(room, victim, {main = "qiao_heg__em_shu013", deputy = "qiao_test__shu_2"})
    local beforeReward = observeBeforeSpoils(room, p, victim, S.gifts.shu)
    local asked = {}
    fixture.withSkillRequests(room, shu.yanxi, {
      askToSkillInvoke = function(_, who, params)
        lu.assertEquals(params.prompt, "#qiao-yanxi-keep")
        lu.assertEquals(asked[who.id], nil)
        asked[who.id] = true
        -- 留蜀选择结束之后才知道蜀国会不会消亡。
        lu.assertFalse(p:hasSkill(S.gifts.shu))
        return keep and who == member
      end,
    }, function() room:killPlayer {who = victim, killer = p} end)
    lu.assertTrue(asked[member.id])
    local other = room.players[7]
    lu.assertTrue(asked[other.id])
    lu.assertTrue(H.compareKingdomWith(other, p))
    lu.assertEquals(member.kingdom, keep and "shu" or "wild")
    lu.assertFalse(beforeReward.owned, "君死转野完成后须等到死亡后技能发动时才可获得〖集智〗")
    lu.assertEquals(p:hasSkill(S.gifts.shu), not keep)
    lu.assertEquals(member:hasSkill(shu.zhanjue), keep)
  end)
end

function Testqiao_fa_wild_lord:testBorrowFangzhuCancelTargetKeepsReservedHand()
  run(function(room, p, attacker)
    ascend(room, p)
    fixture.installDualGenerals(room, attacker, {main = "qiao_test__wei_3", deputy = "qiao_test__wei_4"})
    local payment = p:drawCards(1, "test")[1]
    local offers = 0
    fixture.withSkillRequests(room, S.banner, {
      askToCards = function(_, _, params)
        if params.prompt == "#qiao-fenshi-pay:::" .. S.gifts.wei then return {payment} end
        return {}
      end,
    }, function()
      fixture.withSkillRequests(room, S.gifts.wei, {askToChoosePlayers = function(_, _, params)
        lu.assertTrue(params.cancelable)
        offers = offers + 1
        return {}
      end}, function() room:damage {from = attacker, to = p, damage = 1} end)
    end)
    lu.assertEquals(offers, 1)
    lu.assertEquals(room:getCardArea(payment), Card.PlayerHand)
    lu.assertEquals(room:getCardOwner(payment).id, p.id)
    lu.assertFalse(p:hasSkill(S.gifts.wei))
  end)
end

function Testqiao_fa_wild_lord:testBorrowYingshiPaysOnlyAfterSelectingDistinctRetrialCard()
  run(function(room, p, judged)
    ascend(room, p)
    local cards = p:drawCards(2, "test")
    local checks = 0
    local function judge(commit)
      local data = {who = judged, reason = "test", pattern = "."}
      fixture.withSkillRequests(room, S.banner, {askToCards = function(_, _, params)
        if params.prompt == "#qiao-fenshi-pay:::" .. S.gifts.shown then return {cards[1]} end
        return {}
      end}, function()
        fixture.withSkillRequests(room, S.gifts.shown, {askToCards = function(_, _, params)
          checks = checks + 1
          lu.assertTrue(params.cancelable)
          lu.assertFalse(Fk:getCardById(cards[1]):matchVSPattern(params.pattern))
          lu.assertTrue(Fk:getCardById(cards[2]):matchVSPattern(params.pattern))
          return commit and {cards[2]} or {}
        end}, function() room:judge(data) end)
      end)
      return data
    end
    judge(false)
    for _, card in ipairs(cards) do lu.assertEquals(room:getCardArea(card), Card.PlayerHand) end
    local result = judge(true)
    lu.assertEquals(checks, 2)
    lu.assertEquals(result.card.id, cards[2])
    lu.assertEquals(room:getCardArea(cards[2]), Card.DiscardPile)
    lu.assertEquals(room.draw_pile[#room.draw_pile], cards[1])
    lu.assertFalse(p:hasSkill(S.gifts.shown))
  end)
end

function Testqiao_fa_wild_lord:testShuLordDeathAllMembersJoinAtBuryAndGrantJizhi()
  shuSuccession(false)
end

function Testqiao_fa_wild_lord:testShuLordDeathOneMemberKeepsShuAndPreventsJizhi()
  shuSuccession(true)
end

function Testqiao_fa_wild_lord:testRemovedCharactersKeepTheirFactionWhenSimayiKillsALord()
  run(function(room, simayi, victim, shown, hidden, present)
    ascend(room, simayi)
    fixture.installDualGenerals(room, victim, {main = "qiao_heg__em_wei001", deputy = "qiao_test__wei_2"})
    fixture.installDualGenerals(room, hidden, {main = "qiao_test__wei_3", deputy = "qiao_test__wei_4"})
    hidden:hideGeneral(false)
    hidden:hideGeneral(true)
    room:setPlayerProperty(hidden, "kingdom", "unknown")
    room:setPlayerMark(hidden, "__heg_kingdom", "wei")
    fixture.installDualGenerals(room, shown, {main = "qiao_test__wei_1", deputy = "qiao_test__wei_2"})
    room:setPlayerProperty(present, "kingdom", "wei")
    room:setPlayerMark(shown, MarkEnum.PlayerRemoved .. "-turn", 1)
    room:setPlayerMark(hidden, MarkEnum.PlayerRemoved .. "-turn", 1)
    room:killPlayer {who = victim, killer = simayi}
    lu.assertTrue(W.isPublicMember(present))
    lu.assertEquals(shown.kingdom, "wei")
    room.logic:trigger(fk.TurnEnd, simayi, TurnData:new(simayi, "game_rule"))
    for _, player in ipairs({shown, hidden}) do
      lu.assertFalse(player:isRemoved())
      lu.assertNil(player.tag.qiao_jiaping_country)
      lu.assertNil(player.tag.qiao_departed_kingdom)
      lu.assertEquals(player:getMark(W.PUBLIC_MEMBER), 0)
      lu.assertEquals(player:getMark("__heg_kingdom"), "wei")
    end
    lu.assertEquals(shown.kingdom, "wei")
    lu.assertEquals(hidden.kingdom, "unknown")
  end)
end

function Testqiao_fa_wild_lord:testPublicMembershipAndFriendlyKillReward()
  run(function(room, lord, killer, victim)
    ascend(room, lord)
    W.join(room, killer, "wild")
    W.join(room, victim, "wild")
    clients.run(room, function(players)
      players[killer.seat].tag, players[victim.seat].tag = {}, {}
      lu.assertTrue(H.compareKingdomWith(players[killer.seat], players[victim.seat]))
    end)
    local before = killer:getHandcardNum()
    room:killPlayer {who = victim, killer = killer}
    lu.assertEquals(killer:getHandcardNum(), before + 3)
    lu.assertEquals(killer:getMark("qiao_baoshi_reward"), 1)
  end)
end

function Testqiao_fa_wild_lord:testLordDeathDoesNotRecruitAnUnrevealedCharacter()
  run(function(room, lord, victim, hidden)
    ascend(room, lord)
    fixture.installDualGenerals(room, hidden, {main = "qiao_test__wei_3", deputy = "qiao_test__wei_4"})
    hidden:hideGeneral(false)
    hidden:hideGeneral(true)
    room:setPlayerProperty(hidden, "kingdom", "unknown")
    room:setPlayerMark(hidden, "__heg_kingdom", "wei")
    local oldRole = hidden.role
    A.convert_to_wild(room, victim, "wei", "wild")
    lu.assertEquals(hidden.role, oldRole)
    lu.assertNil(hidden.tag.qiao_jiaping_country)
    lu.assertEquals(hidden:getMark("__heg_kingdom"), "wei")
    lu.assertEquals(hidden:getMark(W.PUBLIC_MEMBER), 0)
    local record = room:serialize(lord).players[hidden.id]
    lu.assertEquals(record.properties.role, oldRole)
    hidden:revealGeneral(false)
    lu.assertFalse(W.isPublicMember(hidden))
    lu.assertEquals(hidden.kingdom, "wei")
  end)
end

function Testqiao_fa_wild_lord:testZanshiStatusAndFenshiRows()
  run(function(room, p)
    ascend(room, p)
    S.refresh(room, p)
    local status = require("packages.qiao.pkg.qiao_mode.skill_status").forPlayer(p, true)
    local zanshi
    for _, state in ipairs(status) do
      if state.title == "攒势" then zanshi = state; break end
    end
    lu.assertNotNil(zanshi, "攒势应显示在角色状态栏")
    lu.assertEquals(zanshi.value, "0/3")
    room:setPlayerMark(p, S.used, 1)
    status = require("packages.qiao.pkg.qiao_mode.skill_status").forPlayer(p, true)
    for _, state in ipairs(status) do
      if state.title == "攒势" then zanshi = state; break end
    end
    lu.assertEquals(zanshi.value, "1/3")
    local rows = p:getMark(S.fenshi)
    lu.assertEquals(Fk:translate(S.fenshi), "纷势录")
    lu.assertNotEquals(Fk:translate(":" .. S.fenshi), ":" .. S.fenshi)
    local mark = Fk.qml_marks.qiao_fenshi
    lu.assertEquals(mark.how_to_show(S.fenshi, rows, p), "")
    lu.assertEquals(mark.qml(S.fenshi, rows, p).url, "packages/qiao/pkg/qiao_bingqing/qml/FenshiPanel.qml")
    lu.assertEquals(p:getMark("@!!" .. S.banner), 0)
    lu.assertEquals(type(rows), "table")
    lu.assertEquals(#rows, 8)
  end)
end

return {name = "qiao_fa_wild_lord"}
