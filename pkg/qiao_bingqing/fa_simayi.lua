local Private = require "packages.qiao.pkg.qiao_mode.rules.private_marks"
local M = {
  flag = "qiao__skill_em_am_wei002_jin009_1",
  banner = "qiao__tianxia_fenshilu",
  bottom = "qiao__skill_em_am_wei002_jin009_2",
  decrease = "qiao__skill_em_am_wei002_jin009_2-decrease",
  used = "qiao_zanshi_used-turn",
  view = "@[qiao_zanshi]qiao_zanshi_bottom",
  fenshi = "@[qiao_fenshi]qiao_fenshi",
  gifts = { han = "qiao__skill_han006_1", wei = "qiao__skill_wei014_2",
    shu = "qiao__skill_shu007_1", wu = "qiao__skill_wu001_1", qun = "qiao__skill_qun007_1",
    jin = "qiao__skill_jin001_1", hidden = "qiao__skill_wei002_1", shown = "qiao__skill_wei002_2" },
}

function M.limit(player)
  return math.max(0, 3 - player:getMark(M.decrease))
end

function M.window(room, player)
  if not player:hasShownSkill(M.bottom) then return {} end
  if not rawget(room, "logic") then return player:getTableMark(M.view) end
  local cards = {}
  for index = #room.draw_pile, math.max(1, #room.draw_pile - M.limit(player) + 1), -1 do
    table.insert(cards, room.draw_pile[index])
  end
  return cards
end

function M.fenshiRows(room, player)
  if not player:hasShownSkill(M.banner) then return nil end
  local rows = {}
  for _, key in ipairs({ "han", "wei", "shu", "wu", "qun", "jin", "hidden", "shown" }) do
    local gift = M.gifts[key]
    local status = "无法发动"
    if player:hasSkill(gift, true, true) then
      status = "已获得"
    elseif M.canBorrow(player, key) then
      status = "可发动"
    end
    table.insert(rows, {
      key = key,
      name = Fk:translate(gift),
      status = status,
      description = Fk:translate(":" .. gift),
    })
  end
  return rows
end

function M.refreshFenshi(room, player)
  local rows = M.fenshiRows(room, player)
  if rows ~= nil then
    room:setPlayerMark(player, M.fenshi, rows)
  else
    room:setPlayerMark(player, M.fenshi, 0)
  end
end

function M.refresh(room, player)
  M.refreshFenshi(room, player)
  local cards = M.window(room, player)
  local last = player.tag.qiao_zanshi_view
  if not last and #cards == 0 then return end
  if last and table.concat(last, ",") == table.concat(cards, ",") then return end
  Private.register(room, M.view, function(r, viewer)
    local window = M.window(r, viewer)
    return #window > 0 and window or nil
  end)
  player.tag.qiao_zanshi_view = cards
  Private.notify(player, M.view, #cards > 0 and cards or 0)
end

function M.canBorrow(player, kingdom)
  if player.dead or not player:hasShownSkill(M.banner) or player:isKongcheng() or player:hasSkill(M.gifts[kingdom], true) then return false end
  local present = Fk:currentRoom():getPresentPlayers()
  if kingdom == "hidden" or kingdom == "shown" then
    local unknown = table.find(present, function(p) return p.kingdom == "unknown" end)
    return (kingdom == "hidden") == (unknown ~= nil)
  end
  return table.find(present, function(p) return p.kingdom == kingdom end) ~= nil
end

function M.grantSpoils(room, p, faction)
  local name = M.gifts[faction]
  if name and not p:hasSkill(name, true) then
    room:handleAddLoseSkills(p, name)
    require("packages.qiao.pkg.qiao_mode.rules.derived_skills").record(p, name, nil, M.banner, { p.id })
  else p:drawCards(3, M.flag) end
end

function M.pay(room, p, id)
  if not table.contains(p:getCardIds("h"), id) then return false end
  room:moveCards { ids = { id }, from = p, toArea = Card.DrawPile, drawPilePosition = -1,
    moveReason = fk.ReasonPut, proposer = p, skillName = M.banner, moveVisible = false }
  return room:getCardArea(id) == Card.DrawPile
end

Fk:addQmlMark {
  name = "qiao_fenshi",
  how_to_show = function() return "" end,
  qml = function(_, rows, holder)
    if type(rows) ~= "table" or holder == nil then return nil end
    return {
      url = "packages/qiao/pkg/qiao_bingqing/qml/FenshiPanel.qml",
      prop = { rows = rows },
    }
  end,
}

local fenshiTitle = "纷势录"
local fenshiDescription = "点开查看天下纷势录各势力的借用技能及当前状态。"
Fk:loadTranslationTable {
  [M.fenshi] = fenshiTitle, [":" .. M.fenshi] = fenshiDescription,
  qiao_fenshi_close = "关闭",
  qiao_fenshi = fenshiTitle, [":qiao_fenshi"] = fenshiDescription,
}

return M
