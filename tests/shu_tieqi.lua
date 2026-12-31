-- 蜀势力第六批：铁骑。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local Tieqi = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.tieqi"

local TIEQI = "ziqiao__skill_shu006_2"
local DEFAULT_KINGDOMS = { "shu", "shu", "shu", "shu", "shu", "shu", "shu", "shu" }
local function room() return FkTest.room end
local function p(n) return room().players[n] end
local function inRoom(fn) local r; FkTest.runInRoom(function() r = fn() end); return r end
local function give(player, name, suit, number)
  local id
  inRoom(function()
    local card = room():printCard(name, suit or Card.Spade, number or 7)
    room():obtainCard(player, card, false, fk.ReasonJustMove)
    id = card.id
  end)
  return id
end
local function clearCards(player)
  inRoom(function()
    local ids = player:getCardIds("hej")
    if #ids > 0 then room():moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false) end
  end)
end
local function prepare()
  Fk.currentResponsePattern = nil
  local r = support.initZiqiaoRoom()
  inRoom(function() skill_test.installBlankGenerals(r, DEFAULT_KINGDOMS) end)
  return r
end
local function teardown() Fk.currentResponsePattern = nil; support.clearRoom() end

Testziqiao_shu_tieqi = { setup = prepare, tearDown = teardown }

local function setupFighters()
  local p1, p2 = p(1), p(2)
  inRoom(function()
    skill_test.installDualGenerals(room(), p1, { main = "ziqiao_heg__shu006", deputy = "ziqiao_heg__shu002", kingdom = "shu" })
    skill_test.installDualGenerals(room(), p2, { main = "ziqiao_heg__shu014", deputy = "ziqiao_heg__shu001", kingdom = "shu" })
  end)
  return p1, p2
end

local function setupLordFighter()
  local p1, p2 = p(1), p(2)
  inRoom(function()
    skill_test.installDualGenerals(room(), p1, { main = "ziqiao_heg__shu006", deputy = "ziqiao_heg__shu002", kingdom = "shu" })
    skill_test.installDualGenerals(room(), p2, { main = "ziqiao_heg__em_shu001", deputy = "ziqiao_heg__shu001", kingdom = "shu" })
  end)
  return p1, p2
end

local function tieqiStatus(player, own)
  return table.find(SkillStatus.forPlayer(player, own), function(state) return state.id == Tieqi.POSITIONS end)
end

