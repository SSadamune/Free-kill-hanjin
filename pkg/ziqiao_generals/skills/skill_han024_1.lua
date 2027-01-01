-- HAN024 灵雎 · 竭缘
-- 当你对其他角色造成伤害时，或受到其他角色造成的伤害时，若其体力值大于等于你，
-- 你可以弃置一张红色牌，然后令此伤害+1或-1。

local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han024_1",
}
skill.ziqiaoImplemented = true

local OPT_PLUS = "#ziqiao__skill_han024_1-plus"
local OPT_MINUS = "#ziqiao__skill_han024_1-minus"
local SELECT_SKILL = "#ziqiao__skill_han024_1_select"

local function discardableRed(player)
  return Discard.discardableCards(player, {include_equip = true, pattern = ".|.|red", skill_name = skill.name})
end

skill:addAuxActiveSkill(SELECT_SKILL, {
  include_equip = true,
  expand_pile = Discard.discardSkillPile,
  card_num = 1,
  target_num = 0,
  interaction = function(self)
    local choices = (self._extra_data and self._extra_data.isDealing == false)
      and { OPT_MINUS, OPT_PLUS }
      or { OPT_PLUS, OPT_MINUS }
    return UI.ComboBox { choices = choices }
  end,
  card_filter = function(self, player, to_select, selected)
    return #selected == 0 and table.contains(discardableRed(player), to_select)
  end,
})

local function makeEffect(isDealing)
  return {
    anim_type = isDealing and "offensive" or "defensive",
    can_trigger = function(self, event, target, player, data)
      if target ~= player or not player:hasSkill(skill.name) then return false end
      local other = isDealing and data.to or data.from
      if other == nil or other == player then return false end
      return other.hp >= player.hp and (not player:isKongcheng() or #discardableRed(player) > 0)
    end,
    on_cost = function(self, event, target, player, data)
      local room = player.room
      local other = isDealing and data.to or data.from
      -- 在底部主选牌区合并显示手牌与合法红色装备，并在同一操作栏选择增减伤分支。
      local ok, reply = room:askToUseActiveSkill(player, {
        skill_name = SELECT_SKILL,
        prompt = "#ziqiao__skill_han024_1-discard::" .. other.id,
        cancelable = true,
        skip = true,
        extra_data = { skillName = skill.name, isDealing = isDealing },
      })
      if not ok or type(reply) ~= "table" then return false end
      local cards, choice = reply.cards, reply.interaction
      if (choice == OPT_PLUS or choice == OPT_MINUS) and type(cards) == "table"
        and #cards == 1 and table.contains(discardableRed(player), cards[1]) then
        Selection.confirm(room, player)
        event:setCostData(self, { cards = cards, choice = choice })
        return true
      end
      return false
    end,
    on_use = function(self, event, target, player, data)
      local room = player.room
      local cost = event:getCostData(self) or {}
      local cards, choice = cost.cards, cost.choice
      if type(cards) ~= "table" or #cards ~= 1 then return end
      -- 按通用消耗裁定：选定合法牌并执行弃置动作后，即视为已支付消耗。
      if not Discard.payDiscardCost(player, cards, {include_equip = true, pattern = ".|.|red", skill_name = skill.name}) then return end
      if choice == OPT_PLUS then
        data:changeDamage(1)
      elseif choice == OPT_MINUS then
        if data.damage <= 1 then
          data:preventDamage()
        else
          data:changeDamage(-1)
        end
      end
    end,
  }
end

skill:addEffect(fk.DamageCaused, makeEffect(true))
skill:addEffect(fk.DamageInflicted, makeEffect(false))

Fk:loadTranslationTable {
  [skill.name] = "竭缘",
  [":" .. skill.name] = "当你对其他角色造成伤害时，或受到其他角色造成的伤害时，若其体力值大于等于你，你可以弃置一张红色牌，然后令此伤害+1或-1。",
  ["#ziqiao__skill_han024_1-discard"] = "竭缘：你可以弃置一张红色牌，令与 %dest 之间的此伤害+1或-1",
  [OPT_PLUS] = "伤害+1",
  [OPT_MINUS] = "伤害-1",
}

return skill
