-- SP 第 01 批定向回归：分包接入、阶段与基础触发（8 将，11 项牌面技能）。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
local LtkUI = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
local Heg = require "packages.hegemony.util"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local spData = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.data"

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function clearCards(player)
  local ids = player:getCardIds("he")
  if #ids > 0 then
    FkTest.room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
  end
end

local function give(player, name, suit, number)
  local card = FkTest.room:printCard(name, suit or Card.Spade, number or 7)
  FkTest.room:obtainCard(player, card, false, fk.ReasonJustMove)
  return card
end

local function createFormalRoom(pickMap)
  local originalAsk = Selection.ask
  local room
  local ok, err = pcall(function()
    Selection.ask = function(askingRoom, players, offers, ...)
      local answers = {}
      for seat, player in ipairs(players) do
        local pair = pickMap[seat]
        if pair then
          for _, name in ipairs(pair) do
            if not table.contains(offers[player], name) then
              table.insert(offers[player], name)
              table.removeOne(askingRoom.general_pile, name)
            end
          end
          answers[player] = table.simpleClone(pair)
        else
          local fallback = originalAsk(askingRoom, { player }, offers, ...)
          answers[player] = fallback[player]
        end
      end
      return answers
    end
    room = support.createRoom {
      mode = "ziqiao_heg_mode",
      realSelection = true,
      settings = { ziqiao_faction_ban_enabled = false },
    }
  end)
  Selection.ask = originalAsk
  if not ok then error(err, 0) end
  return room
end

local function ziqiaoPlayCardClass()
  local board = assert(Fk:getBoardGame("ziqiao_heg_mode"))
  local client = board.client_klass:new(ClientInstance.client)
  return client.request_handlers.PlayCard
end

local function withCardWatermarks(server, fn)
  client_room.run(server, function(players, clientRoom)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    function client:notifyUI() end
    local savedSelf, savedClient, savedRoom = Self, ClientInstance, RoomInstance
    Self, ClientInstance, RoomInstance = players[1], client, nil
    local ok, err = pcall(function()
      local function request(command, pattern, extraData)
        client:setupRequestHandler(Self, command, pattern and { "", pattern, "", true, extraData or {} } or nil)
        client.current_request_handler = clientRoom.current_request_handler
        return client.current_request_handler
      end
      local function watermark(card)
        return LtkUI:getCardProhibitReason(card.id)
      end
      fn(request, watermark, client)
    end)
    Self, ClientInstance, RoomInstance = savedSelf, savedClient, savedRoom
    if not ok then error(err, 0) end
  end)
end

Testziqiao_sp_batch01 = {
  tearDown = function()
    Fk.currentResponsePattern = nil
    if FkTest.room then support.clearRoom() end
  end,
}