function Testziqiao_shu_tieqi:testTieqiInvalidatesSelectedPositionAndAllowsJinkAfterFullDiscard()
  local p1, p2 = setupFighters()
  clearCards(p1)
  clearCards(p2)
  local slash = give(p1, "ziqiao__slash", Card.Spade, 8)
  local heart1 = give(p2, "ziqiao__jink", Card.Heart, 3)
  local heart2 = give(p2, "ziqiao__peach", Card.Heart, 4)
  local spadeJink = give(p2, "ziqiao__jink", Card.Spade, 5)
  local sword = give(p2, "ziqiao__qinggang_sword", Card.Heart, 6)
  inRoom(function()
    room():moveCardIntoEquip(p2, sword, "test", true, p2)
    room().current = p1
    p1.phase = Player.Play
    p2.hp = p2.maxHp
    Cards.grant(room(), p2.general, "ziqiao__skill_shu002_1")
    lu.assertTrue(p2:hasSkill("ziqiao__skill_shu002_1"))
    room():moveCardTo(room():printCard("ziqiao__jink", Card.Heart, 6), Card.DrawPile)
  end)
  local options
  FkTest.setRoomBreakpoint(p1, "AskForOptions", function(data)
    if data[5] == TIEQI then options = table.simpleClone(data[1]) end
    return false
  end)
  FkTest.setNextReplies(p1, { { "#ziqiao__skill_shu006_2-main" } })
  FkTest.setNextReplies(p2, { FkTest.ReplyCard(Fk:getCardById(spadeJink)) })
  skill_test.withSkillRequests(room(), TIEQI, {
    askToSkillInvoke = function() error("铁骑应直接询问武将牌位置") end,
    askToDiscard = function(self, player, params, original)
      if params.skill_name == TIEQI then
        lu.assertTrue(params.skip)
        lu.assertTrue(params.include_equip)
        lu.assertEquals(params.min_num, 3)
        lu.assertEquals(params.max_num, 3)
        return { heart1, heart2, sword }
      end
      return original(self, player, params)
    end,
  }, function()
    inRoom(function()
      room():useCard(UseCardData:new {
        from = p1, tos = { p2 }, card = Fk:getCardById(slash), extra_data = {},
      })
    end)
  end)
  lu.assertEquals(room():getCardArea(sword), Card.DiscardPile)
  lu.assertEquals(options, { "#ziqiao__skill_shu006_2-main", "#ziqiao__skill_shu006_2-deputy" })
  lu.assertEquals(p2.hp, p2.maxHp) -- 弃干净后仍可用黑桃闪响应
  lu.assertFalse(p2:hasSkill("ziqiao__skill_shu014_2")) -- 主将再起失效
  lu.assertFalse(p2:hasSkill("ziqiao__skill_shu002_1")) -- 后天附于主将牌的仁德也失效
  lu.assertTrue(table.contains(p2:getTableMark("ziqiao_shu_tieqi_public-turn"), "ziqiao__skill_shu002_1"))
  lu.assertTrue(p2:hasSkill("ziqiao__skill_shu014_1")) -- 锁定祸首不受影响
  lu.assertTrue(p2:hasSkill("ziqiao__skill_shu001_1")) -- 未选副将不受影响
  local name = Fk:translate(p2.general)
  lu.assertEquals(tieqiStatus(p2).value, "主将")
  lu.assertEquals(tieqiStatus(p2).description, name .. "的非锁定技失效。")
  inRoom(function() room():handleAddLoseSkills(p2, "ziqiao__skill_shu002_1") end)
  lu.assertTrue(p2:hasSkill("ziqiao__skill_shu002_1")) -- 角色单独获得的同名技能仍生效
  lu.assertFalse(table.contains(p2:getTableMark("ziqiao_shu_tieqi_public-turn"), "ziqiao__skill_shu002_1"))
end

function Testziqiao_shu_tieqi:testEmptyHandCannotPayWithMatchingEquipmentAlone()
  local p1, p2 = setupFighters()
  clearCards(p1)
  clearCards(p2)
  local slash = give(p1, "ziqiao__slash", Card.Spade, 8)
  local sword = give(p2, "ziqiao__qinggang_sword", Card.Heart, 6)
  inRoom(function()
    room().current, p1.phase, p2.hp = p1, Player.Play, p2.maxHp
    room():moveCardIntoEquip(p2, sword, "test", true, p2)
    room():moveCardTo(room():printCard("ziqiao__jink", Card.Heart, 6), Card.DrawPile)
  end)
  lu.assertTrue(p2:isKongcheng())
  FkTest.setNextReplies(p1, { { "#ziqiao__skill_shu006_2-main" } })
  skill_test.withSkillRequests(room(), TIEQI, {
    askToDiscard = function() error("无手牌可展示，不能只弃装备") end,
  }, function()
    inRoom(function()
      room():useCard(UseCardData:new { from = p1, tos = { p2 }, card = Fk:getCardById(slash) })
    end)
  end)
  lu.assertEquals(p1:usedSkillTimes(TIEQI, Player.HistoryGame), 1)
  lu.assertEquals(room():getCardArea(sword), Card.PlayerEquip)
  lu.assertEquals(p2.hp, p2.maxHp - 1)
end

function Testziqiao_shu_tieqi:testMatchingEquipmentCannotBeOmitted()
  local p1, p2 = setupFighters()
  clearCards(p1)
  clearCards(p2)
  local slash = give(p1, "ziqiao__slash")
  local heart = give(p2, "ziqiao__peach", Card.Heart, 4)
  local jink = give(p2, "ziqiao__jink", Card.Spade, 5)
  local sword = give(p2, "ziqiao__qinggang_sword", Card.Heart, 6)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    p2.hp = p2.maxHp
    room():moveCardIntoEquip(p2, sword, "test", true, p2)
    room():moveCardTo(room():printCard("ziqiao__jink", Card.Heart, 6), Card.DrawPile)
  end)
  FkTest.setNextReplies(p1, { { "#ziqiao__skill_shu006_2-main" } })
  FkTest.setNextReplies(p2, { FkTest.ReplyCard(Fk:getCardById(jink)) })
  skill_test.withSkillRequests(room(), TIEQI, {
    askToDiscard = function() return { heart } end,
  }, function()
    inRoom(function()
      room():useCard(UseCardData:new { from = p1, tos = { p2 }, card = Fk:getCardById(slash) })
    end)
  end)
  lu.assertEquals(p2.hp, p2.maxHp - 1)
  lu.assertEquals(room():getCardArea(heart), Card.PlayerHand)
  lu.assertEquals(room():getCardArea(sword), Card.PlayerEquip)
