-- EM(HAN001) 君刘协：登记/升变、诏书标记、入口与四花色消费核心验收。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local P = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han"
local H = require "packages.hegemony.util"
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"

local LORD = "ziqiao_heg__em_han001"
local NORMAL = "ziqiao_heg__han001"
local BANNER = P.BANNER

local function inRoom(fn, label)
  local room = FkTest.room
  local entered, completed, result = false, false, nil
  local before = tostring(room.game_finished)
  FkTest.runInRoom(function() entered = true result = fn() completed = true end)
  local after = tostring(room.game_finished)
  lu.assertTrue(entered, (label or "inRoom") .. " 未进入; finished " .. before .. "->" .. after)
  lu.assertTrue(completed, (label or "inRoom") .. " 未完成; finished " .. before .. "->" .. after)
  return result
end
local function p(n) return FkTest.room.players[n] end

Testziqiao_em_han001_liuxie = {
  setup = function()
    Fk.currentResponsePattern = nil
    support.initZiqiaoRoom()
    local room = FkTest.room
    inRoom(function()
      skill_test.installBlankGenerals(room, { "han", "han", "han", "wei", "shu", "wu", "qun", "jin" })
      skill_test.installDualGenerals(room, room.players[1], {
        main = NORMAL, deputy = "ziqiao_test__han_2", kingdom = "han",
      })
      room.current = room.players[1]
      A.ascend(room, room.players[1], LORD, "han", { kind = "lord" })
    end, "setup")
  end,
  tearDown = function() support.clearRoom() end,
}

function Testziqiao_em_han001_liuxie:testRegistrationAscensionAndZhaoshuMark()
  local lord = p(1)
  lu.assertEquals(lord.general, LORD)
  lu.assertEquals(Fk.generals[LORD].trueName, "刘协")
  lu.assertEquals(Fk:translate(LORD), '<font color="#FFFF00">君</font>刘协')
  lu.assertTrue(Fk.generals[LORD].hidden)
  lu.assertTrue(lord:hasSkill(P.JIANPING))
  lu.assertEquals(lord:getMark(P.MARK), 1, "君主牌实际明置后应取得诏书标记")
  lu.assertTrue(lord:hasSkill(BANNER), "同势力角色应获得诏书入口")
  lu.assertTrue(p(2):hasSkill(BANNER))
  lu.assertFalse(p(4):hasSkill(BANNER), "异势力不获得入口")
end

function Testziqiao_em_han001_liuxie:testZhaoshuEntryAndFourSuitConsume()
  local room, lord, ally = FkTest.room, p(1), p(2)
  local card
  inRoom(function()
    card = room:printCard("ziqiao__jink", Card.Heart, 4)
    room:obtainCard(ally, card, false, fk.ReasonJustMove)
    ally.phase = Player.Play
    Fk.skills[BANNER]:onUse(room, { from = ally, cards = { card.id }, tos = {} })
  end)
  lu.assertEquals(P.count(lord), 1, "同势力角色应交一张手牌到诏书")
  local suits = { Card.Spade, Card.Heart, Card.Club, Card.Diamond }
  inRoom(function()
    for i, suit in ipairs(suits) do
      local c = room:printCard("ziqiao__jink", suit, i)
      lord:addToPile(P.PILE, { c.id }, true, BANNER)
    end
    lord.phase = Player.Play
  end)
  local consumeAsked, consumeDetailed = false, false
  skill_test.withSkillRequests(room, P.CONSUME, {
    askToChoice = function(self, who, params, original)
      if params.skill_name == P.CONSUME then
        consumeAsked = true
        consumeDetailed = params.detailed == true
        for _, name in ipairs(params.choices) do
          -- 测试房间会登记 ziqiao_test__ 势力锦囊；正式牌面断言只覆盖正式牌。
          if Cards.tricks[name] ~= nil and not name:startsWith("ziqiao_test__") then
            lu.assertNotEquals(Fk:translate(":" .. name), ":" .. name,
              "诏书锦囊选项应有正式牌面说明：" .. name)
          end
        end
        return params.choices[1]
      end
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      Fk.skills[P.CONSUME]:onUse(room, { from = lord, tos = {} })
    end)
  end)
  lu.assertTrue(consumeAsked, "多张势力锦囊时应询问取哪一张")
  lu.assertTrue(consumeDetailed, "势力锦囊选项应带详细牌面")
  lu.assertEquals(P.count(lord), 0, "四花色消费应移去诏书所有牌")
  local trickFound = false
  for _, id in ipairs(lord:getCardIds("h")) do
    local c = Fk:getCardById(id, true)
    if c ~= nil and Cards.tricks[c.name] ~= nil and room:getCardArea(id) == Card.PlayerHand
      and room:getCardOwner(id) ~= nil and room:getCardOwner(id).id == lord.id and c.suit ~= nil then
      trickFound = true
    end
  end
  lu.assertTrue(trickFound, "应取得一张真实势力锦囊实体")

end

function Testziqiao_em_han001_liuxie:testZhuanpengPayBranchNullifiesRealSlash()
  local room, lord, attacker = FkTest.room, p(1), p(4)
  local slash, pay
  inRoom(function()
    slash = room:printCard("ziqiao__slash", Card.Spade, 8)
    room:obtainCard(attacker, slash, false, fk.ReasonJustMove)
    pay = room:printCard("ziqiao__jink", Card.Heart, 4)
    room:obtainCard(lord, pay, false, fk.ReasonJustMove)
    lord.hp = lord.maxHp
  end)
  local paymentRequests, invokeRequests = 0, 0
  skill_test.withSkillRequests(room, P.ZHUANPENG, {
    askToSkillInvoke = function(self, who, params, original)
      if params.skill_name ~= P.ZHUANPENG then return original(self, who, params) end
      invokeRequests = invokeRequests + 1
      return false
    end,
    askToCards = function(self, who, params, original)
      if params.skill_name ~= P.ZHUANPENG then return original(self, who, params) end
      paymentRequests = paymentRequests + 1
      lu.assertTrue(params.cancelable)
      return { pay.id }
    end,
  }, function()
    inRoom(function()
      room:useCard { from = attacker, tos = { lord }, card = Fk:getCardById(slash.id) }
    end)
  end)
  lu.assertEquals(paymentRequests, 1)
  lu.assertEquals(invokeRequests, 0)
  lu.assertEquals(lord.hp, lord.maxHp, "普通分支付牌后杀应无效")
  lu.assertTrue(table.contains(attacker:getCardIds("he"), pay.id), "应交给使用者一张牌")
  local assertMoveViews = __dofile("../../../tests/support/move_visibility.lua")
  assertMoveViews(pay.id, Card.PlayerHand, Card.PlayerHand, { lord, attacker })
end

