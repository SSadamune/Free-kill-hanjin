-- 群势力标准包：用牌/目标技能批次的核心真实主流程测试。
-- 覆盖：无双与短兵的响应数叠加、乱武真实用杀且包含最近目标、狂斧按本次
-- 用牌结果结算。本文件已加入 tests/all.lua，纳入默认国战套件。
local prohibitDiscard = __dofile("../../../tests/support/prohibit_discard.lua")
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")

local WUSHUANG = "ziqiao__skill_qun002_1"
local XIAOMENG = "ziqiao__skill_qun002_2"
local DUANBING = "ziqiao__skill_wu016_1"
local LUANJI = "ziqiao__skill_qun004_1"
local SHUANGXIONG = "ziqiao__skill_qun005_1"
local LUANWU = "ziqiao__skill_qun007_2"
local KUANGFU = "ziqiao__skill_qun017_1"
local XIAONI = "ziqiao__skill_qun027_2"
local RULE = "ziqiao__qun_cards_rule"
local STATE = "ziqiao__qun_cards_state"

local DEFAULT_KINGDOMS = { "qun", "qun", "qun", "qun", "qun", "qun", "qun", "qun" }

local function room() return FkTest.room end
local function p(n) return room().players[n] end
local function inRoom(fn) local r; FkTest.runInRoom(function() r = fn() end); return r end
local function grant(player, name)
  inRoom(function() player.room:handleAddLoseSkills(player, name, nil, false, true) end)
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
local function clearCards(player)
  inRoom(function()
    local ids = player:getCardIds("hej")
    if #ids > 0 then room():moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false) end
  end)
end
local function setKingdom(player, kingdom)
  inRoom(function()
    player.kingdom = kingdom
    room():setPlayerProperty(player, "kingdom", kingdom)
    room():setPlayerMark(player, "__heg_kingdom", kingdom)
    room():setPlayerMark(player, "__heg_wild", 0)
  end)
end
local function prepare()
  Fk.currentResponsePattern = nil
  local r = support.initZiqiaoRoom()
  inRoom(function()
    skill_test.installBlankGenerals(r, DEFAULT_KINGDOMS)
    -- 模式未接线时由测试显式安装独立房间规则；Codex 接线后避免重复安装。
    if not r:hasSkill(RULE) then r:addSkill(RULE) end
  end)
  return r
end
local function teardown() Fk.currentResponsePattern = nil; support.clearRoom() end
-- 与客户端按钮回包一致的主动技真实入口；避免依赖 PlayCard 请求的回复消费。
local function runActiveSkill(player, skillName, targetIds, subcards)
  inRoom(function()
    room():handleUseCardReply(player, {
      card = { skill = skillName, subcards = subcards or {} },
      targets = targetIds or {},
    }, nil)
  end)
end

Testziqiao_qun_cards = { setup = prepare, tearDown = teardown }

-- 在相邻两次指定之间改变技能归属，观察各目标自己的响应基数。
local function checkWushuangTargets(name, change, expected)
  local user, a, b = p(1), p(2), p(3)
  for _, who in ipairs({ user, a, b }) do clearCards(who) end
  if change ~= "gain" then grant(user, WUSHUANG) end
  local id = give(user, name)
  local counts = {}
  inRoom(function()
    local r = room()
    r.current = user
    local trigger = r.logic.trigger
    r.logic.trigger = function(self, event, target, data, ...)
      if event ~= fk.TargetSpecified or data.card.id ~= id then
        return trigger(self, event, target, data, ...)
      end
      if data.to == b then data:setResponseTimes(2, b) end
      local result = trigger(self, event, target, data, ...)
      counts[data.to.id] = data:getResponseTimes(data.to)
      if data.firstTarget and change then
        r:handleAddLoseSkills(user, change == "gain" and WUSHUANG or "-" .. WUSHUANG)
      end
      return result
    end
    r:useCard(UseCardData:new { from = user, tos = { a, b }, card = Fk:getCardById(id) })
    r.logic.trigger = trigger
  end)
  lu.assertEquals({ counts[a.id], counts[b.id] }, expected)
  if not change then lu.assertEquals(user:usedSkillTimes(WUSHUANG, Player.HistoryGame), 1) end
end

function Testziqiao_qun_cards:testWushuangOncePerSlash()
  checkWushuangTargets("ziqiao__slash", nil, { 2, 3 })
end

function Testziqiao_qun_cards:testWushuangLostBetweenDuelTargets()
  checkWushuangTargets("ziqiao__duel", "lose", { 2, 3 })
end

function Testziqiao_qun_cards:testWushuangGainedBetweenSlashTargets()
  checkWushuangTargets("ziqiao__slash", "gain", { 1, 2 })
end

