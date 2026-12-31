-- QUN024 张任：正式登记、穿心分支及龙飞共享实例回归。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local DATA = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.data.zhen_shi_qun2"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local L = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_longfei"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local Sources = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources"

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end
local function p(n) return FkTest.room.players[n] end

local function setupWithSettings(settings)
  local room = support.createRoom { mode = "ziqiao_heg_mode", realSelection = true, settings = settings }
  inRoom(function() skill_test.installBlankGenerals(room, {"han","han","han","han","qun","qun","qun","qun"}) end)
end

Testziqiao_qun024_zhangren = {
  setup = function() setupWithSettings() end,
  tearDown = support.clearRoom,
}

Testziqiao_qun024_zhangren_metadata = {}

function Testziqiao_qun024_zhangren_metadata:testDataFragment()
  local general = DATA.generals[1]
  lu.assertEquals(general.id, "ziqiao_heg__qun024")
  lu.assertEquals(DATA.skillCount, 2)
  lu.assertNotNil(Fk.generals["ziqiao_heg__qun024"], "正式将池尚未合入 QUN024")
end

function Testziqiao_qun024_zhangren:testChuanxinOnlyOffersEnabledRetinues()
  local allowed = "ziqiao_heg__retinue_xiyuanjun"
  local disabled = {}
  for name in pairs(C.retinues) do
    if name ~= allowed then table.insert(disabled, name) end
  end
  support.clearRoom()
  setupWithSettings { disabledGenerals = disabled }
  local room, holder, victim = FkTest.room, p(1), p(2)
  inRoom(function()
    room:handleAddLoseSkills(holder, "ziqiao__skill_qun024_1", nil, false, true)
    local transform = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_chuanxin"
    lu.assertFalse(transform.replaceDeputy(room, victim, "ziqiao_heg__retinue_zhoucang", "test"))
  end)
  local offered, decision
  skill_test.withSkillRequests(room, "ziqiao__skill_qun024_1", {
    askToSkillInvoke = function() return true end,
    askToChoice = function(_, who, params)
      if who == victim then decision = params; return "refuse" end
      offered = params.choices
      return Sources.skillFor(allowed)
    end,
  }, function()
    inRoom(function() room:useCard { from = holder, tos = { victim }, card = Fk:cloneCard("ziqiao__slash") } end)
  end)
  lu.assertEquals(offered, { Sources.skillFor(allowed) })
  lu.assertTrue(decision.detailed)
  lu.assertEquals(decision.choices, { "change", "refuse" })
  lu.assertEquals(decision.all_choices, { Sources.skillFor(allowed), "change", "refuse" })
  lu.assertEquals(Fk:translate(decision.all_choices[1]), "西园军")
  lu.assertStrContains(Fk:translate(":" .. decision.all_choices[1]), "一名角色的一张手牌")
  lu.assertStrContains(Fk:translate(decision.prompt), "此伤害+1且张任本局拥有此翼从")
  lu.assertEquals(R.count(holder), 1)
  lu.assertTrue(holder:hasSkill("ziqiao__retinue_skill_xiyuanjun"))
end

