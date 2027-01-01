local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
local Control = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.server_control"
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Prelight = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_prelight"
local CardSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local Heg = require "packages.hegemony.util"

local M = {}
local byTiming = {}

function M.canReveal(player, root)
  local deputy = CardSkills.revealPosition(player, root.name)
  return deputy ~= nil and not player:prohibitReveal(deputy)
end

local function withPrelight(effect, callback, event, target, player, data, blocked)
  if not Modes.inRoom(player.room) or not Control.isRobot(player) then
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
  local registered = room.logic.ziqiaoRobotTriggers or {}
  room.logic.ziqiaoRobotTriggers = registered
  for _, player in ipairs(room.players) do
    if Control.isRobot(player) then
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
  return aim.card and aim.use and not aim.cancelled and not aim:isNullified()
    and Nullification.prevent(ai, aim.use, { ai.player }) > 0
end

local function expectedFriend(ai, player)
  return player and (ai:isFriend(player) or (ai.player.kingdom == "unknown" and player.kingdom ~= "unknown"
    and player.kingdom ~= "wild" and not ai:isEnemy(player) and Heg.compareExpectedKingdomWith(ai.player, player)))
end

function M.invoke(ai, name, frame)
  local timing, data = frame.event.class, frame.data
  if name == "ziqiao__skill_wu007_1" or name == "ziqiao__skill_qun007_3" or name == "ziqiao__skill_shu013_1"
    or (timing == fk.TargetConfirmed and (name == "ziqiao__skill_shu014_1" or name == "ziqiao__skill_shu015_1")) then
    return incomingThreat(ai, data)
  end
  if name == "ziqiao__skill_shu014_1" then
    -- Take credit for an attack that may finish an enemy and does not threaten an ally.
    return data.use and not table.find(data.use.tos, function(to) return expectedFriend(ai, to) and to ~= ai.player end)
      and table.find(data.use.tos, function(to) return ai:isEnemy(to) and to.hp + to.shield <= 1 end) ~= nil
  end
  if name == "ziqiao__skill_shu015_1" then
    return Income.unknown(ai, ai.player) > 0 and #Materials.current(ai.room, data.card) > 0
  end
  if name == "ziqiao__skill_shu024_2" then
    if timing == fk.Damaged then return not expectedFriend(ai, data.from) end
    local cost = frame.event:getCostData(frame.skill)
    return cost and expectedFriend(ai, cost.giver) and Income.unknown(ai, cost.giver) > 0
  end
  if name == "ziqiao__skill_qun007_1" then return ai:isEnemy(frame.target) end -- 完杀
  if name == "ziqiao__skill_qun012_2" then return not expectedFriend(ai, data.killer) end -- 断肠
  if name == "ziqiao__skill_qun006_2" then return ai.player:getLostHp() >= 2 end -- 暴凌
  if name == "ziqiao__skill_wu016_1" and timing == fk.TargetSpecified then return ai:isEnemy(data.to) end -- 短兵
  if frame.skill.anim_type == "negative" then return false end
  if frame.skill:hasTag(Skill.Compulsory) or frame.skill:hasTag(Skill.Wake) then return true end
end

return M
