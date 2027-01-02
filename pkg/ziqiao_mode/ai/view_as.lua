local Declarations = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.declarations"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local RoundSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.round_skills"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Reactions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_reactions"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Slash = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_supply"
local SkillEffects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local BuchenResponse = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.buchen_response"
local HegemonyMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hegemony_marks"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local MarkerValue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"
local Tianbing = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_qun"
local Bafang = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_yuanshao"
local Ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"
local Heg = require "packages.hegemony.util"
local SpViewAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_view_as"
local Sima = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_simayi"

local M = {}

local xiewei, dianjun = "ziqiao__skill_qun139_1", "ziqiao__skill_shu054_1"
local tieji, gufen = "ziqiao__skill_wu027_1", "ziqiao__skill_shu091_2"
local spear = "ziqiao__spear_skill"
local cup = "ziqiao__xuehai_mowangzun_skill"
local weijing = "ziqiao__skill_weijin069_1"
local zhongqin = "ziqiao__skill_shuwei052_2"

local function scoredTargets(ai, card, score, limit)
  local fixed = card:getFixedTargets(ai.player, ai.handler.extra_data)
  if fixed and (#fixed == 0 or not table.every(fixed, function(target) return score(target) ~= nil end)) then return "" end
  return Requests.targets(ai, score, limit)
end

local function targetedReply(ai, card, cost, skill)
  local function score(target)
    if card.trueName == "supply_shortage" and Income.blockDraw(ai, target) <= cost then return end
    if card.trueName == "dismantlement" and cost > 2 then
      local payoff = Removal.effectValue(ai, card, target)
      if not payoff or payoff < 5 or payoff <= cost + 0.5 then return end
    end
    local value = Cards.scoreTarget(ai, card, target)
    if value and skill == dianjun then
      local damage = Damage.cardAmount(card, nil, ai.player)
      if damage < target.hp + target.shield or target:getHandcardNum() > 2 then return end
    end
    if value and skill == weijing and not RoundSkills.weijing(ai, value) then return end
    return value
  end
  local targetLimit = card.trueName == "slash" and ai.player:getMark("ziqiao_wu012_tianyi_win-turn") > 0 and 2 or 1
  if skill == tieji then targetLimit = 2 end
  if card.trueName == "iron_chain" then targetLimit = 2 end
  return scoredTargets(ai, card, score, targetLimit)
end

local function convert(ai, result, budget, useTarget, cuipoIndex, scoreTarget)
  local function targetReply(card, cost, name)
    if scoreTarget then return scoredTargets(ai, card, function(target) return scoreTarget(card, target, cost, name) end) end
    return targetedReply(ai, card, cost, name)
  end
  local pofu = "ziqiao__skill_jinwu055_2"
  if (result == "jink" or result == "nullification") and ai.command == "AskForUseCard" then
    Declarations.prepare(ai, {[pofu] = true})
  end
  local enabled = ai:getEnabledSkills()
  for _, name in ipairs(SkillEffects.viewAs[result]) do
    if table.contains(enabled, name) and (name ~= dianjun or ai.player.hp >= 3) then
      ai:selectSkill(name, true)
      if name == xiewei then ai.handler:updateInteraction(result) end
      if name == BattleRoyal.SKILL then ai.handler:updateInteraction("ziqiao__" .. result) end
      if name == weijing then
        ai.handler:updateInteraction(result)
        local card = ai.handler:getUsingCard()
        if card and card.trueName == result and (not cuipoIndex or Cards.matchesCuipo(ai, card, cuipoIndex)) then
          local reply
          if useTarget then
            reply = targetReply(card, 0, name)
          else
            local effect = Damage.effect(ai, ai.player)
            local incoming = effect and Damage.incoming(ai, effect, ai.player)
            if not incoming or (result == "jink" and incoming.unsafe)
              or RoundSkills.weijing(ai, -Damage.positionValue(ai, incoming)) then
              reply = Requests.reply(ai)
            end
          end
          if reply and reply ~= "" then return reply end
        end
        ai:unSelectAllTargets()
      end
      local bonus = name == pofu and BuchenResponse.pofuValue(ai) or 0
      local cards, prices = ai:getEnabledCards(), {}
      for _, id in ipairs(cards) do prices[id] = Cost.playCost(ai, { id }, result) end
      table.sort(cards, function(a, b)
        local va, vb = prices[a], prices[b]
        return va == vb and a < b or va < vb
      end)
      for _, id in ipairs(cards) do
        local cost = prices[id]
        if budget and name ~= BattleRoyal.SKILL and cost > budget + bonus then break end
        ai:selectCard(id, true)
        local card = ai.handler:getUsingCard()
        if card and card.trueName == result and (not useTarget or scoreTarget or Cards.priority(ai, card))
          and (not cuipoIndex or Cards.matchesCuipo(ai, card, cuipoIndex)) then
          local reply = useTarget and targetReply(card, cost, name) or Requests.reply(ai)
          if reply ~= "" then return reply end
        end
        ai:unSelectAllTargets()
        ai:selectCard(id, false)
      end
      ai:unSelectAll()
    end
  end
end

local function ironSpine(ai, cuipoIndex)
  if not table.contains(ai:getEnabledSkills(), tieji) then return end
  ai:selectSkill(tieji, true)
  if Cost.selectForPlay(ai, 2, 5, "slash") then
    local card = ai.handler:getUsingCard()
    if card and (not cuipoIndex or Cards.matchesCuipo(ai, card, cuipoIndex)) then
      local reply = targetedReply(ai, card, 5, tieji)
      if reply ~= "" and (#ai:getSelectedTargets() >= 2 or
        table.find(ai:getSelectedTargets(), function(to)
          return to.hp + to.shield <= 1 or Cost.effectable(to, "ziqiao__vine_skill")
        end)) then return reply end
    end
  end
  ai:unSelectAll()
end

local function spearSlash(ai, useTarget, budget, cuipoIndex)
  if not table.contains(ai:getEnabledSkills(), spear) then return end
  ai:selectSkill(spear, true)
  local selected, cost = Cost.selectForPlay(ai, 2, budget, "slash")
  if selected then
    local card = ai.handler:getUsingCard()
    if card and (not cuipoIndex or Cards.matchesCuipo(ai, card, cuipoIndex)) then
      if not useTarget then
        local reply = Requests.reply(ai)
        if reply ~= "" then return reply end
      else
        local reply = Requests.targets(ai, function(target)
          local value = Cards.attackValue(ai, card, target)
          if value and value > cost then return value end
        end)
        if reply ~= "" then return reply end
      end
    end
  end
  ai:unSelectAll()
end

function M.wineGain(ai, excluded)
  local player, best = ai.player, 0
  for _, id in ipairs(player:getHandlyIds()) do
    local slash = Fk:getCardById(id)
    if id ~= excluded and slash.trueName == "slash" then
      for _, target in ipairs(slash:getAvailableTargets(player)) do
        local before = Cards.attackBenefit(ai, slash, target) or 0
        local after = Cards.attackBenefit(ai, slash, target, nil, nil, 1)
        if after then best = math.max(best, after - before) end
      end
    end
  end
  return best
end

local function cupMaterial(ai, target, ids)
  local player = ai.player
  if not ai:isFriend(target) then return end
  local dying = target.hp <= 0 and Health.canRecover(target)
  if not dying and (target.phase ~= Player.Play or ai.room.current ~= target) then return end
  return Requests.bestCard(ids, function(id)
    local card = Fk:getCardById(id)
    if card.suit ~= Card.Spade or player:prohibitResponse(card) then return end
    local cost = Cost.value(ai, id)
    local budget = dying and Health.recovery(ai, target, 1)
      or (target == player and M.wineGain(ai, id) or Health.damage(ai, 0.5))
    if budget > cost then return budget - cost end
  end)
end

function M.cupResponse(ai, data)
  local id = tonumber(data[3]:split(":")[3])
  local target = id and ai.room:getPlayerById(id)
  if not target then return "" end
  local id = cupMaterial(ai, target, ai:getEnabledCards())
  if id then
    ai:selectCard(id, true)
    if ai:okButtonEnabled() then return { card = id, targets = {} } end
  end
  return ""
end

local function cupWine(ai, dying)
  if not table.contains(ai:getEnabledSkills(), cup) then return end
  local player = ai.player
  if not dying and ((player.drank or 0) > 0 or M.wineGain(ai) <= 0
    or table.find(ai:getEnabledCards("analeptic"), function(id) return Cards.priority(ai, Fk:getCardById(id)) end)) then return end
  local current = ai.room.logic:getCurrentEvent()
  local phase = current and (current:findParent(GameEvent.Phase, true) or current)
  if not dying and phase and ai.xuehaiPlayAttempt == phase.id then return end
  local own = cupMaterial(ai, player, table.connect(player:getHandlyIds(), player:getCardIds("e")))
  local ally = table.find(ai.room:getPresentPlayers(), function(other)
    return other ~= player and ai:isFriend(other) and Heg.compareKingdomWith(player, other, false, true)
      and (other:getHandcardNum() > 0 or table.find(other:getCardIds("e"), function(id)
        local card = Fk:getCardById(id)
        return card.suit == Card.Spade and not other:prohibitResponse(card)
      end))
  end)
  if not own and not ally then return end
  ai:selectSkill(cup, true)
  local reply = Requests.reply(ai)
  if reply ~= "" then
    if not dying and phase then ai.xuehaiPlayAttempt = phase.id end
    return reply
  end
  ai:unSelectAll()
end

local function wine(ai, dying)
  local player = ai.player
  local useful
  if not dying then
    local plan = Slash.plan(ai, { safe = Cards.safeDamage })
    useful = plan.free + math.min(plan.normal, plan.limit) > 0 or Cards.hasDianhouSlash(ai)
    if not useful then return end
  end
  local enabled = ai:getEnabledSkills()
  if table.contains(enabled, gufen) then
    ai:selectSkill(gufen, true)
    if Cost.select(ai, 1, dying and math.huge or 3, nil, "analeptic") then
      local card = ai.handler:getUsingCard()
      if card and card.trueName == "analeptic" then
        local reply = Requests.reply(ai)
        if reply ~= "" then return reply end
      end
    end
    ai:unSelectAll()
  end
  for _, name in ipairs({ "ziqiao__skill_wu027_2", "ziqiao__chunyi_other&" }) do
    if table.contains(enabled, name) then
      local mark
      for _, general in ipairs(Ci.cards(player)) do
        if Fk.generals[general].maxHp <= 3 then mark = general; break end
      end
      if dying and not mark then
        for _, entry in ipairs({ "yinyangfish", "vanguard", "companion" }) do
          if player:getMark("@!!" .. entry) > 0 then mark = "@!!" .. entry; break end
        end
        mark = mark or Ci.cards(player)[1]
      end
      if mark then
        ai:selectSkill(name, true)
        ai.handler:updateInteraction(mark)
        local reply = Requests.reply(ai)
        if reply ~= "" then return reply end
        ai:unSelectAll()
      end
    end
  end
  return cupWine(ai, dying)
end

local function luanji(ai, cuipoIndex)
  local name = "ziqiao__skill_qun004_1"
  if not table.contains(ai:getEnabledSkills(), name) then return end
  ai:selectSkill(name, true)
  if Cost.selectForPlay(ai, 2, 4) then
    local card = ai.handler:getUsingCard()
    if card and (not cuipoIndex or Cards.matchesCuipo(ai, card, cuipoIndex)) then
      local outcome = Cards.groupOutcome(ai, card)
      if Damage.worth(outcome) and outcome.enemies - outcome.friends - outcome.unknown >= 2 then
        local reply = Requests.reply(ai)
        if reply ~= "" then return reply end
      end
    end
  end
  ai:unSelectAll()
end

function M.fiveElements(ai)
  local skill = "ziqiao__five_elements_fan_skill"
  if not table.contains(ai:getEnabledSkills(), skill) then return end
  local physical = Cards.bestPhysicalSlashValue(ai)
  local best, bestValue
  ai:selectSkill(skill, true)
  for _, name in ipairs({ "ziqiao__fire__slash", "ziqiao__thunder__slash", "ziqiao__ice__slash" }) do
    ai.handler:updateInteraction(name)
    local enabled = ai:getEnabledCards()
    table.sort(enabled)
    for _, id in ipairs(enabled) do
      ai:selectCard(id, true)
      local card = ai.handler:getUsingCard()
      if card then
        local reply = Requests.targets(ai, function(target)
          local rank, value = Cards.slashPlayValue(ai, card, target)
          if value and (not physical or value >= physical + 2) then return rank end
        end)
        local target = ai:getSelectedTargets()[1]
        if reply ~= "" and target then
          local _, value = Cards.slashPlayValue(ai, card, target)
          if not bestValue or value > bestValue then best, bestValue = reply, value end
        end
      end
      ai:unSelectAllTargets()
      ai:selectCard(id, false)
    end
  end
  ai:unSelectAll()
  return best
end

local function tianbing(ai, useTarget, cuipoIndex)
  if not table.contains(ai:getEnabledSkills(), Tianbing.ENTRY) then return end
  ai:selectSkill(Tianbing.ENTRY, true)
  local best, value
  local cost = Income.unknown(ai, ai.player) * (Tianbing.total(ai.room) > 1 and 0.5 or 0.8)
  for _, id in ipairs(ai:getEnabledCards()) do
    ai:selectCard(id, true)
    local card = ai.handler:getUsingCard()
    if card and (not cuipoIndex or Cards.matchesCuipo(ai, card, cuipoIndex)) then
      if not useTarget then
        local result = Requests.reply(ai)
        if result ~= "" then return result end
      else
        local function score(to)
          local rank, gain = Cards.slashPlayValue(ai, card, to)
          if gain and gain > cost then return rank, gain - cost end
        end
        local result = scoredTargets(ai, card, score)
        if result ~= "" then
          local gain = 0
          local targets = ai:getSelectedTargets()
          if #targets == 0 then targets = card:getFixedTargets(ai.player, ai.handler.extra_data) or {} end
          for _, to in ipairs(targets) do
            local _, net = score(to)
            gain = gain + (net or 0)
          end
          if not value or gain > value then best, value = result, gain end
        end
      end
    end
    ai:unSelectAllTargets()
    ai:selectCard(id, false)
  end
  ai:unSelectAll()
  return best
end

local bafangStage = { damage = 1, support = 2, last = 3 }

local function bafang(ai, stage)
  local index = bafangStage[stage]
  if not index or not table.contains(ai:getEnabledSkills(), Bafang.entry) then return end
  local player, name = ai.player, Bafang.results[index]
  ai:selectSkill(Bafang.entry, true)
  local item = ai.handler.scene:getAllItems("Interaction")["1"]
  if item and table.contains(item.spec.choices, name) then
    ai.handler:updateInteraction(name)
    local selected, cost = Cost.selectForPlay(ai, index)
    if selected then
      local material, hand = ai:getSelectedCards(), player:getHandcardNum()
      for _, id in ipairs(material) do
        if ai.room:getCardArea(id) == Card.PlayerHand then hand = hand - 1 end
      end
      local card = ai.handler:getUsingCard()
      local function score(to)
        if not card then return end
        if index == 1 and Cards.priority(ai, card) then
          local gain = Cards.scoreTarget(ai, card, to)
          if gain and gain > cost then return gain - cost end
        elseif index == 2 then
          local big = Heg.isBigKingdomPlayer(to)
          local changes = {}
          for _, target in ipairs(ai.room:getPresentPlayers()) do
            local sameGroup = big and Heg.isBigKingdomPlayer(target) or not big and Heg.isSmallKingdomPlayer(target)
            if sameGroup and target.chained and not player:isProhibited(target, card) then
              changes[target] = Income.drawValue(ai, target, 1)
            end
          end
          local gain = Diplomacy.actionScore(ai, changes, -cost)
          if gain > 0 then return gain end
        elseif index == 3 and to == player and player.faceup and hand <= player:getMaxCards() then
          local _, price = Requests.bestCard(player:getCardIds("h"), function(id)
            if not table.contains(material, id) and not player:prohibitDiscard(id) then return -Cost.value(ai, id) end
          end)
          local gain = 4 * Income.unknown(ai, player)
          if price and gain + price > cost then return gain + price - cost end
        end
      end
      if card then
        local result = scoredTargets(ai, card, score)
        if result ~= "" then return result end
      end
    end
  end
  ai:unSelectAll()
end

function M.finishingAttack(ai, score)
  local function finishing(card, target, cost, name)
    if name == dianjun and target:getHandcardNum() > 2 then return end
    local value = score(card, target, cost)
    if value and name == weijing and not RoundSkills.weijing(ai, value) then return end
    return value
  end
  local budget = Health.damage(ai, 0.5)
  return convert(ai, "slash", budget, true, nil, finishing)
    or convert(ai, "duel", budget, true, nil, finishing)
    or convert(ai, "unexpectation", budget, true, nil, finishing)
    or convert(ai, "fire_attack", Health.damage(ai, 1 / 3), true, nil, finishing)
end

-- Select through the view-as button. In particular, a bottom Peach can have
-- a different identity in each request and cannot supply a pure response.
function M.bottom(ai, pattern, stage, cuipoIndex, accept)
  if (ai.command ~= "PlayCard" and ai.command ~= "AskForUseCard")
    or not ai.player:hasShownSkill(Sima.bottom)
    or not table.contains(ai:getEnabledSkills(), Sima.bottom) then return end
  ai:selectSkill(Sima.bottom, true)
  local interaction = ai.handler.scene:getAllItems("Interaction")["1"]
  local choices = interaction and interaction.spec.choices or {false}
  for _, choice in ipairs(choices) do
    if choice then ai.handler:updateInteraction(choice) end
    local candidates = {}
    for _, id in ipairs(ai:getEnabledCards()) do
      ai:selectCard(id, true)
      local card = ai.handler:getUsingCard()
      if card and (not pattern or card:matchVSPattern(pattern)) and (not accept or accept(card))
        and (not stage or Cards.stageOf(card) == stage)
        and (not cuipoIndex or Cards.matchesCuipo(ai, card, cuipoIndex)) then
        local value = stage and Cards.priority(ai, card) or (not stage and 1)
        if value then table.insert(candidates, {id = id, value = value}) end
      end
      ai:selectCard(id, false)
    end
    table.sort(candidates, function(a, b) return a.value > b.value end)
    for _, candidate in ipairs(candidates) do
      ai:selectCard(candidate.id, true)
      local card = ai.handler:getUsingCard()
      if card and ((not stage and card.trueName ~= "slash") or Cards.selectForSkill(ai, card)) then
        local reply = Requests.reply(ai)
        if reply ~= "" then return reply end
      end
      ai:unSelectAllTargets()
      ai:selectCard(candidate.id, false)
    end
  end
  ai:unSelectAll()
end

function M.play(ai, stage, cuipoIndex)
  local bottom = M.bottom(ai, nil, stage, cuipoIndex)
  if bottom then return bottom end
  local sp = not cuipoIndex and SpViewAs.play(ai, stage)
  if sp then return sp end
  if stage == "disrupt" then return convert(ai, "dismantlement", 7, true, cuipoIndex) end
  if stage == "damage" then
    local budget = Health.damage(ai, 0.5)
    return convert(ai, "slash", budget, true, cuipoIndex)
      or ironSpine(ai, cuipoIndex)
      or convert(ai, "duel", budget, true, cuipoIndex)
      or convert(ai, "unexpectation", budget, true, cuipoIndex)
      or convert(ai, "fire_attack", Health.damage(ai, 1 / 3), true, cuipoIndex)
      or tianbing(ai, true, cuipoIndex) or luanji(ai, cuipoIndex) or spearSlash(ai, true, nil, cuipoIndex)
      or (not cuipoIndex and bafang(ai, stage))
  end
  if stage == "support" then
    return convert(ai, "iron_chain", 2, true, cuipoIndex) or (not cuipoIndex and bafang(ai, stage))
  end
  if stage == "setup" and Health.canRecover(ai.player) then
    return convert(ai, "peach", Health.recovery(ai, ai.player, 1), false, cuipoIndex)
  end
  if stage == "delayed" then return convert(ai, "supply_shortage", nil, true, cuipoIndex) end
  if stage == "last" then return bafang(ai, stage) end
end

function M.slash(ai)
  return convert(ai, "slash", Health.damage(ai, 0.5), true) or tianbing(ai, true) or ironSpine(ai)
    or spearSlash(ai, true) or SpViewAs.answer(ai, "slash") or Declarations.answer(ai, "slash")
end

function M.wine(ai) return wine(ai, false) end

local function keshou(ai, name, budget)
  local skill = "ziqiao__skill_wu019_2"
  if ai.command ~= "AskForUseCard" or not table.contains(ai:getEnabledSkills(), skill) then return end
  ai:selectSkill(skill, true)
  ai.handler:updateInteraction(name)
  if Cost.select(ai, 2, budget, nil, Fk.all_card_types[name].trueName) then
    local card = ai.handler:getUsingCard()
    if card and card.name == name then
      local reply = Requests.reply(ai)
      if reply ~= "" then return reply end
    end
  end
  ai:unSelectAll()
end

function M.dianhou(ai, pattern, useTarget, score)
  if (pattern ~= "slash" and pattern ~= "jink") or not table.contains(ai:getEnabledSkills(), Dianhou.skill) then return end
  local ordinary = useTarget and not score and Cards.bestPhysicalSlashValue(ai)
  if not useTarget then
    local price = MarkerValue.dianhou(ai.room, ai.player)
    if table.find(ai:getEnabledCards(pattern), function(id) return Cost.value(ai, id) < price end) then return end
    local effect = Damage.effect(ai, ai.player)
    if effect and effect.card.is_damage_card and -Damage.positionValue(ai, (Damage.incoming(ai, effect))) <= price then return end
  end
  ai:selectSkill(Dianhou.skill, true)
  ai.handler:updateInteraction(pattern == "slash" and "ziqiao__slash" or "ziqiao__jink")
  local card = ai.handler:getUsingCard()
  local reply
  if card and card.trueName == pattern then
    if useTarget then
      reply = scoredTargets(ai, card, score and function(target) return score(card, target) end or function(target)
        local rank, value = Cards.dianhouSlashValue(ai, card, target)
        if value and (not ordinary or value >= ordinary) then return rank end
      end)
    else
      reply = Requests.reply(ai)
    end
  end
  if reply and reply ~= "" then return reply end
  ai:unSelectAll()
end

function M.juyi(ai)
  local player = ai.player
  local id = (ai.handler.extra_data.exclusive_targets or {})[1]
  local source = id and ai.room:getPlayerById(id)
  if not source then return end
  local loss, dying = Health.harm(ai, player, 0, 1)
  local refusal = dying and -math.huge or -loss
  local best, value = Cards.playJuyiSlash(ai, source, refusal)
  local function betterSlash(card, target)
    if target ~= source then return end
    local score = Cards.juyiSlashValue(ai, card, target)
    if score > value then return score end
  end
  local ward = M.dianhou(ai, "slash", true, betterSlash)
  if ward then
    best, value = ward, Cards.juyiSlashValue(ai, ai.handler:getUsingCard(), source)
    ai:unSelectAll()
  end
  local converted = convert(ai, "slash", nil, true, nil, betterSlash)
  if converted then return converted, Cards.juyiSlashValue(ai, ai.handler:getUsingCard(), source) end
  return best, value
end

function M.response(ai, pattern)
  local budget = Health.baseUnit(ai) * (ai.player.hp <= 1 and 1 or 2 / 3)
  return M.bottom(ai, pattern) or M.dianhou(ai, pattern) or Cards.respond(ai, pattern) or convert(ai, pattern, budget, false)
    or (pattern == "slash" and tianbing(ai, false))
    or (pattern == "slash" and spearSlash(ai, false, budget))
    or (pattern == "jink" and keshou(ai, "ziqiao__jink", budget)) or SpViewAs.answer(ai, pattern, budget)
    or Declarations.answer(ai, pattern, budget)
end

function M.previewAnswer(ai, name, command, data, excluded)
  local request = { data.skillName, data.pattern, data.prompt or "", true, data.extraData or {} }
  local room = ai.room
  local previousHandler, previousPattern = room.current_request_handler, Fk.currentResponsePattern
  local probe = ai.class:new(ai.player)
  probe.room, probe.command, probe.data = room, command, request
  probe.personalityAxes = ai.personalityAxes
  probe.mem = {}
  if excluded then
    local enabled = probe.getEnabledCards
    function probe:getEnabledCards(pattern)
      return table.filter(enabled(self, pattern), function(id) return id ~= excluded end)
    end
  end
  local previousDianhou = Dianhou.swapRobotRequest(probe.player, function() return probe.handler end)
  local ok, reply, value = pcall(function()
    Fk.currentResponsePattern = data.pattern
    probe.handler = room.request_handlers[command]:new(ai.player, request)
    probe.handler:setup()
    if command == "AskForUseCard" and name == "slash" then
      if data.skillName == "ziqiao__skill_shuhan077_1" then return M.juyi(probe) end
      return M.dianhou(probe, "slash", true) or Cards.playEnemySlash(probe) or M.slash(probe)
    end
    return M.response(probe, name)
  end)
  Dianhou.swapRobotRequest(probe.player, previousDianhou)
  room.current_request_handler, Fk.currentResponsePattern = previousHandler, previousPattern
  if not ok then error(reply, 0) end
  if type(reply) == "table" then return reply, value end
end

function M.canAnswer(ai, name, event)
  local command = event.class == fk.AskForCardUse and "AskForUseCard" or "AskForResponseCard"
  return M.previewAnswer(ai, name, command, event.data) ~= nil
end

local function nullificationThreat(card, threat, national)
  if card.name == "ziqiao__guozhan__nullification" then
    return math.max(threat, national)
  end
  return threat
end

local function zhongqinReply(ai, threat, national)
  if not table.contains(ai:getEnabledSkills(), zhongqin) then return end
  ai:selectSkill(zhongqin, true)
  local card = ai.handler:getUsingCard()
  if card and card.trueName == "nullification" then
    local value = nullificationThreat(card, threat, national)
    local cost = 0
    for _, id in ipairs(card.subcards) do cost = cost + Cost.value(ai, id, "nullification") end
    if value > Nullification.minimumThreat and value > cost then
      local reply = Requests.reply(ai)
      if reply ~= "" then return reply end
    end
  end
  ai:unSelectAll()
end

function M.nullification(ai, effect)
  local function defenseCost(name)
    local answer = M.previewAnswer(ai, name, "AskForResponseCard", {
      skillName = effect.card.name, pattern = name,
    })
    return Reactions.responseCost(ai, answer, name)
  end
  local threat = Nullification.threat(ai, effect, defenseCost)
  local national = Nullification.threat(ai, effect, defenseCost, true)
  local bottom = M.bottom(ai, "nullification", nil, nil, function(card)
    return nullificationThreat(card, threat, national) > Nullification.minimumThreat
  end)
  if bottom then return bottom, threat, national end
  local id = Requests.bestCard(ai:getEnabledCards("nullification"), function(candidate)
    local value = nullificationThreat(Fk:getCardById(candidate), threat, national)
    local gain = value - Cost.value(ai, candidate)
    if value > Nullification.minimumThreat and gain > 0 then return gain end
  end)
  if id then
    ai:selectCard(id, true)
    if not ai:getSelectedSkill() and ai:okButtonEnabled() then return { card = id, targets = {} } end
    ai:unSelectAll()
  end
  if threat <= Nullification.minimumThreat then
    return zhongqinReply(ai, threat, national) or "", threat, national
  end
  local budget = threat - 0.000001
  return convert(ai, "nullification", budget, false) or zhongqinReply(ai, threat, national)
    or keshou(ai, "ziqiao__nullification", budget) or SpViewAs.answer(ai, "nullification", budget)
    or Declarations.answer(ai, "nullification", budget) or "", threat, national
end

function M.rescue(ai, data)
  local prompt = data[3] or ""
  if not prompt:startsWith("#AskForPeaches") then return nil end
  local id = tonumber(prompt:split(":")[2])
  local target = prompt:startsWith("#AskForPeachesSelf") and ai.player
    or (id and ai.room:getPlayerById(id))
  if not target or not Health.canRecover(target) then return "" end
  local recovery = Health.recovery(ai, target, 1)
  local benefit = Diplomacy.actionScore(ai, { [target] = recovery }, 0)
  if benefit <= 0 then return "" end

  local bottom = M.bottom(ai, data[2])
  if bottom then return bottom end

  if target == ai.player then
    local physical = Cards.respond(ai, data[2])
    if physical then return physical end
  end
  -- Each extra usable Peach reduces the cost of spending one copy for another seat.
  local peaches = math.max(1, #ai:getEnabledCards("peach"))
  local function price(id)
    local keep = Cost.value(ai, id, "peach", target)
    return math.min(keep, math.max(Diplomacy.pointsPerCard, keep / peaches))
  end
  local budget = benefit - 1e-8
  return (target ~= ai.player and Cards.respond(ai, data[2], benefit, price)) or convert(ai, "peach", budget, false)
    or HegemonyMarks.rescue(ai, target, benefit)
    or SpViewAs.answer(ai, "peach", budget) or Declarations.answer(ai, "peach", budget)
    or (target == ai.player and data[2]:find("analeptic", 1, true) and wine(ai, true))
    or (ai:isFriend(target) and BuchenResponse.aocai(ai)) or "",
    target == ai.player and recovery
end

return M
