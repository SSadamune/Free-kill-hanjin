local support = __dofile("../../../tests/support/hegemony.lua")
local skillTest = __dofile("../../../tests/support/skill_test.lua")
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Reactions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_reactions"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local GeneralValue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_value"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Qianxi = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.shu019_qianxi"
local Heg = require "packages.hegemony.util"
local Junling = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.junling"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local WeiLord = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
local WuLord = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"

Testziqiao_robot_ai = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function scenario(fn, useAssignedPersonality)
  local ok, err
  FkTest.runInRoom(function()
    local room = FkTest.room
    local player, enemy, ally, unknown = table.unpack(room.players)
    if not useAssignedPersonality then
      for _, actor in ipairs(room.players) do actor.ai.personalityAxes = nil end
    end
    skillTest.installBlankGenerals(room, { "wei", "shu", "wei", "wu", "wu", "qun", "han", "jin" })
    room:setPlayerProperty(unknown, "kingdom", "unknown")
    room:setPlayerProperty(player, "phase", Player.Play)
    room.current = player
    local hand = player:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", player, player) end
    ok, err = xpcall(fn, debug.traceback, room, player, enemy, ally, unknown)
  end)
  assert(ok, err or "Robot scenario did not reach its assertions")
end

local function keepPublicOpponents(room, player, ...)
  local opponents = { ... }
  for _, target in ipairs(room:getOtherPlayers(player)) do
    if not player.ai:isFriend(target) and not table.contains(opponents, target) then
      room:setPlayerProperty(target, "kingdom", "unknown")
    end
  end
end

local function give(room, player, name, number, suit)
  local card = room:printCard(name, suit or Card.Heart, number or 5)
  room:obtainCard(player, card, true)
  return card
end

local function hideRobotDeputy(room, player, general, kingdom)
  skillTest.installDualGenerals(room, player, { main = "ziqiao_test__" .. kingdom .. "_1", deputy = general, kingdom = kingdom })
  player:hideGeneral(true)
  player:hideGeneral(false)
  room:setPlayerProperty(player, "kingdom", "unknown")
  player.serverplayer:setState(fk.Player_Robot)
end

__dofile("../../../tests/robot_commander.lua")(Testziqiao_robot_ai, scenario, give, skillTest)
__dofile("../../../tests/robot_retinue_standard.lua")(Testziqiao_robot_ai, scenario, give, skillTest, keepPublicOpponents)
__dofile("../../../tests/robot_retinue_expansion.lua")(Testziqiao_robot_ai, scenario, give, skillTest, keepPublicOpponents)
__dofile("../../../tests/robot_sp.lua")(Testziqiao_robot_ai, scenario, give, skillTest)
__dofile("../../../tests/robot_cooperation.lua")(Testziqiao_robot_ai, scenario, give, skillTest)
__dofile("../../../tests/robot_salvation.lua")(Testziqiao_robot_ai, scenario, give, skillTest, keepPublicOpponents)

function Testziqiao_robot_ai:testShanzhuanReservesConditionsForHighImpactTurns()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_am_wei077_2", nil, false, true)
    enemy:throwAllCards("he")
    local function judge()
      room.current = enemy
      GameEvent.Turn:create(TurnData:new(enemy, "game_rule", {
        Player.Judge, Player.Draw, Player.Play, Player.Discard,
      })):exec()
    end
    room:setPlayerProperty(enemy, "hp", 4)
    for _ = 1, 2 do give(room, enemy, "ziqiao__jink") end
    judge()
    lu.assertEquals(player:getTableMark("ziqiao_shanzhuan"), {})
    enemy:throwAllCards("h")
    for _ = 1, 8 do give(room, enemy, "ziqiao__slash") end
    judge()
    local used = player:getTableMark("ziqiao_shanzhuan")
    lu.assertEquals(#used, 1)
    lu.assertNotEquals(used[1], "hand")
  end)
end

function Testziqiao_robot_ai:testPindianResponderFavorsAWinnableFightAgainstAnEnemyAndYieldsToAFragileAlly()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    for _, actor in ipairs({ player, enemy, ally }) do
      actor:throwAllCards("he")
      actor.ai.personalityAxes = nil
    end
    room:setPlayerProperty(player, "hp", 4)
    room:setPlayerProperty(ally, "hp", 1)
    local function compete(from)
      give(room, from, "ziqiao__lightning", 7, Card.Club)
      local low = give(room, player, "ziqiao__lightning", 1, Card.Heart)
      local high = give(room, player, "ziqiao__lightning", 13, Card.Spade)
      local result = from:pindian({ player }, "ziqiao__skill_han001_2").results[player]
      local chosen = result.toCard:getEffectiveId()
      player:throwAllCards("h")
      return chosen, low.id, high.id
    end
    local chosen, _, high = compete(enemy)
    lu.assertEquals(chosen, high)
    local againstAlly, low = compete(ally)
    lu.assertEquals(againstAlly, low)
  end)
end

function Testziqiao_robot_ai:testPindianYingyangLowersThePointWhenLosingRestoresHp()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu010_2", nil, false, true)
    enemy:throwAllCards("h")
    room:setPlayerProperty(player, "hp", 1)
    give(room, player, "ziqiao__lightning", 8, Card.Heart)
    give(room, enemy, "ziqiao__lightning", 6, Card.Spade)
    local result = player:pindian({ enemy }, "ziqiao__skill_wu015b_1")
    lu.assertEquals(result.fromCard.number, 5)
    lu.assertIs(result.results[enemy].winner, enemy)
  end)
end

function Testziqiao_robot_ai:testKannanWinnerMayDeclineCardsThatHelpTheOpponent()
  scenario(function(room, from, target)
    keepPublicOpponents(room, from, target)
    for _, actor in ipairs({ from, target }) do actor:throwAllCards("he") end
    for _ = 1, 2 do give(room, from, "ziqiao__slash") end
    for _ = 1, 6 do give(room, from, "ziqiao__jink") end
    local values = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.pindian_values"
    local reason = "ziqiao__skill_han017_1"
    local _, loss = values.outcomes(from.ai, from, target, reason, 5, 9)
    local _, enemyWin, tie = values.outcomes(target.ai, from, target, reason, 5, 9)
    lu.assertEquals(loss, 0)
    lu.assertEquals(enemyWin, tie)
  end)
end

function Testziqiao_robot_ai:testKannanValuesTheAttackBonusForTheInitiator()
  scenario(function(room, player, _, ally)
    local values = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.pindian_values"
    local skill = "ziqiao__skill_han017_1"
    player:throwAllCards("h")
    ally:throwAllCards("h")
    give(room, player, "ziqiao__slash")
    give(room, player, "ziqiao__slash")
    local win, lose, tie = values.outcomes(player.ai, player, ally, skill, 8, 8)
    lu.assertTrue(win > 0 and lose > 0)
    lu.assertEquals(tie, 0)

    local observer = room.players[5]
    lu.assertTrue(observer.ai:isEnemy(player) and observer.ai:isEnemy(ally))
    win, lose, tie = values.outcomes(observer.ai, player, ally, skill, 8, 8)
    lu.assertTrue(win < 0 and lose < 0)
    lu.assertEquals(tie, 0)
  end)
end

function Testziqiao_robot_ai:testJinchongKeepsAValuableCardWhenTheOtherWatchedPlayerWillWin()
  scenario(function(room, player, enemy, ally)
    local skill = "ziqiao__skill_han064_1"
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, skill, nil, false, true)
    enemy:throwAllCards("h")
    ally:throwAllCards("h")
    local from = give(room, enemy, "ziqiao__lightning", 7)
    local original = give(room, ally, "ziqiao__qinggang_sword", 2)
    local spare = give(room, player, "ziqiao__slash", 12)
    room:setCurrent(enemy)
    room:setPlayerProperty(enemy, "phase", Player.Play)
    local pd = {
      from = enemy, tos = { ally }, fromCard = from, reason = "ziqiao__skill_wu012_1",
      results = { [ally] = { toCard = original } },
    }
    local viewed = {}
    skillTest.withSkillRequests(room, skill, {
      viewCards = function(_, _, params) table.insert(viewed, params.cards[1]) end,
      askToCards = function(self, who, params, ask)
        if #viewed == 1 then return {} end
        return ask(self, who, params)
      end,
    }, function() room:pindian(pd) end)
    lu.assertEquals(viewed, { from.id, original.id })
    lu.assertIs(pd.results[ally].winner, enemy)
    lu.assertEquals(room:getCardArea(spare.id), Card.PlayerHand)
    lu.assertEquals(player:getHandcardNum(), 2)
  end)
end

function Testziqiao_robot_ai:testDianhouPrefersExpiringMarkForAttackAndForBothDefenseRequests()
  scenario(function(room, player, enemy)
    local mark = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
    player.serverplayer:setState(fk.Player_Robot)
    player.ai.personalityAxes = nil
    room:setPlayerProperty(player, "hp", 3)
    room:setPlayerProperty(player, "shield", 0)
    enemy:throwAllCards("he")
    for _, target in ipairs(room:getOtherPlayers(player)) do
      if target ~= enemy then room:setPlayerProperty(target, "kingdom", "wei") end
    end
    local slash = give(room, player, "ziqiao__slash")
    mark.grant(room, player)
    room:setCurrent(room.players[#room.players])
    room:setPlayerProperty(player, "phase", Player.NotActive)
    local attack = room:askToUseCard(player, {
      skill_name = "slash", pattern = "slash", cancelable = true,
      extra_data = { exclusive_targets = { enemy.id }, bypass_times = true },
    })
    lu.assertEquals(attack.card.skillName, mark.skill)
    lu.assertEquals(table.map(attack.tos, Util.IdMapper), { enemy.id })
    room:useCard(attack)
    lu.assertEquals(player:getMark(mark.mark), 0)
    lu.assertEquals(room:getCardArea(slash.id), Card.PlayerHand)

    local jink = give(room, player, "ziqiao__jink")
    for _, name in ipairs({ "ziqiao__slash", "ziqiao__archery_attack" }) do
      mark.grant(room, player)
      local card = give(room, enemy, name)
      room:useCard { from = enemy, tos = { player }, card = card }
      lu.assertEquals(player.hp, 3)
      lu.assertEquals(player:getMark(mark.mark), 0)
      lu.assertEquals(room:getCardArea(jink.id), Card.PlayerHand)
    end
  end)
end

local function dianhouWine(hasPhysicalSlash, convertsWine)
  scenario(function(room, player, enemy)
    local mark = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 3)
    room:setPlayerProperty(player, "shield", 0)
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    enemy:throwAllCards("he")
    for _, target in ipairs(room:getOtherPlayers(player)) do
      if target ~= enemy and target ~= room.players[4] then room:setPlayerProperty(target, "kingdom", "wei") end
    end
    local slash = hasPhysicalSlash and give(room, player, "ziqiao__slash")
    local wine
    local conversion = "ziqiao__skill_shu091_2"
    if convertsWine then
      room:handleAddLoseSkills(player, conversion, nil, false, true)
      wine = give(room, player, "ziqiao__lightning", 5, Card.Diamond)
    else
      wine = give(room, player, "ziqiao__analeptic")
    end
    mark.grant(room, player)
    local drink = Request:new(player, "PlayCard"):getResult(player)
    if convertsWine then
      lu.assertEquals(drink.card.skill, conversion)
      lu.assertEquals(drink.card.subcards, { wine.id })
      room:handleUseCardReply(player, drink)
    else
      lu.assertEquals(drink.card, wine.id)
      room:useCard(room:handleUseCardReply(player, drink))
    end
    local attack = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(attack.targets, { enemy.id })
    if slash then
      lu.assertEquals(attack.card, slash.id)
      room:useCard(room:handleUseCardReply(player, attack))
      lu.assertEquals(player:getMark(mark.mark), 1)
    else
      lu.assertEquals(attack.card.skill, mark.skill)
      room:handleUseCardReply(player, attack)
      lu.assertEquals(player:getMark(mark.mark), 0)
    end
    lu.assertEquals(enemy.hp, 0)
  end)
end

function Testziqiao_robot_ai:testDianhouDrinksBeforeSpendingTheSlashUse()
  dianhouWine(true)
end

function Testziqiao_robot_ai:testDianhouCanBeTheOnlySlashAvailableForWine()
  dianhouWine(false)
end

function Testziqiao_robot_ai:testDianhouCanBeTheOnlySlashAvailableForConvertedWine()
  dianhouWine(false, true)
end

function Testziqiao_robot_ai:testPindianZhengjingPreselectsAWinningCardAgainstTheEnemyBoard()
  scenario(function(room, player, enemy)
    local name = "ziqiao__skill_em_wu010_3"
    player.serverplayer:setState(fk.Player_Robot)
    player.ai.personalityAxes = nil
    room:handleAddLoseSkills(player, name, nil, false, true)
    for _, target in ipairs(room:getOtherPlayers(player)) do target:throwAllCards("hej") end
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    give(room, enemy, "ziqiao__lightning", 7, Card.Club)
    give(room, player, "ziqiao__lightning", 1, Card.Heart)
    local high = give(room, player, "ziqiao__lightning", 13, Card.Spade)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, name)
    lu.assertEquals(action.card.subcards, { high.id })
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(high.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testPindianLuyiChoosesTheSourceCardThroughItsOwnNativePrompt()
  scenario(function(room, player, enemy)
    local name = "ziqiao__skill_jinwu055_1"
    player.serverplayer:setState(fk.Player_Robot)
    player.ai.personalityAxes = nil
    room:handleAddLoseSkills(player, name, nil, false, true)
    enemy:throwAllCards("h")
    local offering = give(room, player, "ziqiao__dismantlement", 7, Card.Club)
    give(room, enemy, "ziqiao__lightning", 6, Card.Club)
    give(room, player, "ziqiao__lightning", 1, Card.Heart)
    local high = give(room, player, "ziqiao__lightning", 13, Card.Spade)
    room:handleUseCardReply(player, { card = { skill = name, subcards = { offering.id } }, targets = { player.id, enemy.id } })
    lu.assertEquals(room:getCardArea(high.id), Card.DiscardPile)
    lu.assertIs(room:getCardOwner(offering.id), player)
  end)
end

function Testziqiao_robot_ai:testXiongyiWaitsForAlliesButSavesALoneWoundedPlayer()
  scenario(function(room, player, enemy)
    local name = "ziqiao__skill_qun013_2"
    local second = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills").instanceName(name)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, name, nil, false, true)
    room:handleAddLoseSkills(player, second, nil, false, true)
    player:setSkillUseHistory(name, 1, Player.HistoryGame)
    for _, other in ipairs(room:getOtherPlayers(player)) do
      if other ~= enemy then room:setPlayerProperty(other, "kingdom", "unknown") end
    end
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
    room:setPlayerProperty(player, "hp", 1)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, second)
    room:handleUseCardReply(player, action)
    lu.assertEquals(player.hp, 2)
    lu.assertEquals(player:getHandcardNum(), 3)
    lu.assertEquals(player:usedSkillTimes(name, Player.HistoryGame), 1)
    lu.assertEquals(player:usedSkillTimes(second, Player.HistoryGame), 1)
  end)
end

function Testziqiao_robot_ai:testFengyingSpendsADefenseWhenItRefillsTheTeam()
  scenario(function(room, player, enemy, ally)
    local name = "ziqiao__skill_wei021b_2"
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, name, nil, false, true)
    local hand = ally:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", ally, ally) end
    give(room, player, "ziqiao__jink")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, name)
    room:handleUseCardReply(player, action)
    lu.assertEquals(player:getHandcardNum(), player.maxHp)
    lu.assertEquals(ally:getHandcardNum(), ally.maxHp)
    lu.assertEquals(player:usedSkillTimes(name, Player.HistoryGame), 1)
  end)
end

function Testziqiao_robot_ai:testZonghengWeimengTradesCheapCardsThroughNativeRequests()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    local original = "ziqiao__skill_shu074_2"
    skillTest.installDualGenerals(room, player, {
      main = "ziqiao_heg__shu074", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    room:setPlayerProperty(enemy, "kingdom", "wei")
    for _, actor in ipairs(room.players) do
      local hand = actor:getCardIds("h")
      if #hand > 0 then room:throwCard(hand, "test", actor, actor) end
    end
    room:setPlayerProperty(player, "hp", 3)
    local candidates = { give(room, enemy, "ziqiao__peach").id, give(room, enemy, "ziqiao__jink").id }
    local cheap = give(room, player, "ziqiao__lightning")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, original)
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(player:usedSkillTimes(original, Player.HistoryPhase), 1)
    lu.assertEquals(room:getCardOwner(cheap.id).id, enemy.id)
    lu.assertFalse(enemy:hasSkill(original .. "_zongheng"))
    lu.assertEquals(#table.filter(candidates, function(id) return room:getCardOwner(id) == player end), 1)
  end)
end

function Testziqiao_robot_ai:testZonghengFenglueUsesGrantedVersionAndProtectsPeachInPindian()
  scenario(function(room, player, enemy, ally)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    enemy.serverplayer:setState(fk.Player_Robot)
    local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
    local original = "ziqiao__skill_qun078_1"
    room:throwCard(enemy:getCardIds("h"), "test", enemy, enemy)
    Z.offer(room, ally, { player }, original, true)
    local material = give(room, player, "ziqiao__lightning", 13, Card.Club)
    local rescue = give(room, player, "ziqiao__peach", 1, Card.Heart)
    give(room, enemy, "ziqiao__jink", 3)
    local treasure = give(room, enemy, "ziqiao__jade_seal")
    room:moveCardTo(treasure, Card.PlayerEquip, enemy, fk.ReasonPut)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, original .. "_zongheng")
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(player:usedSkillTimes(original .. "_zongheng", Player.HistoryPhase), 1)
    lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(rescue.id).id, player.id)
    lu.assertEquals(room:getCardOwner(treasure.id).id, player.id)
  end)
end

