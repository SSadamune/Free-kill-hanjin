-- HAN028 许劭 · 月评
-- 每轮结束时，你可以摸一张牌，然后与一名未选择过的角色拼点：
-- 若其赢，下轮其第一个执行回合；若你赢，下轮其最后一个执行回合。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local CHOSEN_MARK = "ziqiao_sp_yueping_chosen"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han028_1",
}
skill.ziqiaoImplemented = true
skill.ziqiao_exchange_marks = { CHOSEN_MARK }

skill:addEffect(fk.RoundEnd, {
  global = true,
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return player ~= nil and player:hasSkill(skill.name) and SP.present(player)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_han028_1-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    player:drawCards(1, skill.name)
    if not SP.present(player) or player:isKongcheng() then return end
    local used = player:getTableMark(CHOSEN_MARK)
    local targets = table.filter(room:getPresentPlayers(), function(other)
      return other ~= player and not table.contains(used, other.id) and player:canPindian(other)
    end)
    if #targets == 0 then return end
    local chosen = room:askToChoosePlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      cancelable = false,
      prompt = "#ziqiao__skill_han028_1-pindian",
    })
    local to = chosen and chosen[1]
    if not to then return end
    room:addTableMarkIfNeed(player, CHOSEN_MARK, to.id)
    if not player:canPindian(to) then return end
    local pindian = player:pindian({ to }, skill.name)
    local result = pindian and pindian.results and pindian.results[to]
    local winner = result and result.winner
    if winner == to or winner == player then
      local list = room:getTag(SP.YUEPING_NEXT_TAG) or {}
      table.insert(list, { id = to.id, pos = winner == to and "first" or "last" })
      room:setTag(SP.YUEPING_NEXT_TAG, list)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han028_1-invoke"] = "月评：你可以摸一张牌，然后与一名未选择过的角色拼点",
  ["#ziqiao__skill_han028_1-pindian"] = "月评：选择一名未选择过的角色拼点",
}

return skill
