local support = __dofile("../../../tests/support/hegemony.lua")
local S = __dofile("../../../tests/support/skill_test.lua")
Testziqiao_rulebook_consistency = {
  setup = function() support.initBlankZiqiaoRoom({ "shu", "shu", "shu", "shu", "qun", "qun", "qun", "qun" }) end,
  tearDown = support.clearRoom
}
local function check(fn)
  local r = FkTest.room
  local done = false
  FkTest.runInRoom(function()
    for _, p in ipairs(r.players) do
      if not p:isKongcheng() then r:moveCardTo(p:getCardIds("h"), Card.DiscardPile, nil, fk.ReasonJustMove, "test") end
    end
    r.current = r.players[1]
    local function give(p, n)
      local c = r:printCard("ziqiao__" .. n, Card.Spade, 7)
      r:obtainCard(p, c, false, fk.ReasonJustMove)
      return c.id
    end
    local function grant(p, n)
      r:handleAddLoseSkills(p, "ziqiao__skill_" .. n, nil, false, true)
      return "ziqiao__skill_" .. n
    end
    fn(r, give, grant, r.players[1], r.players[2], r.players[3])
    done = true
  end)
  lu.assertTrue(done)
end

function Testziqiao_rulebook_consistency:testLieren()
  check(function(r, give, grant, a, b, c)
    local id = grant(a, "shu015_2")
    for _, p in ipairs({ a, b, c }) do give(p, "slash") end
    b:setChainState(true)
    c:setChainState(true)
    local calls = 0
    S.withSkillRequests(r, id, { askToSkillInvoke = function() calls = calls + 1 return false end }, function()
      r:useCard { from = a, tos = { b, c }, card = Fk:cloneCard("ziqiao__fire__slash") }
    end)
    lu.assertEquals(c.hp + b.hp, c.maxHp + b.maxHp - 3)
    lu.assertEquals(calls, 2)
  end)
end

function Testziqiao_rulebook_consistency:testPingyu()
  check(function(r, give, grant, a, b, c)
    local id = grant(a, "wei032_3")
    a:revealGeneral(false)
    lu.assertTrue(a:hasShownSkill(id))
    give(a, "jink")
    local calls = 0
    S.withSkillRequests(r, id, { askToChoice = function(_, who) if who == b then calls = calls + 1 end return "cancel" end }, function()
      r:useCard { from = c, tos = { b }, card = Fk:cloneCard("ziqiao__archery_attack") }
    end)
    lu.assertEquals(calls, 0)
  end)
end

function Testziqiao_rulebook_consistency:testBeishi()
  check(function(r, give, grant, a, b, c)
    grant(a, "em_shu001_2")
    local id = grant(b, "jin004_2")
    local d, t, fee = give(a, "dragon_phoenix"), give(a, "peach"), give(b, "slash")
    local card = Fk:cloneCard("ziqiao__slash")
    card:addSubcards({ d, t })
    local use = UseCardData:new { from = a, tos = { b }, card = card }
    S.withSkillRequests(r, id, {
      askToDiscard = function() r:throwCard({ fee }, id, b, b) return { fee } end,
      askToUseCard = function() return nil end
    }, function()
      r:useCard(use)
    end)
    lu.assertFalse(use:hasTarget(b))
    lu.assertEquals(r:getCardArea(d), Card.DrawPile)
    lu.assertEquals(b.hp, b.maxHp - 1)
    lu.assertEquals(r:getCardArea(t), Card.DiscardPile)
  end)
end

function Testziqiao_rulebook_consistency:testMenghan()
  check(function(r, give, grant, a, b, c)
    local id = grant(a, "qun008_2")
    local s = give(a, "slash")
    local costs = { [b] = give(b, "slash"), [c] = give(c, "slash") }
    S.withSkillRequests(r, id, {
      askToSkillInvoke = function() return true end,
      askToChooseCard = function(_, _, p) return costs[p.target] end,
    }, function()
      r:useCard { from = a, tos = { b, c }, card = Fk:getCardById(s) }
    end)
    lu.assertEquals(r:getCardArea(costs[b]), Card.DiscardPile)
    lu.assertEquals(r:getCardArea(costs[c]), Card.DiscardPile)
    lu.assertTrue(r:getCardOwner(s) == b)
  end)
