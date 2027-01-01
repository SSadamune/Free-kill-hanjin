-- 【出其不意】的命中估算与展示牌选择。
--
-- 技能按 Card:compareSuitWith(effect.card, true) 判断：无花色的牌不算“不同”，
-- 未知花色反而算“不同”。本模块只复现这一判定，不重写技能结算。
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"

local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Heg = require "packages.hegemony.util"

local M = {}

-- 只按四色均匀处理未知手牌；这是中性的估计，不用于抬高或压低出牌倾向。
local UNKNOWN_DIFFERENT = 3 / 4

local function suitOf(card)
  if type(card) == "number" then return card end
  return card and card.suit
end

--- 与 ziqiao_cards/skills/unexpectation.lua 的 compareSuitWith(..., true) 一致。
---@param usedSuit integer
---@param revealedSuit integer
---@return boolean
function M.differs(usedSuit, revealedSuit)
  if usedSuit == Card.Unknown or revealedSuit == Card.Unknown then return true end
  if usedSuit ~= revealedSuit and (usedSuit == Card.NoSuit or revealedSuit == Card.NoSuit) then
    return false
  end
  return usedSuit ~= revealedSuit
end

--- 使用者（选牌者）没有可见的异色牌时，从隐藏手牌里任取一张的异色概率。
local function hiddenDifferentChance(usedSuit)
  if usedSuit == Card.Unknown then return 1 end
  if usedSuit == Card.NoSuit then return 0 end
  return UNKNOWN_DIFFERENT
end

local function avoidDamage(ai, card, target, chooser, use)
  if not Heg.compareKingdomWith(chooser, target) then return false end
  if type(card) == "number" then card = Fk:cloneCard("ziqiao__unexpectation", card) end
  local amount = Damage.cardAmount(card, use, chooser) + Damage.targetBonus(ai.room, use, target)
  local outcome = Damage.assess(ai, target, amount, Damage.cardNature(card, use),
    { source = chooser, card = card })
  return Damage.avoidsFriendlyDamage(ai, chooser, target, outcome)
end

--- 展示牌命中（造成伤害）的概率。
---
--- 选牌者的可见范围决定能否直接选中期望的花色。估值者自己的可见范围用于
--- 补全隐藏牌的具体花色。两者可以不同：例如目标本人知道自己的暗手牌，
--- 但用牌者并不知道。
---@param used Card|integer 使用的【出其不意】或它的花色
---@param target Player 被展示手牌的角色
---@param chooser Player 选择展示哪张手牌的角色（用牌者）
---@param observer? Player 做估值的角色，默认同 chooser
---@param avoid? boolean 选择者希望避免伤害
---@return number
function M.chance(used, target, chooser, observer, avoid)
  if not target or not chooser then return 0 end
  observer = observer or chooser
  local usedSuit = suitOf(used)
  if usedSuit == nil then return 0 end

  local hidden, hiddenDiff, hiddenUnknown = 0, 0, 0
  local visibleUnknown = 0
  for _, id in ipairs(target:getCardIds("h")) do
    local seenByChooser = chooser:cardVisible(id, nil, true)
    local seenByObserver = observer:cardVisible(id, nil, true)
    if seenByChooser then
      if seenByObserver then
        if M.differs(usedSuit, Fk:getCardById(id).suit) == (not avoid) then return avoid and 0 or 1 end
      else
        visibleUnknown = visibleUnknown + 1
      end
    else
      hidden = hidden + 1
      if seenByObserver then
        if M.differs(usedSuit, Fk:getCardById(id).suit) then hiddenDiff = hiddenDiff + 1 end
      else
        hiddenUnknown = hiddenUnknown + 1
      end
    end
  end

  local different = hiddenDifferentChance(usedSuit)
  local noPreferred = (avoid and different or (1 - different)) ^ visibleUnknown
  -- When no preferred face is visible, the chooser takes a hidden card.
  -- If none remain, every available face gives the opposite result.
  local fallback = avoid and 1 or 0
  if hidden > 0 then fallback = (hiddenDiff + hiddenUnknown * different) / hidden end
  return (avoid and 0 or (1 - noPreferred)) + noPreferred * fallback
end

function M.hitChance(ai, card, target, chooser, use)
  chooser = chooser or ai.player
  if not target or target:isKongcheng() then return 0 end
  return M.chance(card, target, chooser, ai.player, avoidDamage(ai, card, target, chooser, use))
end

--- 把一次概率折算应用到已经算好的伤害值上。只调用一次，避免重复折算。
---@param ai table
---@param value number
---@param used Card|integer
---@param target Player
---@param chooser? Player
---@return number
function M.expected(ai, value, used, target, chooser, use)
  if not value or value == 0 then return value or 0 end
  local chance = M.hitChance(ai, used, target, chooser, use)
  if chance >= 1 then return value end
  if chance <= 0 then return 0 end
  return Personality.binaryValue(ai, chance, value)
end

--- 从目标手牌中选择要展示的牌。
---
--- 优先选择能达到本次伤害目标的明牌，其次从暗牌中选择，不读取暗牌牌面。
---@param ai table
---@param used Card|integer
---@param target Player
---@return integer?
function M.choose(ai, used, target, use)
  local chooser = ai and ai.player
  if not chooser or not target or target:isKongcheng() then return end
  local usedSuit = suitOf(used)
  if usedSuit == nil then return end

  local avoid = avoidDamage(ai, used, target, chooser, use)
  local hidden, fallback
  for _, id in ipairs(target:getCardIds("h")) do
    if chooser:cardVisible(id, nil, true) then
      if M.differs(usedSuit, Fk:getCardById(id).suit) == (not avoid) then return id end
      fallback = fallback or id
    elseif not hidden then
      hidden = id
    end
  end
  -- 无花色牌对任何牌都不“不同”；此时不必再公开一张暗牌。
  if hidden and (avoid or usedSuit ~= Card.NoSuit) then return hidden end
  return fallback or hidden
end

return M
