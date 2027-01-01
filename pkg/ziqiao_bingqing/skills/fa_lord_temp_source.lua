local Grants = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_lord_grants"
local skill = fk.CreateSkill { name = Grants.source }
skill:addEffect(fk.TurnStart, {
  global = true,
  can_refresh = function(self, event, target, player)
    return target == player and player.tag.ziqiao_fa_temp_grants ~= nil
  end,
  on_refresh = function(self, event, target, player) Grants.expire(player.room, player) end,
})
return skill
