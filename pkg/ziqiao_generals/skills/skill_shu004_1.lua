local Scry = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.scry"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"

local NAME = "ziqiao__skill_shu004_1"
local BONUS = "ziqiao__skill_shu012_3-guanxing-bonus"
local GUANX = "ziqiao__skill_shu004_1_finish-turn"

local skill = fk.CreateSkill {
  name = NAME,
  dynamic_desc = function(self, player)
    if player and player:getMark(BONUS) == self.name then return NAME .. "_enhanced" end
  end,
}
skill.ziqiaoImplemented = true

-- 全置底只记录观星的来源。两次卜算分别检查当前主将与承志的加成。
function skill.scryCards(player, owner)
  local room = player.room
  local n = #room:getPresentPlayers() < 4 and 3 or 5
  if owner == Exchange.publicGeneral(player, false) and player:getMark(BONUS) ~= 0 then
    n = n + 2
  end
  return Scry.cards(room, player, n)
end

Fk:loadTranslationTable {
  ["ziqiao__skill_shu004_1"] = "观星",
  [":ziqiao__skill_shu004_1"] = "准备阶段，你可以卜算5（角色数小于4时改为3），若此次卜算牌均置于牌堆底，本回合结束阶段，你再执行此流程。",
  [":ziqiao__skill_shu004_1_enhanced"] = "准备阶段，你可以卜算7（角色数小于4时改为卜算5），若此次卜算牌均置于牌堆底，本回合结束阶段，你再执行此流程。",
  ["#ziqiao__skill_shu004_1-invoke"] = "观星：是否卜算？",
  ["#ziqiao__skill_shu004_1-finish"] = "再次观星：" .. Scry.direction,
}

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or player.phase ~= Player.Start or not player:hasSkill(self) then return false end
    if not player:isFakeSkill(self) then return true end
    local deputy = Cards.revealPosition(player, self:getSkeleton().name)
    return deputy ~= nil and not player:prohibitReveal(deputy)
  end,
  on_cost = function(self, event, target, player, data)
    return Selection.askOrderInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu004_1-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local owner = Exchange.skillOwner(player, self:getSkeleton().name) or 0
    local cards = skill.scryCards(player, owner)
    local result = Scry.ask(room, player, {
      cards = cards,
      skill_name = skill.name,
    })
    local top = result and (result.top or result[1]) or {}
    local bottom = result and (result.bottom or result[2]) or {}
    if #top == 0 and #bottom == #cards then
      room:addTableMark(player, GUANX, owner)
    end
  end,
})
Selection.allowOrderInvoke(skill)

return skill
