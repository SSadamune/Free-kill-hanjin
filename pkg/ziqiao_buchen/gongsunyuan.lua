local M = { pile = "@ziqiao_huaier_generals" }
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"

function M.targets(player, skill, bothColors)
  local room = player.room
  player:showCards(player:getCardIds("h"))
  if player.dead then return {} end
  local colors, discardable = {}, {}
  for _, id in ipairs(player:getCardIds("h")) do
    local color = Fk:getCardById(id):getColorString()
    if color == "red" or color == "black" then
      table.insertIfNeed(colors, color)
      if not player:prohibitDiscard(id) then
        discardable[color] = discardable[color] or {}
        table.insert(discardable[color], id)
      end
    end
  end
  if bothColors and #colors < 2 then return {} end
  local choices = table.filter(colors, function(color) return discardable[color] ~= nil end)
  if #choices == 0 then return {} end
  local color = #choices == 1 and choices[1] or room:askToChoice(player, {
    choices = choices, skill_name = skill, prompt = "#ziqiao_buchen-color:::" .. skill,
  })
  local cards = discardable[color]
  local count = Discard.discardAndCount(player, cards, skill)
  if count == 0 or player.dead then return {} end
  local targets = table.filter(room:getPresentPlayers(), function(p)
    return (not bothColors or p ~= player) and not p:isNude()
  end)
  if #targets == 0 then return {} end
  local chosen = room:askToChoosePlayers(player, {
    targets = targets, min_num = 1, max_num = math.min(count, #targets), cancelable = true,
    skill_name = skill, prompt = bothColors and "#ziqiao_huaiyi-take" or "#ziqiao_huaier-take",
  })
  room:sortByAction(chosen)
  return chosen
end

Fk:loadTranslationTable {
  [M.pile] = "异", ["#ziqiao_huaiyi-take"] = "怀异：获得所选其他角色各一张牌。若共获得至少两张牌，你失去1点体力",
  ["#ziqiao_huaier-take"] = "怀贰：令所选角色各交给你至少一张牌，然后从交牌最少者中选一人移除副将",
}
return M
