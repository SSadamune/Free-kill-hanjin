-- 吴势力标准包：主动与支持组 9 技能定向验证。
-- 规则依据：docs/rules/standard-generals.md 吴区、docs/rules/generals/wu005-zhouyu.md、
-- docs/rules/generals/wu015a-zhangzhao.md、docs/rules/equipment-movement.md。
-- 夹具使用白板双将并重算 hp，避免随机初始双将的额外触发干扰。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")

local ZHI = "ziqiao__skill_wu001_1"
local QI = "ziqiao__skill_wu002_1"
local YINGZI = "ziqiao__skill_wu005_1"
local FANJIAN = "ziqiao__skill_wu005_2"
local JIEYIN = "ziqiao__skill_wu008_1"
local XIAOJI = "ziqiao__skill_wu008_2"
local YINGHUN = "ziqiao__skill_wu009_1"
local YINGHUN_CHOOSE = "#ziqiao__skill_wu009_1_choose"
local ZHIJIAN = "ziqiao__skill_wu015a_1"
local GUZHENG = "ziqiao__skill_wu015a_2"

local DEFAULT_KINGDOMS = { "wu", "wu", "wu", "wu", "wu", "wu", "wu", "wu" }

local function room() return FkTest.room end
local function p(n) return room().players[n] end

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function grant(player, name)
  inRoom(function() player.room:handleAddLoseSkills(player, name, nil, false, true) end)
end

local function clearCards(player)
  inRoom(function()
    local ids = player:getCardIds("he")
    if #ids > 0 then
      room():moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
    end
  end)
end

local function give(player, name, suit, number)
  local id
  inRoom(function()
    local card = room():printCard(name, suit or Card.Spade, number or 7)
    room():obtainCard(player, card, false, fk.ReasonJustMove)
    id = card.id
  end)
  return id
end

local function setHand(player, specs)
  clearCards(player)
  local ids = {}
  inRoom(function()
    for _, spec in ipairs(specs or {}) do
      local card = room():printCard(spec[1], spec[2] or Card.Spade, spec[3] or 1)
      room():obtainCard(player, card, false, fk.ReasonJustMove)
      table.insert(ids, card.id)
    end
  end)
  return ids
end

local function equip(player, id)
  inRoom(function() room():moveCardIntoEquip(player, id, "test", true, player) end)
end

local function activate(player, name, targets, cards)
  inRoom(function()
    room():handleUseCardReply(player, FkTest.ReplyUseSkill(name, targets, cards or {}))
  end)
end

local function setPlayPhase(player)
  inRoom(function()
    room().current = player
    player.phase = Player.Play
    room():setBanner("RoundCount", 1)
  end)
end

local function initializeGenerals(room)
  inRoom(function() skill_test.installBlankGenerals(room, DEFAULT_KINGDOMS) end)
end

local function prepare()
  local r = support.initZiqiaoRoom()
  initializeGenerals(r)
  return r
end

