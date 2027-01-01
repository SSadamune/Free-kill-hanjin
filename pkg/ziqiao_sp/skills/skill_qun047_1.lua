-- QUN047 兀突骨 · 蛮甲
-- 锁定技，若你的装备区里没有防具牌，你视为装备着【藤甲】；
-- 当你发动防具技能时，你弃置一名其他角色区域内的一张牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun047_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local function isArmorSkillInvocation(data)
  if data == nil or data.skill == nil then return false end
  if data.skill.is_delay_effect then return false end
  local skel = data.skill:getSkeleton()
  if skel == nil or not skel.attached_equip then return false end
  if skel.name == "ziqiao__zouyu_fan_delay" then return false end
  local proto = Fk.all_card_types[skel.attached_equip]
  return proto ~= nil and proto.sub_type == Card.SubtypeArmor
end

local function discardableOthers(room, player)
  return table.filter(room:getPresentPlayers(), function(other)
    return other ~= player and #other:getCardIds("hej") > 0
  end)
end

-- 在 GameEvent.SkillEffect 阶段（防具发动条件与可选确认均已完成、防具 on_use 尚未执行前）
-- 先结算蛮甲弃置其他角色区域内一张牌，再恢复防具流程。
skill:addEffect(fk.SkillEffect, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or data == nil or data.who ~= player then return false end
    if not player:hasSkill(skill.name) or not SP.present(player) then return false end
    if not isArmorSkillInvocation(data) then return false end
    return #discardableOthers(player.room, player) > 0
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local targets = discardableOthers(room, player)
    if #targets == 0 then return end
    local picked = room:askToChoosePlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun047_1-target",
      cancelable = false,
    })
    local to = picked and picked[1]
    if not to or not SP.present(to) or #to:getCardIds("hej") == 0 then return end
    local cid = room:askToChooseCard(player, {
      target = to,
      flag = "hej",
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun047_1-card::" .. to.id,
    })
    if cid then
      room:throwCard(cid, skill.name, to, player)
    end
  end,
})

skill:addAcquireEffect(function(self, player)
  SP.syncVirtualEquips(player.room)
end)

skill:addLoseEffect(function(self, player)
  SP.syncVirtualEquips(player.room)
end)

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun047_1-target"] = "蛮甲：选择一名其他角色，弃置其区域内的一张牌",
  ["#ziqiao__skill_qun047_1-card"] = "蛮甲：弃置 %dest 区域内的一张牌",
}

return skill
