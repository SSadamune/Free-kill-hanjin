-- SHU012 姜维：挑衅、天覆、承志真实主流程验收。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local Client = require "ltk.client.client"
local H = require "packages.hegemony.util"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"

local JIANGWEI = "ziqiao_heg__shu012"
local TIAOXIN = "ziqiao__skill_shu012_1"
local TIANFU = "ziqiao__skill_shu012_2"
local TIANFU_RULE = "ziqiao__skill_shu012_2_rule"
local CHENGZHI = "ziqiao__skill_shu012_3"
local GUANXING = "ziqiao__skill_shu004_1"
local DERIVED = GUANXING .. "_chengzhi"
local ZHUGELIANG = "ziqiao_heg__shu004"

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

Testziqiao_shu012_jiangwei = {
  setup = function()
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
        "shu", "shu", "shu", "shu", "qun", "qun", "qun", "qun",
      })
      skill_test.installDualGenerals(room, room.players[1], {
        main = JIANGWEI, deputy = "ziqiao_test__shu_2", kingdom = "shu",
      })
      room.players[1]:revealGeneral(false)
      room.current = room.players[1]
    end)
  end,
  tearDown = function()
    Fk.currentResponsePattern = nil
    support.clearRoom()
  end,
}

function Testziqiao_shu012_jiangwei:testFormalRegistration()
  local general = assert(Fk.generals[JIANGWEI])
  lu.assertEquals(general.trueName, "姜维")
  lu.assertEquals(general.maxHp, 4)
  lu.assertEquals(general.kingdom, "shu")
  lu.assertTrue(general:isCompanionWith(Fk.generals["ziqiao_heg__shu004"]))
  for _, name in ipairs({ TIAOXIN, TIANFU, CHENGZHI }) do
    lu.assertTrue(table.contains(general:getSkillNameList(), name))
  end
  lu.assertEquals(Exchange.actualGeneral(p(1), false), JIANGWEI)
end

function Testziqiao_shu012_jiangwei:testTianfuRuleReadsActualFormation()
  local first, second, outsider = p(1), p(2), p(5)
  inRoom(function()
    lu.assertTrue(FkTest.room:hasSkill(TIANFU_RULE), "天覆规则应由主将技能自动接入")
    FkTest.room:addSkill(Fk.skills[TIANFU_RULE])
    lu.assertTrue(H.inFormationRelation(first, first), "夹具应形成真实队列")
    local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local function tianfuStatus()
      return table.find(Status.forPlayer(outsider), function(entry) return entry.id == "ziqiao_tianfu_status" end)
    end
    -- 基线必须来自非队列者回合，不能从已生效值再镜像加2。
    FkTest.room.current = outsider
    local base = second:getAttackRange()
    lu.assertNil(tianfuStatus())
    FkTest.room.current = second
    lu.assertEquals(second:getAttackRange(), base + 2, "队列者回合全场攻击范围+2")
    lu.assertEquals(tianfuStatus().value, "")
    lu.assertEquals(tianfuStatus().description, "此队列中的角色的回合内，所有角色的攻击范围+2。")
  end)
end

function Testziqiao_shu012_jiangwei:testChengzhiMainSourceBaseline()
  local player = p(1)
  inRoom(function()
    FkTest.room:changeHero(player, "ziqiao_heg__shu004", false, false, false, false, false)
    FkTest.room:setPlayerMark(player, "__heg_general", "ziqiao_heg__shu004")
    lu.assertTrue(Fk.generals["ziqiao_heg__shu004"]:getSkillNameList()[1] == "ziqiao__skill_shu004_1")
    lu.assertTrue(table.contains(Fk.generals["ziqiao_heg__shu004"]:getSkillNameList(),
      "ziqiao__skill_shu004_1"))
  end)
end

function Testziqiao_shu012_jiangwei:testTiaoxinRealSlashOnJiangwei()
  local room, player, target = FkTest.room, p(1), p(2)
  local slash = give(target, "ziqiao__slash", Card.Spade, 2)
  inRoom(function()
    room.current = player
    player.phase = Player.Play
  end)
  -- 走真实 C.askToUseCard / Room:askToUseCard 请求；只提供目标的
  -- AskForUseCard 回复，不替换请求方法。
  FkTest.setNextReplies(target, { { card = slash, targets = { player.id } } })
  inRoom(function()
    Fk.skills[TIAOXIN]:onUse(room, { from = player, tos = { target } })
  end)
  lu.assertEquals(player.hp, player.maxHp - 1, "目标实际对姜维使用杀并造成伤害")
  lu.assertTrue(table.contains(target:getCardIds("he"), slash) == false)
