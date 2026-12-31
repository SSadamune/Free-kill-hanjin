local T = __dofile("../../../tests/support/miaoxian.lua")
Testziqiao_miaoxian_zhang = T.suite()

local D = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.dianhua"
local f = { "qun", "qun", "wei", "shu", "wu", "han", "jin", "wei" }
local function put(p, name, suit)
  local c = p.room:printCard("ziqiao__" .. name, suit or Card.Spade, 2)
  p.room:moveCardTo(c, Card.PlayerEquip, p, fk.ReasonPut, "test", nil, true)
  return c.id
end
local function fu(p, suit)
  local c = p.room:printCard("ziqiao__slash", suit or Card.Club, 8)
  p:addToPile(D.pile, c.id, true, "ziqiao__skill_qun073_1")
  return c.id
end

function Testziqiao_miaoxian_zhang:testZhenyiSuitAndDuelIce()
  T.run(function(room, p, a, b)
    T.install(p, "qun073")
    local invoke, changed, iced = 0, 0, 0
    local function useOne()
      local c = T.give(p, "ex_nihilo", Card.Club)
      T.play(room, p, c, { p })
      return c.id
    end
    T.with(room, "ziqiao__skill_qun073_1", {
      askToSkillInvoke = function() invoke = invoke + 1 return true end,
      askToChoice = function(_, who, params)
        changed = changed + 1
        local ice = Fk:getDamageNatureName(fk.IceDamage)
        lu.assertEquals(table.contains(params.choices, ice), changed ~= 2)
        return changed == 2 and Fk:getDamageNatureName(fk.FireDamage) or ice
      end,
    }, function()
      local first = useOne()
      useOne()
      lu.assertEquals({ invoke, p:getPile(D.pile) }, { 1, { first } })
      local duel = room:printCard("ziqiao__duel", Card.Club, 7)
      T.clear(b)
      T.give(b)
      T.give(b)
      local hp = b.hp
      T.with(room, "ziqiao_ice_damage_skill", {
        askToSkillInvoke = function() iced = iced + 1 return true end,
        askToChooseCard = function() return b:getCardIds("h")[1] end,
      }, function()
        room:damage({ from = a, to = b, damage = 1, card = duel })
        lu.assertEquals({ b.hp, b:getHandcardNum(), iced }, { hp, 0, 1 })
      end)
      room:damage({ from = a, to = b, damage = 1, card = duel })
      room:damage({ from = a, to = b, damage = 1, damageType = fk.ThunderDamage, card = duel })
      lu.assertEquals({ changed, p:getTableMark("ziqiao_zhenyi-turn") }, { 2, { fk.IceDamage, fk.FireDamage } })
      room:clearHistory(Player.HistoryTurn)
      room:damage({ from = b, to = a, damage = 1, card = duel })
      lu.assertEquals(changed, 3)
      room:moveCardTo(first, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, "test")
      local nextId = useOne()
      lu.assertEquals(p:getPile(D.pile), { nextId })
    end)
  end, f)
end

function Testziqiao_miaoxian_zhang:testDianhuaBorrowSpearResponse()
  T.run(function(room, p, a, b)
    T.install(p, "qun073")
    T.clear(a)
    local one, two = T.give(a).id, T.give(a).id
    local spear, mark = put(b, "spear"), fu(p)
    local calls = 0
    T.with(room, D.name, {
      askToPoxi = function(_, who, params)
        calls = calls + 1
        lu.assertIs(who, a)
        local groups, extra = params.data, params.extra_data
        lu.assertEquals(groups[1][2], { spear })
        lu.assertEquals(groups[2][2], { one, two })
        lu.assertEquals(extra.equipLabels[tostring(spear)], "3号位")
        local method = Fk.poxi_methods[params.poxi_type]
        lu.assertFalse(method.feasible({ spear }, groups, extra))
        lu.assertFalse(method.feasible({ spear, one, one }, groups, extra))
        lu.assertTrue(method.feasible({ spear, two, one }, groups, extra))
        return { spear, one, two }
      end,
    }, function()
      local reply = room:askToResponse(a, { pattern = "slash", skill_name = "test" })
      lu.assertNotNil(reply)
      lu.assertEquals({ reply.card.trueName, reply.card.subcards }, { "slash", { one, two } })
      room:responseCard(reply)
    end)
    lu.assertEquals({ calls, room:getCardArea(spear), room:getCardArea(mark), a:getHandcardNum() },
      { 1, Card.PlayerEquip, Card.DiscardPile, 0 })
    lu.assertFalse(a:hasSkill("ziqiao__spear_skill"))
  end, f)
end

