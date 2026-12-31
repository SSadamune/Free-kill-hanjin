local Support = __dofile("../../../tests/support/hegemony.lua")
local Skills = __dofile("../../../tests/support/skill_test.lua")
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
local PairHp = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
local name, guanning = "ziqiao__skill_ys005_1", "ziqiao_heg__ys005"
local guojia, caopi = "ziqiao_heg__wei006", "ziqiao_heg__wei014"
local yiji, fangzhu = "ziqiao__skill_wei006_2", "ziqiao__skill_wei014_2"

Testziqiao_yinshi_guanning = {}

function Testziqiao_yinshi_guanning:tearDown()
  if FkTest.room then Support.clearRoom() end
end

local function run(fn, main, kingdom)
  local room = Support.initBlankZiqiaoRoom({ "wei", "han", "shu", "wu", "qun", "jin", "shu", "wu" })
  local p, a = room.players[1], room.players[2]
  local ok, err
  FkTest.runInRoom(function()
    ok, err = pcall(function()
      Skills.installDualGenerals(room, p, { main = main or guojia, deputy = guanning, kingdom = kingdom or "wei" })
      p:hideGeneral(false)
      p:hideGeneral(true)
      room:setPlayerProperty(p, "kingdom", "unknown")
      room.general_pile = { caopi, "ziqiao_heg__wei007", "ziqiao_heg__wei009", "ziqiao_heg__shu001", "ziqiao_heg__ys003" }
      Guest.ensure(room, room.general_pile)
      fn(room, p, a)
    end)
  end)
  if not ok then error(err, 0) end
end

-- revealGenerals 在真实流程中以阶段为收束边界；测试房间本身停在 Game 事件中。
local function inPlay(room, who, fn)
  local phase = GameEvent.Phase:create(PhaseData:new { who = who, phase = Player.Play })
  function phase:main()
    room.current, who.phase = who, Player.Play
    fn()
  end
  phase:exec()
end

