local J = require "packages.qiao.pkg.qiao_bingqing.fa_jin040"
local createLordSkill = require "packages.qiao.pkg.qiao_mode.rules.lord_skill"
local skill = createLordSkill { name = J.flag }
skill.qiaoImplemented = true
local pending = "qiao_quanyu_cost-phase"
skill:addEffect(fk.EventPhaseStart,{
  can_trigger = function(self,event,target,p)
    if target ~= p or not p:hasShownSkill(skill.name) then return false end
    if p.phase == Player.Play then
      return table.find(p.room:getPresentPlayers(), function(to) return to ~= p and not to:isKongcheng() end) ~= nil
    end
    if p.phase == Player.Finish then
      local others = J.others(p.room,p)
      return #others > 0 and table.every(others,function(to) return not to.faceup end)
    end
  end,
  on_cost = function(self,event,target,p)
    if p.phase == Player.Finish then return p.room:askToSkillInvoke(p,{skill_name = skill.name,prompt = "#qiao-quanyu-restore"}) end
    local tos = table.filter(p.room:getPresentPlayers(), function(to) return to ~= p and not to:isKongcheng() end)
    local selected = p.room:askToChoosePlayers(p,{targets=tos,min_num=1,
      max_num=math.min(#tos,(p.room:getTag(J.count) or 0)+1),cancelable=true,skill_name=skill.name,prompt="#qiao-quanyu-take"})
    if #selected > 0 then event:setCostData(self,{tos=selected}); return true end
  end,
  on_use = function(self,event,target,p)
    local room = p.room
    if p.phase == Player.Finish then
      local others = J.others(room,p)
      if not table.every(others,function(to) return not to.faceup end) then return end
      room:setTag(J.lost,true)
      room:handleAddLoseSkills(p,"-" .. skill.name)
      for _,to in ipairs(others) do
        if not to.dead then to:reset() end
        if not to.dead and to:isWounded() then room:recover{who=to,num=1,recoverBy=p,skillName=skill.name} end
      end
      return
    end
    local tos = event:getCostData(self).tos
    room:setPlayerMark(p, pending, 1)
    room:sortByAction(tos)
    for _,to in ipairs(tos) do
      if p.dead then break end
      if not to.dead and not to:isRemoved() and not to:isKongcheng() then
        local id = room:askToChooseCard(p,{target=to,flag="h",skill_name=skill.name})
        if table.contains(to:getCardIds("h"),id) then
          local before = room.logic.current_event_id
          room:obtainCard(p,id,false,fk.ReasonPrey,p,skill.name)
          local gained = room.logic:getEventsByRule(GameEvent.MoveCards,1,function(e)
            return table.find(e.data,function(move)
              return move.to == p and move.from == to and move.toArea == Card.PlayerHand and move.skillName == skill.name
                and table.find(move.moveInfo,function(info) return info.cardId == id end)
            end) ~= nil
          end,before)
          if #gained > 0 then
            room:addTableMarkIfNeed(p,J.taken,id)
            if table.contains(p:getCardIds("h"),id) then p:showCards(id) end
          end
        end
      end
    end
  end,
})
skill:addEffect(fk.EventPhaseEnd,{
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self,event,target,p)
    return target == p and p.phase == Player.Play and not p.dead and p:getMark(pending) ~= 0 and table.find(p:getTableMark(J.taken),
      function(id) return table.contains(p:getCardIds("h"),id) end) ~= nil
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self,event,target,p) p.room:loseHp(p,1,skill.name) end,
})
Fk:loadTranslationTable{
  ["#qiao-quanyu-take"]="权欲之厉阶：选择角色，各获得一张手牌并展示",
  ["#qiao-quanyu-restore"]="权欲之厉阶：是否失去永宁，令其他晋角色复原并各回复1点体力？",
}
return skill
