local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local clientRoom = __dofile("../../../tests/support/client_room.lua")
local OnlyAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"

local simazhong = "ziqiao_heg__jin040"
local chunzhi = "ziqiao__skill_jin040_1"
local lingduo = "ziqiao__skill_jin040_2"
local attached = "ziqiao__lingduo_other&"

Testziqiao_fa_lingduo = { setup = rooms.initZiqiaoRoom, tearDown = rooms.clearRoom }
local T = Testziqiao_fa_lingduo

local function scenario(fn)
  local done = false
  FkTest.runInRoom(function()
    local room = FkTest.room
    local actor, owner, enemy = table.unpack(room.players)
    fixture.installBlankGenerals(room, { "jin", "jin", "wei" })
    fixture.installDualGenerals(room, owner, { main = "ziqiao_test__jin_3", deputy = simazhong })
    room.current = actor
    fn(room, actor, owner, enemy)
    done = true
  end)
  lu.assertTrue(done)
end

local function playPhase(actor, action)
  local phase = GameEvent.Phase:create(PhaseData:new { who = actor, phase = Player.Play, reason = "game_rule" })
  function phase:main()
    actor.phase = Player.Play
    action()
  end
  phase:exec()
end

local function give(room, p, name)
  local card = room:printCard(name, Card.Spade, 7)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card
end

-- 从出牌客户端生成操作人的选人回复。副将位置由目标的司马衷牌确定。
local function chooseOwner(room, actor, owner)
  local reply
  clientRoom.run(room, function(players)
    local me = players[actor.seat]
    local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
    local handler = client.request_handlers.PlayCard:new(me)
    handler:setup()
    lu.assertTrue(handler:skillButtonValidity(attached))
    handler:selectSkill(attached, {selected = true})
    lu.assertFalse(handler:targetValidity(me.id))
    lu.assertFalse(handler:targetValidity(players[3].id))
    lu.assertTrue(handler:targetValidity(owner.id))
    handler:update("Photo", owner.id, "click", {selected = true})
    lu.assertTrue(handler:feasible())
    local notify = ClientInstance.notifyUI
    ClientInstance.notifyUI = function(_, command, data)
      if command == "ReplyToServer" then reply = data end
    end
    local ok, err = pcall(handler.doOKButton, handler)
    ClientInstance.notifyUI = notify
    handler:_finish()
    assert(ok, err)
  end)
  return assert(reply, "凌夺选人后须产生真实回包")
end

local function useLingduo(room, actor, owner, myGeneral, conversion)
  local reply = chooseOwner(room, actor, owner)
  local requests = 0
  fixture.withSkillRequests(room, lingduo, {
    askToChoice = function(_, chooser, params)
      lu.assertIs(chooser, actor)
      -- 可选自己两张明置牌；对方仅可选司马衷所在位置。
      local expected = "ziqiao_shi_exchange:::" .. myGeneral .. ":" .. simazhong
      for _, choice in ipairs(params.choices) do
        if choice ~= "Cancel" then lu.assertStrContains(choice, ":" .. simazhong) end
      end
      lu.assertTrue(table.contains(params.choices, expected))
      return expected
    end,
  }, function()
    fixture.withSkillRequests(room, "virtual_viewas", {
      askToUseActiveSkill = function(self, who, params, original)
        if params.extra_data.skillName == lingduo then
          lu.assertIs(who, actor)
          lu.assertTrue(params.cancelable)
          requests = requests + 1
          FkTest.setNextReplies(who, { conversion(params.extra_data) })
        end
        return original(self, who, params)
      end,
    }, function() room:handleUseCardReply(actor, reply) end)
  end)
  lu.assertEquals(requests, 1)
end

function T:testOnlyCurrentPlayPhaseDamageUnlocksAnExposedSimaZhong()
  scenario(function(room, actor, owner, enemy)
    lu.assertTrue(owner:hasShownSkill(lingduo))
    lu.assertTrue(actor:hasSkill(attached, true))
    playPhase(actor, function()
      room:damage { from = actor, to = enemy, damage = 1 }
      lu.assertTrue(Fk.skills[attached]:canUse(actor))
    end)
    playPhase(actor, function()
      lu.assertFalse(Fk.skills[attached]:canUse(actor), "上一出牌阶段的伤害不能沿用")
      room:loseHp(enemy, 1)
      room:damage { from = owner, to = actor, damage = 1 }
      lu.assertFalse(Fk.skills[attached]:canUse(actor))
      room:damage { from = actor, to = owner, damage = 1 }
      local reply = chooseOwner(room, actor, owner)
      -- 模拟选好目标后、确认自己武将位置前，司马衷所在的副将已经暗置。
      fixture.withSkillRequests(room, lingduo, {
        askToChoice = function(_, who, params)
          lu.assertIs(who, actor)
          local choice = "ziqiao_shi_exchange:::" .. actor.general .. ":" .. simazhong
          lu.assertTrue(table.contains(params.choices, choice))
          owner:hideGeneral(true)
          return choice
        end,
        askToUseVirtualCard = function() error("交换未遂不应询问转化") end,
      }, function() room:handleUseCardReply(actor, reply) end)
      lu.assertFalse(Fk.skills[attached]:canUse(actor), "已明置的另一张牌不能代替暗置司马衷")
      lu.assertEquals(owner.general, "ziqiao_test__jin_3")
      lu.assertEquals(owner.deputyGeneral, "anjiang")
      lu.assertEquals(actor.general, "ziqiao_test__jin_1")
    end)
  end)
end

