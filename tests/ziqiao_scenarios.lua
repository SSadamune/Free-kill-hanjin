local support = __dofile("../../../tests/support/hegemony.lua")
local Session = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.session"
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
Testziqiao_scenarios = {
  tearDown = function()
    Ban.resetKingdoms()
    support.clearRoom()
  end,
}

local function create(options)
  options = options or {}
  options.mode = options.mode or "ziqiao_free_mode"
  options.realSelection = true
  return support.createRoom(options)
end

function Testziqiao_scenarios:testCollectionIgnoresRemovedSettingsAndKeepsAllEnabledCandidatesWhenBanIsOff()
  local room = create { mode = "ziqiao_heg_mode", settings = {
    ziqiao_faction_ban_enabled = false, ziqiao_candidate_han = false, ziqiao_candidate_wei = false,
    ziqiao_candidate_kingdoms = { "jin" }, ziqiao_kingdom_limit = 1,
    ziqiao_wolves = true, revealAllOnStart = true, watchNextDeputy = true,
    enterBattleRoyalOnFirstShuffle = true,
  } }
  lu.assertEquals(room:getBanner("all_kingdoms"), { "wei", "shu", "wu", "qun", "jin" })
  lu.assertEquals(room:getBanner("ziqiao_banned_kingdoms"), {})
  lu.assertFalse(room:getSettings("revealAllOnStart"))
  lu.assertFalse(room:getSettings("watchNextDeputy"))
  lu.assertFalse(room:getSettings("enterBattleRoyalOnFirstShuffle"))
  lu.assertTrue(room:getSettings("old_battle_royal"))
end

function Testziqiao_scenarios:testCollectionKeepsNativeFreeAssignmentStatisticsPolicy()
  for _, freeAssign in ipairs({ false, true }) do
    local room = create { mode = "ziqiao_heg_mode", settings = { ziqiao_debug_mode = freeAssign } }
    room.start_time = os.time() - 60
    lu.assertEquals(room:shouldUpdateWinRate(), not freeAssign)
    support.clearRoom()
  end
end

function Testziqiao_scenarios:testConsecutiveGamesRespectWinnerAndPreviousBan()
  local first = create { settings = { ziqiao_wild_count = 0 } }
  local backend = first.room
  local winner = first.players[1]
  local oldBans = table.simpleClone(first:getBanner("ziqiao_banned_kingdoms"))
  FkTest.runInRoom(function()
    winner:revealGeneral(false)
    winner:revealGeneral(true)
    first:gameOver({ winner })
  end)
  local kingdom = winner.kingdom
  lu.assertTrue(table.contains(Ban.kingdoms, kingdom))
  support.clearRoom()
  local second = create { backend = backend, settings = { ziqiao_wild_count = 0 } }
  lu.assertTrue(table.contains(second:getBanner("ziqiao_banned_kingdoms"), kingdom))
  for _, banned in ipairs(oldBans) do
    lu.assertTrue(table.contains(second:getBanner("all_kingdoms"), banned))
  end
end

function Testziqiao_scenarios:testGameOverBeforeCurrentPlayerClearsPreviousResult()
  local room = create()
  FkTest.runInRoom(function()
    room:setSessionData {
      ziqiao_faction_ban_v1 = { version = 1, winners = { "wei" }, banned = { "jin" } },
      unrelated = { value = 1 },
    }
    room:setCurrent(nil)
    room:gameOver("")
  end)

  lu.assertTrue(room.game_finished)
  lu.assertEquals(room:getSessionData(), { unrelated = { value = 1 } })
end

function Testziqiao_scenarios:testSchedulerAbortDoesNotReusePreviousResult()
  for _, mode in ipairs({ "ziqiao_free_mode", "new_heg_mode" }) do
    local room = create {
      mode = mode,
      allowPendingSetup = true,
      configure = function(current)
        current:setSessionData {
          ziqiao_faction_ban_v1 = { version = 1, winners = { "wei" }, banned = { "jin" } },
          unrelated = { value = 1 },
        }
        if mode == "ziqiao_free_mode" then
          local broadcast = current.doBroadcastNotify
          function current:doBroadcastNotify(command, data, players)
            broadcast(self, command, data, players)
            if command == "StartGame" then self:yield() end
          end
        else
          current._test_disable_delay = false
          for _, player in ipairs(current.room.players) do
            player.waitForReply = function() return "__notready" end
          end
        end
      end,
    }
    lu.assertTrue(room.game_started)
    lu.assertNil(room:getTag("ziqiao_test_ready"))
    lu.assertEquals(coroutine.status(room.main_co), "suspended")
    if mode == "ziqiao_free_mode" then
      lu.assertNil(room.current)
    else
      lu.assertEquals(room.current_request.focus_text, "AskForGeneral")
    end

    local backend = room.room
    for _, player in ipairs(backend.players) do player:setState(fk.Player_Offline) end
    FkTest.runInRoom()
    for _, player in ipairs(backend.players) do
      player:setState(fk.Player_Online)
      player.waitForReply = nil
    end
    lu.assertTrue(room.game_finished)
    lu.assertEquals(room:getSessionData(), { unrelated = { value = 1 } })
    support.clearRoom()

    local nextRoom = create {
      backend = backend,
      settings = { ziqiao_candidate_kingdoms = { "wei", "shu", "wu", "qun", "jin" }, ziqiao_kingdom_limit = 4 },
      configure = function(current)
        local pick = current.tableRandomPick
        function current:tableRandomPick(list, n)
          if n == 1 and #list == 5 and table.contains(list, "wei") and table.contains(list, "jin") then
            return { "jin" }
          end
          return pick(self, list, n)
        end
      end,
    }
    lu.assertEquals(nextRoom:getBanner("ziqiao_banned_kingdoms"), { "jin" })
    lu.assertTrue(table.contains(nextRoom:getBanner("all_kingdoms"), "wei"))
    if mode == "ziqiao_free_mode" then support.clearRoom() end
  end