-- 无双按当前响应数 +1，短兵再 +1：目标需要三张【闪】；只给两张仍会受到伤害。
function Testziqiao_qun_cards:testWushuangStacksWithDuanbing()
  local p1, p2 = p(1), p(2)
  grant(p1, WUSHUANG)
  grant(p1, DUANBING)
  clearCards(p1)
  clearCards(p2)
  local slash = give(p1, "ziqiao__slash", Card.Spade, 8)
  local jink1 = give(p2, "ziqiao__jink", Card.Heart, 2)
  local jink2 = give(p2, "ziqiao__jink", Card.Diamond, 3)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    p1.hp = p1.maxHp
    p2.hp = p2.maxHp
  end)
  FkTest.setNextReplies(p1, { "" })
  FkTest.setNextReplies(p2, {
    FkTest.ReplyCard(Fk:getCardById(jink1)),
    FkTest.ReplyCard(Fk:getCardById(jink2)),
    "",
  })
  inRoom(function()
    room():useCard(UseCardData:new {
      from = p1,
      tos = { p2 },
      card = Fk:getCardById(slash),
      extra_data = {},
    })
  end)
  lu.assertEquals(p2.hp, p2.maxHp - 1)
end

function Testziqiao_qun_cards:testDuanbingAddsDistanceOneTargetEvenOutsideAttackRange()
  local user, original, adjacent = p(1), p(3), p(8)
  grant(user, DUANBING)
  clearCards(original)
  clearCards(adjacent)
  local slash = give(user, "ziqiao__slash", Card.Spade, 8)
  local added, distance, inRange
  FkTest.setNextReplies(user, { FkTest.ReplyChoosePlayer({ adjacent }) })
  FkTest.setNextReplies(original, { "" })
  FkTest.setNextReplies(adjacent, { "" })
  inRoom(function()
    room():setCurrent(user)
    user.inMyAttackRange = function(_, target) return target == original end
    distance = user:distanceTo(adjacent)
    inRange = user:inMyAttackRange(adjacent)
    local use = UseCardData:new {
      from = user, tos = { original }, card = Fk:getCardById(slash), extra_data = {},
    }
    room():useCard(use)
    added = table.contains(use.tos, adjacent)
  end)
  lu.assertEquals(distance, 1)
  lu.assertFalse(inRange)
  lu.assertTrue(added)
end

-- 乱武要求真实使用【杀】且目标包含最近角色；其余角色取消则各失去 1 点体力。
function Testziqiao_qun_cards:testLuanwuRealSlashIncludesNearest()
  local p1, p2 = p(1), p(2)
  grant(p1, LUANWU)
  for i = 1, 8 do clearCards(p(i)) end
  local slash = give(p2, "ziqiao__slash", Card.Spade, 9)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    for i = 1, 8 do p(i).hp = p(i).maxHp end
  end)
  -- p2 用真实【杀】指定 p1（与 p2 距离最近）；p1 不用【闪】。
  FkTest.setNextReplies(p2, { FkTest.ReplyCard(Fk:getCardById(slash), { p1 }) })
  for i = 3, 8 do FkTest.setNextReplies(p(i), { "" }) end
  FkTest.setNextReplies(p1, { "" })
  local uses = 0
  local name = "#qun_cards_test_slash_using"
  local skel = fk.CreateSkill { name = name }
  skel:addEffect(fk.CardUsing, {
    global = true,
    can_trigger = function(self, event, target, owner, data)
      return target == owner and owner == p2 and data ~= nil
        and data.from == p2 and data.card ~= nil and data.card.trueName == "slash"
    end,
    on_cost = Util.TrueFunc,
    on_use = function() uses = uses + 1 end,
  })
  local probe = skel:createSkill()
  Fk.skills[name] = probe
  inRoom(function() room():addSkill(probe) end)
  runActiveSkill(p1, LUANWU, {}, {})
  lu.assertEquals(p1.hp, p1.maxHp - 1)
  lu.assertEquals(p2.hp, p2.maxHp)
  -- 乱武要求真实使用【杀】，但该使用不占通常次数，不能以 usedCardTimes 计。
  lu.assertEquals(uses, 1)
  lu.assertEquals(room():getCardArea(slash), Card.DiscardPile)
  for i = 3, 8 do lu.assertEquals(p(i).hp, p(i).maxHp - 1) end
end

