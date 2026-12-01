local Cards = require "packages.qiao.pkg.qiao_mode.ai.cards"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Prelight = require "packages.qiao.pkg.qiao_mode.rules.skill_prelight"
local CardSkills = require "packages.qiao.pkg.qiao_mode.rules.general_card_skills"
local Heg = require "packages.hegemony.util"

local M = {}
local byTiming = {}

function M.canReveal(player, root)
  local deputy = CardSkills.revealPosition(player, root.name)
  return deputy ~= nil and not player:prohibitReveal(deputy)
end

--- 事件回调里的 player 可能是 ServerPlayer，而 getState 只绑定在客户端 Player 上；
--- 优先调用 getState，失败时读取 state 字段，避免 Player_getState 类型错误。
local function isRobot(player)
  local ok, state = pcall(function() return player:getState() end)
  if ok then return state == fk.Player_Robot end
  local sp = player.serverplayer
  state = (sp and sp.state) or player.state
  return state == fk.Player_Robot
end

local function withPrelight(effect, callback, event, target, player, data, blocked)
  if not Modes.inRoom(player.room) or not isRobot(player) then
    return callback(effect, event, target, player, data)
  end
  local root = Fk.skills[effect:getSkeleton().name]
  if not player:isFakeSkill(root) then return callback(effect, event, target, player, data) end
  if effect.anim_type == "negative" or not M.canReveal(player, root) then return blocked end
  if player:hasSkill(root) then return callback(effect, event, target, player, data) end
  if not root:isEffectable(player) then return blocked end

  -- Expose the root only to this effect, without running its refresh or status effects.
  table.insert(player.prelighted_skills, root)
  local ok, result = pcall(callback, effect, event, target, player, data)
  table.removeOne(player.prelighted_skills, root)
  if not ok then error(result, 0) end
  return result
end

local function indexEffects(root)
  local timings = {}
  local skeleton = root:getSkeleton()
  if skeleton and Prelight.canPrelight(root.name) then
    for _, effect in ipairs(skeleton.effects) do
      if effect:isInstanceOf(TriggerSkill) and not effect.is_delay_effect and effect.triggerable ~= Util.FalseFunc then
        local triggerable, trigger = effect.triggerable, effect.trigger
        function effect:triggerable(event, target, player, data)
          return withPrelight(self, triggerable, event, target, player, data)
        end
        function effect:trigger(event, target, player, data)
          return withPrelight(self, trigger, event, target, player, data)
        end
        local triggerableTimes = effect.triggerableTimes
        if triggerableTimes ~= TriggerSkill.triggerableTimes then
          function effect:triggerableTimes(event, target, player, data)
            return withPrelight(self, triggerableTimes, event, target, player, data, 0)
          end
        end
        timings[effect.event] = timings[effect.event] or {}
        table.insert(timings[effect.event], effect)
      end
    end
  end
  byTiming[root] = timings
  return timings
end

function M.prepare(room, event)
  -- Fake skills are absent from the room's trigger table until registered.
  local registered = room.logic.qiaoRobotTriggers or {}
  room.logic.qiaoRobotTriggers = registered
  for _, player in ipairs(room.players) do
    if isRobot(player) then
      for _, root in ipairs(player._manually_fake_skills) do
        local effects = (byTiming[root] or indexEffects(root))[event]
        if effects then
          for _, effect in ipairs(effects) do
            if not registered[effect] then
              room.logic:addTriggerSkill(effect)
              registered[effect] = true
            end
          end
        end
      end
    end
  end
end

local function incomingThreat(ai, aim)
  return aim.card and aim.from and aim.from ~= ai.player and not aim.cancelled and not aim:isNullified()
    and not ai:isFriend(aim.from)
end

local function expectedFriend(ai, player)
  return player and (ai:isFriend(player) or (ai.player.kingdom == "unknown" and player.kingdom ~= "unknown"
    and player.kingdom ~= "wild" and not ai:isEnemy(player) and Heg.compareExpectedKingdomWith(ai.player, player)))
end

function M.invoke(ai, name, frame)
  local timing, data = frame.event.class, frame.data
  if name == "qiao__skill_wu007_1" or name == "qiao__skill_qun007_3" or name == "qiao__skill_shu013_1"
    or (timing == fk.TargetConfirmed and (name == "qiao__skill_shu014_1" or name == "qiao__skill_shu015_1")) then
    return incomingThreat(ai, data) and Cards.isHarmful(data.card)
  end
  if name == "qiao__skill_shu014_1" then
    -- Take credit for an attack that may finish an enemy and does not threaten an ally.
    return data.use and not table.find(data.use.tos, function(to) return expectedFriend(ai, to) and to ~= ai.player end)
      and table.find(data.use.tos, function(to) return ai:isEnemy(to) and to.hp + to.shield <= 1 end) ~= nil
  end
  if name == "qiao__skill_shu015_1" then
    local ids = Card:getIdList(data.card)
    return Income.unknown(ai, ai.player) > 0 and #ids > 0 and table.every(ids, function(id)
      local area = ai.room:getCardArea(id)
      return area == Card.DiscardPile or area == Card.Processing
    end)
  end
  if name == "qiao__skill_shu024_2" then
    if timing == fk.Damaged then return not expectedFriend(ai, data.from) end
    local cost = frame.event:getCostData(frame.skill)
    return cost and expectedFriend(ai, cost.giver) and Income.unknown(ai, cost.giver) > 0
  end
  if name == "qiao__skill_qun007_1" then return ai:isEnemy(frame.target) end -- 完杀
  if name == "qiao__skill_qun012_2" then return not expectedFriend(ai, data.killer) end -- 断肠
  if name == "qiao__skill_qun006_2" then return ai.player:getLostHp() >= 2 end -- 暴凌
  if name == "qiao__skill_wu016_1" and timing == fk.TargetSpecified then return ai:isEnemy(data.to) end -- 短兵
  if frame.skill.anim_type == "negative" then return false end
  if frame.skill:hasTag(Skill.Compulsory) or frame.skill:hasTag(Skill.Wake) then return true end
end

return M
