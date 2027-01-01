-- 只向发动者发送装备者座次和其本人可用的手牌。选择顺序为装备、材料。
local M = {}
local selector = "ziqiao_dianhua_select"

local function valid(ids, groups, extra, done)
  if #ids < 1 then return false end
  local option = extra.options[tostring(ids[1])]
  if not option or #ids > option.count + 1 or (done and #ids ~= option.count + 1) then return false end
  local hand = groups[2] and groups[2][2] or {}
  if ids[2] then
    if not table.contains(hand, ids[2]) or not option.materials[tostring(ids[2])] then return false end
    if ids[3] and (not table.contains(hand, ids[3])
      or not table.contains(option.materials[tostring(ids[2])], ids[3])) then return false end
  end
  return true
end

Fk:addPoxiMethod {
  name = selector,
  card_filter = function(id, selected, groups, extra)
    local ids = table.simpleClone(selected)
    table.insert(ids, id)
    return valid(ids, groups, extra, false)
  end,
  feasible = function(ids, groups, extra) return valid(ids, groups, extra, true) end,
  prompt = function(groups, extra) return extra.prompt end,
  default_choice = function() return {} end,
}

function M.ask(player, entries, hand, skill)
  local equips, byId = {}, {}
  local extra = { min = 1, max = 1, options = {}, equipLabels = {}, virtualNames = {},
    prompt = hand and "#ziqiao-dianhua-convert" or "#ziqiao-dianhua-trigger" }
  for _, entry in ipairs(entries) do
    local id = entry.id
    table.insert(equips, id)
    byId[id] = entry
    local key = tostring(id)
    extra.options[key] = { count = entry.count or 0, materials = entry.materials }
    extra.max = math.max(extra.max, (entry.count or 0) + 1)
    extra.equipLabels[key] = tostring(entry.owner.seat) .. "号位"
    if entry.name ~= Fk:getCardById(id).name then extra.virtualNames[key] = entry.name end
  end
  if #equips == 0 then return end
  local groups = { { "equip", equips } }
  if hand and #hand > 0 then groups[2] = { "hand_card", hand } end
  local ids = player.room:askToPoxi(player, {
    data = groups, extra_data = extra, poxi_type = selector, skill_name = skill, cancelable = true,
  })
  if type(ids) ~= "table" or not valid(ids, groups, extra, true) then return end
  return byId[ids[1]], table.slice(ids, 2)
end

Fk:loadTranslationTable {
  [selector] = "点化",
  ["#ziqiao-dianhua-trigger"] = "点化：选择要借用的装备，随后移去一张同色“法箓”",
  ["#ziqiao-dianhua-convert"] = "点化：先选装备，再按需选牌（丈八蛇矛两张，五行鹤翎扇一张属性杀）",
}
return M
