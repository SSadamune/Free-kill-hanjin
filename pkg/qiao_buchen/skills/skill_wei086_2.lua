local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "qiao__skill_wei086_2" }
skill.qiaoImplemented = true
local H = require "packages.hegemony.util"
local function price(p, to) return p:distanceTo(to) - 1 end
skill:addEffect("active", {
  prompt = "#qiao_daoyun-activate",
  card_num = 0,
  target_num = 1,
  max_phase_use_time = 1,
  target_filter = function(self, p, to, selected)
    local n = price(p, to)
    return #selected == 0
      and n > 0
      and H.compareKingdomWith(p, to, true)
      and Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) >= n
  end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos[1]
    local n = price(p, to)
    if n <= 0 then return end
    local ids = room:askToDiscard(
      p,
      { min_num = n, max_num = n, include_equip = true, cancelable = false, skill_name = skill.name,
        prompt = "#qiao_daoyun-discard::" .. to.id .. ":" .. n }
    )
    if #ids ~= n or to.dead or p.dead then return end
    room:damage { from = p, to = to, damage = 1, skillName = skill.name }
    room:addTableMarkIfNeed(p, "qiao_daoyun-turn", to.id)
  end,
})
skill:addEffect("distance", {
  fixed_func = function(self, from, to)
    if table.contains(from:getTableMark("qiao_daoyun-turn"), to.id) then return 1 end
  end,
})

return skill
