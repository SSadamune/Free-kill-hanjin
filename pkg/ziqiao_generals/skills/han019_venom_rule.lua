-- HAN019 吉平·蛊毒的回合末延时规则。
-- 来源按武将牌实际所在的主/副将位置查找，交换到他人或另一位置后仍移除该牌；
-- 若原位置已换成新将或士兵，则不操作原位置。
local H = require "packages.hegemony.util"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Privileges = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.landlord_privileges"

local PENDING = "ziqiao_han019_venom_pending"
local skill = fk.CreateSkill { name = "ziqiao__han019_venom_rule" }

local function pendingFor(player)
  return table.filter(player.room:getTag(PENDING) or {}, function(entry)
    return entry.target == player.id
  end)
end

---@param room Room
---@param source string
---@return ServerPlayer?, boolean?
local function locateSource(room, source)
  if type(source) ~= "string" or source == "" or Exchange.isSoldier(source) then return nil end
  for _, owner in ipairs(room:getPresentPlayers()) do
    for _, isDeputy in ipairs({ false, true }) do
      local current = Exchange.actualGeneral(owner, isDeputy)
      if current == source and not Exchange.isSoldier(current) then
        return owner, isDeputy
      end
    end
  end
  return nil
end

skill:addEffect(fk.TurnEnd, {
  global = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, player)
    return not player.dead and #pendingFor(player) > 0
  end,
  trigger_times = function(self, event, target, player)
    return #pendingFor(player) + (event.invoked_times[self.name] or 0)
  end,
  on_trigger = function(self, event, target, player)
    local room = player.room
    local list = room:getTag(PENDING)
    local entry = table.find(list, function(item) return item.target == player.id end)
    table.removeOne(list, entry)
    room:setTag(PENDING, list)
    if entry.extra then room:removePlayerMark(player, "ziqiao_gudu_extra-turn", 1) end
    room:removePlayerMark(player, "ziqiao_gudu_pending-turn", 1)
    room:loseHp(player, 1, "ziqiao__skill_han019_2")
    if not player:isAlive() then return end
    if entry.extra then
      Privileges.loseExtraSkill(room, room:getPlayerById(entry.holder), "ziqiao__skill_han019_2")
    else
      local owner, isDeputy = locateSource(room, entry.source)
      if owner ~= nil then H.removeGeneral(owner, isDeputy) end
    end
  end,
})

skill:addEffect(fk.TurnEnd, {
  global = true,
  late_refresh = true,
  can_refresh = function(self, event, target, player)
    return target == player and #(player.room:getTag(PENDING) or {}) > 0
  end,
  on_refresh = function(self, event, target, player)
    player.room:setTag(PENDING, {})
  end,
})

Fk:loadTranslationTable { [skill.name] = "蛊毒：失去体力" }

return skill
