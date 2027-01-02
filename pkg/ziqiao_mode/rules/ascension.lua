-- 汉晋升变通则：普通君主升变、君主死亡继位、野心家效忠升变共用的
-- 体力、明置、势力同步、标记和胜负处理。
--
-- 本模式不把君主版程序名写成含 "lord" 的名字，也不登记上游
-- HegUtil.lordGenerals。上游按名字识别的君主特例（有君无野、君主拉回
-- 超员野心家、君主死亡转野）因此不会抢先执行；汉晋在显式登记表上统一实现。
local Control = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.server_control"
local H = require "packages.hegemony.util"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local CardState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_state"
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
local PairHp = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local RoomBans = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.room_general_bans"
local FaqRules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faq_core_rules"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
local Deferred = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom"
local M = {}
local WildLord = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wild_lord"

M.RULE_SKILL = "#ziqiao_ascension_rule"
M.ASCEND_ACCEPT = "ziqiao_lord_ascend"
M.ASCEND_KINGDOM = "ziqiao_lord_ascend_kingdom"
M.WILD_ASCEND = "ziqiao_wild_ascend"
M.TURNS_MARK = "ziqiao_turns"
M.WILD_ASCENDED_MARK = "ziqiao_wild_ascended"
M.COMPANION_MARK = "ziqiao_ascension_companion"
M.YINYANG_MARK = "ziqiao_ascension_yinyang"
M.LORD_DEATH_MARK = "ziqiao_lord_death_done"
M.lordSetting = "ziqiao_lord_ascension_policy"
M.lordEnabled = "ziqiao_lord_ascension_enabled"
M.lordFirstOnly = "ziqiao_lord_ascension_first_only"
M.lordDisabled = "ziqiao_lord_ascension_disabled"
M.lordByBanScheme = "ziqiao_lord_ascension_by_bans"

local function isUnknown(kingdom)
  return kingdom == nil or kingdom == "" or kingdom == "unknown"
end

-- 锁定势力的暗将已占用获配势力的名额，不能借升变抢占其他暗将的名额。
local function fitsAssignment(room, player, kingdom)
  return room:getSettings("gameMode") ~= Modes.free or not Modes.locksSelection(room)
    or player:getMark("__heg_init_kingdom") == kingdom
end

local function canPledgeTo(player, kingdom)
  -- 只有已经确定势力的角色受当前势力限制；暗置角色的占位记录不构成确定。
  return isUnknown(player.kingdom) or player.kingdom == kingdom
end

function M.actual_main(player)
  return PairHp.actual_main(player)
end

function M.actual_deputy(player)
  return PairHp.actual_deputy(player)
end

function M.faction_of(player)
  if player == nil then return "unknown" end
  if player.kingdom == "wild" then return player.role or "wild" end
  return player.kingdom or "unknown"
end

--- 按两张武将牌各自锁定的贡献计算组合上限。新入场武将牌按牌面取值。
function M.pair_max_hp(main, deputy, room)
  return PairHp.max_hp(main, deputy, room) or 0
end

function M.max_kingdom_players(room)
  return FaqRules.max_kingdom_players(room)
end

function M.lord_policy(mode, value)
  if mode == Modes.collection then
    return value == false and M.lordDisabled or M.lordEnabled
  end
  if mode == Modes.free and (value == M.lordEnabled or value == M.lordFirstOnly or value == M.lordDisabled) then
    return value
  end
  return M.lordByBanScheme
end

function M.allows_lord_ascension(room, name, kingdom)
  if not FaqRules.allows_lord_ascension(room) or not Versions.is_lord(name) then return false end
  if name == WildLord.general and Locked.isHumanVsAI(room) then return false end
  local policy = M.lord_policy(room:getSettings("gameMode"), room:getSettings(M.lordSetting))
  if policy == M.lordFirstOnly then
    return Versions.first_lord(kingdom) == name
  end
  return policy == M.lordEnabled or (policy == M.lordByBanScheme and RoomBans.allows(room, name))
end

--- 势力人数预演。包含其他存活角色与已死亡的同势力角色；君主在场不豁免。
--- 10 人局仍每国最多 4 人，第 5 人起超员转野。
--- 角色已经属于目标势力时不再进行“首次确定势力”的转野判定。
function M.population_blocks(room, player, kingdom)
  if isUnknown(kingdom) or kingdom == "wild" then return true end
  if player.kingdom == kingdom then return false end
  return FaqRules.count_kingdom(room, kingdom, player) >= M.max_kingdom_players(room)
end

function M.has_lord(room, kingdom)
  if isUnknown(kingdom) or kingdom == "wild" then return false end
  for _, player in ipairs(room.alive_players) do
    if player.kingdom == kingdom and player.general ~= "anjiang"
      and Versions.is_lord(player.general)
      and Versions.lord_is_for(player.general, kingdom) then
      return true
    end
  end
  return false
end

function M.lord_player(room, kingdom)
  for _, player in ipairs(room.alive_players) do
    if player.kingdom == kingdom and player.general ~= "anjiang"
      and Versions.is_lord(player.general)
      and Versions.lord_is_for(player.general, kingdom) then
      return player
    end
  end
end

function M.other_unknown(room, player)
  return table.find(room.alive_players, function(other)
    return other ~= player and not other:isRemoved() and other.kingdom == "unknown"
  end) ~= nil
end

function M.is_first_turn(player)
  return (player:getMark(M.TURNS_MARK) or 0) == 0
end