function Testziqiao_qun_cards:testKuangfuChecksActorAndRequiresSlash()
  local user, owner = p(1), p(2)
  grant(user, KUANGFU)
  clearCards(user)
  clearCards(owner)
  local function equip(who, name)
    local id = give(who, name, Card.Heart, 5)
    inRoom(function()
      room():moveCardTo({ id }, Card.PlayerEquip, who, fk.ReasonPut, "test", nil, true)
    end)
    return id
  end
  inRoom(function()
    room().current = user
    user.phase = Player.Play
  end)
  local mine = equip(user, "ziqiao__chitu")
  prohibitDiscard(room(), user, mine)
  local protected = equip(owner, "ziqiao__jueying")
  prohibitDiscard(room(), nil, protected)
  local function canUse()
    return inRoom(function() return Fk.skills[KUANGFU]:canUse(user) end)
  end
  lu.assertFalse(canUse())
  local theirs = equip(owner, "ziqiao__chitu")
  prohibitDiscard(room(), owner, theirs)
  lu.assertFalse(user:prohibitDiscard(theirs))
  lu.assertEquals(room():getCardArea(theirs), Card.PlayerEquip)
  lu.assertTrue(canUse())
  local hp, asked = owner.hp, false
  FkTest.setNextReplies(owner, { "" })
  skill_test.withSkillRequests(room(), KUANGFU, {
    askToChooseCard = function(_, _, params)
      lu.assertEquals(params.flag.card_data, { { "$Equip", { theirs } } })
      return theirs
    end,
    askToChoosePlayers = function(self, chooser, params)
      lu.assertEquals(params.prompt, "#ziqiao__skill_qun017_1-target")
      lu.assertFalse(params.cancelable)
      asked = true
      return { owner }
    end,
  }, function()
    runActiveSkill(user, KUANGFU, {}, {})
  end)
  lu.assertTrue(asked)
  lu.assertEquals(owner.hp, hp - 1)
  lu.assertEquals(room():getCardArea(theirs), Card.DiscardPile)
  lu.assertEquals(room():getCardArea(protected), Card.PlayerEquip)
  lu.assertEquals(room():getCardArea(mine), Card.PlayerEquip)
end

function Testziqiao_qun_cards:testKuangfuPreventedDiscardStillSlashesWithoutDraw()
  local user, target = p(1), p(2)
  grant(user, KUANGFU)
  grant(user, "ziqiao__skill_shu007_2")
  clearCards(user)
  clearCards(target)
  local sword = give(user, "ziqiao__qinggang_sword", Card.Spade, 6)
  inRoom(function()
    room():moveCardTo({ sword }, Card.PlayerEquip, user, fk.ReasonPut, "test", nil, true)
    room().current, user.phase = user, Player.Play
    target.hp = target.maxHp
  end)
  FkTest.setNextReplies(target, { "" })
  FkTest.setNextReplies(user, { FkTest.ReplyChooseCards({ sword }), FkTest.ReplyChoosePlayer({target}) })
  skill_test.withSkillRequests(room(), KUANGFU, {
    askToChooseCard = function() return sword end,
  }, function() runActiveSkill(user, KUANGFU, {}, {}) end)
  lu.assertEquals(room():getCardArea(sword), Card.PlayerEquip)
  lu.assertEquals(target.hp, target.maxHp - 1)
  lu.assertEquals(user:getHandcardNum(), 0)
end

