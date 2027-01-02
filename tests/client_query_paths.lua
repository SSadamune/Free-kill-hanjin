-- 客户端公共查询路径回归：
--   1. 用牌目标策略代理（默认 / 无视距离 / explicit 异势力且 max1）必须通过真实
--      ClientPlayer + ReqPlayCard.setup → selectCard → targetValidity/selectTarget
--      命中，不能只查服务器 candidates。
--   2. 两份同名派生翼从（庐江上甲）必须让客户端按公开 @@ziqiao_retinue_public 与
--      Z.USED_MARK 判定：仅一个持有者时 X=1，每份限一次；服务端 Z.spend 一份后
--      客户端仍可点确认，两份耗尽后禁用。客户端不得读 room tag / general_pile /
--      logic 等私有回退。
--
-- 客户端夹具见 tests/support/client_room.lua：真实 ClientPlayer、独立 mark 表，
-- 公开 mark 由用例显式同步。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local ClientPlayer = require "ltk.client.clientplayer"
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
local ReqPlayCard = require "ltk.core.request_type.play_card"
local LtkUI = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local OnlyAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local PromptSkip = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prompt_skip"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local History = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_history"
local HanLord = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_retinues"

local LUJIANG = "ziqiao__retinue_skill_lujiang_shangjia"
local LUJIANG_GENERAL = "ziqiao_test__retinue_lujiang_shangjia"

local function room() return FkTest.room end
local function run(fn) FkTest.runInRoom(fn) end

local function give(player, name, suit, number)
  local card
  run(function()
    card = room():printCard(name, suit, number)
    room():obtainCard(player, card, false, fk.ReasonJustMove)
  end)
  return card
end

local function setup()
  Fk.currentResponsePattern = nil
  local server = support.initZiqiaoRoom()
  run(function()
    skill_test.installBlankGenerals(server,
      { "wei", "wei", "shu", "shu", "shu", "wu", "qun", "han" })
    for _, player in ipairs(server.players) do
      local ids = player:getCardIds("he")
      if #ids > 0 then room():throwCard(ids, "test", player, player) end
    end
    server.current = server.players[1]
    server.players[1].phase = Player.Play
  end)
  return server
end

Testziqiao_client_query_paths = {
  setup = setup,
  tearDown = function()
    Fk.currentResponsePattern = nil
    support.clearRoom()
  end,
}

function Testziqiao_client_query_paths:testGuestProfileAvatarChatNames()
  -- AvatarChatBox 用头像 ID 查译名，和是否有客籍、是否已实装无关。
  lu.assertEquals(Fk:translate("ziqiao_guest__han021"), "客曹节")
  lu.assertEquals(Fk:translate("ziqiao_heg__han021"), "曹节")
  lu.assertEquals(Fk:translate("ziqiao_guest__han014"), "客朱儁")
  lu.assertEquals(Fk:translate("ziqiao_guest__qun022b"), "客郭氾")
  lu.assertEquals(Fk:translate("ziqiao_guest__han059"), "客董扶")
  lu.assertEquals(Fk:translate("other_guest__han021"), "other_guest__han021")
end

function Testziqiao_client_query_paths:testProfileAvatarsUseRegisteredGeneralIds()
  for id, name in pairs({ ziqiao_heg__ys003 = "李意其", ziqiao_heg__han059 = "董扶", ziqiao_heg__wu100 = "吴范" }) do
    lu.assertEquals(LtkUI:getGeneralData(id).extension, "ziqiao_hanjin")
    lu.assertEquals(Fk:translate(id), name)
    lu.assertNotNil(Fk.generals[id])
  end
  local fallback = LtkUI:getGeneralData("diaochan")
  for _, id in ipairs({ "ziqiao__ys003", "ziqiao_heg__ys003/extra", "other__ys003" }) do
    lu.assertEquals(LtkUI:getGeneralData(id), fallback)
  end
end

function Testziqiao_client_query_paths:testGuestProfileAvatarIsOnlyAnImage()
  local normal = LtkUI:getGeneralData("ziqiao_heg__qun234")
  lu.assertEquals(normal.extension, "ziqiao_hanjin")
  lu.assertEquals(normal.package, Fk.generals.ziqiao_heg__qun234.package.name)
  for _, id in ipairs({ "ziqiao_guest__qun234", "ziqiao_guest__han059", "ziqiao_guest__qun022b" }) do
    lu.assertEquals(LtkUI:getGeneralData(id).extension, "ziqiao_hanjin")
    lu.assertNil(Fk.generals[id])
  end
  local fallback = LtkUI:getGeneralData("diaochan")
  lu.assertEquals(LtkUI:getGeneralData("ziqiao_guest__"), fallback)
  lu.assertEquals(LtkUI:getGeneralData("ziqiao_guest__/qun234"), fallback)
  lu.assertEquals(LtkUI:getGeneralData("other_guest__qun234"), fallback)
  lu.assertEquals(LtkUI:getGeneralData("ziqiao_heg__qun234"), normal)
end

function Testziqiao_client_query_paths:testOnlyOwnHiddenGeneralFrontsAreAvailableInEitherPosition()
  client_room.run(room(), function(players)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    local me, other = players[1], players[2]
    me.general, me.deputyGeneral = "anjiang", "anjiang"
    other.general, other.deputyGeneral = "anjiang", "anjiang"
    other:setMark("__heg_general", "ziqiao_heg__jin001")
    other:setMark("__heg_deputy", "ziqiao_heg__jin002")
    local notifications = {}
    function client:notifyUI(command) table.insert(notifications, command) end
    local saved = Self
    Self = me
    local ok, err = pcall(function()
      me:setMark("__heg_general", 0)
      me:setMark("__heg_deputy", 0)
      lu.assertFalse(client:ownHiddenGenerals(me.id))
      client:handleSetPlayerMark { me.id, "__heg_general", "ziqiao_heg__jin001" }
      client:handleSetPlayerMark { me.id, "__heg_deputy", "ziqiao_heg__jin002" }
      client:handleSetPlayerMark { other.id, "__heg_deputy", "ziqiao_heg__jin003" }
      lu.assertEquals(notifications, { "ZiqiaoOwnHiddenGeneralsChanged", "ZiqiaoOwnHiddenGeneralsChanged" })
      lu.assertEquals(client:ownHiddenGenerals(me.id), { "ziqiao_heg__jin001", "ziqiao_heg__jin002" })
      lu.assertFalse(client:ownHiddenGenerals(other.id))
      client.observing = true
      lu.assertFalse(client:ownHiddenGenerals(me.id))
      client.observing, client.replaying = false, true
      lu.assertFalse(client:ownHiddenGenerals(me.id))
      client.replaying = false
      me.general = "ziqiao_heg__jin001"
      lu.assertEquals(client:ownHiddenGenerals(me.id), { false, "ziqiao_heg__jin002" })
      me.general, me.deputyGeneral = "anjiang", "ziqiao_heg__jin002"
      lu.assertEquals(client:ownHiddenGenerals(me.id), { "ziqiao_heg__jin001", false })
      me.general = "ziqiao_heg__jin001"
      lu.assertFalse(client:ownHiddenGenerals(me.id))
    end)
    Self = saved
    if not ok then error(err, 0) end
  end)
end

local function withCardWatermarks(server, fn)
  client_room.run(server, function(players, clientRoom)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    function client:notifyUI() end
    local savedSelf, savedClient, savedRoom = Self, ClientInstance, RoomInstance
    Self, ClientInstance, RoomInstance = players[1], client, nil
    local ok, err = pcall(function()
      local function request(command, pattern, extraData)
        client:setupRequestHandler(Self, command, pattern and { "", pattern, "", true, extraData or {} } or nil)
        client.current_request_handler = clientRoom.current_request_handler
        return client.current_request_handler
      end
      local function watermark(card)
        return LtkUI:getCardProhibitReason(card.id)
      end

      fn(request, watermark, client)
    end)
    Self, ClientInstance, RoomInstance = savedSelf, savedClient, savedRoom
    if not ok then error(err, 0) end
  end)
end

local function targetLabels(player)
  local tips = LtkUI:getTargetTip(player.id)
  return table.map(table.filter(type(tips) == "table" and tips or {}, function(tip) return tip.ziqiaoPreview end),
    function(tip) return tip.content end)
end

function Testziqiao_client_query_paths:testOrderedSkillRolesFollowSelectedTargetsAndRemainPrivate()
  local server = room()
  local player = server.players[1]
  give(player, "ziqiao__jink", Card.Spade, 3)
  withCardWatermarks(server, function(request, _, client)
    local me, first, second, third = table.unpack(client.players, 1, 4)
    for _, p in ipairs({ first, second, third }) do p.gender = General.Male end
    local handler = request("PlayCard")
    handler:selectSkill("ziqiao__skill_qun003_1", { selected = true })
    handler:update("Photo", first.id, "click", { selected = true })
    handler:update("Photo", second.id, "click", { selected = true })
    lu.assertEquals(handler.selected_targets, { first.id, second.id })
    lu.assertEquals(targetLabels(first), { "先出杀" })
    lu.assertEquals(targetLabels(second), { "后出杀" })
    lu.assertEquals(targetLabels(third), {})
    handler:update("Photo", first.id, "click", { selected = false })
    lu.assertEquals(targetLabels(first), {})
    lu.assertEquals(targetLabels(second), { "先出杀" })
    handler:update("Photo", third.id, "click", { selected = true })
    lu.assertEquals(targetLabels(third), { "后出杀" })

    client.observing = true
    lu.assertEquals(targetLabels(third), {})
    client.observing, client.replaying = false, true
    lu.assertEquals(targetLabels(third), {})
    client.replaying = false

    handler = request("PlayCard")
    handler:selectSkill("ziqiao__skill_han051_1", { selected = true })
    handler:update("Photo", first.id, "click", { selected = true })
    lu.assertEquals(targetLabels(first), { "选项一出杀" })
    lu.assertEquals(targetLabels(second), {})
    handler:update("Photo", second.id, "click", { selected = true })
    lu.assertEquals(handler.selected_targets, { first.id, second.id })
    lu.assertEquals(targetLabels(second), { "选项二出杀" })

    handler:update("Photo", first.id, "click", { selected = false })
    lu.assertEquals(targetLabels(first), {})
    lu.assertEquals(targetLabels(second), { "选项一出杀" })
    handler:update("Photo", me.id, "click", { selected = true })
    lu.assertEquals(handler.selected_targets, { second.id, me.id })
    lu.assertEquals(targetLabels(me), { "选项二出杀" })

    handler:_finish()
    lu.assertEquals(targetLabels(second), {})
    lu.assertEquals(targetLabels(me), {})

    handler = request("PlayCard")
    handler:selectSkill("ziqiao__skill_jin003_2", { selected = true })
    for _, target in ipairs({ first, second }) do
      if #handler.selected_targets < 2 and not table.contains(handler.selected_targets, target.id) then
        handler:update("Photo", target.id, "click", { selected = true })
      end
    end
    lu.assertEquals(#handler.selected_targets, 2)
    local slashUser, slashVictim = table.unpack(handler.selected_targets)
    lu.assertEquals(targetLabels(client:getPlayerById(slashUser)), { "使用杀" })
    lu.assertEquals(targetLabels(client:getPlayerById(slashVictim)), { "被杀" })
  end)
end

function Testziqiao_client_query_paths:testFightTogetherPreviewsGroupsWithoutSelectingExtraTargets()
  local server = room()
  local card = give(server.players[1], "ziqiao__fight_together", Card.Club, 12)
  withCardWatermarks(server, function(request, _, client)
    local handler = request("PlayCard")
    local small, big, other = client.players[2], client.players[3], client.players[4]
    local function hasTip(player, key)
      return table.find(LtkUI:getTargetTip(player.id), function(t) return t.content == key end) ~= nil
    end
    handler:update("CardItem", card.id, "click", { selected = true })
    lu.assertTrue(hasTip(big, "big_kingdom"))
    lu.assertTrue(hasTip(small, "small_kingdom"))
    other.chained = true
    handler:update("Photo", big.id, "click", { selected = true })
    lu.assertEquals(handler.selected_targets, { big.id })
    lu.assertTrue(hasTip(big, "chained"))
    lu.assertTrue(hasTip(other, "draw1"))
    lu.assertFalse(hasTip(small, "chained"))
    handler:update("Photo", big.id, "click", { selected = false })
    lu.assertTrue(hasTip(other, "big_kingdom"))
    handler:_finish()
  end)
end

function Testziqiao_client_query_paths:testOtherCardTargetTipsThroughPlayCard()
  local server = room()
  local feast = give(server.players[1], "ziqiao__alliance_feast", Card.Heart, 1)
  local chasing = give(server.players[1], "ziqiao__chasing_near", Card.Club, 12)
  withCardWatermarks(server, function(request, _, client)
    local handler = request("PlayCard")
    local near, first, same = client.players[2], client.players[3], client.players[4]
    handler:update("CardItem", chasing.id, "click", { selected = true })
    local nearTips, farTips = targetLabels(near), targetLabels(first)
    handler:update("CardItem", feast.id, "click", { selected = true })
    handler:update("Photo", first.id, "click", { selected = true })
    lu.assertEquals(handler.selected_targets, { first.id })
    lu.assertEquals({ nearTips, farTips, targetLabels(same), targetLabels(near) }, {
      { "#ziqiao__chasing_near-prey" }, { "#ziqiao__chasing_near-discard" }, { "draw1" }, {},
    })
    handler:_finish()
  end)
end

function Testziqiao_client_query_paths:testLuyiSelectedTargetsHaveNoRoleWatermark()
  local server = room()
  local me, first, second = table.unpack(server.players, 1, 3)
  local card = give(me, "ziqiao__iron_chain", Card.Club, 13)
  give(first, "ziqiao__jink", Card.Heart, 2)
  give(second, "ziqiao__jink", Card.Heart, 3)
  withCardWatermarks(server, function(request, _, client)
    local handler = request("PlayCard")
    handler:selectSkill("ziqiao__skill_jinwu055_1", { selected = true })
    if not table.contains(handler.pendings, card.id) then
      handler:update("CardItem", card.id, "click", { selected = true })
    end
    for _, id in ipairs({ first.id, second.id }) do
      if not table.contains(handler.selected_targets, id) then
        handler:update("Photo", id, "click", { selected = true })
      end
      lu.assertEquals(targetLabels(client:getPlayerById(id)), {})
    end
    lu.assertItemsEquals(handler.selected_targets, { first.id, second.id })
    lu.assertTrue(handler:feasible())
  end)
end

function Testziqiao_client_query_paths:testFengxieSelectedTargetsHaveNoRoleWatermark()
  local server = room()
  local me, other = table.unpack(server.players, 1, 2)
  local sword = give(me, "ziqiao__qinggang_sword", Card.Spade, 6)
  local weapon = give(other, "ziqiao__crossbow", Card.Club, 1)
  run(function()
    server:moveCardTo(sword, Card.PlayerEquip, me, fk.ReasonPut, "test", nil, true)
    server:moveCardTo(weapon, Card.PlayerEquip, other, fk.ReasonPut, "test", nil, true)
  end)
  withCardWatermarks(server, function(request, _, client)
    local handler = request("PlayCard")
    handler:selectSkill("ziqiao__skill_jin023_1", { selected = true })
    for _, id in ipairs({ me.id, other.id }) do
      if not table.contains(handler.selected_targets, id) then
        handler:update("Photo", id, "click", { selected = true })
      end
      lu.assertEquals(targetLabels(client:getPlayerById(id)), {})
    end
    lu.assertItemsEquals(handler.selected_targets, { me.id, other.id })
    lu.assertTrue(handler:feasible())
  end)
end

function Testziqiao_client_query_paths:testIronChainLeavesBothTargetsForThePlayerToChoose()
  local server = room()
  local chain = give(server.players[1], "ziqiao__iron_chain", Card.Club, 13)
  withCardWatermarks(server, function(request, _, client)
    local handler = request("PlayCard")
    local me, sixth = client.players[1], client.players[6]
    handler:update("CardItem", chain.id, "click", { selected = true, autoTarget = true })
    lu.assertEquals(handler.selected_targets, {})
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 0, 1 })
    lu.assertFalse(handler:feasible())
    handler:update("Photo", sixth.id, "click", { selected = true, autoTarget = true })
    lu.assertEquals(handler.selected_targets, { sixth.id })
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 0, 0 })
    lu.assertTrue(handler:feasible())
    local photos = handler.scene:getAllItems("Photo")
    lu.assertTrue(photos[me.id].enabled)
    lu.assertFalse(photos[me.id].selected)
    handler:update("Photo", me.id, "click", { selected = true, autoTarget = true })
    lu.assertEquals(handler.selected_targets, { sixth.id, me.id })
    lu.assertTrue(handler:feasible())
    lu.assertFalse(photos[client.players[2].id].enabled)
  end)
