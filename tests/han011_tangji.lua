-- HAN011 唐姬：哀舞、诀别。默认国战套件用例（加入 tests/all.lua 后生效）。
-- 规则依据：docs/rules/standard-generals.md 汉区 HAN011、rulebook/events/death.md。
local support = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")

local AY = "ziqiao__skill_han011_1"
local JB = "ziqiao__skill_han011_2"
local OPT_CARDS = "ziqiao__skill_han011_2-cards"
local OPT_DRAW = "ziqiao__skill_han011_2-draw"
local DEFAULT_KINGDOMS = { "han", "han", "wei", "wei", "shu", "shu", "wei", "han" }

Testziqiao_han011 = {}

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

local function addEquip(room, player, name, suit, number)
  local id
  inRoom(function()
    local card = room:printCard(name, suit or Card.Spade, number or 1)
    room:moveCardTo(card, Card.PlayerEquip, player, fk.ReasonJustMove, "test", nil, false)
    id = card.id
  end)
  return id
end

local function setKingdom(room, player, kingdom)
  inRoom(function()
    player.kingdom = kingdom
    room:setPlayerProperty(player, "kingdom", kingdom)
    room:setPlayerMark(player, "__heg_kingdom", kingdom)
  end)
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
    room:changeHero(p1(), "ziqiao_heg__han011", true, false, false, false, false)
    room:setPlayerMark(p1(), "__heg_general", "ziqiao_heg__han011")
    for _, p in ipairs(room.players) do p.hp = p.maxHp end
  end)
  return room
end

local function prepare()
  return initializeGenerals(support.initZiqiaoRoom())
end

Testziqiao_han011.setup = function() prepare() end
Testziqiao_han011.tearDown = support.clearRoom

function Testziqiao_han011:testAiwuOncePerDamageEventHealsWhenTotalAtLeastThree()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p3(), "han")
  local mine = setHand(room, p1(), {
    { "ziqiao__slash", Card.Spade, 1 },
    { "ziqiao__jink", Card.Heart, 2 },
  })
  local theirs = setHand(room, p3(), { { "ziqiao__slash", Card.Club, 3 } })
  inRoom(function()
    p1().maxHp = 10
    p3().maxHp = 10
    p1().hp = 3
    p3().hp = 3
  end)

  FkTest.setNextReplies(p1(), {
    FkTest.ReplyDiscard({ mine[1], mine[2] }),
  })
  FkTest.setNextReplies(p3(), { FkTest.ReplyDiscard({ theirs[1] }) })
  inRoom(function() room:damage { from = p2(), to = p3(), damage = 1 } end)

  lu.assertEquals(p1().hp, 4)
  lu.assertEquals(p3().hp, 3)
  lu.assertEquals(p1():usedSkillTimes(AY, Player.HistoryTurn), 1)

  -- 同一回合第二次受伤不再触发（每回合限一次，而非每伤害点一次）。
  FkTest.setNextReplies(p1(), { "" })
  inRoom(function() room:damage { from = p2(), to = p3(), damage = 1 } end)
  lu.assertEquals(p1():usedSkillTimes(AY, Player.HistoryTurn), 1)
  lu.assertEquals(p3().hp, 2)
end

function Testziqiao_han011:testAiwuTotalLessThanThreeDoesNotHeal()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p3(), "han")
  local mine = setHand(room, p1(), { { "ziqiao__slash", Card.Spade, 1 } })
  local theirs = setHand(room, p3(), { { "ziqiao__jink", Card.Heart, 2 } })
  inRoom(function()
    p1().maxHp = 10
    p3().maxHp = 10
    p1().hp = 3
    p3().hp = 3
  end)

  FkTest.setNextReplies(p1(), {
    FkTest.ReplyDiscard({ mine[1] }),
  })
  FkTest.setNextReplies(p3(), { FkTest.ReplyDiscard({ theirs[1] }) })
  inRoom(function() room:damage { from = p2(), to = p3(), damage = 1 } end)

  lu.assertEquals(p1().hp, 3)
  lu.assertEquals(p3().hp, 2)
  lu.assertEquals(p1():usedSkillTimes(AY, Player.HistoryTurn), 1)
end

function Testziqiao_han011:testAiwuCountsVoidedDiscardTowardHealing()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p3(), "han")
  local mine = setHand(room, p1(), {
    { "ziqiao__strengthen_state", Card.Heart, 1 },
    { "ziqiao__slash", Card.Spade, 2 },
  })
  local theirs = setHand(room, p3(), { { "ziqiao__jink", Card.Club, 3 } })
  inRoom(function()
    p1().maxHp = 10
    p3().maxHp = 10
    p1().hp = 3
    p3().hp = 3
  end)

  FkTest.setNextReplies(p1(), { FkTest.ReplyDiscard({ mine[1], mine[2] }) })
  FkTest.setNextReplies(p3(), { FkTest.ReplyDiscard({ theirs[1] }) })
  inRoom(function() room:damage { from = p2(), to = p3(), damage = 1 } end)

  -- 唐姬与伤者分别弃置两张和一张，移出游戏的【固国安邦】也计入三张。
  lu.assertEquals(p1():usedSkillTimes(AY, Player.HistoryTurn), 1)
  lu.assertEquals(room:getCardArea(mine[1]), Card.Void)
  lu.assertEquals(room:getCardArea(mine[2]), Card.DiscardPile)
  lu.assertEquals(room:getCardArea(theirs[1]), Card.DiscardPile)
  lu.assertEquals(p1().hp, 4)
  lu.assertEquals(p3().hp, 3)
