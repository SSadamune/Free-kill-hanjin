-- HAN018 蹇硕 · 集兵
--
-- 摸牌阶段可多摸 X（发动时同势力角色数，含自己）；回合结束时比较本回合
-- 造成的伤害值，低于该次发动锁定的 X 则失去 1 点体力。X 在发动时锁定；
-- 伤害在 TurnEnd 时从本回合实际 GameEvent.Damage 历史查询，因此包括摸牌前
-- 与获得集兵前的伤害，也不会把整局历史误当本回合。
local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_han018_1",
}
skill.ziqiaoImplemented = true

local X_MARK = "ziqiao__skill_han018_1_x-turn"

-- 单独登记回合末效果，保留摸牌阶段的发动计数。
local helper = fk.CreateSkill { name = "ziqiao__skill_han018_1_turnend" }
local helperSkill

local function ensureHelper(room)
  if helperSkill == nil then
    helperSkill = helper:createSkill()
    Fk.skills[helperSkill.name] = helperSkill
  end
  room:addSkill(helperSkill)
end

--- 本回合实际由 player 造成的伤害总和。只统计当前 Turn 事件范围内的 Damage。
local function damageThisTurn(player)
  local events = player.room.logic:getActualDamageEvents(math.huge, function(event)
    return event.data.from == player
  end, Player.HistoryTurn)
  local total = 0
  for _, event in ipairs(events) do
    total = total + event.data.damage
  end
  return total
end

-- 已建立的回合末效果仍按武将技能排序，即使角色已经失去集兵。
helper:addEffect(fk.TurnEnd, {
  global = true,
  is_delay_effect = true,
  anim_type = "negative",
  can_trigger = function(self, event, target, player, data)
    if target ~= player then return false end
    local thresholds = player:getTableMark(X_MARK)
    if #thresholds == 0 then return false end
    local damage = damageThisTurn(player)
    return table.find(thresholds, function(x) return damage < x end) ~= nil
  end,
  on_use = function(self, event, target, player)
    local room = player.room
    local thresholds = player:getTableMark(X_MARK)
    room:setPlayerMark(player, X_MARK, 0)
    for _, threshold in ipairs(thresholds) do
      if player.dead then break end
      if damageThisTurn(player) < threshold then room:loseHp(player, 1, skill.name) end
    end
  end,
})

local function sameKingdomCount(player)
  local kingdom = player.kingdom
  local count = 0
  for _, other in ipairs(player.room:getPresentPlayers()) do
    if other == player then
      count = count + 1
    elseif kingdom ~= "unknown" and kingdom ~= "wild" and other.kingdom == kingdom then
      count = count + 1
    end
  end
  return count
end

skill:addAcquireEffect(function(self, player)
  ensureHelper(player.room)
end)

skill:addEffect(fk.DrawNCards, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_han018_1-invoke:::" .. sameKingdomCount(player),
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    ensureHelper(room)
    local x = sameKingdomCount(player)
    room:addTableMark(player, X_MARK, x)
    DrawCount.set(player, data, skill.name, data.n + x)
  end,
})

Fk:loadTranslationTable {
  [helper.name] = "集兵",
  ["#ziqiao__skill_han018_1-invoke"] = "集兵：你可以多摸 %arg 张牌",
}

return skill
