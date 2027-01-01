local support=__dofile("../../../tests/support/hegemony.lua")
local fixture=__dofile("../../../tests/support/skill_test.lua")
local H = require "packages.hegemony.util"
local SKILL="ziqiao__skill_wei023_1"
local function inRoom(fn) FkTest.runInRoom(fn) end
Testziqiao_zangba={
 setup=function()
  local room=support.initZiqiaoRoom()
  inRoom(function()
   fixture.installBlankGenerals(room,{"wei","wei","wei","wei","qun","qun","qun","qun"})
   room:handleAddLoseSkills(room.players[1],SKILL,nil,false,true)
   room.current=room.players[5]
   for _,p in ipairs(room.players) do
    local ids=p:getCardIds("he")
    if #ids>0 then room:moveCardTo(ids,Card.DiscardPile,nil,fk.ReasonJustMove,"test",nil,false) end
   end
  end)
 end,
 tearDown=support.clearRoom,
}
function Testziqiao_zangba:testEachDamagePointAndFollowupSurvivesLoss()
 local room=FkTest.room
 local me,current=room.players[1],room.players[5]
 local asks=0
 fixture.withSkillRequests(room,SKILL,{
  askToSkillInvoke=function() asks=asks+1;return true end,
 },function()
  inRoom(function() room:damage{from=current,to=me,damage=2} end)
 end)
 lu.assertEquals(asks,2)
 lu.assertEquals(current:getMark(MarkEnum.MinusMaxCardsInTurn),2)
 lu.assertEquals(#current:getTableMark("ziqiao_hengjiang_follow-turn"),2)
 local followupLabel
 local sendLog = room.sendLog
 room.sendLog = function(self, log, ...)
  if log.type == "#InvokeSkill" and log.arg == "ziqiao__wei023_hengjiang_rule" then
   followupLabel = Fk:translate(log.arg, "zh_CN")
  end
  return sendLog(self, log, ...)
 end
 inRoom(function()
  room:handleAddLoseSkills(me,"-"..SKILL,nil,false,true)
  current.phase=Player.Discard
  room.logic:trigger(fk.EventPhaseEnd,current,PhaseData:new{who=current,phase=Player.Discard})
 end)
 lu.assertEquals(#me:getCardIds("h"),me.maxHp)
 lu.assertEquals(followupLabel, "横江")
end

function Testziqiao_zangba:testHengjiangSubtractsBeforeAndAfterYinyangfish()
 local room=FkTest.room
 local me,current=room.players[1],room.players[5]
 inRoom(function()
  me.hp=4
  current.hp=3
  H.addHegMark(current,"yinyangfish",1)
 end)
 FkTest.setNextReplies(me,{"1","1"})
 local beforeFish,afterFish
 inRoom(function()
  room:damage{from=current,to=me,damage=2}
  beforeFish=current:getMaxCards()
  local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
  local states = status.forPlayer(current)
  lu.assertNil(table.find(states, function(entry) return entry.id == status.hengjiang end))
  local state = table.find(states, function(entry) return entry.id == "hand_limit" end)
  lu.assertEquals(state.value, tostring(beforeFish))
  lu.assertStrContains(state.description, "横江 −2")
 end)
 FkTest.setNextReplies(current,{"1"})
 inRoom(function()
  current.phase=Player.Discard
  room.logic:trigger(fk.EventPhaseStart,current,PhaseData:new{who=current,phase=Player.Discard})
  afterFish=current:getMaxCards()
 end)
 lu.assertEquals(beforeFish,1)
 lu.assertEquals(afterFish,3)
 lu.assertEquals(current:getMark("@!!yinyangfish"),0)
end
return {name="ziqiao_zangba"}