function Testziqiao_qun024_zhangren:testChuanxinPublishesOnlyUnusedOrdinaryRetinues()
  local disabled = {}
  for name in pairs(C.retinues) do
    if name:startsWith("ziqiao_test__") then table.insert(disabled, name) end
  end
  support.clearRoom()
  setupWithSettings { disabledGenerals = disabled }
  local room, holder, victim, existing = FkTest.room, p(1), p(2), p(3)
  local occupied = "ziqiao_heg__retinue_xiyuanjun"
  local logs, choices = {}, {}
  local original = room.sendLog
  room.sendLog = function(self, log)
    if log.type:startsWith("#ZiqiaoChuanxin") then table.insert(logs, log) end
    return original(self, log)
  end
  inRoom(function()
    room:handleAddLoseSkills(holder, "ziqiao__skill_qun024_1", nil, false, true)
    room:changeHero(existing, occupied, false, true, false, false, false)
    victim.hp = 5
  end)
  skill_test.withSkillRequests(room, "ziqiao__skill_qun024_1", {
    askToSkillInvoke = function() return true end,
    askToChoice = function(_, who, params)
      if who == victim then return "refuse" end
      lu.assertEquals(#params.choices, 3)
      lu.assertTrue(params.detailed)
      lu.assertFalse(params.cancelable, "穿心亮出候选后必须选择一种翼从")
      local reveal = logs[#logs]
      lu.assertEquals(reveal.type, "#ZiqiaoChuanxinReveal3")
      local generals = { reveal.arg, reveal.arg2, reveal.arg3 }
      lu.assertEquals(params.choices, table.map(generals, Sources.skillFor))
      for _, choice in ipairs(params.choices) do
        lu.assertNotEquals(Fk:translate(":" .. choice), ":" .. choice)
      end
      for _, name in ipairs(generals) do
        lu.assertFalse(C.isLimitedRetinue(name))
        lu.assertNotEquals(name, occupied)
        for _, selected in ipairs(choices) do lu.assertNotEquals(name, selected) end
      end
      table.insert(choices, generals[1])
      return params.choices[1]
    end,
  }, function()
    inRoom(function()
      for _ = 1, 2 do
        room:useCard { from = holder, tos = { victim }, card = Fk:cloneCard("ziqiao__slash") }
      end
    end)
  end)
  room.sendLog = original
  lu.assertEquals(#logs, 4)
  lu.assertEquals(logs[2].type, "#ZiqiaoChuanxinChosen")
  lu.assertEquals(logs[2].arg, choices[1])
  lu.assertEquals(logs[4].arg, choices[2])
  lu.assertEquals(R.count(holder), 2)
end

function Testziqiao_qun024_zhangren:testLongfeiSharesOwnInstancesWithoutRecursion()
  local holder, mate = p(1), p(2)
  inRoom(function()
    FkTest.room:handleAddLoseSkills(holder, L.LONG_FEI, nil, false, true)
    local first = R.grant(holder, {
      general = "ziqiao_heg__retinue_xiyuanjun",
      skill = "ziqiao__retinue_skill_xiyuanjun",
      origin = "granted",
    })
    local second = R.grant(holder, {
      general = "ziqiao_heg__retinue_huweijun",
      skill = "ziqiao__retinue_skill_huweijun",
      origin = "granted",
    })
    lu.assertNotNil(first)
    lu.assertNotNil(second)
    L.ensureRule(FkTest.room)
    L.refresh(FkTest.room)
    lu.assertTrue(mate:hasSkill("ziqiao__retinue_skill_xiyuanjun"))
    lu.assertTrue(mate:hasSkill("ziqiao__retinue_skill_huweijun"))
    lu.assertEquals(R.count(mate), 2, "两份共享实例应各算一份")
    local derived = table.find(SkillStatus.forPlayer(mate), function(entry) return entry.action == "derivedSkills" end)
    lu.assertEquals(#derived.skills, 2)
    lu.assertEquals(derived.skills[1].sources, { Fk:translate("seat#" .. holder.seat) .. "〖龙飞〗" })
    local state = table.find(SkillStatus.forPlayer(mate), function(entry) return entry.id == L.SHARED_MARK end)
    lu.assertNotNil(state, "龙飞队列其他角色应显示共享数量标签")
    lu.assertEquals(state.value, "2")
    lu.assertNil(table.find(SkillStatus.forPlayer(holder), function(entry) return entry.id == L.SHARED_MARK end),
      "龙飞持有者不应由共享实例获得该标签")
    for _, instance in ipairs(R.instances(mate)) do
      lu.assertEquals(instance.origin, "shared")
    end
    -- 共享不会再次传播：mate 的队列不能获得 mate 的 shared。
    local third = p(3)
    for _, instance in ipairs(R.instances(third)) do
      lu.assertNotEquals(instance.shared_from, mate.id)
    end
  end)
end

function Testziqiao_qun024_zhangren:testChuanxinDiscardsReplacedDeputy()
  local room, holder, victim = FkTest.room, p(1), p(2)
  local id = "ziqiao__skill_qun024_1"
  local discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
  local old = victim.deputyGeneral
  inRoom(function()
    room:handleAddLoseSkills(holder, id, nil, false, true)
    victim:hideGeneral(true)
  end)
  skill_test.withSkillRequests(room, id, {
    askToSkillInvoke = function() return true end,
    askToChoice = function(_, who, params)
      if who == victim then return "change" end
      return params.choices[1]
    end,
  }, function()
    inRoom(function()
      room:useCard { from = holder, tos = { victim }, card = Fk:cloneCard("ziqiao__slash") }
    end)
  end)
  lu.assertTrue(C.isRetinue(victim.deputyGeneral))
  lu.assertTrue(discard.contains(room, old))
  room:returnToGeneralPile({ old })
  lu.assertFalse(table.contains(room.general_pile, old))
end

function Testziqiao_qun024_zhangren:testChuanxinCanReplaceAnotherDeputyAfterSuccess()
  local room, holder = FkTest.room, p(1)
  local id = "ziqiao__skill_qun024_1"
  inRoom(function()
    room:handleAddLoseSkills(holder, id, nil, false, true)
    skill_test.withSkillRequests(room, id, {
      askToSkillInvoke = function() return true end,
      askToChoice = function(_, who, params)
        if who == holder then return params.choices[1] end
        return "change"
      end,
    }, function()
      for _, victim in ipairs({ p(2), p(3) }) do
        room:useCard { from = holder, tos = { victim }, card = Fk:cloneCard("ziqiao__slash") }
        lu.assertTrue(C.isRetinue(victim.deputyGeneral))
        lu.assertEquals(R.count(holder), 0)
      end
      lu.assertNotEquals(p(2).deputyGeneral, p(3).deputyGeneral)
    end)
  end)
end

function Testziqiao_qun024_zhangren:testChuanxinSoldierMustUseOtherwise()
 local room=FkTest.room
 local me,victim=p(1),p(2)
 inRoom(function()
  room:handleAddLoseSkills(me,"ziqiao__skill_qun024_1",nil,false,true)
  room:changeHero(victim,"ziqiao_heg__retinue_xiyuanjun",false,true,false,false,false)
  room:setPlayerMark(victim,"__heg_deputy","ziqiao_heg__retinue_xiyuanjun")
 end)
 skill_test.withSkillRequests(room,"ziqiao__skill_qun024_1",{
  askToSkillInvoke=function() return true end,
  askToChoice=function(self,who,params) return params.choices[1] end,
 },function()
  inRoom(function() room:useCard { from = me, tos = { victim }, card = Fk:cloneCard("ziqiao__slash") } end)
 end)
 lu.assertEquals(victim.hp,victim.maxHp-2)
 lu.assertEquals(victim.deputyGeneral,"ziqiao_heg__retinue_xiyuanjun")
 lu.assertEquals(R.count(me),1)
end
function Testziqiao_qun024_zhangren:testChuanxinLordDeputyUsesOtherwise()
 local room=FkTest.room
 local me,victim=p(1),p(2)
 local LORD="ziqiao_heg__em_shu001"
 inRoom(function()
  room:handleAddLoseSkills(me,"ziqiao__skill_qun024_1",nil,false,true)
  room:changeHero(victim,LORD,false,true,false,false,false)
  room:setPlayerMark(victim,"__heg_deputy",LORD)
  victim:hideGeneral(true)
 end)
 local Transform=require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_chuanxin"
 inRoom(function()
  lu.assertFalse(Transform.replaceDeputy(room,victim,"ziqiao_heg__retinue_xiyuanjun","test"))
  lu.assertEquals(victim.deputyGeneral,"anjiang")
  lu.assertEquals(victim:getMark("__heg_deputy"),LORD)
 end)
 skill_test.withSkillRequests(room,"ziqiao__skill_qun024_1",{
  askToSkillInvoke=function() return true end,
  askToChoice=function(self,who,params) return params.choices[1] end,
 },function()
  inRoom(function() room:useCard { from = me, tos = { victim }, card = Fk:cloneCard("ziqiao__slash") } end)
 end)
 lu.assertEquals(victim.hp,victim.maxHp-2)
 lu.assertEquals(victim.deputyGeneral,"anjiang")
 lu.assertEquals(victim:getMark("__heg_deputy"),LORD)
 lu.assertEquals(R.count(me),1)
end
function Testziqiao_qun024_zhangren:testHiddenDeputyChangesWithoutReveal()
 local room=FkTest.room
 local victim=p(2)
 inRoom(function()
  victim:hideGeneral(true)
  lu.assertEquals(victim.deputyGeneral,"anjiang")
  local Transform=require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_chuanxin"
  lu.assertTrue(Transform.replaceDeputy(room,victim,"ziqiao_heg__retinue_xiyuanjun","test"))
  lu.assertEquals(victim.deputyGeneral,"ziqiao_heg__retinue_xiyuanjun")
 end)
end

local function countChuanxinRequests(use)
  local room, holder = FkTest.room, p(1)
  local id, calls = "ziqiao__skill_qun024_1", 0
  inRoom(function()
    room:handleAddLoseSkills(holder, id, nil, false, true)
    skill_test.withSkillRequests(room, id, {
      askToSkillInvoke = function(_, who)
        lu.assertIs(who, holder)
        calls = calls + 1
        return false
      end,
    }, function() use(room, holder, p(2), p(3)) end)
  end)
  return calls
end

function Testziqiao_qun024_zhangren:testChuanxinDuelOnlyForCardUser()
  local calls = countChuanxinRequests(function(room, holder, other)
    local before = other.hp
    local slash = room:printCard("ziqiao__slash", Card.Spade, 7)
    room:obtainCard(holder, slash, false, fk.ReasonJustMove)
    skill_test.withSkillRequests(room, "slash", {
      askToResponse = function(r, who, params, original)
        if who == holder then
          FkTest.setNextReplies(who, {{card = slash.id}})
          return original(r, who, params)
        end
      end,
    }, function()
      room:useCard { from = other, tos = { holder }, card = Fk:cloneCard("ziqiao__duel") }
    end)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
    lu.assertEquals(other.hp, before - 1)
  end)
  lu.assertEquals(calls, 0, "张任打出【杀】反胜时不是【决斗】使用者")
end

function Testziqiao_qun024_zhangren:testChuanxinOwnDuel()
  local calls = countChuanxinRequests(function(room, holder, other)
    local before = other.hp
    skill_test.withSkillRequests(room, "slash", {
      askToResponse = function() return nil end,
    }, function()
      room:useCard { from = holder, tos = { other }, card = Fk:cloneCard("ziqiao__duel") }
    end)
    lu.assertEquals(other.hp, before - 1)
  end)
  lu.assertEquals(calls, 1)
end

function Testziqiao_qun024_zhangren:testChuanxinIgnoresChainedDamage()
  local calls = countChuanxinRequests(function(room, holder, target, chained)
    local before, chainedBefore = target.hp, chained.hp
    target:setChainState(true)
    chained:setChainState(true)
    room:useCard { from = holder, tos = { target }, card = Fk:cloneCard("ziqiao__fire__slash") }
    lu.assertEquals(target.hp, before - 1)
    lu.assertEquals(chained.hp, chainedBefore - 1)
  end)
  lu.assertEquals(calls, 1, "只询问直接受到火【杀】伤害的目标")
end

return { name = "ziqiao_qun024_zhangren" }, { name = "ziqiao_qun024_zhangren_metadata" }
