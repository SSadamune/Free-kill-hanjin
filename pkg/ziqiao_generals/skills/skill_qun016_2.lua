-- QUN016 田丰 · 随势
--
-- 规则基线：docs/rules/standard-generals.md 群区 QUN016、docs/rules/generals/qun016-tianfeng.md。
-- 锁定技，两个分支：
--   1. 其他角色进入濒死时，若造成此次濒死的来源与自己势力相同，自己摸一张牌；
--      未造成伤害的体力流失（来源为 nil）不摸牌。来源与濒死角色是两个不同的
--      角色，不能把「与自己同势力的濒死角色」当成来源条件。
--   2. 与自己势力相同的其他角色死亡时，自己选择：失去 1 点体力，或弃置所有
--      手牌。只有手牌非空且可全部弃置时，才能选择弃置。
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local H = require "packages.hegemony.util"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun016_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local OPT_LOSE_HP = "#ziqiao__skill_qun016_2-losehp"
local OPT_DISCARD = "#ziqiao__skill_qun016_2-discard"

skill:addEffect(fk.EnterDying, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    if not player:hasSkill(skill.name) or player.dead then return false end
    if target == player then return false end
    local killer = data and data.killer
    return killer ~= nil and not killer.dead and H.compareKingdomWith(killer, player)
  end,
  -- 锁定技：没有可选消耗，直接结算。
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    if player.dead then return end
    player:drawCards(1, skill.name)
  end,
})

local function canDiscardHand(player)
  local ids = player:getCardIds("h")
  return #ids > 0 and table.every(ids, function(id) return not player:prohibitDiscard(id) end)
end

skill:addEffect(fk.Death, {
  anim_type = "negative",
  can_trigger = function(self, event, target, player, data)
    if not player:hasSkill(skill.name) or player.dead then return false end
    if target == player then return false end
    return H.compareKingdomWith(target, player)
  end,
  on_cost = function(self, event, target, player, data)
    if not canDiscardHand(player) then
      event:setCostData(self, { choice = OPT_LOSE_HP })
      return true
    end
    local choice = Selection.askOption(player.room, player, {
      choices = { OPT_LOSE_HP, OPT_DISCARD },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun016_2-choice",
      cancelable = false,
    })
    event:setCostData(self, { choice = choice })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local choice = (event:getCostData(self) or {}).choice
    if player.dead then return end
    if choice == OPT_DISCARD and canDiscardHand(player) then
      room:throwCard(player:getCardIds("h"), skill.name, player, player)
    else
      room:loseHp(player, 1, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_qun016_2"] = "随势",
  [":ziqiao__skill_qun016_2"] = "锁定技，其他角色进入濒死时，若来源与你势力相同，你摸一张牌；与你势力相同的其他角色死亡时，你失去1点体力或弃置所有手牌。",
  ["#ziqiao__skill_qun016_2-choice"] = "随势：选择失去1点体力，或弃置所有手牌",
  [OPT_LOSE_HP] = "失去1点体力",
  [OPT_DISCARD] = "弃置所有手牌",
}

return skill
