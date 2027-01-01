-- HAN088 刘曦 · 夙兴
-- 与你势力相同的角色攻击范围+X（X为“戈”数），若已包含所有其他势力角色，
-- 其可以将任意张“戈”当等量牌名字数的伤害牌使用。
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han088_2",
}
skill.ziqiaoImplemented = true

local DAMAGE_CARDS = {
  { id = "ziqiao__slash", len = 1 },
  { id = "ziqiao__fire__slash", len = 1 },
  { id = "ziqiao__thunder__slash", len = 1 },
  { id = "ziqiao__ice__slash", len = 1 },
  { id = "ziqiao__duel", len = 2 },
  { id = "ziqiao__fire_attack", len = 2 },
  { id = "ziqiao__archery_attack", len = 4 },
  { id = "ziqiao__savage_assault", len = 4 },
  { id = "ziqiao__drowning", len = 4 },
  { id = "ziqiao__unexpectation", len = 4 },
  { id = "ziqiao__burning_camps", len = 4 },
  { id = "ziqiao__collateral", len = 4 },
}

local LEN_BY_NAME = {}
local ALL_NAMES = {}
for _, item in ipairs(DAMAGE_CARDS) do
  LEN_BY_NAME[item.id] = item.len
  table.insert(ALL_NAMES, item.id)
end

local function availableDamageNames(player)
  local room = Fk:currentRoom()
  if not room or not SP.coversAllOtherFactions(room, player) then return {} end
  local ge = SP.suxingGeCards(room, player)
  if #ge == 0 then return {} end
  local names = {}
  for _, item in ipairs(DAMAGE_CARDS) do
    if item.len <= #ge then
      local card = Fk:cloneCard(item.id)
      card.skillName = skill.name
      if player:canUse(card) and not player:prohibitUse(card) then
        table.insert(names, item.id)
      end
    end
  end
  return names
end

function skill.attachViewAs(targetSkill)
  targetSkill:addEffect("viewas", {
    anim_type = "offensive",
    prompt = "#ziqiao__skill_han088_2-use",
    pattern = "slash,duel,fire_attack,archery_attack,savage_assault,drowning,unexpectation,burning_camps,collateral",
    expand_pile = function(self, player)
      return SP.suxingGeCards(Fk:currentRoom(), player)
    end,
    interaction = function(self, player)
      local choices = availableDamageNames(player)
      if #choices == 0 then return end
      return UI.CardNameBox { choices = choices, all_choices = ALL_NAMES }
    end,
    card_filter = function(self, player, to_select, selected)
      local chosen = self.interaction and self.interaction.data
      local need = chosen and LEN_BY_NAME[chosen] or 0
      if need <= 0 or #selected >= need then return false end
      return table.contains(SP.suxingGeCards(Fk:currentRoom(), player), to_select)
    end,
    view_as = function(self, player, cards)
      local chosen = self.interaction and self.interaction.data
      local need = chosen and LEN_BY_NAME[chosen] or 0
      if need <= 0 or #cards ~= need then return nil end
      local card = Fk:cloneCard(chosen)
      card:addSubcards(cards)
      card.skillName = skill.name
      return card
    end,
    enabled_at_play = function(self, player)
      return #availableDamageNames(player) > 0
    end,
    enabled_at_response = function(self, player, response)
      if response then return false end
      local names = availableDamageNames(player)
      if #names == 0 then return false end
      local pat = Fk.currentResponsePattern and Exppattern:Parse(Fk.currentResponsePattern)
      if not pat then return false end
      return table.find(names, function(n) return pat:match(Fk:cloneCard(n)) end) ~= nil
    end,
  })
end

skill.attachViewAs(skill)

skill:addEffect("atkrange", {
  correct_func = function(self, from)
    local room = Fk:currentRoom()
    if not room or not from or not SP.present(from) then return 0 end
    local bonus = 0
    for _, owner in ipairs(room:getPresentPlayers()) do
      if PublicSkills.isShown(owner, skill.name) and H.compareKingdomWith(owner, from) then
        bonus = bonus + #owner:getPile(SP.GE_PILE)
      end
    end
    return bonus
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han088_2-use"] = "夙兴：选择伤害牌名并将等量张“戈”当该牌使用",
}

return skill
