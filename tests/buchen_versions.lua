local support = __dofile("../../../tests/support/hegemony.lua")
local T = __dofile("../../../tests/support/skill_test.lua")
local V = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local D = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.delayed"
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
Testziqiao_buchen_versions = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function play(code, fn)
  local room = FkTest.room
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, {"wei", "wei", "shu", "wu", "han", "jin", "qun", "qun"})
    local p, name = room.players[1], "ziqiao_heg__" .. code
    T.installDualGenerals(room, p, {main = name, deputy = "ziqiao_test__wei_2", kingdom = Fk.generals[name].kingdom})
    room.current, p.phase = p, Player.Play
    fn(room, p, room.players[2], room.players[3])
  end)
end

local function give(room, p, name, suit)
  local card = room:printCard("ziqiao__" .. name, suit or Card.Club, 5)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card
end

Testziqiao_buchen_versions_metadata = {}

function Testziqiao_buchen_versions_metadata:testFamiliesAndCommanderSources()
  for _, code in ipairs({"wei077", "qunhan068", "weishujin028", "qunweiwu035", "wu122", "jin039", "jinwei003"}) do
    local wild, loyalty = "ziqiao_heg__am_" .. code, "ziqiao_heg__" .. code
    lu.assertEquals(V.original_of(loyalty), wild)
    lu.assertEquals(V.loyalty_versions(wild), {loyalty})
    lu.assertEquals(V.loyalty_kingdoms(loyalty), B.affiliations(Fk.generals[loyalty]))
  end
  lu.assertEquals(V.loyalty_kingdoms("ziqiao_heg__weishujin028"), {"wei", "shu", "jin"})
  lu.assertEquals(V.loyalty_kingdoms("ziqiao_heg__qunweiwu035"), {"qun", "wei", "wu"})
  local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
  for _, row in ipairs({
    {"qunhan026", "chasing_near", "baima_yicong"}, {"wujin046", "slash", "wunan_jun"},
    {"qun044045", "drowning", "huangjin_leishi"}, {"wu042", "collateral", "danyang_qingjin"},
  }) do
    local commander = C.commanders["ziqiao_heg__" .. row[1]]
    lu.assertEquals(commander.card, "ziqiao__" .. row[2])
    lu.assertEquals(commander.retinues, {"ziqiao_heg__retinue_" .. row[3]})
  end
end