function T:testDecliningConversionKeepsTheChosenDeputiesSwapped()
  scenario(function(room, actor, owner, enemy)
    playPhase(actor, function()
      room:damage { from = actor, to = enemy, damage = 1 }
      local material = give(room, actor, "ziqiao__slash")
      useLingduo(room, actor, owner, actor.deputyGeneral, function() return "__cancel" end)
      lu.assertEquals({ actor.general, actor.deputyGeneral }, { "ziqiao_test__jin_1", simazhong })
      lu.assertEquals({ owner.general, owner.deputyGeneral }, { "ziqiao_test__jin_3", "ziqiao_test__jin_2" })
      lu.assertIs(room:getCardOwner(material.id), actor)
      lu.assertEquals(room:getCardArea(material.id), Card.PlayerHand)
    end)
  end)
end

function T:testNewHolderCanConvertForbiddenWoodenOxCargoIntoDuel()
  scenario(function(room, actor, owner, enemy)
    actor.hp = actor.maxHp - 1
    actor:throwAllCards("he")
    enemy:throwAllCards("he")
    local ox = room:printCard("ziqiao__wooden_ox", Card.Diamond, 5)
    room:moveCardTo(ox, Card.PlayerEquip, actor, fk.ReasonJustMove)
    local slash = give(room, actor, "ziqiao__slash")
    actor:addToPile("$sa_carriage", slash.id, false, "ziqiao__wooden_ox_skill")
    local lightning = give(room, actor, "ziqiao__lightning")
    playPhase(actor, function()
      room:damage { from = actor, to = enemy, damage = 1 }
      local hp = enemy.hp
      useLingduo(room, actor, owner, actor.general, function(extra)
        lu.assertEquals(actor.general, simazhong)
        lu.assertTrue(actor:hasShownSkill(chunzhi))
        lu.assertTrue(OnlyAs.isForbidden(actor, slash), "换入司马衷后伤害牌已受纯质限制")
        lu.assertEquals(extra.card_filter.cards, { slash.id }, "唯一的伤害牌是木牛里的辎")
        lu.assertFalse(table.contains(extra.card_filter.cards, lightning.id))

        local expected = { "ziqiao__slash", "ziqiao__fire__slash", "ziqiao__thunder__slash", "ziqiao__ice__slash",
          "ziqiao__duel", "ziqiao__fire_attack", "ziqiao__archery_attack", "ziqiao__savage_assault",
          "ziqiao__burning_camps", "ziqiao__drowning", "ziqiao__unexpectation" }
        local names = table.simpleClone(extra.all_choices)
        table.sort(names)
        table.sort(expected)
        lu.assertEquals(names, expected)
        lu.assertTrue(table.contains(extra.choices, "ziqiao__duel"))
        local subcards
        clientRoom.run(room, function(clients)
          local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
          local handler = client.request_handlers.AskForUseActiveSkill:new(clients[actor.seat],
            { "virtual_viewas", "#ziqiao-lingduo-use", true, extra })
          local skill = Fk.skills.virtual_viewas
          local previous = skill._extra_data
          skill._extra_data = extra
          local ok, err = pcall(function()
            handler:setup()
            lu.assertNotNil(handler.scene:getAllItems("CardItem")[slash.id], "凌夺应在选择区展开辎")
            lu.assertTrue(handler:cardValidity(slash.id))
            handler:update("CardItem", slash.id, "click", { selected = true })
            subcards = table.simpleClone(handler.pendings)
            handler:_finish()
          end)
          skill._extra_data = previous
          assert(ok, err)
        end)
        lu.assertEquals(subcards, { slash.id })
        local result = FkTest.ReplyUseSkill("virtual_viewas", { enemy }, subcards)
        result.interaction_data = "ziqiao__duel"
        return result
      end)
      lu.assertEquals({ actor.general, actor.deputyGeneral }, { simazhong, "ziqiao_test__jin_2" })
      lu.assertEquals({ owner.general, owner.deputyGeneral }, { "ziqiao_test__jin_3", "ziqiao_test__jin_1" })
      local uses = room.logic:getEventsOfScope(GameEvent.UseCard, 2, function(e)
        return e.data.from == actor and e.data.card.name == "ziqiao__duel" and e.data.card.skillName == lingduo
      end, Player.HistoryPhase)
      lu.assertEquals(#uses, 1)
      lu.assertEquals(uses[1].data.card.subcards, { slash.id })
      lu.assertEquals(actor:getPile("$sa_carriage"), {})
      lu.assertEquals(room:getCardArea(ox.id), Card.PlayerEquip)
      lu.assertIs(room:getCardOwner(ox.id), actor)
      lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
      lu.assertEquals(enemy.hp, hp - 1, "换入者的【决斗】应实际结算一次")
    end)
  end)
end

function T:testRobotExchangesAndUsesTheConvertedDamageCard()
  scenario(function(room, actor, owner, enemy)
    actor:throwAllCards("he")
    enemy:throwAllCards("he")
    actor.serverplayer:setState(fk.Player_Robot)
    actor.ai.personalityAxes = nil
    playPhase(actor, function()
      room:damage { from = actor, to = enemy, damage = 1 }
      room:setPlayerProperty(enemy, "hp", 1)
      local material = give(room, actor, "ziqiao__fire_attack")
      local ai = actor.ai
      ai.command, ai.data = "PlayCard", {}
      local action = ai:makeReply()
      lu.assertEquals(action.card.skill, attached)
      lu.assertEquals(action.targets, {owner.id})
      room:handleUseCardReply(actor, action)
      lu.assertTrue(actor.general == simazhong or actor.deputyGeneral == simazhong)
      local uses = room.logic:getEventsOfScope(GameEvent.UseCard, 2, function(e)
        return e.data.from == actor and e.data.card.skillName == lingduo
      end, Player.HistoryPhase)
      lu.assertEquals(#uses, 1)
      lu.assertEquals(uses[1].data.card.subcards, {material.id})
    end)
  end)
end

return { name = "ziqiao_fa_lingduo" }
