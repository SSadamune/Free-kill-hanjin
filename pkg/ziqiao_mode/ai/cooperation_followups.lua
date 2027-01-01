local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local General = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_value"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Material = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local Wu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
local M = {}

-- The replacement candidates are drawn only after consent. A general with two
-- ordinary usable skills is the baseline for a voluntary, unknown deputy.
local function changeDeputy(ai)
  return General.value(ai, Exchange.actualGeneral(ai.player, true), ai.player, true) < 4
end

function M.choice(ai, choices, fields)
  if fields[1] == "#ziqiao__skill_shu022_2-change" then return changeDeputy(ai) and "changeDeputy" or "Cancel" end
  if fields[1] == "#ziqiao__skill_qun001_1-exchange" then
    local owner = ai.room:getPlayerById(tonumber(fields[3]))
    local incoming = fields[4]
    if not owner or not Fk.generals[incoming] then return "Cancel" end
    local deputy = owner.deputyGeneral == incoming
    return Requests.bestOutcome(choices, function(label)
      if label == "Cancel" then return end
      local slot = label == "#ziqiao__skill_qun001_1-deputy"
      local old = Exchange.publicGeneral(ai.player, slot)
      local own = General.value(ai, incoming, ai.player, slot) - General.value(ai, old, ai.player, slot)
      local other = General.value(ai, old, owner, deputy) - General.value(ai, incoming, owner, deputy)
      return Diplomacy.actionScore(ai, {[owner] = other}, own)
    end, 0) or "Cancel"
  end
end