function Testziqiao_robot_ai:testZonghengLieshiPaysForAnEnemyButKeepsTheCardAgainstAnAlly()
  scenario(function(room, player, enemy, ally)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    local skill = "ziqiao__skill_han027_1"
    local cheap = give(room, player, "ziqiao__lightning", 7, Card.Diamond)
    local function pay(target, variant)
      return room:askToDiscard(player, { min_num = 1, max_num = 1, include_equip = false,
        cancelable = true, skill_name = variant and skill .. "_zongheng" or skill,
        pattern = variant and ".|.|heart" or ".|.|red",
        prompt = (variant and "#ziqiao_lieshi-heart::" or "#ziqiao-lieshi::") .. target.id })
    end
    room:setPlayerProperty(enemy, "hp", 1)
    lu.assertEquals(pay(ally), {})
    lu.assertEquals(room:getCardOwner(cheap.id).id, player.id)
    lu.assertEquals(pay(enemy, true), {})
    local heart = give(room, player, "ziqiao__lightning", 6, Card.Heart)
    lu.assertEquals(pay(enemy, true), { heart.id })
    lu.assertEquals(pay(enemy), { cheap.id })
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testZonghengHonghuanReplacesAnAllysBadJudgment()
  scenario(function(room, holder, _, ally)
    local skill = "ziqiao__skill_wu018_1"
    holder.serverplayer:setState(fk.Player_Robot)
    skillTest.installDualGenerals(room, holder, {
      main = "ziqiao_heg__wu018", deputy = "ziqiao_test__wu_2", kingdom = "wu",
    })
    room:setPlayerProperty(ally, "kingdom", "wu")
    local cheap = give(room, holder, "ziqiao__lightning", 3, Card.Heart)
    local black = room:printCard("ziqiao__jink", Card.Spade, 3)
    room:moveCards { ids = { black.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    local result = { who = ally, reason = "ziqiao__indulgence_skill", pattern = ".|.|heart" }
    room:judge(result)
    lu.assertEquals(result.card.suit, Card.Heart)
    lu.assertEquals(holder:usedSkillTimes(skill, Player.HistoryTurn), 1)
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testZonghengShejianComparesHandCostAndPunishesASingleAttacker()
  scenario(function(room, defender, enemy)
    local skill = "ziqiao__skill_qun060_2"
    defender.serverplayer:setState(fk.Player_Robot)
    skillTest.installDualGenerals(room, defender, {
      main = "ziqiao_heg__qun060", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    room:setPlayerProperty(enemy, "kingdom", "shu")
    keepPublicOpponents(room, defender, enemy)
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    local cost = give(room, defender, "ziqiao__lightning", 6, Card.Spade)
    room:useCard { from = enemy, tos = { defender }, card = give(room, enemy, "ziqiao__slash") }
    lu.assertEquals(defender:usedSkillTimes(skill, Player.HistoryTurn), 1)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
    lu.assertEquals(enemy.hp, 1)
  end)
end

function Testziqiao_robot_ai:testZonghengCihuangUsesARecordedCardThroughTheNativeNameBox()
  scenario(function(room, owner, enemy)
    local skill = "ziqiao__skill_jin042_1"
    local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
    owner.serverplayer:setState(fk.Player_Robot)
    enemy.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(owner, skill, nil, false, true)
    for _, actor in ipairs(room.players) do
      if actor ~= enemy then room:setPlayerProperty(actor, "kingdom", "wei") end
      local hand = actor:getCardIds("h")
      if #hand > 0 then room:throwCard(hand, "test", actor, actor) end
    end
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    give(room, owner, "ziqiao__lightning", 13, Card.Club)
    give(room, enemy, "ziqiao__jink", 3)
    room:setPlayerMark(owner, Z.responses, { "ziqiao__slash", "ziqiao__duel" })
    local action = Request:new(owner, "PlayCard"):getResult(owner)
    lu.assertEquals(action.card.skill, skill)
    lu.assertEquals(action.targets, { enemy.id })
    local choice
    skillTest.withSkillRequests(room, "virtual_viewas", {
      askToUseActiveSkill = function(self, who, params, original)
        local ok, result = original(self, who, params)
        if who == owner and params.extra_data.skillName == skill then choice = result and result.interaction end
        return ok, result
      end,
    }, function() room:handleUseCardReply(owner, action) end)
    lu.assertTrue(choice == "ziqiao__slash" or choice == "ziqiao__duel")
    lu.assertEquals(owner:usedSkillTimes(skill, Player.HistoryPhase), 1)
    lu.assertEquals(enemy.hp, 1)
  end)
end

function Testziqiao_robot_ai:testChumingChoosesCollateralThroughOwnPlayCard()
  scenario(function(room, player, brothers, victim)
    player.serverplayer:setState(fk.Player_Robot)
    skillTest.installDualGenerals(room, brothers, {
      main = "ziqiao_heg__jin037", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    room:setPlayerProperty(victim, "kingdom", "qun")
    local hand = brothers:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", brothers, brothers) end
    give(room, player, "ziqiao__slash", 5, Card.Spade)
    give(room, player, "ziqiao__slash", 6, Card.Club)
    lu.assertTrue(player.ai:isEnemy(brothers))
    lu.assertTrue(player.ai:isEnemy(victim))

    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__chuming_other&")
    lu.assertEquals(action.targets, { brothers.id })
    local choice
    skillTest.withSkillRequests(room, "ziqiao__skill_jin037_2", {
      askToChoice = function(self, who, params, original)
        choice = original(self, who, params)
        return choice
      end,
    }, function() room:handleUseCardReply(player, action) end)
    lu.assertEquals(choice, "ziqiao__collateral")
  end)
end

function Testziqiao_robot_ai:testZifengPlacesOffTurnWithJuxianEvenWithThreeCards()
  scenario(function(room, player, other)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_qunhan068_1", nil, false, true)
    room.current = player:getLastAlive()
    room:setPlayerProperty(player, "phase", Player.NotActive)
    room:setPlayerProperty(room.current, "phase", Player.Play)
    for _ = 1, 3 do give(room, player, "ziqiao__jink") end
    room:responseCard { from = other, card = give(room, other, "ziqiao__jink") }
    lu.assertEquals(#player:getCardIds("j"), 0)
    room:handleAddLoseSkills(player, "ziqiao__skill_qunhan068_2", nil, false, true)
    local jink = give(room, other, "ziqiao__jink")
    room:responseCard { from = other, card = jink }
    lu.assertEquals(player:getCardIds("j"), { jink.id })
    lu.assertEquals(player:getVirtualEquip(jink.id).trueName, "indulgence")
    lu.assertEquals(player:usedSkillTimes("ziqiao__skill_qunhan068_1", Player.HistoryTurn), 1)
  end)
end

function Testziqiao_robot_ai:testJuxianReducesDelayHarmAndChangesNativeIndulgenceTarget()
  scenario(function(room, player, enemy, ally)
    local secondEnemy = room.players[5]
    local skill = "ziqiao__skill_qunhan068_2"
    player.serverplayer:setState(fk.Player_Robot)
    for _, target in ipairs(room:getOtherPlayers(player)) do
      if target ~= enemy and target ~= secondEnemy then room:setPlayerProperty(target, "kingdom", "wei") end
    end
    for _, target in ipairs({ enemy, secondEnemy }) do
      local hand = target:getCardIds("h")
      if #hand > 0 then room:throwCard(hand, "test", target, target) end
      for _ = 1, target == enemy and 4 or 2 do give(room, target, "ziqiao__jink") end
    end
    local indulgence = give(room, player, "ziqiao__indulgence")
    local function action()
      return Request:new(player, "PlayCard"):getResult(player)
    end
    lu.assertEquals(action().targets, { enemy.id })
    room:handleAddLoseSkills(enemy, skill, nil, false, true)
    lu.assertTrue(enemy:hasShownSkill(skill))
    local use = action()
    lu.assertEquals(use.card, indulgence.id)
    lu.assertEquals(use.targets, { secondEnemy.id })
    room:useCard(room:handleUseCardReply(player, use))
    lu.assertTrue(table.contains(secondEnemy:getCardIds("j"), indulgence.id))

    room:setPlayerProperty(ally, "hp", 4)
    local effects, baseline = {}, {}
    for _, name in ipairs({ "indulgence", "supply_shortage", "lightning" }) do
      effects[name] = CardEffectData:new { from = enemy, to = ally, card = Fk:cloneCard("ziqiao__" .. name) }
      baseline[name] = Nullification.threat(player.ai, effects[name])
      lu.assertTrue(baseline[name] > 0)
    end
    room:handleAddLoseSkills(ally, skill, nil, false, true)
    for name, effect in pairs(effects) do
      local weight = name == "lightning" and 7 or 0.2
      lu.assertAlmostEquals(Nullification.threat(player.ai, effect), baseline[name] * weight, 1e-8)
    end
  end)
end

function Testziqiao_robot_ai:testQiuanComparesImmediateDamageWithDeferredLiangfanLoss()
  scenario(function(room, player, enemy)
    skillTest.installDualGenerals(room, player, {
      main = "ziqiao_heg__weishu079", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 3)
    room:setPlayerProperty(player, "shield", 0)
    local function hit(bonus)
      local slash = give(room, enemy, "ziqiao__slash")
      room:useCard { from = enemy, tos = { player }, card = slash, additionalDamage = bonus }
      return slash
    end

    local letter = hit(1)
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(player:getPile("ziqiao_mengda_letter"), { letter.id })
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Start })
    lu.assertEquals(player.hp, 2)
    lu.assertTrue(table.contains(player:getCardIds("h"), letter.id))
    lu.assertEquals(player:getPile("ziqiao_mengda_letter"), {})

    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(player, "shield", 1)
    local blocked = hit(0)
    lu.assertEquals(player.hp, 1)
    lu.assertEquals(player.shield, 0)
    lu.assertEquals(room:getCardArea(blocked.id), Card.DiscardPile)

    local lethal = hit(0)
    lu.assertEquals(player.hp, 1)
    lu.assertEquals(player:getPile("ziqiao_mengda_letter"), { lethal.id })
  end)
end

function Testziqiao_robot_ai:testYouyouOpponentUsesSlashAfterAFirstTrick()
  scenario(function(room, player, enemy)
    local skill = "ziqiao__skill_jinqun080_1"
    skillTest.installDualGenerals(room, enemy, {
      main = "ziqiao_heg__jinqun080", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    lu.assertTrue(enemy:hasShownSkill(skill))
    player.serverplayer:setState(fk.Player_Robot)
    for _, target in ipairs(room:getOtherPlayers(player)) do
      if target ~= enemy then room:setPlayerProperty(target, "kingdom", "wei") end
    end
    give(room, enemy, "ziqiao__lightning")
    give(room, enemy, "ziqiao__lightning")
    local trick = give(room, player, "ziqiao__dismantlement")
    local function action()
      return Request:new(player, "PlayCard"):getResult(player)
    end
    local response = action()
    lu.assertEquals(response.card, trick.id)
    lu.assertEquals(response.targets, { enemy.id })
    room:useCard(room:handleUseCardReply(player, response))
    lu.assertEquals(enemy:getMark("ziqiao_youyou_targets-turn"), 1)

    local second = give(room, player, "ziqiao__dismantlement")
    lu.assertEquals(action(), "")
    local slash = give(room, player, "ziqiao__slash")
    response = action()
    lu.assertEquals(response.card, slash.id)
    lu.assertEquals(response.targets, { enemy.id })
    room:useCard(room:handleUseCardReply(player, response))
    lu.assertFalse(enemy:isRemoved())
    lu.assertEquals(enemy:getMark("ziqiao_youyou_targets-turn"), 1)
    lu.assertIs(room:getCardOwner(second.id), player)
  end)
end

function Testziqiao_robot_ai:testYouyouDoesNotVetoAreaTrickWithOtherProfitableTargets()
  scenario(function(room, player, enemy, other)
    skillTest.installDualGenerals(room, enemy, {
      main = "ziqiao_heg__jinqun080", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    player.serverplayer:setState(fk.Player_Robot)
    for _, target in ipairs(room:getOtherPlayers(player)) do
      if target ~= enemy then room:setPlayerProperty(target, "kingdom", "shu") end
      local hand = target:getCardIds("h")
      if #hand > 0 then room:throwCard(hand, "test", target, target) end
      room:setPlayerProperty(target, "hp", 3)
      room:setPlayerProperty(target, "shield", 0)
    end
    local trick = give(room, player, "ziqiao__indulgence")
    room:useCard { from = player, tos = { enemy }, card = trick }
    lu.assertEquals(enemy:getMark("ziqiao_youyou_targets-turn"), 1)

    local area = give(room, player, "ziqiao__archery_attack")
    local response = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(response.card, area.id)
    room:useCard(room:handleUseCardReply(player, response))
    lu.assertEquals(enemy.hp, 3)
    lu.assertEquals(enemy:getHandcardNum(), 1)
    lu.assertTrue(enemy:isRemoved())
    lu.assertEquals(other.hp, 2)
  end)
end

function Testziqiao_robot_ai:testJuxianRetrialUsesTheReversedResult()
  scenario(function(room, player, _, ally)
    local delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.delayed"
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei002_2", nil, false, true)
    room:handleAddLoseSkills(ally, "ziqiao__skill_qunhan068_2", nil, false, true)
    local retrial = give(room, player, "ziqiao__lightning", 5, Card.Spade)
    room:moveCardTo(room:printCard("ziqiao__slash", Card.Heart, 3), Card.DrawPile)
    delayed.resolve(room, ally, "indulgence")
    lu.assertEquals(room:getCardArea(retrial.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testHiddenLuXunRevealsToCancelFirstIndulgence()
  scenario(function(room, source, target)
    local qianxun = "ziqiao__skill_wu007_1"
    hideRobotDeputy(room, target, "ziqiao_heg__wu007", "wu")
    lu.assertFalse(target:hasSkill(qianxun))
    local indulgence = give(room, source, "ziqiao__indulgence")
    local legal = indulgence:getAvailableTargets(source)
    lu.assertTrue(table.contains(legal, target))
    lu.assertTrue(table.find(legal, function(other) return other ~= target end) ~= nil)
    room:useCard { from = source, tos = { target }, card = indulgence }
    lu.assertEquals(target.general, "anjiang")
    lu.assertEquals(target.deputyGeneral, "ziqiao_heg__wu007")
    lu.assertEquals(target:usedSkillTimes(qianxun, Player.HistoryTurn), 1)
    lu.assertFalse(table.contains(target:getCardIds("j"), indulgence.id))
  end)
end

function Testziqiao_robot_ai:testHiddenLuXunKeepsBenefitAndDoesNotRevealForSecondTrick()
  scenario(function(room, source, target)
    hideRobotDeputy(room, target, "ziqiao_heg__wu007", "wu")
    local before = target:getHandcardNum()
    local drawn = {
      room:printCard("ziqiao__jink", Card.Heart, 2).id,
      room:printCard("ziqiao__jink", Card.Diamond, 3).id,
    }
    room:moveCardTo(drawn, Card.DrawPile)
    room:useCard { from = source, tos = { target }, card = Fk:cloneCard("ex_nihilo"),
      disresponsiveList = table.simpleClone(room:getPresentPlayers()) }
    lu.assertEquals(target:getHandcardNum(), before + 2)
    for _, id in ipairs(drawn) do lu.assertEquals(room:getCardOwner(id).id, target.id) end
    local indulgence = give(room, source, "ziqiao__indulgence")
    room:useCard { from = source, tos = { target }, card = indulgence }
    lu.assertEquals(target.deputyGeneral, "anjiang")
    lu.assertEquals(target:usedSkillTimes("ziqiao__skill_wu007_1", Player.HistoryTurn), 0)
    lu.assertTrue(table.contains(target:getCardIds("j"), indulgence.id))
  end)
end

function Testziqiao_robot_ai:testHiddenLuXunCannotRevealWhenProhibited()
  scenario(function(room, source, target)
    hideRobotDeputy(room, target, "ziqiao_heg__wu007", "wu")
    room:setPlayerMark(target, MarkEnum.RevealProhibited, { "d" })
    local indulgence = give(room, source, "ziqiao__indulgence")
    room:useCard { from = source, tos = { target }, card = indulgence }
    lu.assertEquals(target.deputyGeneral, "anjiang")
    lu.assertEquals(target:usedSkillTimes("ziqiao__skill_wu007_1", Player.HistoryTurn), 0)
    lu.assertTrue(table.contains(target:getCardIds("j"), indulgence.id))
  end)
end

function Testziqiao_robot_ai:testHiddenLiuShanRevealsToNullifySlash()
  scenario(function(room, source, target)
    hideRobotDeputy(room, target, "ziqiao_heg__shu013", "shu")
    local hp = target.hp
    local slash = give(room, source, "ziqiao__slash")
    room:useCard { from = source, tos = { target }, card = slash }
    lu.assertEquals(target.deputyGeneral, "ziqiao_heg__shu013")
    lu.assertEquals(target:usedSkillTimes("ziqiao__skill_shu013_1", Player.HistoryTurn), 1)
    lu.assertEquals(target.hp, hp)
  end)
end

function Testziqiao_robot_ai:testTemporaryLiuliPrelightEndsWhenThereIsNoDiscardCost()
  scenario(function(room, source, target)
    local liuli = "ziqiao__skill_wu006_2"
    hideRobotDeputy(room, target, "ziqiao_heg__wu006", "wu")
    room:throwCard(target:getCardIds("h"), "test", target, target)
    room:useCard { from = source, tos = { target }, card = give(room, source, "ziqiao__slash") }
    lu.assertEquals(target.deputyGeneral, "anjiang")
    lu.assertFalse(target:hasSkill(liuli))
    lu.assertFalse(table.contains(target.prelighted_skills, Fk.skills[liuli]))
  end)
end

function Testziqiao_robot_ai:testHiddenJianxiongRevealsAfterDamage()
  scenario(function(room, source, target)
    local skill = "ziqiao__skill_wei001_1"
    hideRobotDeputy(room, target, "ziqiao_heg__wei001", "wei")
    lu.assertFalse(target:hasSkill(skill))
    local hand = target:getHandcardNum()
    room:damage { from = source, to = target, damage = 1 }
    lu.assertEquals(target.general, "anjiang")
    lu.assertEquals(target.deputyGeneral, "ziqiao_heg__wei001")
    lu.assertEquals(target:getHandcardNum(), hand + 1)
    lu.assertEquals(target:usedSkillTimes(skill, Player.HistoryTurn), 1)
  end)
end

function Testziqiao_robot_ai:testHiddenEnyuanRevealsToRetaliateAfterDamage()
  scenario(function(room, source, target)
    local skill = "ziqiao__skill_shu024_2"
    hideRobotDeputy(room, target, "ziqiao_heg__shu024", "shu")
    lu.assertFalse(target:hasSkill(skill))
    local hp = source.hp
    room:damage { from = source, to = target, damage = 1 }
    lu.assertEquals(target.deputyGeneral, "ziqiao_heg__shu024")
    lu.assertEquals(target:usedSkillTimes(skill, Player.HistoryTurn), 1)
    lu.assertEquals(source.hp, hp - 1)
  end)
end

function Testziqiao_robot_ai:testHiddenEnyuanDoesNotRetaliateAgainstExpectedAlly()
  scenario(function(room, source, target)
    hideRobotDeputy(room, target, "ziqiao_heg__shu024", "shu")
    room:setPlayerProperty(source, "kingdom", "shu")
    local hp = source.hp
    room:damage { from = source, to = target, damage = 1 }
    lu.assertEquals(target.deputyGeneral, "anjiang")
    lu.assertEquals(source.hp, hp)
  end)
end

function Testziqiao_robot_ai:testBeigeDiscardsCheapCardToHealAllyAfterSlash()
  scenario(function(room, owner, enemy, ally)
    local skill = "ziqiao__skill_qun012_1"
    owner.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(owner, skill, nil, false, true)
    local peach = give(room, owner, "ziqiao__peach")
    local cheap = give(room, owner, "ziqiao__lightning")
    local heart = room:printCard("ziqiao__jink", Card.Heart, 9)
    room:moveCards { ids = { heart.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    local hp = ally.hp
    room:damage { from = enemy, to = ally, damage = 1, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(owner:usedSkillTimes(skill, Player.HistoryTurn), 1)
    lu.assertEquals(owner:getCardIds("h"), { peach.id })
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertEquals(ally.hp, hp)
  end)
end

function Testziqiao_robot_ai:testHiddenBeigeCanPayOverTwoForAnAlreadyStackedSource()
  scenario(function(room, enemy, owner)
    local skill = "ziqiao__skill_qun012_1"
    hideRobotDeputy(room, owner, "ziqiao_heg__qun012", "qun")
    room:throwCard(owner:getCardIds("h"), "test", owner, owner)
    local peach = give(room, owner, "ziqiao__peach")
    local slash = Fk:cloneCard("ziqiao__slash")
    room:setPlayerProperty(owner, "hp", 3)
    room:setPlayerProperty(enemy, "faceup", false)
    room:damage { from = enemy, to = owner, damage = 1, card = slash }
    lu.assertEquals(owner.deputyGeneral, "anjiang")
    lu.assertEquals(owner:getCardIds("h"), { peach.id })

    local payment = give(room, owner, "ziqiao__dismantlement")
    lu.assertTrue(Cost.value(owner.ai, payment.id) > 2)
    local spade = room:printCard("ziqiao__jink", Card.Spade, 9)
    room:moveCards { ids = { spade.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    room:damage { from = enemy, to = owner, damage = 1, card = slash }
    lu.assertEquals(owner.deputyGeneral, "ziqiao_heg__qun012")
    lu.assertEquals(owner:usedSkillTimes(skill, Player.HistoryTurn), 1)
    lu.assertEquals(room:getCardArea(payment.id), Card.DiscardPile)
    lu.assertEquals(owner:getCardIds("h"), { peach.id })
    lu.assertFalse(enemy.faceup)
  end)
end

function Testziqiao_robot_ai:testHiddenKanpoRevealsAtCurrentEnemyTurnEnd()
  scenario(function(room, source, target)
    local skill = "ziqiao__skill_shu011_3"
    hideRobotDeputy(room, target, "ziqiao_heg__shu011", "shu")
    room:throwCard(target:getCardIds("h"), "test", target, target)
    give(room, target, "ziqiao__jink")
    local enemyHand = give(room, source, "ziqiao__peach")
    room:useCard { from = source, tos = { target }, card = give(room, source, "ziqiao__slash") }
    lu.assertEquals(target.deputyGeneral, "anjiang")
    local viewed
    local viewCards = room.viewCards
    function room:viewCards(player, params)
      if player == target and params.skill_name == skill then viewed = table.simpleClone(params.cards) end
      return viewCards(self, player, params)
    end
    room.logic:trigger(fk.TurnEnd, source, {})
    lu.assertEquals(target.deputyGeneral, "ziqiao_heg__shu011")
    lu.assertEquals(viewed, { enemyHand.id })
  end)
end

function Testziqiao_robot_ai:testHiddenQianhuanCountsTheHiddenSkillSource()
  scenario(function(room, source, target)
    local skill = "ziqiao__skill_qun011_1"
    hideRobotDeputy(room, target, "ziqiao_heg__qun011", "qun")
    room:throwCard(target:getCardIds("h"), "test", target, target)
    local material = give(room, target, "ziqiao__lightning")
    lu.assertFalse(target:hasSkill(skill))
    room:damage { from = source, to = target, damage = 1 }
    lu.assertEquals(target.deputyGeneral, "ziqiao_heg__qun011")
    lu.assertEquals(target:getPile("ziqiao_yuji_sorcery"), { material.id })
  end)
end

function Testziqiao_robot_ai:testHiddenBuquRevealsToSurviveDying()
  scenario(function(room, source, target)
    hideRobotDeputy(room, target, "ziqiao_heg__wu013", "wu")
    room:throwCard(target:getCardIds("h"), "test", target, target)
    room:setPlayerProperty(target, "hp", 1)
    local scar = room:printCard("ziqiao__jink", Card.Heart, 3)
    room:moveCardTo(scar.id, Card.DrawPile)
    room:damage { from = source, to = target, damage = 1 }
    lu.assertEquals(target.deputyGeneral, "ziqiao_heg__wu013")
    lu.assertEquals(target.hp, 1)
    lu.assertEquals(target:getPile("创"), { scar.id })
  end)
end

function Testziqiao_robot_ai:testHiddenDuduanRevealsForMissingUseAndResponse()
  scenario(function(room, _, target)
    local skill = "ziqiao__skill_shu091_1"
    hideRobotDeputy(room, target, "ziqiao_heg__shu091", "shu")
    room:throwCard(target:getCardIds("h"), "test", target, target)
    local drawn = {}
    for i = 1, 4 do drawn[i] = room:printCard("ziqiao__peach", Card.Heart, i).id end
    room:moveCardTo(drawn, Card.DrawPile)
    lu.assertNil(room:askToUseCard(target, { pattern = "jink", skill_name = "slash" }))
    lu.assertEquals(target.deputyGeneral, "ziqiao_heg__shu091")
    lu.assertEquals(target:getHandcardNum(), 2)
    lu.assertNil(room:askToResponse(target, { pattern = "slash", skill_name = "savage_assault" }))
    lu.assertEquals(target:getHandcardNum(), 4)
    lu.assertEquals(target:usedSkillTimes(skill, Player.HistoryTurn), 2)
    lu.assertItemsEquals(target:getTableMark("@ziqiao_duduan-turn"), { "jink", "slash" })
  end)
end

function Testziqiao_robot_ai:testHiddenDuduanKeepsAnAvailableJink()
  scenario(function(room, _, target)
    hideRobotDeputy(room, target, "ziqiao_heg__shu091", "shu")
    room:throwCard(target:getCardIds("h"), "test", target, target)
    local jink = give(room, target, "ziqiao__jink")
    local use = room:askToUseCard(target, { pattern = "jink", skill_name = "slash" })
    lu.assertNotNil(use)
    lu.assertEquals(use.card.id, jink.id)
    lu.assertEquals(target.deputyGeneral, "anjiang")
    lu.assertEquals(target:getTableMark("@ziqiao_duduan-turn"), {})
  end)
end

local function reply(player, command, data)
  local ai = player.ai
  ai.command, ai.data = command, data
  return ai:makeReply()
end

__dofile("../../../tests/robot_miaoxian.lua")(Testziqiao_robot_ai, scenario, give, reply)

function Testziqiao_robot_ai:testSihaiLiuqianTakesTwoCardsFromDistantEnemy()
  scenario(function(room, player, near, target)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(target, "kingdom", "wu")
    keepPublicOpponents(room, player, near, target)
    for _, other in ipairs(room:getOtherPlayers(player)) do other:throwAllCards("h") end
    local treasure = give(room, player, "ziqiao__sihai_liuqian")
    room:useCard { from = player, tos = { player }, card = treasure }
    local armor = give(room, target, "ziqiao__eight_diagram")
    room:useCard { from = target, tos = { target }, card = armor }
    give(room, target, "ziqiao__slash")
    give(room, target, "ziqiao__jink")
    lu.assertTrue(player:distanceTo(target) > 1)
    local action = reply(player, "PlayCard", {})
    lu.assertEquals(action.card.skill, "ziqiao__sihai_liuqian_skill")
    lu.assertEquals(action.targets, { target.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardOwner(treasure.id).id, target.id)
    lu.assertEquals(room:getCardOwner(armor.id).id, player.id)
    lu.assertEquals(player:getHandcardNum(), 2)
    lu.assertFalse(player:hasSkill("ziqiao__sihai_liuqian_skill"))
  end)
end

local function diplomacyTable(room, player, enemy, ally, unknown)
  local otherEnemy, lastEnemy, weaker, hidden = table.unpack(room.players, 5)
  for _, target in ipairs(room.players) do
    local cards = target:getCardIds("h")
    if #cards > 0 then room:throwCard(cards, "test", target, target) end
  end
  for _, opponent in ipairs({ enemy, otherEnemy, lastEnemy }) do
    room:setPlayerProperty(opponent, "kingdom", "shu")
    room:setPlayerProperty(opponent, "hp", 4)
    room:setPlayerProperty(opponent, "shield", 2)
  end
  room:setPlayerProperty(player, "hp", 4)
  room:setPlayerProperty(ally, "hp", 1)
  room:setPlayerProperty(weaker, "kingdom", "qun")
  room:setPlayerProperty(weaker, "hp", 1)
  room:setPlayerProperty(unknown, "hp", 1)
  room:setPlayerProperty(hidden, "kingdom", "unknown")
  return weaker, otherEnemy, lastEnemy
end

function Testziqiao_robot_ai:testPublicFactionScoreUsesOneScaleForAidAttackAndPass()
  local cases = {
    { 9, { A = 21, C = 6 }, "C", -0.375, -0.825 },
    { 15, { A = 21, C = 6 }, "C", -0.145833333333, -0.520833333333 },
    { 11, { A = 13, C = 8 }, "C", 0.144736842105, -0.06432748538 },
    { 6, { A = 15, C = 6, D = 6 }, "C", -0.036827723974, -0.209526960945 },
    { 5, { A = 21, B = 17, D = 7 }, "D", -0.04107346789, -0.145974231605 },
  }
  for _, case in ipairs(cases) do
    local own, groups, target, low, high = table.unpack(case)
    lu.assertEquals(Diplomacy.score(own, groups, {}, 0, 1), 0)
    lu.assertAlmostEquals(Diplomacy.score(own, groups, { [target] = -1 }, 0, 0.75), low, 1e-5)
    lu.assertAlmostEquals(Diplomacy.score(own, groups, { [target] = -1 }, 0, 1.25), high, 1e-5)
  end
  local groups = { A = 21, C = 6 }
  local help = Diplomacy.score(9, groups, { C = 1 }, 0, 1)
  lu.assertAlmostEquals(help, 0.4875, 1e-8)
  lu.assertTrue(Diplomacy.score(9, groups, { C = 1 }, -0.5, 1) < 0)
  lu.assertTrue(Diplomacy.score(9, groups, { C = 1 }, -0.5, 1.25) > 0)
  lu.assertEquals(Diplomacy.containmentWeight({ personalityAxes = { cooperation = 1, strategy = 1 } }), 1.25)
end

function Testziqiao_robot_ai:testFactionWeightPrioritizesStrongerOpponentAndRecalculates()
  scenario(function(room, player, enemy, ally, unknown)
    local weaker, otherEnemy, lastEnemy = diplomacyTable(room, player, enemy, ally, unknown)
    give(room, player, "ziqiao__duel")
    lu.assertTrue(player.ai:attitude(enemy) < 0)
    lu.assertTrue(player.ai:attitude(weaker) > 0)
    lu.assertAlmostEquals(player.ai:attitude(ally), 1.25, 1e-8)
    ally.serverplayer:setState(fk.Player_Robot)
    lu.assertEquals(player.ai:attitude(ally), 1)
    lu.assertNil(player.ai:hostileScore(weaker, 100))
    lu.assertTrue(Diplomacy.attackPriority(player.ai, weaker, 100) < 0)
    lu.assertTrue(Diplomacy.attackPriority(player.ai, enemy, 100) <= -player.ai:attitude(enemy))
    lu.assertTrue(player.ai:isEnemy(weaker))
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { enemy.id })

    -- When Shu loses two members, giving the smaller side a card loses its value.
    room:setPlayerProperty(otherEnemy, "kingdom", "unknown")
    room:setPlayerProperty(lastEnemy, "kingdom", "unknown")
    lu.assertTrue(player.ai:attitude(weaker) < 0)
  end)
end

local function setDominantWei(room)
  local player, weaker, ally, stronger, teammate = table.unpack(room.players)
  for _, actor in ipairs(room.players) do
    actor:throwAllCards("he")
    actor.serverplayer:setState(actor == ally and fk.Player_Online or fk.Player_Robot)
    room:setPlayerProperty(actor, "hp", 4)
    room:setPlayerProperty(actor, "shield", 0)
    local kingdom = "wei"
    if actor == weaker then kingdom = "shu" end
    if actor == stronger or actor == teammate then kingdom = "wu" end
    room:setPlayerProperty(actor, "kingdom", kingdom)
  end
  return player, weaker, stronger, teammate
end

function Testziqiao_robot_ai:testStrongerEnemyHasAttackPriorityEvenWhenOurFactionLeads()
  scenario(function(room)
    local player, weaker, stronger, teammate = setDominantWei(room)
    local ai = player.ai
    lu.assertTrue(ai:attitude(weaker) < 0)
    lu.assertTrue(ai:attitude(stronger) < 0)
    lu.assertEquals(ai:hostileScore(stronger, 0), 0)
    lu.assertTrue(ai:hostileScore(stronger, 6) > ai:hostileScore(weaker, 6))

    local duel = give(room, player, "ziqiao__duel")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, duel.id)
    lu.assertEquals(#action.targets, 1)
    lu.assertTrue(action.targets[1] == stronger.id or action.targets[1] == teammate.id)
    local use = room:handleUseCardReply(player, action)
    use.disresponsiveList = table.simpleClone(room:getPresentPlayers())
    room:useCard(use)
    lu.assertEquals(room:getPlayerById(action.targets[1]).hp, 3)
  end)
end

function Testziqiao_robot_ai:testFactionStrengthAccountsForPublicHegemonyMarks()
  scenario(function(room)
    local player, weaker, stronger, teammate = setDominantWei(room)
    room:setPlayerProperty(teammate, "kingdom", "wei")
    local ai = player.ai
    local base = 4 * Diplomacy.pointsPerCard + 4 * Diplomacy.pointsPerHp
    local ownSize = #room.players - 2
    -- The target has no hand cards or equipment. At a six-point payoff
    -- the attack coefficient is 0.5 * 0.85, priced on a 12-point scale.
    local attackScale = 0.5 * 0.85 * 12
    local function expected(ownBonus, markerBonus)
      local change = Diplomacy.score(base * ownSize + ownBonus, { shu = base, wu = base + markerBonus },
        { wu = Diplomacy.pointsPerCard }, 0, 1)
      return -change / Diplomacy.pointsPerCard * attackScale
    end
    local function priority()
      return ai:hostileScore(stronger, 6)
    end
    lu.assertAlmostEquals(priority(), expected(0, 0), 1e-8)
    local markerValues = {
      { "@!!vanguard", 9.6 },
      { "@!!yinyangfish", 3.2 },
      { "@!!companion", 6.5 },
      { "@!!wild", 9.6 },
      { "@!!ziqiao_dianhou", 3 },
    }
    for _, item in ipairs(markerValues) do
      local mark, value = table.unpack(item)
      room:setPlayerMark(stronger, mark, 1)
      lu.assertAlmostEquals(priority(), expected(0, value), 1e-8)
      room:setPlayerMark(stronger, mark, 0)
    end
    room:setPlayerMark(stronger, "@!!vanguard", 2)
    room:setPlayerMark(stronger, "@!!wild", 1)
    room:setPlayerMark(player, "@!!yinyangfish", 2)
    lu.assertAlmostEquals(priority(), expected(6.4, 22.6), 1e-8)
    local marker = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"
    lu.assertEquals(marker.dianhou(room, weaker), 1)
    lu.assertEquals(marker.dianhou(room, room.players[3]), 2)
    lu.assertEquals(marker.dianhou(room, room.players[6]), 5)
    lu.assertEquals(marker.dianhou(room, player), 5)
    room:setCurrent(room.players[3])
    lu.assertEquals(marker.dianhou(room, stronger), 1)

    room:setPlayerProperty(weaker, "kingdom", "unknown")
    room:setPlayerMark(weaker, "@!!vanguard", 2)
    lu.assertAlmostEquals(priority(), attackScale, 1e-8)
  end)
end

function Testziqiao_robot_ai:testFactionStrengthOnlyCountsRevealedLordAndWildGenerals()
  scenario(function(room)
    local player, weaker, stronger, teammate = setDominantWei(room)
    room:setPlayerProperty(teammate, "kingdom", "wei")
    local ai = player.ai
    local ordinary = "ziqiao_test__shu_1"
    local wild = "ziqiao_test__wild_1"
    lu.assertEquals(GeneralValue.value(ai, ordinary, stronger, false), 2)
    lu.assertEquals(GeneralValue.value(ai, wild, stronger, false), 3)
    for _, special in ipairs({ "ziqiao_heg__em_shu001", wild }) do
      room:setPlayerProperty(stronger, "general", "anjiang")
      room:setPlayerMark(stronger, "__heg_general", special)
      lu.assertAlmostEquals(ai:hostileScore(stronger, 6), ai:hostileScore(weaker, 6), 1e-8)
      room:setPlayerProperty(stronger, "general", special)
      lu.assertTrue(ai:hostileScore(stronger, 6) > ai:hostileScore(weaker, 6))
    end
  end)
end

function Testziqiao_robot_ai:testFactionWeightAppliesToDisruptionAndInteractiveSkill()
  scenario(function(room, player, enemy, ally, unknown)
    local weaker = diplomacyTable(room, player, enemy, ally, unknown)
    player.serverplayer:setState(fk.Player_Robot)
    give(room, enemy, "ziqiao__peach")
    for _ = 1, 4 do give(room, weaker, "ziqiao__jink") end
    give(room, player, "ziqiao__dismantlement")
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { enemy.id })
    local picked = room:askToChoosePlayers(player, {
      min_num = 1, max_num = 1, targets = { weaker, enemy, ally, unknown },
      skill_name = "ziqiao__skill_shu005_2", prompt = "#ziqiao__skill_shu005_2-target", cancelable = true,
    })
    lu.assertEquals(table.map(picked, Util.IdMapper), { enemy.id })
    local sole = room:askToChoosePlayers(player, {
      min_num = 1, max_num = 1, targets = { weaker, ally, unknown },
      skill_name = "ziqiao__skill_shu005_2", prompt = "#ziqiao__skill_shu005_2-target", cancelable = true,
    })
    -- The weaker faction still checks the stronger one. With no hostile
    -- target left, declining the optional damage is better than killing it.
    lu.assertTrue(player.ai:attitude(weaker) > 0)
    lu.assertTrue(player.ai:attitude(unknown) > 0)
    lu.assertEquals(table.map(sole, Util.IdMapper), {})
  end)
end

function Testziqiao_robot_ai:testPiananUsesItsActualLegalTargetRequest()
  scenario(function(room, robot)
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    skillTest.installDualGenerals(room, robot, {
      main = "ziqiao_heg__qun094", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    for _, opponent in ipairs(room:getOtherPlayers(robot)) do
      room:setPlayerProperty(opponent, "kingdom", "shu")
    end
    robot.serverplayer:setState(fk.Player_Robot)
    room:setCurrent(robot)
    room:setPlayerProperty(robot, "phase", Player.Play)
    room.logic:trigger(fk.EventPhaseStart, robot, PhaseData:new { who = robot, phase = Player.Play })
    lu.assertEquals(robot:getHandcardNum(), 1)
    for _, opponent in ipairs(room:getOtherPlayers(robot)) do
      lu.assertTrue(opponent:isRemoved())
    end
  end)
end

function Testziqiao_robot_ai:testWangxiSharesCardsWithTheRivalThatContainsTheLeader()
  scenario(function(room, robot, enemy, ally, unknown)
    local weaker = diplomacyTable(room, robot, enemy, ally, unknown)
    skillTest.installDualGenerals(room, robot, {
      main = "ziqiao_heg__wei017", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    robot.serverplayer:setState(fk.Player_Robot)
    room:setCurrent(weaker)
    room:setPlayerProperty(weaker, "phase", Player.Play)
    room:setPlayerProperty(robot, "hp", 4)
    room:damage { from = weaker, to = robot, damage = 1 }
    lu.assertEquals(robot:getHandcardNum(), 1)
    lu.assertEquals(weaker:getHandcardNum(), 1)
  end)
end

function Testziqiao_robot_ai:testSharedDrawTargetRequestCanAidAWeakerRival()
  scenario(function(room, robot, enemy, ally, unknown)
    local weaker = diplomacyTable(room, robot, enemy, ally, unknown)
    robot.serverplayer:setState(fk.Player_Robot)
    local targets = room:askToChoosePlayers(robot, {
      targets = { enemy, weaker }, min_num = 1, max_num = 2, cancelable = true,
      skill_name = "ziqiao__skill_qunwei048_2", prompt = "#ziqiao__guian-target",
      extra_data = { ziqiao_ai_target_effect = { kind = "draw" } },
    })
    lu.assertEquals(table.map(targets, Util.IdMapper), { weaker.id })
  end)
end

function Testziqiao_robot_ai:testBefriendAttackingAndPeachRescueHelpAValuableCounterweight()
  scenario(function(room, player, enemy, ally, unknown)
    local weaker = diplomacyTable(room, player, enemy, ally, unknown)
    player.serverplayer:setState(fk.Player_Robot)
    local befriend = give(room, player, "ziqiao__befriend_attacking")
    local action = reply(player, "PlayCard", {})
    lu.assertEquals(action.card, befriend.id)
    lu.assertEquals(action.targets, { weaker.id })
    room:useCard(room:handleUseCardReply(player, action))
    lu.assertEquals(player:getHandcardNum(), 3)
    lu.assertEquals(weaker:getHandcardNum(), 1)
    lu.assertEquals(enemy:getHandcardNum(), 0)

    -- 固定摸牌内容，避免随机摸到第二张【桃】。
    player:throwAllCards("h")
    for _ = 1, 3 do give(room, player, "ziqiao__jink") end
    local peach = give(room, player, "ziqiao__peach")
    room:setPlayerProperty(weaker, "hp", 0)
    room:setPlayerProperty(ally, "hp", 0)
    local function askForPeach(target)
      return room:askToUseCard(player, {
        skill_name = "peach", pattern = "peach", prompt = "#AskForPeaches:" .. target.id,
        cancelable = true, extra_data = { fix_targets = { target.id } },
      })
    end
    lu.assertTrue(player.ai:attitude(weaker) > 0)
    ally.serverplayer:setState(fk.Player_Online)
    lu.assertNil(askForPeach(weaker))
    lu.assertNotNil(askForPeach(ally))
    ally.serverplayer:setState(fk.Player_Robot)
    lu.assertEquals(askForPeach(weaker).card.id, peach.id)
    lu.assertNotNil(askForPeach(ally))
  end)
end

function Testziqiao_robot_ai:testPeachRescueComparesCounterweightWithTheKeepCost()
  scenario(function(room, player, enemy, ally, unknown)
    local weaker, otherEnemy, lastEnemy = diplomacyTable(room, player, enemy, ally, unknown)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "shield", 0)
    room:setPlayerProperty(ally, "shield", 0)
    room:setPlayerProperty(weaker, "shield", 0)
    room:setPlayerProperty(ally, "hp", 3)
    room:setPlayerProperty(otherEnemy, "shield", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    room:setPlayerProperty(lastEnemy, "kingdom", "unknown")
    room:setPlayerProperty(weaker, "hp", 0)
    local peach = give(room, player, "ziqiao__peach")
    local function request()
      return room:askToUseCard(player, {
        skill_name = "peach", pattern = "peach", prompt = "#AskForPeaches:" .. weaker.id,
        cancelable = true, extra_data = { fix_targets = { weaker.id } },
      })
    end
    lu.assertNil(request())
    player.ai.personalityAxes = { cooperation = 1, strategy = 1 }
    lu.assertEquals(request().card.id, peach.id)
    player.ai.personalityAxes = nil
    local extra = give(room, player, "ziqiao__peach")
    local use = request()
    lu.assertNotNil(use)
    lu.assertTrue(use.card.id == peach.id or use.card.id == extra.id)
    use.tos = { weaker }
    room:useCard(use)
    lu.assertEquals(weaker.hp, 1)
    lu.assertEquals(player:getHandcardNum(), 1)
  end)
end

function Testziqiao_robot_ai:testAllianceExchangesOnlyCheapMarkedCardWithTemporaryAlly()
  scenario(function(room, player, enemy, ally, unknown)
    local weaker, otherEnemy, lastEnemy = diplomacyTable(room, player, enemy, ally, unknown)
    local peach = give(room, player, "ziqiao__peach", 3, Card.Diamond)
    local cheap = give(room, player, "ziqiao__lure_tiger", 10, Card.Diamond)
    local duel = give(room, player, "ziqiao__duel")
    room:setCardMark(peach, "@@alliance-public", 1)
    room:setCardMark(cheap, "@@alliance-public", 1)

    -- With no cooperation, normal actions have priority over the exchange.
    room:setPlayerProperty(otherEnemy, "kingdom", "unknown")
    room:setPlayerProperty(lastEnemy, "kingdom", "unknown")
    lu.assertEquals(reply(player, "PlayCard", {}).card, duel.id)
    room:setPlayerProperty(otherEnemy, "kingdom", "shu")
    room:setPlayerProperty(lastEnemy, "kingdom", "shu")

    local action = reply(player, "PlayCard", {})
    lu.assertEquals(action.card.skill, "ziqiao__alliance")
    lu.assertEquals(action.card.subcards, { cheap.id })
    lu.assertEquals(action.targets, { weaker.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardOwner(cheap.id).id, weaker.id)
    lu.assertEquals(room:getCardOwner(peach.id).id, player.id)
    lu.assertEquals(player:getHandcardNum(), 3)
  end)
end

function Testziqiao_robot_ai:testAllianceFallsBackToLowValueOnlyWhenAllRecipientsAreEnemies()
  scenario(function(room, player, enemy, ally, unknown)
    local _, otherEnemy, lastEnemy = diplomacyTable(room, player, enemy, ally, unknown)
    room:setPlayerProperty(otherEnemy, "kingdom", "unknown")
    room:setPlayerProperty(lastEnemy, "kingdom", "unknown")
    local peach = give(room, player, "ziqiao__peach", 3, Card.Diamond)
    room:setCardMark(peach, "@@alliance-public", 1)
    lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")
    local cheap = give(room, player, "ziqiao__lure_tiger", 10, Card.Diamond)
    room:setCardMark(cheap, "@@alliance-public", 1)
    local action = reply(player, "PlayCard", {})
    lu.assertEquals(action.card.skill, "ziqiao__alliance")
    lu.assertEquals(action.card.subcards, { cheap.id })
    lu.assertTrue(player.ai:isEnemy(room:getPlayerById(action.targets[1])))
  end)
end

function Testziqiao_robot_ai:testTemporaryAllyReceivesAidOnlyForHighValueWaterAttack()
  scenario(function(room, player, enemy, ally, unknown)
    local weaker = diplomacyTable(room, player, enemy, ally, unknown)
    player.serverplayer:setState(fk.Player_Robot)
    local expensive = give(room, player, "ziqiao__foresight")
    local gear = give(room, enemy, "ziqiao__blade")
    room:moveCardTo(gear, Card.PlayerEquip, enemy, fk.ReasonPut)
    local card = give(room, weaker, "ziqiao__drowning")
    Adaptation.setCardEntries(card, { { condition = "zhuzhan", effect = "execute_both" } })

    local function probe()
      local use = UseCardData:new { from = weaker, tos = { enemy }, card = card, extra_data = {} }
      Adaptation.prepare(room, use)
      Adaptation.resolve(room, use)
      return Adaptation.hasEffect(use, "execute_both") == true
    end
    lu.assertTrue(player.ai:attitude(weaker) > 0)
    player.ai.personalityAxes = { cooperation = -0.5 }
    local teamWeight = Diplomacy.supportWeight(player.ai, ally)
    player.ai.personalityAxes = { cooperation = 0.5 }
    lu.assertAlmostEquals(Diplomacy.supportWeight(player.ai, ally), teamWeight + 0.2, 1e-8)
    lu.assertFalse(player.ai:isFriend(weaker))
    lu.assertFalse(probe()) -- One weapon and a healthy target do not justify spending the high-value card.
    local cheap = give(room, player, "ziqiao__lure_tiger")
    room:setPlayerProperty(enemy, "hp", 1)
    room:setPlayerProperty(enemy, "shield", 0)
    room:setPlayerProperty(enemy, "chained", true)
    room:setPlayerProperty(ally, "chained", true)
    lu.assertFalse(probe())
    lu.assertEquals(room:getCardOwner(cheap.id).id, player.id)
    room:setPlayerProperty(ally, "chained", false)

    room:useCard { from = weaker, tos = { enemy }, card = card }
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(gear.id), Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(expensive.id).id, player.id)
    lu.assertEquals(enemy.hp, 0)
  end)
end

function Testziqiao_robot_ai:testTemporaryAidForDamageBoostUsesCheapCardAndCommonEnemy()
  scenario(function(room, player, enemy, ally, unknown)
    local weaker = diplomacyTable(room, player, enemy, ally, unknown)
    player.serverplayer:setState(fk.Player_Robot)
    local cheap = give(room, player, "ziqiao__slash")
    local other = give(room, player, "ziqiao__slash")
    local peach = give(room, player, "ziqiao__peach")
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    local function probe(target)
      local card = Fk:cloneCard("ziqiao__fire__slash")
      Adaptation.setCardEntries(card, { { condition = "zhuzhan", effect = "damage" } })
      local use = UseCardData:new { from = weaker, tos = { target }, card = card, extra_data = {} }
      Adaptation.prepare(room, use)
      Adaptation.resolve(room, use)
      return use.additionalDamage or 0
    end
    lu.assertEquals(probe(ally), 0)
    lu.assertEquals(probe(enemy), 1)
    lu.assertEquals(player:getHandcardNum(), 2)
    lu.assertTrue(room:getCardArea(cheap.id) == Card.DiscardPile or room:getCardArea(other.id) == Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(peach.id).id, player.id)
    local remaining = room:getCardOwner(cheap.id) == player and cheap or other
    room:throwCard(remaining.id, "test", player, player)
    room:setPlayerProperty(enemy, "hp", 4)
    lu.assertEquals(probe(enemy), 0)
    lu.assertEquals(room:getCardOwner(peach.id).id, player.id)
  end)
end

function Testziqiao_robot_ai:testHiddenRobotUsesItsOwnFactionOnlyForTacticalKnowledge()
  scenario(function(room, player, enemy, ally, unknown)
    local weaker = diplomacyTable(room, player, enemy, ally, unknown)
    room:setPlayerProperty(player, "kingdom", "unknown")
    give(room, player, "ziqiao__befriend_attacking")
    local cheap = give(room, player, "ziqiao__lure_tiger", 10, Card.Diamond)
    room:setCardMark(cheap, "@@alliance-public", 1)
    lu.assertTrue(player.ai:isEnemy(enemy))
    lu.assertFalse(player.ai:isFriend(ally))
    lu.assertFalse(player.ai:isEnemy(ally))
    lu.assertTrue(player.ai:attitude(weaker) > 0)
    lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")

    local duel = give(room, player, "ziqiao__duel")
    local action = reply(player, "PlayCard", {})
    lu.assertEquals(action.card, duel.id)
    lu.assertEquals(action.targets, { enemy.id })
  end)
end

function Testziqiao_robot_ai:testHumanAttitudeChangesCloseAttackAndSupportChoices()
  scenario(function(room, player, enemy, ally, unknown)
    local otherEnemy, otherAlly = table.unpack(room.players, 5)
    for _, target in ipairs(room.players) do
      local cards = target:getCardIds("h")
      if #cards > 0 then room:throwCard(cards, "test", target, target) end
      if target ~= player and target ~= enemy and target ~= ally then
        room:setPlayerProperty(target, "kingdom", "unknown")
      end
    end
    room:setPlayerProperty(otherEnemy, "kingdom", "shu")
    room:setPlayerProperty(otherAlly, "kingdom", "wei")
    room:setPlayerProperty(otherEnemy, "hp", enemy.hp)
    room:setPlayerProperty(otherAlly, "maxHp", ally.maxHp)
    player.serverplayer:setState(fk.Player_Robot)
    enemy.serverplayer:setState(fk.Player_Robot)
    ally.serverplayer:setState(fk.Player_Robot)
    otherEnemy.serverplayer:setState(fk.Player_Online)
    otherAlly.serverplayer:setState(fk.Player_Trust)
    unknown.serverplayer:setState(fk.Player_Online)
    local ai = player.ai
    local function checkAttackBonus(expected)
      lu.assertEquals(ai:hostileScore(enemy, 0), 0)
      lu.assertEquals(ai:hostileScore(otherEnemy, 0), 0)
      lu.assertAlmostEquals(ai:attitude(enemy) - ai:attitude(otherEnemy), expected, 1e-8)
    end
    local function checkSupportBonus(expected)
      expected = expected + 0.20 -- 已确认的人类队友
      lu.assertEquals(ai:supportScore(ally, 0), 0)
      lu.assertEquals(ai:supportScore(otherAlly, 0), 0)
      lu.assertAlmostEquals(ai:attitude(otherAlly) - ai:attitude(ally), expected, 1e-8)
      lu.assertAlmostEquals(ai:supportScore(otherAlly, 2), 2 * (1 + expected), 1e-8)
    end
    for _, sample in ipairs({
      { -1, 0.35, -0.15 }, { -0.5, 0.20, -0.05 }, { 0, 0.05, 0.05 },
      { 0.5, -0.10, 0.15 }, { 1, -0.25, 0.25 },
    }) do
      ai.personalityAxes = { humanAttitude = sample[1] }
      checkAttackBonus(sample[2])
      checkSupportBonus(sample[3])
    end

    give(room, player, "ziqiao__duel")
    ai.personalityAxes = { humanAttitude = 0 }
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { otherEnemy.id })
    ai.personalityAxes = { humanAttitude = -1 }
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { otherEnemy.id })
    ai.personalityAxes = { humanAttitude = 1 }
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { enemy.id })

    room:setPlayerProperty(player, "phase", Player.NotActive)
    local function chooseAlly()
      local chosen = room:askToChoosePlayers(player, {
        min_num = 1, max_num = 1, targets = { ally, otherAlly, otherEnemy, unknown },
        skill_name = "ziqiao__skill_han015_3", prompt = "#ziqiao__skill_han015_3-target", cancelable = true,
      })
      return table.map(chosen, Util.IdMapper)
    end
    lu.assertEquals(chooseAlly(), { otherAlly.id })
    ai.personalityAxes = { humanAttitude = 0 }
    lu.assertEquals(chooseAlly(), { otherAlly.id })
    ai.personalityAxes = { humanAttitude = -1 }
    lu.assertEquals(chooseAlly(), { otherAlly.id })

    room.settings._mode = { [Locked.ruleKey] = Locked.humanVsAI }
    checkAttackBonus(0.35)
    room.settings.gameMode = Modes.locked
    checkAttackBonus(0.45)
    checkSupportBonus(-0.05)
    lu.assertEquals(chooseAlly(), { otherAlly.id })
    ai.personalityAxes = { humanAttitude = 0 }
    checkAttackBonus(0.15)
    checkSupportBonus(0.15)
    lu.assertEquals(chooseAlly(), { otherAlly.id })
    ai.personalityAxes = { humanAttitude = 0.5 }
    checkAttackBonus(0)
    ai.personalityAxes = { humanAttitude = 1 }
    otherEnemy.serverplayer:setState(fk.Player_Trust)
    room.settings.gameMode = Modes.humanVsAI
    checkAttackBonus(-0.15)
    checkSupportBonus(0.35)
    -- 同等收益下，极友好的机器人优先攻击电脑，中立机器人优先攻击真人。
    room:setPlayerProperty(player, "phase", Player.Play)
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { enemy.id })
    ai.personalityAxes = { humanAttitude = 0 }
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { otherEnemy.id })
    for _, sample in ipairs({
      { "ziqiao_hostility_slight", 0.05 }, { "ziqiao_hostility_medium", 0.15 },
      { "ziqiao_hostility_high", 0.30 }, { "ziqiao_hostility_crisis", 0.50 }, { "invalid", 0.15 },
    }) do
      room.settings._mode[Locked.hostilityKey] = sample[1]
      ai.personalityAxes = { humanAttitude = 0.4 }
      checkAttackBonus(sample[2] - 0.12)
      checkSupportBonus(0.23)
      local target = sample[2] > 0.12 and otherEnemy or enemy
      lu.assertEquals(reply(player, "PlayCard", {}).targets, { target.id })
    end
    room.settings._mode[Locked.hostilityKey] = "ziqiao_hostility_crisis"
    room:setPlayerProperty(player, "phase", Player.NotActive)
    ai.personalityAxes = { humanAttitude = 1 }
    player.serverplayer:setState(fk.Player_Trust)
    checkAttackBonus(-0.20)
    ai.personalityAxes = { humanAttitude = 0 }
    checkAttackBonus(0.1)
    player.serverplayer:setState(fk.Player_Robot)
    room.settings.gameMode = Modes.locked
    room.settings._mode[Locked.ruleKey] = Locked.twoVsTwo
    ai.personalityAxes = { humanAttitude = 1 }
    checkAttackBonus(-0.25)
    checkSupportBonus(0.25)
  end)
end

function Testziqiao_robot_ai:testWildPlayersShareAGroupOnlyWithPublicCountry()
  scenario(function(room, player, enemy)
    for _, target in ipairs({ player, enemy }) do
      room:setPlayerProperty(target, "kingdom", "wild")
      room:setPlayerProperty(target, "role", "heg_qin")
      room:setPlayerProperty(target, "role_shown", false)
    end
    lu.assertFalse(player.ai:isFriend(enemy))
    lu.assertTrue(player.ai:isEnemy(enemy))
    room:setPlayerProperty(player, "role_shown", true)
    room:setPlayerProperty(enemy, "role_shown", true)
    lu.assertTrue(player.ai:isFriend(enemy))
    lu.assertFalse(player.ai:isEnemy(enemy))
  end)
end

function Testziqiao_robot_ai:testDecisionDeadlineCancelsStuckReplyAndNextRequestWorks()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local card = give(room, player, "ziqiao__foresight")
    local ai = player.ai
    local previousHook, previousMask, previousCount = debug.gethook()
    local originalHandler = room.current_request_handler
    local deadline = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.deadline"
    local runDeadline = deadline.run
    local time, clockReads = 0, 0
    function ai:handlePlayCard()
      time = 10 * 1000 * 1000
      while true do end
    end
    deadline.run = function(reply, robot)
      return runDeadline(reply, robot, function()
        clockReads = clockReads + 1
        return time
      end)
    end

    local req = Request:new(player, "PlayCard")
    req.timeout = 1
    local ok, answer = pcall(req.getResult, req, player)
    deadline.run = runDeadline
    ai.handlePlayCard = nil

    assert(ok, answer)
    lu.assertEquals(answer, "")
    lu.assertTrue(clockReads >= 2)
    lu.assertNil(ai.handler)
    lu.assertTrue(room.current_request_handler == originalHandler)
    local hook, mask, count = debug.gethook()
    lu.assertTrue(hook == previousHook)
    lu.assertEquals(mask, previousMask)
    lu.assertEquals(count, previousCount)
    lu.assertEquals(room:getCardOwner(card.id).id, player.id)

    local nextRequest = Request:new(player, "PlayCard")
    lu.assertEquals(nextRequest:getResult(player).card, card.id)
  end)
end

function Testziqiao_robot_ai:testForesightThroughPlayCard()
  scenario(function(room, player)
    local card = give(room, player, "ziqiao__foresight")
    local answer = reply(player, "PlayCard", {})
    lu.assertEquals(answer.card, card.id)
    local use = room:handleUseCardReply(player, answer)
    lu.assertNotNil(use)
    room:useCard(use)
    lu.assertEquals(player:getHandcardNum(), 2)
  end)
end

function Testziqiao_robot_ai:testForesightSetsTheKnownLowValueCardAsideForImmediateDraw()
  scenario(function(room, player)
    local foresight = give(room, player, "ziqiao__foresight")
    local weak = room:printCard("ziqiao__lightning", Card.Heart, 5)
    local known = room:printCard("ziqiao__nullification", Card.Club, 5)
    local replacement = room:printCard("ziqiao__jink", Card.Heart, 5)
    for _, card in ipairs({ replacement, known, weak }) do
      room:moveCards { ids = { card.id }, toArea = Card.DrawPile,
        drawPilePosition = 1, moveReason = fk.ReasonPut }
    end
    player.serverplayer:setState(fk.Player_Robot)
    room:useCard { from = player, tos = { player }, card = foresight }
    lu.assertItemsEquals(player:getCardIds("h"), { known.id, replacement.id })
    lu.assertEquals(room.draw_pile[#room.draw_pile], weak.id)
  end)
end

function Testziqiao_robot_ai:testDuelResponseUsesTheSameDamageAndCardCostValuation()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    for _, actor in ipairs({ ally, enemy }) do
      actor:throwAllCards("he")
      room:setPlayerProperty(actor, "hp", 3)
      room:setPlayerProperty(actor, "shield", 0)
    end
    room:setPlayerProperty(player, "hp", 4)
    room:setPlayerProperty(player, "shield", 0)
    local slash = give(room, player, "ziqiao__slash")
    room:useCard { from = ally, tos = { player }, card = Fk:cloneCard("ziqiao__duel") }
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(ally.hp, 3)
    lu.assertIs(room:getCardOwner(slash.id), player)

    FkTest.setNextReplies(enemy, { "" })
    room:useCard { from = enemy, tos = { player }, card = Fk:cloneCard("ziqiao__duel") }
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testRanksPublicAndHiddenTargetsAndProtectsAllies()
  scenario(function(room, player, enemy, ally, unknown)
    for _, target in ipairs(room.players) do
      target.serverplayer:setState(target == ally and fk.Player_Online or fk.Player_Robot)
      if target ~= player and target ~= enemy and target ~= ally then
        room:setPlayerProperty(target, "kingdom", "unknown")
      end
    end
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun" })
    give(room, player, "ziqiao__unexpectation")
    room:setPlayerProperty(ally, "hp", 1)
    room:setPlayerProperty(unknown, "hp", 1)
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { enemy.id })
    room:setPlayerProperty(enemy, "kingdom", "unknown")
    player.ai.personalityAxes = { risk = 1 }
    local action = reply(player, "PlayCard", {})
    lu.assertNotEquals(action.targets[1], ally.id)

    for _, actor in ipairs(room.players) do
      room:setPlayerProperty(actor, "kingdom", "unknown")
      actor:throwAllCards("h")
    end
    room:setPlayerMark(player, "__heg_kingdom", "wei")
    local hidden = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hidden_targets"
    lu.assertEquals(hidden.side(player.ai, enemy), "unknown")
    lu.assertFalse(player.ai:isEnemy(enemy))
    player.serverplayer:setState(fk.Player_Robot)
    local slash = give(room, player, "ziqiao__slash")
    local use = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(use.card, slash.id)
    local target = room:getPlayerById(use.targets[1])
    local hp = target.hp
    room:useCard(room:handleUseCardReply(player, use))
    lu.assertTrue(target.hp < hp)
    for i = 1, 4 do room:setPlayerProperty(room.players[i], "kingdom", "wei") end
    lu.assertEquals(hidden.side(player.ai, room.players[5]), "enemy")
  end)
end

function Testziqiao_robot_ai:testHiddenAttackUsesFixedHostilityAndLinearRiskBias()
  scenario(function(room, player, enemy)
    local hidden = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hidden_targets"
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun" })
    for _, actor in ipairs(room:getOtherPlayers(player)) do
      actor.serverplayer:setState(fk.Player_Robot)
      room:setPlayerProperty(actor, "kingdom", "unknown")
      room:setPlayerProperty(actor, "hp", 4)
      room:setPlayerProperty(actor, "shield", 0)
      actor:throwAllCards("he")
    end
    local slash = give(room, player, "ziqiao__slash")
    local ai = player.ai
    lu.assertEquals(hidden.side(ai, enemy), "unknown")
    for _, sample in ipairs({ { -1, 0 }, { -0.5, 0.05 }, { 0, 0.10 }, { 0.5, 0.15 }, { 1, 0.20 } }) do
      ai.personalityAxes = { risk = sample[1] }
      lu.assertAlmostEquals(ai:attitude(enemy), -0.30 - sample[2], 1e-8)
    end
    ai.personalityAxes = { risk = 0 }
    room:setBanner("all_kingdoms", { "wei", "shu" })
    lu.assertAlmostEquals(ai:attitude(enemy), -0.40, 1e-8)
    room:setPlayerProperty(room.players[5], "kingdom", "wei")
    lu.assertAlmostEquals(ai:attitude(enemy), -0.40, 1e-8)
    local priority = Diplomacy.attackPriority(ai, enemy, 6)
    lu.assertAlmostEquals(priority, 0.40 * 0.5 * 0.85, 1e-8)
    -- A lethal hit clears the card's hold cost even with the neutral bias.
    room:setPlayerProperty(enemy, "hp", 1)
    local attack = reply(player, "PlayCard", {})
    lu.assertEquals(attack.card, slash.id)
    lu.assertEquals(attack.targets, { enemy.id })
    lu.assertFalse(ai:isEnemy(enemy))
    room:setPlayerProperty(enemy, "kingdom", "shu")
    lu.assertAlmostEquals(Diplomacy.attackPriority(ai, enemy, 6), priority / 0.40, 1e-8)
  end)
end

function Testziqiao_robot_ai:testHiddenContainmentDependsOnHowPublicStrengthIsSplit()
  scenario(function(room, player, shu, wu, hidden)
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun" })
    local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
    local kingdoms = { "wei", "shu", "wu" }
    for i, actor in ipairs(room.players) do
      actor.serverplayer:setState(fk.Player_Robot)
      actor:throwAllCards("he")
      room:setPlayerProperty(actor, "kingdom", kingdoms[i] or "unknown")
      room:setPlayerProperty(actor, "hp", 4)
      room:setPlayerProperty(actor, "shield", 0)
      give(room, actor, actor == player and "ziqiao__duel" or "ziqiao__jink")
    end
    -- All seats have 36 public strength. Only the candidate hidden seat
    -- enters its own estimate, and cannot change the two revealed scores.
    local ai = player.ai
    local base = -0.30 - 0.10
    local split = 2 * 36 * 36 / (108 * 110.4)
    local shuBefore = ai:attitude(shu)
    lu.assertAlmostEquals(ai:attitude(hidden), base + split, 1e-8)
    lu.assertAlmostEquals(ai:attitude(shu), shuBefore, 1e-8)
    lu.assertTrue(ai:attitude(hidden) > shuBefore)
    -- Compare the targets independently of the option to save the card.
    local duel = Fk:cloneCard("ziqiao__duel")
    local function bestTargetId()
      local target = cards.bestCandidate(ai, { shu, wu, hidden }, function(target)
        return cards.scoreTarget(ai, duel, target)
      end)
      return target and target.id
    end
    lu.assertEquals(bestTargetId(), shu.id)
    hidden.serverplayer:setState(fk.Player_Online)
    ai.personalityAxes = { risk = 1 }
    lu.assertEquals(bestTargetId(), hidden.id)
    hidden.serverplayer:setState(fk.Player_Robot)
    ai.personalityAxes = { risk = 0 }

    -- Two equally strong pairs contain one another more than two lone seats.
    room:setPlayerProperty(room.players[5], "kingdom", "shu")
    room:setPlayerProperty(room.players[6], "kingdom", "wu")
    lu.assertEquals(bestTargetId(), hidden.id)
    room:setPlayerProperty(room.players[5], "kingdom", "unknown")
    room:setPlayerProperty(room.players[6], "kingdom", "unknown")

    room:setPlayerProperty(shu, "kingdom", "wu")
    local united = 72 * 36 / (72 * 74.4)
    lu.assertAlmostEquals(ai:attitude(hidden), base + united, 1e-8)
    lu.assertAlmostEquals(ai:attitude(wu), -1, 1e-8)
    local second = reply(player, "PlayCard", {})
    lu.assertTrue(second.targets[1] == shu.id or second.targets[1] == wu.id)

    hidden:throwAllCards("h")
    room:setPlayerProperty(hidden, "hp", 1)
    local weak = 72 * 36 / (51.6 * 54)
    lu.assertAlmostEquals(ai:attitude(hidden), base + weak, 1e-8)
    lu.assertTrue(ai:attitude(hidden) > 0)
    lu.assertNil(ai:hostileScore(hidden, 100))
    lu.assertFalse(ai:isFriend(hidden))
    ai.personalityAxes = { cooperation = 1, strategy = 1 }
    lu.assertAlmostEquals(ai:attitude(hidden), base + 1.25 * weak, 1e-8)
  end)
end

function Testziqiao_robot_ai:testHumanAttackScalesWithStrongestPresentOpponent()
  scenario(function(room, player, human, other, strong)
    for i = 6, 8 do
      room:killPlayer { who = room.players[i], extra_data = { ignorePunishment = true } }
    end
    room:setPlayerProperty(other, "kingdom", "qun")
    room:setPlayerProperty(strong, "kingdom", "wu")
    for _, actor in ipairs(room:getPresentPlayers()) do
      actor.serverplayer:setState(fk.Player_Robot)
      actor:throwAllCards("he")
      room:setPlayerProperty(actor, "hp", 3)
      room:setPlayerProperty(actor, "shield", 0)
    end
    -- Two Wu seats face three singletons. Before scaling, +0.35 would
    -- push the lone human above Wu even with identical tactical payoffs.
    local ai = player.ai
    local highest, base = -ai:attitude(strong), ai:attitude(human)
    lu.assertTrue(highest > 0 and highest < 0.5)
    lu.assertTrue(0.35 - base > highest)
    local scale = highest / 0.5
    human.serverplayer:setState(fk.Player_Online)
    ai.personalityAxes = { humanAttitude = -1 }
    lu.assertAlmostEquals(ai:attitude(human), base - 0.35 * scale, 1e-8)
    lu.assertAlmostEquals(ai:attitude(strong), -highest, 1e-8)
    local chosen = room:askToChoosePlayers(player, {
      targets = { human, strong }, min_num = 1, max_num = 1, cancelable = false,
      skill_name = "ziqiao__skill_shu085b_1", prompt = "#ziqiao__skill_shu085b_1-duel",
    })
    lu.assertEquals(chosen[1].id, strong.id)
    ai.personalityAxes = { humanAttitude = 1 }
    lu.assertAlmostEquals(ai:attitude(human), base + 0.25 * scale, 1e-8)
    room.settings.gameMode = Modes.humanVsAI
    room.settings._mode = { [Locked.hostilityKey] = "ziqiao_hostility_high" }
    lu.assertAlmostEquals(ai:attitude(human), base, 1e-8)
    ai.personalityAxes = { humanAttitude = 0.5 }
    lu.assertAlmostEquals(ai:attitude(human), base - 0.15 * scale, 1e-8)
    player.serverplayer:setState(fk.Player_Trust)
    lu.assertAlmostEquals(ai:attitude(human), base + 0.05 * scale, 1e-8)
  end)
end

function Testziqiao_robot_ai:testHiddenHostilityThresholdDoesNotScaleSupport()
  scenario(function(room, player, human, ally)
    for _, actor in ipairs(room:getOtherPlayers(player)) do
      if actor ~= ally then room:setPlayerProperty(actor, "kingdom", "unknown") end
    end
    human.serverplayer:setState(fk.Player_Online)
    ally.serverplayer:setState(fk.Player_Online)
    local ai = player.ai
    -- No public opponent, so the unknown seats have no containment term.
    ai.personalityAxes = { humanAttitude = -1, risk = -1 }
    lu.assertAlmostEquals(ai:attitude(human), -0.30 - 0.35 * 0.60, 1e-8)
    lu.assertAlmostEquals(ai:attitude(ally), 1.05, 1e-8)
    ai.personalityAxes.risk = 1
    lu.assertAlmostEquals(ai:attitude(human), -0.50 - 0.35, 1e-8)
  end)
end

function Testziqiao_robot_ai:testHiddenAndHumanAttitudeAdjustmentsStack()
  scenario(function(room, player, enemy, ally, hiddenHuman)
    local hidden = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hidden_targets"
    local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun" })
    for _, actor in ipairs(room:getOtherPlayers(player)) do
      if actor ~= enemy then room:setPlayerProperty(actor, "kingdom", "unknown") end
      actor.serverplayer:setState(fk.Player_Robot)
      actor:throwAllCards("he")
      room:setPlayerProperty(actor, "hp", 4)
      room:setPlayerProperty(actor, "shield", 0)
    end
    room:setPlayerProperty(player, "hp", 4)
    room:setPlayerProperty(player, "shield", 0)
    for _, teammate in ipairs({ ally, room.players[5] }) do
      room:setPlayerProperty(teammate, "kingdom", "wei")
      room:setPlayerProperty(teammate, "shield", 2)
    end
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(hiddenHuman, "hp", 1)
    local duel = give(room, player, "ziqiao__duel")
    local ai = player.ai
    lu.assertEquals(hidden.side(ai, hiddenHuman), "unknown")
    lu.assertFalse(ai:isEnemy(hiddenHuman))
    local base = ai:attitude(hiddenHuman)
    lu.assertTrue(base < 0 and base > -0.40)
    local score = cards.attackValue(ai, duel, hiddenHuman)
    lu.assertNotNil(score)
    for _, state in ipairs({ fk.Player_Robot, fk.Player_Online, fk.Player_Trust }) do
      hiddenHuman.serverplayer:setState(state)
      for _, attitude in ipairs({ -1, 0, 1 }) do
        ai.personalityAxes = { humanAttitude = attitude }
        local adjustment = state == fk.Player_Robot and 0 or 0.30 * attitude - 0.05
        local expected = base + adjustment
        lu.assertAlmostEquals(ai:attitude(hiddenHuman), expected, 1e-8)
        if expected > 0 then
          lu.assertNil(cards.attackValue(ai, duel, hiddenHuman))
        else
          lu.assertAlmostEquals(cards.attackValue(ai, duel, hiddenHuman), score * expected / base, 1e-8)
        end
      end
    end

    hiddenHuman.serverplayer:setState(fk.Player_Online)
    -- The linear bias is independent of containment and human preference.
    for _, risk in ipairs({ -1, 0, 1 }) do
      ai.personalityAxes = { humanAttitude = -1, risk = risk }
      lu.assertAlmostEquals(ai:attitude(hiddenHuman), base - 0.35 - 0.10 * risk, 1e-8)
      ai.personalityAxes = { humanAttitude = 1, risk = risk }
      lu.assertAlmostEquals(ai:attitude(hiddenHuman), base + 0.25 - 0.10 * risk, 1e-8)
      lu.assertAlmostEquals(ai:attitude(enemy), -1, 1e-8)
    end
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { enemy.id })
    room.settings.gameMode = Modes.locked
    room.settings._mode = { [Locked.ruleKey] = Locked.humanVsAI }
    room.ziqiaoOpeningRobots = {}
    for _, actor in ipairs(room.players) do
      room.ziqiaoOpeningRobots[actor.id] = actor ~= player and actor ~= hiddenHuman
    end
    lu.assertEquals(hidden.side(ai, hiddenHuman), "friend")
    lu.assertAlmostEquals(ai:attitude(hiddenHuman), 1.35, 1e-8)
    lu.assertNil(cards.attackValue(ai, duel, hiddenHuman))
    room.ziqiaoOpeningRobots[player.id] = true
    player.serverplayer:setState(fk.Player_Robot)
    ai.personalityAxes = { humanAttitude = 1, risk = -1 }
    lu.assertEquals(hidden.side(ai, hiddenHuman), "enemy")
    lu.assertAlmostEquals(ai:attitude(hiddenHuman), -0.85, 1e-8)
    lu.assertNotNil(cards.attackValue(ai, duel, hiddenHuman))
    ai.personalityAxes = { humanAttitude = 0, risk = -1 }
    lu.assertAlmostEquals(ai:attitude(hiddenHuman), -1.15, 1e-8)
    room.settings._mode[Locked.hostilityKey] = "ziqiao_hostility_crisis"
    lu.assertAlmostEquals(ai:attitude(hiddenHuman), -1.50, 1e-8)
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { hiddenHuman.id })
  end)
end

local function slashArmorTargets(room, player, enemy, armorName)
  local alternative = player:getLastAlive()
  for _, target in ipairs(room.players) do
    if target ~= player then
      room:setPlayerProperty(target, "kingdom", (target == enemy or target == alternative) and "shu" or "unknown")
    end
  end
  room:setPlayerProperty(enemy, "hp", 1)
  room:setPlayerProperty(enemy, "shield", 0)
  room:setPlayerProperty(alternative, "hp", 2)
  room:throwCard(enemy:getCardIds("h"), "test", enemy, enemy)
  room:throwCard(alternative:getCardIds("h"), "test", alternative, alternative)
  if armorName then room:moveCardTo(give(room, enemy, armorName), Card.PlayerEquip, enemy, fk.ReasonPut) end
  player.serverplayer:setState(fk.Player_Robot)
  return alternative
end

local function isolateArmoredEnemy(room, enemy)
  for _, other in ipairs(room.players) do
    if other ~= enemy then room:setPlayerProperty(other, "kingdom", "wei") end
  end
  -- Keep the game running after the lethal hit. This opponent is outside
  -- both the ordinary and Qinggang Sword attack ranges.
  room:setPlayerProperty(room.players[5], "kingdom", "qun")
end

function Testziqiao_robot_ai:testSlashSkipsEffectiveVineUnlessArmorIsIgnored()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy, "ziqiao__vine")
    local slash = give(room, player, "ziqiao__slash")
    for _, target in ipairs({ enemy, alternative }) do
      lu.assertTrue(player:canUseTo(slash, target))
    end
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).targets, { alternative.id })
    isolateArmoredEnemy(room, enemy)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")

    local fire = give(room, player, "ziqiao__fire__slash")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, fire.id)
    lu.assertEquals(action.targets, { enemy.id })
    room:throwCard(fire.id, "test", player, player)

    local sword = give(room, player, "ziqiao__qinggang_sword")
    room:moveCardTo(sword, Card.PlayerEquip, player, fk.ReasonPut)
    action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, slash.id)
    lu.assertEquals(action.targets, { enemy.id })
    room:useCard(room:handleUseCardReply(player, action))
    lu.assertEquals(enemy.hp, 0)
  end)
end

function Testziqiao_robot_ai:testSlashAvoidsEightDiagramUnlessAttackerCanRetrialOrForceHit()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy, "ziqiao__eight_diagram")
    give(room, player, "ziqiao__fire__slash")
    local function target()
      return Request:new(player, "PlayCard"):getResult(player).targets
    end
    lu.assertEquals(target(), { alternative.id })
    room:setPlayerProperty(alternative, "kingdom", "unknown")
    lu.assertEquals(target(), { enemy.id })
    room:setPlayerProperty(alternative, "kingdom", "shu")

    local sword = give(room, player, "ziqiao__qinggang_sword")
    room:moveCardTo(sword, Card.PlayerEquip, player, fk.ReasonPut)
    lu.assertEquals(target(), { enemy.id })
    room:throwCard(sword.id, "test", player, player)

    local retrial = "ziqiao__skill_wei002_2"
    room:handleAddLoseSkills(player, retrial, nil, false, true)
    lu.assertEquals(target(), { enemy.id })
    room:handleAddLoseSkills(player, "-" .. retrial .. "|ziqiao__skill_shu008_1", nil, false, true)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.targets, { enemy.id })

    local red = room:printCard("ziqiao__slash", Card.Heart, 3)
    room:moveCardTo(red, Card.DrawPile)
    -- An extra point is nonlethal here, so its discounted value ties guaranteed damage.
    room:setPlayerProperty(enemy, "hp", 3)
    enemy.serverplayer:setState(fk.Player_Robot)
    room:useCard(room:handleUseCardReply(player, action))
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(room:getCardArea(red.id), Card.DrawPile, "烈勇应跳过八卦阵的判定")
  end)
end

function Testziqiao_robot_ai:testLieyongRiskPreferenceChangesTheNativeChoiceAtEqualExpectedDamage()
  scenario(function(room, player, enemy)
    slashArmorTargets(room, player, enemy, "ziqiao__eight_diagram")
    enemy.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu008_1", nil, false, true)
    local red = room:printCard("ziqiao__slash", Card.Heart, 3)
    room:moveCardTo(red, Card.DrawPile)

    local function attack(risk)
      player.ai.personalityAxes = { tactics = 1, risk = risk }
      room:setPlayerProperty(enemy, "hp", 3)
      room:useCard { from = player, tos = { enemy }, card = give(room, player, "ziqiao__slash") }
    end

    attack(-1)
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(room:getCardArea(red.id), Card.DrawPile)

    attack(1)
    lu.assertEquals(enemy.hp, 3)
    lu.assertEquals(room:getCardArea(red.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testBlackSlashSkipsNiohShieldUnlessArmorIsIgnored()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy, "ziqiao__nioh_shield")
    local black = give(room, player, "ziqiao__thunder__slash", 7, Card.Club)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, black.id)
    lu.assertEquals(action.targets, { alternative.id })

    isolateArmoredEnemy(room, enemy)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
    local red = give(room, player, "ziqiao__slash", 8, Card.Heart)
    action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, red.id)
    lu.assertEquals(action.targets, { enemy.id })
    room:throwCard(red.id, "test", player, player)

    room:moveCardTo(give(room, player, "ziqiao__qinggang_sword"), Card.PlayerEquip, player, fk.ReasonPut)
    action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, black.id)
    lu.assertEquals(action.targets, { enemy.id })
    room:useCard(room:handleUseCardReply(player, action))
    lu.assertEquals(enemy.hp, 0)
  end)
end

function Testziqiao_robot_ai:testRobotRanksSlashVariantsByElementalDamage()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy, "ziqiao__vine")
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(alternative, "hp", 1)
    local normal = give(room, player, "ziqiao__slash")
    local fire = give(room, player, "ziqiao__fire__slash")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, fire.id)
    lu.assertEquals(action.targets, { enemy.id })

    room:throwCard(enemy:getCardIds("e"), "test", enemy, enemy)
    room:moveCardTo(give(room, enemy, "ziqiao__peace_spell"), Card.PlayerEquip, enemy, fk.ReasonPut)
    room:setPlayerProperty(alternative, "kingdom", "unknown")
    action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, normal.id)
    lu.assertEquals(action.targets, { enemy.id })
  end)
end

function Testziqiao_robot_ai:testRobotRanksSlashVariantsByTriggeredDamageAndExtraTarget()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy)
    room:setPlayerProperty(enemy, "hp", 3)
    room:setPlayerProperty(alternative, "hp", 3)
    room:setPlayerProperty(alternative, "kingdom", "unknown")
    local fire = give(room, player, "ziqiao__fire__slash")
    local normal = give(room, player, "ziqiao__slash")
    Adaptation.setCardEntries(fire, { { condition = "canqu", effect = "damage" } })
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, normal.id)

    room:setPlayerProperty(player, "hp", 1)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, fire.id)
    room:useCard(room:handleUseCardReply(player, action))
    lu.assertEquals(enemy.hp, 1)

    player:setCardUseHistory("slash", 0, Player.HistoryPhase)
    room:setPlayerProperty(enemy, "hp", 3)
    room:setPlayerProperty(alternative, "kingdom", "shu")
    local extra = give(room, player, "ziqiao__slash")
    Adaptation.setCardEntries(extra, { { condition = "canqu", effect = "add_target" } })
    action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, extra.id)
    room:useCard(room:handleUseCardReply(player, action))
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(alternative.hp, 2)
  end)
