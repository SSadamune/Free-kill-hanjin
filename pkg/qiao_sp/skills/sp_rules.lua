-- SP 模式级房间监听：仅由 mode.lua 在汉晋房间 logic:start 安装。
-- 1. 每名角色本回合失去牌次数（朱然〖胆守〗）
-- 2. 崔琰〖代行〗动态独立来源〖奸雄〗
-- 3. 许劭〖月评〗下轮额定回合顺位重排
-- 4. 孙乾〖谦雅〗【杀】/锦囊无效与下回合开始清除
-- 5. 荀顗〖虚仪〗本轮首次同势力受伤记录
-- 6. 刘曦〖待旦〗/〖夙兴〗“戈”与同势力加值同步
-- 7. 曹婴〖凌人〗单目标加伤、周夷〖兴火〗火焰伤害+1、任恺〖勤恪〗手牌上限、裴秀〖通形〗距离减值与清零
-- 8. 司马萱〖齐眉〗配对与手牌/体力追平摸牌、〖快剑〗阶段末后效
-- 9. 王凌〖秘备〗标记实体牌使用时弃手牌多结算一次
local H = require "packages.hegemony.util"
local CardSkills = require "packages.qiao.pkg.qiao_mode.rules.general_card_skills"
local SharedDiscard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill {
  name = "qiao__sp_rules",
}

CardSkills.addChangeListener(function(room)
  if room and room:hasSkill(skill.name) then
    SP.syncDaixing(room)
    SP.syncLiuxi(room)
  end
end)

local function clearQimeiPair(room, owner)
  local oldId = owner:getMark(SP.QIMEI_PARTNER)
  if oldId and oldId ~= 0 then
    local oldPartner = room:getPlayerById(oldId)
    if oldPartner and oldPartner:getMark(SP.QIMEI_OWNER) == owner.id then
      room:setPlayerMark(oldPartner, SP.QIMEI_OWNER, 0)
    end
    room:setPlayerMark(owner, SP.QIMEI_PARTNER, 0)
  end
end

-- 失牌计数 + 刘曦“戈”同步 + 司马萱〖齐眉〗手牌追平检测
skill:addEffect(fk.AfterCardsMove, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return player.seat == 1 and type(data) == "table"
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    if room.current ~= nil then
      local lost = {}
      for _, move in ipairs(data) do
        local from = move.from
        if from and not lost[from] then
          local stayInHE = move.to == from
            and (move.toArea == Card.PlayerHand or move.toArea == Card.PlayerEquip)
          if not stayInHE then
            for _, info in ipairs(move.moveInfo or {}) do
              if info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip then
                lost[from] = true
                break
              end
            end
          end
        end
      end
      for who in pairs(lost) do
        room:addPlayerMark(who, SP.LOST_COUNT_MARK, 1)
      end
    end
    SP.syncLiuxi(room)
  end,
})

-- 司马萱〖齐眉〗：手牌数变化至与对方相同时令对方摸一张牌（每回合共用限一次）。
skill:addEffect(fk.AfterCardsMove, {
  global = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if not SP.present(player) then return false end
    local partnerId = player:getMark(SP.QIMEI_PARTNER)
    if partnerId == 0 or player:getMark(SP.QIMEI_HAND_DONE) > 0 then return false end
    local partner = player.room:getPlayerById(partnerId)
    if not SP.present(partner) then return false end
    if player:getHandcardNum() ~= partner:getHandcardNum() then return false end
    local pChanged, bChanged = false, false
    for _, move in ipairs(data or {}) do
      if move.to == player and move.toArea == Card.PlayerHand then pChanged = true end
      if move.to == partner and move.toArea == Card.PlayerHand then bChanged = true end
      for _, info in ipairs(move.moveInfo or {}) do
        if info.fromArea == Card.PlayerHand then
          if move.from == player then pChanged = true end
          if move.from == partner then bChanged = true end
        end
      end
    end
    return pChanged ~= bChanged or (pChanged and bChanged)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local partner = room:getPlayerById(player:getMark(SP.QIMEI_PARTNER))
    if not SP.present(partner) or player:getMark(SP.QIMEI_HAND_DONE) > 0 then return end
    if player:getHandcardNum() ~= partner:getHandcardNum() then return end
    local pChanged, bChanged = false, false
    for _, move in ipairs(data or {}) do
      if move.to == player and move.toArea == Card.PlayerHand then pChanged = true end
      if move.to == partner and move.toArea == Card.PlayerHand then bChanged = true end
      for _, info in ipairs(move.moveInfo or {}) do
        if info.fromArea == Card.PlayerHand then
          if move.from == player then pChanged = true end
          if move.from == partner then bChanged = true end
        end
      end
    end
    local drawer = pChanged and partner or player
    room:setPlayerMark(player, SP.QIMEI_HAND_DONE, 1)
    if SP.present(drawer) then
      drawer:drawCards(1, "qiao__skill_jin088_1")
    end
  end,
})

