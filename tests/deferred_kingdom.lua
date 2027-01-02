-- 延迟确定势力（Issue #2）：模式开关、选将时只记录候选、首次明置时选择，
-- 以及响应效果按全部候选势力判断并在亮将时固定该势力。
local support = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
local Deferred = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom"
local Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"

Testziqiao_deferred_kingdom = {
  setup = function()
    __dofile("../../../tests/support/guest_allegiance_content.lua")
  end,
  tearDown = support.clearRoom,
}

local DUAL_A = "ziqiao_test__guest_dual_1"
local DUAL_B = "ziqiao_test__guest_dual_2"

local function fakeRoom(mode, value)
  return {
    settings = { gameMode = mode, [Deferred.settingKey] = value },
    getSettings = Client.getSettings,
  }
end

local function storeDualFactions(room)
  room:setBanner("all_kingdoms", { "wei", "shu" })
  local map = room:getTag(Guest.key) or {}
  for _, name in ipairs({ DUAL_A, DUAL_B }) do
    map[name] = { name = name, source = "original", kingdoms = { "wei", "shu" } }
  end
  room:setTag(Guest.key, map)
end

local function createRoom(mode, kingdoms)
  local room = support.createRoom {
    mode = mode or "ziqiao_heg_mode",
    realSelection = true,
    blankKingdoms = kingdoms or { "wu", "qun", "han", "jin", "wu", "qun", "han", "jin" },
    settings = { ziqiao_faction_ban_enabled = false },
  }
  storeDualFactions(room)
  return room
end

--- 安装一对双暗将牌，并保留等待确定的候选势力。
local function hiddenPair(room, player)
  fixture.installDualGenerals(room, player, {
    main = DUAL_A, deputy = DUAL_B, kingdom = "wei",
  })
  player:hideGeneral(false)
  player:hideGeneral(true)
  player.role = "hidden"
  room:setPlayerProperty(player, "kingdom", "unknown")
  Deferred.store(room, player, { "wei", "shu" })
end

local function withAskKingdom(reply, fn)
  local original = Selection.askKingdom
  local calls = 0
  Selection.askKingdom = function(_, _, legal)
    calls = calls + 1
    return type(reply) == "function" and reply(legal) or reply
  end
  local ok, err = pcall(fn)
  Selection.askKingdom = original
  if not ok then error(err, 0) end
  return calls
end

local wildGongsun, mengda = "ziqiao_heg__am_qunweiwu035", "ziqiao_heg__weishu079"
local liuxie, mizhao = "ziqiao_heg__han001", "ziqiao__skill_han001_2"

-- 只代答选将回包；开局候选、隐藏身份、明置和技能均由八人原生房间建立。
local function opening(pair, fn, guest, thirdPair)
  local backend = FkTest.createFakeRoom({1,2,3,4,5,6,7,8})
  backend._session_data = json.encode{ziqiao_faction_ban_v1={version=1,winners={"han","jin"},banned={}}}
  local original = Selection.ask
  Selection.ask = function(_, players)
    local replies = {}
    for i,p in ipairs(players) do
      local prefix = i == 2 and "ziqiao_test__qun" or "ziqiao_test__wu"
      replies[p] = i == 1 and pair or i == 3 and thirdPair or i == 4 and {"ziqiao_heg__shu023","ziqiao_test__shu_2"}
        or {prefix .. "_1", prefix .. "_2"}
    end
    return replies
  end
  local started, room = pcall(support.createRoom, {mode=Modes.free, realSelection=true, backend=backend,
    settings={ziqiao_debug_mode=true, ziqiao_guest_replacement=guest == true, ziqiao_defer_kingdom=true,
      ziqiao_faction_ban_enabled=true, ziqiao_kingdom_limit=4}})
  Selection.ask = original
  assert(started, room)
  local ok, err
  FkTest.runInRoom(function()
    ok, err = xpcall(function()
      local p = room.players[1]
      lu.assertEquals({p.general,p.deputyGeneral,p:getMark("__heg_general"),p:getMark("__heg_deputy")},
        {"anjiang","anjiang",pair[1],pair[2]})
      fn(room, p, room.players[2], room.players[3], room.players[4])
    end, debug.traceback)
  end)
  assert(ok, err)
end

function Testziqiao_deferred_kingdom:testGongsunHiddenMainLetsMengdaDeclareShu()
  opening({wildGongsun, mengda}, function(room, p)
    lu.assertEquals({p.role,p.kingdom,Deferred.options(room,p)}, {"wild","unknown",{"wei","shu"}})
    local calls = withAskKingdom(function(legal)
      lu.assertEquals(legal, {"wei","shu"})
      return "shu"
    end, function() p:revealGeneral(true) end)
    lu.assertEquals({calls,p.general,p.deputyGeneral,p.kingdom}, {1,"anjiang",mengda,"shu"})
    p:revealGeneral(false)
    lu.assertEquals(p.kingdom, "wild")
  end)
end

function Testziqiao_deferred_kingdom:testGongsunRespondsToShuJianglueWithMengda()
  opening({wildGongsun, mengda}, function(room, p, _, _, wang)
    wang:revealGeneral(false)
    room:setCurrent(wang)
    wang.phase = Player.Play
    local name, hp, offers = "ziqiao__skill_shu023_1", p.maxHp, 0
    local calls = withAskKingdom("wei", function()
      fixture.withSkillRequests(room,name,{askToChoice=function(_, who, params)
        if who ~= p then return "Cancel" end
        offers = offers + 1
        local choice = "revealDeputy:::" .. mengda
        lu.assertTrue(table.contains(params.choices, choice))
        return choice
      end},function() room:handleUseCardReply(wang,FkTest.ReplyUseSkill(name,{},{})) end)
    end)
    lu.assertEquals({offers,calls,p.general,p.deputyGeneral,p.kingdom,p.maxHp}, {1,0,"anjiang",mengda,"shu",hp+1})
  end)
end

function Testziqiao_deferred_kingdom:testRemovingHiddenGongsunKeepsMengdaDeclarationPending()
  opening({wildGongsun, mengda}, function(room, p)
    local H = require "packages.hegemony.util"
    local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
    lu.assertTrue(Quan.canRemoveOrdinaryPosition(p, false))
    local calls = withAskKingdom("wei", function() H.removeGeneral(p, false) end)
    lu.assertEquals({calls,p.general,p.deputyGeneral,p:getMark("__heg_wild"),p.kingdom,Deferred.options(room,p)},
      {0,"blank_shibing","anjiang",0,"unknown",{"wei","shu"}})
    local asks = withAskKingdom("shu", function() p:revealGeneral(true) end)
    lu.assertEquals({asks,p.deputyGeneral,p.kingdom,p.role}, {1,mengda,"shu","shu"})
    lu.assertNil(Deferred.options(room,p))
  end)
