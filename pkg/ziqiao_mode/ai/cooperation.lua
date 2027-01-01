local Array = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.array_summon"
local Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.adaptation"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Equipment = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.equipment"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local ViewAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.view_as"
local M = {}

local function actor(ai, fields, index)
  local id = tonumber(fields[index])
  return id and ai.room:getPlayerById(id)
end

local function selectCard(ai, id)
  if not id then return "" end
  ai:selectCard(id, true)
  return Requests.reply(ai)
end

local function staysInFaction(ai, kingdom)
  return not Ascension.population_blocks(ai.room, ai.player, kingdom)
end

function M.choice(ai, choices, fields)
  local key, player = fields[1], ai.player
  if key == "#ziqiao__skill_shu023_1-reveal" then
    return staysInFaction(ai, fields[4]) and Array.reveal(choices) or "Cancel"
  elseif key == "#ziqiao_jieshou-reveal" then
    local owner = actor(ai, fields, 2)
    if not owner then return "Cancel" end
    local kingdom = player:getMark("__heg_kingdom")
    local same = player.kingdom == "unknown" and kingdom == owner.kingdom and staysInFaction(ai, kingdom)
    local gain = Income.unknown(ai, player)
    local shared = Income.unknown(ai, owner)
    if same or Diplomacy.actionScore(ai, { [owner] = shared }, gain) > 0 then return Array.reveal(choices) end
    return "Cancel"
  elseif key == "#ziqiao__skill_wei032_3-request_use" then
    local effect = Damage.effect(ai, player)
    return effect and Damage.acceptIncoming(ai, effect, 0) and "cancel" or "request"
  end
end

local function fuliCard(ai, ids, owner)
  local hand = ai.player:getCardIds("h")
  return Requests.bestCard(ids, function(id)
    local card = Fk:getCardById(id)
    local price = Cost.value(ai, id)
    local lock = 0
    for _, other in ipairs(hand) do
      if other ~= id and Fk:getCardById(other).suit == card.suit then
        lock = lock + Cost.holdValue(ai, other)
      end
    end
    local gain = owner and Diplomacy.resourceScore(ai, owner, Cost.gainValue(ai, owner, card)) or 0
    if owner == ai.player then gain = price end
    return gain - price - lock
  end)
end

local function chainWorth(ai, owner)
  local player = ai.player
  local gain = Income.unknown(ai, player) + Income.unknown(ai, owner)
  local risk = 0
  for _, other in ipairs(ai.room:getPresentPlayers()) do
    if other ~= player and other.chained and ai:isFriend(other) then
      risk = risk + Health.harm(ai, other, 1)
      if player.hp + player.shield <= 1 or other.hp + other.shield <= 1 then return false end
    end
  end
  return gain > risk / 2
end

function M.invoke(ai, key, fields)
  local player = ai.player
  if key == "#ziqiao-xinggong-chain" then
    local owner = actor(ai, fields, 3)
    return owner ~= nil and chainWorth(ai, owner)
  elseif key == "#ziqiao_jiecao-aid" then
    local dying = actor(ai, fields, 2)
    return dying ~= nil and Diplomacy.resourceScore(ai, dying, Health.recovery(ai, dying, 1)) > 0
      and not player:isHandAreaSealed()
  elseif key == "#ziqiao__skill_jin016_1-invoke" then
    local owner = actor(ai, fields, 2)
    local _, swing = fuliCard(ai, player:getCardIds("h"), owner)
    return not player:isHandAreaSealed() and Income.unknown(ai, player) + (swing or 0) > 0
  elseif key == "#ziqiao__skill_wei032_3-invoke" then
    local target = actor(ai, fields, 2)
    if not target or not ai:isFriend(target) then return false end
    local effect = Damage.effect(ai, target)
    local reply = ViewAs.previewAnswer(ai, "jink", "AskForResponseCard", {
      skillName = "ziqiao__skill_wei032_3", pattern = "jink",
    })
    local price = Equipment.armourJinkResponseCost(ai)
    if reply then
      local cost = type(reply.card) == "number" and Cost.holdValue(ai, reply.card) or 0
      price = math.min(price or cost, cost)
    end
    if not price then return false end
    if not effect then return true end
    local damage = Damage.incoming(ai, effect, target)
    return -Damage.positionValue(ai, damage) > price
  end
