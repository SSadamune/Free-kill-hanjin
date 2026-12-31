-- JIN046 唐彬 · 襄北
-- 结束阶段，你可以令一名与你势力相同的角色摸两张牌。若如此做，你与其下个摸牌阶段
-- 均改为亮出牌堆顶两张牌并可以使用其中的牌。
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin046_2",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
      and data ~= nil and data.phase == Player.Finish
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local allies = table.filter(room:getPresentPlayers(), function(p)
      return H.compareKingdomWith(player, p)
    end)
    if #allies == 0 then return false end
    local chosen = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = 1,
      targets = allies,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_jin046_2-choose",
    })
    if chosen and #chosen == 1 then
      event:setCostData(self, { to = chosen[1] })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local to = (event:getCostData(self) or {}).to
    if not to or not SP.present(to) then return end
    to:drawCards(2, skill.name)
    if SP.present(player) then
      room:setPlayerMark(player, SP.XIANGBEI_MARK, 1)
    end
    if SP.present(to) then
      room:setPlayerMark(to, SP.XIANGBEI_MARK, 1)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin046_2-choose"] = "襄北：你可以令一名同势力角色摸两张牌，双方下个摸牌阶段改为亮牌并使用",
  ["#ziqiao__skill_jin046_2-use"] = "襄北：你可以使用亮出的牌",
}

return skill