end

local huangquan = "ziqiao_heg__shuwei052"
local function checkActivation(attached, deputy)
  opening({mengda, deputy}, function(room, player, _, _, wang)
    wang:revealGeneral(false)
    room:setCurrent(player)
    player.phase = Player.Play
    local name = "ziqiao__skill_qun013_2"
    local asks, before = {}, wang:getHandcardNum()
    FkTest.setRoomBreakpoint(player, "AskForChoices", function(data)
      if data[6] == "#ZiqiaoChooseKingdom" then table.insert(asks, data[1]) end
      return false
    end)
    if attached then
      require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills").grant(room, mengda, name)
    else
      room:handleAddLoseSkills(player, name, nil, false, true)
    end
    lu.assertEquals({player.kingdom, #asks}, {"unknown", 0})
    local multi = deputy == huangquan
    if multi then FkTest.setNextReplies(player, {{"shu"}}) end
    room:handleUseCardReply(player, FkTest.ReplyUseSkill(name, {}, {}))
    lu.assertEquals(asks, multi and {{"wei","shu"}} or {})
    lu.assertEquals(player.kingdom, multi and "shu" or "wei")
    lu.assertEquals(player.general, attached and mengda or "anjiang")
    lu.assertEquals(wang:getHandcardNum(), before + (multi and 3 or 0))
    lu.assertNil(Deferred.options(room, player))
  end)
end

function Testziqiao_deferred_kingdom:testGrantedXiongyiSelectsFactionBeforeDrawing()
  checkActivation(false, huangquan)
end

function Testziqiao_deferred_kingdom:testCardBoundXiongyiPromptsOnceOnReveal()
  checkActivation(true, huangquan)
end

function Testziqiao_deferred_kingdom:testSingleFactionXiongyiSkipsChoice()
  checkActivation(false, "ziqiao_heg__wei006")
end

function Testziqiao_deferred_kingdom:testChuanxinOnlyAsksAttackerOnActivation()
  opening({mengda, huangquan}, function(room, player, victim)
    local name = "ziqiao__skill_qun024_1"
    room:handleAddLoseSkills(player, name, nil, false, true)
    local accept = false
    local calls = withAskKingdom("shu", function()
      fixture.withSkillRequests(room, name, {
        askToSkillInvoke = function() return accept end,
        askToChoice = function(_, who, params)
          if who == victim then
            lu.assertEquals(player.kingdom, "shu")
            return "change"
          end
          return params.choices[1]
        end,
      }, function()
        local function attack()
          room:useCard { from = player, tos = { victim }, card = Fk:cloneCard("ziqiao__slash") }
        end
        attack()
        lu.assertEquals(player.kingdom, "unknown")
        accept = true
        attack()
      end)
    end)
    lu.assertEquals({calls,player.kingdom,victim.kingdom}, {1,"shu","unknown"})
  end)
end

local function checkNewDeputy(deputy, chuanxin)
  opening({mengda, deputy}, function(room, p, attacker)
    local H = require "packages.hegemony.util"
    local E = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
    local discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
    lu.assertEquals(Deferred.options(room,p), deputy == huangquan and {"wei","shu"} or {"wei"})
    if chuanxin then attacker:revealGeneral(false) end
    local calls = withAskKingdom("wei", function()
      if not chuanxin then return H.removeGeneral(p, true) end
      local name = "ziqiao__skill_qun024_1"
      room:handleAddLoseSkills(attacker, name, nil, false, true)
      fixture.withSkillRequests(room, name, {
        askToSkillInvoke = function() return true end,
        askToChoice = function(_, who, params)
          if who == p then return "change" end
          return params.choices[1]
        end,
      }, function()
        room:useCard { from = attacker, tos = { p }, card = Fk:cloneCard("ziqiao__slash") }
      end)
    end)
    lu.assertEquals(calls, 0)
    lu.assertTrue(E.isSoldier(p.deputyGeneral))
    lu.assertTrue(discard.contains(room, deputy))
    lu.assertEquals({p.general,p.kingdom,Deferred.options(room,p)}, {"anjiang","unknown",{"wei","shu"}})
    local asks = withAskKingdom(function(legal)
      lu.assertEquals(legal, {"wei","shu"})
      return "shu"
    end, function() p:revealGeneral(false) end)
    lu.assertEquals({asks,p.general,p.kingdom}, {1,mengda,"shu"})
    lu.assertNil(Deferred.options(room, p))
  end)
end

function Testziqiao_deferred_kingdom:testHiddenChangeUsesNewPair()
  opening({mengda, "ziqiao_heg__wei006"}, function(room, p)
    lu.assertEquals(Deferred.options(room, p), {"wei"})
    lu.assertTrue(Change.changeTo(room, p, true, huangquan, {hidden=true}))
    lu.assertEquals({p.kingdom,Deferred.options(room,p)}, {"unknown",{"wei","shu"}})
    FkTest.setNextReplies(p, {{"shu"}})
    p:revealGeneral(false)
    lu.assertEquals(p.kingdom, "shu")
  end)
end

function Testziqiao_deferred_kingdom:testRemovingGuojiaRestoresMengdaChoice()
  checkNewDeputy("ziqiao_heg__wei006", false)
end

function Testziqiao_deferred_kingdom:testRemovingHuangquanKeepsMengdaChoice()
  checkNewDeputy(huangquan, false)
end

function Testziqiao_deferred_kingdom:testChuanxinKeepsMengdaChoice()
  checkNewDeputy(huangquan, true)
end

function Testziqiao_deferred_kingdom:testDeathFlipLeavesFirstVanguardForNextLivingReveal()
  opening({mengda, "ziqiao_test__wei_2"}, function(room, victim, first)
    lu.assertFalse(not not room:getTag("TheFirstToShowRewarded"))
    room:killPlayer{who=victim}
    lu.assertEquals({victim.dead,victim.general,victim.kingdom,victim:getMark("@!!vanguard")}, {true,mengda,"wei",0})
    first:revealGeneral(false)
    lu.assertEquals({room:getTag("TheFirstToShowRewarded"),first:getMark("@!!vanguard")}, {first.id,1})
  end)
end

local function mizhaoBeforeDeclaration(pair, choice)
  opening(pair, function(room, owner, recipient, wu)
    lu.assertEquals(Deferred.options(room, owner), {"qun","wei"})
    recipient:revealGeneral(false)
    wu:revealGeneral(false)
    for _, p in ipairs(room.players) do
      local ids = p:getCardIds("he")
      if #ids > 0 then room:moveCardTo(ids,Card.DiscardPile,nil,fk.ReasonJustMove,"test") end
    end
    local first = room:printCard("ziqiao__peach",Card.Heart,1).id
    local second = room:printCard("ziqiao__jink",Card.Heart,2).id
    local spare = room:printCard("ziqiao__jink",Card.Club,3).id
    room:obtainCard(owner, {first,second,spare}, false, fk.ReasonJustMove)
    room:setCurrent(owner)
    owner.phase = Player.Play
    owner:prelightSkill(Fk.skills[mizhao], true)
    -- 即使声明群后只剩吴与自己不同，也必须在明置前一次交足两张。
    local rejected = withAskKingdom(choice, function()
      room:handleUseCardReply(owner, FkTest.ReplyUseSkill(mizhao, {recipient}, {first}))
    end)
    lu.assertEquals({rejected, owner.kingdom, owner:usedSkillTimes(mizhao, Player.HistoryPhase)}, {0, "unknown", 0})
    lu.assertItemsEquals(owner:getCardIds("h"), {first, second, spare})
    local clientRoom = __dofile("../../../tests/support/client_room.lua")
    local reply
    clientRoom.run(room,function(players)
      local client = Fk:getBoardGame(Modes.free).client_klass:new(ClientInstance.client)
      local h = client.request_handlers.PlayCard:new(players[owner.seat])
      h:setup()
      lu.assertTrue(h:skillButtonValidity(mizhao))
      h:selectSkill(mizhao,{selected=true})
      lu.assertEquals(Fk.skills[mizhao]:getMinCardNum(players[owner.seat]), 2)
      h:update("CardItem",first,"click",{selected=true})
      h:update("Photo",recipient.id,"click",{selected=true})
      lu.assertEquals({h.skill_name, h.pendings, Fk.skills[mizhao]:getMinCardNum(h.player)}, {mizhao, {first}, 2})
      lu.assertFalse(h:feasible())
      h:update("CardItem",second,"click",{selected=true})
      lu.assertTrue(h:feasible())
      local notify = ClientInstance.notifyUI
      ClientInstance.notifyUI = function(_,cmd,data) if cmd=="ReplyToServer" then reply=data end end
      local sent, failure = pcall(h.doOKButton, h)
      ClientInstance.notifyUI = notify
      h:_finish()
      assert(sent, failure)
    end)
    lu.assertItemsEquals(reply.card.subcards, {first, second})
    local calls = withAskKingdom(choice, function() room:handleUseCardReply(owner, reply) end)
    lu.assertEquals({calls, owner.kingdom}, {1, choice})
    lu.assertEquals(owner.general, pair[1] == liuxie and liuxie or "anjiang")
    lu.assertEquals(owner.deputyGeneral, pair[2] == liuxie and liuxie or "anjiang")
    lu.assertItemsEquals(recipient:getCardIds("h"), {first, second})
    lu.assertEquals(owner:usedSkillTimes(mizhao, Player.HistoryPhase), 1)
  end, true)
end

function Testziqiao_deferred_kingdom:testMizhaoPaysTwoBeforeDeclaringWei()
  mizhaoBeforeDeclaration({liuxie, "ziqiao_heg__qunwei048"}, "wei")
end

function Testziqiao_deferred_kingdom:testMizhaoWithWildMainPaysTwoBeforeDeclaringQun()
  mizhaoBeforeDeclaration({wildGongsun, liuxie}, "qun")
end

local function checkZeroFactionLimit(name, needsCard)
  opening({"ziqiao_heg__han013", "ziqiao_heg__han050"}, function(room, owner, target)
    room:setCurrent(owner)
    owner.phase = Player.Play
    owner:prelightSkill(Fk.skills[name], true)
    local hand = table.simpleClone(owner:getCardIds("h"))
    lu.assertTrue(#hand > 0 and #hand == target:getHandcardNum())
    local clientRoom = __dofile("../../../tests/support/client_room.lua")
    local function checkLimit(limit)
      lu.assertEquals(Fk.skill_skels[name]:getMaxUseTime(owner, Player.HistoryPhase), limit)
      lu.assertEquals(Fk.skills[name]:canUse(owner), limit > 0)
      clientRoom.run(room, function(players)
        local client = Fk:getBoardGame(Modes.free).client_klass:new(ClientInstance.client)
        local h = client.request_handlers.PlayCard:new(players[owner.seat])
        h:setup()
        lu.assertEquals(h:skillButtonValidity(name), limit > 0)
        h:_finish()
      end)
    end

    -- 手牌与目标均符合要求，场上无人确定势力。即使提交旧回包也不能发动亮将。
    checkLimit(0)
    room:handleUseCardReply(owner, FkTest.ReplyUseSkill(name, {target}, needsCard and {hand[1]} or {}))
    lu.assertEquals({owner.general, owner.deputyGeneral, owner.kingdom}, {"anjiang", "anjiang", "unknown"})
    lu.assertEquals(owner:usedSkillTimes(name, Player.HistoryPhase), 0)
    lu.assertItemsEquals(owner:getCardIds("h"), hand)

    target:revealGeneral(false)
    lu.assertEquals(target.kingdom, "qun")
    checkLimit(1)
  end)
end

function Testziqiao_deferred_kingdom:testFenyueRequiresOneDeclaredFaction()
  checkZeroFactionLimit("ziqiao__skill_han013_1", false)
end

function Testziqiao_deferred_kingdom:testZhuozhiRequiresOneDeclaredFaction()
  checkZeroFactionLimit("ziqiao__skill_han050_1", true)
end

function Testziqiao_deferred_kingdom:testFactionLimitsIgnoreUndeclaredKingdom()
  local room = createRoom()
  local owner = room.players[1]
  local function limits()
    local result = {}
    for _, name in ipairs({"ziqiao__skill_han013_1", "ziqiao__skill_han050_1"}) do
      table.insert(result, Fk.skill_skels[name]:getMaxUseTime(owner, Player.HistoryPhase))
    end
    return result
  end
  local before, after
  FkTest.runInRoom(function()
    hiddenPair(room, owner)
    -- 其余七人分属吴、群、汉、晋。占位魏不计，明置声明蜀后才多一种势力。
    before = limits()
    withAskKingdom("shu", function() owner:revealGeneral(false) end)
    after = limits()
  end)
  lu.assertEquals(before, {4, 4})
  lu.assertEquals(after, {5, 5})
end

function Testziqiao_deferred_kingdom:testModeDefaultsAndFreeSwitch()
  lu.assertTrue(Deferred.enabled(fakeRoom(Modes.collection)))
  lu.assertTrue(Deferred.enabled(fakeRoom(Modes.collection, false)),
    "大合集模式固定开启，不受自由模式关闭配置影响")
  lu.assertTrue(Deferred.enabled(fakeRoom(Modes.free)))
  lu.assertFalse(Deferred.enabled(fakeRoom(Modes.free, false)))
  local room = fakeRoom(Modes.free, false)
  room.settings[Modes.declarationSetting] = Modes.whenNeeded
  lu.assertTrue(Deferred.enabled(room))
  room.settings[Deferred.settingKey] = true
  room.settings[Modes.declarationSetting] = Modes.afterSelection
  lu.assertFalse(Deferred.enabled(room))
  room.settings[Modes.declarationSetting] = Modes.assignedKingdom
  lu.assertFalse(Deferred.enabled(room))
  lu.assertFalse(Deferred.enabled(fakeRoom(Modes.locked)))
  lu.assertFalse(Deferred.enabled(fakeRoom(Modes.landlord)))
  lu.assertFalse(Deferred.enabled(fakeRoom(Modes.humanVsAI)))
  lu.assertFalse(Deferred.enabled(nil))
end

function Testziqiao_deferred_kingdom:testSelectionKeepsEveryLegalFactionWithoutAsking()
  local room = createRoom()
  local player = room.players[1]
  local offers = { [player] = { DUAL_A, DUAL_B } }
  FkTest.setNextReplies(player, { { DUAL_A, DUAL_B } })
  local pairs, kingdoms, fallbacks, options
  local calls = withAskKingdom("shu", function()
    FkTest.runInRoom(function()
      pairs, kingdoms, fallbacks, options = Selection.choose(room, { player }, offers, nil, true)
    end)
  end)
  lu.assertEquals(calls, 0, "延迟模式不得在选将结束时询问势力")
  lu.assertEquals(pairs[player], { DUAL_A, DUAL_B })
  lu.assertEquals(options[player], { "wei", "shu" })
  lu.assertEquals(kingdoms[player], "wei", "占位值取第一项合法势力")
  lu.assertEquals(#fallbacks, 0)
end

function Testziqiao_deferred_kingdom:testNonDeferredSelectionStillAsksImmediately()
  local room = createRoom()
  local player = room.players[1]
  local offers = { [player] = { DUAL_A, DUAL_B } }
  FkTest.setNextReplies(player, { { DUAL_A, DUAL_B }, { "shu" } })
  local kingdoms
  FkTest.runInRoom(function()
    local _, picked = Selection.choose(room, { player }, offers)
    kingdoms = picked
  end)
  lu.assertEquals(kingdoms[player], "shu")
end

function Testziqiao_deferred_kingdom:testFirstRevealAsksAmongLegalFactions()
  local room = createRoom()
  local player = room.players[1]
  local calls
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    calls = withAskKingdom("shu", function()
      player:revealGeneral(false)
    end)
  end)
  lu.assertEquals(calls, 1, "首次明置应询问一次势力")
  lu.assertEquals(player.kingdom, "shu")
  lu.assertEquals(player:getMark("__heg_kingdom"), "shu")
  lu.assertEquals(player:getMark("__heg_init_kingdom"), "shu")
  lu.assertNil(Deferred.options(room, player), "确定后应清除候选")
end

local function changePool(room)
  room.general_pile = {}
  for _, k in ipairs({"wei", "shu"}) do
    for i = 1, 3 do
      local name = "ziqiao_test__" .. k .. "_" .. i
      table.insert(room.general_pile, name)
      table.removeOne(room.disabled_generals, name)
    end
  end
  Guest.ensure(room, room.general_pile)
end

function Testziqiao_deferred_kingdom:testNormalChangeAsksBeforeOfferingThreeGenerals()
  local room = createRoom()
  local player = room.players[1]
  local offered, chosen, stateAtOffer, calls, completed = {}, nil, nil, 0, false
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    changePool(room)
    local ask, askKingdom = room.askToCustomDialog, Selection.askKingdom
    fixture.withSkillRequests(room, "change_general", {
      askToCustomDialog = function(self, who, params)
        local names = params.component.prop.candidates
        offered = table.map(names, function(n) return Fk.generals[n].kingdom end)
        stateAtOffer = {who.kingdom, who.role, who.general, who.deputyGeneral}
        chosen = names[#names]
        FkTest.setNextReplies(who, {{general = chosen}})
        return ask(self, who, params)
      end,
    }, function()
      calls = withAskKingdom(function(legal)
        lu.assertEquals(legal, {"wei", "shu"})
        FkTest.setNextReplies(player, {{"shu"}})
        return askKingdom(room, player, legal)
      end, function() completed = Change.change(room, player, true) end)
    end)
  end)
  lu.assertEquals({calls, offered, completed, player.kingdom},
    {1, {"shu", "shu", "shu"}, true, "shu"})
  lu.assertEquals(stateAtOffer, {"shu", "shu", "anjiang", "anjiang"})
  lu.assertEquals({player.general, player.deputyGeneral}, {"anjiang", chosen})
  lu.assertEquals(player:getMark("__heg_init_kingdom"), "shu")
  lu.assertNil(Deferred.options(room, player))
end

function Testziqiao_deferred_kingdom:testChangePreviewUsesAllPendingFactionsWithoutDeclaring()
  local room = createRoom()
  local player = room.players[1]
  local preview, specified, pending, empty, final
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    changePool(room)
    room.general_pile = {"ziqiao_test__shu_1"}
    preview = Change.candidates(room, player, true)
    specified = Change.candidates(room, player, true, {kingdoms = {"wei"}})
    room.general_pile = {}
    empty = Change.change(room, player, true)
    pending = Deferred.options(room, player)
    final = player.kingdom
  end)
  lu.assertEquals(preview, {"ziqiao_test__shu_1"})
  lu.assertEquals(specified, {})
  lu.assertEquals({empty, pending, final}, {false, {"wei", "shu"}, "unknown"})
end

function Testziqiao_deferred_kingdom:testChangeDeclaresAtCapacityAndStillOffersDepartedFaction()
  local room = createRoom()
  local player = room.players[1]
  local changed, legal, public, roleDuringOffer
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    changePool(room)
    for i = 2, 5 do room:setPlayerProperty(room.players[i], "kingdom", "shu") end
    FkTest.setNextReplies(player, {{"shu"}})
    fixture.withSkillRequests(room, "change_general", {
      askToCustomDialog = function(_, who, params)
        local names = params.component.prop.candidates
        legal = table.map(names, function(n) return Fk.generals[n].kingdom end)
        public, roleDuringOffer = who.kingdom, who.role
        return {general = names[1]}
      end,
    }, function() changed = Change.change(room, player, false) end)
  end)
  lu.assertEquals({changed, legal, public, roleDuringOffer}, {true, {"shu","shu","shu"}, "wild", "wild"})
  lu.assertEquals({player:getMark("__heg_kingdom"), player.deputyGeneral}, {"shu", "anjiang"})
end

function Testziqiao_deferred_kingdom:testHiddenExchangeRejectedAndOrdinaryRemovalDefersFaction()
  local room = createRoom()
  local player = room.players[1]
  local exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
  local heg = require "packages.hegemony.util"
  local result, reason, pending
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    result, reason = exchange.exchange(room, {player=player, isDeputy=false}, {player=player, isDeputy=true})
    pending = Deferred.options(room, player)
    heg.removeGeneral(player, true)
  end)
  lu.assertEquals({result, reason, pending}, {false, "not_revealed", {"wei","shu"}})
  lu.assertTrue(exchange.isSoldier(player.deputyGeneral))
  lu.assertEquals({player.general, player.kingdom}, {"anjiang", "unknown"})
  lu.assertEquals(Deferred.options(room, player), {"wei","shu"})
