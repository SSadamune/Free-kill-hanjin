-- HAN014 朱儁：摧破、虎翼定向验收。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")

local ZHUJUN = "ziqiao_heg__han014"
local CUICUO = "ziqiao__skill_han014_1"
local HUYI = "ziqiao__skill_han014_2"
local ZHEN_SHI = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.data.zhen_shi"

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end
local function p(n) return FkTest.room.players[n] end
local function clearCards(player)
  local ids = player:getCardIds("he")
  if #ids > 0 then
    FkTest.room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove,
      "test", nil, false)
  end
end
local function give(player, name, suit, number)
  local id
  inRoom(function()
    local card = FkTest.room:printCard(name, suit or Card.Spade, number or 7)
    FkTest.room:obtainCard(player, card, false, fk.ReasonJustMove)
    id = card.id
  end)
  return id
end

local function prepare()
  Fk.currentResponsePattern = nil
  local room = support.createRoom {
    mode = "ziqiao_heg_mode", realSelection = true,
    settings = {
      ziqiao_faction_ban_enabled = false,
    },
  }
  inRoom(function()
    skill_test.installBlankGenerals(room, { "han", "han", "han", "han", "han", "han", "han", "han" })
    for _, player in ipairs(room.players) do clearCards(player) end
    skill_test.installDualGenerals(room, room.players[1], {
      main = ZHUJUN, deputy = "ziqiao_test__han_2", kingdom = "han",
    })
  end)
  return room
end

Testziqiao_han014_zhujun = {
  setup = prepare,
  tearDown = function() Fk.currentResponsePattern = nil; support.clearRoom() end,
}

function Testziqiao_han014_zhujun:testFormalRegistration()
  local pack = assert(Fk.packages.ziqiao_zhenshi)
  local entry = assert(table.find(ZHEN_SHI.generals, function(d) return d.id == ZHUJUN end))
  lu.assertEquals(entry.number, "HAN014")
  local g = assert(Fk.generals[ZHUJUN])
  lu.assertIs(g.package, pack)
  lu.assertEquals(g.trueName, "朱儁")
  lu.assertEquals(g.kingdom, "han")
  lu.assertEquals(g.maxHp, 4)
  lu.assertEquals(g.gender, General.Male)
  lu.assertTrue(g:isCompanionWith(Fk.generals["ziqiao_heg__han013"]))
  lu.assertTrue(g:isCompanionWith(Fk.generals["ziqiao_heg__wu009"]))
  lu.assertTrue(table.contains(g:getSkillNameList(), CUICUO))
  lu.assertTrue(table.contains(g:getSkillNameList(), HUYI))
  inRoom(function() lu.assertTrue(Fk:canUseGeneral(ZHUJUN)) end)
end

function Testziqiao_han014_zhujun:testCuipuoFirstCardAddsDamageToTarget()
  local room, player, target = FkTest.room, p(1), p(2)
  local slash = give(player, "ziqiao__slash", Card.Spade, 2)
  inRoom(function()
    room.current = player; player.phase = Player.Play; room:setBanner("RoundCount", 1)
  end)
  inRoom(function()
    room:useCard(UseCardData:new {
      from = player, tos = { target }, card = Fk:getCardById(slash), extra_data = {},
    })
  end)
  lu.assertEquals(target.hp, target.maxHp - 2)
end

function Testziqiao_han014_zhujun:testCuipoAddsDamageToTheWholeUseOnce()
  local room, owner, first, second = FkTest.room, p(1), p(2), p(8)
  local slash = give(owner, "ziqiao__slash", Card.Spade, 2)
  local hp1, hp2 = first.hp, second.hp
  local use = UseCardData:new { from = owner, tos = { first, second }, card = Fk:getCardById(slash) }
  inRoom(function()
    room:setCurrent(owner)
    room:useCard(use)
  end)
  lu.assertEquals(use.additionalDamage, 1)
  lu.assertEquals({ first.hp, second.hp }, { hp1 - 2, hp2 - 2 })
  lu.assertEquals(owner:usedSkillTimes(CUICUO, Player.HistoryTurn), 1)
end

