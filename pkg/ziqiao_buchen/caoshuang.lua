local M = { keys = {"hand", "hp", "equip"}, labels = {hand = "手牌", hp = "体力", equip = "装备区牌"} }
M.mark = "ziqiao_shanzhuan"
function M.changed(player, key)
  return table.contains(player:getTableMark(M.mark), key)
end

function M.status(value)
  local fields = {}
  for _, key in ipairs(M.keys) do
    if table.contains(value, key) then
      table.insert(fields, key == "equip" and "装备" or M.labels[key])
    end
  end
  return "〖念增〗的" .. table.concat(fields, "、") .. "条件已改为“唯一最多”。", table.concat(fields, " ")
end
function M.matches(player, key)
  local function value(p)
    if key == "hand" then return p:getHandcardNum() end
    if key == "hp" then return p.hp end
    return #p:getCardIds("e")
  end
  local own = value(player)
  local maximum = -math.huge
  for _, to in ipairs(player.room:getPresentPlayers()) do
    if to ~= player then maximum = math.max(maximum, value(to)) end
  end
  if M.changed(player, key) then return own > maximum end
  return own < maximum
end
function M.description(self, player, lang)
  local text = Fk:translate(":" .. self.name, lang)
  if player then
    for _, key in ipairs(M.keys) do
      if M.changed(player, key) then
        local label = M.labels[key]
        text = text:gsub(label .. "不为最多", label .. "唯一最多")
      end
    end
  end
  return text
end
local labels = {}
local conditions = { hand = "手牌条件", hp = "体力条件", equip = "装备区牌数" }
for _, key in ipairs(M.keys) do
  for _, name in ipairs({"indulgence", "supply_shortage"}) do
    labels["ziqiao_shanzhuan_" .. key .. "_" .. name] = conditions[key] .. "："
      .. (name == "indulgence" and "乐不思蜀" or "兵粮寸断")
  end
end
Fk:loadTranslationTable(labels)
return M
