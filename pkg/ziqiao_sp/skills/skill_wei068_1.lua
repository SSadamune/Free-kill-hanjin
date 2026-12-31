-- WEI068 毌丘俭 · 征荣
-- 锁定技，当你造成或受到伤害时，若所有角色均确定势力，且来源或受伤角色<孤军>，此伤害+1。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei068_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local function allKingdomsDetermined(room)
  for _, p in ipairs(room:getPresentPlayers()) do
    if p.kingdom == "unknown" then return false end
  end
  return true
end

local function matchesZhengrong(room, data)
  if room == nil or data == nil then return false end
  if not allKingdomsDetermined(room) then return false end
  local fromGujun = data.from ~= nil and SP.isGujun(room, data.from)
  local toGujun = data.to ~= nil and SP.isGujun(room, data.to)
  return fromGujun or toGujun
end

skill:addEffect(fk.DamageCaused, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.from == player
      and player:hasSkill(skill.name) and SP.present(player)
      and matchesZhengrong(player.room, data)
  end,
  on_use = function(self, event, target, player, data)
    data:changeDamage(1)
  end,
})

skill:addEffect(fk.DamageInflicted, {
  anim_type = "negative",
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.to == player
      and data.from ~= player
      and player:hasSkill(skill.name) and SP.present(player)
      and matchesZhengrong(player.room, data)
  end,
  on_use = function(self, event, target, player, data)
    data:changeDamage(1)
  end,
})

return skill
