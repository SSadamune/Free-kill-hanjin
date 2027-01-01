-- 头像与实际距离计算共用单个角色贡献的加减项。客户端的同名暗将技能
-- 可能仍在假技能列表中，须区分只有暗将和另有公开来源两种情况。
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local SameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local M = {
  MASHU = "ziqiao__skill_shu006_1",
  BILUAN = "ziqiao__skill_qunwu051_1",
  LANGJI = "ziqiao__skill_shu086_2",
  TUNTIAN = "ziqiao__skill_jin043_1",
  LANGJI_TARGETED = "ziqiao_liuba_targeted-turn",
}

local amounts = {
  [M.MASHU] = function() return -1 end,
  [M.BILUAN] = function(player) return #player:getCardIds(Player.Equip) end,
  [M.LANGJI] = function(player) return player:getMark(M.LANGJI_TARGETED) == 0 and 1 or 0 end,
  [M.TUNTIAN] = function(player) return -#player:getPile(SP.TIAN_PILE) end,
}

function M.correction(player, name)
  if not PublicSkills.isShown(player, SameName.querySkillName(player, name)) then return 0 end
  return amounts[name](player)
end

-- 距离回调由引擎按实例各调用一次，头像查询则需合计主副将的独立来源。
function M.total(player, name)
  local count = PublicSkills.isShown(player, name) and 1 or 0
  if PublicSkills.isShown(player, SameName.instanceName(name)) then count = count + 1 end
  return count > 0 and count * amounts[name](player) or 0
end

return M
