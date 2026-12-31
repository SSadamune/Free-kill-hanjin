-- SHU018A 蒋琬 · 留驻
-- 每名角色的结束阶段，若其本回合未造成伤害且对你使用过牌，
-- 你可以将场上一张牌移动给你（若其与你势力不同，优先选择其的牌）。
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu018a_2",
}
skill.ziqiaoImplemented = true

local function dealtDamageThisTurn(room, who)
  local events = room.logic:getEventsOfScope(GameEvent.Damage, 1, function(e)
    return e.data ~= nil and e.data.from == who and (e.data.damage or 0) > 0
  end, Player.HistoryTurn)
  return #events > 0
end

local function usedCardOnMeThisTurn(room, who, me)
  if table.contains(who:getTableMark(SP.TARGETED_IDS), me.id) then
    return true
  end
  local events = room.logic:getEventsOfScope(GameEvent.UseCard, 1, function(e)
    return e.data ~= nil and e.data.from == who and table.contains(e.data.tos or {}, me)
  end, Player.HistoryTurn)
  return #events > 0
end

local function isDifferentKingdom(a, b)
  if a == nil or b == nil or a == b then return false end
  if a.kingdom == "unknown" or b.kingdom == "unknown" then return false end
  return not H.compareKingdomWith(a, b)
end

local function movableFrom(owner, receiver, flag)
  if owner == nil or receiver == nil or owner == receiver or not SP.present(owner) then
    return {}
  end
  return table.filter(owner:getCardIds(flag or "ej"), function(cid)
    return owner:canMoveCardInBoardTo(receiver, cid)
  end)
end

local function priorityEquipIds(target, player)
  if not isDifferentKingdom(target, player) then return {} end
  return movableFrom(target, player, "e")
end

local function boardOwners(room, player)
  return table.filter(room:getPresentPlayers(), function(other)
    return other ~= player and #movableFrom(other, player, "ej") > 0
  end)
end

local function cardGroupsForOwner(owner, receiver)
  local groups = {}
  local equips = movableFrom(owner, receiver, "e")
  if #equips > 0 then table.insert(groups, { "$Equip", equips }) end
  local judges = movableFrom(owner, receiver, "j")
  if #judges > 0 then table.insert(groups, { "$Judge", judges }) end
  return groups
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    if target == nil or target.phase ~= Player.Finish or not player:hasSkill(skill.name)
      or not SP.present(player) then
      return false
    end
    local room = player.room
    if dealtDamageThisTurn(room, target) or not usedCardOnMeThisTurn(room, target, player) then
      return false
    end
    if #priorityEquipIds(target, player) > 0 then return true end
    return #boardOwners(room, player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local prio = priorityEquipIds(target, player)
    if #prio > 0 then
      -- 异势力当前回合角色有须优先移动的合法装备牌时，直接展示其可选牌。
      local picked = room:askToChooseCards(player, {
        target = target,
        flag = { card_data = { { "$Equip", prio } } },
        min = 1,
        max = 1,
        skill_name = skill.name,
        prompt = "#ziqiao__skill_shu018a_2-priority::" .. target.id,
        cancelable = true,
      })
      if not picked or #picked ~= 1 or not table.contains(prio, picked[1]) then
        return false
      end
      event:setCostData(self, { owner = target, card = picked[1] })
      return true
    end
    local owners = boardOwners(room, player)
    if #owners == 0 then return false end
    local chosen = room:askToChoosePlayers(player, {
      targets = owners,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu018a_2-owner",
      cancelable = true,
    })
    local owner = chosen and chosen[1]
    if not owner or not table.contains(owners, owner) then return false end
    event:setCostData(self, { owner = owner })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self)
    if not cost or not cost.owner or not SP.present(cost.owner) or not SP.present(player) then
      return
    end
    local owner = cost.owner
    local cid = cost.card
    if cid == nil then
      local groups = cardGroupsForOwner(owner, player)
      if #groups == 0 then return end
      local picked = room:askToChooseCards(player, {
        target = owner,
        flag = { card_data = groups },
        min = 1,
        max = 1,
        skill_name = skill.name,
        prompt = "#ziqiao__skill_shu018a_2-card::" .. owner.id,
        cancelable = false,
      })
      cid = picked and picked[1]
    end
    if not cid or not owner:canMoveCardInBoardTo(player, cid) then return end
    local area = room:getCardArea(cid)
    if area ~= Card.PlayerEquip and area ~= Card.PlayerJudge then return end
    local cardToMove = owner:getVirtualEquip(cid) or Fk:getCardById(cid)
    if not cardToMove then return end
    local toArea = area == Card.PlayerEquip and Card.PlayerEquip or Card.PlayerJudge
    room:moveCardTo(cardToMove, toArea, player, fk.ReasonPut, skill.name, nil, true, player)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu018a_2-priority"] = "留驻：你可以优先将 %dest 装备区的一张牌移动给你",
  ["#ziqiao__skill_shu018a_2-owner"] = "留驻：你可以选择一名其他角色，将其场上一张牌移动给你",
  ["#ziqiao__skill_shu018a_2-card"] = "留驻：选择 %dest 场上一张牌移动给你",
}

return skill
