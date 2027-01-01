local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
return function(variant)
  return Z.active("ziqiao__skill_wei058_1", variant, {
    limit = function(self, p) return p:getMark(Z.gusheLimit) > 0 and 2 or 1 end,
    available = function(p) return not p:isKongcheng() end,
    target = function(p, to) return p:canPindian(to) end,
    resolve = function(room, p, to, name)
      local pd = p:pindian({ to }, name)
      local result = pd.results[to]
      if not result then return end
      if result.winner == p then
        Z.give(room, to, p, "h", 1, name)
      elseif not variant then
        Z.offer(room, p, { to }, name, true)
      end
    end,
  })
end