end

function Testziqiao_shu_tieqi:testTieqiSparesLordSkillButInvalidatesOtherSkills()
  local p1, p2 = setupLordFighter()
  clearCards(p1)
  clearCards(p2)
  local slash = give(p1, "ziqiao__slash", Card.Spade, 8)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    p2.hp = p2.maxHp
    room():moveCardTo(room():printCard("ziqiao__jink", Card.Heart, 6), Card.DrawPile)
    lu.assertTrue(p2:hasSkill("ziqiao__skill_em_shu001_1"))
    lu.assertTrue(p2:hasSkill("ziqiao__skill_em_shu001_2"))
    lu.assertTrue(p2:hasSkill("ziqiao__skill_em_shu001_3"))
  end)
  FkTest.setNextReplies(p1, { { "#ziqiao__skill_shu006_2-main" } })
  skill_test.withSkillRequests(room(), TIEQI, {
    askToSkillInvoke = function() error("铁骑应直接询问武将牌位置") end,
  }, function()
    inRoom(function()
      room():useCard(UseCardData:new { from = p1, tos = { p2 }, card = Fk:getCardById(slash), extra_data = {} })
    end)
  end)
  lu.assertTrue(p2:hasSkill("ziqiao__skill_em_shu001_1"), "君主技带锁定技标签，不应被铁骑失效")
  lu.assertTrue(p2:hasSkill("ziqiao__skill_em_shu001_2")) -- 天钺本身是锁定技
  lu.assertFalse(p2:hasSkill("ziqiao__skill_em_shu001_3"), "同一武将牌的非锁定技仍应失效")
end

function Testziqiao_shu_tieqi:testAllImplementedLordSkillsCarryCompulsoryTag()
  local versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
  for lord, entry in pairs(versions.lords) do
    if Fk.generals[lord].package.extensionName == "ziqiao_hanjin" and lord:startsWith("ziqiao_heg__") then
      lu.assertNotNil(entry.lordSkill, lord)
      lu.assertTrue(Fk.skills[entry.lordSkill]:hasTag(Skill.Compulsory), lord)
    end
  end
end