end

function Testziqiao_deferred_kingdom:testForcedRevealSkipsFactionPrompt()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    local calls = withAskKingdom("wei", function()
      Deferred.revealAs(player, false, "shu")
    end)
    lu.assertEquals(calls, 0, "响应已经指定势力，不再询问")
    lu.assertEquals(player.kingdom, "shu")
    lu.assertEquals(player:getMark("__heg_kingdom"), "shu")
    lu.assertNil(Deferred.options(room, player))
  end)
end

function Testziqiao_deferred_kingdom:testUnrelatedFactionIsNotAValidResponse()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    lu.assertTrue(Deferred.includes(player, "wei"))
    lu.assertTrue(Deferred.includes(player, "shu"))
    lu.assertFalse(Deferred.includes(player, "wu"))
    lu.assertFalse(Deferred.includes(player, "wild"))
  end)
end

function Testziqiao_deferred_kingdom:testHiddenSingleRevealedPositionIsNotAskedAgain()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    local calls = withAskKingdom("wei", function()
      Deferred.revealAs(player, true, "wei")
    end)
    lu.assertEquals(calls, 0)
    lu.assertEquals(player.kingdom, "wei")
    -- 主将再明置时势力已经确定，不重复询问。
    local again = withAskKingdom("shu", function()
      player:revealGeneral(false)
    end)
    lu.assertEquals(again, 0)
    lu.assertEquals(player.kingdom, "wei")
  end)