end

local function checkTiaoxinDiscardVisibility(respondWithSlash)
  local room, player, target = FkTest.room, p(1), p(2)
  local hidden = give(target, "ziqiao__jink", Card.Heart, 3)
  local weapon = give(target, "ziqiao__qinggang_sword", Card.Spade, 6)
  inRoom(function()
    room.current = player
    player.phase = Player.Play
    room:moveCardIntoEquip(target, weapon, TIAOXIN, true, target)
  end)
  if respondWithSlash then
    local slash = give(target, "ziqiao__slash", Card.Spade, 2)
    local dodge = give(player, "ziqiao__jink", Card.Heart, 2)
    FkTest.setNextReplies(target, { { card = slash, targets = { player.id } } })
    FkTest.setNextReplies(player, { { card = dodge }, hidden })
  else
    FkTest.setNextReplies(target, { "" })
    FkTest.setNextReplies(player, { hidden })
  end
  local uiData
  skill_test.withSkillRequests(room, TIAOXIN, {
    askToChooseCard = function(self, chooser, params, original)
      client_room.run(room, function(clients, clientRoom)
        local oldSelf = Self
        Self = clientRoom:getPlayerById(chooser.id)
        local ok, err = pcall(Client.askForCardChosen, {
          notifyUI = function(_, command, data)
            if command == "AskForCardChosen" then uiData = data end
          end,
        }, { clientRoom:getPlayerById(params.target.id), params.flag, params.prompt })
        Self = oldSelf
        if not ok then error(err, 0) end
      end)
      return original(self, chooser, params)
    end,
  }, function()
    inRoom(function()
      Fk.skills[TIAOXIN]:onUse(room, { from = player, tos = { target } })
    end)
  end)
  lu.assertNotNil(uiData)
  lu.assertFalse(uiData.visible_data[tostring(hidden)])
  lu.assertNotEquals(uiData.visible_data[tostring(weapon)], false)
  lu.assertTrue(table.find(uiData.card_data, function(group)
    return group[1] == "$Equip" and table.contains(group[2], weapon)
  end) ~= nil)
  lu.assertEquals(room:getCardArea(hidden), Card.DiscardPile)
end

function Testziqiao_shu012_jiangwei:testTiaoxinCancelDiscardsWithoutShowingHand()
  checkTiaoxinDiscardVisibility(false)
end

function Testziqiao_shu012_jiangwei:testTiaoxinDodgedSlashDiscardsWithoutShowingHand()
  checkTiaoxinDiscardVisibility(true)
end

function Testziqiao_shu012_jiangwei:testChengzhiReallyAddsTwoGuanxingCards()
  local room,player=FkTest.room,p(2)
  lu.assertTrue(table.contains(Fk.generals[JIANGWEI]:getSkillNameList(), CHENGZHI),
    "姜维印刷技能应含承志")
  inRoom(function()
    -- 先副将姜维、后实际换主将为诸葛亮，复现承志先授予观星再切换印刷来源。
    skill_test.installDualGenerals(room,player,{
      main="ziqiao_test__shu_1",deputy=JIANGWEI,kingdom="shu",
    })
    room:changeHero(player, "ziqiao_heg__shu004", false, false, false, false, false)
    room:setPlayerMark(player, "__heg_general", "ziqiao_heg__shu004")
    player.maxHp = player:getGeneralMaxHp()
    player:revealGeneral(false)
    room.current=player
    player.phase=Player.Start
    lu.assertEquals(player.deputyGeneral,JIANGWEI)
    lu.assertTrue(player:hasSkill(CHENGZHI, true, true), "承志应随副将安装")
    lu.assertTrue(player:hasSkill("ziqiao__skill_shu004_1"), "换主将后应恢复印刷观星")
    lu.assertEquals(player:getMark("ziqiao__skill_shu012_3-guanxing-bonus"), GUANXING)
    client_room.run(room, function(_, clientRoom)
      local client = clientRoom:getPlayerById(player.id)
      lu.assertStrContains(Fk:getDescription(GUANXING, "zh_CN", client), "卜算7（角色数小于4时改为卜算5）")
    end)
  end)
  local seen
  skill_test.withSkillRequests(room,"ziqiao__skill_shu004_1",{
    askToSkillInvoke=function() return true end,
    askToGuanxing=function(self,who,params)
      seen=#params.cards
      return {top=params.cards,bottom={}}
    end,
  },function()
    inRoom(function() room.logic:trigger(fk.EventPhaseStart,player,PhaseData:new{who=player,phase=Player.Start}) end)
  end)
  lu.assertEquals(seen,7)
  inRoom(function()
    room:handleAddLoseSkills(player,"-"..CHENGZHI,nil,false,true)
    lu.assertEquals(player:getMark("ziqiao__skill_shu012_3-guanxing-bonus"),0)
    lu.assertTrue(player:hasSkill("ziqiao__skill_shu004_1"),"失承志不应失主将观星")
  end)
