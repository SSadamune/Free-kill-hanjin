local T = __dofile("../../../tests/support/miaoxian.lua")
Testziqiao_miaoxian_gexuan = T.suite()

local client = __dofile("../../../tests/support/client_room.lua")
local Yindan = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.yindan"
local factions = { "qun", "wei", "shu", "wu", "wu", "wei", "jin", "han" }

function Testziqiao_miaoxian_gexuan:testYindanChiguiAndReusingRealDiscard()
  T.run(function(room, p, a, b, c, dead, same)
    T.install(p, "qun240")
    room.current, p.phase = p, Player.Draw
    room:killPlayer { who = dead }
    for _, who in ipairs({ p, a, b, c }) do T.clear(who) end
    local x, y, z, unrelated = T.give(a), T.give(b, "ziqiao__jink", Card.Heart), T.give(c), T.give(p)
    lu.assertFalse(Yindan.valid(p, { a, same }))
    lu.assertTrue(Yindan.valid(p, { a, b }))
    room:throwCard(unrelated, "test", p)
    local chosen, paid = 0, {}
    local draw = { n = 2 }
    T.with(room, "#ziqiao_yindan_select", {
      askToUseActiveSkill = function(_, who, params)
        params.extra_data = params.extra_data or {} -- askToUseActiveSkill 的默认回包上下文。
        local reply = client.confirmSelection(room, who, params, {}, { a, b })
        lu.assertEquals(reply.targets, { a.id, b.id })
        return true, { targets = { a, b } }
      end,
    }, function()
      T.with(room, "ziqiao__skill_qun240_2", {
        askToChoosePlayers = function(_, _, params)
          lu.assertEquals(#params.targets, 1)
          lu.assertEquals(params.targets[1].id, c.id)
          chosen = chosen + 1
          return { c }
        end,
      }, function()
        T.with(room, "await_exhausted_skill", {
          askToDiscard = function(_, who, params)
            local ids = table.slice(who:getCardIds("h"), 1, 3)
            lu.assertEquals(who:getHandcardNum(), 3)
            table.insert(paid, who.id)
            room:throwCard(ids, params.skill_name, who)
            return ids
          end,
        }, function() room.logic:trigger(fk.DrawNCards, p, draw) end)
      end)
    end)
    lu.assertEquals({ draw.n, chosen, #paid }, { 0, 1, 3 })
    local allowed = p:getHandlyIds(false)
    lu.assertEquals(#allowed, 6)
    lu.assertTrue(table.contains(allowed, x.id))
    lu.assertTrue(table.contains(allowed, y.id))
    lu.assertTrue(table.contains(allowed, z.id))
    lu.assertFalse(table.contains(allowed, unrelated.id))
    lu.assertTrue(p:prohibitResponse(y))
    room:obtainCard(b, y, true, fk.ReasonJustMove)
    room:throwCard(y, "test", b)
    lu.assertFalse(table.contains(p:getHandlyIds(false), y.id))
    T.clear(a)
    p.phase = Player.Play
    local hp = a.hp
    client.run(room, function(players)
      local handler = require("ltk.core.request_type.play_card"):new(players[p.seat])
      handler:setup()
      local items = handler.scene:getAllItems("CardItem")
      lu.assertNotNil(items[x.id])
      lu.assertNil(items[y.id])
      lu.assertNil(items[unrelated.id])
      lu.assertTrue(handler:cardValidity(x.id))
      handler:selectCard(x.id, { selected = true })
      lu.assertTrue(handler:targetValidity(a.id))
      handler:_finish()
    end)
    T.play(room, p, x, { a })
    lu.assertEquals(a.hp, hp - 1)
    lu.assertFalse(table.contains(p:getHandlyIds(false), x.id))
    room:clearHistory(Player.HistoryTurn)
    lu.assertEquals(p:getHandlyIds(false), {})
  end, factions)
end

function Testziqiao_miaoxian_gexuan:testBadReplyDoesNotPay()
  T.run(function(room, p, a, _, _, _, same)
    T.install(p, "qun240")
    p.phase = Player.Draw
    local draw = { n = 2 }
    T.with(room, "#ziqiao_yindan_select", {
      askToUseActiveSkill = function() return true, { targets = { a, same } } end,
    }, function() room.logic:trigger(fk.DrawNCards, p, draw) end)
    lu.assertEquals(draw.n, 2)
    lu.assertEquals(p:getHandlyIds(false), {})
  end, factions)
end

return { name = "ziqiao_miaoxian_gexuan" }
