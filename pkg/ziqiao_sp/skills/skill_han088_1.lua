-- HAN088 刘曦 · 待旦
-- 与你势力相同的角色因弃置而失去【杀】后，你可以将其中任意张置于武将牌上
-- （每种花色限一张），称为“戈”，然后摸一张牌。
local H = require "packages.hegemony.util"
local Markers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han088_1",
  derived_piles = SP.GE_PILE,
}
skill.ziqiaoImplemented = true
Markers.register(skill.name, SP.GE_PILE)

local function existingGeSuits(player)
  local suits = {}
  for _, cid in ipairs(player:getPile(SP.GE_PILE)) do
    local c = Fk:getCardById(cid, true)
    if c and c.suit ~= Card.NoSuit then suits[c.suit] = true end
  end
  return suits
end

local function collectSlashes(room, player, data)
  local usedSuits = existingGeSuits(player)
  local ids = {}
  for _, move in ipairs(data or {}) do
    if move.from and H.compareKingdomWith(player, move.from) and move.moveReason == fk.ReasonDiscard then
      for _, info in ipairs(move.moveInfo or {}) do
        if info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip then
          local c = Fk:getCardById(info.cardId, true)
          if c and c.trueName == "slash" and c.suit ~= Card.NoSuit
            and not usedSuits[c.suit]
            and room:getCardArea(info.cardId) == Card.DiscardPile then
            table.insertIfNeed(ids, info.cardId)
          end
        end
      end
    end
  end
  return ids
end

skill:addEffect(fk.AfterCardsMove, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and SP.present(player)
      and #collectSlashes(player.room, player, data) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local candidates = collectSlashes(room, player, data)
    if #candidates == 0 then return false end
    local ok, dat = room:askToUseActiveSkill(player, {
      skill_name = "#ziqiao__skill_han088_1_select",
      prompt = "#ziqiao__skill_han088_1-put",
      cancelable = true,
      no_indicate = true,
      skip = true,
      extra_data = { skillName = skill.name, candidates = candidates },
    })
    if not ok or not dat or not dat.cards or #dat.cards == 0 then return false end
    -- 服务端复核候选集合与花色互斥，确保每种花色至多保留一张。
    local used = existingGeSuits(player)
    local dedup = {}
    for _, cid in ipairs(dat.cards) do
      if table.contains(candidates, cid) then
        local c = Fk:getCardById(cid, true)
        if c and c.suit ~= Card.NoSuit and not used[c.suit] then
          used[c.suit] = true
          table.insert(dedup, cid)
        end
      end
    end
    if #dedup == 0 then return false end
    event:setCostData(self, { cards = dedup })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cards = (event:getCostData(self) or {}).cards or {}
    local valid = table.filter(cards, function(cid)
      return room:getCardArea(cid) == Card.DiscardPile
    end)
    if #valid == 0 then return end
    local source = Markers.chooseForSkill(player, self, skill.name)
    if not source then return end
    Markers.put(player, source, skill.name, valid, true)
    SP.syncLiuxi(room)
    if SP.present(player) then
      player:drawCards(1, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  [SP.GE_PILE] = "戈",
  ["#ziqiao__skill_han088_1_select"] = "待旦",
  ["#ziqiao__skill_han088_1-put"] = "待旦：你可以将任意张不同花色的【杀】置于武将牌上称为“戈”，然后摸一张牌",
}

return skill