--- 死亡继位候选人：主将（明置或暗置）能升变为死者所属势力的君主，
--- 且不会因加入后超员而转为野心家。四人及以下局不可升变君主。
function M.lord_candidate(room, player, deadKingdom)
  if player == nil or player.dead or player:isRemoved() then return nil end
  if not fitsAssignment(room, player, deadKingdom) then return nil end
  local main = M.actual_main(player)
  if main == nil then return nil end
  if player.general ~= "anjiang" and Versions.is_lord(main) then return nil end
  local lord = Versions.lord_version(main)
  if not M.allows_lord_ascension(room, lord, deadKingdom) or not Versions.lord_is_for(lord, deadKingdom) then return nil end
  local pending = Deferred.options(room, player)
  if pending ~= nil and not table.contains(pending, deadKingdom) then return nil end
  if lord == WildLord.general and (WildLord.taken(room)
    or not table.contains(WildLord.originKingdoms(room, player, main), deadKingdom)) then return nil end
  if player.kingdom == "wild" then return nil end
  if not isUnknown(player.kingdom) and player.kingdom ~= deadKingdom then return nil end
  if player.general == "anjiang" and player:prohibitReveal() then return nil end
  if lord ~= WildLord.general and M.population_blocks(room, player, deadKingdom) then return nil end
  return { general = lord, kingdom = deadKingdom }
end

--- 回合开始时与明置武将牌共用选择的野心家效忠候选。每个合法势力分别检查配将、人数与时机条件。
function M.wild_candidates(room, player)
  if player == nil or player.dead or player:isRemoved() or player.general ~= "anjiang" then return {} end
  if player:getMark(M.WILD_ASCENDED_MARK) ~= 0 then return {} end
  local main = M.actual_main(player)
  if main == nil or Fk.generals[main] == nil or Fk.generals[main].kingdom ~= "wild" then return {} end
  if player:prohibitReveal() then return {} end
  local deputy = M.actual_deputy(player)
  if deputy == nil or Fk.generals[deputy] == nil then return {} end
  local allowed = Hermit.allowedFor(room, player)
  local pending = Deferred.options(room, player)
  local firstTurn = M.is_first_turn(player)
  local otherUnknown = M.other_unknown(room, player)
  local result, seen = {}, {}
  for _, loyalty in ipairs(Versions.loyalty_versions(main)) do
    local loyaltyGeneral = Fk.generals[loyalty]
    if RoomBans.allows(room, loyalty) then
      local kingdoms = Guest.pairKingdoms(room, loyalty, deputy, allowed, player)
      if #kingdoms == 0 then
        -- Fallback for content placed directly by tests without a room pool
        -- resolution; production games always have the Guest map.
        kingdoms = Ban.pairKingdoms(loyaltyGeneral, Fk.generals[deputy], allowed)
      end
      for _, kingdom in ipairs(kingdoms) do
        local key = loyalty .. ":" .. kingdom
        if canPledgeTo(player, kingdom) and fitsAssignment(room, player, kingdom)
          and (pending == nil or table.contains(pending, kingdom))
          and not seen[key]
          and not M.population_blocks(room, player, kingdom)
          and (firstTurn or otherUnknown or M.has_lord(room, kingdom)) then
          seen[key] = true
          table.insert(result, { general = loyalty, kingdom = kingdom })
        end
      end
    end
  end
  return result
end

local function setPrivateRole(room, player, kingdom)
  room:setPlayerProperty(player, "role_shown", true)
  room:setPlayerProperty(player, "role", "hidden")
  player.role = kingdom
  room:notifyProperty(player, player, "role")
end

--- 声明势力但不明置旧牌。变更检索按所声明的势力，人数满时角色按天然野心家处理。
function M.determineForEffect(room, player, pending)
  local choice = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection").askKingdom(room, player, pending)
  if player.dead or player:isRemoved() or not Deferred.includes(player, choice) then return false end
  local overflow = not FaqRules.guaranteed_kingdom(room, player) and M.population_blocks(room, player, choice)
  Deferred.commit(room, player, choice)
  local actual = overflow and "wild" or choice
  room:setPlayerProperty(player, "kingdom", actual)
  if not (overflow and WildLord.joinOnOverflow(room, player)) then setPrivateRole(room, player, actual) end
  return true
end

-- 与普通明置一致，在当前结算结束后派发明置后时机。
local function afterAscensionReveal(room, player, general)
  local flow = { GameEvent.Game, GameEvent.Round, GameEvent.Turn, GameEvent.Phase }
  local event = room.logic:getCurrentEvent()
  local function reveal()
    room.logic:trigger(fk.GeneralRevealed, player, { m = general })
  end
  if not event or table.contains(flow, event.event) then
    reveal()
    return
  end
  while event.parent and not table.contains(flow, event.parent.event) do
    event = event.parent
  end
  event:addExitFunc(reveal)
end