end

function Testziqiao_rulebook_consistency:testZhuixing()
  check(function(r, give, grant, a, b, c)
    local id = grant(b, "jin023_2")
    b:revealGeneral(false)
    r:setPlayerProperty(b, "kingdom", "jin")
    b.kingdom = "jin"
    lu.assertTrue(b:hasShownSkill(id))
    local d = r.players[4]
    d:setChainState(true)
    a:setChainState(true)
    r:useCard { from = b, tos = { d }, card = Fk:cloneCard("ziqiao__fire__slash") }
    lu.assertEquals(d.hp, d.maxHp - 1)
    lu.assertEquals(a.hp, a.maxHp - 1)
  end)
end

function Testziqiao_rulebook_consistency:testQinggang()
  check(function(r, give, grant, a, b, c)
    local id = grant(a, "shu015_2")
    give(a, "slash")
    give(b, "slash")
    r:moveCardIntoEquip(a, give(a, "qinggang_sword"), "test", true, a)
    r:moveCardIntoEquip(b, give(b, "vine"), "test", true, b)
    local mark
    S.withSkillRequests(r, id, { askToSkillInvoke = function()
      mark = b:getMark(MarkEnum.MarkArmorNullified)
      return false end }, function()
      r:useCard { from = a, tos = { b }, card = Fk:cloneCard("ziqiao__slash") }
    end)
    lu.assertEquals(b.hp, b.maxHp - 1)
    lu.assertEquals(mark, 0)
  end)
end

function Testziqiao_rulebook_consistency:testPiaolu()
  check(function(r, give, grant, a, b, c)
    local id = grant(a, "qun081_1")
    local horse = give(a, "jueying")
    r:moveCardIntoEquip(a, horse, "test", true, a)
    b.maxHp, b.hp = 6, 6
    S.withSkillRequests(r, "#" .. id .. "_select", { askToUseActiveSkill = function()
      return true, { cards = { horse }, targets = { b }} end }, function()
      r:useCard { from = a, tos = { b }, card = Fk:cloneCard("ziqiao__slash"), additionalEffect = 1 }
    end)
    lu.assertEquals(r:getCardArea(horse), Card.DiscardPile)
    lu.assertEquals(b.hp, 2)
  end)
end

function Testziqiao_rulebook_consistency:testBefriend()
  check(function(r, give, grant, a, b, c)
    local seq = {}
    local draw = r.drawCards
    r.drawCards = function(self, p, n, ...)
      table.insert(seq, p.id)
      return draw(self, p, n, ...)
    end
    r:useCard { from = a, tos = { r.players[5], r.players[6] }, card = Fk:cloneCard("ziqiao__befriend_attacking"), extra_data = {} }
    r.drawCards = draw
    lu.assertEquals(seq, { r.players[5].id, r.players[6].id, a.id })
  end)
end

function Testziqiao_rulebook_consistency:testJinxiu()
  check(function(r, give, grant, a, b, c)
    local id = grant(a, "qun008_2")
    local s = give(a, "slash")
    local fee = give(b, "slash")
    r:moveCardIntoEquip(c, give(c, "jinxiu_zhengpao"), "test", true, c)
    r:obtainCard(c, r:printCard("ziqiao__peach", Card.Heart, 6), false, fk.ReasonJustMove)
    local calls = 0
    S.withSkillRequests(r, id, {
      askToSkillInvoke = function() return r:getCardOwner(fee) == b end,
      askToChooseCard = function() return fee end,
    }, function()
      S.withSkillRequests(r, "ziqiao__jinxiu_zhengpao_skill", {
        askToSkillInvoke = function()
          lu.assertTrue(r:getCardOwner(s) == b)
          calls = calls + 1
          return true
        end }, function()
        r:useCard { from = a, tos = { b, c }, card = Fk:getCardById(s) }
      end)
    end)
    lu.assertEquals(calls, 0)
    lu.assertTrue(r:getCardOwner(s) == b)
  end)
