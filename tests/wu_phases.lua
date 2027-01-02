-- 吴 标准包：阶段与用牌历史组定向验收（克己、谋断、涉猎、国色、流离、
-- 谦逊、度势、短兵、奋迅）。
-- 规则依据：docs/rules/standard-generals.md 吴区、docs/rules/generals/wu003-lvmeng.md。
-- 接口核对锁定 0.5.28 与 hegemony。
-- 定向运行：
--   python scripts/test.py --file tests/wu_phases.lua --timeout 180
local support = __dofile("../../../tests/support/hegemony.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local ReqPlayCard = require "ltk.core.request_type.play_card"

local KEJI = "ziqiao__skill_wu003_1"
local MOUDUAN = "ziqiao__skill_wu003_2"
local SHELIE = "ziqiao__skill_wu003_3"
local GUOSE = "ziqiao__skill_wu006_1"
local LIULI = "ziqiao__skill_wu006_2"
local QIANXUN = "ziqiao__skill_wu007_1"
local DUSHI = "ziqiao__skill_wu007_2"
local DUANBING = "ziqiao__skill_wu016_1"
local FENXUN = "ziqiao__skill_wu016_2"
local H = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wu_history"
local W = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.wu_phases"

local function room() return FkTest.room end
local function p(n) return room().players[n] end

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function setGeneral(player, general)
  inRoom(function()
    player:revealGeneral(false, true)
    player:revealGeneral(true, true)
    room():changeHero(player, general, true, false, false, false, false)
    room():changeHero(player, "ziqiao_test__wu_2", true, true, false, false, false)
    player.kingdom = "wu"
    room():setPlayerProperty(player, "kingdom", "wu")
    room():setPlayerMark(player, "__heg_general", general)
    room():setPlayerMark(player, "__heg_deputy", player.deputyGeneral)
    room():setPlayerMark(player, "__heg_kingdom", "wu")
    room():setPlayerMark(player, "__heg_init_kingdom", "wu")
    room():setPlayerMark(player, "__heg_wild", 0)
    player.maxHp = player:getGeneralMaxHp()
    player.hp = player.maxHp
  end)
end

local function whiteboard(player)
  setGeneral(player, "ziqiao_test__wu_1")
end

local function grant(player, name)
  inRoom(function() room():handleAddLoseSkills(player, name, nil, false, true) end)
end

local function clearCards(player, area)
  inRoom(function()
    local ids = player:getCardIds(area or "hej")
    if #ids > 0 then
      room():moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
    end
  end)
end

local function give(player, name, suit, number)
  local id
  inRoom(function()
    local card = room():printCard(name, suit or Card.Spade, number or 1)
    room():obtainCard(player, card, false, fk.ReasonJustMove)
    id = card.id
  end)
  return id
end

local function seedDrawPile(specs)
  local ids = {}
  inRoom(function()
    for _, spec in ipairs(specs) do
      local card = room():printCard(spec[1], spec[2] or Card.Spade, spec[3] or 1)
      table.removeOne(room().draw_pile, card.id)
      table.insert(room().draw_pile, 1, card.id)
      room().card_place[card.id] = Card.DrawPile
      table.insert(ids, card.id)
    end
  end)
  return ids
end

local function use(player, card, tos)
  inRoom(function()
    room().current = player
    room():useCard(UseCardData:new {
      from = player,
      tos = tos or {},
      card = card,
      extra_data = {},
    })
  end)
end

local function triggerPhase(player, phase)
  inRoom(function()
    room().current = player
    player.phase = phase
    room().logic:trigger(fk.EventPhaseStart, player, PhaseData:new {
      who = player,
      reason = "game_rule",
      phase = phase,
    })
  end)
end

local function activate(player, skillName, targets, cards, interaction)
  inRoom(function()
    local reply = FkTest.ReplyUseSkill(skillName, targets, cards or {})
    reply.interaction_data = interaction
    room():handleUseCardReply(player, reply)
  end)
end

local function activeName(base)
  -- active/viewas 主效果沿用骨架名（createSkill 将首个效果命名为骨架名）。
  if Fk.skills[base] ~= nil then return base end
end

local function triggerPhaseChanging(player, phase)
  inRoom(function()
    room().current = player
    room().logic:trigger(fk.EventPhaseChanging, player, PhaseData:new {
      who = player,
      reason = "game_rule",
      phase = phase,
    })
  end)
end

local function prepare()
  local room = support.initZiqiaoRoom()
  for _, pl in ipairs(room.players) do whiteboard(pl) end
  return room
end

Testziqiao_wu_phases = { setup = prepare, tearDown = support.clearRoom }

function Testziqiao_wu_phases:testKejiUsesPlayPhaseColorsOnly()
  local p1, p2 = p(1), p(2)
  setGeneral(p1, "ziqiao_heg__wu003")
  clearCards(p1)
  clearCards(p2)
  inRoom(function() p2.hp = 20 end)
  local black = give(p1, "ziqiao__slash", Card.Spade)
  local red = give(p1, "ziqiao__slash", Card.Heart)
  inRoom(function() room().current = p1; p1.phase = Player.Play end)

  -- 两种颜色均使用：不加手牌上限。
  use(p1, Fk:getCardById(black), { p2 })
  use(p1, Fk:getCardById(red), { p2 })
  inRoom(function()
    local states = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status").forPlayer(p1)
    local history = table.filter(states, function(state) return state.id == "card_count" end)
    lu.assertEquals(#history, 1)
    lu.assertEquals(history[1].value, "基 ♠♥ 红黑")
    lu.assertStrContains(history[1].description, "〖克己〗")
  end)
  triggerPhase(p1, Player.Discard)
  lu.assertEquals(p1:getMark(MarkEnum.AddMaxCardsInTurn), 0)

  -- 只使用一种颜色：+4。
  inRoom(function()
    p1:setMark(MarkEnum.AddMaxCardsInTurn, 0)
    H.clear(room())
  end)
  use(p1, Fk:getCardById(red), { p2 })
  triggerPhaseChanging(p1, Player.Discard)
  lu.assertEquals(p1:getMark(MarkEnum.AddMaxCardsInTurn), 0, "弃牌阶段开始前仍可能跳过此阶段")
  triggerPhase(p1, Player.Discard)
  lu.assertEquals(p1:getMark(MarkEnum.AddMaxCardsInTurn), 4)
end

function Testziqiao_wu_phases:testMouduanNeedsMovableCardWithOnlyOneCondition()
  local owner = p(1)
  setGeneral(owner, "ziqiao_heg__wu003")
  lu.assertFalse(W.hasMovableBoardCard(room()))
  local asked = 0
  skill_test.withSkillRequests(room(), MOUDUAN, {
    askToSkillInvoke = function() asked = asked + 1; return true end,
    askToChooseToMoveCardInBoard = function() error("无牌可移时不应询问移牌") end,
  }, function()
    inRoom(function() H.clear(room()) end)
    triggerPhase(owner, Player.Finish)
    lu.assertEquals(asked, 0)

    inRoom(function()
      owner.phase = Player.Play
      for _, suit in ipairs({ Card.Spade, Card.Heart, Card.Club, Card.Diamond }) do
        H.recordUsed(room(), owner, Fk:cloneCard("ziqiao__slash", suit, 7))
      end
    end)
    triggerPhase(owner, Player.Finish)
    lu.assertEquals(asked, 0)
    lu.assertEquals(owner:usedSkillTimes(MOUDUAN, Player.HistoryGame), 0)
    lu.assertFalse(owner:hasSkill(SHELIE))

    inRoom(function()
      H.clear(room())
      owner.phase = Player.Play
      for _, name in ipairs({ "ziqiao__slash", "ziqiao__axe", "ziqiao__dismantlement" }) do
        H.recordUsed(room(), owner, Fk:cloneCard(name, Card.Spade, 7))
      end
    end)
    triggerPhase(owner, Player.Finish)
    lu.assertEquals(asked, 0)
    lu.assertEquals(owner:usedSkillTimes(MOUDUAN, Player.HistoryGame), 0)
    lu.assertFalse(owner:hasSkill(SHELIE))
  end)
end

function Testziqiao_wu_phases:testMouduanGrantsShelieWithoutUsingIt()
  local p1, p2 = p(1), p(2)
  setGeneral(p1, "ziqiao_heg__wu003")
  clearCards(p1)
  clearCards(p2)
  inRoom(function() p2.hp = 30; H.clear(room()); room().current = p1; p1.phase = Player.Play end)
  -- 同时满足四种花色和三种类别才会获得〖涉猎〗。
  FkTest.setNextReplies(p2, { "", "" })
  local spadeSlash = give(p1, "ziqiao__slash", Card.Spade)
  local diamondSlash = give(p1, "ziqiao__slash", Card.Diamond)
  local equip = give(p1, "ziqiao__axe", Card.Heart)
  local trick = give(p1, "ziqiao__dismantlement", Card.Club)
  use(p1, Fk:getCardById(spadeSlash), { p2 })
  use(p1, Fk:getCardById(diamondSlash), { p2 })
  use(p1, Fk:getCardById(equip), { p1 })
  use(p1, Fk:getCardById(trick), { p2 })
  local beforeHand = p1:getHandcardNum()
  lu.assertTrue(room():hasSkill(H.HISTORY_SKILL))
  lu.assertEquals(#W.usedThisTurn(p1), 4)
  local usedSuits, suitKinds = {}, 0
  for _, record in ipairs(W.usedThisTurn(p1)) do usedSuits[record.suit] = true end
  for _ in pairs(usedSuits) do suitKinds = suitKinds + 1 end
  lu.assertEquals(suitKinds, 4)
  lu.assertEquals(p1.phase, Player.Play)
  lu.assertTrue(p1:hasSkill(MOUDUAN))
  lu.assertNotNil(Fk.skill_skels[MOUDUAN])
  lu.assertNotNil(Fk.skill_skels[SHELIE])
  lu.assertFalse(p1:hasSkill(SHELIE))
  local asked = false
  skill_test.withSkillRequests(room(), MOUDUAN, {
    askToSkillInvoke = function() asked = true; return true end,
    askToChooseToMoveCardInBoard = function() return {p1, p2} end,
    askToChooseCards = function() return {equip} end,
  }, function()
    clearCards(p1, "e")
    for _, player in ipairs(room().alive_players) do
      lu.assertEquals(#player:getCardIds("ej"), 0)
    end
    triggerPhase(p1, Player.Finish)
    lu.assertTrue(asked)
    lu.assertTrue(p1:hasSkill(SHELIE))
    lu.assertEquals(p1:getHandcardNum(), beforeHand)
    asked = false
    triggerPhase(p1, Player.Finish)
    lu.assertFalse(asked, "已有涉猎且无牌可移时不能发动")
    lu.assertEquals(p1:usedSkillTimes(MOUDUAN, Player.HistoryGame), 1)
    inRoom(function() room():moveCardIntoEquip(p1, equip, "test", true, p1) end)
    triggerPhase(p1, Player.Finish)
  end)
  lu.assertTrue(asked)
  lu.assertTrue(table.contains(p2:getCardIds("e"), equip))

  lu.assertTrue(p1:hasSkill(SHELIE))
  -- 只获得技能，不在此次结算中额外发动涉猎。
  lu.assertNotNil(table.find(p1:getTableMark("ziqiao_derived_skills"), function(grant)
    return grant.skill == SHELIE and grant.via == MOUDUAN and grant.from == p1.id
  end))
  lu.assertEquals(p1:getHandcardNum(), beforeHand)
  lu.assertEquals(p1.phase, Player.Finish)
end

function Testziqiao_wu_phases:testShelieRevealsFiveAndTakesDistinctSuits()
  local p1 = p(1)
  setGeneral(p1, "ziqiao_heg__wu003")
  grant(p1, SHELIE)
  lu.assertNotNil(Fk.skills[SHELIE])
  lu.assertTrue(p1:hasSkill(SHELIE))
  clearCards(p1)
  local ids = seedDrawPile {
    { "ziqiao_test__blank_basic", Card.Spade },
    { "ziqiao_test__blank_basic", Card.Heart },
    { "ziqiao_test__blank_basic", Card.Club },
    { "ziqiao_test__blank_basic", Card.Diamond },
    { "ziqiao_test__blank_basic", Card.Spade },
  }
  lu.assertNotNil(Fk.poxi_methods["ziqiao_shelie"])
  FkTest.setNextReplies(p1, {
    "1",
    { { ids[5] }, { ids[1], ids[2], ids[3], ids[4] } },
  })
  triggerPhase(p1, Player.Draw)

  local hand = p1:getCardIds(Player.Hand)
  lu.assertEquals(#hand, 4)
  local seen = {}
  for _, id in ipairs(hand) do
    local suit = Fk:getCardById(id).suit
    lu.assertFalse(seen[suit] == true)
    seen[suit] = true
  end
  lu.assertEquals(#seen, 4)
  -- 未获得的牌进入弃牌堆，处理区清空。
  for _, id in ipairs(ids) do
    lu.assertNotEquals(room():getCardArea(id), Card.Processing)
  end
end

function Testziqiao_wu_phases:testLiuliTransfersSlashToAnotherTarget()
  local p1, p2 = p(1), p(2)
  setGeneral(p1, "ziqiao_heg__wu006")
  clearCards(p1)
  clearCards(p2)
  local near = table.find(room().alive_players, function(pl)
    return pl ~= p1 and pl ~= p2 and not pl:isRemoved() and p1:distanceTo(pl) == 1
  end)
  lu.assertNotNil(near)
  clearCards(near)
  inRoom(function() p1.hp = p1.maxHp; p2.hp = p2.maxHp; near.hp = near.maxHp end)
  local cost = give(p1, "ziqiao_test__blank_basic", Card.Spade)
  give(p1, "ziqiao_test__blank_basic", Card.Heart)
  local slash = give(p2, "ziqiao__slash", Card.Spade)
  skill_test.withSkillRequests(room(), "#ziqiao__skill_wu006_2_select", {
    askToUseActiveSkill = function(self, who, params, original)
      local reply = client_room.confirmSelection(self, who, params, { cost }, { near })
      FkTest.setNextReplies(who, { reply })
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      room().current = p2
      p2.phase = Player.Play
      room():useCard(UseCardData:new {
        from = p2,
        tos = { p1 },
        card = Fk:getCardById(slash),
        extra_data = {},
      })
    end)
  end)
  lu.assertEquals(p1.hp, p1.maxHp)
  lu.assertEquals(near.hp, near.maxHp - 1)
  lu.assertFalse(table.contains(p1:getCardIds("he"), cost))
end

function Testziqiao_wu_phases:testLiuliCancelDoesNotDiscard()
  local p1, p2 = p(1), p(2)
  setGeneral(p1, "ziqiao_heg__wu006")
  clearCards(p1)
  clearCards(p2)
  local near = table.find(room().alive_players, function(pl)
    return pl ~= p1 and pl ~= p2 and not pl:isRemoved() and p1:distanceTo(pl) == 1
  end)
  lu.assertNotNil(near)
  inRoom(function() p1.hp = p1.maxHp; p2.hp = p2.maxHp; near.hp = near.maxHp end)
  local cost = give(p1, "ziqiao_test__blank_basic", Card.Spade)
  local slash = give(p2, "ziqiao__slash", Card.Spade)
  -- 取消转移目标：不支付弃牌，原【杀】仍以大乔为目标。
  FkTest.setNextReplies(p1, { "" })
  inRoom(function()
    room().current = p2
    p2.phase = Player.Play
    room():useCard(UseCardData:new {
      from = p2,
      tos = { p1 },
      card = Fk:getCardById(slash),
      extra_data = {},
    })
  end)
  lu.assertTrue(table.contains(p1:getCardIds("he"), cost))
  lu.assertEquals(p1.hp, p1.maxHp - 1)
end

function Testziqiao_wu_phases:testQianxunCancelsOnlyWhenAnotherLegalTargetRemains()
  local p1, p2, p3 = p(1), p(2), p(3)
  setGeneral(p1, "ziqiao_heg__wu007")
  clearCards(p1)
  clearCards(p2)
  clearCards(p3)
  inRoom(function() H.clear(room()) end)

  -- 单目标锦囊，p3 是尚未指定的合法目标：取消 p1 这个目标。
  local indulgence = give(p2, "ziqiao__indulgence", Card.Heart)
  inRoom(function()
    room().current = p2
    p2.phase = Player.Play
    room():useCard(UseCardData:new {
      from = p2,
      tos = { p1 },
      card = Fk:getCardById(indulgence),
      extra_data = {},
    })
  end)
  lu.assertEquals(#p1:getCardIds(Player.Judge), 0)
  lu.assertEquals(p1:usedSkillTimes(QIANXUN, Player.HistoryTurn), 1)

  -- 同回合第二次成为锦囊目标：机会已消耗，不再取消。
  local second = give(p2, "ziqiao__indulgence", Card.Heart)
  inRoom(function()
    room().current = p2
    p2.phase = Player.Play
    room():useCard(UseCardData:new {
      from = p2,
      tos = { p1 },
      card = Fk:getCardById(second),
      extra_data = {},
    })
  end)
  lu.assertEquals(#p1:getCardIds(Player.Judge), 1)

  clearCards(p1, "j")
  inRoom(function() room():clearHistory(Player.HistoryTurn) end)
  local nextTurn = give(p2, "ziqiao__indulgence", Card.Heart)
  use(p2, Fk:getCardById(nextTurn), { p1 })
  lu.assertEquals(#p1:getCardIds(Player.Judge), 0)
  lu.assertEquals(p1:usedSkillTimes(QIANXUN, Player.HistoryTurn), 1)
end

function Testziqiao_wu_phases:testQianxunSilentlyConsumesFirstTrickWithoutAnotherTarget()
  local p1, p2 = p(1), p(2)
  local r = room()
  local name = "ziqiao__skill_wu007_1"
  setGeneral(p1, "ziqiao_heg__wu007")
  clearCards(p1)
  clearCards(p2)
  local notified, logged = 0, 0
  local notify, sendLog = r.notifySkillInvoked, r.sendLog
  r.notifySkillInvoked = function(self, player, skillName, ...)
    if skillName == name then notified = notified + 1 end
    return notify(self, player, skillName, ...)
  end
  r.sendLog = function(self, log, ...)
    if log.arg == name then logged = logged + 1 end
    return sendLog(self, log, ...)
  end
  local indulgence = give(p2, "ziqiao__indulgence", Card.Heart)
  local ok, err = pcall(inRoom, function()
    r.current, p1.phase = p1, Player.Play
    r:useCard { from = p1, tos = { p1 }, card = Fk:cloneCard("ex_nihilo") }
    lu.assertEquals(p1:usedSkillTimes(name, Player.HistoryTurn), 0)
    r:useCard { from = p2, tos = { p1 }, card = Fk:getCardById(indulgence) }
  end)
  r.notifySkillInvoked, r.sendLog = notify, sendLog
  assert(ok, err)
  lu.assertEquals(notified, 0)
  lu.assertEquals(logged, 0)
  lu.assertEquals(#p1:getCardIds(Player.Judge), 1)
end

function Testziqiao_wu_phases:testQianxunCountsDelayedTrickBeforeImperialOrderRevealsLuXun()
  local target, source = p(1), p(2)
  local luXun = "ziqiao_heg__wu007"
  clearCards(target)
  inRoom(function()
    skill_test.installBlankGenerals(room(), { "wu", "shu", "wei", "qun", "han", "jin", "wei", "qun" })
    skill_test.installDualGenerals(room(), target, { main = "ziqiao_test__wu_1", deputy = luXun, kingdom = "wu" })
    target:hideGeneral(true)
    target:hideGeneral(false)
    room():setPlayerProperty(target, "kingdom", "unknown")
    source.phase = Player.Play
  end)
  lu.assertTrue(target:isFakeSkill(QIANXUN))
  lu.assertFalse(target:hasSkill(QIANXUN))
  local indulgence = give(source, "ziqiao__indulgence", Card.Heart)
  use(source, Fk:getCardById(indulgence), { target })
  lu.assertEquals(target:getCardIds("j"), { indulgence })

  local order = give(source, "ziqiao__imperial_order", Card.Club)
  inRoom(function()
    skill_test.withSkillRequests(room(), "ziqiao__imperial_order_skill", {
      askToChoice = function(_, who, params)
        lu.assertIs(who, target)
        if params.prompt == "#ziqiao__imperial_order-choice" then return "imperial_order_reveal" end
        local deputy = "revealDeputy:::" .. luXun
        lu.assertTrue(table.contains(params.choices, deputy))
        return deputy
      end,
    }, function()
      room():useCard { from = source, tos = { target }, card = Fk:getCardById(order) }
    end)
  end)
  lu.assertEquals(target.deputyGeneral, luXun)

  local surprise = give(source, "ziqiao__unexpectation", Card.Heart)
  local card = Fk:getCardById(surprise)
  inRoom(function()
    local legal = card:getAvailableTargets(source)
    lu.assertTrue(table.contains(legal, target))
    lu.assertTrue(table.find(legal, function(other) return other ~= target end) ~= nil)
  end)
  use(source, card, { target })
  lu.assertEquals(target:usedSkillTimes(QIANXUN, Player.HistoryTurn), 0)
end

function Testziqiao_wu_phases:testQianxunCountsTrickBeforeAcquiringSkill()
  local target, source = p(1), p(2)
  whiteboard(target)
  whiteboard(source)
  clearCards(target)
  inRoom(function() source.phase = Player.Play end)
  lu.assertFalse(target:isFakeSkill(QIANXUN))
  lu.assertFalse(target:hasSkill(QIANXUN))
  local first = give(source, "ziqiao__indulgence", Card.Heart)
  use(source, Fk:getCardById(first), { target })
  grant(target, QIANXUN)
  local second = give(source, "ziqiao__supply_shortage", Card.Spade)
  local card = Fk:getCardById(second)
  inRoom(function()
    local legal = card:getAvailableTargets(source)
    lu.assertTrue(table.contains(legal, target))
    lu.assertTrue(table.find(legal, function(other) return other ~= target end) ~= nil)
  end)
  use(source, card, { target })
  lu.assertEquals(target:usedSkillTimes(QIANXUN, Player.HistoryTurn), 0)
  lu.assertEquals(target:getCardIds("j"), { first, second })
end

function Testziqiao_wu_phases:testGuoseBothBranchesIndependentLimits()
  local p1, p2 = p(1), p(2)
  setGeneral(p1, "ziqiao_heg__wu006")
  clearCards(p1)
  clearCards(p2)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    p1.hp = p1.maxHp
    p2.hp = p2.maxHp
  end)
  local guoseActive = activeName(GUOSE)
  lu.assertNotNil(guoseActive)

  local function playGuose(material, branch)
    local reply
    client_room.run(room(), function(clients)
      local me = table.find(clients, function(client) return client.id == p1.id end)
      local handler = ReqPlayCard:new(me)
      handler:setup()
      lu.assertTrue(handler:skillButtonValidity(guoseActive))
      handler:selectSkill(guoseActive, { selected = true })
      local interaction = Fk.skills[guoseActive].interaction
      lu.assertEquals(interaction.spec.type, "combo")
      lu.assertEquals(interaction.spec.choices, { branch })
      lu.assertFalse(handler:targetValidity(p2.id), "先选转换材料")
      lu.assertTrue(handler:cardValidity(material))
      handler:selectCard(material, { selected = true })
      lu.assertTrue(handler:targetValidity(p2.id))
      handler:selectTarget(p2.id, { selected = true })
      lu.assertTrue(handler:feasible())
      local notify = ClientInstance.notifyUI
      ClientInstance.notifyUI = function(_, command, payload)
        if command == "ReplyToServer" then reply = payload end
      end
      local ok, err = pcall(function() handler:doOKButton() end)
      ClientInstance.notifyUI = notify
      if not ok then error(err, 0) end
      handler:_finish()
    end)
    lu.assertNotNil(reply)
    lu.assertEquals(reply.interaction_data, branch)
    inRoom(function() room():handleUseCardReply(p1, reply) end)
  end

  -- 分支 1：方片当【乐不思蜀】，然后摸一张。
  local diamond = give(p1, "ziqiao_test__blank_basic", Card.Diamond)
  local before = p1:getHandcardNum()
  playGuose(diamond, "ziqiao__skill_wu006_1-use")
  lu.assertEquals(p2:getCardIds(Player.Judge)[1] ~= nil, true)
  lu.assertEquals(p1:getMark("ziqiao__skill_wu006_1_use-phase"), 1)
  lu.assertEquals(p1:getMark("ziqiao__skill_wu006_1_discard-phase"), 0)
  lu.assertEquals(p1:getHandcardNum(), before)

  -- 已用分支不能再次发动：新方片不应再产生第二张【乐不思蜀】。
  local extra = give(p1, "ziqiao_test__blank_basic", Card.Diamond)
  activate(p1, guoseActive, { p2 }, { extra }, "ziqiao__skill_wu006_1-use")
  lu.assertEquals(#p2:getCardIds(Player.Judge), 1)
  lu.assertEquals(p1:getMark("ziqiao__skill_wu006_1_use-phase"), 1)

  -- 分支 2：弃方片 + 场上延时锦囊，然后摸一张；分支 1 已限次不影响本分支。
  local second = give(p1, "ziqiao_test__blank_basic", Card.Diamond)
  local before2 = p1:getHandcardNum()
  playGuose(second, "ziqiao__skill_wu006_1-discard")
  lu.assertEquals(#p2:getCardIds(Player.Judge), 0)
  lu.assertEquals(p1:getMark("ziqiao__skill_wu006_1_discard-phase"), 1)
  lu.assertEquals(p1:getHandcardNum(), before2)
end

function Testziqiao_wu_phases:testDuanbingExtraTargetAndExtraJink()
  local p1, p2 = p(1), p(2)
  setGeneral(p1, "ziqiao_heg__wu016")
  clearCards(p1)
  clearCards(p2)
  local near = table.find(room().alive_players, function(pl)
    return pl ~= p1 and pl ~= p2 and not pl:isRemoved() and p1:distanceTo(pl) == 1
  end)
  lu.assertNotNil(near)
  clearCards(near)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    p1.hp = p1.maxHp
    p2.hp = p2.maxHp
    near.hp = near.maxHp
  end)
  local slash = give(p1, "ziqiao__slash", Card.Spade)
  -- 第一段：原目标 p2 不在距离 1；短兵额外加入距离 1 的 near。两者都无【闪】。
  FkTest.setNextReplies(p1, { FkTest.ReplyChoosePlayer({ near }) })
  FkTest.setNextReplies(p2, { "" })
  FkTest.setNextReplies(near, { "" })
  inRoom(function()
    room():useCard(UseCardData:new {
      from = p1,
      tos = { p2 },
      card = Fk:getCardById(slash),
      extra_data = {},
    })
  end)
  lu.assertEquals(p2.hp, p2.maxHp - 1)
  lu.assertEquals(near.hp, near.maxHp - 1)

  -- 额外【闪】数需求本轮未通过：对距离 1 的目标使用一张【杀】，目标一张【闪】
  -- 仍抵消成功；怀疑 fixedResponseTimesList 未传播到 CardEffectData，待下轮核对。
end

function Testziqiao_wu_phases:testFenxunDistancePersistsAfterLosingSkill()
  local p1, p3 = p(1), p(3)
  setGeneral(p1, "ziqiao_heg__wu016")
  clearCards(p1)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    p1.hp = p1.maxHp
    p3.hp = p3.maxHp
  end)
  local fenxunActive = activeName(FENXUN)
  lu.assertNotNil(fenxunActive)
  local before = p1:distanceTo(p3)
  lu.assertTrue(before > 1)
  local cost = give(p1, "ziqiao_test__blank_basic", Card.Spade)
  activate(p1, fenxunActive, { p3 }, { cost })
  lu.assertEquals(p1:getMark(H.FENXUN_MARK), p3.id)
  lu.assertEquals(p1:distanceTo(p3), 1)
  lu.assertEquals(p3:distanceTo(p1), 1)

  -- 失去奋迅后，模式级距离技能仍按本回合标记保持为 1。
  inRoom(function()
    room():handleAddLoseSkills(p1, "-" .. FENXUN, nil, false, true)
  end)
  lu.assertFalse(p1:hasSkill(FENXUN))
  lu.assertEquals(p1:distanceTo(p3), 1)
  lu.assertEquals(p3:distanceTo(p1), 1)
end

function Testziqiao_wu_phases:testDushiPublicDiscardSuitsAndClientFilter()
  local p1 = p(1)
  setGeneral(p1, "ziqiao_heg__wu007")
  clearCards(p1)
  inRoom(function() H.clear(room()) end)
  local heart = give(p1, "ziqiao_test__blank_basic", Card.Heart)
  inRoom(function() room():throwCard({ heart }, "test", p1, p1) end)
  lu.assertTrue(H.hasSuit(p1, Card.Heart))

  -- 公开标记到真实 ClientPlayer；度势筛选读同一份数据。
  local cp = ClientInstance:getPlayerById(p1.id)
  lu.assertNotNil(cp)
  lu.assertTrue(H.hasSuit(cp, Card.Heart))
  local spade = give(p1, "ziqiao_test__blank_basic", Card.Spade)
  local active = Fk.skills[activeName(DUSHI)]
  lu.assertNotNil(active)
  lu.assertFalse(active:cardFilter(cp, heart, {}, {}))
  lu.assertTrue(active:cardFilter(cp, spade, {}, {}))

  -- X 取【火烧连营】当前目标数；默认无队列关系时下家一名。
  local Heg = require "packages.hegemony.util"
  local prev = p1:getNextAlive()
  local expected = table.filter(room().alive_players, function(pl)
    return pl == prev or Heg.inFormationRelation(prev, pl)
  end)
  local skel = Fk.skill_skels[DUSHI]
  lu.assertNotNil(skel and skel.burningTargetsFor)
  lu.assertEquals(#expected, #skel.burningTargetsFor(p1))
  lu.assertTrue(#expected > 0)
end

local function prepareDushiFollowUp()
  local actor, target = p(1), p(2)
  setGeneral(actor, "ziqiao_heg__wu007")
  inRoom(function()
    for i = 2, #room().players do
      local pl = p(i)
      local kingdom = i == 2 and "qun" or "wei"
      room():setPlayerProperty(pl, "kingdom", kingdom)
      room():setPlayerMark(pl, "__heg_kingdom", kingdom)
    end
    H.clear(room())
  end)
  clearCards(target)
  for _, suit in ipairs({ Card.Spade, Card.Heart, Card.Club, Card.Diamond }) do
    local id = give(actor, "ziqiao_test__blank_basic", suit)
    inRoom(function() room():throwCard({ id }, "test", actor, actor) end)
  end
  lu.assertTrue(H.allSuits(actor))
  local targets = Fk.skill_skels[DUSHI].burningTargetsFor(target)
  lu.assertTrue(#targets > 1)
  return actor, target, targets
end

local function resolveDushiFollowUp(actor, target, reply)
  local prompts = {}
  FkTest.setRoomBreakpoint(target, "AskForUseActiveSkill", function(data)
    if data[1] == "choose_cards_skill" and data[4].skillName == DUSHI then
      table.insert(prompts, { data[2], data[3], data[4].min_num, data[4].num, data[4].pattern, data[4].include_equip })
    end
    return false
  end)
  if reply ~= nil then FkTest.setNextReplies(target, { reply }) end
  FkTest.setNextReplies(actor, { FkTest.ReplyChoosePlayer({ target }) })
  inRoom(function()
    Fk.skills[activeName(DUSHI)]:afterUse(actor, { card = Fk:cloneCard("ziqiao__await_exhausted") })
  end)
  return prompts
end

local function checkDushiDecline(suit)
  local actor, target, targets = prepareDushiFollowUp()
  local x = #targets
  for _ = 1, x do give(target, "ziqiao_test__blank_basic", suit) end
  local hand, hp = target:getCardIds("h"), targets[1].hp
  lu.assertEquals(resolveDushiFollowUp(actor, target, ""), {
    { "#ziqiao__skill_wu007_2-burn:::" .. x, true, x, x, ".|.|red", true },
  })
  lu.assertEquals(target:getCardIds("h"), hand)
  lu.assertEquals(targets[1].hp, hp)
end

function Testziqiao_wu_phases:testDushiBlackHandStillGetsOptionalRequest()
  checkDushiDecline(Card.Spade)
end

function Testziqiao_wu_phases:testDushiRedHandCanDeclineSameRequest()
  checkDushiDecline(Card.Heart)
end

local function equipDushiWeapon(target, suit)
  local id = give(target, "qinggang_sword", suit)
  inRoom(function() room():moveCardTo(id, Card.PlayerEquip, target, fk.ReasonJustMove, "test") end)
  lu.assertEquals(room():getCardArea(id), Card.PlayerEquip)
  return id
end

function Testziqiao_wu_phases:testDushiSkipsWhenPublicCardsCannotCoverCost()
  local actor, target, targets = prepareDushiFollowUp()
  for _ = 1, #targets - 1 do give(target, "ziqiao_test__blank_basic", Card.Heart) end
  equipDushiWeapon(target, Card.Spade)
  lu.assertEquals(resolveDushiFollowUp(actor, target, ""), {})
end

function Testziqiao_wu_phases:testDushiRequiresDistinctOwnedRedCards()
  local actor, target, targets = prepareDushiFollowUp()
  local red = {}
  for _ = 1, #targets - 1 do table.insert(red, give(target, "ziqiao_test__blank_basic", Card.Heart)) end
  local black = give(target, "ziqiao_test__blank_basic", Card.Spade)
  local other = give(actor, "ziqiao_test__blank_basic", Card.Heart)
  local hand, hp = target:getCardIds("h"), targets[1].hp
  for _, last in ipairs({ black, red[1], other }) do
    local reply = table.simpleClone(red)
    table.insert(reply, last)
    lu.assertEquals(#resolveDushiFollowUp(actor, target, FkTest.ReplyChooseCards(reply)), 1)
    lu.assertEquals(target:getCardIds("h"), hand)
    lu.assertTrue(room():getCardOwner(other) == actor)
    lu.assertEquals(targets[1].hp, hp)
  end
end

function Testziqiao_wu_phases:testDushiBurningCampsRealUse()
  local actor, target, targets = prepareDushiFollowUp()
  local red = { equipDushiWeapon(target, Card.Diamond) }
  for _ = 1, #targets - 1 do table.insert(red, give(target, "ziqiao_test__blank_basic", Card.Heart)) end
  local before = targets[1].hp
  lu.assertEquals(#resolveDushiFollowUp(actor, target, FkTest.ReplyChooseCards(red)), 1)
  lu.assertTrue(targets[1].hp < before)
  for _, id in ipairs(red) do lu.assertEquals(room():getCardArea(id), Card.DiscardPile) end
end

local function placeDushiCargo(player, suit)
  local ox = give(player, "ziqiao__wooden_ox", Card.Diamond, 5)
  local cargo = give(player, "ziqiao_test__blank_basic", suit)
  inRoom(function()
    room():moveCardTo(ox, Card.PlayerEquip, player, fk.ReasonJustMove, "test")
    player:addToPile("$sa_carriage", cargo, false, "test")
  end)
  return ox, cargo
end

function Testziqiao_wu_phases:testDushiUsesOnlyEligibleCardUnderWoodenOx()
  local actor = prepareDushiFollowUp()
  clearCards(actor)
  local ox, cargo = placeDushiCargo(actor, Card.Heart)
  local diamond = give(actor, "ziqiao_test__blank_basic", Card.Diamond)
  inRoom(function()
    room().current, actor.phase = actor, Player.Play
    H.clear(room())
    room():throwCard({ diamond }, "test", actor, actor)
  end)
  local reply
  client_room.run(room(), function(clients)
    local handler = ReqPlayCard:new(clients[actor.seat])
    handler:setup()
    lu.assertTrue(handler:skillButtonValidity(DUSHI))
    handler:selectSkill(DUSHI, { selected = true })
    lu.assertNotNil(handler.scene:getAllItems("CardItem")[cargo])
    lu.assertTrue(handler:cardValidity(cargo))
    lu.assertFalse(handler:cardValidity(ox))
    handler:selectCard(cargo, { selected = true })
    if handler:targetValidity(actor.id) then handler:selectTarget(actor.id, { selected = true }) end
    lu.assertTrue(handler:feasible())
    local notify = ClientInstance.notifyUI
    ClientInstance.notifyUI = function(_, command, data)
      if command == "ReplyToServer" then reply = data end
    end
    local ok, err = pcall(function() handler:doOKButton() end)
    ClientInstance.notifyUI = notify
    assert(ok, err)
    handler:_finish()
  end)
  lu.assertNotNil(reply)
  inRoom(function() room():handleUseCardReply(actor, reply) end)
  lu.assertEquals(room():getCardArea(cargo), Card.DiscardPile)
  lu.assertTrue(H.hasSuit(actor, Card.Heart))
end

local function checkDushiBurningWithCargo(suit)
  local actor, target, targets = prepareDushiFollowUp()
  local ox, cargo = placeDushiCargo(target, suit)
  local payment = { ox, cargo }
  for _ = 1, #targets - 2 do
    table.insert(payment, give(target, "ziqiao_test__blank_basic", Card.Heart))
  end
  FkTest.setRoomBreakpoint(target, "AskForUseActiveSkill", function(data)
    if data[4].skillName == DUSHI then
      lu.assertEquals(data[4].expand_pile, { cargo })
      local reply = ""
      if suit == Card.Heart then
        reply = client_room.confirmCards(room(), target, {
          skill_name = data[1], prompt = data[2], cancelable = data[3], extra_data = data[4],
        }, payment)
      end
      FkTest.setNextReplies(target, { reply })
    end
    return false
  end)
  local hp, x = targets[1].hp, #targets
  lu.assertEquals(resolveDushiFollowUp(actor, target), {
    { "#ziqiao__skill_wu007_2-burn:::" .. x, true, x, x, ".|.|red", true },
  })
  if suit == Card.Heart then
    lu.assertTrue(targets[1].hp < hp)
    for _, id in ipairs(payment) do lu.assertEquals(room():getCardArea(id), Card.DiscardPile) end
  else
    lu.assertEquals(targets[1].hp, hp)
    lu.assertEquals(target:getPile("$sa_carriage"), { cargo })
    lu.assertEquals(room():getCardArea(ox), Card.PlayerEquip)
  end
end

function Testziqiao_wu_phases:testDushiRedCargoCanPayForBurningCamps()
  checkDushiBurningWithCargo(Card.Heart)
end

function Testziqiao_wu_phases:testDushiBlackCargoGetsSameCancelableRequest()
  checkDushiBurningWithCargo(Card.Spade)
end

-- 失败回归：短兵应使距离 1 的目标需要两张【闪】。当前仅一张【闪】仍抵消成功，
-- 保留此用例供整合轮定位，不删除、不以弱断言替代。
function Testziqiao_wu_phases:testDuanbingDistanceOneTargetNeedsTwoJinks()
  local p1, p2 = p(1), p(2)
  setGeneral(p1, "ziqiao_heg__wu016")
  clearCards(p1)
  clearCards(p2)
  local near = table.find(room().alive_players, function(pl)
    return pl ~= p1 and pl ~= p2 and not pl:isRemoved() and p1:distanceTo(pl) == 1
  end)
  lu.assertNotNil(near)
  clearCards(near)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    near.hp = near.maxHp
  end)
  local slash = give(p1, "ziqiao__slash", Card.Spade)
  local jink = give(near, "ziqiao__jink", Card.Heart)
  FkTest.setNextReplies(near, { { card = jink }, "" })
  inRoom(function()
    room():useCard(UseCardData:new {
      from = p1,
      tos = { near },
      card = Fk:getCardById(slash),
      extra_data = {},
    })
  end)
  lu.assertEquals(near.hp, near.maxHp - 1)
end

return { name = "ziqiao_wu_phases" }