end

function Testziqiao_scenarios:testPreviousWinnerOutsideCandidatesIsIgnored()
  local first = create { settings = { ziqiao_wild_count = 0 } }
  local winner = first.players[1]
  FkTest.runInRoom(function()
    winner:revealGeneral(false)
    winner:revealGeneral(true)
    first:setPlayerProperty(winner, "kingdom", "wei")
    first:gameOver({ winner })
  end)
  local backend = first.room
  support.clearRoom()
  local second = create { backend = backend, settings = {
    ziqiao_wild_count = 0,
    ziqiao_candidate_kingdoms = { "shu", "wu", "qun", "han" },
    ziqiao_kingdom_limit = 4,
  } }
  lu.assertEquals(second:getBanner("ziqiao_banned_kingdoms"), {})
  lu.assertEquals(second:getBanner("all_kingdoms"), { "shu", "wu", "qun", "han" })
end

function Testziqiao_scenarios:testZeroWildGeneralsFromHostSetting()
  local room = create { settings = { ziqiao_wild_count = 0 } }
  for _, name in ipairs(room.general_pile) do lu.assertNotEquals(Fk.generals[name].kingdom, "wild") end
  for _, p in ipairs(room.players) do
    lu.assertNotEquals(Fk.generals[p:getMark("__heg_general")].kingdom, "wild")
  end
end

function Testziqiao_scenarios:testFutureWinnerCanBeRecordedForNextCandidates()
  Ban.registerKingdom("ziqiao_test_future_7")
  local room = create { settings = { ziqiao_wild_count = 0 } }
  local winner = room.players[1]
  FkTest.runInRoom(function()
    room:setPlayerProperty(winner, "kingdom", "ziqiao_test_future_7")
    room:gameOver({ winner })
  end)
  local saved = json.decode(room.room:getSessionData()).ziqiao_faction_ban_v1
  lu.assertNotNil(saved)
  lu.assertTrue(table.contains(saved.winners, "ziqiao_test_future_7"))
  Ban.resetKingdoms()
end

function Testziqiao_scenarios:testOtherModeClearsPreviousZiqiaoGame()
  local room = create()
  Session.finish(room, {})
  local backend = room.room
  support.clearRoom()
  local ordinary = support.createRoom { backend = backend }
  lu.assertNil(ordinary:getSessionData().ziqiao_faction_ban_v1)
end

function Testziqiao_scenarios:testIllegalClientReplyFallsBackToOfferedLegalPair()
  -- All six factions are allowed here, so no guest candidate triggers a redraw
  -- dialog that would consume the deliberately invalid final-selection reply.
  local room = create {
    settings = {
      ziqiao_wild_count = 0,
      ziqiao_candidate_kingdoms = { "wei", "shu", "wu", "qun", "han", "jin" },
      ziqiao_kingdom_limit = 6,
    },
    configure = function(room)
      room.room:getOwner()._fake_router._reply_list = { cbor.encode({ "caocao,caocao", "kingdom,not_a_kingdom" }) }
    end,
  }
  lu.assertTrue(table.contains(room:getTag("ziqiao_selection_fallbacks"), room.room:getOwner():getId()))
  for _, p in ipairs(room.players) do
    local a, b = p:getMark("__heg_general"), p:getMark("__heg_deputy")
    lu.assertNotEquals(a, "caocao")
    lu.assertNotEquals(a, b)
    lu.assertTrue(table.contains(room:getBanner("all_kingdoms"), p:getMark("__heg_kingdom")))
  end
end

