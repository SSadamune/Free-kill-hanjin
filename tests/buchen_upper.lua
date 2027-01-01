local support = __dofile("../../../tests/support/hegemony.lua")
local T = __dofile("../../../tests/support/skill_test.lua")
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
Testziqiao_buchen_upper = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function play(code, fn)
  local room = FkTest.room
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, { "wei", "wei", "shu", "wu", "wei", "shu", "wu", "wei" })
    local p = room.players[1]
    local name = "ziqiao_heg__" .. code
    T.installDualGenerals(
      room,
      p,
      { main = name, deputy = "ziqiao_test__wei_2", kingdom = Fk.generals[name].kingdom }
    )
    room.current, p.phase = p, Player.Play
    fn(room, p, room.players[2], room.players[3])
  end)
end

local function give(room, p, name, suit)
  local card = room:printCard("ziqiao__" .. name, suit or Card.Heart, 5)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card
end

local lixia = "ziqiao__skill_qunwu051_2"

function Testziqiao_buchen_upper:testLixiaCannotRevealAndOnlySettlesAnEarlierOpportunity()
  play("qunwu051", function(room, p, _, active)
    local prelight = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_prelight"
    lu.assertFalse(prelight.canPrelight(lixia))
    room.current, active.phase = active, Player.Start
    local function start()
      room.logic:trigger(fk.EventPhaseStart, active, { phase = Player.Start })
    end
    local function finish()
      room.logic:trigger(fk.TurnEnd, active, {})
    end
    local asked, effects = 0, 0
    local use = room.useSkill
    function room:useSkill(who, skill, ...)
      if skill:getSkeleton().name == lixia then effects = effects + 1 end
      return use(self, who, skill, ...)
    end
    local equip = give(room, p, "qinggang_sword")
    room:moveCardTo(equip, Card.PlayerEquip, p, fk.ReasonJustMove)
    T.withSkillRequests(room, lixia, {
      askToSkillInvoke = function(_, who, params)
        asked = asked + 1
        if who == active then return false end
        lu.assertIs(who, p)
        lu.assertEquals(params.prompt, "#ziqiao_lixia-draw::" .. active.id)
        return true
      end,
    }, function()
      p:hideGeneral(false)
      p:prelightSkill(lixia, true)
      lu.assertFalse(p:hasSkill(lixia))
      start()
      lu.assertEquals(p.general, "anjiang")
      p:revealGeneral(false)
      finish()
      lu.assertEquals(asked, 0)
      start()
      lu.assertEquals(asked, 1)
      p:hideGeneral(false)
      local a, b = p:getHandcardNum(), active:getHandcardNum()
      finish()
      lu.assertEquals(p.general, "anjiang")
      lu.assertEquals({p:getHandcardNum(), active:getHandcardNum()}, {a+1, b+1})
      lu.assertEquals({asked, effects, p:getMark("ziqiao_lixia-turn")}, {2, 0, 0})
    end)
    room.useSkill = use
  end)
end

function Testziqiao_buchen_upper:testLixiaCannotAskAnAbsentShixieBeforeReturn()
  play("qunwu051", function(room, p, _, active)
    room.current, active.phase = active, Player.Start
    p:throwAllCards("e")
    room.logic:trigger(fk.EventPhaseStart, active, {phase = Player.Start})
    lu.assertEquals(p:getMark("ziqiao_lixia-turn"), active.id)
    local removed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
    lu.assertTrue(removed.removeGroupForTurn(room, {p}))
    T.withSkillRequests(room, lixia, {
      askToSkillInvoke = function() error("移回前不能询问士燮") end,
    }, function() room.logic:trigger(fk.TurnEnd, active, {}) end)
    lu.assertFalse(p:isRemoved())
  end)
end

function Testziqiao_buchen_upper:testLixiaLogsTheActivePlayerAndNoDelayedDrawAfterDiscard()
  play("qunwu051", function(room, p, _, active)
    room.current, active.phase = active, Player.Start
    local equip = give(room, p, "qinggang_sword")
    room:moveCardTo(equip, Card.PlayerEquip, p, fk.ReasonJustMove)
    local hp, logs, send = active.hp, {}, room.sendLog
    function room:sendLog(log)
      if log.arg == lixia and log.type:startsWith("#InvokeSkill") then table.insert(logs, log) end
      return send(self, log)
    end
    T.withSkillRequests(room, lixia, {
      askToSkillInvoke = function(_, who) lu.assertIs(who, active) return true end,
      askToChooseCard = function(_, who) lu.assertIs(who, active) return equip.id end,
    }, function()
      room.logic:trigger(fk.EventPhaseStart, active, {phase = Player.Start})
      room.logic:trigger(fk.TurnEnd, active, {})
    end)
    room.sendLog = send
    lu.assertEquals(logs, {{type = "#InvokeSkillZiqiaoOther", from = active.id, to = {p.id}, arg = lixia}})
    lu.assertEquals(active.hp, hp - 1)
    lu.assertEquals(room:getCardArea(equip.id), Card.DiscardPile)
  end)
end

function Testziqiao_buchen_upper:testPofuNeedsAnAvailableFollowup()
  play("jinwu055", function(room, p, other)
    local name = "ziqiao__skill_jinwu055_2"
    local effect = table.find(Fk.skills[name]:getSkeleton().effects, function(e) return e.event == fk.CardUseFinished end)
    local jink = Fk:cloneCard("ziqiao__jink")
    jink.skillName = name
    local data = {card = jink, responseToEvent = {card = Fk:cloneCard("ziqiao__slash"), tos = {p}}}
    room.current = nil
    lu.assertFalse(effect:triggerable(nil, p, p, data))
    room.current = other
    lu.assertTrue(effect:triggerable(nil, p, p, data))
  end)
end

function Testziqiao_buchen_upper:testXingwuChecksKingdomsOnEachDamage()
  play("hanwei032", function(room, p, other, victim)
    local name = "ziqiao__skill_hanwei032_1"
    p:throwAllCards("h")
    give(room, p, "jink")
    other.phase = Player.Start
    T.withSkillRequests(room, name, { askToSkillInvoke = function() return true end }, function()
      room.logic:trigger(fk.EventPhaseStart, other, { phase = Player.Start })
      lu.assertEquals(p:getHandcardNum(), 0)
      for _, expected in ipairs({ 2, 4, 4 }) do
        room.logic:trigger(fk.Damage, other, { from = other, to = victim, damage = 1 })
        lu.assertEquals(p:getHandcardNum(), expected)
      end
    end)
  end)
end