function Testziqiao_han014_zhujun:testCuipoDrawsOnceWhenOwnerIsAmongTargets()
  local room, owner, other = FkTest.room, p(1), p(2)
  local replies = {}
  for i = 1, 4 do
    local id = give(owner, "ziqiao__iron_chain", Card.Club, 12)
    local targets = i == 4 and { other, owner } or { other }
    table.insert(replies, FkTest.ReplyCard(Fk:getCardById(id), targets))
  end
  FkTest.setNextReplies(owner, replies)
  inRoom(function()
    room:setCurrent(owner)
    GameEvent.Phase:create(PhaseData:new { who = owner, phase = Player.Play }):exec()
  end)
  lu.assertTrue(owner.chained)
  lu.assertFalse(other.chained)
  lu.assertEquals(owner:getHandcardNum(), 1)
  lu.assertEquals(owner:usedSkillTimes(CUICUO, Player.HistoryTurn), 1)
end

function Testziqiao_han014_zhujun:testCuipoUnavailableAtFirstTargetSkipsWholeUse()
  local room, owner, first, second = FkTest.room, p(1), p(2), p(8)
  local slash = give(owner, "ziqiao__slash", Card.Spade, 2)
  local hp1, hp2 = first.hp, second.hp
  local probe = fk.CreateSkill { name = "#ziqiao_test_cuipo_restore" }
  probe:addEffect(fk.TargetSpecified, {
    global = true,
    can_refresh = function(self, event, target, player, data)
      return target == owner and player == owner and data.to == second
    end,
    on_refresh = function() room:validateSkill(owner, CUICUO) end,
  })
  inRoom(function()
    room:setCurrent(owner)
    room:addSkill(probe:createSkill())
    room:invalidateSkill(owner, CUICUO)
    lu.assertFalse(owner:hasSkill(CUICUO))
    room:useCard { from = owner, tos = { first, second }, card = Fk:getCardById(slash) }
    lu.assertTrue(owner:hasSkill(CUICUO))
  end)
  lu.assertEquals({ first.hp, second.hp }, { hp1 - 1, hp2 - 1 })
  lu.assertEquals(owner:usedSkillTimes(CUICUO, Player.HistoryTurn), 0)
end

function Testziqiao_han014_zhujun:testOtherBesiegerDirectlyUsesSlashAsRobot()
  local room, owner, victim, ally = FkTest.room, p(1), p(2), p(3)
  local first = give(owner, "ziqiao__slash")
  local follow = give(ally, "ziqiao__fire__slash")
  inRoom(function()
    room:setCurrent(owner)
    room:setPlayerProperty(victim, "kingdom", "wei")
    room:setPlayerProperty(victim, "hp", 4)
    ally.serverplayer:setState(fk.Player_Robot)
    owner.serverplayer:setState(fk.Player_Robot)
    room:useCard { from = owner, tos = { victim }, card = Fk:getCardById(first) }
  end)
  lu.assertEquals(room:getCardArea(follow), Card.DiscardPile)
  lu.assertEquals(ally:usedSkillTimes(HUYI, Player.HistoryTurn), 1)
  lu.assertEquals(owner:usedSkillTimes(HUYI, Player.HistoryTurn), 0)
end

-- 1 号朱儁向 8、2 出杀。当前回合为 3 号，先问 3 再问 7，与目标次序相反。
local function siegeBothSides()
  local room = FkTest.room
  inRoom(function()
    room:setCurrent(p(3))
    for _, seat in ipairs({ 2, 8 }) do
      room:setPlayerProperty(p(seat), "kingdom", "wei")
      room:setPlayerProperty(p(seat), "hp", 6)
    end
  end)
  return room
end

local function useSlash(from, tos)
  local id = give(from, "ziqiao__slash")
  inRoom(function()
    FkTest.room:useCard { from = from, tos = tos, card = Fk:getCardById(id), extraUse = true }
  end)
end

local function withHuyiReplies(room, asked, reply, run)
  skill_test.withSkillRequests(room, HUYI, {
    askToSkillInvoke = function() error("虎翼不应先询问朱儁是否邀请") end,
    askToUseCard = function(self, who, params, original)
      table.insert(asked, who.seat)
      lu.assertTrue(params.cancelable)
      local targets = params.extra_data.exclusive_targets
      local id, victim = reply(who, targets)
      if not id then return nil end
      FkTest.setNextReplies(who, { FkTest.ReplyCard(Fk:getCardById(id), { victim }) })
      return original(self, who, params)
    end,
  }, run)
