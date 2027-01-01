-- 六势力权包模式级静态规则：承接已建立持续／延时效果与全房间历史记录，不依赖来源技能后续是否仍在。
-- 包含：
--   1. 刘宏【鬻爵】：本回合下次造成伤害后摸两张牌；
--   2. 曹节【悬壶】：追踪本回合角色手牌/装备区实体红牌置入弃牌堆（含经处理区，不含判定区）；
--   3. 无当飞军：防止本回合下一次回复体力，回合结束时未触发则每区弃一；
--   4. 陆抗【决堰】：本回合摸牌数、出杀次数、攻击范围三项增益；
--   5. 袁术【庸肆】：记录本回合执行过摸牌动作的角色（公开标记供客户端目标筛选）；
--   6. 军令四：补充包含手牌的混合转化牌禁使用／打出防护。
local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local RemovedTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"

local skill = fk.CreateSkill { name = "ziqiao__quan_rules" }

local PROCESSING_OWNER_TAG = "ziqiao_quan_processing_red_owner_v1"

local function inZiqiao(room)
  return room ~= nil and type(room.getSettings) == "function" and Modes.inRoom(room)
end

local function processingOwners(room)
  local map = room:getTag(PROCESSING_OWNER_TAG)
  if type(map) ~= "table" then
    map = {}
    room:setTag(PROCESSING_OWNER_TAG, map)
  end
  return map
end

-- 1. 鬻爵：本回合下次造成伤害后摸两张牌（每层独立消费一次，不随刘宏暗置/离场失效）。
Selection.addNamedTrigger(skill, fk.Damage, "鬻爵：摸牌", {
  global = true,
  is_delay_effect = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and inZiqiao(player.room)
      and RemovedTargets.isPresent(player)
      and player:getMark(Quan.YUJUE_DRAW_MARK) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local stacks = player:getMark(Quan.YUJUE_DRAW_MARK)
    if stacks <= 0 then return end
    room:setPlayerMark(player, Quan.YUJUE_DRAW_MARK, 0)
    for _ = 1, stacks do
      if RemovedTargets.isPresent(player) then
        player:drawCards(2, "ziqiao__skill_han003_1")
      end
    end
  end,
})

-- 2 & 5. 统一移牌记录：曹节【悬壶】红牌入弃牌堆 + 袁术【庸肆】本回合摸过牌。
skill:addEffect(fk.AfterCardsMove, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return inZiqiao(player.room) and player == player.room.alive_players[1] and type(data) == "table"
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    local owners = processingOwners(room)
    for _, move in ipairs(data) do
      -- 庸肆：记录本回合执行过“摸牌”动作的角色（仅 ReasonDraw 且实际摸到牌）。
      if move.moveReason == fk.ReasonDraw and move.to ~= nil and #(move.moveInfo or {}) > 0 then
        if move.to:getMark(Quan.DRAWN_TURN_MARK) == 0 then
          room:setPlayerMark(move.to, Quan.DRAWN_TURN_MARK, 1)
        end
      end

      -- 悬壶：追踪手牌区/装备区实体红牌直接或经处理区进入弃牌堆（判定区红牌不计入）。
      for _, info in ipairs(move.moveInfo or {}) do
        local id = info.cardId
        local fromHe = info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip
        if move.toArea == Card.Processing then
          if fromHe and move.from ~= nil then
            owners[id] = move.from.id
          else
            owners[id] = nil
          end
        elseif move.toArea == Card.DiscardPile then
          local ownerId
          if fromHe and move.from ~= nil then
            ownerId = move.from.id
          elseif info.fromArea == Card.Processing then
            ownerId = owners[id]
          end
          owners[id] = nil
          if ownerId ~= nil then
            local card = Fk:getCardById(id, true)
            if card ~= nil and card.color == Card.Red then
              local owner = room:getPlayerById(ownerId)
              if owner ~= nil and owner:getMark(Quan.XUANHU_RED_MARK) == 0 then
                room:setPlayerMark(owner, Quan.XUANHU_RED_MARK, 1)
              end
            end
          end
        elseif info.fromArea == Card.Processing then
          owners[id] = nil
        end
      end
    end
  end,
})

