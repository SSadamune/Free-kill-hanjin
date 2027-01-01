-- QUN022B 郭氾 · 伺盗
-- 每回合限一次，当你于一回合内连续对一名其他角色使用至少两张同色牌后，
-- 你可以将一张手牌当【顺手牵羊】对其使用。
local CardUseTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun022b_2",
}
skill.ziqiaoImplemented = true

local function consecutiveTargets(room, player, data)
  if player == nil or not SP.present(player) or data == nil or data.card == nil then
    return {}
  end
  local curEvt = room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
  if curEvt == nil then return {} end
  local uses = room.logic:getEventsOfScope(GameEvent.UseCard, 999, function(e)
    return e.data ~= nil and e.data.from == player and e.data.card ~= nil
  end, Player.HistoryTurn)
  local prevEvt
  for i, e in ipairs(uses) do
    if e == curEvt then
      prevEvt = i > 1 and uses[i - 1] or nil
      break
    end
  end
  if prevEvt == nil or prevEvt.data == nil or prevEvt.data.card == nil then
    return {}
  end
  -- 同色包括同红、同黑以及飞熊军连续两张无色虚拟牌（Card.NoColor == Card.NoColor）。
  if prevEvt.data.card.color ~= data.card.color then return {} end
  local prevSet = {}
  for _, p in ipairs(prevEvt.data.tos or {}) do
    if p and p.id then prevSet[p.id] = true end
  end
  local proto = Fk:cloneCard("ziqiao__snatch")
  proto.skillName = skill.name
  local targets = {}
  for _, to in ipairs(data.tos or {}) do
    if to and to ~= player and prevSet[to.id] and SP.present(to)
      and #to:getCardIds("hej") > 0 and not player:isProhibited(to, proto) then
      table.insertIfNeed(targets, to)
    end
  end
  return targets
end

local function usableHandCards(player, targets)
  local hand = player:getCardIds("h")
  if #hand == 0 or #targets == 0 then return {} end
  return table.filter(hand, function(cid)
    local card = Fk:cloneCard("ziqiao__snatch")
    card:addSubcard(cid)
    card.skillName = skill.name
    if player:prohibitUse(card) then return false end
    for _, to in ipairs(targets) do
      if not player:isProhibited(to, card) then return true end
    end
    return false
  end)
end

skill:addEffect(fk.CardUseFinished, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) or not SP.present(player) then
      return false
    end
    if player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then return false end
    local targets = consecutiveTargets(player.room, player, data)
    return #usableHandCards(player, targets) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local targets = consecutiveTargets(room, player, data)
    local cards = usableHandCards(player, targets)
    if #targets == 0 or #cards == 0 then return false end
    if #targets == 1 then
      local to = targets[1]
      local picked = room:askToCards(player, {
        min_num = 1,
        max_num = 1,
        include_equip = false,
        pattern = tostring(Exppattern { id = cards }),
        skill_name = skill.name,
        cancelable = true,
        prompt = "#ziqiao__skill_qun022b_2-single::" .. to.id,
      })
      if not picked or #picked ~= 1 or not table.contains(cards, picked[1]) then
        return false
      end
      event:setCostData(self, { card = picked[1], to = to })
      return true
    end
    local use = CardUseTargets.selectVirtualCard(room, player, {
      name = "ziqiao__snatch",
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun022b_2-multi",
      card_filter = { n = 1, cards = cards },
      cancelable = true,
      extra_data = {
        bypass_distances = true,
        exclusive_targets = table.map(targets, Util.IdMapper),
      },
      policy = CardUseTargets.bypassDistance {
        names = { "ziqiao__snatch" },
        min_targets = 1,
        max_targets = 1,
      },
    })
    if not use then return false end
    event:setCostData(self, { use = use })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self)
    if not cost then return end
    if cost.use then
      room:useCard(cost.use)
      return
    end
    local to = cost.to
    local cid = cost.card
    if not to or not SP.present(to) or not cid or not table.contains(player:getCardIds("h"), cid) then
      return
    end
    CardUseTargets.useVirtualCard(room, player, "ziqiao__snatch", { cid }, { to }, skill.name, true,
      { bypass_distances = true },
      CardUseTargets.bypassDistance {
        names = { "ziqiao__snatch" },
        min_targets = 1,
        max_targets = 1,
      })
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun022b_2-single"] = "伺盗：你可以将一张手牌当【顺手牵羊】对 %dest 使用",
  ["#ziqiao__skill_qun022b_2-multi"] = "伺盗：你可以将一张手牌当【顺手牵羊】对一名连续指定的目标使用",
}

return skill