function Testziqiao_buchen_versions:testShanzhuanOneRequestAndOneJudgmentForDuplicate()
  play("am_wei077", function(room, p, other)
    local c = give(room, other, "jink")
    lu.assertTrue(D.place(room, p, other, c.id, "indulgence", "test"))
    lu.assertTrue(other:hasDelayedTrick("ziqiao__indulgence"))
    local calls = 0
    T.withSkillRequests(room, "ziqiao__skill_am_wei077_2", {
      askToOptions = function(_, who, params)
        lu.assertIs(who, p)
        lu.assertEquals(params.options, params.all_options)
        lu.assertEquals(table.map(params.all_options, function(option) return Fk:translate(option, "zh_CN") end), {
          "手牌条件：乐不思蜀", "手牌条件：兵粮寸断",
          "体力条件：乐不思蜀", "体力条件：兵粮寸断",
          "装备区牌数：乐不思蜀", "装备区牌数：兵粮寸断",
        })
        lu.assertEquals(Fk:translate(params.prompt, "zh_CN"), "选择修改一项「念增」条件，令其结算延时锦囊")
        local client = ZiqiaoClient:new(ClientInstance.client)
        local command, payload
        client.client = { notifyUI = function(_, name, data) command, payload = name, data end }
        client:notifyUI("AskForOptions", {
          params.options, params.all_options, { 1, 1 }, params.cancelable,
          params.skill_name, params.prompt, params.single,
        })
        lu.assertEquals(command, "CustomDialog")
        lu.assertEquals(payload.component.url, "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ShanzhuanChoiceBox.qml")
        lu.assertEquals(payload.component.prop, {
          choices = params.options, allChoices = params.all_options, prompt = params.prompt,
        })
        calls = calls + 1
        return {"ziqiao_shanzhuan_hp_indulgence"}
      end,
    }, function()
      local turn = GameEvent.Turn:create(TurnData:new(other, "game_rule", {Player.Judge}))
      turn:exec()
    end)
    lu.assertEquals(calls, 1)
    lu.assertEquals(p:getTableMark("ziqiao_shanzhuan"), {"hp"})
    lu.assertStrContains(Fk:getDescription("ziqiao__skill_am_wei077_1", "zh_CN", p), "体力唯一最多")
    lu.assertEquals(room:getCardArea(c.id), Card.DiscardPile)
    local judgments = room.logic:getEventsOfScope(GameEvent.Judge, 2, function(e)
      return e.data.who == other and e.data.reason == "indulgence"
    end, Player.HistoryGame)
    lu.assertEquals(#judgments, 1)
  end)
end

function Testziqiao_buchen_versions:testShanzhuanCancelKeepsPreviouslyChangedRowDisabled()
  play("am_wei077", function(room, p, other)
    room:setPlayerMark(p, "ziqiao_shanzhuan", {"hp"})
    local calls = 0
    T.withSkillRequests(room, "ziqiao__skill_am_wei077_2", {
      askToOptions = function(_, who, params)
        lu.assertIs(who, p)
        lu.assertEquals(#params.all_options, 6)
        lu.assertEquals(params.options, {
          "ziqiao_shanzhuan_hand_indulgence", "ziqiao_shanzhuan_hand_supply_shortage",
          "ziqiao_shanzhuan_equip_indulgence", "ziqiao_shanzhuan_equip_supply_shortage",
        })
        lu.assertTrue(params.cancelable)
        calls = calls + 1
        return {}
      end,
    }, function()
      local turn = GameEvent.Turn:create(TurnData:new(other, "game_rule", { Player.Judge }))
      turn:exec()
    end)
    lu.assertEquals(calls, 1)
    lu.assertEquals(p:getTableMark("ziqiao_shanzhuan"), {"hp"})
    local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local function label()
      local states = table.filter(Status.forPlayer(p, false), function(s) return s.title == "擅专" end)
      lu.assertEquals(#states, 1)
      return states[1].value
    end
    lu.assertEquals(label(), "体力")
    room:addTableMarkIfNeed(p, "ziqiao_shanzhuan", "equip")
    lu.assertEquals(label(), "体力 装备")
    room:addTableMarkIfNeed(p, "ziqiao_shanzhuan", "hand")
    lu.assertEquals(label(), "手牌 体力 装备")
    lu.assertEquals(#other:getTableMark("ziqiao_shanzhuan-phase"), 0)
  end)
end

function Testziqiao_buchen_versions:testCaoShuangTiesFailBothConditions()
  play("am_wei077", function(room, p, other)
    local C = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.caoshuang"
    p.hp, other.hp = 5, 5
    lu.assertFalse(C.matches(p, "hp"))
    other.hp = 6
    lu.assertTrue(C.matches(p, "hp"))
    room:setPlayerMark(p, C.mark, {"hp"})
    lu.assertFalse(C.matches(p, "hp"))
    other.hp = 5
    lu.assertFalse(C.matches(p, "hp"))
    other.hp = 4
    lu.assertTrue(C.matches(p, "hp"))
  end)
end

function Testziqiao_buchen_versions:testJuxianReversesRealIndulgenceAfterRetrials()
  play("qunhan068", function(room, p)
    local top = give(room, p, "slash", Card.Heart)
    room:moveCards { ids = {top.id}, from = p, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    local before = p:getHandcardNum()
    T.withSkillRequests(room, "ziqiao__skill_qunhan068_2", {
      askToChooseCardsAndPlayers = function() return {}, {} end,
    }, function()
      D.resolve(room, p, "indulgence")
    end)
    local events = room.logic:getEventsOfScope(GameEvent.Judge, 2, function(e)
      return e.data.reason == "indulgence" and e.data.who == p
    end, Player.HistoryGame)
    lu.assertEquals(#events, 1)
    lu.assertEquals(events[1].data.card.id, top.id)
    lu.assertTrue(events[1].data:matchPattern())
    lu.assertEquals(p:getHandcardNum(), before + 1)
  end)
end

function Testziqiao_buchen_versions:testQuanjiChecksDiscarderInsteadOfOwner()
  play("am_weishujin028", function(room, p, owner, other)
    local stolen, mine, lost = give(room, owner, "slash"), give(room, p, "duel"), give(room, p, "jink")
    local asked = {}
    T.withSkillRequests(room, "ziqiao__skill_am_weishujin028_1", {
      askToChooseCardsAndPlayers = function(_, who, params)
        lu.assertIs(who, p)
        local id = params.expand_pile[1]
        table.insert(asked, id)
        local dest = id == stolen.id and owner or other
        lu.assertTrue(table.contains(params.targets, dest))
        return {dest}, {id}
      end,
    }, function()
      room:throwCard(lost, "test", p, owner)
      room:throwCard(stolen, "test", owner, p)
      room:throwCard(mine, "test", p, p)
    end)
    lu.assertEquals(asked, {stolen.id, mine.id})
    lu.assertEquals(owner:getPile("ziqiao_quan"), {stolen.id})
    lu.assertEquals(other:getPile("ziqiao_quan"), {mine.id})
    lu.assertEquals(room:getCardArea(lost.id), Card.DiscardPile)
  end)
end

function Testziqiao_buchen_versions:testZongziSwitchesActorsAndRestoresController()
  play("am_weishujin028", function(room, p, actor)
    actor.hp = 2
    local lordSlash = give(room, actor, "slash")
    local jink = give(room, p, "jink")
    for i = 1, 2 do actor:addToPile("ziqiao_quan", give(room, actor, "duel").id, true, "test") end
    local calls = 0
    T.withSkillRequests(room, "ziqiao__skill_am_weishujin028_2", {
      askToSkillInvoke = function(_, who)
        calls = calls + 1
        lu.assertIs(who, p)
        return true
      end,
    }, function()
      local turn = GameEvent.Turn:create(TurnData:new(actor, "game_rule", {}))
      function turn:main()
        room.logic:trigger(fk.TurnStart, actor, self.data)
        lu.assertEquals(calls, 0)
        actor:addToPile("ziqiao_quan", give(room, actor, "duel").id, true, "test")
        room.logic:trigger(fk.TurnStart, actor, self.data)
        lu.assertEquals(calls, 1)
        lu.assertTrue(p:isControlling(actor))
        lu.assertFalse(actor:isControlling(actor))
        lu.assertTrue(p:isControlling(p))
        lu.assertTrue(actor:cardVisible(lordSlash.id))
        lu.assertFalse(actor:cardVisible(jink.id))
        local hp = p.hp
        local ask = room.askToUseCard
        local selected = false
        room.askToUseCard = function(r, who, params)
          if who == p and params.pattern and Exppattern:Parse(params.pattern):match(jink) then
            selected = true
            return { from = who, card = jink, tos = {}, toCard = lordSlash, responseToEvent = params.event_data }
          end
          return ask(r, who, params)
        end
        local ok, err = pcall(function() room:useCard { from = actor, tos = {p}, card = lordSlash } end)
        room.askToUseCard = ask
        if not ok then error(err) end
        lu.assertTrue(selected)
        lu.assertEquals(p.hp, hp)
        lu.assertEquals(room:getCardArea(lordSlash.id), Card.DiscardPile)
        lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
        lu.assertTrue(p:isControlling(actor))
      end
      turn:exec()
    end)
    lu.assertTrue(actor:isControlling(actor))
    lu.assertFalse(p:isControlling(actor))
    lu.assertTrue(p:isControlling(p))
  end)
end

local function checkGeneralPile(room, owner, mark, expected, factions)
  local clientRoom = __dofile("../../../tests/support/client_room.lua")
  clientRoom.run(room, function(players)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    for _, viewer in ipairs({players[1], players[2]}) do
      local savedSelf = Self
      Self = viewer
      local ok, states = pcall(client.skillStates, client, owner.id)
      Self = savedSelf
      if not ok then error(states, 0) end
      local entry = table.find(states, function(s) return s.id == mark end)
      if #expected == 0 then
        lu.assertNil(entry)
      else
        lu.assertNotNil(entry, "缺少可点击的“" .. Fk:translate(mark) .. "”")
        lu.assertEquals(entry.title, Fk:translate(mark))
        lu.assertEquals(entry.value, tostring(#expected))
        for _, name in ipairs(expected) do
          lu.assertStrContains(entry.description, Fk:translate(name))
        end
        if factions then lu.assertStrContains(entry.description, "所含势力：" .. factions .. "。") end
        lu.assertEquals(entry.qml, {
          uri = "LunarLtk.Pages.InfoPopups", name = "ViewGeneralPile",
          prop = { name = mark, cardNames = expected },
        })
      end
    end
  end)
end

function Testziqiao_buchen_versions:testZisuiDrawsAtLimitAndKillsOverLimit()
  play("am_qunweiwu035", function(room, p)
    p.maxHp, p.hp = 2, 2
    local mark = require("packages.ziqiao_hanjin.pkg.ziqiao_buchen.gongsunyuan").pile
    room:setPlayerMark(p, mark, {"ziqiao_test__wei_1", "ziqiao_test__wu_1"})
    local n = p:getHandcardNum()
    room.logic:trigger(fk.EventPhaseStart, p, {phase = Player.Finish})
    lu.assertEquals(p:getHandcardNum(), n + 2)
    room:addTableMarkIfNeed(p, mark, "ziqiao_test__shu_1")
    checkGeneralPile(room, p, mark, {"ziqiao_test__wei_1", "ziqiao_test__wu_1", "ziqiao_test__shu_1"})
    room.logic:trigger(fk.EventPhaseStart, p, {phase = Player.Finish})
    lu.assertTrue(p.dead)
  end)
end

function Testziqiao_buchen_versions:testSuzhiSharesThreeBranchesAndLoansLanggu()
  play("am_jinwei003", function(room, p, other)
    local mark = "@ziqiao_suzhi-turn"
    local trick = Fk:cloneCard("ziqiao__duel")
    room.logic:trigger(fk.CardUsing, p, { from = p, card = trick, tos = {other} })
    local hp = other.hp
    room:damage { from = p, to = other, card = trick, damage = 1 }
    lu.assertEquals(other.hp, hp - 2)
    lu.assertEquals(p:getMark(mark), 2)
    room.logic:trigger(fk.TurnEnd, p, {})
    lu.assertTrue(p:hasSkill("ziqiao__skill_wei002_1"))
    room.logic:trigger(fk.TurnStart, p, {})
    lu.assertFalse(p:hasSkill("ziqiao__skill_wei002_1"))
    room:throwCard(give(room, other, "jink").id, "test", other, other)
    lu.assertEquals(p:getMark(mark), 3)
    room.logic:trigger(fk.CardUsing, p, { from = p, card = trick, tos = {other} })
    lu.assertEquals(p:getMark(mark), 3)
    room.logic:trigger(fk.TurnEnd, p, {})
    lu.assertFalse(p:hasSkill("ziqiao__skill_wei002_1"))
  end)
end

function Testziqiao_buchen_versions:testHaojiePromotionWithHiddenLubu()
  play("qun006", function(room, p)
    local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
    local Pair = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
    T.installDualGenerals(room, p, { main = "ziqiao_heg__qun006", deputy = "ziqiao_heg__qun002", kingdom = "qun" })
    p:hideGeneral(true)
    p.hp, p.maxHp = 3, 4
    room:setBanner("all_kingdoms", {"qun", "wei", "wu", "shu"})
    lu.assertEquals(Pair.max_hp("ziqiao_heg__em_qun006", "ziqiao_heg__qun002", room), 5)
    lu.assertTrue(A.ascend(room, p, "ziqiao_heg__em_qun006", "qun", {kind = "lord"}))
    lu.assertEquals({p.hp, p.maxHp}, {4, 5})
    lu.assertEquals(p:getMark("HalfMaxHpLeft"), 0)
    local fish = p:getMark("@yinyangfish")
    p:revealGeneral(true)
    lu.assertEquals(p:getMark("@yinyangfish"), fish)
    lu.assertTrue(p:hasSkill("ziqiao__skill_em_qun006_1"))
  end)
end

function Testziqiao_buchen_versions:testDongzhuoPromotionWithFiveFishGuestDeputy()
  play("qun006", function(room, p)
    local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
    local Pair = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
    local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
    local deputy = "ziqiao_heg__wei012" -- 禁魏时以群客籍配入典韦。
    room:setBanner("all_kingdoms", {"qun", "wu", "shu", "han"})
    room:setTag(Guest.key, nil)
    room.settings[Guest.settingKey] = true
    T.installDualGenerals(room, p, {main = "ziqiao_heg__qun006", deputy = deputy, kingdom = "qun"})
    Guest.recordEntry(room, deputy, "qun")
    Pair.lock_opening(room)
    lu.assertTrue(Guest.enteredAsGuest(room, deputy))
    lu.assertEquals(Pair.single_fish(deputy, room), 5)
    lu.assertEquals(Pair.max_hp("ziqiao_heg__qun006", deputy, room), 4)
    p.hp, p.maxHp = 3, 4
    local fish = p:getMark("@yinyangfish")
    lu.assertTrue(A.ascend(room, p, "ziqiao_heg__em_qun006", "qun", {kind = "lord"}))
    lu.assertEquals({p.hp, p.maxHp}, {4, 5})
    lu.assertEquals(Pair.half_left(p.general, deputy, room), 0)
    lu.assertEquals(p:getMark("@yinyangfish"), fish)
  end)
end

function Testziqiao_buchen_versions:testWuhuoMatchesDeclarationOrUnusedSuit()
  play("am_jin039", function(room, p)
    local name = "ziqiao__skill_am_jin039_1"
    local vs = Fk.skills[name]
    p:addToPile("ziqiao_wu", give(room, p, "slash", Card.Heart), true, name)
    local function judge(nameOfCard, suit, allowed)
      room:setPlayerMark(p, "ziqiao_wuhuo-turn", 0)
      local top = give(room, p, nameOfCard, suit)
      room:moveCards { ids = {top.id}, from = p, toArea = Card.DrawPile, drawPilePosition = 1,
        moveReason = fk.ReasonPut }
      local use = { from = p, card = Fk:cloneCard("ziqiao__peach"), tos = {p} }
      local result = vs:beforeUse(p, use)
      lu.assertEquals(not result, allowed)
      lu.assertEquals(table.contains(p:getPile("ziqiao_wu"), top.id), allowed)
      lu.assertEquals(p:getMark("ziqiao_wuhuo-turn"), 1)
      lu.assertFalse(vs:enabledAtResponse(p, false))
    end
    judge("slash", Card.Spade, true)
    judge("peach", Card.Heart, true)
    judge("slash", Card.Heart, false)
    lu.assertEquals(#p:getPile("ziqiao_wu"), 3)
  end)
end

function Testziqiao_buchen_versions:testMoumoOnlyOffersSingleTricksAndPileOwner()
  play("am_weishujin028", function(room, p, owner, other)
    local vs = Fk.skills["ziqiao__skill_am_weishujin028_3"]
    local card = give(room, owner, "slash")
    owner:addToPile("ziqiao_quan", card, true, "test")
    local names = require("packages.ziqiao_hanjin.pkg.ziqiao_buchen.virtual_names").singleTricks(p)
    lu.assertTrue(table.contains(names, "ziqiao__duel"))
    for _, excluded in ipairs({"ziqiao__iron_chain", "ziqiao__nullification", "ziqiao__burning_camps", "ziqiao__archery_attack"}) do
      lu.assertFalse(table.contains(names, excluded), excluded)
    end
    vs.interaction.data = "ziqiao__duel"
    local duel = vs:viewAs(p, {card.id})
    lu.assertNotNil(duel)
    lu.assertTrue(p:isProhibited(other, duel))
    lu.assertFalse(p:isProhibited(owner, duel))
    lu.assertNil(vs:beforeUse(p, {card = duel, tos = {owner}}))
    lu.assertEquals(vs:beforeUse(p, {card = duel, tos = {other}}), vs.name)
    room.logic:trigger(fk.CardUsing, p, { from = p, card = duel, tos = {owner} })
    lu.assertNil(vs:viewAs(p, {card.id}))
  end)
end

function Testziqiao_buchen_versions:testShiluOpensAllUnchosenGeneralsAndFormerDeputy()
  play("am_wu122", function(room, p)
    local S = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"
    local skill = "ziqiao__skill_am_wu122_1"
    local old, chosen = "ziqiao_heg__wei003", "ziqiao_heg__qun004"
    local first, second = "ziqiao_heg__shu004", "ziqiao_heg__wu012"
    T.installDualGenerals(room, p, { main = "ziqiao_heg__am_wu122", deputy = old })
    -- 固定将池时一并清除随机开局留下的禁将、弃将与客籍记录。
    local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
    local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
    room.disabled_generals = {}
    Discard.reset(room)
    room:setTag(Guest.key, nil)
    room:setBanner("all_kingdoms", {"wei", "shu", "wu", "qun"})
    room.general_pile = {first, second, chosen}
    local expected
    T.withSkillRequests(room, skill, {
      askToCustomDialog = function(_, who, params)
        lu.assertIs(who, p)
        local candidates = params.component.prop.candidates
        lu.assertItemsEquals(candidates, {first, second, chosen})
        expected = table.filter(candidates, function(name) return name ~= chosen end)
        table.insert(expected, old)
        return { general = chosen }
      end,
    }, function()
      local reply = FkTest.ReplyUseSkill(skill, {}, {})
      reply.interaction_data = "ziqiao_shilu_change"
      room:handleUseCardReply(p, reply)
    end)
    lu.assertEquals(p.deputyGeneral, chosen)
    lu.assertEquals(p:getTableMark(S.pile), expected)
    lu.assertEquals(p:getTableMark(S.factions), {"wei", "shu", "wu"})
    checkGeneralPile(room, p, S.pile, expected, "魏、蜀、吴")
    room:handleAddLoseSkills(p, "-" .. skill)
    lu.assertEquals(p:getMark(S.pile), 0)
    lu.assertEquals(p:getMark(S.factions), 0)
    checkGeneralPile(room, p, S.pile, {})
  end)
end

function Testziqiao_buchen_versions:testShiluAndXiongnueUseGuestYujiAsWu()
  play("am_wu122", function(room, p)
    local S = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"
    local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
    local skill = "ziqiao__skill_am_wu122_1"
    local yuji, zhang, zhuge, dong = "ziqiao_heg__qun011", "ziqiao_heg__han061", "ziqiao_heg__shu004", "ziqiao_heg__han064"
    T.installDualGenerals(room, p, { main = "ziqiao_heg__am_wu122", deputy = zhuge })
    room.disabled_generals = {}
    require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard").reset(room)
    room:setTag(Guest.key, nil)
    room:setBanner("all_kingdoms", {"wei", "shu", "wu", "han"})
    room.general_pile = {zhang, yuji, dong}
    local function activate(option)
      local reply = FkTest.ReplyUseSkill(skill, {}, {})
      reply.interaction_data = option
      room:handleUseCardReply(p, reply)
    end
    T.withSkillRequests(room, skill, {
      askToCustomDialog = function(_, _, params)
        lu.assertItemsEquals(params.component.prop.candidates, {zhang, yuji, dong})
        return {general = dong}
      end,
    }, function() activate("ziqiao_shilu_change") end)
    lu.assertEquals(p.deputyGeneral, dong)
    lu.assertItemsEquals(p:getTableMark(S.pile), {zhang, zhuge, yuji})
    p:throwAllCards("h")
    for i = 1, 4 do give(room, p, "slash") end
    activate("ziqiao_shilu_draw")
    lu.assertEquals(p:getHandcardNum(), 3)
    lu.assertEquals(p:getTableMark(S.factions), {"shu", "wu", "han"})
    checkGeneralPile(room, p, S.pile, p:getTableMark(S.pile), "蜀、吴、汉")

    local wu, qun = room.players[4], room.players[7]
    local function damage(from, to, card, expected)
      local hp = to.hp
      room:damage { from = from, to = to, card = card, damage = 1 }
      lu.assertEquals(hp - to.hp, expected)
    end
    damage(p, wu, Fk:cloneCard("ziqiao__slash"), 2)
    damage(wu, p, nil, 0)
    damage(wu, p, Fk:cloneCard("ziqiao__slash"), 2)
    damage(p, qun, Fk:cloneCard("ziqiao__slash"), 1)

    -- 再加入一张吴将时，吴客将于吉也必须参加去重。
    local other = "ziqiao_heg__wu012"
    T.withSkillRequests(room, skill, {
      askToChooseGeneral = function(_, _, params)
        lu.assertItemsEquals(params.generals, {yuji, other})
        return other
      end,
    }, function() S.store(room, p, {other}, skill) end)
    lu.assertItemsEquals(p:getTableMark(S.pile), {zhang, zhuge, yuji})
  end)
end

function Testziqiao_buchen_versions:testShiluKeepsOnlyOneOfEachLegalKingdom()
  play("am_wu122", function(room, p, other)
    local S = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"
    room:setBanner("all_kingdoms", {"wei", "shu", "qun", "wu"})
    room:setTag(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions").key, nil)
    local toRemove = {"ziqiao_test__wei_1", "ziqiao_test__wei_2"}
    local calls = 0
    T.withSkillRequests(room, "ziqiao__skill_am_wu122_1", {
      askToChooseGeneral = function(_, who, params)
        calls = calls + 1
        local pick = toRemove[calls]
        lu.assertNotNil(pick)
        lu.assertTrue(table.contains(params.generals, pick))
        return pick
      end,
    }, function()
      S.store(room, p, {toRemove[1], toRemove[2], "ziqiao_heg__weishujin028"}, "ziqiao__skill_am_wu122_1")
    end)
    lu.assertEquals(calls, 2)
    lu.assertEquals(p:getTableMark(S.pile), {"ziqiao_heg__weishujin028"})
    lu.assertFalse(table.contains(p:getTableMark(S.factions), "jin"))
    lu.assertTrue(table.contains(p:getTableMark(S.factions), "wei"))
    lu.assertTrue(table.contains(p:getTableMark(S.factions), "shu"))
    lu.assertFalse(table.contains(p:getTableMark(S.pile), toRemove[1]))
    checkGeneralPile(room, p, S.pile, {"ziqiao_heg__weishujin028"}, "魏、蜀")
    other.hp, other.maxHp = 5, 5
    room:damage { from = p, to = other, card = Fk:cloneCard("ziqiao__slash"), damage = 1 }
    lu.assertEquals(other.hp, 3)
    local hp = p.hp
    room:damage { from = other, to = p, damage = 1 }
    lu.assertEquals(p.hp, hp)
  end)
end

return { name = "ziqiao_buchen_versions" }, { name = "ziqiao_buchen_versions_metadata" }
