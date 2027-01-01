-- HAN029 吴匡 · 卫宫
-- 与你势力相同的角色受到【杀】的伤害后，与你势力相同的角色均可以将X张牌当【杀】对来源使用
-- （X为本回合置入弃牌堆的类别数），直到来源以此法受到伤害。
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local CardSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local Targets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han029_1",
}
skill.ziqiaoImplemented = true

local function sameKingdomOrSelf(player, other)
  return other == player or H.compareKingdomWith(player, other)
end

local function mayAnswer(owner, who, source)
  if who == source or not SP.present(who) then return false end
  if owner:hasShownSkill(skill.name) then return sameKingdomOrSelf(owner, who) end
  if who ~= owner or not owner:hasSkill(skill.name) then return false end
  local deputy = CardSkills.revealPosition(owner, skill.name)
  return deputy ~= nil and not owner:prohibitReveal(deputy)
end

local function counterSlash(ids)
  local slash = Fk:cloneCard("ziqiao__slash")
  slash.skillName = skill.name
  slash:addSubcards(ids)
  return slash
end

-- 素材会改变【杀】的花色和禁用条件。X 至多为 3，找到第一组合格的牌即可询问。
local function canAnswer(owner, who, source, x)
  if x == 0 or not mayAnswer(owner, who, source) then return false end
  local available, picked = who:getCardIds("he"), {}
  local function findPayment(start)
    if #picked == x then
      local slash = counterSlash(picked)
      return not who:prohibitUse(slash) and not who:isProhibited(source, slash)
    end
    for i = start, #available - (x - #picked) + 1 do
      table.insert(picked, available[i])
      if findPayment(i + 1) then return true end
      table.remove(picked)
    end
    return false
  end
  return findPayment(1)
end

local function counter(room, owner, who, source, opportunity)
  local x = SP.discardTypesCount(room)
  if not canAnswer(owner, who, source, x) then return end
  local picked = room:askToCards(who, {
    min_num = x, max_num = x, include_equip = true, cancelable = true,
    skill_name = skill.name, prompt = "#ziqiao__skill_han029_1-use:" .. source.id .. "::" .. x,
  })
  if not picked or #picked ~= x or x ~= SP.discardTypesCount(room) or not SP.present(source)
    or not mayAnswer(owner, who, source) then return end
  local available = who:getCardIds("he")
  for _, id in ipairs(picked) do
    if not table.removeOne(available, id) then return end
  end
  local use = Targets.useCard(room, who, {
    from = who, tos = {source}, card = counterSlash(picked), extraUse = true, damageDealt = {},
    extra_data = { ziqiao_weigong = opportunity },
  }, Targets.explicit({ other_roles = true }, { fixed_targets = {source.id} }))
  return use and (use.damageDealt[source] or 0) > 0
end

skill:addEffect(fk.Damaged, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if not SP.present(player) or not player:hasSkill(skill.name) then return false end
    if target == nil or data == nil or (data.damage or 0) <= 0 then return false end
    if not (data.card and data.card.trueName == "slash") then return false end
    if not (data.from and SP.present(data.from)) then return false end
    if not sameKingdomOrSelf(player, target) then return false end
    local x = SP.discardTypesCount(player.room)
    return table.find(player.room:getPresentPlayers(), function(who)
      return canAnswer(player, who, data.from, x)
    end) ~= nil
  end,
  on_trigger = function(self, event, target, player, data)
    local room = player.room
    local source = data.from
    local order = room:getPresentPlayers()
    room:sortByAction(order)
    local opportunity = { owner = player.id }
    for _, who in ipairs(order) do
      if not SP.present(source) or not SP.present(player) or not player:hasSkill(skill.name) then break end
      if counter(room, player, who, source, opportunity) then break end
    end
  end,
})

-- 选牌或开始 PreCardUse 时仍可能取消。首张反击杀实际声明后，才登记此次发动并明置技能来源。
skill:addEffect(fk.AfterCardUseDeclared, {
  can_refresh = function(self, event, target, player, data)
    local opportunity = data.extra_data and data.extra_data.ziqiao_weigong
    return opportunity and opportunity.owner == player.id and not opportunity.invoked
      and data.card.trueName == "slash" and player:hasSkill(skill.name)
      and (target == player or player:hasShownSkill(skill.name))
  end,
  on_refresh = function(self, event, target, player, data)
    data.extra_data.ziqiao_weigong.invoked = true
    player.room:useSkill(player, Fk.skills[skill.name], nil, { cost_data = { ziqiaoInvoker = target.id } })
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han029_1-use"] = "卫宫：你可以将 %arg 张牌当【杀】对 %src 使用",
}

return skill