local function drawReplacement(ai, owner, offered, visibility)
  local ids = offered or owner:getCardIds("hej")
  local values = {}
  for _, id in ipairs(ids) do
    local area = ai.room:getCardArea(id)
    if area ~= Card.PlayerEquip or not Wu.isPubliclyProtectedTreasure(owner, ai.player, id) then
      local known = area ~= Card.PlayerHand or ((not visibility or visibility[tostring(id)] ~= false)
        and ai.player:cardVisible(id))
      local card = known and Fk:getCardById(id)
      local gain = card and Cost.gainValue(ai, ai.player, card) or Income.unknown(ai, ai.player)
      local loss = card and Cost.gainValue(ai, owner, card) or Income.unknown(ai, owner)
      local change = -loss
      if area == Card.PlayerJudge then
        local trick = owner:getVirtualEquip(id) or card
        change = Removal.judgeValue(ai, owner, trick, true) or 0
      end
      values[#values + 1] = {id = id, score = Diplomacy.actionScore(ai, {[owner] = change}, gain)}
    end
  end
  table.sort(values, function(a, b) return a.score > b.score end)
  if #values >= 2 then return {values[1].id, values[2].id}, values[1].score + values[2].score end
end

function M.poxi(ai, data)
  local extra = data.extra_data or {}
  if (extra.prompt or ""):split(":")[1] == "#ziqiao-canshi-cards" then
    local owner = ai.room:getPlayerById(extra.to)
    return drawReplacement(ai, owner, Requests.publicCards({card_data = data.data}), extra.visible_data)
  end
end

local function huimingGain(ai, player, ids)
  if player:isHandAreaSealed() or player.hp + player.shield <= 1 then return 0 end
  local gain = 0
  for _, id in ipairs(ids) do gain = gain + Cost.gainValue(ai, player, Fk:getCardById(tonumber(id))) end
  return gain - Health.harm(ai, player, 1)
end

function M.arrange(ai, data)
  local target = ai.room.current
  if not target or not ai:isFriend(target) then return end
  local top, bottom = {}, {}
  for _, id in ipairs(table.connect(table.unpack(data.cards))) do
    table.insert(Material.isDamageCard(Fk:getCardById(id)) and bottom or top, id)
  end
  if #bottom > 0 and huimingGain(ai, target, bottom) > 0 then return {top, bottom} end
end

local function currentUse(ai)
  local event = ai.room.logic:getCurrentEvent()
  local use = event and event:findParent(GameEvent.UseCard, true)
  return use and use.data
end

function M.invoke(ai, key, fields)
  local player = ai.player
  if key == "#ziqiao_qinqing-change" then return changeDeputy(ai) end
  if key == "#ziqiao_shezhao-change" then
    local best = Requests.bestOutcome((fields[4] or ""):split("+"), function(name)
      if Fk.generals[name] then return General.value(ai, name, player, false) end
    end, General.value(ai, Exchange.actualGeneral(player, false), player, false) - Health.harm(ai, player, 0, 1))
    return best ~= nil
  elseif key == "#ziqiao_huiming-damage" then
    return fields[4] ~= nil and huimingGain(ai, player, fields[4]:split("+")) > 0
  elseif key == "#ziqiao-canshi-other" then
    local owner = ai.room:getPlayerById(tonumber(fields[3]))
    local _, gain = drawReplacement(ai, owner)
    return gain ~= nil and gain > Income.drawValue(ai, player, tonumber(fields[4]) or 1)
  elseif key == "#ziqiao__skill_jin005_1-invoke" then
    local use = currentUse(ai)
    if not use or not use.card then return false end
    local ice = Fk:cloneCard("ziqiao__ice__slash", use.card.suit, use.card.number)
    local net = 0
    for _, to in ipairs(use.tos or {}) do
      local before = Damage.assess(ai, to, Damage.cardAmount(use.card, use), Damage.cardNature(use.card, use), {source = player, card = use.card})
      local after = Damage.assess(ai, to, Damage.cardAmount(ice, use), Damage.cardNature(ice), {source = player, card = ice})
      local value = Damage.positionValue(ai, after)
      if ai:isEnemy(to) then value = math.max(value, Removal.iceValue(ai, to) or value) end
      net = net + value - Damage.positionValue(ai, before)
    end
    return net >= 0
  end
end

local function burning(ai, caster)
  local skill = Fk.skills.ziqiao__skill_wu007_2:getSkeleton()
  local victims = skill.ziqiaoBurningTargets(caster)
  if #victims == 0 then return end
  local outcome = Damage.group(ai, Fk:cloneCard("ziqiao__burning_camps"), victims, caster)
  return Damage.positionValue(ai, outcome), #victims
end

function M.active(ai, key, fields, extra)
  if key == "#ziqiao_shujian-give" then
    local owner = ai.room:getPlayerById(tonumber(fields[3]))
    local gain = Diplomacy.resourceScore(ai, owner, Health.recovery(ai, owner, 1))
    local function price(_, id)
      local gift = owner:isHandAreaSealed() and 0 or Cost.gainValue(ai, owner, Fk:getCardById(id))
      return Cost.value(ai, id) - Diplomacy.resourceScore(ai, owner, gift)
    end
    local selected = Cost.select(ai, 3, nil, nil, nil, price)
    for _, id in ipairs(ai:getSelectedCards()) do gain = gain - price(ai, id) end
    return selected and gain > 0 and Requests.reply(ai) or ""
  elseif key == "#ziqiao_qinqing-recast" then
    if Cost.select(ai, 1) then return Requests.reply(ai) end
    return ""
  elseif key == "#ziqiao_qinqing-target" then
    return Requests.targets(ai, function(to)
      if ai:isFriend(to) and not to:isHandAreaSealed() then
        return Income.unknown(ai, to) + math.min(3, to:getHandcardNum())
      end
    end)
  elseif key == "#ziqiao_shezhao-target" then
    local jian = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.recommendations"
    local names = ai.player:getTableMark(jian.mark)
    return Requests.targets(ai, function(to)
      local before = General.value(ai, Exchange.publicGeneral(to, false), to, false)
      local change = -Health.harm(ai, to, 0, 1)
      if to.general == "anjiang" then return end
      if not Exchange.isLordGeneral(to.general) then
        for _, name in ipairs(names) do
          if table.contains(jian.kingdoms(ai.room, name), to.kingdom) then
            change = math.max(change, General.value(ai, name, to, false) - before)
          end
        end
      end
      local gain = Diplomacy.resourceScore(ai, to, change)
      if gain > 0 then return gain end
    end)
  elseif key == "#ziqiao_shujian-cost" then
    local to = ai.room:getPlayerById(tonumber(fields[3]))
    local budget = Diplomacy.resourceScore(ai, to, Income.unknown(ai, to))
    return budget > 0 and Cost.discard(ai, 1, budget) and Requests.reply(ai) or ""
  elseif key == "#ziqiao__skill_wu007_2-minor" then
    return Requests.targets(ai, function(to)
      if not ai:isFriend(to) then return end
      local gain, count = burning(ai, to)
      if gain and gain > 0 and to:getHandcardNum() + #to:getCardIds("e") + #to:getHandlyIds(false) >= count then return gain end
    end)
  elseif key == "#ziqiao__skill_wu007_2-burn" then
    local gain, count = burning(ai, ai.player)
    return gain and gain > 0 and count == tonumber(fields[4]) and Cost.select(ai, count, gain) and Requests.reply(ai) or ""
  elseif key == "#ziqiao_guangao-add" then
    local use = currentUse(ai)
    return Requests.targets(ai, function(to)
      if ai:isFriend(to) and to:hasShownSkill("ziqiao__skill_weiwu080_1") and to:getHandcardNum() % 2 == 0 then
        return Income.unknown(ai, to)
      end
      if use and ai:isEnemy(to) and not (to:hasShownSkill("ziqiao__skill_weiwu080_1") and to:getHandcardNum() % 2 == 0) then
        return Cards.extraTarget(ai, use, to)
      end
    end)
  elseif key == "#ziqiao__skill_jin005_1-follow" then
    return Requests.targets(ai, function(to)
      if ai:isFriend(to) and to.chained or ai:isEnemy(to) and not to.chained then return 1 end
    end, 2)
  elseif key == "#ziqiao-canshi-choose" then
    return Requests.targets(ai, function(to)
      local _, value = drawReplacement(ai, to)
      if value and value > Income.drawValue(ai, ai.player, tonumber(fields[4]) or 1) then return value end
    end)
  elseif key == "#ziqiao-lingduo-use" then
    return require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_view_as").nativeCard(ai, "virtual_viewas", extra)
  end
end

return M
