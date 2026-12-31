local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_shuqun038_1" }
skill.ziqiaoImplemented = true

local mark = "ziqiao_duyun_material"
local function contiguous(tos)
  if #tos < 2 then
    return false
  end
  local boundaries = 0
  for _, p in ipairs(tos) do
    if not table.contains(tos, p:getLastAlive()) then
      boundaries = boundaries + 1
    end
  end
  return boundaries <= 1
end
skill:addEffect("active", {
  prompt = "#ziqiao_duyun-activate",
  card_num = 0,
  max_phase_use_time = 1,
  card_filter = Util.FalseFunc,
  interaction = function()
    return UI.ComboBox { choices = { "ziqiao_duyun_next", "ziqiao_duyun_previous" } }
  end,
  target_filter = function(self, p, to)
    return M.present(to)
  end,
  feasible = function(self, p, tos)
    return contiguous(tos)
  end,
  on_use = function(self, room, effect)
    local p, tos = effect.from, table.simpleClone(effect.tos)
    if not contiguous(tos) then
      return
    end
    local nextSeat = self.interaction.data == "ziqiao_duyun_previous" and Player.getLastAlive or Player.getNextAlive
    room:sortByAction(tos)
    local relay = {}
    for _, holder in ipairs(tos) do
      if M.present(holder) and not holder:isKongcheng() then
        local cards =
          room:askToCards(holder, {
            min_num = 1, max_num = 1, skill_name = skill.name, cancelable = false,
            prompt = "#ziqiao_duyun-pass::" .. nextSeat(holder).id,
          })
        if cards[1] then
          local to = nextSeat(holder)
          room:moveCardTo(cards, Card.Processing, nil, fk.ReasonPut, skill.name, nil, false, holder, nil, holder)
          table.insert(relay, { id = cards[1], from = holder, to = to })
        end
      end
    end
    for _, pass in ipairs(relay) do
      if room:getCardArea(pass.id) == Card.Processing then
        if M.present(pass.to) then
          room:moveCardTo(pass.id, Card.PlayerHand, pass.to, fk.ReasonGive, skill.name, nil, false, pass.from, nil, { pass.to })
        else
          room:moveCardTo(pass.id, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, skill.name)
        end
      end
    end
    local receivers = table.map(relay, function(pass)
      return pass.to
    end)
    room:sortByAction(receivers)
    for _, to in ipairs(receivers) do
      local pass = table.find(relay, function(item)
        return item.to == to
      end)
      if M.present(to) and M.same(p, to) and table.contains(to:getCardIds("h"), pass.id) then
        local previous = to:getMark(mark)
        room:setPlayerMark(to, mark, pass.id)
        local ok, use = pcall(
          room.askToUseCard,
          room,
          to,
          {
            pattern = ".",
            skill_name = skill.name,
            cancelable = true,
            prompt = "#ziqiao_duyun-use:::" .. Fk:getCardById(pass.id).name,
            extra_data = { bypass_times = true },
          }
        )
        room:setPlayerMark(to, mark, previous)
        if not ok then
          error(use, 0)
        end
        if use and table.contains(Card:getIdList(use.card), pass.id) then
          use.extraUse = true
          room:useCard(use)
        end
      end
    end
  end,
})
skill:addEffect("prohibit", {
  prohibit_use = function(self, p, card)
    local id = p:getMark(mark)
    return id ~= 0 and not table.contains(Card:getIdList(card), id)
  end,
})
Fk:loadTranslationTable {
  ziqiao_duyun_next = "交给下家",
  ziqiao_duyun_previous = "交给上家",
  ["#ziqiao_duyun-use"] = "督运：你可以使用刚获得的【%arg】（允许转化）",
}

return skill