function Testziqiao_em_han001_liuxie:testZhuanpengPortraitKeepsDistinctFactionTricksAcrossTurns()
  local room, lord, other = FkTest.room, p(1), p(2)
  local function portrait(who)
    local entry
    client_room.run(room, function(players)
      local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
      client.players, client.observing = players, true
      entry = table.find(client:skillStates(who.id), function(state) return state.title == "转蓬" end)
    end)
    return entry
  end
  -- 只在空闲出牌请求里提交锦囊，不能让阶段开始的选人请求取走实体牌回包。
  local nextPlay = {}
  for _, player in ipairs({ lord, other }) do
    FkTest.setRoomBreakpoint(player, "PlayCard", function()
      FkTest.setNextReplies(player, { nextPlay[player] or "" })
      nextPlay[player] = nil
      return false
    end)
  end
  local function playTrick(who, card, target)
    inRoom(function()
      room:setCurrent(who)
      if room:getCardOwner(card.id) ~= who then room:obtainCard(who, card, false, fk.ReasonJustMove) end
      local start = room.logic.current_event_id
      nextPlay[who] = FkTest.ReplyCard(card, { target })
      GameEvent.Turn:create(TurnData:new(who, "game_rule", { Player.Play })):exec()
      local uses = room.logic:getEventsByRule(GameEvent.UseCard, 2, function(e)
        return e.data.from == who and e.data.card.id == card.id
      end, start)
      lu.assertEquals(#uses, 1)
    end)
    lu.assertEquals(room:getCardArea(card.id), Card.Void)
  end

  local wu, wei
  inRoom(function()
    wu = room:printCard("ziqiao__strengthen_state", Card.Heart, 1)
    wei = room:printCard("ziqiao__command_world", Card.Spade, 12)
    room:obtainCard(lord, wei, false, fk.ReasonJustMove)
  end)
  lu.assertNil(portrait(lord), "只获得势力锦囊时头像没有记录")
  playTrick(lord, wu, lord)
  local entry = assert(portrait(lord))
  lu.assertEquals({ entry.value, entry.description }, { "吴", "吴【固国安邦】" })

  -- 固定【固国安邦】弃掉【玉玺】，让〖天授〗带来的阶段开始询问先于出牌。
  local discards = {}
  inRoom(function()
    for i = 1, 6 do
      discards[i] = room:printCard(i == 1 and "ziqiao__jade_seal" or "ziqiao__jink", Card.Club, i).id
    end
    room:obtainCard(other, discards, false, fk.ReasonJustMove)
  end)
  FkTest.setRoomBreakpoint(other, "AskForUseActiveSkill", function(data)
    if data[1] == "discard_skill" and data[4].skillName == "ziqiao__strengthen_state_skill" then
      FkTest.setNextReplies(other, { FkTest.ReplyDiscard(discards) })
    end
    return false
  end)
  playTrick(other, wu, other)
  lu.assertEquals(room:getCardArea(discards[1]), Card.PlayerEquip)
  lu.assertIs(room:getCardOwner(discards[1]), lord)
  lu.assertTrue(P.hasUsedFactionTrick(other, "wu"))
  lu.assertNil(portrait(other), "其他人用同一张牌也有用牌历史，未公开拥有转蓬时不显示")
  inRoom(function() room:handleAddLoseSkills(other, P.ZHUANPENG) end)
  lu.assertEquals(portrait(other).description, "吴【固国安邦】", "公开获得技能时显示此前的用牌记录")
  inRoom(function() room:handleAddLoseSkills(other, "-" .. P.ZHUANPENG) end)
  lu.assertNil(portrait(other))
  lu.assertEquals(portrait(lord).value, "吴")
  local sealAsks = 0
  FkTest.setRoomBreakpoint(lord, "AskForUseActiveSkill", function(data)
    if data[2] == "#jade_seal-ask" then
      sealAsks = sealAsks + 1
      FkTest.setNextReplies(lord, { FkTest.ReplyChoosePlayer({ p(3) }) })
    end
    return false
  end)
  playTrick(lord, wei, p(4))
  lu.assertEquals(sealAsks, 1)
  playTrick(lord, wu, lord)
  lu.assertEquals(sealAsks, 2)
  entry = assert(portrait(lord))
  lu.assertEquals({ entry.value, entry.description }, { "魏·吴", "魏【号令天下】、吴【固国安邦】" })
  lu.assertEquals(lord:getTableMark(P.USED_TRICKS), { wei = wei.name, wu = wu.name })
end

local function checkReverseGift(redirectSword)
  local room, lord, attacker = FkTest.room, p(1), p(4)
  local trick, slash, gift
  inRoom(function()
    trick = table.find(room.void, function(id)
      local c = Fk:getCardById(id, true)
      return c ~= nil and c.name == "ziqiao__command_world"
    end)
    lu.assertNotNil(trick, "缺少魏势力锦囊实体")
    room:moveCardTo(trick, Card.PlayerHand, lord, fk.ReasonJustMove, "test", nil, true, lord)
    room:useCard { from = lord, card = Fk:getCardById(trick), tos = { p(2) } }
    lu.assertTrue(P.hasUsedFactionTrick(lord, "wei"),
      "刘协使用魏势力锦囊后应记录历史")
    slash = room:printCard("ziqiao__slash", Card.Spade, 9)
    room:obtainCard(attacker, slash, false, fk.ReasonJustMove)
    if redirectSword then
      room:handleAddLoseSkills(attacker, P.TIANSHOU, nil, false, true)
      gift = room:printCard("ziqiao__chixiao_sword", Card.Club, 5)
      room:moveCardTo(gift, Card.PlayerEquip, attacker, fk.ReasonJustMove)
    else
      gift = room:printCard("ziqiao__jink", Card.Club, 5)
      room:obtainCard(attacker, gift, false, fk.ReasonJustMove)
    end
    lord.hp = lord.maxHp
  end)
  local use = { from = attacker, card = slash, tos = { lord } }
  skill_test.withSkillRequests(room, P.ZHUANPENG, {
    askToSkillInvoke = function(self, who, params, original)
      if params.skill_name == P.ZHUANPENG then return true end
      return original(self, who, params)
    end,
    askToCards = function(self, who, params, original)
      if params.skill_name == P.ZHUANPENG and who == attacker then return { gift.id } end
      return original(self, who, params)
    end,
  }, function()
    inRoom(function() room:useCard(use) end)
  end)
  lu.assertEquals(table.contains(use.nullifiedTargets or {}, lord), redirectSword)
  lu.assertEquals(table.contains(lord:getCardIds("h"), gift.id), not redirectSword)
  if redirectSword then
    lu.assertTrue(table.contains(attacker:getPile(P.PILE), gift.id))
    lu.assertEquals(lord.hp, lord.maxHp, "反向交牌未送达，【杀】应无效")
  else
    lu.assertEquals(lord.hp, lord.maxHp - 1, "使用者实际交牌后，【杀】继续生效")
    local assertMoveViews = __dofile("../../../tests/support/move_visibility.lua")
    assertMoveViews(gift.id, Card.PlayerHand, Card.PlayerHand, { attacker, lord })
  end
end

function Testziqiao_em_han001_liuxie:testZhuanpengReplacementWhenTrickUsed()
  checkReverseGift(false)
end

function Testziqiao_em_han001_liuxie:testZhuanpengReverseSwordStillRequiresDelivery()
  checkReverseGift(true)
end

function Testziqiao_em_han001_liuxie:testTianshouDiscardToEdictStillCounts()
  local room, lord = FkTest.room, p(1)
  local seal, before, count
  inRoom(function()
    seal = room:printCard("ziqiao__jade_seal", Card.Spade, 1)
    room:moveCardTo(seal, Card.PlayerEquip, lord, fk.ReasonJustMove)
    before = lord:getHandcardNum()
    local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
    count = Discard.discardAndCount(lord, {seal.id}, "test")
  end)
  lu.assertEquals(count, 1)
  lu.assertEquals(room:getCardArea(seal.id), Card.PlayerSpecial)
  lu.assertEquals(lord:getHandcardNum(), before + 2)
end

function Testziqiao_em_han001_liuxie:testTianshouRedirectsEquipToPileAndDraws()
  local room, lord, other = FkTest.room, p(1), p(4)
  local seal, handBefore
  inRoom(function()
    seal = room:printCard("ziqiao__jade_seal", Card.Spade, 1)
    room:obtainCard(other, seal, false, fk.ReasonJustMove)
    room:moveCardTo(seal, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, true, other)
  end)
  lu.assertEquals(room:getCardArea(seal.id), Card.PlayerEquip, "其他角色玉玺应改入刘协装备区")
  local owner1 = room:getCardOwner(seal.id)
  lu.assertNotNil(owner1, "玉玺应有所属者")
  lu.assertEquals(owner1.id, lord.id, "玉玺应归刘协")
  inRoom(function()
    handBefore = #lord:getCardIds("h")
    room:moveCardTo(seal, Card.PlayerHand, other, fk.ReasonJustMove, "test", nil, true, other)
  end)
  lu.assertEquals(room:getCardArea(seal.id), Card.PlayerSpecial, "刘协装备离开应改置诏书")
  local owner2 = room:getCardOwner(seal.id)
  lu.assertNotNil(owner2, "诏书上的玉玺应有所属者")
  lu.assertEquals(owner2.id, lord.id, "玉玺应仍在刘协的诏书")
  lu.assertTrue(#lord:getCardIds("h") >= handBefore + 2, "改置诏书后应摸两张")
end


local function useEquipment(room, player, name)
  local card = assert(room:printCard(name, Card.Spade, 1))
  room:obtainCard(player, card, false, fk.ReasonJustMove)
  room:useCard { from = player, tos = { player }, card = Fk:getCardById(card.id) }
  return card.id
end

local function zone(room, id)
  local cardOwner = room:getCardOwner(id)
  return { room:getCardArea(id), cardOwner and cardOwner.id }
end

-- 布置装备时暂停天授，避免被测牌在布置阶段就被改走。
local function withoutTianshou(room, lord, fn)
  room:handleAddLoseSkills(lord, "-" .. P.TIANSHOU, nil, false, true)
  local ok, err = pcall(fn)
  room:handleAddLoseSkills(lord, P.TIANSHOU, nil, false, true)
  if not ok then error(err, 0) end
end

-- 在原生事件中插入一次动作，仍由引擎执行整批移动。
local function onceAt(room, name, timing, accepts, action)
  local probe = fk.CreateSkill { name = name }
  local ran = false
  probe:addEffect(timing, {
    global = true,
    can_refresh = function(self, event, target, player, data)
      return not ran and accepts(target, player, data)
    end,
    on_refresh = function(self, event, target, player, data)
      ran = true
      action(data)
    end,
  })
  local installed = probe:createSkill()
  Fk.skills[name] = installed
  room:addSkill(installed)
  return function() return ran end
end

function Testziqiao_em_han001_liuxie:testTianshouRedirectsNormalEquipmentUse()
  local room, lord, other = FkTest.room, p(1), p(4)
  local seal, sword, oldWeapon
  inRoom(function()
    oldWeapon = useEquipment(room, lord, "ziqiao__crossbow")
    seal = useEquipment(room, other, "ziqiao__jade_seal")
    sword = useEquipment(room, other, "ziqiao__chixiao_sword")
  end)
  lu.assertNotNil(seal)
  lu.assertNotNil(sword)
  for _, id in ipairs({ seal, sword }) do
    lu.assertEquals(room:getCardArea(id), Card.PlayerEquip)
    lu.assertIs(room:getCardOwner(id), lord)
  end
  lu.assertEquals(room:getCardArea(oldWeapon), Card.DiscardPile)
end

function Testziqiao_em_han001_liuxie:testTianshouRedirectsExchangeAndReplacedTreasure()
  local exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.equipment_exchange"
  local room, lord, owner, recipient = FkTest.room, p(1), p(3), p(4)
  local oldSeal, newSeal, otherTreasure, before
  inRoom(function()
    oldSeal = useEquipment(room, lord, "ziqiao__jade_seal")
    room:handleAddLoseSkills(lord, "-" .. P.TIANSHOU, nil, false, true)
    newSeal = useEquipment(room, owner, "ziqiao__jade_seal")
    otherTreasure = useEquipment(room, recipient, "ziqiao__peace_spell")
    room:handleAddLoseSkills(lord, P.TIANSHOU, nil, false, true)
    before = lord:getHandcardNum()
    exchange.swapEquips(room, lord, owner, recipient, { newSeal }, { otherTreasure }, "test")
  end)
  lu.assertEquals(room:getCardArea(newSeal), Card.PlayerEquip)
  lu.assertIs(room:getCardOwner(newSeal), lord)
  lu.assertEquals(lord:getPile(P.PILE), { oldSeal })
  lu.assertEquals(lord:getHandcardNum(), before + 2)
  lu.assertEquals(room:getCardArea(otherTreasure), Card.PlayerEquip)
  lu.assertIs(room:getCardOwner(otherTreasure), owner)
end

function Testziqiao_em_han001_liuxie:testTianyueAndTianshouCascadeFromActivePlacement()
  local placement = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.mount_placement"
  local room, lord, bei, target, owner = FkTest.room, p(1), p(2), p(3), p(4)
  local sword, crossbow, dragon
  inRoom(function()
    withoutTianshou(room, lord, function()
      crossbow = useEquipment(room, lord, "ziqiao__crossbow")
      sword = useEquipment(room, target, "ziqiao__chixiao_sword")
    end)
    lu.assertEquals(zone(room, crossbow), { Card.PlayerEquip, lord.id })
    lu.assertEquals(zone(room, sword), { Card.PlayerEquip, target.id })
    room:handleAddLoseSkills(bei, "ziqiao__skill_em_shu001_2", nil, false, true)
    dragon = assert(room:printCard("ziqiao__dragon_phoenix", Card.Spade, 2)).id
    room:obtainCard(owner, dragon, false, fk.ReasonJustMove)
    lu.assertEquals(zone(room, dragon), { Card.PlayerHand, owner.id })
    placement.put(room, target, dragon, "test", owner)
  end)
  lu.assertEquals({
    fly = zone(room, dragon), sword = zone(room, sword), crossbow = zone(room, crossbow),
  }, {
    fly = { Card.PlayerHand, bei.id },
    sword = { Card.PlayerEquip, lord.id },
    crossbow = { Card.DiscardPile, nil },
  }, "飞龙归君刘备手牌、赤霄入刘协装备区、刘协旧弩进弃牌堆")
end

function Testziqiao_em_han001_liuxie:testActivePlacementReplacementMovesIndependentlyWhenRedirected()
  local placement = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.mount_placement"
  local room, lord, owner, recipient = FkTest.room, p(1), p(3), p(4)
  local sword, lordWeapon, recipientWeapon
  inRoom(function()
    lordWeapon = useEquipment(room, lord, "ziqiao__crossbow")
    recipientWeapon = useEquipment(room, recipient, "ziqiao__crossbow")
    sword = assert(room:printCard("ziqiao__chixiao_sword", Card.Heart, 9)).id
    room:obtainCard(owner, sword, false, fk.ReasonJustMove)
    placement.put(room, recipient, sword, "test", owner)
  end)
  lu.assertEquals(room:getCardArea(sword), Card.PlayerEquip)
  lu.assertIs(room:getCardOwner(sword), lord)
  lu.assertEquals(room:getCardArea(lordWeapon), Card.DiscardPile)
  lu.assertEquals(room:getCardArea(recipientWeapon), Card.DiscardPile,
    "原主动置入对应的离栏动作不因新装被改写而取消")
  lu.assertTrue(recipient:hasEmptyEquipSlot(Card.SubtypeWeapon))
end

function Testziqiao_em_han001_liuxie:testNormalUseRedirectKeepsReplacedEquipmentDeparture()
  local room, lord, user = FkTest.room, p(1), p(3)
  local crossbow, sword
  inRoom(function()
    crossbow = useEquipment(room, user, "ziqiao__crossbow")
    sword = useEquipment(room, user, "ziqiao__chixiao_sword")
  end)
  lu.assertEquals(room:getCardArea(sword), Card.PlayerEquip)
  lu.assertIs(room:getCardOwner(sword), lord)
  lu.assertEquals(room:getCardArea(crossbow), Card.DiscardPile,
    "正常使用的旧装离栏独立于新装改移")
end

function Testziqiao_em_han001_liuxie:testNormalUseRedirectsOldEquipmentAndStillEquipsNew()
  local room, lord, user = FkTest.room, p(1), p(3)
  local sword, crossbow
  inRoom(function()
    withoutTianshou(room, lord, function()
      sword = useEquipment(room, user, "ziqiao__chixiao_sword")
    end)
    lu.assertEquals(zone(room, sword), { Card.PlayerEquip, user.id })
    crossbow = useEquipment(room, user, "ziqiao__crossbow")
  end)
  lu.assertEquals(room:getCardArea(crossbow), Card.PlayerEquip,
    "正常使用的新装不因旧装改移而取消入栏")
  lu.assertIs(room:getCardOwner(crossbow), user)
  lu.assertEquals(room:getCardArea(sword), Card.PlayerEquip)
  lu.assertIs(room:getCardOwner(sword), lord)
end

function Testziqiao_em_han001_liuxie:testShouxiBlockedActivePlacementKeepsIncomingInSource()
  local placement = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.mount_placement"
  local HAN021 = "ziqiao__skill_han021_1"
  local room, guard, target, enemy = FkTest.room, p(2), p(3), p(4)
  local oldWeapon, incoming, payment
  inRoom(function()
    skill_test.installDualGenerals(room, guard, {
      main = "ziqiao_heg__han021", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    lu.assertTrue(guard:hasSkill(HAN021), "曹节应持有守玺")
    oldWeapon = useEquipment(room, target, "ziqiao__crossbow")
    payment = assert(room:printCard("ziqiao__jink", Card.Spade, 7)).id
    room:obtainCard(guard, payment, false, fk.ReasonJustMove)
    incoming = assert(room:printCard("ziqiao__crossbow", Card.Club, 8)).id
    room:obtainCard(enemy, incoming, false, fk.ReasonJustMove)
  end)
  local returned, asked
  skill_test.withSkillRequests(room, HAN021, {
    askToDiscard = function(self, who, params)
      asked = true
      self:throwCard({ payment }, params.skill_name, who, who)
      return { payment }
    end,
  }, function()
    inRoom(function()
      returned = placement.put(room, target, incoming, "test", enemy)
    end)
  end)
  lu.assertTrue(asked, "守玺应实际询问")
  lu.assertEquals(zone(room, oldWeapon), { Card.PlayerEquip, target.id })
  lu.assertEquals(zone(room, incoming), { Card.PlayerHand, enemy.id },
    "旧装被守玺防止离栏后，新装留在原区域")
  lu.assertEquals(returned, {}, "入栏失败时置入入口应返回空表")
end

function Testziqiao_em_han001_liuxie:testBlockedTransferDoesNotFreeSourceSlot()
  local room, first, second, owner = FkTest.room, p(2), p(3), p(4)
  inRoom(function()
    local a = useEquipment(room, first, "ziqiao__crossbow")
    local b = useEquipment(room, second, "ziqiao__crossbow")
    local incoming = room:printCard("ziqiao__crossbow", Card.Club, 8).id
    room:obtainCard(owner, incoming, false, fk.ReasonJustMove)
    room:moveCards(
      { ids = { incoming }, from = owner, to = first, toArea = Card.PlayerEquip, moveReason = fk.ReasonPut },
      { ids = { a }, from = first, to = second, toArea = Card.PlayerEquip, moveReason = fk.ReasonPut })
    lu.assertEquals(zone(room, a), { Card.PlayerEquip, first.id })
    lu.assertEquals(zone(room, b), { Card.PlayerEquip, second.id })
    lu.assertEquals(zone(room, incoming), { Card.PlayerHand, owner.id })
  end)
end

function Testziqiao_em_han001_liuxie:testNormalUseBlockedArrivalLeavesProcessingForCleanup()
  local room, user = FkTest.room, p(3)
  local oldWeapon, newWeapon
  inRoom(function()
    oldWeapon = useEquipment(room, user, "ziqiao__crossbow")
  end)
  inRoom(function()
    newWeapon = assert(room:printCard("ziqiao__crossbow", Card.Club, 8)).id
    room:obtainCard(user, newWeapon, false, fk.ReasonJustMove)
    local ran = onceAt(room, "#ziqiao_test_normal_arrival_block", fk.BeforeCardsMove,
      function(_, _, data)
        return table.find(data, function(move)
          return move.toArea == Card.PlayerEquip and move.moveReason == fk.ReasonUse
        end) ~= nil
      end, function(data)
        room:cancelMove(data, { oldWeapon })
      end)
    room:useCard { from = user, tos = { user }, card = Fk:getCardById(newWeapon) }
    lu.assertTrue(ran())
  end)
  lu.assertEquals(zone(room, oldWeapon), { Card.PlayerEquip, user.id })
  lu.assertEquals(zone(room, newWeapon), { Card.DiscardPile, nil },
    "入栏失败的处理区牌由原用牌流程清理")
  lu.assertEquals(user:getEquipments(Card.SubtypeWeapon), { oldWeapon })
end

function Testziqiao_em_han001_liuxie:testSameBatchEquipTransferCycle()
  local room, a, b = FkTest.room, p(3), p(4)
  local aWeapon, bWeapon
  inRoom(function()
    aWeapon = useEquipment(room, a, "ziqiao__crossbow")
    bWeapon = useEquipment(room, b, "ziqiao__crossbow")
  end)
  inRoom(function()
    room:moveCards(
      { ids = { aWeapon }, from = a, to = b, toArea = Card.PlayerEquip, moveReason = fk.ReasonJustMove },
      { ids = { bWeapon }, from = b, to = a, toArea = Card.PlayerEquip, moveReason = fk.ReasonJustMove })
  end)
  lu.assertEquals(zone(room, aWeapon), { Card.PlayerEquip, b.id })
  lu.assertEquals(zone(room, bWeapon), { Card.PlayerEquip, a.id })
end

function Testziqiao_em_han001_liuxie:testNormalSealToZhaoshuDoesNotDraw()
  local room, lord = FkTest.room, p(1)
  local seal, before
  inRoom(function()
    seal = room:printCard("ziqiao__jade_seal", Card.Heart, 2)
    room:obtainCard(lord, seal, false, fk.ReasonJustMove)
    before = #lord:getCardIds("h")
    lord.phase = Player.Play
    Fk.skills[BANNER]:onUse(room, { from = lord, cards = { seal.id }, tos = {} })
  end)
  lu.assertEquals(P.count(lord), 1, "普通交牌应进入诏书")
  lu.assertEquals(#lord:getCardIds("h"), before - 1, "普通交牌不得触发天授摸两张")
end


local function withEdictRequest(room, actor, fn)
  local result
  client_room.run(room, function(clients, clientRoom)
    local originalClient, originalSelf = ClientInstance, Self
    local board = assert(Fk:getBoardGame("ziqiao_heg_mode"))
    local client = board.client_klass:new(originalClient.client)
    client.players = clients
    client.banners = table.simpleClone(room.banners)
    clientRoom.banners = client.banners
    local notices = { expanded = {} }
    client.notifyUI = function(_, command, data)
      notices[command] = data
      if command ~= "UpdateRequestUI" then return end
      -- DashboardModel 在每条通知内先删除、后追加，同一 ID 也可能留下副本。
      for _, item in ipairs(data._delete or {}) do
        if item.type == "CardItem" then table.removeOne(notices.expanded, item.id) end
      end
      for _, item in ipairs(data._new or {}) do
        if item.type == "CardItem" then table.insert(notices.expanded, item.data.id) end
      end
    end
    ClientInstance, Self = client, clients[actor.seat]
    local ok, err = xpcall(function()
      client:playCard({})
      local play = clientRoom.current_request_handler
      client.current_request_handler = play
      fn(client, play, notices)
      play:_finish()
      result = notices.ReplyToServer
    end, debug.traceback)
    ClientInstance, Self = originalClient, originalSelf
    if not ok then error(err, 0) end
  end)
  return result
end

local function verifyClientEdictConsumption(room, holder)
  local candidates = P.availableTricks(room)
  lu.assertTrue(#candidates > 0)
  local suits = { Card.Spade, Card.Heart, Card.Club, Card.Diamond }
  local fourth
  inRoom(function()
    for i, suit in ipairs(suits) do
      local c = room:printCard("ziqiao__jink", suit, i)
      holder:addToPile(P.PILE, { c.id }, true, BANNER)
      fourth = c.id
    end
    holder:addToPile(P.PILE, room:printCard("ziqiao__jink", Card.Heart, 9), true, BANNER)
    room:obtainCard(holder, room:printCard("ziqiao__jink", Card.Heart, 6), false, fk.ReasonJustMove)
    holder.phase = Player.Play
  end)
  local reply = withEdictRequest(room, holder, function(client, play, notices)
    local me = Self
    lu.assertNil(me.room, "真实 ClientPlayer 不应有 room 字段")
    lu.assertTrue(Fk.skills[P.BANNER]:canUse(me), "客户端诏书入口应可用")
    lu.assertTrue(Fk.skills[P.CONSUME]:canUse(me), "客户端四花色消费应可用")
    lu.assertFalse(Fk.skills[P.CONSUME].visible, "取锦囊不应出现在技能按钮栏")
    lu.assertEquals(Fk:translate("ziqiao__edict_take_trick"), "获得势力锦囊")

    local mark = assert(Fk.qml_marks[P.PILE_MARK])
    lu.assertEquals(mark.how_to_show(P.PILE, me:getPile(P.PILE), me), "5 ♠♥♣♦")
    local popup = mark.qml(P.PILE, me:getPile(P.PILE), me)
    lu.assertEquals(popup.url, "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/EdictPile.qml")
    lu.assertEquals(popup.prop.holderId, me.id)

    local label = table.find(client:skillStates(me.id), function(state) return state.id == P.PILE end)
    lu.assertEquals(label.value, "5 ♠♥♣♦")
    lu.assertEquals(label.action, "edict")
    lu.assertEquals(label.cards, me:getPile(P.PILE))
    me.phase = Player.Finish
    lu.assertEquals(client:edictPanelState(me.id), {}, "出牌阶段外不可操作")
    me.phase = Player.Play
    client.observing = true
    lu.assertEquals(client:edictPanelState(me.id), {}, "旁观时只查看牌")
    client.observing = false
    play:update("ZiqiaoEdict", me.id, "open", {})
    lu.assertEquals(notices.ZiqiaoOpenEdict, { me.id }, "头像入口应打开本人的诏书")
    lu.assertTrue(client:edictPanelState(me.id).showTake)
    local pile = table.simpleClone(me:getPile(P.PILE))
    table.removeOne(pile, fourth)
    lu.assertEquals(mark.how_to_show(P.PILE, pile, me), "4 ♠♥♣")
    me.special_cards = table.simpleClone(me.special_cards)
    me.special_cards[P.PILE] = pile
    lu.assertFalse(client:edictPanelState(me.id).canTake, "三花色不能消费")
    play:update("ZiqiaoEdict", me.id, "take", {})
    lu.assertNil(notices.ReplyToServer)
    table.insert(pile, fourth)

    client:handleSetBanner({ P.TRICK_BANNER, {} })
    lu.assertNotNil(notices.ZiqiaoPileActionChanged)
    lu.assertFalse(client:edictPanelState(me.id).canTake, "没有公开候选时不能消费")
    client:handleSetBanner({ P.TRICK_BANNER, P.trickNames(room) })
    play:update("CardItem", me:getCardIds("h")[1], "click", { selected = true })
    lu.assertTrue(client:edictPanelState(me.id).canPlace)
    lu.assertTrue(client:edictPanelState(me.id).canTake, "选了手牌仍可改点获得势力锦囊")
    lu.assertTrue(play:update("ZiqiaoEdict", me.id, "take", {}))
    lu.assertEquals(notices.ReplyToServer.card, { skill = P.CONSUME, subcards = {} })
    lu.assertEquals(notices.ReplyToServer.targets, {})
    lu.assertFalse(play:update("ZiqiaoEdict", me.id, "take", {}), "请求提交后不可重复点击")
  end)

  skill_test.withSkillRequests(room, P.CONSUME, {
    askToChoice = function(_, _, params) return params.choices[1] end,
  }, function()
    inRoom(function() room:handleUseCardReply(holder, reply) end)
  end)
  lu.assertEquals(P.count(holder), 0, "标准回包应支付诏书上的所有牌")
  lu.assertEquals(holder:usedSkillTimes(P.CONSUME, Player.HistoryPhase), 1)
  lu.assertNotNil(table.find(candidates, function(candidate)
    return table.contains(holder:getCardIds("h"), candidate.id)
  end), "取得原游戏外区域的实体锦囊")
end

function Testziqiao_em_han001_liuxie:testClientBannerConsumeAvailability()
  verifyClientEdictConsumption(FkTest.room, p(1))
end

function Testziqiao_em_han001_liuxie:testEdictTakeDoesNotReopenWoodenOx()
  local room, holder, cargo = FkTest.room, p(1), {}
  inRoom(function()
    holder.phase = Player.Play
    local ox = room:printCard("ziqiao__wooden_ox", Card.Diamond, 5)
    room:moveCardIntoEquip(holder, ox, "test", true, holder)
    for _, card in ipairs({ room:printCard("ziqiao__jade_seal", Card.Club, 1),
        room:printCard("ziqiao__god_salvation", Card.Heart, 1) }) do
      holder:addToPile("$sa_carriage", card.id, false, "ziqiao__wooden_ox_skill")
      table.insert(cargo, card.id)
    end
    for i, suit in ipairs({ Card.Club, Card.Heart, Card.Diamond, Card.Spade }) do
      holder:addToPile(P.PILE, room:printCard("ziqiao__jink", suit, i).id, true, BANNER)
    end
    room:obtainCard(holder, room:printCard("ziqiao__jink", Card.Heart, 6), false, fk.ReasonJustMove)
  end)
  local reply = withEdictRequest(room, holder, function(client, play, notices)
    lu.assertEquals(notices.expanded, cargo)
    UpdateRequestUI("ZiqiaoEdict", holder.id, "open", {})
    lu.assertEquals(notices.expanded, {})
    UpdateRequestUI("ZiqiaoEdict", holder.id, "cancel", {})
    lu.assertEquals(notices.expanded, cargo)
    UpdateRequestUI("ZiqiaoEdict", holder.id, "open", {})
    UpdateRequestUI("CardItem", Self:getCardIds("h")[1], "click", { selected = true })
    lu.assertTrue(client:edictPanelState(holder.id).canTake)
    UpdateRequestUI("ZiqiaoEdict", holder.id, "take", {})
    lu.assertTrue(play.finished)
    lu.assertEquals(notices.expanded, {}, "取锦囊结束后不应留下木牛牌")
    lu.assertEquals(Self:getPile("$sa_carriage"), cargo)
  end)
  lu.assertEquals(reply.card, { skill = P.CONSUME, subcards = {} })
end


function Testziqiao_em_han001_liuxie:testZhaoshuSelectSkillCardLimit()
  local room, lord, ally = FkTest.room, p(1), p(2)
  local hand, equip = {}, nil
  inRoom(function()
    ally.phase = Player.Play
    for i = 1, 3 do
      local c = room:printCard("ziqiao__jink", Card.Heart, i)
      room:obtainCard(ally, c, false, fk.ReasonJustMove)
      hand[i] = c.id
    end
    equip = room:printCard("ziqiao__chitu", Card.Spade, 8)
    room:moveCardIntoEquip(ally, equip, "test", true, ally)
    for i = 3, 8 do
      local k = i % 2 == 0 and "wei" or "qun"
      room:setPlayerProperty(p(i), "kingdom", k)
      room:setPlayerMark(p(i), "__heg_kingdom", k)
    end
    room:setPlayerProperty(lord, "kingdom", "han")
    room:setPlayerMark(lord, "__heg_kingdom", "han")
  end)
  lu.assertTrue(H.isSmallKingdomPlayer(ally))
  withEdictRequest(room, ally, function(client, play, notices)
    lu.assertTrue(play.scene:getAllItems("SkillButton")[P.BANNER].enabled)
    play:update("SkillButton", P.BANNER, "click", { selected = true })
    lu.assertEquals(notices.ZiqiaoOpenEdict, { lord.id }, "技能按钮应打开同势力持有者的诏书")
    local state = client:edictPanelState(lord.id)
    lu.assertEquals(state.maxCards, 2)
    lu.assertFalse(state.showTake)
    lu.assertEquals(play.pendings, {})
    lu.assertFalse(state.canPlace)
    for _, id in ipairs({ hand[1], hand[2], hand[3], equip.id }) do
      play:update("CardItem", id, "click", { selected = true })
    end
    lu.assertEquals(play.pendings, { hand[1], hand[2] }, "只可选择至多两张手牌")
    lu.assertTrue(client:edictPanelState(lord.id).canPlace)
    lu.assertFalse(play.scene:getAllItems("Button").OK.enabled)
    play:update("ZiqiaoEdict", lord.id, "cancel", {})
    lu.assertNil(play.skill_name)
    lu.assertNil(notices.ReplyToServer, "取消只结束此次诏书选择")
    lu.assertTrue(client:edictPanelState(lord.id).canOpen)
  end)
  inRoom(function()
    for i = 1, 8 do
      room:setPlayerProperty(p(i), "kingdom", "han")
      room:setPlayerMark(p(i), "__heg_kingdom", "han")
    end
  end)
  lu.assertFalse(H.isSmallKingdomPlayer(ally))
  local reply = withEdictRequest(room, ally, function(client, play, notices)
    play:update("ZiqiaoEdict", lord.id, "open", {})
    lu.assertEquals(notices.ZiqiaoOpenEdict, { lord.id })
    lu.assertEquals(client:edictPanelState(lord.id).maxCards, 1)
    lu.assertEquals(play.pendings, {})
    play:update("ZiqiaoEdict", lord.id, "place", {})
    lu.assertNil(notices.ReplyToServer, "选牌前不能提交")
    play:update("CardItem", hand[2], "click", { selected = true })
    lu.assertTrue(play:cardValidity(hand[1]), "上限为一时另一张牌仍可以替换")
    play:update("CardItem", hand[1], "click", { selected = true })
    lu.assertEquals(play.pendings, { hand[1] })
    lu.assertTrue(play:update("ZiqiaoEdict", lord.id, "place", {}))
    lu.assertEquals(notices.ReplyToServer.card, { skill = P.BANNER, subcards = { hand[1] } })
  end)
  inRoom(function() room:handleUseCardReply(ally, reply) end)
  lu.assertEquals(lord:getPile(P.PILE), { hand[1] })
  lu.assertEquals(ally:usedSkillTimes(P.BANNER, Player.HistoryPhase), 1)

  withEdictRequest(room, ally, function(client, play, notices)
    -- 再次点击技能仍可查看诏书，放置限制反映在读条提示和选牌上。
    lu.assertTrue(play.scene:getAllItems("SkillButton")[P.BANNER].enabled)
    notices.PlayCard = nil
    for _ = 1, 2 do
      UpdateRequestUI("SkillButton", P.BANNER, "click", { selected = true })
      lu.assertEquals(notices.ZiqiaoOpenEdict, { lord.id })
      lu.assertEquals(Fk:translate(notices.UpdateRequestUI._prompt), "此阶段已放置过诏书牌")
      lu.assertFalse(client:edictPanelState(lord.id).canPlace)
      lu.assertFalse(play:cardValidity(hand[2]))
      UpdateRequestUI("ZiqiaoEdict", lord.id, "place", {})
      UpdateRequestUI("ZiqiaoEdict", lord.id, "cancel", {})
      lu.assertEquals(notices.UpdateRequestUI._prompt, "#PlayCard")
      UpdateRequestUI("ZiqiaoEdict", lord.id, "cancel", {})
      lu.assertIs(client.current_request_handler, play)
      lu.assertNil(notices.ReplyToServer)
      lu.assertNil(notices.PlayCard)
    end
  end)
end

function Testziqiao_em_han001_liuxie:testOnlyValidEdictActionsStartANewOperationClock()
  local room, holder = FkTest.room, p(1)
  inRoom(function()
    room:setCurrent(holder)
    room.timeout = 30
    for _, suit in ipairs({ Card.Spade, Card.Heart, Card.Club }) do
      holder:addToPile(P.PILE, room:printCard("ziqiao__jink", suit, 5), true, BANNER)
    end
    local material = room:printCard("ziqiao__jink", Card.Diamond, 5)
    room:obtainCard(holder, material, false, fk.ReasonJustMove)
    local invalid = FkTest.ReplyUseSkill(BANNER, {}, {})
    FkTest.setNextReplies(holder, {
      invalid, invalid, FkTest.ReplyUseSkill(BANNER, {}, { material.id }),
      FkTest.ReplyUseSkill(P.CONSUME, {}, {}), "",
    })
  end)

  local focus, setTimer = room.notifyMoveFocus, room.room.setRequestTimer
  local clocks, timer = {}, nil
  room.room.setRequestTimer = function(self, ms)
    timer = ms
    return setTimer(self, ms)
  end
  room.notifyMoveFocus = function(self, players, command, timeout)
    local request = self.current_request
    if command ~= "PlayCard" then return focus(self, players, command, timeout) end
    -- Simulate time already spent on the original request without waiting in the fixture.
    if #clocks == 0 then request.timestamp = request.timestamp - 7000 end
    focus(self, players, command, timeout)
    table.insert(clocks, { timestamp = request.timestamp, timer = timer })
  end
  local ok, err = pcall(function()
    skill_test.withSkillRequests(room, P.CONSUME, {
      askToChoice = function(_, _, params) return params.choices[1] end,
    }, function()
      inRoom(function() GameEvent.Phase:create(PhaseData:new { who = holder, phase = Player.Play }):exec() end)
    end)
  end)
  room.notifyMoveFocus, room.room.setRequestTimer = focus, setTimer
  assert(ok, err)

  lu.assertEquals(#clocks, 5)
  lu.assertEquals(clocks[1].timer, 30500)
  for i = 2, 3 do
    lu.assertEquals(clocks[i].timestamp, clocks[1].timestamp)
    lu.assertTrue(clocks[i].timer <= 23500)
  end
  for i = 4, 5 do lu.assertEquals(clocks[i].timer, 30500) end
  lu.assertTrue(clocks[4].timestamp > clocks[3].timestamp)
  lu.assertEquals(P.count(holder), 0)
end

function Testziqiao_em_han001_liuxie:testTwoEdictHoldersViewTheClickedPileWithoutAnAction()
  local room, a, b = FkTest.room, p(1), p(2)
  local cardA, cardB
  inRoom(function()
    -- 构造同势力双持有者，常规的授予路径仍受诏书唯一限制。
    room:setPlayerMark(b, P.MARK, 1)
    P.sync(room)
    cardA = room:printCard("ziqiao__jink", Card.Heart, 6).id
    cardB = room:printCard("ziqiao__slash", Card.Spade, 7).id
    a:addToPile(P.PILE, cardA, true, BANNER)
    b:addToPile(P.PILE, cardB, true, BANNER)
    a.phase = Player.Play
  end)
  withEdictRequest(room, a, function(client, play, notices)
    lu.assertTrue(client:edictPanelState(a.id).canOpen)
    local label = table.find(client:skillStates(b.id), function(state) return state.action == "edict" end)
    lu.assertEquals(label.cards, { cardB })
    lu.assertEquals(client:edictCardsForDisplay(b.id), { cardB })
    lu.assertEquals(client:edictCountForDisplay(b.id), 1)
    lu.assertEquals(client:edictCardsForDisplay(a.id), { cardA })
    lu.assertEquals(client:edictPanelState(b.id), {})
    play:update("ZiqiaoEdict", b.id, "open", {})
    lu.assertNil(notices.ZiqiaoOpenEdict)
    lu.assertNil(play.skill_name)
    lu.assertNil(notices.ReplyToServer)
  end)
end


-- ===== 敕令 / 诏书 / 挟天子：真实回合定向验收 =====

local IMPERIAL_CARD = "ziqiao__imperial_order"
local THREATEN = "ziqiao__threaten_emperor_skill"
local THREATEN_CARD = "ziqiao__threaten_emperor"
local JINGCE = "ziqiao__skill_wei032_1"

--- 走真实移动把一张敕令实体置入弃牌堆（AfterCardsMove 跟踪）。
local function imperialToDiscard(room)
  local card = room:printCard(IMPERIAL_CARD, Card.Club, 3)
  room:moveCardTo(card, Card.DiscardPile, nil, fk.ReasonDiscard, "test")
  return card
end

--- 撤掉初平取得的诏书，模拟本局尚无人持有。
local function clearZhaoshu(room)
  for _, player in ipairs(room.players) do
    room:setPlayerMark(player, P.MARK, 0)
  end
  P.sync(room)
end

function Testziqiao_em_han001_liuxie:testImperialOrderTurnEndGrantsZhaoshuWhenNobodyHoldsIt()
  local room, lord, user = FkTest.room, p(1), p(2)
  local card
  local grantLog
  inRoom(function()
    clearZhaoshu(room)
    lu.assertNil(P.holder(room))
    card = imperialToDiscard(room)
    local originalSendLog = room.sendLog
    room.sendLog = function(self, log, ...)
      if type(log) == "table" and log.type == "#ImperialOrderZhaoshu" then grantLog = log end
      return originalSendLog(self, log, ...)
    end
    room:setCurrent(user)
    room.logic:trigger(fk.TurnEnd, user, {})
    room.sendLog = originalSendLog
  end)
  lu.assertIs(P.holder(room), user, "无持有者时由当前回合角色获得诏书")
  lu.assertNotNil(grantLog, "当前回合角色实际获得诏书时应播报获得者")
  lu.assertEquals(grantLog and grantLog.from, user.id, "诏书播报应指向当前回合角色")
  lu.assertNotNil(
    tostring(Fk:translate("#ImperialOrderZhaoshu")):find("因【敕令】获得", 1, true),
    "诏书播报文案应说明因【敕令】获得")
  lu.assertEquals(room:getCardArea(card), Card.Void, "满足后段时该实体移出游戏")
  lu.assertTrue(user:hasSkill(P.CONSUME), "持有者获得四花色消费入口")
  lu.assertTrue(lord:hasSkill(P.BANNER), "同势力角色获得交牌入口")
  lu.assertFalse(p(4):hasSkill(P.BANNER), "异势力不获得交牌入口")
  verifyClientEdictConsumption(room, user)
end

function Testziqiao_em_han001_liuxie:testImperialOrderTurnEndStartsAtCurrentSeat()
  local room, current = FkTest.room, p(3)
  local asked = {}
  skill_test.withSkillRequests(room, "ziqiao__imperial_order_skill", {
    askToChoice = function(_, player)
      table.insert(asked, player.seat)
      return "loseHp"
    end,
  }, function()
    inRoom(function()
      room:setPlayerProperty(p(1), "kingdom", "unknown")
      room:setPlayerProperty(p(7), "kingdom", "unknown")
      imperialToDiscard(room)
      room:setCurrent(current)
      room.logic:trigger(fk.TurnEnd, current, {})
    end)
  end)
  lu.assertEquals(asked, { 7, 1 })
end

function Testziqiao_em_han001_liuxie:testImperialOrderTurnEndSkipsEntityThatLeftDiscardPile()
  local room, user, third = FkTest.room, p(2), p(3)
  local card
  inRoom(function()
    clearZhaoshu(room)
    card = imperialToDiscard(room)
    room:obtainCard(third, card, true, fk.ReasonPrey)
    room:setCurrent(user)
    room.logic:trigger(fk.TurnEnd, user, {})
  end)
  lu.assertNil(P.holder(room), "回合结束前离开弃牌堆的实体不发放诏书")
  lu.assertEquals(room:getCardArea(card), Card.PlayerHand, "未被移出游戏")
  lu.assertTrue(table.contains(third:getCardIds(Player.Hand), card.id))
end

function Testziqiao_em_han001_liuxie:testImperialOrderTurnEndKeepsExistingZhaoshuAndStillRemovesCard()
  local room, lord, user = FkTest.room, p(1), p(2)
  local card
  local grantLog
  lu.assertIs(P.holder(room), lord)
  inRoom(function()
    card = imperialToDiscard(room)
    local originalSendLog = room.sendLog
    room.sendLog = function(self, log, ...)
      if type(log) == "table" and log.type == "#ImperialOrderZhaoshu" then grantLog = log end
      return originalSendLog(self, log, ...)
    end
    room:setCurrent(user)
    room.logic:trigger(fk.TurnEnd, user, {})
    room.sendLog = originalSendLog
  end)
  lu.assertNil(grantLog, "已有诏书时不应重复播报获得诏书")
  lu.assertEquals(room:getCardArea(card), Card.Void, "已有诏书时敕令照常移出游戏")
  lu.assertIs(P.holder(room), lord, "全场诏书唯一，不转移已有诏书")
  lu.assertEquals(user:getMark(P.MARK), 0, "不再发放第二份诏书")
end

function Testziqiao_em_han001_liuxie:testZhaoshuHolderRemovedStillOwnsTokenAndEntryIsSeparate()
  local room, lord, ally = FkTest.room, p(1), p(2)
  inRoom(function()
    room:setPlayerMark(lord, "PlayerRemoved", 1)
    P.sync(room)
  end)
  lu.assertIs(P.holder(room), lord, "被移出游戏期间仍拥有诏书")
  lu.assertNil(P.availableHolder(room, ally), "入口可用性另行过滤")
  lu.assertFalse(ally:hasSkill(P.BANNER), "暂离期间不向同势力开放入口")
  inRoom(function()
    local card = imperialToDiscard(room)
    room:setCurrent(ally)
    room.logic:trigger(fk.TurnEnd, ally, {})
    room:setPlayerMark(lord, "PlayerRemoved", 0)
    P.sync(room)
  end)
  lu.assertIs(P.holder(room), lord, "不据不可见或不可用发第二份诏书")
  lu.assertEquals(ally:getMark(P.MARK), 0)
  lu.assertTrue(ally:hasSkill(P.BANNER), "移回后入口恢复")
end

function Testziqiao_em_han001_liuxie:testThreatenEmperorNominalTurnEndsPlayPhaseThenRequiresRealDiscard()
  local room, user = FkTest.room, p(1)
  local card, pay
  inRoom(function()
    card = room:printCard(THREATEN_CARD, Card.Spade, 1)
    room:obtainCard(user, card, false, fk.ReasonJustMove)
    pay = room:printCard("ziqiao__jink", Card.Heart, 3)
    room:obtainCard(user, pay, false, fk.ReasonJustMove)
    room:setCurrent(user)
    room:handleAddLoseSkills(user, JINGCE, nil, false, true)
    room:setPlayerProperty(user, "hp", 1)
  end)

  local phaseData = PhaseData:new { who = user, phase = Player.Play }
  FkTest.setNextReplies(user, { FkTest.ReplyCard(card, { user }) })
  inRoom(function() GameEvent.Phase:create(phaseData):exec() end)
  lu.assertTrue(phaseData.phase_end, "挟天子应结束本人出牌阶段")
  lu.assertEquals(user:getMark("ziqiao__threaten_emperor-turn"), 1,
    "实际结束出牌阶段后建立回合结束的支付")
  lu.assertEquals(room:getCardArea(card), Card.DiscardPile, "牌按正常用牌流程进入弃牌堆")

  FkTest.setNextReplies(user, { FkTest.ReplyDiscard({ pay.id }) })
  local handBefore = user:getHandcardNum()
  local askedJingce, askedPayment = false, false
  skill_test.withSkillRequests(room, "trigger", {
    askToChoice = function(self, who, params, original)
      if table.contains(params.choices, JINGCE) then
        lu.assertFalse(table.contains(params.choices, THREATEN))
      end
      return original(self, who, params)
    end,
  }, function()
    skill_test.withSkillRequests(room, JINGCE, {
      askToSkillInvoke = function()
        askedJingce = true
        return true
      end,
    }, function()
      skill_test.withSkillRequests(room, THREATEN, {
        askToDiscard = function(self, who, params, original)
          askedPayment = true
          lu.assertTrue(askedJingce)
          lu.assertEquals(who:getHandcardNum(), handBefore + 2)
          return original(self, who, params)
        end,
      }, function()
        inRoom(function() room.logic:trigger(fk.TurnEnd, user, {}) end)
      end)
    end)
  end)
  lu.assertTrue(askedPayment)
  lu.assertEquals(room:getCardArea(pay.id), Card.DiscardPile, "回合结束须弃置一张手牌")
  lu.assertEquals(#room.extra_turn_list, 1, "实际弃置后获得一个额外回合")
  lu.assertIs(room.extra_turn_list[1].who, user)
end

function Testziqiao_em_han001_liuxie:testThreatenEmperorUsableOnlyInOwnNominalTurn()
  local room, user, foreign = FkTest.room, p(1), p(4)
  local card
  inRoom(function()
    card = room:printCard(THREATEN_CARD, Card.Spade, 1)
    room:obtainCard(user, card, false, fk.ReasonJustMove)
    room:setCurrent(user)
    user.phase = Player.Play
  end)
  local sk = card:getSkill(user)
  inRoom(function()
    lu.assertTrue(sk:canUse(user, card), "额定回合的大势力角色可使用")
    lu.assertFalse(sk:canUse(foreign, card), "非大势力角色不可使用")
    room:addTableMark(user, "_extra_turn_count", "test")
    lu.assertFalse(sk:canUse(user, card), "额外回合内不可使用")
    room:setPlayerMark(user, "_extra_turn_count", 0)
  end)
end

local function checkForwardRedirect(cardName)
  local room, lord, attacker = FkTest.room, p(1), p(4)
  inRoom(function()
    local payment = room:printCard(cardName, Card.Spade, 3)
    room:moveCardTo(payment, Card.PlayerEquip, lord, fk.ReasonJustMove)
    local hp = lord.hp
    local slash = room:printCard("ziqiao__slash", Card.Spade, 8)
    room:obtainCard(attacker, slash, false, fk.ReasonJustMove)
    local use = { from = attacker, card = slash, tos = { lord } }
    skill_test.withSkillRequests(room, P.ZHUANPENG, {
      askToCards = function() return { payment.id } end,
    }, function() room:useCard(use) end)
    lu.assertTrue(table.contains(use.nullifiedTargets or {}, lord))
    lu.assertTrue(table.contains(lord:getPile(P.PILE), payment.id))
    lu.assertFalse(table.contains(attacker:getCardIds("h"), payment.id))
    lu.assertEquals(lord.hp, hp)
  end)
end

function Testziqiao_em_han001_liuxie:testZhuanpengForwardSwordInEdictNullifiesSlash()
  checkForwardRedirect("ziqiao__chixiao_sword")
end

function Testziqiao_em_han001_liuxie:testZhuanpengForwardSealInEdictNullifiesSlash()
  checkForwardRedirect("ziqiao__jade_seal")
end

function Testziqiao_em_han001_liuxie:testDeputyRevealCannotReissueOccupiedEdict()
  local room, lord, holder = FkTest.room, p(1), p(2)
  inRoom(function()
    room:changeHero(lord, NORMAL, true, false, false, false, false)
    room:setPlayerMark(lord, "__heg_general", NORMAL)
    room:setPlayerMark(lord, P.MARK, 0)
    lu.assertTrue(P.grant(room, holder))
    lord:hideGeneral(true)
    A.ascend(room, lord, LORD, "han", {kind = "lord"})
    lu.assertIs(P.holder(room), holder)
    room:killPlayer {who = holder}
    lord:revealGeneral(true)
    lu.assertNil(P.holder(room))
    room:invalidateSkill(lord, P.JIANPING)
    room.logic:trigger(fk.GeneralRevealed, lord, {m = LORD})
    lu.assertNil(P.holder(room))
  end)
end

function Testziqiao_em_han001_liuxie:testEdictUsesPublicKingdom()
  local room, lord, one, two = FkTest.room, p(1), p(2), p(3)
  inRoom(function()
    room:setPlayerMark(lord, P.MARK, 0)
    room:changeKingdom(one, "wild")
    room:changeKingdom(two, "wild")
    room:setPlayerProperty(one, "role_shown", true)
    room:setPlayerProperty(two, "role_shown", true)
    for _, role in ipairs({"wild", H.wildKingdoms[1]}) do
      room:setPlayerProperty(one, "role", role)
      room:setPlayerProperty(two, "role", role == "wild" and role or H.wildKingdoms[2])
      lu.assertFalse(P.isSameKingdom(one, two))
      lu.assertTrue(P.isSameKingdom(one, one))
    end
    room:setPlayerProperty(two, "role", H.wildKingdoms[1])
    lu.assertTrue(P.isSameKingdom(one, two))
    room:changeKingdom(one, "unknown")
    room:setPlayerMark(one, "__heg_kingdom", lord.kingdom)
    lu.assertFalse(P.isSameKingdom(one, lord))
    lu.assertTrue(P.isSameKingdom(one, one))
  end)
end

function Testziqiao_em_han001_liuxie:testTianshouIgnoresPrivatePile()
  local room, other = FkTest.room, p(2)
  inRoom(function()
    local seal = room:printCard("ziqiao__jade_seal", Card.Club, 2)
    other:addToPile("test_soldiers", {seal.id}, true)
    room:moveCardTo(seal, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile)
    lu.assertEquals(room:getCardArea(seal.id), Card.DiscardPile)
  end)
end

return { name = "ziqiao_em_han001_liuxie" }