end

function Testziqiao_deferred_kingdom:testWildMainRevealDoesNotAsk()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    fixture.installDualGenerals(room, player, {
      main = "ziqiao_heg__em_am_wei002_jin009", deputy = DUAL_B, kingdom = "wei",
    })
    player:hideGeneral(false)
    player:hideGeneral(true)
    room:setPlayerProperty(player, "kingdom", "unknown")
    room:setPlayerMark(player, "__heg_wild", 1)
    Deferred.store(room, player, { "wei", "shu" })
    local calls = withAskKingdom("shu", function()
      player:revealGeneral(false)
    end)
    lu.assertEquals(calls, 0, "野心家主将明置即成为野，不询问常规势力")
    lu.assertEquals(player.kingdom, "wild")
    lu.assertNil(Deferred.options(room, player))
  end)
end

function Testziqiao_deferred_kingdom:testChosenFactionCanOverflowIntoWild()
  -- 四名魏势力角色已经明置。主测座位从普通蜀将开始，避免随机开局
  -- 在替换武将牌时先成为野心家，跳过本例要验证的首次势力询问。
  local room = createRoom(nil, { "shu", "wei", "wei", "wei", "wei", "han", "wu", "jin" })
  local player = room.players[1]
  local calls
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    calls = withAskKingdom("wei", function()
      player:revealGeneral(false)
    end)
  end)
  lu.assertEquals(calls, 1)
  lu.assertEquals(player.kingdom, "wild", "确定魏势力后仍按明置人数上限转为野心家")
  lu.assertEquals(player:getMark("__heg_kingdom"), "wei", "占位记录保留本次声明的魏势力")
