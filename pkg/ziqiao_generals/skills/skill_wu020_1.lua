-- WU020 徐盛 · 疑城
-- 同势力角色成为【杀】目标后，徐盛可令其摸1，并由该角色选择真实使用一张
-- 装备牌，或记录一次“本回合结束弃1”。每次发动独立记录，不合并弃牌量。
local H = require "packages.hegemony.util"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu020_1",
}
skill.ziqiaoImplemented = true

local RULE = "ziqiao__wu020_yicheng_rule"
local PENDING = "ziqiao_wu020_yicheng_pending"
local USE_EQUIP = "ziqiao__skill_wu020_1-use"
local DELAY = "ziqiao__skill_wu020_1-delay"

local function turnId(room)
  local current = room.logic:getCurrentEvent()
  local turn = current and current:findParent(GameEvent.Turn, true)
  return turn and turn.id or 0
end

local function ensureRule(room)
  local rule = Fk.skills[RULE]
  if rule ~= nil and not room:hasSkill(RULE) then room:addSkill(rule) end
end

local function recordDelay(room, to)
  ensureRule(room)
  local list = room:getTag(PENDING) or {}
  table.insert(list, { target = to.id, turn = turnId(room) })
  room:setTag(PENDING, list)
  room:addPlayerMark(to, "ziqiao_yicheng_pending-turn", 1)
end

skill:addEffect(fk.TargetConfirmed, {
  global = true,
  can_trigger = function(self, event, target, player, data)
    return player ~= nil and not player.dead and player:hasSkill(skill.name)
      and data ~= nil and target ~= nil and target == data.to
      and data.card ~= nil and data.card.trueName == "slash"
      and data.to ~= nil and data.to:isAlive()
      and H.compareKingdomWith(player, data.to)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu020_1-invoke::" .. data.to.id,
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local to = data.to
    if to == nil or to.dead or to:isRemoved() then return end
    to:drawCards(1, skill.name)
    if to.dead then return end
    local hasEquip = table.find(to:getHandlyIds(), function(id)
      local card = Fk:getCardById(id)
      return card.type == Card.TypeEquip and to:canUse(card, { bypass_times = true })
    end)
    local options = { DELAY, USE_EQUIP }
    local choice = room:askToChoice(to, {
      choices = hasEquip and options or { DELAY },
      all_choices = options,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu020_1-choice",
      cancelable = false,
    })
    if choice == USE_EQUIP then
      local use = room:askToUseCard(to, {
        pattern = ".|.|.|.|.|equip",
        skill_name = skill.name,
        prompt = "#ziqiao__skill_wu020_1-equip",
        cancelable = false,
      })
      if use and use.from == to and use.card.type == Card.TypeEquip and to:canUse(use.card, use.extra_data) then
        room:useCard(use)
        return
      end
    end
    recordDelay(room, to)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_wu020_1"] = "疑城",
  [":ziqiao__skill_wu020_1"] = "与你势力相同的角色成为【杀】的目标后，你可以令其摸一张牌，其选择一项：1.使用一张装备牌；2.于此回合结束时弃置一张牌。",
  ["#ziqiao__skill_wu020_1-invoke"] = "疑城：是否令 %dest 摸一张牌？",
  ["#ziqiao__skill_wu020_1-choice"] = "疑城：使用装备牌，或本回合结束弃一张牌",
  ["#ziqiao__skill_wu020_1-equip"] = "疑城：使用一张装备牌",
  [USE_EQUIP] = "使用装备牌",
  [DELAY] = "回合结束弃一张牌",
}

return skill
