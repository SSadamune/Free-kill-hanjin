local J = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_jin040"
local Prey = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prey"
local skill = fk.CreateSkill { name = J.flag }
skill.ziqiaoImplemented = true
local pending = "ziqiao_quanyu_cost-phase"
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
    if p.phase == Player.Finish then return p.room:askToSkillInvoke(p,{skill_name = skill.name,prompt = "#ziqiao-quanyu-restore"}) end
    local tos = table.filter(p.room:getPresentPlayers(), function(to) return to ~= p and not to:isKongcheng() end)
    local selected = p.room:askToChoosePlayers(p,{targets=tos,min_num=1,
      max_num=math.min(#tos,(p.room:getTag(J.count) or 0)+1),cancelable=true,skill_name=skill.name,prompt="#ziqiao-quanyu-take"})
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
          local gained = Prey.obtain(room, p, id, skill.name)
          for _, cardId in ipairs(gained) do
            room:addTableMarkIfNeed(p,J.taken,cardId)
            if table.contains(p:getCardIds("h"),cardId) then
              p:showCards(cardId)
              room:addTableMarkIfNeed(p,J.shown,cardId)
            end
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
  ["#ziqiao-quanyu-take"]="权欲之厉阶：选择角色，各获得一张手牌并展示",
  ["#ziqiao-quanyu-restore"]="权欲之厉阶：是否失去永宁，令其他晋角色复原并各回复1点体力？",
}
return skill
