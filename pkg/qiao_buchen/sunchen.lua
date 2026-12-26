local Ban = require "packages.qiao.pkg.qiao_mode.rules.faction_ban"
local Hermit = require "packages.qiao.pkg.qiao_yinshi.catalog"
local Discard = require "packages.qiao.pkg.qiao_mode.rules.general_discard"
local M = { pile = "@qiao_shilu", factions = "@qiao_shilu_factions" }

local function affiliations(room, name)
  local allowed = room:getBanner("all_kingdoms") or Ban.kingdoms
  return table.filter(Ban.affiliations(Fk.generals[name]), function(k) return table.contains(allowed, k) end)
end
function M.store(room, player, names, skill)
  local cards = table.simpleClone(player:getTableMark(M.pile))
  for _, name in ipairs(names) do
    table.insertIfNeed(cards, name)
    Hermit.take(room, name)
  end
  local choices, factions
  repeat
    choices, factions = {}, {}
    for _, name in ipairs(cards) do
      for _, k in ipairs(affiliations(room, name)) do
        if factions[k] then
          table.insertIfNeed(choices, name)
          table.insertIfNeed(choices, factions[k])
        else factions[k] = name end
      end
    end
    if #choices > 0 then
      local name = room:askToChooseGeneral(player, { generals = choices, n = 1, skill_name = skill,
        prompt = "#qiao_shilu-remove" })
      if type(name) == "table" then name = name[1] end
      name = table.contains(choices, name) and name or choices[1]
      table.removeOne(cards, name)
      Discard.add(room, {name})
    end
  until #choices == 0
  local present = table.filter(Ban.kingdoms, function(k) return factions[k] ~= nil end)
  room:setPlayerMark(player, M.pile, #cards > 0 and cards or 0)
  room:setPlayerMark(player, M.factions, #present > 0 and present or 0)
end

Fk:loadTranslationTable { [M.pile] = "戮", [M.factions] = "戮·势力", ["#qiao_shilu-remove"] = "嗜戮：移去一张含重复势力的武将牌" }
return M
