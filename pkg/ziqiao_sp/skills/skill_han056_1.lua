-- HAN056 笮融 · 浴佛
-- 每回合限一次，当你需要使用【桃】时，你可以将一名其他角色场上的一张黑桃牌当【桃】使用，
-- 然后你与其各摸一张牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han056_1",
  max_turn_use_time = 1,
}
skill.ziqiaoImplemented = true

local function otherSpadeFieldCards(player)
  local room = Fk:currentRoom()
  if not room or not player then return {} end
  local ids = {}
  for _, p in ipairs(room:getPresentPlayers()) do
    if p ~= player then
      for _, cid in ipairs(p:getCardIds("ej")) do
        local c = p:getVirtualEquip(cid) or Fk:getCardById(cid)
        if c and c.suit == Card.Spade then
          table.insert(ids, cid)
        end
      end
    end
  end
  return ids
end

local function canUseYufo(player)
  if player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then return false end
  return #otherSpadeFieldCards(player) > 0
end

skill:addEffect("viewas", {
  anim_type = "support",
  pattern = "peach",
  prompt = "#ziqiao__skill_han056_1-prompt",
  expand_pile = function(self, player)
    return otherSpadeFieldCards(player)
  end,
  card_filter = function(self, player, to_select, selected)
    if #selected > 0 then return false end
    return table.contains(otherSpadeFieldCards(player), to_select)
  end,
  view_as = function(self, player, cards)
    if #cards ~= 1 then return nil end
    if not table.contains(otherSpadeFieldCards(player), cards[1]) then return nil end
    local card = Fk:cloneCard("ziqiao__peach")
    card:addSubcard(cards[1])
    card.skillName = skill.name
    return card
  end,
  before_use = function(self, player, use)
    if use == nil or use.card == nil then return skill.name end
    local cid = use.card.subcards and use.card.subcards[1]
    if not cid or not table.contains(otherSpadeFieldCards(player), cid) then
      return skill.name
    end
    local owner = player.room:getCardOwner(cid)
    if owner == nil or owner == player then return skill.name end
    use.extra_data = use.extra_data or {}
    use.extra_data.ziqiao_yufo_owner = owner.id
  end,
  enabled_at_play = function(self, player)
    if not canUseYufo(player) then return false end
    local peach = Fk:cloneCard("ziqiao__peach")
    peach.skillName = skill.name
    return player:isWounded() and not player:prohibitUse(peach) and player:canUse(peach)
  end,
  enabled_at_response = function(self, player, response)
    if response or not canUseYufo(player) then return false end
    local peach = Fk:cloneCard("ziqiao__peach")
    peach.skillName = skill.name
    return not player:prohibitUse(peach)
  end,
})

skill:addEffect(fk.CardUseFinished, {
  is_delay_effect = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.card ~= nil
      and table.contains(data.card.skillNames or {}, skill.name)
      and data.extra_data ~= nil and data.extra_data.ziqiao_yufo_owner ~= nil
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    if SP.present(player) then
      player:drawCards(1, skill.name)
    end
    local owner = room:getPlayerById(data.extra_data.ziqiao_yufo_owner)
    if owner and SP.present(owner) then
      owner:drawCards(1, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han056_1-prompt"] = "浴佛：将一名其他角色场上的一张黑桃牌当【桃】使用，然后你与其各摸一张牌",
}

return skill
