local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local general = "ziqiao_heg__han045"
local kentun = "ziqiao__skill_han045_1"
local xunshou = "ziqiao__skill_han045_2"

local function run(fn)
  local finished = false
  FkTest.runInRoom(function()
    local room = FkTest.room
    fn(room, table.unpack(room.players))
    finished = true
  end)
  lu.assertTrue(finished)
end

Testziqiao_zongheng_duanwei = {
  setup = function()
    rooms.createRoom {
      mode = "ziqiao_heg_mode", realSelection = true,
      settings = { ziqiao_candidate_han = true, ziqiao_faction_ban_enabled = false },
    }
    run(function(room, p)
      fixture.installBlankGenerals(room, { "han", "wei", "wei", "shu" })
      fixture.installDualGenerals(room, p, { main = general, deputy = "ziqiao_test__han_2" })
      room.current = p
    end)
  end,
  tearDown = rooms.clearRoom,
}
local T = Testziqiao_zongheng_duanwei

function T:testPackAndGeneral()
  local g = Fk.generals[general]
  lu.assertEquals(g.package.name, "ziqiao_zongheng")
  lu.assertEquals({ g.kingdom, g.hp, g.gender, g.trueName }, { "han", 4, General.Male, "段煨" })
  lu.assertFalse(table.contains(FkTest.room.disabled_packs, g.package.name))
  lu.assertTrue(FkTest.room.players[1]:hasSkill(kentun))
  lu.assertTrue(FkTest.room.players[1]:hasSkill(xunshou))
  run(function(room)
    local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
    lu.assertTrue(Fk:canUseGeneral(general))
    lu.assertNotNil(room:getTag(Guest.key)[general])
  end)
end

local function playPhase(room, p, cards)
  table.insert(cards, "")
  FkTest.setNextReplies(p, cards)
  GameEvent.Turn:create(TurnData:new(p, "game_rule", { Player.Play })):exec()
end

function T:testKentunLastUseAndEmptyPhase()
  run(function(room, p, enemy)
    local weapon = room:printCard("ziqiao__crossbow", Card.Club, 1)
    local slash = room:printCard("ziqiao__slash", Card.Spade, 7)
    room:obtainCard(p, { weapon.id, slash.id }, false, fk.ReasonJustMove)
    local hand = p:getHandcardNum()
    fixture.withSkillRequests(room, kentun, { askToSkillInvoke = function() return true end }, function()
      playPhase(room, p, {
        { card = slash.id, targets = { enemy.id } },
        { card = weapon.id, targets = { p.id } },
      })
      lu.assertEquals(room:getCardArea(weapon.id), Card.PlayerEquip)
      lu.assertEquals(p:usedSkillTimes(kentun, Player.HistoryGame), 1)
      lu.assertEquals(p:getHandcardNum(), hand)
      playPhase(room, p, {})
      lu.assertEquals(p:usedSkillTimes(kentun, Player.HistoryGame), 1)
    end)
  end)
end

function T:testKentunMixedTargetsEvenIfEnemyIsCancelled()
  run(function(room, p, enemy)
    fixture.installDualGenerals(room, enemy, { main = "ziqiao_heg__qun007", deputy = "ziqiao_test__qun_2" })
    local chain = room:printCard("ziqiao__iron_chain", Card.Club, 11)
    room:obtainCard(p, chain, false, fk.ReasonJustMove)
    fixture.withSkillRequests(room, kentun, { askToSkillInvoke = function() error("混合目标不应询问垦屯") end }, function()
      playPhase(room, p, { { card = chain.id, targets = { p.id, enemy.id } } })
    end)
    lu.assertTrue(p.chained)
    lu.assertFalse(enemy.chained)
    lu.assertEquals(enemy:usedSkillTimes("ziqiao__skill_qun007_3", Player.HistoryGame), 1)
    lu.assertEquals(p:usedSkillTimes(kentun, Player.HistoryGame), 0)
  end)
end

function T:testXunshouDiscardsOnceAndHitsSource()
  run(function(room, p, source, ally, outsider)
    local card = room:printCard("ziqiao__slash", Card.Diamond, 8)
    room:obtainCard(p, card, false, fk.ReasonJustMove)
    local asks, hp, allyHp = 0, source.hp, ally.hp
    fixture.withSkillRequests(room, xunshou, { askToDiscard = function(_, chooser, params)
      lu.assertIs(chooser, p)
      lu.assertTrue(params.include_equip and params.cancelable)
      asks = asks + 1
      return asks == 1 and {} or { card.id }
    end }, function()
      room:damage { from = source, to = outsider, damage = 1 }
      lu.assertEquals(asks, 0)
      room:damage { from = source, to = ally, damage = 1 }
      lu.assertEquals(source.hp, hp)
      lu.assertEquals(room:getCardArea(card.id), Card.PlayerHand)
      room:damage { from = source, to = ally, damage = 2 }
    end)
    lu.assertEquals(asks, 2)
    lu.assertEquals(room:getCardArea(card.id), Card.DiscardPile)
    lu.assertEquals(ally.hp, allyHp - 3)
    lu.assertEquals(source.hp, hp - 1)
  end)
end

return { name = "ziqiao_zongheng_duanwei" }
