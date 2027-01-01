local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Defense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local Pindian = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.pindian"
local ViewAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.view_as"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local H = require "packages.hegemony.util"
local CardSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.board"
local SunChen = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"

local M = {}
local fuxiao, daoyun, doubleDuel = "ziqiao__skill_wei086_1", "ziqiao__skill_wei086_2", "ziqiao__skill_wujin046_1"
local mijiao, pindian, wunan = "ziqiao__skill_qunwei048_1", "ziqiao__skill_han042_2", "ziqiao__retinue_skill_wunan_jun"
local huaiyi, huaier = "ziqiao__skill_qunweiwu035_1", "ziqiao__skill_am_qunweiwu035_1"
local xingzhu, huilan, assets = "ziqiao__skill_wu038_1", "ziqiao__skill_wujin080_2", "ziqiao__skill_shuhan058_2"
local recover, shili, guixin = "ziqiao__skill_jinqun078_2", "ziqiao__buchen_shili&", "ziqiao__buchen_guixin&"
local shiliReason = "ziqiao__skill_qunwu254_2"
local guixinRoot = "ziqiao__skill_weihan088_1"
local xieshu, duyun, command = "ziqiao__skill_weishujin028_1", "ziqiao__skill_shuqun038_1", "ziqiao__skill_wu042_2"
local shilu = "ziqiao__skill_am_wu122_1"
local fenao = "ziqiao__skill_shuqun072_1"

local stages = {
  [fuxiao] = "support", [daoyun] = "damage", [doubleDuel] = "damage", [mijiao] = "disrupt",
  [pindian] = "disrupt", [huaiyi] = "disrupt", [huaier] = "disrupt", [xingzhu] = "recast",
  [huilan] = "damage", [assets] = "disrupt", [recover] = "support", [shili] = "disrupt", [guixin] = "draw",
  [xieshu] = "disrupt", [duyun] = "draw", [command] = "damage",
  [shilu] = "last",
  [fenao] = "draw",
}

function M.playsAt(name, stage)
  return stage ~= nil and stages[name] == stage
end

local function damageValue(ai, target, source, nature)
  return Damage.enemyValue(ai, target, 1, nature or fk.NormalDamage, { source = source or ai.player })
end

local function fuxiaoDraw(ai, target)
  local maximum = 0
  for _, other in ipairs(ai.room:getPresentPlayers()) do maximum = math.max(maximum, math.min(5, other:getHandcardNum())) end
  local count = math.max(0, maximum - target:getHandcardNum())
  return Diplomacy.resourceScore(ai, target, Income.drawValue(ai, target, count))
end

local function mijiaoValue(ai, target)
  local diff = ai.player:getHandcardNum() - target:getHandcardNum()
  if diff > 0 then
    local draw = Income.drawValue(ai, target, diff)
    local alone = Diplomacy.resourceScore(ai, target, draw)
    local outcome = Damage.assess(ai, target, 1, fk.ThunderDamage, { source = ai.player })
    if draw <= 0 or not Damage.worth(outcome) then return alone end
    local changes = { [target] = draw }
    local own = Damage.addPositionChanges(outcome, changes, 1)
    return math.max(alone, Diplomacy.actionScore(ai, changes, own))
  elseif diff < 0 then
    local loss = Removal.discardLoss(ai, target, -diff)
    local recovery = Health.recovery(ai, target, 1)
    return math.max(Diplomacy.resourceScore(ai, target, -loss),
      Diplomacy.resourceScore(ai, target, recovery - loss))
  end
end

local function chooseContest(ai, opponent, ids, reason, initiator)
  local hand = opponent:getHandcardNum()
  if hand == 0 then return end
  local own = ai.player
  return Requests.bestCard(ids, function(id)
    local number = math.max(0, Fk:getCardById(id).number)
    local notLose = (number / 13) ^ hand
    local win = number > 0 and ((number - 1) / number) ^ hand or 0
    local gain = hand > 1 and Removal.handLoss(ai, opponent, hand - 1) + Income.unknown(ai, own) or 0
    local loss = own:getHandcardNum() > 1 and Removal.handLoss(ai, own, own:getHandcardNum() - 1)
      + Income.unknown(ai, opponent) or 0
    if #opponent:getCardIds("e") > 0 then gain = math.max(gain, Income.unknown(ai, own) + 3) end
    if #own:getCardIds("e") > 0 then loss = math.max(loss, Income.unknown(ai, opponent) + 3) end
    local extra = reason == pindian and initiator and 0.5 * Income.unknown(ai, own) or 0
    local tie = 0
    if reason == shiliReason then
      gain = initiator and 3 or Income.unknown(ai, own)
      loss = initiator and Income.unknown(ai, opponent) or 3
      if ai:isFriend(opponent) then gain, loss = -gain, -loss end
      tie = initiator and gain or -loss
    else
      if ai:isFriend(opponent) then gain, loss = 0, 0 end
    end
    return Personality.binaryValue(ai, notLose, win * gain + (1 - win) * tie, -loss) + extra - Cost.value(ai, id)
  end)
