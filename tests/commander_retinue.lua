local support = __dofile("../../../tests/support/hegemony.lua")
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local H = require "packages.hegemony.util"
local ReqPlayCard = require "ltk.core.request_type.play_card"

local function setupWithSettings(settings)
  -- Some command flows leave the process-global response pattern behind after
  -- their use/response window. Reset it so one test cannot make the next test's
  -- "play phase" look like a response window.
  Fk.currentResponsePattern = nil
  local room = support.createRoom { mode = "ziqiao_heg_mode", realSelection = true, settings = settings }
  FkTest.runInRoom(function()
    C.reset(room)
    for _, player in ipairs(room.players) do C.grantAbility(player) end
  end)
  return room
end

local function teardown()
  support.clearRoom()
end

Testziqiao_commander_retinue = { setup = function() setupWithSettings() end, tearDown = teardown }

local function room() return FkTest.room end

local function setGeneral(player, name, isDeputy, hidden)
  FkTest.runInRoom(function()
    room():changeHero(player, name, false, isDeputy, false, false, false)
    room():setPlayerMark(player, isDeputy and "__heg_deputy" or "__heg_general", name)
    if hidden then player:hideGeneral(isDeputy) end
  end)
end

local function setHidden(player, main, deputy, kingdom)
  FkTest.runInRoom(function()
    if main ~= nil then
      room():changeHero(player, main, false, false, false, false, false)
      room():setPlayerMark(player, "__heg_general", main)
      player:hideGeneral(false)
    end
    if deputy ~= nil then
      room():changeHero(player, deputy, false, true, false, false, false)
      room():setPlayerMark(player, "__heg_deputy", deputy)
      player:hideGeneral(true)
    end
    room():setPlayerMark(player, "__heg_kingdom", kingdom)
    room():setPlayerMark(player, "__heg_wild", 0)
    room():setPlayerProperty(player, "kingdom", "unknown")
  end)
end

local function setBlankDirect(player, isDeputy)
  FkTest.runInRoom(function()
    local name = "blank_shibing"
    if isDeputy then
      room():setDeputyGeneral(player, name)
      room():setPlayerMark(player, "__heg_deputy", name)
    else
      room():setPlayerGeneral(player, name, false)
      room():setPlayerMark(player, "__heg_general", name)
    end
  end)
end

local function setRetinueDirect(player, isDeputy, retinue)
  setGeneral(player, retinue, isDeputy, false)
end

local function reveal(player, isDeputy)
  FkTest.runInRoom(function() player:revealGeneral(isDeputy) end)
end

local function sourceOf(general)
  return C.source(room(), general)
end

local function prepareGuanyuBan(settings)
  teardown()
  setupWithSettings(settings)
  local holder, borrower = room().players[1], room().players[2]
  setHidden(borrower, "ziqiao_heg__shu001", "ziqiao_heg__shu003", "shu")
  reveal(borrower, false)
  setBlankDirect(borrower, true)
  setHidden(holder, "ziqiao_heg__shu002", "ziqiao_heg__shu004", "shu")
  reveal(holder, false)
  return holder, borrower
end

local function assertGuanyuBlocked(settings)
  local holder, borrower = prepareGuanyuBan(settings)
  local name = "ziqiao_heg__shu002"
  local retinue = "ziqiao_heg__retinue_zhoucang"
  lu.assertEquals(borrower.deputyGeneral, "blank_shibing")
  lu.assertEquals(C.availableRetinues(room(), "shu"), {})
  lu.assertEquals(C.markSources(holder), {})
  lu.assertFalse(C.sourceAuthorizedFor(room(), sourceOf(name), holder))
  FkTest.runInRoom(function()
    lu.assertFalse(C.assignRetinue(borrower, true, retinue))
    local card = C.viewAsCardForClient(holder, name)
    local skill = Fk.skills[C.ABILITY_SKILL]
    lu.assertEquals(skill:beforeUse(holder, { from = holder, tos = {}, card = card }), C.ABILITY_SKILL)
  end)
  lu.assertEquals(holder:getMark("__heg_deputy"), "ziqiao_heg__shu004")
  lu.assertFalse(C.limitedAbilityUsed(room(), name))
  lu.assertFalse(C.limitedRetinueTaken(room(), retinue))
end

function Testziqiao_commander_retinue:testIndividualRetinueBanBlocksBothEffects()
  assertGuanyuBlocked { disabledGenerals = { "ziqiao_heg__retinue_zhoucang" } }
end

function Testziqiao_commander_retinue:testWholePackRetinueBanBlocksBothEffects()
  local retinue = Fk.generals["ziqiao_heg__retinue_zhoucang"]
  assertGuanyuBlocked { disabledPack = { retinue.package.name } }
end

function Testziqiao_commander_retinue:testRetinueWhitelistedInItsPackKeepsBothEffects()
  -- This is the create-room payload when the pack whitelist retains the
  -- commander, Zhou Cang, and enough generals to play.
  local pack = Fk.generals["ziqiao_heg__retinue_zhoucang"].package
  local disabled = {}
  for _, general in ipairs(pack.generals) do
    if C.isRetinue(general.name) and general.name ~= "ziqiao_heg__retinue_zhoucang" then
      table.insert(disabled, general.name)
    end
  end
  local holder, borrower = prepareGuanyuBan { disabledGenerals = disabled }
  lu.assertEquals(borrower.deputyGeneral, "ziqiao_heg__retinue_zhoucang")
  lu.assertEquals(C.markSources(holder), { "ziqiao_heg__shu002" })
end

function Testziqiao_commander_retinue:testPartialRetinueBanKeepsOtherSoldierType()
  teardown()
  setupWithSettings { disabledGenerals = { "ziqiao_test__retinue_alpha" } }
  local holder, target = room().players[1], room().players[2]
  setHidden(target, "ziqiao_test__wei_1", nil, "wei")
  reveal(target, false)
  setBlankDirect(target, true)
  setHidden(holder, "ziqiao_test__commander_alpha", nil, "wei")
  reveal(holder, false)
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_beta")
  lu.assertEquals(C.availableRetinues(room(), "wei"), { "ziqiao_test__retinue_beta" })
  lu.assertEquals(C.markSources(holder), {})
end

function Testziqiao_commander_retinue:testIndependentRetinueContentAndPublicRegistration()
  lu.assertTrue(C.isRetinue("ziqiao_test__retinue_alpha"))
  lu.assertTrue(C.isSoldier("ziqiao_test__retinue_alpha"))
  lu.assertTrue(C.isSoldier("blank_shibing"))
  lu.assertTrue(C.isSoldier("blank_nvshibing"))
  lu.assertFalse(C.isSoldier("ziqiao_test__wei_1"))
  lu.assertFalse(C.isCommander("ziqiao_test__retinue_alpha"))
  lu.assertTrue(C.isCommander("ziqiao_test__commander_alpha"))
  local general = Fk.generals["ziqiao_test__retinue_alpha"]
  lu.assertTrue(general.hidden)
  lu.assertEquals(general.package.extensionName, "ziqiao_hanjin")
  lu.assertTrue(table.contains(general:getSkillNameList(), "ziqiao_test__retinue_skill_a"))
  lu.assertNotEquals(Fk:translate("ziqiao_test__retinue_alpha"), "ziqiao_test__retinue_alpha")
  -- 偏将（限一翼从）与提供它的统领来源分别登记；普通翼从不限一。
  lu.assertTrue(C.isLimitedRetinue("ziqiao_test__retinue_zhoucang"))
  lu.assertFalse(C.isLimitedRetinue("ziqiao_test__retinue_alpha"))
  lu.assertTrue(C.commanders["ziqiao_test__commander_guanyu"].limited)
  lu.assertFalse(C.commanders["ziqiao_test__commander_alpha"].limited)
  for _, name in ipairs(room().general_pile) do lu.assertFalse(C.isRetinue(name)) end
end

