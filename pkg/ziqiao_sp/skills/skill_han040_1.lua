-- HAN040 何皇后 · 鸩毒
-- 每名角色的出牌阶段开始时，你可以弃置一张手牌，然后令其视为使用一张【酒】，
-- 若其不为你，你对其造成1点伤害。
local CardUseTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han040_1",
}
skill.ziqiaoImplemented = true

local function payment()
  return {
    min_num = 1,
    max_num = 1,
    include_equip = false,
    discard_mode = "cost",
    skill_name = skill.name,
  }
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return data ~= nil and data.phase == Player.Play
      and SP.present(target) and player:hasSkill(skill.name)
      and SharedDiscard.check(player, payment()).executable
  end,
  on_cost = function(self, event, target, player, data)
    local prompt = target == player
      and "#ziqiao__skill_han040_1-self"
      or ("#ziqiao__skill_han040_1-other::" .. target.id)
    local ids = player.room:askToDiscard(player, {
      min_num = 1,
      max_num = 1,
      include_equip = false,
      discard_mode = "cost",
      skill_name = skill.name,
      cancelable = true,
      prompt = prompt,
      skip = true,
    })
    if #ids == 1 then
      event:setCostData(self, { cards = ids, tos = { target } })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    if not SharedDiscard.payDiscardCost(player, cost.cards or {}, payment()) then
      return
    end
    if not SP.present(target) then return end
    CardUseTargets.useVirtualCard(room, target, "ziqiao__analeptic", nil, { target }, skill.name, false)
    if target ~= player and SP.present(target) then
      room:damage {
        from = player,
        to = target,
        damage = 1,
        skillName = skill.name,
      }
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han040_1-self"] = "鸩毒：你可以弃置一张手牌，视为使用一张【酒】",
  ["#ziqiao__skill_han040_1-other"] = "鸩毒：你可以弃置一张手牌，令 %dest 视为使用一张【酒】，然后对其造成1点伤害",
}

return skill
