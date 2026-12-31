-- HAN019 吉平 · 蛊毒
--
-- 每回合一次，防止其他角色的一次整次回复；当前回合结束其失去1点体力，若仍
-- 存活，移除来源武将牌。地主第三槽改为失去技能，发动时确定来源。
local Privileges = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.landlord_privileges"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_han019_2",
}
skill.ziqiaoImplemented = true

local RULE = "ziqiao__han019_venom_rule"
local PENDING = "ziqiao_han019_venom_pending"

local function ensureRule(room)
  if room ~= nil and not room:hasSkill(RULE) then room:addSkill(RULE) end
end

---@param player ServerPlayer
---@return string, boolean
local function sourceGeneral(player)
  local main = player.general
  local deputy = player.deputyGeneral
  local mainName = main == "anjiang" and player:getMark("__heg_general") or main
  local deputyName = deputy == "anjiang" and player:getMark("__heg_deputy") or deputy
  if mainName and Fk.generals[mainName]
    and table.contains(Fk.generals[mainName]:getSkillNameList(), skill.name) then
    return mainName, false
  end
  if deputyName and Fk.generals[deputyName]
    and table.contains(Fk.generals[deputyName]:getSkillNameList(), skill.name) then
    return deputyName, true
  end
  return "", false
end

skill:addEffect(fk.PreHpRecover, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return target ~= player and target ~= nil and not target.dead
      and player:hasSkill(skill.name) and not player.dead
      and data ~= nil and not data.prevented and (data.num or 0) > 0
      and player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_han019_2-invoke::" .. target.id,
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    data:preventRecover()
    local extra = Privileges.hasExtraSkill(player, skill.name)
    local name, isDeputy
    if not extra then name, isDeputy = sourceGeneral(player) end
    ensureRule(room)
    local list = room:getTag(PENDING) or {}
    table.insert(list, {
      holder = player.id,
      extra = extra,
      target = target.id,
      source = name,
      isDeputy = isDeputy,
    })
    room:setTag(PENDING, list)
    if extra then room:addPlayerMark(target, "ziqiao_gudu_extra-turn", 1) end
    room:addPlayerMark(target, "ziqiao_gudu_pending-turn", 1)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_han019_2"] = "蛊毒",
  [":ziqiao__skill_han019_2"] = "每回合限一次，其他角色回复体力时，你可以防止之。若如此做，当前回合结束时其失去1点体力，然后若其仍存活，你移除此武将牌。",
  ["#ziqiao__skill_han019_2-invoke"] = "蛊毒：防止 %dest 的本次回复",
}

return skill