end

local function prepareGuanxing(mainShown, deputyShown)
  local room, player = FkTest.room, p(2)
  inRoom(function()
    skill_test.installDualGenerals(room, player, { main = ZHUGELIANG, deputy = JIANGWEI, kingdom = "shu" })
    if not mainShown then player:hideGeneral(false) end
    if not deputyShown then player:hideGeneral(true) end
    room.current = player
    player.phase = Player.Start
  end)
  return room, player
end

local function guanxingPhase(room, player, replies, phase, allBottom)
  FkTest.setNextReplies(player, replies)
  local calls = {}
  skill_test.withSkillRequests(room, GUANXING, {
    askToGuanxing = function(_, who, params)
      table.insert(calls, { who.general, who.deputyGeneral, #params.cards })
      if allBottom then return { top = {}, bottom = params.cards } end
      return { top = params.cards, bottom = {} }
    end,
  }, function()
    inRoom(function()
      player.phase = phase
      room.logic:trigger(fk.EventPhaseStart, player, PhaseData:new { who = player, phase = phase })
    end)
  end)
  return calls
end

function Testziqiao_shu012_jiangwei:testGuanxingLosesBonusButKeepsScryAfterLosingChengzhi()
  local room, player = prepareGuanxing(true, true)
  lu.assertEquals(guanxingPhase(room, player, { "1" }, Player.Start, true),
    { { ZHUGELIANG, JIANGWEI, 7 } })
  inRoom(function()
    room:handleAddLoseSkills(player, "-" .. CHENGZHI, nil, false, true)
  end)
  lu.assertEquals(player:getMark("ziqiao__skill_shu012_3-guanxing-bonus"), 0)
  lu.assertEquals(guanxingPhase(room, player, {}, Player.Finish),
    { { ZHUGELIANG, JIANGWEI, 5 } })
end

function Testziqiao_shu012_jiangwei:testGuanxingGainsBonusWhenJiangweiRevealsBeforeFinish()
  local room, player = prepareGuanxing(true, false)
  lu.assertEquals(guanxingPhase(room, player, { "1" }, Player.Start, true),
    { { ZHUGELIANG, "anjiang", 5 } })
  inRoom(function() player:revealGeneral(true) end)
  lu.assertEquals(guanxingPhase(room, player, {}, Player.Finish),
    { { ZHUGELIANG, JIANGWEI, 7 } })
end

local function captureOrder(room, player, ...)
  local orders = {}
  local getResult = Request.getResult
  function Request:getResult(who)
    local request = self.data[who.id]
    if self.command == "AskForChoices" and request[6] == "#choose-trigger" then
      table.insert(orders, {
        choices = request[1],
        hidden = self.focus_text == "" and rawequal(self.focus_players, room.alive_players),
      })
    end
    return getResult(self, who)
  end
  local ok, calls = pcall(guanxingPhase, room, player, ...)
  Request.getResult = getResult
  if not ok then error(calls, 0) end
  return calls, orders
end

function Testziqiao_shu012_jiangwei:testOnlyJiangweiRevealedUsesHisOwnGuanxing()
  local room, player = prepareGuanxing(false, true)
  lu.assertEquals(Exchange.skillOwner(player, DERIVED), JIANGWEI)
  lu.assertEquals(Fk:getDescription(DERIVED, "zh_CN", player), Fk:getDescription(GUANXING, "zh_CN"))
  lu.assertEquals(guanxingPhase(room, player, { "1" }, Player.Start), { { "anjiang", JIANGWEI, 5 } })
end

local function checkDoubleHidden(first, expected, nextReply)
  local room, player = prepareGuanxing(false, false)
  local mainSkill, deputySkill = Fk.skills[GUANXING], Fk.skills[DERIVED]
  lu.assertTrue(player:isFakeSkill(mainSkill))
  lu.assertTrue(player:isFakeSkill(deputySkill))
  inRoom(function()
    room:handlePrelight(player.id, { "", "", GUANXING, "true" })
    lu.assertTrue(table.contains(player.prelighted_skills, mainSkill))
    lu.assertFalse(table.contains(player.prelighted_skills, deputySkill))
    room:handlePrelight(player.id, { "", "", DERIVED, "true" })
    room:handlePrelight(player.id, { "", "", GUANXING, "false" })
    lu.assertTrue(table.contains(player.prelighted_skills, deputySkill))
    lu.assertFalse(table.contains(player.prelighted_skills, mainSkill))
    room:handlePrelight(player.id, { "", "", GUANXING, "true" })
  end)
  local function option(skill, general)
    return "#ziqiao_trigger_card:::" .. skill.name .. ":" .. general
  end
  local main, deputy = option(mainSkill, ZHUGELIANG), option(deputySkill, JIANGWEI)
  local options = { main = main, deputy = deputy, cancel = "Cancel", invalid = "ziqiao_invalid_option" }
  local calls, orders = captureOrder(room, player, { { options[first] }, nextReply }, Player.Start, true)
  lu.assertEquals(calls, expected)
  lu.assertEquals(orders, { { choices = { main, deputy, "Cancel" }, hidden = true } })
  return room, player
end

function Testziqiao_shu012_jiangwei:testDoubleHiddenDeputyThenMainCanResolveTwice()
  local room, player = checkDoubleHidden("deputy", { { "anjiang", JIANGWEI, 5 }, { ZHUGELIANG, JIANGWEI, 7 } }, "1")
  lu.assertEquals(guanxingPhase(room, player, {}, Player.Finish),
    { { ZHUGELIANG, JIANGWEI, 5 }, { ZHUGELIANG, JIANGWEI, 7 } })
end

function Testziqiao_shu012_jiangwei:testDoubleHiddenMainFirstSuppressesDeputy()
  local _, player = checkDoubleHidden("main", { { ZHUGELIANG, "anjiang", 5 } })
  lu.assertFalse(player:isFakeSkill(DERIVED))
end

function Testziqiao_shu012_jiangwei:testDoubleHiddenCanCancelBothSources()
  local _, player = checkDoubleHidden("cancel", {})
  lu.assertEquals(player.general, "anjiang")
  lu.assertEquals(player.deputyGeneral, "anjiang")
end

function Testziqiao_shu012_jiangwei:testDoubleHiddenRejectsUnknownChoice()
  checkDoubleHidden("invalid", {})
end

function Testziqiao_shu012_jiangwei:testOpeningSkillPreparationRegistersBothButtons()
  local room, player = prepareGuanxing(false, false)
  inRoom(function()
    player:loseFakeSkill(DERIVED)
    room.logic:trigger(fk.GamePrepared)
    lu.assertTrue(player:isFakeSkill(DERIVED))
    lu.assertTrue(player:isFakeSkill(GUANXING))
  end)
end

function Testziqiao_shu012_jiangwei:testTriggerOrderLabelsDirectRoleSource()
  local room, player = FkTest.room, p(2)
  local roleSkill = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills").instanceName(GUANXING)
  inRoom(function()
    skill_test.installDualGenerals(room, player, {
      main = ZHUGELIANG, deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    room:handleAddLoseSkills(player, roleSkill, nil, false, true)
    room.current = player
  end)
  local card = "#ziqiao_trigger_card:::" .. GUANXING .. ":" .. ZHUGELIANG
  local role = "#ziqiao_trigger_player:::" .. roleSkill .. ":" .. player.seat
  local calls, orders = captureOrder(room, player, { { role }, "" }, Player.Start)
  lu.assertEquals(orders, { { choices = { card, role, "Cancel" }, hidden = false } })
  lu.assertEquals(room.last_request.command, "AskForSkillInvoke")
  lu.assertEquals(calls, { { ZHUGELIANG, "ziqiao_test__shu_2", 5 } })
  lu.assertEquals(player:usedSkillTimes(roleSkill), 1)
  lu.assertEquals(player:usedSkillTimes(GUANXING), 0)
end

return { name = "ziqiao_shu012_jiangwei" }
