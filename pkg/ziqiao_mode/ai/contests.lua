-- Commit to a contest using the same public forecast that chooses the card.
-- At resolution the engine asks again, with the actual participants and hand.
local Pindian = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.pindian"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local D = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_decisions"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"

local M = {}
local mizhao, mouzhu, luyi = "ziqiao__skill_han001_2", "ziqiao__skill_han005_1", "ziqiao__skill_jinwu055_1"
local kannan, shidu = "ziqiao__skill_han017_1", "ziqiao__skill_jin008_2"
M.stages = {[mizhao] = "support", [mouzhu] = "disrupt", [kannan] = "attack_prep",
  [shidu] = "disrupt", [luyi] = "support"}

local function duel(ai, name, to)
  if not to or not ai:isEnemy(to) or not ai.player:canPindian(to) then return end
  if name == shidu and to:getHandcardNum() <= ai.player:getHandcardNum() then return end
  if name == "ziqiao__skill_shu015_2" and #to:getCardIds("he") < 2 then return end
  local _, score = Pindian.best(ai, {from = ai.player, tos = {to}, reason = name}, ai.player:getCardIds("h"))
  if score then return score - Diplomacy.resourceScore(ai, to, Removal.handLoss(ai, to)) end
end

function M.invoke(ai, key, fields)
  if key == "#ziqiao__skill_han008_1-invoke" then
    return (duel(ai, "ziqiao__skill_han008_1", D.player(ai, fields[3])) or 0) > 0
  elseif key == "#ziqiao__skill_shu015_2-invoke" then
    return (duel(ai, "ziqiao__skill_shu015_2", D.player(ai, fields[2])) or 0) > 0
  end
end

local function gift(ai)
  local p = ai.player
  local count = math.max(1, Fk.skills[mizhao]:getMinCardNum(p))
  local price = D.pay(ai, count, nil, function(id)
    return Cost.value(ai, id) - Fk:getCardById(id).number / 12
  end)
  if not price then return end
  local enemy = table.find(ai.room:getOtherPlayers(p), function(to) return ai:isEnemy(to) and not to:isKongcheng() end)
  return D.targets(ai, function(to)
    if ai:isFriend(to) and not to:isHandAreaSealed() then
      return D.draw(ai, to, count) + (enemy and Income.unknown(ai, p) or 0) - price
    end
  end)
end

local function luyiOffer(ai)
  local p, value, offer, first, second = ai.player, 0
  -- The displayed card cannot serve as our own pindian card. Other hands
  -- contribute only their public sizes to the estimate.
  for _, id in ipairs(ai:getEnabledCards()) do
    ai:selectCard(id, true)
    local card = Fk:getCardById(id)
    local rank = 0
    for _, other in ipairs(p:getCardIds("h")) do
      if other ~= id then rank = math.max(rank, Fk:getCardById(other).number) end
    end
    for _, a in ipairs(ai:getEnabledTargets()) do
      if ai:isFriend(a) then
        ai:selectTarget(a, true)
        for _, b in ipairs(ai:getEnabledTargets()) do
          if ai:isEnemy(b) then
            local n = b:getHandcardNum()
            local chance = a == p and ((rank - 1) / 13) ^ n or a:getHandcardNum() / (a:getHandcardNum() + n)
            local win = a == p and 0 or Cost.gainValue(ai, a, card) - Cost.value(ai, id)
            local lose = Diplomacy.resourceScore(ai, b, Cost.gainValue(ai, b, card)) - Cost.value(ai, id)
            local gain = Personality.binaryValue(ai, chance, win, lose)
              - Diplomacy.resourceScore(ai, b, Removal.handLoss(ai, b)) - D.draw(ai, a)
            if gain > value then value, offer, first, second = gain, id, a, b end
          end
        end
        ai:selectTarget(a, false)
      end
    end
    ai:selectCard(id, false)
  end
  if not offer then return end
  ai:selectCard(offer, true)
  ai:selectTarget(first, true)
  ai:selectTarget(second, true)
  return R.reply(ai)
