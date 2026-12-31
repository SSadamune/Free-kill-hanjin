-- SP 分包共享辅助：首次明置登记、在场查询、装备副类别计数与回合失牌计数。
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local RemovedTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local Ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"

local _H, _PublicState, _VirtualEquip, _Ascension, _CardSkills, _Versions, _Modes
local function heg()
  if not _H then _H = require "packages.hegemony.util" end
  return _H
end
local function publicState()
  if not _PublicState then _PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state" end
  return _PublicState
end
local function virtualEquip()
  if not _VirtualEquip then _VirtualEquip = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.virtual_equipment" end
  return _VirtualEquip
end
local function ascension()
  if not _Ascension then _Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension" end
  return _Ascension
end
local function cardSkills()
  if not _CardSkills then _CardSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills" end
  return _CardSkills
end
local function versions()
  if not _Versions then _Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions" end
  return _Versions
end
local function modes()
  if not _Modes then _Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes" end
  return _Modes
end

local M = {}

M.LOST_COUNT_MARK = "ziqiao_sp_lost_count-turn"
M.YAJUN_MARK = "ziqiao_sp_yajun-turn"
M.QIANYA_MARK = "ziqiao_sp_qianya"
M.DAIXING_SOURCE = "#ziqiao_sp_daixing_source"
M.YUEPING_NEXT_TAG = "ziqiao_sp_yueping_next_round"
M.GE_PILE = "ziqiao_sp_ge"
M.GE_SUITS_MARK = "ziqiao_sp_ge_suits"
M.ZE_PILE = "ziqiao_sp_ze"
M.YINBING_PROTECTED = "ziqiao_sp_yinbing_protected"
M.YINBING_TARGETS = "ziqiao_sp_yinbing_targets"
M.SUXING_BONUS_MARK = "ziqiao_sp_suxing_bonus"
M.SUXING_ATTACHED = "ziqiao__suxing_other&"
M.DIE_PILE = "$ziqiao_sp_die"
M.QIMEI_PARTNER = "ziqiao_sp_qimei_partner"
M.QIMEI_OWNER = "ziqiao_sp_qimei_owner"
M.QIMEI_HAND_DONE = "ziqiao_sp_qimei_hand-turn"
M.QIMEI_HP_DONE = "ziqiao_sp_qimei_hp-turn"
M.KUAIJIAN_MARK = "ziqiao_sp_kuaijian-phase"
M.QINKE_MARK = "ziqiao_sp_qinke-turn"
M.ZHUKOU_DONE = "ziqiao_sp_zhukou_done-turn"
M.ZHUKOU_DRAW = "ziqiao_sp_zhukou_draw-turn"
M.XINGHUO_MARK = "ziqiao_sp_xinghuo"
M.TONGXING_MARK = "ziqiao_sp_tongxing"
M.MIBEI_CARD_MARK = "@@ziqiao_sp_mibei-inhand-turn"
M.MIBEI_IDS_MARK = "ziqiao_sp_mibei_cards-turn"
M.TIAN_PILE = "ziqiao_sp_tian"
M.GONGFEN_MARK = "ziqiao_sp_gongfen"
M.ZXC_SLASH_SPENT = "ziqiao_sp_zxc_slash_spent-turn"
M.ZXC_SLASH_REFUND = "ziqiao_sp_zxc_slash_refund-phase"
M.TARGETED_IDS = "ziqiao_sp_targeted_ids-turn"
M.XIANGBEI_MARK = "ziqiao_sp_xiangbei"
M.TANFENG_HIT_MARK = "ziqiao_sp_tanfeng_hit-turn"
M.TANFENG_LIMIT_MARK = "ziqiao_sp_tanfeng_limit-turn"
M.GUANCHAO_MARK = "ziqiao_sp_guanchao-phase"
M.JILEI_MARK = "ziqiao_sp_jilei-turn"
M.TURN_USE_COUNT = "ziqiao_sp_turn_use_count-turn"
M.WANGLIE_BAN_MARK = "ziqiao_sp_wanglie_ban-phase"
M.XIONGLING_MARK = "ziqiao_sp_xiongling"
M.MANJIA_GRANTS = "ziqiao_sp_manjia_grants"
M.ANGUO_GRANTS = "ziqiao_sp_anguo_grants"
M.ANGUO_STATE = "ziqiao_sp_anguo_state"
M.EQUIPPED_THIS_TURN = "ziqiao_sp_equipped_ids-turn"
M.GUISHU_LAST = "ziqiao_sp_guishu_last-turn"
M.MINZE_TWICE = "ziqiao_sp_minze_twice-phase"
M.JIEBING_ATTACHED = "ziqiao__jiebing_other&"
M.DISCARD_TYPES_MARK = "ziqiao_sp_discard_types-turn"
M.WAS_TARGETED_TURN = "ziqiao_sp_was_targeted-turn"
M.WAS_DAMAGED_TURN = "ziqiao_sp_was_damaged-turn"
M.QINGJIE_TARGET = "ziqiao_sp_qingjie_target-phase"
M.CHONGE_MARK = "ziqiao_sp_chonge"
M.LIANTUN_MARK = "ziqiao_sp_liantun"
M.SHUAIRAN_SIZE = "ziqiao_sp_shuairan_size"
M.LANQIE_PILE = "ziqiao_sp_lanqie"
M.LANQIE_INVALID = "ziqiao_sp_lanqie_invalid-round"
M.RUNWEI_OWNERS = "ziqiao_sp_runwei_owners"
M.RUNWEI_SLASH_ATTACHED = "ziqiao__runwei_other&"
M.RUNWEI_MARK_ATTACHED = "ziqiao__runwei_mark&"
M.XIACE_MINUS_MARK = "ziqiao_sp_xiace_minus-turn"
M.JUETU_BR_KEY = "ziqiao_sp_juetu_battle_royal"
M.HEG_MARKS = { "yinyangfish", "companion", "vanguard", "wild", Dianhou.kind }
M.PROHIBIT_SOURCES = {}
M.LIMENG_COST = {
  skill_name = "ziqiao__skill_jin058_2", discard_mode = "cost", include_equip = true,
  pattern = ".|.|.|.|.|trick,equip", min_num = 1, max_num = 1,
}

