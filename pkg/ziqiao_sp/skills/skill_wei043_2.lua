-- WEI043 陈琳 · 刀笔
-- 有角色使用普通【杀】指定目标后，你可以弃置一张牌，然后将此【杀】改为冰【杀】。
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei043_2",
}
skill.ziqiaoImplemented = true

local function isNormalSlash(card)
  if card == nil or card.trueName ~= "slash" then return false end
  if card.name ~= "ziqiao__slash" and card.name ~= "slash" then return false end
  return card.damage_type == nil or card.damage_type == fk.NormalDamage
end

skill:addEffect(fk.TargetSpecified, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    if not player:hasSkill(skill.name) or not SP.present(player) then return false end
    if data == nil or not data.firstTarget or not isNormalSlash(data.card) then return false end
    return SharedDiscard.check(player, {
      skill_name = skill.name,
      discard_mode = "cost",
      include_equip = true,
      min_num = 1,
      max_num = 1,
    }).executable
  end,
  on_cost = function(self, event, target, player, data)
    local ids = player.room:askToDiscard(player, {
      min_num = 1,
      max_num = 1,
      include_equip = true,
      discard_mode = "cost",
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_wei043_2-discard:" .. (target and target.id or player.id),
    })
    return ids ~= nil and #ids > 0
  end,
  on_use = function(self, event, target, player, data)
    local use = data.use
    if not use or not use.card then return end
    local oldAdapt = use.card.extra_data and use.card.extra_data.ziqiao_adaptation
    use:changeCard("ziqiao__ice__slash", use.card.suit, use.card.number, skill.name)
    if oldAdapt then
      use.card.extra_data = table.simpleClone(use.card.extra_data or {})
      use.card.extra_data.ziqiao_adaptation = table.clone(oldAdapt)
    end
    data.card = use.card
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei043_2-discard"] = "刀笔：你可以弃置一张牌，将 %src 使用的普通【杀】改为冰【杀】",
}

return skill