end

local function contestTarget(ai, target, reason)
  if not ai:isEnemy(target) then return end
  local _, value = chooseContest(ai, target, ai.player:getCardIds("h"), reason, true)
  if value and value > 0.5 then return ai:hostileScore(target, value) end
end

local function huilanValue(ai, target, bonus)
  if not ai:isFriend(target) then return end
  local slash, best, canHurtFriend = Fk:cloneCard("ziqiao__slash"), 0, false
  slash.skillName = huilan
  for _, to in ipairs(slash:getAvailableTargets(target, { bypass_times = true })) do
    best = math.max(best, Cards.attackValue(ai, slash, to, nil, target, bonus) or 0)
    if ai:isFriend(to) then canHurtFriend = true end
  end
  if best > 0 then return ai:supportScore(target, best + 0.5) end
  if not canHurtFriend then return 0.5 end
end

local function guixinValue(ai, target)
  if not ai:isEnemy(target) then return end
  for _, owner in ipairs(ai.room:getPresentPlayers()) do
    if owner ~= ai.player and ai:isFriend(owner) and owner:hasShownSkill(guixinRoot)
      and (owner == target or owner:distanceTo(target) <= 1) then
      return Diplomacy.actionScore(ai, Income.befriendChanges(ai, ai.player, { target }), 0)
    end
  end
end