end

local function checkDeathLog(killed, full)
  local room = createRoom()
  local player = room.players[1]
  local logged, send = {}, room.sendLog
  function room:sendLog(log, ...)
    if log.from == player.id and (log.type == "#KillPlayer" or log.type == "#KillPlayerWithNoKiller") then
      table.insert(logged, {log.type, log.arg, player:getMark("__heg_init_kingdom")})
    end
    return send(self, log, ...)
  end
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    player.role = "wei"
    if full then
      for i = 2, 5 do room:setPlayerProperty(room.players[i], "kingdom", "shu") end
    end
    FkTest.setNextReplies(player, {{"shu"}})
    room:killPlayer {who = player, killer = killed and room.players[2] or nil}
  end)
  room.sendLog = send
  local expected = full and "wild" or "shu"
  lu.assertEquals(logged, {{killed and "#KillPlayer" or "#KillPlayerWithNoKiller", expected, "shu"}})
  lu.assertEquals({player.kingdom, player.role}, {expected, expected})
  lu.assertEquals({player.general, player.deputyGeneral}, {DUAL_A, DUAL_B})
  lu.assertNil(Deferred.options(room, player))
end

function Testziqiao_deferred_kingdom:testDeathFlipAsksDyingPlayerBeforeLogging()
  checkDeathLog(false, false)
