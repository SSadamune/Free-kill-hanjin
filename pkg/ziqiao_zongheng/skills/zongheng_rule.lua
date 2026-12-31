local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
local skill = fk.CreateSkill { name = Z.rule }

skill:addEffect(fk.TurnEnd, {
  global = true, is_delay_effect = true,
  can_refresh = function(self, event, target, p)
    return target == p and next(p:getTableMark(Z.grants)) ~= nil
  end,
  on_refresh = function(self, event, target, p)
    local room = p.room
    local turn = room.logic:getCurrentEvent():findParent(GameEvent.Turn, true)
    if not turn then return end
    turn:addExitFunc(function()
      local grants = p:getTableMark(Z.grants)
      for base, grantedAt in pairs(table.simpleClone(grants)) do
        if grantedAt < turn.id then
          grants[base] = nil
          room:handleAddLoseSkills(p, "-" .. base .. "_zongheng", Z.rule)
        end
      end
      room:setPlayerMark(p, Z.grants, next(grants) and grants or 0)
    end)
  end,
})

local function fromHand(self, p, card)
  if p:getMark(Z.handBan) == 0 then return false end
  local ids = Card:getIdList(card)
  return #ids > 0 and table.every(ids, function(id) return table.contains(p:getCardIds("h"), id) end)
end

skill:addEffect("prohibit", { prohibit_use = fromHand, prohibit_response = fromHand })

local function recordResponse(data)
  local origin = data.responseToEvent
  if origin and origin.from and origin.card then
    origin.from.room:addTableMarkIfNeed(origin.from, Z.responses, origin.card.name)
  end
end

skill:addEffect(fk.CardResponding, {
  can_refresh = function(self, event, target, p, data) return p == target and data.responseToEvent ~= nil end,
  on_refresh = function(self, event, target, p, data) recordResponse(data) end,
})
skill:addEffect(fk.CardUsing, {
  can_refresh = function(self, event, target, p) return p == target end,
  on_refresh = function(self, event, target, p, data)
    recordResponse(data)
    if p:getMark("ziqiao_kuangcai_used-turn") == 0 then
      p.room:setPlayerMark(p, "ziqiao_kuangcai_used-turn", 1)
      if p:hasSkill("ziqiao__skill_qun060_1") then p.room:broadcastProperty(p, "MaxCards") end
    end
    for _, who in ipairs(p.room:getPresentPlayers()) do
      if who:getMark(Z.responseBan) > 0 then
        data.disresponsiveList = data.disresponsiveList or {}
        table.insertIfNeed(data.disresponsiveList, who)
      end
    end
  end,
})
skill:addEffect(fk.TargetSpecifying, {
  can_refresh = function(self, event, target, p, data) return target == p and #data:getAllTargets() > 1 end,
  on_refresh = function(self, event, target, p, data) data.use.ziqiao_shejian_multiple = true end,
})
skill:addEffect(fk.Damage, {
  can_refresh = function(self, event, target, p) return target == p and p:getMark("ziqiao_kuangcai_damage-turn") == 0 end,
  on_refresh = function(self, event, target, p)
    p.room:setPlayerMark(p, "ziqiao_kuangcai_damage-turn", 1)
    if p:hasSkill("ziqiao__skill_qun060_1") then p.room:broadcastProperty(p, "MaxCards") end
  end,
})

return skill
