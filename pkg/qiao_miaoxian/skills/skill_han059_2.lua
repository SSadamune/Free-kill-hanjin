local H = require "packages.hegemony.util"
local Adaptation = require "packages.qiao.pkg.qiao_mode.rules.adaptation"
local Present = require "packages.qiao.pkg.qiao_mode.rules.removed_targets"
local skill = fk.CreateSkill { name = "qiao__skill_han059_2" }

local function candidates(room, target)
  local big, small = H.isBigKingdomPlayer(target), H.isSmallKingdomPlayer(target)
  return table.filter(room:getPresentPlayers(), function(to)
    return to ~= target and ((big and H.isBigKingdomPlayer(to)) or (small and H.isSmallKingdomPlayer(to)))
  end)
end

skill:addEffect(fk.EnterDying, {
  anim_type = "support",
  can_trigger = function(self, event, target, player)
    return player:hasSkill(skill.name) and #candidates(player.room, target) > 0
  end,
  on_cost = function(self, event, target, player)
    local tos = player.room:askToChoosePlayers(player, {
      targets = candidates(player.room, target), min_num = 1, max_num = 1,
      skill_name = skill.name, prompt = "#qiao-fenye::" .. target.id, cancelable = true,
    })
    if not tos[1] then return false end
    event:setCostData(self, { tos = tos })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local to = event:getCostData(self).tos[1]
    -- 绑定这一场濒死，嵌套濒死不能提前结算外层的孤军检查。
    data.qiao_fenye = data.qiao_fenye or {}
    data.qiao_fenye[player.id] = to
    to:drawCards(1, skill.name)
  end,
})

skill:addEffect(fk.AfterDying, {
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, player, data)
    return data.qiao_fenye and data.qiao_fenye[player.id] ~= nil
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room, to = player.room, data.qiao_fenye[player.id]
    data.qiao_fenye[player.id] = nil
    if not Adaptation.conditionSatisfied(room, to, "gujun") then
      room:invalidateSkill(player, skill.name, "-turn")
    elseif to.kingdom ~= "wild" and Present.isPresent(to) and room:askToSkillInvoke(to, {
      skill_name = skill.name, prompt = "#qiao-fenye-wild",
    }) then
      -- 与〖举义〗一致，保留转野前的归属供后续变更武将使用。
      to.tag.qiao_departed_kingdom = to.kingdom
      room:setPlayerMark(to, "__heg_kingdom", "wild")
      room:setPlayerProperty(to, "kingdom", "wild")
      room:setPlayerProperty(to, "role", "wild")
      H.addHegMark(to, "wild", 1)
    end
  end,
})

Fk:loadTranslationTable {
  ["#qiao-fenye"] = "分野：你可以令另一名与 %dest 势力大小相同的角色摸一张牌",
  ["#qiao-fenye-wild"] = "分野：你满足孤军，是否变为野心家？",
}
return skill