end

function Testziqiao_deferred_kingdom:testKillLogUsesWildWhenDeclaredFactionIsFull()
  checkDeathLog(true, true)
end

function Testziqiao_deferred_kingdom:testDeathFlipWithoutPendingUsesRecordedFaction()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    Deferred.clear(room, player)
  end)
  local calls = withAskKingdom("shu", function()
    FkTest.runInRoom(function() room:killPlayer { who = player } end)
  end)
  lu.assertEquals(calls, 0, "旧流程已有记录势力，死亡翻牌不再询问")
  lu.assertEquals(player.kingdom, "wei")
  lu.assertEquals(player.general, DUAL_A)
  lu.assertEquals(player.deputyGeneral, DUAL_B)
end

function Testziqiao_deferred_kingdom:testAlreadyRevealedSlotDoesNotAskOrClearPending()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    fixture.installDualGenerals(room, player, {
      main = DUAL_A, deputy = DUAL_B, kingdom = "wei",
    })
    player:hideGeneral(true)
    room:setPlayerProperty(player, "kingdom", "unknown")
    Deferred.store(room, player, { "wei", "shu" })
    local calls = withAskKingdom("shu", function()
      player:revealGeneral(false)
    end)
    lu.assertEquals(calls, 0, "已明置槽位的 revealGeneral 应为空操作，不触发询问")
    lu.assertEquals(player.kingdom, "unknown")
    lu.assertEquals(Deferred.options(room, player), { "wei", "shu" })
  end)
end

function Testziqiao_deferred_kingdom:testFreeAssignDualRevealAllowsDeputyFaction()
  local room = createRoom(Modes.free)
  local player = room.players[1]
  FkTest.runInRoom(function()
    local map = room:getTag(Guest.key) or {}
    map["ziqiao_test__wei_1"] = { name = "ziqiao_test__wei_1", source = "original", kingdoms = { "wei" } }
    map["ziqiao_test__shu_1"] = { name = "ziqiao_test__shu_1", source = "original", kingdoms = { "shu" } }
    room:setTag(Guest.key, map)
    fixture.installDualGenerals(room, player, {
      main = "ziqiao_test__wei_1", deputy = "ziqiao_test__shu_1", kingdom = "wei",
    })
    player:hideGeneral(false)
    player:hideGeneral(true)
    room:setPlayerProperty(player, "kingdom", "unknown")
    Deferred.store(room, player, { "wei", "shu" })
    local seen
    local calls = withAskKingdom(function(legal)
      seen = legal
      return "shu"
    end, function()
      player:revealGenerals()
    end)
    lu.assertEquals(calls, 1)
    lu.assertEquals(seen, { "wei", "shu" }, "同时双亮时应保留两张将牌的完整候选")
    lu.assertEquals(player.kingdom, "shu")
    lu.assertEquals(player.general, "ziqiao_test__wei_1")
    lu.assertEquals(player.deputyGeneral, "ziqiao_test__shu_1")
  end)
end

local function eliminateOthersAs(room, keep, kingdom)
  local kept = {}
  for _, p in ipairs(keep) do kept[p] = true end
  for _, p in ipairs(room.players) do
    if not kept[p] then
      room:setPlayerProperty(p, "kingdom", kingdom)
      p.dead = true
      table.removeOne(room.alive_players, p)
    end
  end
end

function Testziqiao_deferred_kingdom:testAmbitionRevealsAllBeforeRecruitingInActionOrder()
  local second = "ziqiao_heg__am_jinwei003"
  opening({wildGongsun, "ziqiao_test__shu_1"}, function(room, p, enemy, other, wang)
    wang:revealGeneral(false)
    other:revealGeneral(true)
    enemy:revealGenerals()
    eliminateOthersAs(room, {p,enemy,other,wang}, "wu")
    room:setCurrent(other)
    local asks, ask = {}, room.askToChoice
    room.askToChoice = function(self, who, params)
      if params.prompt == "#wild-choose" then
        lu.assertEquals({p.general,p.deputyGeneral,other.general}, {wildGongsun,"anjiang",second})
        table.insert(asks, who.id)
        return params.choices[1]
      elseif params.prompt == "#wild_join-choose" then
        table.insert(asks, who.id)
        return "Cancel"
      end
      return ask(self, who, params)
    end
    local gameOver, finish = false, room.gameOver
    room.gameOver = function() gameOver = true end
    room:killPlayer{who=enemy, killer=wang}
    room.askToChoice, room.gameOver = ask, finish
    lu.assertEquals(asks, {other.id,wang.id,p.id,wang.id})
    lu.assertFalse(gameOver)
    lu.assertNotEquals(p.role, other.role)
  end, false, {second, "ziqiao_test__shu_2"})
end