--- 构造真实 ClientPlayer（没有 room 字段），临时让 Fk:currentRoom() 返回
--- 客户端房间，覆盖客户端可用性/筛选回调。与服务端房间的公共字段共用，
--- players/alive_players 使用客户端副本。
local function asClient(room, fn)
  local ClientPlayer = require "ltk.client.clientplayer"
  local clients = {}
  for _, original in ipairs(room.players) do
    local copy = ClientPlayer:new(original._splayer)
    for key, value in pairs(original) do
      if key ~= "room" and key ~= "class" and key ~= "serverplayer" then copy[key] = value end
    end
    table.insert(clients, copy)
  end
  for index, player in ipairs(clients) do player.next = clients[index % #clients + 1] end
  local clientRoom = setmetatable(
    { players = clients, alive_players = clients, current = clients[1] },
    { __index = room })
  local originalRoom = Fk.currentRoom
  Fk.currentRoom = function() return clientRoom end
  local ok, err = pcall(fn, clients, clientRoom)
  Fk.currentRoom = originalRoom
  if not ok then error(err) end
end

Testziqiao_wu_support = {}
Testziqiao_wu_support.setup = prepare
Testziqiao_wu_support.tearDown = support.clearRoom

function Testziqiao_wu_support:testZhihengLimitAndAllHandExtraDraw()
  local p1 = p(1)
  grant(p1, ZHI)
  local hand = setHand(p1, {
    { "ziqiao__jink", Card.Spade, 1 },
    { "ziqiao__jink", Card.Heart, 2 },
    { "ziqiao__jink", Card.Club, 3 },
    { "ziqiao__jink", Card.Diamond, 4 },
    { "ziqiao__slash", Card.Spade, 5 },
  })
  setPlayPhase(p1)
  activate(p1, ZHI, {}, { hand[1], hand[2], hand[3], hand[4] })
  -- 至多 X=4 张；弃 4 留 1 再摸 4。
  lu.assertEquals(#p1:getCardIds("h"), 5)
end

function Testziqiao_wu_support:testZhihengDiscardingAllHandDrawsOneExtra()
  local p1 = p(1)
  grant(p1, ZHI)
  local hand = setHand(p1, {
    { "ziqiao__jink", Card.Spade, 1 },
    { "ziqiao__jink", Card.Heart, 2 },
    { "ziqiao__slash", Card.Club, 3 },
  })
  setPlayPhase(p1)
  activate(p1, ZHI, {}, hand)
  -- 弃光全部 3 张手牌，摸 3+1。
  lu.assertEquals(#p1:getCardIds("h"), 4)
end

function Testziqiao_wu_support:testZhihengCountsRedirectedHandButNotPreventedEquip()
  local user = p(1)
  grant(user, ZHI)
  grant(user, "ziqiao__skill_shu007_2")
  local hand = setHand(user, {
    { "ziqiao__strengthen_state", Card.Heart, 1 },
    { "ziqiao__jink", Card.Club, 2 },
  })
  local sword = give(user, "ziqiao__qinggang_sword")
  equip(user, sword)
  setPlayPhase(user)
  FkTest.setNextReplies(user, { FkTest.ReplyChooseCards({ sword }) })
  activate(user, ZHI, {}, { hand[1], hand[2], sword })
  lu.assertEquals(room():getCardArea(hand[1]), Card.Void)
  lu.assertEquals(room():getCardArea(hand[2]), Card.DiscardPile)
  lu.assertEquals(room():getCardArea(sword), Card.PlayerEquip)
  -- 两张手牌均计入，另加弃光手牌的一张。被防止移动的装备不计入。
  lu.assertEquals(user:getHandcardNum(), 3)
  lu.assertEquals(user:usedSkillTimes(ZHI, Player.HistoryPhase), 1)
end

function Testziqiao_wu_support:testYingziDrawAndHandLimit()
  local p1 = p(1)
  grant(p1, YINGZI)
  inRoom(function() p1.hp = 2 end)
  lu.assertEquals(inRoom(function() return p1:getMaxCards() end), p1.maxHp)
  local n
  inRoom(function()
    local data = { n = 2 }
    room().logic:trigger(fk.DrawNCards, p1, data)
    n = data.n
  end)
  lu.assertEquals(n, 3)
end

function Testziqiao_wu_support:testYinghunDrawThenDiscard()
  local p1, p2 = p(1), p(2)
  grant(p1, YINGHUN)
  clearCards(p2)
  inRoom(function()
    p1.maxHp = 4
    p1.hp = 2
    p1.phase = Player.Start
  end)
  asClient(room(), function(clients)
    local text = Fk:getDescription(YINGHUN, "zh_CN", clients[1])
    lu.assertEquals(text, Fk:translate(":" .. YINGHUN, "zh_CN"))
    lu.assertStrContains(text, "摸X张牌")
    lu.assertStrContains(text, "弃置X张牌")
  end)
  local oldDiscard = room().askToDiscard
  local reply = FkTest.ReplyUseSkill(YINGHUN_CHOOSE, { p2 })
  reply.interaction_data = "#ziqiao__skill_wu009_1-draw:::2"
  FkTest.setNextReplies(p1, { reply })
  skill_test.withSkillRequests(room(), YINGHUN, {
    askToDiscard = function(self, player, params)
      lu.assertEquals(params.prompt, "#ziqiao__skill_wu009_1-throw:::1")
      local id = player:getCardIds("h")[1]
      self:throwCard({ id }, params.skill_name, player, player)
      return { id }
    end,
  }, function()
    inRoom(function()
      room().logic:trigger(fk.EventPhaseStart, p1, PhaseData:new {
        who = p1, reason = "game_rule", phase = Player.Start,
      })
    end)
  end)
  lu.assertIs(room().askToDiscard, oldDiscard)
  -- X=2：摸 2 后弃 1，净得 1 张。
  lu.assertEquals(#p2:getCardIds("h"), 1)
end

function Testziqiao_wu_support:testFanjianAcceptDiscardsHandAndEquip()
  local p1, p2 = p(1), p(2)
  grant(p1, FANJIAN)
  clearCards(p1)
  clearCards(p2)
  local shown = give(p1, "ziqiao__jink", Card.Spade, 7)
  give(p2, "ziqiao__jink", Card.Spade, 3)
  give(p2, "ziqiao__jink", Card.Spade, 4)
  give(p2, "ziqiao__slash", Card.Club, 5)
  local spadeEquip = give(p2, "ziqiao__qinggang_sword", Card.Spade, 6)
  equip(p2, spadeEquip)
  setPlayPhase(p1)

  local oldShow, oldChoice = room().showCards, room().askToChoice
  local showedEquip = false
  room().showCards = function(self, cards, from, proposer)
    if from == p2 then
      for _, id in ipairs(Card:getIdList(cards)) do
        if table.contains(p2:getCardIds("e"), id) then showedEquip = true end
      end
    end
    return oldShow(self, cards, from, proposer)
  end
  room().askToChoice = function(self, player, params)
    if params.skill_name ~= FANJIAN then return oldChoice(self, player, params) end
    lu.assertIs(player, p2)
    lu.assertEquals(#params.choices, 2)
    return "#ziqiao__skill_wu005_2-accept"
  end
  local ok, err = pcall(function() activate(p1, FANJIAN, { p2 }, { shown }) end)
  room().showCards, room().askToChoice = oldShow, oldChoice
  assert(ok, err)

  -- 展示的是手牌，不含装备；弃置范围含 3 张黑桃手牌 + 1 张黑桃装备。
  lu.assertFalse(showedEquip)
  lu.assertEquals(#p2:getCardIds("h"), 1) -- 仅剩非黑桃【杀】
  lu.assertEquals(#p2:getCardIds("e"), 0)
  lu.assertEquals(p2.hp, p2.maxHp)
end

function Testziqiao_wu_support:testFanjianCanRefuseAndLoseHp()
  local p1, p2 = p(1), p(2)
  grant(p1, FANJIAN)
  clearCards(p1)
  clearCards(p2)
  local shown = give(p1, "ziqiao__jink", Card.Heart, 7)
  give(p2, "ziqiao__jink", Card.Heart, 3)
  give(p2, "ziqiao__jink", Card.Heart, 4)
  setPlayPhase(p1)
  inRoom(function() p2.hp = p2.maxHp end)

  local oldChoice = room().askToChoice
  room().askToChoice = function(self, player, params)
    if params.skill_name ~= FANJIAN then return oldChoice(self, player, params) end
    return "#ziqiao__skill_wu005_2-lose"
  end
  local ok, err = pcall(function() activate(p1, FANJIAN, { p2 }, { shown }) end)
  room().askToChoice = oldChoice
  assert(ok, err)
  lu.assertEquals(p2.hp, p2.maxHp - 1)
  lu.assertEquals(#p2:getCardIds("h"), 3) -- 展示牌已交给其，未弃置
  local assertMoveViews = __dofile("../../../tests/support/move_visibility.lua")
  assertMoveViews(shown, Card.PlayerHand, Card.PlayerHand, room().players)
end

function Testziqiao_wu_support:testFanjianStillAsksWithOnlyOneMatchingCard()
  local p1, p2 = p(1), p(2)
  grant(p1, FANJIAN)
  clearCards(p1)
  clearCards(p2)
  local shown = give(p1, "ziqiao__jink", Card.Heart, 7)
  give(p2, "ziqiao__jink", Card.Club, 3)
  setPlayPhase(p1)
  local before = p2.hp

  local asked = 0
  skill_test.withSkillRequests(room(), FANJIAN, {
    askToChoice = function(self, player, params, original)
      asked = asked + 1
      lu.assertIs(player, p2)
      lu.assertEquals(params.choices, { "#ziqiao__skill_wu005_2-lose" })
      lu.assertEquals(#params.all_choices, 2)
      return original(self, player, params)
    end,
  }, function()
    FkTest.setNextReplies(p2, { { "#ziqiao__skill_wu005_2-lose" } })
    activate(p1, FANJIAN, { p2 }, { shown })
  end)
  lu.assertEquals(asked, 1)
  lu.assertEquals(p2.hp, before - 1)
  lu.assertEquals(p2:getHandcardNum(), 2)
end

function Testziqiao_wu_support:testFanjianMainPlaceData()
  lu.assertTrue(Fk.skills[FANJIAN]:hasTag(Skill.MainPlace))
  local general = Fk.generals["ziqiao_heg__wu005"]
  lu.assertEquals(general.mainMaxHpAdjustedValue, -1)
  lu.assertEquals(general.deputyMaxHpAdjustedValue, 0)
end

function Testziqiao_wu_support:testJieyinPlacesEquipFromHandAndDrawer()
  local p1, p2 = p(1), p(2)
  grant(p1, JIEYIN)
  clearCards(p1)
  clearCards(p2)
  inRoom(function() p1.hp = 3; p2.hp = 2 end)
  local sword = give(p1, "ziqiao__qinggang_sword", Card.Spade, 5)
  setPlayPhase(p1)

  local reply = FkTest.ReplyUseSkill(JIEYIN, { p2 }, { sword })
  reply.interaction_data = "#ziqiao__skill_wu008_1-place"
  inRoom(function() room():handleUseCardReply(p1, reply) end)

  -- 手牌来源置入目标空栏；你体力较大，你摸，其回复。
  lu.assertEquals(room():getCardOwner(sword).id, p2.id)
  lu.assertEquals(room():getCardArea(sword), Card.PlayerEquip)
  lu.assertEquals(#p1:getCardIds("h"), 1)
  lu.assertEquals(p2.hp, 3)
end

function Testziqiao_wu_support:testXiaojiDrawsMoreOutsideOwnTurn()
  local p1, p2 = p(1), p(2)
  grant(p2, XIAOJI)
  clearCards(p2)
  inRoom(function() p2.hp = p2.maxHp end)
  local oldInvoke = room().askToSkillInvoke
  room().askToSkillInvoke = function() return true end

  local out = give(p2, "ziqiao__qinggang_sword", Card.Spade, 5)
  equip(p2, out)
  inRoom(function() room().current = p1 end)
  local before = #p2:getCardIds("h")
  inRoom(function() room():throwCard({ out }, "test", p2, p2) end)
  lu.assertEquals(#p2:getCardIds("h"), before + 2)

  local inside = give(p2, "ziqiao__eight_diagram", Card.Heart, 2)
  equip(p2, inside)
  inRoom(function() room().current = p2 end)
  before = #p2:getCardIds("h")
  inRoom(function() room():throwCard({ inside }, "test", p2, p2) end)
  lu.assertEquals(#p2:getCardIds("h"), before + 1)
  room().askToSkillInvoke = oldInvoke
end

function Testziqiao_wu_support:testXiaojiTriggersOnceWhenDrowningDiscardsTwoEquipment()
  local actor, owner = p(1), p(2)
  grant(owner, XIAOJI)
  clearCards(owner)
  equip(owner, give(owner, "ziqiao__qinggang_sword"))
  equip(owner, give(owner, "ziqiao__eight_diagram"))
  local asks = 0
  local oldAsk, oldInvoke = room().askToChoice, room().askToSkillInvoke
  room().askToChoice = function(self, who, params)
    if params.skill_name == "ziqiao__drowning" then return "ziqiao__drowning_throw" end
    return oldAsk(self, who, params)
  end
  room().askToSkillInvoke = function(self, who, params)
    if params.skill_name ~= XIAOJI then return oldInvoke(self, who, params) end
    asks = asks + 1
    return true
  end
  inRoom(function()
    room().current = actor
    room():useCard { from = actor, tos = { owner }, card = Fk:cloneCard("ziqiao__drowning") }
  end)
  room().askToChoice, room().askToSkillInvoke = oldAsk, oldInvoke
  lu.assertEquals(#owner:getCardIds("e"), 0)
  lu.assertEquals(asks, 1)
  lu.assertEquals(owner:getHandcardNum(), 2)
end

function Testziqiao_wu_support:testZhijianHandAndEquipSources()
  local p1, p2 = p(1), p(2)
  grant(p1, ZHIJIAN)
  clearCards(p1)
  clearCards(p2)
  local fromHand = give(p1, "ziqiao__qinggang_sword", Card.Spade, 5)
  setPlayPhase(p1)
  activate(p1, ZHIJIAN, { p2 }, { fromHand })
  lu.assertEquals(room():getCardOwner(fromHand).id, p2.id)
  lu.assertEquals(room():getCardArea(fromHand), Card.PlayerEquip)
  lu.assertEquals(#p1:getCardIds("h"), 1) -- 手牌来源：你摸

  local fromEquip = give(p1, "ziqiao__eight_diagram", Card.Heart, 2)
  equip(p1, fromEquip)
  local beforeP2 = #p2:getCardIds("h")
  activate(p1, ZHIJIAN, { p2 }, { fromEquip })
  lu.assertEquals(room():getCardOwner(fromEquip).id, p2.id)
  lu.assertEquals(#p2:getCardIds("h"), beforeP2 + 1) -- 装备来源：其摸
end

function Testziqiao_wu_support:testGuzhengGivesOneAndTakesUpToThree()
  local p1, p2 = p(1), p(2)
  grant(p1, GUZHENG)
  clearCards(p1)
  clearCards(p2)
  local ids = setHand(p2, {
    { "ziqiao__slash", Card.Spade, 1 },
    { "ziqiao__jink", Card.Heart, 2 },
    { "ziqiao__jink", Card.Club, 3 },
    { "ziqiao__slash", Card.Diamond, 4 },
    { "ziqiao__slash", Card.Spade, 5 },
  })
  inRoom(function() p1.hp = p1.maxHp end)

  local request
  FkTest.setRoomBreakpoint(p1, "CustomDialog", function(data)
    request = data
    return false
  end)
  FkTest.setNextReplies(p1, {
    FkTest.ReplyChoosePlayer({ p2 }), ids[1], { ids[2], ids[3], ids[4] },
  })
  inRoom(function() room():throwCard(ids, "test", p2, p2) end)

  lu.assertNotNil(request)
  lu.assertEquals(request.component.url, "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/GuzhengGainBox.qml")
  lu.assertItemsEquals(request.component.prop.cards, { ids[2], ids[3], ids[4], ids[5] })
  lu.assertEquals(request.component.prop.maxGain, 3)
  lu.assertEquals(p2:getCardIds("h"), { ids[1] })
  lu.assertItemsEquals(p1:getCardIds("h"), { ids[2], ids[3], ids[4] })
  lu.assertEquals(room():getCardArea(ids[5]), Card.DiscardPile)
end

function Testziqiao_wu_support:testGuzhengChoosesOwnerWhenMultipleDiscarders()
  local p1, p2, p3 = p(1), p(2), p(3)
  grant(p1, GUZHENG)
  clearCards(p1)
  local ids2 = setHand(p2, {
    { "ziqiao__slash", Card.Spade, 1 },
    { "ziqiao__jink", Card.Heart, 2 },
  })
  local ids3 = setHand(p3, {
    { "ziqiao__slash", Card.Club, 3 },
    { "ziqiao__jink", Card.Diamond, 4 },
  })
  inRoom(function() p1.hp = p1.maxHp end)

  local ownerAsked = false
  FkTest.setNextReplies(p1, { ids3[1], { ids3[2] } })
  skill_test.withSkillRequests(room(), GUZHENG, {
    askToChoosePlayers = function(self, player, params)
      ownerAsked = true
      lu.assertItemsEquals(table.map(params.targets, Util.IdMapper), { p2.id, p3.id })
      return { p3 }
    end,
  }, function()
    inRoom(function()
      room():moveCards({
        ids = ids2, from = p2, toArea = Card.DiscardPile,
        moveReason = fk.ReasonDiscard, proposer = p2,
      }, {
        ids = ids3, from = p3, toArea = Card.DiscardPile,
        moveReason = fk.ReasonDiscard, proposer = p3,
      })
    end)
  end)

  lu.assertTrue(ownerAsked)
  lu.assertEquals(#p2:getCardIds("h"), 0)
  lu.assertEquals(#p3:getCardIds("h"), 1)
  lu.assertEquals(#p1:getCardIds("h"), 1)
  lu.assertEquals(room():getCardArea(ids2[1]), Card.DiscardPile)
  lu.assertEquals(room():getCardArea(ids2[2]), Card.DiscardPile)
end

function Testziqiao_wu_support:testJieyinClientCanUseWithoutRoom()
  local p1 = p(1)
  grant(p1, JIEYIN)
  clearCards(p1)
  clearCards(p(2))
  local sword = give(p1, "ziqiao__qinggang_sword", Card.Spade, 5)

  asClient(room(), function(clients)
    local me = clients[1]
    lu.assertNil(me.room)
    local handler = require("ltk.core.request_type.play_card"):new(me)
    handler:setup()
    lu.assertTrue(handler:skillButtonValidity(JIEYIN))
    handler:selectSkill(JIEYIN, { selected = true })
    lu.assertTrue(table.contains(Fk.skills[JIEYIN].interaction.spec.choices, "#ziqiao__skill_wu008_1-place"))
    lu.assertTrue(handler:cardValidity(sword))
    handler:selectCard(sword, { selected = true })
    lu.assertFalse(handler:feasible())
    lu.assertTrue(handler:targetValidity(clients[2].id))
    handler:selectTarget(clients[2].id, { selected = true })
    lu.assertTrue(handler:feasible())
    handler:_finish()
  end)
end

function Testziqiao_wu_support:testZhijianClientCandidatesWithoutRoom()
  local p1 = p(1)
  grant(p1, ZHIJIAN)
  clearCards(p1)
  clearCards(p(2))
  local sword = give(p1, "ziqiao__qinggang_sword", Card.Spade, 5)

  asClient(room(), function(clients)
    local me = clients[1]
    lu.assertNil(me.room)
    local skill = Fk.skills[ZHIJIAN]
    lu.assertTrue(skill:canUse(me))
    lu.assertTrue(skill:cardFilter(me, sword, {}, {}))
    lu.assertTrue(skill:targetFilter(me, clients[2], {}, { sword }))
  end)
end

function Testziqiao_wu_support:testQixiViewAsDismantlement()
  local p1 = p(1)
  grant(p1, QI)
  local black = give(p1, "ziqiao__slash", Card.Spade, 9)
  local card = Fk.skills[QI]:viewAs(p1, { black })
  lu.assertNotNil(card)
  lu.assertEquals(card.name, "ziqiao__dismantlement")
  lu.assertEquals(card.skillName, QI)
end

return { name = "ziqiao_wu_support" }