end

function Testziqiao_robot_ai:testRobotUsesFreeThunderSlashBeforeSpendingItsAllowance()
  scenario(function(room, player, enemy)
    slashArmorTargets(room, player, enemy)
    room:setPlayerProperty(enemy, "hp", 4)
    local normal = give(room, player, "ziqiao__slash")
    local thunder = give(room, player, "ziqiao__thunder__slash", 9, Card.Spade)
    Adaptation.setCardEntries(thunder, { { condition = "gujun", effect = "ignore_times" } })
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, thunder.id)
    room:useCard(room:handleUseCardReply(player, action))
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 0)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, normal.id)
  end)
end

function Testziqiao_robot_ai:testIceDamageComparesActualDamageAndSequentialDiscards()
  scenario(function(room, player, enemy)
    slashArmorTargets(room, player, enemy)
    room:setPlayerProperty(enemy, "hp", 4)
    local function freeze(amount)
      room:damage { from = player, to = enemy, damage = amount, damageType = fk.IceDamage }
    end
    local hand = give(room, enemy, "ziqiao__jink")
    freeze(1)
    lu.assertEquals(enemy.hp, 3)
    lu.assertEquals(room:getCardArea(hand.id), Card.PlayerHand)

    give(room, enemy, "ziqiao__jink")
    freeze(1)
    lu.assertEquals(enemy.hp, 3)
    lu.assertTrue(enemy:isKongcheng())

    room:setPlayerProperty(enemy, "hp", 4)
    room:moveCardTo(give(room, enemy, "ziqiao__eight_diagram"), Card.PlayerEquip, enemy, fk.ReasonPut)
    room:moveCardTo(give(room, enemy, "ziqiao__blade"), Card.PlayerEquip, enemy, fk.ReasonPut)
    give(room, player, "ziqiao__slash")
    local ice = give(room, player, "ziqiao__ice__slash")
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, ice.id)
    freeze(2)
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(#enemy:getCardIds("e"), 2)
    freeze(1)
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(#enemy:getCardIds("e"), 0)
  end)
end

function Testziqiao_robot_ai:testBronzeSparrowSkipsSatisfiedOrWorthlessEntries()
  scenario(function(room, player, enemy)
    slashArmorTargets(room, player, enemy, "ziqiao__nioh_shield")
    isolateArmoredEnemy(room, enemy)
    room:setPlayerProperty(enemy, "hp", 4)
    room:moveCardTo(give(room, player, "ziqiao__bronze_sparrow"), Card.PlayerEquip, player, fk.ReasonPut)
    local skill = "ziqiao__bronze_sparrow_skill"
    local function slash(name, suit, entries)
      local card = give(room, player, name, 7, suit)
      Adaptation.setCardEntries(card, entries)
      local use = UseCardData:new { from = player, tos = { enemy }, card = card }
      room:useCard(use)
      return Adaptation.getResult(use).entries
    end
    local blocked = slash("ziqiao__slash", Card.Spade, {
      { condition = "canqu", effect = "damage" },
      { condition = "canqu", effect = "add_target" },
    })
    lu.assertFalse(blocked[1].triggered)
    lu.assertFalse(blocked[2].triggered)
    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryTurn), 0)

    room:setPlayerProperty(player, "hp", 1)
    local natural = slash("ziqiao__fire__slash", Card.Heart, { { condition = "canqu", effect = "damage" } })
    lu.assertTrue(natural[1].triggered)
    lu.assertNil(natural[1].ignored_by)
    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryTurn), 0)
  end)
end

function Testziqiao_robot_ai:testBronzeSparrowChoosesTheUnmetEntryWithTheHighestPositiveGain()
  scenario(function(room, player, enemy)
    slashArmorTargets(room, player, enemy)
    room:setPlayerProperty(player, "hp", 3)
    room:setPlayerProperty(enemy, "hp", 4)
    room:moveCardTo(give(room, player, "ziqiao__bronze_sparrow"), Card.PlayerEquip, player, fk.ReasonPut)
    local slash = give(room, player, "ziqiao__fire__slash")
    Adaptation.setCardEntries(slash, {
      { condition = "canqu", effect = "draw" },
      { condition = "canqu", effect = "damage" },
    })
    local use = UseCardData:new { from = player, tos = { enemy }, card = slash }
    room:useCard(use)
    local entries = Adaptation.getResult(use).entries
    lu.assertFalse(entries[1].triggered)
    lu.assertTrue(entries[2].triggered)
    lu.assertEquals(entries[2].ignored_by, "ziqiao__bronze_sparrow_skill")
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(player:usedSkillTimes("ziqiao__bronze_sparrow_skill", Player.HistoryTurn), 1)
  end)
end

function Testziqiao_robot_ai:testSlashAvoidsZouyuOnlyBeforeItProvidesAResponse()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy, "ziqiao__zouyu_fan")
    give(room, player, "ziqiao__thunder__slash")
    room:handleAddLoseSkills(player, "ziqiao__skill_qun010_2", nil, false, true)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).targets, { alternative.id })

    local sword = give(room, player, "ziqiao__qinggang_sword")
    room:moveCardTo(sword, Card.PlayerEquip, player, fk.ReasonPut)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).targets, { enemy.id })
    room:throwCard(sword.id, "test", player, player)

    FkTest.setNextReplies(enemy, { "1" })
    local response = room:askToResponse(enemy, { pattern = "jink", skill_name = "jink", cancelable = true })
    lu.assertNotNil(response)
    lu.assertEquals(response.card.skillName, "ziqiao__zouyu_fan_skill")
    room:responseCard(response)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).targets, { enemy.id })
  end)
end

function Testziqiao_robot_ai:testQianxiCanDiscardTheDrawFromAnEmptyHand()
  scenario(function(room, player, enemy)
    local other = slashArmorTargets(room, player, enemy)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu019_2", nil, false, true)
    local draw = room:printCard("ziqiao__slash", Card.Spade, 5)
    room:moveCardTo(draw, Card.DrawPile)
    room:setPlayerProperty(player, "phase", Player.Start)
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Start })
    lu.assertEquals(room:getCardArea(draw.id), Card.DrawPile)

    give(room, other, "ziqiao__jink")
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Start })
    lu.assertEquals(room:getCardArea(draw.id), Card.DiscardPile)
    lu.assertEquals(Qianxi.colorsFor(other), { Card.Black })
    lu.assertEquals(Qianxi.colorsFor(enemy), {})
  end)
end

function Testziqiao_robot_ai:testQianxiKeepsValuableCardsOrTradesForAHitAfterDrawing()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu019_2", nil, false, true)
    local slash = give(room, player, "ziqiao__slash", 7, Card.Spade)
    local jink = give(room, player, "ziqiao__jink", 2, Card.Heart)
    local cheap = room:printCard("ziqiao__lightning", Card.Spade, 1)
    room:moveCardTo(cheap, Card.DrawPile)
    room:setPlayerProperty(enemy, "hp", 3)
    for _ = 1, 2 do give(room, enemy, "ziqiao__jink") end
    room:setPlayerProperty(player, "phase", Player.Start)
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Start })
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertItemsEquals(player:getCardIds("h"), { slash.id, jink.id })
    lu.assertEquals(Qianxi.colorsFor(enemy), { Card.Black })

    Qianxi.clear(room)
    local draw = room:printCard("ziqiao__nullification", Card.Heart, 5)
    room:moveCardTo(draw, Card.DrawPile)
    room:setPlayerProperty(enemy, "hp", 1)
    for _ = 1, 2 do give(room, enemy, "ziqiao__jink") end
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Start })
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
    lu.assertItemsEquals(player:getCardIds("h"), { slash.id, draw.id })
    lu.assertEquals(Qianxi.colorsFor(enemy), { Card.Red })
    lu.assertEquals(#Qianxi.colorsFor(alternative), 0)
  end)
end

function Testziqiao_robot_ai:testSlashPrefersEmptyOrRestrictedEnemiesAndAvoidsDamageReactions()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy)
    room:setPlayerProperty(enemy, "hp", 3)
    room:setPlayerProperty(alternative, "hp", 3)
    give(room, player, "ziqiao__slash")
    for _ = 1, 3 do give(room, enemy, "ziqiao__jink") end
    local function target()
      return Request:new(player, "PlayCard"):getResult(player).targets
    end
    lu.assertEquals(target(), { alternative.id })
    for _ = 1, 3 do give(room, alternative, "ziqiao__jink") end
    Qianxi.ensureRule(room)
    Qianxi.addRestriction(room, enemy, player, Card.Red)
    lu.assertEquals(target(), { enemy.id })

    room:handleAddLoseSkills(enemy, "ziqiao__skill_wei001_1", nil, false, true)
    lu.assertEquals(target(), { alternative.id })
    room:handleAddLoseSkills(enemy, "-ziqiao__skill_wei001_1|ziqiao__skill_shu004_2", nil, false, true)
    enemy.serverplayer:setState(fk.Player_Robot)
    room:throwCard(enemy:getCardIds("h"), "test", enemy, enemy)
    lu.assertTrue(enemy:getMark("@@ziqiao__skill_shu004_2_kong") > 0)
    lu.assertEquals(target(), { alternative.id })
  end)
end

function Testziqiao_robot_ai:testSpearConvertsTwoCardsWhenExpectedDamageCoversTheirCost()
  scenario(function(room, player, enemy)
    slashArmorTargets(room, player, enemy)
    room:setPlayerProperty(enemy, "hp", 3)
    room:moveCardTo(give(room, player, "ziqiao__spear"), Card.PlayerEquip, player, fk.ReasonPut)
    local first = give(room, player, "ziqiao__lightning")
    local second = give(room, player, "ziqiao__lure_tiger")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__spear_skill")
    lu.assertItemsEquals(action.card.subcards, { first.id, second.id })

    room:throwCard(second.id, "test", player, player)
    give(room, player, "ziqiao__peach")
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
  end)
end

function Testziqiao_robot_ai:testShensuComparesTheExtraSlashWithLosingHp()
  scenario(function(room, player, enemy)
    slashArmorTargets(room, player, enemy)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei008_1", nil, false, true)
    room:setPlayerProperty(player, "hp", 1)
    local phase = { phase = Player.Discard, skipped = false }
    room.logic:trigger(fk.EventPhaseChanging, player, phase)
    lu.assertFalse(phase.skipped)

    room:setPlayerProperty(player, "hp", 4)
    room.logic:trigger(fk.EventPhaseChanging, player, phase)
    lu.assertTrue(phase.skipped)
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(enemy.hp, 0)
  end)
end

function Testziqiao_robot_ai:testDriveTigerChoosesAnAttackDealerAndAValuableVictim()
  scenario(function(room, player, enemy, victim)
    for _, target in ipairs(room:getOtherPlayers(player, false)) do
      room:setPlayerProperty(target, "kingdom", (target == enemy or target == victim) and "shu" or "unknown")
      room:throwCard(target:getCardIds("h"), "test", target, target)
    end
    room:setPlayerProperty(player, "hp", 3)
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(victim, "hp", 1)
    room:setPlayerProperty(victim, "shield", 0)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei013_1", nil, false, true)
    player.serverplayer:setState(fk.Player_Robot)
    local high = give(room, player, "ziqiao__lightning", 13)
    give(room, enemy, "ziqiao__jink", 2)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_wei013_1")
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(high.id), Card.DiscardPile)
    lu.assertEquals(victim.hp, 0)
  end)
end

function Testziqiao_robot_ai:testFenyueChoosesLowPindianCardForForcedFireSlash()
  scenario(function(room, player, enemy)
    slashArmorTargets(room, player, enemy)
    room:handleAddLoseSkills(player, "ziqiao__skill_han013_1", nil, false, true)
    local material = give(room, player, "ziqiao__lightning", 8)
    give(room, enemy, "ziqiao__jink", 2)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_han013_1")
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
    lu.assertEquals(enemy.hp, 0)
  end)
end

local function restrictedSlashWine(general, kingdom, chained)
  scenario(function(room, player, enemy, ally)
    skillTest.installDualGenerals(room, player, {
      main = general, deputy = "ziqiao_test__" .. kingdom .. "_2", kingdom = kingdom, hp = 3,
    })
    player.serverplayer:setState(fk.Player_Robot)
    for _, other in ipairs(room:getOtherPlayers(player)) do
      other:throwAllCards("he")
      room:setPlayerProperty(other, "hp", 2)
      room:setPlayerProperty(other, "shield", 0)
      if other ~= enemy then
        room:setPlayerProperty(other, "kingdom", other == ally and kingdom or "unknown")
      end
    end
    room:setPlayerProperty(ally, "hp", 3)
    if chained then
      player:setSkillUseHistory("ziqiao__skill_jin017_2", 1, Player.HistoryGame) -- 排除〖遄征〗
      ally:setChainState(true)
    end
    player:addCardUseHistory("slash", 1)
    local slash = give(room, player, "ziqiao__thunder__slash", 8, Card.Club)
    local wine = give(room, player, "ziqiao__analeptic", 9, Card.Spade)
    lu.assertTrue(player:canUseTo(slash, ally))
    lu.assertNotIsTrue(player:canUseTo(slash, enemy))
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
    lu.assertEquals(room:getCardArea(wine.id), Card.PlayerHand)

    -- Shift the bypass to the enemy without changing the cards or resetting use history.
    if chained then
      ally:setChainState(false)
      enemy:setChainState(true)
    else
      room:setPlayerProperty(enemy, "hp", 3)
    end
    local hp = enemy.hp
    local drink = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(drink.card, wine.id)
    room:useCard(room:handleUseCardReply(player, drink))
    local attack = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(attack.card, slash.id)
    lu.assertEquals(attack.targets, { enemy.id })
    room:useCard(room:handleUseCardReply(player, attack))
    lu.assertEquals(enemy.hp, hp - 2)
  end)
end

function Testziqiao_robot_ai:testAnalepticChecksBaolieFirstTarget()
  restrictedSlashWine("ziqiao_heg__shuwei041", "wei", false)
end

function Testziqiao_robot_ai:testAnalepticChecksZongrongFirstTarget()
  restrictedSlashWine("ziqiao_heg__jin017", "jin", true)
end

function Testziqiao_robot_ai:testAnalepticRequiresEnoughExpectedExtraDamage()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy, "ziqiao__eight_diagram")
    room:setPlayerProperty(alternative, "kingdom", "unknown")
    room:setPlayerProperty(enemy, "hp", 4)
    local slash = give(room, player, "ziqiao__slash")
    local wine = give(room, player, "ziqiao__analeptic")
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, slash.id)
    room:throwCard(enemy:getCardIds("e"), "test", enemy, enemy)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, wine.id)
  end)
end

function Testziqiao_robot_ai:testFudiPaysForSafeDamageAndKeepsExpensiveCards()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy)
    room:setPlayerProperty(alternative, "kingdom", "unknown")
    room:setPlayerProperty(player, "hp", 4)
    room:setPlayerProperty(enemy, "hp", 4)
    room:handleAddLoseSkills(player, "ziqiao__skill_qun023_2", nil, false, true)
    player.serverplayer:setState(fk.Player_Robot)
    local peach = give(room, player, "ziqiao__peach")
    room:damage { from = enemy, to = player, damage = 1 }
    lu.assertEquals(enemy.hp, 4)
    lu.assertEquals(room:getCardOwner(peach.id).id, player.id)
    local cheap = give(room, player, "ziqiao__lightning")
    room:damage { from = enemy, to = player, damage = 1 }
    lu.assertEquals(enemy.hp, 3)
    lu.assertEquals(room:getCardOwner(cheap.id).id, enemy.id)
  end)
end

function Testziqiao_robot_ai:testRemovalCanHitHostileHiddenTargetsButNotAllies()
  scenario(function(room, player, enemy, ally)
    for _, target in ipairs(room.players) do
      if target ~= player and target ~= enemy and target ~= ally then
        room:setPlayerProperty(target, "kingdom", "unknown")
      end
    end
    give(room, player, "ziqiao__chasing_near")
    lu.assertEquals(reply(player, "PlayCard", {}).targets, { enemy.id })
    room:setPlayerProperty(enemy, "kingdom", "unknown")
    local target = room:getPlayerById(reply(player, "PlayCard", {}).targets[1])
    lu.assertEquals(target.kingdom, "unknown")
    lu.assertTrue(player.ai:attitude(target) < 0)
    for _, other in ipairs(room:getOtherPlayers(player)) do
      if other ~= ally then other:throwAllCards("he") end
    end
    lu.assertFalse(ally:isNude())
    lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")
  end)
end

