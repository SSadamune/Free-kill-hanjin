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
-- 10. 关银屏〖共愤〗同步、张星彩〖掠阵〗首杀/弃基本响应、胡烈〖惠化〗目标记录、
--     唐彬〖襄北〗替换摸牌、夏侯尚〖探锋〗多展示与限制、严畯〖观潮〗与杨修〖鸡肋〗
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local H = require "packages.hegemony.util"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local CardSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local VirtualEquip = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.virtual_equipment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local names = require("packages.ziqiao_hanjin.pkg.ziqiao_sp.data").translations

local skill = fk.CreateSkill {
  name = "ziqiao__sp_rules",
}

CardSkills.addChangeListener(function(room)
  if room and room:hasSkill(skill.name) then
    SP.syncDaixing(room)
    SP.syncLiuxi(room)
    SP.syncYinbing(room)
    SP.syncGongfen(room)
    SP.syncVirtualEquips(room)
    SP.syncJiebing(room)
    SP.syncChonge(room)
    SP.syncLiantun(room)
    SP.syncRunwei(room)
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
      -- 蒋琬〖备武〗：记录本回合置入装备区的实体牌 ID；
      -- 吴匡〖卫宫〗：记录本回合置入弃牌堆的牌类别（基本/锦囊/装备）。
      for _, move in ipairs(data) do
        if move.to and move.toArea == Card.PlayerEquip then
          for _, info in ipairs(move.moveInfo or {}) do
            if info.cardId then
              room:addTableMarkIfNeed(move.to, SP.EQUIPPED_THIS_TURN, info.cardId)
            end
          end
        end
        if move.toArea == Card.DiscardPile then
          for _, info in ipairs(move.moveInfo or {}) do
            local card = info.cardId and Fk:getCardById(info.cardId, true) or nil
            if card and (card.type == Card.TypeBasic or card.type == Card.TypeTrick or card.type == Card.TypeEquip) then
              room:addTableMarkIfNeed(room.current, SP.DISCARD_TYPES_MARK, card.type)
            end
          end
        end
      end
    end
    SP.syncLiuxi(room)
    SP.syncYinbing(room)
    SP.syncVirtualEquips(room)
    SP.syncJiebing(room)
    SP.syncChonge(room)
    SP.syncLiantun(room)
  end,
})

-- 同一次移动可以同时收牌和交牌，手牌数的变化以两者相抵后的张数为准。
local function handDelta(player, moves)
  local delta = 0
  for _, move in ipairs(moves) do
    if move.to == player and move.toArea == Card.PlayerHand then
      delta = delta + #move.moveInfo
    end
    if move.from == player then
      for _, info in ipairs(move.moveInfo) do
        if info.fromArea == Card.PlayerHand then delta = delta - 1 end
      end
    end
  end
  return delta
end

local function qimeiDrawer(player, moves)
  local partnerId = player:getMark(SP.QIMEI_PARTNER)
  if partnerId == 0 or player:getMark(SP.QIMEI_HAND_DONE) > 0 then return end
  local partner = player.room:getPlayerById(partnerId)
  if not partner or player:getHandcardNum() ~= partner:getHandcardNum()
    or not SP.present(player) or not SP.present(partner) then return end
  if handDelta(player, moves) ~= 0 then return partner end
  if handDelta(partner, moves) ~= 0 then return player end
end

Selection.addNamedTrigger(skill, fk.AfterCardsMove, names.ziqiao__skill_jin088_1, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return qimeiDrawer(player, data) ~= nil
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local drawer = qimeiDrawer(player, data)
    if not drawer then return end
    player.room:setPlayerMark(player, SP.QIMEI_HAND_DONE, 1)
    drawer:drawCards(1, "ziqiao__skill_jin088_1")
  end,
})

-- 司马萱〖齐眉〗：体力值变化至与对方相同时令对方摸一张牌（每回合共用限一次）。
Selection.addNamedTrigger(skill, fk.HpChanged, names.ziqiao__skill_jin088_1, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    local partnerId = player:getMark(SP.QIMEI_PARTNER)
    if partnerId == 0 or not target or (target ~= player and target.id ~= partnerId)
      or player:getMark(SP.QIMEI_HP_DONE) > 0 then return false end
    local partner = player.room:getPlayerById(partnerId)
    return partner ~= nil and player.hp == partner.hp and SP.present(player) and SP.present(partner)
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
      drawer:drawCards(1, "ziqiao__skill_jin088_1")
    end
  end,
})

-- 司马萱〖快剑〗：出牌阶段结束时执行已登记的失去体力或弃置两张牌。
Selection.addNamedTrigger(skill, fk.EventPhaseEnd, names.ziqiao__skill_jin088_2, {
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
      room:loseHp(player, 1, "ziqiao__skill_jin088_2")
    elseif mode == 2 then
      room:askToDiscard(player, {
        min_num = 2,
        max_num = 2,
        include_equip = true,
        discard_mode = "effect",
        skill_name = "ziqiao__skill_jin088_2",
        cancelable = false,
        prompt = "#ziqiao__skill_jin088_2-discard",
      })
    end
  end,
})

