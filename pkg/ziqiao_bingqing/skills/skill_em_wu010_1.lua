local W = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local OldWu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
local skill = fk.CreateSkill { name = W.source }
skill.ziqiaoImplemented = true
local used = "ziqiao_jinglan_capture-turn"
skill:addEffect(fk.Damage,{
  can_trigger = function(self,event,from,p,data)
    if not p:hasShownSkill(skill.name) or not from or from.kingdom ~= "wu" or from.dead
      or data.to.dead or data.to:isRemoved() or p:getMark(used) ~= 0 then return false end
    return #data.to:getCardIds("e") > 0 or not data.to:isKongcheng()
  end,
  on_cost = function(self,event,from,p,data)
    local equip = #data.to:getCardIds("e") > 0
    local who = equip and from or p
    if not equip and p == data.to then return false end
    if p.room:askToSkillInvoke(who, {skill_name = skill.name,
      prompt = (equip and "#ziqiao-jinglan-xin::" or "#ziqiao-jinglan-hand::") .. data.to.id }) then
      event:setCostData(self, { equip = equip, ziqiaoInvoker = who.id })
      return true
    end
  end,
  on_use = function(self,event,from,p,data)
    local equip, to, room = event:getCostData(self).equip, data.to, p.room
    local who, area = equip and from or p, equip and "e" or "h"
    if #to:getCardIds(area) == 0 then return end
    local id = room:askToChooseCard(who, {target = to, flag = area, skill_name = skill.name,
      prompt = "#ziqiao-jinglan-card:" .. to.id})
    if not table.contains(to:getCardIds(area),id) then return end
    if equip then p:addToPile(W.pile,id,true,skill.name)
    else
      room:obtainCard(p,id,false,fk.ReasonPrey,p,skill.name)
      if room:getCardOwner(id) == p then room:setPlayerMark(p,used,1) end
    end
  end,
})
skill:addEffect(fk.PindianCardsDisplayed,{
  can_refresh = function(self,event,target,p,data)
    return p == data.from and W.lord(p.room) ~= nil
  end,
  on_refresh = function(self,event,target,p,data)
    local room = p.room
    local n = #W.lord(room):getPile(W.pile) * 3
    if n == 0 then return end
    for _,who in ipairs(table.connect({data.from}, data.tos)) do
      if who.kingdom == "wu" then room:changePindianNumber(data,who,n,skill.name) end
    end
  end,
})
skill:addAcquireEffect(function(self,p) require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment").install(p.room) end)
skill:addEffect(fk.GameStart, {
  global = true, can_refresh = function(self,event,target,p) return p.seat == 1 end,
  on_refresh = function(self,event,target,p) require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment").install(p.room) end,
})
skill:addEffect(fk.Death, {
  global = true, mute = true,
  can_refresh = function(self,event,target,p) return target == p and #p:getPile(W.pile) > 0 end,
  on_refresh = function(self,event,target,p)
    local successor = OldWu.lord(p.room)
    if successor then successor:addToPile(OldWu.PILE,p:getPile(W.pile),true,skill.name) end
  end,
})
skill:addLoseEffect(function(self,p)
  if not p.dead and #p:getPile(W.pile) > 0 then p.room:moveCardTo(p:getPile(W.pile),Card.DiscardPile,nil,fk.ReasonPutIntoDiscardPile,skill.name,nil,true) end
end)
Fk:loadTranslationTable{
  [W.pile] = "薪",
  ["#ziqiao-jinglan-xin"] = "惊澜开江棹：是否将 %dest 装备区一张牌置为薪？",
  ["#ziqiao-jinglan-hand"] = "惊澜开江棹：是否获得 %dest 一张手牌？",
  ["#ziqiao-jinglan-card"] = "惊澜开江棹：选择 %src 的一张牌",
}
return skill
