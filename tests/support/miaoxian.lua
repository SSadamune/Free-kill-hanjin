local support = __dofile("../../../tests/support/hegemony.lua")
local skillTest = __dofile("../../../tests/support/skill_test.lua")
local M = {
  with = skillTest.withSkillRequests,
  play = support.playCard,
}

function M.suite()
  return { tearDown = function()
    Fk.currentResponsePattern = nil
    if FkTest.room then support.clearRoom() end
  end }
end

function M.run(fn, factions)
  local room = support.initBlankZiqiaoRoom(factions or { "jin", "jin", "wei", "shu", "wu", "qun", "han", "wei" })
  local ok, err
  FkTest.runInRoom(function()
    ok, err = pcall(fn, room, table.unpack(room.players))
  end)
  if not ok then error(err, 0) end
end

function M.install(p, code)
  skillTest.installDualGenerals(p.room, p, {
    main = "ziqiao_heg__" .. code, deputy = "ziqiao_test__" .. p.kingdom .. "_2", kingdom = p.kingdom,
  })
end

function M.clear(p)
  local ids = p:getCardIds("he")
  if #ids > 0 then p.room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test") end
end

function M.give(p, name, suit, number)
  local card = p.room:printCard(name or "ziqiao__slash", suit or Card.Spade, number or 7)
  p.room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card
end

-- 取本局真实的游戏外实体，保留势力锦囊离开正常区域时的改道。
function M.strengthenState(player)
  local room = player.room
  local id = table.find(room.void, function(i) return Fk:getCardById(i, true).name == "ziqiao__strengthen_state" end)
  lu.assertNotNil(id)
  room:moveCardTo(id, Card.PlayerHand, player, fk.ReasonJustMove, "test", nil, true)
  return Fk:getCardById(id)
end

function M.top(room, cards)
  local ids = {}
  for i, spec in ipairs(cards) do
    local c = room:printCard(table.unpack(spec))
    ids[i] = c.id
  end
  room:moveCards({ ids = ids, toArea = Card.DrawPile, moveReason = fk.ReasonJustMove, drawPilePosition = 1 })
  return ids
end

return M
