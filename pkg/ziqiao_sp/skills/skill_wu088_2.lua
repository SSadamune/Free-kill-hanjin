-- WU088 周夷 · 断念
-- 出牌阶段结束时，你可以弃置所有手牌，然后摸牌至体力上限。
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu088_2",
}
skill.ziqiaoImplemented = true

local function discardableHandIds(player)
  local hand = player:getCardIds("h")
  if #hand == 0 then return nil end
  local discardable = table.filter(hand, function(id)
    return not player:prohibitDiscard(Fk:getCardById(id))
  end)
  if #discardable ~= #hand then return nil end
  return discardable
end

skill:addEffect(fk.EventPhaseEnd, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or data == nil or data.phase ~= Player.Play then return false end
    if not player:hasSkill(skill.name) or not SP.present(player) then return false end
    local ids = discardableHandIds(player)
    return ids ~= nil and #ids > 0
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu088_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local ids = discardableHandIds(player)
    if not ids or #ids == 0 then return end
    room:throwCard(ids, skill.name, player, player)
    if SP.present(player) then
      local need = player.maxHp - player:getHandcardNum()
      if need > 0 then
        player:drawCards(need, skill.name)
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu088_2-invoke"] = "断念：你可以弃置所有手牌，然后摸牌至体力上限",
}

return skill