function Testziqiao_buchen_upper:testLiejieExcludesPreventedRedEquipFromBothCounts()
  play("hanwei032", function(room, p, source)
    room:handleAddLoseSkills(p, "ziqiao__skill_shu007_2", nil, false, true)
    p:throwAllCards("he")
    local black = give(room, p, "slash", Card.Spade)
    local red = give(room, p, "qinggang_sword", Card.Heart)
    room:moveCardTo(red, Card.PlayerEquip, p, fk.ReasonJustMove)
    FkTest.setNextReplies(p, { FkTest.ReplyDiscard({black.id, red.id}), FkTest.ReplyChooseCards({red.id}) })
    T.withSkillRequests(room, "ziqiao__skill_hanwei032_2", {
      askToChoice = function() error("被防止的红牌不应要求来源选择") end,
    }, function() room:damage{from = source, to = p, damage = 1} end)
    lu.assertEquals(room:getCardArea(black.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(red.id), Card.PlayerEquip)
    lu.assertEquals(p:getHandcardNum(), 1)
  end)
end

function Testziqiao_buchen_upper:testJinquHandLimitAndExtraQizhiQuota()
  play("weijin053", function(room, p)
    local skill = "ziqiao__skill_weijin053_2"
    p:throwAllCards("h")
    p.maxHp = 3
    for _ = 1, 4 do
      give(room, p, "slash")
    end
    local before = p:getMaxCards()
    p.phase = Player.Start
    -- 摸牌后手牌比体力上限多三张，确认弃牌前应能看到下限和每张牌对应的加成。
    T.withSkillRequests(room, skill, {
      askToSkillInvoke = function() return true end,
      askToDiscard = function(_, who, params)
        lu.assertEquals(params.min_num, 3)
        lu.assertEquals(params.max_num, 6)
        lu.assertFalse(params.cancelable)
        lu.assertEquals(params.prompt, "#ziqiao__skill_weijin053_2-discard:::3")
        local prompt = Fk:translate("#ziqiao__skill_weijin053_2-discard"):gsub("%%arg", "3")
        lu.assertStrContains(prompt, "弃置至少 3 张手牌")
        lu.assertStrContains(prompt, "〖奇制〗可发动次数和你的手牌上限各+1")
        local ids = { who:getCardIds("h")[1], who:getCardIds("h")[2], who:getCardIds("h")[3] }
        lu.assertTrue(params.skip)
        return ids
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start }) end)
    lu.assertEquals(p:getHandcardNum(), 3)
    lu.assertEquals(p:getMaxCards(), before + 3)
    lu.assertEquals(p:getMark("ziqiao_jinqu-turn"), 3)
    local jinqu = table.find(SkillStatus.forPlayer(p), function(state) return state.id == "ziqiao_jinqu-turn" end)
    lu.assertNotNil(jinqu, "进趋应显示手牌上限加成")
    lu.assertEquals(jinqu.value, "3")
    lu.assertEquals(jinqu.description, "手牌上限+3，〖奇制〗可发动次数+3。")

    -- 合法多弃：摸 2 后手牌 5、体力上限 3（下限 2），自愿弃 4 张时实际弃牌数 4 计入加成。
    room:setPlayerMark(p, "ziqiao_jinqu-turn", 0)
    T.withSkillRequests(room, skill, {
      askToSkillInvoke = function() return true end,
      askToDiscard = function(_, who, params)
        lu.assertEquals(params.min_num, 2)
        lu.assertEquals(params.prompt, "#ziqiao__skill_weijin053_2-discard:::2")
        local ids = table.slice(who:getCardIds("h"), 1, 5)
        lu.assertTrue(params.skip)
        return ids
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start }) end)
    lu.assertEquals(p:getHandcardNum(), 1)
    lu.assertEquals(p:getMark("ziqiao_jinqu-turn"), 4)

    -- 摸 2 后手牌 3 <= 体力上限 3：可取消不弃牌，加成 +0。
    room:setPlayerMark(p, "ziqiao_jinqu-turn", 0)
    T.withSkillRequests(room, skill, {
      askToSkillInvoke = function() return true end,
      askToDiscard = function(_, _, params)
        lu.assertTrue(params.cancelable)
        lu.assertEquals(params.prompt, "#ziqiao__skill_weijin053_2-discard-opt")
        lu.assertStrContains(Fk:translate(params.prompt), "你可以弃置任意张手牌")
        lu.assertStrContains(Fk:translate(params.prompt), "〖奇制〗可发动次数和你的手牌上限各+1")
        return {}
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start }) end)
    lu.assertEquals(p:getHandcardNum(), 3)
    lu.assertEquals(p:getMark("ziqiao_jinqu-turn"), 0)
  end)
end

function Testziqiao_buchen_upper:testPingjiangRequiresActualChainTransition()
  play("wujin080", function(room, p)
    local id = give(room, p, "slash").id
    local hp = p.hp
    T.withSkillRequests(room, "ziqiao__skill_wujin080_1", {
      askToDiscard = function() return { id } end,
    }, function()
      room:damage { to = p, damage = 1 }
      lu.assertTrue(p.chained)
      lu.assertEquals(p.hp, hp)
      room:damage { to = p, damage = 1 }
      lu.assertEquals(p.hp, hp - 1)
    end)
  end)
end

function Testziqiao_buchen_upper:testMijiaoEqualHandsDoesNothing()
  play("qunwei048", function(room, p, to)
    p:throwAllCards("h")
    to:throwAllCards("h")
    local hp = to.hp
    local sk = Fk.skills["ziqiao__skill_qunwei048_1"]
    lu.assertTrue(sk:targetFilter(p, to, {}, {}))
    sk:onUse(room, { from = p, tos = { to }, cards = {} })
    lu.assertEquals(to.hp, hp)
    lu.assertTrue(to:isKongcheng())
  end)
end

