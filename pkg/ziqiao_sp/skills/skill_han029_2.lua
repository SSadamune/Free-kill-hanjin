-- HAN029 吴匡 · 联诛
-- 每回合限一次，当一张无色【杀】结算后，你可以视为对相同的目标使用一张火【杀】。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han029_2",
}
skill.ziqiaoImplemented = true

local function legalTargets(player, data)
  if data == nil or type(data.tos) ~= "table" then return {} end
  local fireSlash = Fk:cloneCard("ziqiao__fire__slash")
  fireSlash.skillName = skill.name
  if player:prohibitUse(fireSlash) then return {} end
  local tos = {}
  for _, to in ipairs(data.tos) do
    if to ~= player and SP.present(to) and not player:isProhibited(to, fireSlash) then
      table.insertIfNeed(tos, to)
    end
  end
  return tos
end

skill:addEffect(fk.CardUseFinished, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if not SP.present(player) or not player:hasSkill(skill.name) then return false end
    if player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then return false end
    if data == nil or data.card == nil then return false end
    if data.card.trueName ~= "slash" or data.card.color ~= Card.NoColor then return false end
    return #legalTargets(player, data) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local tos = legalTargets(player, data)
    if #tos == 0 then return false end
    if player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_han029_2-invoke",
    }) then
      event:setCostData(self, { tos = tos })
      return true
    end
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local tos = legalTargets(player, data)
    if #tos == 0 then return end
    local fireSlash = Fk:cloneCard("ziqiao__fire__slash")
    fireSlash.skillName = skill.name
    room:useCard {
      from = player,
      tos = tos,
      card = fireSlash,
      extraUse = true,
    }
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han029_2-invoke"] = "联诛：你可以视为对相同的目标使用一张火【杀】",
}

return skill