function Testziqiao_robot_ai:testJuyiPaysForABlockedSlashInsteadOfDying()
  scenario(function(room, robot, enemy)
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    keepPublicOpponents(room, robot, enemy)
    skillTest.installDualGenerals(room, robot, {
      main = "ziqiao_heg__shuhan077", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    room:setPlayerProperty(enemy, "kingdom", "wei")
    robot.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(robot, "hp", 1)
    room:setPlayerProperty(robot, "shield", 0)
    local sourceHp = enemy.hp
    room:moveCardTo(give(room, enemy, "ziqiao__nioh_shield"), Card.PlayerEquip, enemy, fk.ReasonPut)
    local slash = give(room, robot, "ziqiao__slash", 7, Card.Club)
    room:setCurrent(enemy)
    room:setPlayerProperty(enemy, "phase", Player.Play)
    room:useCard { from = enemy, tos = { robot }, card = give(room, enemy, "ziqiao__duel", 6, Card.Club) }
    lu.assertEquals(robot:usedSkillTimes("ziqiao__skill_shuhan077_1", Player.HistoryTurn), 1)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
    lu.assertEquals(enemy.hp, sourceHp)
    lu.assertEquals(robot.hp, 1)
  end)
end

function Testziqiao_robot_ai:testSelfRescueSpendsWineBeforeTheMoreValuablePeach()
  scenario(function(room, robot)
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    robot.serverplayer:setState(fk.Player_Robot)
    local wine = give(room, robot, "ziqiao__analeptic")
    local peach = give(room, robot, "ziqiao__peach")
    lu.assertTrue(peach.id < wine.id)
    room:setPlayerProperty(robot, "hp", 0)
    room:enterDying { who = robot }
    lu.assertEquals(robot.hp, 1)
    lu.assertEquals(room:getCardArea(wine.id), Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(peach.id).id, robot.id)
  end)
end

function Testziqiao_robot_ai:testNullificationRequiresAnEvaluatedThreat()
  scenario(function(room, player, _, ally)
    give(room, player, "ziqiao__nullification")
    local handler = room.request_handlers.AskForUseCard
    local confirm = handler.doOKButton
    handler.doOKButton = function() error("Physical robot replies must not notify the client dashboard") end
    local ok, action = pcall(reply, player, "AskForUseCard", {
      "nullification", "nullification", "#AskForNullificationWithoutTo:" .. ally.id, true, {}, {},
    })
    handler.doOKButton = confirm
    assert(ok, action)
    lu.assertEquals(action, "__cancel")
  end)
end

function Testziqiao_robot_ai:testNullificationSavesAllyFromDuelAfterDecliningCheapRemoval()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    for _, actor in ipairs(room.players) do
      room:throwCard(actor:getCardIds("h"), "test", actor, actor)
    end
    local nullification = give(room, player, "ziqiao__nullification")
    local card = give(room, ally, "ziqiao__lure_tiger")
    local asked = {}
    local askToNullification = room.askToNullification
    function room:askToNullification(players, params)
      if table.contains(players, player) then table.insert(asked, params.event_data.card.trueName) end
      return askToNullification(self, players, params)
    end
    skillTest.withSkillRequests(room, "dismantlement_skill", {
      askToChooseCard = function() return card.id end,
    }, function()
      room:useCard { from = enemy, tos = { ally }, card = give(room, enemy, "ziqiao__dismantlement") }
    end)
    lu.assertEquals(room:getCardArea(card.id), Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(nullification.id).id, player.id)
    room:setPlayerProperty(ally, "hp", 1)
    room:setPlayerProperty(ally, "shield", 0)
    room:useCard { from = enemy, tos = { ally }, card = give(room, enemy, "ziqiao__duel") }
    lu.assertEquals(ally.hp, 1)
    lu.assertEquals(room:getCardArea(nullification.id), Card.DiscardPile)
    lu.assertEquals(asked, { "dismantlement", "duel" })
  end)
end

local function startTrickTurn(room, robot, source)
  for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
  room:setCurrent(source)
  room:setPlayerProperty(source, "phase", Player.Play)
  robot.serverplayer:setState(fk.Player_Robot)
end

function Testziqiao_robot_ai:testXiacePreservesTeammateSlashExceptForLethalDamage()
  scenario(function(room, robot, _, source)
    startTrickTurn(room, robot, source)
    room:handleAddLoseSkills(robot, "ziqiao__skill_jin058_1", nil, false, true)
    local mark = require("packages.ziqiao_hanjin.pkg.ziqiao_sp.common").XIACE_MINUS_MARK
    local material = give(room, robot, "ziqiao__lightning")
    room:setPlayerProperty(robot, "hp", 2)
    room:useCard { from = source, tos = { robot }, card = give(room, source, "ziqiao__duel") }
    lu.assertEquals(robot.hp, 1)
    lu.assertEquals(source:getMark(mark), 0)
    room:useCard { from = source, tos = { robot }, card = give(room, source, "ziqiao__duel") }
    lu.assertEquals(source:getMark(mark), 1)
    lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
    lu.assertEquals(robot.hp, 1)
  end)
end

function Testziqiao_robot_ai:testZuociKeepsDiscountedNationalNullificationAgainstAlliedUnexpectation()
  scenario(function(room, robot, _, lord)
    local target = room.players[5]
    skillTest.installDualGenerals(room, robot, {
      main = "ziqiao_heg__qun009", deputy = "ziqiao_test__qun_2", kingdom = "qun", hp = 3,
    })
    robot:hideGeneral(true)
    skillTest.installDualGenerals(room, lord, {
      main = "ziqiao_heg__em_qun010", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    startTrickTurn(room, robot, lord)
    for i = 4, #room.players do
      local actor = room.players[i]
      actor:hideGeneral(true)
      actor:hideGeneral(false)
      room:setPlayerProperty(actor, "kingdom", "unknown")
    end
    target.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(target, "hp", 4)
    room:setPlayerProperty(target, "shield", 0)
    for _ = 1, 4 do give(room, target, "ziqiao__jink", 5, Card.Spade) end
    local response = give(room, robot, "ziqiao__guozhan__nullification", 13, Card.Club)
    for _ = 1, robot:getMaxCards() + 2 do give(room, robot, "ziqiao__slash") end
    lu.assertTrue(robot.ai:isFriend(lord))
    lu.assertTrue(robot.ai:attitude(target) < 0)
    lu.assertAlmostEquals(Cost.value(robot.ai, response.id), 4, 1e-8)
    local asked = false
    local ask = room.askToNullification
    function room:askToNullification(players, params)
      if params.event_data.card.trueName == "unexpectation" and table.contains(players, robot) then asked = true end
      return ask(self, players, params)
    end
    room:useCard { from = lord, tos = { target }, card = give(room, lord, "ziqiao__unexpectation", 3, Card.Heart) }
    lu.assertTrue(asked)
    lu.assertEquals(room:getCardArea(response.id), Card.PlayerHand)
    lu.assertEquals(target.hp, 3)
  end)
end

function Testziqiao_robot_ai:testNullificationScalesHiddenDamageWithAttitudeAndProtectsFromLethalDuel()
  scenario(function(room, robot, source, _, target)
    startTrickTurn(room, robot, source)
    local kingdoms = { "wei", "shu", "shu" }
    target.serverplayer:setState(fk.Player_Robot)
    for i, actor in ipairs(room.players) do
      room:setPlayerProperty(actor, "kingdom", kingdoms[i] or "unknown")
      room:setPlayerProperty(actor, "hp", 4)
      room:setPlayerProperty(actor, "shield", 0)
    end
    target:hideGeneral(true)
    target:hideGeneral(false)
    room:setPlayerProperty(target, "kingdom", "unknown")
    local response = give(room, robot, "ziqiao__nullification")
    local duel = give(room, source, "ziqiao__duel")
    local effect = CardEffectData:new { from = source, to = target, card = duel }
    local attitude = robot.ai:attitude(target)
    lu.assertTrue(attitude > 0 and attitude < 1)
    lu.assertAlmostEquals(Nullification.threat(robot.ai, effect), 6 * attitude, 1e-8)
    room:setPlayerProperty(target, "hp", 1)
    room:useCard { from = source, tos = { target }, card = duel }
    lu.assertEquals(room:getCardArea(response.id), Card.DiscardPile)
    lu.assertEquals(target.hp, 1)
  end)
end

function Testziqiao_robot_ai:testNullificationSeparatesHiddenDyingFromChainedAllyDamage()
  scenario(function(room, robot, source, ally, hidden)
    startTrickTurn(room, robot, source)
    keepPublicOpponents(room, robot, source)
    hidden.serverplayer:setState(fk.Player_Robot)
    ally.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(hidden, "hp", 1)
    room:setPlayerProperty(ally, "hp", 3)
    room:setPlayerProperty(hidden, "shield", 0)
    room:setPlayerProperty(ally, "shield", 0)
    local effect = CardEffectData:new {
      from = source, to = hidden, card = Fk:cloneCard("ziqiao__duel"), extra_data = { ziqiao_damage_type = fk.FireDamage },
    }
    lu.assertTrue(robot.ai:attitude(hidden) < 0)
    lu.assertEquals(Nullification.threat(robot.ai, effect), 0)
    lu.assertTrue(Damage.incoming(robot.ai, effect, hidden).unsafe)
    hidden:setChainState(true)
    ally:setChainState(true)
    lu.assertEquals(Nullification.threat(robot.ai, effect), 6)
    local counter = CardEffectData:new {
      from = source, card = Fk:cloneCard("ziqiao__nullification"), responseToEvent = effect,
    }
    lu.assertEquals(Nullification.threat(robot.ai, counter), -6)
    effect.to = ally
    lu.assertEquals(Nullification.threat(robot.ai, effect), 6)
  end)
end

function Testziqiao_robot_ai:testLetsAllyChooseDuelButStopsSameDamageFromAlliedVolley()
  scenario(function(room, robot, _, source)
    startTrickTurn(room, robot, source)
    room:setPlayerProperty(robot, "hp", 2)
    room:setPlayerProperty(robot, "shield", 0)
    local response = give(room, robot, "ziqiao__nullification")
    room:useCard { from = source, tos = { robot }, card = give(room, source, "ziqiao__duel") }
    lu.assertEquals(robot.hp, 1)
    lu.assertEquals(room:getCardArea(response.id), Card.PlayerHand)
    room:setPlayerProperty(robot, "hp", 2)
    room:useCard { from = source, tos = { robot }, card = give(room, source, "ziqiao__archery_attack") }
    lu.assertEquals(robot.hp, 2)
    lu.assertEquals(room:getCardArea(response.id), Card.DiscardPile)

    -- Half of 14 exactly equals the card cost; a tie preserves the card.
    room:setPlayerProperty(robot, "hp", 3)
    response = give(room, robot, "ziqiao__nullification")
    room:useCard { from = source, tos = { robot }, card = give(room, source, "ziqiao__duel"), additionalDamage = 1 }
    lu.assertEquals(robot.hp, 1)
    lu.assertEquals(room:getCardArea(response.id), Card.PlayerHand)
  end)
end

function Testziqiao_robot_ai:testTemporaryPartnerAttacksCloserAlly()
  for _, ownFaction in ipairs({ true, false }) do
    scenario(function(room, robot, enemy, ally, source)
      local victim = diplomacyTable(room, robot, enemy, ally, source)
      startTrickTurn(room, robot, source)
      room:setPlayerProperty(source, "kingdom", "jin")
      room:setPlayerProperty(source, "hp", 4)
      room:setPlayerProperty(room.players[8], "kingdom", "shu")
      if ownFaction then victim = ally end
      room:setPlayerProperty(victim, "shield", 0)
      local response = give(room, robot, "ziqiao__nullification")
      lu.assertTrue(robot.ai:attitude(source) > 0)
      lu.assertTrue(Diplomacy.allianceTrust(robot.ai, victim) > Diplomacy.allianceTrust(robot.ai, source))
      room:useCard { from = source, tos = { victim }, card = give(room, source, "ziqiao__duel") }
      lu.assertEquals(room:getCardArea(response.id), Card.DiscardPile)
      lu.assertEquals(victim.hp, 1)
    end)
  end
end

local function allyAttacksTemporaryPartner(anotherRival)
  scenario(function(room, robot, enemy, source, unknown)
    local victim = diplomacyTable(room, robot, enemy, source, unknown)
    startTrickTurn(room, robot, source)
    if anotherRival then
      -- Keep exactly the public table used in testTemporaryPartnerAttacksCloserAlly.
      room:setPlayerProperty(unknown, "kingdom", "jin")
      room:setPlayerProperty(unknown, "hp", 4)
      room:setPlayerProperty(room.players[8], "kingdom", "shu")
    end
    room:setPlayerProperty(victim, "shield", 0)
    local response = give(room, robot, "ziqiao__nullification")
    lu.assertTrue(robot.ai:attitude(victim) > 0)
    room:useCard { from = source, tos = { victim }, card = give(room, source, "ziqiao__duel") }
    lu.assertEquals(room:getCardArea(response.id), Card.PlayerHand)
    local hits = room.logic:getActualDamageEvents(1, function(event)
      return event.data.from == source and event.data.to == victim
    end, Player.HistoryGame)
    -- A dying character can subsequently be saved.
    lu.assertEquals(#hits, 1)
  end)
end

function Testziqiao_robot_ai:testAllyChoosesToAttackOurTemporaryPartner()
  allyAttacksTemporaryPartner(true)
end

function Testziqiao_robot_ai:testAllyIntendsAttackOnValuablePartnerJustBelowNullificationCost()
  allyAttacksTemporaryPartner(false)
end

function Testziqiao_robot_ai:testStopsAllysFireAttackWhenTheRobotIsAChainedBystander()
  scenario(function(room, robot, enemy, source)
    startTrickTurn(room, robot, source)
    keepPublicOpponents(room, robot, enemy)
    room:setPlayerProperty(robot, "hp", 1)
    room:setPlayerProperty(robot, "shield", 0)
    robot:setChainState(true)
    enemy:setChainState(true)
    give(room, enemy, "ziqiao__jink")
    give(room, source, "ziqiao__slash")
    local response = give(room, robot, "ziqiao__nullification")
    room:useCard { from = source, tos = { enemy }, card = give(room, source, "ziqiao__fire_attack") }
    lu.assertEquals(room:getCardArea(response.id), Card.DiscardPile)
    lu.assertEquals(robot.hp, 1)
    lu.assertTrue(robot.chained)
  end)
end

function Testziqiao_robot_ai:testOnlyDeclaredVictimGetsTrustDiscountOnChainedDamage()
  scenario(function(room, robot, victim, source)
    startTrickTurn(room, robot, source)
    room:setPlayerProperty(victim, "kingdom", source.kingdom)
    for _, p in ipairs({ victim, robot }) do
      room:setPlayerProperty(p, "hp", 3)
      room:setPlayerProperty(p, "shield", 0)
    end
    local card = Fk:cloneCard("ziqiao__duel")
    local use = { from = source, tos = { victim }, card = card, ziqiaoTrickTargetChoosers = { [victim] = source } }
    local effect = CardEffectData:new {
      from = source, to = victim, tos = use.tos, card = card, use = use, extra_data = { ziqiao_damage_type = fk.FireDamage },
    }
    local function check()
      use.ziqiaoTrickTargetChoosers[victim] = nil
      local full = Nullification.threat(robot.ai, effect)
      use.ziqiaoTrickTargetChoosers[victim] = source
      return full, Nullification.threat(robot.ai, effect)
    end
    local direct, weighted = check()
    lu.assertTrue(direct > 0)
    lu.assertAlmostEquals(weighted, direct / 2, 1e-8)
    victim:setChainState(true)
    robot:setChainState(true)
    for _, hp in ipairs({ 3, 1 }) do
      room:setPlayerProperty(robot, "hp", hp)
      local full, chosen = check()
      lu.assertTrue(full > direct)
      lu.assertAlmostEquals(chosen, full - direct / 2, 1e-8)
    end
  end)
end

function Testziqiao_robot_ai:testSnatchDiscountsTheVictimsLossAndPreservesTheCastersGain()
  scenario(function(room, robot, _, source)
    startTrickTurn(room, robot, source)
    give(room, robot, "ziqiao__nullification")
    local card = Fk:cloneCard("ziqiao__snatch")
    local use = { from = source, tos = { robot }, card = card, ziqiaoTrickTargetChoosers = {} }
    local effect = CardEffectData:new { from = source, to = robot, card = card, tos = use.tos, use = use }
    local full = Nullification.threat(robot.ai, effect)
    use.ziqiaoTrickTargetChoosers[robot] = source
    local gain = Income.drawValue(robot.ai, source, 1)
    lu.assertTrue(full + gain > 0)
    lu.assertAlmostEquals(Nullification.threat(robot.ai, effect), (full + gain) / 2 - gain, 1e-8)
  end)
end

function Testziqiao_robot_ai:testFriendlyFireAttackAndPublicGracePool()
  scenario(function(room, robot, enemy, source)
    startTrickTurn(room, robot, source)
    keepPublicOpponents(room, robot, enemy)
    room:setPlayerProperty(robot, "hp", 1)
    room:setPlayerProperty(robot, "shield", 0)
    local response = give(room, robot, "ziqiao__nullification")
    give(room, source, "ziqiao__jink")
    source.serverplayer:setState(fk.Player_Robot)
    room:useCard { from = source, tos = { robot }, card = give(room, source, "ziqiao__fire_attack") }
    lu.assertEquals(robot.hp, 1)
    lu.assertEquals(room:getCardArea(response.id), Card.PlayerHand)

    local peach = room:printCard("ziqiao__peach").id
    local filler = room:printCard("ziqiao__lightning").id
    local grace = CardEffectData:new {
      card = Fk:cloneCard("ziqiao__amazing_grace"), from = source, to = enemy, tos = { enemy, robot },
      extra_data = { AGFilled = { peach, filler } },
    }
    room:setPlayerProperty(enemy, "hp", 1)
    local contested = Nullification.threat(robot.ai, grace)
    grace.extra_data.AGFilled = { filler }
    lu.assertTrue(contested > Cost.value(robot.ai, response.id))
    lu.assertTrue(Nullification.threat(robot.ai, grace) < contested)
  end)
end

function Testziqiao_robot_ai:testCounterRestoresFriendlyDismantlementOfIndulgence()
  scenario(function(room, robot, enemy, source)
    startTrickTurn(room, robot, source)
    local victim = room.players[4]
    room:setPlayerProperty(victim, "kingdom", source.kingdom)
    local delay = give(room, victim, "ziqiao__indulgence")
    room:moveCardTo(delay, Card.PlayerJudge, victim, fk.ReasonPut)
    local response = give(room, robot, "ziqiao__nullification")
    local counter = give(room, enemy, "ziqiao__nullification")
    local ask = room.askToNullification
    function room:askToNullification(players, params)
      if params.event_data.card.trueName == "dismantlement" then
        lu.assertNil(ask(self, { robot }, params))
        return { from = enemy, card = counter }
      end
      return ask(self, players, params)
    end
    room:useCard { from = source, tos = { victim }, card = give(room, source, "ziqiao__dismantlement") }
    lu.assertEquals(room:getCardArea(response.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(counter.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(delay.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testBefriendAttackingOnRobotUsesTheCastersFactionStrength()
  for _, majorEnemy in ipairs({ false, true }) do
    scenario(function(room, robot, source, ally, third)
      for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
      keepPublicOpponents(room, robot, source, third)
      for _, actor in ipairs({ robot, source, ally, third }) do
        room:setPlayerProperty(actor, "hp", 3)
        room:setPlayerProperty(actor, "shield", 0)
      end
      if majorEnemy then
        room:setPlayerProperty(third, "kingdom", source.kingdom)
      else
        for _, seat in ipairs({ 5, 6, 7 }) do
          local actor = room.players[seat]
          room:setPlayerProperty(actor, "kingdom", "qun")
          room:setPlayerProperty(actor, "hp", 4)
          room:setPlayerProperty(actor, "shield", 2)
        end
        room:setPlayerProperty(third, "kingdom", "qun")
        room:setPlayerProperty(source, "hp", 1)
      end
      room:setCurrent(source)
      room:setPlayerProperty(source, "phase", Player.Play)
      robot.serverplayer:setState(fk.Player_Robot)
      robot.ai.personalityAxes = { tactics = 0.8 }
      local response = give(room, robot, "ziqiao__nullification")
      room:useCard { from = source, tos = { robot }, card = give(room, source, "ziqiao__befriend_attacking") }
      lu.assertEquals(room:getCardArea(response.id), majorEnemy and Card.DiscardPile or Card.PlayerHand)
      lu.assertEquals(robot:getHandcardNum(), majorEnemy and 0 or 2)
      lu.assertEquals(source:getHandcardNum(), majorEnemy and 0 or 3)
    end)
  end
end

function Testziqiao_robot_ai:testNationalNullificationBlocksBefriendAttackingCasterDrawsOnlyWhenAllAreStopped()
  scenario(function(room, robot, source, ally)
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    keepPublicOpponents(room, robot, source)
    room:setCurrent(source)
    room:setPlayerProperty(source, "phase", Player.Play)
    room:abortPlayerArea(ally, Player.HandSlot)
    robot.serverplayer:setState(fk.Player_Robot)
    robot.ai.personalityAxes = { tactics = 0.8 }
    local response = give(room, robot, "ziqiao__guozhan__nullification")
    room:useCard { from = source, tos = { robot, ally }, card = give(room, source, "ziqiao__befriend_attacking") }
    lu.assertEquals(room:getCardArea(response.id), Card.DiscardPile)
    lu.assertEquals(robot:getHandcardNum(), 0)
    lu.assertEquals(source:getHandcardNum(), 0)
  end)
end

function Testziqiao_robot_ai:testQianyaBlocksBefriendAttackingOnSunQian()
  scenario(function(room, robot, source)
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    skillTest.installDualGenerals(room, robot, {
      main = "ziqiao_heg__shu050", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    room:setPlayerProperty(source, "kingdom", "wei")
    keepPublicOpponents(room, robot, source)
    room:setCurrent(source)
    room:setPlayerProperty(source, "phase", Player.Play)
    robot.serverplayer:setState(fk.Player_Robot)
    room:useCard { from = source, tos = { robot }, card = give(room, source, "ziqiao__befriend_attacking") }
    lu.assertEquals(robot:usedSkillTimes("ziqiao__skill_shu050_2", Player.HistoryGame), 1)
    lu.assertEquals(robot:getHandcardNum(), 0)
    lu.assertEquals(source:getHandcardNum(), 0)
  end)
end

function Testziqiao_robot_ai:testGuixinOnYanRouComparesReturningSlashWithLettingBothDraw()
  for _, strongSource in ipairs({ true, false }) do
    scenario(function(room, robot, enemy, ally, unknown)
      local weaker = diplomacyTable(room, robot, enemy, ally, unknown)
      skillTest.installDualGenerals(room, robot, {
        main = "ziqiao_heg__weihan088", deputy = "ziqiao_test__wei_2", kingdom = "wei",
      })
      robot.serverplayer:setState(fk.Player_Robot)
      local source = strongSource and enemy or weaker
      if strongSource then keepPublicOpponents(room, robot, source) end
      room:setCurrent(source)
      room:setPlayerProperty(source, "phase", Player.Play)
      local slash = give(room, source, "ziqiao__slash")
      room:handleUseCardReply(source, {
        card = { skill = "ziqiao__buchen_guixin&", subcards = { slash.id } }, targets = { robot.id },
      })
      lu.assertEquals(room:getCardArea(slash.id), strongSource and Card.PlayerHand or Card.DiscardPile)
      lu.assertEquals(source:getHandcardNum(), strongSource and 1 or 3)
      lu.assertEquals(robot:getHandcardNum(), strongSource and 0 or 1)
    end)
  end
end

local function zhongqinAgainstDuel(national)
  scenario(function(room, robot, enemy, ally, partner)
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    robot.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(robot, "hp", 2)
    room:handleAddLoseSkills(robot, "ziqiao__skill_shuwei052_2", nil, false, true)
    room:setPlayerProperty(partner, "kingdom", "wei")
    for _, target in ipairs({ ally, partner }) do
      target.serverplayer:setState(fk.Player_Robot)
      room:setPlayerProperty(target, "hp", 3)
      room:setPlayerProperty(target, "shield", 0)
    end
    local jink = room:printCard("ziqiao__jink", Card.Heart, 3)
    local lightning = room:printCard("ziqiao__lightning", Card.Heart, 4)
    robot:addToPile("ziqiao_buchen_shu", { jink.id, lightning.id }, false)
    local tos = national and { ally, partner } or { ally }
    room:useCard { from = enemy, tos = tos, card = give(room, enemy, "ziqiao__duel") }
    if national then
      lu.assertEquals({ ally.hp, partner.hp }, { 3, 3 })
      lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
      lu.assertEquals(room:getCardArea(lightning.id), Card.DiscardPile)
    else
      lu.assertEquals(ally.hp, 2)
      lu.assertEquals(robot:getPile("ziqiao_buchen_shu"), { jink.id, lightning.id })
    end
  end)
end

function Testziqiao_robot_ai:testZhongqinAccountsForBothAlliedTargets()
  zhongqinAgainstDuel(true)
end

function Testziqiao_robot_ai:testZhongqinKeepsReportsWhenOneTargetIsNotWorthTheCost()
  zhongqinAgainstDuel(false)
end

function Testziqiao_robot_ai:testNullificationValuesDeclineRiskAndInvertsNeutralCounters()
  scenario(function(_, player, enemy, ally)
    local ai = player.ai
    local attack = CardEffectData:new { from = enemy, to = ally, card = Fk:cloneCard("ziqiao__lightning") }
    local counter = CardEffectData:new {
      from = player, card = Fk:cloneCard("ziqiao__nullification"), responseToEvent = attack,
    }
    local base = Nullification.threat(ai, attack)
    lu.assertTrue(base > 0)
    lu.assertEquals(Nullification.threat(ai, counter), -base)
    lu.assertEquals(Nullification.threat(ai, CardEffectData:new {
      from = enemy, card = Fk:cloneCard("ziqiao__nullification"), responseToEvent = counter,
    }), base)

    -- The delayed trick's raw payoff has no aggressive or conservative bonus.
    local delay = CardEffectData:new { from = enemy, to = ally, card = Fk:cloneCard("ziqiao__indulgence") }
    local neutral = Nullification.threat(ai, delay)
    ai.personalityAxes = { risk = -1 }
    lu.assertTrue(Nullification.threat(ai, delay) > neutral)
    ai.personalityAxes = { risk = 1 }
    lu.assertTrue(Nullification.threat(ai, delay) < neutral)
  end)
end

function Testziqiao_robot_ai:testSharedRiskScoresDistributionsWithIdenticalMeansDifferently()
  for _, case in ipairs({ { 1, 6.2 }, { -1, 3.8 }, { 0.5, 5.6 }, { 0, 5 } }) do
    local ai = { personalityAxes = { risk = case[1] } }
    lu.assertEquals(Personality.binaryValue(ai, 1, 5), 5)
    lu.assertAlmostEquals(Personality.binaryValue(ai, 0.5, 9, 1), case[2], 0.000001)
    lu.assertAlmostEquals(Personality.uniformValue(ai, { 9, 1, 9, 1 }), case[2], 0.000001)
  end
end

function Testziqiao_robot_ai:testRobotInvokesBiyueInRoom()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_qun003_2", nil, false, true)
    room:setPlayerProperty(player, "phase", Player.Finish)
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Finish })
    lu.assertEquals(player:getHandcardNum(), 2)
  end)
end

function Testziqiao_robot_ai:testLvliRecoversSeveralPointsWhenCheapHandIsWorthLess()
  scenario(function(room, player, enemy)
    local skill = "ziqiao__skill_jin014_1"
    skillTest.installDualGenerals(room, player, { main = "ziqiao_heg__jin014", deputy = "ziqiao_test__jin_2", kingdom = "jin" })
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "maxHp", 4)
    room:setPlayerProperty(player, "hp", 2)
    for _ = 1, 4 do give(room, player, "ziqiao__slash", 5, Card.Spade) end

    room:damage { from = player, to = enemy, damage = 1 }

    lu.assertEquals(player.hp, 4)
    lu.assertEquals(player:getHandcardNum(), 0)
    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryTurn), 1)
  end)
end

function Testziqiao_robot_ai:testLvliCancelsWhenItsOnlyEffectCostsMoreThanHealing()
  scenario(function(room, player, enemy)
    local skill = "ziqiao__skill_jin014_1"
    skillTest.installDualGenerals(room, player, { main = "ziqiao_heg__jin014", deputy = "ziqiao_test__jin_2", kingdom = "jin" })
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "maxHp", 4)
    room:setPlayerProperty(player, "hp", 2)
    for _ = 1, 3 do give(room, player, "ziqiao__nullification", 5, Card.Spade) end

    room:damage { from = player, to = enemy, damage = 1 }

    lu.assertEquals(player.hp, 2)
    lu.assertEquals(player:getHandcardNum(), 3)
    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryTurn), 0)
  end)
end

function Testziqiao_robot_ai:testSuishiKeepsHandWhenItOutweighsNonlethalHpLoss()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_qun016_2", nil, false, true)
    room:setPlayerProperty(player, "hp", 3)
    local card = give(room, player, "ziqiao__nullification")

    room:killPlayer { who = ally, killer = enemy, extra_data = { ignorePunishment = true } }

    lu.assertEquals(player.hp, 2)
    lu.assertEquals(room:getCardOwner(card.id).id, player.id)
  end)
end

function Testziqiao_robot_ai:testQingzhouKeepsCardForPreventedDamageAndDiscardsForActualDamage()
  scenario(function(room, source, target)
    local skill = "ziqiao__retinue_skill_qingzhou_jingrui"
    local retinues = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
    local alternative = room.players[5]
    source.serverplayer:setState(fk.Player_Robot)
    target.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(target, "ziqiao__skill_wu032_1", nil, false, true)
    for _, position in ipairs({ "main", "deputy" }) do
      retinues.grant(source, { general = "ziqiao_heg__retinue_qingzhou_jingrui", skill = skill, position = position })
    end
    for _, other in ipairs(room.players) do
      local hand = other:getCardIds("h")
      if #hand > 0 then room:throwCard(hand, "test", other, other) end
      if other ~= target then give(room, other, "ziqiao__jink") end
      if other ~= target and other ~= alternative then give(room, other, "ziqiao__jink") end
    end
    local card = give(room, target, "ziqiao__slash")
    room:setPlayerProperty(target, "shield", 0)
    room:setPlayerProperty(target, "hp", 1)

    local choices = {}
    skillTest.withSkillRequests(room, skill, {
      askToChoice = function(self, who, params, original)
        local chosen = original(self, who, params)
        if who == target then table.insert(choices, chosen) end
        return chosen
      end,
    }, function()
      local action = Request:new(source, "PlayCard"):getResult(source)
      lu.assertEquals(action.card.skill, skill)
      lu.assertEquals(action.targets, { alternative.id })
      -- Exercise the defender's reply when the attacker deliberately picks the protected seat.
      room:handleUseCardReply(source, { card = { skill = skill, subcards = {} }, targets = { target.id } })
      lu.assertEquals(target.hp, 1)
      lu.assertEquals(room:getCardOwner(card.id).id, target.id)
      room:setPlayerProperty(target, "hp", 2)
      give(room, alternative, "ziqiao__jink")
      action = Request:new(source, "PlayCard"):getResult(source)
      lu.assertEquals(action.card.skill, skill)
      lu.assertEquals(action.targets, { target.id })
      room:handleUseCardReply(source, action)
      lu.assertEquals(target.hp, 2)
      lu.assertEquals(room:getCardArea(card.id), Card.DiscardPile)
    end)
    lu.assertEquals(choices, { "#" .. skill .. "-option-damage", "#" .. skill .. "-option-discard" })
  end)
end

function Testziqiao_robot_ai:testAxeComparesFinishingDamageWithActualCardCosts()
  scenario(function(room, player, enemy, ally)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    local cheap = give(room, player, "ziqiao__lightning")
    local otherCheap = give(room, player, "ziqiao__lure_tiger")
    local peach = give(room, player, "ziqiao__peach")
    local nullification = give(room, player, "ziqiao__nullification")
    room:setPlayerProperty(enemy, "hp", 1)
    room:setPlayerProperty(enemy, "shield", 0)
    room:setPlayerProperty(ally, "hp", 1)
    local function choose(target)
      return room:askToDiscard(player, {
        min_num = 2, max_num = 2, cancelable = true, skip = true,
        skill_name = "ziqiao__axe_skill", prompt = "#axe-invoke::" .. target.id,
      })
    end
    lu.assertEquals(#choose(ally), 0)
    lu.assertItemsEquals(choose(enemy), { cheap.id, otherCheap.id })
    room:throwCard(otherCheap, "test", player, player)
    lu.assertTrue(Cost.value(player.ai, peach.id) > Cost.value(player.ai, nullification.id))
    lu.assertItemsEquals(choose(enemy), { cheap.id, nullification.id })
    room:throwCard(cheap, "test", player, player)
    lu.assertEquals(#choose(enemy), 0)
  end)
end

local function equipRobotAxe(room, player)
  player.serverplayer:setState(fk.Player_Robot)
  room:moveCardTo(give(room, player, "ziqiao__axe"), Card.PlayerEquip, player, fk.ReasonPut)
end

local function jinkAgainstSlash(room, player, target, name)
  local jink = give(room, target, "ziqiao__jink")
  FkTest.setNextReplies(target, { FkTest.ReplyCard(jink) })
  room:useCard { from = player, tos = { target }, card = give(room, player, name) }
  lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
end

function Testziqiao_robot_ai:testAxeValuesWineAndFireAgainstVine()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    equipRobotAxe(room, player)
    room:moveCardTo(give(room, enemy, "ziqiao__vine"), Card.PlayerEquip, enemy, fk.ReasonPut)
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(enemy, "shield", 0)
    local first, second = give(room, player, "ziqiao__nullification"), give(room, player, "ziqiao__nullification")
    room:useCard { from = player, tos = { player }, card = give(room, player, "ziqiao__analeptic") }
    jinkAgainstSlash(room, player, enemy, "ziqiao__fire__slash")
    lu.assertEquals(enemy.hp, 1)
    lu.assertEquals(room:getCardArea(first.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(second.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testAxeValuesEstablishedLuoyiAndActualCuipo()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    equipRobotAxe(room, player)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei005_1|ziqiao__skill_han014_1", nil, false, true)
    room:setPlayerMark(player, "ziqiao_wei005_luoyi-turn", 1)
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(enemy, "shield", 0)
    local first, second = give(room, player, "ziqiao__nullification"), give(room, player, "ziqiao__nullification")
    jinkAgainstSlash(room, player, enemy, "ziqiao__slash")
    lu.assertEquals(enemy.hp, 1)
    lu.assertEquals(room:getCardArea(first.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(second.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testAxeValuesKuangguButRefusesDangerousChain()
  scenario(function(room, player, enemy, ally)
    keepPublicOpponents(room, player, enemy)
    equipRobotAxe(room, player)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu009_1", nil, false, true)
    room:setPlayerProperty(player, "hp", 2)
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(enemy, "shield", 0)
    room:setPlayerProperty(ally, "hp", 1)
    room:setPlayerProperty(ally, "shield", 0)
    local first = give(room, player, "ziqiao__nullification")
    local second = give(room, player, "ziqiao__jink")
    room:setPlayerProperty(enemy, "chained", true)
    room:setPlayerProperty(ally, "chained", true)
    jinkAgainstSlash(room, player, enemy, "ziqiao__fire__slash")
    lu.assertEquals(enemy.hp, 4)
    lu.assertEquals(ally.hp, 1)
    lu.assertItemsEquals(player:getCardIds("h"), { first.id, second.id })

    room:setPlayerProperty(ally, "chained", false)
    jinkAgainstSlash(room, player, enemy, "ziqiao__slash")
    lu.assertEquals(enemy.hp, 3)
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(room:getCardArea(first.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(second.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testAxeCountsPendingZouyuLossAfterTheFansJink()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    equipRobotAxe(room, player)
    local fan = give(room, enemy, "ziqiao__zouyu_fan")
    room:moveCardTo(fan, Card.PlayerEquip, enemy, fk.ReasonPut)
    room:setPlayerProperty(enemy, "hp", 3)
    room:setPlayerProperty(enemy, "shield", 0)
    local first = give(room, player, "ziqiao__peach")
    local second = give(room, player, "ziqiao__peach")
    FkTest.setNextReplies(enemy, { "1" })
    room:useCard { from = player, tos = { enemy }, card = give(room, player, "ziqiao__slash") }
    lu.assertEquals(enemy.hp, 1)
    lu.assertEquals(room:getCardArea(fan.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(first.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(second.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testMandatoryDiscardPreservesSavingCard()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local peach = give(room, player, "ziqiao__peach")
    local cheap = give(room, player, "ziqiao__lightning")
    local cards = room:askToDiscard(player, {
      min_num = 1, max_num = 2, cancelable = false, skill_name = "phase_discard",
    })
    lu.assertEquals(cards, { cheap.id })
    lu.assertEquals(player:getCardIds("h"), { peach.id })
  end)
end

function Testziqiao_robot_ai:testSupportSpendsOnlyCheapMatchingCardForAlly()
  scenario(function(room, player, enemy, ally)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    local function settle(from, target)
      local card = Fk:cloneCard("ziqiao__chasing_near")
      Adaptation.setCardEntries(card, { { condition = "zhuzhan", effect = "execute_both" } })
      local use = UseCardData:new { from = from, tos = { target }, card = card, extra_data = {} }
      Adaptation.prepare(room, use)
      Adaptation.resolve(room, use)
      return not not Adaptation.hasEffect(use, "execute_both")
    end
    local peach = give(room, player, "ziqiao__peach")
    local expensive = give(room, player, "ziqiao__foresight")
    local cheap = give(room, player, "ziqiao__lightning")
    lu.assertFalse(settle(enemy, ally))
    lu.assertEquals(room:getCardArea(cheap.id), Card.PlayerHand)
    lu.assertTrue(settle(ally, enemy))
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertFalse(settle(ally, enemy))
    lu.assertItemsEquals(player:getCardIds("h"), { peach.id, expensive.id })
  end)
end

function Testziqiao_robot_ai:testRealPlayCardRequestUsesZhiheng()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu001_1", nil, false, true)
    local cheap = give(room, player, "ziqiao__lightning")
    local req = Request:new(player, "PlayCard")
    local response = req:getResult(player)
    lu.assertEquals(response.card.skill, "ziqiao__skill_wu001_1")
    lu.assertEquals(response.card.subcards, { cheap.id })
    room:handleUseCardReply(player, response)
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertEquals(player:getHandcardNum(), 2)
  end)
end

function Testziqiao_robot_ai:testExtraSlashRespectsRestrictedTargets()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    local slash = give(room, player, "ziqiao__slash")
    local function ask(target)
      return room:askToUseCard(player, {
        skill_name = "slash", pattern = "slash", prompt = "#test-slash",
        extra_data = { exclusive_targets = { target.id }, bypass_distances = true },
        cancelable = true,
      })
    end
    lu.assertNil(ask(ally))
    local answer = ask(enemy)
    lu.assertNotNil(answer)
    lu.assertEquals(answer.card.id, slash.id)
    lu.assertEquals(answer.tos[1].id, enemy.id)
  end)
end

function Testziqiao_robot_ai:testAdaptationAddsAnEnemyThroughCardUse()
  scenario(function(room, player, enemy, ally, anotherEnemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 1)
    for index = 5, #room.players do room:setPlayerProperty(room.players[index], "kingdom", "unknown") end
    room:setPlayerProperty(anotherEnemy, "kingdom", "shu")
    local card = give(room, player, "ziqiao__unexpectation")
    Adaptation.setCardEntries(card, { { condition = "canqu", effect = "add_target" } })
    local use = room:handleUseCardReply(player, reply(player, "PlayCard", {}))
    lu.assertNotNil(use)
    room:useCard(use)
    lu.assertItemsEquals(table.map(use.tos, Util.IdMapper), { enemy.id, anotherEnemy.id })
    lu.assertFalse(table.contains(use.tos, ally))
  end)
end

function Testziqiao_robot_ai:testRecastWhenNoneOfTheNormalTargetsAreUseful()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local card = give(room, player, "ziqiao__iron_chain")
    local req = Request:new(player, "PlayCard")
    local answer = req:getResult(player)
    lu.assertEquals(answer.card, card.id)
    lu.assertEquals(answer.special_skill, "recast")
    room:handleUseCardReply(player, answer)
    lu.assertEquals(room:getCardArea(card.id), Card.DiscardPile)
    lu.assertEquals(player:getHandcardNum(), 1)
  end)
end

function Testziqiao_robot_ai:testEightDiagramForUseAndResponse()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local armor = give(room, player, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, player, fk.ReasonPut)
    for _, method in ipairs({ "askToUseCard", "askToResponse" }) do
      room:moveCardTo(room:printCard("ziqiao__slash", Card.Heart, 3), Card.DrawPile)
      local result = room[method](room, player, { skill_name = "jink", pattern = "jink", cancelable = true })
      lu.assertNotNil(result, method)
      lu.assertEquals(result.card.name, "ziqiao__jink")
      lu.assertEquals(result.card.skillName, "ziqiao__eight_diagram_skill")
    end
  end)
end

function Testziqiao_robot_ai:testJinfanPaysCheapMatchingCardAndDrawsTwo()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__retinue_skill_jinfanjun", nil, false, true)
    local peach = give(room, player, "ziqiao__peach")
    local cheap = give(room, player, "ziqiao__lightning")
    local discarded = give(room, player, "ziqiao__slash")
    room:throwCard(discarded, "test", player, player)
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(peach.id).id, player.id)
    lu.assertEquals(player:getHandcardNum(), 3)
  end)
end

function Testziqiao_robot_ai:testQuaxiaoRequiresAllOverlappingTargetsToBeEnemies()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__retinue_skill_quaxiaojiang", nil, false, true)
    local function use(targets)
      room:useCard { from = player, tos = targets, card = Fk:cloneCard("ziqiao__iron_chain") }
    end
    local allyHp, enemyHp = ally.hp, enemy.hp
    use({ ally })
    use({ ally, enemy })
    lu.assertEquals(ally.hp, allyHp)
    use({ enemy })
    lu.assertEquals(enemy.hp, enemyHp - 1)
  end)
end

function Testziqiao_robot_ai:testNiujinUsesSafeCardInActualFreeUseWindow()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    local name = "ziqiao__retinue_skill_niujin"
    room:handleAddLoseSkills(player, name, nil, false, true)
    local card = give(room, player, "ziqiao__foresight")
    room.logic:trigger(fk.TurnEnd, ally, {})
    lu.assertEquals(room:getCardArea(card.id), Card.DiscardPile)
    lu.assertTrue(player:usedSkillTimes(name, Player.HistoryGame) > 0)
  end)
end

function Testziqiao_robot_ai:testVenomSavesGeneralWhenEnemyIsNotDying()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_han019_2", nil, false, true)
    room:setPlayerProperty(enemy, "hp", 1)
    room:recover { who = enemy, num = 1 }
    lu.assertEquals(enemy.hp, 2)
    room:setPlayerProperty(enemy, "hp", 0)
    room:recover { who = enemy, num = 1 }
    lu.assertEquals(enemy.hp, 0)
  end)
end

function Testziqiao_robot_ai:testYimieKeepsLimitedUseUntilDamageIsLethal()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    local name = "ziqiao__skill_jin002_2"
    room:handleAddLoseSkills(player, name, nil, false, true)
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(enemy, "hp", 3)
    room:damage { from = player, to = enemy, damage = 1 }
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(player:usedSkillTimes(name, Player.HistoryGame), 0)
    room:damage { from = player, to = enemy, damage = 1 }
    lu.assertEquals(enemy.hp, 0)
    lu.assertEquals(player:usedSkillTimes(name, Player.HistoryGame), 1)
  end)
end

function Testziqiao_robot_ai:testLizhanDrawsForWoundedAllyOnly()
  scenario(function(room, player, enemy, ally, unknown)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei011_2", nil, false, true)
    room:setPlayerProperty(player, "phase", Player.Finish)
    for _, target in ipairs({ enemy, ally, unknown }) do room:setPlayerProperty(target, "hp", 1) end
    local allyHand, enemyHand, unknownHand = ally:getHandcardNum(), enemy:getHandcardNum(), unknown:getHandcardNum()
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Finish })
    lu.assertEquals(ally:getHandcardNum(), allyHand + 1)
    lu.assertEquals(enemy:getHandcardNum(), enemyHand)
    lu.assertEquals(unknown:getHandcardNum(), unknownHand)
  end)
end

function Testziqiao_robot_ai:testJizhiInvokesThroughDefaultPrompt()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu007_1", nil, false, true)
    local card = give(room, player, "ziqiao__foresight")
    room:useCard { from = player, tos = { player }, card = card }
    lu.assertEquals(player:getHandcardNum(), 3)
  end)
end

function Testziqiao_robot_ai:testCiweiPaysForAnAllyButLeavesOtherTargetsInPlace()
  scenario(function(room, player, enemy, ally, unknown)
    player.serverplayer:setState(fk.Player_Robot)
    local name = "ziqiao__skill_jin012_1"
    room:handleAddLoseSkills(player, name, nil, false, true)
    local cheap = give(room, player, "ziqiao__lightning")
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    local attack = give(room, enemy, "ziqiao__archery_attack")
    local allyHp, unknownHp = ally.hp, unknown.hp
    local probe = fk.CreateSkill { name = "#ziqiao_robot_ciwei_turn_probe" }
    probe:addEffect(fk.TurnStart, {
      global = true,
      can_refresh = function(_, _, target, owner) return target == enemy and owner == enemy end,
      on_refresh = function()
        room:setCurrent(enemy)
        room:useCard { from = enemy, tos = { enemy }, card = armor }
        room:useCard { from = enemy, tos = { ally, unknown }, card = attack }
      end,
    })
    room:addSkill(probe:createSkill())
    GameEvent.Turn:create(TurnData:new(enemy, "game_rule", { Player.Play })):exec()
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertEquals(ally.hp, allyHp)
    lu.assertEquals(unknown.hp, unknownHp - 1)
  end)
end

function Testziqiao_robot_ai:testKurouRequiresEffectiveZhaxiangAndSafeHp()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local kurou, zhaxiang = "ziqiao__skill_wu004_1", "ziqiao__skill_wu004_2"
    room:handleAddLoseSkills(player, kurou, nil, false, true)
    room:setPlayerProperty(player, "hp", 3)
    lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")
    room:handleAddLoseSkills(player, zhaxiang, nil, false, true)
    room:setPlayerProperty(player, "hp", 2)
    lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")
    room:setPlayerProperty(player, "hp", 3)
    local req = Request:new(player, "PlayCard")
    local answer = req:getResult(player)
    lu.assertEquals(answer.card.skill, kurou)
    room:handleUseCardReply(player, answer)
    lu.assertEquals(player.hp, 2)
    lu.assertEquals(player:getHandcardNum(), 3)
    lu.assertEquals(player:getMark("ziqiao_wu004_zhaxiang_times-turn"), 1)
  end)
end

function Testziqiao_robot_ai:testQiangxiChoosesSpareWeaponForLethalDamage()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    local name = "ziqiao__skill_wei012_1"
    room:handleAddLoseSkills(player, name, nil, false, true)
    local weapon = give(room, player, "ziqiao__axe")
    room:moveCardTo(weapon, Card.PlayerEquip, player, fk.ReasonPut)
    local spare = give(room, player, "ziqiao__crossbow")
    room:setPlayerProperty(enemy, "hp", 1)
    local hp = player.hp
    local answer = reply(player, "PlayCard", {})
    lu.assertEquals(answer.card.skill, name)
    lu.assertEquals(answer.interaction_data, "#ziqiao__skill_wei012_1-discard")
    lu.assertEquals(answer.targets, { enemy.id })
    room:handleUseCardReply(player, answer)
    lu.assertEquals(player.hp, hp)
    lu.assertEquals(enemy.hp, 0)
    lu.assertEquals(room:getCardArea(spare.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(weapon.id), Card.PlayerEquip)
  end)
end

function Testziqiao_robot_ai:testMinsiFindsCheapExactSumAndProtectsPeach()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local name = "ziqiao__skill_han007_1"
    room:handleAddLoseSkills(player, name, nil, false, true)
    room:setPlayerProperty(player, "hp", player.maxHp)
    local peach = give(room, player, "ziqiao__peach", 13)
    local a = give(room, player, "ziqiao__lightning", 6)
    local b = give(room, player, "ziqiao__lure_tiger", 7)
    local answer = reply(player, "PlayCard", {})
    lu.assertEquals(answer.card.skill, name)
    lu.assertItemsEquals(answer.card.subcards, { a.id, b.id })
    room:handleUseCardReply(player, answer)
    lu.assertEquals(player:getHandcardNum(), 5)
    lu.assertEquals(room:getCardOwner(peach.id).id, player.id)
  end)
end

function Testziqiao_robot_ai:testYinghunTargetsAllyWithDrawOption()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu009_1", nil, false, true)
    room:setPlayerProperty(player, "phase", Player.Start)
    room:setPlayerProperty(player, "hp", player.maxHp - 2)
    local allyHand, enemyHand = ally:getHandcardNum(), enemy:getHandcardNum()
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Start })
    lu.assertEquals(ally:getHandcardNum(), allyHand + 1)
    lu.assertEquals(enemy:getHandcardNum(), enemyHand)
  end)
