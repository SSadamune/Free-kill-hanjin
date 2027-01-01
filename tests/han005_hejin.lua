-- HAN005 何进：谋诛、构难。默认国战套件用例（加入 tests/all.lua 后生效）。
-- 规则依据：docs/rules/standard-generals.md 汉区 HAN005、
-- docs/development/implementation/card-use-targets.md。
local support = __dofile("../../../tests/support/hegemony.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local ReqPlayCard = require "ltk.core.request_type.play_card"

local MZ = "ziqiao__skill_han005_1"
local GN = "ziqiao__skill_han005_2"
local MARK = "@@ziqiao_skill_han005_2_source-noclear"
local DEFAULT_KINGDOMS = { "han", "han", "wei", "wei", "shu", "shu", "wei", "han" }

Testziqiao_han005 = {}

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function p1() return FkTest.room.players[1] end
local function p2() return FkTest.room.players[2] end
local function p3() return FkTest.room.players[3] end

local function clearCards(room, player, area)
  local ids = player:getCardIds(area or "he")
  if #ids > 0 then
    inRoom(function()
      room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
    end)
  end
end

local function setHand(room, player, specs)
  clearCards(room, player, "he")
  local ids = {}
  inRoom(function()
    for _, spec in ipairs(specs or {}) do
      local card = room:printCard(spec[1], spec[2] or Card.Spade, spec[3] or 1)
      room:obtainCard(player, card, false, fk.ReasonJustMove)
      table.insert(ids, card.id)
    end
  end)
  return ids
end

local function setKingdom(room, player, kingdom)
  inRoom(function()
    player.kingdom = kingdom
    room:setPlayerProperty(player, "kingdom", kingdom)
    room:setPlayerMark(player, "__heg_kingdom", kingdom)
  end)
end

local function installTestSkill(room, name, effects)
  local skel = fk.CreateSkill { name = name }
  for _, spec in ipairs(effects) do
    skel:addEffect(spec[1], spec[2])
  end
  local skill = skel:createSkill()
  Fk.skills[name] = skill
  inRoom(function() room:addSkill(skill) end)
end

local function runPlayPhase(room, player, replies)
  FkTest.setNextReplies(player, replies)
  inRoom(function()
    GameEvent.Turn:create(TurnData:new(player, "game_rule", { Player.Play })):exec()
  end)
end

local function virtualUse(target, name)
  return {
    card = { skill = "virtual_viewas", subcards = {} },
    targets = { target.id },
    interaction_data = name,
  }
end

local function initializeGenerals(room)
  inRoom(function()
    for i, p in ipairs(room.players) do
      local kingdom = DEFAULT_KINGDOMS[i]
      p:revealGeneral(false, true)
      p:revealGeneral(true, true)
      room:changeHero(p, "ziqiao_test__" .. kingdom .. "_2", true, true, false, false, false)
      room:changeHero(p, "ziqiao_test__" .. kingdom .. "_1", true, false, false, false, false)
      p.kingdom = kingdom
      room:setPlayerProperty(p, "kingdom", kingdom)
      room:setPlayerMark(p, "__heg_general", p.general)
      room:setPlayerMark(p, "__heg_deputy", p.deputyGeneral)
      room:setPlayerMark(p, "__heg_kingdom", kingdom)
      room:setPlayerMark(p, "__heg_init_kingdom", kingdom)
      room:setPlayerMark(p, "__heg_wild", 0)
    end
    room:changeHero(p1(), "ziqiao_heg__han005", true, false, false, false, false)
    room:setPlayerMark(p1(), "__heg_general", "ziqiao_heg__han005")
    for _, p in ipairs(room.players) do p.hp = p.maxHp end
  end)
  return room
end

local function prepare()
  return initializeGenerals(support.initZiqiaoRoom())
end

Testziqiao_han005.setup = function() prepare() end
Testziqiao_han005.tearDown = support.clearRoom

-- 何进自己的手牌、其他角色的装备都不能用于支付〖谋诛〗。
function Testziqiao_han005:testMouzhuRequiresAnotherPlayersHandCard()
  local room = FkTest.room
  for _, p in ipairs(room.players) do clearCards(room, p) end
  setHand(room, p1(), { { "ziqiao__jink" } })
  inRoom(function()
    room.current = p1()
    p1().phase = Player.Play
    local weapon = room:printCard("ziqiao__axe", Card.Diamond, 5)
    room:moveCardTo(weapon, Card.PlayerEquip, p2(), fk.ReasonJustMove, "test", nil, true)
  end)
  lu.assertFalse(inRoom(function() return Fk.skills[MZ]:canUse(p1()) end))
  client_room.run(room, function(players)
    local handler = ReqPlayCard:new(players[1])
    handler:setup()
    lu.assertFalse(handler:skillButtonValidity(MZ))
    handler:_finish()
  end)
  setHand(room, p3(), { { "ziqiao__slash" } })
  lu.assertTrue(inRoom(function() return Fk.skills[MZ]:canUse(p1()) end))
  client_room.run(room, function(players)
    local handler = ReqPlayCard:new(players[1])
    handler:setup()
    lu.assertTrue(handler:skillButtonValidity(MZ))
    handler:selectSkill(MZ, { selected = true })
    lu.assertFalse(handler:targetValidity(players[2].id))
    lu.assertTrue(handler:targetValidity(players[3].id))
    handler:_finish()
  end)
end

-- 选定后最后一张手牌已移走，即使还有别的合法目标，也须拒绝旧回包。
function Testziqiao_han005:testMouzhuStaleTargetCannotRevealOrSpendUse()
  local room = FkTest.room
  setHand(room, p1(), { { "ziqiao__jink" } })
  setHand(room, p2(), { { "ziqiao__slash" } })
  setHand(room, p3(), { { "ziqiao__jink" } })
  local reply = FkTest.ReplyUseSkill(MZ, { p2() }, {})
  inRoom(function()
    room.current = p1()
    p1().phase = Player.Play
    p1():hideGeneral(false)
    p1():prelightSkill(Fk.skills[MZ], true)
  end)
  clearCards(room, p2())
  FkTest.setNextReplies(p2(), { virtualUse(p3(), "ziqiao__slash") })
  FkTest.setNextReplies(p3(), { "" })
  inRoom(function() room:handleUseCardReply(p1(), reply) end)
  lu.assertEquals(p1():usedSkillTimes(MZ, Player.HistoryPhase), 0)
  lu.assertEquals(p1().general, "anjiang")
  lu.assertEquals(p3().hp, p3().maxHp)
end

function Testziqiao_han005:testMouzhuConfirmsGiftBeforeRevealAndMovesAfterReveal()
  local room, owner, giver = FkTest.room, p1(), p2()
  setHand(room, owner, {})
  local gift = setHand(room, giver, { { "ziqiao__slash" }, { "ziqiao__jink" } })[2]
  inRoom(function()
    room.current = owner
    owner.phase = Player.Play
    owner:hideGeneral(false)
    owner:prelightSkill(Fk.skills[MZ], true)
  end)
  local atSelection, atTransfer
  installTestSkill(room, "test_mouzhu_gift_reveal", {
    { fk.AfterCardsMove, {
      global = true,
      can_refresh = function(_, _, _, player)
        return player == owner and not atTransfer and room:getCardOwner(gift) == owner
      end,
      on_refresh = function() atTransfer = owner.general end,
    } },
  })
  skill_test.withSkillRequests(room, MZ, {
    askToCards = function(_, who, params)
      lu.assertIs(who, giver)
      atSelection = owner.general
      return { gift }
    end,
  }, function()
    inRoom(function() room:handleUseCardReply(owner, FkTest.ReplyUseSkill(MZ, { giver }, {})) end)
  end)
  lu.assertEquals(atSelection, "anjiang")
  lu.assertEquals(atTransfer, "ziqiao_heg__han005")
  lu.assertIs(room:getCardOwner(gift), owner)
  lu.assertEquals(owner:usedSkillTimes(MZ, Player.HistoryPhase), 1)
end

-- 交出最后一张手牌后才空手，仍须按此时的手牌数使用牌。
function Testziqiao_han005:testMouzhuGivingLastHandCardStillLeadsToDuel()
  local room = FkTest.room
  setHand(room, p1(), {})
  local gift = setHand(room, p2(), { { "ziqiao__jink" } })[1]
  setHand(room, p3(), {})
  -- 强制交牌只有一个候选时自动选定，首个请求是使用牌。
  FkTest.setNextReplies(p2(), { virtualUse(p3(), "ziqiao__duel") })
  FkTest.setNextReplies(p3(), { "" })
  runPlayPhase(room, p1(), { FkTest.ReplyUseSkill(MZ, { p2() }, {}), "" })
  lu.assertIs(room:getCardOwner(gift), p1())
  lu.assertTrue(p2():isKongcheng())
  lu.assertEquals(p3().hp, p3().maxHp - 1)
end

function Testziqiao_han005:testMouzhuGiveThenDifferentKingdomTargetNoDiscard()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p3(), "han")
  setKingdom(room, p2(), "wei")
  setHand(room, p2(), {})
  local mine = setHand(room, p1(), {
    { "ziqiao__slash", Card.Spade, 1 },
    { "ziqiao__jink", Card.Heart, 2 },
  })
  local theirs = setHand(room, p3(), {
    { "ziqiao__slash", Card.Club, 3 },
    { "ziqiao__jink", Card.Diamond, 4 },
  })

  local equipment
  inRoom(function()
    local weapon = room:printCard("ziqiao__axe", Card.Diamond, 5)
    room:moveCardTo(weapon, Card.PlayerEquip, p1(), fk.ReasonJustMove, "test", nil, true)
    equipment = weapon.id
    p1().phase = Player.Play
  end)
  client_room.run(room, function(clients)
    local handler = ReqPlayCard:new(clients[1])
    handler.skill_name = MZ
    handler:setup()
    handler:selectSkill(MZ, { selected = true })
    lu.assertNil(handler.expanded_piles._equip)
    lu.assertFalse(handler:cardValidity(mine[1]))
    lu.assertFalse(handler:cardValidity(equipment))
    handler:selectTarget(clients[3].id, { selected = true })
    lu.assertTrue(handler:feasible())
    handler:_finish()
  end)

  FkTest.setNextReplies(p3(), {
    FkTest.ReplyChooseCards({ theirs[1] }),
    virtualUse(p2(), "ziqiao__slash"),
  })
  FkTest.setNextReplies(p2(), { "" })
  runPlayPhase(room, p1(), {
    FkTest.ReplyUseSkill(MZ, { p3() }, {}),
    "",
  })

  -- 交牌后 p3 手牌 1、何进 3，故视为使用杀；目标 p2 为魏，不弃牌。
  lu.assertEquals(#p1():getCardIds("h"), 3)
  lu.assertEquals(#p3():getCardIds("h"), 1)
  lu.assertIs(p2().hp, p2().maxHp - 1)
  lu.assertEquals(#mine, 2)
end

function Testziqiao_han005:testMouzhuSameKingdomTargetForcesDiscard()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p3(), "han")
  -- 合法夹具：p2 为与何进同势力的汉，且与 p3 相邻，默认距离内有合法【杀】
  -- 目标；真实造成伤害后才能验证“目标与何进势力相同”的弃牌分支。
  setKingdom(room, p2(), "han")
  setHand(room, p2(), {})
  lu.assertNotEquals(p2().general, "anjiang")
  lu.assertNotEquals(p2().deputyGeneral, "anjiang")
  local p2Hp = p2().hp
  local mine = setHand(room, p1(), {
    { "ziqiao__slash", Card.Spade, 1 },
    { "ziqiao__jink", Card.Heart, 2 },
  })
  local theirs = setHand(room, p3(), {
    { "ziqiao__slash", Card.Club, 3 },
    { "ziqiao__jink", Card.Diamond, 4 },
  })

  local discardedAtTargeting
  installTestSkill(room, "test_mouzhu_before_targeting", {
    { fk.TargetSpecifying, {
      global = true,
      can_refresh = function(self, event, target, player, data)
        return target == player and player == p3() and data.card.trueName == "slash"
      end,
      on_refresh = function()
        discardedAtTargeting = room:getCardArea(theirs[2]) == Card.DiscardPile
      end,
    } },
  })
  FkTest.setNextReplies(p3(), {
    FkTest.ReplyChooseCards({ theirs[1] }),
    virtualUse(p2(), "ziqiao__slash"),
    FkTest.ReplyDiscard({ theirs[2] }),
  })
  FkTest.setNextReplies(p2(), { "" })
  runPlayPhase(room, p1(), {
    FkTest.ReplyUseSkill(MZ, { p3() }, {}),
    "",
  })

  -- 交牌后 p3 手牌 1、何进 3，故视为使用杀；指定目标前已支付弃牌。
  lu.assertTrue(discardedAtTargeting)
  lu.assertEquals(p2().hp, p2Hp - 1)
  lu.assertEquals(#p3():getCardIds("h"), 0)
  lu.assertEquals(#p1():getCardIds("h"), 3)
  lu.assertEquals(#mine, 2)
end

-- 在造成、受到两段各自结束前取值，不能只比对最终扣减的体力。
function Testziqiao_han005:testGounanAppliesAtEachMatchingDamageStage()
  local room, killer, other = FkTest.room, p2(), p3()
  local caused, inflicted = {}, {}
  local function probe(values)
    return {
      global = true,
      can_refresh = function(_, _, target, player, data)
        return target == player and data.skillName == "test_gounan_stages"
      end,
      on_refresh = function(_, _, _, _, data) table.insert(values, data.damage) end,
    }
  end
  installTestSkill(room, "#han005_stage_probe", {
    { fk.DetermineDamageCaused, probe(caused) },
    { fk.DetermineDamageInflicted, probe(inflicted) },
  })
  inRoom(function()
    killer.hp, killer.maxHp = 20, 20
    other.hp, other.maxHp = 20, 20
    room:killPlayer { who = p1(), killer = killer }
    local function damage(from, to)
      room:damage {
        from = from, to = to, damage = 1, card = Fk:cloneCard("ziqiao__slash"),
        skillName = "test_gounan_stages",
      }
    end
    damage(killer, other)
    damage(other, killer)
    damage(killer, killer)
  end)
  lu.assertEquals(caused, { 2, 1, 2 })
  lu.assertEquals(inflicted, { 2, 2, 3 })
  lu.assertEquals(killer.hp, 15)
  lu.assertEquals(other.hp, 18)
end

function Testziqiao_han005:testGounanNormalSlashBothDirectionsAndAttributeSlashExcluded()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p2(), "wei")
  setKingdom(room, p3(), "shu")
  setHand(room, p1(), {})
  setHand(room, p2(), {})
  setHand(room, p3(), {})
  inRoom(function()
    p2().maxHp = 20
    p2().hp = 20
    p3().maxHp = 20
    p3().hp = 20
  end)

  local damages, markBeforeTrigger = {}, nil
  installTestSkill(room, "#han005_damage_probe", {
    { fk.Deathed, {
      global = true,
      can_refresh = function(self, event, target, player) return target == p1() and player == p2() end,
      on_refresh = function() markBeforeTrigger = p2():getMark(MARK) end,
    } },
    { fk.Damage, {
      global = true,
      can_refresh = function(self, event, target, player) return target ~= nil and target == player end,
      on_refresh = function(self, event, target, player, data)
        table.insert(damages, data.damage)
      end,
    } },
  })

  -- 暗将死亡仍应触发构难：公共死亡流程先翻正，再建立来源常驻印记。
  inRoom(function() p1():hideGeneral(false) end)
  inRoom(function() room:killPlayer { who = p1(), killer = p2() } end)
  lu.assertTrue(p1().dead)
  lu.assertEquals(markBeforeTrigger, 0, "死亡后技能发动前，〖构难〗尚未生效")
  lu.assertEquals(p2():getMark(MARK), 1)

  FkTest.setNextReplies(p3(), { "" })
  inRoom(function()
    room:useCard {
      from = p2(),
      tos = { p3() },
      card = Fk:cloneCard("ziqiao__slash", Card.Spade, 1),
    }
  end)

  FkTest.setNextReplies(p2(), { "" })
  inRoom(function()
    room:useCard {
      from = p3(),
      tos = { p2() },
      card = Fk:cloneCard("ziqiao__slash", Card.Club, 2),
    }
  end)

  FkTest.setNextReplies(p2(), { "" })
  inRoom(function()
    room:useCard {
      from = p3(),
      tos = { p2() },
      card = Fk:cloneCard("ziqiao__fire__slash", Card.Heart, 3),
    }
  end)

  lu.assertEquals(#damages, 3)
  lu.assertEquals(damages[1], 2) -- 来源造成普通杀伤害 +1
  lu.assertEquals(damages[2], 2) -- 来源受到普通杀伤害 +1
  lu.assertEquals(damages[3], 1) -- 火杀被排除
end


function Testziqiao_han005:testMouzhuRobotUsesFirstSlashAgainstEnemy()
  local room, zhu, tao = FkTest.room, p3(), p2()
  local enemy = room.players[4]
  for _, player in ipairs(room.players) do setKingdom(room, player, player == enemy and "wei" or "han") end
  setHand(room, p1(), { { "ziqiao__jink" } })
  local gift, kept = table.unpack(setHand(room, zhu, { { "ziqiao__lightning" }, { "ziqiao__peach" } }))
  setHand(room, tao, {})
  setHand(room, enemy, {})
  inRoom(function()
    room:handleAddLoseSkills(zhu, "ziqiao__skill_han014_1", nil, false, true)
    zhu.ai.personalityAxes = nil
    zhu.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(zhu, "hp", 1)
    room:setPlayerProperty(tao, "hp", 1)
    room:setPlayerProperty(enemy, "hp", 4)
  end)
  local observed
  local makeReply = zhu.ai.makeReply
  function zhu.ai:makeReply()
    local result = makeReply(self)
    if self.command == "AskForUseActiveSkill" and self.data[2] == "#ziqiao__skill_han005_1-use" then
      observed = result
    end
    return result
  end
  FkTest.setNextReplies(enemy, { "" })
  runPlayPhase(room, p1(), { FkTest.ReplyUseSkill(MZ, { zhu }, {}), "" })
  lu.assertEquals(observed.interaction_data, "ziqiao__slash")
  lu.assertEquals(observed.targets, { enemy.id })
  lu.assertEquals(enemy.hp, 2)
  lu.assertEquals(tao.hp, 1)
  lu.assertIs(room:getCardOwner(gift), p1())
  lu.assertIs(room:getCardOwner(kept), zhu)
end

function Testziqiao_han005:testOutcomeRankingComparesCancelWithTheSameCandidates()
  local requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
  local scores = { -6, -3 }
  lu.assertEquals(requests.bestOutcome(scores, function(value) return value end), -3)
  lu.assertNil(requests.bestOutcome(scores, function(value) return value end, 0))
  lu.assertEquals(requests.bestOutcome(scores, function(value) return value end, -4), -3)
end

return { name = "ziqiao_han005" }
