-- QUN081 徐荣：剽戮、杀绝定向验收。
-- 规则依据：docs/rules/generals/qun081-xurong.md。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")

local XURONG = "ziqiao_heg__qun081"
local PIAOLU = "ziqiao__skill_qun081_1"
local SHAJUE = "ziqiao__skill_qun081_2"
local SELECT = "#ziqiao__skill_qun081_1_select"

local ZHEN_SHI = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.data.zhen_shi"

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function p(n) return FkTest.room.players[n] end

local function clearCards(player)
  local ids = player:getCardIds("he")
  if #ids > 0 then
    FkTest.room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove,
      "test", nil, false)
  end
end

local function give(player, name, suit, number)
  local id
  inRoom(function()
    local card = FkTest.room:printCard(name, suit or Card.Spade, number or 7)
    FkTest.room:obtainCard(player, card, false, fk.ReasonJustMove)
    id = card.id
  end)
  return id
end

local function prepare()
  Fk.currentResponsePattern = nil
  local room = support.createRoom {
    mode = "ziqiao_heg_mode",
    realSelection = true,
    settings = {
      ziqiao_faction_ban_enabled = false,
    },
  }
  inRoom(function()
    skill_test.installBlankGenerals(room, {
      "qun", "qun", "qun", "qun", "qun", "qun", "qun", "qun",
    })
    for _, player in ipairs(room.players) do clearCards(player) end
    skill_test.installDualGenerals(room, room.players[1], {
      main = XURONG,
      deputy = "ziqiao_test__qun_2",
      kingdom = "qun",
    })
  end)
  return room
end

Testziqiao_qun081_xurong = {
  setup = prepare,
  tearDown = function()
    Fk.currentResponsePattern = nil
    support.clearRoom()
  end,
}

function Testziqiao_qun081_xurong:testFormalRegistration()
  local pack = assert(Fk.packages.ziqiao_zhenshi)
  local entry = assert(table.find(ZHEN_SHI.generals, function(data)
    return data.id == XURONG
  end), "missing Xu Rong data entry")
  lu.assertEquals(entry.number, "QUN081")
  local general = assert(Fk.generals[XURONG])
  lu.assertIs(general.package, pack)
  lu.assertEquals(general.trueName, "徐荣")
  lu.assertEquals(general.kingdom, "qun")
  lu.assertEquals(general.maxHp, 4)
  lu.assertEquals(general.gender, General.Male)
  lu.assertTrue(table.contains(general:getSkillNameList(), PIAOLU))
  lu.assertTrue(table.contains(general:getSkillNameList(), SHAJUE))
  inRoom(function()
    lu.assertTrue(Fk:canUseGeneral(XURONG))
  end)
end

function Testziqiao_qun081_xurong:testPiaoluOnlyChosenTargetAndSelfMount()
  local room, player, target, other = FkTest.room, p(1), p(2), p(3)
  local mount = give(player, "ziqiao__jueying", Card.Spade, 5)
  local treasure = give(target, "ziqiao__bronze_sparrow", Card.Heart, 6)
  local savage = give(player, "ziqiao__savage_assault", Card.Spade, 7)
  inRoom(function()
    room:moveCardIntoEquip(player, mount, "test", true, player)
    room:moveCardIntoEquip(target, treasure, "test", true, target)
    room.current = player
    player.phase = Player.Play
    room:setBanner("RoundCount", 1)
  end)

  local client_room = __dofile("../../../tests/support/client_room.lua")
  skill_test.withSkillRequests(room, SELECT, {
    askToUseActiveSkill = function(self, who, params, original)
      local reply = client_room.confirmSelection(room, who, params, { mount }, { other }, function(handler)
        lu.assertEquals(handler.selected_targets, {})
        lu.assertEquals(handler.pendings, {})
        lu.assertFalse(handler:feasible())
        lu.assertTrue(handler:cardValidity(treasure))
        handler:update("CardItem", treasure, "click", { selected = true })
        lu.assertEquals(handler.selected_targets, { target.id })
        lu.assertFalse(handler:targetValidity(other.id))
        handler:update("CardItem", treasure, "click", { selected = false })
        handler:update("Photo", target.id, "click", { selected = false })
        handler:update("Photo", other.id, "click", { selected = true })
        lu.assertFalse(handler:cardValidity(treasure))
        lu.assertEquals(handler.pendings, { mount })
      end)
      FkTest.setNextReplies(who, { reply })
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      room:useCard(UseCardData:new {
        from = player, tos = { target, other }, card = Fk:getCardById(savage), extra_data = {},
      })
    end)
  end)

  lu.assertEquals(room:getCardArea(mount), Card.DiscardPile)
  lu.assertEquals(target.hp, target.maxHp - 1)
  lu.assertEquals(other.hp, other.maxHp - 2)
  lu.assertTrue(table.contains(target:getCardIds(Player.Equip), treasure))
end