end

function Testziqiao_robot_ai:testQingguoUsesCheapBlackCardForBothJinkRequests()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local name = "ziqiao__skill_wei007_1"
    room:handleAddLoseSkills(player, name, nil, false, true)
    local cost = give(room, player, "ziqiao__lightning", 5, Card.Spade)
    for _, method in ipairs({ "askToUseCard", "askToResponse" }) do
      local answer = room[method](room, player, { pattern = "jink", skill_name = "jink", cancelable = true })
      lu.assertNotNil(answer, method)
      lu.assertEquals(answer.card.name, "ziqiao__jink")
      lu.assertEquals(answer.card.subcards, { cost.id })
    end
  end)
end

function Testziqiao_robot_ai:testQixiTargetsAnEnemyWithCheapBlackMaterial()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    for index = 3, #room.players do room:setPlayerProperty(room.players[index], "kingdom", "unknown") end
    local name = "ziqiao__skill_wu002_1"
    room:handleAddLoseSkills(player, name, nil, false, true)
    local cost = give(room, player, "ziqiao__lightning", 5, Card.Spade)
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    local answer = reply(player, "PlayCard", {})
    lu.assertEquals(answer.card.skill, name)
    lu.assertEquals(answer.card.subcards, { cost.id })
    lu.assertEquals(answer.targets, { enemy.id })
    room:handleUseCardReply(player, answer)
    lu.assertEquals(room:getCardArea(armor.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testYingshiOnlyChangesUnfavorableAllyJudgment()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    local name = "ziqiao__skill_wei002_2"
    room:handleAddLoseSkills(player, name, nil, false, true)
    local cost = give(room, player, "ziqiao__lightning")
    local function judge(suit)
      room:moveCardTo(room:printCard("ziqiao__slash", suit, 3), Card.DrawPile)
      room:judge { who = ally, reason = "indulgence_skill", pattern = ".|.|^heart" }
    end
    judge(Card.Heart)
    lu.assertEquals(room:getCardOwner(cost.id).id, player.id)
    judge(Card.Spade)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testGuidaoValuesTheSlashAvoidedByEightDiagram()
  scenario(function(room, robot, enemy, ally)
    keepPublicOpponents(room, robot, enemy)
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    robot.serverplayer:setState(fk.Player_Robot)
    ally.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(robot, "ziqiao__skill_qun010_2", nil, false, true)
    room:handleAddLoseSkills(ally, "ziqiao__skill_wu011_2", nil, false, true)
    room:setPlayerProperty(ally, "hp", 1)
    room:setPlayerProperty(ally, "shield", 0)
    local armor = give(room, ally, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, ally, fk.ReasonPut)
    local replacement = give(room, robot, "ziqiao__known_both", 7, Card.Spade)
    local black = room:printCard("ziqiao__slash", Card.Club, 4)
    room:moveCards { ids = { black.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    room:setCurrent(enemy)
    room:setPlayerProperty(enemy, "phase", Player.Play)
    room:useCard { from = enemy, tos = { ally }, card = give(room, enemy, "ziqiao__slash") }
    lu.assertEquals(ally.hp, 1)
    lu.assertEquals(room:getCardArea(replacement.id), Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(black.id).id, robot.id)
  end)
end

function Testziqiao_robot_ai:testGuidaoIncludesTheReplacedJudgmentCardInItsNetValue()
  scenario(function(room, robot, _, ally)
    robot.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(robot, "ziqiao__skill_qun010_2", nil, false, true)
    local material = give(room, robot, "ziqiao__slash", 7, Card.Club)
    local function judge(name)
      local old = room:printCard(name, Card.Spade, 4)
      room:moveCards { ids = { old.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
      room:judge { who = ally, reason = "indulgence_skill", pattern = ".|.|^heart" }
      return old
    end
    local cheap = judge("ziqiao__lightning")
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(material.id).id, robot.id)
    local valuable = judge("ziqiao__nullification")
    lu.assertEquals(room:getCardOwner(valuable.id).id, robot.id)
    lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
  end)
end

local function slashPartners(room, player, partner, distant)
  for _, actor in ipairs(room.players) do
    actor:throwAllCards("he")
    room:setPlayerProperty(actor, "kingdom", actor == distant and "shu" or "wei")
    room:setPlayerProperty(actor, "hp", 4)
    room:setPlayerProperty(actor, "shield", 0)
  end
  player.serverplayer:setState(fk.Player_Robot)
  partner.serverplayer:setState(fk.Player_Robot)
  return give(room, player, "ziqiao__slash")
end

function Testziqiao_robot_ai:testSlashSupportsShownLeijiAndGuidaoWithPublicSpade()
  scenario(function(room, player, partner, enemy)
    local slash = slashPartners(room, player, partner, enemy)
    room:handleAddLoseSkills(partner, "ziqiao__skill_qun010_1|ziqiao__skill_qun010_2", nil, false, true)
    local function play() return Request:new(player, "PlayCard"):getResult(player) end
    lu.assertEquals(play(), "")
    local jink = give(room, partner, "ziqiao__jink")
    for _ = 1, 5 do give(room, partner, "ziqiao__slash") end
    local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
    local _, withoutEquip = cards.slashPlayValue(player.ai, slash, partner)
    local equip = give(room, partner, "ziqiao__qinggang_sword", 6, Card.Spade)
    room:moveCardTo(equip, Card.PlayerEquip, partner, fk.ReasonPut)
    local _, withEquip = cards.slashPlayValue(player.ai, slash, partner)
    lu.assertTrue(withEquip > withoutEquip)
    room:setPlayerProperty(partner, "hp", 2)
    local _, weak = cards.slashPlayValue(player.ai, slash, partner)
    lu.assertTrue(withEquip > (weak or 0))
    room:setPlayerProperty(partner, "hp", 1)
    lu.assertEquals(play(), "")
    room:setPlayerProperty(partner, "hp", 4)
    local use = play()
    lu.assertEquals(use.card, slash.id)
    lu.assertEquals(use.targets, { partner.id })
    local judge = room:printCard("ziqiao__slash", Card.Heart, 3)
    room:moveCardTo(judge, Card.DrawPile)
    room:useCard(room:handleUseCardReply(player, use))
    lu.assertEquals(partner.hp, 4)
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(equip.id), Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(judge.id).id, partner.id)
    lu.assertEquals(enemy.hp, 2)
  end)
end

function Testziqiao_robot_ai:testEnemyLeijiDiscouragesSlashUnlessResponseBlocked()
  scenario(function(room, player, enemy)
    local slash = slashPartners(room, player, enemy, enemy)
    for _ = 1, 5 do give(room, enemy, "ziqiao__jink") end
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).targets, { enemy.id })
    room:handleAddLoseSkills(enemy, "ziqiao__skill_qun010_1|ziqiao__skill_qun010_2", nil, false, true)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
    room:setPlayerMark(player, "ziqiao_skill_han013_1_next_card-turn", { enemy.id })
    local use = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(use.card, slash.id)
    lu.assertEquals(use.targets, { enemy.id })
  end)
end

function Testziqiao_robot_ai:testSlashSupportsJiemingWhenAllyCanRefill()
  scenario(function(room, player, partner, enemy)
    local slash = slashPartners(room, player, partner, enemy)
    -- 其余空手队友与发动者使用相同席位类型，隔离真人支援加权。
    for _, actor in ipairs(room.players) do
      if actor ~= enemy then actor.serverplayer:setState(fk.Player_Robot) end
    end
    room:handleAddLoseSkills(partner, "ziqiao__skill_wei013_2", nil, false, true)
    local use = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(use.card, slash.id)
    lu.assertEquals(use.targets, { partner.id })
    room:useCard(room:handleUseCardReply(player, use))
    lu.assertEquals(partner.hp, 3)
    lu.assertEquals(player:getHandcardNum(), math.min(5, player.maxHp))
  end)
end

function Testziqiao_robot_ai:testLeijiAndGuidaoChangePublicJudgmentForEnemy()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    for index = 3, #room.players do room:setPlayerProperty(room.players[index], "kingdom", "unknown") end
    room:handleAddLoseSkills(player, "ziqiao__skill_qun010_1|ziqiao__skill_qun010_2", nil, false, true)
    local cost = give(room, player, "ziqiao__lightning", 5, Card.Spade)
    local jink = give(room, player, "ziqiao__jink")
    local first = room:printCard("ziqiao__slash", Card.Heart, 3)
    room:moveCardTo(first, Card.DrawPile)
    local hp = enemy.hp
    room:responseCard { from = player, card = jink }
    lu.assertEquals(enemy.hp, hp - 2)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(first.id).id, player.id)
  end)
end

function Testziqiao_robot_ai:testGuidaoKeepsLeijiRecoveryAtOneHp()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    for index = 3, #room.players do room:setPlayerProperty(room.players[index], "kingdom", "unknown") end
    room:handleAddLoseSkills(player, "ziqiao__skill_qun010_1|ziqiao__skill_qun010_2", nil, false, true)
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(enemy, "hp", 3)
    room:setPlayerProperty(enemy, "shield", 0)
    local cost = give(room, player, "ziqiao__lightning", 5, Card.Spade)
    local jink = give(room, player, "ziqiao__jink")
    room:moveCardTo(room:printCard("ziqiao__slash", Card.Club, 3), Card.DrawPile)
    room:responseCard { from = player, card = jink }
    lu.assertEquals(player.hp, 2)
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(room:getCardOwner(cost.id).id, player.id)
  end)
end

function Testziqiao_robot_ai:testShebianMovesOnlyBeneficialBoardCards()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    keepPublicOpponents(room, player, enemy)
    local name = "ziqiao__skill_wei008_2"
    room:handleAddLoseSkills(player, name, nil, false, true)
    local weapon = give(room, ally, "ziqiao__blade")
    room:moveCardTo(weapon, Card.PlayerEquip, ally, fk.ReasonPut)
    room:loseHp(player, 1, "test")
    lu.assertEquals(player:usedSkillTimes(name, Player.HistoryGame), 0)
    lu.assertEquals(room:getCardOwner(weapon.id).id, ally.id)
    local delayed = give(room, ally, "ziqiao__indulgence")
    room:moveCardTo(delayed, Card.PlayerJudge, ally, fk.ReasonPut)
    room:loseHp(player, 1, "test")
    lu.assertEquals(room:getCardOwner(delayed.id).id, enemy.id)
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    room:loseHp(player, 1, "test")
    lu.assertTrue(player.ai:isFriend(room:getCardOwner(armor.id)))
    lu.assertEquals(room:getCardOwner(delayed.id).id, enemy.id)
  end)
end

function Testziqiao_robot_ai:testQiaobianPaysCheapCardToSkipHarmfulJudgment()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei009_1", nil, false, true)
    local cost = give(room, player, "ziqiao__lightning")
    local function checkJudge()
      local data = PhaseData:new { who = player, reason = "game_rule", phase = Player.Judge }
      room.logic:trigger(fk.EventPhaseChanging, player, data)
      return data.skipped == true
    end
    lu.assertFalse(checkJudge())
    lu.assertEquals(room:getCardOwner(cost.id).id, player.id)
    local delayed = give(room, player, "ziqiao__indulgence")
    room:moveCardTo(delayed, Card.PlayerJudge, player, fk.ReasonPut)
    lu.assertTrue(checkJudge())
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(delayed.id), Card.PlayerJudge)
  end)
end

function Testziqiao_robot_ai:testFenjiAtOneHpWeighsRemainingBuquSuits()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu013_1|ziqiao__skill_wu013_2", nil, false, true)
    room:setPlayerProperty(player, "hp", 1)
    ally:throwAllCards("h")
    local history = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wu_history"
    for _, target in ipairs(room.players) do room:setPlayerMark(target, history.LOST_HAND, 0) end
    room:throwCard(give(room, ally, "ziqiao__jink").id, "test", ally, ally)
    lu.assertEquals(ally:getMark(history.LOST_HAND), 1)
    room:moveCardTo(room:printCard("ziqiao__slash", Card.Club, 3), Card.DrawPile)
    for _ = 1, 2 do room:moveCardTo(room:printCard("ziqiao__jink", Card.Heart, 3), Card.DrawPile) end
    room.logic:trigger(fk.TurnEnd, ally, {})
    lu.assertEquals(ally:getHandcardNum(), 2)
    lu.assertEquals(player.hp, 1)
    lu.assertEquals(#player:getPile("创"), 1)
    lu.assertFalse(player.dead)
    local fixture = __dofile("../../../tests/support/marker_cards.lua")
    for _, suit in ipairs({Card.Spade, Card.Heart, Card.Diamond}) do
      fixture.scar(room, player, suit)
    end
    lu.assertEquals(#player:getPile("创"), 4)
    ally:throwAllCards("h")
    lu.assertEquals(ally:getMark(history.LOST_HAND), 1)
    room.logic:trigger(fk.TurnEnd, ally, {})
    lu.assertEquals(ally:getHandcardNum(), 0)
    lu.assertEquals(player.hp, 1)
  end)
end

function Testziqiao_robot_ai:testFenjiValuesZhaxiangFromActualHpLoss()
  scenario(function(room, player, _, ally)
    ally.serverplayer:setState(fk.Player_Robot)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu013_2", nil, false, true)
    local history = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wu_history"
    for _, target in ipairs(room.players) do room:setPlayerMark(target, history.LOST_HAND, 0) end
    local old = ally:getCardIds("h")
    if #old > 0 then room:throwCard(old, "test", ally, ally) end
    local cost = give(room, ally, "ziqiao__jink")
    room:throwCard(cost.id, "test", ally, ally)
    lu.assertEquals(ally:getMark(history.LOST_HAND), 1)
    room:setPlayerProperty(player, "hp", 3)
    local hp = player.hp
    room.logic:trigger(fk.TurnEnd, ally, {})
    lu.assertEquals(player.hp, hp)
    lu.assertEquals(ally:getHandcardNum(), 0)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu004_2", nil, false, true)
    room.logic:trigger(fk.TurnEnd, ally, {})
    lu.assertEquals(ally:getHandcardNum(), 2)
    lu.assertEquals(player.hp, hp - 1)
    lu.assertEquals(player:getHandcardNum(), 3)
  end)
end

function Testziqiao_robot_ai:testShelieTakesBestCardOfEachPublicSuit()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu003_3", nil, false, true)
    local peach = room:printCard("ziqiao__peach", Card.Heart, 3)
    local heart = room:printCard("ziqiao__slash", Card.Heart, 2)
    local club = room:printCard("ziqiao__jink", Card.Club, 2)
    local spade = room:printCard("ziqiao__slash", Card.Spade, 3)
    local diamond = room:printCard("ziqiao__slash", Card.Diamond, 4)
    room:moveCardTo({ peach.id, heart.id, club.id, spade.id, diamond.id }, Card.DrawPile)
    room:setPlayerProperty(player, "phase", Player.Draw)
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Draw })
    lu.assertItemsEquals(player:getCardIds("h"), { peach.id, club.id, spade.id, diamond.id })
    lu.assertEquals(room:getCardArea(heart.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testCangjiProtectsEquipmentOnlyFromEnemyDiscard()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    local name = "ziqiao__skill_shu007_2"
    room:handleAddLoseSkills(player, name, nil, false, true)
    local armor = give(room, player, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, player, fk.ReasonPut)
    room:throwCard(armor.id, "test", player, player)
    lu.assertEquals(room:getCardArea(armor.id), Card.DiscardPile)
    room:moveCardTo(armor, Card.PlayerEquip, player, fk.ReasonPut)
    room:throwCard(armor.id, "test", player, enemy)
    lu.assertEquals(room:getCardArea(armor.id), Card.PlayerEquip)
    lu.assertEquals(player:usedSkillTimes(name, Player.HistoryGame), 1)
  end)
end

function Testziqiao_robot_ai:testLuoyiPaysOnlyForReachableEnemyAndPlayPhase()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    for index = 3, #room.players do room:setPlayerProperty(room.players[index], "kingdom", "unknown") end
    room:handleAddLoseSkills(player, "ziqiao__skill_wei005_1", nil, false, true)
    local cost = give(room, player, "ziqiao__lightning")
    give(room, player, "ziqiao__duel")
    local hand = enemy:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", enemy, enemy) end
    room:setPlayerProperty(enemy, "hp", 2)
    for _ = 1, 4 do room:moveCardTo(room:printCard("ziqiao__jink", Card.Heart, 3), Card.DrawPile) end
    GameEvent.Turn:create(TurnData:new(player, "game_rule", { Player.Draw })):exec()
    lu.assertEquals(room:getCardOwner(cost.id).id, player.id)
    lu.assertEquals(enemy.hp, 2)
    GameEvent.Turn:create(TurnData:new(player, "game_rule", { Player.Draw, Player.Play })):exec()
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
    lu.assertEquals(enemy.hp, 0)
  end)
end

