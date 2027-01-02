-- 标准包限定技机器人策略：挟征、骤霆、遄征、骁逆的发动/保留与后续询问。
local support = __dofile("../../../tests/support/hegemony.lua")
local skillTest = __dofile("../../../tests/support/skill_test.lua")

local XIEZHENG = "ziqiao__skill_jin003_2"
local ZHOUTING = "ziqiao__skill_jin009_2"
local CHUANZHENG = "ziqiao__skill_jin017_2"
local XIAONI = "ziqiao__skill_qun027_2"
local XIANJIE = "ziqiao__skill_jin017_3"

Testziqiao_robot_limited_play = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function scenario(fn)
  local ok, err
  FkTest.runInRoom(function()
    local room = FkTest.room
    -- These scenarios assert fixed decisions; personality variation is tested separately.
    for _, player in ipairs(room.players) do player.ai.personalityAxes = nil end
    ok, err = xpcall(fn, debug.traceback, room)
  end)
  assert(ok, err or "limited play scenario did not reach its assertions")
end

local function give(room, player, name, suit, number)
  local card = room:printCard(name, suit or Card.Spade, number or 5)
  room:obtainCard(player, card, true)
  return card
end

local function clearHands(room)
  for _, player in ipairs(room.players) do
    local hand = player:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", player, player) end
  end
end

local function seedDrawPile(room, specs)
  local ids = {}
  for _, spec in ipairs(specs) do
    local card = room:printCard(spec[1], spec[2] or Card.Spade, spec[3] or 1)
    table.removeOne(room.draw_pile, card.id)
    table.insert(room.draw_pile, 1, card.id)
    room.card_place[card.id] = Card.DrawPile
    table.insert(ids, card.id)
  end
  return ids
end

local function play(room, player)
  player.serverplayer:setState(fk.Player_Robot)
  player.phase = Player.Play
  room.current = player
  return Request:new(player, "PlayCard"):getResult(player)
end

