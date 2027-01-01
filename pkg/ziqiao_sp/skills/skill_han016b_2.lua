-- HAN016B 骆俊 · 皆兵
-- 与你势力相同的角色可以将包含两种颜色的所有手牌当【无懈可击】或无距离限制的【杀】使用。
-- 仅可转化为普通【无懈可击】（ziqiao__nullification），不可转化为国无懈；不可用于纯打出。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han016b_2",
}
skill.ziqiaoImplemented = true

local CARD_NAMES = { "ziqiao__slash", "ziqiao__nullification" }

local function hasBothColorsHand(player)
  local hand = player:getCardIds("h")
  if #hand < 2 then return false end
  local hasRed, hasBlack = false, false
  for _, cid in ipairs(hand) do
    local c = Fk:getCardById(cid)
    if c then
      if c.color == Card.Red then hasRed = true end
      if c.color == Card.Black then hasBlack = true end
      if hasRed and hasBlack then return true end
    end
  end
  return false
end

local function makeCard(player, name, skillName)
  local hand = player:getCardIds("h")
  local card = Fk:cloneCard(name)
  card:addSubcards(hand)
  card.skillName = skillName
  return card
end

local function availableNames(player, skillName, forNullification)
  if not hasBothColorsHand(player) then return {} end
  if skillName == SP.JIEBING_ATTACHED and not SP.hasOtherJiebingProvider(Fk:currentRoom(), player) then
    return {}
  end
  local names = {}
  if forNullification then
    local card = makeCard(player, "ziqiao__nullification", skillName)
    if not player:prohibitUse(card) then
      table.insert(names, "ziqiao__nullification")
    end
    return names
  end
  local pat = Fk.currentResponsePattern and Exppattern:Parse(Fk.currentResponsePattern) or nil
  for _, name in ipairs(CARD_NAMES) do
    local card = makeCard(player, name, skillName)
    if not player:prohibitUse(card) then
      if pat ~= nil then
        if pat:match(card) then
          table.insert(names, name)
        end
      elseif name == "ziqiao__slash" and player:canUse(card) then
        table.insert(names, name)
      end
    end
  end
  return names
end

function skill.attachViewAs(targetSkill)
  targetSkill:addEffect("viewas", {
    anim_type = "offensive",
    prompt = "#ziqiao__skill_han016b_2-prompt",
    pattern = "slash,nullification",
    interaction = function(self, player)
      local pat = Fk.currentResponsePattern
      local forNull = pat ~= nil and Exppattern:Parse(pat):match(Fk:cloneCard("ziqiao__nullification"))
        and not Exppattern:Parse(pat):match(Fk:cloneCard("ziqiao__slash"))
      local choices = availableNames(player, targetSkill.name, forNull)
      if #choices == 0 then return nil end
      return UI.CardNameBox {
        choices = choices,
        all_choices = CARD_NAMES,
      }
    end,
    card_filter = Util.FalseFunc,
    view_as = function(self, player, cards)
      local hand = player:getCardIds("h")
      if #hand < 2 or not hasBothColorsHand(player) then return nil end
      if #cards > 0 then
        if #cards ~= #hand then return nil end
        for _, id in ipairs(cards) do
          if not table.contains(hand, id) then return nil end
        end
      end
      local chosen = self.interaction and self.interaction.data
      if chosen ~= "ziqiao__slash" and chosen ~= "ziqiao__nullification" then
        return nil
      end
      return makeCard(player, chosen, targetSkill.name)
    end,
    before_use = function(self, player, use)
      if use == nil or use.card == nil then return targetSkill.name end
      if use.card.name ~= "ziqiao__slash" and use.card.name ~= "ziqiao__nullification" then
        return targetSkill.name
      end
      local hand = player:getCardIds("h")
      local subs = use.card.subcards or {}
      if #subs ~= #hand or not hasBothColorsHand(player) then
        return targetSkill.name
      end
      for _, id in ipairs(subs) do
        if not table.contains(hand, id) then return targetSkill.name end
      end
    end,
    enabled_at_play = function(self, player)
      return #availableNames(player, targetSkill.name, false) > 0
    end,
    enabled_at_response = function(self, player, response)
      if response then return false end
      return #availableNames(player, targetSkill.name, false) > 0
    end,
    enabled_at_nullification = function(self, player)
      return #availableNames(player, targetSkill.name, true) > 0
    end,
  })
end

skill.attachViewAs(skill)

Fk:loadTranslationTable {
  ["#ziqiao__skill_han016b_2-prompt"] = "皆兵：将包含两种颜色的所有手牌当【无懈可击】或无距离限制的【杀】使用",
}

return skill