function Testziqiao_scenarios:testSixKingdomPoolUsesExactlyTwoBans()
  local room = create()
  lu.assertEquals(#room:getBanner("ziqiao_candidate_kingdoms"), 6)
  lu.assertEquals(room:getBanner("ziqiao_kingdom_limit"), 4)
  lu.assertEquals(#room:getBanner("ziqiao_banned_kingdoms"), 2)
  lu.assertEquals(#room:getBanner("all_kingdoms"), 4)
end

function Testziqiao_scenarios:testCustomCandidateSetBelowLimitHasNoBan()
  local room = create { settings = {
    ziqiao_wild_count = 0,
    ziqiao_candidate_kingdoms = { "wei", "shu", "wu" },
    ziqiao_kingdom_limit = 3,
  } }
  lu.assertEquals(room:getBanner("ziqiao_candidate_kingdoms"), { "wei", "shu", "wu" })
  lu.assertEquals(room:getBanner("ziqiao_kingdom_limit"), 3)
  lu.assertEquals(room:getBanner("ziqiao_banned_kingdoms"), {})
  lu.assertEquals(room:getBanner("all_kingdoms"), { "wei", "shu", "wu" })
  for _, player in ipairs(room.players) do
    for _, key in ipairs({ "__heg_general", "__heg_deputy" }) do
      local name = player:getMark(key)
      local entry = Guest.factionsOf(room, name)
      lu.assertNotNil(entry)
      lu.assertTrue(entry.wild or table.find(entry.kingdoms, function(k)
        return table.contains({ "wei", "shu", "wu" }, k)
      end) ~= nil)
    end
  end
  lu.assertTrue(table.contains(room.disabled_generals, "ziqiao_test__qun_1"))
end

function Testziqiao_scenarios:testPerKingdomSwitchSettingsReachTheServer()
  local room = create { settings = {
    ziqiao_wild_count = 0,
    ziqiao_candidate_wei = false,
    ziqiao_candidate_jin = false,
  } }
  lu.assertEquals(room:getBanner("ziqiao_candidate_kingdoms"), { "shu", "wu", "qun", "han" })
  lu.assertEquals(room:getBanner("ziqiao_kingdom_limit"), 4)
  lu.assertEquals(room:getBanner("all_kingdoms"), { "shu", "wu", "qun", "han" })
  lu.assertEquals(room:getBanner("ziqiao_banned_kingdoms"), {})
end

function Testziqiao_scenarios:testCustomCandidateSetUsesExplicitLimit()
  local room = create { settings = {
    ziqiao_wild_count = 0,
    ziqiao_candidate_kingdoms = { "wei", "shu", "wu", "qun", "han" },
    ziqiao_kingdom_limit = 3,
  } }
  lu.assertEquals(#room:getBanner("all_kingdoms"), 3)
  lu.assertEquals(#room:getBanner("ziqiao_banned_kingdoms"), 2)
  for _, kingdom in ipairs(room:getBanner("all_kingdoms")) do
    lu.assertTrue(table.contains({ "wei", "shu", "wu", "qun", "han" }, kingdom))
  end
end

function Testziqiao_scenarios:testInvalidCandidateSettingsFailFeasibility()
  local mode = assert(Fk.game_modes.ziqiao_free_mode)
  local settings = { playerNum = 8, gameMode = mode.name }
  settings._mode = { ziqiao_candidate_kingdoms = {}, ziqiao_kingdom_limit = 1 }
  lu.assertFalse(mode:feasible(settings))
  settings._mode = { ziqiao_candidate_kingdoms = { "wei", "shu" }, ziqiao_kingdom_limit = 3 }
  lu.assertTrue(mode:feasible(settings))
  settings._mode = { ziqiao_candidate_kingdoms = { "wei", "shu" }, ziqiao_kingdom_limit = 2 }
  lu.assertTrue(mode:feasible(settings))
end

function Testziqiao_scenarios:testCandidateExcludedFactionCardsLeaveTheDeck()
  local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
  local room = create { settings = {
    ziqiao_wild_count = 0,
    ziqiao_candidate_kingdoms = { "wei", "shu" },
    ziqiao_kingdom_limit = 2,
  } }
  local ids = table.simpleClone(room.draw_pile)
  for _, player in ipairs(room.players) do table.insertTable(ids, player:getCardIds("h")) end
  for _, id in ipairs(ids) do
    local card = Fk:getCardById(id)
    local spec = Cards.equipment[card.name]
    if spec then
      lu.assertTrue(table.find(spec.kingdoms, function(kingdom)
        return table.contains({ "wei", "shu" }, kingdom)
      end) ~= nil)
    end
    local kingdom = Cards.tricks[card.name]
    if kingdom then lu.assertTrue(kingdom == "wild" or table.contains({ "wei", "shu" }, kingdom)) end
  end
end

function Testziqiao_scenarios:testPreviousRecordOnlyAppliesToCurrentCandidates()
  local backend = FkTest.createFakeRoom({ 1, 2, 3, 4, 5, 6, 7, 8 })
  backend._session_data = json.encode {
    ziqiao_faction_ban_v1 = {
      version = 1, winners = { "wei" }, banned = { "jin" },
    },
  }
  local room = create { backend = backend, settings = {
    ziqiao_wild_count = 0,
    ziqiao_candidate_kingdoms = { "shu", "wu", "qun", "han" },
    ziqiao_kingdom_limit = 4,
  } }
  lu.assertEquals(room:getBanner("ziqiao_banned_kingdoms"), {})
  lu.assertEquals(room:getBanner("all_kingdoms"), { "shu", "wu", "qun", "han" })
end

return { name = "ziqiao_scenarios" }