function Testziqiao_robot_ai:testXingtuSparesArmorAndHealsAllyWithSpareEquipment()
  scenario(function(room, player, enemy, ally)
    ally.serverplayer:setState(fk.Player_Robot)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_jin001_2", nil, false, true)
    local armor = give(room, player, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, player, fk.ReasonPut)
    room:setPlayerProperty(ally, "maxHp", 4)
    room:setPlayerProperty(ally, "hp", 1)
    room:setPlayerProperty(ally, "shield", 0)
    local first = give(room, enemy, "ziqiao__foresight")
    Adaptation.setCardEntries(first, { { condition = "canqu", effect = "add_target" } })
    room:useCard { from = enemy, tos = { enemy }, card = first }
    room:moveCardTo(room:printCard("ziqiao__jink", Card.Heart, 3), Card.DrawPile)
    room.logic:trigger(fk.TurnEnd, enemy, {})
    lu.assertEquals(player:getHandcardNum(), 1)
    lu.assertEquals(ally.hp, 1)
    room:setPlayerProperty(ally, "hp", 2)
    local spare = give(room, player, "ziqiao__breastplate")
    room.logic:trigger(fk.TurnEnd, enemy, {})
    lu.assertEquals(ally.hp, 3)
    lu.assertEquals(room:getCardArea(armor.id), Card.PlayerEquip)
    lu.assertEquals(room:getCardArea(spare.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testDingjunUsesElementalSlashToHitTwoChainedEnemies()
  scenario(function(room, source, enemy, actor, secondEnemy)
    local skill = "ziqiao__skill_shu024_1"
    source.serverplayer:setState(fk.Player_Robot)
    actor.serverplayer:setState(fk.Player_Robot)
    -- 接牌者的随机起手牌会改变还牌收益，此处只让其持有〖定军〗交来的两张牌。
    actor:throwAllCards("h")
    room:handleAddLoseSkills(source, skill, nil, false, true)
    room:setPlayerProperty(source, "phase", Player.Draw)
    for _, other in ipairs(room.players) do
      if other ~= source and other ~= actor then
        room:setPlayerProperty(other, "kingdom", (other == enemy or other == secondEnemy) and "shu" or "unknown")
        local hand = other:getCardIds("h")
        if #hand > 0 then room:throwCard(hand, "test", other, other) end
      end
    end
    for _, target in ipairs({ enemy, secondEnemy }) do
      room:setPlayerProperty(target, "hp", 3)
      room:setPlayerProperty(target, "shield", 0)
      target:setChainState(true)
    end
    give(room, source, "ziqiao__lightning")
    give(room, source, "ziqiao__lure_tiger")

    room.logic:trigger(fk.EventPhaseEnd, source, { phase = Player.Draw })

    lu.assertEquals(source:usedSkillTimes(skill, Player.HistoryTurn), 1)
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(secondEnemy.hp, 2)
  end)
end

function Testziqiao_robot_ai:testDingjunReturnsCheapCardsInsteadOfAttackingAlly()
  scenario(function(room, source, victim, actor)
    local skill = "ziqiao__skill_shu024_1"
    actor.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(source, skill, nil, false, true)
    room:setPlayerProperty(source, "phase", Player.Draw)
    room:setPlayerProperty(victim, "kingdom", actor.kingdom)
    local hand = actor:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", actor, actor) end
    local peach = give(room, actor, "ziqiao__peach")
    local jink = give(room, actor, "ziqiao__jink")
    local lightning = give(room, source, "ziqiao__lightning")
    local lureTiger = give(room, source, "ziqiao__lure_tiger")
    local hp = victim.hp

    skillTest.withSkillRequests(room, skill, {
      askToChooseCardsAndPlayers = function() return { actor }, { lightning.id, lureTiger.id } end,
      askToChoosePlayers = function() return { victim } end,
    }, function()
      room.logic:trigger(fk.EventPhaseEnd, source, { phase = Player.Draw })
    end)

    lu.assertEquals(victim.hp, hp)
    lu.assertItemsEquals(actor:getCardIds("h"), { peach.id, jink.id })
    lu.assertItemsEquals(source:getCardIds("h"), { lightning.id, lureTiger.id })
  end)
end

function Testziqiao_robot_ai:testChuitongChoosesEnemyArmorAtDyingEvent()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    local name = "ziqiao__skill_jin001_1"
    room:handleAddLoseSkills(player, name, nil, false, true)
    local friendlyArmor = give(room, ally, "ziqiao__eight_diagram")
    room:moveCardTo(friendlyArmor, Card.PlayerEquip, ally, fk.ReasonPut)
    room:enterDying { who = ally }
    lu.assertEquals(room:getCardOwner(friendlyArmor.id).id, ally.id)
    lu.assertEquals(player:usedSkillTimes(name, Player.HistoryGame), 0)
    local weapon = give(room, enemy, "ziqiao__blade")
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(weapon, Card.PlayerEquip, enemy, fk.ReasonPut)
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    room:enterDying { who = enemy }
    lu.assertEquals(room:getCardOwner(armor.id).id, player.id)
    lu.assertEquals(room:getCardOwner(weapon.id).id, enemy.id)
  end)
end

local function chainPlayers(room, players, chained)
  for _, target in ipairs(players) do room:setPlayerProperty(target, "chained", chained) end
end

function Testziqiao_robot_ai:testMixedChainCanAttackButNeverRisksAllyDying()
  scenario(function(room, player, enemy, ally, unknown)
    local _, second, third = diplomacyTable(room, player, enemy, ally, unknown)
    local chained = { enemy, second, third, ally }
    for _, other in ipairs(room.players) do
      if not table.contains(chained, other) then room:setPlayerProperty(other, "kingdom", "wei") end
    end
    chainPlayers(room, chained, true)
    for _, target in ipairs(chained) do room:setPlayerProperty(target, "shield", 0) end
    local card = give(room, player, "ziqiao__thunder__slash")

    lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")
    room:setPlayerProperty(ally, "shield", 1)
    local answer = reply(player, "PlayCard", {})
    lu.assertEquals(answer.card, card.id)
    lu.assertEquals(answer.targets, { enemy.id })
    room:useCard(room:handleUseCardReply(player, answer))
    lu.assertEquals(ally.hp, 1)
    lu.assertEquals(ally.shield, 0)
    for _, target in ipairs({ enemy, second, third }) do lu.assertEquals(target.hp, 3) end
  end)
end

function Testziqiao_robot_ai:testRobotCanKeepJinkForFavorableChainButDodgesLethalFire()
  scenario(function(room, player, enemy, ally, unknown)
    local _, second, third = diplomacyTable(room, player, enemy, ally, unknown)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(second, "shield", 0)
    room:setPlayerProperty(third, "shield", 0)
    local jink = give(room, player, "ziqiao__jink")
    local function slash(extra)
      chainPlayers(room, { player, second, third }, true)
      local fire = give(room, enemy, "ziqiao__fire__slash")
      room:useCard { from = enemy, tos = { player }, card = fire, additionalDamage = extra }
    end

    slash(0)
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(second.hp, 3)
    lu.assertEquals(third.hp, 3)
    lu.assertEquals(room:getCardOwner(jink.id).id, player.id)

    slash(2)
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(second.hp, 3)
    lu.assertEquals(third.hp, 3)
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testRobotChoosesDrowningDamageOnlyForAdvantageousChain()
  scenario(function(room, player, enemy, ally, unknown)
    local _, second, third = diplomacyTable(room, player, enemy, ally, unknown)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(second, "shield", 0)
    room:setPlayerProperty(third, "shield", 0)
    local gear = give(room, player, "ziqiao__blade")
    room:moveCardTo(gear, Card.PlayerEquip, player, fk.ReasonPut)
    local function drown()
      local card = give(room, enemy, "ziqiao__drowning", 5, Card.Heart)
      room:useCard { from = enemy, tos = { player }, card = card }
    end

    chainPlayers(room, { player, second, third }, true)
    drown()
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(second.hp, 3)
    lu.assertEquals(third.hp, 3)
    lu.assertEquals(room:getCardArea(gear.id), Card.PlayerEquip)

    chainPlayers(room, { player, second }, true)
    drown()
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(second.hp, 3)
    lu.assertEquals(room:getCardArea(gear.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testYingshiKeepsLightningWhenAllySurvivesFavorableChain()
  scenario(function(room, player, enemy, ally, unknown)
    local _, second, third = diplomacyTable(room, player, enemy, ally, unknown)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei002_2", nil, false, true)
    room:setPlayerProperty(ally, "hp", 4)
    chainPlayers(room, { enemy, second, third, ally }, true)
    local cost = give(room, player, "ziqiao__lightning", 10, Card.Heart)
    local function lightning()
      room:moveCardTo(room:printCard("ziqiao__slash", Card.Spade, 5), Card.DrawPile)
      room:judge { who = ally, reason = "lightning_skill", pattern = ".|2~9|spade" }
    end

    lightning()
    lu.assertEquals(room:getCardOwner(cost.id).id, player.id)
    room:setPlayerProperty(ally, "hp", 3)
    lightning()
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testGroupAttacksTradeNonlethalAllyCostForMoreEnemies()
  scenario(function(room, player, enemy, ally, unknown)
    local other = diplomacyTable(room, player, enemy, ally, unknown)
    room:setPlayerProperty(other, "kingdom", "shu")
    room:setPlayerProperty(ally, "hp", 3)
    room:setPlayerProperty(unknown, "hp", 3)
    for _, name in ipairs({ "ziqiao__savage_assault", "ziqiao__archery_attack" }) do
      local card = give(room, player, name)
      lu.assertEquals(reply(player, "PlayCard", {}).card, card.id)
      room:setPlayerProperty(ally, "hp", 1)
      lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")
      room:setPlayerProperty(ally, "hp", 3)
      room:throwCard(card.id, "test", player, player)
    end
  end)
end

function Testziqiao_robot_ai:testLuanjiUsesTwoCheapCardsAndProtectsAllyDying()
  scenario(function(room, player, enemy, ally, unknown)
    local weaker = diplomacyTable(room, player, enemy, ally, unknown)
    room:setPlayerProperty(unknown, "kingdom", "shu")
    room:setPlayerProperty(ally, "hp", 2)
    room:setPlayerProperty(weaker, "hp", 2)
    local skill = "ziqiao__skill_qun004_1"
    room:handleAddLoseSkills(player, skill, nil, false, true)
    local first = give(room, player, "ziqiao__lightning")
    local second = give(room, player, "ziqiao__lure_tiger")
    local action = reply(player, "PlayCard", {})
    lu.assertEquals(action.card.skill, skill)
    lu.assertItemsEquals(action.card.subcards, { first.id, second.id })
    room:setPlayerProperty(ally, "hp", 1)
    lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")
  end)
end

function Testziqiao_robot_ai:testLuanwuPrefersKnownEnemyLossWithoutRiskingAlly()
  scenario(function(room, player, enemy, ally, unknown)
    diplomacyTable(room, player, enemy, ally, unknown)
    room:setPlayerProperty(ally, "hp", 2)
    room:setPlayerProperty(ally, "shield", 2)
    room:setPlayerProperty(unknown, "kingdom", "shu")
    local skill = "ziqiao__skill_qun007_2"
    room:handleAddLoseSkills(player, skill, nil, false, true)
    lu.assertEquals(reply(player, "PlayCard", {}).card.skill, skill)
    room:setPlayerProperty(ally, "hp", 1)
    lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")
  end)
end

function Testziqiao_robot_ai:testPlayOrderCoordinatesDrawDisruptionDamageAndDelay()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    give(room, enemy, "ziqiao__jink")
    give(room, enemy, "ziqiao__slash")
    local kurou, qixi = "ziqiao__skill_wu004_1", "ziqiao__skill_wu002_1"
    room:handleAddLoseSkills(player, kurou .. "|ziqiao__skill_wu004_2|" .. qixi, nil, false, true)
    local delayed = give(room, player, "ziqiao__indulgence")
    local attack = give(room, player, "ziqiao__duel")
    local material = give(room, player, "ziqiao__lightning", 4, Card.Spade)
    local draw = give(room, player, "ziqiao__foresight")

    lu.assertEquals(reply(player, "PlayCard", {}).card, draw.id)
    room:throwCard(draw.id, "test", player, player)
    lu.assertEquals(reply(player, "PlayCard", {}).card.skill, kurou)
    room:setPlayerProperty(player, "hp", 2)
    local disruption = reply(player, "PlayCard", {})
    lu.assertEquals(disruption.card.skill, qixi)
    lu.assertEquals(disruption.card.subcards, { material.id })
    room:throwCard(material.id, "test", player, player)
    lu.assertEquals(reply(player, "PlayCard", {}).card, attack.id)
    room:throwCard(attack.id, "test", player, player)
    lu.assertEquals(reply(player, "PlayCard", {}).card, delayed.id)
  end)
end

function Testziqiao_robot_ai:testPlayOrderTakesConsecutiveCuipoOpportunitiesBeforeDrawCard()
  scenario(function(room, player, enemy)
    room:handleAddLoseSkills(player, "ziqiao__skill_han014_1", nil, false, true)
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(enemy, "shield", 0)
    for index = 5, #room.players do room:setPlayerProperty(room.players[index], "kingdom", "unknown") end
    local hand = enemy:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", enemy, enemy) end
    local draw = give(room, player, "ziqiao__foresight")
    local duel = give(room, player, "ziqiao__duel")
    local slash = give(room, player, "ziqiao__slash")
    enemy.serverplayer:setState(fk.Player_Robot)
    local attack = reply(player, "PlayCard", {})
    lu.assertEquals(attack.card, slash.id)
    room:useCard(room:handleUseCardReply(player, attack))
    lu.assertEquals(enemy.hp, 2)
    local followup = reply(player, "PlayCard", {})
    lu.assertEquals(followup.card, duel.id)
    room:useCard(room:handleUseCardReply(player, followup))
    lu.assertEquals(room:getCardArea(draw.id), Card.PlayerHand)
  end)
end

function Testziqiao_robot_ai:testCardValueUsesActualAdaptationAndRelevantSkills()
  scenario(function(room, player)
    local ai = player.ai
    local low = give(room, player, "ziqiao__slash", 4)
    Adaptation.setCardEntries(low, { { condition = "kongchao", effect = "draw" } })
    local alone = Cost.value(ai, low.id)
    local high = give(room, player, "ziqiao__slash", 13)
    lu.assertEquals(alone, 4 + math.min(3, Income.unknown(ai, player)))
    lu.assertEquals(Cost.value(ai, low.id), 2)

    local armor = give(room, player, "ziqiao__eight_diagram")
    local trick = give(room, player, "ziqiao__indulgence")
    local equipmentBase, trickBase = Cost.value(ai, armor.id), Cost.value(ai, trick.id)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu008_2|ziqiao__skill_wu015a_2|ziqiao__skill_shu007_1|ziqiao__skill_han010_1",
      nil, false, true)
    lu.assertEquals(Cost.value(ai, armor.id), equipmentBase + 2.5)
    lu.assertEquals(Cost.value(ai, trick.id), trickBase + 1.5)
    lu.assertTrue(Cost.value(ai, high.id) > Cost.value(ai, low.id))
  end)
end

function Testziqiao_robot_ai:testZhihengUsesOnlyOneEquippedCardForXiaojiAndKeepsCostlyHand()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu001_1|ziqiao__skill_wu008_2", nil, false, true)
    local first = give(room, player, "ziqiao__blade")
    local second = give(room, player, "ziqiao__eight_diagram")
    room:moveCardTo(first, Card.PlayerEquip, player, fk.ReasonPut)
    room:moveCardTo(second, Card.PlayerEquip, player, fk.ReasonPut)
    local peach = give(room, player, "ziqiao__peach")
    local cheap = give(room, player, "ziqiao__lightning")
    local answer = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(answer.card.skill, "ziqiao__skill_wu001_1")
    lu.assertTrue(table.contains(answer.card.subcards, cheap.id))
    local equipment = table.filter(answer.card.subcards, function(id) return room:getCardArea(id) == Card.PlayerEquip end)
    lu.assertEquals(#equipment, 1)
    room:handleUseCardReply(player, answer)
    lu.assertEquals(#player:getCardIds("e"), 1)
    lu.assertEquals(room:getCardArea(peach.id), Card.PlayerHand)
    lu.assertEquals(player:getHandcardNum(), 4)
  end)
end

function Testziqiao_robot_ai:testGroupAndChainDiscountEnemiesWhoBenefitFromDamage()
  scenario(function(room, player, enemy, ally, unknown)
    local other, second, third = diplomacyTable(room, player, enemy, ally, unknown)
    for _, opponent in ipairs({ unknown, other, room.players[8] }) do
      room:setPlayerProperty(opponent, "kingdom", "shu")
      room:setPlayerProperty(opponent, "hp", 3)
    end
    room:setPlayerProperty(unknown, "hp", 3)
    room:setPlayerProperty(ally, "hp", 3)
    local card = give(room, player, "ziqiao__archery_attack")
    lu.assertEquals(reply(player, "PlayCard", {}).card, card.id)

    chainPlayers(room, { enemy, second, ally }, true)
    local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
    lu.assertTrue(Damage.worth(Damage.assess(player.ai, enemy, 1, fk.FireDamage, { source = player })))
    for _, opponent in ipairs({ enemy, second, third, unknown, other, room.players[8] }) do
      room:handleAddLoseSkills(opponent, "ziqiao__skill_wei013_2", nil, false, true)
    end
    lu.assertFalse(Damage.worth(Damage.assess(player.ai, enemy, 1, fk.FireDamage, { source = player })))
    lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")
  end)
end

function Testziqiao_robot_ai:testJianxiongKeepsJinkWhenSafeAndDodgesInBattleRoyal()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei001_1", nil, false, true)
    room:setPlayerProperty(player, "hp", 4)
    room:setPlayerProperty(player, "shield", 0)
    local jink = give(room, player, "ziqiao__jink")
    room:moveCardTo(room:printCard("ziqiao__duel", Card.Spade, 7), Card.DrawPile)
    local function slash()
      local attack = give(room, enemy, "ziqiao__slash")
      room:useCard { from = enemy, tos = { player }, card = attack, extraUse = true }
    end
    slash()
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(room:getCardArea(jink.id), Card.PlayerHand)
    lu.assertEquals(player:getHandcardNum(), 2)
    room:setPlayerProperty(player, "hp", 4)
    room:setTag("BattleRoyalMode", true)
    slash()
    lu.assertEquals(player.hp, 4)
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testJianxiongCanSaveSlashAndEquipmentButAvoidsLethalDamage()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei001_1", nil, false, true)
    room:setPlayerProperty(player, "hp", 4)
    room:setPlayerProperty(player, "shield", 0)
    local slash = give(room, player, "ziqiao__slash")
    -- Both Jianxiong draws must preserve the original Slash's unique-card value.
    local draws = { room:printCard("ziqiao__peach", Card.Heart, 3).id, room:printCard("ziqiao__peach", Card.Heart, 4).id }
    room:moveCards { ids = draws, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    local function savage()
      local card = give(room, enemy, "ziqiao__savage_assault")
      room:useCard { from = enemy, tos = { player }, card = card }
    end
    savage()
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(room:getCardArea(slash.id), Card.PlayerHand)
    local gear = give(room, player, "ziqiao__blade")
    room:moveCardTo(gear, Card.PlayerEquip, player, fk.ReasonPut)
    give(room, player, "ziqiao__peach")
    give(room, player, "ziqiao__peach")
    local drowning = give(room, enemy, "ziqiao__drowning")
    room:useCard { from = enemy, tos = { player }, card = drowning }
    lu.assertEquals(player.hp, 2)
    lu.assertEquals(room:getCardArea(gear.id), Card.PlayerEquip)
    room:setPlayerProperty(player, "hp", 1)
    savage()
    lu.assertEquals(player.hp, 1)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testPersonalityAxesAreAssignedAtRoomStartAndStayStable()
  scenario(function(room, player)
    local assigned = {}
    for _, actor in ipairs(room.players) do
      local axes = actor.ai.personalityAxes
      for _, axis in ipairs({ "tactics", "cooperation", "strategy", "risk", "humanAttitude" }) do
        lu.assertTrue(axes[axis] >= -1 and axes[axis] <= 1)
      end
      assigned[actor] = table.simpleClone(axes)
    end
    reply(player, "PlayCard", {})
    reply(player, "PlayCard", {})
    for actor, axes in pairs(assigned) do lu.assertEquals(actor.ai.personalityAxes, axes) end
  end, true)
end

function Testziqiao_robot_ai:testTacticsAxisChangesThePlayOrder()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    enemy:throwAllCards("h")
    local duel = give(room, player, "ziqiao__duel")
    local armor = give(room, player, "ziqiao__eight_diagram")
    room:setPlayerProperty(player, "hp", 2)
    lu.assertEquals(reply(player, "PlayCard", {}).card, armor.id)
    player.ai.personalityAxes = { tactics = 1 }
    lu.assertEquals(reply(player, "PlayCard", {}).card, duel.id)
    give(room, player, "ziqiao__foresight")
    local peach = give(room, player, "ziqiao__peach")
    lu.assertEquals(reply(player, "PlayCard", {}).card, duel.id)
    player.ai.personalityAxes = { tactics = -1 }
    lu.assertEquals(reply(player, "PlayCard", {}).card, peach.id)
  end)
end

function Testziqiao_robot_ai:testCooperationPromotesSupportAndInternalStrategyPromotesRecast()
  scenario(function(room, player, enemy, ally)
    keepPublicOpponents(room, player, enemy)
    enemy:throwAllCards("h")
    for _, actor in ipairs(room.players) do room:setPlayerProperty(actor, "hp", actor.maxHp) end
    room:setPlayerProperty(ally, "hp", ally.maxHp - 1)
    local armor = give(room, player, "ziqiao__eight_diagram")
    local salvation = give(room, player, "ziqiao__god_salvation")
    lu.assertEquals(reply(player, "PlayCard", {}).card, armor.id)
    player.ai.personalityAxes = { cooperation = 1 }
    lu.assertEquals(reply(player, "PlayCard", {}).card, salvation.id)
    room:setPlayerProperty(ally, "kingdom", "unknown")
    lu.assertEquals(reply(player, "PlayCard", {}).card, armor.id)
    room:throwCard({ armor.id, salvation.id }, "test", player, player)

    player.ai.personalityAxes = { strategy = -1 }
    local chain = give(room, player, "ziqiao__iron_chain")
    local duel = give(room, player, "ziqiao__duel")
    local action = reply(player, "PlayCard", {})
    lu.assertEquals(action.card, chain.id)
    lu.assertEquals(action.special_skill, "recast")
    room:throwCard(chain.id, "test", player, player)
    lu.assertEquals(reply(player, "PlayCard", {}).card, duel.id)
  end)
end

function Testziqiao_robot_ai:testTacticsAndStrategyBothShiftResourcePlayTowardDisruption()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    local ai = player.ai
    local draw = give(room, player, "ziqiao__foresight")
    local dismantle = give(room, player, "ziqiao__dismantlement")
    local weapon = give(room, enemy, "ziqiao__blade")
    room:moveCardTo(weapon, Card.PlayerEquip, enemy, fk.ReasonPut)
    local baseLoss = Removal.handLoss(ai, enemy, 2)
    local baseDraw = Income.unknown(ai, player)
    ai.personalityAxes = { tactics = 1 }
    lu.assertAlmostEquals(Removal.handLoss(ai, enemy, 2), baseLoss * 1.05, 1e-8)
    lu.assertAlmostEquals(Income.unknown(ai, player), baseDraw * 0.95, 1e-8)
    ai.personalityAxes = { strategy = 1 }
    lu.assertAlmostEquals(Removal.handLoss(ai, enemy, 2), baseLoss * 1.15, 1e-8)
    lu.assertAlmostEquals(Income.unknown(ai, player), baseDraw * 0.85, 1e-8)
    ai.personalityAxes = { tactics = 1, strategy = 1 }
    lu.assertAlmostEquals(Removal.handLoss(ai, enemy, 2), baseLoss * 1.20, 1e-8)
    ai.personalityAxes = { tactics = 1, strategy = -1 }
    lu.assertEquals(reply(player, "PlayCard", {}).card, draw.id)
    ai.personalityAxes = { tactics = 1, strategy = 1 }
    local action = reply(player, "PlayCard", {})
    lu.assertEquals(action.card, dismantle.id)
    lu.assertEquals(action.targets, { enemy.id })
  end)
end

function Testziqiao_robot_ai:testStrategyAxisValuesEnemyReactionsAndChangesNativeJinkResponse()
  scenario(function(room, player, enemy)
    local ai = player.ai
    local skill = "ziqiao__skill_wei001_1"
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(enemy, "hp", 3)
    room:setPlayerProperty(enemy, "shield", 0)
    room:handleAddLoseSkills(enemy, skill, nil, false, true)
    ai.personalityAxes = { strategy = -1 }
    local attack = Damage.value(Damage.assess(ai, enemy, 1, fk.NormalDamage, { source = player }))
    ai.personalityAxes = { strategy = 1 }
    lu.assertTrue(Damage.value(Damage.assess(ai, enemy, 1, fk.NormalDamage, { source = player })) < attack)

    room:handleAddLoseSkills(player, skill, nil, false, true)
    room:setPlayerProperty(player, "hp", 3)
    room:setPlayerProperty(player, "shield", 0)
    local jink = give(room, player, "ziqiao__jink")
    local function slash()
      local responses = {}
      room:useCard {
        from = enemy, tos = { player }, card = give(room, enemy, "ziqiao__slash"),
        extraUse = true, cardsResponded = responses,
      }
      return table.map(responses, function(card) return card:getEffectiveId() end)
    end
    lu.assertEquals(slash(), { jink.id })
    lu.assertEquals(player.hp, 3)
    room:obtainCard(player, jink, true)
    ai.personalityAxes = { strategy = -1 }
    lu.assertEquals(slash(), {})
    lu.assertEquals(player.hp, 2)
  end)
end

function Testziqiao_robot_ai:testAxesChangeCardValuesWithoutChangingSide()
  scenario(function(room, player, enemy, ally)
    local ai = player.ai
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    local slash = give(room, player, "ziqiao__slash")
    local jink = give(room, player, "ziqiao__jink")
    local salvation = give(room, player, "ziqiao__god_salvation")
    local draw = give(room, player, "ziqiao__foresight")
    local slashValue, jinkValue = Cost.value(ai, slash.id), Cost.value(ai, jink.id)
    local salvationValue, drawValue = Cost.value(ai, salvation.id), Cost.value(ai, draw.id)
    ai.personalityAxes = { tactics = 1 }
    lu.assertEquals(Cost.value(ai, slash.id), slashValue / Health.pointsPerHp * 6.75)
    lu.assertNil(ai:hostileScore(ally, 3))
    ai.personalityAxes = { tactics = -1 }
    lu.assertEquals(Cost.value(ai, jink.id), jinkValue + 1)
    ai.personalityAxes = { cooperation = 1 }
    lu.assertEquals(Cost.value(ai, salvation.id), salvationValue + 0.75)
    lu.assertEquals(ai:supportScore(enemy, 3), 3)
    ai.personalityAxes = { strategy = -1 }
    lu.assertEquals(Cost.value(ai, draw.id), drawValue + 0.5625)
  end)
end

function Testziqiao_robot_ai:testDamageAndRecoveryShareTheHealthValueScale()
  scenario(function(room, player, enemy, ally)
    ally.serverplayer:setState(fk.Player_Robot)
    local ai = player.ai
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    room:setPlayerProperty(ally, "maxHp", 4)
    room:setPlayerProperty(ally, "hp", 3)
    local peach = give(room, player, "ziqiao__peach")
    local function damage(amount)
      return Damage.value(Damage.assess(ai, enemy, amount, fk.NormalDamage, { source = player }))
    end
    lu.assertEquals(damage(1), 6)
    lu.assertEquals(damage(2), 16)
    lu.assertEquals(damage(3), 22)
    lu.assertEquals(Health.recovery(ai, ally, 2), 6)
    lu.assertEquals(Cost.value(ai, peach.id), 6)

    ai.personalityAxes = { tactics = 1 }
    lu.assertEquals(damage(1), 6.75)
    lu.assertEquals(Health.recoveryUnit(ai, player), 5)
    lu.assertEquals(Health.recovery(ai, ally, 1), 6)
    ai.personalityAxes = { tactics = -1 }
    lu.assertEquals(damage(1), 5.25)
    lu.assertEquals(Health.recoveryUnit(ai, player), 7)
    ai.personalityAxes = { cooperation = 1 }
    lu.assertEquals(damage(1), 6)
    lu.assertAlmostEquals(Health.recovery(ai, ally, 1), 7.2, 1e-8)
    room:setPlayerMark(ally, "@@command5_effect-turn", 1)
    lu.assertEquals(Health.recovery(ai, ally, 1), 0)
  end)
end

function Testziqiao_robot_ai:testRecoveryValuesCurrentHpAndAvailableSurvivalSkills()
  scenario(function(room, player, _, ally)
    ally.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(ally, "maxHp", 4)
    room:setPlayerProperty(ally, "shield", 0)
    room:setPlayerProperty(ally, "hp", 1)
    local ai = player.ai
    lu.assertEquals(Health.recovery(ai, ally, 2), 16)
    local nirvana, yiji, buqu = "ziqiao__skill_shu010_2", "ziqiao__skill_wei006_2", "ziqiao__skill_wu013_1"
    room:handleAddLoseSkills(ally, nirvana .. "|" .. yiji, nil, false, true)
    lu.assertEquals(Health.recovery(ai, ally, 1), 4.5)
    ally:setSkillUseHistory(nirvana, 1, Player.HistoryGame)
    lu.assertEquals(Health.recovery(ai, ally, 1), 7)
    room:handleAddLoseSkills(ally, "-" .. yiji .. "|" .. buqu, nil, false, true)
    lu.assertEquals(Health.recovery(ai, ally, 1), 6.5)
    room:setPlayerProperty(ally, "hp", 3)
    lu.assertEquals(Health.recovery(ai, ally, 1), 6)
  end)
end

function Testziqiao_robot_ai:testRobotReservesPeachForMoreVulnerableAlly()
  scenario(function(room, player, enemy, ally)
    ally.serverplayer:setState(fk.Player_Robot)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 2)
    room:setPlayerProperty(player, "shield", 0)
    room:setPlayerProperty(ally, "hp", 1)
    room:setPlayerProperty(ally, "shield", 0)
    local peach = give(room, player, "ziqiao__peach")
    local function action() return Request:new(player, "PlayCard"):getResult(player) end
    lu.assertEquals(Cost.value(player.ai, peach.id), 9)
    lu.assertEquals(action(), "")

    player.ai.personalityAxes = { cooperation = -1 }
    lu.assertEquals(action().card, peach.id)
    player.ai.personalityAxes = { cooperation = 1 }
    lu.assertEquals(action(), "")
    local extra = give(room, player, "ziqiao__peach")
    lu.assertNotNil(action().card)
    room:throwCard(extra.id, "test", player, player)

    local nirvana = "ziqiao__skill_shu010_2"
    room:handleAddLoseSkills(ally, nirvana, nil, false, true)
    lu.assertEquals(action().card, peach.id)
    room:handleAddLoseSkills(ally, "-" .. nirvana, nil, false, true)
    room:damage { from = enemy, to = ally, damage = 1 }
    lu.assertEquals(ally.hp, 1)
    lu.assertEquals(room:getCardArea(peach.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testGodSalvationComparesRecoveryForBothSides()
  scenario(function(room, player, enemy, ally)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    for _, actor in ipairs(room.players) do room:setPlayerProperty(actor, "hp", actor.maxHp) end
    for _, actor in ipairs({ ally, enemy }) do
      room:setPlayerProperty(actor, "maxHp", 4)
      room:setPlayerProperty(actor, "shield", 0)
      room:setPlayerProperty(actor, "hp", 3)
    end
    local card = give(room, player, "ziqiao__god_salvation")
    local function action() return Request:new(player, "PlayCard"):getResult(player) end
    lu.assertEquals(action(), "")
    room:setPlayerProperty(enemy, "hp", 1)
    lu.assertEquals(action(), "")
    room:setPlayerProperty(enemy, "hp", 3)
    room:setPlayerProperty(ally, "hp", 1)
    local use = room:handleUseCardReply(player, action())
    lu.assertEquals(use.card.id, card.id)
    room:useCard(use)
    lu.assertEquals(ally.hp, 2)
    lu.assertEquals(enemy.hp, 4)
  end)
end

function Testziqiao_robot_ai:testWonderMapIsACostWhenFullAndACashInWhenEmpty()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu001_1", nil, false, true)
    local map = room:printCard("ziqiao__wonder_map", Card.Club, 2)
    room:moveCardTo(map, Card.PlayerEquip, player, fk.ReasonPut)
    local hand = {}
    for i = 1, 5 do hand[i] = give(room, player, "ziqiao__nullification").id end
    lu.assertTrue(Cost.value(player.ai, map.id) > 0)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")

    room:throwCard(hand, "test", player, player)
    lu.assertTrue(Cost.value(player.ai, map.id) < 0)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_wu001_1")
    lu.assertEquals(action.card.subcards, { map.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(map.id), Card.DiscardPile)
    lu.assertEquals(player:getHandcardNum(), 6)
  end)
end

function Testziqiao_robot_ai:testWonderMapChangesRemovalForEnemiesAndFriends()
  scenario(function(room, player, enemy, ally)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    for _, target in ipairs({ enemy, ally }) do
      room:throwCard(target:getCardIds("h"), "test", target, target)
      room:moveCardTo(room:printCard("ziqiao__wonder_map", Card.Club, 2), Card.PlayerEquip, target, fk.ReasonPut)
    end
    local allyMap = ally:getEquipment(Card.SubtypeTreasure)
    local enemyMap = enemy:getEquipment(Card.SubtypeTreasure)
    local function useRemoval()
      give(room, player, "ziqiao__dismantlement")
      local action = Request:new(player, "PlayCard"):getResult(player)
      local use = room:handleUseCardReply(player, action)
      use.disresponsiveList = table.simpleClone(room:getPresentPlayers())
      room:useCard(use)
      return action.targets
    end
    lu.assertEquals(useRemoval(), { ally.id })
    lu.assertEquals(room:getCardArea(allyMap), Card.DiscardPile)
    lu.assertEquals(ally:getHandcardNum(), 5)
    for _ = 1, 5 do give(room, enemy, "ziqiao__nullification") end
    lu.assertEquals(useRemoval(), { enemy.id })
    lu.assertEquals(room:getCardArea(enemyMap), Card.DiscardPile)
    lu.assertEquals(enemy:getHandcardNum(), 5)
  end)
end

function Testziqiao_robot_ai:testWonderMapAcquisitionDependsOnReceiverHandSize()
  scenario(function(room, player, enemy, ally)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:throwCard(enemy:getCardIds("h"), "test", enemy, enemy)
    local map = room:printCard("ziqiao__wonder_map", Card.Club, 2)
    local weapon = room:printCard("ziqiao__blade", Card.Spade, 5)
    for _, equipment in ipairs({ map, weapon }) do room:moveCardTo(equipment, Card.PlayerEquip, enemy, fk.ReasonPut) end
    give(room, enemy, "ziqiao__jink")
    give(room, enemy, "ziqiao__jink")
    local offered = room:printCard("ziqiao__wonder_map", Card.Club, 2)
    local peach = room:printCard("ziqiao__peach", Card.Heart, 3)
    local function snatch()
      return room:askToChooseCard(player, { target = enemy, flag = "he", skill_name = "snatch_skill" })
    end
    local function draft()
      return room:askToAG(player, { id_list = { offered.id, peach.id }, skill_name = "amazing_grace_skill" })
    end
    local function move()
      return room:askToMoveCardInBoard(player, {
        target_one = enemy, target_two = player, move_from = enemy, skill_name = "test", flag = "e", skip = true,
      }).card.id
    end
    lu.assertEquals(snatch(), map.id)
    lu.assertEquals(draft(), offered.id)
    lu.assertEquals(move(), map.id)
    for _ = 1, 5 do give(room, player, "ziqiao__nullification") end
    lu.assertEquals(snatch(), weapon.id)
    lu.assertEquals(draft(), peach.id)
    lu.assertEquals(move(), weapon.id)
  end)
end

function Testziqiao_robot_ai:testWonderMapIsReplacedByAnotherTreasureWhenHandIsLow()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local map = room:printCard("ziqiao__wonder_map", Card.Club, 2)
    room:moveCardTo(map, Card.PlayerEquip, player, fk.ReasonPut)
    local treasure = give(room, player, "ziqiao__jade_seal")
    local hand = {}
    for i = 1, 5 do hand[i] = give(room, player, "ziqiao__nullification").id end
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")

    room:throwCard(hand, "test", player, player)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, treasure.id)
    room:useCard(room:handleUseCardReply(player, action))
    lu.assertEquals(room:getCardArea(map.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(treasure.id), Card.PlayerEquip)
    lu.assertEquals(player:getHandcardNum(), 5)
  end)
end

function Testziqiao_robot_ai:testIncomeDependsOnRecipientPersonalitySkillsAndIndulgence()
  scenario(function(room, player, enemy, ally)
    ally.serverplayer:setState(fk.Player_Robot)
    local ai = player.ai
    room:setPlayerProperty(player, "phase", Player.NotActive)
    lu.assertEquals(Income.unknown(ai, player), 3)
    ai.personalityAxes = { strategy = -1 }
    lu.assertAlmostEquals(Income.unknown(ai, player), 3.45, 1e-8)
    lu.assertAlmostEquals(Income.unknown(ai, ally), 3.45, 1e-8)
    ai.personalityAxes = { cooperation = 1 }
    lu.assertEquals(Income.unknown(ai, player), 3)
    lu.assertAlmostEquals(Income.unknown(ai, ally), 3.6, 1e-8)
    lu.assertEquals(Income.unknown(ai, enemy), 3)
    room:handleAddLoseSkills(ally, "ziqiao__skill_shu003_1|ziqiao__skill_wu005_1", nil, false, true)
    lu.assertAlmostEquals(Income.unknown(ai, ally), 4.8, 1e-8)
    lu.assertEquals(Income.drawPhaseCount(ai, ally), 3)
    room:moveCardTo(room:printCard("ziqiao__indulgence"), Card.PlayerJudge, ally, fk.ReasonPut)
    lu.assertAlmostEquals(Income.unknown(ai, ally), 1.2, 1e-8)
  end)
end

function Testziqiao_robot_ai:testUnknownDrawValuesTheCurrentPlayWindowAndEarlierSeats()
  scenario(function(room, player, enemy, ally)
    ally.serverplayer:setState(fk.Player_Robot)
    local ai = player.ai
    lu.assertEquals(Income.unknown(ai, player), 3.5)
    lu.assertEquals(Income.unknown(ai, enemy), 3)
    lu.assertTrue(Income.unknown(ai, enemy) > Income.unknown(ai, ally))
    room:setPlayerProperty(player, "phase", Player.Draw)
    lu.assertEquals(Income.unknown(ai, player), 3.5)
    room:setPlayerProperty(player, "phase", Player.Discard)
    lu.assertTrue(Income.unknown(ai, ally) > Income.unknown(ai, player))
    room.current = ally
    room:setPlayerProperty(ally, "phase", Player.Play)
    lu.assertEquals(Income.unknown(ai, ally), 3.5)
    lu.assertTrue(Income.unknown(ai, player) > Income.unknown(ai, enemy))
  end)
end

function Testziqiao_robot_ai:testQiaobianTradesSkipForTwoEligibleEnemyHands()
  scenario(function(room, player, enemy, ally)
    local second = slashArmorTargets(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei009_1", nil, false, true)
    for _, other in ipairs(room:getOtherPlayers(player)) do
      room:throwCard(other:getCardIds("h"), "test", other, other)
      if other ~= enemy and other ~= ally and other ~= second then room:setPlayerProperty(other, "kingdom", "wei") end
    end
    local scrap = give(room, player, "ziqiao__jink")
    local stolen = give(room, enemy, "ziqiao__jink")
    local function attempt()
      local change = { phase = Player.Draw }
      room.logic:trigger(fk.EventPhaseChanging, player, change)
      return change.skipped
    end
    lu.assertFalse(attempt() == true)
    lu.assertEquals(room:getCardArea(scrap.id), Card.PlayerHand)
    local another = give(room, second, "ziqiao__duel")
    lu.assertTrue(attempt())
    lu.assertEquals(room:getCardArea(scrap.id), Card.DiscardPile)
    lu.assertEquals(room:getCardOwner(stolen.id).id, player.id)
    lu.assertEquals(room:getCardOwner(another.id).id, player.id)
  end)
end

function Testziqiao_robot_ai:testZhaoranChoosesBetweenEnemyEquipmentAndOwnDraw()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    for _, other in ipairs(room:getOtherPlayers(player)) do
      room:throwCard(other:getCardIds("he"), "test", other, other)
    end
    local function decision()
      return room:askToChoice(player, {
        choices = { "ziqiao__skill_jin003_1-draw", "ziqiao__skill_jin003_1-discard" },
        skill_name = "ziqiao__skill_jin003_1", prompt = "#ziqiao__skill_jin003_1-choice",
      })
    end
    lu.assertEquals(decision(), "ziqiao__skill_jin003_1-draw")
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    lu.assertEquals(decision(), "ziqiao__skill_jin003_1-discard")
    room:handleAddLoseSkills(enemy, "ziqiao__skill_wu008_2", nil, false, true)
    lu.assertEquals(decision(), "ziqiao__skill_jin003_1-draw")
  end)
end

function Testziqiao_robot_ai:testRestoreHeartlandComparesAnActualSlashWithDraw()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(enemy, "hp", 1)
    room:setPlayerProperty(enemy, "shield", 0)
    room:throwCard(enemy:getCardIds("h"), "test", enemy, enemy)
    local heartland = give(room, player, "ziqiao__restore_heartland")
    room:useCard { from = player, tos = { player }, card = heartland }
    lu.assertTrue(enemy.dead)
  end)
end

function Testziqiao_robot_ai:testSupplyShortageAndDuanliangComparePreventedDrawWithCost()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy)
    local function action() return Request:new(player, "PlayCard"):getResult(player) end
    local supply = give(room, player, "ziqiao__supply_shortage")
    room:handleAddLoseSkills(alternative, "ziqiao__skill_shu003_1|ziqiao__skill_wu005_1", nil, false, true)
    for _ = 1, 4 do give(room, enemy, "ziqiao__jink") end
    lu.assertEquals(action().targets, { alternative.id })
    local delay = room:printCard("ziqiao__indulgence")
    room:moveCardTo(delay, Card.PlayerJudge, alternative, fk.ReasonPut)
    lu.assertEquals(action().targets, { enemy.id })
    room:throwCard(supply.id, "test", player, player)

    room:handleAddLoseSkills(player, "ziqiao__skill_wei010_1", nil, false, true)
    local material = give(room, player, "ziqiao__jink", 5, Card.Spade)
    lu.assertEquals(action(), "")
    room:throwCard(delay.id, "test", alternative, alternative)
    local use = action()
    lu.assertEquals(use.card.skill, "ziqiao__skill_wei010_1")
    lu.assertEquals(use.card.subcards, { material.id })
    lu.assertEquals(use.targets, { alternative.id })
  end)
end

function Testziqiao_robot_ai:testKuangguAndAllianceFeastCompareDrawWithRecovery()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "maxHp", 4)
    room:setPlayerProperty(player, "hp", 3)
    local function choose(skill, prompt, heal, draw)
      return room:askToChoice(player, { choices = { heal, draw }, skill_name = skill, prompt = prompt })
    end
    local function kuanggu()
      return choose("ziqiao__skill_shu009_1", "#ziqiao__skill_shu009_1-choice",
        "#ziqiao__skill_shu009_1-recover", "#ziqiao__skill_shu009_1-draw")
    end
    local function feast()
      return choose("alliance_feast_skill", "#ziqiao__alliance_feast-choice:::1",
        "alliance_feast_recover:::1", "alliance_feast_draw:::1")
    end
    lu.assertEquals(kuanggu(), "#ziqiao__skill_shu009_1-recover")
    lu.assertEquals(feast(), "alliance_feast_recover:::1")
    player.ai.personalityAxes = { strategy = -1 }
    room:handleAddLoseSkills(player, "ziqiao__skill_shu003_1|ziqiao__skill_qun004_1|ziqiao__skill_wei006_2", nil, false, true)
    lu.assertEquals(kuanggu(), "#ziqiao__skill_shu009_1-draw")
    lu.assertEquals(feast(), "alliance_feast_draw:::1")
  end)
end

function Testziqiao_robot_ai:testLiejieComparesDiscardingWithGivingCardsToTheActualRecipient()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    keepPublicOpponents(room, player, enemy)
    give(room, player, "ziqiao__jink")
    give(room, player, "ziqiao__lightning")
    local function choose(target)
      return room:askToChoice(player, {
        choices = { "ziqiao_liejie_draw", "ziqiao_liejie_discard" },
        skill_name = "ziqiao__skill_hanwei032_2",
        prompt = "#ziqiao_liejie-choice:" .. target.id .. "::1",
      })
    end
    lu.assertEquals(choose(enemy), "ziqiao_liejie_discard")
    lu.assertEquals(choose(ally), "ziqiao_liejie_draw")
    player:throwAllCards("h")
    give(room, player, "ziqiao__peach")
    lu.assertEquals(choose(enemy), "ziqiao_liejie_draw")
  end)
end

function Testziqiao_robot_ai:testLootEstimatesBothSidesWithoutReadingUnknownHandCards()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:throwCard(enemy:getCardIds("h"), "test", enemy, enemy)
    room:setPlayerProperty(enemy, "hp", 1)
    room:setPlayerProperty(enemy, "shield", 0)
    local peach = give(room, enemy, "ziqiao__peach")
    local hidden = give(room, enemy, "ziqiao__nullification")
    local armor = room:printCard("ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    local function pick(key, groups, visible)
      return room:askToChooseCard(player, {
        target = enemy, skill_name = "test", prompt = key,
        flag = { card_data = groups, visible_data = visible },
      })
    end
    local hands = { "$Hand", { peach.id, hidden.id } }
    local gear = { "$Equip", { armor.id } }
    for _, key in ipairs({
      "#AskForChooseCard:" .. enemy.id .. "::snatch_skill",
      "#ziqiao__chasing_near-choose-prey::" .. enemy.id,
      "#ziqiao__skill_wei002_1-choose:" .. enemy.id,
    }) do
      lu.assertEquals(pick(key, { hands, gear }, { [tostring(hidden.id)] = false }), peach.id)
      lu.assertEquals(pick(key, { hands, gear }, { [tostring(peach.id)] = false, [tostring(hidden.id)] = false }), armor.id)
    end
    local cheap = give(room, enemy, "ziqiao__lightning")
    local choice = pick("#ziqiao__skill_wei002_1-choose:" .. enemy.id,
      { { "$Hand", { cheap.id, hidden.id } } }, { [tostring(hidden.id)] = false })
    lu.assertEquals(choice, hidden.id)
  end)
end

function Testziqiao_robot_ai:testBattleRoyalHealthScaleAndPeachUsesTheBetterConversion()
  scenario(function(room, player, enemy, ally)
    ally.serverplayer:setState(fk.Player_Robot)
    local ai = player.ai
    local peach = give(room, player, "ziqiao__peach")
    room:setPlayerProperty(ally, "maxHp", 4)
    room:setPlayerProperty(ally, "hp", 3)
    room:setPlayerProperty(enemy, "hp", 3)
    room:setPlayerProperty(enemy, "shield", 0)
    player.serverplayer:setState(fk.Player_Robot)
    lu.assertEquals(Cost.value(ai, peach.id), 6)
    BattleRoyal.enter(room)
    lu.assertEquals(Damage.value(Damage.assess(ai, enemy, 1, fk.NormalDamage)), 10)
    lu.assertEquals(Health.recovery(ai, ally, 1), 10)
    ally.serverplayer:setState(fk.Player_Online)
    lu.assertEquals(Health.recovery(ai, ally, 1), 12.5)
    ally.serverplayer:setState(fk.Player_Robot)
    lu.assertEquals(Cost.value(ai, peach.id), 10.5, "唯一可用的闪更贵，另有当杀用途")

    local attack = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(attack.card.skill, BattleRoyal.SKILL)
    lu.assertEquals(attack.card.subcards, { peach.id })
    lu.assertEquals(attack.interaction_data, "ziqiao__slash")

    local hp = player.hp
    room:useCard { from = enemy, tos = { player }, card = give(room, enemy, "ziqiao__slash") }
    lu.assertEquals(player.hp, hp)
    lu.assertEquals(room:getCardArea(peach.id), Card.DiscardPile)

    peach = give(room, player, "ziqiao__peach")
    give(room, player, "ziqiao__jink")
    lu.assertEquals(Cost.value(ai, peach.id), Health.damage(ai, 2 / 3) + 0.5, "唯一可用的杀更贵")
    give(room, player, "ziqiao__slash")
    lu.assertEquals(Cost.value(ai, peach.id), 5.5, "多余的闪仍比多余的杀更贵")
    ai.personalityAxes = { tactics = -1 }
    lu.assertEquals(Health.damage(ai, 1), 9.25)
    lu.assertEquals(Health.recoveryUnit(ai, player), 11)
    lu.assertEquals(Health.recovery(ai, ally, 1), 10)
    ally.serverplayer:setState(fk.Player_Online)
    lu.assertEquals(Health.recovery(ai, ally, 1), 12.5)
    ally.serverplayer:setState(fk.Player_Robot)
  end)
end

function Testziqiao_robot_ai:testInternalStrategyPaysAnOrdinaryCardForZhiheng()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    enemy:throwAllCards("h")
    local skill = "ziqiao__skill_wu001_1"
    room:handleAddLoseSkills(player, skill, nil, false, true)
    local duel = give(room, player, "ziqiao__duel")
    lu.assertEquals(reply(player, "PlayCard", {}).card, duel.id)
    player.ai.personalityAxes = { strategy = -1 }
    local action = reply(player, "PlayCard", {})
    lu.assertEquals(action.card.skill, skill)
    lu.assertEquals(action.card.subcards, { duel.id })
  end)
end

function Testziqiao_robot_ai:testSlashValueTracksPaoxiaoCrossbowAndFiniteBonuses()
  scenario(function(room, player)
    local slash = give(room, player, "ziqiao__slash")
    give(room, player, "ziqiao__slash")
    lu.assertEquals(Cost.value(player.ai, slash.id), 2)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu003_1", nil, false, true)
    lu.assertEquals(Cost.value(player.ai, slash.id), 3.5)
    room:handleAddLoseSkills(player, "-ziqiao__skill_shu003_1", nil, false, true)
    local crossbow = give(room, player, "ziqiao__crossbow")
    room:moveCardTo(crossbow, Card.PlayerEquip, player, fk.ReasonPut)
    lu.assertEquals(Cost.value(player.ai, slash.id), 3.5)
    room:throwCard(crossbow.id, "test", player, player)
    room:setPlayerMark(player, "ziqiao_zhoujun_slash", 1)
    lu.assertEquals(Cost.value(player.ai, slash.id), 3.5)
    room:setPlayerMark(player, "ziqiao_zhoujun_slash", 0)
    lu.assertEquals(Cost.value(player.ai, slash.id), 2)
  end)
end

function Testziqiao_robot_ai:testTianyiRequiresTwoSlashesAndPaysWithHighNonSlash()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    local skill = "ziqiao__skill_wu012_1"
    room:handleAddLoseSkills(player, skill, nil, false, true)
    for i = 2, #room.players do
      local p = room.players[i]
      if not p:isKongcheng() then room:throwCard(p:getCardIds("h"), "test", p, p) end
    end
    give(room, enemy, "ziqiao__jink", 2)
    local payment = give(room, player, "ziqiao__lightning", 13, Card.Club)
    local slash = give(room, player, "ziqiao__slash", 4)
    lu.assertEquals(reply(player, "PlayCard", {}).card, slash.id)
    local other = give(room, player, "ziqiao__slash", 13)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, skill)
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(player:getMark("ziqiao_wu012_tianyi_win-turn"), 1)
    lu.assertEquals(room:getCardArea(payment.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(other.id), Card.PlayerHand)
  end)
end

function Testziqiao_robot_ai:testZhoujunRespondsToRealPreparationWithUsefulSlashCapacity()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local seal = give(room, player, "ziqiao__zhoujun_lingbingyin")
    room:moveCardTo(seal, Card.PlayerEquip, player, fk.ReasonPut)
    room:setPlayerProperty(player, "phase", Player.Start)
    local function prepare()
      room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Start })
    end
    prepare()
    lu.assertTrue(player:getMark("ziqiao_zhoujun_draw") > 0)
    lu.assertTrue(player:getMark("ziqiao_zhoujun_slash") <= 0)
    room.logic:trigger(fk.TurnEnd, player, {})
    for _ = 1, 3 do give(room, player, "ziqiao__slash") end
    prepare()
    lu.assertEquals(player:getMark("ziqiao_zhoujun_slash"), 2)
    local slash = Fk:cloneCard("ziqiao__slash")
    lu.assertEquals(slash:getSkill(player):getMaxUseTime(player, Player.HistoryPhase, slash), 3)
  end)
end

local function changling(from, target, index)
  return Heg.Command {
    from = from, tos = { target }, command = "command" .. index, skillName = "ziqiao__skill_wei024_1",
  }
end