function Testziqiao_shu_tieqi:testTieqiHiddenDeputySelectedAndStillInvalidAfterReveal()
  local p1, p2 = setupFighters()
  clearCards(p1)
  clearCards(p2)
  local slash = give(p1, "ziqiao__slash", Card.Spade, 8)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    p2.deputyGeneral = "anjiang"
    room():setPlayerMark(p2, "__heg_deputy", "ziqiao_heg__shu001")
    room():moveCardTo(room():printCard("ziqiao__jink", Card.Heart, 6), Card.DrawPile)
  end)
  FkTest.setNextReplies(p1, { TIEQI })
  skill_test.withSkillRequests(room(), TIEQI, {
    askToSkillInvoke = function() error("铁骑应直接询问武将牌位置") end,
    askToOptions = function(self, player, params, original)
      if params.skill_name == TIEQI then return { "#ziqiao__skill_shu006_2-deputy" } end
      return original(self, player, params)
    end,
    askToDiscard = function(self, player, params, original)
      if params.skill_name == TIEQI then return {} end
      return original(self, player, params)
    end,
  }, function()
    inRoom(function()
      room():useCard(UseCardData:new { from = p1, tos = { p2 }, card = Fk:getCardById(slash), extra_data = {} })
    end)
  end)
  lu.assertFalse(p2:hasSkill("ziqiao__skill_shu001_1")) -- 暗副将被选后失效
  lu.assertTrue(p2:hasSkill("ziqiao__skill_shu014_1")) -- 主将锁定不受影响
  local owner = cbor.decode(room():serialize(p2).players[p2.id].mark)
  local other = cbor.decode(room():serialize(p1).players[p2.id].mark)
  lu.assertTrue(table.contains(owner["ziqiao_shu_tieqi_private-turn"], "ziqiao__skill_shu001_1"))
  lu.assertNil(other["ziqiao_shu_tieqi_private-turn"])
  lu.assertNil(other["ziqiao_shu_tieqi_public-turn"])
  lu.assertEquals(tieqiStatus(p2).value, "副将")
  lu.assertEquals(tieqiStatus(p2).description, "副将牌的非锁定技失效。")
  lu.assertEquals(tieqiStatus(p2, true).value, "副将")
  lu.assertEquals(tieqiStatus(p2, true).description, Fk:translate("ziqiao_heg__shu001") .. "的非锁定技失效。")
  inRoom(function()
    local r, observed = room()
    local observer = {
      getId = function() return 999 end,
      getScreenName = function() return "铁骑旁观" end,
      doNotify = function(_, command, data)
        if command == "Observe" then observed = cbor.decode(data) end
      end,
    }
    -- The core uses the first seat as the initial spectator view.
    r.players[1], r.players[2] = p2, p1
    local ok, err = pcall(r.tellRoomToObserver, r, observer)
    r.players[1], r.players[2] = p1, p2
    if ok then table.remove(r.observers) else error(err, 0) end
    lu.assertNil(cbor.decode(observed.players[p2.id].mark)["ziqiao_shu_tieqi_private-turn"])
  end)
  -- 后续明置仍依据同一位置记录失效。
  inRoom(function() p2.deputyGeneral = "ziqiao_heg__shu001" end)
  lu.assertFalse(p2:hasSkill("ziqiao__skill_shu001_1"))
  lu.assertEquals(tieqiStatus(p2).value, "副将")
  lu.assertEquals(tieqiStatus(p2).description, Fk:translate("ziqiao_heg__shu001") .. "的非锁定技失效。")
  inRoom(function() room():addTableMarkIfNeed(p2, Tieqi.POSITIONS, "main") end)
  lu.assertEquals(tieqiStatus(p2).value, "双将")
  lu.assertEquals(#tieqiStatus(p2).description:split("\n"), 2)
end

function Testziqiao_shu_tieqi:testTieqiNoMatchingCardCannotRespond()
  local p1, p2 = setupFighters()
  clearCards(p1)
  clearCards(p2)
  local slash = give(p1, "ziqiao__slash", Card.Spade, 8)
  local spadeJink = give(p2, "ziqiao__jink", Card.Spade, 5)
  inRoom(function()
    room().current = p1
    p1.phase = Player.Play
    p2.hp = p2.maxHp
    room():moveCardTo(room():printCard("ziqiao__jink", Card.Heart, 6), Card.DrawPile)
  end)
  FkTest.setNextReplies(p1, { TIEQI })
  FkTest.setNextReplies(p2, { "", FkTest.ReplyCard(Fk:getCardById(spadeJink)) })
  local asked = 0
  skill_test.withSkillRequests(room(), TIEQI, {
    askToSkillInvoke = function() error("铁骑应直接询问武将牌位置") end,
    askToOptions = function(self, player, params, original)
      if params.skill_name == TIEQI then return { "#ziqiao__skill_shu006_2-main" } end
      return original(self, player, params)
    end,
    askToDiscard = function(self, player, params, original)
      asked = asked + 1
      lu.assertIs(player, p2)
      lu.assertTrue(params.cancelable)
      lu.assertEquals(params.pattern, ".|.|heart")
      return original(self, player, params)
    end,
  }, function()
    inRoom(function()
      room():useCard(UseCardData:new { from = p1, tos = { p2 }, card = Fk:getCardById(slash), extra_data = {} })
    end)
  end)
  lu.assertEquals(asked, 1, "有暗手牌时必须询问，无论是否匹配花色")
  lu.assertEquals(p2.hp, p2.maxHp - 1) -- 无同花色手牌，不能支付，不能闪
end

return { name = "ziqiao_shu_tieqi" }
