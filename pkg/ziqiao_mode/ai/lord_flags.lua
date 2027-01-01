local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Slash = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_supply"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
local Wu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
local Qun = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_qun"
local Sun = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local Shu = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_shu"

local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"

local M = {}
local shuFlag = "ziqiao__skill_em_shu001_flag"

local function shuSkill(ai, choices)
  local player = ai.player
  local paying = ai.command == "PlayCard" and ai:getSelectedCards() or {}
  local hand = table.filter(player:getCardIds("h"), function(id) return not table.contains(paying, id) end)
  local plan = Slash.plan(ai, { cards = hand, safe = Cards.safeDamage })
  local normal = math.min(plan.normal, plan.limit)
  local damage = Health.damage(ai, 1)
  local heal = Health.recovery(ai, player, 1)
  local targets = ai.room:getPresentPlayers()
  local function hasTarget(range)
    local card = Fk:cloneCard("ziqiao__slash")
    return table.find(targets, function(to)
      return ai:isEnemy(to) and player:distanceTo(to) <= range
        and player:canUseTo(card, to, { bypass_times = true, bypass_distances = true })
        and Cards.safeDamage(ai, card, to)
    end) ~= nil
  end
  local range = player:getAttackRange()
  local best, value = nil, 0
  for _, name in ipairs(choices) do
    local score = 0
    if not player:hasSkill(name, true, true) then
      if name == "ziqiao__skill_shu003_1" then -- 咆哮
        score = math.min(2, plan.normal - normal) * damage
      elseif name == "ziqiao__skill_shu008_1" then -- 烈勇
        local attack = normal + plan.free > 0
        if attack or (hasTarget(range + math.max(1, player:getLostHp())) and table.find(hand, function(id)
          return Fk:getCardById(id).trueName == "slash"
        end) and player:usedCardTimes("slash", Player.HistoryPhase) == 0) then
          score = damage * (attack and 0.7 or 1)
        end
      elseif name == "ziqiao__skill_shu009_1" then -- 狂骨
        if normal + plan.free > 0 and hasTarget(1) then score = math.max(heal, Income.unknown(ai, player)) end
      elseif name == "ziqiao__skill_shu006_2" then -- 铁骑
        if normal + plan.free > 0 then score = damage * 0.5 end
      elseif (name == "ziqiao__skill_shu002_1" or name == "ziqiao__skill_shu005_1") and normal == 0
        and player:usedCardTimes("slash", Player.HistoryPhase) == 0 and hasTarget(range) then
        if table.find(hand, function(id)
          local card = Fk:getCardById(id)
          return name == "ziqiao__skill_shu002_1" and card.color == Card.Red and card.trueName ~= "peach"
            or name == "ziqiao__skill_shu005_1" and card.trueName == "jink"
        end) then score = damage * 0.55 end
      end
    end
    if score > value then best, value = name, score end
  end
  return best, value
end

local function weiSkill(ai, choices)
  local player, draw = ai.player, Income.unknown(ai, ai.player)
  local enemiesWithHand = #table.filter(ai.room:getPresentPlayers(), function(to)
    return ai:isEnemy(to) and not to:isKongcheng()
  end)
  local values = {
    ziqiao__skill_wei004_1 = enemiesWithHand >= 2 and draw * 1.4 or 0, -- 突袭
    ziqiao__skill_wei009_1 = draw * (0.45 + (1 - Delayed.playReadiness(ai, player)) * (1.3 / 0.75)), -- 巧变
    ziqiao__skill_wei010_1 = enemiesWithHand > 0 and draw * 0.85 or 0, -- 断粮
    ziqiao__skill_wei016_1 = enemiesWithHand > 0 and draw * 0.85 or 0, -- 骁果
    ziqiao__skill_wei024_1 = draw * 0.6, -- 常令
    ziqiao__skill_wei013_1 = enemiesWithHand >= 2 and draw or 0, -- 驱虎
    ziqiao__skill_wei020_1 = player:getHandcardNum() <= 3 and draw or draw * 0.5, -- 奇策
    ziqiao__skill_qun007_1 = table.find(ai.room:getPresentPlayers(), function(to)
      return ai:isEnemy(to) and to.hp <= 1
    end) and draw or 0, -- 完杀
    ziqiao__skill_wei044_1 = draw * 0.75, -- 胆戾
    ziqiao__skill_wei006_2 = draw * (player.hp <= 2 and 1.5 or 1), -- 遗计
  }
  local best, value = nil, 0
  for _, name in ipairs(choices) do
    local score = not player:hasSkill(name, true, true) and (values[name] or 0) or 0
    if score > value then best, value = name, score end
  end
  return best, value