end

function Testziqiao_rulebook_consistency:testYingzheng()
  check(function(r, give, grant, a, b, c)
    grant(a, "em_shu001_2")
    local id = grant(a, "jin020_1")
    r.current = a
    local d, t = give(a, "dragon_phoenix"), give(a, "peach")
    local card = Fk:cloneCard("ziqiao__slash")
    card:addSubcards({ d, t })
    local use = UseCardData:new { from = a, tos = { b }, card = card, extra_data = {} }
    local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    A.addEntry(use, { condition = "zhuzhan", effect = "discard_target_equip" })
    S.withSkillRequests(r, id, { askToSkillInvoke = function() error("对应关系已中断，不应询问〖应政〗") end }, function() r:useCard(use) end)
    lu.assertEquals(r:getCardArea(d), Card.DrawPile)
    lu.assertEquals(r:getCardArea(t), Card.DiscardPile)
  end)
end

function Testziqiao_rulebook_consistency:testShajue()
  check(function(r, give, grant, a, b, c)
    grant(a, "em_shu001_2")
    local id = grant(c, "qun081_2")
    local d, t = give(a, "dragon_phoenix"), give(a, "peach")
    local card = Fk:cloneCard("ziqiao__slash")
    card:addSubcards({ d, t })
    b.hp = 1
    S.withSkillRequests(r, id, { askToSkillInvoke = function() error("对应关系已中断，不应询问〖杀绝〗") end }, function()
      r:useCard { from = a, tos = { b }, card = card, additionalDamage = 1 }
    end)
    lu.assertEquals(r:getCardArea(d), Card.DrawPile)
    lu.assertEquals(r:getCardArea(t), Card.DiscardPile)
  end)
end

function Testziqiao_rulebook_consistency:testQianqu()
  check(function(r, give, grant, a, b, c)
    grant(a, "em_shu001_2")
    grant(a, "jin015_1")
    r.current = c
    local d, t = give(a, "dragon_phoenix"), give(a, "peach")
    local card = Fk:cloneCard("ziqiao__slash")
    card:addSubcards({ d, t })
    local size = c:getHandcardNum()
    r:useCard { from = a, tos = { b }, card = card, extra_data = { ziqiao_skill_jin015_1 = true }}
    lu.assertEquals(r:getCardArea(d), Card.DrawPile)
    lu.assertEquals(r:getCardArea(t), Card.DiscardPile)
    lu.assertEquals(c:getHandcardNum(), size)
  end)
end

function Testziqiao_rulebook_consistency:testWudang()
  check(function(r, give, grant, a, b, c)
    local id = "ziqiao__retinue_skill_wudang_feijun"
    r:handleAddLoseSkills(a, id, nil, false, true)
    b:setChainState(true)
    c:setChainState(true)
    local calls = 0
    S.withSkillRequests(r, id, { askToSkillInvoke = function() calls = calls + 1 return false end }, function()
      r:useCard { from = a, tos = { b }, card = Fk:cloneCard("ziqiao__fire__slash") }
    end)
    lu.assertEquals(c.hp, c.maxHp - 1)
    lu.assertEquals(calls, 2)
  end)
end