function Testziqiao_buchen_upper:testGuianHiddenSelfAndOtherSmallInClient()
  local client = __dofile("../../../tests/support/client_room.lua")
  local content = __dofile("../../../tests/support/ascension_content.lua")
  local room = FkTest.room
  local tao, dong, luZhi, zhang, hidden = table.unpack(room.players)
  local name = "ziqiao__skill_qunwei048_2"
  local requests = 0
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, { "jin", "wei", "jin", "wei", "wei", "shu", "wu", "wei" })
    T.installDualGenerals(room, tao, { main = "ziqiao_heg__jinwu055", deputy = "ziqiao_test__jin_2" })
    tao:hideGeneral(true)
    T.installDualGenerals(room, dong, { main = "ziqiao_heg__wei086", deputy = "ziqiao_heg__wei037" })
    content.setupHidden(room, luZhi, "ziqiao_test__jin_1", "ziqiao_heg__weijin069", "jin")
    content.setupHidden(room, zhang, "ziqiao_heg__qunwei048", "ziqiao_heg__wei070", "wei")
    for i = 5, #room.players do
      local p = room.players[i]
      content.setupHidden(room, p, p.general, p.deputyGeneral, p.kingdom)
    end
    room.current, luZhi.phase = luZhi, Player.Start
    table.insert(zhang.prelighted_skills, Fk.skills[name])
    local before, other = zhang:getHandcardNum(), dong:getHandcardNum()
    T.withSkillRequests(room, "choose_players_skill", {
      askToUseActiveSkill = function(r, who, params, ask)
        if params.extra_data.skillName == name then
          lu.assertIs(who, zhang)
          requests = requests + 1
          if requests == 2 then
            -- 张鲁亮将后魏、晋并列大势力，第二次按明置后的大小重新选人。
            lu.assertEquals(zhang.kingdom, "wei")
            lu.assertItemsEquals(params.extra_data.targets, { zhang.id, dong.id, tao.id, luZhi.id })
            FkTest.setNextReplies(who, { "" })
            return ask(r, who, params)
          end
          lu.assertEquals(zhang.kingdom, "unknown")
          lu.assertFalse(zhang:hasShownSkill(name))
          local reply = client.confirmSelection(room, who, params, {}, { zhang, dong }, function(handler)
            lu.assertTrue(handler:targetValidity(zhang.id), "双暗张鲁应能选择自己")
            lu.assertTrue(handler:targetValidity(hidden.id), "其他双暗角色也是小势力")
            lu.assertFalse(handler:targetValidity(tao.id))
            lu.assertFalse(handler:targetValidity(luZhi.id))
          end)
          FkTest.setNextReplies(who, { reply })
        end
        return ask(r, who, params)
      end,
    }, function() luZhi:revealGeneral(true) end)
    lu.assertTrue(zhang:hasShownSkill(name))
    lu.assertEquals(zhang:getHandcardNum(), before + 1)
    lu.assertEquals(dong:getHandcardNum(), other + 1)
  end)
  lu.assertEquals(requests, 2)
end

function Testziqiao_buchen_upper:testGuianHiddenUsesSmallThenRevealedUsesBig()
  play("qunwei048", function(room, p, other, third)
    local H = require "packages.hegemony.util"
    local content = __dofile("../../../tests/support/ascension_content.lua")
    content.setupHidden(room, p, "ziqiao_heg__qunwei048", "ziqiao_test__wei_2", "wei")
    room:setPlayerProperty(other, "kingdom", "shu")
    room:setPlayerMark(other, "__heg_kingdom", "shu")
    room:setPlayerProperty(third, "kingdom", "wei")
    room:setPlayerMark(third, "__heg_kingdom", "wei")
    local fourth = room.players[4]
    room:setPlayerProperty(fourth, "kingdom", "wei")
    room:setPlayerMark(fourth, "__heg_kingdom", "wei")
    for i = 5, #room.players do
      room:setPlayerProperty(room.players[i], "kingdom", "unknown")
    end
    room:setTag("ziqiao_guian_kingdoms", "shu")
    table.insert(p.prelighted_skills, Fk.skills["ziqiao__skill_qunwei048_2"])

    local seen
    T.withSkillRequests(room, "ziqiao__skill_qunwei048_2", {
      askToChoosePlayers = function(_, _, params)
        seen = params.targets
        return { table.find(params.targets, function(to) return to == other end) or params.targets[1] }
      end,
    }, function()
      room.logic:trigger(fk.GeneralRevealed, fourth, {})
    end)
    lu.assertNotNil(seen, "暗置张鲁应能触发归安")
    lu.assertTrue(table.contains(seen, other), "暗置张鲁是小势力，应能选择小势力角色")
    lu.assertFalse(table.contains(seen, third), "不应选择大势力角色")

    p:revealGeneral(false)
    room:setPlayerProperty(p, "kingdom", "wei")
    room:setPlayerMark(p, "__heg_kingdom", "wei")
    room:setTag("ziqiao_guian_kingdoms", "shu")
    local bigSeen
    T.withSkillRequests(room, "ziqiao__skill_qunwei048_2", {
      askToChoosePlayers = function(_, _, params)
        bigSeen = params.targets
        return { third }
      end,
    }, function()
      room.logic:trigger(fk.GeneralRevealed, p, {})
    end)
    lu.assertNotNil(bigSeen, "亮将后大势力变化应能再次触发归安")
    lu.assertTrue(table.contains(bigSeen, third), "明置张鲁是大势力，应能选择大势力角色")
    lu.assertFalse(table.contains(bigSeen, other), "不应选择小势力角色")
  end)
end

function Testziqiao_buchen_upper:testYouhuaRequiresDistinctSuitsAndHealsFully()
  play("jinqun078", function(room, p, to)
    local ids = {}
    for _, suit in ipairs({ Card.Spade, Card.Heart, Card.Club, Card.Diamond }) do
      table.insert(ids, give(room, p, "slash", suit).id)
    end
    local sk = Fk.skills["ziqiao__skill_jinqun078_2"]
    local duplicate = give(room, p, "jink", Card.Spade).id
    lu.assertFalse(sk:cardFilter(p, duplicate, { ids[1] }))
    lu.assertTrue(sk:cardFilter(p, ids[2], { ids[1] }))
    to.maxHp, to.hp = 5, 1
    sk:onUse(room, { from = p, tos = { to }, cards = ids })
    lu.assertEquals(to.hp, 5)
    lu.assertTrue(table.every(ids, function(id) return room:getCardArea(id) == Card.DiscardPile end))
  end)
end

function Testziqiao_buchen_upper:testHuimingOnlyOffersDamageWhenBottomContainsDamageCards()
  play("shujin083", function(room, p, to)
    to.phase = Player.Start
    local calls = 0
    T.withSkillRequests(room, "ziqiao__skill_shujin083_1", {
      askToSkillInvoke = function(_, who)
        calls = calls + 1
        lu.assertIs(who, p)
        return true
      end,
      askToGuanxing = function(_, who, params)
        lu.assertEquals(#params.cards, 4)
        return { top = params.cards, bottom = {} }
      end,
    }, function()
      room.logic:trigger(fk.EventPhaseStart, to, { phase = Player.Start })
      room.logic:trigger(fk.EventPhaseStart, to, { phase = Player.Start })
    end)
    lu.assertEquals(calls, 1)
  end)
end

function Testziqiao_buchen_upper:testLidongOnlyBeforeFirstPlayPhaseGain()
  play("hanqun041", function(room, p)
    local Only = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
    room:setPlayerMark(p, "ziqiao_lidong_gained-phase", 0)
    room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Play })
    lu.assertNotNil(Only.getSource(room, "ziqiao_lidong:" .. p.id))
    give(room, p, "jink")
    lu.assertNil(Only.getSource(room, "ziqiao_lidong:" .. p.id))
  end)
end