-- 许劭〖月评〗：下轮开始时调整本轮额定回合表，座次与额外回合不变。
skill:addEffect(fk.RoundStart, {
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
    if player:getMark(SP.XIONGLING_MARK) > 0 then
      room:setPlayerMark(player, SP.XIONGLING_MARK, 0)
    end
    SP.clearRunweiFromOwner(room, player)
  end,
})

-- 孙乾〖谦雅〗：持续至孙乾下回合开始前，【杀】和锦囊牌对其无效。
Selection.addNamedTrigger(skill, fk.PreCardEffect, names.ziqiao__skill_shu050_2, {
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
Selection.addNamedTrigger(skill, fk.CardUsing, names.ziqiao__skill_wei094_1, {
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
      skill_name = "ziqiao__skill_wei094_1",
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
        skill_name = "ziqiao__skill_wei094_1",
        cancelable = false,
        prompt = "#ziqiao__skill_wei094_1-discard",
      })
      if ids and #ids > 0 then
        data.additionalEffect = (data.additionalEffect or 0) + 1
      end
    end
  end,
})

-- 伤害加成：曹婴〖凌人〗单目标 +1 与周夷〖兴火〗火焰伤害 +1。
Selection.addNamedTrigger(skill, fk.DamageCaused, "伤害加成", {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if target ~= player or data == nil or data.from ~= player then return false end
    local fireBonus = data.damageType == fk.FireDamage and player:getMark(SP.XINGHUO_MARK) or 0
    local useEvt = player.room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
    local lingrenMap = useEvt and useEvt.data and useEvt.data.extra_data and useEvt.data.extra_data.ziqiao_sp_lingren_plus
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
    local lingrenMap = useEvt and useEvt.data and useEvt.data.extra_data and useEvt.data.extra_data.ziqiao_sp_lingren_plus
    if lingrenMap and data.to and lingrenMap[data.to.id] then
      bonus = bonus + lingrenMap[data.to.id]
    end
    if bonus > 0 then
      data:changeDamage(bonus)
    end
  end,
})

-- 任恺〖勤恪〗手牌上限 +X、朱治〖安国〗防具手牌上限 +2 与桥瑁〖连屯〗手牌上限 +X。
skill:addEffect("maxcards", {
  correct_func = function(self, player)
    local bonus = player:getMark(SP.QINKE_MARK) or 0
    local room = Fk:currentRoom()
    if room then
      local _, _, anguoHand = SP.anguoEffectsFor(room, player, false)
      bonus = bonus + anguoHand
      local ltSk = Fk.skills["ziqiao__skill_han070_2"]
      if SP.present(player) and PublicSkills.isShown(player, "ziqiao__skill_han070_2")
        and (ltSk == nil or ltSk:isEffectable(player)) then
        bonus = bonus + SP.liantunArraySize(room, player)
      end
    end
    return bonus
  end,
})

-- 朱治〖安国〗：同势力装备区有武器牌的角色出牌阶段使用【杀】次数 +1；
-- 骆俊〖皆兵〗：以此法转化的【杀】无距离限制。
skill:addEffect("targetmod", {
  residue_func = function(self, player, card_skill, scope, card, to)
    if scope == Player.HistoryPhase
      and ((card ~= nil and card.trueName == "slash")
        or (card_skill ~= nil and (card_skill.trueName == "slash_skill" or card_skill.name == "slash_skill"))) then
      local delta = -(player:getMark(SP.XIACE_MINUS_MARK) or 0)
      local room = Fk:currentRoom()
      if room then
        local _, slashBonus = SP.anguoEffectsFor(room, player, false)
        delta = delta + slashBonus
      end
      if delta ~= 0 then return delta end
    end
  end,
  bypass_distances = function(self, player, card_skill, card, to)
    if card ~= nil and card.trueName == "slash" and type(card.skillNames) == "table" then
      return table.contains(card.skillNames, "ziqiao__skill_han016b_2")
        or table.contains(card.skillNames, SP.JIEBING_ATTACHED)
    end
  end,
})

-- 朱治〖安国〗：同势力装备区无武器牌的角色继承朱治武器牌的攻击范围；
-- 桥瑁〖连屯〗：小势力桥瑁令所有小势力角色攻击范围 +X。
skill:addEffect("atkrange", {
  correct_func = function(self, from, to)
    local room = Fk:currentRoom()
    if not room then return 0 end
    return SP.liantunAttackRangeBonus(room, from)
  end,
  virtual_weapon_func = function(self, player)
    local room = Fk:currentRoom()
    if not room or #player:getEquipments(Card.SubtypeWeapon) > 0 then return end
    local cards = SP.anguoEffectsFor(room, player, false)
    local best = 0
    for _, card in ipairs(cards) do
      if card.sub_type == Card.SubtypeWeapon then
        local r = card:getAttackRange(player)
        if r and r > best then best = r end
      end
    end
    if best > 0 then return best end
  end,
})