--- 执行一次升变。所有升变共用此流程，调用者负责在调用前复核资格。
function M.ascend(room, player, newMain, kingdom, options)
  options = options or {}
  assert(not player.dead, "A dead player cannot ascend")
  assert(not isUnknown(kingdom) and kingdom ~= "wild", "Ascension needs a regular kingdom")
  local newGeneral = Fk.generals[newMain]
  assert(newGeneral ~= nil, "Unknown ascension general: " .. tostring(newMain))
  local becomesLord = Versions.is_lord(newMain)
  assert((options.kind ~= "lord" and options.kind ~= "succession") or becomesLord,
    "Lord ascension needs a lord version")
  assert(options.kind ~= "loyalty" or Versions.is_loyalty(newMain),
    "Loyalty ascension needs a loyalty version")
  if options.kind == "loyalty" and not canPledgeTo(player, kingdom) then return false end
  if not fitsAssignment(room, player, kingdom) then return false end
  -- 延迟确定势力：尚未确定势力时，无论是君主升变、死亡继位还是效忠升变，
  -- 提交的目标势力都须属于开局配将候选。
  local pending = Deferred.options(room, player)
  if pending ~= nil and not table.contains(pending, kingdom) then return false end
  -- 防御性复核：提供选项前各入口已过滤；询问期间到提交前若目标被禁或人数不符则不执行。
  if becomesLord then
    if not M.allows_lord_ascension(room, newMain, kingdom) then return false end
  elseif not RoomBans.allows(room, newMain) then
    return false
  end
  if Locked.isHumanVsAI(room) and player:getMark("__heg_init_kingdom") ~= kingdom then return false end

  local oldMain = M.actual_main(player)
  if newMain == WildLord.general and (WildLord.taken(room) or Versions.lord_version(oldMain) ~= newMain
    or not table.contains(WildLord.originKingdoms(room, player, oldMain), kingdom)) then return false end
  local deputy = M.actual_deputy(player)
  local oldPairMax = M.pair_max_hp(oldMain, deputy, room)

  -- 暗置主将换将不会自动清掉旧普通将的 fake/prelight；公共状态接口只清
  -- 离牌位置的来源，换将/体力/回将池仍由本升变入口负责。
  CardState.clearLeavingCardState(player, oldMain, false)
  room:changeHero(player, newMain, false, false, false, false, false)
  room:setPlayerMark(player, "__heg_general", newMain)
  room:setPlayerMark(player, "hasShownMainGeneral", 1)
  room:setPlayerMark(player, "__heg_kingdom", kingdom)
  if pending ~= nil then
    room:setPlayerMark(player, "__heg_init_kingdom", kingdom)
    Guest.recordEntry(room, newMain, kingdom, player)
    if deputy then Guest.recordEntry(room, deputy, kingdom, player) end
    Deferred.clear(room, player)
  end
  if player:getMark(M.WILD_ASCENDED_MARK) == nil then room:setPlayerMark(player, M.WILD_ASCENDED_MARK, 0) end
  if options.kind == "loyalty" then
    room:setPlayerMark(player, M.WILD_ASCENDED_MARK, 1)
  end
  if options.clearWild then
    room:setPlayerMark(player, "__heg_wild", 0)
    room:setPlayerMark(player, "_wild_gained", 0)
    room:setPlayerMark(player, "__heg_join_wild", 0)
    room:setPlayerMark(player, "__heg_construct_wild", 0)
  end
  if oldMain ~= nil then room:setPlayerMark(player, "ziqiao_previous_general", oldMain) end

  player.tag.ziqiao_departed_kingdom = nil
  if newMain == WildLord.general then
    room:setPlayerMark(player, "__heg_kingdom", "wild")
    WildLord.found(room, player, kingdom)
  else
    room:changeKingdom(player, kingdom)
    setPrivateRole(room, player, kingdom)
  end
  room:sendLog {
    type = "#RevealGeneral",
    from = player.id,
    arg = "mainGeneral",
    arg2 = newMain,
  }
  room:sendLog {
    type = "#ZiqiaoAscension",
    from = player.id,
    arg = oldMain or "",
    arg2 = newMain,
    arg3 = kingdom,
  }
  if options.kind == "lord" then
    room:doAnimate("InvokeUltSkill", { name = "ziqiao_lord_ascension", player = player.id, deputy = false })
    room:delay(2000)
  end

  -- 先登记明置，再重算新组合的待领标记。
  room.logic:trigger(fk.GeneralShown, player, { m = newMain, ziqiaoAscension = true })

  local newPairMax = M.pair_max_hp(newMain, deputy, room)
  if newPairMax > oldPairMax then
    room:setPlayerProperty(player, "maxHp", player.maxHp + 1)
    room:recover {
      who = player,
      num = 1,
      recoverBy = player,
      skillName = M.RULE_SKILL,
    }
  end

  local deputyGeneral = Fk.generals[deputy]
  local isCompanion = deputyGeneral and (Versions.is_lord(newMain)
    and (Versions.lord_companion(newGeneral, deputyGeneral, room, kingdom, player)
      or table.contains(newGeneral.companions, deputy) or table.contains(deputyGeneral.companions, newMain))
    or not Versions.is_lord(newMain) and newGeneral:isCompanionWith(deputyGeneral))
  local companion = player:getMark(M.COMPANION_MARK) == 0 and isCompanion and 1 or 0
  local fish = player:getMark(M.YINYANG_MARK) == 0 and PairHp.half_left(newMain, deputy, room) or 0
  if player.deputyGeneral == "anjiang" then
    -- 暗副将保留新组合待领资格，随后正常双亮时领，旧组合的标记不再有效。
    player:setMark("CompanionEffect", companion)
    player:setMark("HalfMaxHpLeft", fish)
    player:doNotify("SetPlayerMark", { player.id, "CompanionEffect", companion })
    player:doNotify("SetPlayerMark", { player.id, "HalfMaxHpLeft", fish })
  else
    room:setPlayerMark(player, "CompanionEffect", 0)
    room:setPlayerMark(player, "HalfMaxHpLeft", 0)
    if companion > 0 then
      room:setPlayerMark(player, M.COMPANION_MARK, 1)
      H.addHegMark(player, "companion")
    end
    if fish > 0 then
      room:setPlayerMark(player, M.YINYANG_MARK, 1)
      H.addHegMark(player, "yinyangfish", fish)
    end
  end
  afterAscensionReveal(room, player, newMain)
  return true, { old_main = oldMain, old_pair_max = oldPairMax, new_pair_max = newPairMax }
