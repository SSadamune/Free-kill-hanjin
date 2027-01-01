local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
return function(variant)
  return Z.active("ziqiao__skill_wu089_2", variant, {
    resolve = function(room, p, to, name)
      local count = to.maxHp - to:getHandcardNum()
      if not variant and count > 0 then to:drawCards(count, name) end
      if to.dead then return end
      if to:getMark(Z.handBan) == 0 then
        room:setPlayerMark(to, Z.handBanSource, name)
        room:setPlayerMark(to, Z.handBan, 1)
      end
      if not variant then Z.offer(room, p, { to }, name) end
    end,
  })
end
