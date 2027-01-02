local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
local Wu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
local Qun = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_qun"
local Sun = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local Shu = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_shu"
local Plan = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.flag_plan"

local M = {}
local shuFlag = "ziqiao__skill_em_shu001_flag"

M.turnReveal = Plan.turnReveal

function M.play(ai, stage)
  local enabled = ai:getEnabledSkills()
  if stage == "attack_prep" and table.contains(enabled, shuFlag) then
    local flag = Fk.skills[shuFlag]:getSkeleton()
    local lord = flag.ziqiaoLordFor(ai.player)
    if lord and ai:isFriend(lord) then
      ai:selectSkill(shuFlag, true)
      if Cost.select(ai, 2) then
        local paid = ai:getSelectedCards()
        local cost = Plan.shuPrice(ai, lord, paid)
        local name, value = Plan.shu(ai, flag.ziqiaoAvailable(), paid)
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
  if name == shuFlag then return Plan.shu(ai, choices) or choices[1] end
  if name == Wei.BANNER then
    if key == "#ziqiao__em_wei001_banner-choice" then return Plan.wei(ai, choices) or choices[1] end
    if key == "#ziqiao__em_wei001_banner-position" then
      return (Plan.weiPlan(ai, choices))
    end
  end
  if name == Wu.FLAG and key == "#ziqiao__skill_em_wu001_flag-grant" then
    local player = ai.player
    local draw = Income.unknown(ai, player)
    local canDraw = player:canSkip(Player.Draw) and not player:isHandAreaSealed()
    local yingzi, haoshi = Plan.wuDrawExtras(ai)
    local _, baseline = Income.drawPlan(ai, player, yingzi, haoshi)
    local inspect = 0
    if player:canSkip(Player.Play) then
      for _, to in ipairs(ai.room:getPresentPlayers()) do
        if ai:isEnemy(to) and not to:isKongcheng() then
          inspect = math.max(inspect, draw * (0.65 + 1 - 0.75 ^ to:getHandcardNum()))
        end
      end
    end
    local values = {
      [Wu.GONGXIN] = inspect,
      -- 〖度势〗没有独立次数限制，两份共用本回合的弃牌花色记录。
      [Wu.DUSHI] = player:canSkip(Player.Play) and not player:hasShownSkill(Wu.DUSHI)
        and Plan.dushi(ai) or 0,
    }
    local best, value = "Cancel", 0
    for _, choice in ipairs(choices) do
      local score = 0
      -- The flag supplies an independent copy, even to Zhou Yu himself.
      local parts = choice:split(":")
      for _, part in ipairs(parts) do score = score + (values[part] or 0) end
      if canDraw then
        local _, total = Income.drawPlan(ai, player, yingzi + (table.contains(parts, Wu.YINGZI) and 1 or 0),
          haoshi + (table.contains(parts, Wu.HAOSHI) and 1 or 0))
        score = score + total - baseline
      end
      if score > value then best, value = choice, score end
    end
    return best
  end
end

function M.active(ai, key)
  if key == "#ziqiao__em_wei001_banner-ask" then
    local _, id = Plan.weiPlan(ai, nil, ai:getEnabledCards())
    if not id then return "" end
    ai:selectCard(id, true)
    return Requests.reply(ai)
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