local function checkAmbition(join, removed, alone)
  opening({wildGongsun, mengda}, function(room, p, enemy, _, wang)
    FkTest.setNextReplies(p, {{"shu"}})
    p:revealGeneral(true)
    wang:revealGeneral(false)
    enemy:revealGenerals()
    eliminateOthersAs(room, alone and {p,enemy} or {p,enemy,wang}, "wu")
    room:setCurrent(wang)
    if removed then room:setPlayerMark(p, MarkEnum.PlayerRemoved .. "-turn", 1) end
    local asks, wins, ask, gameOver = {}, {}, room.askToChoice, room.gameOver
    room.askToChoice = function(self, who, params)
      if params.prompt == "#wild-choose" then
        lu.assertTrue(who == p and p.general == wildGongsun and p.kingdom == "wild")
        lu.assertFalse(table.contains(params.choices, "heg_han") or table.contains(params.choices, "heg_jin"))
        lu.assertTrue(table.contains(params.choices, "heg_hanr"))
        table.insert(asks, "found")
        return "heg_hanr"
      elseif params.prompt == "#wild_join-choose" then
        lu.assertTrue(who == wang and p.role == "heg_hanr")
        table.insert(asks, "join")
        return join and params.choices[1] or "Cancel"
      end
      return ask(self, who, params)
    end
    room.gameOver = function(_, winners)
      lu.assertEquals({p.general,p.kingdom}, {wildGongsun,"wild"})
      table.insert(wins, winners)
    end
    room:killPlayer{who=enemy, killer=alone and p or wang}
    room.askToChoice, room.gameOver = ask, gameOver
    lu.assertEquals({p.general,p.kingdom}, {wildGongsun,"wild"})
    lu.assertEquals(asks, removed and {} or alone and {"found"} or {"found","join"})
    if join or alone then
      lu.assertEquals(#wins, 1)
      lu.assertEquals(table.map(wins[1], Util.IdMapper), alone and {p.id} or {p.id,wang.id})
      if join then
        lu.assertEquals({wang.kingdom,wang.role,wang:getMark("__heg_join_wild")}, {"wild","heg_hanr",1})
      end
    else
      lu.assertEquals(#wins, 0)
      lu.assertEquals({wang.kingdom,wang.deputyGeneral}, {"shu","anjiang"})
      lu.assertEquals(room:getGameMode():getWinner(enemy), "")
    end
  end)
end

function Testziqiao_deferred_kingdom:testAmbitionRejectedContinuesGame()
  checkAmbition(false)
end

function Testziqiao_deferred_kingdom:testAmbitionAcceptedRechecksWinners()
  checkAmbition(true)
end

function Testziqiao_deferred_kingdom:testRemovedAmbitionRevealsWithoutRecruiting()
  checkAmbition(false, true)
end

function Testziqiao_deferred_kingdom:testLastSurvivorExposesAmbition()
  checkAmbition(false, false, true)
end

-- 将旗适配保留群 0。只改变人数表的遍历顺序，实际玩家势力和明置流程不变。
local function withCountOrder(first, fn)
  local H = require "packages.hegemony.util"
  local original = H.getKingdomPlayersNum
  H.getKingdomPlayersNum = function(...)
    local counts = original(...)
    if counts.shu ~= 2 or counts.qun ~= 0 then return counts end
    local keys = {first, first == "qun" and "shu" or "qun"}
    for k in pairs(counts) do
      if k ~= "qun" and k ~= "shu" then table.insert(keys, k) end
    end
    return setmetatable(counts, {__pairs = function(t)
      local i = 0
      return function()
        i = i + 1
        local key = keys[i]
        if key then return key, t[key] end
      end
    end})
  end
  local ok, err = pcall(fn)
  H.getKingdomPlayersNum = original
  if not ok then error(err, 0) end
end

local function lastReveal(first, wild, accept)
  local pair = wild and {wildGongsun, mengda} or {mengda, huangquan}
  opening(pair, function(room, p, enemy, _, wang)
    wang:revealGeneral(false)
    enemy:revealGenerals()
    eliminateOthersAs(room, {p,enemy,wang}, "wu")
    room:setCurrent(wang)
    local requests, results = {}, {}
    local ask, finish = room.askToChoice, room.gameOver
    room.askToChoice = function(self, who, params)
      if params.prompt == "#wild-choose" then
        table.insert(requests, who.id)
        return "heg_hanr"
      elseif params.prompt == "#wild_join-choose" then
        table.insert(requests, who.id)
        return accept and params.choices[1] or "Cancel"
      end
      return ask(self, who, params)
    end
    room.gameOver = function(_, winners) table.insert(results, table.map(winners, Util.IdMapper)) end
    room:killPlayer{who=enemy, killer=wang}
    lu.assertEquals({p.kingdom, #results, #requests}, {"unknown",0,0})
    FkTest.setNextReplies(p, {{"shu"}})
    withCountOrder(first, function() p:revealGeneral(wild) end)
    room.askToChoice, room.gameOver = ask, finish
    lu.assertEquals(requests, wild and {p.id,wang.id} or {})
    lu.assertEquals({p.general,p.kingdom}, wild and {wildGongsun,"wild"} or {mengda,"shu"})
    lu.assertEquals(wang.kingdom, accept and "wild" or "shu")
    lu.assertEquals(results, wild and not accept and {} or {{p.id,wang.id}})
    if accept then lu.assertEquals({p.role, wang.role}, {"heg_hanr","heg_hanr"}) end
  end)
end

for _, first in ipairs({"qun","shu"}) do
  Testziqiao_deferred_kingdom["testLastRevealOrdinary_" .. first] = function() lastReveal(first, false, false) end
  Testziqiao_deferred_kingdom["testLastRevealAccept_" .. first] = function() lastReveal(first, true, true) end
  Testziqiao_deferred_kingdom["testLastRevealReject_" .. first] = function() lastReveal(first, true, false) end
end

local function deathFlipBeforeGameOver(choice)
  local room = createRoom()
  local killer, victim = room.players[1], room.players[2]
  local main, deputy = "ziqiao_heg__qunwei048", "ziqiao_heg__qunwei066"
  local finish, calls, first = room.gameOver, 0
  FkTest.runInRoom(function()
    fixture.installDualGenerals(room, killer, {
      main = "ziqiao_heg__qun024", deputy = "ziqiao_heg__qun013", kingdom = "qun",
    })
    fixture.installDualGenerals(room, victim, {main=main, deputy=deputy, kingdom="qun"})
    victim:hideGeneral(false)
    victim:hideGeneral(true)
    room:setPlayerProperty(victim, "kingdom", "unknown")
    Deferred.store(room, victim, {"qun","wei"})
    eliminateOthersAs(room, {killer, victim}, "wu")
  end)
  room.gameOver = function(self, winners)
    calls = calls + 1
    first = first or {victim.general, victim.deputyGeneral, victim.kingdom, table.map(winners, Util.IdMapper)}
    return finish(self, winners)
  end
  local asks = withAskKingdom(choice, function()
    FkTest.runInRoom(function() room:killPlayer{who=victim, killer=killer} end)
  end)
  room.gameOver = finish
  lu.assertTrue(room.game_finished)
  lu.assertEquals({asks,calls}, {1,1})
  lu.assertEquals(first, {main,deputy,choice,choice == "qun" and {killer.id,victim.id} or {killer.id}})
end

function Testziqiao_deferred_kingdom:testEndgameKillOfDoubleHiddenOpponentLetsVictimChoose()
  deathFlipBeforeGameOver("qun")
end

function Testziqiao_deferred_kingdom:testEndgameKillOfDoubleHiddenOpponentChoosingOtherFaction()
  deathFlipBeforeGameOver("wei")
end

function Testziqiao_deferred_kingdom:testSoleDoubleHiddenSurvivorChoosesWinningFaction()
  local room = createRoom()
  local survivor, deadWei, deadShu, lastEnemy = room.players[1], room.players[2], room.players[3], room.players[4]
  local capturedWinners
  local origGameOver = room.gameOver
  room.gameOver = function(_, winners)
    capturedWinners = winners
  end
  local ok, err = pcall(function()
    FkTest.runInRoom(function()
      hiddenPair(room, survivor)
      survivor.role = "wei"
      fixture.installDualGenerals(room, lastEnemy, {
        main = "ziqiao_test__wu_1", deputy = "ziqiao_test__wu_2", kingdom = "wu",
      })
      eliminateOthersAs(room, { survivor, lastEnemy }, "wu")
      room:setPlayerProperty(deadWei, "kingdom", "wei")
      room:setPlayerProperty(deadShu, "kingdom", "shu")
    end)
    local calls = withAskKingdom("shu", function()
      FkTest.runInRoom(function()
        room:killPlayer { who = lastEnemy, killer = survivor }
      end)
    end)
    lu.assertEquals(calls, 1, "最后唯一存活者仍为双暗多候选时应由其决定最终势力")
    lu.assertEquals({survivor.kingdom, survivor.role}, {"shu", "shu"})
    lu.assertTrue(type(capturedWinners) == "table")
    lu.assertTrue(table.contains(capturedWinners, survivor))
    lu.assertTrue(table.contains(capturedWinners, deadShu), "应按幸存者选择的蜀势力归并胜者")
    lu.assertFalse(table.contains(capturedWinners, deadWei), "不得静默按占位魏势力判胜")
  end)
  room.gameOver = origGameOver
  if not ok then error(err, 0) end
end

function Testziqiao_deferred_kingdom:testLockedFreeModeKeepsAssignedSlotDuringAscension()
  local room = createRoom(Modes.free)
  local player = room.players[1]
  FkTest.runInRoom(function()
    room.settings[Modes.declarationSetting] = Modes.assignedKingdom
    fixture.installDualGenerals(room, player, {
      main = "ziqiao_test__wild_5", deputy = DUAL_A, kingdom = "shu",
    })
    player:hideGeneral(false)
    player:hideGeneral(true)
    room:setPlayerProperty(player, "kingdom", "unknown")
    lu.assertEquals(Ascension.wild_candidates(room, player), {
      { general = "ziqiao_test__loyal_5", kingdom = "shu" },
    })
    lu.assertFalse(Ascension.ascend(room, player, "ziqiao_test__loyal_5", "wei", { kind = "loyalty" }))
    lu.assertFalse(Ascension.ascend(room, player, "ziqiao_heg__em_wei001", "wei", { kind = "succession" }))
  end)
end

function Testziqiao_deferred_kingdom:testSuccessionAndAscensionRespectDeferredOptionsAndGuestEntry()
  local room = createRoom()
  local candidate = room.players[1]
  FkTest.runInRoom(function()
    room:setBanner("all_kingdoms", { "wei", "shu", "qun" })
    local map = room:getTag(Guest.key) or {}
    map["ziqiao_test__guest_partial"] = {
      name = "ziqiao_test__guest_partial",
      source = "mixed",
      kingdoms = { "wei", "qun" },
      guestKingdoms = { "qun" },
      guest = true,
    }
    map["ziqiao_heg__wei001"] = {
      name = "ziqiao_heg__wei001",
      source = "original",
      kingdoms = { "wei" },
    }
    room:setTag(Guest.key, map)

    fixture.installDualGenerals(room, candidate, {
      main = "ziqiao_heg__wei001", deputy = "ziqiao_test__guest_partial", kingdom = "wei",
    })
    candidate:hideGeneral(false)
    candidate:hideGeneral(true)
    room:setPlayerProperty(candidate, "kingdom", "unknown")
    -- 候选不含魏时，死亡继位与直接升变魏君均应被拦住。
    Deferred.store(room, candidate, { "shu" })
    lu.assertNil(Ascension.lord_candidate(room, candidate, "wei"),
      "候选不含死者势力时不得作为死亡继位候选")
    lu.assertFalse(Ascension.ascend(room, candidate, "ziqiao_heg__em_wei001", "wei", { kind = "succession" }),
      "升变提交阶段亦须校验目标势力属于配将候选")

    -- 候选含魏和群、开局按占位记录为原势力魏；升变魏君后保持非客将，
    -- 若把 guestKingdoms 标为 wei，则升变选定魏时应同步刷新入场客籍状态。
    map["ziqiao_test__guest_partial"].guestKingdoms = { "wei" }
    room:setTag(Guest.key, map)
    Guest.recordEntry(room, "ziqiao_test__guest_partial", "qun")
    lu.assertFalse(Guest.enteredAsGuest(room, "ziqiao_test__guest_partial"))
    Deferred.store(room, candidate, { "qun", "wei" })
    lu.assertNotNil(Ascension.lord_candidate(room, candidate, "wei"))
    local ok = Ascension.ascend(room, candidate, "ziqiao_heg__em_wei001", "wei", { kind = "lord" })
    lu.assertTrue(ok)
    lu.assertNil(Deferred.options(room, candidate))
    lu.assertTrue(Guest.enteredAsGuest(room, "ziqiao_test__guest_partial"),
      "通过升变确定势力后应按最终势力刷新副将客籍入场记录")

    -- 野君司马懿（WildLord.originKingdoms）同样须核对配将候选。
    local simayi = room.players[2]
    map["ziqiao_heg__wei002"] = {
      name = "ziqiao_heg__wei002",
      source = "original",
      kingdoms = { "wei" },
    }
    room:setTag(Guest.key, map)
    fixture.installDualGenerals(room, simayi, {
      main = "ziqiao_heg__wei002", deputy = DUAL_B, kingdom = "wei",
    })
    simayi:hideGeneral(false)
    simayi:hideGeneral(true)
    room:setPlayerProperty(simayi, "kingdom", "unknown")
    Deferred.store(room, simayi, { "shu" })
    lu.assertNil(Ascension.lord_candidate(room, simayi, "wei"),
      "候选不含魏时野君司马懿不得继位魏君")
    Deferred.store(room, simayi, { "shu", "wei" })
    lu.assertNotNil(Ascension.lord_candidate(room, simayi, "wei"),
      "候选含魏时野君司马懿允许作为魏君继位候选")
  end)
end

return { name = "ziqiao_deferred_kingdom" }
