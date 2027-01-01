-- WU017 蒋钦：尚义、鸟翔定向验收。
-- 正式编号 ziqiao_heg__wu017；数据由阵包 fragment 经中央入口合并。
local H = require "packages.hegemony.util"
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")

local JIANGQIN = "ziqiao_heg__wu017"
local SHANGYI = "ziqiao__skill_wu017_1"
local NIAOXIANG = "ziqiao__skill_wu017_2"
local BLANK_DEPUTY = "ziqiao_test__wu_2"

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function p(n) return FkTest.room.players[n] end

local function give(player, name, suit, number)
  local id
  inRoom(function()
    local card = FkTest.room:printCard(name, suit or Card.Spade, number or 7)
    FkTest.room:obtainCard(player, card, false, fk.ReasonJustMove)
    id = card.id
  end)
  return id
end

local function clearZone(player, zone)
  local ids = player:getCardIds(zone)
  if #ids > 0 then
    FkTest.room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove,
      "test", nil, false)
  end
end

local function prepare(kingdoms)
  Fk.currentResponsePattern = nil
  local room = support.createRoom {
    mode = "ziqiao_heg_mode",
    realSelection = true,
    settings = {
      ziqiao_faction_ban_enabled = false,
    },
  }
  inRoom(function()
    skill_test.installBlankGenerals(room, kingdoms)
    skill_test.installDualGenerals(room, room.players[1], {
      main = JIANGQIN, deputy = BLANK_DEPUTY, kingdom = "wu",
    })
    room.players[1]:revealGeneral(false)
    for _, player in ipairs(room.players) do clearZone(player, "he") end
  end)
  return room
end

Testziqiao_wu017_jiangqin = {
  setup = function() prepare({ "wu", "wu", "wu", "wu", "wei", "wei", "wei", "wei" }) end,
  tearDown = function()
    Fk.currentResponsePattern = nil
    support.clearRoom()
  end,
}

function Testziqiao_wu017_jiangqin:testFormalRegistration()
  local general = assert(Fk.generals[JIANGQIN])
  lu.assertEquals(general.trueName, "蒋钦")
  lu.assertEquals(general.maxHp, 4)
  lu.assertEquals(general.gender, General.Male)
  lu.assertEquals(general.kingdom, "wu")
  lu.assertTrue(general:isCompanionWith(Fk.generals["ziqiao_heg__wu013"]))
  lu.assertTrue(general:isCompanionWith(Fk.generals["ziqiao_heg__wu003"]))
  lu.assertTrue(table.contains(general:getSkillNameList(), SHANGYI))
  lu.assertTrue(table.contains(general:getSkillNameList(), NIAOXIANG))
  inRoom(function() lu.assertTrue(Fk:canUseGeneral(JIANGQIN)) end)
end

function Testziqiao_wu017_jiangqin:testClientPlayCardChecksShangyiTargets()
  local room, actor = FkTest.room, p(1)
  inRoom(function() room:setPlayerProperty(actor, "phase", Player.Play) end)

  local function checkButton(expected)
    FkTest.runInClient(function()
      local client = Fk:currentRoom()
      local me = client:getPlayerById(actor.id)
      local handler = client.request_handlers.PlayCard:new(me)
      lu.assertEquals(handler:skillButtonValidity(SHANGYI), expected)
    end)
  end

  checkButton(true)
  inRoom(function()
    for _, other in ipairs(room.players) do
      if other ~= actor then room:setPlayerMark(other, MarkEnum.PlayerRemoved .. "-turn", 1) end
    end
  end)
  checkButton(false)
end

function Testziqiao_wu017_jiangqin:testShangyiActiveViewsAndDiscardsOnePerBlackSuit()
  local room, player, target = FkTest.room, p(1), p(2)
  give(player, "ziqiao__jink", Card.Heart, 2)
  local spade = give(target, "ziqiao__jink", Card.Spade, 3)
  local club = give(target, "ziqiao__jink", Card.Club, 4)
  local heart = give(target, "ziqiao__jink", Card.Heart, 5)
  inRoom(function()
    room.current = player
    player.phase = Player.Play
    room:setBanner("RoundCount", 1)
  end)
  local skill = assert(Fk.skills[SHANGYI])
  local views = 0
  skill_test.withSkillRequests(room, SHANGYI, {
    viewCards = function(self, who, params, original)
      if params.skill_name ~= SHANGYI then return original(self, who, params) end
      lu.assertIs(who, target)
      views = views + 1
      return nil
    end,
    askToChooseCardsAndChoice = function(self, who, params, original)
      if params.skill_name ~= SHANGYI then return original(self, who, params) end
      lu.assertIs(who, player)
      lu.assertItemsEquals(params.all_cards, { spade, club, heart })
      lu.assertItemsEquals(params.cards, { spade, club })
      return { spade, club }, "#ziqiao__skill_wu017_1-confirm-discard"
    end,
  }, function()
    inRoom(function()
      lu.assertTrue(skill:canUse(player))
      room:useSkill(player, skill, function()
        skill:onUse(room, { from = player, cards = {}, tos = { target } })
      end, { from = player, cards = {}, tos = { target } })
    end)
  end)

  lu.assertEquals(views, 1, "只有目标观看发动者手牌使用纯观看请求")
  lu.assertEquals(room:getCardArea(spade), Card.DiscardPile)
  lu.assertEquals(room:getCardArea(club), Card.DiscardPile)
  lu.assertEquals(room:getCardArea(heart), Card.PlayerHand)
  lu.assertEquals(player:getMark("ziqiao__skill_wu017_1_active-phase"), 1)
  inRoom(function() lu.assertFalse(skill:canUse(player), "主动入口本阶段限一次") end)
