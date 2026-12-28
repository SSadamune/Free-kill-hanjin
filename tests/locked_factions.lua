local support = __dofile("../../../tests/support/hegemony.lua")
local Ban = require "packages.qiao.pkg.qiao_mode.rules.faction_ban"
local BattleRoyal = require "packages.qiao.pkg.qiao_mode.rules.battle_royal"
local Dianhou = require "packages.qiao.pkg.qiao_mode.rules.dianhou"
local FaqRules = require "packages.qiao.pkg.qiao_mode.rules.faq_core_rules"
local Hermit = require "packages.qiao.pkg.qiao_yinshi.catalog"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local H = require "packages.hegemony.util"
local Locked = require "packages.qiao.pkg.qiao_mode.rules.locked_factions"
local Privileges = require "packages.qiao.pkg.qiao_mode.rules.landlord_privileges"
local Commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
local Instances = require "packages.qiao.pkg.qiao_generals.util.retinue_instances"
local Status = require "packages.qiao.pkg.qiao_mode.skill_status"
local ClientRoom = __dofile("../../../tests/support/client_room.lua")
local Hidden = require "packages.qiao.pkg.qiao_mode.ai.hidden_targets"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local PairHp = require "packages.qiao.pkg.qiao_mode.rules.pair_hp"
local Selection = require "packages.qiao.pkg.qiao_mode.rules.selection"
local LtkUI = require "packages.freekill-core.ltk.client.util"

Testlocked_factions = { tearDown = support.clearRoom }

