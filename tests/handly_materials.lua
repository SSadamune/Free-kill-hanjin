-- 固定张数的用牌、打出材料适用“如手牌般使用或打出”，普通弃置及重铸不适用。
local support = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local client = __dofile("../../../tests/support/client_room.lua")
local ReqPlayCard = require "ltk.core.request_type.play_card"
local U = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_jin"

local room, owner, other, ox, red, black, treasure, hidden
local function run(fn) FkTest.runInRoom(fn) end

local function prepare()
  room = support.initZiqiaoRoom()
  owner, other = room.players[1], room.players[2]
  run(function()
    fixture.installBlankGenerals(room, "wu")
    room.current, owner.phase = owner, Player.Play
    for _, p in ipairs({owner, other}) do
      local ids = p:getCardIds("he")
      if #ids > 0 then room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test") end
    end
    ox = room:printCard("ziqiao__wooden_ox", Card.Diamond, 5).id
    room:moveCardIntoEquip(owner, ox, "test", true, owner)
    red = room:printCard("ziqiao__peach", Card.Diamond, 3).id
    black = room:printCard("ziqiao__slash", Card.Club, 7).id
    treasure = room:printCard("ziqiao__bronze_sparrow", Card.Heart, 2).id
    hidden = room:printCard("ziqiao__peach", Card.Heart, 4).id
    owner:addToPile("$sa_carriage", { red, black, treasure }, false, "test")
    owner:addToPile("test_unrelated", { hidden }, false, "test")
  end)
  lu.assertTrue(table.contains(owner:getHandlyIds(), red))
  lu.assertFalse(table.contains(owner:getHandlyIds(), hidden))
end

Testziqiao_handly_materials = { setup = prepare, tearDown = support.clearRoom }

local function checkMaterial(name, ids, result)
  local skill = Fk.skills[name]
  lu.assertTrue(skill.handly_pile, name)
  local selected = {}
  for _, id in ipairs(ids) do
    lu.assertTrue(skill:cardFilter(owner, id, selected, {}), name)
    table.insert(selected, id)
  end
  lu.assertEquals(skill:viewAs(owner, ids).trueName, result)
  lu.assertFalse(skill:cardFilter(owner, hidden, {}, {}), name)
end

function Testziqiao_handly_materials:testOnlyUseBranchAllowsCargo()
  local skill = Fk.skills["ziqiao__skill_wu006_1"]
  run(function()
    room:handleAddLoseSkills(owner, skill.name, nil, false, true)
    local delayed = room:printCard("ziqiao__indulgence", Card.Heart, 6)
    room:moveCardTo(delayed, Card.PlayerJudge, other, fk.ReasonJustMove, "test")
  end)
  client.run(room, function(players)
    local me = players[owner.seat]
    local handler = ReqPlayCard:new(me)
    handler:setup()
    handler:selectSkill(skill.name, { selected = true })
    lu.assertNotNil(handler.scene:getAllItems("CardItem")[red])
    skill.interaction.data = "ziqiao__skill_wu006_1-use"
    lu.assertTrue(handler:cardValidity(red))
    skill.interaction.data = "ziqiao__skill_wu006_1-discard"
    lu.assertFalse(handler:cardValidity(red))
    handler:_finish()
  end)
  lu.assertFalse(Fk.skills["ziqiao__skill_shu010_1_recast"]:cardFilter(owner, black, {}, {}))
end

function Testziqiao_handly_materials:testJishi()
  checkMaterial("ziqiao__skill_qun001_1", { red }, "peach")
end

function Testziqiao_handly_materials:testLuanji()
  local skill = Fk.skills["ziqiao__skill_qun004_1"]
  checkMaterial(skill.name, { red, black }, "archery_attack")
  lu.assertFalse(skill:cardFilter(owner, ox, {}, {}))
  lu.assertFalse(skill:cardFilter(owner, red, { red }, {}))
end

function Testziqiao_handly_materials:testShuangxiong()
  run(function() room:setPlayerMark(owner, "ziqiao_shuangxiong_color", "red") end)
  checkMaterial("ziqiao__qun_cards_state", { black }, "duel")
end

function Testziqiao_handly_materials:testXingtu()
  local skill = Fk.skills["#ziqiao__skill_jin001_2_active"]
  lu.assertTrue(skill.handly_pile)
  lu.assertTrue(skill:cardFilter(owner, treasure, {}, {}))
  lu.assertFalse(skill:cardFilter(owner, red, {}, {}))
end

function Testziqiao_handly_materials:testPozhu()
  checkMaterial("ziqiao__skill_jin006_2", { red }, "unexpectation")
  lu.assertFalse(Fk.skills["ziqiao__skill_jin006_2"]:cardFilter(owner, ox, {}, {}))
end

function Testziqiao_handly_materials:testWuku()
  run(function() U.recordUse(owner, Fk:cloneCard("ziqiao__slash")) end)
  checkMaterial("ziqiao__skill_jin006_3", { treasure }, "slash")
end

function Testziqiao_handly_materials:testXiezhengRequiresBasicCard()
  local name = "ziqiao__skill_jin003_2"
  local source = room.players[3]
  run(function()
    room:handleAddLoseSkills(source, name, nil, false, true)
    other.hp = 4
  end)
  local called = false
  fixture.withSkillRequests(room, name, {
    askToCards = function(_, who, params)
      called = table.contains(params.expand_pile or {}, red)
      return { red }
    end,
  }, function()
    run(function() Fk.skills[name]:onUse(room, { from = source, tos = { owner, other } }) end)
  end)
  lu.assertTrue(called)
  lu.assertEquals(other.hp, 3)
  lu.assertEquals(room:getCardArea(red), Card.DiscardPile)
end

local function retrial(name, exchange, onlyJinu)
  run(function()
    if onlyJinu then
      fixture.installDualGenerals(room, owner, {
        main = "ziqiao_heg__jin076", deputy = "ziqiao_test__jin_2", kingdom = "jin",
      })
      owner:addToPile("$ziqiao_nu_jinu", { black }, false, "test")
      room:moveCardTo(ox, Card.DiscardPile, nil, fk.ReasonJustMove, "test")
    end
    room:handleAddLoseSkills(owner, name, nil, false, true)
  end)
  if onlyJinu then
    lu.assertTrue(owner:isNude())
    lu.assertEquals(owner:getHandlyIds(), { black })
  end
  local original = room:printCard("ziqiao__jink", Card.Heart, 2)
  local judge = { who = other, reason = "test", pattern = "." }
  local seen = false
  fixture.withSkillRequests(room, name, {
    askToCards = function(_, who, params)
      seen = table.contains(params.expand_pile or {}, black)
      return { black }
    end,
  }, function()
    run(function()
      room:moveCardTo(original, Card.DrawPile)
      room:judge(judge)
    end)
  end)
  lu.assertTrue(seen)
  lu.assertEquals(judge.card.id, black)
  lu.assertEquals(room:getCardArea(original.id), exchange and Card.PlayerHand or Card.DiscardPile)
end

-- 手、装均空时，不能因保护手牌信息的询问条件漏掉「弩」。
function Testziqiao_handly_materials:testGuidaoWithOnlyJinu()
  retrial("ziqiao__skill_qun010_2", true, true)
end

function Testziqiao_handly_materials:testYingshiWithOnlyJinu()
  retrial("ziqiao__skill_wei002_2", false, true)
end

function Testziqiao_handly_materials:testGuidao()
  retrial("ziqiao__skill_qun010_2", true)
end

function Testziqiao_handly_materials:testYingshi()
  retrial("ziqiao__skill_wei002_2", false)
end

return { name = "ziqiao_handly_materials" }