-- 兀突骨〖蛮甲〗、朱治〖安国〗视为装备技能及夏侯岚〖岚切〗本轮失效。
skill:addEffect("invalidity", {
  recheck_invalidity = true,
  invalidity_func = function(self, player, checked)
    local skel = checked and checked:getSkeleton()
    if not skel then return false end
    local name = skel.name
    if name == "ziqiao__skill_shuxxx_1" and player:getMark(SP.LANQIE_INVALID) > 0 then
      return true
    end
    local fromManjia = table.contains(player:getTableMark(SP.MANJIA_GRANTS), name)
    local fromAnguo = table.contains(player:getTableMark(SP.ANGUO_GRANTS), name)
    if not fromManjia and not fromAnguo then return false end
    local physical = VirtualEquip.cardsInEquipZone(player, player:getCardIds("e"))
    if table.contains(VirtualEquip.skillNames(physical, player), name) then return false end
    if fromManjia and name == "ziqiao__vine_skill"
      and player:hasShownSkill("ziqiao__skill_qun047_1")
      and #player:getEquipments(Card.SubtypeArmor) == 0 then
      return false
    end
    local room = Fk:currentRoom()
    if fromAnguo and room then
      local cards = SP.anguoEffectsFor(room, player, false)
      if table.contains(VirtualEquip.skillNames(cards, player), name) then return false end
    end
    return true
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

-- 崔琰〖代行〗、刘曦、关银屏〖共愤〗与视为装备状态同步监听。
for _, evt in ipairs({
  fk.GeneralShown,
  fk.GeneralHidden,
  fk.AfterPropertyChange,
  fk.EventAcquireSkill,
  fk.EventLoseSkill,
  fk.Death,
  fk.TurnStart,
  fk.EventPhaseStart,
  fk.HpChanged,
  fk.MaxHpChanged,
  H.PlayerRemoved,
}) do
  skill:addEffect(evt, {
    can_refresh = function(self, event, target, player)
      return player.seat == 1
    end,
    on_refresh = function(self, event, target, player)
      SP.syncDaixing(player.room)
      SP.syncLiuxi(player.room)
      SP.syncYinbing(player.room)
      SP.syncGongfen(player.room)
      SP.syncVirtualEquips(player.room)
      SP.syncJiebing(player.room)
      SP.syncChonge(player.room)
      SP.syncLiantun(player.room)
      SP.syncRunwei(player.room)
    end,
  })
end

-- 木鹿大王〖凶铃〗：受火焰伤害 +1。
Selection.addNamedTrigger(skill, fk.DamageInflicted, names.ziqiao__skill_qun209_2, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.damageType == fk.FireDamage
      and player:getMark(SP.XIONGLING_MARK) > 0 and SP.present(player)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data:changeDamage(1)
  end,
})

-- 木鹿大王〖凶铃〗：每张【南蛮入侵】首次造成伤害后，木鹿大王与实际伤害来源各摸一张牌。
Selection.addNamedTrigger(skill, fk.Damaged, names.ziqiao__skill_qun209_2, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if data == nil or (data.damage or 0) <= 0 or data.chain
      or player:getMark(SP.XIONGLING_MARK) <= 0 or not SP.present(player) then
      return false
    end
    local room = player.room
    local useEvt = room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
    local isSavage = (useEvt and useEvt.data and useEvt.data.card and useEvt.data.card.trueName == "savage_assault")
      or (data.card and data.card.trueName == "savage_assault")
    if not isSavage then return false end
    local dmgEvt = room.logic:getCurrentEvent():findParent(GameEvent.Damage, true)
    local dmgId = dmgEvt and dmgEvt.id or room.logic.current_event_id
    if useEvt ~= nil then
      local map = room:getTag("ziqiao_sp_xiongling_first_dmg") or {}
      local firstId = map[useEvt.id]
      if firstId ~= nil and firstId ~= dmgId then return false end
    end
    return true
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local useEvt = room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
    local dmgEvt = room.logic:getCurrentEvent():findParent(GameEvent.Damage, true)
    local dmgId = dmgEvt and dmgEvt.id or room.logic.current_event_id
    if useEvt ~= nil then
      local map = room:getTag("ziqiao_sp_xiongling_first_dmg") or {}
      if map[useEvt.id] == nil then
        map[useEvt.id] = dmgId
        room:setTag("ziqiao_sp_xiongling_first_dmg", map)
      elseif map[useEvt.id] ~= dmgId then
        return
      end
    end
    if SP.present(player) then
      player:drawCards(1, "ziqiao__skill_qun209_2")
    end
    if data.from and SP.present(data.from) then
      data.from:drawCards(1, "ziqiao__skill_qun209_2")
    end
  end,
})

