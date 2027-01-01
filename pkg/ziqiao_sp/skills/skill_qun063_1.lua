-- QUN063 审配 · 度策
-- 准备阶段，你可以与一名角色拼点：没赢的角色视为使用一张不指定对方为目标的【调虎离山】，
-- 赢的角色视为使用一张【万箭齐发】。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun063_1",
}
skill.ziqiaoImplemented = true

local function useLureTigerExcluding(room, user, excluded)
  if not SP.present(user) then return end
  local card = Fk:cloneCard("ziqiao__lure_tiger")
  card.skillName = skill.name
  if user:prohibitUse(card) then return end
  local candidates = table.filter(room:getPresentPlayers(), function(p)
    return p ~= user and p ~= excluded and not user:isProhibited(p, card)
  end)
  if #candidates == 0 then return end
  local chosen = room:askToChoosePlayers(user, {
    min_num = 1,
    max_num = math.min(2, #candidates),
    targets = candidates,
    skill_name = skill.name,
    cancelable = false,
    prompt = "#ziqiao__skill_qun063_1-lure:" .. excluded.id,
  })
  if not chosen or #chosen == 0 then return end
  room:sortByAction(chosen)
  room:useVirtualCard("ziqiao__lure_tiger", nil, user, chosen, skill.name)
end

local function useArcheryAttack(room, user)
  if not SP.present(user) then return end
  local card = Fk:cloneCard("ziqiao__archery_attack")
  card.skillName = skill.name
  if user:prohibitUse(card) then return end
  local tos = table.filter(room:getPresentPlayers(), function(p)
    return p ~= user and not user:isProhibited(p, card)
  end)
  if #tos == 0 then return end
  room:sortByAction(tos)
  room:useVirtualCard("ziqiao__archery_attack", nil, user, tos, skill.name)
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player)
    if target ~= player or player.phase ~= Player.Start
      or not player:hasSkill(skill.name) or not SP.present(player) then
      return false
    end
    return table.find(player.room:getPresentPlayers(), function(p)
      return p ~= player and player:canPindian(p)
    end) ~= nil
  end,
  on_cost = function(self, event, target, player)
    local room = player.room
    local targets = table.filter(room:getPresentPlayers(), function(p)
      return p ~= player and player:canPindian(p)
    end)
    if #targets == 0 then return false end
    local chosen = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = 1,
      targets = targets,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_qun063_1-pindian",
    })
    if chosen and chosen[1] then
      event:setCostData(self, { to = chosen[1] })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player)
    local room = player.room
    local to = (event:getCostData(self) or {}).to
    if not SP.present(player) or not SP.present(to) or not player:canPindian(to) then return end
    local pindian = player:pindian({ to }, skill.name)
    local res = pindian.results and pindian.results[to]
    local winner = res and res.winner

    local losers = {}
    if winner ~= player then table.insert(losers, { user = player, opp = to }) end
    if winner ~= to then table.insert(losers, { user = to, opp = player }) end

    for _, item in ipairs(losers) do
      useLureTigerExcluding(room, item.user, item.opp)
    end
    if winner ~= nil then
      useArcheryAttack(room, winner)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun063_1-pindian"] = "度策：选择一名角色拼点",
  ["#ziqiao__skill_qun063_1-lure"] = "度策：选择一至两名其他角色（不能选择 %src ）视为使用【调虎离山】",
}

return skill