function Testziqiao_commander_retinue:testNoSoldierConditionIncludesRetinues()
  local sourceHolder, user = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  reveal(sourceHolder, false)
  setHidden(user, "ziqiao_test__wei_1", nil, "wei")
  reveal(user, false)

  setBlankDirect(user, true)
  C.refreshAvailability(room())
  lu.assertTrue(C.hasSoldier(user))
  lu.assertEquals(#C.abilitySources(user), 0)
  lu.assertEquals(user:getMark(C.SOURCE_MARK), 0)

  setRetinueDirect(user, true, "ziqiao_test__retinue_alpha")
  C.refreshAvailability(room())
  lu.assertTrue(C.hasSoldier(user))
  lu.assertEquals(#C.abilitySources(user), 0)
  lu.assertEquals(user:getMark(C.SOURCE_MARK), 0)
end

function Testziqiao_commander_retinue:testRevealConvertsExistingBlankSoldierWithChoice()
  local sourceHolder, target = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(target, "ziqiao_test__wei_1", nil, "wei")
  reveal(target, false)
  setBlankDirect(target, true)
  FkTest.runInRoom(function()
    room():setPlayerProperty(target, "maxHp", 7)
    room():setPlayerProperty(target, "hp", 5)
  end)

  FkTest.setNextReplies(target, { { "ziqiao_test__retinue_alpha" } })
  reveal(sourceHolder, false)

  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_alpha")
  lu.assertTrue(target:hasSkill("ziqiao_test__retinue_skill_a"))
  lu.assertTrue(C.isRetinue(target.deputyGeneral))
  lu.assertTrue(table.contains(C.availableRetinues(room(), "wei"), "ziqiao_test__retinue_beta"))
  lu.assertEquals(target.kingdom, "wei")
  lu.assertEquals(target.hp, 5)
  lu.assertEquals(target.maxHp, 7)
end

function Testziqiao_commander_retinue:testBothPositionsConvertAndMayChooseTheSameType()
  local sourceHolder, target = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  -- Both positions must be deterministic test generals: a randomly dealt formal
  -- commander would be revealed and registered during H.removeGeneral.
  setHidden(target, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  reveal(target, false)
  FkTest.runInRoom(function()
    H.removeGeneral(target, false)
    H.removeGeneral(target, true)
  end)
  lu.assertTrue(C.isBlankSoldier(target.general))
  lu.assertTrue(C.isBlankSoldier(target.deputyGeneral))

  FkTest.setNextReplies(target, {
    { "ziqiao_test__retinue_alpha" },
    { "ziqiao_test__retinue_alpha" },
  })
  reveal(sourceHolder, false)

  lu.assertEquals(target.general, "ziqiao_test__retinue_alpha")
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_alpha")
  lu.assertTrue(target:hasSkill("ziqiao_test__retinue_skill_a"))
end

function Testziqiao_commander_retinue:testDeputyCommanderRevealAlsoProvidesSource()
  local sourceHolder, target = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__wei_1", "ziqiao_test__commander_alpha", "wei")
  setHidden(target, "ziqiao_test__wei_2", nil, "wei")
  reveal(sourceHolder, false)
  reveal(sourceHolder, true)
  reveal(target, false)

  FkTest.setNextReplies(target, { { "ziqiao_test__retinue_alpha" } })
  FkTest.runInRoom(function()
    room():changeHero(target, "blank_shibing", false, true, false, false, false)
    room():setPlayerMark(target, "__heg_deputy", "blank_shibing")
  end)
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_alpha")
  lu.assertTrue(sourceOf("ziqiao_test__commander_alpha").revealed)
end

function Testziqiao_commander_retinue:testSingleAvailableRetinueConvertsWithoutChoice()
  local sourceHolder, target = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_beta", nil, "shu")
  setHidden(target, "ziqiao_test__shu_1", nil, "shu")
  reveal(target, false)
  setBlankDirect(target, true)

  reveal(sourceHolder, false)
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_beta")
  lu.assertTrue(target:hasSkill("ziqiao_test__retinue_skill_b"))
end

function Testziqiao_commander_retinue:testExistingRetinueIsNotReselected()
  local sourceHolder, target = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(target, "ziqiao_test__wei_1", nil, "wei")
  reveal(target, false)
  setRetinueDirect(target, true, "ziqiao_test__retinue_beta")

  reveal(sourceHolder, false)
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_beta")
  lu.assertTrue(target:hasSkill("ziqiao_test__retinue_skill_b"))
end

function Testziqiao_commander_retinue:testHiddenSourceStillProvidesTypesButNotAbility()
  local sourceHolder, target = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(target, "ziqiao_test__wei_1", nil, "wei")
  reveal(target, false)
  reveal(sourceHolder, false)

  FkTest.runInRoom(function() sourceHolder:hideGeneral(false) end)
  lu.assertEquals(#C.abilitySources(target), 0)
  lu.assertTrue(table.contains(C.availableRetinues(room(), "wei"), "ziqiao_test__retinue_alpha"))

  FkTest.setNextReplies(target, { { "ziqiao_test__retinue_alpha" } })
  FkTest.runInRoom(function()
    room():changeHero(target, "blank_shibing", false, false, false, false, false)
    room():setPlayerMark(target, "__heg_general", "blank_shibing")
  end)
  lu.assertEquals(target.general, "ziqiao_test__retinue_alpha")
end

function Testziqiao_commander_retinue:testRemovedSourceStillProvidesTypes()
  local sourceHolder, target = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(target, "ziqiao_test__wei_1", nil, "wei")
  reveal(target, false)
  reveal(sourceHolder, false)
  FkTest.runInRoom(function() H.removeGeneral(sourceHolder, false) end)
  lu.assertFalse(sourceOf("ziqiao_test__commander_alpha").revealed)
  lu.assertTrue(table.contains(C.availableRetinues(room(), "wei"), "ziqiao_test__retinue_beta"))

  FkTest.setNextReplies(target, { { "ziqiao_test__retinue_beta" } })
  FkTest.runInRoom(function()
    room():changeHero(target, "blank_shibing", false, true, false, false, false)
    room():setPlayerMark(target, "__heg_deputy", "blank_shibing")
  end)
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_beta")
end

function Testziqiao_commander_retinue:testRevealedFactionChangeTransfersOnlyThatSource()
  local first, second, third, fourth = room().players[1], room().players[2], room().players[3], room().players[4]
  setHidden(first, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(second, "ziqiao_test__wei_1", nil, "wei")
  setHidden(third, "ziqiao_test__shu_1", nil, "shu")
  setHidden(fourth, "ziqiao_test__shu_2", nil, "shu")
  reveal(second, false)
  reveal(third, false)
  reveal(fourth, false)
  setBlankDirect(second, true)
  setBlankDirect(third, true)
  FkTest.setNextReplies(second, { { "ziqiao_test__retinue_alpha" } })
  reveal(first, false)
  lu.assertEquals(second.deputyGeneral, "ziqiao_test__retinue_alpha")

  FkTest.setNextReplies(third, { { "ziqiao_test__retinue_beta" } })
  FkTest.runInRoom(function() room():changeKingdom(first, "shu") end)

  lu.assertTrue(sourceOf("ziqiao_test__commander_alpha").factions["shu"])
  lu.assertNil(sourceOf("ziqiao_test__commander_alpha").factions["wei"])
  lu.assertEquals(third.deputyGeneral, "ziqiao_test__retinue_beta")
  lu.assertEquals(second.deputyGeneral, "ziqiao_test__retinue_alpha")
  lu.assertEquals(#C.abilitySources(second), 0)
  lu.assertTrue(#C.abilitySources(fourth) > 0)

  FkTest.runInRoom(function()
    room():changeHero(second, "blank_shibing", false, false, false, false, false)
    room():setPlayerMark(second, "__heg_general", "blank_shibing")
  end)
  lu.assertTrue(C.isBlankSoldier(second.general))
end

function Testziqiao_commander_retinue:testRevealedCommanderFollowsHolderIntoIndependentFaction()
  local holder, observer = room().players[1], room().players[2]
  local commander = "ziqiao_test__commander_alpha"
  setHidden(holder, commander, "ziqiao_test__wei_3", "wei")
  setHidden(observer, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  reveal(holder, false)
  reveal(observer, false)
  lu.assertTrue(#C.abilitySources(observer) > 0)

  local ownFaction
  FkTest.runInRoom(function()
    room():changeKingdom(holder, "wild")
    ownFaction = C.factionOf(holder)
  end)
  lu.assertNotEquals(ownFaction, "wei")
  lu.assertEquals(sourceOf(commander).factions, { [ownFaction] = true })
  lu.assertEquals(C.markSources(holder), { commander })
  lu.assertEquals(C.markSources(observer), {})
  FkTest.runInRoom(function() room():changeKingdom(observer, "wild") end)
  lu.assertEquals(C.markSources(observer), {})
  lu.assertEquals(observer:getMark("ziqiao_commander_descriptions"), 0)
  FkTest.runInRoom(function() holder:hideGeneral(false) end)
  lu.assertEquals(C.markSources(holder), {})
  local description = holder:getTableMark("ziqiao_commander_descriptions")[1]
  lu.assertNotNil(description)
  lu.assertFalse(description.active)
  lu.assertEquals(description.retinues, sourceOf(commander).retinues)
end

function Testziqiao_commander_retinue:testWildPlayerCannotUseNormalFactionCommander()
  local holder, wild = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(wild, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  reveal(holder, false)
  reveal(wild, false)
  lu.assertTrue(#C.abilitySources(wild) > 0)
  FkTest.runInRoom(function() room():changeKingdom(wild, "wild") end)
  lu.assertEquals(C.markSources(wild), {})
  lu.assertEquals(wild:getMark("ziqiao_commander_descriptions"), 0)
end

function Testziqiao_commander_retinue:testMembersOfSameFoundedKingdomShareCommander()
  local holder, ally = room().players[1], room().players[2]
  local commander = "ziqiao_test__commander_alpha"
  setHidden(holder, commander, "ziqiao_test__wei_3", "wei")
  setHidden(ally, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  reveal(holder, false)
  reveal(ally, false)
  local kingdom = H.wildKingdoms[1]
  FkTest.runInRoom(function()
    for _, player in ipairs({ holder, ally }) do
      room():setPlayerProperty(player, "role", kingdom)
      room():setPlayerProperty(player, "role_shown", true)
      room():changeKingdom(player, "wild")
    end
  end)
  lu.assertEquals(sourceOf(commander).factions, { [kingdom] = true })
  lu.assertEquals(C.markSources(ally), { commander })
  lu.assertTrue(ally:getTableMark("ziqiao_commander_descriptions")[1].active)
end

function Testziqiao_commander_retinue:testCommanderEnteringRevealedThroughGeneralChange()
  local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
  local holder, soldier = room().players[1], room().players[2]
  local commander, retinue = "ziqiao_test__commander_beta", "ziqiao_test__retinue_beta"
  setHidden(holder, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  setHidden(soldier, "ziqiao_test__wei_3", nil, "wei")
  reveal(holder, false)
  reveal(soldier, false)
  setBlankDirect(soldier, true)
  local changed
  FkTest.runInRoom(function() changed = Change.changeTo(room(), holder, false, commander) end)
  lu.assertTrue(changed)
  lu.assertEquals(C.markSources(holder), { commander })
  lu.assertEquals(soldier.deputyGeneral, retinue)
end

function Testziqiao_commander_retinue:testHiddenFactionChangeKeepsOldAndAddsNewOnReveal()
  local holder, oldTarget, newTarget = room().players[1], room().players[2], room().players[3]
  local oldObserver, newObserver = room().players[4], room().players[5]
  setHidden(holder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(oldTarget, "ziqiao_test__wei_1", nil, "wei")
  setHidden(newTarget, "ziqiao_test__shu_1", nil, "shu")
  setHidden(oldObserver, "ziqiao_test__wei_2", "ziqiao_test__wei_3", "wei")
  setHidden(newObserver, "ziqiao_test__shu_2", "ziqiao_test__shu_3", "shu")
  reveal(oldTarget, false)
  reveal(newTarget, false)
  reveal(oldObserver, false)
  reveal(oldObserver, true)
  reveal(newObserver, false)
  reveal(newObserver, true)
  setBlankDirect(oldTarget, true)
  setBlankDirect(newTarget, true)
  FkTest.setNextReplies(oldTarget, { { "ziqiao_test__retinue_alpha" } })
  reveal(holder, false)

  FkTest.runInRoom(function() holder:hideGeneral(false) end)
  FkTest.runInRoom(function()
    room():setPlayerMark(holder, "__heg_kingdom", "shu")
    room():changeKingdom(holder, "shu")
  end)
  lu.assertEquals(sourceOf("ziqiao_test__commander_alpha").factions, { wei = true })
  lu.assertEquals(C.markSources(oldObserver), {})
  lu.assertEquals(C.markSources(newObserver), {})
  FkTest.setNextReplies(newTarget, { { "ziqiao_test__retinue_beta" } })
  reveal(holder, false)

  lu.assertTrue(sourceOf("ziqiao_test__commander_alpha").factions["wei"])
  lu.assertTrue(sourceOf("ziqiao_test__commander_alpha").factions["shu"])
  lu.assertEquals(newTarget.deputyGeneral, "ziqiao_test__retinue_beta")
  lu.assertTrue(table.contains(C.availableRetinues(room(), "wei"), "ziqiao_test__retinue_alpha"))
  lu.assertTrue(table.contains(C.availableRetinues(room(), "shu"), "ziqiao_test__retinue_alpha"))
  -- 旧势力仍可取得兵种，但统领能力只对来源当前持有者所在势力开放。
  lu.assertEquals(#C.abilitySources(oldObserver), 0)
  lu.assertTrue(#C.abilitySources(newObserver) > 0)
  lu.assertNil(C.buildViewAsCard(oldObserver, "ziqiao_test__commander_alpha"))
  lu.assertFalse(C.payCost(oldObserver, sourceOf("ziqiao_test__commander_alpha"), false))
  local forged = C.viewAsCardForClient(oldObserver, "ziqiao_test__commander_alpha")
  local ret = Fk.skills[C.ABILITY_SKILL]:beforeUse(oldObserver, { card = forged })
  lu.assertEquals(ret, C.ABILITY_SKILL)

  -- 旧势力仍保有该来源：明置后新增的白板士兵也可转换。
  FkTest.setNextReplies(oldTarget, { { "ziqiao_test__retinue_alpha" } })
  FkTest.runInRoom(function()
    room():changeHero(oldTarget, "blank_shibing", false, false, false, false, false)
    room():setPlayerMark(oldTarget, "__heg_general", "blank_shibing")
  end)
  lu.assertEquals(oldTarget.general, "ziqiao_test__retinue_alpha")
  FkTest.runInRoom(function() room():changeKingdom(holder, "wu") end)
  lu.assertEquals(sourceOf("ziqiao_test__commander_alpha").factions, { wei = true, wu = true })
  lu.assertEquals(C.markSources(newObserver), {})
end

function Testziqiao_commander_retinue:testSharedTypeStaysWithAnotherSourceAfterTransfer()
  local alphaHolder, betaHolder, target = room().players[1], room().players[2], room().players[3]
  setHidden(alphaHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(betaHolder, "ziqiao_test__commander_beta", nil, "wei")
  setHidden(target, "ziqiao_test__wei_1", nil, "wei")
  reveal(target, false)
  setBlankDirect(target, true)
  reveal(betaHolder, false)
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_beta")
  reveal(alphaHolder, false)
  lu.assertEquals(C.availableRetinues(room(), "wei"),
    { "ziqiao_test__retinue_alpha", "ziqiao_test__retinue_beta" })

  FkTest.runInRoom(function() room():changeKingdom(alphaHolder, "shu") end)
  lu.assertEquals(C.availableRetinues(room(), "wei"), { "ziqiao_test__retinue_beta" })
  lu.assertEquals(C.availableRetinues(room(), "shu"),
    { "ziqiao_test__retinue_alpha", "ziqiao_test__retinue_beta" })

  FkTest.runInRoom(function() room():changeKingdom(betaHolder, "shu") end)
  lu.assertEquals(C.availableRetinues(room(), "wei"), {})
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_beta")
end

function Testziqiao_commander_retinue:testAbilitySourceCostAndManualViewAs()
  local sourceHolder, user = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(user, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  reveal(sourceHolder, false)
  reveal(user, false)
  reveal(user, true)

  local sources = C.abilitySources(user)
  lu.assertEquals(#sources, 1)
  lu.assertEquals(sources[1].general, "ziqiao_test__commander_alpha")
  lu.assertEquals(user:getMark(C.SOURCE_MARK), { "ziqiao_test__commander_alpha" })

  local skill = Fk.skills[C.ABILITY_SKILL]
  lu.assertTrue(skill:enabledAtPlay(user))
  lu.assertTrue(skill:enabledAtResponse(user, false))
  lu.assertFalse(skill:enabledAtResponse(user, true))
  lu.assertFalse(skill:enabledAtNullification(user))

  local source = C.source(room(), "ziqiao_test__commander_alpha")
  lu.assertEquals(C.costCandidates(user, source), { false, true })
  local card = C.buildViewAsCard(user, source.general)
  lu.assertNotNil(card)
  lu.assertEquals(card.trueName, "slash")
  lu.assertEquals(card:getMark(C.CARD_SOURCE_MARK), source.general)
  lu.assertEquals(card.skillName, C.ABILITY_SKILL)
end

function Testziqiao_commander_retinue:testJiananRestrictionUpdatesCommanderCostsAndExpires()
  local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
  local user, holder = room().players[1], room().players[2]
  local own, borrowed = "ziqiao_test__commander_alpha", "ziqiao_test__commander_beta"
  setHidden(user, own, "ziqiao_test__wei_1", "wei")
  setHidden(holder, borrowed, "ziqiao_test__wei_2", "wei")
  reveal(user, false)
  reveal(holder, false)
  local source = sourceOf(own)
  lu.assertEquals(C.costCandidates(user, source), {true})
  FkTest.runInRoom(function() Wei.bind(room(), user, true, "ziqiao_test__wei_1") end)
  lu.assertEquals(C.costCandidates(user, source), {})
  lu.assertEquals(C.costCandidates(user, sourceOf(borrowed)), {false})
  lu.assertFalse(table.contains(user:getTableMark(C.SOURCE_MARK), own))
  lu.assertFalse(C.payCost(user, source, true))
  FkTest.runInRoom(function() Wei.unbind(room(), user) end)
  lu.assertEquals(C.costCandidates(user, source), {true})
  lu.assertTrue(table.contains(user:getTableMark(C.SOURCE_MARK), own))
end

function Testziqiao_commander_retinue:testCostExcludesTheProvidingCommander()
  local user = room().players[1]
  setHidden(user, "ziqiao_test__commander_alpha", "ziqiao_test__wei_1", "wei")
  reveal(user, false)
  reveal(user, true)
  local source = C.source(room(), "ziqiao_test__commander_alpha")
  lu.assertEquals(C.costCandidates(user, source), { true })
  lu.assertFalse(C.payCost(user, source, false))
  lu.assertEquals(user.general, "ziqiao_test__commander_alpha")
end

function Testziqiao_commander_retinue:testLordCardIsNotACostButOtherPositionStillIs()
  local sourceHolder, user = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  -- 暗置的真实君主牌在主将位，副将位是普通武将；势力已由副将确定。
  setHidden(user, "ziqiao_heg__em_shu001", "ziqiao_test__wei_1", "wei")
  reveal(sourceHolder, false)
  reveal(user, true)
  FkTest.runInRoom(function() room():setPlayerProperty(user, "kingdom", "wei") end)
  lu.assertEquals(user.general, "anjiang")
  lu.assertEquals(user:getMark("__heg_general"), "ziqiao_heg__em_shu001")

  local source = sourceOf("ziqiao_test__commander_alpha")
  lu.assertEquals(C.costCandidates(user, source), { true })
  lu.assertFalse(C.payCost(user, source, false))
  lu.assertEquals(user.general, "anjiang")
  lu.assertEquals(user:getMark("__heg_general"), "ziqiao_heg__em_shu001")

  local paid
  FkTest.runInRoom(function() paid = C.payCost(user, source, true) end)
  lu.assertTrue(paid)
  lu.assertNotEquals(user.deputyGeneral, "ziqiao_test__wei_1")
  lu.assertEquals(user:getMark("__heg_general"), "ziqiao_heg__em_shu001")
end

function Testziqiao_commander_retinue:testPayCostRemovesGeneralAndUsesMarkedCard()
  local sourceHolder, user, target = room().players[1], room().players[2], room().players[3]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(user, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  setHidden(target, "ziqiao_test__wei_3", nil, "wei")
  reveal(sourceHolder, false)
  reveal(user, false)
  reveal(user, true)
  reveal(target, false)

  local source = C.source(room(), "ziqiao_test__commander_alpha")
  local card = C.buildViewAsCard(user, source.general)
  lu.assertNotNil(card)
  FkTest.setNextReplies(user, { { "ziqiao_test__retinue_alpha" } })
  local paid
  FkTest.runInRoom(function() paid = C.payCost(user, source, false) end)
  lu.assertTrue(paid)
  lu.assertTrue(C.isSoldier(user.general))
  lu.assertFalse(user:hasSkill("hs__jianxiong"))

  local hp = target.hp
  FkTest.runInRoom(function()
    room():useCard { from = user, tos = { target }, card = card }
  end)
  lu.assertEquals(target.hp, hp - 1)
end

function Testziqiao_commander_retinue:testCharacterJoiningFactionConvertsCarriedWhiteSoldier()
  local sourceHolder, target = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(target, "ziqiao_test__wei_1", nil, "wei")
  reveal(sourceHolder, false)
  setBlankDirect(target, true)
  lu.assertTrue(C.isBlankSoldier(target.deputyGeneral))
  FkTest.setNextReplies(target, { { "ziqiao_test__retinue_alpha" } })
  reveal(target, false)
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_alpha")
end

function Testziqiao_commander_retinue:testRetinueChoiceOffersIndependentGeneralCards()
  local sourceHolder, target = room().players[1], room().players[2]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(target, "ziqiao_test__wei_1", nil, "wei")
  reveal(target, false)
  setBlankDirect(target, true)

  local captured, chosen
  FkTest.setRoomBreakpoint(target, "AskForGeneral", function(data)
    if captured then return false end
    captured = data
    local default = room().current_request.default_reply[target.id][1]
    chosen = data[1][1] == default and data[1][2] or data[1][1]
    FkTest.setNextReplies(target, { { chosen } })
    return false
  end)
  reveal(sourceHolder, false)

  lu.assertNotNil(captured)
  lu.assertEquals(captured[1], { "ziqiao_test__retinue_alpha", "ziqiao_test__retinue_beta" })
  lu.assertEquals(captured[2], 1)
  lu.assertTrue(captured[3])
  for _, name in ipairs(captured[1]) do
    lu.assertTrue(C.isRetinue(name))
    lu.assertTrue(Fk.generals[name].hidden)
    lu.assertTrue(#Fk.generals[name]:getSkillNameList() > 0)
  end
  lu.assertEquals(target.deputyGeneral, chosen)
end

function Testziqiao_commander_retinue:testManualViewAsBeforeUsePaysTheChosenCost()
  local user = room().players[1]
  setHidden(user, "ziqiao_test__wei_1", "ziqiao_test__commander_alpha", "wei")
  reveal(user, false)
  reveal(user, true)
  local skill = Fk.skills[C.ABILITY_SKILL]
  skill.interaction.data = "ziqiao_test__commander_alpha"
  local card = skill:viewAs(user, {})
  lu.assertNotNil(card)
  lu.assertEquals(card:getMark(C.CARD_SOURCE_MARK), "ziqiao_test__commander_alpha")
  lu.assertEquals(C.costCandidates(user, sourceOf("ziqiao_test__commander_alpha")), { false })

  FkTest.setNextReplies(user, { { "ziqiao_test__retinue_beta" } })
  local ret
  FkTest.runInRoom(function()
    ret = skill:beforeUse(user, { from = user, tos = {}, card = card })
  end)
  lu.assertNotEquals(ret, skill.name)
  lu.assertTrue(C.isSoldier(user.general))
  lu.assertEquals(user.deputyGeneral, "ziqiao_test__commander_alpha")
  skill.interaction.data = nil
end

function Testziqiao_commander_retinue:testAnotherSameFactionSoldierDoesNotBlockPayment()
  local sourceHolder, user, soldierPlayer = room().players[1], room().players[2], room().players[3]
  setHidden(sourceHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(user, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  setHidden(soldierPlayer, "ziqiao_test__wei_3", nil, "wei")
  reveal(sourceHolder, false)
  reveal(user, false)
  reveal(user, true)
  reveal(soldierPlayer, false)
  setBlankDirect(soldierPlayer, true)

  lu.assertTrue(#C.abilitySources(user) > 0)
  FkTest.setNextReplies(user, { { "ziqiao_test__retinue_alpha" } })
  local paid
  FkTest.runInRoom(function()
    paid = C.payCost(user, sourceOf("ziqiao_test__commander_alpha"), true)
  end)
  lu.assertTrue(paid)
end

function Testziqiao_commander_retinue:testDeathStopsAbilityButKeepsRetinueTypes()
  local holder, target = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(target, "ziqiao_test__wei_1", nil, "wei")
  reveal(holder, false)
  reveal(target, false)
  lu.assertTrue(#C.abilitySources(target) > 0)

  FkTest.runInRoom(function()
    room():damage { to = holder, damage = 100, damageType = fk.NormalDamage }
  end)
  lu.assertTrue(holder.dead)
  lu.assertFalse(sourceOf("ziqiao_test__commander_alpha").revealed)
  lu.assertTrue(table.contains(C.availableRetinues(room(), "wei"), "ziqiao_test__retinue_alpha"))

  FkTest.setNextReplies(target, { { "ziqiao_test__retinue_beta" } })
  FkTest.runInRoom(function()
    room():changeHero(target, "blank_shibing", false, true, false, false, false)
    room():setPlayerMark(target, "__heg_deputy", "blank_shibing")
  end)
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_beta")
end

function Testziqiao_commander_retinue:testRetinueSkillActivatesAndCleanupRemovesItFromPile()
  local holder, target = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(target, "ziqiao_test__wei_1", nil, "wei")
  reveal(holder, false)
  reveal(target, false)
  FkTest.setNextReplies(target, { { "ziqiao_test__retinue_alpha" } })
  FkTest.runInRoom(function()
    room():changeHero(target, "blank_shibing", false, true, false, false, false)
    room():setPlayerMark(target, "__heg_deputy", "blank_shibing")
  end)
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_alpha")
  lu.assertTrue(target:hasSkill("ziqiao_test__retinue_skill_a"))

  FkTest.runInRoom(function()
    room():damage { from = holder, to = target, damage = 1, damageType = fk.NormalDamage }
  end)
  lu.assertEquals(target:getMark("ziqiao_test_retinue_damaged"), 1)

  sourceOf("ziqiao_test__commander_alpha").factions = {}
  FkTest.runInRoom(function() H.removeGeneral(target, true) end)
  lu.assertFalse(target:hasSkill("ziqiao_test__retinue_skill_a"))
  lu.assertFalse(table.contains(room().general_pile, "ziqiao_test__retinue_alpha"))
end

function Testziqiao_commander_retinue:testExchangeMigratesRevealedCommanderAndConvertsNewPosition()
  local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
  local holder, swapper, observer = room().players[1], room().players[2], room().players[4]
  setHidden(holder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(swapper, "ziqiao_test__shu_1", nil, "shu")
  setHidden(observer, "ziqiao_test__shu_2", nil, "shu")
  reveal(holder, false)
  reveal(swapper, false)
  reveal(observer, false)
  setBlankDirect(swapper, true)

  FkTest.setNextReplies(swapper, { { "ziqiao_test__retinue_alpha" } })
  local context
  FkTest.runInRoom(function()
    context = Exchange.exchange(room(),
      { player = holder, isDeputy = false },
      { player = swapper, isDeputy = false },
      { cross_kingdom = true })
  end)
  lu.assertNotNil(context)
  lu.assertEquals(swapper.general, "ziqiao_test__commander_alpha")
  lu.assertNil(sourceOf("ziqiao_test__commander_alpha").factions["wei"])
  lu.assertTrue(sourceOf("ziqiao_test__commander_alpha").factions["shu"])
  lu.assertEquals(swapper.deputyGeneral, "ziqiao_test__retinue_alpha")
  lu.assertTrue(#C.abilitySources(observer) > 0)
  lu.assertEquals(#C.abilitySources(holder), 0)
  lu.assertNil(C.buildViewAsCard(holder, "ziqiao_test__commander_alpha"))
end

function Testziqiao_commander_retinue:testExchangeWhiteSoldierCountsAsObtained()
  local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
  local holder, blankOwner, receiver = room().players[1], room().players[2], room().players[3]
  setHidden(holder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(blankOwner, "ziqiao_test__shu_1", nil, "shu")
  setHidden(receiver, "ziqiao_test__wei_1", nil, "wei")
  reveal(holder, false)
  reveal(blankOwner, false)
  reveal(receiver, false)
  setBlankDirect(blankOwner, true)
  FkTest.runInRoom(function()
    room():changeHero(receiver, "ziqiao_test__wei_2", false, true, false, false, false)
    room():setPlayerMark(receiver, "__heg_deputy", "ziqiao_test__wei_2")
  end)

  FkTest.setNextReplies(receiver, { { "ziqiao_test__retinue_beta" } })
  FkTest.runInRoom(function()
    local context = Exchange.exchange(room(),
      { player = blankOwner, isDeputy = true },
      { player = receiver, isDeputy = true },
      { cross_kingdom = true })
    lu.assertNotNil(context)
    lu.assertEquals(#context.obtained_soldiers, 1)
  end)
  lu.assertEquals(receiver.deputyGeneral, "ziqiao_test__retinue_beta")
end

function Testziqiao_commander_retinue:testClientViewAsBuildsCardWithoutServerSourceTag()
  local skill = Fk.skills[C.ABILITY_SKILL]
  local card
  FkTest.runInClient(function()
    skill.interaction.data = "ziqiao_test__commander_alpha"
    card = skill:viewAs(Self, {})
    skill.interaction.data = nil
  end)
  lu.assertNotNil(card)
  lu.assertEquals(card.name, "ziqiao__thunder__slash")
  lu.assertEquals(card:getMark(C.CARD_SOURCE_MARK), "ziqiao_test__commander_alpha")
end

function Testziqiao_commander_retinue:testServerRejectsSourceCardMismatch()
  local user = room().players[1]
  setHidden(user, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  reveal(user, false)
  reveal(user, true)
  local skill = Fk.skills[C.ABILITY_SKILL]
  local card = C.viewAsCardForClient(user, "ziqiao_test__commander_alpha")
  lu.assertNotNil(card)
  -- 伪造客户端标记：牌面是甲的雷杀，却声称来源是乙的测试杀。
  card:setMark(C.CARD_SOURCE_MARK, "ziqiao_test__commander_beta")
  local ret = skill:beforeUse(user, { from = user, tos = {}, card = card })
  lu.assertEquals(ret, skill.name)
  lu.assertEquals(user.general, "ziqiao_test__wei_1")
end

function Testziqiao_commander_retinue:testNullificationSourceIsUsableButPureResponseStillBlocked()
  local holder, user = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_test__commander_gamma", nil, "wu")
  setHidden(user, "ziqiao_test__wu_1", "ziqiao_test__wu_2", "wu")
  reveal(holder, false)
  reveal(user, false)
  reveal(user, true)

  local oldPattern = Fk.currentResponsePattern
  Fk.currentResponsePattern = "nullification"
  local skill = Fk.skills[C.ABILITY_SKILL]
  lu.assertTrue(C.hasNullificationSource(user))
  lu.assertTrue(skill:enabledAtNullification(user))
  lu.assertFalse(skill:enabledAtResponse(user, true))
  lu.assertTrue(skill:enabledAtResponse(user, false))
  Fk.currentResponsePattern = oldPattern

  local card = C.buildViewAsCard(user, "ziqiao_test__commander_gamma")
  lu.assertNotNil(card)
  lu.assertEquals(card.trueName, "nullification")
  lu.assertTrue(card.is_passive)

  local clientCard
  FkTest.runInClient(function()
    skill.interaction.data = "ziqiao_test__commander_gamma"
    clientCard = skill:viewAs(Self, {})
    skill.interaction.data = nil
  end)
  lu.assertNotNil(clientCard)
  lu.assertEquals(clientCard.trueName, "nullification")
  lu.assertTrue(clientCard.is_passive)

  FkTest.setNextReplies(user, { { "ziqiao_test__retinue_alpha" } })
  local paid
  FkTest.runInRoom(function()
    paid = C.payCost(user, sourceOf("ziqiao_test__commander_gamma"), false)
  end)
  lu.assertTrue(paid)
end

function Testziqiao_commander_retinue:testMultipleSourcesMatchTheSelectedSource()
  local alphaHolder, deltaHolder, user = room().players[1], room().players[2], room().players[3]
  setHidden(alphaHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(deltaHolder, "ziqiao_test__commander_delta", nil, "wei")
  setHidden(user, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  reveal(alphaHolder, false)
  reveal(deltaHolder, false)
  reveal(user, false)
  reveal(user, true)

  local sources = C.abilitySources(user)
  lu.assertEquals(#sources, 2)
  local names = {}
  for _, source in ipairs(sources) do table.insert(names, source.general) end
  lu.assertTrue(table.contains(names, "ziqiao_test__commander_alpha"))
  lu.assertTrue(table.contains(names, "ziqiao_test__commander_delta"))

  local skill = Fk.skills[C.ABILITY_SKILL]
  skill.interaction.data = "ziqiao_test__commander_delta"
  local card = skill:viewAs({}, {})
  skill.interaction.data = nil
  lu.assertNotNil(card)
  lu.assertEquals(card.name, "ziqiao__thunder__slash")
  lu.assertEquals(card:getMark(C.CARD_SOURCE_MARK), "ziqiao_test__commander_delta")

  local serverCard = C.buildViewAsCard(user, "ziqiao_test__commander_delta")
  lu.assertNotNil(serverCard)
  lu.assertEquals(serverCard:getMark(C.CARD_SOURCE_MARK), "ziqiao_test__commander_delta")

  FkTest.setNextReplies(user, { { "ziqiao_test__retinue_alpha" } })
  local paid
  FkTest.runInRoom(function()
    paid = C.payCost(user, sourceOf("ziqiao_test__commander_delta"), false)
  end)
  lu.assertTrue(paid)
end

local function setCurrent(player)
  FkTest.runInRoom(function() room():setCurrent(player) end)
end

--- 测试房间没有回合流程可依赖。先把势力写到属性上，使 revealGeneral 跳过
--- 「同势力人数过多自动转野心家」的随机分支，保证多势力场景可复现。
local function settleKingdom(player, kingdom)
  FkTest.runInRoom(function() room():setPlayerProperty(player, "kingdom", kingdom) end)
end

local function revealBoth(player)
  reveal(player, false)
  reveal(player, true)
end

--- 白板士兵通过真实的武将变更入口取得，以便触发同一转换流程。
local function gainBlankAt(player, isDeputy)
  FkTest.runInRoom(function()
    room():changeHero(player, "blank_shibing", false, isDeputy, false, false, false)
    room():setPlayerMark(player, isDeputy and "__heg_deputy" or "__heg_general", "blank_shibing")
  end)
end

--- 走引擎真实的 Request→handleUseCardReply 分支（view_as → before_use 支付 →
--- room:useCard），从而真正经过 PreCardUse、使用宣告和 CardUseFinished。
--- 返回 handleUseCardReply 的结果：字符串表示被技能取消，nil 表示已进入使用。
local function useAbilityThroughEngine(player, sourceKey, tos)
  local skill = Fk.skills[C.ABILITY_SKILL]
  local targetIds = {}
  for _, target in ipairs(tos or {}) do table.insert(targetIds, target.id) end
  local result
  FkTest.runInRoom(function()
    result = room():handleUseCardReply(player, {
      card = { skill = C.ABILITY_SKILL, subcards = {} },
      targets = targetIds,
      interaction_data = sourceKey,
    }, nil)
    skill.interaction.data = nil
  end)
  return result
end

function Testziqiao_commander_retinue:testIndependentWangPingSpendsLiuShanToUseSlashAndGainsWudang()
  local player, neighbor, lord = room().players[1], room().players[2], room().players[8]
  local commander, retinue = "ziqiao_heg__shu023", "ziqiao_heg__retinue_wudang_feijun"
  setHidden(player, "ziqiao_heg__shu013", commander, "shu")
  settleKingdom(player, "shu")
  revealBoth(player)
  setHidden(neighbor, "ziqiao_test__shu_2", "ziqiao_test__shu_3", "shu")
  settleKingdom(neighbor, "shu")
  revealBoth(neighbor)
  setGeneral(lord, "ziqiao_heg__em_shu001", false, false)
  settleKingdom(lord, "shu")
  setCurrent(player)
  FkTest.runInRoom(function()
    room():setPlayerMark(lord, "__heg_kingdom", "shu")
    for _, other in ipairs(room():getOtherPlayers(lord)) do
      FkTest.setNextReplies(other, { { "Cancel" } })
    end
    room():killPlayer { who = lord }
  end)
  lu.assertEquals(player.kingdom, "wild")
  lu.assertEquals(neighbor.kingdom, "wild")
  local ownFaction, otherFaction
  FkTest.runInRoom(function()
    ownFaction, otherFaction = H.getKingdom(player), H.getKingdom(neighbor)
  end)
  lu.assertNotEquals(ownFaction, otherFaction)
  lu.assertNil(sourceOf(commander).factions.shu)
  lu.assertEquals(C.availableRetinues(room(), ownFaction), { retinue })
  lu.assertEquals(C.availableRetinues(room(), otherFaction), {})
  lu.assertEquals(C.markSources(player), { commander })
  lu.assertEquals(C.markSources(neighbor), {})
  lu.assertNil(useAbilityThroughEngine(player, commander, { neighbor }))
  lu.assertEquals(player.general, retinue)
  lu.assertEquals(player.deputyGeneral, commander)
end

local function setupHiddenSimaLun()
  local player = room().players[1]
  local original, commander = "ziqiao_heg__am_jin039", "ziqiao_heg__jin002"
  setHidden(player, original, commander, "jin")
  FkTest.runInRoom(function()
    player.role = "jin"
    room():setBanner("all_kingdoms", { "wei", "shu", "wu", "jin" })
    room():setPlayerMark(player, "__heg_wild", 1)
    room():setPlayerMark(player, "__heg_init_kingdom", "jin")
  end)
  settleKingdom(player, "jin")
  reveal(player, true)
  setCurrent(player)
  return player, original, commander
end

function Testziqiao_commander_retinue:testHiddenSimaLunPaysWithoutRevealingOrFounding()
  local player, original, commander = setupHiddenSimaLun()
  local retinue = "ziqiao_heg__retinue_fuxin_sishi"
  local events = {}
  local logic = room().logic
  local trigger = logic.trigger
  function logic:trigger(event, who, data, ...)
    if who == player then
      if event == fk.GeneralShown and data.m == original then table.insert(events, "shown") end
      if event == H.GeneralRemoving or event == H.GeneralRemoved then
        table.insert(events, { event == H.GeneralRemoving and "removing" or "removed", data.origName })
      end
    end
    return trigger(self, event, who, data, ...)
  end
  lu.assertEquals(C.costCandidates(player, sourceOf(commander)), { false })
  lu.assertNil(useAbilityThroughEngine(player, commander, { room().players[2] }))
  lu.assertEquals(events, { { "removing", original }, { "removed", original } })
  lu.assertEquals(player.kingdom, "jin")
  lu.assertEquals(player.role, "jin")
  lu.assertEquals(player:getMark("__heg_wild"), 0)
  lu.assertEquals(player.general, retinue)
  lu.assertEquals(player:getMark("__heg_general"), retinue)
  lu.assertEquals(player.deputyGeneral, commander)
  local discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
  lu.assertTrue(discard.contains(room(), original))
  for _, name in ipairs(Fk.generals[original]:getSkillNameList()) do
    lu.assertFalse(player:isFakeSkill(name))
  end
end

function Testziqiao_commander_retinue:testRevealedSimaLunMovesDeputysSourceAndCannotBePaid()
  local player, original, commander = setupHiddenSimaLun()
  reveal(player, false)
  lu.assertEquals(player.kingdom, "wild")
  lu.assertTrue(table.contains(H.wildKingdoms, player.role))
  lu.assertEquals(sourceOf(commander).factions, { [player.role] = true })
  lu.assertEquals(C.costCandidates(player, sourceOf(commander)), {})
  FkTest.runInRoom(function()
    H.removeGeneral(player, false)
  end)
  lu.assertEquals(player.general, original)
end

local REENTRY_SKILL = "ziqiao_test__reentry_probe"
local ABORT_SKILL = "ziqiao_test__abort_pre_card_use"

local function addTestSkillOnce(name, build)
  if Fk.skills[name] ~= nil then return end
  local skeleton = fk.CreateSkill { name = name }
  build(skeleton)
  Fk:addSkill(skeleton:createSkill())
end

addTestSkillOnce(REENTRY_SKILL, function(skeleton)
  skeleton:addEffect(H.GeneralRemoving, {
    global = true,
    can_trigger = function(self, event, target, player, data)
      return target == player and player.room:getTag("ziqiao_test_reentry_active") == true
    end,
    on_trigger = function(self, event, target, player, data)
      local room = player.room
      local other = room:getPlayerById(room:getTag("ziqiao_test_reentry_player") or 0)
      local source = C.source(room, room:getTag("ziqiao_test_reentry_source") or "")
      if other == nil or source == nil then return end
      -- 支付/移将回调期间同一来源仍被临时占用，必须拒绝且不扣将。
      room:setTag("ziqiao_test_reentry_result", C.payCost(other, source, false))
    end,
  })
end)

addTestSkillOnce(ABORT_SKILL, function(skeleton)
  skeleton:addEffect(fk.PreCardUse, {
    global = true,
    priority = 100,
    can_trigger = function(self, event, target, player, data)
      return target == player and player.room:getTag("ziqiao_test_abort_active") == true
        and data.card ~= nil and data.card:getMark(C.CARD_SOURCE_MARK) ~= nil
    end,
    on_trigger = function(self, event, target, player, data)
      return true
    end,
  })
end)

local function grantProbe(player, name)
  FkTest.runInRoom(function()
    room():handleAddLoseSkills(player, name, nil, false, true)
  end)
end

--- 每张偏将全场只能实际取得一次，且跨势力、离场与重新明置都不刷新。
function Testziqiao_commander_retinue:testLimitedRetinueIsTakenOnceAndNeverRefreshes()
  local holder, first, second, migrant = room().players[1], room().players[2], room().players[3], room().players[5]
  setHidden(holder, "ziqiao_test__commander_guanyu", "ziqiao_test__shu_1", "shu")
  setHidden(first, "ziqiao_test__shu_2", "ziqiao_test__shu_3", "shu")
  setHidden(second, "ziqiao_test__shu_4", "ziqiao_test__shu_5", "shu")
  setHidden(migrant, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  settleKingdom(holder, "shu")
  settleKingdom(first, "shu")
  settleKingdom(second, "shu")
  settleKingdom(migrant, "wei")
  revealBoth(first)
  revealBoth(second)
  revealBoth(migrant)
  setBlankDirect(first, true)
  setBlankDirect(second, true)
  setCurrent(first)

  -- 只有一张偏将可得时，最先处理的角色自动取得。
  reveal(holder, false)
  lu.assertEquals(first.deputyGeneral, "ziqiao_test__retinue_zhoucang")
  lu.assertTrue(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_zhoucang"))
  lu.assertTrue(C.isBlankSoldier(second.deputyGeneral))
  lu.assertEquals(C.availableRetinues(room(), "shu"), {})

  -- 偏将离场（被移除成白板）不刷新取得记录。
  FkTest.runInRoom(function() H.removeGeneral(first, true) end)
  lu.assertTrue(C.isBlankSoldier(first.deputyGeneral))
  lu.assertTrue(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_zhoucang"))
  lu.assertEquals(C.availableRetinues(room(), "shu"), {})

  -- 来源迁移到另一势力后，新势力也不能再取得同一张偏将。
  FkTest.runInRoom(function() room():changeKingdom(holder, "wei") end)
  lu.assertTrue(sourceOf("ziqiao_test__commander_guanyu").factions["wei"])
  lu.assertNil(sourceOf("ziqiao_test__commander_guanyu").factions["shu"])
  lu.assertEquals(C.availableRetinues(room(), "wei"), {})
  lu.assertEquals(C.availableRetinues(room(), "shu"), {})

  -- 重新明置来源仍不重置。
  FkTest.runInRoom(function() holder:hideGeneral(false) end)
  reveal(holder, false)
  lu.assertTrue(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_zhoucang"))
  lu.assertEquals(C.availableRetinues(room(), "wei"), {})

  -- 迁移后的新势力角色取得白板士兵时保留白板。
  gainBlankAt(migrant, true)
  lu.assertTrue(C.isBlankSoldier(migrant.deputyGeneral))
end

--- 多名角色及同一角色的两个位置从当前回合角色起按逆时针逐位结算。
function Testziqiao_commander_retinue:testLimitedRetinuesFollowActionOrderAndBothPositions()
  local guanyuHolder, caorenHolder = room().players[1], room().players[2]
  local target5, target7, target3 = room().players[5], room().players[7], room().players[3]
  setHidden(guanyuHolder, "ziqiao_test__commander_guanyu", "ziqiao_test__shu_1", "shu")
  setHidden(caorenHolder, "ziqiao_test__commander_caoren", "ziqiao_test__shu_2", "shu")
  setHidden(target5, "ziqiao_test__shu_3", "ziqiao_test__shu_4", "shu")
  setHidden(target7, "ziqiao_test__shu_5", "ziqiao_test__shu_6", "shu")
  setHidden(target3, "ziqiao_test__shu_7", "ziqiao_test__shu_8", "shu")
  settleKingdom(guanyuHolder, "shu")
  settleKingdom(caorenHolder, "shu")
  settleKingdom(target5, "shu")
  settleKingdom(target7, "shu")
  settleKingdom(target3, "shu")
  -- 先让关羽来源登记，再让目标角色明置并取得白板。
  reveal(guanyuHolder, false)
  revealBoth(target5)
  revealBoth(target7)
  revealBoth(target3)
  setBlankDirect(target5, false)
  setBlankDirect(target5, true)
  setBlankDirect(target7, true)
  setBlankDirect(target3, false)
  setCurrent(target5)
  -- 引擎行动顺序（当前回合角色起、下家即逆时针）应为 5 → 7 → 3。
  local ordered = C.orderedAlivePlayers(room())
  local rank = {}
  for index, player in ipairs(ordered) do rank[player.id] = index end
  lu.assertTrue(rank[target5.id] < rank[target7.id])
  lu.assertTrue(rank[target7.id] < rank[target3.id])

  -- 明置曹仁来源时，两个限一来源同时有效，一次性结算全部白板位置。
  FkTest.cleanNextReplies(target5)
  FkTest.setNextReplies(target5, { { "ziqiao_test__retinue_zhoucang" } })
  reveal(caorenHolder, false)

  lu.assertEquals(target5.general, "ziqiao_test__retinue_zhoucang")
  lu.assertEquals(target5.deputyGeneral, "ziqiao_test__retinue_niujin")
  lu.assertTrue(C.isBlankSoldier(target7.deputyGeneral))
  lu.assertTrue(C.isBlankSoldier(target3.general))
  lu.assertTrue(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_zhoucang"))
  lu.assertTrue(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_niujin"))
  lu.assertEquals(C.availableRetinues(room(), "shu"), {})
end

--- 先取得周仓，另一名无士兵角色仍可借关羽使用【酒】。
function Testziqiao_commander_retinue:testBorrowingCardAfterRetinueTaken()
  local holder, target, borrower, other = room().players[1], room().players[2], room().players[3], room().players[4]
  local weiUser = room().players[5]
  setHidden(holder, "ziqiao_test__commander_guanyu", "ziqiao_test__shu_1", "shu")
  setHidden(target, "ziqiao_test__shu_2", "ziqiao_test__shu_3", "shu")
  setHidden(borrower, "ziqiao_test__shu_4", "ziqiao_test__shu_5", "shu")
  setHidden(other, "ziqiao_test__shu_6", "ziqiao_test__shu_7", "shu")
  setHidden(weiUser, "ziqiao_test__wei_3", "ziqiao_test__wei_4", "wei")
  settleKingdom(holder, "shu")
  settleKingdom(target, "shu")
  settleKingdom(borrower, "shu")
  settleKingdom(other, "shu")
  settleKingdom(weiUser, "wei")
  reveal(holder, false)
  revealBoth(target)
  revealBoth(borrower)
  revealBoth(other)
  revealBoth(weiUser)
  gainBlankAt(target, true)
  lu.assertEquals(target.deputyGeneral, "ziqiao_test__retinue_zhoucang")
  lu.assertTrue(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_zhoucang"))
  lu.assertFalse(C.limitedAbilityUsed(room(), "ziqiao_test__commander_guanyu"))

  local skill = Fk.skills[C.ABILITY_SKILL]
  FkTest.setNextReplies(borrower, { { "mainGeneral" } })
  local use = useAbilityThroughEngine(borrower, "ziqiao_test__commander_guanyu")
  lu.assertNotEquals(type(use), "string")
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_guanyu"))
  lu.assertFalse(C.abilityReserved(room(), "ziqiao_test__commander_guanyu"))
  lu.assertTrue(C.isBlankSoldier(borrower.general))
  lu.assertTrue(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_zhoucang"))

  -- 已用尽的来源对所有人立即禁用，且再次尝试不会误扣武将。
  lu.assertNil(C.buildViewAsCard(other, "ziqiao_test__commander_guanyu"))
  local before = { other.general, other.deputyGeneral }
  local paid
  FkTest.runInRoom(function()
    paid = C.payCost(other, sourceOf("ziqiao_test__commander_guanyu"), false)
  end)
  lu.assertFalse(paid)
  lu.assertEquals(other.general, before[1])
  lu.assertEquals(other.deputyGeneral, before[2])
  lu.assertEquals(#C.abilitySources(other), 0)
  lu.assertEquals(other:getMark(C.SOURCE_MARK), 0)

  -- 伪造牌面或被取消的旧牌在 before_use 被拒，同样不消耗次数。
  local forged = Fk:cloneCard("ziqiao_test__slash")
  forged.skillName = C.ABILITY_SKILL
  forged:setMark(C.CARD_SOURCE_MARK, "ziqiao_test__commander_guanyu")
  local forgedBefore = { other.general, other.deputyGeneral }
  local rejected, staleRejected
  FkTest.runInRoom(function()
    rejected = skill:beforeUse(other, { from = other, card = forged })
    staleRejected = skill:beforeUse(other, { from = other, card = card })
  end)
  lu.assertEquals(rejected, C.ABILITY_SKILL)
  lu.assertEquals(staleRejected, C.ABILITY_SKILL)
  lu.assertEquals(other.general, forgedBefore[1])
  lu.assertEquals(other.deputyGeneral, forgedBefore[2])

  -- 来源迁移势力、重新明置也不重置已用记录；新势力角色同样不能再借。
  FkTest.runInRoom(function() room():changeKingdom(holder, "wei") end)
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_guanyu"))
  lu.assertNil(C.buildViewAsCard(weiUser, "ziqiao_test__commander_guanyu"))
  local weiBefore = { weiUser.general, weiUser.deputyGeneral }
  local weiPaid
  FkTest.runInRoom(function()
    weiPaid = C.payCost(weiUser, sourceOf("ziqiao_test__commander_guanyu"), false)
  end)
  lu.assertFalse(weiPaid)
  lu.assertEquals(weiUser.general, weiBefore[1])
  lu.assertEquals(weiUser.deputyGeneral, weiBefore[2])

  FkTest.runInRoom(function() holder:hideGeneral(false) end)
  reveal(holder, false)
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_guanyu"))
end

--- 首次借酒选择其他翼从时，周仓仍留待之后取得。
function Testziqiao_commander_retinue:testBorrowingCardMayChooseOtherThenTakeRetinueLater()
  local holder, betaHolder, user, latecomer = room().players[1], room().players[2], room().players[3], room().players[4]
  setHidden(holder, "ziqiao_test__commander_guanyu", "ziqiao_test__shu_1", "shu")
  setHidden(betaHolder, "ziqiao_test__commander_beta", "ziqiao_test__shu_2", "shu")
  setHidden(user, "ziqiao_test__shu_3", "ziqiao_test__shu_4", "shu")
  setHidden(latecomer, "ziqiao_test__shu_5", "ziqiao_test__shu_6", "shu")
  settleKingdom(holder, "shu")
  settleKingdom(betaHolder, "shu")
  settleKingdom(user, "shu")
  settleKingdom(latecomer, "shu")
  reveal(holder, false)
  reveal(betaHolder, false)
  revealBoth(user)
  revealBoth(latecomer)
  lu.assertEquals(C.availableRetinues(room(), "shu"),
    { "ziqiao_test__retinue_beta", "ziqiao_test__retinue_zhoucang" })

  FkTest.setNextReplies(user, {
    { "mainGeneral" },
    { "ziqiao_test__retinue_beta" },
  })
  local use = useAbilityThroughEngine(user, "ziqiao_test__commander_guanyu")
  lu.assertNotEquals(type(use), "string")
  lu.assertEquals(user.general, "ziqiao_test__retinue_beta")
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_guanyu"))
  lu.assertFalse(C.abilityReserved(room(), "ziqiao_test__commander_guanyu"))
  lu.assertFalse(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_zhoucang"))
  lu.assertTrue(table.contains(C.availableRetinues(room(), "shu"), "ziqiao_test__retinue_zhoucang"))

  -- 之后取得白板士兵的角色仍可选择周仓。
  FkTest.setNextReplies(latecomer, { { "ziqiao_test__retinue_zhoucang" } })
  gainBlankAt(latecomer, true)
  lu.assertEquals(latecomer.deputyGeneral, "ziqiao_test__retinue_zhoucang")
  lu.assertTrue(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_zhoucang"))
end

--- 同名牌不同来源独立；正常使用同名牌不消耗限一能力。
function Testziqiao_commander_retinue:testSameCardNameSourcesAreIndependent()
  local guanyuHolder, caorenHolder = room().players[1], room().players[2]
  local normalUser, guanyuUser, caorenUser = room().players[3], room().players[4], room().players[5]
  setHidden(guanyuHolder, "ziqiao_test__commander_guanyu", "ziqiao_test__shu_1", "shu")
  setHidden(caorenHolder, "ziqiao_test__commander_caoren", "ziqiao_test__shu_2", "shu")
  setHidden(normalUser, "ziqiao_test__shu_3", "ziqiao_test__shu_4", "shu")
  setHidden(guanyuUser, "ziqiao_test__shu_5", "ziqiao_test__shu_6", "shu")
  setHidden(caorenUser, "ziqiao_test__shu_7", "ziqiao_test__shu_8", "shu")
  settleKingdom(guanyuHolder, "shu")
  settleKingdom(caorenHolder, "shu")
  settleKingdom(normalUser, "shu")
  settleKingdom(guanyuUser, "shu")
  settleKingdom(caorenUser, "shu")
  reveal(guanyuHolder, false)
  reveal(caorenHolder, false)
  revealBoth(normalUser)
  revealBoth(guanyuUser)
  revealBoth(caorenUser)

  -- 正常使用一张真实的【酒】不影响任何统领来源。
  FkTest.runInRoom(function()
    room():useCard { from = normalUser, card = Fk:cloneCard("ziqiao__analeptic") }
  end)
  lu.assertNil(C.usedLimitedAbilities(room())["ziqiao_test__commander_guanyu"])
  lu.assertNil(C.usedLimitedAbilities(room())["ziqiao_test__commander_caoren"])
  lu.assertTrue(#C.abilitySources(normalUser) >= 2)

  FkTest.setNextReplies(guanyuUser, {
    { "mainGeneral" },
    { "ziqiao_test__retinue_zhoucang" },
  })
  local use = useAbilityThroughEngine(guanyuUser, "ziqiao_test__commander_guanyu")
  lu.assertNotEquals(type(use), "string")
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_guanyu"))
  lu.assertFalse(C.limitedAbilityUsed(room(), "ziqiao_test__commander_caoren"))

  -- 曹仁来源的同名牌【酒】仍可独立使用；此时只剩牛金可选，自动取得。
  FkTest.setNextReplies(caorenUser, { { "mainGeneral" } })
  local second = useAbilityThroughEngine(caorenUser, "ziqiao_test__commander_caoren")
  lu.assertNotEquals(type(second), "string")
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_caoren"))
  lu.assertEquals(caorenUser.general, "ziqiao_test__retinue_niujin")
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_guanyu"))
end

--- 限一来源的响应路径：无懈可击的“使用”窗口开放，用掉后全场立即失效。
function Testziqiao_commander_retinue:testLimitedNullificationSourceConsumesChance()
  local holder, user, other = room().players[1], room().players[2], room().players[3]
  setHidden(holder, "ziqiao_test__commander_taishici", "ziqiao_test__shu_1", "shu")
  setHidden(user, "ziqiao_test__shu_2", "ziqiao_test__shu_3", "shu")
  setHidden(other, "ziqiao_test__shu_4", "ziqiao_test__shu_5", "shu")
  settleKingdom(holder, "shu")
  settleKingdom(user, "shu")
  settleKingdom(other, "shu")
  reveal(holder, false)
  revealBoth(user)
  revealBoth(other)

  local skill = Fk.skills[C.ABILITY_SKILL]
  local oldPattern = Fk.currentResponsePattern
  Fk.currentResponsePattern = "nullification"
  lu.assertTrue(C.hasNullificationSource(user))
  lu.assertTrue(skill:enabledAtNullification(user))
  lu.assertFalse(skill:enabledAtResponse(user, true))
  Fk.currentResponsePattern = oldPattern

  local card = C.buildViewAsCard(user, "ziqiao_test__commander_taishici")
  lu.assertNotNil(card)
  lu.assertEquals(card.trueName, "nullification")
  lu.assertTrue(card.is_passive)
  FkTest.setNextReplies(user, { { "mainGeneral" } })
  local use = useAbilityThroughEngine(user, "ziqiao_test__commander_taishici")
  lu.assertNotEquals(type(use), "string")
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_taishici"))
  lu.assertFalse(C.abilityReserved(room(), "ziqiao_test__commander_taishici"))
  lu.assertTrue(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_quaxiaojiang"))
  lu.assertEquals(user.general, "ziqiao_test__retinue_quaxiaojiang")

  Fk.currentResponsePattern = "nullification"
  lu.assertFalse(C.hasNullificationSource(other))
  lu.assertFalse(skill:enabledAtNullification(other))
  Fk.currentResponsePattern = oldPattern
  lu.assertNil(C.buildViewAsCard(other, "ziqiao_test__commander_taishici"))
  local before = { other.general, other.deputyGeneral }
  local paid
  FkTest.runInRoom(function()
    paid = C.payCost(other, sourceOf("ziqiao_test__commander_taishici"), false)
  end)
  lu.assertFalse(paid)
  lu.assertEquals(other.general, before[1])
  lu.assertEquals(other.deputyGeneral, before[2])
end

--- 使用已宣告后被无懈可击抵消：次数不返还。
function Testziqiao_commander_retinue:testNullifiedAbilityUseStaysConsumed()
  local holder, user, victim, nullifier = room().players[1], room().players[2], room().players[3], room().players[4]
  setHidden(holder, "ziqiao_test__commander_duel", "ziqiao_test__shu_1", "shu")
  setHidden(user, "ziqiao_test__shu_2", "ziqiao_test__shu_3", "shu")
  setHidden(victim, "ziqiao_test__shu_4", "ziqiao_test__shu_5", "shu")
  setHidden(nullifier, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  settleKingdom(holder, "shu")
  settleKingdom(user, "shu")
  settleKingdom(victim, "shu")
  settleKingdom(nullifier, "wei")
  reveal(holder, false)
  revealBoth(user)
  revealBoth(victim)
  revealBoth(nullifier)

  local nullification
  FkTest.runInRoom(function()
    nullification = room():printCard("nullification")
    room():obtainCard(nullifier, nullification)
  end)
  lu.assertNotNil(nullification)
  lu.assertTrue(table.contains(nullifier:getCardIds("h"), nullification.id))
  local hp = victim.hp
  FkTest.setNextReplies(nullifier, { { card = nullification.id } })
  FkTest.setNextReplies(user, { { "mainGeneral" } })
  local use = useAbilityThroughEngine(user, "ziqiao_test__commander_duel", { victim })
  lu.assertNotEquals(type(use), "string")

  -- 效果已被抵消，但使用已宣告，限一机会保持已用。
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_duel"))
  lu.assertFalse(C.abilityReserved(room(), "ziqiao_test__commander_duel"))
  lu.assertEquals(victim.hp, hp)
  lu.assertFalse(table.contains(nullifier:getCardIds("h"), nullification.id))
end

--- before_use 支付、PreCardUse 中止：释放临时占用，不永久扣一次。
function Testziqiao_commander_retinue:testPreCardUseAbortReleasesReservation()
  local holder, user, backup = room().players[1], room().players[2], room().players[3]
  setHidden(holder, "ziqiao_test__commander_guanyu", "ziqiao_test__shu_1", "shu")
  setHidden(user, "ziqiao_test__shu_2", "ziqiao_test__shu_3", "shu")
  setHidden(backup, "ziqiao_test__shu_4", "ziqiao_test__shu_5", "shu")
  settleKingdom(holder, "shu")
  settleKingdom(user, "shu")
  settleKingdom(backup, "shu")
  reveal(holder, false)
  revealBoth(user)
  revealBoth(backup)
  grantProbe(user, ABORT_SKILL)
  FkTest.runInRoom(function() room():setTag("ziqiao_test_abort_active", true) end)

  FkTest.setNextReplies(user, { { "mainGeneral" } })
  local use = useAbilityThroughEngine(user, "ziqiao_test__commander_guanyu")
  lu.assertNotEquals(type(use), "string")
  lu.assertFalse(C.limitedAbilityUsed(room(), "ziqiao_test__commander_guanyu"))
  lu.assertFalse(C.abilityReserved(room(), "ziqiao_test__commander_guanyu"))
  -- 移将代价已支付（新白板按当时可得兵种转换），但本局机会未被永久消耗。
  lu.assertTrue(C.isSoldier(user.general))
  lu.assertNotNil(C.buildViewAsCard(backup, "ziqiao_test__commander_guanyu"))
  FkTest.runInRoom(function() room():setTag("ziqiao_test_abort_active", false) end)

  FkTest.setNextReplies(backup, { { "mainGeneral" } })
  local second = useAbilityThroughEngine(backup, "ziqiao_test__commander_guanyu")
  lu.assertNotEquals(type(second), "string")
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_guanyu"))
  lu.assertFalse(C.abilityReserved(room(), "ziqiao_test__commander_guanyu"))
end

--- 支付/移将回调期间同一来源被临时占用，重入被拒绝且不误扣武将。
function Testziqiao_commander_retinue:testPaymentCallbackReentryIsBlocked()
  local holder, user, other = room().players[1], room().players[2], room().players[3]
  setHidden(holder, "ziqiao_test__commander_guanyu", "ziqiao_test__shu_1", "shu")
  setHidden(user, "ziqiao_test__shu_2", "ziqiao_test__shu_3", "shu")
  setHidden(other, "ziqiao_test__shu_4", "ziqiao_test__shu_5", "shu")
  settleKingdom(holder, "shu")
  settleKingdom(user, "shu")
  settleKingdom(other, "shu")
  reveal(holder, false)
  revealBoth(user)
  revealBoth(other)
  grantProbe(user, REENTRY_SKILL)
  FkTest.runInRoom(function()
    room():setTag("ziqiao_test_reentry_active", true)
    room():setTag("ziqiao_test_reentry_player", other.id)
    room():setTag("ziqiao_test_reentry_source", "ziqiao_test__commander_guanyu")
  end)

  FkTest.setNextReplies(user, { { "mainGeneral" } })
  local use = useAbilityThroughEngine(user, "ziqiao_test__commander_guanyu")
  lu.assertNotEquals(type(use), "string")
  lu.assertFalse(room():getTag("ziqiao_test_reentry_result"))
  lu.assertEquals(other.general, "ziqiao_test__shu_4")
  lu.assertEquals(other.deputyGeneral, "ziqiao_test__shu_5")
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_test__commander_guanyu"))
  lu.assertFalse(C.abilityReserved(room(), "ziqiao_test__commander_guanyu"))
  FkTest.runInRoom(function() room():setTag("ziqiao_test_reentry_active", false) end)
end

--- 用正式关羽/周仓数据走完整引擎入口用一次【酒】。
function Testziqiao_commander_retinue:testFormalGuanyuZhoucangEndToEnd()
  local holder, target, borrower = room().players[1], room().players[2], room().players[3]
  setHidden(holder, "ziqiao_heg__shu002", "ziqiao_heg__shu001", "shu")
  setHidden(target, "ziqiao_heg__shu007", "ziqiao_heg__shu008", "shu")
  setHidden(borrower, "ziqiao_heg__shu003", "ziqiao_heg__shu004", "shu")
  settleKingdom(holder, "shu")
  settleKingdom(target, "shu")
  settleKingdom(borrower, "shu")
  reveal(holder, false)
  revealBoth(target)
  revealBoth(borrower)

  lu.assertTrue(C.commanders["ziqiao_heg__shu002"].limited)
  gainBlankAt(target, true)
  lu.assertEquals(target.deputyGeneral, "ziqiao_heg__retinue_zhoucang")
  lu.assertTrue(C.limitedRetinueTaken(room(), "ziqiao_heg__retinue_zhoucang"))

  FkTest.setNextReplies(borrower, { { "mainGeneral" } })
  local use = useAbilityThroughEngine(borrower, "ziqiao_heg__shu002")
  lu.assertNotEquals(type(use), "string")
  lu.assertEquals(C.commanders["ziqiao_heg__shu002"].card, "ziqiao__analeptic")
  lu.assertTrue(C.limitedAbilityUsed(room(), "ziqiao_heg__shu002"))
  lu.assertFalse(C.abilityReserved(room(), "ziqiao_heg__shu002"))
  lu.assertTrue(C.isBlankSoldier(borrower.general))
end

--- 普通翼从仍可被多次取得，不受偏将的全场唯一限制影响。
function Testziqiao_commander_retinue:testOrdinaryRetinuesStayUnlimited()
  local holder, first, second = room().players[1], room().players[2], room().players[3]
  setHidden(holder, "ziqiao_test__commander_alpha", "ziqiao_test__shu_1", "shu")
  setHidden(first, "ziqiao_test__shu_2", "ziqiao_test__shu_3", "shu")
  setHidden(second, "ziqiao_test__shu_4", "ziqiao_test__shu_5", "shu")
  settleKingdom(holder, "shu")
  settleKingdom(first, "shu")
  settleKingdom(second, "shu")
  revealBoth(first)
  revealBoth(second)
  setBlankDirect(first, true)
  setBlankDirect(second, true)
  FkTest.setNextReplies(first, { { "ziqiao_test__retinue_alpha" } })
  FkTest.setNextReplies(second, { { "ziqiao_test__retinue_alpha" } })
  reveal(holder, false)

  lu.assertEquals(first.deputyGeneral, "ziqiao_test__retinue_alpha")
  lu.assertEquals(second.deputyGeneral, "ziqiao_test__retinue_alpha")
  lu.assertFalse(C.limitedRetinueTaken(room(), "ziqiao_test__retinue_alpha"))
  lu.assertTrue(table.contains(C.availableRetinues(room(), "shu"), "ziqiao_test__retinue_alpha"))
end

function Testziqiao_commander_retinue:testVisibleFormalMaTengEntryPaysZhenJiAndUsesSlash()
  local user, target = room().players[1], room().players[2]
  setHidden(user, "ziqiao_heg__qun013", "ziqiao_heg__wei007", "qun")
  reveal(user, false)
  reveal(user, true)

  local skill = Fk.skills[C.ABILITY_SKILL]
  lu.assertTrue(skill.visible, "统领共享视为技必须是可见技能入口")
  lu.assertEquals(skill.name, C.ABILITY_SKILL)
  lu.assertEquals(Fk:translate(C.ABILITY_SKILL), "统领")
  lu.assertTrue(Fk:getDescription(C.ABILITY_SKILL):find("移除", 1, true) ~= nil)
  lu.assertEquals(Fk:translate("mainGeneral"), "主将")
  lu.assertEquals(Fk:translate("deputyGeneral"), "副将")
  lu.assertTrue(user:hasSkill(C.ABILITY_SKILL))
  lu.assertTrue(skill:enabledAtPlay(user))
  lu.assertEquals(C.markSources(user), { "ziqiao_heg__qun013" })
  lu.assertEquals(Fk:translate("ziqiao_heg__qun013"), "马腾")
  lu.assertEquals(C.SOURCE_MARK:sub(1, 2), "@[")
  local sourceSpec = Fk.qml_marks["ziqiao_commander_sources"]
  lu.assertNotNil(sourceSpec)
  local beforeHide = C.markSources(user)
  lu.assertEquals(sourceSpec.how_to_show(C.SOURCE_MARK, beforeHide, user), "#hidden")
  lu.assertEquals(C.markSources(user), beforeHide)
  local clientPlayer = ClientInstance:getPlayerById(user.id)
  if clientPlayer then
    ClientInstance:handleSetPlayerMark({ user.id, C.SOURCE_MARK, beforeHide })
    lu.assertEquals(clientPlayer:getMark(C.SOURCE_MARK), beforeHide)
  end

  local source = C.source(room(), "ziqiao_heg__qun013")
  lu.assertEquals(C.costCandidates(user, source), { true })
  -- 提供来源的马腾本人不能作为代价；主将位置必须保持不变。
  lu.assertFalse(C.payCost(user, source, false))
  lu.assertEquals(user.general, "ziqiao_heg__qun013")

  local card
  skill.interaction.data = "ziqiao_heg__qun013"
  FkTest.runInRoom(function() card = skill:viewAs(user, {}) end)
  lu.assertNotNil(card)
  lu.assertEquals(card.trueName, "slash")
  lu.assertEquals(card.skillName, C.ABILITY_SKILL)
  lu.assertEquals(card:getMark(C.CARD_SOURCE_MARK), "ziqiao_heg__qun013")

  local hp = target.hp
  FkTest.setNextReplies(user, { { "ziqiao_heg__retinue_xiliang_jingqi" } })
  FkTest.setNextReplies(target, { "" })
  local accepted
  FkTest.runInRoom(function()
    accepted = skill:beforeUse(user, { from = user, tos = { target }, card = card })
    lu.assertNil(accepted)
    room():useCard { from = user, tos = { target }, card = card }
  end)
  skill.interaction.data = nil
  lu.assertEquals(user.general, "ziqiao_heg__qun013")
  lu.assertTrue(C.isSoldier(user.deputyGeneral))
  lu.assertEquals(user.deputyGeneral, "ziqiao_heg__retinue_xiliang_jingqi")
  lu.assertEquals(target.hp, hp - 1)
end

function Testziqiao_commander_retinue:testClientPlayRequestListsDefaultAndSwitchesSources()
  local firstHolder, secondHolder = room().players[1], room().players[2]
  local user, target = room().players[3], room().players[4]
  setHidden(firstHolder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(secondHolder, "ziqiao_test__commander_delta", nil, "wei")
  setHidden(user, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  reveal(firstHolder, false)
  reveal(secondHolder, false)
  reveal(user, false)
  reveal(user, true)

  local entries = C.availableSourceEntries(user, "play")
  lu.assertEquals(#entries, 2)
  lu.assertEquals(entries[1].key, "ziqiao_test__commander_alpha")
  lu.assertEquals(entries[2].key, "ziqiao_test__commander_delta")
  lu.assertStrContains(entries[1].label, "测试统领")
  lu.assertNotEquals(entries[1].label, entries[1].key)

  -- The client may initially have no interaction data; the first of several
  -- entries must still construct the first source, not nil.
  local skill = Fk.skills[C.ABILITY_SKILL]
  skill.interaction.data = nil
  local defaultCard = skill:viewAs(user, {})
  lu.assertNotNil(defaultCard)
  lu.assertEquals(defaultCard:getMark(C.CARD_SOURCE_MARK), entries[1].key)

  local handler = ReqPlayCard:new(user)
  handler.skill_name = C.ABILITY_SKILL
  handler.original_prompt = "#UseSkill:::" .. C.ABILITY_SKILL
  handler:setup()
  lu.assertEquals(handler:skillButtonValidity(C.ABILITY_SKILL), true)
  lu.assertEquals(skill.interaction.spec.type, "custom")
  lu.assertEquals(skill.interaction.spec.qml.url,
    "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/CommanderSourceButtons.qml")
  lu.assertEquals(#skill.interaction.spec.qml.prop.sources, 2)
  lu.assertEquals(skill.interaction.spec.qml.prop.currentKey, entries[1].key)
  lu.assertEquals(skill.interaction.data, entries[1].key)
  lu.assertEquals(handler:getUsingCard():getMark(C.CARD_SOURCE_MARK), entries[1].key)

  handler:selectTarget(target.id, { selected = true })
  lu.assertEquals(handler.selected_targets, { target.id })
  handler:update("Interaction", "1", "update", entries[2].key)
  lu.assertEquals(skill.interaction.data, entries[2].key)
  lu.assertEquals(handler.selected_targets, {})
  lu.assertEquals(handler:getUsingCard():getMark(C.CARD_SOURCE_MARK), entries[2].key)
  handler:_finish()
end

function Testziqiao_commander_retinue:testClientPlayRequestDisablesOnlyNullificationSource()
  local holder, user = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_test__commander_gamma", nil, "wu")
  setHidden(user, "ziqiao_test__wu_1", "ziqiao_test__wu_2", "wu")
  reveal(holder, false)
  reveal(user, false)
  reveal(user, true)

  lu.assertEquals(#C.availableSourceEntries(user, "play"), 0)
  local handler = ReqPlayCard:new(user)
  handler.skill_name = C.ABILITY_SKILL
  handler:setup()
  lu.assertFalse(handler:skillButtonValidity(C.ABILITY_SKILL))
  handler:_finish()
end

function Testziqiao_commander_retinue:testClientPlayRequestTargetlessLimitedSource()
  local holder, user = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_test__commander_guanyu", nil, "shu")
  setHidden(user, "ziqiao_test__shu_1", "ziqiao_test__shu_2", "shu")
  reveal(holder, false)
  reveal(user, false)
  reveal(user, true)

  local entries = C.availableSourceEntries(user, "play")
  lu.assertEquals(#entries, 1)
  lu.assertEquals(entries[1].key, "ziqiao_test__commander_guanyu")
  lu.assertTrue(entries[1].limited)
  lu.assertStrContains(entries[1].label, "（限一）")

  local handler = ReqPlayCard:new(user)
  handler.skill_name = C.ABILITY_SKILL
  handler:setup()
  lu.assertTrue(handler:skillButtonValidity(C.ABILITY_SKILL))
  lu.assertEquals(handler:getUsingCard().trueName, "analeptic")
  lu.assertTrue(handler:feasible())
  handler:_finish()
end

function Testziqiao_commander_retinue:testResponseNullificationSourceOpensInClientInteraction()
  local holder, user = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_test__commander_gamma", nil, "wu")
  setHidden(user, "ziqiao_test__wu_1", "ziqiao_test__wu_2", "wu")
  reveal(holder, false)
  reveal(user, false)
  reveal(user, true)

  local oldPattern = Fk.currentResponsePattern
  Fk.currentResponsePattern = "nullification"
  local entries = C.availableSourceEntries(user)
  lu.assertEquals(#entries, 1)
  lu.assertEquals(entries[1].key, "ziqiao_test__commander_gamma")
  lu.assertTrue(Fk.skills[C.ABILITY_SKILL]:enabledAtNullification(user))
  lu.assertFalse(Fk.skills[C.ABILITY_SKILL]:enabledAtResponse(user, true))
  Fk.currentResponsePattern = oldPattern
end

function Testziqiao_commander_retinue:testClientSourceEntriesRespectUseTimes()
  local holder, user = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(user, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  reveal(holder, false)
  reveal(user, false)
  reveal(user, true)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 1)

  FkTest.runInRoom(function()
    user.phase = Player.Play
    user:addCardUseHistory("slash", 1)
    user:addCardUseHistory("thunder__slash", 1)
  end)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 0)
end

function Testziqiao_commander_retinue:testClientSourceEntriesRemoveSoldierSource()
  local holder, user = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(user, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  reveal(holder, false)
  reveal(user, false)
  reveal(user, true)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 1)

  setBlankDirect(user, true)
  FkTest.runInRoom(function() C.refreshAvailability(room()) end)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 0)
end

function Testziqiao_commander_retinue:testClientSourceEntriesRequireCostAndFaction()
  local holder, user = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_test__commander_alpha", nil, "wei")
  setHidden(user, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "shu")
  reveal(holder, false)
  reveal(user, false)
  reveal(user, true)
  settleKingdom(holder, "wei")
  settleKingdom(user, "shu")
  FkTest.runInRoom(function() C.refreshAvailability(room()) end)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 0)
end

function Testziqiao_commander_retinue:testAbilityLabelsUseCardNames()
  lu.assertEquals(C.abilityLabel("ziqiao_heg__wei004"), "张辽·杀")
  lu.assertEquals(C.abilityLabel("ziqiao_heg__shu005"), "赵云·无懈可击")
  lu.assertEquals(C.abilityLabel("ziqiao_heg__shu002"), "关羽·酒（限一）")
end

function Testziqiao_commander_retinue:testClientSourceEntriesDoNotRequireTargetsBeforeActivation()
  local user = room().players[1]
  setHidden(user, "ziqiao_test__commander_alpha", "ziqiao_test__wei_1", "wei")
  reveal(user, false)
  reveal(user, true)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 1)

  -- Target availability is checked after entering the use-card interface.
  FkTest.runInRoom(function()
    for i = 2, #room().players do room().players[i].dead = true end
  end)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 1)
end

function Testziqiao_commander_retinue:testTargetProhibitionDoesNotDisableCommanderEntry()
  local user = room().players[1]
  setHidden(user, "ziqiao_test__commander_alpha", "ziqiao_test__wei_1", "wei")
  reveal(user, false)
  reveal(user, true)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 1)

  local name = "#ziqiao_test_prohibit_all_targets"
  if Fk.skills[name] == nil then
    local skeleton = fk.CreateSkill { name = name }
    skeleton:addEffect("prohibit", {
      is_prohibited = function() return true end,
    })
    Fk:addSkill(skeleton:createSkill())
  end
  FkTest.runInRoom(function() room():addSkill(Fk.skills[name]) end)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 1)
  local handler = ReqPlayCard:new(user)
  handler.skill_name = C.ABILITY_SKILL
  handler:setup()
  lu.assertTrue(handler:skillButtonValidity(C.ABILITY_SKILL))
  lu.assertFalse(handler:targetValidity(room().players[2].id))
  lu.assertFalse(handler:feasible())
  handler:_finish()

end

function Testziqiao_commander_retinue:testAbilityLimitIsIndependentFromRetinueLimit()
  local limitedOnly = C.commanders["ziqiao_test__commander_limited_only"]
  local unlimited = C.commanders["ziqiao_test__commander_unlimited_with_limited_retinue"]
  lu.assertTrue(limitedOnly.limited)
  lu.assertFalse(unlimited.limited)
  lu.assertStrContains(C.abilityLabel("ziqiao_test__commander_limited_only"), "（限一）")
  lu.assertNotStrContains(C.abilityLabel("ziqiao_test__commander_unlimited_with_limited_retinue"), "（限一）")
end

function Testziqiao_commander_retinue:testFormalZhaoYunPlayPhaseIsDisabled()
  local holder, user = room().players[1], room().players[2]
  setHidden(holder, "ziqiao_heg__shu005", nil, "shu")
  setHidden(user, "ziqiao_test__shu_1", "ziqiao_test__shu_2", "shu")
  reveal(holder, false)
  reveal(user, false)
  reveal(user, true)
  settleKingdom(holder, "shu")
  settleKingdom(user, "shu")
  FkTest.runInRoom(function() C.refreshAvailability(room()) end)

  lu.assertEquals(#C.availableSourceEntries(user, "play"), 0)
  local handler = ReqPlayCard:new(user)
  handler.skill_name = C.ABILITY_SKILL
  handler:setup()
  lu.assertFalse(handler:skillButtonValidity(C.ABILITY_SKILL))
  handler:_finish()
end

function Testziqiao_commander_retinue:testDistanceDoesNotDisableCommanderEntry()
  local user = room().players[1]
  setHidden(user, "ziqiao_test__commander_alpha", "ziqiao_test__wei_1", "wei")
  reveal(user, false)
  reveal(user, true)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 1)

  local name = "#ziqiao_test_far_distance"
  if Fk.skills[name] == nil then
    local skeleton = fk.CreateSkill { name = name }
    skeleton:addEffect("distance", {
      fixed_func = function() return 99 end,
    })
    Fk:addSkill(skeleton:createSkill())
  end
  FkTest.runInRoom(function() room():addSkill(Fk.skills[name]) end)
  lu.assertEquals(#C.availableSourceEntries(user, "play"), 1)
  local handler = ReqPlayCard:new(user)
  handler.skill_name = C.ABILITY_SKILL
  handler:setup()
  lu.assertTrue(handler:skillButtonValidity(C.ABILITY_SKILL))
  lu.assertFalse(handler:targetValidity(room().players[2].id))
  lu.assertFalse(handler:feasible())
  handler:_finish()

end

function Testziqiao_commander_retinue:testFormalSourceDescriptionNamesCardAndRetinue()
  local user = room().players[1]
  setHidden(user, "ziqiao_heg__shu005", "ziqiao_heg__shu001", "shu")
  reveal(user, false)
  local description = Fk:getDescription(C.ABILITY_SKILL, nil, user)
  lu.assertTrue(description:find("若你没有士兵，你可以移除一张不为赵云的武将牌，视为使用【无懈可击】。", 1, true) ~= nil)
  lu.assertTrue(description:find("「白马义从」", 1, true) ~= nil)
  lu.assertFalse(description:find("其标注的牌", 1, true) ~= nil)
  -- 头像详情经 skill_source_labels 包裹〔统领〕标签；规则/UI 原始描述不带标签。
  local original = C.description(user, "ziqiao_heg__shu005")
  lu.assertEquals(description, "<b>〔统领〕</b> " .. original)
  local skill = Fk.skills[C.ABILITY_SKILL]
  local previous = skill.interaction.data
  skill.interaction.data = "ziqiao_heg__shu005"
  local prompt = skill:prompt(user)
  skill.interaction.data = previous
  lu.assertEquals(prompt, "移除一张不为赵云的武将牌，视为使用【无懈可击】。")
  lu.assertTrue(prompt:find("视为使用【无懈可击】", 1, true) ~= nil)
  lu.assertFalse(prompt:find("白马义从", 1, true) ~= nil)
  lu.assertFalse(prompt:find("翼从", 1, true) ~= nil)
end

function Testziqiao_commander_retinue:testMultipleDescriptionsRemainSourceSpecific()
  local user = room().players[1]
  setHidden(user, "ziqiao_heg__shu005", "ziqiao_heg__shu003", "shu")
  reveal(user, false)
  reveal(user, true)
  local zhao = C.description(user, "ziqiao_heg__shu005")
  lu.assertTrue(zhao:find("不为赵云", 1, true) ~= nil)
  lu.assertFalse(zhao:find("视为使用【酒】", 1, true) ~= nil)
  local all = C.description(user)
  lu.assertTrue(all:find(zhao, 1, true) ~= nil)
end

function Testziqiao_commander_retinue:testRealClientPlayerWithoutServerRoomCanUseCommanderSlash()
  local current = room()
  local user = current.players[1]
  setHidden(user, "ziqiao_heg__shu006", "ziqiao_heg__shu007", "shu")
  reveal(user, false)
  reveal(user, true)
  user.phase = Player.Play
  local ClientPlayer = require "ltk.client.clientplayer"
  local clients = {}
  for _, original in ipairs(current.players) do
    local copy = ClientPlayer:new(original._splayer)
    for key, value in pairs(original) do
      if key ~= "room" and key ~= "class" and key ~= "serverplayer" then copy[key] = value end
    end
    table.insert(clients, copy)
  end
  for index, player in ipairs(clients) do player.next = clients[index % #clients + 1] end
  local clientRoom = setmetatable({ players = clients, alive_players = clients, current = clients[1] }, { __index = current })
  local originalRoom = Fk.currentRoom
  Fk.currentRoom = function() return clientRoom end
  local ok, err = pcall(function()
    local me = clients[1]
    lu.assertNil(me.room)
    lu.assertEquals(me.class.name, "ClientPlayer")
    lu.assertTrue(me:canUseTo(Fk:cloneCard("ziqiao__slash"), clients[2]))
    lu.assertTrue(Fk.skills[C.ABILITY_SKILL]:enabledAtPlay(me))
    local entries = C.availableSourceEntries(me, "play")
    lu.assertEquals(entries[1].key, "ziqiao_heg__shu006")
  end)
  Fk.currentRoom = originalRoom
  if not ok then error(err) end
end

function Testziqiao_commander_retinue:testSimaShiSourceCreatesHeartAdaptationCard()
  local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
  local card = C.viewAsCardForClient(room().players[1], "ziqiao_heg__jin002")
  lu.assertEquals(card.name, "ziqiao__unexpectation")
  lu.assertEquals(card.suit, Card.Heart)
  lu.assertTrue(Adaptation.isAdaptationCard(card))
  local entries = Adaptation.getEntries(card)
  lu.assertEquals(#entries, 1)
  lu.assertEquals(entries[1].condition, "zhuzhan")
  lu.assertEquals(entries[1].effect, "add_target")
  lu.assertEquals(C.abilityLabel("ziqiao_heg__jin002"), "司马师·♥出其不意〈助战→目标+1〉")
  local prompt = C.describeSource("ziqiao_heg__jin002", {}, true, nil, true)
  lu.assertTrue(prompt:find("♥出其不意〈助战→目标+1〉", 1, true) ~= nil)
  lu.assertFalse(Adaptation.isAdaptationCard(Fk:cloneCard("ziqiao__unexpectation")))
end

function Testziqiao_commander_retinue:testZhuRongCommanderSlashIgnoresDistanceOnly()
  local current = room()
  local user, target = current.players[1], current.players[2]
  setHidden(user, "ziqiao_heg__shu015", "ziqiao_heg__shu001", "shu")
  reveal(user, false)
  reveal(user, true)
  user.phase = Player.Play
  local name = "#ziqiao_test_zhurong_far_distance"
  if Fk.skills[name] == nil then
    local skeleton = fk.CreateSkill { name = name }
    skeleton:addEffect("distance", { fixed_func = function() return 99 end })
    Fk:addSkill(skeleton:createSkill())
  end
  FkTest.runInRoom(function() current:addSkill(Fk.skills[name]) end)
  local special = C.viewAsCardForClient(user, "ziqiao_heg__shu015")
  lu.assertTrue(user:canUseTo(special, target))
  lu.assertFalse(not not user:canUseTo(Fk:cloneCard("ziqiao__slash"), target))
  lu.assertFalse(not not user:canUseTo(C.viewAsCardForClient(user, "ziqiao_heg__shu006"), target))
  local handler = ReqPlayCard:new(user)
  handler.skill_name = C.ABILITY_SKILL
  handler:setup()
  lu.assertTrue(handler:targetValidity(target.id))
  handler:_finish()
end

function Testziqiao_commander_retinue:testCommanderCannotSpendZhangFeiOnExtraSlash()
  local user, target = room().players[1], room().players[2]
  local source, zhangfei = "ziqiao_heg__shu006", "ziqiao_heg__shu003"
  setHidden(user, source, zhangfei, "shu")
  settleKingdom(user, "shu")
  revealBoth(user)
  setCurrent(user)
  user.phase = Player.Play
  FkTest.runInRoom(function() user:addCardUseHistory("slash", 1) end)
  lu.assertTrue(user:canUseTo(C.viewAsCardForClient(user, source), target))

  local client = __dofile("../../../tests/support/client_room.lua")
  client.run(room(), function(_, current)
    local me = current:getPlayerById(user.id)
    local board = Fk:getBoardGame(room():getSettings("gameMode"))
    local instance = board.client_klass:new(ClientInstance.client)
    local handler = instance.request_handlers.PlayCard:new(me)
    handler.skill_name = C.ABILITY_SKILL
    handler:setup()
    lu.assertFalse(handler:targetValidity(target.id))
    handler.selected_targets = { target.id }
    lu.assertFalse(handler:feasible())
    handler:_finish()
  end)

  local hp = target.hp
  lu.assertEquals(useAbilityThroughEngine(user, source, { target }), C.ABILITY_SKILL)
  lu.assertEquals(user.deputyGeneral, zhangfei)
  lu.assertEquals(user:usedCardTimes("slash", Player.HistoryPhase), 1)
  lu.assertEquals(target.hp, hp)
end

function Testziqiao_commander_retinue:testCommanderKeepsCostThatDoesNotSupplyDistance()
  local user, holder, target = table.unpack(room().players, 1, 3)
  local source, machao, deputy = "ziqiao_heg__qun002", "ziqiao_heg__shu006", "ziqiao_test__shu_2"
  setHidden(holder, source, nil, "shu")
  setHidden(user, machao, deputy, "shu")
  settleKingdom(holder, "shu")
  settleKingdom(user, "shu")
  reveal(holder, false)
  revealBoth(user)
  setCurrent(user)
  user.phase = Player.Play
  lu.assertEquals(user:getAttackRange(), 1)
  lu.assertEquals(user:distanceTo(target), 1)
  local hp = target.hp

  lu.assertEquals(useAbilityThroughEngine(user, source), C.ABILITY_SKILL)
  lu.assertEquals(user.deputyGeneral, deputy)
  lu.assertNil(useAbilityThroughEngine(user, source, { target }))
  lu.assertEquals(user.general, machao)
  lu.assertTrue(C.isSoldier(user.deputyGeneral))
  lu.assertEquals(target.hp, hp - 1)
end

return { name = "ziqiao_commander_retinue" }