function Testziqiao_miaoxian_zhang:testDianhuaEightDiagramAndForeignCosts()
  T.run(function(room, p, a, b)
    T.install(p, "qun073")
    local mirror = put(b, "breastplate")
    local mark = fu(p)
    local calls = 0
    T.with(room, D.name, {
      askToPoxi = function(_, who, params)
        calls = calls + 1
        lu.assertIs(who, a)
        local id = params.data[1][2][1]
        lu.assertEquals(Fk:getCardById(id).name, "ziqiao__eight_diagram")
        return { id }
      end,
    }, function()
      local hp = a.hp
      room:damage({ from = b, to = a, damage = 2 })
      lu.assertEquals({ a.hp, room:getCardArea(mirror), calls }, { hp - 2, Card.PlayerEquip, 0 })
      room:moveCardTo(mirror, Card.DiscardPile, nil, fk.ReasonJustMove, "test")
      local armor = put(b, "eight_diagram")
      T.top(room, { { "ziqiao__jink", Card.Heart, 7 } })
      local reply = room:askToUseCard(a, { pattern = "jink", skill_name = "test" })
      lu.assertNotNil(reply)
      lu.assertEquals({ reply.card.trueName, calls, room:getCardArea(armor), room:getCardArea(mark) },
        { "jink", 1, Card.PlayerEquip, Card.DiscardPile })
      room:moveCardTo(armor, Card.PlayerEquip, a, fk.ReasonPut, "test")
      fu(p)
      T.top(room, { { "ziqiao__jink", Card.Heart, 7 } })
      T.with(room, "ziqiao__eight_diagram_skill", { askToSkillInvoke = Util.FalseFunc }, function()
        local mine = room:askToResponse(a, { pattern = "jink", skill_name = "test" })
        lu.assertNotNil(mine)
        lu.assertEquals({ mine.card.trueName, calls }, { "jink", 2 })
      end)
    end)
  end, f)
end

function Testziqiao_miaoxian_zhang:testDianhuaChecksMaterialsTargetsAndColor()
  T.run(function(room, p, a, b, c)
    T.install(p, "qun073")
    T.clear(a)
    local one, two = T.give(a).id, T.give(a).id
    local spear, crossbow, ox = put(b, "spear"), put(c, "crossbow"), put(b, "wooden_ox")
    local red, black = fu(p, Card.Diamond), fu(p)
    local options = D.options(a, { play = true })
    lu.assertEquals(#options, 1)
    lu.assertEquals(options[1].id, spear)
    lu.assertEquals(D.options(c, { play = true }), {})
    local legal = false
    T.with(room, D.name, {
      askToPoxi = function(_, who, params)
        if not legal then return { spear, one, one } end
        return { spear, one, two }
      end,
    }, function()
      local function attempt()
        return room:askToUseCard(a, { pattern = "slash", skill_name = "test", extra_data = { exclusive_targets = { b.id } } })
      end
      lu.assertNil(attempt())
      lu.assertEquals(#p:getPile(D.pile), 2)
      legal = true
      T.with(room, "virtual_viewas", {
        askToUseActiveSkill = function(_, who, params)
          lu.assertEquals(params.extra_data.exclusive_targets, { b.id })
          return true, { targets = { b }, cards = {} }
        end,
      }, function()
        local reply = attempt()
        lu.assertNotNil(reply)
        lu.assertIs(reply.tos[1], b)
        lu.assertEquals({ reply.card.trueName, reply.card.subcards }, { "slash", { one, two } })
      end)
    end)
    lu.assertEquals({ p:getPile(D.pile), room:getCardArea(black) }, { { red }, Card.DiscardPile })
    lu.assertEquals(D.options(a, { play = true }), {})
    for _, id in ipairs({ spear, crossbow, ox }) do lu.assertEquals(room:getCardArea(id), Card.PlayerEquip) end
  end, f)
end

function Testziqiao_miaoxian_zhang:testDianhuaNoPassiveBonusAndEachTriggerPays()
  T.run(function(room, p, a, b, c)
    T.install(p, "qun073")
    local armor = put(b, "peace_spell", Card.Heart)
    local cap = a:getMaxCards()
    local first = fu(p, Card.Heart)
    local second = fu(p, Card.Diamond)
    lu.assertEquals(a:getMaxCards(), cap)
    local hp, count = a.hp, 0
    T.with(room, D.name, {
      askToChooseCardsAndChoice = function() return { second }, "OK" end,
      askToPoxi = function(_, who, params)
        lu.assertIs(who, a)
        lu.assertEquals(params.data[1][2], { armor })
        count = count + 1
        return { armor }
      end,
    }, function()
      for _, nature in ipairs({ fk.FireDamage, fk.ThunderDamage, fk.IceDamage }) do
        room:damage({ from = c, to = a, damage = 1, damageType = nature })
        if nature == fk.FireDamage then lu.assertEquals(p:getPile(D.pile), { first }) end
      end
    end)
    lu.assertEquals({ a.hp, count, room:getCardArea(armor) }, { hp - 1, 2, Card.PlayerEquip })
  end, f)
end

return { name = "ziqiao_miaoxian_zhang" }