end

--- 死亡时将所有暗置武将牌翻至正面。此动作不是“明置”，不触发 GeneralShown。
---@param room Room
---@param victim ServerPlayer
function M.flip_generals_for_death(room, victim)
  for _, isDeputy in ipairs({ false, true }) do
    local position = isDeputy and victim.deputyGeneral or victim.general
    if position == "anjiang" then
      local name = victim:getMark(isDeputy and "__heg_deputy" or "__heg_general")
      if type(name) == "string" and Fk.generals[name] ~= nil then
        -- 只翻面，不触发换将的技能来源重算；暗将的 fake/prelight 技能在
        -- 死亡时技能（如〖构难〗）结算前仍须可用。死后 bury 统一清理。
        if isDeputy then
          room:setDeputyGeneral(victim, name)
          room:broadcastProperty(victim, "deputyGeneral")
        else
          room:setPlayerGeneral(victim, name, false)
          room:broadcastProperty(victim, "general")
          room:setPlayerMark(victim, "hasShownMainGeneral", 1)
        end
        room:setPlayerMark(victim, isDeputy and "__heg_deputy" or "__heg_general", name)
        -- 翻面后牌面技能须可供死亡时技能使用；只补尚未持有的技能，不重算
        -- 其他技能来源。bury 之后统一清理。
        local place = isDeputy and Skill.MainPlace or Skill.DeputyPlace
        local added = {}
        local card = Fk.generals[name]
        for _, skillName in ipairs(card:getSkillNameList(true)) do
          local s = Fk.skills[skillName]
          if s ~= nil and not s:hasTag(place) and not victim:hasSkill(skillName, true, true) then
            table.insert(added, skillName)
          end
        end
        if #added > 0 then
          room:handleAddLoseSkills(victim, added, nil, false, false)
        end
      end
    end
  end
end

--- 死亡翻牌后的势力回退。延迟确定且尚未选择的角色已由 resolveDeath 先行确定；
--- 其余情况沿用开局选定的势力，最后才回退到主将牌面印刷势力。
---@param room Room
---@param victim ServerPlayer
function M.ensure_death_kingdom(room, victim)
  if victim.kingdom ~= "unknown" then return end
  local kingdom
  if Locked.isHumanVsAI(room) then
    kingdom = victim:getMark("__heg_init_kingdom")
  elseif victim:getMark("__heg_wild") == 1 then
    kingdom = "wild"
  else
    kingdom = victim:getMark("__heg_kingdom")
    if not Ban.isKnown(kingdom) and kingdom ~= "wild" then
      local main = M.actual_main(victim)
      local general = main and Fk.generals[main]
      kingdom = general and general.kingdom
    end
  end
  if Ban.isKnown(kingdom) or kingdom == "wild" then
    room:setPlayerProperty(victim, "kingdom", kingdom)
  end
end

--- 死亡翻牌：先由死亡角色确定仍未确定的势力，再翻至正面并同步势力。
---@param room Room
---@param victim ServerPlayer
function M.flip_for_death(room, victim)
  if Deferred.resolveDeath(victim, true) then victim.role = victim.kingdom end
  M.flip_generals_for_death(room, victim)
  M.ensure_death_kingdom(room, victim)
end

--- 兼容旧入口；君主死亡同样走完整的死亡翻牌流程。
function M.flip_lord_for_death(room, victim)
  M.flip_for_death(room, victim)
end

--- 死亡继位窗口。返回是否有人继位，以及死者所属势力。
function M.death_succession(room, victim)
  local main = M.actual_main(victim)
  if main == nil or not Versions.is_lord(main) then return false, nil end
  -- 先翻牌并确定势力，继位势力才与死者实际所属一致。
  M.flip_lord_for_death(room, victim)
  local kingdoms = Versions.lord_kingdoms(main)
  local deadKingdom = table.contains(kingdoms, victim.kingdom) and victim.kingdom or kingdoms[1]
  if main == WildLord.general then return false, nil end
  if deadKingdom == nil then return false, nil end

  local candidates = table.filter(room.alive_players, function(player) return player ~= victim end)
  room:sortByAction(candidates)
  for _, candidate in ipairs(candidates) do
    if M.lord_candidate(room, candidate, deadKingdom) ~= nil then
      local choice = room:askToChoice(candidate, {
        choices = { M.ASCEND_ACCEPT, "Cancel" },
        skill_name = M.RULE_SKILL,
        prompt = "#ZiqiaoSecondLordSuccession",
      })
      if choice == M.ASCEND_ACCEPT then
        -- 询问期间状态可能改变；提交时再次复核，失败则继续询问下一人。
        local current = M.lord_candidate(room, candidate, deadKingdom)
        if current ~= nil then
          local ok = M.ascend(room, candidate, current.general, current.kingdom, { kind = "succession" })
          if ok then return true, deadKingdom, candidate end
        end
      end
    end
  end
  return false, deadKingdom
end

--- 明置时归一溢出转野的私有身份。
---
--- 引擎在 `GeneralShown` 之前已把人数溢出的角色 `kingdom` 设为 `wild`，但其
--- `role` 仍是初始常规势力。国号选择会按 `role` 属于 `all_kingdoms`
--- 弹出“野心家建国”。外部 FAQ 的“暴露野心/拉拢人心”只针对未明置的野心家
--- 专属武将，人数溢出转野的普通武将没有建国依据；这里只把仍为常规势力的
--- 私有身份归一为 `wild`，已建立的 `wild`/国号/特殊身份不覆盖。
---@param player ServerPlayer
function M.ensure_wild_role(player)
  if player and player.kingdom == "wild" then WildLord.onWildReveal(player) end
  if player == nil or player.kingdom ~= "wild" or player:getMark("__heg_wild") == 1 then return end
  local role = player.role
  if type(role) ~= "string" or not Ban.isKnown(role) then return end
  player.role = "wild"