-- 狂斧弃置自己的装备且本次【杀】造成伤害：摸两张牌。
function Testziqiao_qun_cards:testKuangfuOwnEquipmentDamageDrawsTwo()
  local p1, p2 = p(1), p(2)
  grant(p1, KUANGFU)
  clearCards(p1)
  clearCards(p2)
  local equip = give(p1, "ziqiao__chitu", Card.Heart, 5)
  inRoom(function()
    room():moveCardTo({ equip }, Card.PlayerEquip, p1, fk.ReasonPut, "test", nil, true)
    room().current = p1
    p1.phase = Player.Play
    p1.hp = p1.maxHp
    p2.hp = p2.maxHp
  end)
  FkTest.setNextReplies(p2, { "" })
  FkTest.setNextReplies(p1, { FkTest.ReplyChoosePlayer({ p2 }) })
  skill_test.withSkillRequests(room(), KUANGFU, {
    askToChooseCard = function(self, player, params, original)
      if params.skill_name == KUANGFU then return equip end
      return original(self, player, params)
    end,
  }, function()
    runActiveSkill(p1, KUANGFU, {}, {})
  end)
  lu.assertEquals(p2.hp, p2.maxHp - 1)
  lu.assertEquals(#p1:getCardIds("h"), 2)
end

-- 乱击响应摸牌由独立房间规则完成：response.from 定位本次使用者，且不需要
-- 袁绍仍持有乱击。
function Testziqiao_qun_cards:testLuanjiDrawRuleUsesResponseFromWithoutSkill()
  local p1, p2 = p(1), p(2)
  clearCards(p1)
  clearCards(p2)
  local jink = give(p2, "ziqiao__jink", Card.Heart, 2)
  local aoe = Fk:cloneCard("ziqiao__archery_attack")
  aoe.skillName = LUANJI
  local before = #p2:getCardIds("h")
  local asked = 0
  skill_test.withSkillRequests(room(), LUANJI, {
    askToSkillInvoke = function()
      asked = asked + 1
      return true
    end,
  }, function()
    inRoom(function()
      room().logic:trigger(fk.CardRespondFinished, p2, {
        card = Fk:getCardById(jink),
        responseToEvent = { card = aoe, from = p1 },
      })
    end)
  end)
  lu.assertEquals(asked, 1) -- 房间规则只对 target 本人询问一次
  lu.assertEquals(#p2:getCardIds("h"), before + 1)
end

-- 狂斧的后续摸牌由独立房间规则按 use.extra_data 的 user 结算，不需要潘凤仍
-- 持有狂斧。
function Testziqiao_qun_cards:testKuangfuRuleSettlesWithoutSkill()
  local p1, p2 = p(1), p(2)
  clearCards(p1)
  clearCards(p2)
  local slash = Fk:cloneCard("ziqiao__slash")
  slash.skillName = KUANGFU
  inRoom(function()
    room().logic:trigger(fk.CardUseFinished, p1, {
      from = p1,
      card = slash,
      tos = { p2 },
      damageDealt = { [p2] = 1 },
      extra_data = { ziqiao_qun017 = { user = p1.id, self = true } },
    })
  end)
  lu.assertEquals(#p1:getCardIds("h"), 2)
end

-- 乱击花色记录由房间规则每回合清理，即使袁绍已失去乱击也不会跨回合残留。
function Testziqiao_qun_cards:testLuanjiSuitMarkClearsAfterSkillLost()
  local p1 = p(1)
  grant(p1, LUANJI)
  inRoom(function()
    room():setPlayerMark(p1, "@[ziqiao_luanji_suits]", { Card.Heart })
    room():handleAddLoseSkills(p1, "-" .. LUANJI, nil, false, true)
    room().logic:trigger(fk.TurnEnd, p1, {})
  end)
  lu.assertEquals(#p1:getTableMark("@[ziqiao_luanji_suits]"), 0)
end

-- 虓猛：吕布使用转化【决斗】，由当前回合角色（不是吕布）追加一名不同势力目标，
-- 整次决斗真实结算到新增目标。
function Testziqiao_qun_cards:testXiaomengCurrentTurnAddsDifferentKingdomToConvertedDuel()
  local p1, p2, p3, p4 = p(1), p(2), p(3), p(4)
  grant(p1, XIAOMENG)
  setKingdom(p3, "wei")
  setKingdom(p4, "shu")
  for _, q in ipairs({ p1, p3, p4 }) do clearCards(q) end
  local sub = give(p1, "ziqiao__jink", Card.Spade, 4)
  inRoom(function()
    room().current = p2
    p1.hp = p1.maxHp
    p2.hp = p2.maxHp
    p3.hp = p3.maxHp
    p4.hp = p4.maxHp
  end)
  local duel = Fk:cloneCard("ziqiao__duel")
  duel.skillName = SHUANGXIONG
  duel:addSubcard(sub)
  FkTest.setNextReplies(p2, { FkTest.ReplyChoosePlayer({ p4 }) })
  FkTest.setNextReplies(p3, { "" })
  FkTest.setNextReplies(p4, { "" })
  inRoom(function()
    room():useCard(UseCardData:new {
      from = p1,
      tos = { p3 },
      card = duel,
      extra_data = {},
    })
  end)
  lu.assertEquals(p1:usedCardTimes("duel", Player.HistoryGame), 1)
  lu.assertEquals(p3.hp, p3.maxHp - 1)
  lu.assertEquals(p4.hp, p4.maxHp - 1)
  lu.assertEquals(p2.hp, p2.maxHp)
end

function Testziqiao_qun_cards:testHiddenXiaomengDuringAnotherPlayersFengwu()
  local r, owner, active, victim = room(), p(1), p(2), p(3)
  local asked = {}
  inRoom(function()
    skill_test.installDualGenerals(r, owner, {
      main = "ziqiao_heg__qun002", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    skill_test.installDualGenerals(r, active, {
      main = "ziqiao_heg__jin016", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    owner:hideGeneral(false)
    owner:prelightSkill(XIAOMENG, true)
    r:setCurrent(active)
    active.phase = Player.Play
  end)
  clearCards(victim)
  local hp = victim.hp
  local duel = give(owner, "ziqiao__duel")
  local ownDuel = give(owner, "ziqiao__duel")
  FkTest.setNextReplies(owner, { FkTest.ReplyCard(Fk:getCardById(duel), { victim }) })
  skill_test.withSkillRequests(r, XIAOMENG, {
    askToChoosePlayers = function(_, who)
      table.insert(asked, who.id)
      return {}
    end,
  }, function()
    inRoom(function()
      r:handleUseCardReply(active, FkTest.ReplyUseSkill("ziqiao__skill_jin016_2", { owner }, {}))
      r:setCurrent(owner)
      owner.phase = Player.Play
      r:useCard { from = owner, tos = { victim }, card = Fk:getCardById(ownDuel) }
    end)
  end)
  lu.assertEquals(r:getCardArea(duel), Card.DiscardPile)
  lu.assertEquals(r:getCardArea(ownDuel), Card.DiscardPile)
  lu.assertEquals(victim.hp, hp - 2)
  lu.assertEquals(asked, { owner.id }, "吕布暗置时，只有在本人回合才能为决斗追加目标")
  lu.assertEquals(owner.general, "anjiang")
end

function Testziqiao_qun_cards:testXiaomengWithPhysicalHandDuelAndPublicDifferentKingdom()
  local user, original, extra, hidden = p(1), p(2), p(3), p(4)
  inRoom(function()
    skill_test.installDualGenerals(room(), user, {
      main = "ziqiao_heg__qun002", deputy = user.deputyGeneral, kingdom = "qun",
    })
    room():setCurrent(user)
    user.phase = Player.Play
  end)
  setKingdom(extra, "wei")
  setKingdom(hidden, "unknown")
  for i = 1, 8 do clearCards(p(i)) end
  local duel = give(user, "ziqiao__duel", Card.Spade, 1)
  local chooserId, candidateIds
  skill_test.withSkillRequests(room(), XIAOMENG, {
    askToChoosePlayers = function(self, player, params, ask)
      chooserId = player.id
      candidateIds = table.map(params.targets, Util.IdMapper)
      return ask(self, player, params)
    end,
  }, function()
    FkTest.setNextReplies(user, { FkTest.ReplyChoosePlayer({ extra }) })
    FkTest.setNextReplies(original, { "" })
    FkTest.setNextReplies(extra, { "" })
    inRoom(function()
      local use = room():handleUseCardReply(user, { card = duel, targets = { original.id } })
      use.extra_data = {}
      room():useCard(UseCardData:new(use))
    end)
  end)
  lu.assertEquals(chooserId, user.id)
  lu.assertEquals(candidateIds, { extra.id })
  lu.assertEquals(user:usedCardTimes("duel", Player.HistoryGame), 1)
  lu.assertEquals(extra.hp, extra.maxHp - 1)
end

function Testziqiao_qun_cards:testXiaomengWithoutExtraTargetCanOnlyCancel()
  local user, original, hidden = p(1), p(2), p(3)
  inRoom(function()
    skill_test.installDualGenerals(room(), user, {
      main = "ziqiao_heg__qun002", deputy = user.deputyGeneral, kingdom = "qun",
    })
    room():setCurrent(user)
    user.phase = Player.Play
  end)
  setKingdom(original, "wei")
  setKingdom(hidden, "unknown")
  for i = 1, 8 do clearCards(p(i)) end
  local duel = give(user, "ziqiao__duel", Card.Spade, 1)
  local hp = original.hp

  local sentTargets, okEnabled, cancelEnabled, reply
  skill_test.withSkillRequests(room(), "choose_players_skill", {
    askToUseActiveSkill = function(self, chooser, params, ask)
      if params.extra_data.skillName == XIAOMENG then
        sentTargets = params.extra_data.targets
        client_room.run(self, function(clientPlayers)
          local board = Fk:getBoardGame(self:getSettings("gameMode"))
          local client = board.client_klass:new(ClientInstance.client)
          local handler = client.request_handlers.AskForUseActiveSkill:new(clientPlayers[chooser.seat], {
            params.skill_name, params.prompt, params.cancelable, params.extra_data,
          })
          local skill = Fk.skills[params.skill_name]
          local extraData, notify = skill._extra_data, ClientInstance.notifyUI
          skill._extra_data = params.extra_data
          ClientInstance.notifyUI = function(_, command, data)
            if command == "ReplyToServer" then reply = data end
          end
          local ok, err = pcall(function()
            handler:setup()
            local buttons = handler.scene:getAllItems("Button")
            okEnabled, cancelEnabled = buttons.OK.enabled, buttons.Cancel.enabled
            handler:update("Button", "Cancel", "click", {})
            handler:_finish()
          end)
          skill._extra_data, ClientInstance.notifyUI = extraData, notify
          if not ok then error(err, 0) end
        end)
        if reply then FkTest.setNextReplies(chooser, { reply }) end
      end
      return ask(self, chooser, params)
    end,
  }, function()
    inRoom(function() support.playCard(room(), user, Fk:getCardById(duel), { original }) end)
  end)

  lu.assertEquals(sentTargets, {})
  lu.assertFalse(okEnabled)
  lu.assertTrue(cancelEnabled)
  lu.assertEquals(reply, "__cancel")
  lu.assertEquals(user:usedSkillTimes(XIAOMENG, Player.HistoryTurn), 0)
  lu.assertEquals(original.hp, hp - 1)
end

local function checkShuangxiongReveal(hidden, lastCard)
  local r, owner = room(), p(1)
  inRoom(function()
    -- 保留敌方，避免明置时全场同势力令对局提前结束。
    skill_test.installDualGenerals(r, p(2), {
      main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    skill_test.installDualGenerals(r, owner, {
      main = "ziqiao_heg__qun005", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    if hidden then
      owner:hideGeneral(false)
      owner:prelightSkill(SHUANGXIONG, true)
    end
  end)
  clearCards(owner)
  local red = give(owner, "ziqiao__jink", Card.Heart, 2)
  local black = not lastCard and give(owner, "ziqiao__slash", Card.Spade, 3)
  local atDiscard
  local probe = fk.CreateSkill { name = "#ziqiao_shuangxiong_reveal_test" }
  probe:addEffect(fk.AfterCardsMove, {
    global = true,
    can_refresh = function(self, event, target, player) return player == owner end,
    on_refresh = function(self, event, target, player, moves)
      for _, move in ipairs(moves) do
        if move.skillName == SHUANGXIONG and move.moveReason == fk.ReasonDiscard then
          atDiscard = owner.general
        end
      end
    end,
  })
  FkTest.setNextReplies(owner, { FkTest.ReplyDiscard({ red }) })
  inRoom(function()
    r.current = owner
    r:addSkill(probe:createSkill())
    r.logic:trigger(fk.EventPhaseEnd, owner, PhaseData:new {
      who = owner, reason = "game_rule", phase = Player.Draw,
    })
  end)
  lu.assertEquals(r:getCardArea(red), Card.DiscardPile)
  lu.assertEquals(atDiscard, "ziqiao_heg__qun005")
  lu.assertEquals(owner:usedSkillTimes(SHUANGXIONG, Player.HistoryTurn), 1)
  lu.assertEquals(owner:getMark("ziqiao_shuangxiong_color"), "red")
  lu.assertTrue(owner:hasSkill(STATE))
  black = black or give(owner, "ziqiao__slash", Card.Spade, 3)
  lu.assertTrue(Fk.skills[STATE]:cardFilter(owner, black, {}, {}))
  lu.assertEquals(Fk.skills[STATE]:viewAs(owner, { black }).trueName, "duel")
end

function Testziqiao_qun_cards:testShuangxiongRevealsBeforeDiscard()
  checkShuangxiongReveal(true, false)
end

function Testziqiao_qun_cards:testShuangxiongRevealsBeforeDiscardingLastCard()
  checkShuangxiongReveal(true, true)
end

function Testziqiao_qun_cards:testShownShuangxiongDiscardsLastCard()
  checkShuangxiongReveal(false, true)
end

function Testziqiao_qun_cards:testShuangxiongPreventedDiscardPaysWithoutColor()
  local owner = p(1)
  clearCards(owner)
  grant(owner, SHUANGXIONG)
  grant(owner, "ziqiao__skill_shu007_2")
  local sword = give(owner, "ziqiao__qinggang_sword", Card.Heart, 5)
  inRoom(function() room():moveCardTo(sword, Card.PlayerEquip, owner, fk.ReasonPut) end)
  FkTest.setNextReplies(owner, { FkTest.ReplyDiscard({ sword }), FkTest.ReplyChooseCards({ sword }) })
  inRoom(function()
    room().current = owner
    room().logic:trigger(fk.EventPhaseEnd, owner, PhaseData:new {
      who = owner, reason = "game_rule", phase = Player.Draw,
    })
  end)
  lu.assertEquals(room():getCardArea(sword), Card.PlayerEquip)
  lu.assertEquals(owner:usedSkillTimes(SHUANGXIONG, Player.HistoryGame), 1)
  lu.assertEquals(owner:getMark("ziqiao_shuangxiong_color"), 0)
  lu.assertFalse(owner:hasSkill(STATE))
end

function Testziqiao_qun_cards:testShuangxiongCombinesPermissionsUntilTurnEnd()
  local owner = p(1)
  clearCards(owner)
  grant(owner, SHUANGXIONG)
  local red = give(owner, "ziqiao__peach", Card.Heart, 2)
  local black = give(owner, "ziqiao__slash", Card.Spade, 3)
  local state = Fk.skills[STATE]
  local function activate(suit)
    local cost = give(owner, "ziqiao__jink", suit, 5)
    FkTest.setNextReplies(owner, { FkTest.ReplyDiscard({ cost }) })
    inRoom(function()
      room().current = owner
      room().logic:trigger(fk.EventPhaseEnd, owner, PhaseData:new {
        who = owner, reason = "game_rule", phase = Player.Draw,
      })
    end)
    lu.assertEquals(room():getCardArea(cost), Card.DiscardPile)
  end
  activate(Card.Heart)
  activate(Card.Diamond)
  lu.assertFalse(state:cardFilter(owner, red, {}, {}))
  lu.assertTrue(state:cardFilter(owner, black, {}, {}))
  activate(Card.Spade)
  inRoom(function()
    room():handleAddLoseSkills(owner, "-" .. SHUANGXIONG, nil, false, true)
  end)
  for _, id in ipairs({ black, red }) do
    lu.assertTrue(state:cardFilter(owner, id, {}, {}))
    lu.assertEquals(state:viewAs(owner, { id }).trueName, "duel")
  end
  local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
  local label = table.find(status.forPlayer(owner), function(entry)
    return entry.id == "ziqiao_shuangxiong_color"
  end)
  lu.assertEquals(label.value, "红色、黑色")
  inRoom(function()
    room().logic:trigger(fk.TurnEnd, owner, TurnData:new(owner, "game_rule"))
  end)
  lu.assertFalse(owner:hasSkill(STATE, true))
  lu.assertFalse(state:cardFilter(owner, red, {}, {}))
  lu.assertFalse(state:cardFilter(owner, black, {}, {}))
end

-- 双雄：真实摸牌阶段结束弃红牌，本回合将黑色牌当【决斗】使用；决斗令自己
-- 受到伤害后，结束阶段收回该伤害牌的实体牌。覆盖转化权限与独立收牌。
function Testziqiao_qun_cards:testShuangxiongConvertDuelAndRetrieveDamageCard()
  local p1, p2 = p(1), p(2)
  grant(p1, SHUANGXIONG)
  clearCards(p1)
  clearCards(p2)
  local red = give(p1, "ziqiao__peach", Card.Heart, 3)
  local black = give(p1, "ziqiao__jink", Card.Spade, 5)
  local p2Slash = give(p2, "ziqiao__slash", Card.Spade, 8)
  inRoom(function()
    room().current = p1
    p1.hp = p1.maxHp
    p2.hp = p2.maxHp
  end)

  -- 真实回合会先摸两张牌；测试专用探针在出牌阶段开始时清掉随机摸牌，
  -- 只保留要转化的黑色牌，并以正式 handleUseCardReply 入口完成转化使用，
  -- 随后结束该阶段，避免额外的 PlayCard 请求消费回复。
  local name = "#qun_cards_test_keep_black"
  local skel = fk.CreateSkill { name = name }
  skel:addEffect(fk.EventPhaseStart, {
    global = true,
    can_trigger = function(self, event, target, owner, data)
      return target == p1 and owner == p1 and data.phase == Player.Play
    end,
    on_cost = Util.TrueFunc,
    on_use = function(self, event, target, owner, data)
      local ids = table.filter(p1:getCardIds("h"), function(id) return id ~= black end)
      if #ids > 0 then
        room():moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
      end
      room():handleUseCardReply(p1, {
        card = { skill = STATE, subcards = { black } },
        targets = { p2.id },
      }, nil)
      data.phase_end = true
    end,
  })
  local probe = skel:createSkill()
  Fk.skills[name] = probe
  inRoom(function() room():addSkill(probe) end)

  FkTest.setNextReplies(p2, { FkTest.ReplyCard(Fk:getCardById(p2Slash)) })
  FkTest.setNextReplies(p1, {
    FkTest.ReplyDiscard({ red }), -- 弃置红牌
    "",                           -- 决斗中不打出【杀】
  })
  -- 摸牌阶段结束的弃牌请求已并入发动确认；结束阶段的收牌仍单独确认发动，
  -- 直接确认以免“无【杀】可响应”时响应请求被跳过导致收牌回复错位。
  skill_test.withSkillRequests(room(), SHUANGXIONG, {
    askToSkillInvoke = function() return true end,
  }, function()
    inRoom(function()
      GameEvent.Turn:create(TurnData:new(p1, "game_rule", {
        Player.Draw, Player.Play, Player.Finish,
      })):exec()
    end)
  end)
  lu.assertEquals(p1.hp, p1.maxHp - 1)
  lu.assertEquals(room():getCardArea(black), Card.PlayerHand)
  lu.assertTrue(table.contains(p1:getCardIds("h"), black))
end

-- 骁逆：一次多目标【杀】中一名目标用【闪】，另一名受伤；用牌结束后由未受伤
-- 的原目标弃置两张牌。
function Testziqiao_qun_cards:testXiaoniMultiTargetDiscardsFromUndamagedTarget()
  local p1, p2, p3 = p(1), p(2), p(3)
  inRoom(function()
    room():changeHero(p1, "ziqiao_heg__qun027", false, false, false, false, false)
  end)
  setKingdom(p(1), "qun")
  setKingdom(p(2), "wei")
  inRoom(function()
    p3:hideGeneral(false)
    p3:hideGeneral(true)
  end)
  setKingdom(p(3), "unknown")
  setKingdom(p(4), "qun")
  for _, q in ipairs({ p1, p2, p3 }) do clearCards(q) end
  local jink = give(p3, "ziqiao__jink", Card.Heart, 2)
  local c1 = give(p3, "ziqiao__slash", Card.Spade, 3)
  local c2 = give(p3, "ziqiao__peach", Card.Heart, 4)
  local c3 = give(p3, "ziqiao__analeptic", Card.Diamond, 5)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    p1.hp = p1.maxHp
    p2.hp = p2.maxHp
    p3.hp = p3.maxHp
  end)
  local reply
  client_room.run(room(), function(clients)
    local board = assert(Fk:getBoardGame("ziqiao_heg_mode"))
    local ClientPlay = board.client_klass:new(ClientInstance.client).request_handlers.PlayCard
    local handler = ClientPlay:new(clients[1])
    handler:setup()
    lu.assertTrue(handler:skillButtonValidity(XIAONI))
    handler:selectSkill(XIAONI, { selected = true })
    lu.assertEquals(handler.selected_targets, {})
    lu.assertFalse(handler:feasible(), "未选人不能确认骁逆")
    lu.assertFalse(handler:targetValidity(p(4).id), "不能指定同势力角色")
    lu.assertTrue(handler:targetValidity(p2.id))
    lu.assertTrue(handler:targetValidity(p3.id), "可指定距离大于一且势力未确定的角色")
    handler:selectTarget(p2.id, { selected = true })
    handler:selectTarget(p3.id, { selected = true })
    lu.assertTrue(handler:feasible())
    local original = ClientInstance.notifyUI
    ClientInstance.notifyUI = function(_, command, data)
      if command == "ReplyToServer" then reply = data end
    end
    local ok, err = pcall(handler.doOKButton, handler)
    ClientInstance.notifyUI = original
    if not ok then error(err, 0) end
    handler:_finish()
  end)
  lu.assertNotNil(reply)
  lu.assertEquals(reply.targets, { p2.id, p3.id })
  lu.assertEquals(p1:usedSkillTimes(XIAONI, Player.HistoryGame), 0)
  local jingchu = "ziqiao__skill_han047_2"
  grant(p1, jingchu)
  FkTest.setNextReplies(p2, { "" })
  FkTest.setNextReplies(p3, { FkTest.ReplyCard(Fk:getCardById(jink)) })
  local askedCards, askedOrder = false, false
  skill_test.withSkillRequests(room(), "trigger", {
    askToChoice = function(self, player, params, original)
      if table.contains(params.choices, jingchu) and #params.choices > 1 then
        askedOrder = true
        local aftermath = table.find(params.choices, function(choice)
          return Fk:translate(choice) == "骁逆：弃置未受伤目标的牌"
        end)
        lu.assertNotNil(aftermath, "同时能结算径出时应显示骁逆的实际效果")
        return aftermath
      end
      return original(self, player, params)
    end,
  }, function()
    skill_test.withSkillRequests(room(), XIAONI, {
      askToChooseCards = function(_, _, params)
        lu.assertIs(params.target, p3)
        askedCards = true
        return { c1, c2 }
      end,
    }, function()
      inRoom(function() room():handleUseCardReply(p1, reply, nil) end)
    end)
  end)
  lu.assertEquals(p1:usedSkillTimes(XIAONI, Player.HistoryGame), 1)
  lu.assertTrue(askedOrder)
  lu.assertTrue(askedCards) -- 房间规则确实以 askToChooseCards 选未受伤目标的两张牌
  lu.assertEquals(p2.hp, p2.maxHp - 1)
  lu.assertEquals(p3.hp, p3.maxHp)
  lu.assertTrue(table.contains(p3:getCardIds("h"), c3))
  lu.assertFalse(table.contains(p3:getCardIds("h"), c1))
  lu.assertFalse(table.contains(p3:getCardIds("h"), c2))
end

-- 一张材料只允许【奇策】声明一个决斗目标。【虓猛】在声明后追加的目标同样结算。
function Testziqiao_qun_cards:testQiceOneCardDuelAcceptsXiaomengExtraTarget()
  local user, first, extra = p(1), p(3), p(4)
  local qice = "ziqiao__skill_wei020_1"
  grant(user, qice)
  grant(user, XIAOMENG)
  setKingdom(first, "wei")
  setKingdom(extra, "shu")
  for _, player in ipairs({ user, first, extra }) do clearCards(player) end
  local material = give(user, "ziqiao__jink", Card.Heart, 4)
  inRoom(function()
    room().current = user
    user.phase = Player.Play
  end)
  local firstHp, extraHp = first.hp, extra.hp
  FkTest.setNextReplies(user, { FkTest.ReplyChoosePlayer({ extra }) })
  FkTest.setNextReplies(first, { "" })
  FkTest.setNextReplies(extra, { "" })
  local completed = inRoom(function()
    local skill = Fk.skills[qice]
    skill.interaction.data = "ziqiao__duel"
    lu.assertTrue(skill:feasible(user, { first }, {}))
    lu.assertFalse(skill:feasible(user, { first, extra }, {}))
    skill_test.withSkillRequests(room(), qice, {
      askToChoice = function() return "Cancel" end,
    }, function()
      room():handleUseCardReply(user, {
        card = { skill = qice, subcards = {} }, interaction_data = "ziqiao__duel",
        targets = { first.id },
      })
    end)
    return true
  end)
  lu.assertTrue(completed)
  lu.assertEquals(user:usedCardTimes("duel", Player.HistoryGame), 1)
  lu.assertEquals(room():getCardArea(material), Card.DiscardPile)
  lu.assertEquals(first.hp, firstHp - 1)
  lu.assertEquals(extra.hp, extraHp - 1)
end

return { name = "ziqiao_qun_cards" }