end

function Testziqiao_han014_zhujun:testHuyiPassThenFollowBySeatAndShareAcrossAttackers()
  local room, asked = siegeBothSides(), {}
  local spare = give(p(3), "ziqiao__slash")
  local follow = give(p(7), "ziqiao__fire__slash")
  local ownerSlash = give(p(1), "ziqiao__slash")
  withHuyiReplies(room, asked, function(who, targets)
    if who == p(3) then
      lu.assertEquals(targets, { p(2).id })
      return nil
    end
    lu.assertIs(who, p(7))
    lu.assertEquals(targets, { p(8).id })
    return follow, p(8)
  end, function()
    useSlash(p(1), { p(8), p(2) })
    lu.assertEquals(asked, { 3, 7 })
    lu.assertEquals(p(8).hp, p(2).hp - 1)
    lu.assertEquals(p(7):usedSkillTimes(HUYI, Player.HistoryTurn), 1)
    lu.assertEquals(p(3):usedSkillTimes(HUYI, Player.HistoryTurn), 0)
    -- 反向再出杀，朱儁也不能使用同一次机会。
    useSlash(p(3), { p(2) })
  end)
  lu.assertEquals(asked, { 3, 7 })
  lu.assertEquals(room:getCardArea(follow), Card.DiscardPile)
  lu.assertEquals(room:getCardArea(spare), Card.PlayerHand)
  lu.assertEquals(room:getCardArea(ownerSlash), Card.PlayerHand)
end

function Testziqiao_han014_zhujun:testHuyiAllPassThenFirstAcceptsAndStops()
  local room, asked = siegeBothSides(), {}
  local first = give(p(3), "ziqiao__slash")
  local second = give(p(7), "ziqiao__slash")
  withHuyiReplies(room, asked, function(who)
    if #asked <= 2 then return nil end
    lu.assertIs(who, p(3))
    return first, p(2)
  end, function()
    useSlash(p(1), { p(8), p(2) })
    lu.assertEquals(asked, { 3, 7 })
    for _, who in ipairs({ p(1), p(3), p(7) }) do
      lu.assertEquals(who:usedSkillTimes(HUYI, Player.HistoryTurn), 0)
    end
    useSlash(p(1), { p(8), p(2) })
  end)
  lu.assertEquals(asked, { 3, 7, 3 })
  lu.assertEquals(room:getCardArea(first), Card.DiscardPile)
  lu.assertEquals(room:getCardArea(second), Card.PlayerHand)
  lu.assertEquals(p(3):usedSkillTimes(HUYI, Player.HistoryTurn), 1)
end

function Testziqiao_han014_zhujun:testHuyiTurnResetRestoresOwnerStatusAndReverseAttack()
  local room, asked = siegeBothSides(), {}
  local clientRoom = __dofile("../../../tests/support/client_room.lua")
  local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
  local function checkStatus(expected)
    inRoom(function()
      clientRoom.run(room, function(clients)
        local badge = table.find(status.forPlayer(clients[1]), function(s)
          return s.id == "ziqiao_huyi_status"
        end)
        lu.assertEquals(badge ~= nil, expected)
      end)
    end)
  end
  local follow = give(p(7), "ziqiao__slash")
  local ownerSlash = give(p(1), "ziqiao__slash")
  inRoom(function() room:setCurrent(p(7)) end)
  withHuyiReplies(room, asked, function(who)
    if who == p(7) then return follow, p(8) end
    lu.assertIs(who, p(1))
    return ownerSlash, p(2)
  end, function()
    checkStatus(true)
    useSlash(p(1), { p(2), p(8) })
    lu.assertEquals(asked, { 7 })
    checkStatus(false)
    inRoom(function()
      room:clearHistory(Player.HistoryTurn)
      room:setCurrent(p(3))
    end)
    checkStatus(true)
    useSlash(p(3), { p(2) })
    checkStatus(false)
  end)
  lu.assertEquals(asked, { 7, 1 })
  lu.assertEquals(room:getCardArea(ownerSlash), Card.DiscardPile)
  lu.assertEquals(p(1):usedSkillTimes(HUYI, Player.HistoryTurn), 1)
  lu.assertEquals(p(7):usedSkillTimes(HUYI, Player.HistoryTurn), 0)
end