-- 张星彩〖掠阵〗：记录每名角色本回合已使用/助战过【杀】，并在队友黑【杀】获张星彩首次助战时退回计次；
-- 同时为严畯〖观潮〗在宣告用牌时更新上一张点数或无点数锁定。
skill:addEffect(fk.AfterCardUseDeclared, {
  can_refresh = function(self, event, target, player, data)
    return target == player and data ~= nil and data.card ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    room:addPlayerMark(player, SP.TURN_USE_COUNT, 1)
    if data.card.trueName == "slash" then
      room:setPlayerMark(player, SP.ZXC_SLASH_SPENT, 1)
    end
    local gc = player:getMark(SP.GUANCHAO_MARK)
    if player.phase == Player.Play and type(gc) == "table" and gc.dir then
      local nextState = table.simpleClone(gc)
      if data.card.number and data.card.number > 0 then
        nextState.last = data.card.number
        nextState.lastStr = data.card:getNumberStr()
      else
        nextState.locked = true
        nextState.last = nil
        nextState.lastStr = "-"
      end
      PublicState.setPlayerMark(room, player, SP.GUANCHAO_MARK, nextState)
    end
  end,
})

skill:addEffect(Adaptation.SupportFinished, {
  can_refresh = function(self, event, target, player, data)
    local sup = data and data.entry and data.entry.support
    return sup ~= nil and sup.player == player.id and data.use ~= nil
      and data.use.card ~= nil and data.use.card.trueName == "slash"
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    local firstSlash = player:getMark(SP.ZXC_SLASH_SPENT) == 0
    room:setPlayerMark(player, SP.ZXC_SLASH_SPENT, 1)
    local use = data.use
    if firstSlash and player:hasShownSkill("ziqiao__skill_shu042_1")
      and use.card.color == Card.Black and use.from ~= nil
      and H.compareKingdomWith(player, use.from) and not use.extraUse then
      use.extraUse = true
      if use.from:usedCardTimes("slash", Player.HistoryPhase) > 0 then
        use.from:addCardUseHistory("slash", -1)
        room:addPlayerMark(use.from, SP.ZXC_SLASH_REFUND, 1)
      end
    end
  end,
})

-- 张星彩〖掠阵〗：<助战→需先弃置一张基本牌才能响应>（优先于闪询问，晚于仁王盾等无效判定）。
Selection.addNamedTrigger(skill, fk.PreCardEffect, names.ziqiao__skill_shu042_1, {
  priority = -10,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return data ~= nil and data.to == player and not data:isNullified()
      and not data.disresponsive and SP.present(player)
      and data.card ~= nil and data.card.trueName == "slash"
      and data.use ~= nil and data.use.extra_data ~= nil
      and data.use.extra_data.ziqiao_luezhen_discard_basic == true
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local check = SharedDiscard.check(player, {
      skill_name = "ziqiao__skill_shu042_1",
      discard_mode = "cost",
      include_equip = false,
      pattern = ".|.|.|.|.|basic",
      min_num = 1,
      max_num = 1,
    })
    if not check.executable then
      data.disresponsive = true
      return
    end
    local ids = room:askToDiscard(player, {
      min_num = 1,
      max_num = 1,
      include_equip = false,
      discard_mode = "cost",
      pattern = ".|.|.|.|.|basic",
      skill_name = "ziqiao__skill_shu042_1",
      cancelable = true,
      prompt = "#ziqiao__skill_shu042_1-discard",
    })
    if not ids or #ids == 0 then
      data.disresponsive = true
    end
  end,
})

-- 胡烈〖惠化〗与司马伷〖宿望〗：记录本回合曾成为各角色使用牌目标的在场角色（含后来无效的牌）。
skill:addEffect(fk.TargetConfirmed, {
  can_refresh = function(self, event, target, player, data)
    return target == player and data ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    if data.from ~= nil then
      player.room:addTableMarkIfNeed(data.from, SP.TARGETED_IDS, target.id)
    end
    player.room:setPlayerMark(target, SP.WAS_TARGETED_TURN, 1)
  end,
})

-- 吕玲绮〖戟舞〗：追加目标后的【杀】询问【闪】时，目标可令其余目标依次选择是否打出【闪】视为由其使用。
Selection.addNamedTrigger(skill, fk.AskForCardUse, names.ziqiao__skill_qun089_1, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if target ~= player or data == nil or data.result ~= nil or not SP.present(player) then
      return false
    end
    local eff = data.eventData
    local use = eff and eff.use
    if not (use and use.extra_data and use.extra_data.ziqiao_jiwu_active == true) then
      return false
    end
    if not (eff.card and eff.card.trueName == "slash") then return false end
    if not (data.pattern and Exppattern:Parse(data.pattern):match(Fk:cloneCard("ziqiao__jink"))) then
      return false
    end
    if player:prohibitUse(Fk:cloneCard("ziqiao__jink")) then return false end
    for _, to in ipairs(use.tos or {}) do
      if to ~= player and SP.present(to) then
        return true
      end
    end
    return false
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = "ziqiao__skill_qun089_1",
      prompt = "#ziqiao__skill_qun089_1-help",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local eff = data.eventData
    local use = eff and eff.use
    if not use then return end
    local helpers = {}
    for _, to in ipairs(use.tos or {}) do
      if to ~= player and SP.present(to) then
        table.insertIfNeed(helpers, to)
      end
    end
    room:sortByAction(helpers)
    for _, helper in ipairs(helpers) do
      if SP.present(helper) then
        local respond = room:askToResponse(helper, {
          skill_name = "ziqiao__skill_qun089_1",
          pattern = "jink",
          prompt = "#ziqiao__skill_qun089_1-jink:" .. player.id,
          cancelable = true,
          event_data = eff,
        })
        if respond then
          room:responseCard(respond)
          local jink = Fk:cloneCard("ziqiao__jink")
          jink.skillName = "ziqiao__skill_qun089_1"
          data.result = {
            from = player,
            card = jink,
            tos = {},
          }
          return true
        end
      end
    end
  end,
})

