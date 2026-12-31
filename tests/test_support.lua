-- Default national-war suite for the reusable skill fixtures in
-- tests/support/skill_test.lua.
local support = __dofile("../../../tests/support/hegemony.lua")
local skill = __dofile("../../../tests/support/skill_test.lua")

Testziqiao_test_support = {}

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

Testziqiao_test_support.setup = function()
  support.initZiqiaoRoom()
end
Testziqiao_test_support.tearDown = support.clearRoom

function Testziqiao_test_support:testInstallDualGeneralsSetsMarksAndHp()
  local room = FkTest.room
  inRoom(function()
    local p = room.players[1]
    skill.installDualGenerals(room, p, {
      main = "ziqiao_test__wei_1",
      deputy = "ziqiao_test__wei_2",
      kingdom = "wei",
    })
    lu.assertEquals(p.general, "ziqiao_test__wei_1")
    lu.assertEquals(p.deputyGeneral, "ziqiao_test__wei_2")
    lu.assertEquals(p.kingdom, "wei")
    lu.assertEquals(p:getMark("__heg_general"), "ziqiao_test__wei_1")
    lu.assertEquals(p:getMark("__heg_deputy"), "ziqiao_test__wei_2")
    lu.assertEquals(p:getMark("__heg_kingdom"), "wei")
    lu.assertEquals(p:getMark("__heg_init_kingdom"), "wei")
    lu.assertEquals(p:getMark("__heg_wild"), 0)
    lu.assertEquals(p.maxHp, 4)
    lu.assertEquals(p.hp, p.maxHp)
  end)
end

function Testziqiao_test_support:testInstallDualGeneralsClearsOldSkillSources()
  local room = FkTest.room
  inRoom(function()
    local p = room.players[1]
    skill.installDualGenerals(room, p, {
      main = "ziqiao_heg__han004",
      deputy = "ziqiao_test__han_2",
      kingdom = "han",
    })
    local oldSkills = Fk.generals["ziqiao_heg__han004"]:getSkillNameList(true)
    local installed = false
    for _, name in ipairs(oldSkills) do
      if p:hasSkill(name) then installed = true end
    end
    lu.assertTrue(installed, "fixture did not install the old main general's skills")

    skill.installDualGenerals(room, p, {
      main = "ziqiao_test__han_1",
      deputy = "ziqiao_test__han_2",
      kingdom = "han",
    })
    for _, name in ipairs(oldSkills) do
      lu.assertFalse(p:hasSkill(name), "old skill source survived: " .. name)
    end
  end)
end

function Testziqiao_test_support:testInstallBlankGeneralsClearsHiddenGeneralSource()
  local room = FkTest.room
  inRoom(function()
    local p = room.players[1]
    skill.installDualGenerals(room, p, {
      main = "ziqiao_heg__han001",
      deputy = "ziqiao_test__han_2",
      kingdom = "han",
    })
    -- Real engine hide path: keep the old main general as the hidden source,
    -- turn the visible general into anjiang, and leave the fake skill plus the
    -- wild marker that the original fixture bug failed to clear.
    p:hideGeneral(false)
    p:prelightSkill(Fk.skills["ziqiao__skill_han001_1"], true)
    room:setPlayerMark(p, "__heg_wild", 1)

    lu.assertEquals(p.general, "anjiang")
    lu.assertEquals(p:getMark("__heg_general"), "ziqiao_heg__han001")
    lu.assertEquals(p:getMark("__heg_wild"), 1)
    lu.assertTrue(p:isFakeSkill("ziqiao__skill_han001_1"),
      "hidden general left no fake skill source to clean")

    skill.installBlankGenerals(room, "han")

    lu.assertEquals(p.general, "ziqiao_test__han_1")
    lu.assertEquals(p.deputyGeneral, "ziqiao_test__han_2")
    lu.assertFalse(p:isFakeSkill("ziqiao__skill_han001_1"))
    lu.assertFalse(p:hasSkill("ziqiao__skill_han001_1"))
    lu.assertEquals(p:getMark("__heg_general"), "ziqiao_test__han_1")
    lu.assertEquals(p:getMark("__heg_wild"), 0)
    lu.assertEquals(p.maxHp, 4)
    lu.assertEquals(p.hp, 4)
  end)