function Testziqiao_buchen_upper:testFuguFirstTrickBenefitsWidenOnlyHisKingdom()
  play("jin086", function(room, p, other)
    local F = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_tricks"
    local card = Fk:cloneCard("ziqiao__luanwu_chaos")
    local function confirm()
      local use = UseCardData:new { from = other, tos = { p }, card = card, extra_data = {} }
      F.recordUse(use)
      local aim = AimData:new { from = other, to = p, card = card, use = use, extra_data = use.extra_data }
      room.logic:trigger(fk.TargetConfirmed, p, aim)
      return use
    end
    local before = p:getHandcardNum()
    local first = confirm()
    lu.assertEquals(p:getHandcardNum(), before + 1)
    lu.assertTrue(F.benefits(first.extra_data, p, "qun"))
    lu.assertFalse(F.benefits(first.extra_data, other, "qun"))
    local second = confirm()
    lu.assertFalse(F.benefits(second.extra_data, p, "qun"))
    lu.assertEquals(p:getHandcardNum(), before + 1)
  end)
end

function Testziqiao_buchen_upper:testZileiThreeTypesGrantAndWithdrawRealFeiying()
  play("shuhan058", function(room, p, to)
    room:setPlayerProperty(to, "kingdom", p.kingdom)
    local ids = {}
    for _, name in ipairs({ "slash", "duel", "crossbow" }) do
      table.insert(ids, give(room, p, name).id)
    end
    p:addToPile("ziqiao_zilei_assets", ids, true, "test")
    lu.assertTrue(p:hasSkill("ziqiao__feiying"))
    lu.assertTrue(to:hasSkill("ziqiao__feiying"))
    Fk.skills["ziqiao__skill_shuhan058_2"]:onUse(room, { from = p, tos = { to }, cards = { ids[3] } })
    lu.assertFalse(p:hasSkill("ziqiao__feiying"))
    lu.assertFalse(to:hasSkill("ziqiao__feiying"))
  end)
end

