local Heg = require "packages.hegemony.util"
local Ascension = require "packages.qiao.pkg.qiao_mode.rules.ascension"
local Selection = require "packages.qiao.pkg.qiao_mode.rules.trigger_selection"
local present = require("packages.qiao.pkg.qiao_mode.rules.removed_targets").isPresent

local skill = fk.CreateSkill { name = "qiao__skill_wei037_1" }
skill.qiaoImplemented = true

local RESET, CHAIN = "qiao-xinggong-reset", "qiao-xinggong-chain"

local function options(player)
  local room = Fk:currentRoom()
  local choices = {}
  if player.chained then table.insert(choices, RESET) end
  if table.find(room:getPresentPlayers(), function(other)
    if other.chained then return false end
    if Heg.compareKingdomWith(player, other) then return true end
    -- 暗将先明置。普通十人局已有四魏时，曹叡会转野。
    return player.kingdom == "unknown" and other.kingdom ~= "unknown"
      and Heg.compareExpectedKingdomWith(player, other)
      and not Ascension.population_blocks(room, player, Heg.getKingdom(other))
  end) then
    table.insert(choices, CHAIN)
  end
  return choices, { RESET, CHAIN }
end

skill:addEffect("active", {
  anim_type = "support",
  prompt = "#qiao-xinggong",
  card_num = 0,
  target_num = 0,
  max_phase_use_time = 1,
  card_filter = Util.FalseFunc,
  interaction = Selection.optionButtons(skill, options),
  on_use = function(self, room, effect)
    local player = effect.from
    if effect.interaction_data == RESET then
      if player.chained then player:setChainState(false) end
    elseif effect.interaction_data == CHAIN then
      local allies = table.filter(room:getPresentPlayers(), function(other)
        return Heg.compareKingdomWith(player, other)
      end)
      room:sortByAction(allies)
      for _, other in ipairs(allies) do
        if present(other) and not other.chained and room:askToSkillInvoke(other, {
          skill_name = skill.name, prompt = "#qiao-xinggong-chain::" .. player.id,
        }) and other:setChainState(true) then
          if present(other) then other:drawCards(1, skill.name) end
          if present(player) then player:drawCards(1, skill.name) end
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#qiao-xinggong"] = "兴宫：重置自己，或令同势力角色依次选择是否横置并与你各摸一张牌",
  [RESET] = "重置自己",
  [CHAIN] = "令同势力角色选择是否横置并与你各摸一张牌",
  ["#qiao-xinggong-chain"] = "兴宫：你可以横置，然后你与 %dest 各摸一张牌",
}

return skill
