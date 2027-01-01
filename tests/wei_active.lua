-- 魏势力主动/距离技能：长驱、伪溃、强袭、驱虎。
-- 夹具使用明确白板双将并重算 hp，避免随机真实双将的技能在嵌套【杀】时额外询问。
-- 输入通过官方 FkTest 回复队列；不替换 useVirtualCard/room:useCard/damage。
local prohibitDiscard = __dofile("../../../tests/support/prohibit_discard.lua")
local support = __dofile("../../../tests/support/hegemony.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local ReqPlayCard = require "ltk.core.request_type.play_card"

local WEIKUI = "ziqiao__skill_wei011_1"
local QIANGXI = "ziqiao__skill_wei012_1"
local QIANGXI_OPT_DISCARD = "#ziqiao__skill_wei012_1-discard"
local QUHU = "ziqiao__skill_wei013_1"
local H = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wei_history"

local DEFAULT_KINGDOMS = { "wei", "wei", "wei", "wei", "wei", "wei", "wei", "wei" }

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

local function equip(player, name, suit, number)
  local id
  inRoom(function()
    local card = room():printCard(name, suit or Card.Spade, number or 7)
    room():moveCardTo(card, Card.PlayerEquip, player, fk.ReasonJustMove, "test", nil, false)
    id = card.id
  end)
  return id
end

local function activate(player, name, targets, option)
  inRoom(function()
    local reply = FkTest.ReplyUseSkill(name, targets, {})
    reply.interaction_data = option
    room():handleUseCardReply(player, reply)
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
  inRoom(function()
    for i, pl in ipairs(room.players) do
      local kingdom = DEFAULT_KINGDOMS[i] or "wei"
      pl:revealGeneral(false, true)
      pl:revealGeneral(true, true)
      room:changeHero(pl, "ziqiao_test__" .. kingdom .. "_2", true, true, false, false, false)
      room:changeHero(pl, "ziqiao_test__" .. kingdom .. "_1", true, false, false, false, false)
      pl.kingdom = kingdom
      room:setPlayerProperty(pl, "kingdom", kingdom)
      room:setPlayerMark(pl, "__heg_general", pl.general)
      room:setPlayerMark(pl, "__heg_deputy", pl.deputyGeneral)
      room:setPlayerMark(pl, "__heg_kingdom", kingdom)
      room:setPlayerMark(pl, "__heg_init_kingdom", kingdom)
      room:setPlayerMark(pl, "__heg_wild", 0)
      -- changeHero 期间 getGeneralMaxHp() 读取 __heg_general/__heg_deputy；
      -- 标记写入白板双将后重算，避免体力上限随随机初始双将变化。
      pl.maxHp = pl:getGeneralMaxHp()
      pl.hp = pl.maxHp
    end
  end)
end

--- 记录真实 CardUseFinished，不替换使用流程。
local function installUseProbe(uses)
  local key = "__ziqiao_wei_active_use_probe"
  local skel = fk.CreateSkill { name = "#ziqiao_wei_active_use_probe" }
  skel:addEffect(fk.CardUseFinished, {
    global = true,
    can_refresh = function(self, event, target, player, data)
      return type(data) == "table" and not data[key]
        and data.card ~= nil and data.card.trueName == "slash"
    end,
    on_refresh = function(self, event, target, player, data)
      data[key] = true
      table.insert(uses, {
        from = data.from,
        tos = table.simpleClone(data.tos or {}),
        card = data.card,
        skillName = data.card.skillName,
        extraUse = data.extraUse == true,
      })
    end,
  })
  local skill = skel:createSkill()
  Fk.skills[skel.name] = skill
  inRoom(function() room():addSkill(skill) end)
end

local function prepare()
  local room = support.initZiqiaoRoom()
  initializeGenerals(room)
  return room
end

Testziqiao_wei_active = { setup = prepare, tearDown = support.clearRoom }

function Testziqiao_wei_active:testChangquRecorderInstalledAndClientVisible()
  local p1, p2 = p(1), p(2)
  lu.assertTrue(room():hasSkill(H.HISTORY_SKILL))
  lu.assertTrue(room():hasSkill(H.WEIKUI_DISTANCE_SKILL))
  inRoom(function() room():damage { from = p1, to = p2, damage = 1 } end)
  lu.assertTrue(table.contains(p1:getTableMark(H.MARK), p2.id))
  local clientPlayer = ClientInstance:getPlayerById(p1.id)
  lu.assertNotNil(clientPlayer)
  lu.assertTrue(H.damaged(clientPlayer, p2.id))
  inRoom(function() room().logic:trigger(fk.TurnStart, p2, {}) end)
  lu.assertEquals(p1:getTableMark(H.MARK), {})
end

function Testziqiao_wei_active:testQiangxiPaysHpAndDamagesOncePerTargetPerPhase()
  local p1, p2 = p(1), p(2)
  grant(p1, QIANGXI)
  clearCards(p1)
  setPlayPhase(p1)
  inRoom(function() p1.hp = p1.maxHp; p2.hp = p2.maxHp end)
  local before = p2.hp
  activate(p1, QIANGXI, { p2 }, "#ziqiao__skill_wei012_1-hp")
  lu.assertEquals(p1.hp, p1.maxHp - 1)
  lu.assertEquals(p2.hp, before - 1)
  lu.assertTrue(table.contains(p1:getTableMark("ziqiao__skill_wei012_1-targets-phase"), p2.id))
end

function Testziqiao_wei_active:testQiangxiDiscardHandWeaponPaysOnce()
  local p1, p2 = p(1), p(2)
  grant(p1, QIANGXI)
  clearCards(p1)
  clearCards(p2)
  -- 两张手牌武器，确保走真实选牌请求而不是 askToDiscard 的自动全弃分支。
  local first = give(p1, "ziqiao__axe", Card.Spade, 5)
  local second = give(p1, "ziqiao__axe", Card.Diamond, 5)
  setPlayPhase(p1)
  inRoom(function() p1.hp = p1.maxHp; p2.hp = p2.maxHp end)

  -- 真实弃牌请求：选“弃置武器牌”，再选择一张手牌武器支付。
  local moved = 0
  local originalMove = room().moveCards
  room().moveCards = function(self, ...)
    for _, move in ipairs({ ... }) do
      if table.contains(move.ids or {}, first) then moved = moved + 1 end
    end
    return originalMove(self, ...)
  end
  FkTest.setNextReplies(p1, { FkTest.ReplyDiscard({ first }) })
  local ok, err = pcall(function() activate(p1, QIANGXI, { p2 }, QIANGXI_OPT_DISCARD) end)
  room().moveCards = originalMove
  assert(ok, err)

  lu.assertEquals(p1.hp, p1.maxHp, "弃武器支付不消耗体力")
  lu.assertEquals(p2.hp, p2.maxHp - 1, "弃武器后正常造成1点伤害")
  lu.assertEquals(room():getCardArea(first), Card.DiscardPile)
  lu.assertEquals(moved, 1, "武器只应实际移动一次")
  lu.assertTrue(table.contains(p1:getCardIds("h"), second))
  lu.assertTrue(table.contains(p1:getTableMark("ziqiao__skill_wei012_1-targets-phase"), p2.id))
end

-- 强袭的第一步只选目标。主动技默认允许选牌（上限 999）；若第一步不声明零选牌，
-- 真实客户端会把可选的装备展开到手牌区（看起来像装备被虚拟移入手中）。
function Testziqiao_wei_active:testQiangxiFirstStepSelectsNoCards()
  local p1 = p(1)
  grant(p1, QIANGXI)
  clearCards(p1)
  local handWeapon = give(p1, "ziqiao__axe", Card.Spade, 5)
  local equipWeapon = equip(p1, "ziqiao__axe", Card.Diamond, 5)
  setPlayPhase(p1)

  client_room.run(room(), function(clients)
    local me = clients[1]
    local handler = ReqPlayCard:new(me)
    handler.skill_name = QIANGXI
    handler:setup()
    handler:selectSkill(QIANGXI, { selected = true })

    -- 进入真实出牌阶段主动技请求后，第一步不应展开装备区，也不应有牌可点。
    lu.assertNil(handler.expanded_piles["_equip"], "强袭第一步不应把装备展开到手牌区")
    lu.assertFalse(handler:cardValidity(handWeapon), "强袭第一步不应选择手牌")
    lu.assertFalse(handler:cardValidity(equipWeapon), "强袭第一步不应选择装备")
    -- 目标选择仍保留：攻击范围内的其他角色可选，只选目标即可确认。
    lu.assertTrue(handler:targetValidity(clients[2].id), "攻击范围内的角色仍应可选")
    handler:selectTarget(clients[2].id, { selected = true })
    lu.assertTrue(handler:feasible(), "强袭只选目标即可确认")
    handler:_finish()
  end)
end

function Testziqiao_wei_active:testQiangxiDiscardEquippedWeaponPaysOnce()
  local p1, p2 = p(1), p(2)
  grant(p1, QIANGXI)
  clearCards(p1)
  clearCards(p2)
  -- 另一张手牌武器确保进入真实选牌请求，本次支付选择装备区的武器。
  give(p1, "ziqiao__axe", Card.Spade, 5)
  local equipped = equip(p1, "ziqiao__axe", Card.Diamond, 5)
  setPlayPhase(p1)
  inRoom(function() p1.hp = p1.maxHp; p2.hp = p2.maxHp end)

  local moved = 0
  local originalMove = room().moveCards
  room().moveCards = function(self, ...)
    for _, move in ipairs({ ... }) do
      if table.contains(move.ids or {}, equipped) then moved = moved + 1 end
    end
    return originalMove(self, ...)
  end
  FkTest.setNextReplies(p1, { FkTest.ReplyDiscard({ equipped }) })
  local ok, err = pcall(function() activate(p1, QIANGXI, { p2 }, QIANGXI_OPT_DISCARD) end)
  room().moveCards = originalMove
  assert(ok, err)

  lu.assertEquals(p1.hp, p1.maxHp, "弃装备区武器不消耗体力")
  lu.assertEquals(p2.hp, p2.maxHp - 1, "弃武器后正常造成1点伤害")
  lu.assertEquals(room():getCardArea(equipped), Card.DiscardPile)
  lu.assertEquals(moved, 1, "装备区武器只应实际移动一次")
end

function Testziqiao_wei_active:testWeikuiRejectsEmptyHand()
  local owner, to = p(1), p(2)
  grant(owner, WEIKUI)
  clearCards(to)
  setPlayPhase(owner)
  lu.assertFalse(Fk.skills[WEIKUI]:targetFilter(owner, to, {}, {}))
end

function Testziqiao_wei_active:testWeikuiDiscardsWithoutJink()
  local p1, p2 = p(1), p(2)
  grant(p1, WEIKUI)
  clearCards(p1)
  clearCards(p2)
  local first = give(p2, "ziqiao__slash")
  local kept = give(p2, "ziqiao__slash")
  prohibitDiscard(room(), p2, first)
  setPlayPhase(p1)
  inRoom(function() p1.hp = p1.maxHp end)

  local panelRequests = 0
  FkTest.setRoomBreakpoint(p1, "AskForCardsAndChoice", function(payload)
    panelRequests = panelRequests + 1
    lu.assertItemsEquals(payload.cards, { first, kept })
    lu.assertEquals(payload.min, 1)
    lu.assertEquals(payload.max, 1)
    return false
  end)
  FkTest.setNextReplies(p1, { { cards = { first }, choice = "#ziqiao__skill_wei011_1-discard" } })
  local beforeHp, beforeHand = p1.hp, #p2:getCardIds("h")
  activate(p1, WEIKUI, { p2 })
  lu.assertEquals(panelRequests, 1)
  lu.assertEquals(room():getCardArea(first), Card.DiscardPile)
  lu.assertEquals(room():getCardArea(kept), Card.PlayerHand)
  lu.assertEquals(p1.hp, beforeHp - 1)
  lu.assertEquals(#p2:getCardIds("h"), beforeHand - 1)
end

function Testziqiao_wei_active:testWeikuiJinkBranchUsesRealSlash()
  local p1, p2 = p(1), p(2)
  grant(p1, WEIKUI)
  clearCards(p1)
  clearCards(p2)
  local jink = give(p2, "ziqiao__jink", Card.Heart, 2)
  setPlayPhase(p1)
  inRoom(function() p1.hp = p1.maxHp; p2.hp = p2.maxHp end)

  local uses = {}
  installUseProbe(uses)

  -- 真实私看：包裹原 viewCards 记录全部调用，但仍调用实际实现。
  local viewed = {}
  local originalView = room().viewCards
  room().viewCards = function(self, player, params)
    table.insert(viewed, {
      player = player,
      cards = table.simpleClone(params.cards or {}),
    })
    return originalView(self, player, params)
  end

  FkTest.setNextReplies(p1, { "" })       -- viewCards 的确认
  FkTest.setNextReplies(p2, { "__cancel" }) -- 不对【杀】打出【闪】
  local beforeP1, beforeP2 = p1.hp, p2.hp
  local ok, err = pcall(function() activate(p1, WEIKUI, { p2 }) end)
  room().viewCards = originalView
  assert(ok, err)

  lu.assertEquals(#viewed, 1)
  lu.assertIs(viewed[1].player, p1)
  lu.assertTrue(table.contains(viewed[1].cards, jink))
  lu.assertEquals(p1.hp, beforeP1 - 1) -- 失去1点体力
  lu.assertEquals(p2.hp, beforeP2 - 1) -- 未打出【闪】，真实【杀】造成伤害
  lu.assertEquals(p1:getMark(H.WEIKUI_DISTANCE_MARK), p2.id)

  lu.assertEquals(#uses, 1)
  lu.assertIs(uses[1].from, p1)
  lu.assertEquals(#uses[1].tos, 1)
  lu.assertIs(uses[1].tos[1], p2)
  lu.assertEquals(uses[1].card.trueName, "slash")
end

function Testziqiao_wei_active:testQuhuTieUsesRealSlash()
  local p1, p2 = p(1), p(2)
  grant(p1, QUHU)
  clearCards(p1)
  clearCards(p2)
  local p1card = give(p1, "ziqiao__slash", Card.Spade, 5)
  local p2card = give(p2, "ziqiao__slash", Card.Heart, 5)
  setPlayPhase(p1)
  inRoom(function() p1.hp = 2; p2.hp = 3 end)

  local uses = {}
  installUseProbe(uses)

  -- 真实拼点：双方各出一张同点数牌 -> 平局；随后 p2 视为对 p1 使用【杀】。
  FkTest.setNextReplies(p1, {
    FkTest.ReplyChooseCards({ p1card }),
    "__cancel", -- 不对【杀】打出【闪】
  })
  FkTest.setNextReplies(p2, { FkTest.ReplyChooseCards({ p2card }) })

  local beforeP1, beforeP2 = p1.hp, p2.hp
  local ok, err = pcall(function() activate(p1, QUHU, { p2 }) end)
  assert(ok, err)

  lu.assertEquals(p1.hp, beforeP1 - 1)
  lu.assertEquals(p2.hp, beforeP2)
  lu.assertEquals(#uses, 1)
  lu.assertIs(uses[1].from, p2)
  lu.assertEquals(#uses[1].tos, 1)
  lu.assertIs(uses[1].tos[1], p1)
  lu.assertEquals(uses[1].card.trueName, "slash")
end

function Testziqiao_wei_active:testQuhuWinDealsDamageFromOpponent()
  local p1, p2, p3 = p(1), p(2), p(3)
  grant(p1, QUHU)
  clearCards(p1)
  clearCards(p2)
  give(p1, "ziqiao__slash", Card.Spade, 7)
  give(p2, "ziqiao__jink", Card.Heart, 2)
  setPlayPhase(p1)
  inRoom(function() p1.hp = 2; p2.hp = 3; p3.hp = p3.maxHp end)

  local oldPindian = p1.pindian
  p1.pindian = function() return { results = { [p2] = { winner = p1 } } } end
  local oldChoose = room().askToChoosePlayers
  room().askToChoosePlayers = function() return { p3 } end
  local ok, err = pcall(function() activate(p1, QUHU, { p2 }) end)
  p1.pindian = oldPindian
  room().askToChoosePlayers = oldChoose
  assert(ok, err)
  lu.assertEquals(p3.hp, p3.maxHp - 1)
  lu.assertEquals(p2.hp, 3)
end

return { name = "ziqiao_wei_active" }