end

local ambitionTag = "ziqiao_exposing_ambition"

--- Adapt the locked hegemony country picker without mutating shared country lists.
function M.installFoundingCountries()
  local original = H.wildChooseKingdom
  H.wildChooseKingdom = function(player, generalName)
    local room = player.room
    if not Modes.inRoom(room) then return original(player, generalName) end

    -- 终局要先依次明置全部专属主将，再按相同顺序各自声明国号。
    local stage = room:getTag(ambitionTag)
    if stage == "show" or (player.role_shown and table.contains(H.wildKingdoms, player.role)) then return end
    local appointed = player.general == generalName and H.kingdomMapper[generalName]
    if appointed == player.role then appointed = nil end
    local kingdoms = Hermit.allowedFor(room, player)
    if stage ~= "recruit" and not appointed and player.role ~= "unknown" and player.role ~= "hidden"
      and not table.contains(kingdoms, player.role) then
      return
    end

    local allChoices = table.filter(H.wildKingdoms, function(name)
      return name ~= "heg_han" and name ~= "heg_jin"
    end)
    local choices = table.simpleClone(allChoices)
    for _, other in ipairs(room.players) do table.removeOne(choices, other.role) end
    if #choices == 0 then return end

    local choice = appointed
    if not table.contains(choices, choice) then
      choice = room:askToChoice(player, {
        choices = choices,
        all_choices = allChoices,
        skill_name = "game_rule",
        prompt = "#wild-choose",
        cancelable = false,
      })
    end
    if not table.contains(choices, choice) then return end
    player.role = choice
    room:setPlayerProperty(player, "role_shown", true)
    room:broadcastProperty(player, "role")
    room:sendLog { type = "#WildChooseKingdom", from = player.id, arg = choice, arg2 = "wild" }
    Commander.queueFactionChange(room, player)
    Commander.flushConversions(room)
    return choice
  end
end

local function convertsWithLord(player, victim, kingdom)
  return player ~= victim and player:isAlive() and not player:isRemoved()
    and player.kingdom == kingdom and kingdom ~= "wild"
end

--- 君主死亡无人继位时的转野结算。已有野心家保持原势力，不因继位回归。
--- 只影响仍在游戏内且已经确定势力的同势力角色；移出游戏或尚未确定势力
--- 的角色不因君主死亡转野。
function M.convert_to_wild(room, victim, kingdom, recipient, keepShu)
  if isUnknown(kingdom) then return end
  local ordered = table.simpleClone(room.players)
  room:sortByAction(ordered)
  for _, player in ipairs(ordered) do
    if convertsWithLord(player, victim, kingdom) then
      if not (keepShu and player.kingdom == "shu"
        and require("packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_shu").offerKeepShu(room, victim, player, true)) then
        -- 保留原势力供后续变更检索。
        player.tag.ziqiao_departed_kingdom = kingdom
        room:setPlayerMark(player, "__heg_kingdom", "wild")
        Deferred.clear(room, player)
        player.role = "wild"
        if recipient then
          WildLord.join(room, player, recipient)
        else
          room:setPlayerProperty(player, "kingdom", "wild")
          Commander.queueFactionChange(room, player)
        end
        room:sendLog { type = "#ZiqiaoLordDeathWild", from = player.id, arg = kingdom }
      end
    end
  end
  Commander.flushConversions(room)
end

function M.on_before_game_over(room, victim, data)
  if victim:getMark(M.LORD_DEATH_MARK) == 1 then return end
  local main = M.actual_main(victim)
  if main == nil or not Versions.is_lord(main) then
    -- 引擎在本时机结束后立即按 role 发送阵亡日志。先确定声明并同步身份，
    -- 保留双暗状态到 GameOverJudge，沿用原生翻牌、人数上限和〖嘉平〗归附。
    if victim.rest <= 0 and not room:getTag("SkipGameRule") and Deferred.resolveDeath(victim, false) then
      local choice = victim:getMark("__heg_kingdom")
      victim.role = M.population_blocks(room, victim, choice) and "wild" or choice
    end
    return
  end
  room:setPlayerMark(victim, M.LORD_DEATH_MARK, 1)
  local inherited, kingdom, successor = M.death_succession(room, victim)
  if Locked.isHumanVsAI(room) then return end
  local collector = inherited and successor or (data and data.killer)
  local country = collector and collector == WildLord.holder(room) and collector.tag.ziqiao_jiaping_country
  if country and data and not inherited then data.ziqiao_fenshi_faction = kingdom end
  if inherited then
    if country then M.convert_to_wild(room, victim, kingdom, country) end
    return
  end
  if not kingdom or not data then return end
  if not table.find(room.alive_players, function(player) return convertsWithLord(player, victim, kingdom) end) then return end
  data.ziqiaoLordConversion = {
    kingdom = kingdom,
    country = country,
    keepShu = main == "ziqiao_heg__em_shu013" and victim:hasSkill("ziqiao__skill_em_shu013_1", false, true),
  }
  room:setTag("ziqiao_pending_lord_conversion", (room:getTag("ziqiao_pending_lord_conversion") or 0) + 1)
end

