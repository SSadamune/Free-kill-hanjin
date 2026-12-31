-- 「拥有」按装备牌名归并。普通坐骑等内部技能名不可直接用作标题或说明。
local Public = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local equipment = {}
for _, card in ipairs(require("packages.ziqiao_hanjin.pkg.ziqiao_cards.data.cards").types) do
  if card.type == "equip" then equipment[card.id] = true end
end
local M = {}
local bazhen, manjia = "ziqiao__skill_shu011_1", "ziqiao__skill_qun047_1"
local yangdao, weidi = "ziqiao__skill_jin037_1", "ziqiao__skill_qun021_2"
local bajia, anguo = "ziqiao__skill_han043_1", "ziqiao__skill_wu037_1"
local virtual = { [bazhen] = true, [manjia] = true, [yangdao] = true,
  [weidi] = true, [bajia] = true, [anguo] = true }

function M.watchesSkill(name)
  return virtual[name] == true
end

-- 视为装备的来源独立于引擎是否实际补授同名技能，统一在下方按公开条件读取。
-- 其他额外授予沿用衍生技能来源记录，跳过实体安装和关联效果。
function M.extraCard(player, skill, source)
  if source and virtual[source.name] then return end
  local root = skill and skill:getSkeleton()
  if not root or root.name ~= skill.name or not root.attached_equip then return end
  local name = root.attached_equip
  if not equipment[name] then name = "ziqiao__" .. name end
  if not equipment[name] then return end
  if not source then
    for _, id in ipairs(player:getCardIds("e")) do
      local card = player:getVirtualEquip(id) or Fk:getCardById(id)
      if card.name == name or table.contains(card:getEquipSkills(player), skill) then return end
    end
  end
  return name
end

function M.appendVirtual(grants, player)
  if not require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets").isPresent(player) then return end
  local room = Fk:currentRoom()
  if not room then return end
  local function add(name, via, owner)
    table.insert(grants, { skill = name, via = via, from = (owner or player).id })
  end
  if #player:getEquipments(Card.SubtypeArmor) == 0 then
    if Public.isShown(player, bazhen) then add("ziqiao__eight_diagram", bazhen) end
    if Public.isShown(player, manjia) then add("ziqiao__vine", manjia) end
  end
  if Public.isShown(player, weidi)
    and require("packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common").virtualJadeSealActive(player, room) then
    add("ziqiao__jade_seal", weidi)
  end
  if Public.isShown(player, yangdao) then
    local _, weapons = require("packages.ziqiao_hanjin.pkg.ziqiao_bingqing.virtual_equipment").longestWeapons(player)
    for _, card in ipairs(weapons) do add(card.name, yangdao) end
  end
  require("packages.ziqiao_hanjin.pkg.ziqiao_bingqing.bajia").shared(player, false, function(card, owner)
    if Public.isShown(owner, bajia) then add(card.name, bajia, owner) end
  end)
  if player:getMark("ziqiao_sp_anguo_state") ~= 0 then
    require("packages.ziqiao_hanjin.pkg.ziqiao_sp.common").anguoEffectsFor(room, player, false, function(card, owner)
      if Public.isShown(owner, anguo) then add(card.name, anguo, owner) end
    end)
  end
end

return M