function Testziqiao_han014_zhujun:testHuyiOneBesiegerChoosesBetweenTwoVictimsOnce()
  local room, asked = siegeBothSides(), {}
  inRoom(function()
    for i = 4, 7 do room:setPlayerMark(p(i), MarkEnum.PlayerRemoved .. "-turn", 1) end
  end)
  local follow = give(p(3), "ziqiao__slash")
  withHuyiReplies(room, asked, function(who, targets)
    lu.assertIs(who, p(3))
    lu.assertEquals(#targets, 2)
    lu.assertTrue(table.contains(targets, p(2).id))
    lu.assertTrue(table.contains(targets, p(8).id))
    return follow, p(2)
  end, function()
    useSlash(p(1), { p(8), p(2) })
  end)
  lu.assertEquals(asked, { 3 })
  lu.assertEquals(p(2).hp, p(8).hp - 1)
  lu.assertEquals(room:getCardArea(follow), Card.DiscardPile)
end

function Testziqiao_han014_zhujun:testHuyiOtherBesiegerFollowsWithRealSlash()
  local room, owner, victim, ally = FkTest.room, p(1), p(2), p(3)
  inRoom(function()
    room:setPlayerProperty(ally, "kingdom", "han")
    ally.kingdom = "han"
    room:setPlayerProperty(victim, "kingdom", "wei")
    victim.kingdom = "wei"
    owner.hp, ally.hp, victim.hp = owner.maxHp, ally.maxHp, victim.maxHp
    room.current = ally
  end)
  local allySlash = give(ally, "ziqiao__slash", Card.Spade, 2)
  local ownerSlash = give(owner, "ziqiao__fire__slash", Card.Heart, 3)

  skill_test.withSkillRequests(room, HUYI, {
    askToSkillInvoke = function() error("虎翼应在用杀请求中确认") end,
    askToUseCard = function(self, who, params, original)
      lu.assertIs(who, owner)
      local client_room = __dofile("../../../tests/support/client_room.lua")
      local reply
      client_room.run(room, function(clients)
        local board = Fk:getBoardGame(room:getSettings("gameMode"))
        local client = board.client_klass:new(ClientInstance.client)
        local handler = client.request_handlers.AskForUseCard:new(clients[owner.seat], {
          params.skill_name, params.pattern, params.prompt, params.cancelable, params.extra_data,
        })
        handler.change = {}
        handler:setup()
        lu.assertEquals(handler.selected_card.id, ownerSlash)
        lu.assertEquals(handler.selected_targets, { victim.id })
        lu.assertTrue(handler.scene:getAllItems("Button").OK.enabled)
        local notify = ClientInstance.notifyUI
        ClientInstance.notifyUI = function(self, command, data)
          if command == "ReplyToServer" then reply = data end
        end
        local ok, err = pcall(handler.update, handler, "Button", "OK", "click", {})
        ClientInstance.notifyUI = notify
        assert(ok, err)
        handler:_finish()
      end)
      lu.assertEquals(reply.card, ownerSlash)
      lu.assertEquals(reply.targets, { victim.id })
      FkTest.setNextReplies(who, { reply })
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      room:useCard(UseCardData:new {
        from = ally, tos = { victim }, card = Fk:getCardById(allySlash), extra_data = {},
      })
    end)
  end)

  lu.assertEquals(owner:usedSkillTimes(HUYI, Player.HistoryTurn), 1)
  lu.assertEquals(FkTest.room:getCardArea(ownerSlash), Card.DiscardPile)
end

function Testziqiao_han014_zhujun:testElementalSlashCountsAsOneCharacter()
  local room, owner, victim = FkTest.room, p(1), p(2)
  local first = give(owner, "ziqiao__fire__slash", Card.Heart, 3)
  local second = give(owner, "ziqiao__thunder__slash", Card.Spade, 7)
  local hp = victim.hp
  inRoom(function()
    room.current = owner
    owner.phase = Player.Play
    room:useCard { from = owner, tos = { victim }, card = Fk:getCardById(first) }
    lu.assertEquals(victim.hp, hp - 2)
    room:useCard { from = owner, tos = { victim }, card = Fk:getCardById(second), extraUse = true }
  end)
  lu.assertEquals(victim.hp, hp - 3)
end

return { name = "ziqiao_han014_zhujun" }
