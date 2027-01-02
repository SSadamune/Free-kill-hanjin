local Session = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.session"
local AbstractRoom = require "ltk.core.room.abstract_room"
local SlashUseTiming = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local EquipmentExchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.equipment_exchange"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local DebugMode = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.debug_mode"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
local Privileges = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.landlord_privileges"
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local Draft = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.draft"
local Opening = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.opening"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Pool = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_pool"
local Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
local Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local PairHp = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
local WildLord = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wild_lord"
local WeiHistory = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wei_history"
local WuHistory = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wu_history"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
local Variants = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.variants"
local KingdomSize = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.kingdom_size"
local RemovedTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local ActiveSkillLimits = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.active_skill_limits"
local MandatoryCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.mandatory_cards"
local FaqRules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faq_core_rules"
local SkillPrelight = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_prelight"
local Deferred = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom"
local TriggerSelection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local PromptSkip = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prompt_skip"
local TrickTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trick_targets"
local ReactiveReveal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.reactive_reveal"
local Junling = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.junling"
local Heg = require "packages.hegemony.util"
local W = require "ui_emu.preferences"
local M = {}

M.gamePropertiesQml = { url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/GameProperties.qml" }

-- 大小势力/玉玺公共查询：服务器与客户端都只在本模式安装。
function M.installRules()
  local getSettings = AbstractRoom.getSettings
  -- 原生将池在模式逻辑启动前构建，客户端的同名替换入口也读同一个键。
  function AbstractRoom:getSettings(key)
    if key == "enableFreeAssign" and Modes.isHanjin(getSettings(self, "gameMode")) then
      return Modes.debugEnabled(self) and not Modes.locksSelection(self)
    end
    if key == "disableSameConvert" then
      local mode = getSettings(self, "gameMode")
      if Modes.isHanjin(mode) then return not Modes.sameConvertEnabled(mode, self.settings._mode) end
    end
    return getSettings(self, key)
  end
  SkillPrelight.installRevealQuery()
  BattleRoyal.install()
  KingdomSize.install()
  Ascension.installFoundingCountries()
  FaqRules.install()
  Deferred.install()
  SlashUseTiming.installCardChecks(Adaptation.ignoreTimesCandidate)
  Junling.install()
end

local function getGeneral(name) return assert(Fk.generals[name], "Unknown general: " .. name) end

local function canPair(room, main, deputy)
  return Selection.canPair(room, main, deputy)
end

-- Before the server draws faction bans, reject pools that cannot support any
-- legal pair of factions. The server still checks its actual post-ban pool.
local function canDealLocked(name, settings, getSetting, config, rule)
  local scheme = settings.ziqiaoLockedBanScheme or {}
  local disabledPacks = getSetting("disabledPack") or {}
  local disabledGenerals = getSetting("disabledGenerals") or {}
  local modeDisabled = Fk.game_mode_disabled[name] or {}
  local hiddenPacks = settings.ziqiaoLockedHiddenPacks or {}
  local function allowed(name)
    local pack = Fk.generals[name].package.name
    local whitelist = (scheme.banPkg or {})[pack]
    return not table.contains(modeDisabled, pack)
      and not table.contains(disabledPacks, pack)
      and not table.contains(hiddenPacks, pack)
      and not table.contains(scheme.banCardPkg or {}, pack)
      and (whitelist == nil or table.contains(whitelist, name))
      and not table.contains((scheme.normalPkg or {})[pack] or {}, name)
      and not table.contains(disabledGenerals, name)
  end

  local names = {}
  for name, general in pairs(Fk.generals) do
    if not general.hidden and not general.total_hidden and not Commander.isRetinue(name) and allowed(name) then
      table.insert(names, name)
    end
  end
  local guestReplacement = getSetting(Guest.settingKey) ~= false
  local plan = Versions.planPool(settings.playerNum, names, nil, 0, function() return {} end, getGeneral,
    { candidates = config.candidates, limit = #config.candidates, guestReplacement = guestReplacement })
  plan.kept = table.filter(plan.kept, allowed)
  return Locked.canDeal(plan, settings.playerNum, not Modes.sameConvertEnabled(name, settings._mode), guestReplacement, rule,
    getSetting(Locked.extraOffersKey))
end

-- Reserve a legal pair for every seat, then fill the remaining offers without duplicates.
local function deal(room, players, count)
  local pool = table.simpleClone(room.general_pile)
  room:shuffleTable(pool)
  local offers = {}
  count = math.min(count, #pool // #players)
  assert(count >= 2, "Not enough generals for all national-war players")
  for _, player in ipairs(players) do
    local main, deputy
    for _, a in ipairs(pool) do
      for _, b in ipairs(pool) do
        if canPair(room, a, b) then main, deputy = a, b; break end
      end
      if main then break end
    end
    assert(main, "Not enough legal general pairs after faction bans")
    offers[player] = { main, deputy }
    table.removeOne(pool, main)
    table.removeOne(pool, deputy)
  end
  for _, player in ipairs(players) do
    for _ = 3, count do table.insert(offers[player], table.remove(pool)) end
    room:shuffleTable(offers[player])
  end
  room.general_pile = pool
  return offers
end

local function killReward(room, victim, killer)
  if require("packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_jin040").reward(room, victim, killer) then return 3 end
  local times = 1 + (room:getBanner("additional_reward") or 0)
  if killer.kingdom == "wild" and (WildLord.isPublicMember(killer) or
      (killer:getMark("__heg_construct_wild") == 0 and killer:getMark("__heg_join_wild") == 0)) then
    return times * 3
  end
  if Heg.compareKingdomWith(killer, victim) then return nil end
  local Counts = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_qun"
  return Counts.withPhysicalCount(room, function()
    return times * (Heg.getSameKingdomPlayersNum(room, victim) + 1)
  end)
end

function M.create(base, name)
  local locked = Modes.isLocked(name)
  local fixedCapacity = Locked.roomSizes[name]
  local maxOffers = locked and 6 or 12
  local defaultOffers = locked and 5 or 7
  local function offerCount(value, minimum)
    return math.max(minimum, math.min(math.floor(tonumber(value) or defaultOffers), maxOffers))
  end
  local collection = name == Modes.collection or locked
  local function resolveSettings(getSetting)
    if collection then
      return Ban.resolveCollectionSettings(getSetting, locked and name ~= Modes.locked)
    end
    return Ban.resolveSettings(getSetting)
  end
  local countIn = base.countInFunc
  if locked or name == Modes.free then
    countIn = function(self, room)
      if room:getTag("ziqiao_locked_start_rejected") then return false end
      if locked then return Locked.matchesPlayerCount(#room.players, Locked.roomRule(room)) end
      return base.countInFunc(self, room)
    end
  end
  local function rejectLockedStart(room, message)
    room:setTag("ziqiao_locked_start_rejected", true)
    room:sendLog { type = message, toast = true }
    room:gameOver("")
  end
  local function getLogic()
    local parent = base.logic()
    local logic = parent:subclass("ZiqiaoHegLogic")
    Opening.install(logic)
    function logic:trigger(event, target, data, refreshOnly)
      -- 死亡翻牌仍须更新牌面和势力。引擎派发延迟时机时，已死亡的角色不生成「明置后」。
      if event == fk.GeneralRevealed and target and target.dead then return false end
      if event == fk.GameFinished then
        Session.finish(self.room, data.players)
        -- 初始化中止时可能还没有当前角色，引擎无法从该角色开始遍历触发技。
        if not self.room.current then return false end
      end
      if event == fk.TargetConfirming then TrickTargets.record(target, data) end
      if not refreshOnly then ReactiveReveal.prepare(self.room, event) end
      return parent.trigger(self, event, target, data, refreshOnly)
    end
    if locked then
      function logic:run()
        local room = self.room
        if not Locked.matchesPlayerCount(#room.players, Locked.roomRule(room)) then
          Session.consume(room)
          return rejectLockedStart(room, "#ZiqiaoLockedWrongPlayerCount")
        end
        if Locked.isHumanVsAI(room) and not Locked.hasBothSides(room) then
          Session.consume(room)
          return rejectLockedStart(room, "#ZiqiaoLockedMissingHumanOrRobot")
        end
        return parent.run(self)
      end
    end
    function logic:chooseGenerals()
      local room = self.room
      Variants.apply(room)
      local lockedSelection = Modes.locksSelection(room)
      local pick = function(list, n) return room:tableRandomPick(list, n) end
      Discard.install()
      Discard.reset(room)
      -- Retinues are granted by the commander rules, never dealt as normal generals.
      Commander.excludeRetinuesFromPile(room)
      local hermits = Hermit.extract(room, locked)
      if lockedSelection then table.removeOne(hermits, Hermit.ys006) end
      local previous = Session.consume(room)
      local cap = Locked.isHumanVsAI(room) and 0 or math.min(room:getSettings("ziqiao_wild_count") or 4, 12)
      -- BAN-001 input is the host's candidate selection, never the pile.
      local config = resolveSettings(function(key) return room:getSettings(key) end)
      room:setBanner("ziqiao_candidate_kingdoms", config.candidates)
      room:setBanner("ziqiao_kingdom_limit", config.limit)
      room:setTag("ziqiao_candidate_kingdoms", config.candidates)
      room:setTag("ziqiao_kingdom_limit", config.limit)
      -- The shared version plan owns the wild cap, the four-player replacement
      -- rule and loyalty-version faction filtering. Guest factions resolve on
      -- top of its kept list.
      local plan = Versions.plan(room, room.general_pile, previous, cap, pick, getGeneral,
        { candidates = config.candidates, limit = config.limit, guestReplacement = Guest.replacementEnabled(room) })
      local minOffers = locked and 2 or config.limit + 1
      local count = offerCount(room:getSettings("ziqiao_offer_count"), minOffers)
      local offers, assigned
      if lockedSelection then
        if not locked and #plan.allowed * Ban.populationLimit(#room.players) < #room.players then
          return rejectLockedStart(room, "#ZiqiaoInsufficientKingdomSlots")
        end
        plan.kept = table.filter(plan.kept, function(name)
          return not table.contains(room.disabled_generals, name)
            and not table.contains(room.disabled_packs, getGeneral(name).package.name)
        end)
        local actualCount
        offers, assigned, actualCount = Locked.deal(room, plan, count)
        if not offers then
          return rejectLockedStart(room, "#ZiqiaoLockedInsufficientGenerals")
        end
        if actualCount < count then
          room:sendLog { type = "#ZiqiaoLockedFewerOffers", arg = tostring(actualCount) }
        end
        if locked then room:setTag("ziqiao_rotation_banned_kingdoms", plan.rotationBans) end
      end
      room:setBanner("all_kingdoms", plan.allowed)
      room:setBanner("ziqiao_banned_kingdoms", plan.banned)
      if table.contains(hermits, Hermit.ys006) then Hermit.reserve(room, plan) end
      local built = Pool.resolve(room, plan)
      Pool.apply(room, built)
      -- Also hide banned/excluded generals from same-name conversion and later random general requests.
      room:setTag("ziqiao_excluded_generals", built.excluded)
      local wildBanned = plan.wild_banned
      room:setBanner("ziqiao_wild_generals_banned", wildBanned)
      local translated = function(list) return table.concat(table.map(list, function(k) return Fk:translate(k) end), "/") end
      local bannedLabel = #plan.banned > 0 and translated(plan.banned) or "无"
      room:sendLog {
        type = wildBanned and "#ZiqiaoFactionBanNoWild" or "#ZiqiaoFactionBan",
        arg = bannedLabel,
        arg2 = translated(plan.allowed),
      }
      local lord = room:getLord()
      room:setCurrent(lord)
      lord.role = "hidden"
      if lockedSelection then
        for _, player in ipairs(room.players) do
          for _, general in ipairs(offers[player]) do table.removeOne(room.general_pile, general) end
        end
      else
        offers = deal(room, room.players, count)
      end
      Draft.deal(room, offers, hermits)
      -- Per-game audit of voluntary re-draws and failed replacements.
      room:setTag("ziqiao_guest_redraws_v1", {})
      room:setTag("ziqiao_guest_redraw_failures_v1", {})
      local landlord = locked and Locked.isLandlord(room) and room.players[1]
      if landlord then Privileges.prepare(room, assigned[room.players[2]]) end
      local answers, kingdoms, fallbacks, deferredKingdoms, extraSkill = Selection.choose(
        room, room.players, offers, assigned, Deferred.enabled(room))
      room.ziqiaoDraftWildFactions = nil
      local freeAssign = Selection.freeAssign(room)
      local unused, selected = {}, {}
      for _, player in ipairs(room.players) do table.insertTable(unused, offers[player]) end
      -- Resolve all normal results before any ensureFree call can change a
      -- shared name's stored affiliations.
      local normalPairs = {}
      for _, player in ipairs(room.players) do
        local answer = answers[player]
        normalPairs[player] = Guest.pairKingdoms(room, answer[1], answer[2], nil, player)
      end
      for _, player in ipairs(room.players) do
        local answer = answers[player]
        local main, deputy = answer[1], answer[2]
        local kingdom = kingdoms[player]
        local freeAssigned = freeAssign and not table.contains(fallbacks, player.id)
        local normal = normalPairs[player]
        local freeFallback = freeAssign and #normal == 0
        local legal = normal
        if freeFallback then
          legal = Guest.freePairKingdoms(room, main, deputy)
          if #legal == 0 then legal = { Guest.fallbackKingdom(room) } end
        end
        if not table.contains(legal, kingdom) then kingdom = legal[1] end
        -- Keep a normally resolved guest faction intact; only fill missing data
        -- when free assignment had to fall back outside the normal rule.
        if freeFallback then Guest.ensureFree(room, { main, deputy }) end
        Guest.recordEntry(room, main, kingdom, player)
        Guest.recordEntry(room, deputy, kingdom, player)
        selected[main], selected[deputy] = true, true
        for _, name in ipairs({ main, deputy }) do
          local original = table.find(unused, function(n)
            if freeAssigned then return n == name end
            return n == name or not room:getSettings("disableSameConvert") and getGeneral(n).trueName == getGeneral(name).trueName
          end)
          if original then
            table.removeOne(unused, original)
          elseif not freeAssigned then
            assert(false, "Selected generals must consume different offered cards")
          else
            -- An outside free-assigned card must not stay drawable from the pile.
            Hermit.take(room, name)
          end
        end
        room:setPlayerGeneral(player, main, true)
        room:setDeputyGeneral(player, deputy)
        room:setPlayerMark(player, "__heg_general", main)
        room:setPlayerMark(player, "__heg_deputy", deputy)
        if getGeneral(main).kingdom == "wild" then room:setPlayerMark(player, "__heg_wild", 1) end
        room:setPlayerGeneral(player, "anjiang", true)
        room:setDeputyGeneral(player, "anjiang")
        room:setPlayerMark(player, "__heg_kingdom", kingdom)
        room:setPlayerMark(player, "__heg_init_kingdom", kingdom)
        -- 延迟确定势力：选将只记录候选，首次明置（或效果要求）时再询问。
        if deferredKingdoms and deferredKingdoms[player] then
          Deferred.store(room, player, deferredKingdoms[player])
        end
      end
      room:setTag("ziqiao_selection_fallbacks", fallbacks)
      -- Under free assignment a selected exact card may have come from another
      -- player's offers; never put any selected card back into the general pile.
      if freeAssign then unused = Selection.pruneUnused(unused, selected) end
      if landlord then Privileges.reserve(room, landlord, offers[landlord], unused, extraSkill) end
      Hermit.returnUnused(room, unused)
      room:setBanner("ziqiao_selection_finished", true)
    end
    -- 开局体力上限：引擎（上游 HegLogic:broadcastGeneral）按双将组合写入
    -- maxHp / hp / HalfMaxHpLeft。这里锁定每张开局武将牌的单独阴阳鱼数，
    -- 再应用开局组合结果，不等待明置。升变仍走公共流程，读取锁定值。
    local baseBroadcastGeneral = parent.broadcastGeneral
    function logic:broadcastGeneral()
      if baseBroadcastGeneral then baseBroadcastGeneral(self) end
      local room = self.room
      if locked then Locked.publishOpeningKingdoms(room) end
      PairHp.lock_opening(room)
      for _, player in ipairs(room.players) do
        PairHp.apply_start(room, player)
      end
      if locked and Locked.isLandlord(room) then
        local first = room.players[1]
        local adjusted = Locked.adjusted(nil, first)
        room:setPlayerProperty(first, "maxHp", adjusted.maxHp)
        room:setPlayerProperty(first, "hp", adjusted.hp)
      end
    end
    function logic:attachSkillToPlayers()
      parent.attachSkillToPlayers(self)
      local room = self.room
      -- 等候室收到 StartGame 后才创建技能栏。随武将技能发送，首局和续局都能收到合纵。
      for _, player in ipairs(room.players) do
        player:addFakeSkill("ziqiao__alliance")
      end
      if Modes.debugEnabled(room) then DebugMode.attach(room) end
      if locked and Locked.isLandlord(room) then
        local landlord = room.players[1]
        if room:getSettings(Locked.skillsKey) ~= false then
          room:handleAddLoseSkills(landlord, { "m_feiyang", "m_bahu" }, nil, false)
        end
        if room:getSettings(Locked.wildMarkKey) == true then Heg.addHegMark(landlord, "wild") end
        Privileges.attach(room, landlord)
      end
    end
    -- 长驱需要的“本回合实际伤害目标”由模式级全局记录器提供，必须在第一个事件
    -- 之前安装；与长驱武将是否已选、明置或之后换将无关。
    local baseStart = parent.start or GameLogic.start
    function logic:start()
      local room = self.room
      -- 本体回房时会先清除客户端的机器人席位。以本局实际名单开局，覆盖服务端仍保留机器人等续局情况。
      room:doBroadcastNotify("ZiqiaoStartRoster", table.map(room.players, function(player)
        local native = player._splayer
        return { player.id, native:getScreenName(), native:getAvatar(), false, native:getTotalGameTime() }
      end))
      require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai").install(self.room)
      room:addRequestHandler("AskForResponseCard", require "packages.ziqiao_hanjin.pkg.ziqiao_mode.response_card")
      if collection then
        local settings = self.room.settings
        settings._mode = settings._mode or {}
        settings._mode.generalTimeout = settings._mode.generalTimeout or Selection.defaultTimeout
        if locked then settings._mode.enableFreeAssign = false end
      end
      RemovedTargets.installServer(self.room)
      TriggerSelection.install(self.room)
      require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.invocation_log").install(self.room)
      PromptSkip.installServer(self.room)
      MandatoryCards.install(self.room)
      FaqRules.installServer(self.room)
      Ascension.installTurnReveal()
      require("packages.ziqiao_hanjin.pkg.ziqiao_generals.util.mifuren_reveal").install(self.room)
      require("packages.ziqiao_hanjin.pkg.ziqiao_bingqing.hufen").reveal.install(self.room)
      Fk.skill_skels.ziqiao__skill_shu036_1.install(self.room)
      require("packages.ziqiao_hanjin.pkg.ziqiao_bingqing.bajia").reveal.install(self.room)
      require("packages.ziqiao_hanjin.pkg.ziqiao_sp.common").firstReveal.install(self.room)
      SkillPrelight.installServer(self.room)
      -- 普通出牌请求的主动技次数声明在 useSkill 前统一校验；只安装到本房间。
      ActiveSkillLimits.installServer(self.room)
      SlashUseTiming.installServer(self.room)
      EquipmentExchange.installServer(self)
      self.room:addSkill(WeiHistory.HISTORY_SKILL)
      self.room:addSkill(WeiHistory.WEIKUI_DISTANCE_SKILL)
      WuHistory.installServer(self.room)
      self.room:addSkill(WuHistory.HISTORY_SKILL)
      self.room:addSkill(WuHistory.DISTANCE_SKILL)
      self.room:addSkill("ziqiao__wu_turn_effects")
      self.room:addSkill("ziqiao__wu_dimeng_expiry")
      self.room:addSkill("ziqiao__zongheng_rule")
      self.room:addSkill("ziqiao__sp_rules")
      self.room:addSkill("#ziqiao_prompt_skip_rule")
      self.room:addSkill("#ziqiao_initial_prelight")
      self.room:addSkill("#ziqiao_machine_doom")
      self.room:addSkill("#ziqiao_minsi_display")
      require("packages.ziqiao_hanjin.pkg.ziqiao_buchen.card_marks").install(self.room)
      self.room:addSkill("#ziqiao_buchen_card_marks")
      self.room:addSkill("ziqiao__shu_lieyong_bonus")
      self.room:addSkill("ziqiao__shu_state_rule")
      self.room:addSkill("ziqiao__shu_savage_rule")
      self.room:addSkill("ziqiao__shu_tieqi_invalidity")
      self.room:addSkill("ziqiao__qun_dying_rule")
      self.room:addSkill("ziqiao__qun_cards_rule")
      self.room:addSkill("ziqiao__qun_damage_history")
      self.room:addSkill("ziqiao__qun_control_rule")
      self.room:addSkill("ziqiao__qun_duanchang_rule")
      self.room:addSkill("ziqiao__jin_resources_rule")
      self.room:addSkill("ziqiao__jin_deck_rule")
      self.room:addSkill("ziqiao__jin_information_rule")
      self.room:addSkill("#ziqiao_pindian_display")
      self.room:addSkill("#ziqiao_discard_turn")
      self.room:addSkill("ziqiao__jin_adaptation_rule")
      self.room:addSkill("#ziqiao_card_materials")
      self.room:addSkill("ziqiao__jin_sources_rule")
      self.room:addSkill("ziqiao__zhen_shi_history_rule")
      require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_sources").install(self.room)
      require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.tieqi").install(self.room)
      require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.qun_duanchang").install(self.room)
      require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pojun").install(self.room)
      require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards").install()
      self.room:addSkill("ziqiao__skill_jin022b_range")
      self.room:addSkill("ziqiao__general_card_skills_rule")
      self.room:addSkill("ziqiao__lord_flag_display")
      self.room:addSkill("ziqiao__em_jin001_double_rule")
      self.room:addSkill("ziqiao__linxiao_yuyu_rule")
      self.room:addSkill("ziqiao__dual_mount_rule")
      self.room:addSkill("ziqiao__faction_trick_rule")
      self.room:addSkill("ziqiao__luoshui_rule")
      self.room:addSkill("ziqiao__removed_player_rule")
      self.room:addSkill("ziqiao__zhoujun_turn_bonus")
      self.room:addSkill("ziqiao__bian_rules")
      require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as").installServer(self.room)
      require("packages.ziqiao_hanjin.pkg.ziqiao_generals.util.bian_common").installServer(self.room)
      self.room:addSkill("ziqiao__quan_rules")
      -- 阶段效果只管理原版合纵按钮。明置后的身份与判胜由汉晋规则统一处理，
      -- 避免上游遍历人数表首项判胜或在死者只翻出主将时直接结束游戏。
      for _, event in ipairs({ fk.EventPhaseStart, fk.EventPhaseEnd, fk.GeneralShown }) do
        self.skill_table[event] = table.filter(self.skill_table[event] or {}, function(skill)
          return skill:getSkeleton().name ~= "heg_rule"
        end)
      end
      -- 晋将公开用牌历史：仅汉晋模式安装，供武库及客户端公开读取。
      local JinHistory = Fk.skills["#ziqiao_zhen_shi_jin_history"]
      if JinHistory ~= nil then self.room:addSkill(JinHistory) end
      local RetinueSources = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources"
      RetinueSources.ensureRule(self.room)
      if baseStart then return baseStart(self) end
    end
    return logic
  end

  local function modeOf(uiSettings)
    return (uiSettings and uiSettings._mode) or {}
  end

  local settings = collection and {} or table.clone(base.ui_settings)
  for _, group in ipairs(settings) do
    group._children = table.filter(group._children, function(item)
      return item._settingsKey ~= "notBanToFourKingdoms" and item._settingsKey ~= "old_battle_royal"
    end)
  end
  if name == Modes.free then
    local additional = table.find(settings, function(group) return group.title == "hegemony_additional_rule" end)
    local special = table.find(settings, function(group) return group.title == "hegemony_special_rule" end)
    local merged = { title = "ziqiao_additional_rules" }
    table.insertTable(merged, additional._children)
    table.insertTable(merged, special._children)
    table.insert(merged, W.SwitchRow {
      _settingsKey = Variants.key, title = "ziqiao_wolves",
      value = function(settings) return modeOf(settings)[Variants.key] == true end,
    })
    table.insert(merged, W.SwitchRow {
      _settingsKey = Modes.sameConvertSetting, title = Modes.sameConvertSetting,
      subTitle = "help: " .. Modes.sameConvertSetting,
      value = function(settings) return Modes.sameConvertEnabled(name, modeOf(settings)) end,
    })
    settings[table.indexOf(settings, additional)] = W.PreferenceGroup(merged)
    table.removeOne(settings, special)
  end
  local function uiKingdomLimit(settings)
    local mode = modeOf(settings)
    if collection then
      return resolveSettings(function(key) return mode[key] end).limit
    end
    return math.max(1, math.min(mode[Ban.limitKey] or Ban.defaultRoomLimit, Ban.candidateCount(mode)))
  end

  local function uiMinOffers(settings)
    return locked and 2 or uiKingdomLimit(settings) + 1
  end

  local function ruleSwitch(key, enabledHelp, disabledHelp)
    return W.SwitchRow {
      _settingsKey = key, title = key,
      value = function(uiSettings) return modeOf(uiSettings)[key] ~= false end,
      subTitle = function(uiSettings)
        return modeOf(uiSettings)[key] ~= false and enabledHelp or disabledHelp
      end,
    }
  end

  local candidateSpec = { title = "ziqiao_candidate_kingdoms" }
  if collection then candidateSpec.subTitle = "ziqiao_collection_candidates_help" end
  local candidateSwitches = collection and Ban.optionalCollectionKingdoms or Ban.kingdoms
  for _, kingdom in ipairs(candidateSwitches) do
    table.insert(candidateSpec, W.SwitchRow {
      _settingsKey = Ban.candidatePrefix .. kingdom,
      title = function() return Ban.kingdomLabel(kingdom) .. "势力" end,
      value = function(uiSettings)
        if collection then return modeOf(uiSettings)[Ban.candidatePrefix .. kingdom] ~= false end
        return Ban.candidateValue(modeOf(uiSettings), kingdom)
      end,
    })
  end
  -- RoomInfoContainer lists direct children only. The group carries the
  -- display value, while its nested switches keep their original settings.
  local candidateGroup = W.PreferenceGroup(candidateSpec)
  candidateGroup._qml = { url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/CandidateGroup.qml" }
  candidateGroup._settingsKey = "ziqiao_candidate_summary"
  candidateGroup.value = function(uiSettings)
    if collection then
      local conf = modeOf(uiSettings)
      local candidates = resolveSettings(function(key) return conf[key] end).candidates
      return table.concat(table.map(candidates, Ban.kingdomLabel), "、")
    end
    local names = {}
    for _, kingdom in ipairs(Ban.kingdoms) do
      if Ban.candidateValue(modeOf(uiSettings), kingdom) then
        table.insert(names, Ban.kingdomLabel(kingdom))
      end
    end
    return table.concat(names, "、")
  end
  local candidateSettings = { candidateGroup }
  if name == Modes.collection then
    table.insert(candidateSettings, ruleSwitch(Ban.enabledKey, "help: " .. Ban.enabledKey,
      "ziqiao_faction_ban_disabled_help"))
  elseif not collection then
    table.insert(candidateSettings, W.SpinRow {
      _settingsKey = Ban.limitKey, title = Ban.limitKey,
      from = Ban.minimumRoomLimit, to = Ban.maximumRoomLimit,
      value = function(uiSettings)
        return math.max(Ban.minimumRoomLimit, math.min(Ban.maximumRoomLimit,
          modeOf(uiSettings)[Ban.limitKey] or Ban.defaultRoomLimit))
      end,
    })
  end
  table.insert(candidateSettings, ruleSwitch(Guest.settingKey, "help: " .. Guest.settingKey,
    "ziqiao_guest_replacement_disabled_help"))
  table.insert(settings, W.PreferenceGroup(candidateSettings))

  local selectionSettings = W.PreferenceGroup {
    selectionSettings = true,
    W.SpinRow {
      _settingsKey = "ziqiao_offer_count", title = "ziqiao_offer_count",
      from = uiMinOffers,
      to = maxOffers,
      editable = true,
      value = function(settings)
        return offerCount(modeOf(settings).ziqiao_offer_count, uiMinOffers(settings))
      end,
    },
    W.SpinRow {
      _settingsKey = "generalTimeout", title = "Choose General timeout",
      from = 10, to = 300,
      editable = true,
      value = function(settings)
        return modeOf(settings).generalTimeout or Selection.defaultTimeout
      end,
    },
  }
  selectionSettings._qml = M.gamePropertiesQml
  local ruleSettings = { title = name == Modes.free and "ziqiao_basic_rules" or "ziqiao_rule_settings" }
  local function addChoice(spec)
    local row = W.ComboRow(spec)
    row._qml = { url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ModeChoiceRow.qml" }
    table.insert(ruleSettings, row)
  end
  if name == Modes.free or name == Modes.humanVsAI then
    addChoice {
      _settingsKey = FaqRules.seatLuckSetting, title = FaqRules.seatLuckSetting,
      subTitle = name == Modes.free and "ziqiao_free_late_seat_help" or nil,
      model = { FaqRules.seatLuckNone, FaqRules.seatLuckCard, FaqRules.seatDianhou },
      value = function(settings)
        return FaqRules.seat_compensation(modeOf(settings)[FaqRules.seatLuckSetting])
      end,
    }
  end
  if name == Modes.humanVsAI then
    addChoice {
      _settingsKey = Locked.hostilityKey, title = Locked.hostilityKey,
      model = Locked.hostilityOptions,
      value = function(settings) return Locked.hostilityOption(modeOf(settings)[Locked.hostilityKey]) end,
    }
  end
  if not locked then
    local function lordPolicy(settings)
      return Ascension.lord_policy(name, modeOf(settings)[Ascension.lordSetting])
    end
    local function lordHelp(settings)
      return "help: " .. lordPolicy(settings)
    end
    if collection then
      table.insert(ruleSettings, W.SwitchRow {
        _settingsKey = Ascension.lordSetting, title = "ziqiao_lord_ascension",
        subTitle = lordHelp,
        value = function(settings) return lordPolicy(settings) == Ascension.lordEnabled end,
      })
    else
      addChoice {
        _settingsKey = Ascension.lordSetting, title = "ziqiao_lord_ascension",
        model = { Ascension.lordEnabled, Ascension.lordFirstOnly, Ascension.lordDisabled, Ascension.lordByBanScheme },
        showChoiceInHelp = true,
        value = lordPolicy,
      }
    end
    table.insert(ruleSettings, W.SpinRow {
      _settingsKey = "ziqiao_wild_count", title = "ziqiao_wild_count", from = 0,
      to = 12,
      value = function(settings)
        local value = (settings._mode or {}).ziqiao_wild_count
        return value == nil and 4 or value
      end,
    })
  end
  if locked then
    if Locked.supportsOpeningKingdom(name) then
      table.insert(ruleSettings, W.SwitchRow {
        _settingsKey = Locked.openingKingdomKey, title = Locked.openingKingdomKey,
        subTitle = "help: " .. Locked.openingKingdomKey,
        value = function(settings) return modeOf(settings)[Locked.openingKingdomKey] == true end,
      })
    end
    table.insert(ruleSettings, W.SwitchRow {
      _settingsKey = BattleRoyal.settingKey, title = BattleRoyal.settingKey,
      value = function(settings) return modeOf(settings)[BattleRoyal.settingKey] == true end,
    })
  elseif not collection then
    addChoice {
      _settingsKey = Modes.declarationSetting, title = Modes.declarationSetting,
      model = { Modes.afterSelection, Modes.whenNeeded, Modes.assignedKingdom },
      showChoiceInHelp = true,
      value = function(settings)
        local mode = modeOf(settings)
        return Modes.declarationPolicy(mode[Modes.declarationSetting], mode[Modes.legacyDeferSetting])
      end,
    }
  end
  table.insert(settings, 1, W.PreferenceGroup(ruleSettings))
  table.insert(settings, 2, selectionSettings)
  if name == Modes.landlord then
    table.insert(settings, 3, W.PreferenceGroup {
      title = "ziqiao_landlord_privileges",
      W.SpinRow {
        _settingsKey = Locked.extraOffersKey, title = Locked.extraOffersKey,
        from = 0, to = Locked.maxExtraOffers, editable = true,
        value = function(settings) return Locked.extraOfferCount(modeOf(settings)[Locked.extraOffersKey]) end,
      },
      W.SwitchRow {
        _settingsKey = Locked.skillsKey, title = Locked.skillsKey,
        value = function(settings) return modeOf(settings)[Locked.skillsKey] ~= false end,
      },
      W.SwitchRow {
        _settingsKey = Locked.wildMarkKey, title = Locked.wildMarkKey,
        value = function(settings) return modeOf(settings)[Locked.wildMarkKey] == true end,
      },
      W.SwitchRow {
        _settingsKey = Locked.extraSkillKey, title = Locked.extraSkillKey,
        subTitle = "help: " .. Locked.extraSkillKey,
        value = function(settings) return modeOf(settings)[Locked.extraSkillKey] == true end,
      },
    })
    table.insert(settings, 4, W.PreferenceGroup {
      title = "ziqiao_farmer_privileges",
      W.SwitchRow {
        _settingsKey = Locked.dianhouKey, title = Locked.dianhouKey,
        value = function(settings) return modeOf(settings)[Locked.dianhouKey] == true end,
      },
      W.SwitchRow {
        _settingsKey = Locked.retinueKey, title = Locked.retinueKey,
        subTitle = "help: " .. Locked.retinueKey,
        value = function(settings) return modeOf(settings)[Locked.retinueKey] == true end,
      },
      W.SwitchRow {
        _settingsKey = Locked.shareHandKey, title = Locked.shareHandKey,
        value = function(settings) return modeOf(settings)[Locked.shareHandKey] == true end,
      },
    })
  end
  local intro = W.PreferenceGroup {
    description = function() return Fk:translate(":" .. name) end,
    modeName = name, lockedMode = locked, fixedCapacity = fixedCapacity or 0,
  }
  intro._qml = { url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ModeIntro.qml" }
  table.insert(settings, 1, intro)
  local whitelist = { "ziqiao_generals", "ziqiao_bingqing", "ziqiao_buchen", "ziqiao_zongheng", "ziqiao_sp", "ziqiao_cards", "ziqiao_mode" }
  for _, packageName in ipairs({ "ziqiao_miaoxian", "ziqiao_yinshi" }) do
    if Fk.packages[packageName] then table.insert(whitelist, packageName) end
  end
  return fk.CreateGameMode {
    name = name, minPlayer = locked and Locked.minPlayers or base.minPlayer,
    maxPlayer = locked and Locked.maxPlayers or base.maxPlayer,
    playerNums = fixedCapacity and { fixedCapacity } or nil,
    main_mode = base.main_mode, rule = Commander.RULE_SKILL, logic = getLogic,
    whitelist = whitelist, ui_settings = settings,
    winner_getter = Ascension.get_winner, surrender_func = base.surrenderFunc,
    get_adjusted = locked and Locked.adjusted or nil,
    is_counted = countIn,
    reward_punish = function(self, victim, killer)
      local room = victim.room
      if killer then
        local death = room.logic:getCurrentEvent():findParent(GameEvent.Death, true)
        if death and (death.data.extra_data or {}).ignorePunishment then return end
        if not killer.dead and killer.kingdom ~= "unknown" then
          local count = killReward(room, victim, killer)
          if count then
            room:setPlayerMark(killer, "ziqiao_baoshi_reward", 1)
            killer:drawCards(count, "kill")
          else
            room:setPlayerMark(killer, "ziqiao_baoshi_punishment", 1)
            killer:throwAllCards("he")
          end
        end
      end
    end,
    friend_enemy_judge = base.friendEnemyJudge,
    feasible = function(self, settings)
      if not GameMode.feasible(self, settings) then return false end
      local function getSetting(key)
        if settings._mode and settings._mode[key] ~= nil then return settings._mode[key] end
        if settings._game and settings._game[key] ~= nil then return settings._game[key] end
        return settings[key]
      end
      local rule = Locked.ruleForMode(name, getSetting(Locked.ruleKey))
      if locked and not Locked.matchesPlayerCount(settings.playerNum, rule) then
        return false
      end
      local valid, config = pcall(resolveSettings, getSetting)
      if not valid or (locked and not canDealLocked(name, settings, getSetting, config, rule)) then return false end
      if name == Modes.free and getSetting(Modes.declarationSetting) == Modes.assignedKingdom
        and config.limit * Ban.populationLimit(settings.playerNum) < settings.playerNum then return false end
      local generals, cards = 0, 0
      for _, name in ipairs(self.whitelist) do
        local pack = Fk.packages[name]
        if pack then
          generals = generals + #table.filter(pack.generals, function(g)
            return not Commander.isRetinue(g.name)
          end)
          cards = cards + #pack.cards
        end
      end
      -- Empty formal content is intentional. Do not silently borrow reference generals/cards.
      return generals >= settings.playerNum * 2 and cards >= settings.playerNum * 4
    end,
    build_draw_pile = function(self)
      local draw, void = GameMode.buildDrawPile(self)
      local room = Fk:currentRoom()
      -- 整包被禁时原生不会登记其中的实体牌。调试局两端均将这些牌置于游戏外。
      if Modes.debugEnabled(room) and table.contains(room.disabled_packs, "ziqiao_cards") then
        for _, card in ipairs(Fk.packages.ziqiao_cards.cards) do table.insert(void, card.id) end
      end
      -- Candidate-excluded factions are as unavailable as banned factions for
      -- faction equipment/tricks, even when |C| <= L means no additional bans.
      local allowed = room:getBanner("all_kingdoms") or {}
      local unavailable = table.filter(Ban.kingdoms, function(kingdom)
        return not table.contains(allowed, kingdom)
      end)
      return Cards.apply(room, draw, void, unavailable)
    end,
  }
end

return M