end

function Testziqiao_test_support:testInstallDualGeneralsRequiresRoomContext()
  local room = FkTest.room
  local ok, err = pcall(function()
    skill.installDualGenerals(room, room.players[1], {
      main = "ziqiao_test__han_1",
      deputy = "ziqiao_test__han_2",
      kingdom = "han",
    })
  end)
  lu.assertFalse(ok)
  lu.assertStrContains(tostring(err), "FkTest.runInRoom")
end

function Testziqiao_test_support:testWithSkillRequestsDelegatesAndRestores()
  local room = FkTest.room
  local p = room.players[1]
  local originalChoice, originalDiscard = room.askToChoice, room.askToDiscard
  local delegated = {}
  room.askToChoice = function(self, player, params)
    delegated[#delegated + 1] = params.skill_name
    return "delegated:" .. tostring(params.skill_name)
  end
  local stub = room.askToChoice

  local ok, err = pcall(function()
    skill.withSkillRequests(room, "target_skill", {
      askToChoice = function(self, player, params)
        return "override:" .. params.skill_name
      end,
      askToDiscard = function(self, player, params)
        error("handler failure", 0)
      end,
    }, function()
      lu.assertEquals(room:askToChoice(p, { skill_name = "target_skill" }), "override:target_skill")
      lu.assertEquals(room:askToChoice(p, { skill_name = "AskForKingdom" }), "delegated:AskForKingdom")
      lu.assertEquals(#delegated, 1)
      room:askToDiscard(p, { skill_name = "target_skill" })
    end)
  end)

  local restoredChoice = room.askToChoice
  room.askToChoice = originalChoice
  lu.assertFalse(ok)
  lu.assertStrContains(tostring(err), "handler failure")
  lu.assertIs(restoredChoice, stub)
  lu.assertIs(room.askToDiscard, originalDiscard)
end

function Testziqiao_test_support:testWithSkillRequestsRestoresWhenBodyFails()
  local room = FkTest.room
  local originalChoice, originalDiscard = room.askToChoice, room.askToDiscard
  local ok, err = pcall(function()
    skill.withSkillRequests(room, "target_skill", {
      askToChoice = function() return nil end,
      askToDiscard = function() return nil end,
    }, function()
      error("body failure", 0)
    end)
  end)
  lu.assertFalse(ok)
  lu.assertStrContains(tostring(err), "body failure")
  lu.assertIs(room.askToChoice, originalChoice)
  lu.assertIs(room.askToDiscard, originalDiscard)
end

Testziqiao_blank_opening = { tearDown = support.clearRoom }

function Testziqiao_blank_opening:testFixedPairsKeepRealOpeningState()
  local selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
  local originalAsk = selection.ask
  local kingdoms = { "han", "han", "wei", "wei", "shu", "shu", "wu", "wu" }
  local room = support.initBlankZiqiaoRoom(kingdoms)

  lu.assertIs(selection.ask, originalAsk)
  lu.assertFalse(selection.freeAssign(room))
  lu.assertTrue(room:getBanner("ziqiao_selection_finished"))
  for seat, player in ipairs(room.players) do
    local kingdom = kingdoms[seat]
    local name = "ziqiao_test__" .. kingdom
    lu.assertEquals({ player.general, player.deputyGeneral, player.kingdom }, { name .. "_1", name .. "_2", kingdom })
    lu.assertEquals({ player:getMark("__heg_general"), player:getMark("__heg_deputy") },
      { player.general, player.deputyGeneral })
    lu.assertEquals({ player:getMark("__heg_kingdom"), player:getMark("__heg_init_kingdom") }, { kingdom, kingdom })
    lu.assertEquals({ player.hp, player.maxHp, #player:getCardIds("h") }, { 4, 4, 4 })
  end
end

return { name = "ziqiao_test_support" }, { name = "ziqiao_blank_opening" }
