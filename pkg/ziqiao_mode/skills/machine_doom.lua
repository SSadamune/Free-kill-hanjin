-- 只在汉晋模式启动时由房间安装。开局席位类别不随托管、临时控制或换将改变。
local skill = fk.CreateSkill { name = "#ziqiao_machine_doom" }
local mark = "ziqiao_machine_doom"
local roundsPerLayer = 7

local function update(room, layers)
  local changed = false
  for _, p in ipairs(room.alive_players) do
    if p:getMark(mark) ~= layers then
      room:setPlayerMark(p, mark, layers)
      changed = true
    end
  end
  if changed and layers > 0 then
    room:sendLog { type = "#ZiqiaoMachineDoom", arg = layers }
  end
end

-- 轮中最后一名真人死亡，从下一轮开始算。轮末的额外回合仍沿用旧层数。
skill:addEffect(fk.RoundStart, {
  can_refresh = function(self, event, target, player)
    return player == target
  end,
  on_refresh = function(self, event, target, player)
    local room = player.room
    local round = room:getBanner("RoundCount")
    if not round or round < 1 then return end
    if table.find(room.alive_players, function(p) return not p.ziqiaoRobotSeat end) then
      room.ziqiaoFirstRobotRound = nil
      return
    end
    room.ziqiaoFirstRobotRound = room.ziqiaoFirstRobotRound or round
    update(room, (round - room.ziqiaoFirstRobotRound) // roundsPerLayer)
  end,
})

skill:addEffect(fk.AfterPlayerRevived, {
  can_refresh = function(self, event, target, player)
    return target == player
  end,
  on_refresh = function(self, event, target, player)
    local room = player.room
    if not player.ziqiaoRobotSeat then
      room.ziqiaoFirstRobotRound = nil
      update(room, 0)
    else
      local start = room.ziqiaoFirstRobotRound
      local layers = start and (room:getBanner("RoundCount") - start) // roundsPerLayer or 0
      if player:getMark(mark) ~= layers then room:setPlayerMark(player, mark, layers) end
    end
  end,
})

local function active(target, player)
  return target == player and not player.dead and not player:isRemoved() and player:getMark(mark) > 0
end

skill:addEffect(fk.EventPhaseStart, {
  priority = 0.01,
  can_trigger = function(self, event, target, player, data)
    return data.phase == Player.Start and active(target, player)
  end,
  on_trigger = function(self, event, target, player)
    player:drawCards(player:getMark(mark), skill.name)
  end,
})

skill:addEffect(fk.TurnEnd, {
  priority = 0.01,
  can_trigger = function(self, event, target, player)
    if not active(target, player) then return false end
    local loss = player:getMark(mark)
    local hits = player.room.logic:getActualDamageEvents(math.huge, function(e)
      return e.data.from == player
    end, Player.HistoryTurn)
    for _, hit in ipairs(hits) do
      loss = loss - hit.data.damage
      if loss <= 0 then return false end
    end
    event:setCostData(self, { loss = loss })
    return true
  end,
  on_trigger = function(self, event, target, player)
    player.room:loseHp(player, event:getCostData(self).loss, skill.name)
  end,
})

Fk:loadTranslationTable {
  [skill.name] = "智械末日",
  [":" .. skill.name] = "准备阶段，摸X张牌。回合结束时，如果你本回合造成过的伤害小于X，你失去二者差值的体力。（X为你的“智械末日”层数）",
  ["#ZiqiaoMachineDoom"] = "所有存活角色的“智械末日”增至 %arg 层",
}

return skill
