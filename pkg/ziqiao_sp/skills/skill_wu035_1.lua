local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill { name = "ziqiao__skill_wu035_1" }

local function awaitTargets(room, player, card)
  local fixed = card:getFixedTargets(player, { bypass_times = true })
  local raw = fixed or table.filter(room:getPresentPlayers(), function(p)
    return H.compareKingdomWith(player, p)
  end)
  local tos = table.filter(raw, function(p)
    return SP.present(p) and not player:isProhibited(p, card)
  end)
  room:sortByAction(tos)
  return tos
end

local function legalHandIds(room, player)
  local ids = {}
  for _, cid in ipairs(player:getCardIds("h")) do
    local card = Fk:cloneCard("ziqiao__await_exhausted")
    card:addSubcard(cid)
    card.skillName = skill.name
    if not player:prohibitUse(card) and #awaitTargets(room, player, card) > 0 then
      table.insert(ids, cid)
    end
  end
  return ids
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or data == nil or data.phase_end then return false end
    if player.phase ~= Player.Draw and player.phase ~= Player.Discard then return false end
    if not SP.present(player) or not player:hasSkill(skill.name) then return false end
    return #legalHandIds(player.room, player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local ids = legalHandIds(room, player)
    if #ids == 0 then return false end
    local picked = room:askToCards(player, {
      min_num = 1,
      max_num = 1,
      include_equip = false,
      pattern = tostring(Exppattern { id = ids }),
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_wu035_1-ask",
    })
    if picked and #picked > 0 then
      event:setCostData(self, { cards = picked })
      return true
    end
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cards = (event:getCostData(self) or {}).cards or {}
    if #cards == 0 or not SP.present(player) then return end
    local card = Fk:cloneCard("ziqiao__await_exhausted")
    card:addSubcard(cards[1])
    card.skillName = skill.name
    if player:prohibitUse(card) then return end
    local tos = awaitTargets(room, player, card)
    if #tos == 0 then return end
    room:useCard {
      from = player,
      tos = tos,
      card = card,
      extraUse = true,
      extra_data = { ziqiao_yangming = true },
    }
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu035_1-ask"] = "养名：你可以将一张手牌当【以逸待劳】使用",
}

return skill