-- 司马伷〖避锋〗：记录响应某张使用牌的所有角色 ID。
local function recordResponder(data)
  if data == nil or data.from == nil or data.responseToEvent == nil then return end
  local parentUse = data.responseToEvent.use
  if parentUse == nil then return end
  parentUse.extra_data = parentUse.extra_data or {}
  parentUse.extra_data.ziqiao_responders = parentUse.extra_data.ziqiao_responders or {}
  table.insertIfNeed(parentUse.extra_data.ziqiao_responders, data.from.id)
end

skill:addEffect(fk.CardUsing, {
  can_refresh = function(self, event, target, player, data)
    return target == player and data ~= nil and data.responseToEvent ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    recordResponder(data)
  end,
})

skill:addEffect(fk.CardResponding, {
  can_refresh = function(self, event, target, player, data)
    return target == player and data ~= nil and data.responseToEvent ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    recordResponder(data)
  end,
})

-- 司马伷〖避锋〗：结算后按是否有其他角色响应过此牌，摸两张或失去1点体力。
Selection.addNamedTrigger(skill, fk.CardUseFinished, names.ziqiao__skill_jin033_1, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.extra_data ~= nil
      and type(data.extra_data.ziqiao_bifeng_users) == "table"
      and #data.extra_data.ziqiao_bifeng_users > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local users = data.extra_data.ziqiao_bifeng_users
    local responders = data.extra_data.ziqiao_responders or {}
    for _, uid in ipairs(users) do
      local u = room:getPlayerById(uid)
      if u and SP.present(u) then
        local otherResponded = false
        for _, rid in ipairs(responders) do
          if rid ~= uid then
            otherResponded = true
            break
          end
        end
        if otherResponded then
          u:drawCards(2, "ziqiao__skill_jin033_1")
        else
          room:loseHp(u, 1, "ziqiao__skill_jin033_1")
        end
      end
    end
  end,
})

-- 张燕〖轻劫〗：出牌阶段使用牌指定已登记目标为唯一目标后，若牌数小于其则获得其一张牌。
Selection.addNamedTrigger(skill, fk.TargetSpecified, names.ziqiao__skill_qun174_1, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if target ~= player or player.phase ~= Player.Play or not SP.present(player) then
      return false
    end
    if data == nil or not data.firstTarget or data.use == nil or #(data.use.tos or {}) ~= 1 then
      return false
    end
    local to = data.to
    if not to or not SP.present(to) then return false end
    if not table.contains(player:getTableMark(SP.QINGJIE_TARGET), to.id) then return false end
    return #player:getCardIds("he") < #to:getCardIds("he")
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local to = data.to
    if not SP.present(player) or not SP.present(to) then return end
    if #player:getCardIds("he") >= #to:getCardIds("he") then return end
    local cid = room:askToChooseCard(player, {
      target = to,
      flag = "he",
      skill_name = "ziqiao__skill_qun174_1",
      prompt = "#ziqiao__skill_qun174_1-prey:" .. to.id,
    })
    if cid then
      room:obtainCard(player, cid, false, fk.ReasonPrey, player, "ziqiao__skill_qun174_1")
    end
  end,
})

-- 唐彬〖襄北〗：下个摸牌阶段改为亮出牌堆顶两张牌并可依次使用其中的牌。
Selection.addNamedTrigger(skill, fk.EventPhaseStart, names.ziqiao__skill_jin046_2, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and player.phase == Player.Draw
      and not data.phase_end and player:getMark(SP.XIANGBEI_MARK) > 0 and SP.present(player)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    data.phase_end = true
    room:setPlayerMark(player, SP.XIANGBEI_MARK, 0)
    local ids = room:getNCards(2)
    if #ids == 0 then return end
    room:turnOverCardsFromDrawPile(player, ids, "ziqiao__skill_jin046_2")
    while SP.present(player) do
      local remain = table.filter(ids, function(id)
        return room:getCardArea(id) == Card.Processing
      end)
      if #remain == 0 then break end
      local use = room:askToUseRealCard(player, {
        pattern = remain,
        skill_name = "ziqiao__skill_jin046_2",
        prompt = "#ziqiao__skill_jin046_2-use",
        expand_pile = remain,
        cancelable = true,
        extra_data = { bypass_times = true },
      })
      if not use then break end
    end
    room:cleanProcessingArea(ids, "ziqiao__skill_jin046_2")
  end,
})

