-- QUN008 庞德 · 猛撼
--
-- 规则基线：docs/rules/standard-generals.md 群区 QUN008、群包审阅
-- docs/development/implementation/generals/qun-standard.md。
-- 使用【杀】指定一个目标后，弃置该目标一张手牌或装备牌：
--   * 弃置的是基本牌：该目标获得本次【杀】可获得的材料或其国战标记。
--     取得材料不终止已声明的用牌，
--     后续目标仍照常结算。
--   * 弃置的不是基本牌：仅该目标不能响应此【杀】，其他目标不受影响。
-- 「不能被其响应」使用与锁定烈勇相同的 AimData:setDisresponsive 接口。
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun008_2",
}
skill.ziqiaoImplemented = true

local function canAffect(player, to, card)
  return card ~= nil and card.trueName == "slash" and to ~= nil and to ~= player
    and not to.dead and not to:isRemoved() and not to:isNude()
end
skill.ziqiaoTargetPreview = canAffect

skill:addEffect(fk.TargetSpecified, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and canAffect(player, data.to, data.card)
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local to = data.to
    if not canAffect(player, to, data.card) then return false end
    if not room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun008_2-invoke",
    }) then
      return false
    end
    local chosen = room:askToChooseCard(player, {
      target = to,
      flag = "he",
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun008_2-ask::" .. to.id,
    })
    local ids = Card:getIdList(chosen)
    if #ids ~= 1 or not table.contains(to:getCardIds("he"), ids[1]) then return false end
    event:setCostData(self, { to = to, id = ids[1] })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local to, id = cost.to, cost.id
    if to == nil or id == nil or to.dead or to:isRemoved() then return end
    if not table.contains(to:getCardIds("he"), id) then return end
    local moves = Discard.discardFrom(player, to, { id }, skill.name)
    if #moves == 0 then return end
    local card = Fk:getCardById(moves[1].moveInfo[1].cardId)
    if card.type == Card.TypeBasic then
      MarkCards.obtain(room, to, data.card, { proposer = player, skillName = skill.name })
    else
      data:setDisresponsive(to)
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_qun008_2"] = "猛撼",
  [":ziqiao__skill_qun008_2"] = "当你使用【杀】指定一个目标后，你可以弃置其一张牌，若为基本牌，则其获得此【杀】，否则此【杀】不能被其响应。",
  ["#ziqiao__skill_qun008_2-invoke"] = "猛撼：是否弃置该目标一张牌？",
  ["#ziqiao__skill_qun008_2-ask"] = "猛撼：选择该目标一张手牌或装备牌弃置",
}

return skill