local function startRoom(count, alternate, modeSettings, previous, blankDraft, mode, timeout)
  local ids = {}
  for id = 1, count do table.insert(ids, id) end
  -- The engine test client starts in an eight-seat lobby.
  for id = count + 1, 8 do ClientInstance:removePlayer({ id }) end
  local propsById, defaults = {}, {}
  local function replyToDraft(request)
    for _, player in ipairs(request.players) do
      propsById[player.id] = request.data[player.id].component.model.prop
      defaults[player.id] = request.default_reply[player.id]
    end
    if timeout then return end
    local first = request.players[1]
    local function faction(player)
      return propsById[player.id].prompt:match(":::([^:]+):seat#%d+$")
    end
    local otherFaction = table.find(request.players, function(player)
      return faction(player) ~= faction(first)
    end)
    -- A reply with two real cards from another faction must still be rejected.
    for _, player in ipairs(request.players) do
      local choice = player == first and defaults[otherFaction.id] or defaults[player.id]
      FkTest.setNextReplies(player, { choice })
    end
  end
  local room = support.createRoom {
    mode = mode or Modes.locked,
    backend = FkTest.createFakeRoom(ids),
    realSelection = true,
    settings = {
      enableFreeAssign = true, qiao_debug_mode = true,
      luckTime = 5,
      _mode = modeSettings or { generalTimeout = 1 },
    },
    configure = function(current)
      -- Queue replies before the opening draft sends packets, within this room only.
      local notify = current.notifyMoveFocus
      function current:notifyMoveFocus(players, command, timeout)
        local request = self.current_request
        if command == "AskForGeneral" and request and request.command == "CustomDialog" then
          self.notifyMoveFocus = notify
          replyToDraft(request)
        end
        return notify(self, players, command, timeout)
      end
      if previous then current:setSessionData { qiao_faction_ban_v1 = previous } end
      if blankDraft then
        local makePile = current.makeGeneralPile
        function current:makeGeneralPile()
          makePile(self)
          -- Opening-hand assertions measure the mode's base draw, with no skill altering it.
          self.general_pile = table.filter(self.general_pile, function(name)
            return name:match("^qiao_test__[a-z]+_%d+$") ~= nil
          end)
        end
      end
      local shuffle = current.shuffleTable
      function current:shuffleTable(list)
        if #list == 4 and Ban.isKnown(list[1]) and Ban.isKnown(list[4]) then
          if alternate then list[2], list[3] = list[3], list[2] end
        else
          return shuffle(self, list)
        end
      end
    end,
  }
  lu.assertFalse(room:getSettings("enableFreeAssign"))
  lu.assertEquals(#room:getBanner("all_kingdoms"), 2)
  local kingdoms = room:getBanner("qiao_candidate_kingdoms")
  lu.assertEquals(#room:getBanner("qiao_banned_kingdoms"), #kingdoms - 2)
  local dealt = {}
  local baseOffers = math.max(2, math.min(modeSettings and modeSettings.qiao_offer_count or 5, 5))
  local extraOffers = room:getSettings(Locked.extraOffersKey) ~= false
  for _, player in ipairs(room.players) do
    local props = assert(propsById[player.id])
    lu.assertEquals(props.choiceNum, 2)
    local landlord = count == 3 and player.seat == 1
    lu.assertEquals(#props.generals, baseOffers + (landlord and extraOffers and 2 or 0))
    local assigned = player:getMark("__heg_init_kingdom")
    local promptKey, faction, seat = props.prompt:match("^(.-):::([^:]+):(seat#%d+)$")
    lu.assertEquals(seat, "seat#" .. player.seat)
    lu.assertEquals(faction, Ban.kingdomLabel(assigned))
    local title = Fk:translate(promptKey, "zh_CN"):gsub("%%arg2", Fk:translate(seat, "zh_CN"))
      :gsub("%%arg", faction)
    local seatName = ({ "一号位", "二号位", "三号位", "四号位" })[player.seat]
    local identity = landlord and "地主" or "农民"
    local expectedTitle = count == 3 and (identity .. "（" .. seatName .. "）") or seatName
    lu.assertEquals(title, "你是" .. expectedTitle .. "，势力为" .. faction .. "，请选择主将与副将（禁用野心家专属武将）")
    lu.assertFalse(props.extraData.freeAssign)
    lu.assertEquals(props.extraData.guests, {})
    lu.assertEquals(props.extraData.guestIllustrations, Guest.replacementEnabled(room))
    lu.assertTrue(props.convertDisabled)
    local rule = Fk.choose_general_rule.qiao_heg_pair
    lu.assertTrue(rule.feasible(defaults[player.id], props.generals, props.extraData))
    lu.assertEquals(player.general, "anjiang")
    lu.assertEquals(player.deputyGeneral, "anjiang")
    lu.assertEquals(player.kingdom, "unknown")
    lu.assertEquals(ClientInstance:getPlayerById(player.id).kingdom, "unknown")
    for _, name in ipairs(props.generals) do
      lu.assertNil(Hermit.code(name))
      lu.assertTrue(table.contains(Guest.factionsOf(room, name).kingdoms, assigned))
      lu.assertNil(dealt[name])
      dealt[name] = true
    end
    local main, deputy = PairHp.actual_main(player), PairHp.actual_deputy(player)
    lu.assertTrue(Selection.canPair(room, main, deputy, assigned, player))
    if timeout then lu.assertEquals({ main, deputy }, defaults[player.id]) end
    lu.assertTrue(table.contains(props.generals, main))
    lu.assertTrue(table.contains(props.generals, deputy))
    lu.assertFalse(table.contains(room.general_pile, main))
    lu.assertFalse(table.contains(room.general_pile, deputy))
  end
  if not timeout then lu.assertEquals(room:getTag("qiao_selection_fallbacks"), { room.players[1].id }) end
  return room
end

function Testlocked_factions:testFinishedLockedGamesWriteNativeWinAndLoss()
  for _, count in ipairs({ 3, 4 }) do
    local mode = count == 3 and Modes.landlord or Modes.twoVsTwo
    local room = startRoom(count, nil, nil, nil, nil, mode)
    local records = {}
    function room.room:updatePlayerWinRate(id, mode, _, result)
      lu.assertEquals(mode, room:getSettings("gameMode"))
      lu.assertNil(records[id], "The same player was counted twice")
      records[id] = result
    end

    FkTest.runInRoom(function()
      room.start_time = os.time()
      lu.assertFalse(room:shouldUpdateWinRate())
      room.start_time = os.time() - 60
      room:setTag("qiao_locked_start_rejected", true)
      lu.assertFalse(room:shouldUpdateWinRate())
      room:setTag("qiao_locked_start_rejected", nil)
      room:gameOver({ room.players[1] })
    end)

    for seat, player in ipairs(room.players) do
      lu.assertEquals(records[player.id], seat == 1 and 1 or 2)
    end
    support.clearRoom()
  end
end

function Testlocked_factions:testLobbyListsLockedModesWithTheirOwnCapacity()
  local modes = Fk.game_modes
  local W = require "ui_emu.preferences"
  local function settings(count, rule)
    return { playerNum = count, _mode = { [Locked.ruleKey] = rule } }
  end

  local function modeName(mode) return mode.name end
  lu.assertEquals(table.map(Fk.packages.qiao_mode.game_modes, modeName), { Modes.collection, Modes.free })
  lu.assertEquals(table.map(Fk.packages.qiao_locked_modes.game_modes, modeName), Modes.lockedModes)
  lu.assertTrue(modes[Modes.landlord]:feasible(settings(3, Modes.twoVsTwo)))
  lu.assertFalse(modes[Modes.landlord]:feasible(settings(4, Modes.twoVsTwo)))
  lu.assertTrue(modes[Modes.twoVsTwo]:feasible(settings(4)))
  lu.assertFalse(modes[Modes.twoVsTwo]:feasible(settings(3)))
  lu.assertTrue(modes[Modes.humanVsAI]:feasible(settings(2)))
  lu.assertTrue(modes[Modes.humanVsAI]:feasible(settings(10)))
  lu.assertFalse(modes[Modes.humanVsAI]:feasible(settings(11)))
  lu.assertTrue(modes[Modes.locked]:feasible(settings(4)))
  lu.assertTrue(modes[Modes.locked]:feasible(settings(10, Modes.humanVsAI)))
  for _, name in ipairs(Modes.lockedModes) do
    local data = W.toQmlData(modes[name].ui_settings, settings(3))
    local switches = {}
    lu.assertEquals(data[1].description, Fk:translate(":" .. name))
    for _, group in ipairs(data) do
      for _, row in ipairs(group._children) do
        if row._settingsKey then switches[row._settingsKey] = row end
        lu.assertNotEquals(row._settingsKey, Locked.ruleKey)
        lu.assertNotEquals(row._settingsKey, Ban.enabledKey)
        if name ~= Modes.humanVsAI then
          lu.assertNotEquals(row._settingsKey, Locked.hostilityKey)
          lu.assertNotEquals(row._settingsKey, FaqRules.seatLuckSetting)
        end
        if name ~= Modes.landlord then
          lu.assertNotEquals(row._settingsKey, Locked.extraOffersKey)
          lu.assertNotEquals(row._settingsKey, Locked.skillsKey)
          lu.assertNotEquals(row._settingsKey, Locked.wildMarkKey)
        end
      end
    end
    for _, key in ipairs({ Locked.extraSkillKey, Locked.retinueKey, Locked.shareHandKey, Locked.dianhouKey }) do
      if name == Modes.landlord then lu.assertFalse(switches[key].value) else lu.assertNil(switches[key]) end
    end
  end
end

function Testlocked_factions:testHumanVsAISettings()
  local W = require "ui_emu.preferences"
  local function rows(mode, settings)
    local result = {}
    for _, group in ipairs(W.toQmlData(Fk.game_modes[mode].ui_settings, { _mode = settings or {} })) do
      for _, row in ipairs(group._children) do
        if row._settingsKey then result[row._settingsKey] = row end
      end
    end
    return result
  end
  local defaults = rows(Modes.humanVsAI)
  local free = rows(Modes.free)
  lu.assertNil(free[Locked.hostilityKey])
  lu.assertNil(rows(Modes.collection)[Locked.hostilityKey])
  lu.assertEquals(defaults[FaqRules.seatLuckSetting].model, free[FaqRules.seatLuckSetting].model)
  lu.assertEquals(defaults[FaqRules.seatLuckSetting].value, FaqRules.seatLuckNone)
  local hostility = defaults[Locked.hostilityKey]
  lu.assertEquals(Fk:translate(hostility.title), "AI对人仇恨度")
  lu.assertEquals(Fk:translate(hostility.value), "略微针对")
  lu.assertEquals(table.map(hostility.model, function(key) return Fk:translate(key) end),
    { "不痛不痒", "略微针对", "仇视人类", "智械危机" })
  local saved = rows(Modes.humanVsAI, {
    [Locked.hostilityKey] = "qiao_hostility_crisis", [FaqRules.seatLuckSetting] = FaqRules.seatDianhou,
  })
  lu.assertEquals(saved[Locked.hostilityKey].value, "qiao_hostility_crisis")
  lu.assertEquals(saved[FaqRules.seatLuckSetting].value, FaqRules.seatDianhou)
end

function Testlocked_factions:testCreationChecksTheActiveBanSchemeAndHidesWildCount()
  __dofile("../../../tests/support/qiao_content.lua")
  local mode = Fk.game_modes[Modes.twoVsTwo]
  local W = require "ui_emu.preferences"
  local scheme = { banPkg = {} }
  for name in pairs(Fk.packages) do scheme.banPkg[name] = {} end
  local options = { playerNum = 4, qiaoLockedBanScheme = scheme,
    _mode = { [Guest.settingKey] = false } }

  local shortlist = {}
  scheme.banPkg.qiao_test_content = shortlist
  for _, kingdom in ipairs({ "wei", "shu" }) do
    for i = 1, 3 do table.insert(shortlist, ("qiao_test__%s_%d"):format(kingdom, i)) end
  end
  lu.assertFalse(mode:feasible(options))
  table.insert(shortlist, "qiao_test__wei_4")
  table.insert(shortlist, "qiao_test__shu_4")
  lu.assertTrue(mode:feasible(options))
  scheme.normalPkg = { qiao_test_content = { "qiao_test__shu_4" } }
  lu.assertFalse(mode:feasible(options))

  for _, group in ipairs(W.toQmlData(mode.ui_settings, options)) do
    for _, row in ipairs(group._children) do
      lu.assertNotEquals(row._settingsKey, "qiao_wild_count")
    end
  end
end

function Testlocked_factions:testDraftKeepsEqualFarmerOffersAndTwoExtraLandlordOffers()
  __dofile("../../../tests/support/qiao_content.lua")
  local players = { {}, {}, {} }
  local room = {
    players = players,
    getSettings = function(_, key)
      if key == "gameMode" then return Modes.landlord end
      if key == Guest.settingKey then return false end
    end,
    shuffleTable = function() end,
  }
  local function plan(cardsPerFaction)
    local kept = {}
    for _, kingdom in ipairs({ "wei", "shu" }) do
      for i = 1, cardsPerFaction do
        table.insert(kept, ("qiao_test__%s_%d"):format(kingdom, i))
      end
    end
    return { kept = kept, allowed = { "wei", "shu" }, candidates = { "wei", "shu" },
      banned = {}, excluded = {} }
  end

  local offers, assigned, count = Locked.deal(room, plan(5), 5)
  lu.assertEquals(count, 2)
  lu.assertEquals({ #offers[players[1]], #offers[players[2]], #offers[players[3]] }, { 4, 2, 2 })
  lu.assertEquals(assigned[players[2]], assigned[players[3]])
  lu.assertNotEquals(assigned[players[1]], assigned[players[2]])
  lu.assertNil(Locked.deal(room, plan(3), 5))

  local tight = plan(4)
  table.removeOne(tight.kept, "qiao_test__wei_3")
  table.removeOne(tight.kept, "qiao_test__wei_4")
  lu.assertFalse(Locked.canDeal(tight, 3, false, false, Modes.landlord, true))
  lu.assertTrue(Locked.canDeal(tight, 3, false, false, Modes.landlord, false))
end

function Testlocked_factions:testServerRejectsRuleThatDoesNotMatchActualSeats()
  for id = 4, 8 do ClientInstance:removePlayer({ id }) end
  local room, message
  local ok, errorMessage = pcall(support.createRoom, {
    mode = Modes.locked,
    backend = FkTest.createFakeRoom({ 1, 2, 3 }),
    realSelection = true,
    settings = { _mode = { [Locked.ruleKey] = Modes.twoVsTwo } },
    configure = function(current)
      room = current
      local original = room.sendLog
      function current:sendLog(log, ...)
        if log.type == "#QiaoLockedWrongPlayerCount" then message = log end
        return original(self, log, ...)
      end
    end,
  })
  lu.assertFalse(ok)
  lu.assertStrContains(errorMessage, "National-war setup did not reach the test loop")
  lu.assertNotNil(message)
  lu.assertTrue(room.game_finished)
  lu.assertNil(room:getTag("qiao_test_ready"))
end

function Testlocked_factions:testThreePlayerSeatsAndLandlordSkills()
  local room = startRoom(3, nil, nil, nil, true, Modes.landlord)
  local first, second, third = table.unpack(room.players)
  lu.assertEquals(first:getMark(Locked.extraSkillKey), 0)
  lu.assertEquals(#Instances.instances(second), 0)
  lu.assertFalse(room:hasSkill("#qiao_farmer_share_hand"))
  lu.assertEquals(Hidden.side(second.ai, first), "enemy")
  lu.assertEquals(Hidden.side(second.ai, third), "friend")
  lu.assertEquals(Hidden.side(first.ai, third), "enemy")
  lu.assertEquals(second:getMark("__heg_kingdom"), third:getMark("__heg_kingdom"))
  lu.assertNotEquals(first:getMark("__heg_kingdom"), second:getMark("__heg_kingdom"))
  for _, player in ipairs(room.players) do
    local landlord = player == first
    lu.assertEquals(player:hasSkill("m_feiyang"), landlord)
    lu.assertEquals(player:hasSkill("m_bahu"), landlord)
    lu.assertEquals(player:getMark("@!!wild"), 0)
    local maxHp = PairHp.max_hp(PairHp.actual_main(player), PairHp.actual_deputy(player), room)
    lu.assertEquals(player.maxHp, maxHp + (landlord and 1 or 0))
    lu.assertEquals(player.hp, player.maxHp)
    lu.assertEquals(player:getHandcardNum(), 4)
  end

  FkTest.runInRoom(function()
    second:revealGeneral(false)
    lu.assertTrue(H.compareExpectedKingdomWith(third, second))
    third:revealGeneral(true)
    lu.assertEquals(second.kingdom, third.kingdom)
    lu.assertTrue(H.compareKingdomWith(second, third))
    lu.assertNotEquals(second.kingdom, "wild")

    room:setCurrent(first)
    first.phase = Player.Start
    room.logic:trigger(fk.EventPhaseStart, first, PhaseData:new { who = first, phase = Player.Start })
    lu.assertEquals(first:getHandcardNum(), 5)

    local slash = Fk:cloneCard("qiao__slash")
    first.phase = Player.Play
    first:addCardUseHistory(slash.trueName)
    lu.assertTrue(slash.skill:withinTimesLimit(first, Player.HistoryPhase, slash))

    local judge = room:printCard("qiao__indulgence", Card.Heart, 6).id
    room:moveCardTo(judge, Card.PlayerJudge, first, fk.ReasonJustMove)
    local hand = first:getCardIds("h")
    FkTest.setNextReplies(first, { FkTest.ReplyUseSkill("discard_skill", {}, { hand[1], hand[2] }) })
    first.phase = Player.Judge
    room.logic:trigger(fk.EventPhaseStart, first, PhaseData:new { who = first, phase = Player.Judge })
    lu.assertEquals(first:getHandcardNum(), 3)
    lu.assertEquals(room:getCardArea(judge), Card.DiscardPile)
  end)
end

local function privilegeRoom(reply, landlordPair)
  for id = 4, 8 do ClientInstance:removePlayer({ id }) end
  local props = {}
  local room = support.createRoom {
    mode = Modes.landlord, backend = FkTest.createFakeRoom({ 1, 2, 3 }), realSelection = true,
    settings = { disabledGenerals = { "qiao_heg__retinue_huweijun" },
      _mode = { generalTimeout = 1, qiao_offer_count = 3, [Locked.extraOffersKey] = false,
        [Locked.extraSkillKey] = true, [Locked.retinueKey] = true, [Locked.shareHandKey] = true } },
    configure = function(current)
      -- 唯一的原生客户端坐二号位，接收同伴的起手牌通知，地主可独立托管。
      local shuffle = current.shuffleTable
      function current:shuffleTable(list)
        shuffle(self, list)
        if list == self.players then
          local client = self:getPlayerById(ClientInstance.client:getSelf():getId())
          local seat = table.indexOf(list, client)
          list[2], list[seat] = client, list[2]
        end
      end
      function current:makeGeneralPile()
        self.general_pile = { "qiao_test__wu_1", "qiao_test__wu_2", "qiao_heg__wu010",
          "qiao_test__wei_1", "qiao_test__wei_2", "qiao_test__wei_3",
          "qiao_test__wei_4", "qiao_test__wei_5", "qiao_test__wei_6" }
      end
      local pick = current.tableRandomPick
      function current:tableRandomPick(pool, count)
        if table.contains(pool, "qiao_test__retinue_alpha") then
          lu.assertTrue(table.contains(pool, "qiao_heg__retinue_hubaoqi"))
          lu.assertFalse(table.contains(pool, "qiao_heg__retinue_xiliang_jingqi"))
          for _, name in ipairs(pool) do
            lu.assertFalse(Commander.isLimitedRetinue(name))
            lu.assertNotEquals(name, "qiao_heg__retinue_huweijun")
          end
          return { "qiao_test__retinue_alpha" }
        end
        return pick(self, pool, count)
      end
      local notify = current.notifyMoveFocus
      function current:notifyMoveFocus(players, command, timeout)
        local req = self.current_request
        lu.assertNotEquals(command, Locked.extraSkillKey)
        if req and req.command == "CustomDialog" and command == "AskForGeneral" then
          for _, p in ipairs(req.players) do
            props[p.seat] = req.data[p.id].component.model.prop
            if p.seat ~= 1 then
              FkTest.setNextReplies(p, { req.default_reply[p.id] })
            elseif reply then
              lu.assertEquals(req.data[p.id].component.url, Selection.redraw_url)
              local pair = landlordPair or { "qiao_test__wu_1", "qiao_test__wu_2" }
              FkTest.setNextReplies(p, { reply == "__cancel" and pair or { generals = pair, extraSkill = reply } })
            else
              p.serverplayer:setState(fk.Player_Robot)
            end
          end
        end
        return notify(self, players, command, timeout)
      end
    end,
  }
  lu.assertEquals(props[1].extraData.skillChoices.qiao_heg__wu010, { "qiao__skill_wu010_1", "qiao__skill_wu010_2" })
  lu.assertNil(props[2].extraData.skillChoices)
  lu.assertNil(props[3].extraData.skillChoices)
  for seat = 1, 3 do
    lu.assertEquals(props[seat].prompt:find("额外兵种：测试翼从·甲", 1, true) ~= nil, seat ~= 1)
  end
  return room
end

function Testlocked_factions:testLandlordExtraSkillAndFarmerRetinue()
  local room = privilegeRoom({ general = "qiao_heg__wu010", skill = "qiao__skill_wu010_2" })
  local first, second, third = table.unpack(room.players)
  lu.assertTrue(table.contains(Privileges.eligibleSkills("qiao_heg__wei002"), "qiao__skill_wei002_3"))
  lu.assertEquals(PairHp.actual_main(first), "qiao_test__wu_1")
  lu.assertEquals(PairHp.actual_deputy(first), "qiao_test__wu_2")
  lu.assertFalse(table.contains(room.general_pile, "qiao_heg__wu010"))
  lu.assertTrue(first:hasSkill("qiao__skill_wu010_2"))
  lu.assertFalse(first:hasSkill("qiao__skill_wu010_1"))
  lu.assertEquals(#Instances.instances(first), 0)
  -- 陶谦原印为汉，客籍有蜀，另一名统领贺齐为吴。
  local danyang = "qiao_heg__retinue_danyang_qingjin"
  lu.assertTrue(table.contains(Guest.guestKingdoms("qiao_heg__han055"), "shu"))
  lu.assertTrue(table.contains(Privileges.retinuePool(room, "han"), danyang))
  lu.assertTrue(table.contains(Privileges.retinuePool(room, "wu"), danyang))
  lu.assertFalse(table.contains(Privileges.retinuePool(room, "shu"), danyang))
  for _, p in ipairs({ second, third }) do
    lu.assertEquals(#Instances.instances(p), 1)
    lu.assertEquals(Instances.instances(p)[1].general, "qiao_test__retinue_alpha")
    lu.assertTrue(p:hasSkill("qiao_test__retinue_skill_a"))
    lu.assertFalse(Commander.hasSoldier(p))
  end
  FkTest.runInRoom(function()
    ClientRoom.run(room, function(players)
      for i, p in ipairs(players) do
        local state = table.find(Status.forPlayer(p, false), function(s) return s.action == "derivedSkills" end)
        local source = i == 1 and "地主特权·额外技能" or "农民特权·额外兵种"
        lu.assertStrContains(state.skills[1].heading, source)
      end
    end)
    room:setPlayerMark(second, "__heg_general", "qiao_test__commander_alpha")
    second:revealGeneral(false)
    third:revealGeneral(false)
    Commander.refreshAvailability(room)
    lu.assertTrue(#Commander.abilitySources(third) > 0)
  end)
end

function Testlocked_factions:testLandlordInvalidSkillReturnsCard()
  local room = privilegeRoom({ general = "qiao_heg__wu010", skill = "qiao__skill_wu010_3" })
  lu.assertEquals(room.players[1]:getMark(Locked.extraSkillKey), 0)
  lu.assertTrue(table.contains(room.general_pile, "qiao_heg__wu010"))
end

function Testlocked_factions:testLandlordCannotReuseMainForExtraSkill()
  local room = privilegeRoom({ general = "qiao_heg__wu010", skill = "qiao__skill_wu010_1" },
    { "qiao_heg__wu010", "qiao_test__wu_2" })
  local landlord = room.players[1]
  lu.assertEquals(PairHp.actual_main(landlord), "qiao_heg__wu010")
  lu.assertEquals(landlord:getMark(Locked.extraSkillKey), 0)
end

function Testlocked_factions:testLandlordDeclinesExtraSkill()
  local room = privilegeRoom("__cancel")
  lu.assertEquals(room.players[1]:getMark(Locked.extraSkillKey), 0)
  lu.assertTrue(table.contains(room.general_pile, "qiao_heg__wu010"))
  lu.assertEquals(#Instances.instances(room.players[2]), 1)
end

function Testlocked_factions:testFarmerHandVisibilityAndRobotExtraSkill()
  local room = privilegeRoom()
  local first, second, third = table.unpack(room.players)
  lu.assertTrue(first:hasSkill("qiao__skill_wu010_1"))
  FkTest.runInRoom(function()
    local id = third:getCardIds("h")[1]
    lu.assertItemsEquals(second.card_tracker:getPlayerKnownCards(third, Player.Hand).known_cards, third:getCardIds("h"))
    lu.assertEquals(first.card_tracker:getPlayerKnownCards(third, Player.Hand).known_cards, {})
    local client = ClientInstance:getPlayerById(second.id)
    lu.assertItemsEquals(client.card_tracker:getPlayerKnownCards(third, Player.Hand).known_cards, third:getCardIds("h"))
    lu.assertTrue(second:cardVisible(id))
    lu.assertTrue(third:cardVisible(second:getCardIds("h")[1], nil, true))
    lu.assertFalse(first:cardVisible(id))
    lu.assertFalse(second:cardVisible(first:getCardIds("h")[1]))
    ClientRoom.run(room, function(players, client)
      lu.assertTrue(players[2]:cardVisible(id))
      lu.assertFalse(players[1]:cardVisible(id))
      client.observing = true
      lu.assertFalse(players[2]:cardVisible(id))
    end)
    room:moveCardTo(id, Card.PlayerHand, first, fk.ReasonGive, "", nil, false, third)
    lu.assertFalse(second:cardVisible(id))
    room:moveCardTo(id, Card.PlayerHand, third, fk.ReasonGive, "", nil, false, first)
    lu.assertTrue(second:cardVisible(id))
    lu.assertItemsEquals(second.card_tracker:getPlayerKnownCards(third, Player.Hand).known_cards, third:getCardIds("h"))
  end)
end

function Testlocked_factions:testOptionalLandlordPrivilegesAndWildMarkUse()
  local options = { generalTimeout = 1, [Locked.extraOffersKey] = false,
    [Locked.skillsKey] = false, [Locked.wildMarkKey] = true, [Ban.enabledKey] = true }
  local room = startRoom(3, nil, options, { version = 1, winners = { "wei" }, banned = { "han" } },
    true, Modes.landlord)
  lu.assertEquals(room:getTag("qiao_rotation_banned_kingdoms"), {})
  local landlord = room.players[1]
  local initialKingdom = landlord:getMark("__heg_init_kingdom")
  for seat, player in ipairs(room.players) do
    lu.assertFalse(player:hasSkill("m_feiyang"))
    lu.assertFalse(player:hasSkill("m_bahu"))
    lu.assertEquals(player:getMark("@!!wild"), seat == 1 and 1 or 0)
    lu.assertEquals(player:hasSkill("wild_skill&"), seat == 1)
  end
  lu.assertEquals(landlord.maxHp,
    PairHp.max_hp(PairHp.actual_main(landlord), PairHp.actual_deputy(landlord), room) + 1)
  FkTest.runInRoom(function()
    landlord:revealGeneral(false)
    lu.assertEquals(landlord.kingdom, initialKingdom)
    room:setCurrent(landlord)
    landlord.phase = Player.Play
    local count = landlord:getHandcardNum()
    local reply = FkTest.ReplyUseSkill("wild_skill&", {}, {})
    reply.interaction_data = "draw2"
    room:handleUseCardReply(landlord, reply)
    lu.assertEquals(landlord:getHandcardNum(), count + 2)
    lu.assertEquals(landlord:getMark("@!!wild"), 0)
    lu.assertFalse(landlord:hasSkill("wild_skill&"))
  end)
end

function Testlocked_factions:testFourPlayerFormationAndSiege()
  for _, alternate in ipairs({ false, true }) do
    local room = startRoom(4, alternate, nil, nil, true)
    local first, second, third, fourth = table.unpack(room.players)
    local teammate, opponent = alternate and third or second, alternate and second or third
    FkTest.runInRoom(function()
      lu.assertEquals(Hidden.side(first.ai, teammate), "unknown")
      teammate:revealGeneral(false)
      lu.assertEquals(Hidden.side(first.ai, opponent), "enemy")
      for _, player in ipairs(room.players) do player:revealGeneral(false) end
    end)
    lu.assertTrue(H.compareKingdomWith(first, teammate))
    lu.assertTrue(H.compareKingdomWith(opponent, fourth))
    lu.assertTrue(H.compareKingdomWith(first, opponent, true))
    lu.assertEquals(H.inFormationRelation(first, teammate), not alternate)
    lu.assertEquals(H.inSiegeRelation(first, teammate, opponent), alternate)
    local counts = {}
    for _, player in ipairs(room.players) do
      table.insert(counts, player:getHandcardNum())
      lu.assertFalse(player:hasSkill("m_feiyang"))
      lu.assertFalse(player:hasSkill("m_bahu"))
    end
    lu.assertEquals(counts, { 3, 4, 4, 5 })
    support.clearRoom()
  end
end

function Testlocked_factions:testXinjiAppliesOnlyToItsOwnerWithGlobalBattleRoyalOff()
  local room = startRoom(3, nil, { generalTimeout = 1, qiao_offer_count = 3 })
  local holder, other = room.players[1], room.players[2]
  local fixture = __dofile("../../../tests/support/skill_test.lua")
  FkTest.runInRoom(function()
    fixture.installDualGenerals(room, holder, {
      main = "qiao_heg__han023", deputy = "qiao_test__han_2", kingdom = "han",
    })
    H.enterBattleRoyalMode(room)
    lu.assertFalse(BattleRoyal.entered(room))
    lu.assertTrue(BattleRoyal.inBattleRoyal(room, holder))
    lu.assertFalse(BattleRoyal.inBattleRoyal(room, other))
    holder:hideGeneral(false)
    lu.assertFalse(BattleRoyal.inBattleRoyal(room, holder))
  end)
end

function Testlocked_factions:testBattleRoyalRequiresOptIn()
  for _, enabled in ipairs({ false, true }) do
    local settings = { generalTimeout = 1, qiao_offer_count = 3 }
    if enabled then settings[BattleRoyal.settingKey] = true end
    local room = startRoom(3, nil, settings)
    local first = room.players[1]
    lu.assertFalse(BattleRoyal.entered(room))
    FkTest.runInRoom(function()
      room.logic:trigger(fk.BeforeTurnStart, first, TurnData:new(first, "game_rule"))
      lu.assertEquals(BattleRoyal.entered(room), enabled)
      if not enabled then H.enterBattleRoyalMode(room) end
    end)
    lu.assertEquals(BattleRoyal.entered(room), enabled)
    lu.assertEquals(first:hasSkill(BattleRoyal.SKILL), enabled)
    lu.assertFalse(first:hasSkill("battle_royal&"))
    support.clearRoom()
  end
end

function Testlocked_factions:testCollectionFactionSettingsAndRotation()
  local modeSettings = {
    generalTimeout = 1, qiao_candidate_jin = false, qiao_guest_replacement = false, qiao_offer_count = 9,
  }
  local room = startRoom(3, nil, modeSettings, {
    version = 1, winners = { "wei" }, banned = { "han" },
  })
  local W = require "ui_emu.preferences"
  local function configuredOffers(settings)
    for _, group in ipairs(W.toQmlData(Fk.game_modes[Modes.locked].ui_settings, { _mode = settings })) do
      for _, field in ipairs(group._children) do
        if field._settingsKey == "qiao_offer_count" then return { field.from, field.to, field.value } end
      end
    end
  end
  lu.assertEquals(configuredOffers(modeSettings), { 2, 5, 5 })
  lu.assertEquals(configuredOffers({ qiao_faction_ban_enabled = false, qiao_offer_count = 3 }), { 2, 5, 3 })
  lu.assertEquals(room:getBanner("qiao_candidate_kingdoms"), { "wei", "shu", "wu", "qun", "han" })
  lu.assertEquals(room:getTag("qiao_rotation_banned_kingdoms"), { "wei" })
  lu.assertFalse(table.contains(room:getBanner("all_kingdoms"), "wei"))
  lu.assertFalse(table.contains(room:getBanner("all_kingdoms"), "jin"))
  lu.assertFalse(Guest.replacementEnabled(room))
end

function Testlocked_factions:testGuestCandidateCanBeSelectedButCannotBeRedrawn()
  local room = startRoom(3)
  local player = room.players[1]
  local general, deputy, spare = "qiao_heg__shu002", "qiao_test__wei_1", "qiao_test__wei_2"
  local offers = { [player] = { general, deputy } }
  local props, hasRedrawState, picked, kingdoms, fallbacks, redrawn, replacement, reason
  FkTest.setRoomBreakpoint(player, "CustomDialog", function(data)
    props = data.component.model.prop
    hasRedrawState = player.mini_game_data ~= nil
    room:handleUpdateMini(player.id, { player.id, "updatemini", "redraw", "1", general })
    return false
  end)
  FkTest.setNextReplies(player, { { general, deputy } })
  FkTest.runInRoom(function()
    room:setBanner("all_kingdoms", { "wei", "jin" })
    room:setTag(Guest.key, {})
    for _, name in ipairs({ general, deputy, spare }) do table.removeOne(room.disabled_generals, name) end
    room.general_pile = { spare }
    picked, kingdoms, fallbacks = Selection.choose(room, { player }, offers, { [player] = "wei" })
    redrawn, replacement, reason = Selection.applyRedraw(room, player, offers, { general })
  end)
  lu.assertTrue(Guest.isGuest(room, general))
  lu.assertTrue(props.extraData.guestIllustrations)
  lu.assertEquals(props.extraData.guestFactions[general], Guest.guestKingdoms(general))
  lu.assertEquals(props.extraData.guests, {})
  lu.assertFalse(hasRedrawState)
  lu.assertFalse(redrawn)
  lu.assertNil(replacement)
  lu.assertEquals(reason, "redraw_disabled")
  lu.assertEquals(offers[player], { general, deputy })
  lu.assertEquals(room.general_pile, { spare })
  lu.assertEquals(picked[player], { general, deputy })
  lu.assertEquals(kingdoms[player], "wei")
  lu.assertEquals(fallbacks, {})
  lu.assertEquals(room:getTag("qiao_guest_redraws_v1"), {})
end

function Testlocked_factions:testClientConversionRespectsAssignment()
  startRoom(3)
  local client = Fk:getBoardGame(Modes.locked).client_klass:new({ notifyUI = function() end })
  client.settings = { gameMode = Modes.locked }
  client.disabled_packs, client.disabled_generals = {}, {}
  local prior = ClientInstance
  ClientInstance = client
  local ok, err = pcall(function()
    local general, alternative = "qiao_heg__wei002", "qiao_heg__jin009"
    lu.assertTrue(table.contains(LtkUI:getSameGenerals(general), alternative))
    client:notifyUI("CustomDialog", {
      component = { model = { prop = { extraData = { locked = true, pairing = { [general] = {} } } } } },
    })
    lu.assertFalse(table.contains(LtkUI:getSameGenerals(general), alternative))
    client:notifyUI("CustomDialog", { component = { model = { prop = {
      extraData = { locked = true, pairing = { [general] = {}, [alternative] = {} } },
    } } } })
    lu.assertTrue(table.contains(LtkUI:getSameGenerals(general), alternative))
  end)
  ClientInstance = prior
  assert(ok, err)
end

local function startHumanVsAI(humanCount, robotCount, noReply, compensation)
  local defaults, luckPrompts = {}, {}
  local count = humanCount + robotCount
  local ids = {}
  for id = 1, count do table.insert(ids, id) end
  local backend = FkTest.createFakeRoom(ids)
  for id = count + 1, 8 do ClientInstance:removePlayer({ id }) end
  for id = 1, count do
    local player = backend:getPlayers():at(id - 1)
    if id > 8 then ClientInstance:addPlayer({ player:getId(), player:getScreenName(), player:getAvatar(), true, 0 }) end
    if id > humanCount then player:setState(fk.Player_Robot) end
  end

  local room = support.createRoom {
    mode = Modes.humanVsAI, backend = backend, realSelection = true,
    settings = { luckTime = 5, _mode = {
      qiao_offer_count = 2, generalTimeout = 1, [FaqRules.seatLuckSetting] = compensation,
    } },
    configure = function(current)
      local notify = current.notifyMoveFocus
      function current:notifyMoveFocus(players, command, timeout)
        local req = self.current_request
        if command == "AskForGeneral" and req and req.command == "CustomDialog" then
          for _, player in ipairs(req.players) do
            local prop = req.data[player.id].component.model.prop
            lu.assertTrue(prop.prompt:startsWith("#QiaoChooseLockedKingdomNoWild:::"))
            lu.assertEquals(#prop.generals, 2)
            for _, name in ipairs(prop.generals) do lu.assertNil(Hermit.code(name)) end
            defaults[player.id] = req.default_reply[player.id]
            if not noReply and player.serverplayer:getState() ~= fk.Player_Robot then
              FkTest.setNextReplies(player, { req.default_reply[player.id] })
            end
          end
        elseif command == "AskForLuckCard" then
          for _, player in ipairs(req.players) do
            luckPrompts[player.seat] = req.data[player.id][2]
          end
        end
        return notify(self, players, command, timeout)
      end
    end,
  }
  local clans = {}
  for _, player in ipairs(room.players) do
    local assigned = player:getMark("__heg_init_kingdom")
    lu.assertTrue(Ban.isKnown(assigned))
    local main, deputy = PairHp.actual_main(player), PairHp.actual_deputy(player)
    lu.assertTrue(Selection.canPair(room, main, deputy, assigned, player))
    if noReply and player.serverplayer:getState() ~= fk.Player_Robot then
      lu.assertEquals({ main, deputy }, defaults[player.id])
    end
    lu.assertEquals(player.kingdom, "unknown")
    lu.assertFalse(player:hasSkill("m_feiyang", true))
    lu.assertFalse(player:hasSkill("m_bahu", true))
    lu.assertEquals(player:getHandcardNum(), 4)
    local clan = clans[assigned] or { humans = 0, robots = 0 }
    local kind = player.serverplayer:getState() == fk.Player_Robot and "robots" or "humans"
    clan[kind] = clan[kind] + 1
    clans[assigned] = clan
  end
  local humans, robots = {}, {}
  for _, clan in pairs(clans) do
    lu.assertTrue(clan.humans == 0 or clan.robots == 0)
    if clan.humans > 0 then table.insert(humans, clan.humans) end
    if clan.robots > 0 then table.insert(robots, clan.robots) end
  end
  table.sort(humans)
  table.sort(robots)
  lu.assertEquals(#room:getBanner("all_kingdoms"), #humans + #robots)
  return room, humans, robots, luckPrompts
end

function Testlocked_factions:testHumanVsAISeatLuck()
  local _, _, _, prompts = startHumanVsAI(7, 1, false, FaqRules.seatLuckCard)
  lu.assertEquals(prompts, { [7] = "#AskForLuckCard:::1", [8] = "#AskForLuckCard:::1" })
end

function Testlocked_factions:testFarmerDianhou()
  local room = startRoom(3, nil, { generalTimeout = 1, [Locked.dianhouKey] = true }, nil, true, Modes.landlord)
  FkTest.runInRoom(function()
    room.logic:trigger(fk.GameStart, room.players[1], {})
    for _, player in ipairs(room.players) do
      lu.assertEquals(player:getMark(Dianhou.mark), player.seat == 1 and 0 or 1)
      lu.assertEquals(player:hasSkill(Dianhou.skill), player.seat ~= 1)
    end
  end)
end

function Testlocked_factions:testHumanVsAISeatDianhou()
  local room, _, _, prompts = startHumanVsAI(4, 4, false, FaqRules.seatDianhou)
  lu.assertEquals(prompts, {})
  FkTest.runInRoom(function()
    room.logic:trigger(fk.GameStart, room.players[1], {})
    for _, player in ipairs(room.players) do
      lu.assertEquals(player:getMark(Dianhou.mark), player.seat >= 7 and 1 or 0)
    end
  end)
end

function Testlocked_factions:testLandlordTwoSlotsSkipAllHermitsOnTimeout()
  local room = startRoom(3, nil, { qiao_offer_count = 2, generalTimeout = 1,
      [Locked.extraOffersKey] = false, [Locked.extraSkillKey] = true },
    nil, nil, Modes.landlord, true)
  lu.assertEquals(room.players[1]:getMark(Locked.extraSkillKey), 0)
end

function Testlocked_factions:testTwoVsTwoTwoSlotsSkipAllHermitsOnTimeout()
  startRoom(4, nil, { qiao_offer_count = 2, generalTimeout = 1 }, nil, nil, Modes.twoVsTwo, true)
end

function Testlocked_factions:testHumanVsAITwoSlotsSkipAllHermitsOnTimeout()
  startHumanVsAI(2, 2, true)
end

function Testlocked_factions:testHumanVsAIEqualFactionsExceedNormalCapWithoutTurningWild()
  local room, humans, robots, prompts = startHumanVsAI(5, 5)
  lu.assertEquals(prompts, {})
  lu.assertEquals(humans, { 5 })
  lu.assertEquals(robots, { 5 })
  lu.assertTrue(room:getBanner("qiao_wild_generals_banned"))
  for _, name in ipairs(room.general_pile) do
    lu.assertNotEquals(Fk.generals[name].kingdom, "wild")
  end
  FkTest.runInRoom(function()
    local hidden = room.players[#room.players]
    for i = 1, #room.players - 1 do
      local p = room.players[i]
      p:revealGeneral(true, true)
      lu.assertEquals(p.kingdom, p:getMark("__heg_init_kingdom"))
    end
    local ally = table.find(room.players, function(p) return p ~= hidden and p.kingdom == hidden:getMark("__heg_init_kingdom") end)
    lu.assertTrue(H.compareExpectedKingdomWith(hidden, ally))
    hidden:revealGeneral(false, true)
    lu.assertEquals(hidden.kingdom, hidden:getMark("__heg_init_kingdom"))
  end)
end

function Testlocked_factions:testFourPlayerNormalGameReportsWildExclusiveGeneralBan()
  local ids = { 1, 2, 3, 4 }
  for id = 5, 8 do ClientInstance:removePlayer({ id }) end
  local logs = {}
  local room = support.createRoom {
    mode = Modes.collection,
    backend = FkTest.createFakeRoom(ids),
    realSelection = true,
    settings = {
      qiao_wild_count = 4,
      _mode = { generalTimeout = 1 },
    },
    configure = function(current)
      local sendLog = current.sendLog
      function current:sendLog(log, ...)
        table.insert(logs, log)
        return sendLog(self, log, ...)
      end
    end,
  }
  local banLog = table.find(logs, function(entry)
    return entry.type == "#QiaoFactionBan" or entry.type == "#QiaoFactionBanNoWild"
  end)
  lu.assertNotNil(banLog)
  lu.assertEquals(banLog.type, "#QiaoFactionBanNoWild")
  lu.assertTrue(room:getBanner("qiao_wild_generals_banned"))
  lu.assertTrue(Selection.prompt(room):startsWith("#QiaoChooseGeneralsBansNoWild:::"))
  for _, name in ipairs(room.general_pile) do
    lu.assertNotEquals(Fk.generals[name].kingdom, "wild")
  end
  for _, player in ipairs(room.players) do
    lu.assertNotEquals(Fk.generals[player:getMark("__heg_general")].kingdom, "wild")
    lu.assertNotEquals(Fk.generals[player:getMark("__heg_deputy")].kingdom, "wild")
  end
end

function Testlocked_factions:testHumanVsAIKeepsSingleExtraRobotTogether()
  local _, humans, robots = startHumanVsAI(2, 3)
  lu.assertEquals(humans, { 2 })
  lu.assertEquals(robots, { 3 })
end

function Testlocked_factions:testHumanVsAISplitsMoreNumerousHumans()
  local _, humans, robots = startHumanVsAI(2, 1)
  lu.assertEquals(humans, { 1, 1 })
  lu.assertEquals(robots, { 1 })
end

function Testlocked_factions:testHumanVsAISplitsMoreNumerousRobots()
  local room, humans, robots = startHumanVsAI(2, 5)
  local bots = table.filter(room.players, function(p) return p.serverplayer:getState() == fk.Player_Robot end)
  local robot, other = bots[1], bots[2]
  local human = table.find(room.players, function(p) return not table.contains(bots, p) end)
  lu.assertEquals(Hidden.side(robot.ai, other), "unknown")
  human.serverplayer:setState(fk.Player_Trust)
  lu.assertEquals(Hidden.side(robot.ai, human), "enemy")
  other.serverplayer:setState(fk.Player_Online)
  lu.assertEquals(Hidden.side(robot.ai, other), "unknown")
  lu.assertEquals(humans, { 2 })
  lu.assertEquals(robots, { 2, 3 })
end

function Testlocked_factions:testHumanVsAIRejectsMissingRobotSide()
  for id = 3, 8 do ClientInstance:removePlayer({ id }) end
  local room, message
  local ok = pcall(support.createRoom, {
    mode = Modes.locked, backend = FkTest.createFakeRoom({ 1, 2 }), realSelection = true,
    settings = { _mode = { [Locked.ruleKey] = Locked.humanVsAI } },
    configure = function(current)
      room = current
      local original = room.sendLog
      function current:sendLog(log, ...)
        if log.type == "#QiaoLockedMissingHumanOrRobot" then message = log end
        return original(self, log, ...)
      end
    end,
  })
  lu.assertFalse(ok)
  lu.assertNotNil(message)
  lu.assertTrue(room.game_finished)
end

return { name = "locked_factions" }
