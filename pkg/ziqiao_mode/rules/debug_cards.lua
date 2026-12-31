-- 仅在调试玩家发动〖选牌〗时构建，位置快照只放入该玩家的私有请求。
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local M = {}
local areas = {
  [Card.DrawPile] = "牌堆", [Card.DiscardPile] = "弃牌堆", [Card.Processing] = "处理区",
  [Card.Void] = "游戏外", [Card.PlayerHand] = "手牌区", [Card.PlayerEquip] = "装备区",
  [Card.PlayerJudge] = "判定区",
}

local function location(room, id)
  local area = room:getCardArea(id)
  local owner = room:getCardOwner(id)
  local seat = owner and Fk:translate("seat#" .. owner.seat) or ""
  if area == Card.PlayerSpecial and owner then
    return seat .. "“" .. Fk:translate(owner:getPileNameOfId(id)) .. "”"
  end
  return seat .. (areas[area] or "游戏外")
end

local function describe(room, card)
  local keywords, marks = { Fk:translate(card.name) }, {}
  if Cards.isHeji(card) or Cards.hasAllianceMark(card) then
    table.insert(keywords, "合纵")
    table.insert(marks, { k = Cards.ALLIANCE_PUBLIC, v = 1 })
  end
  for i, entry in ipairs(Adaptation.displayEntries(card)) do
    table.insert(keywords, Adaptation.entryTip(entry))
    table.insert(marks, { k = Adaptation.markKey(i, entry.condition), v = Adaptation.markValue(entry) })
  end
  for _, key in ipairs(card:getMarkNames()) do
    if key:startsWith("@") then table.insert(keywords, Fk:translate(key)) end
  end
  return { id = card.id, keywords = table.concat(keywords, " "), location = location(room, card.id), marks = marks }
end

function M.entries(room)
  local entries = {}
  local pack = Fk.packages.ziqiao_cards
  for _, card in ipairs(pack.cards) do
    table.insert(entries, describe(room, card))
  end
  -- 禁用君主装备时，普通替代牌可能是本局印出的负 ID 实体。
  for _, card in pairs(room.printed_cards) do
    if card.package == pack then table.insert(entries, describe(room, card)) end
  end
  return entries
end

function M.obtain(room, player, name, entries, reply)
  if type(reply) ~= "table" or type(reply.ids) ~= "table" or #reply.ids == 0
    or #reply.ids > #entries then return end
  local allowed, ids = {}, {}
  for _, entry in ipairs(entries) do allowed[entry.id] = true end
  for _, id in ipairs(reply.ids) do
    if not allowed[id] or room:getCardArea(id) == Card.Unknown then return end
    allowed[id] = nil
    if room:getCardOwner(id) ~= player or room:getCardArea(id) ~= Card.PlayerHand then
      table.insert(ids, id)
    end
  end
  -- 原生移动按持有人拆分，逐牌记录特殊牌堆名并触发装备离场等结算。
  if #ids > 0 then room:obtainCard(player, ids, false, fk.ReasonPrey, player, name) end
end

return M
