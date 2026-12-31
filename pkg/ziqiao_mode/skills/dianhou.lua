local H = require "packages.hegemony.util"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"

local skill = fk.CreateSkill { name = Dianhou.skill }
local names = { "ziqiao__slash", "ziqiao__jink" }

local function choices(player)
  if player:getMark(Dianhou.mark) == 0 then return {} end
  local request = Dianhou.robotRequest(player)
  if request and request.pattern then
    return table.filter(names, function(name)
      local card = Fk:cloneCard(name)
      card.skillName = skill.name
      return request:cardFeasible(card)
    end)
  end
  return player:getViewAsCardNames(skill.name, names, {})
end

skill:addEffect("viewas", {
  pattern = "slash,jink",
  prompt = "#ziqiao_dianhou",
  interaction = function(self, player)
    local available = choices(player)
    if #available > 0 then
      return UI.CardNameBox { choices = available, all_choices = names, default = available[1] }
    end
  end,
  card_filter = Util.FalseFunc,
  view_as = function(self, player, cards)
    local name = self.interaction.data
    if #cards ~= 0 or player:getMark(Dianhou.mark) == 0 or not table.contains(names, name) then return end
    local card = Fk:cloneCard(name)
    card.skillName = skill.name
    return card
  end,
  on_use = function(self, room, effect, card, params)
    if not card then return skill.name end
    local player = effect.from
    if params then
      if params.pattern and not card:matchVSPattern(params.pattern) then return skill.name end
      if params.is_response then
        if player:prohibitResponse(card) then return skill.name end
      elseif player:prohibitUse(card) or (card.is_passive and (params.extra_data or {}).not_passive) then
        return skill.name
      end
    elseif not player:canUse(card) then
      return skill.name
    end
    return ViewAsSkill.onUse(self, room, effect, card, params)
  end,
  before_use = function(self, player, use)
    if player:getMark(Dianhou.mark) == 0 then return skill.name end
    H.removeHegMark(player.room, player, Dianhou.kind, 1)
    MarkCards.record(player.room, use.card, Dianhou.kind)
  end,
  enabled_at_play = function(self, player) return #choices(player) > 0 end,
  enabled_at_response = function(self, player) return #choices(player) > 0 end,
})

skill:addEffect(fk.TurnStart, {
  can_refresh = function(self, event, target, player)
    return target == player and player:getMark(Dianhou.mark) > 0
  end,
  on_refresh = function(self, event, target, player)
    H.removeHegMark(player.room, player, Dianhou.kind, player:getMark(Dianhou.mark))
  end,
})

local description = "◇你可以将一枚此标记当【杀】或【闪】使用或打出。<br>◇回合开始时，移去此标记。"
Fk:loadTranslationTable {
  [Dianhou.kind] = "殿后",
  [Dianhou.mark] = "殿后",
  [":" .. Dianhou.mark] = description,
  [skill.name] = "殿后",
  [":" .. skill.name] = description,
  ["#ziqiao_dianhou"] = "殿后：将一枚殿后标记当【杀】或【闪】使用或打出",
}

return skill