function Testziqiao_robot_ai:testChanglingComparesDamageAndHpLossAgainstRefusal()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room.current = enemy
    room:setPlayerProperty(player, "hp", 4)
    room:setPlayerProperty(ally, "hp", 1)
    room:setPlayerProperty(ally, "shield", 0)
    FkTest.setNextReplies(enemy, { { targets = { ally.id }, card = { subcards = {} } } })
    lu.assertFalse(changling(enemy, player, 1))
    lu.assertEquals(ally.hp, 1)
    local target = room.players[5]
    room:setPlayerProperty(target, "hp", 4)
    room:setPlayerProperty(target, "shield", 0)
    FkTest.setNextReplies(enemy, { { targets = { target.id }, card = { subcards = {} } } })
    lu.assertTrue(changling(enemy, player, 1))
    lu.assertEquals(target.hp, 3)
    lu.assertFalse(changling(enemy, player, 3))
    lu.assertEquals(player.hp, 4)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu004_2", nil, false, true)
    lu.assertTrue(changling(enemy, player, 3))
    lu.assertEquals(player.hp, 3)
    room:setPlayerProperty(player, "hp", 2)
    lu.assertFalse(changling(enemy, player, 3))
    lu.assertEquals(player.hp, 2)
  end)
end

function Testziqiao_robot_ai:testChanglingAvoidsLosingVitalResponsesAndKeepsStackingDirected()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room.current = enemy
    room:setPlayerProperty(player, "hp", 1)
    local jink = give(room, player, "ziqiao__jink")
    lu.assertFalse(changling(enemy, player, 4))
    lu.assertEquals(player:getMark("@@command4_effect-turn"), 0)
    room:throwCard(jink.id, "test", player, player)
    lu.assertTrue(changling(enemy, player, 4))
    lu.assertEquals(player:getMark("@@command4_effect-turn"), 1)
    room:setPlayerProperty(player, "hp", 3)
    lu.assertFalse(changling(enemy, player, 5))
    room:setPlayerProperty(player, "faceup", false)
    lu.assertTrue(changling(enemy, player, 5))
    lu.assertFalse(player.faceup)
  end)
end

function Testziqiao_robot_ai:testJunlingComparesActualSkillConsequences()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    keepPublicOpponents(room, player, enemy)
    room:setPlayerProperty(player, "hp", 2)
    room:setPlayerProperty(player, "shield", 0)
    room:setPlayerProperty(enemy, "hp", 1)
    room:setPlayerProperty(enemy, "maxHp", 4)
    room:setPlayerProperty(ally, "hp", 1)
    room:setPlayerProperty(ally, "maxHp", 4)
    room.current = enemy
    local ask = Heg.askToCommand
    Heg.askToCommand = function(from, params)
      params.pool, params.num = { "command4" }, 1
      return ask(from, params)
    end
    local ok, err = pcall(function()
      give(room, player, "ziqiao__jink")
      lu.assertFalse(Junling.ask(ally, player, "ziqiao__skill_wu024_1", { recoveryTarget = ally }))
      lu.assertTrue(Junling.ask(enemy, player, "ziqiao__skill_wu024_1", { recoveryTarget = enemy }))
      lu.assertEquals(player:getMark("@@command4_effect-turn"), 1)
      lu.assertNil(Junling.pending(room))
      lu.assertTrue(Junling.ask(ally, player, "ziqiao__skill_jin021_2", { damage = { damage = 2 } }))
    end)
    Heg.askToCommand = ask
    assert(ok, err)
  end)
end

function Testziqiao_robot_ai:testJunlingIssuerCanSelectBothCommandAndDamageTarget()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    ally.serverplayer:setState(fk.Player_Robot)
    for _, target in ipairs(room:getOtherPlayers(player, false)) do
      room:setPlayerProperty(target, "kingdom", player.kingdom)
    end
    room:setPlayerProperty(enemy, "kingdom", "shu")
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(enemy, "shield", 0)
    local ask = Heg.askToCommand
    Heg.askToCommand = function(from, params)
      params.pool, params.num = { "command1", "command3" }, 2
      return ask(from, params)
    end
    local ok, err = pcall(function()
      local executed, data = Junling.ask(player, ally, "ziqiao__skill_jin021_2", { damage = { damage = 2 } })
      lu.assertEquals(data.command, "command1")
      lu.assertTrue(executed)
      lu.assertEquals(enemy.hp, 3)
    end)
    Heg.askToCommand = ask
    assert(ok, err)
  end)
end

function Testziqiao_robot_ai:testChanglingGivesCheapCardsAndKeepsMostValuableCard()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room.current = enemy
    local cheap = give(room, player, "ziqiao__lightning")
    local spare = give(room, player, "ziqiao__lure_tiger")
    local peach = give(room, player, "ziqiao__peach")
    room:moveCardTo(room:printCard("ziqiao__duel", Card.Club, 7), Card.DrawPile)
    lu.assertTrue(changling(enemy, player, 2))
    lu.assertEquals(room:getCardOwner(cheap.id).id, enemy.id)
    lu.assertEquals(room:getCardOwner(spare.id).id, enemy.id)
    lu.assertEquals(room:getCardOwner(peach.id).id, player.id)
    local excess = give(room, player, "ziqiao__lightning")
    lu.assertTrue(changling(enemy, player, 6))
    lu.assertEquals(room:getCardArea(excess.id), Card.DiscardPile)
    lu.assertItemsEquals(player:getCardIds("h"), { peach.id })
  end)
end

function Testziqiao_robot_ai:testQixiPaysValuableMaterialToRemoveAllyIndulgence()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    local skill = "ziqiao__skill_wu002_1"
    room:handleAddLoseSkills(player, skill, nil, false, true)
    local material = give(room, player, "ziqiao__nullification", 7, Card.Spade)
    lu.assertEquals(reply(player, "PlayCard", {}), "__cancel")
    local indulgence = give(room, ally, "ziqiao__indulgence")
    room:moveCardTo(indulgence, Card.PlayerJudge, ally, fk.ReasonPut)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, skill)
    lu.assertEquals(action.card.subcards, { material.id })
    lu.assertEquals(action.targets, { ally.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(indulgence.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testDismantlementRemovesLightningWithAnEnemyRetrial()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(enemy, "ziqiao__skill_wei002_2", nil, false, true)
    give(room, enemy, "ziqiao__jink")
    local dismantle = give(room, player, "ziqiao__dismantlement")
    local lightning = give(room, ally, "ziqiao__lightning")
    room:moveCardTo(lightning, Card.PlayerJudge, ally, fk.ReasonPut)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, dismantle.id)
    lu.assertEquals(action.targets, { ally.id })
    room:useCard(room:handleUseCardReply(player, action))
    lu.assertEquals(room:getCardArea(lightning.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testTuxiPrioritizesEnemyLastHandCard()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei004_1", nil, false, true)
    local other = room.players[5]
    for i = 2, #room.players do
      local p = room.players[i]
      if not p:isKongcheng() then room:throwCard(p:getCardIds("h"), "test", p, p) end
    end
    room:setPlayerProperty(other, "kingdom", enemy.kingdom)
    local last = give(room, enemy, "ziqiao__jink")
    for _ = 1, 4 do give(room, other, "ziqiao__slash") end
    local draw = { n = 1 }
    room.logic:trigger(fk.DrawNCards, player, draw)
    lu.assertEquals(draw.n, 0)
    lu.assertEquals(room:getCardOwner(last.id).id, player.id)
    lu.assertEquals(other:getHandcardNum(), 4)
  end)
end

function Testziqiao_robot_ai:testFactionAndFormationChangeTrickValue()
  scenario(function(room, player, enemy, ally, unknown)
    local emperor = give(room, player, "ziqiao__threaten_emperor")
    local indulgence = give(room, player, "ziqiao__indulgence")
    local fire = give(room, player, "ziqiao__burning_camps")
    for i = 4, #room.players do room:setPlayerProperty(room.players[i], "kingdom", "wei") end
    lu.assertTrue(Heg.isBigKingdomPlayer(player))
    lu.assertEquals(Cost.value(player.ai, emperor.id), 8.5)
    lu.assertEquals(Cost.value(player.ai, indulgence.id), 7)
    lu.assertEquals(Cost.value(player.ai, fire.id), 4.5)
    room:setPlayerProperty(ally, "kingdom", enemy.kingdom)
    lu.assertTrue(Cost.value(player.ai, fire.id) > 4.5)
    room:setPlayerProperty(enemy, "kingdom", player.kingdom)
    lu.assertEquals(Cost.value(player.ai, fire.id), 1.5)
  end)
end

function Testziqiao_robot_ai:testHuyuanClearsAllyJudgmentWhenEquipmentEnters()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    local skill = "ziqiao__skill_wei018_1"
    local delayed = give(room, ally, "ziqiao__supply_shortage")
    room:moveCardTo(delayed, Card.PlayerJudge, ally, fk.ReasonPut)
    room:handleAddLoseSkills(player, skill, nil, false, true)
    local gear = give(room, enemy, "ziqiao__blade")
    room:moveCardTo(gear, Card.PlayerEquip, enemy, fk.ReasonPut)
    lu.assertEquals(room:getCardArea(delayed.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testMenghanPrefersPublicEquipmentAndBlocksResponse()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    enemy.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(enemy, "shield", 0)
    room:handleAddLoseSkills(player, "ziqiao__skill_qun008_2", nil, false, true)
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    local jink = give(room, enemy, "ziqiao__jink")
    local attack = give(room, player, "ziqiao__slash")
    room:useCard { from = player, tos = { enemy }, card = attack }
    lu.assertEquals(room:getCardArea(armor.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(jink.id), Card.PlayerHand)
    lu.assertEquals(enemy.hp, 3)
  end)
end

function Testziqiao_robot_ai:testLujiangSpendsOnlyCheapNonSlashWhenAnotherAttackIsUseful()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    enemy:throwAllCards("h")
    player.serverplayer:setState(fk.Player_Robot)
    local skill = "ziqiao__retinue_skill_lujiang_shangjia"
    local instances = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
    instances.grant(player, { general = "ziqiao_heg__retinue_lujiang_shangjia", skill = skill, origin = "granted" })
    local weapon = give(room, player, "ziqiao__blade")
    local armor = give(room, player, "ziqiao__eight_diagram")
    room:moveCardTo(weapon, Card.PlayerEquip, player, fk.ReasonPut)
    room:moveCardTo(armor, Card.PlayerEquip, player, fk.ReasonPut)
    local slash = give(room, player, "ziqiao__slash")
    give(room, player, "ziqiao__slash")
    lu.assertTrue(type(reply(player, "PlayCard", {}).card) == "number")
    local cheap = give(room, player, "ziqiao__lightning")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, skill)
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(slash.id), Card.PlayerHand)
    lu.assertEquals(player:getMark("ziqiao_lujiang_shangjia_slash_bonus-phase"), 1)
  end)
end

function Testziqiao_robot_ai:testGuoseClearsTheValuableJudgmentFromLegalCandidates()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    local skill = "ziqiao__skill_wu006_1"
    room:handleAddLoseSkills(player, skill, nil, false, true)
    local cost = give(room, player, "ziqiao__lightning", 5, Card.Diamond)
    local indulgence = give(room, ally, "ziqiao__indulgence")
    local lightning = give(room, ally, "ziqiao__lightning")
    room:moveCardTo(indulgence, Card.PlayerJudge, ally, fk.ReasonPut)
    room:moveCardTo(lightning, Card.PlayerJudge, ally, fk.ReasonPut)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, skill)
    lu.assertEquals(action.card.subcards, { cost.id })
    lu.assertEquals(action.targets, { ally.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(indulgence.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(lightning.id), Card.PlayerJudge)
  end)
end

function Testziqiao_robot_ai:testPearlUsesTheSameReplacementStrategyAsZhiheng()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local pearl = give(room, player, "ziqiao__luminous_pearl")
    room:moveCardTo(pearl, Card.PlayerEquip, player, fk.ReasonPut)
    local cheap = give(room, player, "ziqiao__lightning")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__luminous_pearl_skill")
    lu.assertEquals(action.card.subcards, { cheap.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(pearl.id), Card.PlayerEquip)
  end)
end

function Testziqiao_robot_ai:testChuliPrefersVisibleArmorAndDoesNotSelectAnAlly()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_qun001_2", nil, false, true)
    for index = 4, #room.players do room:setPlayerProperty(room.players[index], "kingdom", "unknown") end
    local allyCard = give(room, ally, "ziqiao__jink")
    local cost = give(room, player, "ziqiao__lightning")
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_qun001_2")
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(armor.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(allyCard.id), Card.PlayerHand)
  end)
end

function Testziqiao_robot_ai:testDamageReactionsPriceDelayedCardIncomeWhenItCanResolve()
  scenario(function(room, player, enemy)
    local ai = player.ai
    room:setPlayerProperty(player, "maxHp", 4)
    room:setPlayerProperty(player, "hp", 3)
    room:setPlayerProperty(player, "shield", 0)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei023_1", nil, false, true)
    room.current = enemy
    room:setPlayerProperty(enemy, "phase", Player.Discard)
    lu.assertTrue(Reactions.benefit(ai, player, enemy, 1) >= Income.unknown(ai, player))
    room:setPlayerProperty(enemy, "phase", Player.Finish)
    lu.assertEquals(Reactions.benefit(ai, player, enemy, 1), 0)
    room:handleAddLoseSkills(player, "ziqiao__skill_jin010_1", nil, false, true)
    lu.assertEquals(Reactions.benefit(ai, player, enemy, 1), 0.5 * Income.unknown(ai, player))
    room:setPlayerProperty(player, "shield", 1)
    lu.assertEquals(Reactions.benefit(ai, player, enemy, 1), 0)
  end)
end

function Testziqiao_robot_ai:testYijiAcceptsSingleSlashAndGivesBothCardsToBestAlly()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    player.ai.personalityAxes = { cooperation = 1 }
    room:setPlayerProperty(player, "hp", 4)
    room:setPlayerProperty(player, "shield", 0)
    room:handleAddLoseSkills(ally, "ziqiao__skill_shu003_1", nil, false, true)
    local jink = give(room, player, "ziqiao__jink")
    local function slash()
      room:useCard { from = enemy, tos = { player }, card = Fk:cloneCard("ziqiao__slash"), extraUse = true }
    end
    slash()
    lu.assertEquals(player.hp, 4)
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)

    room:obtainCard(player, jink, true)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei006_2", nil, false, true)
    local before = ally:getHandcardNum()
    lu.assertEquals(Reactions.benefit(player.ai, player, enemy, 1), 2 * Income.unknown(player.ai, ally))
    slash()
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(room:getCardArea(jink.id), Card.PlayerHand)
    lu.assertEquals(ally:getHandcardNum(), before + 2)
  end)
end

function Testziqiao_robot_ai:testJianxiongValuesTheBetterOfTheDamageCardAndUnknownDraw()
  scenario(function(room, player, enemy)
    local ai = player.ai
    room:handleAddLoseSkills(player, "ziqiao__skill_wei001_1", nil, false, true)
    local physical = room:printCard("ziqiao__nullification")
    room:moveCardTo(physical, Card.Processing, nil, fk.ReasonPut)
    lu.assertEquals(Reactions.benefit(ai, player, enemy, 1, physical), Cost.gainValue(ai, player, physical))
    room:moveCardTo(physical, Card.DiscardPile, nil, fk.ReasonPut)
    lu.assertEquals(Reactions.benefit(ai, player, enemy, 1, physical), Income.unknown(ai, player))
    lu.assertEquals(Reactions.benefit(ai, player, enemy, 1, Fk:cloneCard("ziqiao__slash")), Income.unknown(ai, player))
  end)
end

function Testziqiao_robot_ai:testYijiObtainsBothCardsFromTheActualDamageTrigger()
  scenario(function(room, player, enemy, ally)
    ally.serverplayer:setState(fk.Player_Robot)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 4)
    room:setPlayerProperty(player, "shield", 0)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei006_2", nil, false, true)
    local before = ally:getHandcardNum()
    room:damage { from = enemy, to = player, damage = 1 }
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(player:getHandcardNum(), 2)
    lu.assertEquals(ally:getHandcardNum(), before)
  end)
end

function Testziqiao_robot_ai:testTianmingTradesCheapCardsAndKeepsItsLastDefense()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 4)
    room:handleAddLoseSkills(player, "ziqiao__skill_han001_1", nil, false, true)
    local peach = give(room, player, "ziqiao__peach")
    local jink = give(room, player, "ziqiao__jink")
    local attack = Fk:cloneCard("ziqiao__slash")
    room:useCard { from = enemy, tos = { player }, card = attack }
    lu.assertEquals(player:getHandcardNum(), 1)
    lu.assertEquals(room:getCardArea(peach.id), Card.PlayerHand)
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)

    room:throwCard(peach.id, "test", player, player)
    local first = give(room, player, "ziqiao__lightning")
    local second = give(room, player, "ziqiao__lure_tiger")
    room:useCard { from = enemy, tos = { player }, card = attack }
    lu.assertEquals(room:getCardArea(first.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(second.id), Card.DiscardPile)
    lu.assertEquals(player:usedSkillTimes("ziqiao__skill_han001_1", Player.HistoryGame), 1)
  end)
end

function Testziqiao_robot_ai:testDarkArmorAvoidsLosingSoleTargetAndWastingExtraTarget()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu016_1", nil, false, true)
    local neighbor = room.players[#room.players]
    room:setPlayerProperty(neighbor, "kingdom", "shu")
    for _, p in ipairs({enemy, neighbor}) do
      p:throwAllCards("he")
      room:setPlayerProperty(p, "hp", 3)
    end
    local armor = give(room, enemy, "ziqiao__dark_armor")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    local function slash(first)
      local use = { from = player, tos = { first }, card = Fk:cloneCard("ziqiao__slash") }
      room:useCard(use)
      lu.assertEquals(#use.tos, 1)
      lu.assertEquals(first.hp, 2)
    end
    slash(enemy)
    slash(neighbor)
    local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
    local function gain(name, suit, first, extra)
      local use = {from = player, tos = {first}, card = Fk:cloneCard(name, suit, 3)}
      return cards.extraTarget(player.ai, use, extra, function(p) return p == enemy and 6 or 4 end)
    end
    local use = {from = player, tos = {enemy}, card = Fk:cloneCard("ziqiao__duel")}
    lu.assertEquals(cards.extraTarget(player.ai, use, neighbor, function(p) return p == enemy and 2 or 6 end), 4)
    lu.assertNil(gain("ziqiao__duel", Card.Heart, enemy, neighbor))
    lu.assertNil(gain("ziqiao__dismantlement", Card.Club, neighbor, enemy))
    lu.assertEquals(gain("ziqiao__dismantlement", Card.Heart, enemy, neighbor), 4)
  end)
end

function Testziqiao_robot_ai:testDuanbingAddsOnlyAKnownEnemy()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu016_1", nil, false, true)
    local neighbor = room.players[#room.players]
    room:setPlayerProperty(neighbor, "kingdom", "wei")
    room:setPlayerProperty(ally, "kingdom", "wei")
    local function attack()
      local slash = Fk:cloneCard("ziqiao__slash")
      local use = { from = player, tos = { enemy }, card = slash }
      room:useCard(use)
      return table.map(use.tos, Util.IdMapper)
    end
    lu.assertEquals(attack(), { enemy.id })
    room:setPlayerProperty(neighbor, "kingdom", "shu")
    lu.assertEquals(attack(), { enemy.id, neighbor.id })
  end)
end

function Testziqiao_robot_ai:testKanpoProtectsAnAllyWithACheapBlackCard()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu011_3", nil, false, true)
    room:setPlayerProperty(ally, "hp", 3)
    room:setPlayerProperty(ally, "shield", 0)
    local cheap = give(room, player, "ziqiao__lightning", 6, Card.Club)
    local peach = give(room, player, "ziqiao__peach", 3, Card.Spade)
    room:useCard { from = enemy, tos = { ally }, card = Fk:cloneCard("ziqiao__duel") }
    lu.assertEquals(ally.hp, 3)
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(peach.id), Card.PlayerHand)
  end)
end

function Testziqiao_robot_ai:testLianhuanUsesAnAllyTargetThenRecastsWhenThereIsNone()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu010_1", nil, false, true)
    ally:setChainState(true)
    local first = give(room, player, "ziqiao__lightning", 6, Card.Club)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_shu010_1")
    lu.assertEquals(action.targets, { ally.id })
    room:handleUseCardReply(player, action)
    lu.assertFalse(ally.chained)
    lu.assertEquals(room:getCardArea(first.id), Card.DiscardPile)

    local second = give(room, player, "ziqiao__lightning", 5, Card.Club)
    action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_shu010_1_recast")
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(second.id), Card.DiscardPile)
    lu.assertEquals(player:getHandcardNum(), 1)
  end)
end

function Testziqiao_robot_ai:testRendeGivesToAnAllyThenUsesVirtualPeach()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(player, "maxHp", 4)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu001_1", nil, false, true)
    local first = give(room, player, "ziqiao__lightning")
    local second = give(room, player, "ziqiao__lure_tiger")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_shu001_1")
    lu.assertEquals(action.targets, { ally.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardOwner(first.id).id, ally.id)
    lu.assertEquals(room:getCardOwner(second.id).id, ally.id)
    lu.assertEquals(player.hp, 2)
  end)
end

function Testziqiao_robot_ai:testBeishiAnswersAnEnemyHeavySlashButRetainsHealthAgainstOneDamage()
  scenario(function(room, player, enemy)
    for _, actor in ipairs({ player, enemy }) do
      actor.serverplayer:setState(fk.Player_Robot)
      room:setPlayerProperty(actor, "hp", 4)
      room:setPlayerProperty(actor, "shield", 0)
    end
    local hand = enemy:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", enemy, enemy) end
    room:handleAddLoseSkills(player, "ziqiao__skill_jin004_2", nil, false, true)
    give(room, player, "ziqiao__slash")
    give(room, player, "ziqiao__slash")
    local function attack(bonus)
      room:useCard { from = enemy, tos = { player }, card = Fk:cloneCard("ziqiao__slash"), additionalDamage = bonus }
    end
    attack(0)
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(player:getHandcardNum(), 2)
    attack(1)
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(enemy.hp, 3)
    lu.assertEquals(player:getHandcardNum(), 0)
  end)
end

function Testziqiao_robot_ai:testTiaoxinOnlyStripsTheEnemyWithAnEmptyHand()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu012_1", nil, false, true)
    local hand = enemy:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", enemy, enemy) end
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    local weapon = give(room, enemy, "ziqiao__crossbow")
    room:moveCardTo(weapon, Card.PlayerEquip, enemy, fk.ReasonPut)
    local friendArmor = give(room, ally, "ziqiao__eight_diagram")
    room:moveCardTo(friendArmor, Card.PlayerEquip, ally, fk.ReasonPut)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_shu012_1")
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(armor.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(friendArmor.id), Card.PlayerEquip)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
    lu.assertEquals(room:getCardArea(weapon.id), Card.PlayerEquip)
  end)
end

function Testziqiao_robot_ai:testThreatenEmperorWaitsForALegalPaymentAndForOtherPlays()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    for index = 3, #room.players do room:setPlayerProperty(room.players[index], "kingdom", player.kingdom) end
    local emperor = give(room, player, "ziqiao__threaten_emperor")
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
    give(room, player, "ziqiao__lightning")
    local draw = give(room, player, "ziqiao__foresight")
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, draw.id)
    room:throwCard(draw.id, "test", player, player)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, emperor.id)
  end)
end

function Testziqiao_robot_ai:testFiveElementsFanChoosesFireAgainstVine()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy, "ziqiao__vine")
    room:setPlayerProperty(alternative, "kingdom", "unknown")
    room:setPlayerProperty(enemy, "hp", 4)
    local fan = give(room, player, "ziqiao__five_elements_fan")
    room:moveCardTo(fan, Card.PlayerEquip, player, fk.ReasonPut)
    local material = give(room, player, "ziqiao__thunder__slash")
    local boosted = give(room, player, "ziqiao__fire__slash")
    Adaptation.setCardEntries(boosted, { { condition = "canqu", effect = "damage" } })
    room:setPlayerProperty(player, "hp", 1)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, boosted.id)
    room:throwCard(boosted.id, "test", player, player)

    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__five_elements_fan_skill")
    lu.assertEquals(action.card.subcards, { material.id })
    lu.assertEquals(action.interaction_data, "ziqiao__fire__slash")
    lu.assertEquals(action.targets, { enemy.id })
    enemy.serverplayer:setState(fk.Player_Robot)
    room:handleUseCardReply(player, action)
    lu.assertEquals(enemy.hp, 2)
  end)
end

function Testziqiao_robot_ai:testBreastplateCanBePlacedInAWeakenedAllysEmptySlot()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(ally, "hp", 1)
    local armor = give(room, player, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, player, fk.ReasonPut)
    local mirror = give(room, player, "ziqiao__breastplate")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, mirror.id)
    lu.assertEquals(action.special_skill, "ziqiao__breastplate_place")
    lu.assertEquals(action.targets, { ally.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardOwner(mirror.id).id, ally.id)
    lu.assertEquals(room:getCardArea(mirror.id), Card.PlayerEquip)
  end)
end

function Testziqiao_robot_ai:testGuzhengReturnsLowValueAndKeepsRemainingCards()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu015a_2", nil, false, true)
    local cheap = give(room, enemy, "ziqiao__lightning")
    local good = give(room, enemy, "ziqiao__peach")
    local defense = give(room, enemy, "ziqiao__jink")
    room:throwCard({ good.id, cheap.id, defense.id }, "test", enemy, enemy)
    lu.assertEquals(room:getCardOwner(cheap.id).id, enemy.id)
    lu.assertEquals(room:getCardOwner(good.id).id, player.id)
    lu.assertEquals(room:getCardOwner(defense.id).id, player.id)
  end)
end

function Testziqiao_robot_ai:testJibingPrefersSafeOrLargeDrawBonuses()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(room.players[5], "kingdom", ally.kingdom)
    room:handleAddLoseSkills(player, "ziqiao__skill_han018_1", nil, false, true)
    local function drawCount(hp)
      room:setPlayerProperty(player, "hp", hp)
      local draw = { n = 2 }
      room.logic:trigger(fk.DrawNCards, player, draw)
      return draw.n
    end
    lu.assertEquals(drawCount(1), 2)
    lu.assertEquals(drawCount(3), 5)
  end)
end

function Testziqiao_robot_ai:testPackJieyuanProtectsAgainstLethalDamageWithARealDialog()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(player, "shield", 0)
    room:setPlayerProperty(enemy, "hp", 4)
    room:handleAddLoseSkills(player, "ziqiao__skill_han024_1", nil, false, true)
    local red = give(room, player, "ziqiao__lightning", 3, Card.Heart)
    local peach = give(room, player, "ziqiao__peach", 4, Card.Heart)
    room:damage { from = enemy, to = player, damage = 1 }
    lu.assertEquals(player.hp, 1)
    lu.assertEquals(room:getCardArea(red.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(peach.id), Card.PlayerHand)
  end)
end

function Testziqiao_robot_ai:testPackXuanhuDrawsForTheAllyWhoWillAlsoRecover()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(ally, "hp", 1)
    room:setPlayerProperty(ally, "maxHp", 4)
    local hand = ally:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", ally, ally) end
    room:handleAddLoseSkills(player, "ziqiao__skill_han021_2", nil, false, true)
    local red = give(room, player, "ziqiao__lightning", 3, Card.Heart)
    room:throwCard(red.id, "test", player, player)
    room.logic:trigger(fk.TurnEnd, player, {})
    lu.assertEquals(ally:getHandcardNum(), 1)
    lu.assertEquals(ally.hp, 2)
  end)
end

function Testziqiao_robot_ai:testPackShouxiStopsARealEnemyEquipmentTransfer()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    local equipment = give(room, ally, "ziqiao__eight_diagram", 2, Card.Heart)
    room:moveCardTo(equipment, Card.PlayerEquip, ally, fk.ReasonPut)
    room:handleAddLoseSkills(player, "ziqiao__skill_han021_1", nil, false, true)
    local cost = give(room, player, "ziqiao__lightning", 5, Card.Heart)
    room:obtainCard(enemy, equipment, true, fk.ReasonPrey, enemy, "test")
    lu.assertEquals(room:getCardArea(equipment.id), Card.PlayerEquip)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testPackKeshouConsumesTwoCheapCardsToUseJink()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 2)
    room:setPlayerProperty(player, "shield", 0)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu019_2", nil, false, true)
    local first = give(room, player, "ziqiao__lightning")
    local second = give(room, player, "ziqiao__lure_tiger")
    room:useCard { from = enemy, tos = { player }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(player.hp, 2)
    lu.assertEquals(room:getCardArea(first.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(second.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testPackSanyaoSelectsAnEnemyAndPaysTheCheapCard()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(enemy, "maxHp", 7)
    room:setPlayerProperty(enemy, "hp", 7)
    room:setPlayerProperty(enemy, "shield", 0)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu022_1", nil, false, true)
    local cost = give(room, player, "ziqiao__lightning")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_shu022_1")
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(enemy.hp, 6)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testPackGanluMovesEnemyArmorToAnEmptyAlly()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "maxHp", 4)
    room:setPlayerProperty(player, "hp", 3)
    room:setPlayerProperty(ally, "hp", 1)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu024_2", nil, false, true)
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_wu024_2")
    lu.assertEquals(action.targets, { enemy.id, ally.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardOwner(armor.id).id, ally.id)
  end)
end

function Testziqiao_robot_ai:testBuchenMijiaoMakesAnEnemyDiscardWithoutHealingThem()
  scenario(function(room, player, enemy)
    local skill = "ziqiao__skill_qunwei048_1"
    player.serverplayer:setState(fk.Player_Robot)
    skillTest.installDualGenerals(room, player, {
      main = "ziqiao_heg__qunwei048", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    for _, actor in ipairs(room.players) do
      if actor ~= player then room:setPlayerProperty(actor, "kingdom", "unknown") end
      local hand = actor:getCardIds("h")
      if #hand > 0 then room:throwCard(hand, "test", actor, actor) end
    end
    room:setPlayerProperty(enemy, "kingdom", "shu")
    room:setPlayerProperty(enemy, "hp", enemy.maxHp - 1)
    local hp = enemy.hp
    give(room, player, "ziqiao__jink")
    give(room, enemy, "ziqiao__slash")
    give(room, enemy, "ziqiao__jink")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, skill)
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryPhase), 1)
    lu.assertEquals(enemy:getHandcardNum(), 1)
    lu.assertEquals(enemy.hp, hp)
  end)
end

function Testziqiao_robot_ai:testBuchenWunanPaysOnceWhenItDeniesAnActualJink()
  scenario(function(room, player, enemy)
    local skill = "ziqiao__retinue_skill_wunan_jun"
    local instances = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
    player.serverplayer:setState(fk.Player_Robot)
    enemy.serverplayer:setState(fk.Player_Robot)
    for _, position in ipairs({ "main", "deputy" }) do
      instances.grant(player, { general = "ziqiao_heg__retinue_wunan_jun", skill = skill, position = position })
    end
    for _, actor in ipairs(room.players) do
      local hand = actor:getCardIds("h")
      if #hand > 0 then room:throwCard(hand, "test", actor, actor) end
    end
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    local jink = give(room, enemy, "ziqiao__jink")
    for _ = 1, 9 do give(room, enemy, "ziqiao__jink") end
    local costs = { give(room, player, "ziqiao__lightning").id, give(room, player, "ziqiao__lightning").id,
      give(room, player, "ziqiao__lightning").id, give(room, player, "ziqiao__lightning").id }
    local slash = give(room, player, "ziqiao__slash")
    local discardCount = 0
    skillTest.withSkillRequests(room, skill, {
      askToDiscard = function(self, who, params, original)
        local ids = original(self, who, params)
        discardCount = discardCount + #ids
        return ids
      end,
    }, function() room:useCard { from = player, tos = { enemy }, card = slash } end)
    lu.assertEquals(discardCount, 2)
    lu.assertEquals(#table.filter(costs, function(id) return room:getCardOwner(id) == player end), 2)
    lu.assertEquals(enemy.hp, 1)
    lu.assertEquals(room:getCardOwner(jink.id).id, enemy.id)
  end)
end

function Testziqiao_robot_ai:testBuchenHuilanLetsTheUnchainedAllyChooseAnEnemy()
  scenario(function(room, player, enemy, ally)
    local skill = "ziqiao__skill_wujin080_2"
    player.serverplayer:setState(fk.Player_Robot)
    ally.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, skill, nil, false, true)
    for _, actor in ipairs(room.players) do
      local hand = actor:getCardIds("h")
      if #hand > 0 then room:throwCard(hand, "test", actor, actor) end
      if actor ~= player and actor ~= ally and actor ~= enemy then room:setPlayerProperty(actor, "kingdom", "unknown") end
    end
    room:setPlayerProperty(enemy, "hp", 3)
    room:setPlayerProperty(enemy, "shield", 0)
    ally:setChainState(true)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, skill)
    lu.assertEquals(action.targets, { ally.id })
    local chosen
    skillTest.withSkillRequests(room, "virtual_viewas", {
      askToUseActiveSkill = function(self, who, params, original)
        local ok, result = original(self, who, params)
        if who == ally and params.extra_data.skillName == skill then chosen = result and table.map(result.targets, Util.IdMapper) end
        return ok, result
      end,
    }, function() room:handleUseCardReply(player, action) end)
    lu.assertEquals(chosen, { enemy.id })
    lu.assertFalse(ally.chained)
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 1)
  end)
end

function Testziqiao_robot_ai:testBuchenLoyaltyUsesALegalFactionWithPublicAllies()
  scenario(function(room, player, _, ally)
    local Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
    local fixture = __dofile("../../../tests/support/ascension_content.lua")
    player.serverplayer:setState(fk.Player_Robot)
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun", "han", "jin" })
    fixture.setupHidden(room, player, "ziqiao_heg__am_wei077", "ziqiao_test__wei_2", "wei")
    room:setPlayerProperty(ally, "kingdom", "wei")
    lu.assertEquals(#Ascension.wild_candidates(room, player), 1)
    Ascension.on_preparation(room, player)
    lu.assertEquals(player.general, "ziqiao_heg__wei077")
    lu.assertEquals(player.kingdom, "wei")
    lu.assertEquals(player:getMark(Ascension.WILD_ASCENDED_MARK), 1)
  end)
end

function Testziqiao_robot_ai:testPackQiceTurnsOneCheapCardIntoForesight()
  scenario(function(room, player)
    keepPublicOpponents(room, player) -- No legal target for Befriend Attacking.
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei020_1", nil, false, true)
    local cost = give(room, player, "ziqiao__lightning")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_wei020_1")
    lu.assertEquals(action.interaction_data, "ziqiao__foresight")
    room:handleUseCardReply(player, action)
    lu.assertEquals(player:getHandcardNum(), 2)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testPackJueyanUsesTheDelayedTrickAndAssignsDrawPoints()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    skillTest.installDualGenerals(room, player, { main = "ziqiao_heg__wu019", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    room:setPlayerProperty(player, "hp", 3)
    local delay = give(room, player, "ziqiao__indulgence")
    room:moveCardTo(delay, Card.PlayerJudge, player, fk.ReasonPut)
    local jink = give(room, player, "ziqiao__jink")
    local drawMark
    local turn = GameEvent.Turn:create(TurnData:new(player, "game_rule", { Player.Start, Player.Draw, Player.Play }))
    function turn:main()
      room:setPlayerProperty(player, "phase", Player.Start)
      room.logic:trigger(fk.EventPhaseStart, player, {})
      drawMark = player:getMark(Quan.JUEYAN_DRAW_MARK)
    end
    turn:exec()
    lu.assertEquals(room:getCardArea(delay.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
    lu.assertEquals(player.hp, 3)
    lu.assertEquals(drawMark, 3)
  end)
end

function Testziqiao_robot_ai:testPackHuibianUsesAnAllyShieldAndHealsAnotherAlly()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "maxHp", 4)
    room:setPlayerProperty(player, "hp", 2)
    room:setPlayerProperty(player, "shield", 0)
    room:setPlayerProperty(ally, "hp", 3)
    room:setPlayerProperty(ally, "shield", 1)
    room:handleAddLoseSkills(player, WeiLord.HUIBIAN, nil, false, true)
    local hand = ally:getHandcardNum()
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, WeiLord.HUIBIAN)
    lu.assertEquals(action.targets, { ally.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(ally.hp, 3)
    lu.assertEquals(ally.shield, 0)
    lu.assertEquals(ally:getHandcardNum(), hand + 2)
    lu.assertEquals(player.hp, 3)
    room:setPlayerProperty(ally, "shield", 1)
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
  end)
end

function Testziqiao_robot_ai:testPackDiaoduReclaimsItsWeaponForReuse()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local weapon = give(room, player, "ziqiao__crossbow")
    room:moveCardTo(weapon, Card.PlayerEquip, player, fk.ReasonPut)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu022_1", nil, false, true)
    local action
    local turn = GameEvent.Turn:create(TurnData:new(player, "game_rule", { Player.Start, Player.Play }))
    function turn:main()
      room:setPlayerProperty(player, "phase", Player.Start)
      room.logic:trigger(fk.EventPhaseStart, player, {})
      room:setPlayerProperty(player, "phase", Player.Play)
      action = Request:new(player, "PlayCard"):getResult(player)
    end
    turn:exec()
    lu.assertEquals(room:getCardArea(weapon.id), Card.PlayerHand)
    lu.assertEquals(action.card, weapon.id)
  end)
end

function Testziqiao_robot_ai:testPackJubaoDoesNotTakeItsOwnPearlWhenItCanReclaimAWeapon()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local pearl = give(room, player, WuLord.PEARL)
    local weapon = give(room, player, "ziqiao__crossbow")
    room:moveCardTo(pearl, Card.PlayerEquip, player, fk.ReasonPut)
    room:moveCardTo(weapon, Card.PlayerEquip, player, fk.ReasonPut)
    room:handleAddLoseSkills(player, WuLord.JUBAO, nil, false, true)
    room:setPlayerProperty(player, "phase", Player.Finish)
    room.logic:trigger(fk.EventPhaseStart, player, {})
    lu.assertEquals(room:getCardArea(weapon.id), Card.PlayerHand)
    lu.assertEquals(room:getCardArea(pearl.id), Card.PlayerEquip)
  end)
end

function Testziqiao_robot_ai:testShiPindiUsesCheapCostAndHelpsAnAllyThroughNativeChoice()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    for _, other in ipairs(room:getPresentPlayers()) do
      if player.ai:isEnemy(other) then room:throwCard(other:getCardIds("h"), "test", other, other) end
    end
    room:handleAddLoseSkills(player, "ziqiao__skill_wei035_1", nil, false, true)
    local spare = give(room, player, "ziqiao__lightning")
    local peach = give(room, player, "ziqiao__peach")
    give(room, ally, "ziqiao__jink")
    local n = ally:getHandcardNum()
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_wei035_1")
    lu.assertEquals(action.card.subcards, { spare.id })
    lu.assertEquals(action.targets, { ally.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(ally:getHandcardNum(), n + 1)
    lu.assertTrue(table.contains(player:getCardIds("h"), peach.id))
  end)
end

function Testziqiao_robot_ai:testShiBingzhengDrawsForAllyAndNotAnEnemy()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 1)
    give(room, ally, "ziqiao__slash")
    local allyHand, enemyHand = ally:getHandcardNum(), enemy:getHandcardNum()
    room:setPlayerProperty(enemy, "hp", enemyHand)
    room:setPlayerProperty(ally, "hp", allyHand + 1)
    local own = give(room, player, "ziqiao__jink")
    room:handleAddLoseSkills(player, "ziqiao__skill_shu048_1", nil, false, true)
    room.logic:trigger(fk.TurnEnd, player, {})
    lu.assertTrue(ally:getHandcardNum() > allyHand)
    lu.assertEquals(enemy:getHandcardNum(), enemyHand)
    lu.assertTrue(table.contains(player:getCardIds("h"), own.id))
  end)
end

function Testziqiao_robot_ai:testShiPindiSelectsAndResolvesAfterTakingDamage()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 4)
    room:setPlayerProperty(player, "shield", 0)
    for _, other in ipairs(room:getPresentPlayers()) do
      local hand = other:getCardIds("h")
      if #hand > 0 and player.ai:isEnemy(other) then room:throwCard(hand, "test", other, other) end
    end
    room:handleAddLoseSkills(player, "ziqiao__skill_wei035_1", nil, false, true)
    local material = give(room, player, "ziqiao__lightning")
    local hand = ally:getHandcardNum()
    room:damage { from = enemy, to = player, damage = 1 }
    lu.assertEquals(ally:getHandcardNum(), hand + 1)
    lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testShiFaenDrawsOnlyForANativeAllyChainEvent()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei035_2", nil, false, true)
    local allyHand, enemyHand = ally:getHandcardNum(), enemy:getHandcardNum()
    ally:setChainState(true)
    enemy:setChainState(true)
    ally:setChainState(false)
    lu.assertEquals(ally:getHandcardNum(), allyHand + 1)
    lu.assertEquals(enemy:getHandcardNum(), enemyHand)
  end)
