-- SP 第 05 批定向回归：统领、翼从和装备区（7 将，11 项牌面技能，3 条统领来源，1 项新翼从）。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
local LtkUI = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Retinues = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local PromptSkip = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prompt_skip"
local SkillPrelight = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_prelight"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local function inRoom(fn)
  local ok, result
  FkTest.runInRoom(function()
    ok, result = pcall(fn)
  end)
  if not ok then error(result, 0) end
  return result
end

local function clearCards(player)
  local ids = player:getCardIds("hej")
  if #ids > 0 then
    FkTest.room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
  end
end

local function give(player, name, suit, number)
  local card = FkTest.room:printCard(name, suit or Card.Spade, number or 7)
  FkTest.room:obtainCard(player, card, false, fk.ReasonJustMove)
  return card
end

local function equip(player, name, suit, number)
  local card = FkTest.room:printCard(name, suit or Card.Spade, number or 2)
  FkTest.room:moveCardIntoEquip(player, card.id, "test", true)
  return card
end

local function statusEntry(player, id)
  for _, item in ipairs(SkillStatus.forPlayer(player, true)) do
    if item.id == id then return item end
  end
  return nil
end

local function killSeatsFrom(room, firstDeadSeat)
  for i = firstDeadSeat, #room.players do
    room:killPlayer { who = room.players[i] }
  end
end

local function pickPlayers(ids)
  return { card = { skill = "choose_players_skill", subcards = {} }, targets = ids }
end

local function pickHand(ids)
  return { card = { skill = "choose_cards_skill", subcards = ids }, targets = {} }
end

local function installSeat(room, player, main, deputy, kingdom)
  skill_test.installDualGenerals(room, player, {
    main = main,
    deputy = deputy,
    kingdom = kingdom,
  })
end

local function useActive(room, player, skillName, tos, cards, interaction, params)
  local targetIds = {}
  for _, t in ipairs(tos or {}) do table.insert(targetIds, t.id) end
  return room:handleUseCardReply(player, {
    card = { skill = skillName, subcards = cards or {} },
    targets = targetIds,
    interaction_data = interaction,
  }, params)
end