-- 司马萱〖齐眉〗：体力值变化至与对方相同时令对方摸一张牌（每回合共用限一次）。
skill:addEffect(fk.HpChanged, {
  global = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if not SP.present(player) or target == nil then return false end
    local partnerId = player:getMark(SP.QIMEI_PARTNER)
    if partnerId == 0 or player:getMark(SP.QIMEI_HP_DONE) > 0 then return false end
    local partner = player.room:getPlayerById(partnerId)
    if not SP.present(partner) then return false end
    return (target == player or target == partner) and player.hp == partner.hp
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local partner = room:getPlayerById(player:getMark(SP.QIMEI_PARTNER))
    if not SP.present(partner) or player:getMark(SP.QIMEI_HP_DONE) > 0 then return end
    if player.hp ~= partner.hp then return end
    local drawer = target == player and partner or player
    room:setPlayerMark(player, SP.QIMEI_HP_DONE, 1)
    if SP.present(drawer) then
      drawer:drawCards(1, "qiao__skill_jin088_1")
    end
  end,
})

-- 司马萱〖快剑〗：出牌阶段结束时执行已登记的失去体力或弃置两张牌。
skill:addEffect(fk.EventPhaseEnd, {
  global = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.phase == Player.Play
      and player:getMark(SP.KUAIJIAN_MARK) > 0 and SP.present(player)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local mode = player:getMark(SP.KUAIJIAN_MARK)
    room:setPlayerMark(player, SP.KUAIJIAN_MARK, 0)
    if mode == 1 then
      room:loseHp(player, 1, "qiao__skill_jin088_2")
    elseif mode == 2 then
      room:askToDiscard(player, {
        min_num = 2,
        max_num = 2,
        include_equip = true,
        discard_mode = "effect",
        skill_name = "qiao__skill_jin088_2",
        cancelable = false,
        prompt = "#qiao__skill_jin088_2-discard",
      })
    end
  end,
})

-- 许劭〖月评〗：下轮开始时调整本轮额定回合表，座次与额外回合不变。
skill:addEffect(fk.RoundStart, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    if player.seat ~= 1 or type(data) ~= "table" then return false end
    local pending = player.room:getTag(SP.YUEPING_NEXT_TAG)
    return type(pending) == "table" and #pending > 0
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    local pending = room:getTag(SP.YUEPING_NEXT_TAG)
    room:setTag(SP.YUEPING_NEXT_TAG, nil)
    if type(pending) ~= "table" or #pending == 0 then return end
    if type(data.turn_table) ~= "table" or #data.turn_table == 0 then
      data.turn_table = table.simpleClone(room.players)
    end
    for _, entry in ipairs(pending) do
      local who = room:getPlayerById(entry.id)
      if who and table.contains(data.turn_table, who) then
        table.removeOne(data.turn_table, who)
        if entry.pos == "first" then
          table.insert(data.turn_table, 1, who)
        elseif entry.pos == "last" then
          table.insert(data.turn_table, who)
        end
      end
    end
  end,
})

-- 下回合开始清除：孙乾〖谦雅〗、司马萱〖齐眉〗、裴秀〖通形〗。
skill:addEffect(fk.TurnStart, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    if player:getMark(SP.QIANYA_MARK) > 0 then
      room:setPlayerMark(player, SP.QIANYA_MARK, 0)
    end
    if player:getMark(SP.QIMEI_PARTNER) ~= 0 then
      clearQimeiPair(room, player)
    end
    if player:getMark(SP.TONGXING_MARK) > 0 then
      room:setPlayerMark(player, SP.TONGXING_MARK, 0)
    end
  end,
})

-- 孙乾〖谦雅〗：持续至孙乾下回合开始前，【杀】和锦囊牌对其无效。
skill:addEffect(fk.PreCardEffect, {
  global = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return data ~= nil and data.to == player and player:getMark(SP.QIANYA_MARK) > 0
      and data.card ~= nil and (data.card.trueName == "slash" or data.card.type == Card.TypeTrick)
      and not data.nullified
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data.nullified = true
  end,
})

