-- JIN043 邓艾 · 资粮
-- 副将技，与你势力相同的角色受到伤害后，你可以将一张“田”交给该角色。
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin043_3",
  tags = { Skill.DeputyPlace },
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.Damaged, {
  global = true,
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return player ~= nil and player:hasSkill(skill.name) and SP.present(player)
      and target ~= nil and SP.present(target)
      and H.compareKingdomWith(player, target)
      and #player:getPile(SP.TIAN_PILE) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local tian = player:getPile(SP.TIAN_PILE)
    if #tian == 0 then return false end
    local chosen = player.room:askToCards(player, {
      min_num = 1,
      max_num = 1,
      include_equip = false,
      pattern = tostring(Exppattern { id = tian }),
      expand_pile = SP.TIAN_PILE,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_jin043_3-give::" .. target.id,
    })
    if chosen and #chosen == 1 then
      event:setCostData(self, { cards = chosen })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local cards = (event:getCostData(self) or {}).cards or {}
    if #cards == 1 and SP.present(target) and table.contains(player:getPile(SP.TIAN_PILE), cards[1]) then
      player.room:obtainCard(target, cards, true, fk.ReasonGive, player, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin043_3-give"] = "资粮：你可以将一张“田”交给 %dest",
}

return skill
