-- HAN014 朱儁 · 虎翼
--
-- 追击者为同一围攻关系中未出首张【杀】的一席。
local H = require "packages.hegemony.util"
local C = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"

local skill = fk.CreateSkill {
  name = "qiao__skill_han014_2",
}
skill.qiaoImplemented = true

---@param player ServerPlayer
---@param use UseCardData
---@return ServerPlayer|nil
local function followUp(player, use)
  if use == nil or use.from == nil then return nil end
  for _, to in ipairs(use.tos or {}) do
    if to:isAlive() and not to:isRemoved() and H.inSiegeRelation(player, use.from, to) then
      if player ~= use.from then return to, player end
      for _, ally in ipairs(player.room:getOtherPlayers(player)) do
        if not ally:isRemoved() and H.inSiegeRelation(player, ally, to) then return to, ally end
      end
    end
  end
  return nil
end

local function askSlash(room, attacker, victim)
  return C.askToUseCard(room, attacker, {
    names = C.concreteNames("slash"), skill_name = skill.name,
    prompt = "#qiao__skill_han014_2-slash::" .. victim.id, cancelable = true,
    extra_data = { qiao_trigger_use = true, exclusive_targets = { victim.id } },
  })
end

skill:addEffect(fk.CardUseFinished, {
  global = true,
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if not player:hasSkill(skill.name) or player.dead then return false end
    if data == nil or data.card == nil or data.card.trueName ~= "slash" then return false end
    return player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
      and followUp(player, data) ~= nil
  end,
  on_cost = function(self, event, target, player, data)
    local victim, attacker = followUp(player, data)
    if victim == nil then return false end
    local room = player.room
    if attacker ~= player then
      if not room:askToSkillInvoke(player, {
        skill_name = skill.name, prompt = "#qiao_huyi-invite:" .. attacker.id .. ":" .. victim.id,
      }) then return false end
      event:setCostData(self, { attacker = attacker, victim = victim })
      return true
    end
    local use = askSlash(room, attacker, victim)
    if use == nil or #use.tos ~= 1 or use.tos[1] ~= victim then return false end
    event:setCostData(self, { use = use })
    return true
  end,
  on_use = function(self, event, target, player, data)
    player.room:setPlayerMark(player, "qiao_huyi_used-turn", 1)
    local cost = event:getCostData(self)
    if cost.use then C.useCard(player.room, player, cost.use)
    elseif cost.attacker:isAlive() and not cost.attacker:isRemoved() and cost.victim:isAlive()
      and not cost.victim:isRemoved() and H.inSiegeRelation(player, cost.attacker, cost.victim) then
      local use = askSlash(player.room, cost.attacker, cost.victim)
      if use and #use.tos == 1 and use.tos[1] == cost.victim then C.useCard(player.room, cost.attacker, use) end
    end
  end,
})

Fk:loadTranslationTable {
  ["qiao__skill_han014_2"] = "虎翼",
  ["#qiao_huyi-invite"] = "虎翼：是否令 %src 对被围攻的 %dest 使用一张【杀】？",
  [":qiao__skill_han014_2"] = "阵法技，每回合限一次，与你处于同一围攻关系的围攻角色对被围攻角色使用【杀】后，另一名围攻角色可以对被围攻角色使用一张【杀】。",
  ["#qiao__skill_han014_2-slash"] = "虎翼：对被围攻角色 %dest 使用一张【杀】",
}

return skill
