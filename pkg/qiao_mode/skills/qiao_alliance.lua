-- 汉晋正式合纵入口：出牌阶段限一次，将至多三张有合纵标记的手牌展示并
-- 交给势力不同或未确定势力的一名角色；若其已确定势力且与你不同，摸等量牌。
-- 神授思召是“只能合纵手牌”的明文例外：进入装备区后的后续回合可把该实体
-- 装备一并混选，仍受总计三张、同一目标限制。
local Yuan = require "packages.qiao.pkg.qiao_bingqing.fa_yuanshao"
local Heg = require "packages.hegemony.util"

local ACTIVE = "qiao_shenshou_active-turn"
local skill = fk.CreateSkill { name = "qiao__alliance" }

local function shenshouId(player)
  for _, id in ipairs(player:getCardIds(Player.Equip)) do
    local card = Fk:getCardById(id, true)
    if card ~= nil and card.name == "qiao__shenshou_sizhao" then return id end
  end
end

--- 合纵标记属于实体牌。牌堆构建时由模式写入公开的 @@alliance 卡牌标记并同步到
--- 客户端；静态 extra_data 只在服务端打印牌时另行写入。两端都接受这两种来源，
--- 避免客户端只能看到牌面标记时无法点亮或提交装备区的神授思召。
local function canSelect(player, id, selected)
  if #selected >= 3 then return false end
  if table.contains(player:getCardIds(Player.Hand), id) then
    if Yuan.marked(player, id) then return true end
    if player:hasShownSkill("qiao__skill_wu054_2") then
      local card = Fk:getCardById(id)
      if card and card.color == Card.Red then return true end
    end
    return false
  end
  -- 装备区的授权来自这张武器本身，实体牌标记是手牌合纵的通用条件。
  return id == shenshouId(player) and player:getMark(ACTIVE) == 0
end

skill:addEffect("active", {
  anim_type = "support",
  prompt = function(self, player)
    return Yuan.eligible(player) and "#qiao__alliance-bafang" or "#qiao__alliance-give"
  end,
  max_phase_use_time = 1,
  can_use = function(self, player)
    if player:usedSkillTimes(skill.name, Player.HistoryPhase) > 0 then return false end
    for _, id in ipairs(player:getCardIds("he")) do
      if canSelect(player, id, {}) then return true end
    end
    return false
  end,
  min_card_num = 1,
  max_card_num = 3,
  include_equip = true,
  card_filter = function(self, player, to_select, selected)
    return canSelect(player, to_select, selected)
  end,
  target_num = 1,
  target_filter = function(self, player, to_select, selected, selected_cards)
    return #selected == 0 and #selected_cards >= 1 and #selected_cards <= 3
      and not to_select.dead and not to_select:isRemoved() and not to_select:isHandAreaSealed()
      and (Heg.canAlliance(player, to_select) or Yuan.canAlly(player, to_select))
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local target = effect.tos and effect.tos[1]
    local cards = effect.cards or {}
    if player == nil or target == nil or player.dead or player:isRemoved() or target.dead or target:isRemoved()
      or (player:usedSkillTimes(skill.name, Player.HistoryPhase) > 1
        and player:getMark("qiao_sp_heyi_borrowing-phase") == 0)
      or #cards < 1 or #cards > 3 then return end
    local sameQun = Yuan.canAlly(player, target)
    if not (sameQun or Heg.canAlliance(player, target)) or target:isHandAreaSealed() then return end
    local seen = {}
    for _, id in ipairs(cards) do
      if seen[id] or not canSelect(player, id, {}) then return end
      seen[id] = true
    end
    room:showCards(cards, player)
    -- “展示”是真实事件。展示触发的死亡、移出、换势力和移牌，不能让旧目标或旧牌继续交付。
    if player.dead or player:isRemoved() or target.dead or target:isRemoved() or target:isHandAreaSealed() then return end
    sameQun = Yuan.canAlly(player, target)
    if not sameQun and not Heg.canAlliance(player, target) then return end
    cards = table.filter(cards, function(id) return canSelect(player, id, {}) end)
    if #cards == 0 then return end
    local draw = sameQun or Heg.compareKingdomWith(target, player, true)
    local sizhao = table.find(cards, function(id) return Fk:getCardById(id, true).name == "qiao__shenshou_sizhao" end)
    local fromShizi = sizhao and player:hasShownSkill(Yuan.shizi)
    local shizi = fromShizi or (sizhao and target:hasShownSkill(Yuan.shizi))
    local before = shizi and room.logic.current_event_id
    room:moveCardTo(cards, Card.PlayerHand, target, fk.ReasonGive,
      skill.name, nil, true, player.id)
    if not player.dead then
      local n = draw and #cards or 0
      if player:hasShownSkill("qiao__skill_wu054_2")
        and Heg.compareKingdomWith(target, player, true) then
        n = n + 1
      end
      if shizi and (Yuan.received(room, target, { sizhao }, fk.ReasonGive, before, player) > 0
        or (fromShizi and Yuan.lostWeapon(room, player, sizhao, before))) then n = n + 1 end
      if n > 0 then
        local startDraw = sameQun and room.logic.current_event_id
        local drawn = player:drawCards(n, skill.name)
        if sameQun and #drawn > 1 and Yuan.received(room, player, drawn, fk.ReasonDraw, startDraw) > 1 then
          room:setPlayerMark(player, Yuan.restricted, 1)
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  [skill.name] = "合纵",
  ["#qiao__alliance-give"] = "合纵：选择至多三张合纵牌，交给一名势力不同或未确定势力的角色",
  ["#qiao__alliance-bafang"] = "合纵：选择至多三张合纵牌交给其他角色。八方讨贼檄允许交给同群角色",
  [":" .. skill.name] = "出牌阶段限一次，你可以将至多三张有“合”标记的手牌展示并"
    .. "交给与你势力不同或未确定势力的一名角色；若其已确定势力，你摸等量的牌。",
}
return skill
