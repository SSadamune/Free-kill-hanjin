local skill = fk.CreateSkill { name = "ziqiao__skill_am_wu122_1" }
skill.ziqiaoImplemented = true
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"
local mark = "ziqiao_shilu-phase"
local change, draw = "ziqiao_shilu_change", "ziqiao_shilu_draw"
local function options(player)
  local used = player:getTableMark(mark)
  local result = {}
  if not table.contains(used, change) then table.insert(result, change) end
  if not table.contains(used, draw) and not player:isKongcheng() then table.insert(result, draw) end
  return result
end
skill:addEffect("active", {
  prompt = "#ziqiao_shilu-activate",
  card_num = 0, target_num = 0, card_filter = Util.FalseFunc,
  interaction = function(self, player) return UI.ComboBox {choices = options(player)} end,
  can_use = function(self, player) return #options(player) > 0 end,
  on_use = function(self, room, effect)
    local player, option = effect.from, self.interaction.data
    if not table.contains(options(player), option) then return end
    if option == change then
      local opts = {any_kingdom = true, require_general_card = true, skill_name = skill.name, cancelable = false,
        retain_old_general = true, ai_replacement = true}
      local pool = Change.candidates(room, player, true, opts)
      if #pool == 0 then return end
      local old = Exchange.actualGeneral(player, true)
      local offered = room:tableRandomPick(pool, math.min(3, #pool))
      local chosen = Change.chooseGeneral(room, player, true, offered, opts)
      if not chosen or not table.contains(Change.candidates(room, player, true, opts), chosen)
        or not Change.changeTo(room, player, true, chosen, opts) then return end
      room:addTableMarkIfNeed(player, mark, option)
      table.removeOne(offered, chosen)
      table.insert(offered, old)
      S.store(room, player, offered, skill.name)
    else
      room:addTableMarkIfNeed(player, mark, option)
      player:throwAllCards("h", skill.name)
      if not player.dead then player:drawCards(#player:getTableMark(S.factions), skill.name) end
    end
  end,
})
skill:addLoseEffect(function(self, player)
  local cards = player:getTableMark(S.pile)
  if #cards > 0 then
    Discard.add(player.room, cards)
    player.room:setPlayerMark(player, S.pile, 0)
    player.room:setPlayerMark(player, S.factions, 0)
  end
end)
Fk:loadTranslationTable { [change] = "额外变更副将并获得戮", [draw] = "弃置所有手牌并摸牌" }

return skill