end

function M.play(ai, stage)
  local enabled = ai:getEnabledSkills()
  if stage == "attack_prep" and table.contains(enabled, shuFlag) then
    local flag = Fk.skills[shuFlag]:getSkeleton()
    local lord = flag.ziqiaoLordFor(ai.player)
    if lord and ai:isFriend(lord) then
      ai:selectSkill(shuFlag, true)
      if Cost.select(ai, 2) then
        local cost = 0
        for _, id in ipairs(ai:getSelectedCards()) do
          cost = cost + Cost.value(ai, id) - 0.6 * Cost.gainValue(ai, lord, Fk:getCardById(id))
        end
        local name, value = shuSkill(ai, flag.ziqiaoAvailable())
        if name and value > cost then
          local result = Requests.reply(ai)
          if result ~= "" then return result end
        end
      end
      ai:unSelectAll()
    end
  end
  if stage == "support" and table.contains(enabled, Wu.ENTRY) then
    local lord = Wu.lordFor(ai.player)
    if lord and ai:isFriend(lord) then
      local count = Wu.count(lord)
      local draw = Income.unknown(ai, lord)
      local benefit = (count < 5 and draw or 0) + Health.damage(ai, lord.hp <= 2 and 0.5 or 0.2)
      ai:selectSkill(Wu.ENTRY, true)
      local id, cost = Cost.cheapest(ai)
      if id and cost < benefit then
        ai:selectCard(id, true)
        local result = Requests.reply(ai)
        if result ~= "" then return result end
      end
      ai:unSelectAll()
    end
  end
  if stage == "disrupt" and table.contains(enabled, Wu.GONGXIN) then
    ai:selectSkill(Wu.GONGXIN, true)
    local result = Requests.targets(ai, function(to)
      if not to:isKongcheng() then return ai:hostileScore(to, math.min(6, to:getHandcardNum())) end
    end)
    if result ~= "" then return result end
    ai:unSelectAll()
  end
end

function M.choice(ai, name, choices, key)
  if name == shuFlag then return shuSkill(ai, choices) or choices[1] end
  if name == Wei.BANNER then
    if key == "#ziqiao__em_wei001_banner-choice" then return weiSkill(ai, choices) or choices[1] end
    if key == "#ziqiao__em_wei001_banner-position" then
      local player = ai.player
      local _, cost = Requests.bestCard(Discard.discardableCards(player, { include_equip = true }), function(id)
        return -Cost.value(ai, id)
      end)
      local position, value = "Cancel", -(cost or -math.huge)
      local flag = Fk.skills[name]:getSkeleton()
      for _, candidate in ipairs(flag.ziqiaoHideCandidates(ai.room, player)) do
        local choice = candidate.isDeputy and "deputyGeneral" or "mainGeneral"
        local _, gain = weiSkill(ai, candidate.skills)
        local lost = #Fk.generals[candidate.general]:getSkillNameList()
        local score = gain - lost * Income.unknown(ai, player) * 0.65
        if table.contains(choices, choice) and score > value then position, value = choice, score end
      end
      return position
    end
  end
  if name == Wu.FLAG and key == "#ziqiao__skill_em_wu001_flag-grant" then
    local player = ai.player
    local draw = Income.unknown(ai, player)
    local values = {
      [Wu.YINGZI] = player:canSkip(Player.Draw) and draw or 0,
      [Wu.HAOSHI] = player:canSkip(Player.Draw) and draw * 0.9 or 0,
      [Wu.GONGXIN] = player:canSkip(Player.Play) and table.find(ai.room:getPresentPlayers(), function(to)
        return ai:isEnemy(to) and not to:isKongcheng()
      end) and draw or 0,
      [Wu.DUSHI] = player:canSkip(Player.Play) and player:getHandcardNum() * 0.6 or 0,
    }
    local best, value = "Cancel", 0
    for _, choice in ipairs(choices) do
      local score = 0
      for _, part in ipairs(choice:split(":")) do
        if values[part] and not player:hasSkill(part, true, true) then score = score + values[part] end
      end
      if score > value then best, value = choice, score end
    end
    return best
  end
