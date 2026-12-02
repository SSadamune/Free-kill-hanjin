local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "qiao__skill_shujin082_1" }
skill.qiaoImplemented = true

-- 暗将本身属于“其他势力角色”范畴；即使罗宪也已明置，也不能用公开势力
-- 反推暗将与其同势力。
local function otherFaction(p, source)
  if source.general == "anjiang" or source.deputyGeneral == "anjiang" then return true end
  return H.compareKingdomWith(p, source, true)
end

skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, p, data)
    return target == p
      and p:hasSkill(skill.name)
      and data:isOnlyTarget(p)
      and M.present(data.from)
      and otherFaction(p, data.from)
      and not data.from:isNude()
      and p:getMark(skill.name .. "-turn") == 0
  end,
  on_use = function(self, event, target, p, data)
    local room, source = p.room, data.from
    local id = room:askToChooseCard(p, {
      target = source, flag = "he", skill_name = skill.name,
      prompt = "#qiao_jieshou-discard::" .. source.id .. ":" .. skill.name,
    })
    room:throwCard(id, skill.name, source, p)
    local others = room:getOtherPlayers(source)
    room:sortByAction(others)
    for _, other in ipairs(others) do
      if M.present(p) and (M.canReveal(other, false) or M.canReveal(other, true)) then
        local flag = H.askToRevealGenerals(other, { skill_name = skill.name, revealAll = false })
        if flag == "m" or flag == "d" then
          other:drawCards(1, skill.name)
          if M.present(p) then
            p:drawCards(1, skill.name)
          end
          return
        end
      end
    end
    if not M.present(p) then
      return
    end
    local choice =
      room:askToChoice(p, { choices = { "qiao_jieshou_stop", "qiao_jieshou_hp" }, skill_name = skill.name })
    if choice == "qiao_jieshou_stop" then
      room:setPlayerMark(p, skill.name .. "-turn", 1)
    else
      room:loseHp(p, 1, skill.name)
      if M.present(p) then
        p:drawCards(2, skill.name)
      end
    end
  end,
})
Fk:loadTranslationTable {
  qiao_jieshou_stop = "本回合〖孑守〗失效",
  qiao_jieshou_hp = "失去1点体力，然后摸两张牌",
}

return skill
