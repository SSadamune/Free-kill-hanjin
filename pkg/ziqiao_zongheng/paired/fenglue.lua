local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
return function(variant)
  return Z.active("ziqiao__skill_qun078_1", variant, {
    available = function(p) return not p:isKongcheng() end,
    target = function(p, to) return p:canPindian(to) end,
    resolve = function(room, p, to, name)
      local pd = p:pindian({ to }, name)
      local result = pd.results[to]
      if not result then return end
      if result.winner == p then
        Z.give(room, to, p, "hej", variant and 1 or 2, name)
      elseif result.winner == to then
        Z.give(room, p, to, "he", variant and 2 or 1, name)
      end
      if not variant then Z.offer(room, p, { to }, name) end
    end,
  })
end
