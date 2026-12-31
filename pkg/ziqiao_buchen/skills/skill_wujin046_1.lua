local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_wujin046_1" }
skill.ziqiaoImplemented = true

local function legal(p, to, ids)
  local card = M.card("duel", skill.name, ids)
  return M.present(to) and p:canUseTo(card, to)
end
skill:addEffect("active", {
  prompt = "#ziqiao_chuhai-activate",
  card_num = 2,
  target_num = 2,
  can_use = function(self, p)
    if p:getMark(skill.name .. "-turn") ~= 0 then
      return false
    end
    local ids = p:getCardIds("he")
    for i = 1, #ids do
      for j = i + 1, #ids do
        local materials = { ids[i], ids[j] }
        local count = 0
        for _, to in ipairs(Fk:currentRoom():getPresentPlayers()) do
          if legal(p, to, materials) then
            count = count + 1
          end
          if count == 2 then
            return true
          end
        end
      end
    end
    return false
  end,
  card_filter = function(self, p, id, selected)
    return #selected < 2 and M.own(p, id)
  end,
  target_filter = function(self, p, to, selected, ids)
    return #ids == 2 and #selected < 2 and legal(p, to, ids)
  end,
  on_use = function(self, room, effect)
    local p, tos, ids = effect.from, effect.tos, effect.cards
    if #ids ~= 2 or #tos ~= 2 or tos[1] == tos[2] or p:getMark(skill.name .. "-turn") ~= 0 then
      return
    end
    if
      not table.every(ids, function(id)
        return M.own(p, id)
      end) or not table.every(tos, function(to)
        return legal(p, to, ids)
      end)
    then
      return
    end
    local use = { from = p, tos = table.simpleClone(tos), card = M.card("duel", skill.name, ids) }
    room:useCard(use)
    if
      not M.present(p) or not table.every(tos, function(to)
        return (use.damageDealt or {})[to] ~= nil
      end)
    then
      return
    end
    room:setPlayerMark(p, skill.name .. "-turn", 1)
    if p:hasSkill("ziqiao__skill_wu003_2", true) then
      p:drawCards(2, skill.name)
    else
      room:handleAddLoseSkills(p, "ziqiao__skill_wu003_2")
    end
  end,
})

return skill
