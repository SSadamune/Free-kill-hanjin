-- SP 模式级房间监听：仅由 mode.lua 在汉晋房间 logic:start 安装。
-- 1. 每名角色本回合失去牌次数（朱然〖胆守〗）
-- 2. 崔琰〖代行〗动态状态授技（同步独立〖奸雄〗来源）
-- 3. 许劭〖月评〗下轮额定回合顺位重排
-- 4. 孙乾〖谦雅〗【杀】/锦囊无效与下回合开始清除
-- 5. 荀顗〖虚仪〗受伤瞬间势力快照
local H = require "packages.hegemony.util"
local CardSkills = require "packages.qiao.pkg.qiao_mode.rules.general_card_skills"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill {
  name = "qiao__sp_rules",
}

CardSkills.addChangeListener(function(room)
  if room and room:hasSkill(skill.name) then
    SP.syncDaixing(room)
  end
end)

skill:addEffect(fk.AfterCardsMove, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return player.seat == 1 and player.room.current ~= nil and type(data) == "table"
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    local lost = {}
    for _, move in ipairs(data) do
      local from = move.from
      if from and not lost[from] then
        local stayInHE = move.to == from
          and (move.toArea == Card.PlayerHand or move.toArea == Card.PlayerEquip)
        if not stayInHE then
          for _, info in ipairs(move.moveInfo or {}) do
            if info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip then
              lost[from] = true
              break
            end
          end
        end
      end
    end
    for who in pairs(lost) do
      room:addPlayerMark(who, SP.LOST_COUNT_MARK, 1)
    end
  end,
})

-- 许劭〖月评〗：下轮开始时调整本轮额定回合表，座次与额外回合不变。
skill:addEffect(fk.RoundStart, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    if player.seat ~= 1 or type(data) ~= "table" then return false end
    local pending = player.room:getTag(SP.YUEPING_NEXT_TAG)
    return type(pending) == "table" and #pending > 0
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    local pending = room:getTag(SP.YUEPING_NEXT_TAG)
    room:setTag(SP.YUEPING_NEXT_TAG, nil)
    if type(pending) ~= "table" or #pending == 0 then return end
    if type(data.turn_table) ~= "table" or #data.turn_table == 0 then
      data.turn_table = table.simpleClone(room.players)
    end
    for _, entry in ipairs(pending) do
      local who = room:getPlayerById(entry.id)
      if who and table.contains(data.turn_table, who) then
        table.removeOne(data.turn_table, who)
        if entry.pos == "first" then
          table.insert(data.turn_table, 1, who)
        elseif entry.pos == "last" then
          table.insert(data.turn_table, who)
        end
      end
    end
  end,
})

-- 孙乾〖谦雅〗：持续至孙乾下回合开始前，【杀】和锦囊牌对其无效。
skill:addEffect(fk.TurnStart, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and player:getMark(SP.QIANYA_MARK) > 0
  end,
  on_refresh = function(self, event, target, player, data)
    player.room:setPlayerMark(player, SP.QIANYA_MARK, 0)
  end,
})

skill:addEffect(fk.PreCardEffect, {
  global = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return data ~= nil and data.to == player and player:getMark(SP.QIANYA_MARK) > 0
      and data.card ~= nil and (data.card.trueName == "slash" or data.card.type == Card.TypeTrick)
      and not data.nullified
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data.nullified = true
  end,
})

-- 崔琰〖代行〗同步与荀顗〖虚仪〗受伤瞬间势力快照。
for _, evt in ipairs({
  fk.GeneralShown,
  fk.GeneralHidden,
  fk.EventAcquireSkill,
  fk.EventLoseSkill,
  fk.Death,
  fk.TurnStart,
  fk.EventPhaseStart,
}) do
  skill:addEffect(evt, {
    global = true,
    can_refresh = function(self, event, target, player)
      return player.seat == 1
    end,
    on_refresh = function(self, event, target, player)
      SP.syncDaixing(player.room)
    end,
  })
end

skill:addEffect(fk.Damaged, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and data ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    SP.syncDaixing(room)
    local dmgEvent = room.logic:getCurrentEvent():findParent(GameEvent.Damage, true)
    local eventId = dmgEvent and dmgEvent.id or room.logic.current_event_id
    if (data.damage or 0) > 0 and eventId then
      for _, p in ipairs(room:getPresentPlayers()) do
        if p:getMark("qiao_sp_ally_damaged-round") == 0 and H.compareKingdomWith(p, target) then
          room:setPlayerMark(p, "qiao_sp_ally_damaged-round", eventId)
        end
      end
    end
  end,
})

return skill
