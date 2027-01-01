local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill { name = "ziqiao__skill_shu068_1" }

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    if target == nil or target == player or target.phase ~= Player.Finish then return false end
    if not SP.present(player) or not SP.present(target) or not player:hasSkill(skill.name) then
      return false
    end
    if not H.compareKingdomWith(player, target) then return false end
    return math.min(5, target:getHandcardNum()) > player:getHandcardNum()
  end,
  on_cost = function(self, event, target, player, data)
    local diff = math.min(5, target:getHandcardNum()) - player:getHandcardNum()
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu068_1-invoke:" .. target.id .. "::" .. diff,
    })
  end,
  on_use = function(self, event, target, player, data)
    if not SP.present(player) or not SP.present(target) then return end
    local diff = math.min(5, target:getHandcardNum()) - player:getHandcardNum()
    if diff > 0 then
      player:drawCards(diff, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu068_1-invoke"] = "蒙荫：是否摸 %arg 张牌（摸至与 %src 手牌数相同，至多摸至五张）？",
}

return skill