function M.present(player)
  return RemovedTargets.isPresent(player)
end

--- 同步全房间的崔琰〖代行〗动态〖奸雄〗授技。
function M.syncDaixing(room)
  if room == nil or room:getTag("ziqiao_sp_syncing_daixing") then return end
  local jianxiong = Fk.skills["ziqiao__skill_wei001_1"]
  local source = Fk.skills[M.DAIXING_SOURCE]
  if not jianxiong or not source then return end
  local active = false
  for _, p in ipairs(room.players) do
    if p:hasShownSkill("ziqiao__skill_wei021a_2", true) or p.derivative_skills[source] ~= nil then
      active = true
      break
    end
  end
  if not active then return end
  local Ascension = ascension()
  local CardSkills = cardSkills()
  room:setTag("ziqiao_sp_syncing_daixing", true)
  local ok, err = pcall(function()
    local desired = {}
    for _, player in ipairs(room.alive_players) do
      if M.present(player) and player:hasShownSkill("ziqiao__skill_wei021a_2") then
        local lord = player.kingdom ~= "unknown" and player.kingdom ~= "wild"
          and Ascension.lord_player(room, player.kingdom) or nil
        local holder = lord and M.present(lord) and lord or player
        desired[holder] = desired[holder] or {}
        table.insert(desired[holder], player.id)
      end
    end
    for _, player in ipairs(room.players) do
      local list = player.derivative_skills[source]
      local hasGrant = list ~= nil and table.contains(list, jianxiong)
      local want = desired[player] and not player.dead
      if want and not hasGrant then
        if player:hasSkill("ziqiao__skill_wei001_1", true, true) then
          player:addSkill(jianxiong, source)
        else
          room:handleAddLoseSkills(player, "ziqiao__skill_wei001_1", source, false, true)
        end
      elseif hasGrant and not want then
        CardSkills.detachSource(room, player, "ziqiao__skill_wei001_1", source, true)
      end
      if want then
        require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.derived_skills").record(
          player, jianxiong.name, source.name, "ziqiao__skill_wei021a_2", desired[player])
      end
    end
  end)
  room:setTag("ziqiao_sp_syncing_daixing", nil)
  if not ok then error(err, 0) end
end