end

local function act(ai, name)
  if name == mizhao then return gift(ai) end
  if name == luyi then return luyiOffer(ai) end
  if name == mouzhu then
    local p = ai.player
    return D.targets(ai, function(to)
      if not ai:isEnemy(to) or to:isKongcheng() then return end
      local risk = to:getHandcardNum() - 1 < p:getHandcardNum() + 1 and Health.damage(ai, 1) or 0
      if p.hp > 1 then risk = risk * 0.45 end
      return D.draw(ai, p) - Diplomacy.resourceScore(ai, to, Removal.handLoss(ai, to)) - risk
    end)
  end
  return D.targets(ai, function(to) return duel(ai, name, to) end)
end

function M.play(ai, name, stage, button)
  if not M.stages[name] or M.stages[name] ~= stage then return end
  ai:selectSkill(button, true)
  local reply = act(ai, name)
  if type(reply) == "table" then return reply end
  ai:unSelectAll()
end

function M.active(ai, skill, key, extra)
  if key == "#ziqiao__skill_han001_2-pindian" then
    return D.targets(ai, function(to)
      if ai:isEnemy(to) then return (D.slash(ai, to) or 0) + 1 / (1 + to:getHandcardNum()) end
    end, 1)
  elseif key == "#ziqiao__skill_han005_1-use" then
    return require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_view_as").nativeCard(ai, skill, extra)
  elseif key == "#ziqiao__skill_han005_1-discard" then
    return D.payment(ai, 1)
  elseif key == "#ziqiao__skill_han007_2-select" then
    local ids = ai:getEnabledCards()
    for _, id in ipairs(ids) do
      if table.contains(ai:getEnabledCards(), id) then ai:selectCard(id, true) end
    end
    return D.targets(ai, function(to)
      if ai:isFriend(to) and not to:isHandAreaSealed() then return D.draw(ai, to, 2 * #ids) + 1 / (1 + to:getHandcardNum()) end
    end)
  elseif key == "#ziqiao__skill_jin008_2-give" then
    return D.payment(ai, extra.min_num)
  elseif key == "#ziqiao__skill_qun015_1-target" then
    return D.targets(ai, function(to) return D.slash(ai, to) end)
  elseif key == "#ziqiao__skill_qun015_1-pindian" or key == "#ziqiao__skill_qun015_1-invoke"
    or key == "#ziqiao__skill_han010_1-pindian" or key == "#ziqiao__skill_han010_1-invoke" then
    local name = key:match("^#(.-)%-")
    return D.targets(ai, function(to) return duel(ai, name, to) end)
  end
end

function M.choice(ai, key)
  local current = ai.room.logic:getCurrentEvent()
  if key == "#ziqiao__skill_han008_1-slash" then
    local effect = current:findParent(GameEvent.SkillEffect, true)
    local to = effect and effect.data.who
    return to and (D.slash(ai, to) or 0) > 0 and "#ziqiao__skill_han008_1-yes" or "#ziqiao__skill_han008_1-no"
  elseif key == "#ziqiao__skill_han017_1-take" then
    local event = current:findParent(GameEvent.Pindian, true)
    local from = event and event.data.from
    local risk = from and ai:isEnemy(from) and from:getHandcardNum() > 0 and Health.damage(ai, 1) or 0
    return Income.unknown(ai, ai.player) > risk and key or "#ziqiao__skill_han017_1-decline"
  end
end

function M.poxi(ai, data)
  local extra = data.extra_data or {}
  if (extra.prompt or ""):startsWith("#ziqiao__skill_shu015_2-card:") then
    local to = D.player(ai, extra.to)
    local id = to and Removal.loot(ai, to, {card_data = data.data, visible_data = extra.visible_data})
    if id then return {id} end
  end
end

return M
