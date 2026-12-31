-- QUN094 刘璋 · 偏黯
-- 出牌阶段开始时，你可以视为对你或任意名势力大小与你相同的角色使用【五谷丰登】，
-- 然后未因此获得牌的其他角色本回合移出游戏。
local H = require "packages.hegemony.util"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun094_1",
}
skill.ziqiaoImplemented = true

--- 返回刘璋当前【偏黯】的合法【五谷丰登】目标候选列表。
--- 进入鏖战后无大小势力之分，仅包含刘璋本人。
local function piananCandidates(room, player, ag)
  local card = ag or Fk:cloneCard("ziqiao__amazing_grace")
  card.skillName = skill.name
  if player:prohibitUse(card) then return {} end
  local candidates = {}
  if not player:isProhibited(player, card) then
    table.insert(candidates, player)
  end
  if BattleRoyal.entered(room) then
    return candidates
  end
  local isBig = H.isBigKingdomPlayer(player)
  local isSmall = H.isSmallKingdomPlayer(player)
  if not isBig and not isSmall then
    return candidates
  end
  for _, p in ipairs(room:getPresentPlayers()) do
    if p ~= player and not player:isProhibited(p, card) then
      local sameSize = (isBig and H.isBigKingdomPlayer(p))
        or (isSmall and H.isSmallKingdomPlayer(p))
      if sameSize then
        table.insert(candidates, p)
      end
    end
  end
  return candidates
end
skill.piananCandidates = piananCandidates

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player)
    if target ~= player or player.phase ~= Player.Play
      or not player:hasSkill(skill.name) or not SP.present(player) then
      return false
    end
    local ag = Fk:cloneCard("ziqiao__amazing_grace")
    ag.skillName = skill.name
    return not player:prohibitUse(ag) and not player:isProhibited(player, ag)
  end,
  on_cost = function(self, event, target, player)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun094_1-invoke",
    })
  end,
  on_use = function(self, event, target, player)
    local room = player.room
    if not SP.present(player) then return end
    local ag = Fk:cloneCard("ziqiao__amazing_grace")
    ag.skillName = skill.name
    local candidates = piananCandidates(room, player, ag)
    if #candidates == 0 then return end
    local chosen = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = #candidates,
      targets = candidates,
      skill_name = skill.name,
      cancelable = false,
      prompt = "#ziqiao__skill_qun094_1-targets",
    })
    if not chosen or #chosen == 0 then return end
    room:sortByAction(chosen)

    local use = UseCardData:new {
      from = player,
      tos = chosen,
      card = ag,
    }
    room:useCard(use)

    local got = {}
    local agResult = use.extra_data and use.extra_data.AGResult or {}
    for _, entry in ipairs(agResult) do
      if type(entry) == "table" and entry[1] ~= nil then
        got[entry[1]] = true
      end
    end
    local others = table.filter(room:getPresentPlayers(), function(p)
      return p ~= player and not got[p.id]
    end)
    room:sortByAction(others)
    for _, other in ipairs(others) do
      if SP.present(other) then
        SP.removePlayerThisTurn(room, other)
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun094_1-invoke"] = "偏黯：是否视为对自己或任意名势力大小相同的角色使用【五谷丰登】？",
  ["#ziqiao__skill_qun094_1-targets"] = "偏黯：选择【五谷丰登】的目标（未因此获得牌的其他角色本回合移出游戏）",
}

return skill
