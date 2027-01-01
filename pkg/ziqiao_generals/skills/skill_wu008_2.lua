-- WU008 孙尚香 · 枭姬
--
-- 规则基线：docs/rules/standard-generals.md 吴区 WU008。
-- 同一次移动中失去装备区里的牌，只能发动一次。回合外改为摸两张。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu008_2",
}
skill.ziqiaoImplemented = true

--- 本次移动是否有牌离开该角色的装备区。
---@param player ServerPlayer
---@param data MoveCardsData[]
---@return boolean
local function lostEquipment(player, data)
  for _, move in ipairs(data or {}) do
    if move.from == player and (move.to ~= player or move.toArea ~= Card.PlayerEquip) then
      for _, info in ipairs(move.moveInfo or {}) do
        if info.fromArea == Card.PlayerEquip then
          return true
        end
      end
    end
  end
  return false
end

skill:addEffect(fk.AfterCardsMove, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    if not player:hasSkill(skill.name) or player.dead then return false end
    return lostEquipment(player, data)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu008_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local n = player.room.current == player and 1 or 2
    player:drawCards(n, skill.name)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu008_2-invoke"] = "枭姬：你可以摸牌（回合外改为摸两张）",
}

return skill