end

function M.active(ai, key)
  if key == "#ziqiao__em_wei001_banner-ask" then
    return Cost.discard(ai, 1, Income.unknown(ai, ai.player) * 1.75) and Requests.reply(ai) or ""
  end
  if key == "#ziqiao__em_qun010_banner-prevent" then
    local frame = Requests.context(ai, Qun.BANNER_SKILL)
    local loss = frame and frame.data.num or 1
    local gain = Health.harm(ai, ai.player, 0, loss)
    if gain > Income.unknown(ai, ai.player) and Cost.select(ai, 1) then return Requests.reply(ai) end
    return ""
  end
end

function M.invoke(ai, key, target)
  if key == "#ziqiao__em_qun010_banner-invoke" then return true end
  if key == "#ziqiao-jinglan-xin" or key == "#ziqiao-jinglan-hand" then
    return ai:isEnemy(target)
  end
  if key == "#ziqiao-yanxi-keep" then
    return ai.player.hp > 1 and table.find(ai.room:getPresentPlayers(), function(to)
      return to ~= ai.player and ai:isFriend(to)
    end) ~= nil
  end
  if key == "#ziqiao-yanxi-giveup" then
    return #Shu.companionRecipients(ai.room) >= 2
  end
end

local function chooseWoodPayment(ai, groups, count)
  local wood = table.find(groups, function(group) return group[1] == Sun.pile end)
  if not wood then return end
  local ids, selected = Requests.publicCards({ card_data = groups }), {}
  local draw, paidWithWood = Income.unknown(ai, ai.player), false
  for _ = 1, count do
    local id = Requests.bestCard(ids, function(cardId)
      if table.contains(wood[2], cardId) then return paidWithWood and -draw or draw end
      return -Cost.value(ai, cardId)
    end)
    if not id then return end
    table.removeOne(ids, id)
    table.insert(selected, id)
    paidWithWood = paidWithWood or table.contains(wood[2], id)
  end
  return selected
end

function M.chosen(ai, key, to, areas)
  if key == "#ziqiao-jinglan-card" then return Removal.loot(ai, to, areas) end
  if key == "#ziqiao__skill_em_wu001_flag-remove" then
    return Requests.bestCard(Requests.publicCards(areas), function(id) return -Cost.value(ai, id) end)
  end
  if key == "#AskForDiscard" and to == ai.player and type(areas) == "table" then
    local selected = chooseWoodPayment(ai, areas.card_data or {}, 1)
    return selected and selected[1]
  end
end

function M.poxi(ai, data)
  local extra = data.extra_data
  if extra.prompt == "#ziqiao__em_wei001_banner-ask" then
    return Requests.discardPoxi(ai, data, Income.unknown(ai, ai.player) * 1.75)
  end
  if extra.skillName == "phase_discard" then
    return chooseWoodPayment(ai, data.data, extra.min)
  end
end

function M.cardsAndChoice(ai, data)
  if data.filter_skel ~= Wu.GONGXIN then return end
  local to = ai.room:getPlayerById(tonumber(data.prompt:split(":")[2]))
  if not ai:isEnemy(to) then return end
  local discard, top = "#ziqiao__gongxin-discard", "#ziqiao__gongxin-top"
  local filter = Fk.skills[Wu.GONGXIN]:getSkeleton().extra.choiceFilter
  local id = Requests.bestCard(data.cards, function(cardId)
    if table.contains(data.disabled, cardId) then return end
    local choice = filter({ cardId }, discard, data.extra_data) and discard or top
    if table.contains(data.choices, choice) and filter({ cardId }, choice, data.extra_data) then
      local value = Cost.gainValue(ai, to, Fk:getCardById(cardId))
      local nextPlayer = ai.player:getNextAlive()
      if choice == top and not ai:isFriend(nextPlayer) then value = value * 0.5 end
      return value
    end
  end)
  if id then
    return { cards = { id }, choice = filter({ id }, discard, data.extra_data) and discard or top }
  end
end

return M
