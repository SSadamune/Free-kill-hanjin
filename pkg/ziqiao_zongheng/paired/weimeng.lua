local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
local Prey = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prey"
return function(variant)
  return Z.active("ziqiao__skill_shu074_2", variant, {
    available = function(p) return (variant and p.maxHp or p.hp) > 0 end,
    target = function(p, to) return not to:isKongcheng() end,
    resolve = function(room, p, to, name)
      local cap = math.min(variant and p.maxHp or p.hp, to:getHandcardNum())
      if cap < 1 then return end
      local cards = room:askToChooseCards(p, {
        target = to, flag = "h", min = 1, max = cap, skill_name = name,
        prompt = "#ziqiao_weimeng-take::" .. to.id .. ":" .. name .. ":" .. cap,
      })
      local taken = Prey.obtain(room, p, cards, name)
      if #taken == 0 then return end
      Z.give(room, p, to, "he", #taken, name)
      if not variant then Z.offer(room, p, { to }, name) end
    end,
  })
end
