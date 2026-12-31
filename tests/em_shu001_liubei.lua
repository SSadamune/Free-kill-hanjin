-- EM(SHU001) 君刘备：静态数据/技能骨架验收。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local DATA = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.data.zhen_shi_lord_shu"

local LORD = "ziqiao_heg__em_shu001"
local ZHANGWU = "ziqiao__skill_em_shu001_1"
local TIANYI = "ziqiao__skill_em_shu001_2"
local JIZHAO = "ziqiao__skill_em_shu001_3"
local FLAG = "ziqiao__skill_em_shu001_flag"

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end
local function p(n) return FkTest.room.players[n] end
local function give(player, name, suit, number)
  local id
  inRoom(function()
    local card = FkTest.room:printCard(name, suit or Card.Spade, number or 7)
    FkTest.room:obtainCard(player, card, false, fk.ReasonJustMove)
    id = card.id
  end)
  return id
end

Testziqiao_em_shu001_liubei = {
  setup = function()
    Fk.currentResponsePattern = nil
    local room = support.initZiqiaoRoom()
    inRoom(function()
      skill_test.installBlankGenerals(room, {
        "shu", "shu", "shu", "shu", "qun", "qun", "qun", "qun",
      })
      room.current = room.players[1]
      room.players[1]:revealGeneral(false)
    end)
  end,
  tearDown = function()
    Fk.currentResponsePattern = nil
    support.clearRoom()
  end,
}

