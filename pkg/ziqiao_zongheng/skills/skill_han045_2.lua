local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local H = require "packages.hegemony.util"
local present = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets").isPresent
local skill = fk.CreateSkill { name = "ziqiao__skill_han045_2" }

skill:addEffect(fk.Damage, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and data.from ~= player and present(data.from)
      and H.compareKingdomWith(data.from, data.to)
      and Discard.discardableCount(player, {include_equip = true, skill_name = skill.name}) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local cards = player.room:askToDiscard(player, {
      min_num = 1, max_num = 1, include_equip = true, cancelable = true, skip = true,
      skill_name = skill.name, prompt = "#ziqiao_xunshou-discard::" .. data.from.id,
    })
    if #cards ~= 1 then return false end
    event:setCostData(self, { cards = cards })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    room:throwCard(event:getCostData(self).cards, skill.name, player, player)
    if present(data.from) then
      room:damage { from = player, to = data.from, damage = 1, skillName = skill.name }
    end
  end,
})

Fk:loadTranslationTable {
  [skill.name] = "巡狩",
  [":" .. skill.name] = "其他角色对与其势力相同的角色造成伤害后，你可以弃置一张牌并对来源造成1点伤害。",
  ["#ziqiao_xunshou-discard"] = "巡狩：你可以弃置一张牌，对 %dest 造成1点伤害",
}
return skill