-- 夏侯尚〖探锋〗：【火攻】生效时允许目标多展示任意张手牌，并汇总全部展示牌花色供弃置。
skill:addEffect(fk.BeforeCardEffect, {
  can_refresh = function(self, event, target, player, data)
    return data ~= nil and data.to == player and data.use ~= nil
      and data.use.extra_data ~= nil and data.use.extra_data.ziqiao_tanfeng == true
  end,
  on_refresh = function(self, event, target, player, data)
    data.extra_data = data.extra_data or {}
    data.extra_data.extra_effect = data.extra_data.extra_effect or {}
    data.extra_data.extra_effect.ziqiao_tanfeng = function(room, effect, showCard, params)
      local shown = { showCard.id }
      local to = effect.to
      local rest = table.filter(to:getCardIds("h"), function(id) return id ~= showCard.id end)
      if #rest > 0 and SP.present(to) then
        local extraShown = room:askToCards(to, {
          min_num = 1,
          max_num = #rest,
          include_equip = false,
          pattern = tostring(Exppattern { id = rest }),
          skill_name = "ziqiao__skill_wei163_1",
          cancelable = true,
          prompt = "#ziqiao__skill_wei163_1-extra_show:" .. effect.from.id,
        })
        if extraShown and #extraShown > 0 then
          local legal = table.filter(extraShown, function(id)
            return table.contains(rest, id)
          end)
          if #legal > 0 then
            to:showCards(legal)
            for _, cid in ipairs(legal) do
              table.insertIfNeed(shown, cid)
            end
          end
        end
      end
      effect.extra_data.fire_attack_show = table.simpleClone(shown)
      data.use.extra_data.ziqiao_tanfeng_shown = data.use.extra_data.ziqiao_tanfeng_shown or {}
      data.use.extra_data.ziqiao_tanfeng_shown[to.id] = table.simpleClone(shown)
      local suits = {}
      for _, cid in ipairs(shown) do
        local suitStr = Fk:getCardById(cid):getSuitString()
        if suitStr ~= "nosuit" then
          table.insertIfNeed(suits, suitStr)
        end
      end
      params.pattern = #suits > 0 and (".|.|" .. table.concat(suits, ",")) or "false"
      params.prompt = "#fire_attack-discard:" .. to.id .. "::" .. table.concat(suits, ",")
      return params
    end
  end,
})

-- 夏侯尚〖探锋〗：结算完毕按是否造伤复原技能或限制目标本回合只能使用/打出此次展示的牌。
Selection.addNamedTrigger(skill, fk.CardUseFinished, names.ziqiao__skill_wei163_1, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.extra_data ~= nil
      and data.extra_data.ziqiao_tanfeng == true
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local user = room:getPlayerById(data.extra_data.ziqiao_tanfeng_user or player.id)
    local shownMap = data.extra_data.ziqiao_tanfeng_shown or {}
    local refreshed = false
    for _, to in ipairs(data.tos or {}) do
      if data.damageDealt and (data.damageDealt[to] or 0) > 0 then
        if user then
          room:addTableMarkIfNeed(user, SP.TANFENG_HIT_MARK, to.id)
        end
        refreshed = true
      elseif not to.dead then
        local shown = shownMap[to.id] or {}
        local limits = table.simpleClone(to:getTableMark(SP.TANFENG_LIMIT_MARK))
        table.insert(limits, { ids = table.simpleClone(shown) })
        room:setPlayerMark(to, SP.TANFENG_LIMIT_MARK, limits)
      end
    end
    if refreshed and user and not user.dead then
      user:setSkillUseHistory("ziqiao__skill_wei163_1", 0, Player.HistoryTurn)
    end
  end,
})

-- 严畯〖观潮〗：出牌阶段选定规律后，使用牌时摸一张牌。
Selection.addNamedTrigger(skill, fk.CardUsing, names.ziqiao__skill_wu052_1, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and player.phase == Player.Play and SP.present(player)
      and type(player:getMark(SP.GUANCHAO_MARK)) == "table"
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    player:drawCards(1, "ziqiao__skill_wu052_1")
  end,
})

-- 三个房间级禁牌效果（分别标注来源技能以便客户端手牌提示准确显示）：
-- 1. 夏侯尚〖探锋〗：本回合只能使用或打出此次展示的牌（空列表禁止一切使用/打出）。
local function tanfengProhibits(player, card)
  if player == nil or card == nil then return false end
  local limits = player:getTableMark(SP.TANFENG_LIMIT_MARK)
  if #limits == 0 then return false end
  local ids = Card:getIdList(card)
  for _, lim in ipairs(limits) do
    local allowed = type(lim) == "table" and lim.ids or {}
    if #allowed == 0 or #ids == 0 then return true end
    for _, cid in ipairs(ids) do
      if not table.contains(allowed, cid) then return true end
    end
  end
  return false
end

local function addSourceProhibit(sourceSkill, spec)
  skill:addEffect("prohibit", spec)
  local idx = #skill.effect_spec_list
  SP.PROHIBIT_SOURCES[string.format("#%s_%d_prohibit", skill.name, idx)] = sourceSkill
end

addSourceProhibit("ziqiao__skill_wei163_1", {
  prohibit_use = function(self, player, card)
    return tanfengProhibits(player, card)
  end,
  prohibit_response = function(self, player, card)
    return tanfengProhibits(player, card)
  end,
})