local function withChange(room, p, fn, check)
  local calls, optional = 0, 0
  Skills.withSkillRequests(room, name, {
    askToSkillInvoke = function() optional = optional + 1 return false end,
    askToCustomDialog = function(_, who, params)
      calls = calls + 1
      local props = params.component.prop
      lu.assertIs(who, p)
      lu.assertTrue(props.isDeputy)
      lu.assertFalse(props.cancelable)
      lu.assertEquals(props.partner, guojia)
      lu.assertEquals(#props.candidates, 3)
      lu.assertTrue(table.contains(props.candidates, caopi))
      lu.assertFalse(table.contains(props.candidates, "ziqiao_heg__ys003"))
      if check then check() end
      return { general = caopi }
    end,
  }, fn)
  lu.assertEquals({ optional, calls }, { 0, 1 })
  lu.assertEquals({ p.general, p.deputyGeneral, p:getMark("__heg_deputy") }, { guojia, caopi, caopi })
  lu.assertFalse(p:hasSkill(name, true))
  lu.assertTrue(p:hasShownSkill(fangzhu))
  lu.assertTrue(Discard.contains(room, guanning))
  lu.assertFalse(table.contains(room.general_pile, caopi))
end

local function sequential(deputyFirst)
  run(function(room, p)
    lu.assertEquals(PairHp.single_fish(guanning, room), 3)
    lu.assertFalse(PairHp.qualifies(guanning, room))
    local max = p.maxHp
    withChange(room, p, function()
      p:revealGeneral(deputyFirst)
      lu.assertEquals(p.kingdom, "wei")
      lu.assertEquals(p:getMark("__heg_deputy"), guanning)
      lu.assertEquals(p.deputyGeneral, deputyFirst and guanning or "anjiang")
      lu.assertEquals(p.general, deputyFirst and "anjiang" or guojia)
      p:revealGeneral(not deputyFirst)
    end)
    lu.assertEquals(p.maxHp, max)
  end)
end

function Testziqiao_yinshi_guanning:testDeputyFirstDeclaresChosenKingdom()
  sequential(true)
end

function Testziqiao_yinshi_guanning:testMainFirstChangesOnlyOnSecondReveal()
  sequential(false)
end

function Testziqiao_yinshi_guanning:testCombinedRevealChangesExactlyOnce()
  run(function(room, p)
    withChange(room, p, function()
      inPlay(room, p, function() p:revealGenerals() end)
    end)
  end)
end

function Testziqiao_yinshi_guanning:testYijiDoesNotRetroactivelyOfferFangzhu()
  run(function(room, p, a)
    local attempts, received, hp = 0, 0, p.hp
    p:revealGeneral(true)
    p:prelightSkill(yiji, true)
    local hand = p:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", p) end
    local card = room:printCard("ziqiao__archery_attack", Card.Heart, 1)
    room:obtainCard(a, card, false, fk.ReasonJustMove)
    Skills.withSkillRequests(room, fangzhu, {
      askToChoosePlayers = function() attempts = attempts + 1 return {} end,
    }, function()
      withChange(room, p, function()
        Skills.withSkillRequests(room, yiji, {
          askToSkillInvoke = Util.TrueFunc,
          askToChooseCardsAndPlayers = function(_, who, params)
            lu.assertEquals({ who.general, who.deputyGeneral }, { guojia, guanning })
            received = #params.expand_pile
            return { who }, table.simpleClone(params.expand_pile)
          end,
        }, function()
          inPlay(room, a, function() Support.playCard(room, a, card, { p }) end)
        end)
      end, function()
        lu.assertEquals({ received, room:getCardArea(card.id) }, { 2, Card.DiscardPile })
      end)
      lu.assertEquals({ p.hp, attempts }, { hp - 1, 0 })
      room:damage { from = a, to = p, damage = 1 }
      lu.assertEquals(attempts, 1)
    end)
  end)
end

function Testziqiao_yinshi_guanning:testRehideStillChangesSameCardOnce()
  run(function(room, p, a)
    withChange(room, p, function()
      inPlay(room, a, function()
        room:useSkill(a, Fk.skills[yiji], function()
          p:revealGenerals()
          p:hideGeneral(true)
          p:revealGeneral(true)
          p:hideGeneral(true)
        end)
      end)
    end, function() lu.assertEquals(p.deputyGeneral, "anjiang") end)
  end)
end

function Testziqiao_yinshi_guanning:testMultipleKingdomsUseSelectionResult()
  local mengda = "ziqiao_heg__weishu079"
  run(function(room, p)
    lu.assertFalse(Selection.canPair(room, guanning, mengda, nil, p))
    for _, k in ipairs({ "wei", "shu" }) do
      lu.assertTrue(Selection.canPair(room, mengda, guanning, k, p))
    end
    lu.assertFalse(Selection.canPair(room, mengda, guanning, "wu", p))
    p:revealGeneral(true)
    lu.assertEquals({ p.kingdom, p.general, p.deputyGeneral }, { "shu", "anjiang", guanning })
    Skills.withSkillRequests(room, name, {
      askToCustomDialog = function(_, _, params)
        lu.assertEquals(params.component.prop.candidates, { "ziqiao_heg__shu001" })
        return {}
      end,
    }, function() p:revealGeneral(false) end)
    lu.assertEquals({ p.kingdom, p.deputyGeneral }, { "shu", "ziqiao_heg__shu001" })
  end, mengda, "shu")
end

function Testziqiao_yinshi_guanning:testRenwoLetsFujiaoUseBannedGuest()
  local huatuo = "ziqiao_heg__qun001"
  run(function(room, p)
    room:setBanner("all_kingdoms", { "shu", "wu", "han", "jin", "qun" })
    room:setBanner("ziqiao_banned_kingdoms", { "wei" })
    room:setPlayerMark(p, Hermit.mark, 1)
    lu.assertTrue(Selection.canPair(room, guojia, guanning, "wei", p))
    room.general_pile = { huatuo, "ziqiao_heg__ys003", "ziqiao_heg__ys001" }
    p:revealGeneral(true)
    lu.assertEquals(p.kingdom, "wei")
    Skills.withSkillRequests(room, name, {
      askToCustomDialog = function(_, _, params)
        lu.assertEquals(params.component.prop.candidates, { huatuo })
        return { general = huatuo }
      end,
    }, function() p:revealGeneral(false) end)
    lu.assertEquals({ p.kingdom, p.deputyGeneral }, { "wei", huatuo })
    lu.assertTrue(Guest.enteredAsGuest(room, huatuo))
  end)
end

function Testziqiao_yinshi_guanning:testLordAscensionCompletesReveal()
  run(function(room, p)
    p:revealGeneral(true)
    local lord = "ziqiao_heg__em_wei001"
    local calls = 0
    Skills.withSkillRequests(room, name, {
      askToCustomDialog = function(_, _, params)
        calls = calls + 1
        lu.assertEquals(params.component.prop.partner, lord)
        return { general = caopi }
      end,
    }, function()
      lu.assertTrue(Ascension.ascend(room, p, lord, "wei", { kind = "lord" }))
    end)
    lu.assertEquals({ calls, p.general, p.deputyGeneral }, { 1, lord, caopi })
  end, "ziqiao_heg__wei001")
end

function Testziqiao_yinshi_guanning:testNoChangeForNewCardInSamePosition()
  run(function(room, p, a)
    local calls = 0
    Skills.withSkillRequests(room, name, {
      askToCustomDialog = function() calls = calls + 1 return {} end,
    }, function()
      inPlay(room, a, function()
        room:useSkill(a, Fk.skills[yiji], function()
          p:revealGenerals()
          Change.changeTo(room, p, true, caopi)
        end)
      end)
    end)
    lu.assertEquals({ calls, p.deputyGeneral }, { 0, caopi })
    lu.assertTrue(Discard.contains(room, guanning))
  end)
end

function Testziqiao_yinshi_guanning:testFujiaoFollowsItsOwnCardWhenSlotsExchange()
  run(function(room, p, a)
    local calls = 0
    Skills.withSkillRequests(room, name, {
      askToCustomDialog = function(_, _, params)
        calls = calls + 1
        lu.assertFalse(params.component.prop.isDeputy)
        lu.assertEquals(params.component.prop.partner, guojia)
        return { general = caopi }
      end,
    }, function()
      inPlay(room, a, function()
        room:useSkill(a, Fk.skills[yiji], function()
          p:revealGenerals()
          assert(Exchange.exchange(room, { player = p, isDeputy = false }, { player = p, isDeputy = true }))
        end)
      end)
    end)
    lu.assertEquals({ calls, p.general, p.deputyGeneral }, { 1, caopi, guojia })
  end)
end

return { name = "ziqiao_yinshi_guanning" }
