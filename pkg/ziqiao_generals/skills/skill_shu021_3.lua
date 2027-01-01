-- SHU021 糜夫人 · 存嗣
-- 每轮各限一次：回合内使用【杀】后，或回合外使用【桃】后，可以获得该牌。
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu021_3",
}
skill.ziqiaoImplemented = true

local SLASH_ROUND = "ziqiao__skill_shu021_3-slash-round"
local PEACH_ROUND = "ziqiao__skill_shu021_3-peach-round"

local function obtainOptions(player)
  return { reason = fk.ReasonPrey, proposer = player, skillName = skill.name }
end

local function roundNo(player)
  return player.room:getBanner("RoundCount") or 0
end

-- mark 默认 0 与首轮 RoundCount 0 不能相等，使用 +1 哨兵。
local function roundMark(player)
  return roundNo(player) + 1
end

local function branchFor(player, card)
  if card == nil then return nil end
  local current = player.room.current
  local name = card.trueName or card.name
  if name == "slash" and current == player then return "slash", SLASH_ROUND end
  if name == "peach" and current ~= player then return "peach", PEACH_ROUND end
  return nil
end

skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, player, data)
    if target ~= player or player.dead or data == nil or data.card == nil then return false end
    if not player:hasSkill(skill.name) then return false end
    local branch, mark = branchFor(player, data.card)
    if branch == nil then return false end
    if player:getMark(mark) == roundMark(player) then return false end
    return MarkCards.canObtain(player.room, data.card, obtainOptions(player))
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu021_3-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local branch, mark = branchFor(player, data.card)
    if branch == nil then return end
    local options = obtainOptions(player)
    if not MarkCards.canObtain(room, data.card, options) then return end
    room:setPlayerMark(player, mark, roundMark(player))
    MarkCards.obtain(room, player, data.card, options)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_shu021_3"] = "存嗣",
  [":ziqiao__skill_shu021_3"] = "每轮各限一次，当你于回合内使用【杀】后/回合外使用【桃】后，你可以获得之。",
  ["#ziqiao__skill_shu021_3-invoke"] = "存嗣：你可以获得此牌",
}

return skill