-- 打出也建立独立对应关系。即使一张材料回到原区域，也不能再移交整组。
function Testziqiao_rulebook_consistency:testInterruptedResponse()
  check(function(r, give, grant, a, b)
    local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
    local first, second = give(a, "slash"), give(a, "peach")
    local jink = Fk:cloneCard("ziqiao__jink")
    jink:addSubcards({ first, second })
    local observed = false
    local probe = fk.CreateSkill { name = "#ziqiao_test_interrupted_response" }
    probe:addEffect(fk.CardResponding, {
      global = true,
      can_refresh = function(self, event, target, player, data)
        return target == player and data.card == jink
      end,
      on_refresh = function(self, event, target, player, data)
        lu.assertEquals(#Materials.current(r, jink), 2)
        r:obtainCard(b, first, true, fk.ReasonJustMove)
        lu.assertEquals(#Materials.current(r, jink), 0)
        lu.assertEquals(Materials.original(r, jink, { Card.Processing }), { second })
        r:moveCardTo(first, Card.Processing, nil, fk.ReasonJustMove, "test")
        lu.assertEquals(#Materials.current(r, jink), 0)
        observed = true
      end,
    })
    r:addSkill(probe:createSkill())
    local response = { from = a, card = jink, skipDrop = true }
    r:responseCard(response)
    lu.assertTrue(observed)
    lu.assertEquals(#Materials.current(r, jink, response), 0)
    lu.assertEquals(#Materials.original(r, jink, { Card.Processing }), 2)
    r:moveCardTo({ first, second }, Card.DiscardPile, nil, fk.ReasonResponse)
  end)
end

function Testziqiao_rulebook_consistency:testJuxiang()
  check(function(r, give, grant, a, b, c)
    grant(c, "shu015_1")
    local card = give(a, "savage_assault")
    local moved = false
    S.withSkillRequests(r, "slash", { askToResponse = function(_, who)
      if who == b and not moved then
        r:obtainCard(b, card, true, fk.ReasonJustMove)
        r:throwCard({ card }, "test", b, b)
        r:moveCardTo(card, Card.Processing, nil, fk.ReasonJustMove, "test")
        local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
        lu.assertEquals(#Materials.current(r, Fk:getCardById(card)), 0)
        moved = true
      end
      return nil
    end }, function()
      r:useCard { from = a, tos = { b, c }, card = Fk:getCardById(card) }
    end)
    lu.assertTrue(moved)
    lu.assertEquals(r:getCardArea(card), Card.DiscardPile)

    -- 同一实体被重新使用，新的声明仍可由〖巨象〗取得。
    r:obtainCard(a, card, true, fk.ReasonJustMove)
    r:useCard { from = a, tos = { c }, card = Fk:getCardById(card) }
    lu.assertIs(r:getCardOwner(card), c)
  end)
end

function Testziqiao_rulebook_consistency:testPiaoluUnknownTreasureAloneDoesNotOfferSkill()
  check(function(r, give, grant, a, b)
    local id = grant(a, "qun081_1")
    local hidden = give(b, "bronze_sparrow")
    local slash = Fk:cloneCard("ziqiao__slash")
    local preview = Fk.skills[id]:getSkeleton().ziqiaoTargetPreview
    lu.assertFalse(preview(a, b, slash))
    S.withSkillRequests(r, "#" .. id .. "_select", {
      askToUseActiveSkill = function() error("未知的宝物不能让〖剽戮〗出现发动请求") end,
    }, function()
      r:useCard { from = a, tos = { b }, card = slash }
    end)
    lu.assertEquals(b.hp, b.maxHp - 1)
    lu.assertTrue(table.contains(b:getCardIds("h"), hidden))
    a.card_tracker:setCardKnown(hidden, b, Card.PlayerHand)
    lu.assertTrue(preview(a, b, Fk:cloneCard("ziqiao__slash")))
  end)
end

function Testziqiao_rulebook_consistency:testPiaoluKnownHand()
  check(function(r, give, grant, a, b)
    local id = grant(a, "qun081_1")
    local mine = give(a, "jueying")
    local known = give(b, "bronze_sparrow")
    local hidden = give(b, "jueying")
    a.card_tracker:setCardKnown(known, b, Card.PlayerHand)
    local client = __dofile("../../../tests/support/client_room.lua")
    S.withSkillRequests(r, "#" .. id .. "_select", {
      askToUseActiveSkill = function(self, who, params, original)
        local map = params.extra_data.targetsByCard
        lu.assertNotNil(map[tostring(mine)])
        lu.assertNotNil(map[tostring(known)])
        lu.assertNil(map[tostring(hidden)])
        local reply = client.confirmSelection(r, who, params, { known }, { b }, function(handler)
          lu.assertTrue(handler:cardValidity(mine))
          lu.assertFalse(handler:cardValidity(hidden))
        end)
        FkTest.setNextReplies(who, { reply })
        return original(self, who, params)
      end,
    }, function()
      r:useCard { from = a, tos = { b }, card = Fk:cloneCard("ziqiao__slash") }
    end)
    lu.assertEquals(r:getCardArea(known), Card.DiscardPile)
    lu.assertEquals(b.hp, b.maxHp - 2)
  end)
end

local function checkXiaojiBeforeWonderMap(invoke)
  check(function(r, give, grant, a, b)
    local id = grant(b, "wu008_2")
    local map = give(b, "wonder_map")
    r:moveCardIntoEquip(b, map, "test", true, b)
    for _ = 1, 3 do give(b, "slash") end
    local asked = 0
    S.withSkillRequests(r, id, {
      askToSkillInvoke = function()
        asked = asked + 1
        lu.assertEquals(b:getHandcardNum(), 3)
        return invoke
      end,
    }, function()
      r:throwCard({ map }, "test", b, a)
    end)
    lu.assertEquals(asked, 1)
    lu.assertEquals(b:getHandcardNum(), 5)
  end)
end

function Testziqiao_rulebook_consistency:testXiaojiBeforeWonderMap()
  checkXiaojiBeforeWonderMap(true)
end

function Testziqiao_rulebook_consistency:testWonderMapDrawsAfterXiaojiDeclined()
  checkXiaojiBeforeWonderMap(false)
end

function Testziqiao_rulebook_consistency:testNationalNullificationCancelsEachEffect()
  check(function(r, give, grant, a, b, c)
    local other = r.players[5]
    local counter = give(a, "guozhan__nullification")
    local cancelled, asked = {}, {}
    local probe = fk.CreateSkill { name = "#ziqiao_test_national_counter" }
    probe:addEffect(fk.CardEffectCancelledOut, {
      global = true,
      can_refresh = function(self, event, target, player, data)
        return player == a and data.card.trueName == "archery_attack"
      end,
      on_refresh = function(self, event, target, player, data)
        table.insert(cancelled, data.to.id)
      end,
    })
    r:addSkill(probe:createSkill())
    local ask = r.askToNullification
    r.askToNullification = function(self, players, params)
      local to = params.event_data.to
      if to then table.insert(asked, to.id) end
      if to == b then return { from = a, card = Fk:getCardById(counter) } end
    end
    S.withSkillRequests(r, "heg__nullification", {
      askToChoice = function(_, _, params) return params.choices[2] end,
    }, function()
      r:useCard { from = a, tos = { b, c, other }, card = Fk:cloneCard("ziqiao__archery_attack") }
    end)
    r.askToNullification = ask
    lu.assertEquals(asked, { b.id, other.id })
    lu.assertEquals(cancelled, { b.id, c.id })
    lu.assertEquals(other.hp, other.maxHp - 1)
  end)
end

function Testziqiao_rulebook_consistency:testUsingAfterTargetsBeforeAdaptation()
  check(function(r, give, grant, a, b)
    local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    local pigong = grant(a, "wei032_2")
    r:moveCardIntoEquip(a, give(a, "bronze_sparrow"), "test", true, a)
    give(a, "peach")
    local card = Fk:cloneCard("ziqiao__slash")
    A.setCardEntries(card, { { id = "probe_draw", condition = "kongchao", effect = "draw" } })
    local use = UseCardData:new { from = a, card = card, tos = { b }, extra_data = {} }
    local declared, bronze, tired
    local probe = fk.CreateSkill { name = "#ziqiao_test_using_order" }
    probe:addEffect(fk.AfterCardTargetDeclared, {
      global = true,
      can_refresh = function(self, event, target, player) return target == player end,
      on_refresh = function() declared = true end,
    })
    r:addSkill(probe:createSkill())
    S.withSkillRequests(r, pigong, {
      askToChoosePlayers = function() tired = declared return {} end,
    }, function()
      S.withSkillRequests(r, "ziqiao__bronze_sparrow_skill", {
        askToChoice = function(_, _, params)
          bronze = declared
          return params.choices[1]
        end,
      }, function() r:useCard(use) end)
    end)
    lu.assertTrue(tired)
    lu.assertTrue(bronze)
    lu.assertTrue(A.hasEffect(use, "draw"))
  end)
end

return { name = "ziqiao_rulebook_consistency" }
