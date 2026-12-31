local Sunce = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.wei_phases"
local skill = fk.CreateSkill { name = "ziqiao__skill_em_wu010_3" }
skill.ziqiaoImplemented = true
skill:addEffect("active", {
  anim_type = "control", card_num = 1, min_target_num = 1, max_target_num = 999,
  max_phase_use_time = 1,
  can_use = function(self,p)
    return p:usedSkillTimes(skill.name, Player.HistoryPhase) == 0 and not p:isKongcheng()
      and table.find(Fk:currentRoom():getPresentPlayers(), function(to) return p:canPindian(to) end) ~= nil
  end,
  card_filter = function(self,p,id,selected) return #selected == 0 and table.contains(p:getCardIds("h"), id) end,
  target_filter = function(self,p,to,selected)
    return p:canPindian(to) and (#selected == 0 or selected[1].hp == to.hp)
  end,
  on_use = function(self,room,effect)
    local p, id = effect.from, effect.cards[1]
    local tos = effect.tos
    if p:usedSkillTimes(skill.name, Player.HistoryPhase) > 1 or #tos == 0 or not table.contains(p:getCardIds("h"),id)
      or not table.every(tos, function(to) return p:canPindian(to) and to.hp == tos[1].hp end) then return end
    room:sortByAction(tos)
    p:pindian(tos, skill.name, Fk:getCardById(id))
  end,
})
skill:addEffect(fk.PindianResultConfirmed,{
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self,event,target,p,data)
    return data.reason == skill.name and data.winner == p and not p.dead
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self,event,target,p,data)
    local loser = data.from == p and data.to or data.from
    if loser.dead or loser:isRemoved() then return end
    Board.moveCardInBoard(p.room, p, skill.name, nil, "#ziqiao-zhengjing-move::" .. loser.id, {
      cancelable = false, allowed = Sunce.zhengjingMove(p, loser),
    })
  end,
})
Fk:loadTranslationTable{ ["#ziqiao-zhengjing-move"] = "争竞：移动 %dest 场上的一张牌" }
return skill
