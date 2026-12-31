-- QUN010 张角 · 鬼道：真实 room:judge → responseCard → changeJudge(exchange) 集成。
-- 输入类请求（是否发动、选哪张牌）使用测试桩，判定与打出流程均为真实实现。
-- 本文件已加入 tests/all.lua，纳入默认国战套件。
local support = __dofile("../../../tests/support/hegemony.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")

local SKILL = "ziqiao__skill_qun010_2"
local DEFAULT_KINGDOMS = { "qun", "qun", "wei", "wei", "shu", "shu", "wu", "wu" }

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

local function clearHand(player)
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
    local card = room():printCard(name, suit or Card.Spade, number or 2)
    room():obtainCard(player, card, false, fk.ReasonJustMove)
    id = card.id
  end)
  return id
end

--- 把一张牌放在牌堆顶，作为本次判定的原判定牌。
local function seedJudgeCard(name, suit, number)
  local id
  inRoom(function()
    local card = room():printCard(name, suit or Card.Heart, number or 9)
    table.removeOne(room().draw_pile, card.id)
    table.insert(room().draw_pile, 1, card.id)
    room().card_place[card.id] = Card.DrawPile
    id = card.id
  end)
  return id
end

local function runJudge(who)
  local judge = { who = who, reason = "ziqiao_test_judge", pattern = "." }
  local ok, err = pcall(function() inRoom(function() room():judge(judge) end) end)
  assert(ok, err)
  return judge
end

Testziqiao_qun_retrial = { tearDown = support.clearRoom }

Testziqiao_qun_retrial.setup = function()
  local r = support.initZiqiaoRoom()
  inRoom(function()
    local skill_test = __dofile("../../../tests/support/skill_test.lua")
    skill_test.installBlankGenerals(r, DEFAULT_KINGDOMS)
  end)
end

function Testziqiao_qun_retrial:testYingshiAndGuidaoFollowCurrentPlayerOrder()
  local sima, zhang = p(2), p(3)
  local yingshi = "ziqiao__skill_wei002_2"
  grant(sima, yingshi)
  grant(zhang, SKILL)
  for _, first in ipairs({ sima, zhang }) do
    local second = first == sima and zhang or sima
    clearHand(sima)
    clearHand(zhang)
    local replacements = {
      [sima] = give(sima, "ziqiao__jink", Card.Diamond, 4),
      [zhang] = give(zhang, "ziqiao__slash", Card.Club, 7),
    }
    local original = seedJudgeCard("ziqiao__peach", Card.Heart, 3)
    local order, r = {}, room()
    inRoom(function() r.current = first end)
    local ask = r.askToCards
    r.askToCards = function(self, who, params)
      if params.skill_name ~= SKILL and params.skill_name ~= yingshi then
        return ask(self, who, params)
      end
      table.insert(order, who.id)
      return { replacements[who] }
    end
    local ok, judge = pcall(runJudge, p(1))
    r.askToCards = ask
    assert(ok, judge)
    lu.assertEquals(order, { first.id, second.id })
    lu.assertEquals(judge.card.id, replacements[second])
    local gained = first == zhang and original or replacements[sima]
    lu.assertTrue(table.contains(zhang:getCardIds("h"), gained))
    lu.assertEquals(r:getCardArea(first == sima and original or replacements[zhang]), Card.DiscardPile)
  end
end

function Testziqiao_qun_retrial:testGuidaoBlackCardReplacesAndObtainsOldJudge()
  local p1, p2 = p(1), p(2)
  grant(p2, SKILL)
  clearHand(p2)
  local chosen = give(p2, "ziqiao__slash", Card.Spade, 2)
  local original = seedJudgeCard("ziqiao__jink", Card.Heart, 9)

  local oldInvoke, oldAsk = room().askToSkillInvoke, room().askToCards
  room().askToSkillInvoke = function() return true end
  room().askToCards = function() return { chosen } end
  local ok, judge = pcall(function() return runJudge(p1) end)
  room().askToSkillInvoke, room().askToCards = oldInvoke, oldAsk
  assert(ok, judge)

  lu.assertNotNil(judge and judge.card or nil)
  lu.assertEquals(judge.card.id, chosen)
  -- 打出的黑色牌离开手牌；原判定牌因 exchange=true 归张角所有。
  lu.assertFalse(table.contains(p2:getCardIds("h"), chosen))
  lu.assertTrue(table.contains(p2:getCardIds("h"), original))
end

function Testziqiao_qun_retrial:testGuidaoRedCardCannotReplace()
  local p1, p2 = p(1), p(2)
  grant(p2, SKILL)
  clearHand(p2)
  local chosen = give(p2, "ziqiao__slash", Card.Heart, 2)
  local original = seedJudgeCard("ziqiao__jink", Card.Spade, 9)

  local invoked = 0
  local oldInvoke, oldAsk = room().askToSkillInvoke, room().askToCards
  room().askToSkillInvoke = function() invoked = invoked + 1; return true end
  room().askToCards = function(_, _, params)
    invoked = invoked + 1
    lu.assertTrue(params.cancelable)
    lu.assertFalse(Exppattern:Parse(params.pattern):match(Fk:getCardById(chosen)))
    return { chosen }
  end
  local ok, judge = pcall(function() return runJudge(p1) end)
  room().askToSkillInvoke, room().askToCards = oldInvoke, oldAsk
  assert(ok, judge)

  lu.assertEquals(invoked, 1)
  lu.assertEquals(p2:usedSkillTimes(SKILL, Player.HistoryGame), 0)
  lu.assertEquals(judge.card.id, original)
  lu.assertTrue(table.contains(p2:getCardIds("h"), chosen))
end

function Testziqiao_qun_retrial:testGuidaoEquipmentSelectionCanCancelOrConfirm()
  local target, owner = p(1), p(2)
  grant(owner, SKILL)
  clearHand(owner)
  local equip = give(owner, "ziqiao__jueying", Card.Spade, 5)
  inRoom(function() room():moveCardIntoEquip(owner, equip, SKILL, false, owner) end)
  local originalRequest = room().askToUseActiveSkill
  local confirm = false
  local seen = 0
  room().askToUseActiveSkill = function(self, chooser, params)
    if params.prompt == "#ziqiao__skill_qun010_2-ask" then
      seen = seen + 1
      lu.assertTrue(params.cancelable)
      lu.assertTrue(params.extra_data.include_equip)
      FkTest.setNextReplies(chooser, {
        confirm and client_room.confirmCards(self, chooser, params, { equip }) or "",
      })
    end
    return originalRequest(self, chooser, params)
  end
  local first = seedJudgeCard("ziqiao__jink", Card.Heart, 9)
  lu.assertEquals(runJudge(target).card.id, first)
  lu.assertEquals(room():getCardArea(equip), Card.PlayerEquip)
  confirm = true
  local second = seedJudgeCard("ziqiao__jink", Card.Heart, 10)
  lu.assertEquals(runJudge(target).card.id, equip)
  lu.assertTrue(table.contains(owner:getCardIds("h"), second))
  lu.assertEquals(seen, 2)
end

return { name = "ziqiao_qun_retrial" }