end

function Testziqiao_wu017_jiangqin:testShangyiResponseEntryUsesCardSource()
  local room, player, source = FkTest.room, p(1), p(2)
  local slash = give(source, "ziqiao__slash", Card.Spade, 6)
  local jink = give(player, "ziqiao__jink", Card.Heart, 7)
  give(player, "ziqiao__peach", Card.Heart, 9) -- 响应后仍有手牌可供对方观看
  give(source, "ziqiao__jink", Card.Spade, 8)
  local skill = assert(Fk.skills[SHANGYI])
  local viewed = {}
  skill_test.withSkillRequests(room, SHANGYI, {
    askToSkillInvoke = function(self, who, params, original)
      if params.skill_name == SHANGYI then return true end
      return original(self, who, params)
    end,
    viewCards = function(self, who, params, original)
      if params.skill_name ~= SHANGYI then return original(self, who, params) end
      table.insert(viewed, who)
      return nil
    end,
    askToChooseCardsAndChoice = function(self, who, params, original)
      if params.skill_name ~= SHANGYI then return original(self, who, params) end
      return {}, "#ziqiao__skill_wu017_1-end"
    end,
  }, function()
    FkTest.setNextReplies(player, { { card = jink } })
    inRoom(function()
      room:useCard {
        from = source,
        tos = { player },
        card = Fk:getCardById(slash),
      }
    end)
  end)
  lu.assertTrue(#viewed >= 1)
  lu.assertIs(viewed[1], source, "响应入口先让牌的使用者观看发动者手牌")
end

function Testziqiao_wu017_jiangqin:testNiaoxiangAddsOneJinkToExistingRequirement()
  Fk.currentResponsePattern = nil
  local room = support.createRoom {
    mode = "ziqiao_heg_mode",
    realSelection = true,
    settings = {
      ziqiao_faction_ban_enabled = false,
    },
  }
  local holder, user, victim
  inRoom(function()
    -- 座位：p1=围攻者、p2=被围攻者、p3=另一围攻者。
    skill_test.installBlankGenerals(room, { "wu", "wei", "wu", "wu", "wu", "wu", "wu", "wu" })
    skill_test.installDualGenerals(room, room.players[1], {
      main = JIANGQIN, deputy = BLANK_DEPUTY, kingdom = "wu",
    })
    holder, user, victim = room.players[1], room.players[3], room.players[2]
    lu.assertTrue(H.inSiegeRelation(user, holder, victim), "测试座位应形成围攻关系")
  end)
  local recorded
  local function addProbe(name, priority, onUse)
    local skeleton = fk.CreateSkill { name = name, tags = { Skill.Compulsory } }
    skeleton:addEffect(fk.TargetSpecified, {
      global = true,
      priority = priority,
      can_trigger = function(self, event, target, player, data)
        return player == user and target == user and data.card ~= nil
          and data.card.trueName == "slash" and data.to == victim
      end,
      on_use = onUse,
    })
    local skill = skeleton:createSkill()
    Fk:addSkill(skill)
    inRoom(function() room:addSkill(skill) end)
  end
  addProbe("#ziqiao_test_niaoxiang_set_two", 2, function(self, event, target, player, data)
    data:setResponseTimes(2, data.to)
  end)
  addProbe("#ziqiao_test_niaoxiang_record", 0, function(self, event, target, player, data)
    recorded = data:getResponseTimes(data.to)
  end)

  FkTest.setNextReplies(victim, { "", "", "" })
  inRoom(function()
    room:useCard {
      from = user,
      tos = { victim },
      card = Fk:cloneCard("slash"),
    }
  end)
  lu.assertEquals(recorded, 3, "鸟翔应在已有2次要求上+1，而不是固定为2")
  support.clearRoom()
end

return { name = "ziqiao_wu017_jiangqin" }
