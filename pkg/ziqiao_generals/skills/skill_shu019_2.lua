-- SHU019 马岱 · 潜袭
--
-- 准备阶段摸一张、弃置一张，然后令一名距离1的角色本回合不能使用或打出
-- 被弃置颜色的手牌。限制由独立静态技能读取手牌材料颜色，不只看转化后的
-- 牌面颜色；成功建立后不因马岱失去潜袭或暗置而撤销。
local Q = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.shu019_qianxi"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu019_2",
}
skill.ziqiaoImplemented = true
local discard = {min_num = 1, max_num = 1, discard_mode = "effect", include_equip = true,
  skill_name = skill.name, prompt = "#ziqiao__skill_shu019_2-discard", cancelable = false, skip = true}

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    -- 先摸/弃，再按弃牌后的距离选目标；不能以当前已有距离1目标为门槛。
    return target == player and not player.dead and player:hasSkill(skill.name)
      and data ~= nil and data.phase == Player.Start
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu019_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    if player.dead then return end
    player:drawCards(1, skill.name)
    if player.dead then return end

    -- 只选择不弃置，先按弃置时持有者的锁定视为（如红颜）保存颜色，再实际弃牌。
    -- 牌离开原区域后 Fk:getCardById 可能恢复原牌颜色，不能在离区后取色。
    local discarded = room:askToDiscard(player, discard)
    if not Discard.canPay(player, discarded, discard) then return end
    local id = discarded[1]
    room:filterCard(id, player)
    local card = Fk:getCardById(id)
    local color = card and card.color or nil
    if Discard.discardAndCount(player, discarded, skill.name) == 0 then return end
    if color ~= Card.Red and color ~= Card.Black then return end

    local targets = Q.candidates(room, player)
    if #targets == 0 then return end
    local chosen = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = 1,
      targets = targets,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu019_2-target",
      cancelable = false,
      extra_data = { color = color },
    })
    local to = chosen and chosen[1]
    if to == nil or to.dead or to:isRemoved() then return end

    Q.ensureRule(room)
    Q.addRestriction(room, to, player, color)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_shu019_2"] = "潜袭",
  [":ziqiao__skill_shu019_2"] = "准备阶段，你可以摸一张牌，弃置一张牌，令一名距离1的角色本回合不能使用或打出你弃置颜色的手牌。",
  ["#ziqiao__skill_shu019_2-invoke"] = "潜袭：你可以摸一张牌并弃置一张牌",
  ["#ziqiao__skill_shu019_2-discard"] = "潜袭：弃置一张牌",
  ["#ziqiao__skill_shu019_2-target"] = "潜袭：选择一名距离1的角色",
}

return skill
