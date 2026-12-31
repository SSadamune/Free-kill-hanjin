local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "ziqiao__skill_shujin082_1" }
skill.ziqiaoImplemented = true

skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, p, data)
    return target == p
      and p:hasSkill(skill.name)
      and data:isOnlyTarget(p)
      and M.present(data.from)
      and not H.compareKingdomWith(p, data.from)
      and not data.from:isNude()
      and p:getMark(skill.name .. "-turn") == 0
  end,
  on_use = function(self, event, target, p, data)
    local room, source = p.room, data.from
    local id = room:askToChooseCard(p, {
      target = source, flag = "he", skill_name = skill.name,
      prompt = "#ziqiao_jieshou-discard::" .. source.id .. ":" .. skill.name,
    })
    room:throwCard(id, skill.name, source, p)
    local others = room:getOtherPlayers(source)
    room:sortByAction(others)
    for _, other in ipairs(others) do
      if M.present(p) and (M.canReveal(other, false) or M.canReveal(other, true)) then
        local flag = H.askToRevealGenerals(other, { skill_name = skill.name, revealAll = false, prompt = "#ziqiao_jieshou-reveal:" .. p.id })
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
      room:askToChoice(p, { choices = { "ziqiao_jieshou_stop", "ziqiao_jieshou_hp" }, skill_name = skill.name })
    if choice == "ziqiao_jieshou_stop" then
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
  ["#ziqiao_jieshou-reveal"] = "孑守：是否明置一张武将牌，与 %src 各摸一张牌？",
  ziqiao_jieshou_stop = "本回合〖孑守〗失效",
  ziqiao_jieshou_hp = "失去1点体力，然后摸两张牌",
}

return skill