end

function Testziqiao_client_query_paths:testDimengUpdatesCardHintWhenTheTargetPairChanges()
  local server = room()
  local player = server.players[1]
  local name = "ziqiao__skill_wu014_2"
  run(function() server:handleAddLoseSkills(player, name, nil, false, true) end)
  local cost
  for number = 1, 4 do
    cost = give(player, "ziqiao__jink", Card.Heart, number)
  end
  for index, count in ipairs({ 1, 3, 4, 1 }) do
    for number = 1, count do
      give(server.players[index + 1], "ziqiao__jink", Card.Club, number)
    end
  end

  withCardWatermarks(server, function(request, _, client)
    local handler = request("PlayCard")
    local first, second, third, equal = table.unpack(client.players, 2, 5)
    local function select(target, selected)
      handler:update("Photo", target.id, "click", { selected = selected })
    end
    local function missing(cards, targets)
      lu.assertEquals(handler.change.ziqiaoSelectionMissing, { cards, targets })
    end
    handler:update("SkillButton", name, "click", { selected = true })
    missing(0, 2)
    select(first, true)
    missing(0, 1)
    select(second, true)
    missing(2, 0)
    handler:update("CardItem", cost.id, "click", { selected = true })
    missing(1, 0)
    select(second, false)
    missing(0, 1)
    select(third, true)
    missing(2, 0)
    select(third, false)
    handler:update("CardItem", cost.id, "click", { selected = false })
    select(equal, true)
    missing(0, 0)
    lu.assertEquals(handler.pendings, {})
    lu.assertTrue(handler:feasible())
  end)
end

function Testziqiao_client_query_paths:testCollateralSelectsTheOnlyHolderAndAsksForSlashTarget()
  local server = room()
  local me, holder = table.unpack(server.players, 1, 2)
  local useCard = give(me, "ziqiao__collateral", Card.Club, 12)
  local weapon = give(holder, "ziqiao__qinggang_sword", Card.Spade, 6)
  run(function()
    server:moveCardTo(weapon, Card.PlayerEquip, holder, fk.ReasonPut, "test", nil, true)
  end)
  withCardWatermarks(server, function(request, _, client)
    local handler = request("PlayCard")
    handler:update("CardItem", useCard.id, "click", { selected = true })
    lu.assertEquals(handler.selected_targets, { holder.id })
    lu.assertFalse(handler:feasible())
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 0, 1 })
    local victim = table.find(client.players, function(p)
      return p.id ~= holder.id and handler:targetValidity(p.id)
    end)
    handler:update("Photo", victim.id, "click", { selected = true })
    lu.assertTrue(handler:feasible())
    lu.assertEquals(targetLabels(client.players[2]), { "刀被借" })
    lu.assertEquals(targetLabels(victim), { "人被杀" })
  end)
end

function Testziqiao_client_query_paths:testResponseChoosesAmongMatchingCardsAndAllowsReplacement()
  local server = room()
  local player = server.players[1]
  local peach = give(player, "ziqiao__peach", Card.Heart, 3)
  local first = give(player, "ziqiao__jink", Card.Club, 4)
  local second = give(player, "ziqiao__jink", Card.Diamond, 5)
  withCardWatermarks(server, function(request)
    local handler = request("AskForResponseCard", "jink")
    lu.assertNil(handler.selected_card)
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 1, 0 })
    handler:update("CardItem", first.id, "click", { selected = true })
    lu.assertEquals(handler.selected_card.id, first.id)
    handler:update("CardItem", peach.id, "click", { selected = true })
    lu.assertEquals(handler.selected_card.id, first.id)
    handler:update("CardItem", second.id, "click", { selected = true })
    lu.assertEquals(handler.selected_card.id, second.id)
    lu.assertFalse(handler.scene:getAllItems("CardItem")[first.id].selected)
    handler:update("CardItem", second.id, "click", { selected = false })
    lu.assertFalse(handler:feasible())
  end)
end

function Testziqiao_client_query_paths:testViewAsPromptsForDeclaredMaterialsAndSwitchesSingleMaterial()
  local server = room()
  local player = server.players[1]
  local first = give(player, "ziqiao__jink", Card.Club, 3)
  local second = give(player, "ziqiao__jink", Card.Diamond, 5)
  give(player, "ziqiao__jink", Card.Heart, 7)
  withCardWatermarks(server, function(request)
    local handler = request("PlayCard")
    handler:selectSkill("ziqiao__skill_shu054_1", { selected = true })
    lu.assertEquals(handler.pendings, {})
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 1, 0 })
    handler:update("CardItem", first.id, "click", { selected = true })
    handler:update("CardItem", second.id, "click", { selected = true })
    lu.assertEquals(handler.pendings, { second.id })
    lu.assertFalse(handler.scene:getAllItems("CardItem")[first.id].selected)
    local function chooseTarget()
      if #handler.selected_targets == 0 then
        local target = table.find(handler.room.alive_players, function(p) return handler:targetValidity(p.id) end)
        handler:update("Photo", target.id, "click", { selected = true })
      end
      lu.assertTrue(handler:feasible())
    end
    chooseTarget()

    handler = request("PlayCard")
    handler:selectSkill("ziqiao__skill_wu027_1", { selected = true })
    lu.assertEquals(handler.pendings, {})
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 2, 0 })
    handler:update("CardItem", first.id, "click", { selected = true })
    lu.assertEquals(handler.change.ziqiaoSelectionMissing[1], 1)
    handler:update("CardItem", second.id, "click", { selected = true })
    chooseTarget()
  end)
end

function Testziqiao_client_query_paths:testOnlyAsWatermarksFollowRegisteredPlayUseAndResponseRequests()
  local server = room()
  local player = server.players[1]
  local peach = give(player, "ziqiao__peach", Card.Heart, 3)
  local jink = give(player, "ziqiao__jink", Card.Club, 4)
  local normalJink = give(player, "ziqiao__jink", Card.Club, 5)
  local beforeTuxi
  run(function()
    OnlyAs.addSource(server, { def = "battle_royal", holder = player })
    beforeTuxi = player:getMark(OnlyAs.SOURCE_MARK)
    OnlyAs.addSource(server, { def = "tuxi", holder = player, cards = { peach.id, jink.id } })
  end)

  withCardWatermarks(server, function(request, watermark, client)
    local play = request("PlayCard")
    lu.assertFalse(play:cardValidity(peach.id))
    lu.assertEquals(watermark(peach), "鏖战禁使用")
    lu.assertEquals(watermark(jink), "突袭禁使用")
    lu.assertEquals(watermark(normalJink), "")

    local use = request("AskForUseCard", "jink")
    lu.assertFalse(use:cardValidity(jink.id))
    lu.assertTrue(use:cardValidity(normalJink.id))
    lu.assertEquals(watermark(jink), "突袭禁使用")
    lu.assertEquals(watermark(peach), "")

    local response = request("AskForResponseCard", "jink")
    lu.assertFalse(response:cardValidity(jink.id))
    lu.assertEquals(watermark(jink), "突袭禁打出")
    Self:setMark(OnlyAs.SOURCE_MARK, beforeTuxi)
    lu.assertTrue(response:cardValidity(jink.id))
    lu.assertEquals(watermark(jink), "")

    client.current_request_handler = nil
    lu.assertEquals(watermark(peach), "")
  end)
end

function Testziqiao_client_query_paths:testQuanbianAndTianyiNameTheActualProhibition()
  local server = room()
  local player = server.players[1]
  local deck = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_deck"
  local duel = give(player, "ziqiao__duel", Card.Spade, 5)
  local slash = give(player, "ziqiao__fire__slash", Card.Heart, 6)
  local jink = give(player, "ziqiao__jink", Card.Club, 7)
  run(function()
    deck.banSuit(server, player, Card.Spade)
    server:setPlayerMark(player, "ziqiao_wu012_tianyi_lose-turn", 1)
  end)
  withCardWatermarks(server, function(request, watermark)
    for _, command in ipairs({"PlayCard", "AskForUseCard"}) do
      local handler = request(command, command == "AskForUseCard" and "." or nil)
      lu.assertFalse(handler:cardValidity(duel.id))
      lu.assertFalse(handler:cardValidity(slash.id))
      lu.assertEquals({watermark(duel), watermark(slash), watermark(jink)},
        {"权变禁使用", "天义禁使用", ""})
    end
    request("AskForResponseCard", ".")
    lu.assertEquals({watermark(duel), watermark(slash)}, {"", ""})
    Self:setMark(deck.BAN_SUITS, 0)
    Self:setMark("ziqiao_wu012_tianyi_lose-turn", 0)
    request("PlayCard")
    lu.assertEquals({watermark(duel), watermark(slash)}, {"", ""})
  end)
end