-- 骁逆：真实 PlayCard 回包 → 原生多目标【杀】→ 未受伤目标弃牌后续。
function Testziqiao_robot_limited_play:testXiaoniUsesNativeSlashAndAftermath()
  scenario(function(room)
    local p1, p2, p3, p4, p5 = table.unpack(room.players)
    skillTest.installBlankGenerals(room, { "qun", "wei", "wei", "qun", "wei", "qun", "qun", "qun" })
    clearHands(room)
    for _, actor in ipairs({ p2, p3, p4, p5 }) do
      room:setPlayerProperty(actor, "hp", 4)
    end
    room:handleAddLoseSkills(p1, XIAONI, nil, false, true)
    -- 两名目标用【闪】避免伤害，另一名目标承接实际伤害；后续仍有两名合法
    -- 的未受伤目标供选人。
    local jink3 = give(room, p3, "ziqiao__jink")
    local jink5 = give(room, p5, "ziqiao__jink")
    local armor3 = give(room, p3, "ziqiao__nioh_shield")
    room:moveCardTo(armor3, Card.PlayerEquip, p3, fk.ReasonPut)
    local armor5 = give(room, p5, "ziqiao__nioh_shield")
    room:moveCardTo(armor5, Card.PlayerEquip, p5, fk.ReasonPut)
    p3.serverplayer:setState(fk.Player_Robot)
    p5.serverplayer:setState(fk.Player_Robot)

    local action = play(room, p1)
    lu.assertNotNil(action)
    lu.assertEquals(action.card.skill, XIAONI)
    lu.assertEquals(#action.targets, 3)
    room:handleUseCardReply(p1, action)

    lu.assertEquals(p1:usedSkillTimes(XIAONI, Player.HistoryGame), 1)
    lu.assertEquals(p2.hp, 3)
    lu.assertEquals(p3.hp, 4)
    lu.assertEquals(p5.hp, 4)
    lu.assertNotNil(table.find({ jink3.id, jink5.id }, function(id)
      return room:getCardArea(id) == Card.DiscardPile
    end))
    local discarded = table.find({ armor3.id, armor5.id }, function(id)
      return room:getCardArea(id) == Card.DiscardPile
    end)
    lu.assertNotNil(discarded)
  end)
end

-- 挟征：普通【杀】够不到远处敌人时，以自己为被要求者把基本牌当【杀】用出。
function Testziqiao_robot_limited_play:testXiezhengUsesSelfAndFarEnemy()
  scenario(function(room)
    local p1, p2, p3, p4, p5 = table.unpack(room.players)
    skillTest.installBlankGenerals(room, { "jin", "jin", "jin", "jin", "wei", "jin", "jin", "jin" })
    clearHands(room)
    room:handleAddLoseSkills(p1, XIEZHENG, nil, false, true)
    local slash = give(room, p1, "ziqiao__slash")
    room:setPlayerProperty(p5, "hp", 4)
    p5.serverplayer:setState(fk.Player_Robot)

    local action = play(room, p1)
    lu.assertNotNil(action)
    lu.assertEquals(action.card.skill, XIEZHENG)
    lu.assertEquals(action.targets, { p1.id, p5.id })
    room:handleUseCardReply(p1, action)

    lu.assertEquals(p1:usedSkillTimes(XIEZHENG, Player.HistoryGame), 1)
    lu.assertEquals(p5.hp, 3)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
  end)
end

-- 挟征：自己既是被要求者又是发动者，拒绝回交的是自己的牌，不构成惩罚；
-- 即使手牌很贵，也不能因此改为拒绝而放弃这次【杀】。
function Testziqiao_robot_limited_play:testXiezhengUsesTheRealReturnPool()
  scenario(function(room)
    local p1, _, _, _, p5 = table.unpack(room.players)
    skillTest.installBlankGenerals(room, { "jin", "jin", "jin", "jin", "wei", "jin", "jin", "jin" })
    clearHands(room)
    room:handleAddLoseSkills(p1, XIEZHENG, nil, false, true)
    give(room, p1, "ziqiao__slash")
    give(room, p1, "ziqiao__nullification")
    give(room, p1, "ziqiao__nullification")
    room:setPlayerProperty(p1, "hp", 2)
    room:setPlayerProperty(p5, "hp", 4)

    local action = play(room, p1)
    lu.assertNotNil(action)
    lu.assertEquals(action.card.skill, XIEZHENG)
    room:handleUseCardReply(p1, action)

    lu.assertEquals(p1:usedSkillTimes(XIEZHENG, Player.HistoryGame), 1)
    lu.assertEquals(p5.hp, 3)
  end)
end

-- 挟征：只有高价值基本牌且目标满体力时，净收益不足保留分，不发动。
function Testziqiao_robot_limited_play:testXiezhengKeepsLimitedSkillForLowValueHit()
  scenario(function(room)
    local p1, _, _, _, p5 = table.unpack(room.players)
    skillTest.installBlankGenerals(room, { "jin", "jin", "jin", "jin", "wei", "jin", "jin", "jin" })
    clearHands(room)
    room:handleAddLoseSkills(p1, XIEZHENG, nil, false, true)
    give(room, p1, "ziqiao__peach")
    room:setPlayerProperty(p5, "hp", 4)

    local action = play(room, p1)
    lu.assertTrue(action == nil or action.card == nil or action.card.skill ~= XIEZHENG)

    lu.assertEquals(p1:usedSkillTimes(XIEZHENG, Player.HistoryGame), 0)
  end)
end

-- 骤霆：真实 askToUseRealCard 使用牌堆顶【杀】，下一张【闪】不可用即停。
function Testziqiao_robot_limited_play:testZhoutingUsesRevealedSlash()
  scenario(function(room)
    local p1, p2 = table.unpack(room.players)
    skillTest.installBlankGenerals(room, { "jin", "wei", "jin", "jin", "jin", "jin", "jin", "jin" })
    clearHands(room)
    room:handleAddLoseSkills(p1, ZHOUTING, nil, false, true)
    room:setPlayerProperty(p2, "hp", 4)
    local ids = seedDrawPile(room, {
      { "ziqiao__jink", Card.Heart, 2 },
      { "ziqiao__slash", Card.Spade, 4 },
    })
    local slash, jink = ids[2], ids[1]

    local action = play(room, p1)
    lu.assertNotNil(action)
    lu.assertEquals(action.card.skill, ZHOUTING)
    room:handleUseCardReply(p1, action)

    lu.assertEquals(p1:usedSkillTimes(ZHOUTING, Player.HistoryGame), 1)
    lu.assertEquals(p2.hp, 3)
    lu.assertEquals(room:getCardArea(slash), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(jink), Card.DiscardPile)
  end)
end

function Testziqiao_robot_limited_play:testZhoutingUsesAwaitExhaustedWithEmptyHand()
  scenario(function(room)
    local p = room.players[1]
    skillTest.installBlankGenerals(room, { "jin", "wei", "shu", "wu", "wei", "shu", "wu", "qun" })
    clearHands(room)
    room:handleAddLoseSkills(p, ZHOUTING, nil, false, true)
    local ids = seedDrawPile(room, {
      { "ziqiao__jink" }, { "ziqiao__slash" }, { "ziqiao__slash" }, { "ziqiao__await_exhausted" },
    })
    p.serverplayer:setState(fk.Player_Robot)
    room.current, p.phase = p, Player.Play
    room:handleUseCardReply(p, FkTest.ReplyUseSkill(ZHOUTING, {}))
    for _, id in ipairs(ids) do lu.assertEquals(room:getCardArea(id), Card.DiscardPile) end
    lu.assertEquals(p:getHandcardNum(), 0)
  end)
end

-- 骤霆：当前牌堆为空但弃牌堆仍可回洗时，不能把“空牌堆”当成不能发动。
function Testziqiao_robot_limited_play:testZhoutingActivatesWhenDrawPileCanReshuffle()
  scenario(function(room)
    local p1, p2 = table.unpack(room.players)
    skillTest.installBlankGenerals(room, { "jin", "wei", "jin", "jin", "jin", "jin", "jin", "jin" })
    clearHands(room)
    room:handleAddLoseSkills(p1, ZHOUTING, nil, false, true)
    room:setPlayerProperty(p2, "hp", 4)
    room:moveCards {
      ids = table.simpleClone(room.draw_pile),
      toArea = Card.DiscardPile,
      moveReason = fk.ReasonJustMove,
    }

    local action = play(room, p1)
    lu.assertNotNil(action)
    lu.assertEquals(action.card.skill, ZHOUTING)
    lu.assertEquals(p1:usedSkillTimes(ZHOUTING, Player.HistoryGame), 0)
  end)
end

local function zhoutingCollateral(defaultReply, loneShu)
  scenario(function(room)
    local robot, holder, victim = table.unpack(room.players)
    -- Both Jin and Wei want to attack Shu. A lone Shu would instead
    -- help the weapon holder contain the four-player Jin faction.
    skillTest.installBlankGenerals(room, { "jin", "wei", "shu", "jin", "wei", "wei", "jin", loneShu and "jin" or "shu" })
    room:setPlayerProperty(robot, "hp", 2)
    clearHands(room)
    room:handleAddLoseSkills(robot, ZHOUTING, nil, false, true)
    local weapon = give(room, holder, "ziqiao__crossbow")
    room:moveCardTo(weapon, Card.PlayerEquip, holder, fk.ReasonPut)
    lu.assertTrue(holder:inMyAttackRange(victim))
    give(room, holder, "ziqiao__slash")
    holder.serverplayer:setState(fk.Player_Robot)
    seedDrawPile(room, {
      { "ziqiao__jink", Card.Heart, 2 },
      { "ziqiao__collateral", Card.Club, 12 },
    })

    local action = play(room, robot)
    lu.assertEquals(action.card.skill, ZHOUTING)
    if defaultReply then FkTest.setNextReplies(robot, { "" }) end
    local useCard = room.useCard
    local selections = {}
    room.useCard = function(self, use, ...)
      if use.card.name == "ziqiao__collateral" then
        table.insert(selections, table.map(use.tos, Util.IdMapper))
      end
      return useCard(self, use, ...)
    end
    local ok, err = pcall(room.handleUseCardReply, room, robot, action)
    room.useCard = useCard
    assert(ok, err)
    lu.assertEquals(#selections, 1)
    lu.assertEquals(#selections[1], 2)
    lu.assertEquals(selections[1][1], holder.id)
    if not defaultReply then lu.assertEquals(selections[1][2], victim.id) end
    if loneShu then
      lu.assertTrue(holder.ai:attitude(victim) > 0)
      lu.assertEquals(room:getCardOwner(weapon.id).id, robot.id)
    else
      lu.assertEquals(room:getCardOwner(weapon.id).id, holder.id)
    end
  end)
end

function Testziqiao_robot_limited_play:testZhoutingHolderSpareLoneRivalAgainstLargerFaction()
  zhoutingCollateral(false, true)
end

function Testziqiao_robot_limited_play:testZhoutingCollateralSelectsBothTargets()
  zhoutingCollateral(false)
end

function Testziqiao_robot_limited_play:testZhoutingCollateralCompletesMandatoryDefaultTargets()
  zhoutingCollateral(true)
end

-- 遄征：空白副将时，献捷与击杀摸牌收益超过副将估值，实际移除副将。
function Testziqiao_robot_limited_play:testChuanzhengTradesBlankDeputyForXianjie()
  scenario(function(room)
    local p1, p2 = table.unpack(room.players)
    skillTest.installBlankGenerals(room, { "jin", "wei", "jin", "jin", "jin", "jin", "jin", "jin" })
    clearHands(room)
    room:handleAddLoseSkills(p1, CHUANZHENG, nil, false, true)
    room:setPlayerProperty(p2, "hp", 4)

    local action = play(room, p1)
    lu.assertNotNil(action)
    lu.assertEquals(action.card.skill, CHUANZHENG)
    room:handleUseCardReply(p1, action)

    lu.assertEquals(p1:usedSkillTimes(CHUANZHENG, Player.HistoryGame), 1)
    lu.assertTrue(p1:hasSkill(XIANJIE))
  end)
end

-- 遄征：副将仍带有可用的持续技能时，先保留限定技与武将牌。
function Testziqiao_robot_limited_play:testChuanzhengKeepsDeputyWithUsefulSkill()
  scenario(function(room)
    local p1, p2 = table.unpack(room.players)
    skillTest.installBlankGenerals(room, { "jin", "wei", "jin", "jin", "jin", "jin", "jin", "jin" })
    clearHands(room)
    skillTest.installDualGenerals(room, p1, {
      main = "ziqiao_test__jin_1",
      deputy = "ziqiao_heg__wei001",
      kingdom = "jin",
    })
    room:handleAddLoseSkills(p1, CHUANZHENG, nil, false, true)
    room:setPlayerProperty(p2, "hp", 4)

    local action = play(room, p1)
    lu.assertTrue(action == nil or action.card == nil or action.card.skill ~= CHUANZHENG)

    lu.assertEquals(p1:usedSkillTimes(CHUANZHENG, Player.HistoryGame), 0)
    lu.assertFalse(p1:hasSkill(XIANJIE))
  end)
end

return { name = "ziqiao_robot_limited_play" }