local function huaiPlan(ai, name)
  local costs = {}
  local red, black = false, false
  for _, id in ipairs(ai.player:getCardIds("h")) do
    local color = Fk:getCardById(id):getColorString()
    red, black = red or color == "red", black or color == "black"
    if (color == "red" or color == "black") and not ai.player:prohibitDiscard(id) then
      local bucket = costs[color] or { count = 0, cost = 0 }
      bucket.count, bucket.cost = bucket.count + 1, bucket.cost + Cost.value(ai, id)
      costs[color] = bucket
    end
  end
  if name == huaiyi and not (red and black) then return end
  local values = {}
  for _, to in ipairs(ai.room:getPresentPlayers()) do
    if ai:isEnemy(to) then
      local _, value = Removal.pick(ai, to, "he", true)
      if value then table.insert(values, name == huaiyi and value or math.min(value, 2 * Income.unknown(ai, ai.player))) end
    end
  end
  table.sort(values, function(a, b) return a > b end)
  local best, color
  for _, key in ipairs({ "red", "black" }) do
    local bucket = costs[key]
    if bucket then
      local total = -bucket.cost
      local limit = math.min(bucket.count, #values)
      for i = 1, limit do total = total + values[i] end
      if name == huaiyi and limit >= 2 then total = total - Health.harm(ai, ai.player, 0, 1) end
      if not best or total > best then best, color = total, key end
    end
  end
  return color, best
end

local function xieshuValue(ai, user)
  if not ai:isFriend(user) then return end
  local card = Fk:cloneCard("ziqiao__befriend_attacking")
  local recipients = card:getAvailableTargets(user)
  if #recipients == 0 then return end
  local _, gift = Cards.bestCandidate(ai, recipients, function(to)
    return Diplomacy.actionScore(ai, Income.befriendChanges(ai, user, { to }), 0)
  end)
  local damage
  for _, to in ipairs(ai.room:getPresentPlayers()) do
    if to ~= user and H.compareKingdomWith(user, to) then
      local score = Damage.positionValue(ai, Damage.assess(ai, to, 1, fk.NormalDamage, { source = user }))
      damage = damage and math.max(damage, score) or score
    end
  end
  local value = gift + (damage or 0)
  if value > 1 then return value end
end

local function relay(ai)
  local seats = ai.room:getPresentPlayers()
  local best, direction, targets = 0, nil, nil
  for _, branch in ipairs({ { "ziqiao_duyun_next", Player.getNextAlive }, { "ziqiao_duyun_previous", Player.getLastAlive } }) do
    local option, step = table.unpack(branch)
    local valueBySeat = {}
    for _, from in ipairs(seats) do
      local to, value = step(from), 0
      if not from:isKongcheng() then
        local cost = Removal.discardLoss(ai, from, 1)
        if ai:isFriend(from) then value = value - cost elseif ai:isEnemy(from) then value = value + cost end
        local gift = Income.unknown(ai, to)
        if ai:isFriend(to) then value = value + gift elseif ai:isEnemy(to) then value = value - gift end
      end
      valueBySeat[from] = value
    end
    for _, start in ipairs(seats) do
      local current, score, selected = start, 0, {}
      for n = 1, #seats do
        table.insert(selected, current)
        score = score + valueBySeat[current]
        if n >= 2 and score > best + 0.5 then
          best, direction, targets = score, option, table.simpleClone(selected)
        end
        current = step(current)
        if not valueBySeat[current] then break end
      end
    end
  end
  if not direction then return end
  ai.handler:updateInteraction(direction)
  return Requests.targets(ai, function(to)
    if table.contains(targets, to) then return 1 end
  end, #targets)
end

local function xingzhuPlay(ai)
  local p = ai.player
  ai.handler:updateInteraction("ziqiao_xingzhu_use")
  local best, target, gain = nil, nil, 0
  local card = Fk:cloneCard("ziqiao__fight_together")
  for _, id in ipairs(ai:getEnabledCards()) do
    ai:selectCard(id, true)
    local cost = Cost.value(ai, id)
    local recast = math.max(0, Income.unknown(ai, p) - Cost.replacementValue(ai, id))
    for _, representative in ipairs(ai:getEnabledTargets()) do
      local changes = {}
      for _, to in ipairs(ai.room:getPresentPlayers()) do
        if H.isBigKingdomPlayer(to) == H.isBigKingdomPlayer(representative)
          and not p:isProhibited(to, card) then
          changes[to] = to.chained and Income.drawValue(ai, to, 1) or -(to.hp <= 1 and 4 or 2)
        end
      end
      local value = Diplomacy.actionScore(ai, changes, -cost)
      if value > gain and value > recast then best, target, gain = id, representative, value end
    end
    ai:selectCard(id, false)
  end
  if best then
    ai:selectCard(best, true)
    ai:selectTarget(target, true)
    return Requests.reply(ai)
  end
  ai.handler:updateInteraction("recast")
  if Cost.select(ai, 1, Income.unknown(ai, p), nil, nil, Cost.replacementValue) then return Requests.reply(ai) end
end

local function doubleDuelPlay(ai)
  if not Cost.select(ai, 2) then return end
  local card = Fk:cloneCard("ziqiao__duel")
  card:addSubcards(ai:getSelectedCards())
  local cost = 0
  for _, id in ipairs(ai:getSelectedCards()) do cost = cost + Cost.value(ai, id, "duel") end
  local reward = ai.player:hasSkill("ziqiao__skill_wu003_2", true) and Income.drawValue(ai, ai.player, 2)
    or (Board.worthMoving(ai) and Income.unknown(ai, ai.player) * 2 or Income.unknown(ai, ai.player))
  local first, second, best = nil, nil, cost
  for _, a in ipairs(ai:getEnabledTargets()) do
    local va = Cards.scoreTarget(ai, card, a)
    if va and va > 0 then
      ai:selectTarget(a, true)
      for _, b in ipairs(ai:getEnabledTargets()) do
        local vb = Cards.scoreTarget(ai, card, b)
        if vb and vb > 0 then
          local both = 0.75 ^ (a:getHandcardNum() + b:getHandcardNum())
          local score = va + vb + Personality.binaryValue(ai, both, reward)
          if score > best then best, first, second = score, a, b end
        end
      end
      ai:selectTarget(a, false)
    end
  end
  if not first then return end
  ai:selectTarget(first, true)
  ai:selectTarget(second, true)
  return Requests.reply(ai)
end

function M.play(ai, name, button)
  ai:selectSkill(button or name, true)
  local player, reply = ai.player, nil
  if name == daoyun then
    reply = Requests.targets(ai, function(to)
      local damage = damageValue(ai, to)
      if damage then
        local gain = damage - Removal.discardLoss(ai, player, player:distanceTo(to) - 1)
        if gain > 0 then return gain end
      end
    end)
  elseif name == fuxiao then
    local _, reward = Cards.bestCandidate(ai, ai.room:getPresentPlayers(), function(to) return fuxiaoDraw(ai, to) end)
    if reward and reward > 0 then reply = Requests.targets(ai, function(to) return ai:hostileScore(to, reward) end) end
  elseif name == mijiao then
    reply = Requests.targets(ai, function(to)
      local value = mijiaoValue(ai, to)
      if value and value > 0.5 then return value end
    end)
  elseif name == pindian or name == shili then
    reply = Requests.targets(ai, function(to) return contestTarget(ai, to, name == shili and shiliReason or name) end)
  elseif name == recover then
    local cost = 0
    for _ = 1, 4 do
      local id, value = Cost.cheapest(ai)
      if not id then break end
      ai:selectCard(id, true)
      cost = cost + value
    end
    if #ai:getSelectedCards() == 4 then
      reply = Requests.targets(ai, function(to)
        local value = Health.recovery(ai, to, to:getLostHp())
        if ai:isFriend(to) and value > cost then return ai:supportScore(to, value - cost) end
      end)
    end
  elseif name == xingzhu then
    reply = xingzhuPlay(ai)
  elseif name == fenao then
    ai.handler:updateInteraction("ex_nihilo")
    if Cost.select(ai, 1, 2 * Income.unknown(ai, player), nil, "ex_nihilo", Cost.replacementValue) then reply = Requests.reply(ai) end
  elseif name == doubleDuel then
    reply = doubleDuelPlay(ai)
  elseif name == huilan then
    reply = Requests.targets(ai, function(to)
      local score = huilanValue(ai, to, 0)
      if score and score >= Health.damage(ai, 0.5) then return score end
    end)
  elseif name == assets or name == guixin then
    if Cost.select(ai, 1) then
      local material = ai:getSelectedCards()[1]
      reply = Requests.targets(ai, function(to)
        local value = guixinValue(ai, to)
        if name == assets then
          local _, loot = Removal.pick(ai, to, "e", true)
          value = loot and loot - Cost.gainValue(ai, to, Fk:getCardById(material))
        end
        if value and value > Cost.value(ai, material) then return value end
      end)
    end
  elseif name == huaiyi or name == huaier then
    local _, value = huaiPlan(ai, name)
    if value and value > 1 then reply = Requests.reply(ai) end
  elseif name == xieshu then
    reply = Requests.targets(ai, function(to) return xieshuValue(ai, to) end)
  elseif name == duyun then
    reply = relay(ai)
  elseif name == shilu then
    local hand, cost = player:getCardIds("h"), 0
    for _, id in ipairs(hand) do cost = cost + Cost.value(ai, id) end
    local benefit = #player:getTableMark(SunChen.factions) * Income.unknown(ai, player)
    local item = ai.handler.scene:getAllItems("Interaction")["1"]
    local choices = item and item.spec.choices or {}
    local draw = table.contains(choices, "ziqiao_shilu_draw") and benefit - cost or 0
    -- A replacement can fail before the option is marked (e.g. no legal
    -- general remains). Never repeat that action in the same phase.
    local change = table.contains(choices, "ziqiao_shilu_change")
      and player:usedSkillTimes(name, Player.HistoryPhase) <= #player:getTableMark("ziqiao_shilu-phase")
      and require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.phase_decisions").change(ai, player)
    if draw > 0 or change then
      ai.handler:updateInteraction(change and draw <= 0 and "ziqiao_shilu_change" or "ziqiao_shilu_draw")
      reply = Requests.reply(ai)
    end
  elseif name == command then
    local total = 0
    for _, to in ipairs(ai.room:getPresentPlayers()) do
      if not H.compareKingdomWith(player, to) and player:inMyAttackRange(to) then
        if not ai:isEnemy(to) then total = -math.huge break end
        total = total + (damageValue(ai, to) or 0)
      end
    end
    if total >= Health.damage(ai, 2) then reply = Requests.reply(ai) end
  end
  if reply and reply ~= "" then return reply end
  ai:unSelectAll()
end

local function wunanValue(ai)
  local frame = Selection.currentCost(ai.player)
  local use = frame and frame.data
  if not use or not use.card or not ai:isFriend(use.from) or use.disresponsive or use.unoffsetable then return end
  local gain = 0
  for _, to in ipairs(use.tos) do
    if not table.contains(use.disresponsiveList or {}, to) and not table.contains(use.unoffsetableList or {}, to)
      and not Defense.armorBlocks(use.from, use.card, to, use) then
      local chance = Defense.hitChance(use.from, use.card, to, use)
      if use.card.trueName ~= "slash" then chance = 0.85 ^ to:getHandcardNum() end
      local amount = Damage.cardAmount(use.card, use, use.from) + Damage.targetBonus(ai.room, use, to)
      local result = Damage.assess(ai, to, amount, Damage.cardNature(use.card, use), {
        source = use.from, card = use.card, ignoreTargetArmor = Defense.ignoresArmor(use.from, use.card, use),
      })
      if result.unsafe and ai:isFriend(to) and chance < 1 then return end
      gain = gain + Personality.binaryValue(ai, 1 - chance, Damage.value(result))
    end
  end
  return gain
end

local function currentUse(ai)
  local event = ai.room.logic:getCurrentEvent()
  local use = event and event:findParent(GameEvent.UseCard, true)
  return use and use.data
end

local function targetsToCancel(ai, use)
  return table.filter(use.tos, function(target)
    return Nullification.prevent(ai, use, { target }) > 0
  end)
end

function M.active(ai, skill, key, fields, extra, cancelable)
  if key == "#ziqiao_guangao-nullify" or key == "#ziqiao_lishang-cancel" then
    local use = currentUse(ai)
    if not use then return "" end
    local targets = targetsToCancel(ai, use)
    for _, target in ipairs(targets) do
      if table.contains(ai:getEnabledTargets(), target) then ai:selectTarget(target, true) end
    end
    return Requests.reply(ai)
  elseif key == "#ziqiao_fuxiao-draw" then
    return Requests.targets(ai, function(to) return fuxiaoDraw(ai, to) end)
  elseif key == "#ziqiao_guixin-owner" then
    return Requests.targets(ai, function(to) return ai:isFriend(to) and 1 or 0 end)
  elseif key == "#ziqiao_huilan-again" then
    return Requests.targets(ai, function(to) return huilanValue(ai, to, 1) end)
  elseif skill == "virtual_viewas" and (extra.skillName == huilan or extra.skillName == xieshu) then
    local card = ai.handler:getUsingCard()
    if not card then return end
    return Requests.targets(ai, function(to)
      if extra.skillName == xieshu then
        return Diplomacy.actionScore(ai, Income.befriendChanges(ai, ai.player, { to }), 0)
      end
      local value = Cards.scoreTarget(ai, card, to)
      if value then return value end
      -- A compulsory use still needs a legal fallback. It must not outrank
      -- an eligible attack on the basis of unweighted damage.
      if not cancelable then
        return math.min(0, Damage.value(Damage.assess(ai, to, Damage.cardAmount(card, nil, ai.player), fk.NormalDamage,
          { source = ai.player, card = card })))
      end
    end)
  elseif key == "#ziqiao_xieshu-damage" then
    return Requests.targets(ai, function(to)
      local event = ai.room.logic:getCurrentEvent()
      local trigger = event and event:findParent(GameEvent.SkillEffect, true)
      local data = trigger and trigger.data.skill_data
      local source = data and data.tos and data.tos[1]
      return Damage.enemyValue(ai, to, 1, fk.NormalDamage, { source = source })
    end)
  elseif key == "#ziqiao_huaiyi-take" or key == "#ziqiao_huaier-take" then
    local values = {}
    for _, to in ipairs(ai:getEnabledTargets()) do
      local value = Removal.optionScore(ai, to, "he", true)
      if value then table.insert(values, value) end
    end
    table.sort(values, function(a, b) return a > b end)
    local limit = extra.num
    if key == "#ziqiao_huaiyi-take" and (values[2] or 0) < Health.harm(ai, ai.player, 0, 1) then limit = 1 end
    return Requests.targets(ai, function(to)
      return Removal.optionScore(ai, to, "he", true)
    end, limit)
  elseif key == "#ziqiao_huaier-remove" then
    return Requests.targets(ai, function(to) return ai:hostileScore(to, 2) or 0 end)
  elseif key == "#ziqiao_huaier-give" then
    return Cost.select(ai, extra.min_num or 1) and Requests.reply(ai) or ""
  elseif key == "#ziqiao_duyun-pass" then
    local to = ai.room:getPlayerById(tonumber(fields[3]))
    if not to then return "" end
    local id = Requests.bestCard(ai:getEnabledCards(), function(card)
      local value = Cost.gainValue(ai, to, Fk:getCardById(card))
      return Diplomacy.resourceScore(ai, to, Income.received(ai, to, value, 1)) - Cost.value(ai, card)
    end)
    if id then
      ai:selectCard(id, true)
      return Requests.reply(ai)
    end
  elseif skill == "discard_skill" and extra.skillName == wunan then
    local budget = wunanValue(ai)
    return budget and budget > 0 and Cost.discard(ai, extra.min_num or 2, budget) and Requests.reply(ai) or ""
  end
end

local qiuan, liangfan = "ziqiao__skill_weishu079_1", "ziqiao__skill_weishu079_2"

local function canCollectLetter(player)
  if Cost.effectable(player, liangfan) then return true end
  local position = CardSkills.revealPosition(player, liangfan)
  return position ~= nil and not player:prohibitReveal(position) and Fk.skills[liangfan]:isEffectable(player)
end

local function juyiValue(ai, aim)
  local player, source = ai.player, aim.from
  local best = player.hp > 1 and -Health.harm(ai, player, 0, 1) or -math.huge
  if source and source:isAlive() and not source:isRemoved() and source ~= player then
    local _, value = ViewAs.previewAnswer(ai, "slash", "AskForUseCard", {
      skillName = "ziqiao__skill_shuhan077_1", pattern = "slash",
      prompt = "#ziqiao_juyi-slash::" .. source.id,
      extraData = { exclusive_targets = { source.id }, bypass_times = true },
    })
    if value then best = math.max(best, value) end
  end
  return Nullification.prevent(ai, aim.use, { aim.to }) + best
end

local function invokeQiuan(ai)
  local player = ai.player
  local frame = Selection.currentCost(player)
  if not frame or not frame.event:isInstanceOf(fk.DamageInflicted) or frame.target ~= player then return false end
  local damage = frame.data
  if damage.prevented or damage.damage <= 0 or not damage.card then return false end

  local outcome = Damage.assess(ai, player, damage.damage, damage.damageType, {
    source = damage.from, card = damage.card, alreadyChained = damage.chain, resolvedAmount = true,
  })
  local _, dyingNow = Health.harm(ai, player, outcome.direct, outcome.directHpLoss)
  if dyingNow then return true end

  local gain, payment = 0, 0
  if canCollectLetter(player) then
    local dyingLater
    payment, dyingLater = Health.harm(ai, player, 0, 1)
    if dyingLater then return false end
    local ids = Materials.current(ai.room, damage.card)
    for _, id in ipairs(ids) do
      gain = gain + Cost.gainValue(ai, player, Fk:getCardById(id, true))
    end
    gain = Income.received(ai, player, gain, #ids)
  end
  return gain - payment > Damage.positionValue(ai, outcome)
end

function M.invoke(ai, name, key, fields)
  if name == qiuan then return invokeQiuan(ai) end
  if name == "ziqiao__skill_hanwu071_2" or name == "ziqiao__skill_shuhan077_1"
    or name == "ziqiao__skill_jinqun079_2" and key == "" then
    local frame = Selection.currentCost(ai.player)
    local aim = frame and frame.data
    if not aim or not aim.use then return false end
    if name == "ziqiao__skill_hanwu071_2" then
      local _, value = Pindian.best(ai, { from = ai.player, tos = { aim.from }, reason = name },
        ai.player:getCardIds("h"))
      return value ~= nil and value > 0
    elseif name == "ziqiao__skill_shuhan077_1" then
      return juyiValue(ai, aim) > 0
    end
    local risk = ai:isEnemy(ai.room.current) and Income.unknown(ai, ai.player) or 0
    return Nullification.prevent(ai, aim.use, targetsToCancel(ai, aim.use)) > risk
  end
  if key == "#ziqiao_jincai-discard" then
    local use = currentUse(ai)
    if not use or not use.from then return false end
    local paid = 0
    for _, card in ipairs(ai.player:getCardIds("h")) do paid = paid + Cost.value(ai, card) end
    local loss = Health.harm(ai, use.from, 0, 1)
    return Nullification.prevent(ai, use, { ai.player }, { [use.from] = -loss }) > paid
  elseif key == "#ziqiao_lishang-remove" then
    local use = currentUse(ai)
    local target = ai.room:getPlayerById(tonumber(fields[2]))
    if not use or not target then return false end
    return Nullification.prevent(ai, use, { target }, { [target] = -Diplomacy.pointsPerCard }) > 0
  end
  local id = tonumber(fields[3])
  local target = id and ai.room:getPlayerById(id)
  local player = ai.player
  local current = ai.room.logic:getCurrentEvent()
  if key == "#ziqiao_mijiao-damage" then
    if not target then return false end
    local outcome = Damage.assess(ai, target, 1, fk.ThunderDamage, { source = ai.player })
    return Damage.worth(outcome) and Damage.positionValue(ai, outcome) > 0
  end
  if key == "#ziqiao_mijiao-recover" then
    return target ~= nil and Diplomacy.resourceScore(ai, target, Health.recovery(ai, target, 1)) > 0
  end
  if key == "#ziqiao-lixia" then
    if not target then return false end
    local _, value = Removal.pick(ai, target, "e", false)
    return player.hp > 1 and value ~= nil and value > Health.harm(ai, player, 0, 1)
  elseif key == "#ziqiao-fengshi" then
    local effect = current and current:findParent(GameEvent.UseCard, true)
    local use = effect and effect.data
    local to = use and use.tos[1]
    if not to or not use.card or use.from ~= player or not ai:isEnemy(to) then return false end
    local cost = Removal.discardLoss(ai, player, 1)
    local _, harm = Removal.pick(ai, to, "he", false)
    local value = 0
    if use.card.is_damage_card then
      value = (Cards.attackBenefit(ai, use.card, to, use, player, 1) or 0)
        - (Cards.attackBenefit(ai, use.card, to, use, player) or 0)
    end
    return (harm or 0) + value > cost
  elseif key == "#ziqiao_dizai-guard" then
    target = ai.room:getPlayerById(tonumber(fields[2]))
    local event = current and current:findParent(GameEvent.Damage, true)
    local damage = event and event.data
    if not ai:isFriend(target) or not damage then return false end
    local options = { source = damage.from, card = damage.card, alreadyChained = damage.chain }
    local before = Damage.assess(ai, target, damage.damage, damage.damageType, options)
    local after = Damage.assess(ai, player, damage.damage, damage.damageType, options)
    return not after.unsafe and Damage.positionValue(ai, after) > Damage.positionValue(ai, before)
  elseif name == "ziqiao__skill_qunshu072_2" then
    return Income.unknown(ai, player) > 0
  elseif name == "ziqiao__skill_qunwu051_2" then
    local active = ai.room.current
    return active ~= nil and Income.unknown(ai, player) > (ai:isFriend(active) and 0 or Income.unknown(ai, active))
  elseif name == fenao then
    -- The shown hand can only become draw tricks until the end of this turn.
    return ai.room.current == player and player.phase <= Player.Play and Income.unknown(ai, player) > 0
      and table.every(player:getCardIds("h"), function(card) return Cost.replacementValue(ai, card) < Income.unknown(ai, player) end)
  elseif name == guixinRoot then
    local frame = Selection.currentCost(player)
    local use = frame and frame.data and frame.data.use
    if not use or not use.from then return false end
    local ids = Materials.current(ai.room, use.card)
    local refund = 0
    for _, id in ipairs(ids) do refund = refund + Cost.gainValue(ai, use.from, Fk:getCardById(id)) end
    refund = Income.received(ai, use.from, refund, #ids)
    return Nullification.prevent(ai, use, use.tos, { [use.from] = refund }) > 0
  end
end

function M.choice(ai, name, choices, key)
  if key == "#ZiqiaoWildAllegiance" then
    return Diplomacy.wildAllegiance(ai, choices)
  elseif name == huaiyi or name == huaier then
    local color = huaiPlan(ai, name)
    if table.contains(choices, color) then return color end
  end
end

function M.chosen(ai, key, fields, target, areas)
  if key == "#ziqiao_fengshi-other" or key == "#ziqiao_lixia-equip" then
    return Removal.choose(ai, target, areas, false)
  elseif key == "#ziqiao_huaiyi-gain" or key == "#ziqiao_yixie-gain"
    or (key == "#ziqiao_buchen-gain" and fields[4] == pindian) then
    return Removal.loot(ai, target, areas)
  end
end

function M.poxi(ai, data)
  local extra = data.extra_data
  if extra.skillName == wunan and extra.to == ai.player.id then
    local value = wunanValue(ai) or 0
    return Requests.discardPoxi(ai, data, value)
  end
end

return M