end

function Testziqiao_han011:testAiwuPreventedCostStillOffersDiscardButDoesNotCountForHealing()
  local room = FkTest.room
  setHand(room, p1(), {})
  local sword = addEquip(room, p1(), "ziqiao__qinggang_sword")
  local theirs = setHand(room, p3(), { {"ziqiao__slash"}, {"ziqiao__jink"} })
  inRoom(function()
    room:handleAddLoseSkills(p1(), "ziqiao__skill_shu007_2", nil, false, true)
    p1().hp, p1().maxHp = 3, 5
    p3().hp, p3().maxHp = 3, 5
  end)
  FkTest.setNextReplies(p1(), { FkTest.ReplyDiscard({sword}), FkTest.ReplyChooseCards({sword}) })
  FkTest.setNextReplies(p3(), { FkTest.ReplyDiscard(theirs) })
  inRoom(function() room:damage { from = p2(), to = p3(), damage = 1 } end)
  lu.assertEquals(p1():usedSkillTimes(AY, Player.HistoryTurn), 1)
  lu.assertEquals(room:getCardArea(sword), Card.PlayerEquip)
  for _, id in ipairs(theirs) do lu.assertEquals(room:getCardArea(id), Card.DiscardPile) end
  lu.assertEquals(p1().hp, 3)
  lu.assertEquals(p3().hp, 2)
end

function Testziqiao_han011:testJuebieOtherSameKingdomGetsAllCardsBeforeBury()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p3(), "han")
  setHand(room, p1(), {})
  local cards = setHand(room, p3(), {
    { "ziqiao__slash", Card.Spade, 4 },
    { "ziqiao__jink", Card.Heart, 5 },
  })
  local equip = addEquip(room, p3(), "jueying", Card.Club, 6)

  FkTest.setNextReplies(p3(), {
    FkTest.ReplyChoosePlayer({ p1() }),
    { OPT_CARDS },
  })
  inRoom(function() room:killPlayer { who = p3(), killer = p2(), extra_data = { ignorePunishment = true } } end)

  lu.assertTrue(p3().dead)
  lu.assertEquals(p3():usedSkillTimes(JB, Player.HistoryGame), 0) -- 技能属于唐姬
  local hand = p1():getCardIds("h")
  lu.assertEquals(#hand, 3)
  for _, id in ipairs(cards) do lu.assertTrue(table.contains(hand, id)) end
  lu.assertTrue(table.contains(hand, equip))
  lu.assertEquals(room:getCardArea(equip), Card.PlayerHand)
  local assertMoveViews = __dofile("../../../tests/support/move_visibility.lua")
  assertMoveViews(cards[1], Card.PlayerHand, Card.PlayerHand, { p3(), p1() })
  assertMoveViews(equip, Card.PlayerEquip, Card.PlayerHand, room.players)
end

function Testziqiao_han011:testHiddenJuebieDoesNotAskDyingAlly()
  local room = FkTest.room
  local owner, dying = p1(), p2()
  local asked = 0
  inRoom(function()
    owner:hideGeneral(false)
    owner:prelightSkill(JB, true)
    lu.assertTrue(owner:hasSkill(JB))
    lu.assertFalse(owner:hasShownSkill(JB))
    fixture.withSkillRequests(room, JB, {
      askToChoosePlayers = function(_, who)
        lu.assertEquals(who.id, dying.id)
        asked = asked + 1
        return {}
      end,
    }, function()
      room:killPlayer { who = dying, extra_data = { ignorePunishment = true } }
    end)
  end)
  lu.assertTrue(dying.dead)
  lu.assertEquals(asked, 0, "暗置唐姬不能向同势力死者提供诀别选项")
  lu.assertEquals(owner.general, "anjiang")
end

function Testziqiao_han011:testJuebieOwnerDeathAlsoAppliesAndBeneficiaryDrawsThree()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p2(), "han")
  setHand(room, p2(), {})
  setHand(room, p1(), { { "ziqiao__slash", Card.Spade, 7 } })

  FkTest.setNextReplies(p1(), {
    FkTest.ReplyChoosePlayer({ p2() }),
    { OPT_DRAW },
  })
  inRoom(function() room:killPlayer { who = p1(), killer = p2(), extra_data = { ignorePunishment = true } } end)

  lu.assertTrue(p1().dead)
  lu.assertEquals(#p2():getCardIds("h"), 3)
  -- 死亡角色的技能历史在死亡清理后不作为可观察断言；牌数已证明效果。
end

return { name = "ziqiao_han011" }
