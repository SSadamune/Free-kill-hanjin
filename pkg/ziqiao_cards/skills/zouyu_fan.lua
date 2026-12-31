-- 驺虞幡：回合外每回合限一次，在真实的需要使用/打出【杀】或【闪】的请求中，
-- 按请求类型视为使用/打出。动作完成后建立本回合下一次受伤的延时记录；受伤后
-- 即使原防具已失去仍先失去1点体力，原牌仍在装备区且可弃置时才弃置。
local skill = fk.CreateSkill {
  name = "ziqiao__zouyu_fan_skill",
  attached_equip = "ziqiao__zouyu_fan",
}

local PENDING = "ziqiao_zouyu_pending"
local CARD = "ziqiao_zouyu_card"
local ARMED = "ziqiao_zouyu_armed"
local USED = "ziqiao_zouyu_used_turn"
local DELAY_SKILL = "ziqiao__zouyu_fan_delay"

function skill.hasPendingLoss(player)
  return player:getMark(PENDING) > 0
end

local delaySkill
local function ensureDelaySkill(room)
  if delaySkill == nil then
    -- 受伤后仍按装备技能排序，即使原防具已经离开装备区。
    local skel = fk.CreateSkill { name = DELAY_SKILL, attached_equip = skill.attached_equip }
    skel:addEffect(fk.Damaged, {
      global = true,
      is_delay_effect = true,
      can_trigger = function(self, event, target, player, data)
        return target ~= nil and target == player and skill.hasPendingLoss(target)
      end,
      on_cost = Util.TrueFunc,
      on_use = function(self, event, target, player, data)
        local room = Fk:currentRoom()
        local cardId = target:getMark(CARD)
        room:setPlayerMark(target, PENDING, 0)
        room:setPlayerMark(target, CARD, 0)
        room:loseHp(target, 1, DELAY_SKILL)
        if target.dead or cardId == 0 then return end
        local card = Fk:getCardById(cardId)
        if card ~= nil and room:getCardOwner(cardId) == target
          and room:getCardArea(cardId) == Card.PlayerEquip
          and not target:prohibitDiscard(card) then
          room:moveCardTo(cardId, Card.DiscardPile, nil,
            fk.ReasonDiscard, DELAY_SKILL, nil, true, target)
        end
      end,
    })
    skel:addEffect(fk.TurnEnd, {
      global = true,
      late_refresh = true,
      can_refresh = function(self, event, target, player, data)
        return player:getMark(PENDING) > 0 or player:getMark(ARMED) > 0
          or player:getMark(USED) > 0
      end,
      on_refresh = function(self, event, target, player, data)
        local room = player.room
        room:setPlayerMark(player, PENDING, 0)
        room:setPlayerMark(player, CARD, 0)
        room:setPlayerMark(player, ARMED, 0)
        room:setPlayerMark(player, USED, 0)
      end,
    })
    delaySkill = skel:createSkill()
    local function register(s)
      if s == nil then return end
      Fk.skills[s.name] = Fk.skills[s.name] or s
      for _, related in ipairs(s.related_skills or {}) do register(related) end
    end
    register(delaySkill)
  end
  if not room:getTag("ziqiao_zouyu_delay_ready") then
    room:addSkill(delaySkill)
    room:setTag("ziqiao_zouyu_delay_ready", true)
  end
end

local function equipId(player)
  for _, id in ipairs(player:getCardIds(Player.Equip)) do
    local card = Fk:getCardById(id)
    if card ~= nil and card.name == skill.attached_equip then return id end
  end
end

--- 请求的牌名：只接受【杀】或【闪】。
function skill.requestedName(data)
  if data == nil or data.pattern == nil then return nil end
  local pattern = Exppattern:Parse(data.pattern)
  if pattern:matchExp("slash|0|nosuit|none") then return "slash" end
  if pattern:matchExp("jink|0|nosuit|none") then return "jink" end
end

function skill.isAvailable(player, borrowed)
  return player and not player.dead and (borrowed or player:hasSkill(skill.name)) and player.room.current ~= player
    and player:getMark(USED) <= 0 and player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
end

local function canProvide(player, data, response, borrowed)
  if not skill.isAvailable(player, borrowed) then return false end
  local name = skill.requestedName(data)
  if name == nil then return false end
  local card = Fk:cloneCard(name)
  if response then
    return not player:prohibitResponse(card)
  end
  return not player:prohibitUse(card)
end

local function promote(player, card)
  if player == nil or card == nil or card.skillName ~= skill.name then return end
  if player:getMark(ARMED) == 0 then return end
  player.room:setPlayerMark(player, ARMED, 0)
  player.room:setPlayerMark(player, PENDING, 1)
  player.room:setPlayerMark(player, USED, 1)
end

function skill.slashTargets(player, data, card)
  return card:getAvailableTargets(player, data.extraData or {})
end

local function chooseResponse(self, event, target, player, data, borrowed)
  local name = skill.requestedName(data)
  local isUse = event:isInstanceOf(fk.AskForCardUse)
  local needsTarget = isUse and name == "slash"
  local card = Fk:cloneCard(needsTarget and "ziqiao__slash" or name)
  card.skillName = skill.name
  local targets = needsTarget and skill.slashTargets(player, data, card)
  if needsTarget and #targets == 0 then return false end
  if not borrowed and not player.room:askToSkillInvoke(player, { skill_name = self.name }) then return false end
  local result = { from = player, card = card }
  if needsTarget then
    result.tos = player.room:askToChoosePlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      prompt = "#ziqiao__zouyu-target",
      cancelable = true,
    })
    if #result.tos == 0 then return false end
  elseif isUse then
    result.tos = {}
  end
  if not canProvide(player, data, not isUse, borrowed) then return false end
  if needsTarget and not table.contains(skill.slashTargets(player, data, card), result.tos[1]) then return false end
  event:setCostData(self, { result = result, cardId = equipId(player) or 0 })
  return true
end

local function provide(self, event, target, player, data)
  local cost = event:getCostData(self)
  data.result = cost.result
  ensureDelaySkill(player.room)
  player.room:setPlayerMark(player, CARD, cost.cardId)
  player.room:setPlayerMark(player, ARMED, 1)
end
-- 只有真实使用/打出完成后才把“待受伤”记录转正；请求结果本身不建立延时。
local promoteEffect = {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return data ~= nil and data.from == player and player:getMark(ARMED) > 0
      and data.card ~= nil and data.card.skillName == skill.name
  end,
  on_refresh = function(self, event, target, player, data)
    promote(player, data.card)
  end,
}
skill:addEffect(fk.CardUseFinished, promoteEffect)
skill:addEffect(fk.CardRespondFinished, promoteEffect)
skill:addEffect(fk.AskForCardUse, {
  can_trigger = function(self, event, target, player, data)
    return target == player and canProvide(player, data, false, self.ziqiao_borrowed)
  end,
  on_cost = chooseResponse,
  on_use = provide,
})

skill:addEffect(fk.AskForCardResponse, {
  can_trigger = function(self, event, target, player, data)
    return target == player and canProvide(player, data, true, self.ziqiao_borrowed)
  end,
  on_cost = chooseResponse,
  on_use = provide,
})

Fk:loadTranslationTable {
  [skill.name] = "驺虞幡",
  [DELAY_SKILL] = "驺虞幡",
  ["#ziqiao__zouyu-target"] = "驺虞幡：选择此【杀】的目标",
  [":" .. skill.name] = "回合外每回合限一次，在需要使用或打出【杀】或【闪】时，"
    .. "你可以视为使用或打出之；随后本回合下一次受到伤害后失去1点体力并弃置此牌。",
}

return skill