function M.reset(room)
  if room == nil then return end
  room:setTag("ziqiao_ascension", nil)
  room:setTag("ziqiao_jiaping_taken", nil)
  room:setTag("ziqiao_pending_lord_conversion", nil)
  local marks = { M.TURNS_MARK, M.WILD_ASCENDED_MARK, M.COMPANION_MARK, M.YINYANG_MARK, M.LORD_DEATH_MARK, WildLord.PUBLIC_MEMBER }
  for _, player in ipairs(room.players) do
    player.tag.ziqiao_departed_kingdom = nil
    player.tag.ziqiao_jiaping_country = nil
    for _, mark in ipairs(marks) do PublicState.setPlayerMark(room, player, mark, 0) end
  end
end

function M.turnAscensionCandidates(room, player)
  if player.dead or not M.is_first_turn(player) or player.general ~= "anjiang" then return end
  local main = M.actual_main(player)
  if main == nil or Fk.generals[main] == nil or Fk.generals[main].kingdom == "wild" then return end
  local lord = Versions.lord_version(main)
  if player:prohibitReveal() or not Versions.is_lord(lord) then return end
  local allowed = Hermit.allowedFor(room, player)
  if lord == WildLord.general then
    if WildLord.taken(room) then return end
    local kingdoms = table.filter(WildLord.originKingdoms(room, player, main), function(kingdom)
      return fitsAssignment(room, player, kingdom) and table.contains(allowed, kingdom)
        and M.allows_lord_ascension(room, lord, kingdom)
    end)
    if #kingdoms > 0 then return lord, { kingdoms[1] } end
    return
  end
  local kingdoms = table.filter(Versions.lord_kingdoms(lord), function(kingdom)
    return fitsAssignment(room, player, kingdom) and table.contains(allowed, kingdom)
      and M.allows_lord_ascension(room, lord, kingdom)
      and not M.has_lord(room, kingdom)
      and not M.population_blocks(room, player, kingdom)
  end)
  local pending = Deferred.options(room, player)
  if pending ~= nil then
    -- 君主升变后的势力由君主版本决定。尚未确定势力的角色只有在其
    -- 候选势力与君主势力重合时才能升变；不提供跨势力改选。
    kingdoms = table.filter(kingdoms, function(kingdom)
      return table.contains(pending, kingdom)
    end)
    if #kingdoms == 0 then return end
  end
  local initial = player:getMark("__heg_kingdom")
  if table.contains(kingdoms, initial) then
    kingdoms = { initial }
  elseif #kingdoms > 1 then
    -- 君主升变不询问势力：多势力君主版取第一个合法君主势力。
    kingdoms = { kingdoms[1] }
  elseif Locked.isHumanVsAI(room) then return end
  if #kingdoms == 0 then return end
  return lord, kingdoms
end

local function turnRevealName(player, deputy)
  local current = player[deputy and "deputyGeneral" or "general"]
  if current ~= "anjiang" or player:prohibitReveal(deputy) then return end
  if deputy then return M.actual_deputy(player) end
  return M.actual_main(player)
end

local function askTurnReveal(room, player, options, prompt)
  -- FreeKill 0.5.28 has no bot handler for AskForOptions. Preserve the
  -- random fallback for bots, with Cancel as a legal choice.
  local isRobot = Control.isRobot(player)
  if isRobot then table.insert(options, "Cancel") end
  -- Both requests have the same public focus; prompts and options are private.
  return room:askToOptions(player, {
    options = options, skill_name = "heg_rule", prompt = prompt,
    min_num = 1, max_num = 1, single = true, cancelable = not isRobot,
  })[1]
end

function M.on_turn_start(room, player)
  if player.dead then return "Cancel" end
  local choices, ascensionChoices, loyaltyChoices = {}, {}, {}
  local lord, kingdoms = M.turnAscensionCandidates(room, player)
  if kingdoms then
    for _, kingdom in ipairs(kingdoms) do
      local option = #kingdoms == 1 and M.ASCEND_ACCEPT or M.ASCEND_KINGDOM .. ":::" .. kingdom
      table.insert(choices, option)
      ascensionChoices[option] = kingdom
    end
  end
  -- 野心家效忠与明置武将牌共用同一个回合开始时点，避免单独询问暴露暗将身份。
  for _, candidate in ipairs(M.wild_candidates(room, player)) do
    local option = M.WILD_ASCEND .. "::" .. candidate.kingdom .. "::" .. candidate.general
    table.insert(choices, option)
    loyaltyChoices[option] = candidate
  end

  local main, deputy = turnRevealName(player, false), turnRevealName(player, true)
  local revealMain, revealDeputy
  if main then
    revealMain = (lord and "ziqiao_turn_reveal" or "revealMain") .. ":::" .. main
    table.insert(choices, revealMain)
  end
  if deputy then
    revealDeputy = (lord and "ziqiao_turn_reveal_deputy" or "revealDeputy") .. ":::" .. deputy
    table.insert(choices, revealDeputy)
  end
  if #choices == 0 then return "Cancel" end

  local choice = askTurnReveal(room, player, choices, "#HegRevealGenerals")
  local kingdom = ascensionChoices[choice]
  local loyalty = loyaltyChoices[choice]
  local showMain = kingdom ~= nil or loyalty ~= nil or (revealMain ~= nil and choice == revealMain)
  local showDeputy = revealDeputy ~= nil and choice == revealDeputy
  if player.dead or not (showMain or showDeputy) then return "Cancel" end

  -- Collect the optional second decision while both positions are still hidden.
  if showMain and deputy and turnRevealName(player, true) == deputy then
    local option = "ziqiao_turn_reveal_also_deputy"
    showDeputy = askTurnReveal(room, player, { option }, "#ZiqiaoTurnRevealAlso") == option
  elseif showDeputy and main and turnRevealName(player, false) == main then
    local option = "ziqiao_turn_reveal_also_main"
    showMain = askTurnReveal(room, player, { option }, "#ZiqiaoTurnRevealAlso") == option
  end

  if player.dead then return "Cancel" end
  showMain = showMain and turnRevealName(player, false) == main
  showDeputy = showDeputy and turnRevealName(player, true) == deputy
  if loyalty then
    local stillLegal = false
    for _, candidate in ipairs(M.wild_candidates(room, player)) do
      if candidate.kingdom == loyalty.kingdom and candidate.general == loyalty.general then
        stillLegal = true
        break
      end
    end
    showMain = showMain and stillLegal
      and M.ascend(room, player, loyalty.general, loyalty.kingdom,
        { kind = "loyalty", clearWild = true })
    if showDeputy and not player.dead and turnRevealName(player, true) == deputy then
      player:revealGeneral(true)
      return showMain and "md" or "d"
    end
    return showMain and "m" or "Cancel"
  elseif kingdom then
    local currentLord, currentKingdoms = M.turnAscensionCandidates(room, player)
    showMain = showMain and currentLord == lord and currentKingdoms
      and table.contains(currentKingdoms, kingdom)
      and M.ascend(room, player, lord, kingdom, { kind = "lord" })
    if showDeputy and not player.dead and turnRevealName(player, true) == deputy then
      player:revealGeneral(true)
      return showMain and "md" or "d"
    end
    return showMain and "m" or "Cancel"
  elseif showMain and showDeputy then
    player:revealGenerals()
    return "md"
  elseif showMain or showDeputy then
    player:revealGeneral(showDeputy)
    return showDeputy and "d" or "m"
  end
  return "Cancel"
