local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local Removed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_wei100_1" }
local mark = "ziqiao_wumei-turn"

local function candidates(room)
  return table.filter(room:getPresentPlayers(), function(to) return not to:isKongcheng() end)
end

skill:addEffect(fk.BeforeTurnStart, {
  anim_type = "support",
  can_trigger = function(self, event, target, player)
    return target == player and player:hasSkill(skill.name)
      and player:usedSkillTimes(skill.name, Player.HistoryRound) == 0
      and #candidates(player.room) > 0
  end,
  on_cost = function(self, event, target, player)
    local tos = player.room:askToChoosePlayers(player, {
      targets = candidates(player.room), min_num = 1, max_num = 1,
      cancelable = true, skill_name = skill.name, prompt = "#ziqiao-wumei",
    })
    if not tos[1] then return false end
    event:setCostData(self, { tos = tos })
    return true
  end,
  on_use = function(self, event, target, player)
    local to = event:getCostData(self).tos[1]
    if Removed.isPresent(to) and not to:isKongcheng() then
      to:gainAnExtraTurn(false, skill.name, nil, { ziqiao_wumei = true })
    end
  end,
})

local function dream(data)
  return data and data.reason == skill.name and data.extra_data and data.extra_data.ziqiao_wumei
end

skill:addEffect(fk.TurnStart, {
  global = true, is_delay_effect = true, mute = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and dream(data)
  end,
  on_refresh = function(self, event, target, player, data)
    local room, snapshot = player.room, {}
    for _, p in ipairs(room:getPresentPlayers()) do
      snapshot[p.id] = p.hp
      room:setPlayerMark(p, mark, p.hp)
    end
    data.extra_data.ziqiao_wumei = snapshot
  end,
  can_trigger = function(self, event, target, player, data)
    return target == player and dream(data) and not player:isKongcheng()
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    local room = player.room
    local params = {
      min_num = 1, max_num = 1, include_equip = false, cancelable = false, skill_name = skill.name,
      prompt = "#ziqiao-wumei-discard", skip = true, discard_mode = "effect",
    }
    local ids = room:askToDiscard(player, params)
    if not Discard.canPay(player, ids, params) then return end
    -- 代弃时也用实际选择的旗牌判定合法目标，持旗者和补牌由公共弃牌入口处理。
    local card = Fk:getCardById(ids[1])
    room:throwCard(ids, skill.name, player, player)
    if not Removed.isPresent(player) then return end
    local legal = card.is_passive and {} or card:getAvailableTargets(player)
    local others = table.filter(room:getPresentPlayers(), function(p)
      return p ~= player and not table.contains(legal, p)
    end)
    for _, p in ipairs(others) do Removed.removeForTurn(room, p) end
  end,
})

skill:addEffect(fk.TurnEnd, {
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and type(dream(data)) == "table"
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room, snapshot = player.room, dream(data)
    local actors = room:getPresentPlayers()
    room:sortByAction(actors)
    for _, p in ipairs(actors) do
      local hp = snapshot[p.id]
      if hp and Removed.isPresent(p) then
        local gain = math.min(hp, p.maxHp) - p.hp
        if gain > 0 then
          room:recover { who = p, num = gain, skillName = skill.name }
        elseif p.hp > hp then
          room:loseHp(p, p.hp - hp, skill.name)
        end
      end
    end
    for _, p in ipairs(room.players) do room:setPlayerMark(p, mark, 0) end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao-wumei"] = "寤寐：你可以令一名有手牌的角色先执行一个额外回合",
  ["#ziqiao-wumei-discard"] = "寤寐：弃置一张手牌，其余不为此牌合法目标的角色本回合移出游戏",
}
return skill