end

-- Evaluate card and recipient together because the legal target list follows the card selection.
local function distribute(ai, freeUse)
  local bestCard, bestTarget, best = nil, nil, 0
  for _, id in ipairs(ai:getEnabledCards()) do
    local card = Fk:getCardById(id)
    ai:selectCard(id, true)
    for _, to in ipairs(ai:getEnabledTargets()) do
      if ai:isFriend(to) and not to:isHandAreaSealed() then
        local gain = Cost.gainValue(ai, to, card)
        if freeUse then
          if card.trueName == "slash" then
            for _, victim in ipairs(ai.room:getPresentPlayers()) do
              if ai:isEnemy(victim) and to:canUseTo(card, victim, { bypass_times = true }) then
                gain = math.max(gain, Cards.attackValue(ai, card, victim, nil, to) or 0)
              end
            end
          end
          if not card.is_passive or not to:isKongcheng() then gain = gain + Income.unknown(ai, to) / 2 end
        else
          gain = gain + Income.unknown(ai, ai.player)
        end
        local value = ai:supportScore(to, gain - Cost.value(ai, id))
        if value > best then bestCard, bestTarget, best = id, to, value end
      end
    end
    ai:selectCard(id, false)
  end
  if not bestCard then return "" end
  ai:selectCard(bestCard, true)
  ai:selectTarget(bestTarget, true)
  return Requests.reply(ai)
end

local function gongqin(ai, dying)
  local preferSuits = dying and Diplomacy.resourceScore(ai, dying, Health.recovery(ai, dying, 1)) > 0
  local ids = ai:getEnabledCards()
  local suits, cheapest = {}, {}
  for _, id in ipairs(ids) do
    local suit = Fk:getCardById(id).suit
    if suit ~= Card.NoSuit and (not cheapest[suit] or Cost.value(ai, id) < Cost.value(ai, cheapest[suit])) then
      cheapest[suit] = id
    end
  end
  for _, suit in ipairs({Card.Spade, Card.Club, Card.Heart, Card.Diamond}) do
    if cheapest[suit] then table.insert(suits, cheapest[suit]) end
  end
  if preferSuits and #suits == 4 then
    for _, id in ipairs(suits) do ai:selectCard(id, true) end
  else
    Cost.discard(ai, 4)
  end
  return Requests.reply(ai)
end

local pile = "ziqiao_zilei_assets"
local function typeCounts(ids)
  local counts = {}
  for _, id in ipairs(ids) do
    local kind = Fk:getCardById(id).type
    counts[kind] = (counts[kind] or 0) + 1
  end
  return counts
end

local function putAssets(ai, owner)
  if not owner then return "" end
  local old = owner:getPile(pile)
  local counts = typeCounts(old)
  local _, refund = Requests.bestCard(old, function(id) return Cost.gainValue(ai, ai.player, Fk:getCardById(id)) end)
  for i = 1, 2 do
    local id, gain = Requests.bestCard(ai:getEnabledCards(), function(cid)
      local kind = Fk:getCardById(cid).type
      local newType = not counts[kind] and Income.unknown(ai, owner) or 0
      return newType + (i == 1 and (refund or 0) or 0) - Cost.value(ai, cid)
    end)
    if not id or gain <= 0 then break end
    ai:selectCard(id, true)
    counts[Fk:getCardById(id).type] = (counts[Fk:getCardById(id).type] or 0) + 1
  end
  return Requests.reply(ai)
end

function M.poxi(ai, data)
  if not data.extra_data or data.extra_data.prompt ~= "#ziqiao_zilei-take" then return end
  local owner = ai.room:getPlayerById(data.extra_data.to)
  local counts = typeCounts(owner:getPile(pile))
  local id, gain = Requests.bestCard(Requests.publicCards({ card_data = data.data }), function(cid)
    local card = Fk:getCardById(cid)
    local breaksSet = counts[Card.TypeBasic] and counts[Card.TypeTrick] and counts[Card.TypeEquip]
      and counts[card.type] == 1
    return Cost.gainValue(ai, ai.player, card) - (breaksSet and Health.baseUnit(ai) or 0)
  end)
  return gain and gain > 0 and { id } or {}