end

local installed = false

function M.installTurnReveal()
  if installed then return end
  installed = true
  local reveal = H.askToRevealGenerals
  function H.askToRevealGenerals(player, params)
    -- The upstream TurnStart rule is the only caller that requests lord conversion.
    if params.skill_name == "heg_rule" and params.lord_convert and Modes.inRoom(player.room) then
      return M.on_turn_start(player.room, player)
    end
    return reveal(player, params)
  end
end

function M.on_preparation(room, player)
  -- 兼容直接调用入口；正式询问已并入 TurnStart 的明置选择。
  return M.on_turn_start(room, player)
end

function M.on_turn_end(room, player)
  room:setPlayerMark(player, M.TURNS_MARK, (player:getMark(M.TURNS_MARK) or 0) + 1)
end

-- 汉晋不依赖上游四张野心家的固定国号，也不附加回复或补牌。
local function recruit(room, founder)
  local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
  local country = H.wildChooseKingdom(founder, founder.general)
  if not country then return end
  local join = "heg_rule_join_country:" .. founder.id .. "::" .. country
  for _, other in ipairs(room:getAlivePlayers()) do
    if other ~= founder and not other.dead and not other.surrendered and not other:isRemoved()
      and other:getMark("__heg_wild") == 0 and other:getMark("__heg_join_wild") == 0
      and other:getMark("__heg_construct_wild") == 0
      and not Exchange.isLordPosition(other, false) and not Exchange.isLordPosition(other, true) then
      local choice = room:askToChoice(other, {
        choices = {join, "Cancel"}, skill_name = "game_rule", prompt = "#wild_join-choose",
      })
      if choice == join then
        Deferred.clear(room, other)
        room:setPlayerMark(other, "__heg_join_wild", 1)
        room:setPlayerMark(founder, "__heg_construct_wild", 1)
        room:setPlayerProperty(other, "role_shown", true)
        room:setPlayerProperty(other, "role", country)
        room:setPlayerProperty(other, "kingdom", "wild")
        room:sendLog {type="#SuccessBuildCountry", from=founder.id, arg=country, arg2=other.general}
        Commander.queueFactionChange(room, other)
        Commander.flushConversions(room)
        return
      end
    end
  end
end

local function exposeAmbition(room, alive)
  local hidden = table.filter(alive, function(p)
    return p.general == "anjiang" and p:getMark("__heg_wild") == 1
  end)
  if #hidden == 0 then return false end
  room:sortByAction(hidden)
  room:setTag(ambitionTag, "show")
  local ok, err = pcall(function()
    for _, p in ipairs(hidden) do
      room:setPlayerMark(p, "_wild_final_end", 1)
      p:revealGeneral(false)
    end
    room:setTag(ambitionTag, "recruit")
    for _, p in ipairs(hidden) do
      if not p.dead and not p:isRemoved() and p.kingdom == "wild" then recruit(room, p) end
    end
  end)
  room:setTag(ambitionTag, nil)
  if not ok then error(err, 0) end
  return true
end