function Testziqiao_sp_batch01:testBatch01MetadataCompanionsGuestsAndBadges()
  local ClientUtil = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
  local listed = ClientUtil:getGenerals("ziqiao_sp")
  lu.assertEquals(#listed, #spData.generals + #(spData.retinues or {}))
  lu.assertEquals(Fk:translate("ziqiao_sp", "zh_CN"), "SP")

  local expectedBadges = {
    ziqiao_prefix_sp_fenbi = "分璧",
    ziqiao_prefix_sp_baishuo = "稗说",
    ziqiao_prefix_sp_biece = "别册",
    ziqiao_prefix_sp_zongji = "总集",
    ziqiao_prefix_sp_zunjiu = "樽酒",
  }
  for key, text in pairs(expectedBadges) do
    lu.assertEquals(Fk:translate(key, "zh_CN"), text, key)
  end

  for _, entry in ipairs(spData.generals) do
    local id = "ziqiao_heg__" .. entry.code
    local g = assert(Fk.generals[id], "missing general " .. id)
    lu.assertEquals(g.package.name, "ziqiao_sp")
    lu.assertEquals(g.kingdom, entry.kingdom)
    lu.assertEquals(g.hp, entry.hp)
    lu.assertEquals(g.gender, entry.female and General.Female or General.Male)
    lu.assertEquals(g.prefix, entry.prefix)
    lu.assertEquals(Fk:translate(id, "zh_CN"), entry.name)
    lu.assertEquals(Fk:translate("#" .. id, "zh_CN"), entry.title)
    lu.assertTrue(table.contains(listed, id), id)
    lu.assertEquals(Guest.guests[id], entry.guests, id)
    for _, skillName in ipairs(entry.skills) do
      lu.assertTrue(table.contains(g:getSkillNameList(), skillName), skillName)
      lu.assertNotNil(Fk.skills[skillName], skillName)
      lu.assertNotEquals(Fk:translate(skillName, "zh_CN"), skillName)
      lu.assertNotEquals(Fk:translate(":" .. skillName, "zh_CN"), ":" .. skillName)
    end
  end

  -- 核对本批角标与珠联登记
  lu.assertEquals(Fk.generals.ziqiao_heg__wu031.prefix, "ziqiao_prefix_sp_biece")
  lu.assertTrue(Fk.generals.ziqiao_heg__han040:isCompanionWith(Fk.generals.ziqiao_heg__em_han003))
  lu.assertTrue(Fk.generals.ziqiao_heg__han040:isCompanionWith(Fk.generals.ziqiao_heg__han003))
  lu.assertTrue(Fk.generals.ziqiao_heg__han034:isCompanionWith(Fk.generals.ziqiao_heg__em_han003))
  lu.assertTrue(Fk.generals.ziqiao_heg__han034:isCompanionWith(Fk.generals.ziqiao_heg__han003))
  lu.assertTrue(Fk.generals.ziqiao_heg__shu027:isCompanionWith(Fk.generals.ziqiao_heg__shu002))
  lu.assertTrue(Fk.generals.ziqiao_heg__shu027:isCompanionWith(Fk.generals.ziqiao_heg__shu078))
  lu.assertTrue(Fk.generals.ziqiao_heg__wu041:isCompanionWith(Fk.generals.ziqiao_heg__wu009))
  lu.assertTrue(Fk.generals.ziqiao_heg__wu031:isCompanionWith(Fk.generals.ziqiao_heg__em_wu001))
  lu.assertTrue(Fk.generals.ziqiao_heg__wu031:isCompanionWith(Fk.generals.ziqiao_heg__wu001))
  lu.assertStrContains(Fk:getDescription("ziqiao__skill_wu061_1"), "&lt;孤军&gt;")
end

function Testziqiao_sp_batch01:testWu061LingcaoFormalSelectionFirstRevealAndDraw()
  local LINGCAO = "ziqiao_heg__wu061"
  local room = createFormalRoom {
    [1] = { LINGCAO, "ziqiao_heg__wu001" },
    [2] = { "ziqiao_heg__han001", "ziqiao_heg__han002" },
  }
  local p1, p2 = room.players[1], room.players[2]
  inRoom(function()
    lu.assertEquals(p1.general, "anjiang")
    lu.assertEquals(p1:getMark("__heg_general"), LINGCAO)
    p2:revealGeneral(false)
    lu.assertEquals(p1:getMark("@!!vanguard"), 0)

    p1:revealGeneral(false)
    lu.assertEquals(p1.general, LINGCAO)
    lu.assertEquals(p1.kingdom, "wu")
    lu.assertEquals(p1:getMark("@!!vanguard"), 1, "凌操首次明置且孤军应获一枚先驱")

    p1:hideGeneral(false)
    p1:revealGeneral(false)
    lu.assertEquals(p1:getMark("@!!vanguard"), 1, "再次明置不得重复发放先驱")

    clearCards(p1)
    room.current = p1
    local function drawAmount()
      local before = p1:getHandcardNum()
      GameEvent.Phase:create(PhaseData:new { who = p1, reason = "game_rule", phase = Player.Draw }):exec()
      return p1:getHandcardNum() - before
    end

    lu.assertEquals(drawAmount(), 2, "无装备时多摸0")

    local boat = room:printCard("ziqiao__feiyun_gaihai", Card.Spade, 5)
    room:moveCardTo(boat, Card.PlayerEquip, p1, fk.ReasonPut, "test")
    lu.assertEquals(drawAmount(), 3, "仅飞云盖海覆进攻/防御坐骑2副类别，多摸1")

    local weapon = room:printCard("ziqiao__crossbow", Card.Club, 1)
    room:moveCardTo(weapon, Card.PlayerEquip, p1, fk.ReasonPut, "test")
    lu.assertEquals(drawAmount(), 4, "飞云盖海+武器共3副类别，多摸2")
  end)
end

function Testziqiao_sp_batch01:testWu061LingcaoNonGujunFirstRevealNeverRetries()
  local LINGCAO = "ziqiao_heg__wu061"
  local room = createFormalRoom {
    [1] = { LINGCAO, "ziqiao_heg__wu001" },
    [2] = { "ziqiao_heg__wu002", "ziqiao_heg__wu003" },
  }
  local p1, p2 = room.players[1], room.players[2]
  inRoom(function()
    p2:revealGeneral(false)
    p1:revealGeneral(false)
    lu.assertEquals(p1:getMark("@!!vanguard"), 0, "有已亮同势力队友时不满足孤军")

    room:killPlayer { who = p2 }
    p1:hideGeneral(false)
    p1:revealGeneral(false)
    lu.assertEquals(p1:getMark("@!!vanguard"), 0, "首次明置未触发后转为孤军再亮也不补发")
  end)
end

function Testziqiao_sp_batch01:testHan040HehuanghouZhenduAndQiluan()
  local room = support.initBlankZiqiaoRoom { "han", "wei", "shu", "wu", "qun", "jin", "wei", "shu" }
  local he, a, b, c, killer = table.unpack(room.players, 1, 5)
  local ZHENDU, QILUAN = "ziqiao__skill_han040_1", "ziqiao__skill_han040_2"

  -- 场景 1：他人的出牌阶段发动鸩毒，饮酒后受到 1 点伤害并击杀甲；
  -- 同回合乙死于无来源伤害、丙濒死获救，回合结束戚乱摸 4 张。
  inRoom(function()
    skill_test.installDualGenerals(room, he, {
      main = "ziqiao_heg__han040", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    a.hp = 1
    b.hp = 1
    c.hp = 1
    local costCard = give(he, "ziqiao__jink", Card.Heart, 2)
    local peach = give(c, "ziqiao__peach", Card.Heart, 4)
    local seenOtherPrompt, seenQiluanPrompt

    local turn = GameEvent.Turn:create(TurnData:new(a, "game_rule", { Player.Play }))
    local savedExec = turn.main
    -- 在同回合内于 Play 后制造乙无来源死亡、丙濒死获救
    local helper = fk.CreateSkill { name = "#test_sp_han040_deaths" }
    helper:addEffect(fk.EventPhaseEnd, {
      global = true,
      can_refresh = function(self, event, target, player, data)
        return target == a and player == a and data.phase == Player.Play
      end,
      on_refresh = function()
        room:damage { to = b, damage = 1 }
        FkTest.setNextReplies(c, { FkTest.ReplyCard(peach, { c }) })
        room:damage { from = killer, to = c, damage = 1 }
      end,
    })
    local helperInst = helper:createSkill()
    Fk.skills[helperInst.name] = helperInst
    room:addSkill(helperInst)

    local beforeQiluan
    skill_test.withSkillRequests(room, ZHENDU, {
      askToDiscard = function(_, who, params)
        lu.assertIs(who, he)
        seenOtherPrompt = params.prompt
        return { costCard.id }
      end,
    }, function()
      skill_test.withSkillRequests(room, QILUAN, {
        askToSkillInvoke = function(_, who, params)
          lu.assertIs(who, he)
          seenQiluanPrompt = params.prompt
          beforeQiluan = he:getHandcardNum()
          return true
        end,
      }, function()
        turn:exec()
        lu.assertTrue(a.dead, "甲应死于鸩毒的 1 点伤害")
        lu.assertTrue(b.dead, "乙应死于无来源伤害")
        lu.assertFalse(c.dead, "丙获救不计入死亡")
        lu.assertEquals(seenOtherPrompt, "#ziqiao__skill_han040_1-other::" .. a.id)
        lu.assertEquals(seenQiluanPrompt, "#ziqiao__skill_han040_2-invoke:::4")
        lu.assertEquals(he:getHandcardNum(), beforeQiluan + 4, "戚乱应摸4张（甲死于鸩毒计3+乙无来源计1）")
      end)
    end)
    lu.assertEquals(savedExec, turn.main)
  end)

  -- 场景 2：何皇后自己的出牌阶段发动鸩毒，仅饮酒不受伤害；且仅有他人击杀时戚乱摸 1 张
  local room2 = support.initBlankZiqiaoRoom { "han", "wei", "shu", "wu", "qun", "jin", "wei", "shu" }
  local he2, victim2, killer2 = room2.players[1], room2.players[2], room2.players[3]
  inRoom(function()
    skill_test.installDualGenerals(room2, he2, {
      main = "ziqiao_heg__han040", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    for _, pl in ipairs(room2.players) do clearCards(pl) end
    local costCard = give(he2, "ziqiao__jink", Card.Club, 3)
    local hpBefore = he2.hp
    local seenSelfPrompt, seenQiluanPrompt
    local helper2 = fk.CreateSkill { name = "#test_sp_han040_other_kill" }
    helper2:addEffect(fk.EventPhaseEnd, {
      global = true,
      can_refresh = function(self, event, target, player, data)
        return target == he2 and player == he2 and data.phase == Player.Play
      end,
      on_refresh = function()
        victim2.hp = 1
        room2:damage { from = killer2, to = victim2, damage = 1 }
      end,
    })
    local helperInst2 = helper2:createSkill()
    Fk.skills[helperInst2.name] = helperInst2
    room2:addSkill(helperInst2)

    local drankInPlay = 0
    local checkDrank = fk.CreateSkill { name = "#test_sp_han040_check_drank" }
    checkDrank:addEffect(fk.EventPhaseEnd, {
      global = true,
      can_refresh = function(self, event, target, player, data)
        return target == he2 and player == he2 and data.phase == Player.Play
      end,
      on_refresh = function()
        drankInPlay = he2.drank
      end,
    })
    local checkDrankInst = checkDrank:createSkill()
    Fk.skills[checkDrankInst.name] = checkDrankInst
    room2:addSkill(checkDrankInst)

    skill_test.withSkillRequests(room2, ZHENDU, {
      askToDiscard = function(_, who, params)
        lu.assertIs(who, he2)
        seenSelfPrompt = params.prompt
        return { costCard.id }
      end,
    }, function()
      skill_test.withSkillRequests(room2, QILUAN, {
        askToSkillInvoke = function(_, who, params)
          seenQiluanPrompt = params.prompt
          return true
        end,
      }, function()
        GameEvent.Turn:create(TurnData:new(he2, "game_rule", { Player.Play })):exec()
      end)
    end)
    lu.assertEquals(seenSelfPrompt, "#ziqiao__skill_han040_1-self")
    lu.assertEquals(drankInPlay, 1, "自己出牌阶段发动鸩毒应获得酒效果")
    lu.assertEquals(he2.hp, hpBefore, "自己出牌阶段发动鸩毒不受伤害")
    lu.assertEquals(seenQiluanPrompt, "#ziqiao__skill_han040_2-invoke:::1")
    lu.assertEquals(he2:getHandcardNum(), 1, "仅甲被他人杀死时戚乱摸1张")
  end)
end

function Testziqiao_sp_batch01:testQun019HuaxiongShizhanAndYaowu()
  local room = support.initBlankZiqiaoRoom { "qun", "wei", "shu", "wu", "han", "jin", "wei", "shu" }
  local hx, target = room.players[1], room.players[2]
  local SHIZHAN = "ziqiao__skill_qun019_1"

  inRoom(function()
    skill_test.installDualGenerals(room, hx, {
      main = "ziqiao_heg__qun019", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    room.current = hx
    hx.phase = Player.Play
  end)

  -- 客户端真实 ZiqiaoPlayCard 验证按钮、选人及不选牌
  local reply
  client_room.run(room, function(clients)
    local me = clients[1]
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players, client.alive_players, client.current = clients, clients, me
    client.settings = { gameMode = "ziqiao_heg_mode" }
    function client:notifyUI(cmd, data)
      if cmd == "ReplyToServer" then reply = data end
    end
    local savedClient, savedSelf = ClientInstance, Self
    ClientInstance, Self = client, me
    local ok, err = pcall(function()
      local handler = ziqiaoPlayCardClass():new(me)
      handler:setup()
      lu.assertTrue(handler:skillButtonValidity(SHIZHAN))
      handler:selectSkill(SHIZHAN, { selected = true })
      lu.assertFalse(handler:targetValidity(me.id), "势斩不能选自己")
      lu.assertTrue(handler:targetValidity(clients[2].id))
      handler:update("Photo", clients[2].id, "click", { selected = true })
      lu.assertTrue(handler:feasible())
      handler:update("Button", "OK", "click", {})
      handler:_finish()
    end)
    ClientInstance, Self = savedClient, savedSelf
    if not ok then error(err, 0) end
  end)
  lu.assertNotNil(reply)

  -- 第 1 次势斩：华雄放弃出杀 -> 甲造成 1 点无色决斗伤害 -> 耀武令华雄摸 1 张
  inRoom(function()
    local hxHp, targetHp = hx.hp, target.hp
    FkTest.setNextReplies(hx, { "__cancel" })
    room:handleUseCardReply(hx, reply, nil)
    lu.assertEquals(hx.hp, hxHp - 1)
    lu.assertEquals(target.hp, targetHp)
    lu.assertEquals(hx:getHandcardNum(), 1, "势斩无色虚拟决斗受伤应由华雄摸1张")
    lu.assertEquals(target:getHandcardNum(), 0)
  end)

  -- 第 2 次势斩：华雄打出杀、甲不出杀 -> 华雄对甲造成 1 点伤害
  inRoom(function()
    clearCards(hx)
    local slash = give(hx, "ziqiao__slash", Card.Spade, 8)
    local targetHp = target.hp
    FkTest.setNextReplies(hx, { FkTest.ReplyCard(slash, {}) })
    FkTest.setNextReplies(target, { "__cancel" })
    room:handleUseCardReply(hx, reply, nil)
    lu.assertEquals(target.hp, targetHp - 1, "华雄出杀而甲不出时应由华雄对甲造成伤害")
    lu.assertEquals(hx:usedSkillTimes(SHIZHAN, Player.HistoryPhase), 2)
  end)

  -- 用满 2 次后客户端按钮禁用，服务端拒绝第 3 次
  client_room.run(room, function(clients)
    local handler = ziqiaoPlayCardClass():new(clients[1])
    handler:setup()
    lu.assertFalse(handler:skillButtonValidity(SHIZHAN), "出牌阶段限两次用满后禁用")
    handler:_finish()
  end)
  inRoom(function()
    local rejected = room:handleUseCardReply(hx, reply, nil)
    lu.assertNil(rejected, "第3次势斩回包应被拒绝")
    lu.assertEquals(hx:usedSkillTimes(SHIZHAN, Player.HistoryPhase), 2)
  end)

  -- 耀武：红色杀（即使 2 点伤害）令来源摸 1 张；黑色杀和无牌技能伤害均令华雄摸 1 张
  inRoom(function()
    hx.hp = hx.maxHp
    clearCards(hx)
    clearCards(target)
    local redSlash = give(target, "ziqiao__slash", Card.Heart, 9)
    room:damage { from = target, to = hx, damage = 2, card = redSlash }
    lu.assertEquals(target:getHandcardNum(), 1 + 1, "红牌2点伤害也只令来源摸1张（原1张+摸1张）")
    lu.assertEquals(hx:getHandcardNum(), 0)

    local blackSlash = give(target, "ziqiao__slash", Card.Spade, 9)
    local targetBefore = target:getHandcardNum()
    room:damage { from = target, to = hx, damage = 1, card = blackSlash }
    lu.assertEquals(hx:getHandcardNum(), 1, "黑牌伤害由华雄摸1张")
    lu.assertEquals(target:getHandcardNum(), targetBefore)

    hx.hp = hx.maxHp
    room:damage { from = target, to = hx, damage = 1 }
    lu.assertEquals(hx:getHandcardNum(), 2, "无牌技能伤害由华雄摸1张")
  end)
end

function Testziqiao_sp_batch01:testHan034ZhaozhongHuozhongHiddenGuardAndDyingHide()
  local room = support.initBlankZiqiaoRoom { "han", "wei", "shu", "wu", "qun", "jin", "wei", "shu" }
  local zz, enemy = room.players[1], room.players[2]
  local HUOZHONG = "ziqiao__skill_han034_1"

  inRoom(function()
    skill_test.installDualGenerals(room, zz, {
      main = "ziqiao_heg__han034", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    local c1 = give(enemy, "ziqiao__jink", Card.Spade, 2)
    local c2 = give(enemy, "ziqiao__jink", Card.Club, 3)

    -- 1. 赵忠暗置时，敌人打他不得借祸众弃牌加伤
    zz:hideGeneral(false)
    local asked = false
    local hpBefore = zz.hp
    skill_test.withSkillRequests(room, HUOZHONG, {
      askToDiscard = function()
        asked = true
        return { c1.id, c2.id }
      end,
    }, function()
      room:damage { from = enemy, to = zz, damage = 1 }
    end)
    lu.assertFalse(asked, "赵忠暗置时敌人伤害他不能触发祸众")
    lu.assertEquals(zz.hp, hpBefore - 1)
    lu.assertEquals(zz.general, "anjiang")

    -- 2. 明置赵忠受 1 点伤害，甲弃 2 手加伤至 2 令赵忠濒死 -> 赵忠暗置自己一张武将牌
    zz:revealGeneral(false)
    zz.hp = 2
    local peach = give(zz, "ziqiao__peach", Card.Heart, 6)
    FkTest.setNextReplies(zz, { FkTest.ReplyCard(peach, { zz }), FkTest.ReplyCard(peach, { zz }) })
    skill_test.withSkillRequests(room, HUOZHONG, {
      askToDiscard = function(_, who)
        lu.assertIs(who, enemy)
        return { c1.id, c2.id }
      end,
    }, function()
      -- 双明置赵忠濒死暗置时直接选主将
      local U = require "packages.utility.utility"
      local savedAsk = U.askToChooseGeneralsAndChoice
      U.askToChooseGeneralsAndChoice = function(_, params)
        return { params.generals[1] }
      end
      local ok, err = pcall(function()
        room:damage { from = enemy, to = zz, damage = 1 }
      end)
      U.askToChooseGeneralsAndChoice = savedAsk
      if not ok then error(err, 0) end
    end)
    lu.assertEquals(enemy:getHandcardNum(), 0)
    lu.assertTrue(zz.general == "anjiang" or zz.deputyGeneral == "anjiang",
      "赵忠因祸众加伤濒死应暗置自己一张武将牌")

    -- 3. 攻守互换：赵忠弃 2 手加伤令甲濒死 -> 暗置的仍是赵忠的武将牌
    zz:revealGeneral(false)
    zz:revealGeneral(true)
    local z1 = give(zz, "ziqiao__jink", Card.Diamond, 4)
    local z2 = give(zz, "ziqiao__jink", Card.Heart, 5)
    enemy.hp = 2
    local ePeach = give(enemy, "ziqiao__peach", Card.Heart, 7)
    FkTest.setNextReplies(enemy, { FkTest.ReplyCard(ePeach, { enemy }) })
    skill_test.withSkillRequests(room, HUOZHONG, {
      askToDiscard = function(_, who)
        lu.assertIs(who, zz)
        return { z1.id, z2.id }
      end,
    }, function()
      local U = require "packages.utility.utility"
      local savedAsk = U.askToChooseGeneralsAndChoice
      U.askToChooseGeneralsAndChoice = function(_, params)
        return { params.generals[1] }
      end
      local ok, err = pcall(function()
        room:damage { from = zz, to = enemy, damage = 1 }
      end)
      U.askToChooseGeneralsAndChoice = savedAsk
      if not ok then error(err, 0) end
    end)
    lu.assertTrue(zz.general == "anjiang" or zz.deputyGeneral == "anjiang",
      "赵忠加伤令敌人濒死时暗置的仍是赵忠的武将牌")
    lu.assertNotEquals(enemy.general, "anjiang")
    lu.assertNotEquals(enemy.deputyGeneral, "anjiang")
  end)
end

function Testziqiao_sp_batch01:testShu027LiaohuaFirstRevealOrderAndExtraPlayPhase()
  local LIAOHUA = "ziqiao_heg__shu027"
  local HUANGYUEYING = "ziqiao_heg__shu007"

  -- 1. 黄月英 + 廖化双暗，【敕令】结算期间相继明置 -> 下个空闲点前先领先驱，再领阴阳鱼
  local room = createFormalRoom {
    [1] = { HUANGYUEYING, LIAOHUA },
    [2] = { "ziqiao_heg__han001", "ziqiao_heg__han002" },
  }
  local p1, p2 = room.players[1], room.players[2]
  inRoom(function()
    -- 2 号位先亮，拿走天然首亮先驱；1 号位半血 1.5 + 2.0 = 3.5 -> HalfMaxHpLeft = 1
    p2:revealGeneral(false)
    lu.assertEquals(p1:getMark("HalfMaxHpLeft"), 1)
    lu.assertEquals(p1:getMark("@!!vanguard"), 0)
    lu.assertEquals(p1:getMark("@!!yinyangfish"), 0)

    local order = {}
    local origAdd = Heg.addHegMark
    Heg.addHegMark = function(who, markName, n)
      if who == p1 then table.insert(order, markName) end
      return origAdd(who, markName, n)
    end
    local ok, err = pcall(function()
      -- 在真实出牌阶段内的用牌事件中依次明置黄月英（集智）和廖化（敕令）
      local orderCard = give(p1, "ziqiao__imperial_order", Card.Spade, 10)
      local midUseCount = -1
      local useDriver = fk.CreateSkill { name = "#test_sp_chiling_driver" }
      useDriver:addEffect(fk.EventPhaseStart, {
        global = true,
        can_refresh = function(self, event, target, player, data)
          return target == p1 and player == p1 and data.phase == Player.Play
        end,
        on_refresh = function()
          room:useCard { from = p1, tos = { p2 }, card = orderCard }
        end,
      })
      local driverInst = useDriver:createSkill()
      Fk.skills[driverInst.name] = driverInst
      room:addSkill(driverInst)
      local revealHook = fk.CreateSkill { name = "#test_sp_chiling_reveal" }
      revealHook:addEffect(fk.CardUsing, {
        global = true,
        can_refresh = function(self, event, target, player, data)
          return target == p1 and player == p1 and data.card == orderCard
        end,
        on_refresh = function()
          p1:revealGeneral(false)
          p1:revealGeneral(true)
          midUseCount = #order
        end,
      })
      local hookInst = revealHook:createSkill()
      Fk.skills[hookInst.name] = hookInst
      room:addSkill(hookInst)
      lu.assertEquals(p1.general, "anjiang")
      lu.assertEquals(p1.deputyGeneral, "anjiang")
      room.current = p1
      GameEvent.Phase:create(PhaseData:new { who = p1, reason = "game_rule", phase = Player.Play }):exec()
      lu.assertEquals(midUseCount, 0, "敕令结算中不应提前发放明置后标记")
    end)
    Heg.addHegMark = origAdd
    if not ok then error(err, 0) end

    lu.assertEquals(order, { "vanguard", "yinyangfish" },
      "敕令结算后的明置窗口应先按当先领先驱，再按规则领阴阳鱼")
    lu.assertEquals(p1:getMark("@!!vanguard"), 1)
    lu.assertEquals(p1:getMark("@!!yinyangfish"), 1)

    -- 暗置廖化后再明置，不会第二次发先驱
    p1:hideGeneral(true)
    p1:revealGeneral(true)
    lu.assertEquals(p1:getMark("@!!vanguard"), 1, "暗置再明置不得多发先驱")

    -- 2. 廖化正常回合：准备阶段前有一个额外出牌阶段，原出牌阶段照常进行
    local phases, turnStartChoices = {}, {}
    local source = Commander.ensureSource(room, "ziqiao_heg__shu002")
    lu.assertTrue(Commander.reserveAbility(room, source, p1))
    local reservedAtExtraPhase
    local phaseSpy = fk.CreateSkill { name = "#test_sp_liaohua_phases" }
    phaseSpy:addEffect(fk.EventPhaseStart, {
      global = true,
      can_refresh = function(self, event, target, player, data)
        return target == p1 and player == p1
      end,
      on_refresh = function(self, event, target, player, data)
        if #phases == 0 then
          reservedAtExtraPhase = Commander.abilityReserved(room, source.general)
        end
        table.insert(phases, data.phase)
      end,
    })
    local spyInst = phaseSpy:createSkill()
    Fk.skills[spyInst.name] = spyInst
    room:addSkill(spyInst)

    skill_test.withSkillRequests(room, "trigger", {
      askToChoices = function(self, player, params, original)
        if player == p1 and #phases == 0 then
          table.insert(turnStartChoices, table.simpleClone(params.choices))
        end
        return original(self, player, params)
      end,
    }, function()
      GameEvent.Turn:create(TurnData:new(p1, "game_rule")):exec()
    end)
    lu.assertEquals(turnStartChoices, {}, "统领占用清理不应与当先一起弹出发动选择")
    lu.assertFalse(reservedAtExtraPhase, "额外出牌阶段开始前应已清理上一回合的占用")
    lu.assertEquals(phases, {
      Player.Play,
      Player.Start,
      Player.Judge,
      Player.Draw,
      Player.Play,
      Player.Discard,
      Player.Finish,
    }, "当先应在准备阶段前插入额外出牌阶段，原有出牌阶段照常进行")
  end)
end

function Testziqiao_sp_batch01:testShu027LiaohuaTurnStartDoubleRevealHasNoUnexpectedTriggerChoices()
  local LIAOHUA = "ziqiao_heg__shu027"
  local ZHANGXINGCAI = "ziqiao_heg__shu078"
  local room = createFormalRoom {
    [1] = { "ziqiao_heg__han001", "ziqiao_heg__han002" },
    [8] = { LIAOHUA, ZHANGXINGCAI },
  }
  local p1, p8 = room.players[1], room.players[8]
  inRoom(function()
    p1:revealGeneral(false)
    lu.assertEquals(p8.general, "anjiang")
    lu.assertEquals(p8.deputyGeneral, "anjiang")

    local source = Commander.ensureSource(room, "ziqiao_heg__shu002")
    lu.assertTrue(Commander.reserveAbility(room, source, p8))

    local phases, triggerChoices = {}, {}
    local phaseSpy = fk.CreateSkill { name = "#test_sp_liaohua_seat8_phases" }
    phaseSpy:addEffect(fk.EventPhaseStart, {
      global = true,
      can_refresh = function(self, event, target, player, data)
        return target == p8 and player == p8
      end,
      on_refresh = function(self, event, target, player, data)
        table.insert(phases, data.phase)
      end,
    })
    local spyInst = phaseSpy:createSkill()
    Fk.skills[spyInst.name] = spyInst
    room:addSkill(spyInst)

    local origAskToChoices = room.askToChoices
    room.askToChoices = function(self, player, params, ...)
      if player == p8 then
        if params.skill_name == "trigger" or table.contains(params.choices or {}, "ziqiao__skill_shu027_1") then
          table.insert(triggerChoices, {
            skill_name = params.skill_name,
            prompt = params.prompt,
            choices = table.simpleClone(params.choices or {}),
          })
        end
      end
      return origAskToChoices(self, player, params, ...)
    end
    FkTest.cleanNextReplies(p8)
    FkTest.setNextReplies(p8, {
      { "revealMain:::" .. LIAOHUA },
      { "ziqiao_turn_reveal_also_deputy" },
    })
    local ok, err = pcall(function()
      GameEvent.Turn:create(TurnData:new(p8, "game_rule")):exec()
    end)
    FkTest.cleanNextReplies(p8)
    room.askToChoices = origAskToChoices
    if not ok then error(err, 0) end

    lu.assertEquals(p8.general, LIAOHUA)
    lu.assertEquals(p8.deputyGeneral, ZHANGXINGCAI)
    lu.assertEquals(p8:getMark("@!!vanguard"), 1, "回合开始双亮廖化应获得先驱标记")
    lu.assertEquals(p8:getMark("@!!companion"), 1, "廖化与张星彩珠联璧合应获得珠联标记")
    lu.assertEquals(triggerChoices, {}, "8号位廖化回合开始双亮时不应弹出当先与系统规则的选择框")
    lu.assertEquals(phases[1], Player.Play, "双亮当先应立即在准备阶段前插入额外出牌阶段")
    lu.assertEquals(phases[2], Player.Start)
  end)
end

function Testziqiao_sp_batch01:testShu060LifengTunchuWatermarkAndShuliang()
  local room = support.initBlankZiqiaoRoom { "shu", "wei", "wu", "han", "qun", "jin", "wei", "wu" }
  local lifeng, a, b = room.players[1], room.players[2], room.players[3]
  local TUNCHU, SHULIANG = "ziqiao__skill_shu060_1", "ziqiao__skill_shu060_2"
  local PILE = "ziqiao_sp_liang"
  local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"

  local slash, duelCard
  inRoom(function()
    skill_test.installDualGenerals(room, lifeng, {
      main = "ziqiao_heg__shu060", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    -- 给李丰一把装备和一张杀，验证屯储可将装备或手牌置为粮
    slash = give(lifeng, "ziqiao__slash", Card.Spade, 7)
    local equip = room:printCard("ziqiao__crossbow", Card.Club, 1)
    room:moveCardTo(equip, Card.PlayerEquip, lifeng, fk.ReasonPut, "test")

    -- 摸牌阶段发动屯储：摸 4 张并置 2 张为“粮”（含 1 张装备）
    local beforeHand = lifeng:getHandcardNum()
    local pickedPut
    skill_test.withSkillRequests(room, TUNCHU, {
      askToSkillInvoke = function() return true end,
      askToCards = function(_, who, params)
        lu.assertIs(who, lifeng)
        lu.assertTrue(params.include_equip, "屯储允许将装备区牌置为粮")
        lu.assertFalse(params.cancelable, "多摸两张后必须置1至2张粮")
        local hand = who:getCardIds("h")
        local otherHand = table.find(hand, function(id) return id ~= slash.id end)
        pickedPut = { equip.id, otherHand }
        return pickedPut
      end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = lifeng, reason = "game_rule", phase = Player.Draw }):exec()
    end)
    lu.assertEquals(lifeng:getHandcardNum(), beforeHand + 4 - 1)
    lu.assertEquals(#lifeng:getPile(PILE), 2)
    lu.assertTrue(lifeng:prohibitUse(slash), "有粮时不能使用杀")
    lu.assertTrue(lifeng:prohibitUse(Fk:cloneCard("ziqiao__fire__slash")), "转化/虚拟杀也禁止使用")
    local states = Status.forPlayer(lifeng)
    lu.assertEquals(table.find(states, function(s) return s.id == "ziqiao_tunchu_slash_ban" end).value, "")
    lu.assertNil(table.find(states, function(s) return s.id == "slash_count" end))
  end)

  -- 客户端核对：PlayCard 与 AskForUseCard 下杀不可选且显示屯储禁使用；
  -- AskForResponseCard（如决斗打出杀）下杀可选且无禁用提示
  withCardWatermarks(room, function(request, watermark)
    local play = request("PlayCard")
    lu.assertFalse(play:cardValidity(slash.id))
    lu.assertEquals(watermark(slash), "屯储禁使用")

    local use = request("AskForUseCard", "slash")
    lu.assertFalse(use:cardValidity(slash.id))
    lu.assertEquals(watermark(slash), "屯储禁使用")

    local resp = request("AskForResponseCard", "slash")
    lu.assertTrue(resp:cardValidity(slash.id), "单纯打出杀不受屯储限制")
    lu.assertEquals(watermark(slash), "")
  end)

  -- 实际决斗中李丰有粮时仍可打出该杀（清掉随机摸牌，避免手牌含无懈可击干扰回复队列）
  inRoom(function()
    local extras = table.filter(lifeng:getCardIds("h"), function(id) return id ~= slash.id end)
    if #extras > 0 then
      room:moveCardTo(extras, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
    end
    duelCard = give(a, "ziqiao__duel", Card.Club, 1)
    local aHp = a.hp
    FkTest.setNextReplies(lifeng, { FkTest.ReplyCard(slash, {}) })
    FkTest.setNextReplies(a, { "__cancel" })
    room:useCard { from = a, tos = { lifeng }, card = duelCard }
    lu.assertEquals(a.hp, aHp - 1, "李丰有粮时应在决斗中正常打出杀")
    -- 补回一张杀用于后续移空粮后的复检
    slash = give(lifeng, "ziqiao__slash", Card.Heart, 10)
  end)

  -- 他人回合结束发动输粮：甲上限4手牌3可选，乙上限4手牌4不可选，移去2粮令甲摸2至5
  inRoom(function()
    clearCards(a)
    clearCards(b)
    a.maxHp = 4
    b.maxHp = 4
    for i = 1, 3 do give(a, "ziqiao__jink", Card.Spade, i) end
    for i = 1, 4 do give(b, "ziqiao__jink", Card.Club, i) end
    local offeredTargets
    skill_test.withSkillRequests(room, SHULIANG, {
      askToChooseCardsAndPlayers = function(_, who, params)
        lu.assertIs(who, lifeng)
        offeredTargets = params.targets
        return { a }, table.simpleClone(lifeng:getPile(PILE))
      end,
    }, function()
      GameEvent.Turn:create(TurnData:new(a, "game_rule", {})):exec()
    end)
    lu.assertTrue(table.contains(offeredTargets, a), "手牌3<上限4的甲应可选")
    lu.assertFalse(table.contains(offeredTargets, b), "手牌4==上限4的乙不可选")
    lu.assertEquals(a:getHandcardNum(), 5, "移去2粮令甲从3张摸至5张")
    lu.assertEquals(#lifeng:getPile(PILE), 0)
    lu.assertFalse(lifeng:prohibitUse(slash), "移去最后一张粮后恢复使用杀")
    lu.assertNil(table.find(Status.forPlayer(lifeng), function(s) return s.id == "ziqiao_tunchu_slash_ban" end))
  end)

  -- 移空粮后客户端水印消失
  withCardWatermarks(room, function(request, watermark)
    local play = request("PlayCard")
    lu.assertTrue(play:cardValidity(slash.id))
    lu.assertEquals(watermark(slash), "")
  end)
end

function Testziqiao_sp_batch01:testWu041ZumaoYinbingProtectRecoverAndYinghunOrder()
  local room = support.initBlankZiqiaoRoom { "wu", "wei", "shu", "han", "qun", "jin", "wei", "shu" }
  local zumao, ally, enemy = room.players[1], room.players[2], room.players[3]
  local YINBING = "ziqiao__skill_wu041_1"
  local PILE = SP.ZE_PILE
  local function yinbingStatus(who, id)
    for _, item in ipairs(SkillStatus.forPlayer(who, true)) do
      if item.id == id then return item end
    end
  end

  inRoom(function()
    skill_test.installDualGenerals(room, zumao, {
      main = "ziqiao_heg__wu041", deputy = "ziqiao_heg__wu009", kingdom = "wu", hp = 3,
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    room.current = zumao

    -- 1. 结束阶段 3 体力发动引兵：失 2 血至 1 血，置 2 帻并保护甲；双方角色面板均同步公开状态
    skill_test.withSkillRequests(room, YINBING, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function(_, who, params)
        lu.assertIs(who, zumao)
        return { ally }
      end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = zumao, reason = "game_rule", phase = Player.Finish }):exec()
    end)
    lu.assertEquals(zumao.hp, 1)
    lu.assertEquals(#zumao:getPile(PILE), 2)

    local seat1Label = Fk:translate("seat#" .. zumao.seat)
    local seat2Label = Fk:translate("seat#" .. ally.seat)
    local ownerState = yinbingStatus(zumao, SP.ZE_PILE)
    local targetState = yinbingStatus(ally, SP.YINBING_PROTECTED)
    lu.assertNotNil(ownerState, "祖茂身上应以帻标签显示保护状态")
    lu.assertEquals(ownerState.title, "帻")
    lu.assertEquals(ownerState.value, "2")
    lu.assertTrue(ownerState.parameterized)
    lu.assertEquals(ownerState.description, ("〖引兵〗保护%s，剩余2张“帻”。"):format(seat2Label))
    lu.assertNotNil(ownerState.qml)
    lu.assertEquals(ownerState.qml.name, "ViewPile")
    lu.assertItemsEquals(ownerState.qml.prop.ids, zumao:getPile(PILE))
    lu.assertNil(yinbingStatus(zumao, SP.YINBING_PROTECTED))
    lu.assertNotNil(targetState, "被保护角色身上应显示引兵保护状态")
    lu.assertEquals(targetState.title, "引兵保护")
    lu.assertEquals(targetState.value, "")
    lu.assertFalse(targetState.parameterized)
    lu.assertEquals(targetState.description, ("被%s的〖引兵〗保护，剩余2张“帻”。"):format(seat1Label))
    lu.assertNil(yinbingStatus(ally, SP.ZE_PILE))
    lu.assertNil(yinbingStatus(enemy, SP.YINBING_PROTECTED))

    -- 1b. 真实客户端查询与 Mark 变更通知（只读公开状态，接管 ziqiao_sp_ze 去重并保留 ViewPile）
    client_room.run(room, function(clients)
      local client = ZiqiaoClient:new(ClientInstance.client)
      client.players = clients
      local uiNotifies = {}
      function client:notifyUI(cmd) table.insert(uiNotifies, cmd) end
      local savedSelf = Self
      Self = clients[3]
      local ok, err = pcall(function()
        lu.assertTrue(SkillStatus.watches(SP.YINBING_PROTECTED))
        lu.assertTrue(SkillStatus.watches(SP.YINBING_TARGETS))
        local cZumaoStates = client:skillStates(clients[1].id)
        local cAllyStates = client:skillStates(clients[2].id)
        local cOwner = table.find(cZumaoStates, function(s) return s.id == SP.ZE_PILE end)
        local cTarget = table.find(cAllyStates, function(s) return s.id == SP.YINBING_PROTECTED end)
        lu.assertNotNil(cOwner)
        lu.assertEquals(cOwner.title, "帻")
        lu.assertEquals(cOwner.value, "2")
        lu.assertEquals(cOwner.description, ("〖引兵〗保护%s，剩余2张“帻”。"):format(seat2Label))
        lu.assertNotNil(cOwner.qml)
        lu.assertEquals(cOwner.qml.name, "ViewPile")
        lu.assertItemsEquals(cOwner.qml.prop.ids, clients[1]:getPile(PILE))
        lu.assertNotNil(cTarget)
        lu.assertEquals(cTarget.title, "引兵保护")
        lu.assertEquals(cTarget.value, "")
        lu.assertEquals(cTarget.description, ("被%s的〖引兵〗保护，剩余2张“帻”。"):format(seat1Label))
        client:handleSetPlayerMark { clients[2].id, SP.YINBING_PROTECTED, { { holder = clients[1].id, count = 1 } } }
        lu.assertTrue(table.contains(uiNotifies, "ZiqiaoSkillStatusChanged"))
      end)
      Self = savedSelf
      if not ok then error(err, 0) end
    end)

    -- 2. 甲将受一次 2 点伤害 -> 移去 1 张帻防止全部 2 点伤害，双方状态与悬停文案同步更新为剩余 1 张
    local allyHp = ally.hp
    skill_test.withSkillRequests(room, YINBING, {
      askToChooseCard = function(_, who)
        lu.assertIs(who, zumao)
        return zumao:getPile(PILE)[1]
      end,
    }, function()
      room:damage { from = enemy, to = ally, damage = 2 }
    end)
    lu.assertEquals(ally.hp, allyHp, "移去一张帻应防止全部2点伤害")
    lu.assertEquals(#zumao:getPile(PILE), 1)
    lu.assertEquals(yinbingStatus(zumao, SP.ZE_PILE).value, "1")
    lu.assertEquals(yinbingStatus(zumao, SP.ZE_PILE).description, ("〖引兵〗保护%s，剩余1张“帻”。"):format(seat2Label))
    lu.assertEquals(yinbingStatus(ally, SP.YINBING_PROTECTED).title, "引兵保护")
    lu.assertEquals(yinbingStatus(ally, SP.YINBING_PROTECTED).value, "")
    lu.assertEquals(yinbingStatus(ally, SP.YINBING_PROTECTED).description, ("被%s的〖引兵〗保护，剩余1张“帻”。"):format(seat1Label))

    -- 3. 准备阶段：与孙坚英魂同时触发，祖茂可选择先结算英魂（此时已损3血）再结算引兵收回1帻回1血
    local triggerOrderChoices, yinghunLostHp
    local savedChoice = room.askToChoice
    room.askToChoice = function(self, who, params, ...)
      if who == zumao and params and params.skill_name == "trigger" and #params.choices > 1 then
        if not triggerOrderChoices then
          triggerOrderChoices = table.simpleClone(params.choices)
        end
        -- 优先选英魂再结算引兵
        for _, ch in ipairs(params.choices) do
          if tostring(ch):find("ziqiao__skill_wu009_1", 1, true) then return ch end
        end
      end
      return savedChoice(self, who, params, ...)
    end
    local ok, err = pcall(function()
      skill_test.withSkillRequests(room, "#ziqiao__skill_wu009_1_choose", {
        askToUseActiveSkill = function(_, who)
          yinghunLostHp = who:getLostHp()
          return false
        end,
      }, function()
        GameEvent.Phase:create(PhaseData:new { who = zumao, reason = "game_rule", phase = Player.Start }):exec()
      end)
    end)
    room.askToChoice = savedChoice
    if not ok then error(err, 0) end

    lu.assertNotNil(triggerOrderChoices, "引兵与英魂同为准备阶段应允许玩家选结算顺序")
    lu.assertTrue(table.find(triggerOrderChoices, function(ch)
      return tostring(ch):find("ziqiao__skill_wu009_1", 1, true) ~= nil
    end) ~= nil, "排序选项应含英魂")
    lu.assertTrue(table.find(triggerOrderChoices, function(ch)
      return tostring(ch):find("ziqiao__skill_wu041_1", 1, true) ~= nil
    end) ~= nil, "排序选项应含引兵")
    lu.assertEquals(yinghunLostHp, 3, "先结算英魂时引兵尚未回血，已损体力应为3")
    lu.assertEquals(#zumao:getPile(PILE), 0)
    lu.assertEquals(zumao:getHandcardNum(), 1, "准备阶段收回余下1张帻")
    lu.assertEquals(zumao.hp, 2, "收回1张帻并回复1点体力")
    lu.assertNil(yinbingStatus(zumao, SP.ZE_PILE), "准备阶段收帻后清除保护者状态")
    lu.assertNil(yinbingStatus(ally, SP.YINBING_PROTECTED), "准备阶段收帻后清除被保护者状态")

    -- 4. 若帻全部用于防伤耗尽，准备阶段无牌可收也不回血，且双方状态立即清除
    zumao.hp = 3
    skill_test.withSkillRequests(room, YINBING, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return { ally } end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = zumao, reason = "game_rule", phase = Player.Finish }):exec()
    end)
    lu.assertEquals(zumao.hp, 1)
    lu.assertEquals(#zumao:getPile(PILE), 2)
    lu.assertNotNil(yinbingStatus(ally, SP.YINBING_PROTECTED))
    skill_test.withSkillRequests(room, YINBING, {
      askToChooseCard = function(_, who) return who:getPile(PILE)[1] end,
    }, function()
      room:damage { from = enemy, to = ally, damage = 1 }
      room:damage { from = enemy, to = ally, damage = 1 }
    end)
    lu.assertEquals(#zumao:getPile(PILE), 0)
    lu.assertNil(yinbingStatus(zumao, SP.ZE_PILE), "帻耗尽后清除保护者状态")
    lu.assertNil(yinbingStatus(ally, SP.YINBING_PROTECTED), "帻耗尽后清除被保护者状态")
    skill_test.withSkillRequests(room, "ziqiao__skill_wu009_1", {
      askToChoosePlayers = function() return {} end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = zumao, reason = "game_rule", phase = Player.Start }):exec()
    end)
    lu.assertEquals(zumao.hp, 1, "帻耗尽后准备阶段不回血")
  end)
end

function Testziqiao_sp_batch01:testWu041ZumaoYinbingSelfProtectAndDeathClearStatus()
  local room = support.initBlankZiqiaoRoom { "wu", "wei", "shu", "han", "qun", "jin", "wei", "shu" }
  local zumao, ally, other = room.players[1], room.players[2], room.players[3]
  local YINBING = "ziqiao__skill_wu041_1"
  local function yinbingStates(who)
    return table.filter(SkillStatus.forPlayer(who, true), function(item)
      return item.id == SP.YINBING_PROTECTED or item.id == SP.ZE_PILE
    end)
  end

  inRoom(function()
    skill_test.installDualGenerals(room, zumao, {
      main = "ziqiao_heg__wu041", deputy = "ziqiao_test__wu_2", kingdom = "wu", hp = 3,
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    room.current = zumao

    -- 1. 祖茂保护自己时合并显示为单枚「引兵保护 2」并接管 ziqiao_sp_ze（不重复显示帻标签，保留点击查看）
    skill_test.withSkillRequests(room, YINBING, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return { zumao } end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = zumao, reason = "game_rule", phase = Player.Finish }):exec()
    end)
    local selfStates = yinbingStates(zumao)
    lu.assertEquals(#selfStates, 1, "保护自己时只应显示一枚引兵保护标签")
    lu.assertEquals(selfStates[1].id, SP.ZE_PILE)
    lu.assertEquals(selfStates[1].title, "引兵保护")
    lu.assertEquals(selfStates[1].value, "2")
    lu.assertTrue(selfStates[1].parameterized)
    lu.assertEquals(selfStates[1].description, "受" .. Fk:translate("seat#" .. zumao.seat) .. "的〖引兵〗保护，剩余2张“帻”。")
    lu.assertNotNil(selfStates[1].qml)
    lu.assertEquals(selfStates[1].qml.name, "ViewPile")
    lu.assertItemsEquals(selfStates[1].qml.prop.ids, zumao:getPile(SP.ZE_PILE))

    -- 2. 保护目标阵亡时，清除祖茂身上过期的保护目标提示
    room:moveCardTo(zumao:getPile(SP.ZE_PILE), Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, "test")
    lu.assertEquals(yinbingStates(zumao), {})
    zumao.hp = 3
    skill_test.withSkillRequests(room, YINBING, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return { ally } end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = zumao, reason = "game_rule", phase = Player.Finish }):exec()
    end)
    lu.assertEquals(#yinbingStates(zumao), 1)
    lu.assertEquals(#yinbingStates(ally), 1)
    room:killPlayer { who = ally }
    lu.assertEquals(yinbingStates(zumao), {}, "被保护角色阵亡后应清除祖茂的保护目标提示")
    lu.assertEquals(yinbingStates(ally), {})

    -- 3. 祖茂阵亡时，清除被保护角色身上的引兵提示
    room:moveCardTo(zumao:getPile(SP.ZE_PILE), Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, "test")
    zumao.hp = 3
    skill_test.withSkillRequests(room, YINBING, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return { other } end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = zumao, reason = "game_rule", phase = Player.Finish }):exec()
    end)
    lu.assertEquals(#yinbingStates(other), 1)
    room:killPlayer { who = zumao }
    lu.assertEquals(yinbingStates(other), {}, "祖茂阵亡后应清除被保护角色身上的引兵提示")
  end)
end

function Testziqiao_sp_batch01:testWu031ZhuranDanshouCountsLossEventsAcrossAllFourTiers()
  local room = support.initBlankZiqiaoRoom { "wu", "wei", "shu", "han", "qun", "jin", "wei", "shu" }
  local zr, near, far = room.players[1], room.players[2], room.players[4]
  local DANSHOU = "ziqiao__skill_wu031_1"

  local function useDanshouViaClient(cardsToPick, expectedPromptKey)
    local reply, seenPrompt
    client_room.run(room, function(clients)
      local me = clients[1]
      local client = ZiqiaoClient:new(ClientInstance.client)
      client.players, client.alive_players, client.current = clients, clients, me
      client.settings = { gameMode = "ziqiao_heg_mode" }
      function client:notifyUI(cmd, data)
        if cmd == "ReplyToServer" then reply = data end
      end
      local savedClient, savedSelf = ClientInstance, Self
      ClientInstance, Self = client, me
      local ok, err = pcall(function()
        local handler = ziqiaoPlayCardClass():new(me)
        handler:setup()
        lu.assertTrue(handler:skillButtonValidity(DANSHOU))
        handler.change = {}
        handler:selectSkill(DANSHOU, { selected = true })
        seenPrompt = handler.change._prompt
        lu.assertFalse(handler:targetValidity(far.id), "攻击范围外的角色不可选")
        lu.assertTrue(handler:targetValidity(near.id))
        -- 若候选数达到自动选择条件，只保留本用例指定的费用。
        for _, cid in ipairs(table.simpleClone(handler.pendings)) do
          if not table.contains(cardsToPick, cid) then
            handler:update("CardItem", cid, "click", { selected = false })
          end
        end
        for _, cid in ipairs(cardsToPick) do
          if not table.contains(handler.pendings, cid) then
            lu.assertTrue(handler:cardValidity(cid))
            handler:update("CardItem", cid, "click", { selected = true })
          end
        end
        if not table.contains(handler.selected_targets, near.id) then
          handler:update("Photo", near.id, "click", { selected = true })
        end
        lu.assertItemsEquals(handler.pendings, cardsToPick)
        lu.assertEquals(handler.selected_targets, { near.id })
        lu.assertTrue(handler:feasible())
        handler:update("Button", "OK", "click", {})
        handler:_finish()
      end)
      ClientInstance, Self = savedClient, savedSelf
      if not ok then error(err, 0) end
    end)
    if expectedPromptKey then
      lu.assertEquals(seenPrompt, expectedPromptKey)
    end
    return assert(reply)
  end

  -- 场景 A：此前未失牌 -> X=1（弃1并弃甲1张）
  inRoom(function()
    skill_test.installDualGenerals(room, zr, {
      main = "ziqiao_heg__wu031", deputy = "ziqiao_test__wu_2", kingdom = "wu",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    room.current = zr
    zr.phase = Player.Play
    room:setPlayerMark(zr, SP.LOST_COUNT_MARK, 0)
    local c1 = give(zr, "ziqiao__jink", Card.Spade, 2)
    local targetCard = give(near, "ziqiao__jink", Card.Heart, 3)
    local reply = useDanshouViaClient({ c1.id }, "#ziqiao__skill_wu031_1-p1")
    skill_test.withSkillRequests(room, DANSHOU, {
      askToChooseCard = function(_, who)
        lu.assertIs(who, zr)
        return targetCard.id
      end,
    }, function()
      room:handleUseCardReply(zr, reply, nil)
    end)
    lu.assertEquals(near:getHandcardNum(), 0, "X=1 应弃置目标一张牌")
    lu.assertEquals(zr:getMark(SP.LOST_COUNT_MARK), 1, "弃自己1张算1次失牌，弃目标牌不额外加次")
  end)

  -- 场景 B：此前一次失去 3 张牌 -> 仅占 1 次失牌，X=2（弃2，甲交给朱然1张）
  inRoom(function()
    clearCards(zr)
    clearCards(near)
    room:setPlayerMark(zr, SP.LOST_COUNT_MARK, 0)
    local b1 = give(zr, "ziqiao__jink", Card.Spade, 1)
    local b2 = give(zr, "ziqiao__jink", Card.Spade, 2)
    local b3 = give(zr, "ziqiao__jink", Card.Spade, 3)
    room:throwCard({ b1.id, b2.id, b3.id }, "test", zr, zr)
    lu.assertEquals(zr:getMark(SP.LOST_COUNT_MARK), 1, "一次同时失去3张只计1次")

    local p1 = give(zr, "ziqiao__jink", Card.Club, 4)
    local p2 = give(zr, "ziqiao__jink", Card.Club, 5)
    local gift = give(near, "ziqiao__peach", Card.Heart, 6)
    local reply = useDanshouViaClient({ p1.id, p2.id }, "#ziqiao__skill_wu031_1-p2")
    skill_test.withSkillRequests(room, DANSHOU, {
      askToCards = function(_, who)
        lu.assertIs(who, near)
        return { gift.id }
      end,
    }, function()
      room:handleUseCardReply(zr, reply, nil)
    end)
    lu.assertTrue(table.contains(zr:getCardIds("h"), gift.id), "X=2 应由目标交出一张牌给朱然")
    lu.assertEquals(near:getHandcardNum(), 0)
    lu.assertEquals(zr:getMark(SP.LOST_COUNT_MARK), 2)

    -- 场景 C：已失牌 2 次 -> X=3（弃3对甲造成1点伤害）
    local t1 = give(zr, "ziqiao__jink", Card.Diamond, 1)
    local t2 = give(zr, "ziqiao__jink", Card.Diamond, 2)
    local t3 = give(zr, "ziqiao__jink", Card.Diamond, 3)
    local hpBefore = near.hp
    local reply3 = useDanshouViaClient({ t1.id, t2.id, t3.id }, "#ziqiao__skill_wu031_1-p3")
    room:handleUseCardReply(zr, reply3, nil)
    lu.assertEquals(near.hp, hpBefore - 1, "X=3 应对目标造成1点伤害")
    lu.assertEquals(zr:getMark(SP.LOST_COUNT_MARK), 3)

    -- 场景 D：已失牌 3 次 -> X=4（弃4，双方各摸2张）
    local f1 = give(zr, "ziqiao__jink", Card.Heart, 1)
    local f2 = give(zr, "ziqiao__jink", Card.Heart, 2)
    local f3 = give(zr, "ziqiao__jink", Card.Heart, 3)
    local f4 = give(zr, "ziqiao__jink", Card.Heart, 4)
    local zrBefore = zr:getHandcardNum() - 4
    local nearBefore = near:getHandcardNum()
    local reply4 = useDanshouViaClient({ f1.id, f2.id, f3.id, f4.id }, "#ziqiao__skill_wu031_1-p4:::4")
    room:handleUseCardReply(zr, reply4, nil)
    lu.assertEquals(zr:getHandcardNum(), zrBefore + 2, "X=4 朱然摸2张")
    lu.assertEquals(near:getHandcardNum(), nearBefore + 2, "X=4 目标摸2张")
    lu.assertEquals(zr:getMark(SP.LOST_COUNT_MARK), 4)
  end)
end

return { name = "ziqiao_sp_batch01" }