-- 指定第一个目标后没有可支付的牌。后来得知目标的宝物，不补发询问。
function Testziqiao_qun081_xurong:testPiaoluDoesNotReopenWhenTreasureBecomesKnown()
  local room, player, target, other = FkTest.room, p(1), p(2), p(3)
  local treasure = give(target, "ziqiao__bronze_sparrow")
  local savage = give(player, "ziqiao__savage_assault")
  local calls, stages = 0, 0
  skill_test.withSkillRequests(room, SELECT, {
    askToUseActiveSkill = function() calls = calls + 1 return false end,
  }, function()
    inRoom(function()
      room.current = player
      local trigger = room.logic.trigger
      room.logic.trigger = function(self, event, from, data, ...)
        local result = trigger(self, event, from, data, ...)
        if event == fk.TargetSpecified and from == player and data.card.id == savage then
          stages = stages + 1
          if data.firstTarget then
            player.card_tracker:setCardKnown(treasure, target, Card.PlayerHand)
          end
        end
        return result
      end
      room:useCard { from = player, tos = { target, other }, card = Fk:getCardById(savage) }
      room.logic.trigger = trigger
    end)
  end)
  lu.assertEquals(stages, 2)
  lu.assertEquals(calls, 0)
end

-- 唯一候选是目标的【铜雀】。徐荣执行弃置，持牌人的自弃限制不应影响他。
local function checkPiaoluDiscard(area, prohibited)
  local room, player, target = FkTest.room, p(1), p(2)
  local treasure = give(target, "ziqiao__bronze_sparrow")
  local slash = give(player, "ziqiao__slash")
  inRoom(function()
    room.current, player.phase = player, Player.Play
    if area == Card.PlayerEquip then
      room:moveCardIntoEquip(target, treasure, "test", true, target)
    else
      player.card_tracker:setCardKnown(treasure, target, Card.PlayerHand)
    end
  end)
  local prohibit = __dofile("../../../tests/support/prohibit_discard.lua")
  prohibit(room, prohibited, treasure)
  local offered, preview = 0, nil
  skill_test.withSkillRequests(room, SELECT, {
    askToUseActiveSkill = function(_, who, params)
      offered = offered + 1
      lu.assertIs(who, player)
      lu.assertEquals(params.extra_data.otherEquips, { treasure })
      return true, { cards = { treasure }, targets = { target } }
    end,
  }, function()
    inRoom(function()
      local card = Fk:getCardById(slash)
      preview = Fk.skills[PIAOLU]:getSkeleton().ziqiaoTargetPreview(player, target, card)
      room:useCard { from = player, tos = { target }, card = card }
    end)
  end)
  local allowed = prohibited == target
  lu.assertEquals(offered, allowed and 1 or 0)
  lu.assertEquals(preview, allowed)
  lu.assertEquals(room:getCardArea(treasure), allowed and Card.DiscardPile or area)
  if not allowed then lu.assertIs(room:getCardOwner(treasure), target) end
  lu.assertEquals(target.hp, target.maxHp - (allowed and 2 or 1))
end

function Testziqiao_qun081_xurong:testPiaoluCannotDiscardProtectedEquip()
  checkPiaoluDiscard(Card.PlayerEquip, p(1))
end

function Testziqiao_qun081_xurong:testPiaoluCannotDiscardProtectedKnownHand()
  checkPiaoluDiscard(Card.PlayerHand, p(1))
end

function Testziqiao_qun081_xurong:testPiaoluEveryoneProhibitedEquip()
  checkPiaoluDiscard(Card.PlayerEquip, nil)
end

function Testziqiao_qun081_xurong:testPiaoluEveryoneProhibitedKnownHand()
  checkPiaoluDiscard(Card.PlayerHand, nil)
end

function Testziqiao_qun081_xurong:testPiaoluOwnerOnlyProhibitedEquip()
  checkPiaoluDiscard(Card.PlayerEquip, p(2))
end

function Testziqiao_qun081_xurong:testPiaoluOwnerOnlyProhibitedKnownHand()
  checkPiaoluDiscard(Card.PlayerHand, p(2))
end

function Testziqiao_qun081_xurong:testShajueObtainsActualDyingDamageCard()
  local room, player, source = FkTest.room, p(1), p(2)
  inRoom(function()
    player.hp = 1
    room.current = source
  end)
  local peach1 = give(player, "ziqiao__peach", Card.Heart, 2)
  local peach2 = give(player, "ziqiao__peach", Card.Diamond, 4)
  local slash = give(source, "ziqiao__slash", Card.Spade, 3)
  inRoom(function()
    room:moveCardTo({ slash }, Card.Processing, nil, fk.ReasonUse,
      "test", nil, true)
  end)
  FkTest.setNextReplies(player, {
    FkTest.ReplyCard(Fk:getCardById(peach1)),
    FkTest.ReplyCard(Fk:getCardById(peach2)),
  })

  skill_test.withSkillRequests(room, SHAJUE, {
    askToSkillInvoke = function(self, who, params, original)
      if params.skill_name == SHAJUE then return true end
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      room:damage {
        from = source, to = player, damage = 2,
        card = Fk:getCardById(slash), skillName = "test",
      }
    end)
  end)

  lu.assertTrue(player:isAlive(), "Xu Rong should survive after using the peach")
  lu.assertTrue(table.contains(player:getCardIds(Player.Hand), slash),
    "dying damage card should be in Xu Rong's hand")
end

return { name = "ziqiao_qun081_xurong" }