-- 2. 严畯〖观潮〗：出牌阶段须按严格递增或严格递减使用牌（无点数起手后本阶段禁再使用）。
addSourceProhibit("ziqiao__skill_wu052_1", {
  prohibit_use = function(self, player, card)
    if player == nil or card == nil or player.phase ~= Player.Play then return false end
    local state = player:getMark(SP.GUANCHAO_MARK)
    if type(state) ~= "table" or not state.dir then return false end
    if state.locked then return true end
    if state.last == nil then return false end
    if not card.number or card.number <= 0 then return true end
    if state.dir == "inc" then return card.number <= state.last end
    if state.dir == "dec" then return card.number >= state.last end
    return false
  end,
})

-- 3. 杨修〖鸡肋〗：本回合不能使用或打出指定类别的手牌（不限制弃置）。
local function jileiProhibits(player, card)
  if player == nil or card == nil then return false end
  local types = player:getTableMark(SP.JILEI_MARK)
  if #types == 0 then return false end
  if not table.contains(types, card:getTypeString()) then return false end
  local ids = card:isVirtual() and card.subcards or { card.id }
  if #ids == 0 then return false end
  local hand = player:getCardIds("h")
  for _, cid in ipairs(ids) do
    if not table.contains(hand, cid) then return false end
  end
  return true
end

addSourceProhibit("ziqiao__skill_wei042_2", {
  prohibit_use = function(self, player, card)
    return jileiProhibits(player, card)
  end,
  prohibit_response = function(self, player, card)
    return jileiProhibits(player, card)
  end,
})

-- 4. 陈到〖往烈〗：本出牌阶段不能再使用手牌（含以手牌为材料的转化牌，不含无手牌材料的虚拟牌）。
addSourceProhibit("ziqiao__skill_shu067_1", {
  prohibit_use = function(self, player, card)
    if player == nil or card == nil or player.phase ~= Player.Play then return false end
    if player:getMark(SP.WANGLIE_BAN_MARK) <= 0 then return false end
    local ids = card:isVirtual() and card.subcards or { card.id }
    if #ids == 0 then return false end
    local hand = player:getCardIds("h")
    for _, cid in ipairs(ids) do
      if table.contains(hand, cid) then return true end
    end
    return false
  end,
})

skill:addEffect(fk.Death, {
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
    SP.clearRunweiFromOwner(player.room, player)
  end,
})

skill:addEffect(fk.Damaged, {
  can_refresh = function(self, event, target, player, data)
    return target == player and data ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    SP.syncDaixing(room)
    local dmgEvent = room.logic:getCurrentEvent():findParent(GameEvent.Damage, true)
    local eventId = dmgEvent and dmgEvent.id or room.logic.current_event_id
    if (data.damage or 0) > 0 and eventId then
      room:setPlayerMark(target, SP.WAS_DAMAGED_TURN, 1)
      for _, p in ipairs(room:getPresentPlayers()) do
        if p:getMark("ziqiao_sp_ally_damaged-round") == 0 and H.compareKingdomWith(p, target) then
          room:setPlayerMark(p, "ziqiao_sp_ally_damaged-round", eventId)
        end
      end
    end
  end,
})

-- 郝昭〖冲轭〗：处于满足条件队列中的角色进入弃牌阶段前跳过该阶段。
Selection.addNamedTrigger(skill, fk.EventPhaseChanging, names.ziqiao__skill_wei067_2, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.phase == Player.Discard
      and not data.skipped and SP.present(player)
      and SP.chongeActiveFor(player.room, player)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data.skipped = true
  end,
})

-- 桥瑁〖盼义〗与诸葛瞻〖罪论〗：累计／记录实际指定过的目标。
skill:addEffect(fk.TargetSpecified, {
  can_refresh = function(self, event, target, player, data)
    return target == player and data ~= nil and data.to ~= nil
      and data.use ~= nil and data.use.extra_data ~= nil
      and (type(data.use.extra_data.ziqiao_panyi_counts) == "table"
        or type(data.use.extra_data.ziqiao_zuilun_targets) == "table")
  end,
  on_refresh = function(self, event, target, player, data)
    local counts = data.use.extra_data.ziqiao_panyi_counts
    if type(counts) == "table" then
      counts[data.to.id] = (counts[data.to.id] or 0) + 1
    end
    local zuilun = data.use.extra_data.ziqiao_zuilun_targets
    if type(zuilun) == "table" then
      zuilun[data.to.id] = true
    end
  end,
})

-- 全琮〖养名〗：【以逸待劳】对每个目标生效前记录其手牌数是否未超过手牌上限。
skill:addEffect(fk.BeforeCardEffect, {
  can_refresh = function(self, event, target, player, data)
    return data ~= nil and data.to == player and data.use ~= nil
      and data.use.extra_data ~= nil and data.use.extra_data.ziqiao_yangming == true
  end,
  on_refresh = function(self, event, target, player, data)
    data.extra_data = data.extra_data or {}
    data.extra_data.ziqiao_ym_under = (player:getHandcardNum() <= player:getMaxCards())
  end,
})

