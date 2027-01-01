-- SHU060 李丰 · 屯储
-- 摸牌阶段，你可以多摸两张牌，将一至两张牌置于武将牌上，称为“粮”。若你有“粮”，你不能使用【杀】。
local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local Markers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local PILE = "ziqiao_sp_liang"
local PENDING = "__ziqiao_tunchu_pending"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu060_1",
  derived_piles = PILE,
}
skill.ziqiaoImplemented = true
Markers.register(skill.name, PILE)

skill:addEffect(fk.DrawNCards, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu060_1-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    DrawCount.set(player, data, skill.name, data.n + 2)
    data[PENDING] = player.id
  end,
})

skill:addEffect(fk.AfterDrawNCards, {
  mute = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data[PENDING] == player.id
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data[PENDING] = nil
    if not SP.present(player) or player:isNude() then return end
    local source = Markers.chooseForSkill(player, self, skill.name)
    if not source then return end
    local maxNum = math.min(2, #player:getCardIds("he"))
    local cards = player.room:askToCards(player, {
      min_num = 1,
      max_num = maxNum,
      include_equip = true,
      skill_name = skill.name,
      cancelable = false,
      prompt = "#ziqiao__skill_shu060_1-put:::" .. maxNum,
    })
    if #cards > 0 then
      Markers.put(player, source, skill.name, cards, true)
    end
  end,
})

skill:addEffect("prohibit", {
  prohibit_use = function(self, player, card)
    return card ~= nil and card.trueName == "slash"
      and player:hasShownSkill(skill.name)
      and #player:getPile(PILE) > 0
  end,
})

Fk:loadTranslationTable {
  [PILE] = "粮",
  ["#ziqiao__skill_shu060_1-invoke"] = "屯储：你可以多摸两张牌，然后将一至两张牌置为“粮”",
  ["#ziqiao__skill_shu060_1-put"] = "屯储：选择一至 %arg 张牌置于武将牌上，称为“粮”",
}

return skill