-- 汉晋模式接管上游 GeneralShown。先同步身份和首亮记录，保留上游
-- GeneralRevealed 的奖励。君主升变和人数超限已由汉晋规则单独结算。
function M.on_general_shown(room, player, data)
  if not player.dead and not room:getTag("TheFirstToShowRewarded") then
    room:setTag("TheFirstToShowRewarded", player.id)
  end
  if data.m and player:getMark("hasShownMainGeneral") == 0 then
    room:setPlayerMark(player, "hasShownMainGeneral", 1)
  end
  if player.kingdom == "wild" and not player.dead and player:getMark("_wild_gained") == 0 then
    H.wildChooseKingdom(player, data.m or data.d)
  elseif player:getMark("__heg_join_wild") == 0 and player:getMark("__heg_construct_wild") == 0 then
    if player:getMark("__heg_wild") == 0 then
      setPrivateRole(room, player, player.kingdom)
    elseif player.general == "anjiang" then
      setPrivateRole(room, player, player:getMark("__heg_kingdom"))
    end
  end

  -- 死亡翻牌和暴露野心由外层完成整批操作后统一判胜。普通明置只在
  -- 存活者均已定势力时检查，不使用含将旗加成或零值键的势力人数表。
  if player.dead or room:getTag(ambitionTag) or room:getTag("SkipGameRule") then return end
  if table.find(room.alive_players, function(p)
    return not p.surrendered and isUnknown(p.kingdom)
  end) then return end
  local winner = room:getGameMode():getWinner(player)
  if winner ~= "" then
    room:gameOver(winner)
    return true
  end
end

local function independentWild(p)
  return p.kingdom == "wild" and not p.tag.ziqiao_jiaping_country
    and p:getMark("__heg_join_wild") == 0 and p:getMark("__heg_construct_wild") == 0
end

--- 嘉平按归附记录、拉拢成功者按公开国号归并，独立野心家各自为一方。
--- 暗将只在已登记的预期势力与锚点一致时归并，unknown 不得互相算作同势力。
local function same_expected_faction(player, anchor, anchorKingdom)
  if player == anchor then return true end
  if anchor.tag.ziqiao_jiaping_country then
    return player.tag.ziqiao_jiaping_country == anchor.tag.ziqiao_jiaping_country
  end
  if player.kingdom == "wild" then
    return anchorKingdom == "wild" and not independentWild(player) and H.getKingdom(player) == H.getKingdom(anchor)
  end
  if isUnknown(player.kingdom) then
    local options = Deferred.options(player.room, player)
    if options ~= nil then
      -- 延迟确定势力且仍有多个候选时，不能替角色认定某一方；只有唯一
      -- 候选才可作为预期势力归并。
      if #options ~= 1 then return false end
      return options[1] ~= "wild" and options[1] == anchorKingdom
    end
    local expected = player:getMark("__heg_kingdom")
    return type(expected) == "string" and not isUnknown(expected)
      and expected ~= "wild" and expected == anchorKingdom
  end
  return player.kingdom == anchorKingdom
end

--- 已确定势力的角色保留现有势力。仍需确定势力的角色一并预演人数上限。
function M.get_winner(self, victim)
  local room = victim.room
  if room:getTag(ambitionTag) or (room:getTag("ziqiao_pending_lord_conversion") or 0) > 0 then return "" end
  local alive = table.filter(room.alive_players, function(player) return not player.surrendered end)
  if #alive == 0 then return "" end
  local anchor = table.find(alive, function(player) return not isUnknown(player.kingdom) end)
  if #alive > 1 then
    -- 全部暗置时不能把 unknown 当成一个共同势力。
    if anchor == nil or independentWild(anchor) then return "" end
    local unresolved, needsCapacity = 0, false
    for _, player in ipairs(alive) do
      if not same_expected_faction(player, anchor, anchor.kingdom) then return "" end
      -- 专属主将暴露时成为野心家，不占用副将势力的人数名额。
      if anchor.kingdom ~= "wild" and isUnknown(player.kingdom) and player:getMark("__heg_wild") ~= 1 then
        unresolved = unresolved + 1
        if not FaqRules.guaranteed_kingdom(room, player) then needsCapacity = true end
      end
    end
    if needsCapacity
      and FaqRules.count_kingdom(room, anchor.kingdom) + unresolved > FaqRules.max_kingdom_players(room) then
      return ""
    end
  end
  -- 只有通过初判才进入终局窗口。重新获取存活名单和势力，避免沿用暴露前的胜者。
  if exposeAmbition(room, alive) then return M.get_winner(self, victim) end
  anchor = anchor or alive[1]
  local kingdom = anchor.kingdom
  if isUnknown(kingdom) then
    if anchor:getMark("__heg_wild") == 1 then
      Deferred.clear(room, anchor)
      kingdom = "wild"
    elseif Deferred.pending(anchor) then
      local options = Deferred.options(room, anchor)
      if options and #options > 0 then
        local choice = options[1]
        if #options > 1 then
          local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
          choice = Selection.askKingdom(room, anchor, options)
        end
        if choice then
          Deferred.commit(room, anchor, choice)
          if not FaqRules.guaranteed_kingdom(room, anchor)
            and FaqRules.count_kingdom(room, choice, anchor) >= FaqRules.max_kingdom_players(room) then
            kingdom = "wild"
          else
            kingdom = choice
          end
          room:setPlayerProperty(anchor, "kingdom", kingdom)
          setPrivateRole(room, anchor, kingdom)
        end
      end
    end
    if isUnknown(kingdom) then kingdom = anchor:getMark("__heg_kingdom") end
  end

  if #alive > 1 then
    for _, player in ipairs(room.players) do
      if player.general == "anjiang" then
        room:setPlayerProperty(player, "general", player:getMark("__heg_general"))
      end
      if player.deputyGeneral == "anjiang" then
        room:setPlayerProperty(player, "deputyGeneral", player:getMark("__heg_deputy"))
      end
    end
  end
  if type(kingdom) ~= "string" or isUnknown(kingdom) or independentWild(anchor) then return alive end
  return table.filter(room.players, function(player)
    return not player.surrendered and same_expected_faction(player, anchor, kingdom)
  end)
end

return M