function Testziqiao_client_query_paths:testHandBanWatermarksIdentifyTheSourceForEachRequest()
  local server = room()
  local player = server.players[1]
  local black = give(player, "ziqiao__slash", Card.Spade, 5)
  local red = give(player, "ziqiao__slash", Card.Heart, 6)
  local qianxi = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.shu019_qianxi"
  local boyan = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
  local fuli = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status").fuliSuitMark(Card.Spade)
  run(function()
    qianxi.ensureRule(server)
    server:addSkill("ziqiao__blade_rule")
    server:addSkill("#command_skill")
  end)
  withCardWatermarks(server, function(request, watermark)
    local function check(command, card, label)
      local handler = request(command, command ~= "PlayCard" and "slash" or nil)
      local reason = label and label .. (command == "AskForResponseCard" and "禁打出" or "禁使用") or ""
      lu.assertEquals(handler:cardValidity(card.id), label == nil, command .. " " .. reason)
      lu.assertEquals(watermark(card), reason, command)
    end
    local function checkBan(mark, value, label, allHand, useOnly)
      Self:setMark(mark, value)
      for _, command in ipairs({ "PlayCard", "AskForUseCard", "AskForResponseCard" }) do
        local active = not useOnly or command ~= "AskForResponseCard"
        check(command, black, active and label or nil)
        check(command, red, active and allHand and label or nil)
      end
      Self:setMark(mark, 0)
      check("PlayCard", black)
    end
    checkBan(qianxi.RESTRICTIONS, {{ color = Card.Black, source = server.players[2].id }}, "潜袭")
    checkBan(fuli, 1, "复礼")
    checkBan("ziqiao_blade_bans", {{ suit = Card.Spade, use = 1 }}, "青龙偃月刀", false, true)
    checkBan(boyan.handBan, 1, "驳言", true) -- 旧记录只有封手标记
    Self:setMark(boyan.handBanSource, "ziqiao__skill_wu089_2")
    checkBan(boyan.handBan, 1, "驳言", true)
    Self:setMark(boyan.handBanSource, "ziqiao__skill_wu089_2_zongheng")
    checkBan(boyan.handBan, 1, "驳言·纵横", true)

    -- 军令四的两套禁止效果都能单独命中，遍历顺序不应改变提示。
    local clientRoom = Fk:currentRoom()
    local installed = clientRoom.status_skills
    clientRoom.status_skills = table.simpleClone(installed)
    for _, origin in ipairs({ "ziqiao__quan_rules", "#command_skill" }) do
      local effects = table.filter(installed[ProhibitSkill], function(effect)
        local skeleton = effect:getSkeleton()
        return skeleton and skeleton.name == origin
      end)
      lu.assertEquals(#effects, 1, origin)
      clientRoom.status_skills[ProhibitSkill] = effects
      checkBan("@@command4_effect-turn", 1, "军令四", true)
    end
  end)
end

function Testziqiao_client_query_paths:testDuduanWatermarksFollowPlayerCardNameAndTurn()
  local server = room()
  local player = server.players[1]
  run(function()
    skill_test.installDualGenerals(server, player, {
      main = "ziqiao_heg__shu091", deputy = "ziqiao_test__han_2", kingdom = "shu",
    })
    server:handleUseCardReply(player, FkTest.ReplyUseSkill("ziqiao__skill_shu091_1", {}, {}))
  end)
  local slash = give(player, "ziqiao__slash", Card.Club, 5)
  local fireSlash = give(player, "ziqiao__fire__slash", Card.Diamond, 4)
  local jink = give(player, "ziqiao__jink", Card.Heart, 2)
  withCardWatermarks(server, function(request, watermark, client)
    local play = request("PlayCard")
    lu.assertFalse(play:cardValidity(slash.id))
    lu.assertEquals(watermark(slash), "度断禁使用")
    lu.assertEquals(watermark(fireSlash), "度断禁使用")
    lu.assertEquals(watermark(jink), "")

    local use = request("AskForUseCard", "slash")
    lu.assertFalse(use:cardValidity(fireSlash.id))
    lu.assertEquals(watermark(fireSlash), "度断禁使用")
    lu.assertEquals(watermark(jink), "")

    -- A delegated use checks the actual user's seal, even for the same physical card.
    request("AskForUseCard", "slash", { fix_user = client.players[2].id })
    lu.assertEquals(watermark(slash), "")
    Self:setMark("@ziqiao_duduan-turn", { "slash", "jink" })
    local response = request("AskForResponseCard", "jink")
    lu.assertFalse(response:cardValidity(jink.id))
    lu.assertEquals(watermark(jink), "度断禁打出")
    lu.assertEquals(watermark(slash), "")

    Self:setMark("@ziqiao_duduan-turn", 0)
    lu.assertTrue(response:cardValidity(jink.id))
    lu.assertEquals(watermark(jink), "")
    request("PlayCard")
    lu.assertEquals(watermark(slash), "")
  end)
end

function Testziqiao_client_query_paths:testWeiguWatermarkUsesSuitAndRequestMethod()
  local server = room()
  run(function()
    skill_test.installDualGenerals(server, server.players[1], {
      main = "ziqiao_heg__shuwu081", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
  end)
  local slash = give(server.players[1], "ziqiao__slash", Card.Heart, 5)
  local jink = give(server.players[1], "ziqiao__jink", Card.Club, 2)
  withCardWatermarks(server, function(request, watermark, client)
    Self:setMark("ziqiao_weigu_suits-turn", { Card.Heart, Card.Spade })
    local play = request("PlayCard")
    lu.assertFalse(play:cardValidity(slash.id))
    lu.assertEquals(watermark(slash), "维谷禁使用")
    lu.assertEquals(watermark(jink), "")
    request("AskForUseCard", "slash")
    lu.assertEquals(watermark(slash), "维谷禁使用")
    request("AskForUseCard", "slash", { fix_user = client.players[2].id })
    lu.assertEquals(watermark(slash), "")
    request("AskForResponseCard", "slash")
    lu.assertEquals(watermark(slash), "")
    Self:setMark("ziqiao_weigu_suits-turn", 0)
    request("PlayCard")
    lu.assertEquals(watermark(slash), "")
    lu.assertNil(table.find(client:skillStates(Self.id), function(s) return s.title == "维谷" end))
  end)
end

function Testziqiao_client_query_paths:testDelegatedUseWatermarkFollowsActualProhibitSkill()
  local server = room()
  run(function()
    skill_test.installDualGenerals(server, server.players[1], {
      main = "ziqiao_heg__shu091", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    skill_test.installDualGenerals(server, server.players[2], {
      main = "ziqiao_heg__qun079", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
  end)
  local slash = give(server.players[1], "ziqiao__slash", Card.Club, 5)
  withCardWatermarks(server, function(request, watermark, client)
    local actualUser = client.players[2]
    Self:setMark("@@ziqiao_xizhen-turn", 1)
    actualUser:setMark("@ziqiao_duduan-turn", { "slash" })
    local use = request("AskForUseCard", "slash", { fix_user = actualUser.id })
    lu.assertFalse(use:cardValidity(slash.id))
    lu.assertEquals(watermark(slash), "度断禁使用")

    Self:setMark("@@ziqiao_xizhen-turn", 0)
    Self:setMark("@ziqiao_duduan-turn", { "slash" })
    actualUser:setMark("@ziqiao_duduan-turn", 0)
    actualUser:setMark("@@ziqiao_xizhen-turn", 1)
    lu.assertFalse(use:cardValidity(slash.id))
    lu.assertEquals(watermark(slash), "袭阵禁使用")
    actualUser:setMark("@@ziqiao_xizhen-turn", 0)
    lu.assertEquals(watermark(slash), "")
  end)
end

function Testziqiao_client_query_paths:testPlayerDetailIncludesOwnHiddenSkillsAndFiltersOtherViews()
  client_room.run(room(), function(players)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    local refreshed = false
    function client:notifyUI(command)
      if command == "ZiqiaoPlayerDetailSkillsChanged" then refreshed = true end
    end
    local me, other = players[1], players[2]
    for _, player in ipairs({ me, other }) do
      player.player_skills, player.derivative_skills = {}, {}
      player._fake_skills, player._manually_fake_skills = {}, {}
    end
    me:setMark(Commander.DESCRIPTION_MARK, 0)
    local ownHidden = "ziqiao__skill_wei005_1"
    local acquired = "ziqiao__skill_wei004_1"
    local otherHidden = "ziqiao__skill_wei002_1"
    local public = "ziqiao__skill_wei001_1"
    local function names(player)
      return table.map(client:playerDetailData(player.id).skills, function(entry) return entry.orig_name end)
    end
    local savedSelf, savedClient, savedRoom = Self, ClientInstance, RoomInstance
    Self, ClientInstance, RoomInstance = me, client, nil
    local ok, err = pcall(function()
      local sources = { { key = "ziqiao_heg__shu005", retinues = {}, active = false } }
      client:handleSetPlayerMark { other.id, Commander.DESCRIPTION_MARK, sources }
      lu.assertTrue(refreshed)
      lu.assertEquals(client:playerDetailData(other.id).commanders, sources)
      lu.assertEquals(client:playerDetailData(me.id).commanders, {})
      client:addSkill({ me.id, ownHidden, true })
      -- Rejoin can leave private passive skills only in the fake-skill list.
      table.removeOne(me.player_skills, Fk.skills[ownHidden])
      lu.assertTrue(me:isFakeSkill(ownHidden))
      client:addSkill({ me.id, acquired })
      client:addSkill({ other.id, public })
      client:addSkill({ other.id, public, true })
      client:addSkill({ other.id, otherHidden, true })
      lu.assertItemsEquals(names(me), { acquired, ownHidden })
      lu.assertEquals(names(other), { public })
      client.observing = true
      lu.assertEquals(names(me), { acquired })
      client.observing = false
      Self = other
      lu.assertItemsEquals(names(other), { public, otherHidden })
      lu.assertEquals(names(me), { acquired })
      client.replaying = true
      lu.assertEquals(names(other), { public })
      client.replaying, Self = false, me
      client:loseSkill({ other.id, public, true })
      lu.assertEquals(names(other), { public })
      lu.assertTrue(other:hasShownSkill(public))
      client:loseSkill({ other.id, public })
      lu.assertFalse(other:hasShownSkill(public))
      lu.assertEquals(names(other), {})
      client:loseSkill({ me.id, ownHidden, true })
      client:loseSkill({ me.id, acquired })
      lu.assertEquals(names(me), {})
    end)
    Self, ClientInstance, RoomInstance = savedSelf, savedClient, savedRoom
    if not ok then error(err, 0) end
  end)
end

-- 用原生角色详情入口读取同一张武将牌，预览只能影响这个页面。
local function withDetailClient(fn)
  client_room.run(room(), function(players)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    function client:notifyUI() end
    local savedSelf, savedClient, savedRoom = Self, ClientInstance, RoomInstance
    Self, ClientInstance, RoomInstance = players[1], client, nil
    local ok, err = xpcall(function() fn(client, players[1], players[2]) end, debug.traceback)
    Self, ClientInstance, RoomInstance = savedSelf, savedClient, savedRoom
    if not ok then error(err, 0) end
  end)
end

local function detailByName(client, player)
  local result = {}
  for _, entry in ipairs(client:playerDetailData(player.id).skills) do
    lu.assertNil(result[entry.orig_name], "重复的技能详情 " .. entry.orig_name)
    result[entry.orig_name] = entry
  end
  return result
end

function Testziqiao_client_query_paths:testPlayerDetailPreviewsOppositePositionsAcrossSwap()
  local exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
  local server, owner = room(), room().players[1]
  local duyu, dengai = "ziqiao_heg__jin006", "ziqiao_heg__jin043"
  local pozhu, wuku = "ziqiao__skill_jin006_2", "ziqiao__skill_jin006_3"
  local jixi, ziliang = "ziqiao__skill_jin043_2", "ziqiao__skill_jin043_3"
  run(function()
    skill_test.installDualGenerals(server, owner, { main = duyu, deputy = dengai, kingdom = "jin" })
    server:setPlayerMark(owner, Commander.DESCRIPTION_MARK, 0)
  end)
  local function check(mainOnly, deputyOnly, activeMain, activeDeputy)
    withDetailClient(function(client, me, other)
      local native = LtkUI:getPlayerSkills(me.id)
      local shown = detailByName(client, me)
      lu.assertNotNil(shown[mainOnly], "缺少另一位置的主将技 " .. mainOnly)
      lu.assertEquals(shown[mainOnly].preview_position, "main")
      lu.assertEquals(shown[mainOnly].preview_general, me.deputyGeneral)
      lu.assertEquals(shown[deputyOnly].preview_position, "deputy")
      lu.assertEquals(shown[deputyOnly].preview_general, me.general)
      lu.assertEquals(shown[mainOnly].description, Fk:getDescription(mainOnly))
      lu.assertNil(shown[activeMain].preview_position)
      lu.assertNil(shown[activeDeputy].preview_position)
      lu.assertFalse(me:hasSkill(mainOnly, true, true))
      lu.assertFalse(me:hasSkill(deputyOnly, true, true))
      lu.assertEquals(LtkUI:getPlayerSkills(me.id), native)
      Self = other
      lu.assertEquals(detailByName(client, me)[mainOnly].preview_position, "main")
    end)
  end
  check(jixi, wuku, pozhu, ziliang)
  run(function()
    assert(exchange.exchange(server, { player = owner, isDeputy = false }, { player = owner, isDeputy = true }))
  end)
  lu.assertEquals(owner.general, dengai)
  check(pozhu, ziliang, jixi, wuku)
end

function Testziqiao_client_query_paths:testPlayerDetailPreviewsRespectHiddenPositionsAndAcquiredSkills()
  withDetailClient(function(client, me, other)
    local dengai, jixi, ziliang = "ziqiao_heg__jin043", "ziqiao__skill_jin043_2", "ziqiao__skill_jin043_3"
    me.general, me.deputyGeneral = "anjiang", "anjiang"
    me:setMark("__heg_general", "ziqiao_heg__jin006")
    me:setMark("__heg_deputy", dengai)
    lu.assertNotNil(detailByName(client, me)[jixi])
    Self = other
    lu.assertNil(detailByName(client, me)[jixi])
    Self, client.observing = me, true
    lu.assertNil(detailByName(client, me)[jixi])
    client.observing, client.replaying = false, true
    lu.assertNil(detailByName(client, me)[jixi])
    client.replaying, me.deputyGeneral = false, dengai
    Self = other
    local public = detailByName(client, me)
    lu.assertEquals(public[jixi].preview_position, "main")
    lu.assertNil(public.ziqiao__skill_jin006_3, "只展示明置的副将邓艾，不能泄露暗置杜预")
    Self = me
    me.player_skills, me.derivative_skills, me._fake_skills = {}, {}, {}
    client:addSkill { me.id, jixi }
    lu.assertNil(detailByName(client, me)[jixi].preview_position)
    client:loseSkill { me.id, jixi }
    lu.assertEquals(detailByName(client, me)[jixi].preview_position, "main")
    lu.assertNil(detailByName(client, me)[ziliang], "不能补回当前位置已失去的副将技")
    me.deputyGeneral = "ziqiao_test__jin_2"
    lu.assertNil(detailByName(client, me)[jixi], "换将后不保留原副将预览")
  end)
end

local function pushPolicy(policy)
  local rec
  run(function() rec = C.push(room(), room().players[1], { "ziqiao__slash" }, policy) end)
  return rec
end

local function popPolicy(rec)
  run(function() C.pop(room(), room().players[1], rec) end)
end

--- 建立真实 ClientPlayer 房间并显式同步公开的策略 mark。
local function inClientPolicy(policy, fn)
  local rec = pushPolicy(policy)
  local ok, err = pcall(function()
    local server = room()
    client_room.run(server, function(clients, clientRoom)
      local me = clients[1]
      me.mark[C.POLICY_MARK] = server.players[1]:getMark(C.POLICY_MARK)
      fn(clients, clientRoom, me, server)
    end)
  end)
  popPolicy(rec)
  if not ok then error(err, 0) end
end

local function targetMap(handler, clients)
  local map = {}
  for _, client in ipairs(clients) do
    map[client.id] = handler:targetValidity(client.id) and true or false
  end
  return map
end

-- 真实出牌请求：setup → 点牌 → 目标可用性 / 点目标。
local function playCardHandler(me, cardId)
  local handler = ReqPlayCard:new(me)
  handler:setup()
  lu.assertIs(handler.room, Fk:currentRoom(), "handler 必须绑定当前客户端房间")
  lu.assertTrue(handler:cardValidity(cardId), "实体【杀】应在客户端可点亮")
  handler:selectCard(cardId, { selected = true })
  return handler
end

function Testziqiao_client_query_paths:testClientTargetProxyPoliciesThroughRealPlayCardRequest()
  local card = give(room().players[1], "ziqiao__slash", Card.Spade, 2)

  -- 默认：保留牌面条件，近目标可、远目标不可，自身不可。
  inClientPolicy(C.default(), function(clients, _, me, server)
    local handler = playCardHandler(me, card.id)
    local map = targetMap(handler, clients)
    lu.assertFalse(map[server.players[1].id], "自身不得成为【杀】目标")
    lu.assertTrue(map[server.players[2].id], "距离 1 的默认目标应可用")
    lu.assertFalse(map[server.players[5].id], "距离 4 的远目标在默认策略下不可用")
    handler:_finish()
  end)

  -- bypass_distance：仅取消距离，远目标可。
  inClientPolicy(C.bypassDistance(), function(clients, _, me, server)
    local handler = playCardHandler(me, card.id)
    local map = targetMap(handler, clients)
    lu.assertTrue(map[server.players[2].id])
    lu.assertTrue(map[server.players[5].id], "bypass_distance 下远目标应可用")
    lu.assertFalse(map[server.players[1].id], "bypass_distance 不得放开自身")
    handler:_finish()
  end)

  -- explicit different_kingdom：同势力不可、异势力可，且 max_targets=1。
  local original = ExtraTargets.matchesTarget
  local probeCalls = 0
  ExtraTargets.matchesTarget = function(room_arg, player, card_arg, target, condition)
    probeCalls = probeCalls + 1
    lu.assertIs(room_arg, Fk:currentRoom(), "条件查询必须使用当前客户端房间")
    lu.assertEquals(player.class, ClientPlayer)
    lu.assertEquals(target.class, ClientPlayer)
    return original(room_arg, player, card_arg, target, condition)
  end
  local ok, err = pcall(function()
    inClientPolicy(C.explicit({ different_kingdom = true }), function(clients, _, me, server)
      local handler = playCardHandler(me, card.id)
      local p2, p3, p5 = server.players[2], server.players[3], server.players[5]
      lu.assertEquals(
        { handler:targetValidity(p2.id), handler:targetValidity(p3.id),
          handler:targetValidity(p5.id) },
        { false, true, true },
        "explicit 异势力应排除同势力目标并允许远距离异势力目标")

      handler:selectTarget(p3.id, { selected = true })
      lu.assertFalse(handler:targetValidity(p5.id),
        "max_targets=1 时第二个异势力目标应被拒绝")
      handler:selectTarget(p3.id, { selected = false })
      lu.assertTrue(handler:targetValidity(p5.id),
        "取消已选目标后，另一个异势力目标应重新可选")

      handler:selectTarget(p5.id, { selected = true })
      lu.assertTrue(handler:feasible(), "选中一个异势力目标后确认应可用")
      handler:_finish()
    end)
  end)
  ExtraTargets.matchesTarget = original
  if not ok then error(err, 0) end
  lu.assertTrue(probeCalls > 0, "explicit 策略必须真的走到 ExtraTargets.matchesTarget")
end

local function syncPublicMarks(me, serverPlayer)
  me.mark[R.PUBLIC_MARK] = serverPlayer:getMark(R.PUBLIC_MARK)
  me.mark[Z.USED_MARK] = serverPlayer:getMark(Z.USED_MARK)
end

local function inClientRetinue(server, fn)
  client_room.run(server, function(clients, clientRoom)
    local me = clients[1]
    local serverPlayer = server.players[1]
    lu.assertNil(me.room, "真实 ClientPlayer 不应有 room 字段")
    syncPublicMarks(me, serverPlayer)
    -- 客户端不得退回任何服务端私有字段。
    lu.assertFalse(pcall(function() return clientRoom:getTag("x") end))
    lu.assertFalse(pcall(function() return clientRoom.general_pile end))
    lu.assertFalse(pcall(function() return clientRoom.logic end))
    fn(clients, clientRoom, me, serverPlayer)
  end)
end

-- 真实按钮：技能可用 → 点技能 → 确认可用。
local function assertSkillButtonAndConfirm(me, skillName)
  local handler = ReqPlayCard:new(me)
  handler:setup()
  lu.assertTrue(handler:skillButtonValidity(skillName), "客户端应点亮翼从技能按钮")
  handler:selectSkill(skillName, { selected = true })
  lu.assertTrue(handler:feasible(), "点击翼从技能后进入确认应可用")
  handler:_finish()
end

function Testziqiao_client_query_paths:testClientDerivedRetinueInstancesUsePublicMarks()
  local server = room()
  local p1 = server.players[1]
  give(p1, "ziqiao__jink", Card.Heart, 2)
  give(p1, "ziqiao__jink", Card.Heart, 3)

  local first, second
  run(function()
    first = R.grant(p1, { general = LUJIANG_GENERAL, skill = LUJIANG, position = "main" })
    second = R.grant(p1, { general = LUJIANG_GENERAL, skill = LUJIANG, position = "deputy" })
    lu.assertEquals(R.countForSkill(p1, LUJIANG), 2)
    lu.assertEquals(Z.characterCount(server, LUJIANG), 1, "仅一名角色持有，X=1")
    lu.assertEquals(#p1:getCardIds("h"), 2)
    lu.assertEquals(#p1:getCardIds("e"), 0)
  end)

  -- 两份实例各限一次；初始客户端按公开 mark 看到 2 份、0 次已用。
  inClientRetinue(server, function(_, clientRoom, me)
    lu.assertEquals(R.countForSkill(me, LUJIANG), 2)
    lu.assertEquals(Z.characterCount(clientRoom, LUJIANG), 1)
    lu.assertEquals(Z.publicUsedList(me, LUJIANG), { 0, 0 })
    lu.assertTrue(Z.canUse(me, LUJIANG, 1))
    assertSkillButtonAndConfirm(me, LUJIANG)
  end)

  -- 服务端用正式实例 API 消耗第一份，同步后客户端仍可点确认。
  run(function() Z.spend(p1, first, LUJIANG) end)
  inClientRetinue(server, function(clients, _, me)
    lu.assertEquals(Z.publicUsedList(me, LUJIANG), { 1, 0 })
    lu.assertTrue(Z.canUse(me, LUJIANG, 1), "剩一份实例时客户端应仍可用")
    assertSkillButtonAndConfirm(me, LUJIANG)
  end)

  -- 两份都耗尽后客户端按钮与确认均禁用。
  run(function() Z.spend(p1, second, LUJIANG) end)
  inClientRetinue(server, function(_, _, me)
    lu.assertEquals(Z.publicUsedList(me, LUJIANG), { 1, 1 })
    lu.assertFalse(Z.canUse(me, LUJIANG, 1), "两份实例耗尽后客户端不得再判定可用")
    local skill = assert(Fk.skills[LUJIANG])
    lu.assertFalse(skill:canUse(me), "客户端技能按钮应禁用")

    local handler = ReqPlayCard:new(me)
    handler:setup()
    lu.assertFalse(handler:skillButtonValidity(LUJIANG), "耗尽后必须点亮失败")
    handler:_finish()
  end)
end

function Testziqiao_client_query_paths:testClientScopesCardUseHistoryRefreshToSeat()
  client_room.run(room(), function(players)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    local notices = {}
    local savedClient, savedSelf = ClientInstance, Self
    ClientInstance, Self = client, players[1]
    local baseNotify = client.client.notifyUI
    client.client.notifyUI = function(_, cmd, data) table.insert(notices, { cmd, data }) end
    local function has(cmd, playerId)
      return table.find(notices, function(notice)
        return notice[1] == cmd and (playerId == nil or (notice[2] and notice[2][1] == playerId))
      end) ~= nil
    end
    local function assertMarkRefresh(owner, mark, value, expected)
      notices = {}
      client:handleSetPlayerMark { owner.id, mark, value }
      local seats = {}
      for _, notice in ipairs(notices) do
        lu.assertNotEquals(notice[1], "ZiqiaoSkillStatusChanged")
        if notice[1] == "ZiqiaoSeatStatusChanged" then table.insert(seats, notice[2][1]) end
      end
      lu.assertItemsEquals(seats, expected)
    end
    local ok, err = pcall(function()
      client:addCardUseHistory({ players[1].id, "slash", 1 })
      lu.assertTrue(has("ZiqiaoSeatStatusChanged", players[1].id))
      lu.assertFalse(has("ZiqiaoSkillStatusChanged"))
      notices = {}
      client:setCardUseHistory({ players[1].id, "", 0, Player.HistoryTurn })
      lu.assertTrue(has("ZiqiaoSeatStatusChanged", players[1].id))
      lu.assertFalse(has("ZiqiaoSkillStatusChanged"))
      notices = {}
      client:handleSetPlayerMark { players[2].id, History.USE_COUNT, 3 }
      lu.assertTrue(has("ZiqiaoSeatStatusChanged", players[2].id))
      lu.assertFalse(has("ZiqiaoSkillStatusChanged"))
      local owner, partner, nextPartner = players[1], players[2], players[3]
      local zhengyi = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing").zhengyiDelta
      local function slashStatus()
        return table.find(client:skillStates(owner.id), function(entry) return entry.id == "slash_count" end)
      end
      owner.phase = Player.Play
      local usedMark = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wu_history").USED_MARK
      assertMarkRefresh(owner, usedMark, { { type = Card.TypeBasic, suit = Card.Heart } }, { owner.id })
      assertMarkRefresh(owner, usedMark, 0, { owner.id })
      assertMarkRefresh(owner, SP.QINKE_SUITS, { Card.Club }, { owner.id })
      assertMarkRefresh(owner, SP.QINKE_SUITS, 0, { owner.id })
      client:setCardUseHistory({ owner.id, "slash", 0, Player.HistoryPhase })
      assertMarkRefresh(owner, zhengyi, -1, { owner.id })
      lu.assertEquals(slashStatus().valueParts[1], { text = "0", tone = "gain" })
      client:setCardUseHistory({ owner.id, "slash", 1, Player.HistoryPhase })
      assertMarkRefresh(owner, zhengyi, 1, { owner.id })
      lu.assertEquals(slashStatus().valueParts[1], { text = "1", tone = "loss" })
      assertMarkRefresh(owner, zhengyi, 0, { owner.id })
      lu.assertNil(slashStatus())
      local sunChen = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"
      assertMarkRefresh(owner, sunChen.pile, { "ziqiao_heg__wei003" }, { owner.id })
      lu.assertFalse(has("SetPlayerMark", owner.id))
      assertMarkRefresh(owner, sunChen.factions, { "wei" }, { owner.id })
      lu.assertFalse(has("SetPlayerMark", owner.id))
      assertMarkRefresh(owner, sunChen.pile, 0, { owner.id })
      assertMarkRefresh(owner, sunChen.factions, 0, { owner.id })
      assertMarkRefresh(owner, SP.QIMEI_PARTNER, partner.id, { owner.id, partner.id })
      assertMarkRefresh(partner, SP.QIMEI_OWNER, owner.id, { partner.id })
      for _, mark in ipairs({ SP.QIMEI_HAND_DONE, SP.QIMEI_HP_DONE }) do
        assertMarkRefresh(owner, mark, 1, { owner.id, partner.id })
        assertMarkRefresh(owner, mark, 0, { owner.id, partner.id })
      end
      assertMarkRefresh(owner, SP.QIMEI_PARTNER, nextPartner.id, { owner.id, partner.id, nextPartner.id })
      assertMarkRefresh(owner, SP.QIMEI_PARTNER, 0, { owner.id, nextPartner.id })
      assertMarkRefresh(partner, SP.QIMEI_OWNER, 0, { partner.id })
      assertMarkRefresh(owner, SP.KUAIJIAN_MARK, 1, { owner.id })
      assertMarkRefresh(owner, HanLord.USED_TRICKS, { wei = "ziqiao__command_world" }, { owner.id })
      -- 引擎每 200 毫秒重发可见标记。真正的标记写入和只重发显示经过不同入口。
      local nativeMark = "@@ziqiao_test_native_label"
      client:handleSetPlayerMark { owner.id, nativeMark, 1 }
      lu.assertTrue(has("ZiqiaoSkillStatusChanged"))
      client:handleSetPlayerMark { partner.id, "@[ziqiao_ci]", { "ziqiao_heg__jin088" } }
      lu.assertTrue(has("ZiqiaoCiChanged", partner.id))
      notices = {}
      local alive = client.alive_players
      client.alive_players = players
      LtkUI:refreshStatusSkills()
      client.alive_players = alive
      lu.assertTrue(has("SetPlayerMark", owner.id))
      lu.assertTrue(has("ZiqiaoNativeMarkChanged", owner.id))
      lu.assertFalse(has("ZiqiaoSkillStatusChanged"))
      lu.assertFalse(has("ZiqiaoSeatStatusChanged"))
      lu.assertFalse(has("ZiqiaoCiChanged"))
      notices = {}
      client:handleSetPlayerMark { partner.id, "ziqiao__skill_em_jin001_banner", { "ziqiao_heg__jin088" } }
      lu.assertTrue(has("ZiqiaoCiChanged", partner.id))
      notices = {}
      client:handleSetPlayerMark { players[1].id, "@ziqiao_gongqi-turn", 1 }
      lu.assertTrue(has("ZiqiaoSkillStatusChanged"))
      lu.assertFalse(has("ZiqiaoSeatStatusChanged"))
      notices = {}
      client:notifyUI("PropertyUpdate", { players[1].id, "phase", Player.Play })
      lu.assertTrue(has("ZiqiaoSkillStatusChanged"))
      lu.assertFalse(has("ZiqiaoSeatStatusChanged"))
      notices = {}
      client:notifyUI("ChangeSelf", players[1].id)
      local selfStatus = table.find(notices, function(notice)
        return notice[1] == "ZiqiaoSkillStatusChanged"
      end)
      lu.assertNotNil(selfStatus)
      lu.assertTrue(selfStatus[2].viewChanged)
      lu.assertTrue(has("ZiqiaoPlayerDetailSkillsChanged"))
    end)
    client.client.notifyUI = baseNotify
    ClientInstance, Self = savedClient, savedSelf
    if not ok then error(err, 0) end
  end)
end

function Testziqiao_client_query_paths:testPortraitStatusFiltersHiddenSkillsByView()
  client_room.run(room(), function(players, clientRoom)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    local statusSkills = {}
    for class, skills in pairs(clientRoom.status_skills) do statusSkills[class] = table.simpleClone(skills) end
    clientRoom.status_skills = statusSkills
    local me, teammate, outsider = players[1], players[2], players[3]
    me.player_skills, me.derivative_skills, me._fake_skills = {}, {}, {}
    me.hp, me.maxHp = 2, 4
    local notices = {}
    local savedClient, savedSelf, savedRoom = ClientInstance, Self, RoomInstance
    ClientInstance, Self, RoomInstance = client, me, nil
    local baseNotify = client.client.notifyUI
    client.client.notifyUI = function(_, cmd) table.insert(notices, cmd) end
    local function state(player, id)
      return table.find(client:skillStates(player.id), function(entry) return entry.id == id end)
    end
    local ok, err = pcall(function()
      local yingzi = "ziqiao__skill_wu005_1"
      local paoxiao = "ziqiao__skill_shu003_1"
      local tianfu = "ziqiao__skill_shu012_2"
      local dizai = "ziqiao__skill_weihan088_2"
      local jingce = "ziqiao__skill_wei032_1"
      local mashu = "ziqiao__skill_shu006_1"
      local far = players[4]
      local base = me:distanceTo(far)
      lu.assertTrue(base > 1)
      client:addSkill { outsider.id, yingzi }
      client:addSkill { outsider.id, paoxiao }
      client:addSkill { outsider.id, "ziqiao__skill_shu012_2_rule" }
      me:setMark(History.USE_OR_RESPOND_COUNT, 4)
      client:addSkill { me.id, mashu, true }
      lu.assertTrue(me:isFakeSkill(mashu))
      lu.assertFalse(me:hasShownSkill(mashu), "原生纯状态技的假技能不算明置")
      lu.assertEquals(me:distanceTo(far), base, "只有暗置马术时不减距")
      for _, name in ipairs({ yingzi, paoxiao, tianfu, dizai, jingce }) do
        client:addSkill { me.id, name, true }
        lu.assertTrue(me:hasShownSkill(name), "复现原生客户端的暗置假技能通告：" .. name)
      end
      lu.assertNil(state(me, "draw_count"))
      lu.assertNil(state(me, "attack_distance"))
      lu.assertNil(state(me, "hand_limit"))
      lu.assertNil(state(me, "slash_count"))
      lu.assertEquals(state(me, "card_count").value, "4")
      lu.assertStrContains(state(me, "card_count").description, "〖精策〗")
      local deck = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_deck"
      client:addSkill { me.id, deck.QIANBIAN, true }
      me:setMark(deck.USED_SUITS, { Card.Heart })
      lu.assertNil(state(me, deck.BAN_DISPLAY))
      lu.assertEquals(state(me, "card_count").value, "回合4 ♥")
      lu.assertStrContains(state(me, "card_count").description, "〖权变〗")
      local mouduan = "ziqiao__skill_wu003_2"
      local usedMark = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wu_history").USED_MARK
      me.phase = Player.Play
      me:setMark(History.USE_COUNT, 3)
      me:setMark(History.PHASE_USE_COUNT, 2)
      me:setMark(usedMark, {
        { type = Card.TypeBasic, suit = Card.Heart, phase = Player.Play, color = Card.Red },
        { type = Card.TypeBasic, suit = Card.Spade, phase = Player.Start, color = Card.Black },
        { type = Card.TypeBasic, suit = Card.Heart, phase = Player.Play, color = Card.NoColor },
      })
      for _, name in ipairs({ mouduan, "ziqiao__skill_han014_1", "ziqiao__skill_am_qunhan068_2" }) do
        client:addSkill { me.id, name, true }
      end
      lu.assertEquals(state(me, "card_count").value, "回合3(4) 阶段2 基 ♠♥ 手牌♥")
      client:addSkill { me.id, "ziqiao__skill_wu003_1", true }
      client:addSkill { me.id, "ziqiao__skill_jin035_1", true }
      me:setMark(SP.QINKE_SUITS, { Card.Club, Card.Heart, Card.Spade })
      lu.assertEquals(state(me, "card_count").value, "回合3(4) 阶段2 基 ♠♥ 红 含打出♠♥♣ 手牌♥")
      me:setMark(deck.USED_SUITS, { Card.Spade, Card.Heart })
      me:setMark(SP.QINKE_SUITS, { Card.Heart, Card.Spade })
      local merged = state(me, "card_count")
      lu.assertEquals(merged.value, "回合3(4) 阶段2 基 ♠♥ 红")
      for _, name in ipairs({ "谋断", "克己", "勤恪", "权变" }) do
        lu.assertStrContains(merged.description, "〖" .. name .. "〗")
      end
      Self = teammate
      lu.assertNil(state(me, deck.BAN_DISPLAY))
      me:setMark(deck.USED_SUITS, { Card.Heart, Card.Spade, Card.Club })
      me:setMark(deck.BAN_SUITS, { Card.Club, Card.Heart })
      lu.assertEquals(state(me, deck.BAN_DISPLAY).title, "权变禁用")
      lu.assertEquals(state(me, deck.BAN_DISPLAY).value, "♥♣")
      lu.assertEquals(state(me, deck.BAN_DISPLAY).description, "禁止使用的手牌花色：♥♣")
      me:setMark(deck.BAN_SUITS, 0)
      lu.assertNil(state(me, "card_count"))
      Self, client.observing = me, true
      lu.assertNil(state(me, "card_count"))
      client.observing, client.replaying = false, true
      lu.assertNil(state(me, "card_count"))
      client.replaying = false
      client:addSkill { me.id, mouduan }
      Self = teammate
      local public = state(me, "card_count")
      lu.assertEquals(public.title, "用牌")
      lu.assertEquals(public.value, "基 ♠♥")
      lu.assertEquals(#public.tooltipLines, 1)
      lu.assertStrContains(public.description, "〖谋断〗")
      me:setMark(usedMark, {
        { type = Card.TypeEquip, suit = Card.NoSuit }, { type = Card.TypeBasic, suit = Card.NoSuit },
        { type = Card.TypeTrick, suit = Card.NoSuit },
      })
      lu.assertEquals(state(me, "card_count").value, "基锦装")
      client:loseSkill { me.id, mouduan }
      lu.assertNil(state(me, "card_count"))
      Self = me
      lu.assertNil(state(teammate, "ziqiao_dizai_" .. me.id))
      lu.assertNil(state(outsider, "ziqiao_tianfu_status"))
      lu.assertNil(state(outsider, "attack_range"))

      for _, name in ipairs({ yingzi, paoxiao, tianfu, dizai, jingce, mashu }) do
        notices = {}
        client:addSkill { me.id, name }
        lu.assertTrue(table.contains(notices, "ZiqiaoSkillStatusChanged"), name)
      end
      lu.assertEquals(state(me, "draw_count").value, "3")
      lu.assertEquals(state(me, "attack_distance").value, "−1")
      lu.assertEquals(me:distanceTo(far), base - 1, "同名明暗来源并存，公开马术应减距一次")
      client:loseSkill { me.id, mashu }
      lu.assertNil(state(me, "attack_distance"))
      lu.assertEquals(me:distanceTo(far), base)
      client:loseSkill { me.id, mashu, true }
      client:addSkill { me.id, mashu }
      lu.assertEquals(me:distanceTo(far), base - 1)
      lu.assertEquals(state(me, "attack_distance").value, "−1")
      client:loseSkill { me.id, mashu }
      lu.assertEquals(state(me, "hand_limit").value, "4")
      lu.assertStrContains(state(me, "slash_count").description, "咆哮 无视次数")
      Self = teammate
      local visibleCount = state(me, "card_count")
      lu.assertEquals(visibleCount.title, "用牌计数")
      lu.assertEquals(visibleCount.value, "4")
      lu.assertEquals(#visibleCount.tooltipLines, 2)
      lu.assertStrContains(visibleCount.description, "〖精策〗")
      Self = me
      lu.assertEquals(state(teammate, "ziqiao_dizai_" .. me.id).description,
        "每回合限一次，此队列中的角色受到伤害时，此队列的其余角色可以将此伤害转移给自己。")
      lu.assertNotNil(state(outsider, "ziqiao_tianfu_status"))
      lu.assertEquals(state(outsider, "attack_range").value, "3")

      client:loseSkill { me.id, yingzi, true }
      lu.assertEquals(state(me, "draw_count").value, "3", "真实来源仍在，撤回假技能时继续显示")
      notices = {}
      client:loseSkill { me.id, dizai }
      lu.assertTrue(table.contains(notices, "ZiqiaoSkillStatusChanged"))
      lu.assertNil(state(teammate, "ziqiao_dizai_" .. me.id))
      client:loseSkill { me.id, tianfu }
      lu.assertNil(state(outsider, "attack_range"))
    end)
    client.client.notifyUI = baseNotify
    ClientInstance, Self, RoomInstance = savedClient, savedSelf, savedRoom
    if not ok then error(err, 0) end
  end)
end

function Testziqiao_client_query_paths:testCardSelectionPopupsReceiveNativeRequestData()
  client_room.run(room(), function(players)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.settings = { gameMode = "ziqiao_heg_mode" }
    local captured, command
    local baseNotify = client.client.notifyUI
    client.client.notifyUI = function(_, name, data) command, captured = name, data end
    local ok, err = pcall(function()
      client:askForCardChosen({ players[2], {
        card_data = { { "$Hand", { 12, 13 } } }, visible_data = { ["12"] = false },
      }, "$ChooseCard" })
      lu.assertEquals(command, "CustomDialog")
      lu.assertStrContains(captured.component.url, "/ZiqiaoCardSelectionBox.qml")
      local prop = captured.component.prop
      lu.assertEquals(prop.groups, { { "$Hand", { 13, 12 } } })
      lu.assertFalse(prop.visibility["12"])
      lu.assertEquals({ prop.minimum, prop.maximum }, { 1, 1 })

      client:notifyUI("AskForCardsAndChoice", { cards = { 12, 13 }, disabled = { 12 }, min = 1,
        max = 1, choices = { "OK" }, cancel_choices = { "Cancel" } })
      lu.assertEquals(command, "CustomDialog")
      prop = captured.component.prop
      lu.assertEquals(prop.groups, { { "", { 12, 13 } } })
      lu.assertEquals(prop.disabledCards, { 12 })
      lu.assertEquals(prop.cancelChoices, { "Cancel" })
    end)
    client.client.notifyUI = baseNotify
    if not ok then error(err, 0) end
  end)
end

function Testziqiao_client_query_paths:testPromptSkipPublicApiClientOfferStatusAndGameScopeConditionalSkip()
  local server = room()
  local me = server.players[1]
  local WANGLIE = "ziqiao__skill_shu067_1"
  local SKIP_MARK = PromptSkip.markName(WANGLIE)

  run(function()
    skill_test.installDualGenerals(server, me, {
      main = "ziqiao_heg__shu067", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    me.phase = Player.Play
  end)

  -- 1. 客户端 AskForSkillInvoke 下发 ZiqiaoPromptSkipOffer、旁观／回放隔离及头像可点击交互设置标签
  client_room.run(server, function(players)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    client.settings = { gameMode = "ziqiao_heg_mode" }
    local cMe, cOther = players[1], players[2]
    local events = {}
    local savedClient, savedSelf = ClientInstance, Self
    ClientInstance, Self = client, cMe
    local baseNotify = client.client.notifyUI
    client.client.notifyUI = function(_, cmd, data)
      table.insert(events, { cmd = cmd, data = data })
    end

    local ok, err = pcall(function()
      client:notifyUI("AskForSkillInvoke", { WANGLIE, "#ziqiao__skill_shu067_1-invoke:::杀" })
      local offer = table.find(events, function(e) return e.cmd == "ZiqiaoPromptSkipOffer" end)
      lu.assertNotNil(offer)
      lu.assertEquals(offer.data.id, WANGLIE)
      lu.assertEquals(offer.data.label, "不再询问")
      lu.assertFalse(client:promptControls().buttons[WANGLIE])
      lu.assertEquals(offer.data.targetId, cMe.id)

      cMe.phase = Player.Discard
      events = {}
      client:notifyUI("AskForSkillInvoke", { "yinyangfish_skill&", "#yinyangfish_max-ask" })
      local fish = table.find(events, function(e) return e.cmd == "ZiqiaoPromptSkipOffer" end)
      lu.assertEquals(fish.data, { id = "yinyangfish_skill&", label = "手牌未溢出则不再询问", targetId = cMe.id })
      lu.assertNil(PromptSkip.matchInvoke(cMe, "wild_skill&", "#wild_max-ask"))
      lu.assertNil(PromptSkip.matchInvoke(cMe, "yinyangfish_skill&", "#yinyangfish_skill&"))
      cMe.phase = Player.Play

      -- 1b. 暗置预亮陈到经原生客户端 addSkill(fake=true) 路径：即使原生 hasShownSkill 误报 true，
      --     客户端也不得展示「不再询问」，明置后恢复、再次暗置后隐藏。
      cMe:loseSkill(WANGLIE)
      cMe.ziqiaoPublicDetailSkills = {}
      client:addSkill { cMe.id, WANGLIE, true }
      lu.assertTrue(cMe:hasShownSkill(WANGLIE), "应复现锁定引擎把可见假技能加入 player_skills 的原生路径")
      lu.assertFalse(PromptSkip.hasPublicShownSkill(cMe, WANGLIE))
      events = {}
      client:notifyUI("AskForSkillInvoke", { WANGLIE, "#ziqiao__skill_shu067_1-invoke:::杀" })
      local hiddenOffer = table.find(events, function(e) return e.cmd == "ZiqiaoPromptSkipOffer" end)
      lu.assertNotNil(hiddenOffer)
      lu.assertNil(client:promptControls().buttons[WANGLIE])
      lu.assertFalse(hiddenOffer.data, "暗置预亮陈到不得向客户端下发跳过按钮")

      client:loseSkill { cMe.id, WANGLIE, true }
      client:addSkill { cMe.id, WANGLIE }
      lu.assertTrue(PromptSkip.hasPublicShownSkill(cMe, WANGLIE))
      events = {}
      client:notifyUI("AskForSkillInvoke", { WANGLIE, "#ziqiao__skill_shu067_1-invoke:::杀" })
      local revealedOffer = table.find(events, function(e) return e.cmd == "ZiqiaoPromptSkipOffer" end)
      lu.assertNotNil(revealedOffer)
      lu.assertEquals(revealedOffer.data.id, WANGLIE)
      lu.assertEquals(revealedOffer.data.targetId, cMe.id)

      client:loseSkill { cMe.id, WANGLIE }
      client:addSkill { cMe.id, WANGLIE, true }
      events = {}
      client:notifyUI("AskForSkillInvoke", { WANGLIE, "#ziqiao__skill_shu067_1-invoke:::杀" })
      local rehiddenOffer = table.find(events, function(e) return e.cmd == "ZiqiaoPromptSkipOffer" end)
      lu.assertFalse(rehiddenOffer.data)

      -- 恢复明置以继续验证后续取消、旁观及头像标签流程
      client:loseSkill { cMe.id, WANGLIE, true }
      client:addSkill { cMe.id, WANGLIE }

      events = {}
      client:notifyUI("CancelRequest", {})
      local cleared = table.find(events, function(e) return e.cmd == "ZiqiaoPromptSkipOffer" end)
      lu.assertNotNil(cleared)
      lu.assertFalse(cleared.data)

      -- 旁观与回放视角不得展示跳过按钮
      events = {}
      client.observing = true
      client:notifyUI("AskForSkillInvoke", { WANGLIE, "#ziqiao__skill_shu067_1-invoke:::杀" })
      local obsOffer = table.find(events, function(e) return e.cmd == "ZiqiaoPromptSkipOffer" end)
      lu.assertNotNil(obsOffer)
      lu.assertFalse(obsOffer.data)
      lu.assertNil(client:promptControls().buttons[WANGLIE])
      client.observing = false

      events = {}
      client.replaying = true
      client:notifyUI("AskForSkillInvoke", { WANGLIE, "#ziqiao__skill_shu067_1-invoke:::杀" })
      local repOffer = table.find(events, function(e) return e.cmd == "ZiqiaoPromptSkipOffer" end)
      lu.assertNotNil(repOffer)
      lu.assertFalse(repOffer.data)
      client.replaying = false

      -- 收到私密跳过标记：屏蔽原生文字标，触发 ZiqiaoSkillStatusChanged，并只对本人生成「交互设置」
      events = {}
      lu.assertTrue(SkillStatus.watches(SKIP_MARK))
      client:handleSetPlayerMark { cMe.id, SKIP_MARK, 1 }
      client:notifyUI("SetPlayerMark", { cMe.id, SKIP_MARK, 1 })
      lu.assertTrue(table.find(events, function(e) return e.cmd == "ZiqiaoSkillStatusChanged" end) ~= nil)
      lu.assertNil(table.find(events, function(e) return e.cmd == "SetPlayerMark" end),
        "私密跳过标记不得作为普通文字标记透出给原生 UI")

      lu.assertTrue(client:promptControls().buttons[WANGLIE])
      local ownStates = client:skillStates(cMe.id)
      local resumeTag = table.find(ownStates, function(s) return s.id == PromptSkip.SETTINGS end)
      lu.assertNotNil(resumeTag)
      lu.assertEquals(resumeTag.title, "交互设置")
      lu.assertEquals(resumeTag.value, "")
      lu.assertEquals(resumeTag.action, PromptSkip.SETTINGS)
      lu.assertEquals(resumeTag.options, { { id = WANGLIE, label = "往烈 · 不再询问" } })

      local fishId = "yinyangfish_skill&"
      client:handleSetPlayerMark { cMe.id, PromptSkip.markName(fishId), 1 }
      local function settings()
        return table.filter(client:skillStates(cMe.id), function(s) return s.id == PromptSkip.SETTINGS end)
      end
      local both = settings()
      lu.assertEquals(#both, 1)
      lu.assertEquals(#both[1].options, 2)
      local fishOption = table.find(both[1].options, function(o) return o.id == fishId end)
      lu.assertEquals(fishOption.label, "阴阳鱼 · 本局手牌未溢出则不再询问")
      client:handleSetPlayerMark { cMe.id, PromptSkip.markName(fishId), 0 }
      lu.assertEquals(settings()[1].options, resumeTag.options)

      client.observing = true
      lu.assertNil(table.find(client:skillStates(cMe.id), function(s) return s.id == PromptSkip.SETTINGS end))
      client.observing = false
      Self = cOther
      lu.assertNil(table.find(client:skillStates(cMe.id), function(s) return s.id == PromptSkip.SETTINGS end))

      -- 1c. 受控视角切换（模拟钟会经 ChangeSelf 切到陈到视角，再切回自己）
      events = {}
      Self = cMe
      client:notifyUI("ChangeSelf", cMe.id)
      lu.assertNotNil(table.find(events, function(e) return e.cmd == "ZiqiaoSkillStatusChanged" end))
      local controlledTag = table.find(client:skillStates(cMe.id), function(s) return s.id == PromptSkip.SETTINGS end)
      lu.assertNotNil(controlledTag)
      lu.assertEquals(controlledTag.options[1].id, WANGLIE)
      lu.assertEquals(client:promptControls().seat, cMe.id)
      client:handleSetPlayerMark { cMe.id, SKIP_MARK, 0 }
      lu.assertFalse(client:promptControls().buttons[WANGLIE])
      lu.assertEquals(#settings(), 0)
      Self = cOther
      client:notifyUI("ChangeSelf", cOther.id)
      lu.assertNil(table.find(client:skillStates(cMe.id), function(s) return s.id == PromptSkip.SETTINGS end))
    end)

    client.client.notifyUI = baseNotify
    ClientInstance, Self = savedClient, savedSelf
    if not ok then error(err, 0) end
  end)

  -- 2. 公共接口扩展性回归：验证 game 作用域 + 条件跳过（以测试技能隔离验证）
  -- 3. 验证含引擎清理片段的 ID（如 example-turn）跨回合与 clearHistory 保持私密且零 setPlayerMark 广播
  -- 4. 验证回合外角色设置的 phase / turn 偏好在他人阶段末、回合末被静默清理
  local customId = "example-turn"
  local customSkill = "__test_prompt_skip_fish"
  local offTurnPhaseId = "__test_prompt_skip_offturn_phase"
  local offTurnTurnId = "__test_prompt_skip_offturn_turn"
  lu.assertNil(PromptSkip.markName(customId):find("-turn", 1, true), "内部标记名不得包含引擎自动清理片段 -turn")
  lu.assertNil(PromptSkip.markName("example-phase"):find("-phase", 1, true))
  lu.assertNil(PromptSkip.markName("example-round"):find("-round", 1, true))
  lu.assertNotEquals(PromptSkip.markName("a_b"), PromptSkip.markName("a-b"))
  PromptSkip.register({
    id = customId,
    skill_name = customSkill,
    scope = "game",
    skip_label = "未超上限不提示",
    setting_label = "测试 · 未超上限不提示",
    clear_on_hide_skill = false,
    should_skip = function(p)
      return p:getHandcardNum() <= p:getMaxCards()
    end,
  })
  PromptSkip.register({
    id = offTurnPhaseId,
    skill_name = "__test_offturn_phase_skill",
    scope = "phase",
    clear_on_hide_skill = false,
  })
  PromptSkip.register({
    id = offTurnTurnId,
    skill_name = "__test_offturn_turn_skill",
    scope = "turn",
    clear_on_hide_skill = false,
  })
  local okGame, errGame = pcall(function()
    run(function()
      local other = server.players[2]
      local broadcastedSkipMarks = {}
      local origSetMark = server.setPlayerMark
      server.setPlayerMark = function(self, p, name, val)
        if type(name) == "string" and name:startsWith(PromptSkip.MARK_PREFIX) then
          table.insert(broadcastedSkipMarks, { pid = p and p.id, name = name, val = val })
        end
        return origSetMark(self, p, name, val)
      end

      local function enableSkipInActiveInvoke(target, skillName, skipId, viaCallback)
        local origWait = target._splayer.waitForReply
        local askSeen, accepted = false, false
        target._splayer.waitForReply = function(self, timeout)
          askSeen = true
          if viaCallback then
            local callbacks = server.client_callbacks or server.callbacks
            accepted = callbacks[PromptSkip.COMMAND](server, target.id, {
              tostring(target.id), PromptSkip.COMMAND, skipId, "true",
            })
          else
            accepted = PromptSkip.handlePushRequest(server, target.id, {
              tostring(target.id), PromptSkip.COMMAND, skipId, "true",
            })
          end
          return cbor.encode("")
        end
        local okAsk, errAsk = pcall(function()
          lu.assertFalse(server:askToSkillInvoke(target, { skill_name = skillName }))
        end)
        target._splayer.waitForReply = origWait
        if not okAsk then error(errAsk, 0) end
        lu.assertTrue(askSeen)
        lu.assertTrue(accepted)
      end

      local okInner, errInner = pcall(function()
        me.hp = 2
        me.maxHp = 4
        local c1 = server:printCard("ziqiao__jink", Card.Spade, 2)
        server:obtainCard(me, c1, false, fk.ReasonJustMove)
        -- 在真实活跃询问中开启含 -turn 的 game 作用域跳过
        enableSkipInActiveInvoke(me, customSkill, customId, true)
        lu.assertTrue(PromptSkip.isStoredSkipped(me, customId))
        -- 手牌 1 <= 上限 2：askToSkillInvoke 直接被公共接口抑制返回 false，无需客户端回复
        lu.assertFalse(server:askToSkillInvoke(me, { skill_name = customSkill }))

        -- 补牌至手牌 3 > 上限 2：不满足 should_skip，应照常询问并返回玩家确认
        local c2 = server:printCard("ziqiao__jink", Card.Heart, 3)
        local c3 = server:printCard("ziqiao__jink", Card.Club, 4)
        server:obtainCard(me, { c2.id, c3.id }, false, fk.ReasonJustMove)
        FkTest.setNextReplies(me, { "1" })
        lu.assertTrue(server:askToSkillInvoke(me, { skill_name = customSkill }))

        -- 在甲（me）的回合前，回合外角色乙（other）在各自真实活跃询问中设置 phase 与 turn 两种跳过偏好
        enableSkipInActiveInvoke(other, "__test_offturn_phase_skill", offTurnPhaseId, false)
        enableSkipInActiveInvoke(other, "__test_offturn_turn_skill", offTurnTurnId, false)
        lu.assertTrue(PromptSkip.isStoredSkipped(other, offTurnPhaseId))
        lu.assertTrue(PromptSkip.isStoredSkipped(other, offTurnTurnId))

        -- 甲出牌阶段结束：乙的 phase 偏好应立即清零，乙的 turn 偏好与甲的 game 偏好均保留
        local otherTurnKeptAfterPhase, otherPhaseClearedAfterPhase
        local origTrigger = server.logic.trigger
        server.logic.trigger = function(self, ev, target, data, refreshOnly)
          local r1, r2 = origTrigger(self, ev, target, data, refreshOnly)
          if ev == fk.EventPhaseEnd and not refreshOnly and target == me and data and data.phase == Player.Play then
            otherPhaseClearedAfterPhase = not PromptSkip.isStoredSkipped(other, offTurnPhaseId)
            otherTurnKeptAfterPhase = PromptSkip.isStoredSkipped(other, offTurnTurnId)
          end
          return r1, r2
        end

        local turn = GameEvent.Turn:create(TurnData:new(me, "game_rule", { Player.Play }))
        FkTest.setNextReplies(me, { "" })
        local okTurn, errTurn = pcall(function() turn:exec() end)
        server.logic.trigger = origTrigger
        if not okTurn then error(errTurn, 0) end

        lu.assertTrue(otherPhaseClearedAfterPhase, "甲的阶段结束时应同步清理回合外角色乙的 phase 跳过偏好")
        lu.assertTrue(otherTurnKeptAfterPhase, "甲的阶段结束不应提前清理乙的 turn 跳过偏好")
        lu.assertFalse(PromptSkip.isStoredSkipped(other, offTurnTurnId), "甲的回合结束时应清理回合外角色乙的 turn 跳过偏好")

        -- 即使经过完整回合（含 HistoryPhase/HistoryTurn）与 HistoryRound 清理，
        -- id = "example-turn" 的 game 作用域仍必须保留且保持私密零广播
        server:clearHistory(Player.HistoryRound)
        lu.assertTrue(PromptSkip.isStoredSkipped(me, customId))
        lu.assertEquals(#broadcastedSkipMarks, 0, "跳过标记的写入与跨时段清理均不得经 setPlayerMark 全房广播")
        local customMark = PromptSkip.markName(customId)
        lu.assertEquals(cbor.decode(server:serialize(me).players[me.id].mark)[customMark], 1)
        lu.assertNil(cbor.decode(server:serialize(other).players[me.id].mark)[customMark])

        me.phase = Player.NotActive
        local badge = table.find(SkillStatus.forPlayer(me, true), function(s) return s.id == PromptSkip.SETTINGS end)
        lu.assertNotNil(badge, "game 作用域跳过在任意阶段都应可从本人头像点击恢复")
        lu.assertEquals(badge.options, { { id = customId, label = "测试 · 未超上限不提示" } })
        lu.assertEquals(badge.action, PromptSkip.SETTINGS)

        -- 取消勾选发送 PushRequest 解除跳过
        PromptSkip.handlePushRequest(server, me.id, { tostring(me.id), PromptSkip.COMMAND, customId, "false" })
        lu.assertFalse(PromptSkip.isStoredSkipped(me, customId))
        lu.assertNil(table.find(SkillStatus.forPlayer(me, true), function(s) return s.id == PromptSkip.SETTINGS end))
        lu.assertEquals(#broadcastedSkipMarks, 0)
      end)

      server.setPlayerMark = origSetMark
      if not okInner then error(errInner, 0) end
    end)
  end)
  PromptSkip.unregister(customId)
  PromptSkip.unregister(offTurnPhaseId)
  PromptSkip.unregister(offTurnTurnId)
  if not okGame then error(errGame, 0) end
end

function Testziqiao_client_query_paths:testPromptSkipEndEventCleanupPreservesDuringTriggersAndClearsNewAfter()
  local server = room()
  local me, other = server.players[1], server.players[2]

  local phaseExistingId = "__test_prompt_skip_phase_end_existing"
  local phaseNewId = "__test_prompt_skip_phase_end_new"
  local turnExistingId = "__test_prompt_skip_turn_end_existing"
  local turnNewId = "__test_prompt_skip_turn_end_new"

  local skPhaseExistingName = "__test_ziqiao_phase_end_existing_skill"
  local skPhaseNewName = "__test_ziqiao_phase_end_new_skill"
  local skTurnExistingName = "__test_ziqiao_turn_end_existing_skill"
  local skTurnNewName = "__test_ziqiao_turn_end_new_skill"

  local phaseExistingKeptInEnd, phaseExistingInvoked = false, nil
  local phaseNewAskSeen, phaseNewStoredInEnd = false, false
  local turnExistingKeptInEnd, turnExistingInvoked = false, nil
  local turnNewAskSeen, turnNewStoredInEnd = false, false

  local function makeEndTrigger(name, evClass, actor, fn)
    local sk = TriggerSkill:new(name, Skill.NotFrequent)
    sk.event = evClass
    sk.global = true
    sk.priority = 1
    sk.triggerable = function(self, event, target, player, data)
      return player == actor and (evClass ~= fk.EventPhaseEnd or (data and data.phase == Player.Play))
    end
    sk.cost = function(self, event, target, player, data)
      fn(player.room, player)
      return false
    end
    sk.use = Util.DummyFunc
    return sk
  end

  local registeredSkills = {}
  local function installTempSkill(sk)
    Fk.skills[sk.name] = sk
    server.logic:addTriggerSkill(sk)
    table.insert(registeredSkills, sk)
  end

  local function cleanupTempSkills()
    for _, sk in ipairs(registeredSkills) do
      Fk.skills[sk.name] = nil
      table.removeOne(server.logic.skills, sk.name)
      if server.logic.skill_table[sk.event] then
        table.removeOne(server.logic.skill_table[sk.event], sk)
      end
    end
  end

  PromptSkip.register({
    id = phaseExistingId,
    skill_name = skPhaseExistingName,
    scope = "phase",
    clear_on_hide_skill = false,
  })
  PromptSkip.register({
    id = phaseNewId,
    skill_name = skPhaseNewName,
    scope = "phase",
    clear_on_hide_skill = false,
  })
  PromptSkip.register({
    id = turnExistingId,
    skill_name = skTurnExistingName,
    scope = "turn",
    clear_on_hide_skill = false,
  })
  PromptSkip.register({
    id = turnNewId,
    skill_name = skTurnNewName,
    scope = "turn",
    clear_on_hide_skill = false,
  })

  local ok, err = pcall(function()
    run(function()
      local broadcasted = {}
      local origSetMark = server.setPlayerMark
      server.setPlayerMark = function(self, p, name, val)
        if type(name) == "string" and name:startsWith(PromptSkip.MARK_PREFIX) then
          table.insert(broadcasted, { pid = p and p.id, name = name, val = val })
        end
        return origSetMark(self, p, name, val)
      end

      installTempSkill(makeEndTrigger(skPhaseExistingName, fk.EventPhaseEnd, me, function(r, p)
        phaseExistingKeptInEnd = PromptSkip.isStoredSkipped(p, phaseExistingId)
        FkTest.setNextReplies(p, { "1" })
        phaseExistingInvoked = r:askToSkillInvoke(p, { skill_name = skPhaseExistingName })
        FkTest.cleanNextReplies(p)
      end))
      installTempSkill(makeEndTrigger(skPhaseNewName, fk.EventPhaseEnd, me, function(r, p)
        local origWait = p._splayer.waitForReply
        p._splayer.waitForReply = function(self, timeout)
          phaseNewAskSeen = true
          lu.assertTrue(PromptSkip.handlePushRequest(r, p.id, {
            tostring(p.id), PromptSkip.COMMAND, phaseNewId, "true", tostring(p.id),
          }))
          phaseNewStoredInEnd = PromptSkip.isStoredSkipped(p, phaseNewId)
          return cbor.encode("")
        end
        local okAsk, errAsk = pcall(function()
          lu.assertFalse(r:askToSkillInvoke(p, { skill_name = skPhaseNewName }))
        end)
        p._splayer.waitForReply = origWait
        if not okAsk then error(errAsk, 0) end
      end))

      installTempSkill(makeEndTrigger(skTurnExistingName, fk.TurnEnd, other, function(r, p)
        turnExistingKeptInEnd = PromptSkip.isStoredSkipped(p, turnExistingId)
        FkTest.setNextReplies(p, { "1" })
        turnExistingInvoked = r:askToSkillInvoke(p, { skill_name = skTurnExistingName })
        FkTest.cleanNextReplies(p)
      end))
      installTempSkill(makeEndTrigger(skTurnNewName, fk.TurnEnd, other, function(r, p)
        local origWait = p._splayer.waitForReply
        p._splayer.waitForReply = function(self, timeout)
          turnNewAskSeen = true
          lu.assertTrue(PromptSkip.handlePushRequest(r, p.id, {
            tostring(p.id), PromptSkip.COMMAND, turnNewId, "true", tostring(p.id),
          }))
          turnNewStoredInEnd = PromptSkip.isStoredSkipped(p, turnNewId)
          return cbor.encode("")
        end
        local okAsk, errAsk = pcall(function()
          lu.assertFalse(r:askToSkillInvoke(p, { skill_name = skTurnNewName }))
        end)
        p._splayer.waitForReply = origWait
        if not okAsk then error(errAsk, 0) end
      end))

      local okInner, errInner = pcall(function()
        -- 1. 阶段末前预设 phaseExistingId，回合末前由回合外角色预设 turnExistingId
        lu.assertTrue(PromptSkip.setSkipped(server, me, phaseExistingId, true))
        lu.assertTrue(PromptSkip.setSkipped(server, other, turnExistingId, true))

        local phaseExistingClearedAfterPhaseEnd, phaseNewClearedAfterPhaseEnd
        local turnExistingKeptAfterPhaseEnd
        local phaseExistingClearedInNextPhase, phaseNewClearedInNextPhase
        local turnExistingKeptInNextPhase
        local origTrigger = server.logic.trigger
        server.logic.trigger = function(self, ev, target, data, refreshOnly)
          local r1, r2 = origTrigger(self, ev, target, data, refreshOnly)
          if not refreshOnly and target == me and data then
            if ev == fk.EventPhaseEnd and data.phase == Player.Play then
              -- 出牌阶段 EventPhaseEnd 返回后（回合末之前），原有与新设两个阶段偏好必须均已清零
              phaseExistingClearedAfterPhaseEnd = not PromptSkip.isStoredSkipped(me, phaseExistingId)
              phaseNewClearedAfterPhaseEnd = not PromptSkip.isStoredSkipped(me, phaseNewId)
              turnExistingKeptAfterPhaseEnd = PromptSkip.isStoredSkipped(other, turnExistingId)
            elseif ev == fk.EventPhaseStart and data.phase == Player.Discard then
              -- 进入下一阶段（弃牌阶段开始，回合末之前）再次确认阶段偏好未泄露到下一阶段
              phaseExistingClearedInNextPhase = not PromptSkip.isStoredSkipped(me, phaseExistingId)
              phaseNewClearedInNextPhase = not PromptSkip.isStoredSkipped(me, phaseNewId)
              turnExistingKeptInNextPhase = PromptSkip.isStoredSkipped(other, turnExistingId)
            end
          end
          return r1, r2
        end

        local turn = GameEvent.Turn:create(TurnData:new(me, "game_rule", { Player.Play, Player.Discard }))
        FkTest.setNextReplies(me, { "" })
        local okTurn, errTurn = pcall(function() turn:exec() end)
        server.logic.trigger = origTrigger
        if not okTurn then error(errTurn, 0) end

        -- 断言 phase 结束效果：原有偏好仍生效，新设偏好在阶段末已写入且在回合末前（EventPhaseEnd 返回后及进入弃牌阶段时）均已清零
        lu.assertTrue(phaseExistingKeptInEnd, "EventPhaseEnd 技能结算时，原有 phase 跳过偏好必须仍然生效")
        lu.assertFalse(phaseExistingInvoked, "EventPhaseEnd 技能结算时，原有 phase 偏好应抑制询问")
        lu.assertTrue(phaseNewAskSeen)
        lu.assertTrue(phaseNewStoredInEnd, "EventPhaseEnd 技能结算中点击跳过应即时写入")
        lu.assertTrue(phaseExistingClearedAfterPhaseEnd, "出牌阶段 EventPhaseEnd 返回后（回合末前）原有 phase 偏好必须已清零")
        lu.assertTrue(phaseNewClearedAfterPhaseEnd, "出牌阶段 EventPhaseEnd 返回后（回合末前）阶段末新设 phase 偏好必须已清零")
        lu.assertTrue(turnExistingKeptAfterPhaseEnd, "出牌阶段结束不得提前清理 turn 偏好")
        lu.assertTrue(phaseExistingClearedInNextPhase, "进入弃牌阶段时原有 phase 偏好必须保持清零")
        lu.assertTrue(phaseNewClearedInNextPhase, "进入弃牌阶段时阶段末新设 phase 偏好不得延续到下一阶段")
        lu.assertTrue(turnExistingKeptInNextPhase, "进入弃牌阶段时 turn 偏好应继续保留")

        -- 断言 turn 结束效果：原有偏好仍生效，新设偏好在回合末已写入且离开回合后清零
        lu.assertTrue(turnExistingKeptInEnd, "TurnEnd 技能结算时，原有 turn 跳过偏好必须仍然生效")
        lu.assertFalse(turnExistingInvoked, "TurnEnd 技能结算时，原有 turn 偏好应抑制询问")
        lu.assertTrue(turnNewAskSeen)
        lu.assertTrue(turnNewStoredInEnd, "TurnEnd 技能结算中点击跳过应即时写入")
        lu.assertFalse(PromptSkip.isStoredSkipped(other, turnExistingId), "离开回合后原有 turn 偏好应清零")
        lu.assertFalse(PromptSkip.isStoredSkipped(other, turnNewId), "回合末技能中新设的 turn 偏好离开该回合后必须清零")

        lu.assertEquals(#broadcasted, 0, "阶段末与回合末延迟清理不得经 setPlayerMark 公开广播")
      end)

      server.setPlayerMark = origSetMark
      cleanupTempSkills()
      if not okInner then error(errInner, 0) end
    end)
  end)

  PromptSkip.unregister(phaseExistingId)
  PromptSkip.unregister(phaseNewId)
  PromptSkip.unregister(turnExistingId)
  PromptSkip.unregister(turnNewId)
  if not ok then error(err, 0) end
end

function Testziqiao_client_query_paths:testPromptSkipPromptGatedCanSkipUsesActiveRequestContext()
  local server = room()
  local me = server.players[1]
  local gatedId = "__test_prompt_skip_prompt_gated"
  local gatedSkill = "__test_prompt_gated_skill"
  local ALLOW_PROMPT = "#ziqiao_test_skip_only_this_prompt"
  local OTHER_PROMPT = "#ziqiao_test_other_prompt"

  PromptSkip.register({
    id = gatedId,
    skill_name = gatedSkill,
    scope = "phase",
    skip_label = "本阶段不再询问",
    clear_on_hide_skill = false,
    can_skip = function(player, skillName, prompt)
      return player ~= nil and skillName == gatedSkill and prompt == ALLOW_PROMPT
    end,
  })

  local ok, err = pcall(function()
    -- 1. 客户端仅对匹配的提示文本展示跳过按钮
    client_room.run(server, function(players)
      local client = ZiqiaoClient:new(ClientInstance.client)
      client.players = players
      client.settings = { gameMode = "ziqiao_heg_mode" }
      local cMe = players[1]
      local events = {}
      local savedClient, savedSelf = ClientInstance, Self
      ClientInstance, Self = client, cMe
      local baseNotify = client.client.notifyUI
      client.client.notifyUI = function(_, cmd, data)
        table.insert(events, { cmd = cmd, data = data })
      end

      local okC, errC = pcall(function()
        client:notifyUI("AskForSkillInvoke", { gatedSkill, OTHER_PROMPT })
        local otherOffer = table.find(events, function(e) return e.cmd == "ZiqiaoPromptSkipOffer" end)
        lu.assertNotNil(otherOffer)
        lu.assertFalse(otherOffer.data, "不匹配的提示文本不得展示跳过按钮")

        events = {}
        client:notifyUI("AskForSkillInvoke", { gatedSkill, ALLOW_PROMPT })
        local allowOffer = table.find(events, function(e) return e.cmd == "ZiqiaoPromptSkipOffer" end)
        lu.assertNotNil(allowOffer)
        lu.assertEquals(allowOffer.data.id, gatedId)
        lu.assertEquals(allowOffer.data.label, "本阶段不再询问")
        lu.assertEquals(allowOffer.data.targetId, cMe.id)
      end)

      client.client.notifyUI = baseNotify
      ClientInstance, Self = savedClient, savedSelf
      if not okC then error(errC, 0) end
    end)

    -- 2. 服务端在真实 AskForSkillInvoke 请求上下文中复核提示文本：拒绝不匹配项、保存匹配项、跳过同类后续询问
    run(function()
      -- 无活跃询问时，因 prompt 为 nil，拒绝写入
      lu.assertFalse(PromptSkip.handlePushRequest(server, me.id, {
        tostring(me.id), PromptSkip.COMMAND, gatedId, "true", tostring(me.id),
      }))
      lu.assertFalse(PromptSkip.isStoredSkipped(me, gatedId))

      -- 在不匹配提示文本的真实询问中尝试写入：服务端按当前请求 prompt 复核并拒绝
      local rejectedInOtherReq = false
      local origWait = me._splayer.waitForReply
      me._splayer.waitForReply = function(self, timeout)
        rejectedInOtherReq = not PromptSkip.handlePushRequest(server, me.id, {
          tostring(me.id), PromptSkip.COMMAND, gatedId, "true", tostring(me.id),
        })
        return cbor.encode("")
      end
      local ok1, err1 = pcall(function()
        lu.assertFalse(server:askToSkillInvoke(me, { skill_name = gatedSkill, prompt = OTHER_PROMPT }))
      end)
      me._splayer.waitForReply = origWait
      if not ok1 then error(err1, 0) end
      lu.assertTrue(rejectedInOtherReq, "不匹配提示文本的活跃询问中不得保存跳过偏好")
      lu.assertFalse(PromptSkip.isStoredSkipped(me, gatedId))

      -- 在匹配提示文本的真实询问中点击跳过：服务端读取当前请求的真实 prompt 通过校验并写入
      local savedInAllowReq = false
      me._splayer.waitForReply = function(self, timeout)
        savedInAllowReq = PromptSkip.handlePushRequest(server, me.id, {
          tostring(me.id), PromptSkip.COMMAND, gatedId, "true", tostring(me.id),
        })
        return cbor.encode("")
      end
      local ok2, err2 = pcall(function()
        lu.assertFalse(server:askToSkillInvoke(me, { skill_name = gatedSkill, prompt = ALLOW_PROMPT }))
      end)
      me._splayer.waitForReply = origWait
      if not ok2 then error(err2, 0) end
      lu.assertTrue(savedInAllowReq, "匹配提示文本的活跃询问中点击跳过必须保存偏好")
      lu.assertTrue(PromptSkip.isStoredSkipped(me, gatedId))

      -- 本人头像应正常展示交互设置标签，不被 prompt == nil 的 can_skip 误隐藏
      local badge = table.find(SkillStatus.forPlayer(me, true), function(s)
        return s.id == PromptSkip.SETTINGS
      end)
      lu.assertNotNil(badge, "按提示文本写入的跳过偏好仍须在本人头像展示可点击的交互设置标签")
      lu.assertEquals(badge.options[1].id, gatedId)

      -- 后续同类提示文本询问应被直接跳过（不消费队列里的 "1"），不同提示文本的同技能询问照常弹出并消费 "1"
      FkTest.setNextReplies(me, { "1" })
      lu.assertFalse(server:askToSkillInvoke(me, { skill_name = gatedSkill, prompt = ALLOW_PROMPT }),
        "保存后同类提示文本询问必须被跳过")
      lu.assertTrue(server:askToSkillInvoke(me, { skill_name = gatedSkill, prompt = OTHER_PROMPT }),
        "不同提示文本的同技能询问不得被误跳过，且应消费先前保留的回复")
      FkTest.cleanNextReplies(me)

      -- 恢复后同类询问再次正常弹出
      lu.assertTrue(PromptSkip.handlePushRequest(server, me.id, {
        tostring(me.id), PromptSkip.COMMAND, gatedId, "false", tostring(me.id),
      }))
      FkTest.setNextReplies(me, { "1" })
      lu.assertTrue(server:askToSkillInvoke(me, { skill_name = gatedSkill, prompt = ALLOW_PROMPT }))
      FkTest.cleanNextReplies(me)
    end)
  end)

  PromptSkip.unregister(gatedId)
  if not ok then error(err, 0) end
end

return { name = "ziqiao_client_query_paths" }
