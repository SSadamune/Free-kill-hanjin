-- WU007 陆逊 · 度势
--
-- 你可以将本回合未置入过弃牌堆的花色的一张牌当【以逸待劳】使用，然后若
-- 均已置入过，你可以令一名小势力角色选择是否将X张红色牌当【火烧连营】
-- 使用（X为目标数）。
--
-- 花色历史由模式级公开标记提供（rules/wu_history.lua），客户端与服务端
-- 使用同一份数据；不在客户端读取服务端事件树。使用【以逸待劳】后，其
-- 子牌已进入弃牌堆，再检查四种花色是否均已置入过。
local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.card_materials"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu007_2",
}
skill.ziqiaoImplemented = true

local H = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wu_history"
local KingdomSize = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.kingdom_size"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local Heg = require "packages.hegemony.util"

local BURNING = "ziqiao__burning_camps"

local function burningTargetsFor(player)
  local prev = player:getNextAlive()
  if prev == nil or prev == player then return {} end
  local others = Heg.getFormationRelation(prev)
  return table.filter(player.room:getPresentPlayers(), function(p)
    return not p:isRemoved() and (p == prev or table.contains(others, p))
  end)
end

skill.ziqiaoBurningTargets = burningTargetsFor

local function usableCards(player)
  return table.filter(Materials.withEquip(player), function(id)
    local card = Fk:getCardById(id)
    return (card.suit == Card.Spade or card.suit == Card.Heart
      or card.suit == Card.Club or card.suit == Card.Diamond)
      and not H.hasSuit(player, card.suit)
      and not player:prohibitUse(card)
  end)
end

local function isRed(id)
  return Fk:getCardById(id).color == Card.Red
end

skill:addEffect("viewas", {
  anim_type = "drawcard",
  pattern = "await_exhausted|.|.|.|ziqiao__await_exhausted",
  prompt = "#ziqiao__skill_wu007_2-prompt",
  handly_pile = true,
  filter_pattern = {
    min_num = 1,
    max_num = 1,
    pattern = ".",
  },
  card_filter = function(self, player, to_select, selected)
    if #selected >= 1 then return false end
    return table.contains(usableCards(player), to_select)
  end,
  view_as = function(self, player, cards)
    if #cards ~= 1 or not table.contains(usableCards(player), cards[1]) then return nil end
    local card = Fk:cloneCard("ziqiao__await_exhausted")
    card.skillName = skill.name
    card:addSubcard(cards[1])
    return card
  end,
  enabled_at_play = function(self, player)
    return player.phase == Player.Play and #usableCards(player) > 0
  end,
  enabled_at_response = function(self, player, response)
    return not response and #usableCards(player) > 0
  end,
  after_use = function(self, player, use)
    if player == nil or player.dead or use == nil or use.card == nil then return end
    if not H.allSuits(player) then return end
    local room = player.room
    local _, small = KingdomSize.groups(room)
    local minors = table.filter(room:getPresentPlayers(), function(p) return small[p] end)
    if #minors == 0 then return end
    local chosen = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = 1,
      targets = minors,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu007_2-minor",
      cancelable = true,
    })
    local target = chosen and chosen[1]
    if target == nil or target.dead or target:isRemoved() then return end

    local targets = burningTargetsFor(target)
    local x = #targets
    -- 手牌与木马牌在询问前只计张数，装备区可以按公开颜色计算。
    local extra = target:getHandlyIds(false)
    local upperBound = target:getHandcardNum() + #extra + #table.filter(target:getCardIds("e"), isRed)
    if x <= 0 or upperBound < x then return end
    local picked = room:askToCards(target, {
      include_equip = true,
      expand_pile = extra,
      min_num = x,
      max_num = x,
      pattern = ".|.|red",
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu007_2-burn:::" .. x,
      cancelable = true,
    })
    if picked == nil or #picked ~= x then return end
    local available = Materials.withEquip(target)
    for _, id in ipairs(picked) do
      if not table.removeOne(available, id) or not isRed(id) then return end
    end
    -- 主效果是真实的【火烧连营】使用；目标已按该牌规则计算。
    local card = Fk:cloneCard(BURNING)
    card.skillName = skill.name
    card:addSubcards(Card:getIdList(picked))
    room:useCard(UseCardData:new {
      from = target,
      tos = targets,
      card = card,
      extraUse = true,
      extra_data = {},
    })
  end,
})

skill.burningTargetsFor = burningTargetsFor

Fk:loadTranslationTable {
  ["ziqiao__skill_wu007_2"] = "度势",
  ["#ziqiao__skill_wu007_2-prompt"] = "度势：将一张本回合未置入过弃牌堆的花色的牌当【以逸待劳】使用",
  ["#ziqiao__skill_wu007_2-minor"] = "度势：选择一名小势力角色",
  ["#ziqiao__skill_wu007_2-burn"] = "度势：你可以将 %arg 张红色牌当【火烧连营】使用",
}

return skill