-- 全琮〖养名〗：目标角色因【以逸待劳】摸牌后从未超上限变成超过上限，立即结束此牌结算和此阶段。
Selection.addNamedTrigger(skill, fk.AfterCardsMove, names.ziqiao__skill_wu035_1, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if player == nil or not SP.present(player) or type(data) ~= "table" then return false end
    local room = player.room
    local effEvt = room.logic:getCurrentEvent():findParent(GameEvent.CardEffect, true)
    if not effEvt or not effEvt.data or effEvt.data.to ~= player then return false end
    local use = effEvt.data.use
    if not (use and use.extra_data and use.extra_data.ziqiao_yangming == true) then return false end
    if not (effEvt.data.extra_data and effEvt.data.extra_data.ziqiao_ym_under == true) then return false end
    if effEvt.data.extra_data.ziqiao_ym_done then return false end
    local drew = false
    for _, move in ipairs(data) do
      if move.to == player and move.toArea == Card.PlayerHand and move.moveReason == fk.ReasonDraw then
        drew = true
        break
      end
    end
    return drew and player:getHandcardNum() > player:getMaxCards()
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local effEvt = room.logic:getCurrentEvent():findParent(GameEvent.CardEffect, true)
    if effEvt and effEvt.data and effEvt.data.extra_data then
      effEvt.data.extra_data.ziqiao_ym_done = true
    end
    local phaseEvt = room.logic:getCurrentEvent():findParent(GameEvent.Phase, true)
    if phaseEvt and phaseEvt.data then
      phaseEvt.data.phase_end = true
    end
    local useEvt = room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
    if useEvt then
      useEvt:shutdown()
    end
  end,
})

-- 毌丘俭〖鸿举〗：在 BeforeCardUseEffect 按选定顺序重排结算次序（不被 onAim 的 sortByAction 覆盖）。
skill:addEffect(fk.BeforeCardUseEffect, {
  is_delay_effect = true,
  can_refresh = function(self, event, target, player, data)
    local order = data and data.extra_data and data.extra_data.ziqiao_hongju_order
    return type(order) == "table" and #order > 0 and not data.extra_data.ziqiao_hongju_ordered
  end,
  on_refresh = function(self, event, target, player, data)
    data.extra_data.ziqiao_hongju_ordered = true
    local order = data.extra_data.ziqiao_hongju_order
    local room = data.from and data.from.room
    if not room then return end
    local ordered, subTos, usedIdx = {}, {}, {}
    for _, pid in ipairs(order) do
      for idx, p in ipairs(data.tos or {}) do
        if not usedIdx[idx] and p.id == pid then
          usedIdx[idx] = true
          table.insert(ordered, p)
          table.insert(subTos, (data.subTos and data.subTos[idx]) or {})
          break
        end
      end
    end
    for idx, p in ipairs(data.tos or {}) do
      if not usedIdx[idx] then
        table.insert(ordered, p)
        table.insert(subTos, (data.subTos and data.subTos[idx]) or {})
      end
    end
    data.tos = ordered
    data.subTos = subTos
  end,
})

-- 毌丘俭〖鸿举〗：此【杀】被目标抵消后，可令其本回合移出游戏。
Selection.addNamedTrigger(skill, fk.CardEffectCancelledOut, names.ziqiao__skill_wei068_2, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if not SP.present(player) or data == nil or data.to == nil or not SP.present(data.to) then
      return false
    end
    local use = data.use
    return use ~= nil and use.extra_data ~= nil
      and use.extra_data.ziqiao_hongju_user == player.id
      and data.card ~= nil and data.card.trueName == "slash"
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = "ziqiao__skill_wei068_2",
      prompt = "#ziqiao__skill_wei068_2-remove:" .. data.to.id,
    })
  end,
  on_use = function(self, event, target, player, data)
    SP.removePlayerThisTurn(player.room, data.to)
  end,
})

-- 傅燮〖壮节〗：自身明置阵亡时兜底改写击杀奖惩（防止已离场受害者未被普通触发遍历）。
Selection.addNamedTrigger(skill, fk.Death, names.ziqiao__skill_han050_2, {
  priority = 90,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if data == nil or data.killer == nil or (data.extra_data and data.extra_data.ziqiao_zhuangjie_done) then
      return false
    end
    local room = player.room
    if player ~= room.alive_players[1] then return false end
    if target == nil or target.kingdom == "unknown" then return false end
    return target:hasShownSkill("ziqiao__skill_han050_2", false, true)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    data.extra_data = data.extra_data or {}
    data.extra_data.ignorePunishment = true
    data.extra_data.ziqiao_zhuangjie_done = true
    local killer = data.killer
    if killer and not killer.dead and not killer:isRemoved()
      and SharedDiscard.discardableCount(killer, { include_equip = false, skill_name = "ziqiao__skill_han050_2" }) > 0 then
      room:askToDiscard(killer, {
        min_num = 1,
        max_num = 1,
        include_equip = false,
        discard_mode = "effect",
        skill_name = "ziqiao__skill_han050_2",
        cancelable = false,
        prompt = "#ziqiao__skill_han050_2-discard",
      })
    end
  end,
})

return skill