function Testziqiao_em_shu001_liubei:testStaticFragment()
  lu.assertEquals(DATA.generalCount, 1)
  lu.assertEquals(DATA.skillCount, 3)
  lu.assertEquals(DATA.kingdoms[1], "shu")
  local general = assert(DATA.generals[1])
  lu.assertEquals(general.id, LORD)
  lu.assertEquals(general.number, "EM(SHU001)")
  lu.assertTrue(general.is_lord)
  lu.assertEquals(general.lord_kingdoms[1], "shu")
  lu.assertEquals(#DATA.versions, 1)
  lu.assertEquals(DATA.versions[1].normal, "ziqiao_heg__shu001")
  lu.assertEquals(DATA.versions[1].lord, LORD)
end

function Testziqiao_em_shu001_liubei:testSkillsAndDragonPhoenixIdentity()
  for _, name in ipairs({ ZHANGWU, TIANYI, JIZHAO, FLAG }) do
    lu.assertNotNil(Fk.skills[name], "missing skill skeleton: " .. name)
  end
  local description = Fk:getDescription(FLAG)
  for _, name in ipairs({ "武圣", "咆哮", "龙胆", "铁骑", "烈勇", "狂骨" }) do
    lu.assertNotNil(description:find("“" .. name .. "”", 1, true))
  end
  local card = assert(Fk.all_card_types["ziqiao__dragon_phoenix"])
  lu.assertEquals(card.type, Card.TypeEquip)
  lu.assertEquals(card.display_name or Fk:translate(card.name), "飞龙夺凤")
end

function Testziqiao_em_shu001_liubei:testTianyiSplitsOnlyDragonPhoenixMove()
  local room, lord, other = FkTest.room, p(1), p(2)
  local dragon = give(other, "ziqiao__dragon_phoenix", Card.Spade, 2)
  local jink = give(other, "ziqiao__jink", Card.Heart, 3)
  inRoom(function()
    room:handleAddLoseSkills(lord, TIANYI, nil, false, true)
    room:moveCards {
      from = other, ids = { dragon, jink }, toArea = Card.DiscardPile,
      moveReason = fk.ReasonJustMove, moveVisible = true,
    }
  end)
  lu.assertEquals(room:getCardArea(dragon), Card.PlayerHand)
  lu.assertIs(room:getCardOwner(dragon), lord)
  lu.assertEquals(room:getCardArea(jink), Card.DiscardPile)
end


function Testziqiao_em_shu001_liubei:testTianyueRedirectsNormalEquipmentUse()
  local room, lord, other = FkTest.room, p(1), p(2)
  local dragon = give(other, "ziqiao__dragon_phoenix", Card.Spade, 2)
  inRoom(function()
    room:handleAddLoseSkills(lord, TIANYI, nil, false, true)
    room:useCard { from = other, tos = { other }, card = Fk:getCardById(dragon) }
  end)
  lu.assertEquals(room:getCardArea(dragon), Card.PlayerHand)
  lu.assertIs(room:getCardOwner(dragon), lord)
end

function Testziqiao_em_shu001_liubei:testTianyueRedirectsExchangedEquipment()
  local room, lord, owner, recipient, chooser = FkTest.room, p(1), p(2), p(3), p(4)
  local dragon = give(owner, "ziqiao__dragon_phoenix")
  local otherWeapon = give(recipient, "ziqiao__crossbow")
  inRoom(function()
    room:useCard { from = owner, tos = { owner }, card = Fk:getCardById(dragon) }
    room:useCard { from = recipient, tos = { recipient }, card = Fk:getCardById(otherWeapon) }
    room:handleAddLoseSkills(lord, TIANYI, nil, false, true)
    room:swapAllCards(chooser, { owner, recipient }, "test", "e")
  end)
  lu.assertEquals(room:getCardArea(dragon), Card.PlayerHand)
  lu.assertIs(room:getCardOwner(dragon), lord)
  lu.assertEquals(room:getCardArea(otherWeapon), Card.PlayerEquip)
  lu.assertIs(room:getCardOwner(otherWeapon), owner)
end

local function checkMixedDiscard(beiFirst)
  local room, other = FkTest.room, p(3)
  local bei, xie = p(beiFirst and 1 or 2), p(beiFirst and 2 or 1)
  local tianshou = "ziqiao__skill_em_han001_3"
  local dragon = give(other, "ziqiao__dragon_phoenix")
  local seal = give(other, "ziqiao__jade_seal")
  local jink = give(other, "ziqiao__jink")
  local completed = inRoom(function()
    room:handleAddLoseSkills(p(1), beiFirst and TIANYI or tianshou, nil, false, true)
    room:handleAddLoseSkills(p(2), beiFirst and tianshou or TIANYI, nil, false, true)
    local start = room.logic.current_event_id
    local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
    local count = Discard.discardAndCount(other, { dragon, seal, jink }, "test")
    lu.assertEquals(count, 3, "天钺与天授改写去向后仍计入原弃置")
    local mixed = room.logic:getEventsByRule(GameEvent.MoveCards, 1, function(e)
      return not e.interrupted and #e.data == 3 and e.data[1].from == other
    end, start)
    lu.assertEquals(#mixed, 1, "三张牌应在同一批移牌中分别结算")
    for _, move in ipairs(mixed[1].data) do
      lu.assertIs(move.class, MoveCardsData, "拆分后每组都应保留引擎移牌类型")
    end
    return true
  end)
  lu.assertTrue(completed)
  lu.assertTrue(table.contains(bei:getCardIds("h"), dragon))
  lu.assertTrue(table.contains(xie:getCardIds("e"), seal))
  lu.assertEquals(room:getCardArea(jink), Card.DiscardPile)
end

function Testziqiao_em_shu001_liubei:testTianyueBeforeTianshouInMixedDiscard()
  checkMixedDiscard(true)
end

function Testziqiao_em_shu001_liubei:testTianshouBeforeTianyueInMixedDiscard()
  checkMixedDiscard(false)
end

function Testziqiao_em_shu001_liubei:testFlagGivesTwoCardsAndTemporarySkill()
  local room, lord, other = FkTest.room, p(1), p(2)
  local first = give(other, "ziqiao__jink", Card.Heart, 2)
  local second = give(other, "ziqiao__crossbow", Card.Club, 3)
  inRoom(function()
    room:moveCardTo(second, Card.PlayerEquip, other, fk.ReasonJustMove)
    room:handleAddLoseSkills(lord, ZHANGWU, nil, false, true)
    room:handleAddLoseSkills(other, FLAG, nil, false, true)
    lu.assertTrue(other:hasSkill(FLAG))
  end)
  skill_test.withSkillRequests(room, FLAG, {
    askToChoice = function(self, who, params, original)
      if params.skill_name == FLAG then
        lu.assertTrue(params.detailed, "授技选项应在确认前显示技能说明")
        for _, skillName in ipairs(params.choices) do
          lu.assertNotEquals(Fk:translate(":" .. skillName), ":" .. skillName,
            "授技选项应有正式技能说明：" .. skillName)
        end
        return "ziqiao__skill_shu002_1"
      end
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      Fk.skills[FLAG]:onUse(room, {
        from = other, cards = { first, second }, tos = {},
      })
    end)
  end)
  lu.assertTrue(table.contains(lord:getCardIds("h"), first))
  lu.assertTrue(table.contains(lord:getCardIds("h"), second))
  local assertMoveViews = __dofile("../../../tests/support/move_visibility.lua")
  assertMoveViews(first, Card.PlayerHand, Card.PlayerHand, { other, lord })
  assertMoveViews(second, Card.PlayerEquip, Card.PlayerHand, room.players)
  lu.assertTrue(other:hasSkill("ziqiao__skill_shu002_1"))
  local mark = "@!!" .. FLAG
  lu.assertEquals(lord:getMark(mark), "旗")
  lu.assertEquals(other:getMark(mark), 0)
  inRoom(function() room:handleAddLoseSkills(lord, "-" .. ZHANGWU, nil, false, true) end)
  lu.assertEquals(lord:getMark(mark), 0)
end

function Testziqiao_em_shu001_liubei:testTianyueRedirectsGiftBeforeRecipientGainsIt()
  local room, lord, other = FkTest.room, p(1), p(2)
  local dragon = give(lord, "ziqiao__dragon_phoenix")
  local jink = give(lord, "ziqiao__jink")
  local before = lord:getHandcardNum()
  local destinations = {}
  inRoom(function()
    room:handleAddLoseSkills(lord, TIANYI, nil, false, true)
    local start = room.logic.current_event_id
    room:moveCards {
      from = lord, to = other, ids = { dragon, jink }, toArea = Card.PlayerHand,
      moveReason = fk.ReasonGive, proposer = lord,
    }
    room.logic:getEventsByRule(GameEvent.MoveCards, 1, function(e)
      for _, move in ipairs(e.data) do
        for _, info in ipairs(move.moveInfo) do
          if info.cardId == dragon then table.insert(destinations, move.toArea) end
        end
      end
      return false
    end, start)
  end)
  lu.assertEquals(destinations, { Card.DrawPile }, "受牌者不能先得到再失去【飞龙夺凤】")
  lu.assertEquals(room.draw_pile[#room.draw_pile], dragon)
  lu.assertIs(room:getCardOwner(jink), other)
  lu.assertEquals(lord:getHandcardNum(), before)
end

function Testziqiao_em_shu001_liubei:testTianyueDistinguishesEquipmentUseFromSlashMaterial()
  local room, lord, other = FkTest.room, p(1), p(2)
  local dragon = give(lord, "ziqiao__dragon_phoenix")
  local before = lord:getHandcardNum()
  inRoom(function()
    room:handleAddLoseSkills(lord, TIANYI, nil, false, true)
    room:useCard { from = lord, tos = { lord }, card = Fk:getCardById(dragon) }
  end)
  lu.assertEquals(room:getCardArea(dragon), Card.PlayerEquip)
  lu.assertEquals(lord:getHandcardNum(), before - 1)
  inRoom(function()
    local slash = Fk:cloneCard("ziqiao__slash")
    slash:addSubcard(dragon)
    room:useCard { from = lord, tos = { other }, card = slash }
  end)
  lu.assertEquals(room.draw_pile[#room.draw_pile], dragon)
  lu.assertEquals(lord:getHandcardNum(), before + 1)
end

function Testziqiao_em_shu001_liubei:testTianyueReordersTopAndRewardsBottom()
  local room, lord = FkTest.room, p(1)
  for _, position in ipairs({1, -1}) do
    local dragon = give(lord, "ziqiao__dragon_phoenix")
    local before = lord:getHandcardNum()
    inRoom(function()
      room:handleAddLoseSkills(lord, TIANYI, nil, false, true)
      room:moveCards {ids = {dragon}, from = lord, toArea = Card.DrawPile,
        drawPilePosition = position, moveReason = fk.ReasonPut}
    end)
    lu.assertEquals(room.draw_pile[#room.draw_pile], dragon)
    lu.assertEquals(lord:getHandcardNum(), before + 1)
  end
end

function Testziqiao_em_shu001_liubei:testTianyueLeavesPrivatePileCardsAlone()
  local room, lord, owner = FkTest.room, p(1), p(2)
  local dragon = give(owner, "ziqiao__dragon_phoenix")
  inRoom(function()
    room:handleAddLoseSkills(lord, TIANYI, nil, false, true)
    owner:addToPile("test_soldiers", {dragon}, true)
    room:moveCardTo(dragon, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile)
  end)
  lu.assertEquals(room:getCardArea(dragon), Card.DiscardPile)
end

function Testziqiao_em_shu001_liubei:testFlagExpiresWhileInvalidAndPreservesOtherSources()
  local room, lord = FkTest.room, p(1)
  local granted = "ziqiao__skill_shu002_1"
  for seat = 2, 3 do
    local ally = p(seat)
    local a, b = give(ally, "ziqiao__jink"), give(ally, "ziqiao__jink")
    local done = inRoom(function()
      room:handleAddLoseSkills(lord, ZHANGWU, nil, false, true)
      room:handleAddLoseSkills(ally, FLAG, nil, false, true)
      skill_test.withSkillRequests(room, FLAG, {
        askToChoice = function() return granted end,
      }, function() Fk.skills[FLAG]:onUse(room, {from = ally, cards = {a, b}}) end)
      lu.assertTrue(ally:hasSkill(granted))
      if seat == 3 then ally:addSkill(granted) end
      room:invalidateSkill(ally, granted)
      room.logic:trigger(fk.TurnEnd, ally, {})
      if seat == 3 then lu.assertFalse(ally:hasSkill(granted)) end
      room:validateSkill(ally, granted)
      lu.assertEquals(ally:hasSkill(granted), seat == 3)
      return true
    end)
    lu.assertTrue(done)
  end
end

return { name = "ziqiao_em_shu001_liubei" }