skill:addEffect(fk.TurnEnd, {
  global = true,
  can_refresh = function(self, event, target, player)
    return inZiqiao(player.room) and player == player.room.alive_players[1]
  end,
  on_refresh = function(self, event, target, player)
    player.room:setTag(PROCESSING_OWNER_TAG, nil)
  end,
})

-- 3. 无当飞军：防止受伤角色本回合下一次回复体力；回合结束时仍有未触发实例则每份令其每区弃一。
Selection.addNamedTrigger(skill, fk.PreHpRecover, "无当飞军：防止回复体力", {
  global = true,
  is_delay_effect = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and inZiqiao(player.room)
      and player:getMark(Quan.WUDANG_PENDING_MARK) > 0
      and not data.prevented
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    if player:getMark(Quan.WUDANG_PENDING_MARK) <= 0 then return end
    room:addPlayerMark(player, Quan.WUDANG_PENDING_MARK, -1)
    data:preventRecover()
    room:sendLog {
      type = "#ZiqiaoWudangPreventRecover",
      from = player.id,
    }
  end,
})

Selection.addNamedTrigger(skill, fk.TurnEnd, "无当飞军：按区域弃牌", {
  global = true,
  is_delay_effect = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return inZiqiao(player.room) and RemovedTargets.isPresent(player)
      and player:getMark(Quan.WUDANG_PENDING_MARK) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local remain = player:getMark(Quan.WUDANG_PENDING_MARK)
    if remain <= 0 then return end
    room:setPlayerMark(player, Quan.WUDANG_PENDING_MARK, 0)
    for _ = 1, remain do
      if RemovedTargets.isPresent(player) then
        Quan.discardOnePerArea(room, player, "ziqiao__retinue_skill_wudang_feijun")
      end
    end
  end,
})

-- 4. 陆抗【决堰】：本回合摸牌数、出杀次数与攻击范围三项增益。
skill:addEffect(fk.DrawNCards, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and inZiqiao(player.room)
      and player:getMark(Quan.JUEYAN_DRAW_MARK) > 0
  end,
  on_refresh = function(self, event, target, player, data)
    DrawCount.set(player, data, "ziqiao__skill_wu019_1", data.n + player:getMark(Quan.JUEYAN_DRAW_MARK))
  end,
})

skill:addEffect("targetmod", {
  residue_func = function(self, player, skillObj, scope, card, to)
    if player ~= nil and scope == Player.HistoryPhase and card ~= nil and card.trueName == "slash" then
      local bonus = player:getMark(Quan.JUEYAN_SLASH_MARK)
      if bonus > 0 then return bonus end
    end
  end,
})

skill:addEffect("atkrange", {
  correct_func = function(self, from, to)
    if from ~= nil then
      local bonus = from:getMark(Quan.JUEYAN_RANGE_MARK)
      if type(bonus) == "number" and bonus > 0 then return bonus end
    end
  end,
})

-- 6. 军令四补充防护：任何包含手牌材料的转化牌同样不得使用或打出。
skill:addEffect("prohibit", {
  prohibit_use = function(self, player, card)
    if player ~= nil and card ~= nil and player:getMark("@@command4_effect-turn") > 0 then
      local subcards = card:isVirtual() and card.subcards or { card.id }
      return #subcards > 0 and table.find(subcards, function(id)
        return table.contains(player:getCardIds(Player.Hand), id)
      end) ~= nil
    end
  end,
  prohibit_response = function(self, player, card)
    if player ~= nil and card ~= nil and player:getMark("@@command4_effect-turn") > 0 then
      local subcards = card:isVirtual() and card.subcards or { card.id }
      return #subcards > 0 and table.find(subcards, function(id)
        return table.contains(player:getCardIds(Player.Hand), id)
      end) ~= nil
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__quan_rules"] = "权包规则",
  ["#ZiqiaoWudangPreventRecover"] = "受【无当飞军】效果影响，防止了 %from 的此次体力回复",
}

return skill