-- 王凌〖秘备〗：本回合使用展示过的实体手牌时，弃置一张手牌并令此牌多结算一次。
skill:addEffect(fk.CardUsing, {
  global = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if target ~= player or data == nil or data.card == nil then return false end
    local marked = player:getTableMark(SP.MIBEI_IDS_MARK)
    if #marked == 0 then return false end
    local ids = Card:getIdList(data.card)
    if #ids ~= 1 then return false end
    return table.contains(marked, ids[1])
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cid = Card:getIdList(data.card)[1]
    room:removeTableMark(player, SP.MIBEI_IDS_MARK, cid)
    local card = Fk:getCardById(cid, true)
    if card and card:getMark(SP.MIBEI_CARD_MARK) ~= 0 then
      room:setCardMark(card, SP.MIBEI_CARD_MARK, 0)
    end
    if SP.present(player) and SharedDiscard.check(player, {
      skill_name = "qiao__skill_wei094_1",
      discard_mode = "cost",
      include_equip = false,
      min_num = 1,
      max_num = 1,
    }).executable then
      local ids = room:askToDiscard(player, {
        min_num = 1,
        max_num = 1,
        include_equip = false,
        discard_mode = "cost",
        skill_name = "qiao__skill_wei094_1",
        cancelable = false,
        prompt = "#qiao__skill_wei094_1-discard",
      })
      if ids and #ids > 0 then
        data.additionalEffect = (data.additionalEffect or 0) + 1
      end
    end
  end,
})

-- 伤害加成：曹婴〖凌人〗单目标 +1 与周夷〖兴火〗火焰伤害 +1。
skill:addEffect(fk.DamageCaused, {
  global = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if target ~= player or data == nil or data.from ~= player then return false end
    local fireBonus = data.damageType == fk.FireDamage and player:getMark(SP.XINGHUO_MARK) or 0
    local useEvt = player.room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
    local lingrenMap = useEvt and useEvt.data and useEvt.data.extra_data and useEvt.data.extra_data.qiao_sp_lingren_plus
    local lingrenBonus = lingrenMap and data.to and lingrenMap[data.to.id] or 0
    return fireBonus > 0 or lingrenBonus > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local bonus = 0
    if data.damageType == fk.FireDamage then
      bonus = bonus + (player:getMark(SP.XINGHUO_MARK) or 0)
    end
    local useEvt = player.room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
    local lingrenMap = useEvt and useEvt.data and useEvt.data.extra_data and useEvt.data.extra_data.qiao_sp_lingren_plus
    if lingrenMap and data.to and lingrenMap[data.to.id] then
      bonus = bonus + lingrenMap[data.to.id]
    end
    if bonus > 0 then
      data:changeDamage(bonus)
    end
  end,
})

-- 任恺〖勤恪〗手牌上限 +X（挂在当前回合角色身上）与裴秀〖通形〗距离 -X。
skill:addEffect("maxcards", {
  correct_func = function(self, player)
    return player:getMark(SP.QINKE_MARK)
  end,
})

skill:addEffect("distance", {
  correct_func = function(self, from, to)
    local d = from:getMark(SP.TONGXING_MARK)
    if d and d > 0 then
      return -d
    end
  end,
})

-- 崔琰〖代行〗与刘曦状态同步监听。
for _, evt in ipairs({
  fk.GeneralShown,
  fk.GeneralHidden,
  fk.EventAcquireSkill,
  fk.EventLoseSkill,
  fk.Death,
  fk.TurnStart,
  fk.EventPhaseStart,
}) do
  skill:addEffect(evt, {
    global = true,
    can_refresh = function(self, event, target, player)
      return player.seat == 1
    end,
    on_refresh = function(self, event, target, player)
      SP.syncDaixing(player.room)
      SP.syncLiuxi(player.room)
    end,
  })
end

skill:addEffect(fk.Death, {
  global = true,
  can_refresh = function(self, event, target, player)
    return target == player
  end,
  on_refresh = function(self, event, target, player)
    clearQimeiPair(player.room, player)
    local ownerId = player:getMark(SP.QIMEI_OWNER)
    if ownerId and ownerId ~= 0 then
      local owner = player.room:getPlayerById(ownerId)
      if owner then clearQimeiPair(player.room, owner) end
    end
  end,
})

skill:addEffect(fk.Damaged, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and data ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    SP.syncDaixing(room)
    local dmgEvent = room.logic:getCurrentEvent():findParent(GameEvent.Damage, true)
    local eventId = dmgEvent and dmgEvent.id or room.logic.current_event_id
    if (data.damage or 0) > 0 and eventId then
      for _, p in ipairs(room:getPresentPlayers()) do
        if p:getMark("qiao_sp_ally_damaged-round") == 0 and H.compareKingdomWith(p, target) then
          room:setPlayerMark(p, "qiao_sp_ally_damaged-round", eventId)
        end
      end
    end
  end,
})

return skill
