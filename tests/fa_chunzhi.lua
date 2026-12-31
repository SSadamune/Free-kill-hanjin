local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local clients = __dofile("../../../tests/support/client_room.lua")
local OnlyAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"

local general, skill = "ziqiao_heg__jin040", "ziqiao__skill_jin040_1"
local function run(body)
  local ok, err
  FkTest.runInRoom(function()
    local room = FkTest.room
    ok, err = xpcall(function() body(room, room.players[1], room.players[2]) end, debug.traceback)
  end)
  if not ok then error(err or "测试房间未完成", 0) end
end

local function install(room, who, hp)
  fixture.installDualGenerals(room, who, { main = general, deputy = "ziqiao_test__jin_2", hp = hp })
end

local function give(room, who, name, suit)
  local card = room:printCard("ziqiao__" .. name, suit, 6)
  room:obtainCard(who, card, true)
  return card
end

Testziqiao_fa_chunzhi = {
  setup = function()
    rooms.createRoom { mode = "ziqiao_heg_mode", realSelection = true,
      settings = { ziqiao_faction_ban_enabled = false } }
    -- 保留对立势力，避免司马衷重新明置时触发全场同势力的国战胜利。
    run(function(room) fixture.installBlankGenerals(room, { "jin", "wei", "shu", "wu", "qun", "han", "jin", "wei" }) end)
  end,
  tearDown = rooms.clearRoom,
}
local T = Testziqiao_fa_chunzhi

function T:testConversionInAnotherPlayersTurnRestoresSlashEvenWhileWounded()
  run(function(room, jin, current)
    install(room, jin, 1)
    room:setCurrent(current)
    local slash = give(room, jin, "slash", Card.Club)
    local duel = give(room, jin, "duel", Card.Spade)
    local lightning = give(room, jin, "lightning", Card.Spade)
    local peach = give(room, jin, "peach", Card.Heart)
    BattleRoyal.enter(room)
    lu.assertTrue(jin:prohibitUse(peach))
    lu.assertTrue(jin:prohibitUse(slash) and jin:prohibitResponse(slash))
    lu.assertFalse(jin:prohibitUse(lightning))
    lu.assertEquals(OnlyAs.availableTargets(room, jin, duel.id, "use"), { "ziqiao__peach" })
    lu.assertEquals(OnlyAs.availableTargets(room, jin, duel.id, "response"), {})
    clients.run(room, function(players)
      local self = players[1]
      lu.assertEquals(OnlyAs.prohibitionLabel(self, slash), "纯质")
      lu.assertEquals(OnlyAs.availableTargets(Fk:currentRoom(), self, slash.id, "use"), { "ziqiao__peach" })
    end)

    -- 真实原牌到达 PreCardUse 时被拒绝，连实体牌也没有进入处理区。
    room:useCard { from = jin, tos = { current }, card = duel }
    lu.assertEquals(room:getCardArea(duel.id), Card.PlayerHand)
    FkTest.setNextReplies(jin, { {
      card = { skill = skill, subcards = { duel.id } }, targets = { jin.id },
      interaction_data = "ziqiao__peach",
    } })
    local use = room:askToUseCard(jin, { skill_name = skill, pattern = "peach", cancelable = true })
    lu.assertNotNil(use)
    lu.assertEquals(use.card.trueName, "peach")
    room:useCard(use)
    lu.assertEquals(jin.hp, 2)
    lu.assertTrue(jin:isWounded())
    lu.assertFalse(jin:prohibitUse(slash))
    lu.assertTrue(jin:prohibitUse(peach))
    lu.assertEquals(room:getCardArea(duel.id), Card.DiscardPile)
  end)
end

function T:testAcquiringAfterExtraPeachKeepsTheUsersTurnHistory()
  run(function(room, jin, current)
    room:setCurrent(current)
    room:setPlayerProperty(jin, "hp", 1)
    local peach = give(room, jin, "peach", Card.Heart)
    room:useCard { from = jin, tos = { jin }, card = peach, extraUse = true }
    lu.assertEquals(jin.hp, 2)
    lu.assertEquals(jin:usedCardTimes("peach", Player.HistoryTurn), 0)
    install(room, jin, 1)
    local slash = give(room, jin, "slash", Card.Club)
    lu.assertFalse(jin:prohibitUse(slash))
    room:clearHistory(Player.HistoryTurn)
    lu.assertTrue(jin:prohibitUse(slash))
    room:setPlayerProperty(jin, "hp", jin.maxHp)
    lu.assertFalse(jin:prohibitUse(slash))
  end)
end

function T:testHiddenChunzhiCannotRevealOrConvert()
  run(function(room, jin)
    install(room, jin, 1)
    local slash = give(room, jin, "slash", Card.Spade)
    room:invalidateSkill(jin, skill, "", "test")
    lu.assertFalse(jin:prohibitUse(slash))
    room:validateSkill(jin, skill, "", "test")
    lu.assertTrue(jin:prohibitUse(slash))
    jin:hideGeneral(false)
    lu.assertFalse(jin:prohibitUse(slash))
    lu.assertFalse(Fk.skills[skill]:enabledAtPlay(jin))
    room:handleUseCardReply(jin, {
      card = { skill = skill, subcards = { slash.id } }, targets = { jin.id },
      interaction_data = "ziqiao__peach",
    })
    lu.assertEquals(jin.general, "anjiang")
    lu.assertEquals(room:getCardArea(slash.id), Card.PlayerHand)
    jin:revealGeneral(false)
    lu.assertTrue(jin:prohibitUse(slash))
    -- 其他转化技仍可选受限实体牌，甚至可以转为同名牌。
    local converted = Fk:cloneCard("ziqiao__slash")
    converted:addSubcard(slash)
    converted.skillName = "ziqiao__skill_jin040_2"
    lu.assertFalse(jin:prohibitUse(converted))
  end)
end

return { name = "ziqiao_fa_chunzhi" }