--- 同步刘曦的“戈”花色标记、全队「夙兴 +X」公开标记及同势力附着技。
function M.syncLiuxi(room)
  if room == nil or room:getTag("ziqiao_sp_syncing_liuxi") then return end
  local active = false
  for _, p in ipairs(room.players) do
    if p:hasShownSkill("ziqiao__skill_han088_2", true)
      or #p:getPile(M.GE_PILE) > 0
      or p:getMark(M.GE_SUITS_MARK) ~= 0
      or p:getMark(M.SUXING_BONUS_MARK) ~= 0
      or p:hasSkill(M.SUXING_ATTACHED, true, true) then
      active = true
      break
    end
  end
  if not active then return end
  local H = heg()
  local PublicState = publicState()
  room:setTag("ziqiao_sp_syncing_liuxi", true)
  local ok, err = pcall(function()
    local providers = {}
    for _, p in ipairs(room.players) do
      local ge = p:getPile(M.GE_PILE)
      if #ge > 0 and M.present(p) then
        local suits = {}
        for _, cid in ipairs(ge) do
          local card = Fk:getCardById(cid, true)
          if card and card.suit ~= Card.NoSuit then
            table.insertIfNeed(suits, card.suit)
          end
        end
        PublicState.setPlayerMark(room, p, M.GE_SUITS_MARK, { count = #ge, suits = suits })
      elseif p:getMark(M.GE_SUITS_MARK) ~= 0 then
        PublicState.setPlayerMark(room, p, M.GE_SUITS_MARK, 0)
      end
      if M.present(p) and p:hasShownSkill("ziqiao__skill_han088_2") then
        table.insert(providers, p)
      end
    end
    for _, p in ipairs(room.players) do
      local bonus = 0
      local hasOtherProvider = false
      if M.present(p) then
        for _, owner in ipairs(providers) do
          if H.compareKingdomWith(owner, p) then
            local n = #owner:getPile(M.GE_PILE)
            bonus = bonus + n
            if owner ~= p and n > 0 then
              hasOtherProvider = true
            end
          end
        end
      end
      if bonus ~= 0 or p:getMark(M.SUXING_BONUS_MARK) ~= 0 then
        PublicState.setPlayerMark(room, p, M.SUXING_BONUS_MARK, bonus)
      end
      local attached = p:hasSkill(M.SUXING_ATTACHED, true, true)
      if hasOtherProvider and not attached then
        room:handleAddLoseSkills(p, M.SUXING_ATTACHED, nil, false, true)
      elseif attached and not hasOtherProvider then
        room:handleAddLoseSkills(p, "-" .. M.SUXING_ATTACHED, nil, false, true)
      end
    end
  end)
  room:setTag("ziqiao_sp_syncing_liuxi", nil)
  if not ok then error(err, 0) end
end

--- 同步祖茂〖引兵〗的双向公开保护状态（被保护者与持“帻”者均显示）。
function M.syncYinbing(room)
  if room == nil or room:getTag("ziqiao_sp_syncing_yinbing") then return end
  local active = false
  for _, p in ipairs(room.players) do
    if #p:getPile(M.ZE_PILE) > 0
      or p:getMark(M.YINBING_PROTECTED) ~= 0
      or p:getMark(M.YINBING_TARGETS) ~= 0 then
      active = true
      break
    end
  end
  if not active then return end
  local Markers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"
  local PublicState = publicState()
  room:setTag("ziqiao_sp_syncing_yinbing", true)
  local ok, err = pcall(function()
    local protectedBy, protecting = {}, {}
    for _, p in ipairs(room.players) do
      protectedBy[p.id] = {}
      protecting[p.id] = {}
    end
    local holders = table.simpleClone(room.players)
    table.sort(holders, function(a, b) return a.seat < b.seat end)
    for _, holder in ipairs(holders) do
      if M.present(holder) then
        local counts = {}
        for _, cid in ipairs(holder:getPile(M.ZE_PILE)) do
          local source = Markers.sourceOf(room, cid)
          local targetId = source and source.protectedPlayer
          local target = targetId and room:getPlayerById(targetId)
          if target and M.present(target) then
            counts[target.id] = (counts[target.id] or 0) + 1
          end
        end
        local targets = {}
        for tid in pairs(counts) do
          table.insert(targets, room:getPlayerById(tid))
        end
        table.sort(targets, function(a, b) return a.seat < b.seat end)
        for _, target in ipairs(targets) do
          local n = counts[target.id]
          table.insert(protectedBy[target.id], { holder = holder.id, count = n })
          if target.id ~= holder.id then
            table.insert(protecting[holder.id], { target = target.id, count = n })
          end
        end
      end
    end
    for _, p in ipairs(room.players) do
      local pList = protectedBy[p.id]
      local tList = protecting[p.id]
      PublicState.setPlayerMark(room, p, M.YINBING_PROTECTED, #pList > 0 and pList or 0)
      PublicState.setPlayerMark(room, p, M.YINBING_TARGETS, #tList > 0 and tList or 0)
    end
  end)
  room:setTag("ziqiao_sp_syncing_yinbing", nil)
  if not ok then error(err, 0) end
end

--- 返回该角色通过刘曦〖夙兴〗可用的所有“戈”牌 ID（支持本人和同势力角色）。
function M.suxingGeCards(room, player)
  if room == nil or player == nil or not M.present(player) then return {} end
  local H = heg()
  local ids = {}
  for _, owner in ipairs(room.players) do
    if owner:hasShownSkill("ziqiao__skill_han088_2") and M.present(owner) and H.compareKingdomWith(owner, player) then
      for _, cid in ipairs(owner:getPile(M.GE_PILE)) do
        table.insertIfNeed(ids, cid)
      end
    end
  end
  return ids
end

--- 返回角色在其所在队列内按逆时针座次（行动顺序 getNextAlive）最近的另一名队列成员。
function M.nextInFormation(owner, actor)
  local others = heg().getFormationRelation(owner)
  if #others == 0 then return nil end
  local members = table.simpleClone(others)
  table.insert(members, owner)
  local cur = actor:getNextAlive(false)
  while cur ~= nil and cur ~= actor do
    if table.contains(members, cur) then
      return cur
    end
    cur = cur:getNextAlive(false)
  end
  return nil
end

--- 返回〖共愤〗的判定与公开的体力、人数统计。
function M.gongfenConditionMet(room, owner)
  if room == nil or owner == nil or not M.present(owner) then return false end
  if owner.kingdom == "unknown" then return false end
  local H = heg()
  local lost, count = 0, 0
  for _, p in ipairs(room.players) do
    if M.present(p) and H.compareKingdomWith(owner, p) then
      count = count + 1
      lost = lost + math.max(0, (p.maxHp or 0) - (p.hp or 0))
    end
  end
  return count > 0 and lost > count, lost, count
end

--- 检查某名角色是否因同势力明置且有效的关银屏〖共愤〗而满足残躯。
function M.gongfenActiveFor(room, player)
  if room == nil or player == nil or not M.present(player) or player.kingdom == "unknown" then
    return false
  end
  local H = heg()
  local sk = Fk.skills["ziqiao__skill_shu039_2"]
  for _, owner in ipairs(room.players) do
    if owner:hasShownSkill("ziqiao__skill_shu039_2") and M.present(owner)
      and (sk == nil or sk:isEffectable(owner))
      and H.compareKingdomWith(owner, player)
      and M.gongfenConditionMet(room, owner) then
      return true
    end
  end
  return false
end

--- 同步所有关银屏身上的「共愤」公开状态标记。
function M.syncGongfen(room)
  if room == nil or room:getTag("ziqiao_sp_syncing_gongfen") then return end
  local activeAny = false
  for _, p in ipairs(room.players) do
    if p:hasShownSkill("ziqiao__skill_shu039_2", true) or p:getMark(M.GONGFEN_MARK) ~= 0 then
      activeAny = true
      break
    end
  end
  if not activeAny then return end
  local PublicState = publicState()
  local sk = Fk.skills["ziqiao__skill_shu039_2"]
  room:setTag("ziqiao_sp_syncing_gongfen", true)
  local ok, err = pcall(function()
    for _, p in ipairs(room.players) do
      local active = M.present(p)
        and p:hasShownSkill("ziqiao__skill_shu039_2")
        and (sk == nil or sk:isEffectable(p))
        and M.gongfenConditionMet(room, p)
      local desired = active and 1 or 0
      if p:getMark(M.GONGFEN_MARK) ~= desired then
        PublicState.setPlayerMark(room, p, M.GONGFEN_MARK, desired)
      end
    end
  end)
  room:setTag("ziqiao_sp_syncing_gongfen", nil)
  if not ok then error(err, 0) end
end

--- 计算角色当前通过朱治〖安国〗获得的视为装备牌、出杀次数加值与手牌上限加值。
--- raw 为 true 时仅检查明置（含临时失效，用于保留技能骨架）；为 false 时检查实际生效。
function M.anguoEffectsFor(room, player, raw, visit)
  local cards, slashBonus, handBonus = {}, 0, 0
  if room == nil or player == nil or player.kingdom == "unknown" or not M.present(player) then
    return cards, slashBonus, handBonus
  end
  local H = heg()
  local sk = Fk.skills["ziqiao__skill_wu037_1"]
  local hasWeapon, hasArmor, seenCardIds
  for _, owner in ipairs(room.players) do
    if owner:hasShownSkill("ziqiao__skill_wu037_1", raw) and M.present(owner)
      and (raw or sk == nil or sk:isEffectable(owner))
      and H.compareKingdomWith(owner, player) then
      if hasWeapon == nil then
        hasWeapon = #player:getEquipments(Card.SubtypeWeapon) > 0
        hasArmor = #player:getEquipments(Card.SubtypeArmor) > 0
        seenCardIds = {}
      end
      if hasWeapon then
        slashBonus = slashBonus + 1
      else
        for _, cid in ipairs(owner:getEquipments(Card.SubtypeWeapon)) do
          if not seenCardIds[cid] then
            seenCardIds[cid] = true
            local card = owner:getVirtualEquip(cid) or Fk:getCardById(cid)
            if card then
              table.insert(cards, card)
              if visit then visit(card, owner) end
            end
          end
        end
      end
      if hasArmor then
        handBonus = handBonus + 2
      else
        for _, cid in ipairs(owner:getEquipments(Card.SubtypeArmor)) do
          if not seenCardIds[cid] then
            seenCardIds[cid] = true
            local card = owner:getVirtualEquip(cid) or Fk:getCardById(cid)
            if card then
              table.insert(cards, card)
              if visit then visit(card, owner) end
            end
          end
        end
      end
    end
  end
  return cards, slashBonus, handBonus
end

--- 同步兀突骨〖蛮甲〗与朱治〖安国〗的视为装备技能及公开状态标记。
function M.syncVirtualEquips(room)
  if room == nil or room:getTag("ziqiao_sp_syncing_vequip") then return end
  local active = false
  for _, p in ipairs(room.players) do
    if p:hasShownSkill("ziqiao__skill_qun047_1", true)
      or p:hasShownSkill("ziqiao__skill_wu037_1", true)
      or p:getMark(M.MANJIA_GRANTS) ~= 0
      or p:getMark(M.ANGUO_GRANTS) ~= 0
      or p:getMark(M.ANGUO_STATE) ~= 0 then
      active = true
      break
    end
  end
  if not active then return end
  local PublicState = publicState()
  local VirtualEquip = virtualEquip()
  room:setTag("ziqiao_sp_syncing_vequip", true)
  local ok, err = pcall(function()
    local physicalAll = function(who) return who:getCardIds("e") end
    for _, p in ipairs(room.players) do
      local manjiaSkills = {}
      if M.present(p) and p:hasShownSkill("ziqiao__skill_qun047_1", true)
        and #p:getEquipments(Card.SubtypeArmor) == 0 then
        manjiaSkills = { "ziqiao__vine_skill" }
      end
      local anguoCardsRaw = M.anguoEffectsFor(room, p, true)
      local anguoSkills = VirtualEquip.skillNames(anguoCardsRaw, p)
      VirtualEquip.syncSkills(p, "ziqiao__skill_qun047_1", M.MANJIA_GRANTS, manjiaSkills, physicalAll)
      VirtualEquip.syncSkills(p, "ziqiao__skill_wu037_1", M.ANGUO_GRANTS, anguoSkills, physicalAll)
      -- 两项视为装备若曾共享同名技能，撤回一方后再次核对另一方，避免误删。
      VirtualEquip.syncSkills(p, "ziqiao__skill_qun047_1", M.MANJIA_GRANTS, manjiaSkills, physicalAll)

      local anguoCardsEff, slashBonus, handBonus = M.anguoEffectsFor(room, p, false)
      local equipNames = {}
      for _, card in ipairs(anguoCardsEff) do
        table.insertIfNeed(equipNames, card.name)
      end
      if slashBonus > 0 or handBonus > 0 or #equipNames > 0 then
        PublicState.setPlayerMark(room, p, M.ANGUO_STATE, {
          slash = slashBonus,
          maxcards = handBonus,
          equips = equipNames,
        })
      elseif p:getMark(M.ANGUO_STATE) ~= 0 then
        PublicState.setPlayerMark(room, p, M.ANGUO_STATE, 0)
      end
    end
  end)
  room:setTag("ziqiao_sp_syncing_vequip", nil)
  if not ok then error(err, 0) end
end

--- 检查角色是否有同势力其他已明置且有效的骆俊〖皆兵〗提供者。
function M.hasOtherJiebingProvider(room, player)
  if room == nil or player == nil or player.kingdom == "unknown" or not M.present(player) then
    return false
  end
  local H = heg()
  local sk = Fk.skills["ziqiao__skill_han016b_2"]
  for _, owner in ipairs(room.players) do
    if owner ~= player and owner:hasShownSkill("ziqiao__skill_han016b_2") and M.present(owner)
      and (sk == nil or sk:isEffectable(owner))
      and H.compareKingdomWith(owner, player) then
      return true
    end
  end
  return false
end

--- 同步骆俊〖皆兵〗同势力附着技（自身已有明置〖皆兵〗时不重复挂载）。
function M.syncJiebing(room)
  if room == nil or room:getTag("ziqiao_sp_syncing_jiebing") then return end
  local active = false
  for _, p in ipairs(room.players) do
    if p:hasShownSkill("ziqiao__skill_han016b_2", true) or p:hasSkill(M.JIEBING_ATTACHED, true, true) then
      active = true
      break
    end
  end
  if not active then return end
  room:setTag("ziqiao_sp_syncing_jiebing", true)
  local ok, err = pcall(function()
    for _, p in ipairs(room.players) do
      local want = M.present(p)
        and not p:hasShownSkill("ziqiao__skill_han016b_2")
        and M.hasOtherJiebingProvider(room, p)
      local attached = p:hasSkill(M.JIEBING_ATTACHED, true, true)
      if want and not attached then
        room:handleAddLoseSkills(p, M.JIEBING_ATTACHED, nil, false, true)
      elseif attached and not want then
        room:handleAddLoseSkills(p, "-" .. M.JIEBING_ATTACHED, nil, false, true)
      end
    end
  end)
  room:setTag("ziqiao_sp_syncing_jiebing", nil)
  if not ok then error(err, 0) end
end

--- 返回本回合置入弃牌堆的牌类别数（基本/锦囊/装备）。
function M.discardTypesCount(room)
  if room == nil or room.current == nil then return 0 end
  return #room.current:getTableMark(M.DISCARD_TYPES_MARK)
end

--- 检查角色的攻击范围是否已包含所有在场的其他势力角色（含未确定势力角色）。
function M.coversAllOtherFactions(room, player)
  if room == nil or player == nil or not M.present(player) then return false end
  local H = require "packages.hegemony.util"
  for _, other in ipairs(room:getPresentPlayers()) do
    if other ~= player and not H.compareKingdomWith(player, other) then
      if not player:inMyAttackRange(other) then
        return false
      end
    end
  end
  return true
end

--- 统计角色装备区实体牌覆盖的不同副类别数（双副类别坐骑同时计进攻、防御坐骑）。
function M.equipSubtypeCount(player)
  if player == nil then return 0 end
  local ziqiaoCards = Fk.packages.ziqiao_cards and Fk.packages.ziqiao_cards.ziqiao_cards
  local seen, count = {}, 0
  for _, id in ipairs(player:getCardIds(Player.Equip)) do
    local card = player:getVirtualEquip(id) or Fk:getCardById(id)
    if card then
      if ziqiaoCards and ziqiaoCards.isDualMount(card) then
        for _, subtype in ipairs({ Card.SubtypeOffensiveRide, Card.SubtypeDefensiveRide }) do
          if not seen[subtype] then
            seen[subtype] = true
            count = count + 1
          end
        end
      elseif card.sub_type and not seen[card.sub_type] then
        seen[card.sub_type] = true
        count = count + 1
      end
    end
  end
  return count
end

function M.isGujun(room, player)
  return Adaptation.conditionSatisfied(room, player, "gujun")
end

--- 检查场上是否存在存活、未移出、已明置且有效且当前为小势力的桥瑁〖连屯〗持有者。
function M.hasSmallLiantunHolder(room)
  if room == nil then return false end
  local H = heg()
  local sk = Fk.skills["ziqiao__skill_han070_2"]
  for _, p in ipairs(room.players) do
    if p:hasShownSkill("ziqiao__skill_han070_2") and M.present(p)
      and (sk == nil or sk:isEffectable(p))
      and H.isSmallKingdomPlayer(p) then
      return true
    end
  end
  return false
end

--- 阵法专用同势力判定：仅在队列与围攻关系中生效，不改写 H.compareKingdomWith。
function M.sameKingdomInArray(room, a, b)
  if a == nil or b == nil then return false end
  local H = require "packages.hegemony.util"
  if H.compareKingdomWith(a, b) then return true end
  if a == b or not M.present(a) or not M.present(b) then return false end
  if a.kingdom == "unknown" or b.kingdom == "unknown" then return false end
  if not M.hasSmallLiantunHolder(room) then return false end
  return H.isSmallKingdomPlayer(a) and H.isSmallKingdomPlayer(b)
end

local arrayRulesInstalled = false

--- 安装桥瑁〖连屯〗的汉晋阵法队列/围攻适配（服务端与客户端两端幂等安装）。
function M.installArrayRules()
  if arrayRulesInstalled then return end
  arrayRulesInstalled = true
  local H = require "packages.hegemony.util"
  local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"

  local origFormation = H.getFormationRelation
  local origSiege = H.inSiegeRelation

  H.getFormationRelation = function(player)
    local room = Fk:currentRoom()
    if player == nil or room == nil or not Modes.inRoom(room) then
      return origFormation(player)
    end
    if not M.hasSmallLiantunHolder(room) then
      return origFormation(player)
    end
    if player:isRemoved() or player.dead or player.kingdom == "unknown" then return {} end
    local players = {}
    local p = player
    while true do
      p = p:getNextAlive(false)
      if p == nil or p == player then break end
      if M.sameKingdomInArray(room, p, player) then
        table.insertIfNeed(players, p)
      else
        break
      end
    end
    p = player
    while true do
      p = p:getLastAlive(false)
      if p == nil or p == player then break end
      if M.sameKingdomInArray(room, p, player) then
        table.insertIfNeed(players, p)
      else
        break
      end
    end
    return players
  end

  H.inSiegeRelation = function(player, target, victim)
    local room = Fk:currentRoom()
    if room == nil or not Modes.inRoom(room) or not M.hasSmallLiantunHolder(room) then
      return origSiege(player, target, victim)
    end
    if player == nil or target == nil or victim == nil then return false end
    if player:isRemoved() or target:isRemoved() or victim:isRemoved() then return false end
    if player.dead or target.dead or victim.dead or victim.kingdom == "unknown" then return false end
    if M.sameKingdomInArray(room, player, victim)
      or not M.sameKingdomInArray(room, player, target) then
      return false
    end
    if player == target then
      local nxt = player:getNextAlive(false)
      local nxt2 = player:getNextAlive(false, 2)
      local lst = player:getLastAlive(false)
      local lst2 = player:getLastAlive(false, 2)
      return (nxt == victim and nxt2 ~= nil and nxt2 ~= player and M.sameKingdomInArray(room, nxt2, player))
        or (lst == victim and lst2 ~= nil and lst2 ~= player and M.sameKingdomInArray(room, lst2, player))
    else
      return (player:getNextAlive(false) == victim and victim:getNextAlive(false) == target)
        or (victim:getNextAlive(false) == player and target:getNextAlive(false) == victim)
    end
  end
end

--- 计算角色当前所在阵法（队列与围攻并集）的角色数，至少为 1。
function M.liantunArraySize(room, player)
  if room == nil or player == nil or not M.present(player) or player.kingdom == "unknown" then
    return 1
  end
  local H = require "packages.hegemony.util"
  local members = {}
  local function add(p)
    if p and M.present(p) then
      members[p.id] = true
    end
  end
  local formation = H.getFormationRelation(player)
  if #formation > 0 then
    add(player)
    for _, p in ipairs(formation) do add(p) end
  end
  local nxt = player:getNextAlive(false)
  local lst = player:getLastAlive(false)
  if nxt and lst and nxt ~= player and lst ~= player and nxt ~= lst then
    -- 桥瑁为被围攻角色
    if H.inSiegeRelation(lst, nxt, player) then
      add(lst); add(player); add(nxt)
    end
    -- 桥瑁为顺时针/逆时针一侧的围攻角色
    local nxt2 = nxt:getNextAlive(false)
    if nxt2 and nxt2 ~= player and nxt2 ~= nxt and H.inSiegeRelation(player, nxt2, nxt) then
      add(player); add(nxt); add(nxt2)
    end
    local lst2 = lst:getLastAlive(false)
    if lst2 and lst2 ~= player and lst2 ~= lst and H.inSiegeRelation(lst2, player, lst) then
      add(lst2); add(player); add(lst)
    end
  end
  local count = 0
  for _ in pairs(members) do count = count + 1 end
  return math.max(1, count)
end

--- 计算角色因场上小势力桥瑁〖连屯〗获得的攻击范围加值。
function M.liantunAttackRangeBonus(room, player)
  if room == nil or player == nil or player.kingdom == "unknown" or not M.present(player) then return 0 end
  local sk = Fk.skills["ziqiao__skill_han070_2"]
  local H
  local bonus = 0
  for _, owner in ipairs(room.players) do
    if PublicSkills.isShown(owner, "ziqiao__skill_han070_2") and M.present(owner)
      and (sk == nil or sk:isEffectable(owner)) then
      if not H then
        H = heg()
        if not H.isSmallKingdomPlayer(player) then return 0 end
      end
      if H.isSmallKingdomPlayer(owner) then
        bonus = bonus + M.liantunArraySize(room, owner)
      end
    end
  end
  return bonus
end

--- 同步桥瑁〖连屯〗的公开状态标记（桥瑁本人始终显示，桥瑁为小势力时所有小势力角色均显示）。
function M.syncLiantun(room)
  if room == nil or room:getTag("ziqiao_sp_syncing_liantun") then return end
  local active = false
  for _, p in ipairs(room.players) do
    if p:hasShownSkill("ziqiao__skill_han070_2", true) or p:getMark(M.LIANTUN_MARK) ~= 0 then
      active = true
      break
    end
  end
  if not active then return end
  local H = heg()
  local PublicState = publicState()
  local sk = Fk.skills["ziqiao__skill_han070_2"]
  room:setTag("ziqiao_sp_syncing_liantun", true)
  local ok, err = pcall(function()
    local smallTotal = 0
    local holderBonus = {}
    for _, owner in ipairs(room.players) do
      if M.present(owner) and owner:hasShownSkill("ziqiao__skill_han070_2") and (sk == nil or sk:isEffectable(owner)) then
        local x = M.liantunArraySize(room, owner)
        holderBonus[owner.id] = x
        if H.isSmallKingdomPlayer(owner) then
          smallTotal = smallTotal + x
        end
      end
    end
    for _, p in ipairs(room.players) do
      local val = 0
      if M.present(p) then
        local ownHand = holderBonus[p.id] or 0
        local atk = H.isSmallKingdomPlayer(p) and smallTotal or 0
        if atk > 0 or ownHand > 0 then
          val = { hand = ownHand, atk = atk, display = atk > 0 and atk or ownHand }
        end
      end
      if val ~= 0 or p:getMark(M.LIANTUN_MARK) ~= 0 then
        PublicState.setPlayerMark(room, p, M.LIANTUN_MARK, val)
      end
    end
  end)
  room:setTag("ziqiao_sp_syncing_liantun", nil)
  if not ok then error(err, 0) end
end

--- 检查角色当前是否处于满足郝昭〖冲轭〗条件的队列中（队列内最大最小手牌数差值 < 3）。
function M.chongeActiveFor(room, player)
  if room == nil or player == nil or player.kingdom == "unknown" or not M.present(player) then
    return false
  end
  local H = heg()
  local sk = Fk.skills["ziqiao__skill_wei067_2"]
  for _, owner in ipairs(room.players) do
    if owner:hasShownSkill("ziqiao__skill_wei067_2") and M.present(owner)
      and (sk == nil or sk:isEffectable(owner))
      and H.inFormationRelation(owner, player) then
      local members = H.getFormationRelation(owner)
      table.insert(members, owner)
      local minH, maxH = math.huge, -1
      for _, m in ipairs(members) do
        local h = m:getHandcardNum()
        if h < minH then minH = h end
        if h > maxH then maxH = h end
      end
      if maxH >= 0 and (maxH - minH) < 3 then
        return true
      end
    end
  end
  return false
end

--- 同步郝昭〖冲轭〗的队列公开状态标记。
function M.syncChonge(room)
  if room == nil or room:getTag("ziqiao_sp_syncing_chonge") then return end
  local activeAny = false
  for _, p in ipairs(room.players) do
    if p:hasShownSkill("ziqiao__skill_wei067_2", true) or p:getMark(M.CHONGE_MARK) ~= 0 then
      activeAny = true
      break
    end
  end
  if not activeAny then return end
  local PublicState = publicState()
  room:setTag("ziqiao_sp_syncing_chonge", true)
  local ok, err = pcall(function()
    for _, p in ipairs(room.players) do
      local active = M.chongeActiveFor(room, p)
      local desired = active and 1 or 0
      if p:getMark(M.CHONGE_MARK) ~= desired then
        PublicState.setPlayerMark(room, p, M.CHONGE_MARK, desired)
      end
    end
  end)
  room:setTag("ziqiao_sp_syncing_chonge", nil)
  if not ok then error(err, 0) end
end

--- 统一执行“本回合移出游戏”（遵循汉晋 FAQ：防止当前回合角色或濒死角色被移出）。
function M.removePlayerThisTurn(room, target)
  if room == nil or target == nil or target.dead or target:isRemoved() then return false end
  if target == room.current or target.hp < 1 then
    room:sendLog {
      type = "#ziqiao__lure_tiger-prevent",
      to = { target.id },
      toast = true,
    }
    return false
  end
  local H = require "packages.hegemony.util"
  room:setPlayerMark(target, MarkEnum.PlayerRemoved .. "-turn", 1)
  room:setPlayerMark(target, "@@lure_tiger-turn", 1)
  room.logic:trigger(H.PlayerRemoved, target, { who = target })
  return true
end

function M.factionCount()
  return require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.kingdom_size").countPresent()
end

function M.hegMarkKey(kind)
  return kind == Dianhou.kind and Dianhou.mark or "@!!" .. kind
end

--- 统计角色当前持有的全部国战标记总数。
function M.totalHegMarks(player)
  if player == nil then return 0 end
  local total = #Ci.cards(player)
  for _, kind in ipairs(M.HEG_MARKS) do
    total = total + (player:getMark(M.hegMarkKey(kind)) or 0)
  end
  return total
end

--- 返回该角色当前持有的非零国战标记种类列表。
function M.availableHegMarks(player)
  local list = {}
  if player == nil or not M.present(player) then return list end
  for _, kind in ipairs(M.HEG_MARKS) do
    if (player:getMark(M.hegMarkKey(kind)) or 0) > 0 then
      table.insert(list, kind)
    end
  end
  return list
end

local hegMarkHookInstalled = false
M.LastHegMarkLost = TriggerEvent:subclass("ZiqiaoLastHegMarkLost")

--- 安装国战标记移除监听：陆郁生〖霜怀〗在失去最后一枚国战标记后摸一张牌。
function M.installHegMarkHooks()
  if hegMarkHookInstalled then return end
  hegMarkHookInstalled = true
  local H = require "packages.hegemony.util"
  local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
  local origRemove = H.removeHegMark
  H.removeHegMark = function(room, player, markName, number)
    local inZiqiao = room ~= nil and Modes.inRoom(room)
    local before = inZiqiao and M.totalHegMarks(player) or 0
    local ret
    if inZiqiao and markName == Dianhou.kind then
      ret = Dianhou.remove(room, player, number)
    else
      ret = origRemove(room, player, markName, number)
    end
    if inZiqiao and before > 0 and M.totalHegMarks(player) == 0 then
      room.logic:trigger(M.LastHegMarkLost, player, {})
    end
    return ret
  end
end

--- 返回当前向 player 授予〖润微〗权限且仍在场的授权者列表。
function M.runweiSources(room, player)
  if room == nil or player == nil or not M.present(player) then return {} end
  local owners = player:getTableMark(M.RUNWEI_OWNERS)
  local result = {}
  for _, oid in ipairs(owners) do
    local owner = room:getPlayerById(oid)
    if owner and M.present(owner) then
      table.insert(result, owner)
    end
  end
  return result
end

--- 同步所有角色因陆郁生〖润微〗挂载的附着技能。
function M.syncRunwei(room)
  if room == nil or room:getTag("ziqiao_sp_syncing_runwei") then return end
  local active = false
  for _, p in ipairs(room.players) do
    if p:getMark(M.RUNWEI_OWNERS) ~= 0
      or p:hasSkill(M.RUNWEI_SLASH_ATTACHED, true, true)
      or p:hasSkill(M.RUNWEI_MARK_ATTACHED, true, true) then
      active = true
      break
    end
  end
  if not active then return end
  local PublicState = publicState()
  room:setTag("ziqiao_sp_syncing_runwei", true)
  local ok, err = pcall(function()
    for _, p in ipairs(room.players) do
      local raw = p:getTableMark(M.RUNWEI_OWNERS)
      local kept = {}
      local hasPresentOwner, hasOtherOwner = false, false
      if not p.dead then
        for _, oid in ipairs(raw) do
          local owner = room:getPlayerById(oid)
          if owner and not owner.dead then
            table.insertIfNeed(kept, oid)
            if M.present(owner) then
              hasPresentOwner = true
              if owner ~= p then hasOtherOwner = true end
            end
          end
        end
      end
      if #kept ~= #raw then
        PublicState.setPlayerMark(room, p, M.RUNWEI_OWNERS, #kept > 0 and kept or 0)
      end
      local wantSlash = M.present(p) and hasPresentOwner
      local hasSlash = p:hasSkill(M.RUNWEI_SLASH_ATTACHED, true, true)
      if wantSlash and not hasSlash then
        room:handleAddLoseSkills(p, M.RUNWEI_SLASH_ATTACHED, nil, false, true)
      elseif hasSlash and not wantSlash then
        room:handleAddLoseSkills(p, "-" .. M.RUNWEI_SLASH_ATTACHED, nil, false, true)
      end
      local wantMark = M.present(p) and hasOtherOwner
      local hasMark = p:hasSkill(M.RUNWEI_MARK_ATTACHED, true, true)
      if wantMark and not hasMark then
        room:handleAddLoseSkills(p, M.RUNWEI_MARK_ATTACHED, nil, false, true)
      elseif hasMark and not wantMark then
        room:handleAddLoseSkills(p, "-" .. M.RUNWEI_MARK_ATTACHED, nil, false, true)
      end
    end
  end)
  room:setTag("ziqiao_sp_syncing_runwei", nil)
  if not ok then error(err, 0) end
end

--- 清除某名陆郁生发出的全部〖润微〗授权（于其下回合开始或死亡时调用）。
function M.clearRunweiFromOwner(room, owner)
  if room == nil or owner == nil then return end
  local PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
  local changed = false
  for _, p in ipairs(room.players) do
    local list = table.simpleClone(p:getTableMark(M.RUNWEI_OWNERS))
    if table.removeOne(list, owner.id) then
      PublicState.setPlayerMark(room, p, M.RUNWEI_OWNERS, #list > 0 and list or 0)
      changed = true
    end
  end
  if changed then
    M.syncRunwei(room)
  end
end

--- 检查两名角色是否满足柏灵筠〖离梦〗的“同势力且各自拥有相互珠联璧合的明置武将牌”。
--- 君主与其同势力的任意明置武将牌天然构成珠联璧合；仅持有珠联璧合标记或客将跨势力上场不满足。
function M.areLimengPair(room, a, b)
  if a == nil or b == nil or a == b then return false end
  if not M.present(a) or not M.present(b) then return false end
  if a.kingdom == "unknown" or b.kingdom == "unknown" then return false end
  local H = require "packages.hegemony.util"
  if not H.compareKingdomWith(a, b) then return false end
  local Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
  local function shownCards(p)
    local out = {}
    for _, deputy in ipairs({ false, true }) do
      local name = Exchange.publicGeneral(p, deputy)
      if name ~= "" and name ~= "anjiang" and not Exchange.isSoldier(name) and Fk.generals[name] then
        table.insert(out, name)
      end
    end
    return out
  end
  local ga, gb = shownCards(a), shownCards(b)
  if #ga == 0 or #gb == 0 then return false end
  for _, na in ipairs(ga) do
    if Versions.is_lord(na) or Exchange.isLordGeneral(na) then return true end
  end
  for _, nb in ipairs(gb) do
    if Versions.is_lord(nb) or Exchange.isLordGeneral(nb) then return true end
  end
  for _, na in ipairs(ga) do
    local genA = Fk.generals[na]
    for _, nb in ipairs(gb) do
      local genB = Fk.generals[nb]
      if genA:isCompanionWith(genB) or genB:isCompanionWith(genA) then
        return true
      end
    end
  end
  return false
end

-- 首次明置窗口：在 fk.GeneralShown 完成原有触发（含溢出转野）后立即锁定该武将牌的
-- 本局首次明置资格；在对应的 fk.GeneralRevealed（优先于 heg_rule 天然标记）消费一次。
local firstReveal = {}
local specs = {}
local rooms = setmetatable({}, { __mode = "k" })

function firstReveal.register(general, skillName, condition)
  specs[general] = { skill = skillName, condition = condition }
end

function firstReveal.install(room)
  if room == nil or rooms[room] then return end
  local state = { seen = {}, pending = {} }
  rooms[room] = state

  local original = room.logic.trigger
  function room.logic:trigger(event, player, data, refreshOnly)
    local result, triggered = original(self, event, player, data, refreshOnly)
    if event == fk.GeneralShown and not refreshOnly and player and type(data) == "table" then
      for _, key in ipairs({ "m", "d" }) do
        local general = data[key]
        local spec = general and specs[general]
        if spec and not state.seen[general] then
          state.seen[general] = true
          local skill = Fk.skills[spec.skill]
          local eligible = not player.dead
            and not player:isRemoved()
            and Exchange.cardProvidesSkill(room, general, spec.skill)
            and skill ~= nil and skill:isEffectable(player)
            and (not spec.condition or spec.condition(room, player))
          if eligible then
            state.pending[general] = { player = player, skill = spec.skill }
          end
        end
      end
    end
    return result, triggered
  end
end

function firstReveal.isPending(player, general, skillName)
  if player == nil or player.dead or player:isRemoved() then return false end
  local state = rooms[player.room]
  local entry = state and state.pending[general]
  return entry ~= nil and entry.player == player and entry.skill == skillName
end

function firstReveal.consume(player, general, skillName)
  if not firstReveal.isPending(player, general, skillName) then return false end
  rooms[player.room].pending[general] = nil
  return true
end

M.firstReveal = firstReveal

return M