end

function Testziqiao_robot_ai:testShiZhuanpengPaysACheapCardToStopAnActualSlash()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(player, "shield", 0)
    room:handleAddLoseSkills(player, "ziqiao__skill_em_han001_2", nil, false, true)
    local cost = give(room, player, "ziqiao__lightning")
    give(room, player, "ziqiao__peach")
    room:useCard { from = enemy, tos = { player }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(player.hp, 1)
    lu.assertIs(room:getCardOwner(cost.id), enemy)
  end)
end

function Testziqiao_robot_ai:testShiEdictContributesOnlyMissingSuitsAndUsesTheMark()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local edict = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han"
    local prefix = {}
    for _, suit in ipairs({ Card.Spade, Card.Club, Card.Heart }) do
      table.insert(prefix, give(room, player, "ziqiao__lightning", 5, suit).id)
    end
    lu.assertTrue(edict.grant(room, player))
    player:addToPile(edict.PILE, prefix, true, edict.BANNER)
    local duplicate = give(room, player, "ziqiao__lightning", 5, Card.Club)
    local missing = give(room, player, "ziqiao__lightning", 5, Card.Diamond)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, edict.BANNER)
    lu.assertEquals(action.card.subcards, { missing.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(#edict.pileSuits(player:getPile(edict.PILE)), 4)
    action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, edict.CONSUME)
    room:handleUseCardReply(player, action)
    lu.assertEquals(edict.count(player), 0)
    lu.assertIs(room:getCardOwner(duplicate.id), player)
    lu.assertEquals(player:getHandcardNum(), 2)
  end)
end

function Testziqiao_robot_ai:testRepeatedRejectedPlayEndsOnlyThisPhase()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    keepPublicOpponents(room, player, enemy)
    local slash = give(room, player, "ziqiao__slash")
    local original, attempts = room.handleUseCardReply, 0
    room.handleUseCardReply = function(self, who, reply, ...)
      if who == player and reply.card == slash.id then
        attempts = attempts + 1
        if attempts > 4 then player:endPlayPhase() end
        return
      end
      return original(self, who, reply, ...)
    end
    for i = 1, 2 do
      GameEvent.Phase:create(PhaseData:new {who = player, phase = Player.Play}):exec()
      lu.assertEquals(attempts, i * 2)
    end
    room.handleUseCardReply = original
  end)
end

function Testziqiao_robot_ai:testZhimanDoesNotRecycleSameSlashAgainstJinxiu()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    enemy.serverplayer:setState(fk.Player_Robot)
    keepPublicOpponents(room, player, enemy)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu022_2", nil, false, true)
    room:moveCardTo(give(room, player, "ziqiao__crossbow"), Card.PlayerEquip, player, fk.ReasonPut)
    room:moveCardTo(give(room, enemy, "ziqiao__jinxiu_zhengpao"), Card.PlayerEquip, enemy, fk.ReasonPut)
    enemy:throwAllCards("h")
    give(room, enemy, "ziqiao__slash", 5, Card.Club)
    local slash = give(room, player, "ziqiao__slash", 6, Card.Spade)
    local hp = enemy.hp
    local requests, makeReply = 0, player.ai.makeReply
    player.ai.makeReply = function(self)
      if self.command == "PlayCard" then
        requests = requests + 1
        if requests > 4 then return "__cancel" end
      end
      return makeReply(self)
    end
    GameEvent.Phase:create(PhaseData:new {who = player, phase = Player.Play}):exec()
    player.ai.makeReply = nil
    lu.assertTrue(requests >= 2 and requests <= 3)
    lu.assertTrue(enemy.hp < hp or not enemy:getEquipments(Card.SubtypeArmor)[1])
    lu.assertNotIs(room:getCardOwner(slash.id), player)
  end)
end

function Testziqiao_robot_ai:testShiEdictPlacementDoesNotStallThePlayPhase()
  scenario(function(room, player, _, holder)
    player.serverplayer:setState(fk.Player_Robot)
    local edict = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han"
    local weapon = give(room, player, "ziqiao__crossbow")
    room:moveCardTo(weapon, Card.PlayerEquip, player, fk.ReasonPut)
    local spare = give(room, player, "ziqiao__lightning", 5, Card.Heart)
    local blade = give(room, player, "ziqiao__blade", 5, Card.Spade)
    lu.assertTrue(edict.grant(room, holder))
    lu.assertEquals(edict.maxPlacementCards(player), 1)

    local ai = player.ai
    local makeReply = ai.makeReply
    local actions, playRequests = {}, 0
    ai.makeReply = function(self)
      if self.command ~= "PlayCard" then return makeReply(self) end
      playRequests = playRequests + 1
      -- Bound the regression: a third request means the phase did not end on the second.
      if playRequests > 2 then return "__cancel" end
      local reply = makeReply(self)
      table.insert(actions, reply)
      return reply
    end
    local ok, err = pcall(function()
      GameEvent.Phase:create(PhaseData:new { who = player, phase = Player.Play }):exec()
    end)
    ai.makeReply = nil
    assert(ok, err)

    lu.assertEquals(playRequests, 2)
    lu.assertEquals(actions[1].card, { skill = edict.BANNER, subcards = { blade.id } })
    lu.assertEquals(actions[2], "__cancel")
    lu.assertEquals(holder:getPile(edict.PILE), { blade.id })
    lu.assertEquals(player:getCardIds("h"), { spare.id })
  end)
end

function Testziqiao_robot_ai:testNuXieweiUsesAnActualJinkWindowAndKeepsThePeach()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    skillTest.installDualGenerals(room, player, { main = "ziqiao_heg__qun139", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(player, "shield", 0)
    local bait = give(room, player, "ziqiao__lightning", 2)
    local peach = give(room, player, "ziqiao__peach")
    room:useCard { from = enemy, tos = { player }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(player.hp, 1)
    lu.assertEquals(player:getPile("ziqiao_nu_er"), { bait.id })
    lu.assertEquals(player:getCardIds("h"), { peach.id })
  end)
end

function Testziqiao_robot_ai:testNuJinuStoresAndAnswersWithTheOriginalStoredCard()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    skillTest.installDualGenerals(room, player, { main = "ziqiao_heg__jin076", deputy = "ziqiao_test__jin_2", kingdom = "jin" })
    room:setPlayerProperty(player, "hp", 3)
    local jink = give(room, player, "ziqiao__jink")
    local spare = give(room, player, "ziqiao__slash")
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Finish })
    lu.assertTrue(table.contains(player:getPile("$ziqiao_nu_jinu"), jink.id))
    lu.assertTrue(table.contains(player:getHandlyIds(), jink.id))
    local hp = player.hp
    room:useCard { from = enemy, tos = { player }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(player.hp, hp)
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
    lu.assertIs(room:getCardOwner(spare.id), player)
  end)
end

function Testziqiao_robot_ai:testNuShizhongAddsAHostileTargetWithDifferentBoardCount()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_jin067_2", nil, false, true)
    local other = room.players[#room.players]
    room:setPlayerProperty(other, "kingdom", "jin")
    room:setPlayerProperty(other, "shield", 0)
    room:setPlayerProperty(enemy, "shield", 0)
    local blade = give(room, player, "ziqiao__spear")
    room:moveCardTo(blade, Card.PlayerEquip, player, fk.ReasonPut)
    local gear = give(room, other, "ziqiao__crossbow")
    room:moveCardTo(gear, Card.PlayerEquip, other, fk.ReasonPut)
    local hp = other.hp
    local allyHp = ally.hp
    room:useCard { from = player, tos = { enemy }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(other.hp, hp - 1)
    lu.assertEquals(ally.hp, allyHp)
    lu.assertEquals(player:getHandcardNum(), 2)
  end)
end

function Testziqiao_robot_ai:testNuGongqiTradesSpareEquipmentForEnemyArmor()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu028_1", nil, false, true)
    local weapon = give(room, player, "ziqiao__crossbow")
    local spare = give(room, player, "ziqiao__spear")
    local armor = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(weapon, Card.PlayerEquip, player, fk.ReasonPut)
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_wu028_1")
    lu.assertEquals(action.card.subcards, { spare.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(armor.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(weapon.id), Card.PlayerEquip)
  end)
end

function Testziqiao_robot_ai:testNuJiefanweiUsesTwoCheapCardsToHealAWeakenedAlly()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__retinue_skill_jiefanwei", nil, false, true)
    room:setPlayerProperty(ally, "hp", 1)
    local a = give(room, player, "ziqiao__lightning")
    local b = give(room, player, "ziqiao__lure_tiger")
    local peach = give(room, player, "ziqiao__peach")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__retinue_skill_jiefanwei")
    lu.assertEquals(action.targets, { ally.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(ally.hp, 2)
    lu.assertEquals(room:getCardArea(a.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(b.id), Card.DiscardPile)
    lu.assertIs(room:getCardOwner(peach.id), player)
  end)
end

function Testziqiao_robot_ai:testNuXianzhenyingPaysForLethalEnemySlashButNotAllyDamage()
  scenario(function(room, player, enemy, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__retinue_skill_xianzhenying", nil, false, true)
    room:setPlayerProperty(ally, "shield", 0)
    local gear = give(room, player, "ziqiao__crossbow")
    room:damage { from = player, to = ally, damage = 1, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertIs(room:getCardOwner(gear.id), player)
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    room:damage { from = player, to = enemy, damage = 1, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(room:getCardArea(gear.id), Card.DiscardPile)
    lu.assertTrue(enemy.hp <= 0 or enemy.dead)
  end)
end

function Testziqiao_robot_ai:testNuCiUsesLegalDrawBranchWithoutChangingGenerals()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local Ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"
    Ci.save(room, player, { "ziqiao_heg__jin076" })
    local main, deputy = player.general, player.deputyGeneral
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, Ci.CONSUME)
    lu.assertEquals(action.interaction_data, { general = "ziqiao_heg__jin076", action = "draw" })
    room:handleUseCardReply(player, action)
    lu.assertEquals(player:getHandcardNum(), 4)
    lu.assertEquals(player.general, main)
    lu.assertEquals(player.deputyGeneral, deputy)
  end)
end

function Testziqiao_robot_ai:testNuSizhenTargetsAnEnemyInTheNativeVirtualSlashRequest()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei034_1", nil, false, true)
    room:setPlayerMark(player, "ziqiao_sizhen-phase", 1)
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    room.logic:trigger(fk.EventPhaseEnd, player, { phase = Player.Play })
    lu.assertEquals(enemy.hp, 1)
  end)
end

function Testziqiao_robot_ai:testNuYuexianDeniesAFullHpEnemysExistingJink()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    enemy.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu036_1", nil, false, true)
    room:setPlayerProperty(enemy, "hp", enemy.maxHp)
    room:setPlayerProperty(enemy, "shield", 0)
    local jink = give(room, enemy, "ziqiao__jink")
    room:useCard { from = player, tos = { enemy }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(enemy.hp, enemy.maxHp - 1)
    lu.assertIs(room:getCardOwner(jink.id), enemy)
  end)
end

function Testziqiao_robot_ai:testNuTijunClearsAnAllyDelayAndReplacesThePhase()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_jin067_1", nil, false, true)
    local delay = give(room, ally, "ziqiao__indulgence")
    room:moveCardTo(delay, Card.PlayerJudge, ally, fk.ReasonPut)
    local change = { phase = Player.Judge }
    room.logic:trigger(fk.EventPhaseChanging, player, change)
    lu.assertEquals(change.phase, Player.Play)
    lu.assertIs(room:getCardOwner(delay.id), player)
    lu.assertEquals(room:getCardArea(delay.id), Card.PlayerJudge)
  end)
end

function Testziqiao_robot_ai:testEquipmentCrossbowReplacesWeaponAndUsesThreeSlashes()
  scenario(function(room, player, enemy)
    local alternative = slashArmorTargets(room, player, enemy)
    room:setPlayerProperty(alternative, "kingdom", "unknown")
    room:setPlayerProperty(enemy, "hp", 5)
    local sword = give(room, player, "ziqiao__qinggang_sword")
    room:moveCardTo(sword, Card.PlayerEquip, player, fk.ReasonPut)
    local crossbow = give(room, player, "ziqiao__crossbow")
    local ids = {}
    for _ = 1, 3 do table.insert(ids, give(room, player, "ziqiao__slash").id) end
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, crossbow.id)
    room:useCard(room:handleUseCardReply(player, action))
    for i = 1, 3 do
      action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertTrue(table.removeOne(ids, action.card))
      lu.assertEquals(action.targets, { enemy.id })
      room:useCard(room:handleUseCardReply(player, action))
      lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), i)
    end
    lu.assertEquals(enemy.hp, 2)
  end)
end

function Testziqiao_robot_ai:testEquipmentCrossbowKeepsTheOnlyWeaponThatCanReach()
  scenario(function(room, player, near, far)
    local alternative = slashArmorTargets(room, player, near)
    room:setPlayerProperty(near, "kingdom", "unknown")
    room:setPlayerProperty(alternative, "kingdom", "unknown")
    room:setPlayerProperty(far, "kingdom", "shu")
    local bow = give(room, player, "ziqiao__kylin_bow")
    room:moveCardTo(bow, Card.PlayerEquip, player, fk.ReasonPut)
    give(room, player, "ziqiao__crossbow")
    local slash = give(room, player, "ziqiao__slash")
    local second = give(room, player, "ziqiao__slash")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertTrue(action.card == slash.id or action.card == second.id)
    lu.assertEquals(action.targets, { far.id })
  end)
end

function Testziqiao_robot_ai:testEquipmentZouyuChoosesAnEnemyAndCanDodgeWithoutCards()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, enemy, player)
    local fan = give(room, enemy, "ziqiao__zouyu_fan")
    room:moveCardTo(fan, Card.PlayerEquip, enemy, fk.ReasonPut)
    room:throwCard(enemy:getCardIds("h"), "test", enemy, enemy)
    enemy.serverplayer:setState(fk.Player_Robot)
    local use = room:askToUseCard(enemy, { pattern = "slash", skill_name = "collateral", cancelable = true })
    lu.assertEquals(use.card.skillName, "ziqiao__zouyu_fan_skill")
    lu.assertTrue(enemy.ai:isEnemy(use.tos[1]))
    lu.assertNil(room:askToUseCard(enemy, { pattern = "jink", skill_name = "slash", cancelable = true }))
    room.logic:trigger(fk.TurnEnd, player, {})
    enemy:setSkillUseHistory("ziqiao__zouyu_fan_skill", 0, Player.HistoryTurn)
    local hp = enemy.hp
    room:useCard { from = player, tos = { enemy }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(enemy.hp, hp)
    lu.assertTrue(require("packages.ziqiao_hanjin.pkg.ziqiao_cards.skills.zouyu_fan").hasPendingLoss(enemy))
  end)
end

function Testziqiao_robot_ai:testEquipmentZouyuUsesCheapJinkThenFanThenRemainingJink()
  scenario(function(room, player, enemy)
    local fan = give(room, enemy, "ziqiao__zouyu_fan")
    room:moveCardTo(fan, Card.PlayerEquip, enemy, fk.ReasonPut)
    room:throwCard(enemy:getCardIds("h"), "test", enemy, enemy)
    enemy.serverplayer:setState(fk.Player_Robot)
    local first = give(room, enemy, "ziqiao__jink")
    local second = give(room, enemy, "ziqiao__jink")
    local function respond()
      local response = room:askToResponse(enemy, { pattern = "jink", skill_name = "archery_attack", cancelable = true })
      assert(response)
      room:responseCard(response)
      return response.card
    end
    local cheap = respond()
    lu.assertTrue(cheap.id == first.id or cheap.id == second.id)
    lu.assertEquals(respond().skillName, "ziqiao__zouyu_fan_skill")
    lu.assertEquals(respond().id, cheap.id == first.id and second.id or first.id)
  end)
end

function Testziqiao_robot_ai:testEquipmentZouyuUsesCheapSlashBeforeFanInTargetedRequest()
  scenario(function(room, player, enemy)
    keepPublicOpponents(room, enemy, player)
    room:setPlayerProperty(player, "hp", 5)
    local fan = give(room, enemy, "ziqiao__zouyu_fan")
    room:moveCardTo(fan, Card.PlayerEquip, enemy, fk.ReasonPut)
    room:throwCard(enemy:getCardIds("h"), "test", enemy, enemy)
    enemy.serverplayer:setState(fk.Player_Robot)
    local first = give(room, enemy, "ziqiao__slash")
    local second = give(room, enemy, "ziqiao__slash")
    local function attack()
      local use = room:askToUseCard(enemy, {
        pattern = "slash", skill_name = "collateral", cancelable = true,
        extra_data = { exclusive_targets = { player.id }, bypass_distances = true },
      })
      assert(use)
      lu.assertEquals(#use.tos, 1)
      lu.assertIs(use.tos[1], player)
      room:useCard(use)
      return use.card
    end
    local cheap = attack()
    lu.assertTrue(cheap.id == first.id or cheap.id == second.id)
    lu.assertEquals(attack().skillName, "ziqiao__zouyu_fan_skill")
    lu.assertEquals(attack().id, cheap.id == first.id and second.id or first.id)
  end)
end

function Testziqiao_robot_ai:testEquipmentCardValuesCountBattleRoyalPeachAsBothSlashAndJink()
  scenario(function(room, player)
    local slash = give(room, player, "ziqiao__slash")
    local jink = give(room, player, "ziqiao__jink")
    local peach = give(room, player, "ziqiao__peach")
    local ai = player.ai
    lu.assertEquals(Cost.value(ai, slash.id), 4)
    lu.assertEquals(Cost.value(ai, jink.id), 6)
    BattleRoyal.enter(room)
    lu.assertEquals(Cost.value(ai, slash.id), Health.damage(ai, 2 / Health.pointsPerHp))
    lu.assertEquals(Cost.value(ai, jink.id), 5)
    lu.assertEquals(Cost.value(ai, peach.id), 5.5)
  end)
end

function Testziqiao_robot_ai:testEquipmentCardValuesChooseBestUseAndAddFlexibilityOnce()
  scenario(function(room, player)
    local foresight = give(room, player, "ziqiao__foresight", 5, Card.Heart)
    local slash = give(room, player, "ziqiao__slash", 5, Card.Club)
    local jink = give(room, player, "ziqiao__jink", 5, Card.Heart)
    local black = give(room, player, "ziqiao__lightning", 5, Card.Spade)
    local ai = player.ai
    local native = Cost.value(ai, foresight.id)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu002_1|ziqiao__skill_wei007_1", nil, false, true)
    lu.assertEquals(Cost.value(ai, foresight.id), native + 0.5)
    lu.assertEquals(Cost.value(ai, slash.id), 3.5)
    lu.assertEquals(Cost.value(ai, jink.id), 3.5)
    lu.assertEquals(Cost.value(ai, black.id), 3.5)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu005_1", nil, false, true)
    lu.assertEquals(Cost.value(ai, jink.id), 3.5)
  end)
end

function Testziqiao_robot_ai:testEquipmentOxStoresSurplusCardThroughPlayCard()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    local ox = give(room, player, "ziqiao__wooden_ox")
    room:moveCardTo(ox, Card.PlayerEquip, player, fk.ReasonPut)
    room:setPlayerProperty(player, "hp", 1)
    local cheap = give(room, player, "ziqiao__lightning")
    give(room, player, "ziqiao__jink")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__wooden_ox_skill")
    lu.assertEquals(action.card.subcards, { cheap.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(player:getPile("$sa_carriage"), { cheap.id })
  end)
end

function Testziqiao_robot_ai:testEquipmentBloodSeaPaysWithCheapSpadeAndUsesWine()
  scenario(function(room, player, enemy)
    slashArmorTargets(room, player, enemy)
    room:setPlayerProperty(enemy, "hp", 4)
    local cup = give(room, player, "ziqiao__xuehai_mowangzun")
    room:moveCardTo(cup, Card.PlayerEquip, player, fk.ReasonPut)
    local material = give(room, player, "ziqiao__lightning", 5, Card.Spade)
    give(room, player, "ziqiao__slash")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__xuehai_mowangzun_skill")
    room:handleUseCardReply(player, action)
    lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
    lu.assertEquals(player.drank, 1)
  end)
end

local function saveWithEquippedSpade(selfResponse)
  scenario(function(room, owner, _, ally)
    local helper = selfResponse and owner or ally
    owner.serverplayer:setState(fk.Player_Robot)
    ally.serverplayer:setState(fk.Player_Robot)
    room:throwCard(ally:getCardIds("h"), "test", ally, ally)
    local pot = give(room, owner, "ziqiao__xuehai_mowangzun", 2, Card.Club)
    local spade = give(room, helper, "ziqiao__chixiao_sword", 6, Card.Spade)
    room:moveCardTo(pot, Card.PlayerEquip, owner, fk.ReasonPut)
    room:moveCardTo(spade, Card.PlayerEquip, helper, fk.ReasonPut)
    owner:addCardUseHistory("analeptic", 1)
    room:setPlayerProperty(owner, "hp", 0)
    room:setPlayerProperty(owner, "dying", true)
    local use = room:askToUseCard(owner, {
      skill_name = "peach", pattern = "peach,analeptic", prompt = "#AskForPeachesSelf",
      extra_data = { analepticRecover = true, fix_targets = { owner.id }, bypass_times = true },
    })
    lu.assertNotNil(use)
    lu.assertIs(use.from, owner)
    lu.assertEquals(use.card.trueName, "analeptic")
    room:useCard(use)
    lu.assertEquals(room:getCardArea(spade.id), Card.DiscardPile)
    lu.assertEquals(owner.hp, 1)
  end)
end

function Testziqiao_robot_ai:testBloodSeaSavesWithOwnEquippedSpade()
  saveWithEquippedSpade(true)
end

function Testziqiao_robot_ai:testBloodSeaSavesWithAllysEquippedSpade()
  saveWithEquippedSpade(false)
end

function Testziqiao_robot_ai:testEquipmentChixiaoPaysOnlyWhenItCanStillDodge()
  scenario(function(room, player, enemy)
    local sword = give(room, player, "ziqiao__chixiao_sword")
    room:moveCardTo(sword, Card.PlayerEquip, player, fk.ReasonPut)
    local seal = give(room, player, "ziqiao__jade_seal")
    room:moveCardTo(seal, Card.PlayerEquip, player, fk.ReasonPut)
    lu.assertTrue(Heg.isBigKingdomPlayer(player))
    lu.assertTrue(Heg.isSmallKingdomPlayer(enemy))
    room:throwCard(enemy:getCardIds("h"), "test", enemy, enemy)
    room:setPlayerProperty(enemy, "hp", 1)
    room:setPlayerProperty(enemy, "shield", 0)
    enemy.serverplayer:setState(fk.Player_Robot)
    local gift = give(room, enemy, "ziqiao__lightning", 5, Card.Heart)
    local jink = give(room, enemy, "ziqiao__jink")
    room:useCard { from = player, tos = { enemy }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(enemy.hp, 1)
    lu.assertIs(room:getCardOwner(gift.id), player)
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_ai:testEquipmentZhoujunSharesASpareWithAnEndangeredAlly()
  scenario(function(room, player, _, ally)
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(ally, "hp", 4)
    ally.serverplayer:setState(fk.Player_Robot)
    room:throwCard(ally:getCardIds("h"), "test", ally, ally)
    local first = give(room, ally, "ziqiao__jink")
    local second = give(room, ally, "ziqiao__jink")
    local treasure = give(room, player, "ziqiao__zhoujun_lingbingyin")
    room:moveCardTo(treasure, Card.PlayerEquip, player, fk.ReasonPut)
    local hand = player:getCardIds("h")
    lu.assertEquals(#hand, 1)
    lu.assertTrue(hand[1] == first.id or hand[1] == second.id)
  end)
end

function Testziqiao_robot_ai:testEquipmentShenshouCanBeGivenFromItsSlot()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    local sword = give(room, player, "ziqiao__shenshou_sizhao")
    room:moveCardTo(sword, Card.PlayerEquip, player, fk.ReasonPut)
    room:setPlayerMark(player, "ziqiao_shenshou_active-turn", 0)
    give(room, player, "ziqiao__qinggang_sword")
    local equipped = give(room, enemy, "ziqiao__kylin_bow")
    room:moveCardTo(equipped, Card.PlayerEquip, enemy, fk.ReasonPut)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__alliance")
    lu.assertEquals(action.card.subcards, { sword.id })
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertIs(room:getCardOwner(sword.id), enemy)
  end)
end

function Testziqiao_robot_ai:testBuchenMojunTakesAnEnemiesPublicEquipmentAsATreasure()
  scenario(function(room, lord, target)
    local Banner = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.dongzhuo"
    lord.serverplayer:setState(fk.Player_Robot)
    skillTest.installDualGenerals(room, lord, {
      main = "ziqiao_heg__em_qun006", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    room:setPlayerProperty(target, "hp", 3)
    local armor = give(room, target, "ziqiao__eight_diagram")
    room:moveCardTo(armor, Card.PlayerEquip, target, fk.ReasonPut)
    room:damage { from = lord, to = target, damage = 1, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(lord:getPile(Banner.pile), { armor.id })
    lu.assertEquals(room:getCardOwner(armor.id).id, lord.id)
  end)
end

function Testziqiao_robot_ai:testEquipmentJadeSealInvestigatesAnEnemy()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    for _, target in ipairs(room.players) do
      room:setPlayerProperty(target, "kingdom", target == enemy and "shu" or "wei")
    end
    give(room, enemy, "ziqiao__jink")
    local seal = give(room, player, "ziqiao__jade_seal")
    room:moveCardTo(seal, Card.PlayerEquip, player, fk.ReasonPut)
    local useCard, investigated = room.useCard
    room.useCard = function(self, use)
      if use.card.name == "ziqiao__known_both" then investigated = use.tos[1] end
      return useCard(self, use)
    end
    room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Play })
    room.useCard = useCard
    lu.assertIs(investigated, enemy)
  end)
end

function Testziqiao_robot_ai:testBuchenWeijingUsesFreeJinkOnlyOnceDuringTheRound()
  scenario(function(room, enemy, defender)
    local skill = "ziqiao__skill_weijin069_1"
    defender.serverplayer:setState(fk.Player_Robot)
    skillTest.installDualGenerals(room, defender, {
      main = "ziqiao_heg__weijin069", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    room:setPlayerProperty(enemy, "kingdom", "shu")
    room:setPlayerProperty(defender, "phase", Player.NotActive)
    room:setPlayerProperty(defender, "hp", 3)
    room:setPlayerProperty(defender, "shield", 0)
    local hand = defender:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", defender, defender) end
    local reserve = give(room, defender, "ziqiao__lightning", 3, Card.Spade)
    room:useCard { from = enemy, tos = { defender }, card = give(room, enemy, "ziqiao__slash") }
    lu.assertEquals(defender.hp, 3)
    lu.assertEquals(defender:getMark(skill .. "-round"), 1)
    lu.assertEquals(room:getCardOwner(reserve.id).id, defender.id)
    room:useCard { from = enemy, tos = { defender }, card = give(room, enemy, "ziqiao__slash"), extraUse = true }
    lu.assertEquals(defender.hp, 2)
  end)
end

function Testziqiao_robot_ai:testBuchenAocaiUsesTheLegalCardFromTheNativePrivateRequest()
  scenario(function(room, active, robot)
    local skill = "ziqiao__skill_wu042_1"
    robot.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(robot, skill, nil, false, true)
    room:setPlayerProperty(robot, "phase", Player.NotActive)
    local hand = robot:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", robot, robot) end
    room:setPlayerProperty(active, "shield", 0)
    local hp = active.hp
    local slash = room:printCard("ziqiao__slash", Card.Spade, 8)
    local jink = room:printCard("ziqiao__jink", Card.Heart, 2)
    room:moveCards { ids = { jink.id, slash.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    local use = room:askToUseCard(robot, { pattern = "slash", skill_name = "collateral", cancelable = true,
      extra_data = { exclusive_targets = { active.id }, bypass_times = true } })
    lu.assertNotNil(use)
    lu.assertEquals(use.card.id, slash.id)
    lu.assertEquals(table.map(use.tos, Util.IdMapper), { active.id })
    room:useCard(use)
    lu.assertEquals(active.hp, hp - 1)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(jink.id), Card.DrawPile)
  end)
end

function Testziqiao_robot_ai:testLingjuJieyuanAndWuYanPingjiangRobotDecisions()
  -- 136 灵雎〖竭缘〗：切至底部主动选牌入口后，人机仍能正常增伤与减伤防死
  scenario(function(room, lingju, enemy)
    skillTest.installDualGenerals(room, lingju, {
      main = "ziqiao_heg__han024", deputy = "ziqiao_test__han_2", kingdom = "han", hp = 2,
    })
    lingju.serverplayer:setState(fk.Player_Robot)
    lingju:throwAllCards("he")
    enemy.hp = 3
    local cheapRed = give(room, lingju, "ziqiao__lightning", 5, Card.Heart)
    room:damage { from = lingju, to = enemy, damage = 1, skillName = "test" }
    lu.assertEquals(enemy.hp, 1, "人机灵雎应能弃低价值红牌令对敌伤害+1")
    lu.assertEquals(room:getCardArea(cheapRed.id), Card.DiscardPile)

    lingju.hp = 1
    enemy.hp = 2
    local redEquip = give(room, lingju, "ziqiao__chitu", 5, Card.Heart)
    room:moveCardTo(redEquip, Card.PlayerEquip, lingju, fk.ReasonPut)
    room:damage { from = enemy, to = lingju, damage = 1, skillName = "test" }
    lu.assertEquals(lingju.hp, 1, "人机灵雎濒危时应能弃装备区红牌令所受伤害-1防止伤害")
    lu.assertEquals(room:getCardArea(redEquip.id), Card.DiscardPile)
  end)

  -- 167 吾彦〖屏江〗：同势力队友/自身受致命伤必救、普通伤弃低价值牌防伤、仅剩高价值桃时对非致命1伤合理保留、已横置或无牌不触发、暗置自身救命亮将
  scenario(function(room, wuyan, enemy, ally)
    skillTest.installDualGenerals(room, wuyan, {
      main = "ziqiao_heg__wujin080", deputy = "ziqiao_test__wu_2", kingdom = "wu", hp = 4,
    })
    room:setPlayerProperty(ally, "kingdom", "wu")
    wuyan.serverplayer:setState(fk.Player_Robot)
    wuyan:throwAllCards("he")

    -- 1. 队友受致命伤（hp=1，受到1伤）：即使手里只有【桃】也立即发动〖屏江〗防止伤害，无需进濒死
    ally.hp = 1
    ally:setChainState(false)
    local solePeach = give(room, wuyan, "ziqiao__peach", 3, Card.Heart)
    room:damage { from = enemy, to = ally, damage = 1, skillName = "test" }
    lu.assertEquals(ally.hp, 1, "队友受致命伤时人机吾彦应发动〖屏江〗防止伤害")
    lu.assertTrue(ally.chained)
    lu.assertEquals(room:getCardArea(solePeach.id), Card.DiscardPile)

    -- 2. 队友已横置：无法发动〖屏江〗
    give(room, wuyan, "ziqiao__lightning", 2, Card.Spade)
    ally.hp = 2
    room:damage { from = enemy, to = ally, damage = 1, skillName = "test" }
    lu.assertEquals(ally.hp, 1, "目标已横置时〖屏江〗不应触发")

    -- 3. 队友未横置，受普通 1 点伤害（hp=3）：有低价值牌时发动并防止伤害
    ally:setChainState(false)
    ally.hp = 3
    wuyan:throwAllCards("he")
    local cheap = give(room, wuyan, "ziqiao__lightning", 2, Card.Spade)
    local keepPeach = give(room, wuyan, "ziqiao__peach", 4, Card.Heart)
    room:damage { from = enemy, to = ally, damage = 1, skillName = "test" }
    lu.assertEquals(ally.hp, 3, "有低价值牌时人机吾彦应对普通伤害发动〖屏江〗")
    lu.assertTrue(ally.chained)
    lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
    lu.assertEquals(wuyan:getCardIds("h"), { keepPeach.id }, "应优先弃置低价值牌并保留【桃】")

    -- 4. 队友健康（hp=3）受非致命 1 点伤害且吾彦仅剩高价值【桃】：合理放弃不乱拆【桃】
    ally:setChainState(false)
    room:damage { from = enemy, to = ally, damage = 1, skillName = "test" }
    lu.assertEquals(ally.hp, 2, "仅剩高价值【桃】面对健康队友非致命1伤时应合理放弃")
    lu.assertFalse(ally.chained)
    lu.assertEquals(wuyan:getCardIds("h"), { keepPeach.id })

    -- 5. 吾彦无牌可弃：不触发
    wuyan:throwAllCards("he")
    ally.hp = 1
    ally:setChainState(false)
    ally:throwAllCards("he")
    room:damage { from = enemy, to = ally, damage = 1, skillName = "test" }
    lu.assertTrue(ally.dead or ally.hp <= 0)

    -- 6. 暗置人机吾彦本人受到致命伤害：自动亮将发动〖屏江〗自救
    hideRobotDeputy(room, wuyan, "ziqiao_heg__wujin080", "wu")
    wuyan:throwAllCards("he")
    give(room, wuyan, "ziqiao__slash", 6, Card.Club)
    wuyan.hp = 1
    wuyan:setChainState(false)
    room:damage { from = enemy, to = wuyan, damage = 1, skillName = "test" }
    lu.assertEquals(wuyan.deputyGeneral, "ziqiao_heg__wujin080", "暗置人机吾彦受致命伤应亮将发动〖屏江〗")
    lu.assertEquals(wuyan.hp, 1)
    lu.assertTrue(wuyan.chained)
  end)
end

function Testziqiao_robot_ai:testSlashHoldingValueKeepsUseBasisBelowEffectAndSkillAdjustments()
  scenario(function(room)
    local player, enemy = room.players[4], room.players[3]
    for _, actor in ipairs(room.players) do
      actor:throwAllCards("he")
      actor.ai.personalityAxes = nil
    end
    skillTest.installDualGenerals(room, player, {
      main = "ziqiao_heg__wu007", deputy = "ziqiao_heg__shu018b", kingdom = "wu",
    })
    for _, other in ipairs(room:getOtherPlayers(player)) do
      room:setPlayerProperty(other, "kingdom", other == enemy and "wei" or "unknown")
    end
    room:setPlayerProperty(player, "hp", 3)
    room:setPlayerProperty(player, "shield", 0)
    room:setPlayerProperty(enemy, "hp", 2)
    room:setPlayerProperty(enemy, "shield", 0)
    local slash = give(room, player, "ziqiao__slash", 7, Card.Spade)
    give(room, player, "ziqiao__jink", 2, Card.Heart)
    give(room, player, "ziqiao__jink", 3, Card.Heart)
    give(room, player, "ziqiao__peach", 4, Card.Heart)
    give(room, player, "ziqiao__nullification", 5, Card.Spade)
    give(room, player, "ziqiao__nullification", 6, Card.Club)
    give(room, player, "ziqiao__lightning", 1, Card.Spade)
    player.serverplayer:setState(fk.Player_Robot)
    room:setCurrent(player)
    room:setPlayerProperty(player, "phase", Player.Play)

    -- The midpoint of 5670d's displayed traits. The former 2.4-point cost
    -- declined this same legal attack against a four-card opponent.
    player.ai.personalityAxes = { tactics = -1/3, cooperation = -0.2, strategy = -1/15, risk = -1, humanAttitude = 11/15 }
    for _ = 1, 4 do give(room, enemy, "ziqiao__lightning") end
    local strong = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(strong.card, slash.id)
    lu.assertEquals(strong.targets, { enemy.id })

    -- A defended target is still worth trying with a Slash lost to discard.
    room:setPlayerProperty(enemy, "hp", 4)
    enemy:throwAllCards("h")
    for _ = 1, 3 do give(room, enemy, "ziqiao__lightning") end
    room:moveCardTo(give(room, enemy, "ziqiao__eight_diagram"), Card.PlayerEquip, enemy, fk.ReasonPut)
    local surplus = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(surplus.card, slash.id)
    lu.assertEquals(surplus.targets, { enemy.id })
    -- With room to keep the same Slash, the same attack is too weak.
    room:throwCard(table.filter(player:getCardIds("h"), function(id)
      return id ~= slash.id and Fk:getCardById(id).trueName ~= "nullification"
    end), "test", player, player)
    lu.assertEquals(player:getHandcardNum(), player:getMaxCards())
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")

    -- Check the additive adjustments separately with room to retain the card.
    local otherHand = table.filter(player:getCardIds("h"), function(id) return id ~= slash.id end)
    room:throwCard(otherHand, "test", player, player)
    player.ai.command, player.ai.data = nil, nil
    local useValue, holdValue = Cost.value(player.ai, slash.id), Cost.holdValue(player.ai, slash.id)
    lu.assertTrue(holdValue < useValue)
    Adaptation.setCardEntries(slash, { { condition = "gujun", effect = "damage" } })
    for _, other in ipairs(room:getOtherPlayers(player)) do
      room:setPlayerProperty(other, "kingdom", "wei")
    end
    local adjustedUse = Cost.value(player.ai, slash.id)
    local adjustedHold = Cost.holdValue(player.ai, slash.id)
    lu.assertTrue(adjustedUse > useValue)
    lu.assertTrue(adjustedHold > Diplomacy.pointsPerCard)
    lu.assertTrue(adjustedHold < adjustedUse)
  end)
end

function Testziqiao_robot_ai:testPackQicePrefersThreeDrawsWithSeveralPublicOpponents()
  scenario(function(room, player)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei020_1", nil, false, true)
    local cost = give(room, player, "ziqiao__lightning")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_wei020_1")
    lu.assertEquals(action.interaction_data, "ziqiao__befriend_attacking")
    lu.assertEquals(#action.targets, 1)
    local to = room:getPlayerById(action.targets[1])
    lu.assertTrue(player.ai:isEnemy(to))
    local before = to:getHandcardNum()
    room:handleUseCardReply(player, action)
    lu.assertEquals(player:getHandcardNum(), 3)
    lu.assertEquals(to:getHandcardNum(), before + 1)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
  end)
end

return { name = "ziqiao_robot_ai" }