end

function M.active(ai, key, fields, extra)
  local player = ai.player
  if key == "#ziqiao__skill_shu023_1-give" then return distribute(ai, true) end
  if key == "#ziqiao_yanhang-give" then return distribute(ai, false) end
  if key == "#ziqiao_zilei-put" then return putAssets(ai, actor(ai, fields, 3)) end
  if key == "#ziqiao_gongqin-discard" then return gongqin(ai, actor(ai, fields, 3)) end
  if key == "#ziqiao__skill_jin016_1-card" then
    return selectCard(ai, fuliCard(ai, ai:getEnabledCards(), actor(ai, fields, 2)))
  end
  if key == "#ziqiao__skill_han011_1-discard" or key == "#ziqiao__skill_han011_1-target_discard" then
    local payingFirst = key == "#ziqiao__skill_han011_1-discard"
    local event = payingFirst and Requests.context(ai, "ziqiao__skill_han011_1")
    local other = payingFirst and event and event.target or actor(ai, fields, 2)
    if not other then return "" end
    local gain = Health.recovery(ai, player, 1) + Diplomacy.resourceScore(ai, other, Health.recovery(ai, other, 1))
    local count = 3 - (tonumber(fields[4]) or 0)
    local trust = Diplomacy.allianceTrust(ai, other)
    local function price(bot, id)
      local normal = Cost.value(bot, id)
      if trust <= 0 or Fk:getCardById(id).trueName == "peach" then return normal end
      -- 只需补齐差额时，以实际留牌损失衡量。临时盟友按信任程度折算。
      local weight = ai:isFriend(other) and 1 or trust
      return normal + weight * (Cost.holdValue(bot, id) - normal)
    end
    if payingFirst and trust > 0 then
      local costs = table.map(ai:getEnabledCards(), function(id) return price(ai, id) end)
      table.sort(costs)
      local available = other:getHandcardNum() + #other:getCardIds("e")
      local total, best = 0, math.huge
      for n = 1, math.min(3, #costs) do
        total = total + costs[n]
        local remaining = 3 - n
        local estimate = total + remaining * Diplomacy.pointsPerCard / trust
        if remaining <= available and estimate < best then count, best = n, estimate end
      end
    end
    if count <= 0 or gain <= 0 or count > #ai:getEnabledCards() then return "" end
    if not payingFirst and trust > 0 then
      gain = gain + trust * Diplomacy.pointsPerCard * Diplomacy.supportWeight(ai, other)
    end
    return Cost.discard(ai, count, gain, false, price) and Requests.reply(ai) or ""
  end
  if key == "#ziqiao__skill_jin004_1-give-invoke" or key == "#ziqiao__skill_jin004_1-discard-invoke" then
    local event = ai.room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
    local gain = event and Adaptation.tongfaValue(ai, event.data) or 0
    if gain <= 0 then return "" end
    local owner = actor(ai, fields, 2)
    local id, value = Requests.bestCard(ai:getEnabledCards(), function(cid)
      local gift = owner and Diplomacy.resourceScore(ai, owner, Cost.gainValue(ai, owner, Fk:getCardById(cid))) or 0
      return gain + gift - Cost.value(ai, cid)
    end)
    return selectCard(ai, value and value > 0 and id)
  end
end

function M.play(ai, name, button)
  if name ~= "ziqiao__skill_wei037_1" then return end
  local choices = Fk.skills[name]:getSkeleton().ziqiaoDirectOptions(ai.player)
  local chain, reset = "ziqiao-xinggong-chain", "ziqiao-xinggong-reset"
  local choice
  if table.contains(choices, chain) and (chainWorth(ai, ai.player) and not ai.player.chained
    or table.find(ai.room:getOtherPlayers(ai.player), function(to)
      return ai:isFriend(to) and not to.chained and not to:isHandAreaSealed()
    end)) then choice = chain
  elseif table.contains(choices, reset) then choice = reset end
  if choice then
    ai:selectSkill(button, true)
    ai.handler:updateInteraction(choice)
    local reply = Requests.reply(ai)
    if reply ~= "" then return reply end
    ai:unSelectAll()
  end
end

return M
