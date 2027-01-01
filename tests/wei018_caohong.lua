-- WEI018 曹洪：护援、鹤翼定向验收。
-- 正式编号 ziqiao_heg__wei018；数据由阵包 fragment 经中央入口合并。
local F = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_formation"
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")

local CAOHONG = "ziqiao_heg__wei018"
local HUYUAN = "ziqiao__skill_wei018_1"
local HEYI = "ziqiao__skill_wei018_2"
local BLANK_DEPUTY = "ziqiao_test__wei_2"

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

local function clearZone(player, zone)
  local ids = player:getCardIds(zone)
  if #ids > 0 then
    FkTest.room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove,
      "test", nil, false)
  end
end

local function prepare(kingdoms, withBots)
  Fk.currentResponsePattern = nil
  local backend
  if withBots then
    backend = FkTest.createFakeRoom({ 1, -2, -3, -4, -5, -6, -7, -8 })
    -- 与原生进房相同，先把机器人加入客户端，再让服务器通知座次。
    local players = backend:getPlayers()
    for i = 1, players:length() - 1 do
      local bot = players:at(i)
      ClientInstance:removePlayer({ i + 1 })
      ClientInstance:addPlayer({ bot:getId(), bot:getScreenName(), bot:getAvatar(), true, 0 })
    end
  end
  local room = support.createRoom {
    mode = "ziqiao_heg_mode",
    backend = backend,
    realSelection = true,
    settings = {
      ziqiao_faction_ban_enabled = false,
    },
  }
  inRoom(function()
    skill_test.installBlankGenerals(room, kingdoms)
    skill_test.installDualGenerals(room, room.players[1], {
      main = CAOHONG, deputy = BLANK_DEPUTY, kingdom = "wei",
    })
    room.players[1]:revealGeneral(false)
    for _, player in ipairs(room.players) do clearZone(player, "he") end
  end)
  return room
end

Testziqiao_wei018_caohong = {
  setup = function() prepare({ "wei", "wei", "wei", "wu", "wu", "wu", "wu", "wu" }) end,
  tearDown = function()
    Fk.currentResponsePattern = nil
    support.clearRoom()
  end,
}

function Testziqiao_wei018_caohong:testFormalRegistration()
  local general = assert(Fk.generals[CAOHONG])
  lu.assertEquals(general.trueName, "曹洪")
  lu.assertEquals(general.maxHp, 4)
  lu.assertEquals(general.gender, General.Male)
  lu.assertEquals(general.kingdom, "wei")
  lu.assertTrue(general:isCompanionWith(Fk.generals["ziqiao_heg__wei011"]))
  lu.assertTrue(table.contains(general:getSkillNameList(), HUYUAN))
  lu.assertTrue(table.contains(general:getSkillNameList(), HEYI))
  inRoom(function() lu.assertTrue(Fk:canUseGeneral(CAOHONG)) end)
end

local function installDiscardProhibition(room, owner, ids)
  local skeleton = fk.CreateSkill { name = "#ziqiao_test_huyuan_prohibit" }
  skeleton:addEffect("prohibit", {
    prohibit_discard = function(_, player, card)
      return player == owner and table.contains(ids, card.id)
    end,
  })
  local skill = skeleton:createSkill()
  Fk.skills[skill.name] = skill
  room:addSkill(skill)
end

local function discardWithHuyuan(room, player, owner, recipient, reply)
  local equip = give(player, "ziqiao__eight_diagram")
  local flag, uiData
  skill_test.withSkillRequests(room, HUYUAN, {
    askToChoosePlayers = function(_, who, params)
      lu.assertIs(who, player)
      lu.assertTrue(table.contains(params.targets, owner))
      return { owner }
    end,
    askToChooseCard = function(self, who, params, original)
      lu.assertIs(who, player)
      lu.assertIs(params.target, owner)
      flag = params.flag
      client_room.run(room, function(_, clientRoom)
        local oldSelf = Self
        Self = clientRoom:getPlayerById(who.id)
        local ok, err = pcall(Client.askForCardChosen, {
          notifyUI = function(_, command, data)
            if command == "AskForCardChosen" then uiData = data end
          end,
        }, { clientRoom:getPlayerById(params.target.id), params.flag, params.prompt })
        Self = oldSelf
        if not ok then error(err, 0) end
      end)
      FkTest.setNextReplies(who, { reply })
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      room:moveCardIntoEquip(recipient, equip, "test", true, player)
    end)
  end)

  lu.assertNotNil(uiData, "护援应实际打开选牌请求")
  return flag, uiData