function Testziqiao_buchen_upper:testFuhaiMovesEquipmentOnlyToVacantAdjacentSeat()
  play("weiwu072", function(room, p, left, owner)
    local right = owner:getNextAlive()
    local weapon = give(room, owner, "crossbow")
    room:moveCardIntoEquip(owner, weapon.id, "test", true, owner)
    room:moveCardIntoEquip(left, give(room, left, "crossbow").id, "test", true, left)

    -- 三步流程中途取消不移动、不消耗
    T.withSkillRequests(room, "ziqiao__skill_weiwu072_1", {
      askToChoosePlayers = function(_, _, params)
        if params.prompt == "#ziqiao_fuhai-from" then return { owner } end
        return {}
      end,
      askToChooseCards = function() return {} end,
    }, function() room:damage { to = p, damage = 1 } end)
    lu.assertEquals(room:getCardOwner(weapon.id).id, owner.id)

    -- 移动装备区武器至唯一空栏相邻角色
    local stepPrompts = {}
    T.withSkillRequests(room, "ziqiao__skill_weiwu072_1", {
      askToChoosePlayers = function(_, _, params)
        table.insert(stepPrompts, params.prompt)
        if params.prompt == "#ziqiao_fuhai-from" then
          lu.assertTrue(table.contains(params.targets, owner))
          lu.assertFalse(table.contains(params.targets, right))
          return { owner }
        end
        lu.assertEquals(table.map(params.targets, function(to) return to.id end), { right.id })
        return { right }
      end,
      askToChooseCards = function(_, _, params)
        table.insert(stepPrompts, params.prompt)
        lu.assertEquals(params.flag.card_data, { { "$Equip", { weapon.id } } })
        return { weapon.id }
      end,
    }, function() room:damage { to = p, damage = 1 } end)
    lu.assertEquals(#stepPrompts, 3)
    lu.assertEquals(room:getCardOwner(weapon.id).id, right.id)
    lu.assertEquals(room:getCardArea(weapon.id), Card.PlayerEquip)

    -- 移动判定区延时锦囊牌（【乐不思蜀】）：左邻已有同名判定牌时仅可移给右邻
    local ownerJudge = give(room, owner, "indulgence")
    local leftJudge = give(room, left, "indulgence")
    room:moveCardTo(ownerJudge, Card.PlayerJudge, owner, fk.ReasonPut, "test", nil, true, owner)
    room:moveCardTo(leftJudge, Card.PlayerJudge, left, fk.ReasonPut, "test", nil, true, left)
    p.hp = p.maxHp
    T.withSkillRequests(room, "ziqiao__skill_weiwu072_1", {
      askToChoosePlayers = function(_, _, params)
        if params.prompt == "#ziqiao_fuhai-from" then return { owner } end
        lu.assertEquals(table.map(params.targets, function(to) return to.id end), { right.id })
        return { right }
      end,
      askToChooseCards = function(_, _, params)
        lu.assertEquals(params.flag.card_data, { { "$Judge", { ownerJudge.id } } })
        return { ownerJudge.id }
      end,
    }, function() room:damage { to = p, damage = 1 } end)
    lu.assertEquals(room:getCardOwner(ownerJudge.id).id, right.id)
    lu.assertEquals(room:getCardArea(ownerJudge.id), Card.PlayerJudge)
  end)
end

function Testziqiao_buchen_upper:testMojunAlliesShareAssetsOutsideTurnIncludingMixedDiscard()
  play("em_qun006", function(room, p, ally, other)
    local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.dongzhuo"
    room:setPlayerProperty(ally, "kingdom", "qun")
    room:setPlayerProperty(other, "kingdom", "wei")
    M.sync(room)
    local loot = give(room, other, "jink").id
    p:addToPile(M.pile, loot, true, M.source)
    lu.assertTrue(table.contains(ally:getHandlyIds(), loot), ("lord=%s,shown=%s,source=%s,ally=%s,entry=%s,pile=%d,assets=%d,handly=%d"):format(
      p.general,tostring(p:hasShownSkill(M.source)),tostring(p:hasSkill(M.source)),ally.kingdom,tostring(ally:hasSkill(M.entry)),#p:getPile(M.pile),#M.assets(ally),#ally:getHandlyIds()))
    lu.assertFalse(table.contains(other:getHandlyIds(), loot))
    lu.assertFalse(table.contains(p:getHandlyIds(), loot))
    ally:throwAllCards("h")
    local params = {min_num = 2, max_num = 2, cancelable = false, skill_name = "test",
      pattern = ".|.|.|hand", discard_mode = "effect"}
    lu.assertEquals(room:askToDiscard(ally, params), {})
    lu.assertTrue(table.contains(ally:getHandlyIds(), loot))

    local hand = give(room, ally, "slash").id
    params.discard_mode = "cost"
    local current = room.current
    room.current = ally
    lu.assertEquals(room:askToDiscard(ally, params), {})
    room.current = current
    local discarded = room:askToDiscard(ally, params)
    lu.assertEquals(#discarded, 2)
    lu.assertEquals(room:getCardArea(loot), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(hand), Card.DiscardPile)
    lu.assertEquals(#p:getPile(M.pile), 0)
  end)
end

function Testziqiao_buchen_upper:testLuanchangPeachAndWineShareQuotaAcrossPlayers()
  play("em_qun006", function(room, p, ally)
    p.phase = Player.Start
    T.withSkillRequests(
      room,
      "ziqiao__skill_em_qun006_2",
      { askToSkillInvoke = function() return true end },
      function() room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start }) end
    )
    local peach, wine = Fk:cloneCard("ziqiao__peach"), Fk:cloneCard("ziqiao__analeptic")
    lu.assertEquals(p:getMark("ziqiao_luanchang_active"), 1)
    local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    lu.assertTrue(Status.watches("ziqiao_luanchang_count-turn"), "计数变化应刷新角色状态")
    local function shown()
      local state = table.find(Status.forPlayer(p), function(s)
        return s.id == "ziqiao_luanchang_active"
      end)
      return state and state.value
    end
    lu.assertEquals(shown(), "", "乱常已生效且零值时显示技能名")
    for i, card in ipairs({ peach, wine, wine }) do
      local actor = i == 2 and ally or p
      lu.assertFalse(p:prohibitUse(card))
      room.logic:trigger(fk.CardUsing, actor, { from = actor, tos = {}, card = card })
      lu.assertEquals(shown(), i .. "/3")
    end
    lu.assertTrue(ally:prohibitUse(peach))
    lu.assertTrue(p:prohibitUse(wine))
    lu.assertEquals(p:getMark("ziqiao_luanchang_count-turn"), 3)
    lu.assertEquals(shown(), "3/3")
    room.logic:trigger(fk.TurnStart, p, {})
    lu.assertNil(shown())
    lu.assertFalse(ally:prohibitUse(peach))
  end)
end

function Testziqiao_buchen_upper:testQitianTiesGrantRangeButDoNotBlockResponse()
  play("em_qun006", function(room, p)
    local a, b = room.players[4], room.players[5]
    a.hp, b.hp = 9, 9
    lu.assertTrue(p:inMyAttackRange(a))
    lu.assertTrue(p:inMyAttackRange(b))
    local function use()
      local data = UseCardData:new { from = p, tos = { room.players[2] }, card = Fk:cloneCard("ziqiao__slash") }
      room.logic:trigger(fk.CardUsing, p, data)
      return data.disresponsiveList or {}
    end
    lu.assertEquals(use(), {})
    a.hp = 10
    lu.assertEquals(table.map(use(), function(to) return to.id end), { a.id })
  end)
end

function Testziqiao_buchen_upper:testJiliSecondDamageIncludingBeforeGeneralChange()
  play("han042", function(room, p, attacker)
    local turn = GameEvent.Turn:create(TurnData:new(attacker, "game_rule", {}))
    function turn:main()
      room:damage { from = attacker, to = p, damage = 1 }
      T.installDualGenerals(room, p, { main = "ziqiao_heg__qun050", deputy = "ziqiao_test__wei_2", kingdom = "qun" })
      local hp = p.hp
      room:damage { from = attacker, to = p, damage = 1 }
      lu.assertEquals(p.hp, hp)
      lu.assertNotEquals(p.general, "ziqiao_heg__qun050")
    end
    turn:exec()
  end)
end

function Testziqiao_buchen_upper:testHuilanEscalatesOnlyAfterEachRealHit()
  play("wujin080", function(room, p, ally, victim)
    room:setPlayerProperty(ally, "kingdom", "wu")
    local third = room.players[4]
    room:setPlayerProperty(third, "kingdom", "wu")
    for _, who in ipairs({ p, ally, third }) do
      who:setChainState(true)
    end
    victim:throwAllCards("he")
    victim.hp, victim.maxHp = 12, 12
    local damage = {}
    local nextAlly = { ally, third }
    local name = "ziqiao__skill_wujin080_2"
    T.withSkillRequests(room, name, {
      askToChoosePlayers = function() return { table.remove(nextAlly, 1) } end,
      askToUseVirtualCard = function(_, actor, params)
        local target = actor == p and room.players[8] or victim
        if actor == p then target:throwAllCards("he") end
        local card = Fk:cloneCard("ziqiao__slash")
        card.skillName = name
        table.insert(damage, target.hp)
        return { from = actor, tos = { target }, card = card }
      end,
    }, function() Fk.skills[name]:onUse(room, { from = p, tos = { p }, cards = {} }) end)
    lu.assertEquals(#damage, 3)
    lu.assertEquals(damage[2] - damage[3], 2)
    lu.assertEquals(victim.hp, 7)
    lu.assertFalse(third.chained)
  end)
end

function Testziqiao_buchen_upper:testMojunUseAndResponseKeepOriginalCardIdentity()
  play("em_qun006", function(room, p, ally, foe)
    local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.dongzhuo"
    room:setPlayerProperty(ally, "kingdom", "qun")
    M.sync(room)
    foe:throwAllCards("he")
    local slash, jink = give(room, p, "slash"), give(room, p, "jink")
    p:addToPile(M.pile, { slash.id, jink.id }, true, M.source)
    lu.assertTrue(table.contains(ally:getHandlyIds(), slash.id))
    room:responseCard { from = ally, card = jink }
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
    local hp = foe.hp
    room:useCard { from = ally, card = slash, tos = { foe }, extraUse = true }
    lu.assertEquals(foe.hp, hp - 1)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
  end)
end

function Testziqiao_buchen_upper:testEmptyQunAnswersSlashWithFlagJinkOutsideTurn()
  play("em_qun006", function(room, lord, ally, attacker)
    local mojun = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.dongzhuo"
    room:setPlayerProperty(ally, "kingdom", "qun")
    room.current, attacker.phase = attacker, Player.Play
    ally:throwAllCards("he")
    mojun.sync(room)
    local jink = give(room, lord, "jink").id
    lord:addToPile(mojun.pile, jink, true, mojun.source)
    local hp = ally.hp
    FkTest.setNextReplies(ally, {{card = jink}})
    room:useCard {from = attacker, tos = {ally}, card = Fk:cloneCard("ziqiao__slash")}
    lu.assertEquals(ally:getHandcardNum(), 0)
    lu.assertEquals(ally.hp, hp)
    lu.assertEquals(room:getCardArea(jink), Card.DiscardPile)
  end)
end

function Testziqiao_buchen_upper:testDaoyunRequiresPositiveCostAndFixesOneDirection()
  play("wei086", function(room, p, adjacent, far)
    room:setPlayerProperty(adjacent, "kingdom", "shu")
    room:setPlayerProperty(far, "kingdom", "shu")
    local id = give(room, p, "jink").id
    local sk = Fk.skills["ziqiao__skill_wei086_2"]
    lu.assertFalse(sk:targetFilter(p, adjacent, {}, {}))
    lu.assertTrue(sk:targetFilter(p, far, {}, {}))
    lu.assertTrue(sk:targetFilter(p, far, {}, { id }), "已选对应张数的牌后应能选中该目标")
    lu.assertTrue(sk:feasible(p, { far }, { id }), "目标与弃牌数一致时应可确认")
    lu.assertFalse(sk:feasible(p, { far }, {}), "未选够弃牌时不能确认")
    local hp = far.hp
    sk:onUse(room, { from = p, tos = { far }, cards = { id } })
    lu.assertEquals(room:getCardArea(id), Card.DiscardPile)
    lu.assertEquals(far.hp, hp - 1)
    lu.assertEquals(p:distanceTo(far), 1)
    lu.assertEquals(far:distanceTo(p), 2)
  end)
end

function Testziqiao_buchen_upper:testYichiTiedPointsOfDifferentColorsStillDraw()
  play("han042", function(room, p, to)
    p:throwAllCards("h")
    to:throwAllCards("h")
    give(room,p,"slash",Card.Heart)
    give(room,to,"jink",Card.Spade)
    p.hp,to.hp=2,3
    Fk.skills["ziqiao__skill_han042_2"]:onUse(room,{from=p,tos={to},cards={}})
    lu.assertEquals(p:getHandcardNum(),1)
    lu.assertTrue(to:isKongcheng())
  end)
end

function Testziqiao_buchen_upper:testXibieRequiresLethalDamageToAnotherAlly()
  play("shu017", function(room,p,to)
    T.installDualGenerals(room,p,{main="ziqiao_test__shu_1",deputy="ziqiao_heg__shu017",kingdom="shu"})
    room:setPlayerProperty(to,"kingdom","shu")
    local calls=0
    to.hp=3
    T.withSkillRequests(room,"ziqiao__skill_shu017_2",{
      askToSkillInvoke=function() calls=calls+1 return true end,
    },function()
      room:damage{to=to,damage=1}
      lu.assertEquals(calls,0)
      room:damage{to=to,damage=2}
      lu.assertEquals(to.hp,2)
      lu.assertEquals(calls,1)
    end)
  end)
end

function Testziqiao_buchen_upper:testHejiAcceptsPhysicalRedSlashAndRejectsConvertedOrSelf()
  play("wu086",function(room,p,to,from)
    local calls=0
    local sk="ziqiao__skill_wu086_1"
    local red=give(room,from,"slash")
    local converted=Fk:cloneCard("ziqiao__slash")
    converted:addSubcard(red)
    T.withSkillRequests(room,sk,{askToUseCard=function(_,who,params)
      lu.assertIs(who,p)
      lu.assertEquals(params.extra_data.exclusive_targets,{to.id})
      calls=calls+1
    end},function()
      for _,row in ipairs({{converted,to},{red,p},{red,to}}) do
        room.logic:trigger(fk.CardUseFinished,from,UseCardData:new{from=from,card=row[1],tos={row[2]}})
      end
    end)
    lu.assertEquals(calls,1)
  end)
end

function Testziqiao_buchen_upper:testHejiDrawsBeforeFollowUpUse()
  local skill=assert(Fk.skills["ziqiao__skill_wu086_1"])
  local effect
  for _,spec in ipairs(skill:getSkeleton().effect_spec_list or {}) do
    if spec[1]==fk.CardUseFinished then effect=spec[3] break end
  end
  lu.assertNotNil(effect and effect.on_use,"缺少合击的 CardUseFinished 效果")
  local counts,before,err={},nil,nil
  play("wu086",function(room,p)
    local originalUse=room.useCard
    local depth=0
    room.useCard=function(self,use)
      depth=depth+1
      table.insert(counts,p:getHandcardNum())
      if depth==1 then
        -- 模拟追击牌自身的 CardUseFinished 再次触发合击。
        local nested={getCostData=function() return {use={}} end}
        effect.on_use(skill,nested,p,p)
      end
      depth=depth-1
      return true
    end
    before=p:getHandcardNum()
    local fake={getCostData=function() return {use={}} end}
    local ok,e=pcall(effect.on_use,skill,fake,p,p)
    room.useCard=originalUse
    if not ok then err=e end
  end)
  lu.assertNil(err)
  lu.assertEquals(#counts,2)
  lu.assertEquals(counts[1],before+1,"第一次追击用牌前应先摸一张")
  lu.assertEquals(counts[2],counts[1]+1,"第二次追击用牌前应已摸到第一次的牌")
end

function Testziqiao_buchen_upper:testYueyuanNoTargetsAndTwoTargets()
  play("hanjin057",function(room,p,first,second)
    local sk="ziqiao__skill_hanjin057_1"
    local count=0
    T.withSkillRequests(room,sk,{
      askToChoosePlayers=function(_,who,args)
        count=count+1
        lu.assertEquals(args.min_num,2)
        return {first,second}
      end,
    },function()
      for _,tos in ipairs({{}, {first,second}}) do
        room.logic:trigger(fk.CardUseFinished,p,UseCardData:new{
          from=p,card=Fk:cloneCard("ziqiao__slash"),tos=tos,extra_data={ziqiao_yueyuan=p.id},
        })
      end
    end)
    lu.assertEquals(count,1)
    lu.assertTrue(first:isRemoved())
    lu.assertTrue(second:isRemoved())
  end)
end

function Testziqiao_buchen_upper:testFenchengCountsVoidedPaymentForNextThreshold()
  play("em_qun006", function(room, p, first, second)
    local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.dongzhuo"
    for i = 4, #room.players do room.players[i].dead = true end
    for _, to in ipairs({ first, second }) do
      room:setPlayerProperty(to, "kingdom", "qun")
      to.hp, to.maxHp = 9, 9
      to:throwAllCards("he")
    end
    p.hp, p.maxHp = 9, 9
    local guoan = give(room, first, "strengthen_state", Card.Heart)
    local one = give(room, second, "jink", Card.Spade)
    FkTest.setNextReplies(first, { FkTest.ReplyDiscard({ guoan.id }) })
    M.resolve(p, "ziqiao__mojun_fencheng")
    -- 上家的弃置对象有一张，下家须弃至少两张。
    lu.assertEquals(first.hp, 9)
    lu.assertEquals(second.hp, 7)
    lu.assertEquals(room:getCardArea(guoan.id), Card.Void)
    lu.assertTrue(table.contains(second:getCardIds('h'), one.id))
  end)
end

function Testziqiao_buchen_upper:testFenchengPreventedDiscardStillAvoidsDamageButDoesNotRaiseThreshold()
  play("em_qun006", function(room, p, first, second)
    local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.dongzhuo"
    for i = 4, #room.players do room.players[i].dead = true end
    for _, to in ipairs({first, second}) do
      to.hp, to.maxHp = 9, 9
      to:throwAllCards("he")
    end
    room:handleAddLoseSkills(first, "ziqiao__skill_shu007_2", nil, false, true)
    local sword = give(room, first, "qinggang_sword", Card.Spade)
    room:moveCardTo(sword, Card.PlayerEquip, first, fk.ReasonJustMove)
    local one = give(room, second, "jink", Card.Club)
    FkTest.setNextReplies(first, { FkTest.ReplyDiscard({sword.id}), FkTest.ReplyChooseCards({sword.id}) })
    FkTest.setNextReplies(second, { FkTest.ReplyDiscard({one.id}) })
    M.resolve(p, "ziqiao__mojun_fencheng")
    lu.assertEquals(room:getCardArea(sword.id), Card.PlayerEquip)
    lu.assertEquals(first.hp, 9)
    lu.assertEquals(room:getCardArea(one.id), Card.DiscardPile)
    lu.assertEquals(second.hp, 9)
  end)
end

function Testziqiao_buchen_upper:testMojunOptionsAreConsumedAcrossDifferentAllies()
  play("em_qun006",function(room,p,a,b)
    local M=require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.dongzhuo"
    for _,to in ipairs({a,b}) do room:setPlayerProperty(to,"kingdom","qun") end
    M.sync(room)
    for _,to in ipairs(room.players) do to.hp,to.maxHp=9,9 end
    local sk=Fk.skills[M.entry]
    local function activate(actor,choice)
      room.current,actor.phase=actor,Player.Play
      T.withSkillRequests(room,sk.name,{askToChoice=function(_,_,args)
        lu.assertTrue(table.contains(args.choices,choice))
        return choice
      end},function()
        T.withSkillRequests(room,choice,{
          askToDiscard=function() return {} end,
          askToUseCard=function() return nil end,
        },function() sk:onUse(room,{from=actor,tos={},cards={}}) end)
      end)
    end
    activate(a,"ziqiao__mojun_fencheng")
    lu.assertEquals(M.options(p),{"ziqiao__mojun_luanwu"})
    lu.assertFalse(M.canSacrifice(a))
    local hp=p.hp
    activate(b,"ziqiao__mojun_luanwu")
    lu.assertEquals(p.hp,hp-1)
    lu.assertFalse(M.canSacrifice(b))
    lu.assertEquals(M.options(p),{})
  end)
end

function Testziqiao_buchen_upper:testHuanchaoCannotTakeExistingTrickUntilItReturnsOutsideGame()
  play("jin086",function(room,p,other,victim)
    room:setBanner("all_kingdoms",{"wu","wei","shu","qun","jin","han"})
    room:setPlayerProperty(victim,"kingdom","qun")
    local id=assert(table.find(room.void,function(i) return Fk:getCardById(i,true).name=="ziqiao__luanwu_chaos" end))
    room:obtainCard(other,id,true,fk.ReasonJustMove)
    local invokes=0
    T.withSkillRequests(room,"ziqiao__skill_jin086_1",{
      askToSkillInvoke=function() invokes=invokes+1 return true end,
    },function()
      room.logic:trigger(fk.Deathed,victim,{})
      lu.assertEquals(invokes,0)
      lu.assertEquals(room:getCardOwner(id).id,other.id)
      room:throwCard(id,"test",other,other)
      lu.assertEquals(room:getCardArea(id),Card.Void)
      room.logic:trigger(fk.Deathed,victim,{})
      lu.assertEquals(invokes,1)
      lu.assertEquals(room:getCardOwner(id).id,p.id)
      room:throwCard(id,"test",p,p)
      room.logic:trigger(fk.Deathed,victim,{})
      lu.assertEquals(invokes,1)
    end)
  end)
end

function Testziqiao_buchen_upper:testHuanchaoMarksWildSeenAndTakesLuoshuiOnWildDeath()
  play("jin086",function(room,p,other,victim)
    local Cards=require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
    room:setBanner("all_kingdoms",{"wu","wei","shu","qun","jin","han"})
    room:setPlayerProperty(victim,"kingdom","wild")
    room:setPlayerMark(victim,"__heg_kingdom","wild")
    room:setTag(Cards.WILD_SEEN_TAG,false)
    local id=assert(table.find(room.void,function(i)
      return Fk:getCardById(i,true).name=="ziqiao__luoshui_zhishi"
    end))
    local invokes=0
    T.withSkillRequests(room,"ziqiao__skill_jin086_1",{
      askToSkillInvoke=function() invokes=invokes+1 return true end,
    },function()
      room.logic:trigger(fk.Deathed,victim,{})
    end)
    lu.assertEquals(invokes,1,"野心家死亡应触发还朝")
    lu.assertTrue(Cards.wildSeen(room),"野心家死亡应满足洛水之誓池门槛")
    lu.assertEquals(room:getCardOwner(id).id,p.id,"还朝应取得洛水之誓")
  end)
end

function Testziqiao_buchen_upper:testFengyangPreventsOnlyFirstEquipmentLossForEachEnemy()
  play("wu086",function(room,p,ally,enemy)
    room:setPlayerProperty(ally,"kingdom","wu")
    room:setPlayerProperty(enemy,"kingdom","shu")
    local other=room.players[5]
    room:setPlayerProperty(other,"kingdom","wei")
    local id=give(room,ally,"crossbow").id
    room:moveCardIntoEquip(ally,id,"test",true,ally)
    room:throwCard(id,"test",ally,enemy)
    lu.assertEquals(room:getCardArea(id),Card.PlayerEquip)
    room:throwCard(id,"test",ally,other)
    lu.assertEquals(room:getCardArea(id),Card.PlayerEquip)
    room:throwCard(id,"test",ally,enemy)
    lu.assertEquals(room:getCardArea(id),Card.DiscardPile)
  end)
end

function Testziqiao_buchen_upper:testKongyinRequiresEquipmentToEnterDiscardFromAnOwner()
  play("jinqun078",function(room,p,other)
    local id=give(room,other,"crossbow").id
    room:moveCardTo(id,Card.Processing,nil,fk.ReasonUse,"test")
    room:moveCardTo(id,Card.DiscardPile,nil,fk.ReasonUse,"test")
    lu.assertEquals(room:getCardArea(id),Card.DiscardPile)
    local nextId=give(room,other,"crossbow").id
    room:throwCard(nextId,"test",other,other)
    lu.assertEquals(room:getCardArea(nextId),Card.PlayerEquip)
    lu.assertEquals(room:getCardOwner(nextId).id,p.id)
  end)
end

function Testziqiao_buchen_upper:testKongyinIgnoresLordFenghuoSpecialPileAndJudgeArea()
  local LordWu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
  play("jinqun078", function(room, p, lord, attacker)
    p:throwAllCards("he")
    T.installDualGenerals(room, lord, {
      main = LordWu.LORD, deputy = "ziqiao_test__wu_2", kingdom = "wu",
    })
    -- 1. 君孙权受牌伤害后从缘江烽火图移去装备牌“烽火”，向秀不应触发空吟
    local spear = room:printCard("ziqiao__spear", Card.Spade, 12)
    lord:addToPile(LordWu.PILE, spear.id, true, LordWu.FLAG)
    lu.assertEquals(lord:getPile(LordWu.PILE), { spear.id })
    local slash = room:printCard("ziqiao__slash", Card.Heart, 7)
    room:damage { from = attacker, to = lord, damage = 1, card = slash }
    lu.assertEquals(lord:getPile(LordWu.PILE), {}, "君孙权受牌伤害后应移去烽火")
    lu.assertEquals(room:getCardArea(spear.id), Card.DiscardPile, "烽火移去置入弃牌堆不应被向秀空吟装备")
    lu.assertEquals(p:getCardIds("e"), {})

    -- 2. 其他角色判定区内的装备牌置入弃牌堆，向秀不应触发空吟
    local judgeEquip = room:printCard("ziqiao__blade", Card.Spade, 5)
    room:moveCardTo(judgeEquip.id, Card.PlayerJudge, attacker, fk.ReasonJustMove, "test")
    room:moveCardTo(judgeEquip.id, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, "test")
    lu.assertEquals(room:getCardArea(judgeEquip.id), Card.DiscardPile, "判定区牌置入弃牌堆不应触发空吟")
    lu.assertEquals(p:getCardIds("e"), {})

    -- 3. 对照：其他角色装备区的装备被弃置入弃牌堆时，向秀仍正常触发空吟
    local shield = room:printCard("ziqiao__nioh_shield", Card.Club, 2)
    room:moveCardIntoEquip(attacker, shield.id, "test", true, attacker)
    room:throwCard(shield.id, "test", attacker, attacker)
    lu.assertEquals(room:getCardArea(shield.id), Card.PlayerEquip)
    lu.assertEquals(room:getCardOwner(shield.id).id, p.id)
  end)
end

function Testziqiao_buchen_upper:testZhuhaiRequiresDiscardBeforeTargetCanPlayJink()
  play("shu017",function(room,p,to)
    local name="ziqiao__skill_shu017_1"
    local slash=Fk:cloneCard("ziqiao__slash")
    local function effect()
      return CardEffectData:new{card=slash,from=p,to=to,tos={to},extra_data={ziqiao_zhuhai=to.id}}
    end
    local prompts=0
    T.withSkillRequests(room,name,{askToDiscard=function()
      prompts=prompts+1
      if prompts==1 then return {} end
      local id=give(room,to,"jink").id
      room:throwCard(id,name,to,to)
      return {id}
    end},function()
      local first=effect()
      room.logic:trigger(fk.PreCardEffect,to,first)
      lu.assertTrue(first:isDisresponsive(to))
      local nextEffect=effect()
      room.logic:trigger(fk.PreCardEffect,to,nextEffect)
      lu.assertFalse(not not nextEffect:isDisresponsive(to))
      lu.assertEquals(prompts,2)

      local sp = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
      room:setPlayerMark(to, sp.QIANYA_MARK, 1)
      local nullified = effect()
      room.logic:trigger(fk.PreCardEffect, to, nullified)
      lu.assertTrue(nullified:isNullified())
      lu.assertEquals(prompts, 2, "谦雅已令杀无效时不再询问诛害弃牌")
    end)
  end)
end

function Testziqiao_buchen_upper:testWenjiMarksOnlyObtainedCardPrivatelyAndClearsOnUseOrTurnEnd()
  play("qunshu072", function(room, p, donor, bystander)
    local CardMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.card_marks"
    local sk = "ziqiao__skill_qunshu072_1"
    p:throwAllCards("he")
    donor:throwAllCards("he")
    room:setPlayerProperty(donor, "kingdom", p.kingdom)
    local normalSlash = give(room, p, "slash", Card.Spade)
    local wenjiSlash = give(room, donor, "slash", Card.Spade)

    local packets = {}
    local broadcast = room.doBroadcastNotify
    room.doBroadcastNotify = function(self, cmd, payload, recipients, ...)
      if cmd == "SetCardMark" and payload[2] == CardMarks.WENJI_DISPLAY then
        table.insert(packets, {
          card = payload[1],
          val = payload[3],
          ids = table.map(recipients or self.players, function(pl) return pl.id end),
        })
      end
      return broadcast(self, cmd, payload, recipients, ...)
    end
    local ok, err = pcall(function()
      T.withSkillRequests(room, sk, {
        askToChoosePlayers = function() return { donor } end,
        askToCards = function(_, who)
          lu.assertIs(who, donor)
          return { wenjiSlash.id }
        end,
      }, function()
        p.phase = Player.Play
        room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Play })
      end)

      lu.assertEquals(Fk:translate(CardMarks.WENJI_DISPLAY), "问计")
      lu.assertEquals(wenjiSlash:getMark(CardMarks.WENJI_DISPLAY), 1)
      lu.assertEquals(normalSlash:getMark(CardMarks.WENJI_DISPLAY), 0)
      lu.assertEquals(packets, { { card = wenjiSlash.id, val = 1, ids = { p.id } } })
      lu.assertFalse(bystander:cardVisible(wenjiSlash.id))

      -- 对照使用：普通同名【杀】可被响应；受〖问计〗标记的【杀】不可被响应，且离手进入处理区/弃牌堆后清除标记。
      local normalUse = UseCardData:new { from = p, tos = { bystander }, card = normalSlash }
      room.logic:trigger(fk.CardUsing, p, normalUse)
      lu.assertFalse(table.contains(normalUse.disresponsiveList or {}, bystander))

      local wenjiUse = UseCardData:new { from = p, tos = { bystander }, card = wenjiSlash }
      room.logic:trigger(fk.CardUsing, p, wenjiUse)
      lu.assertTrue(table.contains(wenjiUse.disresponsiveList or {}, bystander))

      room:throwCard({ wenjiSlash.id }, "test", p, p)
      lu.assertEquals(wenjiSlash:getMark(CardMarks.WENJI_DISPLAY), 0)
      lu.assertEquals(packets[#packets], { card = wenjiSlash.id, val = 0, ids = { p.id } })

      -- 若本回合重新回到刘琦手牌仍显示标记，回合结束后彻底清除。
      room:obtainCard(p, wenjiSlash, false, fk.ReasonJustMove)
      lu.assertEquals(wenjiSlash:getMark(CardMarks.WENJI_DISPLAY), 1)
      room.logic:trigger(fk.TurnEnd, p, {})
      lu.assertEquals(wenjiSlash:getMark(CardMarks.WENJI_DISPLAY), 0)
    end)
    room.doBroadcastNotify = broadcast
    if not ok then error(err, 0) end
  end)
end

return { name = "ziqiao_buchen_upper" }
