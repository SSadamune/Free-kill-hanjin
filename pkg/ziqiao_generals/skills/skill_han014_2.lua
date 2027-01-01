-- HAN014 朱儁 · 虎翼
--
-- 追击者为同一围攻关系中未出首张【杀】的一席。
local H = require "packages.hegemony.util"
local present = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets").isPresent
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han014_2",
}
skill.ziqiaoImplemented = true

local policy = C.default { min_targets = 1, max_targets = 1 }

-- 四人局中同一追击者可能同时围攻两个目标，只发一次选牌选人请求。
local function victims(player, use)
  local ids = {}
  for _, to in ipairs(use.tos) do
    if present(to) and H.inSiegeRelation(use.from, player, to) then
      table.insertIfNeed(ids, to.id)
    end
  end
  return ids
end

skill:addEffect(fk.CardUseFinished, {
  global = true,
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if not data or not data.card or data.card.trueName ~= "slash" then return false end
    local from = data.from
    if player == from or not present(player) or not present(from) then return false end
    -- 由引擎从当前回合角色起逐席触发。不能替另一席发动其暗置的技能。
    if not from:hasShownSkill(skill.name) and not player:hasSkill(skill.name) then return false end
    -- 发动记录属于实际追击者，全场共用。追加的【杀】结算前引擎已计次。
    return not table.find(player.room.players, function(p)
      return p:usedSkillTimes(skill.name, Player.HistoryTurn) > 0
    end) and #victims(player, data) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local ids = victims(player, data)
    if #ids == 0 then return false end
    local use = C.askToUseCard(player.room, player, {
      names = C.concreteNames("slash"), skill_name = skill.name, policy = policy,
      prompt = #ids == 1 and "#ziqiao__skill_han014_2-slash::" .. ids[1] or "#ziqiao_huyi-choose",
      cancelable = true,
      extra_data = { ziqiao_trigger_use = true, exclusive_targets = ids },
    })
    if not use then return false end
    event:setCostData(self, { use = use, ziqiaoOwner = player:hasSkill(skill.name) and player.id or data.from.id })
    return true
  end,
  on_use = function(self, event, target, player, data)
    player.room:setPlayerMark(player, "ziqiao_huyi_used-turn", 1)
    C.useCard(player.room, player, event:getCostData(self).use, policy)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_han014_2"] = "虎翼",
  ["#ziqiao_huyi-choose"] = "虎翼：对其中一名被围攻角色使用一张【杀】",
  [":ziqiao__skill_han014_2"] = "阵法技，每回合限一次，与你处于同一围攻关系的围攻角色对被围攻角色使用【杀】后，另一名围攻角色可以对被围攻角色使用一张【杀】。",
  ["#ziqiao__skill_han014_2-slash"] = "虎翼：对被围攻角色 %dest 使用一张【杀】",
}

return skill