end

function Testziqiao_wei018_caohong:testEmptyHandHuyuanKeepsHiddenFocusPrivate()
  lu.assertTrue(p(1):isNude())
  local ok, err
  inRoom(function()
    ok, err = pcall(skill_test.cancelHiddenSkill, FkTest.room, p(1), HUYUAN, "#ziqiao__skill_wei018_1_active")
  end)
  assert(ok, err)
end

function Testziqiao_wei018_caohong:testHuyuanPromptsButRejectsBasicCards()
  local room, player = FkTest.room, p(1)
  local id = give(player, "ziqiao__jink")
  local original, asked = room.askToUseActiveSkill, false
  room.askToUseActiveSkill = function(self, who, params)
    if params.skill_name == "#ziqiao__skill_wei018_1_active" then
      asked = true
      lu.assertTrue(params.cancelable)
      lu.assertNotIsTrue(Fk.skills[params.skill_name]:cardFilter(player, id, {}, {}))
      return true, { cards = {id}, targets = {p(2)} }
    end
    return original(self, who, params)
  end
  inRoom(function()
    room.current, player.phase = player, Player.Finish
    room.logic:trigger(fk.EventPhaseStart, player, {phase = Player.Finish})
  end)
  room.askToUseActiveSkill = original
  lu.assertTrue(asked)
  lu.assertEquals(player:usedSkillTimes("ziqiao__skill_wei018_1", Player.HistoryGame), 0)
  lu.assertEquals(room:getCardArea(id), Card.PlayerHand)
end

function Testziqiao_wei018_caohong:testHuyuanUsesNativeZonesAndCanDiscardAnothersProhibitedCard()
  local room, player, owner = FkTest.room, p(1), p(8)
  local hand = give(owner, "ziqiao__jink")
  local equip = give(owner, "ziqiao__eight_diagram")
  local judge = give(owner, "ziqiao__indulgence")
  inRoom(function()
    room.current = owner
    room:moveCardIntoEquip(owner, equip, "test", true, owner)
    room:moveCardTo(judge, Card.PlayerJudge, owner, fk.ReasonPut, "test")
    installDiscardProhibition(room, owner, { hand, equip, judge })
    lu.assertTrue(table.every(owner:getCardIds("hej"), function(id) return owner:prohibitDiscard(id) end))
    lu.assertFalse(player:prohibitDiscard(hand))
    room.current = player
    player.phase = Player.Play
    room:setBanner("RoundCount", 1)
    lu.assertEquals(player:distanceTo(owner), 1)
  end)

  local flag, ui = discardWithHuyuan(room, player, owner, player, hand)
  lu.assertEquals(flag, "hej")
  lu.assertEquals(ui.card_data, { { "$Hand", { hand } }, { "$Equip", { equip } }, { "$Judge", { judge } } })
  lu.assertNotNil(ui.visible_data)
  lu.assertFalse(ui.visible_data[tostring(hand)])
  lu.assertNotEquals(ui.visible_data[tostring(judge)], false)
  lu.assertEquals(room:getCardArea(hand), Card.DiscardPile)
end

function Testziqiao_wei018_caohong:testHuyuanFiltersOwnCardsWithoutFlatteningZones()
  local room, player, recipient = FkTest.room, p(1), p(8)
  local hand = give(player, "ziqiao__jink")
  local prohibited = give(player, "ziqiao__peach")
  local equip = give(player, "ziqiao__eight_diagram")
  local judge = give(player, "ziqiao__indulgence")
  inRoom(function()
    room.current = recipient
    room:moveCardIntoEquip(player, equip, "test", true, player)
    room:moveCardTo(judge, Card.PlayerJudge, player, fk.ReasonPut, "test")
    installDiscardProhibition(room, player, { prohibited })
    lu.assertTrue(player:prohibitDiscard(prohibited))
    -- 鹤翼增加别人到曹洪的距离。此用例固定为被装备者距曹洪 1。
    room:handleAddLoseSkills(player, "-" .. HEYI, nil, false, true)
    F.refreshFormationSources(room)
    lu.assertEquals(recipient:distanceTo(player), 1)
    room.current = player
    player.phase = Player.Play
    room:setBanner("RoundCount", 1)
  end)

  local _, ui = discardWithHuyuan(room, player, player, recipient, judge)
  lu.assertEquals(ui.card_data, { { "$Hand", { hand } }, { "$Equip", { equip } }, { "$Judge", { judge } } })
  lu.assertNotEquals((ui.visible_data or {})[tostring(hand)], false)
  lu.assertEquals(room:getCardArea(judge), Card.DiscardPile)
  lu.assertEquals(room:getCardArea(prohibited), Card.PlayerHand)
