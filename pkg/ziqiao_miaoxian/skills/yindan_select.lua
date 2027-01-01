local Yindan = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.yindan"
local skill = fk.CreateSkill { name = "#ziqiao_yindan_select" }
skill:addEffect("active", {
  card_num = 0, min_target_num = 2, max_target_num = 999,
  card_filter = Util.FalseFunc,
  target_filter = function(self, player, to, selected)
    if not Yindan.accept(player, to, selected) then return false end
    return #selected > 0 or table.find(Fk:currentRoom():getPresentPlayers(), function(other)
      return Yindan.accept(player, other, { to })
    end) ~= nil
  end,
})
return skill
