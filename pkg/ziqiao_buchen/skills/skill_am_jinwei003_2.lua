local skill = fk.CreateSkill { name = "ziqiao__skill_am_jinwei003_2" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, player)
    return target == player and player:hasSkill(skill.name) and not player:isKongcheng()
  end,
  on_use = function(self, event, target, player)
    player:showCards(player:getCardIds("h"))
    if player.dead then return end
    local targets = table.filter(player.room:getOtherPlayers(player, false), function(p)
      return not p:isRemoved() and p:getHandcardNum() <= player:getHandcardNum()
    end)
    local other = B.choose(player, targets, skill.name, "#ziqiao_zhaoxin-swap", true)
    if other then player.room:swapAllCards(player, { player, other }, skill.name, "h") end
  end,
})
Fk:loadTranslationTable { ["#ziqiao_zhaoxin-swap"] = "昭心：选择一名手牌数不大于你的其他角色交换全部手牌" }

return skill