end

function Testziqiao_wei018_caohong:testHeyiGrantsRealFeiyingAndKeepsOtherSources()
  support.clearRoom()
  local room = prepare({ "wei", "wei", "wei", "wu", "wu", "wu", "wu", "wu" }, true)
  local player, second, third, outsider = p(1), p(2), p(3), p(4)
  inRoom(function()
    -- 先暂时移除鹤翼本身并刷新，取得“无飞影”基线；不能再逐张移除飞影，
    -- 因为失技会触发鹤翼刷新并立刻重新授予。
    room:handleAddLoseSkills(player, "-" .. HEYI, nil, false, true)
    F.refreshFormationSources(room)
    local without = third:distanceTo(player)
    room:handleAddLoseSkills(player, HEYI, nil, false, true)
    room.logic:trigger(fk.TurnStart, player, TurnData:new(player, "game_rule"))
    lu.assertTrue(player:hasSkill(F.FEIYING_SKILL), "鹤翼应让队列中的自己真正拥有飞影")
    lu.assertTrue(second:hasSkill(F.FEIYING_SKILL))
    lu.assertTrue(third:hasSkill(F.FEIYING_SKILL))
    lu.assertFalse(outsider:hasSkill(F.FEIYING_SKILL), "非队列角色不应获得飞影")
    local with = third:distanceTo(player)
    lu.assertEquals(with, without + 1)
    lu.assertEquals(F.feiyingLayers(third), 1)

    -- 第二名鹤翼持有者加入；移除第一名来源后，第二来源仍授予真实飞影。
    lu.assertTrue(player.id < 0 or second.id < 0, "至少一名鹤翼来源为机器人")
    room:handleAddLoseSkills(second, HEYI, nil, false, true)
    F.refreshFormationSources(room)
    local two = third:getMark(F.FEIYING_MARK)
    lu.assertEquals(type(two), "table")
    local twoCount = 0
    for _ in pairs(two) do twoCount = twoCount + 1 end
    lu.assertEquals(twoCount, 2)
    lu.assertEquals(F.feiyingLayers(third), 2)
    local function flying()
      local states = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status").forPlayer(third)
      return assert(table.find(states, function(s) return s.action == "derivedSkills" end))
    end
    lu.assertEquals(flying().value, "飞影")
    lu.assertEquals(#flying().skills[1].sources, 2)
    lu.assertEquals(third:distanceTo(player), without + 2)
    room:handleAddLoseSkills(player, "-" .. HEYI, nil, false, true)
    F.refreshFormationSources(room)
    lu.assertTrue(third:hasSkill(F.FEIYING_SKILL), "其他鹤翼来源不得被连带删除")
    local one = third:getMark(F.FEIYING_MARK)
    local oneCount = 0
    for _ in pairs(one) do oneCount = oneCount + 1 end
    lu.assertEquals(oneCount, 1)
    lu.assertEquals(flying().skills[1].sources, { Fk:translate("seat#" .. second.seat) .. "〖鹤翼〗" })
    lu.assertEquals(F.feiyingLayers(third), 1)
    lu.assertEquals(third:distanceTo(player), without + 1)
    lu.assertTrue(player:hasSkill(F.FEIYING_SKILL), "第二来源仍覆盖原队列")

    -- 外部原有飞影：不因鹤翼来源撤销而误删；另算一层。
    room:handleAddLoseSkills(outsider, F.FEIYING_SKILL, nil, false, true)
    F.refreshLayers(room)
    lu.assertTrue(outsider:hasSkill(F.FEIYING_SKILL))
    lu.assertEquals(F.feiyingLayers(outsider), 1)
    local outsiderDistance = third:distanceTo(outsider)
    room:handleAddLoseSkills(second, "-" .. HEYI, nil, false, true)
    F.refreshFormationSources(room)
    lu.assertTrue(outsider:hasSkill(F.FEIYING_SKILL), "原有独立飞影不得被鹤翼撤销误删")
    lu.assertEquals(F.feiyingLayers(outsider), 1)
    lu.assertEquals(third:distanceTo(outsider), outsiderDistance)
  end)
end

function Testziqiao_wei018_caohong:testFeiyingSourceSkillsArePreRegisteredAndClientLoadable()
  local room, player, third = FkTest.room, p(1), p(3)
  inRoom(function()
    F.refreshFormationSources(room)
    local capacity = Fk.game_modes.ziqiao_heg_mode.maxPlayer
    lu.assertNotNil(Fk.skills[F.sourceSkillName(capacity)], "最大房间的最后席位也有预注册来源")
    lu.assertTrue(player:hasSkill(F.FEIYING_SKILL))
    lu.assertEquals(F.feiyingLayers(third), 1)
  end)

  local ClientPlayer = require "ltk.client.clientplayer"
  local copy = ClientPlayer:new(third._splayer)
  for key, value in pairs(third) do
    if key ~= "room" and key ~= "class" and key ~= "serverplayer" then
      copy[key] = value
    end
  end
  copy.mark = {}
  for _, name in ipairs(third:getMarkNames()) do copy.mark[name] = third:getMark(name) end
  copy.player_skills = {}
  copy.derivative_skills = {}
  lu.assertNil(copy.room)
  lu.assertEquals(F.feiyingLayers(copy), 1, "客户端从公开层数 mark 读取飞影层数")
  -- 客户端技能回调在服务端房间协程以外执行；失败也必须恢复全局入口。
  local oldRoom = Fk.currentRoom
  Fk.currentRoom = function() return { status_skills = {} } end
  local ok, err = pcall(function()
    copy:addSkill(Fk.skills[F.FEIYING_SKILL])
    lu.assertTrue(copy:hasSkill(F.FEIYING_SKILL))
    copy:loseSkill(Fk.skills[F.FEIYING_SKILL])
    lu.assertFalse(copy:hasSkill(F.FEIYING_SKILL))
  end)
  Fk.currentRoom = oldRoom
  if not ok then error(err, 0) end
end

function Testziqiao_wei018_caohong:testPortraitShowsHeyiWithoutAnExtraFeiyingMark()
  local room, caohong, target = FkTest.room, p(1), p(3)
  inRoom(function() F.refreshFormationSources(room) end)
  lu.assertEquals(target:getMark(F.FEIYING_LAYERS_MARK), 1)

  client_room.run(room, function(players)
    local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players, client.settings = players, { gameMode = "ziqiao_heg_mode" }
    local previousClient, previousSelf = ClientInstance, Self
    local originalNotify = client.client.notifyUI
    local notifications = {}
    client.client.notifyUI = function(_, command) notifications[#notifications + 1] = command end
    ClientInstance, Self = client, players[1]
    local ok, err = pcall(function()
      client:handleSetPlayerMark({ target.id, F.FEIYING_LAYERS_MARK, 2 })
      lu.assertFalse(table.contains(notifications, "SetPlayerMark"))
      lu.assertEquals(F.feiyingLayers(client:getPlayerById(target.id)), 2)
      local states = client:skillStates(target.id)
      local label = assert(table.find(states, function(state) return state.action == "derivedSkills" end))
      lu.assertEquals(label.value, "飞影")
      lu.assertEquals(label.skills[1].heading, "飞影（来自" .. Fk:translate("seat#" .. caohong.seat) .. "〖鹤翼〗）")
      lu.assertEquals(label.skills[1].description, Fk:getDescription(F.FEIYING_SKILL))
      local defense = table.find(states, function(entry) return entry.id == "defense_distance" end)
      lu.assertStrContains(defense.description, "飞影 +2")
      lu.assertNotNil(table.find(states, function(state) return state.id == "ziqiao_heyi_" .. caohong.id end))
      lu.assertNil(table.find(states, function(state) return state.id == F.FEIYING_LAYERS_MARK end))
    end)
    client.client.notifyUI = originalNotify
    ClientInstance, Self = previousClient, previousSelf
    if not ok then error(err, 0) end
  end)
end

function Testziqiao_wei018_caohong:testHeyiNoQueueGrantsNothing()
  local room = support.createRoom {
    mode = "ziqiao_heg_mode",
    realSelection = true,
    settings = {
      ziqiao_faction_ban_enabled = false,
    },
  }
  inRoom(function()
    skill_test.installBlankGenerals(room, { "wu", "wu", "wu", "wu", "wu", "wu", "wu", "wu" })
    skill_test.installDualGenerals(room, room.players[1], {
      main = CAOHONG, deputy = "ziqiao_test__wu_2", kingdom = "wei",
    })
    F.refreshFormationSources(room)
    lu.assertFalse(F.hasFormationFeiying(room.players[1]),
      "队列不存在时不能因自己与自己同势力而获得飞影")
  end)
  support.clearRoom()
end

return { name = "ziqiao_wei018_caohong" }
