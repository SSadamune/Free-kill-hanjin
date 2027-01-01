local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.recommendations"
local skill = fk.CreateSkill { name = "ziqiao__skill_wei041_1", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true

skill.ziqiao_exchange_marks = { J.mark }
local function discardRecommendations(p)
  local names = p:getTableMark(J.mark)
  if #names == 0 then return end
  p.room:setPlayerMark(p, J.mark, 0)
  Discard.add(p.room, names)
end

Change.addCompletionListener(function(room, context)
  if context.oldGeneral == "ziqiao_heg__wei041" then discardRecommendations(context.player) end
end)
skill:addEffect(require("packages.hegemony.util").GeneralRemoved, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return target == p and data.origName == "ziqiao_heg__wei041"
  end,
  on_refresh = function(self, event, target, p) discardRecommendations(p) end,
})
skill:addEffect(fk.BuryVictim, {
  global = true,
  can_refresh = function(self, event, target, p) return p == target and p:getMark(J.mark) ~= 0 end,
  on_refresh = function(self, event, target, p) discardRecommendations(p) end,
})
skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p)
    return target == p and p:hasSkill(skill.name)
      and #Change.skillAvailablePool(p.room, { any_kingdom = true, limit = 3 }) == 3
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    local pile = p:getTableMark(J.mark)
    local drawn = Change.skillAvailablePool(room, { any_kingdom = true, limit = 3 })
    for _, name in ipairs(drawn) do
      table.removeOne(room.general_pile, name)
      table.insert(pile, name)
    end
    room:setPlayerMark(p, J.mark, pile)
    local keep, used = {}, {}
    local choices = table.simpleClone(pile)
    while #choices > 0 do
      local g = #choices == 1 and choices[1]
        or Change.chooseGeneral(room, p, false, choices, {
          skill_name = skill.name, prompt = "#ziqiao__skill_wei041_1-keep",
        })
      if not table.contains(choices, g) then
        g = choices[1]
      end
      table.insert(keep, g)
      table.insertTableIfNeed(used, J.kingdoms(room, g))
      choices = table.filter(choices, function(name)
        -- 没有本局可用势力的牌也须从待选列表移走。
        return name ~= g and not table.find(J.kingdoms(room, name), function(k)
          return table.contains(used, k)
        end)
      end)
    end
    local removed = table.filter(pile, function(name)
      return not table.contains(keep, name)
    end)
    room:setPlayerMark(p, J.mark, #keep > 0 and keep or 0)
    Discard.add(room, removed)
    if #removed > 0 then
      p:drawCards(#removed, skill.name)
    end
  end,
})
Fk:loadTranslationTable {
  [J.mark] = "荐",
  ["#ziqiao__skill_wei041_1-keep"] = "荐极：选择被保留的武将牌作为“荐”，与其势力重复的其余“荐”将移去，每移去一张你摸一张牌",
}

return skill