local function withCardWatermarks(server, targetIndex, fn)
  client_room.run(server, function(players, clientRoom)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    function client:notifyUI() end
    local savedSelf, savedClient, savedRoom = Self, ClientInstance, RoomInstance
    Self, ClientInstance, RoomInstance = players[targetIndex], client, nil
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

Testziqiao_sp_batch05 = {
  tearDown = function()
    Fk.currentResponsePattern = nil
    if FkTest.room then support.clearRoom() end
  end,
}

function Testziqiao_sp_batch05:testBatch05MetadataCompanionsAndCommanders()
  local codes = { "qun022b", "shu067", "qun209", "qun047", "wu037", "shu018a", "qun058" }
  for _, code in ipairs(codes) do
    local g = assert(Fk.generals["ziqiao_heg__" .. code], "missing " .. code)
    lu.assertEquals(g.package.name, "ziqiao_sp")
  end
  lu.assertEquals(Fk.generals.ziqiao_heg__qun058.gender, General.Female)
  lu.assertEquals(Fk.generals.ziqiao_heg__qun047.hp, 5)
  lu.assertTrue(Fk.generals.ziqiao_heg__qun022b:isCompanionWith(Fk.generals.ziqiao_heg__qun022a))
  lu.assertTrue(Fk.generals.ziqiao_heg__shu018a:isCompanionWith(Fk.generals.ziqiao_heg__shu004))
  lu.assertFalse(Fk.generals.ziqiao_heg__shu067:isCompanionWith(Fk.generals.ziqiao_heg__shu005))

  -- 新翼从白毦兵登记与标签
  local baier = assert(Fk.generals.ziqiao_heg__retinue_baierbing)
  lu.assertTrue(baier.hidden)
  lu.assertTrue(Commander.isRetinue("ziqiao_heg__retinue_baierbing"))

  -- 三条统领来源
  lu.assertEquals(Commander.commanders.ziqiao_heg__qun022b.card, "ziqiao__fire_attack")
  lu.assertEquals(Commander.commanders.ziqiao_heg__qun022b.retinues, { "ziqiao_heg__retinue_feixiongjun" })
  lu.assertEquals(Commander.commanders.ziqiao_heg__shu067.cards, { "ziqiao__slash", "ziqiao__jink" })
  lu.assertEquals(Commander.commanders.ziqiao_heg__shu067.retinues, { "ziqiao_heg__retinue_baierbing" })
  lu.assertEquals(Commander.commanders.ziqiao_heg__qun209.card, "ziqiao__lure_tiger")
  lu.assertEquals(Commander.commanders.ziqiao_heg__qun209.retinues, { "ziqiao_heg__retinue_xiangbing" })

  -- 木鹿大王、兀突骨的客将珠联：蜀被禁时孟获以客将群与二人珠联；蜀可用时不珠联。
  local room = support.initBlankZiqiaoRoom { "wei", "wu", "qun", "han", "wei", "wu", "qun", "han" }
  inRoom(function()
    lu.assertStrContains(Fk:getDescription("ziqiao__retinue_skill_baierbing", nil, room.players[1]), "〔翼从〕")
    room:setBanner("all_kingdoms", { "wei", "wu", "qun", "han" })
    Guest.store(room, {})
    lu.assertTrue(Fk.generals.ziqiao_heg__qun209:isCompanionWith(Fk.generals.ziqiao_heg__shu014))
    lu.assertTrue(Fk.generals.ziqiao_heg__qun047:isCompanionWith(Fk.generals.ziqiao_heg__shu014))

    room:setBanner("all_kingdoms", { "shu", "qun", "wei", "wu" })
    Guest.store(room, {})
    lu.assertFalse(Fk.generals.ziqiao_heg__qun209:isCompanionWith(Fk.generals.ziqiao_heg__shu014))
    lu.assertFalse(Fk.generals.ziqiao_heg__qun047:isCompanionWith(Fk.generals.ziqiao_heg__shu014))
  end)
end

function Testziqiao_sp_batch05:testQun022bGuofanXiongsuanSidaoAndFeixiong()
  local room = support.initBlankZiqiaoRoom { "qun", "qun", "wei", "wu", "han", "shu", "jin", "wei" }
  local gf, ally, a, b = table.unpack(room.players, 1, 4)

  inRoom(function()
    killSeatsFrom(room, 5)
    installSeat(room, gf, "ziqiao_heg__qun022b", "ziqiao_test__qun_1", "qun")
    installSeat(room, ally, "ziqiao_heg__wu015b", "ziqiao_heg__shu050", "qun")
    installSeat(room, a, "ziqiao_heg__wei001", "ziqiao_heg__wei002", "wei")
    installSeat(room, b, "ziqiao_heg__wu001", "ziqiao_heg__wu002", "wu")

    -- 1. 〖凶算〗以自己为目标：弃 1 手牌受伤摸 3，回合结束复原自己的〖凶算〗。
    clearCards(gf)
    clearCards(a)
    clearCards(b)
    local costCard = give(gf, "ziqiao__slash", Card.Spade, 6)
    local hp0 = gf.hp
    local turn = GameEvent.Turn:create(TurnData:new(gf, "game_rule", { Player.Play }))
    FkTest.setNextReplies(gf, {
      {
        card = { skill = "ziqiao__skill_qun022a_1", subcards = { costCard.id } },
        targets = { gf.id },
      },
      "",
    })
    turn:exec()
    lu.assertEquals(gf.hp, hp0 - 1)
    lu.assertEquals(gf:getHandcardNum(), 3)
    lu.assertEquals(gf:usedSkillTimes("ziqiao__skill_qun022a_1", Player.HistoryGame), 0)

    -- 2. 〖伺盗〗：对距离 2 的甲连续使用两张红牌（含多目标），触发无视距离转化【顺手牵羊】。
    clearCards(gf)
    clearCards(a)
    clearCards(b)
    lu.assertEquals(gf:distanceTo(a), 2)
    local r1 = give(gf, "ziqiao__dismantlement", Card.Heart, 3)
    local r2 = give(gf, "ziqiao__iron_chain", Card.Diamond, 4)
    local handForSnatch = give(gf, "ziqiao__peach", Card.Heart, 7)
    local aCard1 = give(a, "ziqiao__slash", Card.Spade, 9)
    local aCard2 = give(a, "ziqiao__jink", Card.Diamond, 2)
    local aCard3 = give(a, "ziqiao__peach", Card.Club, 5)
    give(b, "ziqiao__slash", Card.Club, 8)
    local turn2 = GameEvent.Turn:create(TurnData:new(gf, "game_rule", { Player.Play }))
    FkTest.setNextReplies(gf, {
      { card = r1.id, targets = { a.id } },
      aCard1.id,
      { card = r2.id, targets = { a.id, b.id } },
      pickHand({ handForSnatch.id }),
      aCard2.id,
      "",
    })
    turn2:exec()
    lu.assertTrue(table.contains(gf:getCardIds("h"), aCard2.id))
    lu.assertTrue(table.contains(a:getCardIds("h"), aCard3.id))

    -- 对照组：红 -> 仅对乙黑 -> 红 不连续，不触发〖伺盗〗。
    clearCards(gf)
    clearCards(a)
    clearCards(b)
    local rr1 = give(gf, "ziqiao__dismantlement", Card.Heart, 3)
    local blk = give(gf, "ziqiao__dismantlement", Card.Spade, 4)
    local rr2 = give(gf, "ziqiao__dismantlement", Card.Diamond, 5)
    local extra = give(gf, "ziqiao__peach", Card.Heart, 6)
    local a1 = give(a, "ziqiao__slash", Card.Spade, 2)
    local a2 = give(a, "ziqiao__slash", Card.Spade, 3)
    local a3 = give(a, "ziqiao__slash", Card.Spade, 4)
    local b1 = give(b, "ziqiao__slash", Card.Club, 2)
    give(b, "ziqiao__slash", Card.Club, 3)
    local turn3 = GameEvent.Turn:create(TurnData:new(gf, "game_rule", { Player.Play }))
    FkTest.setNextReplies(gf, {
      { card = rr1.id, targets = { a.id } },
      a1.id,
      { card = blk.id, targets = { b.id } },
      b1.id,
      { card = rr2.id, targets = { a.id } },
      a2.id,
      "",
    })
    turn3:exec()
    lu.assertTrue(table.contains(a:getCardIds("h"), a3.id))
    lu.assertTrue(table.contains(gf:getCardIds("h"), extra.id))

    -- 3. 统领火攻（移除副将李傕为代价）+ 飞熊军两张无色虚拟牌触发〖伺盗〗。
    installSeat(room, gf, "ziqiao_heg__qun022b", "ziqiao_heg__qun022a", "qun")
    clearCards(gf)
    clearCards(a)
    clearCards(b)
    room:setPlayerProperty(gf, "hp", 3)
    room:setPlayerProperty(a, "hp", 3)
    Commander.onPublicGeneralsChanged(room, gf)
    local aShow = give(a, "ziqiao__slash", Card.Spade, 10)
    local aLoot = give(a, "ziqiao__jink", Card.Diamond, 10)
    give(a, "ziqiao__peach", Card.Heart, 9)
    local handSidao = give(gf, "ziqiao__peach", Card.Heart, 8)
    local turn4 = GameEvent.Turn:create(TurnData:new(gf, "game_rule", { Player.Play }))
    FkTest.setNextReplies(a, {
      pickHand({ aShow.id }), -- 火攻展示
      "", -- 飞熊军杀不闪
    })
    FkTest.setNextReplies(gf, {
      {
        card = { skill = Commander.ABILITY_SKILL, subcards = {} },
        targets = { a.id },
        interaction_data = "ziqiao_heg__qun022b",
      },
      "", -- 火攻不弃牌
      {
        card = { skill = "ziqiao__retinue_skill_feixiongjun", subcards = {} },
        targets = { a.id },
      },
      aShow.id, -- 飞熊军顺手牵羊取 aShow
      pickHand({ handSidao.id }), -- 伺盗转化顺手
      aLoot.id, -- 伺盗顺走 aLoot
      "",
    })
    turn4:exec()
    lu.assertEquals(gf.deputyGeneral, "ziqiao_heg__retinue_feixiongjun")
    lu.assertTrue(table.contains(gf:getCardIds("h"), aShow.id))
    lu.assertTrue(table.contains(gf:getCardIds("h"), aLoot.id))
  end)
end

function Testziqiao_sp_batch05:testShu067ChendaoWanglieCommanderAndBaierbing()
  local room = support.initBlankZiqiaoRoom { "shu", "shu", "wei", "wu", "han", "qun", "jin", "wei" }
  local cd, ally, e1, e2 = table.unpack(room.players, 1, 4)

  inRoom(function()
    killSeatsFrom(room, 5)
    installSeat(room, cd, "ziqiao_heg__shu067", "ziqiao_heg__shu004", "shu")
    installSeat(room, ally, "ziqiao_heg__shu001", "ziqiao_heg__shu003", "shu")
    installSeat(room, e1, "ziqiao_heg__wei001", "ziqiao_heg__wei002", "wei")
    installSeat(room, e2, "ziqiao_heg__wu001", "ziqiao_heg__wu002", "wu")

    -- 1. 〖往烈〗第一张牌无距离限制 + 第二段不可响应 + 状态与封手牌
    clearCards(cd)
    clearCards(e1)
    clearCards(e2)
    lu.assertEquals(cd:distanceTo(e1), 2)
    local snatch = give(cd, "ziqiao__snatch", Card.Spade, 3)
    local slash = give(cd, "ziqiao__slash", Card.Heart, 9)
    -- 压入确定牌到牌堆顶，避免【无中生有】随机摸到【无懈可击】干扰测试回复队列
    for i = 1, 4 do
      local filler = room:printCard("ziqiao__peach", Card.Heart, i)
      table.insert(room.draw_pile, 1, filler.id)
    end
    local ex = give(cd, "ex_nihilo", Card.Heart, 7)
    local e1Card = give(e1, "ziqiao__jink", Card.Diamond, 5)
    local e2Jink = give(e2, "ziqiao__jink", Card.Diamond, 6)
    local e2Hp = e2.hp
    local stateDuring, peachCard, entriesInPlay
    local checkedPlay = false

    local turn = GameEvent.Turn:create(TurnData:new(cd, "game_rule", { Player.Play }))
    Commander.onPublicGeneralsChanged(room, cd)
    FkTest.setNextReplies(cd, {
      { card = snatch.id, targets = { e1.id } },
      e1Card.id,
      { card = slash.id, targets = { e2.id } },
      "1", -- 发动往烈第二段
      "",
    })
    local origFinish = room.logic.trigger
    room.logic.trigger = function(self, ev, target, data, refreshOnly)
      local r1, r2 = origFinish(self, ev, target, data, refreshOnly)
      if ev == fk.CardUseFinished and not refreshOnly and target == cd and data.card == snatch then
        -- 出杀前：play 窗口陈到统领仅提供“杀”
        entriesInPlay = Commander.availableSourceEntries(cd, "play")
      end
      if ev == fk.CardUseFinished and not refreshOnly and target == cd and data.card == slash and not checkedPlay then
        checkedPlay = true
        stateDuring = statusEntry(cd, SP.WANGLIE_BAN_MARK)
        peachCard = give(cd, "ziqiao__peach", Card.Heart, 4)
        lu.assertTrue(cd:prohibitUse(ex))
        lu.assertTrue(cd:prohibitUse(peachCard))
      end
      return r1, r2
    end
    local ok, err = pcall(function() turn:exec() end)
    room.logic.trigger = origFinish
    if not ok then error(err, 0) end

    lu.assertTrue(table.contains(cd:getCardIds("h"), e1Card.id))
    lu.assertEquals(e2.hp, e2Hp - 1)
    lu.assertTrue(table.contains(e2:getCardIds("h"), e2Jink.id))
    lu.assertNotNil(stateDuring)
    lu.assertEquals(stateDuring.title, "往烈")
    lu.assertEquals(stateDuring.value, "")
    lu.assertEquals(#entriesInPlay, 1)
    lu.assertEquals(entriesInPlay[1].key, "ziqiao_heg__shu067|ziqiao__slash")
    -- 阶段结束后提示与限制均消失
    lu.assertNil(statusEntry(cd, SP.WANGLIE_BAN_MARK))
    lu.assertFalse(cd:prohibitUse(ex))

    -- 校验客户端牌面禁使用水印（模拟处于出牌阶段且有往烈标记）
    room:setPlayerMark(cd, SP.WANGLIE_BAN_MARK, 1)
    cd.phase = Player.Play
    withCardWatermarks(room, 1, function(request, watermark)
      request("PlayCard")
      lu.assertEquals(watermark(ex), "往烈禁使用")
      lu.assertEquals(watermark(peachCard), "往烈禁使用")
    end)
    room:setPlayerMark(cd, SP.WANGLIE_BAN_MARK, 0)

    -- 2. 陈到统领【闪】走真实响应请求；【决斗】纯打出窗口不开放
    clearCards(ally)
    clearCards(e1)
    Commander.onPublicGeneralsChanged(room, cd)
    local hpBefore = ally.hp
    local atkSlash = give(e1, "ziqiao__slash", Card.Spade, 10)
    FkTest.setNextReplies(ally, {
      {
        card = { skill = Commander.ABILITY_SKILL, subcards = {} },
        targets = {},
        interaction_data = "ziqiao_heg__shu067|ziqiao__jink",
      },
      "deputyGeneral",
    })
    room:useCard { from = e1, tos = { ally }, card = atkSlash }
    lu.assertEquals(ally.hp, hpBefore)
    lu.assertTrue(ally.general == "ziqiao_heg__retinue_baierbing" or ally.deputyGeneral == "ziqiao_heg__retinue_baierbing")
    lu.assertTrue(ally:hasSkill("ziqiao__retinue_skill_baierbing"))

    Fk.currentResponsePattern = "slash"
    local ability = Fk.skills[Commander.ABILITY_SKILL]
    lu.assertFalse(ability:enabledAtResponse(cd, true))
    Fk.currentResponsePattern = nil

    -- 3. 白毦兵：2 个白毦兵以【过河拆桥】当【杀】造伤 -> 视为用【过河拆桥】选 3 个目标；未造伤则不触发。
    clearCards(ally)
    clearCards(cd)
    clearCards(e1)
    clearCards(e2)
    Retinues.grant(ally, {
      general = "ziqiao_heg__retinue_baierbing",
      skill = "ziqiao__retinue_skill_baierbing",
      origin = "granted",
    })
    give(cd, "ziqiao__slash", Card.Spade, 2)
    give(cd, "ziqiao__peach", Card.Heart, 2)
    give(e1, "ziqiao__slash", Card.Spade, 3)
    give(e1, "ziqiao__peach", Card.Heart, 3)
    give(e2, "ziqiao__slash", Card.Spade, 4)
    give(e2, "ziqiao__peach", Card.Heart, 4)
    local dism = give(ally, "ziqiao__dismantlement", Card.Club, 5)
    local e1Hp = e1.hp
    local turnB = GameEvent.Turn:create(TurnData:new(ally, "game_rule", { Player.Play }))
    FkTest.setNextReplies(e1, { "" })
    FkTest.setNextReplies(ally, {
      {
        card = { skill = "ziqiao__retinue_skill_baierbing", subcards = { dism.id } },
        targets = { e1.id },
      },
      {
        card = { skill = "virtual_viewas", subcards = {} },
        targets = { cd.id, e1.id, e2.id },
        interaction_data = "ziqiao__dismantlement",
      },
      -- 按实际结算顺序，从每个当前目标的暗手牌中各选一张。
      -- -1 是原生选牌回包的随机手牌选项，不预设三个目标的结算顺序。
      -1, -1, -1,
      "",
    })
    turnB:exec()
    lu.assertEquals(e1.hp, e1Hp - 1)
    lu.assertEquals(cd:getHandcardNum(), 1)
    lu.assertEquals(e1:getHandcardNum(), 1)
    lu.assertEquals(e2:getHandcardNum(), 1)

    -- 对照组：杀被闪抵消未造伤，不再触发原锦囊
    local e1CardKeep = give(e1, "ziqiao__peach", Card.Heart, 9)
    local e1Jink = give(e1, "ziqiao__jink", Card.Diamond, 7)
    local dism2 = give(ally, "ziqiao__dismantlement", Card.Club, 6)
    local turnB2 = GameEvent.Turn:create(TurnData:new(ally, "game_rule", { Player.Play }))
    FkTest.setNextReplies(e1, { { card = e1Jink.id, targets = {} } })
    FkTest.setNextReplies(ally, {
      {
        card = { skill = "ziqiao__retinue_skill_baierbing", subcards = { dism2.id } },
        targets = { e1.id },
      },
      "",
    })
    turnB2:exec()
    lu.assertTrue(table.contains(e1:getCardIds("h"), e1CardKeep.id))
  end)
end

function Testziqiao_sp_batch05:testShu067ChendaoWangliePromptSkipResumePrivacyAndCleanup()
  local room = support.initBlankZiqiaoRoom { "shu", "shu", "wei", "wu", "han", "qun", "jin", "wei" }
  local cd, ally, e1, e2 = table.unpack(room.players, 1, 4)
  local WANGLIE = "ziqiao__skill_shu067_1"
  local SKIP_MARK = PromptSkip.markName(WANGLIE)

  inRoom(function()
    killSeatsFrom(room, 5)
    installSeat(room, cd, "ziqiao_heg__shu067", "ziqiao_test__shu_2", "shu")
    installSeat(room, ally, "ziqiao_test__shu_1", "ziqiao_test__shu_2", "shu")
    installSeat(room, e1, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
    installSeat(room, e2, "ziqiao_test__wu_1", "ziqiao_test__wu_2", "wu")

    -- 〖往烈〗保持纯粹触发技（不污染技能栏主动按钮），暗置仍可走原生预亮
    lu.assertTrue(Fk.skills[WANGLIE]:isInstanceOf(TriggerSkill))
    lu.assertTrue(SkillPrelight.canPrelight(WANGLIE))

    -- 1. 首次出牌询问时点「不再询问」→ 同阶段后续两张锦囊零弹窗 → 私密标签与快照隔离 →
    --    在「交互设置」取消勾选后静默恢复（零发动次数）→ 最后一张【杀】正常弹窗并强命
    clearCards(cd)
    clearCards(e1)
    clearCards(e2)
    -- 压入确定牌到牌堆顶，避免【无中生有】随机摸到【无懈可击】干扰测试回复队列
    for i = 1, 4 do
      local filler = room:printCard("ziqiao__peach", Card.Heart, i)
      table.insert(room.draw_pile, 1, filler.id)
    end
    local ex = give(cd, "ex_nihilo", Card.Heart, 7)
    local snatch = give(cd, "ziqiao__snatch", Card.Spade, 3)
    local dism = give(cd, "ziqiao__dismantlement", Card.Club, 4)
    local slash = give(cd, "ziqiao__slash", Card.Heart, 9)
    local e1Keep = give(e1, "ziqiao__jink", Card.Diamond, 5)
    local e1Jink = give(e1, "ziqiao__jink", Card.Diamond, 6)
    local e2Card = give(e2, "ziqiao__peach", Card.Heart, 8)
    local e1Hp = e1.hp

    local function invokeWanglieWithWait(target, controller, onWait)
      local conn = controller._splayer
      local origWait = conn.waitForReply
      local called = false
      conn.waitForReply = function(self, timeout)
        called = true
        return onWait(self, timeout)
      end
      local okCall, resOrErr = pcall(function()
        return room:askToSkillInvoke(target, { skill_name = WANGLIE })
      end)
      conn.waitForReply = origWait
      if not okCall then error(resOrErr, 0) end
      return resOrErr, called
    end

    local askCount = 0
    local callbacks = room.client_callbacks or room.callbacks
    local firstOffer, ownResumeBadge, otherSawBadge, ownSnapshotMark, otherSnapshotMark
    local usedTimesAfterResume

    local origAsk = room.askToSkillInvoke
    room.askToSkillInvoke = function(self, who, params, ...)
      if who == cd and params and params.skill_name == WANGLIE then
        local conn = cd._splayer
        local origWait = conn.waitForReply
        conn.waitForReply = function(s, timeout)
          askCount = askCount + 1
          if askCount == 1 then
            firstOffer = PromptSkip.matchInvoke(cd, params.skill_name, params.prompt)
            -- 模拟点击底部「不再询问」按钮：在真实活跃询问中先发 PushRequest 再取消本次询问
            lu.assertTrue(callbacks[PromptSkip.COMMAND](room, cd.id, {
              tostring(cd.id), PromptSkip.COMMAND, WANGLIE, "true",
            }))
            ownResumeBadge = table.find(SkillStatus.forPlayer(cd, true), function(st) return st.id == PromptSkip.SETTINGS end)
            otherSawBadge = table.find(SkillStatus.forPlayer(cd, false), function(st) return st.id == PromptSkip.SETTINGS end)
            local snapSelf = room:serialize(cd)
            local snapOther = room:serialize(e1)
            ownSnapshotMark = cbor.decode(snapSelf.players[cd.id].mark)[SKIP_MARK]
            otherSnapshotMark = cbor.decode(snapOther.players[cd.id].mark)[SKIP_MARK]
            return cbor.encode("")
          end
          return cbor.encode("1")
        end
        local okAsk, resAsk = pcall(origAsk, self, who, params, ...)
        conn.waitForReply = origWait
        if not okAsk then error(resAsk, 0) end
        return resAsk
      end
      return origAsk(self, who, params, ...)
    end

    local origTrigger = room.logic.trigger
    room.logic.trigger = function(self, ev, target, data, refreshOnly)
      local r1, r2 = origTrigger(self, ev, target, data, refreshOnly)
      if ev == fk.CardUseFinished and not refreshOnly and target == cd and data.card == dism then
        -- 过河拆桥结算后：此时已静默跳过顺手与拆桥，模拟在「交互设置」中取消勾选
        lu.assertEquals(askCount, 1, "静音期间顺手与拆桥不得再弹出往烈询问")
        callbacks[PromptSkip.COMMAND](room, cd.id, { tostring(cd.id), PromptSkip.COMMAND, WANGLIE, "false" })
        usedTimesAfterResume = cd:usedSkillTimes(WANGLIE, Player.HistoryPhase)
      end
      return r1, r2
    end

    local turn1 = GameEvent.Turn:create(TurnData:new(cd, "game_rule", { Player.Play }))
    FkTest.setNextReplies(cd, {
      { card = ex.id, targets = {} },
      { card = snatch.id, targets = { e1.id } },
      e1Keep.id,
      { card = dism.id, targets = { e2.id } },
      { card = slash.id, targets = { e1.id } },
      "",
    })
    local ok, err = pcall(function() turn1:exec() end)
    room.askToSkillInvoke = origAsk
    room.logic.trigger = origTrigger
    if not ok then error(err, 0) end

    lu.assertNotNil(firstOffer)
    lu.assertEquals(firstOffer.id, WANGLIE)
    lu.assertEquals(firstOffer.label, "不再询问")
    lu.assertNotNil(ownResumeBadge, "静音后仅本人头像应显示交互设置")
    lu.assertEquals(ownResumeBadge.title, "交互设置")
    lu.assertEquals(ownResumeBadge.value, "")
    lu.assertEquals(ownResumeBadge.action, PromptSkip.SETTINGS)
    lu.assertEquals(ownResumeBadge.options, { { id = WANGLIE, label = "往烈 · 不再询问" } })
    lu.assertNil(otherSawBadge, "其他视角不得看到本人的跳过状态标签")
    lu.assertEquals(ownSnapshotMark, 1, "本人重连快照应保留跳过偏好")
    lu.assertNil(otherSnapshotMark, "其他玩家的重连快照不得泄露跳过偏好")
    lu.assertEquals(usedTimesAfterResume, 0, "静默切换跳过与恢复不得计入发动次数")
    lu.assertEquals(askCount, 2, "整阶段仅首次与恢复后最终一杀各询问一次")
    lu.assertEquals(e1.hp, e1Hp - 1, "恢复后最终一杀应强命造成伤害")
    lu.assertTrue(table.contains(e1:getCardIds("h"), e1Jink.id), "往烈强命时目标手牌闪不可响应")
    lu.assertFalse(table.contains(e2:getCardIds("h"), e2Card.id))
    lu.assertFalse(PromptSkip.isStoredSkipped(cd, WANGLIE))

    -- 2. 从技能栏提前关闭，跨阶段和回合保留。普通询问通道仍拒绝迟到点击。
    local function button(sender, target, value, skillName)
      return callbacks[PromptSkip.BUTTON_COMMAND](room, sender.id, {
        tostring(sender.id), PromptSkip.BUTTON_COMMAND, skillName or WANGLIE, value, tostring(target.id),
      })
    end
    lu.assertFalse(button(e1, cd, "true"))
    lu.assertFalse(button(cd, cd, "true", "yinyangfish_skill&"))
    lu.assertFalse(button(ally, ally, "true"))
    room:handleAddLoseSkills(ally, WANGLIE, nil, false, true)
    lu.assertTrue(button(ally, ally, "true"), "直接获得的触发技也可切换")
    room:handleAddLoseSkills(ally, "-" .. WANGLIE, nil, false)
    lu.assertFalse(PromptSkip.isStoredSkipped(ally, WANGLIE))
    lu.assertFalse(button(ally, ally, "true"))
    lu.assertTrue(button(cd, cd, "true"))
    lu.assertTrue(PromptSkip.skillButtons(cd)[WANGLIE])
    for i = 1, 2 do
      local filler = room:printCard("ziqiao__peach", Card.Diamond, i)
      table.insert(room.draw_pile, 1, filler.id)
    end
    local ex2 = give(cd, "ex_nihilo", Card.Spade, 8)
    local askCount2 = 0
    local origAsk2 = room.askToSkillInvoke
    room.askToSkillInvoke = function(self, who, params, ...)
      if who == cd and params.skill_name == WANGLIE then askCount2 = askCount2 + 1 end
      return origAsk2(self, who, params, ...)
    end
    local turn2 = GameEvent.Turn:create(TurnData:new(cd, "game_rule", { Player.Play, Player.Discard }))
    FkTest.setNextReplies(cd, {
      { card = ex2.id, targets = {} },
      "",
    })
    local ok2, err2 = pcall(function() turn2:exec() end)
    room.askToSkillInvoke = origAsk2
    if not ok2 then error(err2, 0) end
    lu.assertEquals(askCount2, 0)
    lu.assertFalse(table.contains(cd:getCardIds("h"), ex2.id))
    lu.assertTrue(PromptSkip.isStoredSkipped(cd, WANGLIE), "跨回合保留往烈偏好")
    lu.assertTrue(button(cd, cd, "false"))
    lu.assertFalse(PromptSkip.skillButtons(cd)[WANGLIE])
    cd.phase = Player.Discard
    lu.assertFalse(PromptSkip.handlePushRequest(room, cd.id, { tostring(cd.id), PromptSkip.COMMAND, WANGLIE, "true" }))
    lu.assertFalse(PromptSkip.isStoredSkipped(cd, WANGLIE))

    -- 2b. 询问关闭后，同出牌阶段内收到迟到的跳过点击必须拒收、标记保持为空，后续用牌照常弹出往烈询问
    clearCards(cd)
    clearCards(e1)
    for i = 1, 2 do
      local filler = room:printCard("ziqiao__peach", Card.Club, i)
      table.insert(room.draw_pile, 1, filler.id)
    end
    local lateEx = give(cd, "ex_nihilo", Card.Diamond, 7)
    local lateSlash = give(cd, "ziqiao__slash", Card.Club, 9)
    local lateJink = give(e1, "ziqiao__jink", Card.Heart, 4)
    local e1HpLate = e1.hp
    local lateAskCount = 0
    local lateWithTargetRejected, lateAutoTargetRejected, markEmptyAfterLateClick
    local origAskLate = room.askToSkillInvoke
    room.askToSkillInvoke = function(self, who, params, ...)
      if who == cd and params and params.skill_name == WANGLIE then
        local conn = cd._splayer
        local origWait = conn.waitForReply
        local currentCount
        conn.waitForReply = function(s, timeout)
          lateAskCount = lateAskCount + 1
          currentCount = lateAskCount
          if currentCount == 1 then
            return cbor.encode("") -- 正常取消本次询问，未点跳过
          end
          return cbor.encode("1") -- 后续出杀照常弹窗并确认强命
        end
        local okAsk, resAsk = pcall(origAskLate, self, who, params, ...)
        conn.waitForReply = origWait
        if not okAsk then error(resAsk, 0) end
        if currentCount == 1 then
          -- 此时 AskForSkillInvoke 请求已关闭，但陈到仍明置且仍处于出牌阶段
          lu.assertEquals(cd.phase, Player.Play)
          lu.assertNil(room.current_request)
          lateWithTargetRejected = not PromptSkip.handlePushRequest(room, cd.id, {
            tostring(cd.id), PromptSkip.COMMAND, WANGLIE, "true", tostring(cd.id),
          })
          lateAutoTargetRejected = not PromptSkip.handlePushRequest(room, cd.id, {
            tostring(cd.id), PromptSkip.COMMAND, WANGLIE, "true",
          })
          markEmptyAfterLateClick = not PromptSkip.isStoredSkipped(cd, WANGLIE)
        end
        return resAsk
      end
      return origAskLate(self, who, params, ...)
    end
    local turnLate = GameEvent.Turn:create(TurnData:new(cd, "game_rule", { Player.Play }))
    FkTest.setNextReplies(cd, {
      { card = lateEx.id, targets = {} },
      { card = lateSlash.id, targets = { e1.id } },
      "",
    })
    local okLate, errLate = pcall(function() turnLate:exec() end)
    room.askToSkillInvoke = origAskLate
    if not okLate then error(errLate, 0) end
    lu.assertTrue(lateWithTargetRejected, "询问关闭后带座位 ID 的迟到跳过点击必须被拒绝")
    lu.assertTrue(lateAutoTargetRejected, "询问关闭后省略座位 ID 的迟到跳过点击必须被拒绝")
    lu.assertTrue(markEmptyAfterLateClick, "迟到点击被拒后往烈跳过标记必须仍为空")
    lu.assertEquals(lateAskCount, 2, "迟到点击不得静默关闭本阶段后续往烈询问")
    lu.assertEquals(e1.hp, e1HpLate - 1)
    lu.assertTrue(table.contains(e1:getCardIds("h"), lateJink.id))

    -- 3. 暗置陈到预亮往烈：暗置确认期间不提供跳过按钮，确认一次即明置发动
    cd:hideGeneral(false)
    cd:prelightSkill(WANGLIE, true)
    lu.assertFalse(button(cd, cd, "true"), "预亮不能绕过明置限制")
    clearCards(cd)
    clearCards(e1)
    local slash3 = give(cd, "ziqiao__slash", Card.Spade, 10)
    local e1Jink3 = give(e1, "ziqiao__jink", Card.Heart, 2)
    local e1Hp3 = e1.hp
    local hiddenOffer = "unset"
    local hiddenAskCount = 0
    local origAsk3 = room.askToSkillInvoke
    room.askToSkillInvoke = function(self, who, params, ...)
      if who == cd and params and params.skill_name == WANGLIE then
        if params.prompt ~= nil then
          hiddenAskCount = hiddenAskCount + 1
          hiddenOffer = PromptSkip.matchInvoke(cd, params.skill_name, params.prompt)
        end
        return origAsk3(self, who, params, ...)
      end
      return origAsk3(self, who, params, ...)
    end
    local turn3 = GameEvent.Turn:create(TurnData:new(cd, "game_rule", { Player.Start, Player.Play }))
    FkTest.setNextReplies(cd, {
      "", -- 回合开始不手动明置
      { card = slash3.id, targets = { e1.id } },
      "1", -- 确认明置并发动往烈
      "",
    })
    local ok3, err3 = pcall(function() turn3:exec() end)
    room.askToSkillInvoke = origAsk3
    if not ok3 then error(err3, 0) end
    lu.assertNil(hiddenOffer, "暗置陈到尚未明置时不应提供跳过按钮")
    lu.assertEquals(hiddenAskCount, 1, "暗置陈到预亮发动不应二次确认")
    lu.assertTrue(cd:hasShownSkill(WANGLIE))
    lu.assertEquals(e1.hp, e1Hp3 - 1)
    lu.assertTrue(table.contains(e1:getCardIds("h"), e1Jink3.id))

    -- 4. 暗置武将或角色阵亡时自动清理跳过标记（先在真实活跃询问中写入，再验证暗置／阵亡清零）
    cd.phase = Player.Play
    local _, hideAskSeen = invokeWanglieWithWait(cd, cd, function()
      lu.assertTrue(PromptSkip.handlePushRequest(room, cd.id, { tostring(cd.id), PromptSkip.COMMAND, WANGLIE, "true" }))
      return cbor.encode("")
    end)
    lu.assertTrue(hideAskSeen)
    lu.assertTrue(PromptSkip.isStoredSkipped(cd, WANGLIE))
    cd:hideGeneral(false)
    lu.assertFalse(PromptSkip.isStoredSkipped(cd, WANGLIE), "暗置陈到后应自动清除往烈跳过标记")

    cd:revealGeneral(false)
    cd.phase = Player.Play
    local _, killAskSeen = invokeWanglieWithWait(cd, cd, function()
      lu.assertTrue(PromptSkip.handlePushRequest(room, cd.id, { tostring(cd.id), PromptSkip.COMMAND, WANGLIE, "true" }))
      return cbor.encode("")
    end)
    lu.assertTrue(killAskSeen)
    lu.assertTrue(PromptSkip.isStoredSkipped(cd, WANGLIE))
    room:killPlayer { who = cd }
    lu.assertFalse(PromptSkip.isStoredSkipped(cd, WANGLIE), "阵亡后应自动清除往烈跳过标记")
  end)
end

function Testziqiao_sp_batch05:testShu067ChendaoWangliePromptSkipUnderZongziControl()
  local room = support.initBlankZiqiaoRoom { "shu", "qun", "wei", "wu", "han", "shu", "jin", "wei" }
  local cd, zh, e1, e2 = table.unpack(room.players, 1, 4)
  local WANGLIE = "ziqiao__skill_shu067_1"
  local SKIP_MARK = PromptSkip.markName(WANGLIE)

  inRoom(function()
    killSeatsFrom(room, 5)
    installSeat(room, cd, "ziqiao_heg__shu067", "ziqiao_test__shu_2", "shu")
    installSeat(room, zh, "ziqiao_heg__am_weishujin028", "ziqiao_test__qun_2", "qun")
    installSeat(room, e1, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
    installSeat(room, e2, "ziqiao_test__wu_1", "ziqiao_test__wu_2", "wu")

    clearCards(cd)
    clearCards(zh)
    clearCards(e1)
    clearCards(e2)
    for i = 1, 4 do
      local filler = room:printCard("ziqiao__peach", Card.Heart, i)
      table.insert(room.draw_pile, 1, filler.id)
    end
    local ex = give(cd, "ex_nihilo", Card.Heart, 7)
    local dism = give(cd, "ziqiao__dismantlement", Card.Club, 4)
    local slash = give(cd, "ziqiao__slash", Card.Spade, 9)
    local e1Jink = give(e1, "ziqiao__jink", Card.Diamond, 6)
    local e2Card = give(e2, "ziqiao__peach", Card.Heart, 8)
    local e1Hp = e1.hp

    -- 记录私密 SetPlayerMark 通知的收件连接
    local sentMarks = {}
    local savedNotify = {}
    for _, who in ipairs({ cd, zh, e1 }) do
      local conn = who._splayer
      local orig = conn.doNotify
      savedNotify[conn] = orig
      conn.doNotify = function(self, cmd, payload)
        if cmd == "SetPlayerMark" then
          local decoded = cbor.decode(payload)
          if decoded[2] == SKIP_MARK then
            table.insert(sentMarks, { conn = self, pid = decoded[1], value = decoded[3] })
          end
        end
        if orig then return orig(self, cmd, payload) end
      end
    end

    local askCount = 0
    local snapZhMark, snapCdMark, snapE1Mark
    local cdSelfRejected, e1ForgeRejected, zhAutoTargetOk
    local origAsk = room.askToSkillInvoke
    room.askToSkillInvoke = function(self, who, params, ...)
      if who == cd and params and params.skill_name == WANGLIE then
        local conn = zh._splayer
        local origWait = conn.waitForReply
        conn.waitForReply = function(s, timeout)
          askCount = askCount + 1
          if askCount == 1 then
            -- 钟会作为实际控制者在真实活跃询问中发送 PushRequest（不带第 5 段时也应准确落到陈到）
            zhAutoTargetOk = PromptSkip.handlePushRequest(room, zh.id, {
              tostring(zh.id), PromptSkip.COMMAND, WANGLIE, "true",
            })
            -- 被控中的陈到本人与无关路人均不得改写或解除跳过偏好
            cdSelfRejected = not PromptSkip.handlePushRequest(room, cd.id, {
              tostring(cd.id), PromptSkip.COMMAND, WANGLIE, "false", tostring(cd.id),
            })
            e1ForgeRejected = not PromptSkip.handlePushRequest(room, e1.id, {
              tostring(e1.id), PromptSkip.COMMAND, WANGLIE, "false", tostring(cd.id),
            })
            snapZhMark = cbor.decode(room:serialize(zh).players[cd.id].mark)[SKIP_MARK]
            snapCdMark = cbor.decode(room:serialize(cd).players[cd.id].mark)[SKIP_MARK]
            snapE1Mark = cbor.decode(room:serialize(e1).players[cd.id].mark)[SKIP_MARK]
            return cbor.encode("")
          end
          return cbor.encode("1")
        end
        local okAsk, resAsk = pcall(origAsk, self, who, params, ...)
        conn.waitForReply = origWait
        if not okAsk then error(resAsk, 0) end
        return resAsk
      end
      return origAsk(self, who, params, ...)
    end

    local origTrigger = room.logic.trigger
    room.logic.trigger = function(self, ev, target, data, refreshOnly)
      local r1, r2 = origTrigger(self, ev, target, data, refreshOnly)
      if ev == fk.CardUseFinished and not refreshOnly and target == cd and data.card == dism then
        -- 静音期间拆桥未再弹窗；此时钟会在陈到受控视角在「交互设置」中取消勾选（附带 targetId=cd.id）
        lu.assertEquals(askCount, 1)
        lu.assertTrue(PromptSkip.handlePushRequest(room, zh.id, {
          tostring(zh.id), PromptSkip.COMMAND, WANGLIE, "false", tostring(cd.id),
        }))
      end
      return r1, r2
    end

    local origNull = room.askToNullification
    room.askToNullification = function() return nil end

    local ok, err = pcall(function()
      zh:control(cd)
      -- 模拟引擎切到受控座位视角：将钟会连接放入陈到的 _observers
      table.removeOne(zh._observers, zh._splayer)
      table.insertIfNeed(cd._observers, zh._splayer)

      local turn = GameEvent.Turn:create(TurnData:new(cd, "game_rule", { Player.Play }))
      FkTest.setNextReplies(zh, {
        { card = ex.id, targets = {} },
        { card = dism.id, targets = { e2.id } },
        { card = slash.id, targets = { e1.id } },
        "",
      })
      turn:exec()

      table.removeOne(cd._observers, zh._splayer)
      table.insertIfNeed(zh._observers, zh._splayer)
      zh:uncontrol(cd)
    end)

    room.askToNullification = origNull
    room.askToSkillInvoke = origAsk
    room.logic.trigger = origTrigger
    for conn, orig in pairs(savedNotify) do conn.doNotify = orig end
    if not ok then error(err, 0) end

    lu.assertTrue(zhAutoTargetOk, "钟会控制陈到时发送跳过应写入陈到座位")
    lu.assertTrue(cdSelfRejected, "被控制中的陈到本人不得改写跳过状态")
    lu.assertTrue(e1ForgeRejected, "其他玩家不得伪造座位 ID 改写陈到跳过状态")
    lu.assertEquals(snapZhMark, 1, "控制者钟会的重连快照应保留受控陈到的跳过偏好")
    lu.assertNil(snapCdMark, "失去控制权的陈到快照不应暴露无效恢复标签")
    lu.assertNil(snapE1Mark, "无关玩家快照不得泄露跳过偏好")
    lu.assertFalse(PromptSkip.isStoredSkipped(zh, WANGLIE), "偏好不得错写到钟会自己身上")
    lu.assertEquals(askCount, 2, "钟会跳过后拆桥零询问，恢复后出杀正常弹窗")
    lu.assertEquals(e1.hp, e1Hp - 1, "恢复后钟会替陈到发动往烈应强命造伤")
    lu.assertTrue(table.contains(e1:getCardIds("h"), e1Jink.id))

    -- 验证私密同步全部发给控制者钟会（先 1 后 0），未发给路人
    lu.assertEquals(#sentMarks, 2)
    lu.assertEquals(sentMarks[1].conn, zh._splayer)
    lu.assertEquals(sentMarks[1].pid, cd.id)
    lu.assertEquals(sentMarks[1].value, 1)
    lu.assertEquals(sentMarks[2].conn, zh._splayer)
    lu.assertEquals(sentMarks[2].pid, cd.id)
    lu.assertEquals(sentMarks[2].value, 0)

    -- 交还控制权后，钟会不再能操纵陈到跳过，陈到在真实活跃询问中恢复本人权限
    cd.phase = Player.Play
    local postControlAskSeen, zhPostRejected, cdPostAccepted = false, false, false
    local origCdWait = cd._splayer.waitForReply
    cd._splayer.waitForReply = function(self, timeout)
      postControlAskSeen = true
      zhPostRejected = not PromptSkip.handlePushRequest(room, zh.id, {
        tostring(zh.id), PromptSkip.COMMAND, WANGLIE, "true", tostring(cd.id),
      })
      cdPostAccepted = PromptSkip.handlePushRequest(room, cd.id, {
        tostring(cd.id), PromptSkip.COMMAND, WANGLIE, "true", tostring(cd.id),
      })
      return cbor.encode("")
    end
    local okPost, errPost = pcall(function()
      lu.assertFalse(room:askToSkillInvoke(cd, { skill_name = WANGLIE }))
    end)
    cd._splayer.waitForReply = origCdWait
    if not okPost then error(errPost, 0) end
    lu.assertTrue(postControlAskSeen)
    lu.assertTrue(zhPostRejected, "归还控制权后钟会不得再写入陈到跳过状态")
    lu.assertTrue(cdPostAccepted, "归还控制权后陈到在活跃询问中应恢复跳过权限")
    lu.assertTrue(PromptSkip.isStoredSkipped(cd, WANGLIE))
  end)
end

function Testziqiao_sp_batch05:testQun209MuludawangYushouXionglingAndXiangbing()
  local room = support.initBlankZiqiaoRoom { "qun", "shu", "wei", "wu", "han", "jin", "wei", "wu" }
  local mulu, a, b, c = table.unpack(room.players, 1, 4)

  inRoom(function()
    killSeatsFrom(room, 5)
    installSeat(room, mulu, "ziqiao_heg__qun209", "ziqiao_heg__qun001", "qun")
    installSeat(room, a, "ziqiao_heg__shu014", "ziqiao_heg__shu015", "shu")
    installSeat(room, b, "ziqiao_heg__wei001", "ziqiao_heg__wei002", "wei")
    installSeat(room, c, "ziqiao_heg__wu001", "ziqiao_heg__wu002", "wu")

    -- 1. 〖驭兽〗：调虎离山指定 a, b -> 原牌无效，改为仅对 a, b 用【南蛮入侵】，c 无影响。
    clearCards(mulu)
    clearCards(a)
    clearCards(b)
    clearCards(c)
    local lure = give(mulu, "ziqiao__lure_tiger", Card.Heart, 2)
    local bHp, cHp = b.hp, c.hp
    local turn = GameEvent.Turn:create(TurnData:new(mulu, "game_rule", { Player.Play }))
    FkTest.setNextReplies(mulu, {
      "", -- 凶铃不发动
      { card = lure.id, targets = { a.id, b.id } },
      "1", -- 发动驭兽
      "",
    })
    FkTest.setNextReplies(b, { "" })
    turn:exec()
    lu.assertFalse(a:isRemoved())
    lu.assertFalse(b:isRemoved())
    lu.assertEquals(b.hp, bHp - 1)
    lu.assertEquals(c.hp, cHp)

    -- 2. 〖驭兽〗：【桃园结义】包含木鹿大王本人，转【南蛮入侵】跳过本人。
    clearCards(mulu)
    clearCards(b)
    clearCards(c)
    room:setPlayerProperty(mulu, "hp", 3)
    room:setPlayerProperty(b, "hp", 3)
    room:setPlayerProperty(c, "hp", 3)
    local god = give(mulu, "ziqiao__god_salvation", Card.Heart, 1)
    local turn2 = GameEvent.Turn:create(TurnData:new(mulu, "game_rule", { Player.Play }))
    FkTest.setNextReplies(mulu, {
      "",
      { card = god.id, targets = {} },
      "1",
      "",
    })
    FkTest.setNextReplies(b, { "" })
    FkTest.setNextReplies(c, { "" })
    turn2:exec()
    lu.assertEquals(mulu.hp, 3)
    lu.assertEquals(b.hp, 2)
    lu.assertEquals(c.hp, 2)

    -- 3. 〖凶铃〗：火焰伤害 +1；每张【南蛮入侵】仅首伤时木鹿大王与实际来源（孟获祸首）各摸 1 张；下回合清除。
    clearCards(mulu)
    clearCards(a)
    clearCards(b)
    clearCards(c)
    room:setPlayerProperty(mulu, "hp", 4)
    room:setPlayerProperty(b, "hp", 4)
    room:setPlayerProperty(c, "hp", 4)
    local turn3 = GameEvent.Turn:create(TurnData:new(mulu, "game_rule", { Player.Play }))
    FkTest.setNextReplies(mulu, { "1", "" })
    turn3:exec()
    lu.assertNotNil(statusEntry(mulu, SP.XIONGLING_MARK))

    room:damage { from = c, to = mulu, damage = 1, damageType = fk.FireDamage, skillName = "test" }
    lu.assertEquals(mulu.hp, 2)

    local muluBefore, mhBefore, cBefore = mulu:getHandcardNum(), a:getHandcardNum(), c:getHandcardNum()
    local sa = give(c, "ziqiao__savage_assault", Card.Spade, 7)
    FkTest.setNextReplies(mulu, { "" })
    FkTest.setNextReplies(b, { "" })
    room:useCard { from = c, tos = { mulu, a, b }, card = sa }
    -- 木鹿大王因首伤摸 1 张；孟获(a)因凶铃实际伤害来源摸 1 张，另因副将祝融夫人〖巨象〗获得实体【南蛮入侵】(+1)，共 +2 张；c 未摸牌。
    lu.assertEquals(mulu:getHandcardNum(), muluBefore + 1)
    lu.assertEquals(a:getHandcardNum(), mhBefore + 2)
    lu.assertTrue(table.contains(a:getCardIds("h"), sa.id))
    lu.assertEquals(c:getHandcardNum(), cBefore)

    local turn4 = GameEvent.Turn:create(TurnData:new(mulu, "game_rule", {}))
    turn4:exec()
    lu.assertNil(statusEntry(mulu, SP.XIONGLING_MARK))

    -- 4. 同场象兵双来源：木鹿大王（调虎离山）与祝融夫人（无距离杀）互不混淆
    Commander.onPublicGeneralsChanged(room, mulu)
    Commander.onPublicGeneralsChanged(room, a)
    local qSources = Commander.availableSourceEntries(mulu, "play")
    local sSources = Commander.availableSourceEntries(a, "play")
    lu.assertTrue(table.find(qSources, function(e) return e.key == "ziqiao_heg__qun209" end) ~= nil)
    lu.assertTrue(table.find(sSources, function(e) return e.key == "ziqiao_heg__shu015" end) ~= nil)
    lu.assertEquals(Commander.viewAsCardForClient(mulu, "ziqiao_heg__qun209").name, "ziqiao__lure_tiger")
    lu.assertEquals(Commander.viewAsCardForClient(a, "ziqiao_heg__shu015").name, "ziqiao__slash")
    local turn5 = GameEvent.Turn:create(TurnData:new(mulu, "game_rule", { Player.Play }))
    FkTest.setNextReplies(mulu, {
      "",
      {
        card = { skill = Commander.ABILITY_SKILL, subcards = {} },
        targets = { b.id },
        interaction_data = "ziqiao_heg__qun209",
      },
      "",
    })
    turn5:exec()
    lu.assertEquals(mulu.deputyGeneral, "ziqiao_heg__retinue_xiangbing")
  end)
end

function Testziqiao_sp_batch05:testQun047WutuguManjia()
  local room = support.initBlankZiqiaoRoom { "qun", "wei", "wu", "shu", "han", "jin", "wei", "wu" }
  local wtg, enemy, p3 = table.unpack(room.players, 1, 3)

  inRoom(function()
    killSeatsFrom(room, 4)
    installSeat(room, wtg, "ziqiao_heg__qun047", "ziqiao_heg__qun001", "qun")
    installSeat(room, enemy, "ziqiao_heg__wei001", "ziqiao_heg__wei002", "wei")
    installSeat(room, p3, "ziqiao_heg__wu001", "ziqiao_heg__wu002", "wu")
    clearCards(wtg)
    clearCards(enemy)
    clearCards(p3)
    SP.syncVirtualEquips(room)

    -- 1. 无实体防具时视为装备【藤甲】：普通【杀】先触发〖蛮甲〗弃 enemy 牌，再令牌无效。
    lu.assertTrue(wtg:hasSkill("ziqiao__vine_skill"))
    lu.assertEquals(statusEntry(wtg, "ziqiao_derived_skills").value, "藤甲")
    local eCard = give(enemy, "ziqiao__peach", Card.Heart, 3)
    local eKeep1 = give(enemy, "ziqiao__jink", Card.Club, 3)
    local p3Dummy = give(p3, "ziqiao__jink", Card.Diamond, 2)
    local slash = give(enemy, "ziqiao__slash", Card.Spade, 7)
    local hp0 = wtg.hp
    FkTest.setNextReplies(wtg, {
      pickPlayers({ enemy.id }),
      eCard.id,
    })
    room:useCard { from = enemy, tos = { wtg }, card = slash }
    lu.assertEquals(wtg.hp, hp0)
    lu.assertFalse(table.contains(enemy:getCardIds("h"), eCard.id))
    lu.assertTrue(table.contains(enemy:getCardIds("h"), eKeep1.id))
    lu.assertTrue(table.contains(p3:getCardIds("h"), p3Dummy.id))

    -- 2. 装备实体【八卦阵】后不再视为【藤甲】；发动八卦阵时先弃牌再判定（判黑也保留弃牌）。
    local ed = equip(wtg, "ziqiao__eight_diagram", Card.Spade, 2)
    lu.assertFalse(wtg:hasSkill("ziqiao__vine_skill"))
    lu.assertTrue(wtg:hasSkill("ziqiao__eight_diagram_skill"))
    local blackTop = room:printCard("ziqiao__slash", Card.Spade, 9)
    room:moveCards({ ids = { blackTop.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })
    local eCard2 = give(enemy, "ziqiao__jink", Card.Diamond, 8)
    local slash2 = give(enemy, "ziqiao__slash", Card.Heart, 10)
    FkTest.setNextReplies(wtg, {
      "1",
      pickPlayers({ enemy.id }),
      eCard2.id,
      "",
    })
    room:useCard { from = enemy, tos = { wtg }, card = slash2 }
    lu.assertFalse(table.contains(enemy:getCardIds("h"), eCard2.id))
    lu.assertEquals(wtg.hp, hp0 - 1)

    -- 3. 护心镜：发动期间若镜被连锁移离装备区，无法支付代价，伤害仍结算。
    room:moveCardTo(ed.id, Card.DiscardPile, nil, fk.ReasonDiscard, "test")
    local bp = equip(wtg, "ziqiao__breastplate", Card.Club, 1)
    room:setPlayerProperty(wtg, "hp", 3)
    clearCards(p3)
    local p3Card = give(p3, "ziqiao__peach", Card.Heart, 5)
    local p3Keep0 = give(p3, "ziqiao__jink", Card.Diamond, 6)
    give(enemy, "ziqiao__jink", Card.Club, 4)
    local removedDuringManjia = false
    local origThrow = room.throwCard
    room.throwCard = function(self, cards, skName, who, proposer)
      local res = origThrow(self, cards, skName, who, proposer)
      if skName == "ziqiao__skill_qun047_1" and not removedDuringManjia then
        removedDuringManjia = true
        room:moveCardTo(bp.id, Card.DiscardPile, nil, fk.ReasonJustMove, "chain_test")
      end
      return res
    end
    FkTest.setNextReplies(wtg, {
      "1",
      pickPlayers({ p3.id }),
      p3Card.id,
    })
    local ok, err = pcall(function()
      room:damage { from = enemy, to = wtg, damage = 2, skillName = "test" }
    end)
    room.throwCard = origThrow
    if not ok then error(err, 0) end
    lu.assertFalse(table.contains(p3:getCardIds("h"), p3Card.id))
    lu.assertTrue(table.contains(p3:getCardIds("h"), p3Keep0.id))
    lu.assertEquals(wtg.hp, 1)

    -- 4. 太平要术持续手牌上限修正不触发蛮甲。
    room:setPlayerProperty(wtg, "hp", 4)
    local ps = equip(wtg, "ziqiao__peace_spell", Card.Heart, 3)
    local p3Keep = give(p3, "ziqiao__slash", Card.Spade, 6)
    local limit = wtg:getMaxCards()
    lu.assertTrue(limit > wtg.hp)
    lu.assertTrue(table.contains(p3:getCardIds("h"), p3Keep.id))

    -- 5. 驺虞幡：回合外响应【杀】触发一次蛮甲；后续受伤延时失血不再次触发蛮甲。
    clearCards(p3)
    clearCards(enemy)
    room:moveCardTo(ps.id, Card.DiscardPile, nil, fk.ReasonDiscard, "test")
    equip(wtg, "ziqiao__zouyu_fan", Card.Spade, 2)
    local enemyCard1 = give(enemy, "ziqiao__peach", Card.Heart, 2)
    local enemyKeep2 = give(enemy, "ziqiao__jink", Card.Club, 2)
    local p3Card2 = give(p3, "ziqiao__peach", Card.Heart, 3)
    room:setCurrent(enemy)
    local zSlash = give(enemy, "ziqiao__slash", Card.Club, 7)
    FkTest.setNextReplies(wtg, {
      "1",
      pickPlayers({ enemy.id }),
      enemyCard1.id,
    })
    room:useCard { from = enemy, tos = { wtg }, card = zSlash }
    lu.assertFalse(table.contains(enemy:getCardIds("h"), enemyCard1.id))
    lu.assertTrue(table.contains(enemy:getCardIds("h"), enemyKeep2.id))
    room:damage { from = enemy, to = wtg, damage = 1, skillName = "test" }
    lu.assertTrue(table.contains(p3:getCardIds("h"), p3Card2.id))
  end)
end

function Testziqiao_sp_batch05:testWu037ZhuzhiAnguo()
  local room = support.initBlankZiqiaoRoom { "wu", "wu", "wu", "wei", "han", "shu", "qun", "jin" }
  local zz, ally1, ally2, enemy = table.unpack(room.players, 1, 4)

  inRoom(function()
    killSeatsFrom(room, 5)
    installSeat(room, zz, "ziqiao_heg__wu037", "ziqiao_heg__wu001", "wu")
    installSeat(room, ally1, "ziqiao_heg__wu002", "ziqiao_heg__wu003", "wu")
    installSeat(room, ally2, "ziqiao_heg__wu004", "ziqiao_heg__wu005", "wu")
    installSeat(room, enemy, "ziqiao_heg__wei001", "ziqiao_heg__wei002", "wei")
    clearCards(zz)
    clearCards(ally1)
    clearCards(ally2)
    clearCards(enemy)

    local blade = equip(zz, "ziqiao__blade", Card.Spade, 5)
    local ed = equip(zz, "ziqiao__eight_diagram", Card.Spade, 2)
    equip(ally1, "ziqiao__axe", Card.Diamond, 5)

    local slashCard = Fk:cloneCard("ziqiao__slash")
    lu.assertEquals(slashCard.skill:getMaxUseTime(zz, Player.HistoryPhase, slashCard), 2)
    lu.assertEquals(zz:getMaxCards(), zz.hp + 2)
    lu.assertNil(statusEntry(zz, "ziqiao_sp_anguo_slash"))
    lu.assertEquals(statusEntry(zz, "slash_count").description, "用杀次数 0\n安国 上限+1")
    lu.assertNil(statusEntry(zz, "ziqiao_sp_anguo_maxcards"))
    lu.assertStrContains(statusEntry(zz, "hand_limit").description, "安国 +2")

    lu.assertEquals(slashCard.skill:getMaxUseTime(ally1, Player.HistoryPhase, slashCard), 2)
    lu.assertEquals(ally1:getMaxCards(), ally1.hp)
    lu.assertTrue(ally1:hasSkill("ziqiao__eight_diagram_skill"))
    lu.assertEquals(statusEntry(ally1, "slash_count").value, "0/2")
    lu.assertEquals(statusEntry(ally1, "ziqiao_derived_skills").value, "八卦阵")

    lu.assertEquals(ally2:getAttackRange(), 3)
    lu.assertTrue(ally2:hasSkill("ziqiao__eight_diagram_skill"))
    local label = statusEntry(ally2, "ziqiao_derived_skills")
    lu.assertEquals(label.value, "青龙偃月刀 八卦阵")
    lu.assertStrContains(label.skills[1].heading, Fk:translate("seat#" .. zz.seat) .. "〖安国〗")
    lu.assertNil(statusEntry(ally2, "ziqiao_sp_anguo_equip_ziqiao__blade"))

    lu.assertFalse(enemy:hasSkill("ziqiao__eight_diagram_skill"))
    lu.assertNil(statusEntry(enemy, "ziqiao_derived_skills"))

    equip(ally1, "ziqiao__vine", Card.Club, 2)
    lu.assertEquals(ally1:getMaxCards(), ally1.hp + 2)
    lu.assertFalse(ally1:hasSkill("ziqiao__eight_diagram_skill"))
    lu.assertEquals(statusEntry(ally1, "slash_count").value, "0/2")
    lu.assertStrContains(statusEntry(ally1, "hand_limit").description, "安国 +2")
    lu.assertNil(statusEntry(ally1, "ziqiao_derived_skills"))

    room:moveCardTo({ blade.id, ed.id }, Card.DiscardPile, nil, fk.ReasonDiscard, "test")
    lu.assertFalse(ally2:hasSkill("ziqiao__eight_diagram_skill"))
    lu.assertEquals(ally2:getAttackRange(), 1)
    lu.assertEquals(ally1:getMaxCards(), ally1.hp + 2)
  end)
end

function Testziqiao_sp_batch05:testShu018aJiangwanBeiwuAndLiuzhu()
  local room = support.initBlankZiqiaoRoom { "shu", "wei", "wu", "qun", "han", "jin", "wei", "wu" }
  local jw, e1, e2 = table.unpack(room.players, 1, 3)

  inRoom(function()
    killSeatsFrom(room, 4)
    installSeat(room, jw, "ziqiao_heg__shu018a", "ziqiao_heg__shu004", "shu")
    installSeat(room, e1, "ziqiao_heg__wei001", "ziqiao_heg__wei002", "wei")
    installSeat(room, e2, "ziqiao_heg__wu001", "ziqiao_heg__wu002", "wu")
    clearCards(jw)
    clearCards(e1)
    clearCards(e2)

    -- 1. 〖备武〗：上回合装的旧装备可用，本回合新装不可用。
    local oldEquip, newEquip
    local prevTurn = GameEvent.Turn:create(TurnData:new(e1, "game_rule", {}))
    room:setCurrent(e1)
    oldEquip = equip(jw, "ziqiao__eight_diagram", Card.Spade, 2)
    prevTurn:exec()

    local beiwu = Fk.skills["ziqiao__skill_shu018a_1"]
    local turn = GameEvent.Turn:create(TurnData:new(jw, "game_rule", { Player.Play }))
    local handAfter
    local origTrig = room.logic.trigger
    local didEquip = false
    room.logic.trigger = function(self, ev, target, data, refreshOnly)
      local r1, r2 = origTrig(self, ev, target, data, refreshOnly)
      if ev == fk.EventPhaseStart and not refreshOnly and target == jw and jw.phase == Player.Play and not didEquip then
        didEquip = true
        newEquip = equip(jw, "ziqiao__blade", Card.Spade, 5)
        lu.assertTrue(beiwu:cardFilter(jw, oldEquip.id, {}))
        lu.assertFalse(beiwu:cardFilter(jw, newEquip.id, {}))
        local u = useActive(room, jw, "ziqiao__skill_shu018a_1", {}, { oldEquip.id }, "ex_nihilo", {})
        lu.assertNotNil(u)
        room:useCard(u)
        handAfter = jw:getHandcardNum()
      end
      return r1, r2
    end
    local ok, err = pcall(function()
      FkTest.setNextReplies(jw, { "" })
      turn:exec()
    end)
    room.logic.trigger = origTrig
    if not ok then error(err, 0) end
    lu.assertEquals(handAfter, 2)

    -- 2. 〖留驻〗
    clearCards(jw)
    clearCards(e1)
    clearCards(e2)
    local w1 = equip(e1, "ziqiao__blade", Card.Spade, 5)
    local a1 = equip(e1, "ziqiao__eight_diagram", Card.Spade, 2)
    local s1 = give(e1, "ziqiao__slash", Card.Heart, 7)
    local j1 = give(jw, "ziqiao__jink", Card.Diamond, 4)

    -- 场景 A：异势力 e1 有优先装备 -> 直接一步选牌拿到 w1
    local turnA = GameEvent.Turn:create(TurnData:new(e1, "game_rule", { Player.Play, Player.Finish }))
    FkTest.setNextReplies(e1, { { card = s1.id, targets = { jw.id } }, "" })
    FkTest.setNextReplies(jw, {
      { card = j1.id, targets = {} },
      { w1.id },
    })
    turnA:exec()
    lu.assertTrue(table.contains(jw:getCardIds("e"), w1.id))

    -- 场景 B：蒋琬武器栏已占，e1 仅剩武器不可移，e2 有防具可移 -> 两步先选 e2 再选 a2
    room:moveCardTo(a1.id, Card.DiscardPile, nil, fk.ReasonDiscard, "test")
    equip(e1, "ziqiao__axe", Card.Diamond, 5)
    local a2 = equip(e2, "ziqiao__vine", Card.Club, 2)
    local s2 = give(e1, "ziqiao__slash", Card.Heart, 8)
    local j2 = give(jw, "ziqiao__jink", Card.Diamond, 5)
    local turnB = GameEvent.Turn:create(TurnData:new(e1, "game_rule", { Player.Play, Player.Finish }))
    FkTest.setNextReplies(e1, { { card = s2.id, targets = { jw.id } }, "" })
    FkTest.setNextReplies(jw, {
      { card = j2.id, targets = {} },
      pickPlayers({ e2.id }),
      { a2.id },
    })
    turnB:exec()
    lu.assertTrue(table.contains(jw:getCardIds("e"), a2.id))

    -- 场景 C：蒋琬自己用无中生有且全回合未造伤 -> 结束阶段移走 e1 的斧头
    room:moveCardTo(w1.id, Card.DiscardPile, nil, fk.ReasonDiscard, "test")
    local axeId = e1:getCardIds("e")[1]
    local ex = give(jw, "ex_nihilo", Card.Heart, 7)
    local turnC = GameEvent.Turn:create(TurnData:new(jw, "game_rule", { Player.Play, Player.Finish }))
    FkTest.setNextReplies(jw, {
      { card = ex.id, targets = {} },
      "",
      pickPlayers({ e1.id }),
      { axeId },
    })
    turnC:exec()
    lu.assertTrue(table.contains(jw:getCardIds("e"), axeId))
  end)
end

function Testziqiao_sp_batch05:testQun058BeimihuYuanyuAndGuishu()
  local room = support.initBlankZiqiaoRoom { "qun", "wei", "wu", "shu", "han", "jin", "wei", "wu" }
  local bmh, p2, p3, p4 = table.unpack(room.players, 1, 4)

  inRoom(function()
    killSeatsFrom(room, 5)
    installSeat(room, bmh, "ziqiao_heg__qun058", "ziqiao_heg__qun001", "qun")
    installSeat(room, p2, "ziqiao_heg__wei001", "ziqiao_heg__wei002", "wei")
    installSeat(room, p3, "ziqiao_heg__wu001", "ziqiao_heg__wu002", "wu")
    installSeat(room, p4, "ziqiao_heg__shu001", "ziqiao_heg__shu002", "shu")
    clearCards(bmh)
    clearCards(p2)
    clearCards(p3)
    clearCards(p4)

    -- 1. 〖远域〗：p3 攻击范围 1、距离 2 -> 2 点伤害减为 1 点（即使卑弥呼有长武器够得着 p3）。
    equip(bmh, "ziqiao__blade", Card.Spade, 5)
    lu.assertTrue(bmh:inMyAttackRange(p3))
    lu.assertFalse(p3:inMyAttackRange(bmh))
    local hp0 = bmh.hp
    room:damage { from = p3, to = bmh, damage = 2, skillName = "test" }
    lu.assertEquals(bmh.hp, hp0 - 1)

    equip(p3, "ziqiao__blade", Card.Spade, 5)
    lu.assertTrue(p3:inMyAttackRange(bmh))
    room:damage { from = p3, to = bmh, damage = 1, skillName = "test" }
    lu.assertEquals(bmh.hp, hp0 - 2)

    -- 2. 〖鬼术〗：黑桃手牌转知己知彼后，实体远交近攻不改上次记录，下一次仅远交近攻可选；装备区黑桃不可选。
    local guishu = Fk.skills["ziqiao__skill_qun058_2"]
    local eqSpade = bmh:getCardIds("e")[1]
    local s1 = give(bmh, "ziqiao__slash", Card.Spade, 3)
    local s2 = give(bmh, "ziqiao__slash", Card.Spade, 4)
    local realBefriend = give(bmh, "ziqiao__befriend_attacking", Card.Heart, 9)
    give(p2, "ziqiao__jink", Card.Diamond, 2)

    lu.assertFalse(guishu:cardFilter(bmh, eqSpade, {}))
    lu.assertTrue(guishu:cardFilter(bmh, s1.id, {}))

    local turn1 = GameEvent.Turn:create(TurnData:new(bmh, "game_rule", { Player.Play }))
    FkTest.setNextReplies(bmh, {
      {
        card = { skill = "ziqiao__skill_qun058_2", subcards = { s1.id } },
        targets = { p2.id },
        interaction_data = "ziqiao__known_both",
      },
      "known_both_hand",
      "", -- 确认看完手牌弹窗
      { card = realBefriend.id, targets = { p2.id } },
      {
        card = { skill = "ziqiao__skill_qun058_2", subcards = { s2.id } },
        targets = { p2.id },
        interaction_data = "ziqiao__befriend_attacking",
      },
      "",
    })
    local checked = false
    local orig = room.logic.trigger
    room.logic.trigger = function(self, ev, target, data, refreshOnly)
      local r1, r2 = orig(self, ev, target, data, refreshOnly)
      if ev == fk.CardUseFinished and not refreshOnly and target == bmh and data.card == realBefriend and not checked then
        checked = true
        local box = guishu:interaction(bmh)
        lu.assertEquals(box.choices, { "ziqiao__befriend_attacking" })
      end
      return r1, r2
    end
    local ok, err = pcall(function() turn1:exec() end)
    room.logic.trigger = orig
    if not ok then error(err, 0) end
    lu.assertTrue(checked)

    give(bmh, "ziqiao__slash", Card.Spade, 10)
    local turn2 = GameEvent.Turn:create(TurnData:new(bmh, "game_rule", {}))
    turn2:exec()
    local box2 = guishu:interaction(bmh)
    lu.assertEquals(#box2.choices, 2)
  end)
end

return { name = "ziqiao_sp_batch05" }
