-- QUN001 华佗 · 除疠
--
-- 规则基线：docs/rules/standard-generals.md 群区 QUN001、群包审阅
-- docs/development/implementation/generals/qun-standard.md。
-- 选择至多三名其他角色，候选彼此不为同势力（不要求与华佗不同）；随后华佗
-- 弃置自己和这些角色的各一张牌。按实际失去的牌判定：失去黑桃牌的角色各摸一张，
-- 判定在全部弃置完成后进行，因此后弃置的黑桃牌不会漏记。
local H = require "packages.hegemony.util"

local From = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.discard_from"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun001_2",
}
skill.ziqiaoImplemented = true

local function sameKingdom(a, b)
  return a == b or H.compareKingdomWith(a, b)
end

--- 技能可用性在服务端（ServerPlayer）与客户端（ClientPlayer）都会执行：
--- 客户端走 ReqPlayCard.skillButtonValidity → ActiveSkill:canUse，而 ClientPlayer
--- 没有 room 字段，只有 ServerPlayer 才有。因此统一经 Fk:currentRoom() 取公开
--- 存活角色（核心 card.lua 的 getAvailableTargets 亦使用 room.alive_players）。
---@return ServerPlayer[]|ClientPlayer[]
local function alivePlayers()
  local room = Fk:currentRoom()
  if room == nil then return {} end
  return room:getPresentPlayers()
end

-- 〖挽危〗可替换持牌者和牌，〖天钺〗可改写去向。均按移动前的牌判断花色。
local function lostSpade(move)
  if not move.from or (move.to == move.from
    and (move.toArea == Card.PlayerHand or move.toArea == Card.PlayerEquip)) then return false end
  return table.find(move.moveInfo, function(info)
    return (info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip)
      and info.beforeCard.suit == Card.Spade
  end) ~= nil
end

skill:addEffect("active", {
  anim_type = "control",
  prompt = "#ziqiao__skill_qun001_2",
  card_num = 1,
  include_equip = true,
  min_target_num = 1,
  max_target_num = 3,
  card_filter = function(self, player, id, selected)
    return #selected == 0 and table.contains(player:getCardIds("he"), id)
      and not player:prohibitDiscard(id)
  end,
  can_use = function(self, player)
    if player:usedSkillTimes(skill.name, Player.HistoryPhase) > 0 then return false end
    if not table.find(player:getCardIds("he"), function(id) return not player:prohibitDiscard(id) end) then
      return false
    end
    -- 双方共用：不读 player.room（ClientPlayer 没有该字段），经 Fk:currentRoom()
    -- 取得客户端/服务端同源的公开存活角色列表。
    return table.find(alivePlayers(), function(p)
      return p ~= player and not p:isRemoved() and not p:isNude()
    end) ~= nil
  end,
  target_filter = function(self, player, to_select, selected)
    if to_select == player or to_select.dead or to_select:isRemoved() or to_select:isNude() then
      return false
    end
    if #selected >= 3 then return false end
    return table.every(selected, function(sel)
      return not sameKingdom(to_select, sel)
    end)
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    -- 服务端复核发动条件与素材：出牌阶段、本人仍有牌、目标仍合法。
    if player.dead or player.phase ~= Player.Play then return end
    local cards = effect.cards or {}
    if #cards ~= 1 or not table.contains(player:getCardIds("he"), cards[1])
      or player:prohibitDiscard(cards[1]) then return end
    local targets = table.simpleClone(effect.tos or {})
    for i, tar in ipairs(targets) do
      if tar == player or tar.dead or tar:isRemoved() or tar:isNude() then return end
      for j = 1, i - 1 do
        if sameKingdom(tar, targets[j]) then return end
      end
    end
    if #targets == 0 or #targets > 3 then return end

    table.insert(targets, 1, player)
    room:sortByAction(targets)

    local draw = {}
    for _, tar in ipairs(targets) do
      if not tar.dead and not tar:isNude() then
        local id = cards[1]
        if tar ~= player then
          id = From.choose(room, player, tar, skill.name, "#ziqiao__skill_qun001_2-card::" .. tar.id)
        end
        if id and table.contains(tar:getCardIds("he"), id) and not player:prohibitDiscard(id) then
          for _, move in ipairs(Discard.discardFrom(player, tar, { id }, skill.name)) do
            if lostSpade(move) then table.insertIfNeed(draw, move.from) end
          end
        end
      end
    end

    room:sortByAction(draw)
    for _, tar in ipairs(draw) do
      if not tar.dead then
        tar:drawCards(1, skill.name)
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_qun001_2"] = "除疠",
  [":ziqiao__skill_qun001_2"] = "出牌阶段限一次，你可以选择至多三名不与彼此势力相同的其他角色，弃置你和这些角色各一张牌，以此法失去黑桃牌的角色各摸一张牌。",
  ["#ziqiao__skill_qun001_2"] = "除疠：选择至多三名彼此势力不同的其他角色，弃置你和这些角色各一张牌",
  ["#ziqiao__skill_qun001_2-card"] = "除疠：选择该角色的一张牌弃置",
}

return skill
