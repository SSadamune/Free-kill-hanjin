-- 标准包翼从机器人策略：穆顺、西园军、并州狼骑、白马义从、文虎。
-- 其余标准翼从沿用 skills/init/trigger 的现有分支。
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"
local Selection = require "packages.qiao.pkg.qiao_mode.rules.trigger_selection"
local Damage = require "packages.qiao.pkg.qiao_mode.ai.damage"
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Personality = require "packages.qiao.pkg.qiao_mode.ai.personality"
local Removal = require "packages.qiao.pkg.qiao_mode.ai.removal"

local M = {}

local BINGZHOU = "qiao__retinue_skill_bingzhou_langqi"
local WENHU = "qiao__retinue_skill_wenhu"
local WENHU_HAND = "#qiao__retinue_skill_wenhu-hand"
local WENHU_EQUIP = "#qiao__retinue_skill_wenhu-equip"
local WENHU_JUDGE = "#qiao__retinue_skill_wenhu-judge"

local function duelValue(ai, target, reversed, discardHand)
  if not ai:isEnemy(target) then return end
  local value = Damage.duel(ai, target, Fk:cloneCard("qiao__duel"), {
    reversed = reversed, discardHand = discardHand,
  })
  if value and value > 0 then return value + Diplomacy.humanPreference(ai, target, false) end
end
M.duelValue = duelValue

local function rankedDuelTargets(ai, discardHand, extra)
  local targets = {}
  local duel = Fk:cloneCard("qiao__duel")
  duel.skillName = WENHU
  for _, target in ipairs(duel:getAvailableTargets(ai.player, extra)) do
    local gain = duelValue(ai, target, false, discardHand)
    if gain then table.insert(targets, { target = target, gain = gain }) end
  end
  table.sort(targets, function(a, b)
    return a.gain > b.gain or (a.gain == b.gain and a.target.seat < b.target.seat)
  end)
  return targets
end

function M.duelTargets(ai, limit)
  local targets = rankedDuelTargets(ai, false, ai.handler.extra_data)
  return table.map(table.slice(targets, 1, limit + 1), function(entry) return entry.target.id end)
end

function M.wenhuOption(ai)
  local player = ai.player
  local available, _, sets = Fk.skill_skels[WENHU].qiaoZoneOptions(player)
  local price = {}
  for zone, label in pairs({ h = WENHU_HAND, e = WENHU_EQUIP, j = WENHU_JUDGE }) do
    price[label] = 0
    for _, id in ipairs(player:getCardIds(zone)) do
      local card = player:getVirtualEquip(id) or Fk:getCardById(id)
      local delayed = zone == "j" and Removal.judgeValue(ai, player, card)
      price[label] = price[label] + (delayed and -delayed or Cost.value(ai, id))
    end
  end
  local ranked = {}
  return Requests.bestCard(available, function(label)
    local zones = sets[label]
    local discardHand = table.contains(zones, WENHU_HAND)
    ranked[discardHand] = ranked[discardHand] or rankedDuelTargets(ai, discardHand)
    local targets = ranked[discardHand]
    if #targets == 0 then return end
    local net = 0
    for i, zone in ipairs(zones) do net = net + (targets[i] and targets[i].gain or 0) - price[zone] end
    if net > 0 then return net end
  end)
end

--- 出牌阶段主动发动。
---@param ai table
---@param name string
---@return any
function M.play(ai, name)
  if name == BINGZHOU then
    if ai.player.phase ~= Player.Play then return end
    ai:selectSkill(name, true)
    local reply = Requests.targets(ai, function(target) return duelValue(ai, target, true) end)
    if reply ~= "" then return reply end
    ai:unSelectAll()
    return
  end
  if name == WENHU then
    local option = M.wenhuOption(ai)
    if not option then return end
    ai:selectSkill(name, true)
    ai.handler:updateInteraction(option)
    local reply = Requests.reply(ai)
    if reply ~= "" then return reply end
    ai:unSelectAll()
  end
end

local function mushunInvoke(ai)
  local player = ai.player
  local frame = Selection.currentCost(player)
  if not frame then return false end
  local ids = frame.skill:getSkeleton().qiaoEligibleCards(player, frame.data)
  local _, gain = Requests.bestCard(ids, function(id) return Cost.value(ai, id) end)
  local overflow = player:getHandcardNum() + 1 > player:getMaxCards()
  local risk = player == ai.room.current and player.phase < Player.Discard and overflow and 0.9 or 0.35
  local penalty = Health.harm(ai, player, 0, 1)
  return gain ~= nil and Personality.binaryValue(ai, risk, gain - penalty, gain) > 0
end

---@param ai table
---@param key string
---@return boolean?
function M.invoke(ai, key)
  if key == "#qiao__retinue_skill_mushun-invoke" then return mushunInvoke(ai) end
end

---@param ai table
---@param key string
---@param target Player?
---@return integer?
function M.chosen(ai, key, target)
  if key == "#qiao__retinue_skill_baima_yicong-card" and target and ai:isEnemy(target) then
    -- askToChooseCard 的暗手牌返回 -1 由引擎随机；装备按公开价值取。
    return Removal.pick(ai, target, "he", true)
  end
end

---@param ai table
---@param data table
---@return table?
function M.poxi(ai, data)
  if data.extra_data == nil or data.extra_data.prompt ~= "#qiao__retinue_skill_mushun-choose" then
    return
  end
  local best, value
  for _, group in ipairs(data.data or {}) do
    for _, id in ipairs(group[2] or {}) do
      if ai.room:getCardArea(id) == Card.DiscardPile then
        local score = Cost.value(ai, id)
        if not value or score > value or (score == value and id < best) then best, value = id, score end
      end
    end
  end
  if best then return { best } end
end

return M
