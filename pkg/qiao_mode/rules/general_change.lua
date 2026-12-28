-- 汉晋通用“变更武将”入口。已确认规则：同势力三候选、明置加入、不先亮旧暗将、
-- 不触发“明置武将牌后”、不重算体力；禁选/君主/野心家与客将按公开登记判断。
local Identity = require "packages.qiao.pkg.qiao_mode.rules.special_identity"
local Hermit = require "packages.qiao.pkg.qiao_yinshi.catalog"
local M = {}

local Ban = require "packages.qiao.pkg.qiao_mode.rules.faction_ban"
local Versions = require "packages.qiao.pkg.qiao_mode.rules.general_versions"
local CardState = require "packages.qiao.pkg.qiao_mode.rules.general_card_state"
local CardSkills = require "packages.qiao.pkg.qiao_mode.rules.general_card_skills"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local Discard = require "packages.qiao.pkg.qiao_mode.rules.general_discard"
local Wei = require "packages.qiao.pkg.qiao_generals.util.zhen_shi_lord_wei"
local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local Commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"

local completion_listeners = {}

function M.addCompletionListener(fn)
  assert(type(fn) == "function", "Change completion listener must be a function")
  table.insertIfNeed(completion_listeners, fn)
  return fn
end

local function notifyCompletion(room, context)
  for _, listener in ipairs(completion_listeners) do
    listener(room, context)
  end
end

local function kingdomOf(player)
  local kingdom = player:getMark("__heg_kingdom")
  if type(kingdom) ~= "string" or kingdom == "" or kingdom == "unknown" then
    kingdom = player.kingdom
  end
  if kingdom == "wild" and player:getMark("__heg_wild") ~= 1 then
    -- 优先用转野当时的归属。旧局未记录时沿用国战的初始归属回退。
    local departed = player.tag.qiao_departed_kingdom or player:getMark("__heg_init_kingdom")
    if Ban.isKnown(departed) then return departed end
  end
  return kingdom
end

-- A candidate preview can run before the player commits to a skill. Only the
-- actual change may ask for a declaration or publish a faction.
local function pendingForPool(room, player, isDeputy, options)
  if player.kingdom ~= "unknown" or options.kingdoms or options.any_kingdom
    or (isDeputy and player:getMark("__heg_wild") == 1) then return nil end
  return require("packages.qiao.pkg.qiao_mode.rules.deferred_kingdom").options(room, player)
end

local function entryKingdom(room, player, name, options)
  local entry = Guest.factionsOf(room, name, player, true)
  if not entry then return nil end
  local kingdom = kingdomOf(player)
  if (not options.kingdoms or table.contains(options.kingdoms, kingdom))
    and table.contains(entry.kingdoms, kingdom) then return kingdom end
  for _, kingdoms in ipairs({ options.kingdoms or {}, options.extra_kingdoms or {} }) do
    for _, allowed in ipairs(kingdoms) do
      if table.contains(entry.kingdoms, allowed) then return allowed end
    end
  end
  return entry.kingdoms[1]
end

local function positionName(player, isDeputy)
  if isDeputy then
    if player.deputyGeneral ~= "anjiang" and player.deputyGeneral ~= "" then return player.deputyGeneral end
    return player:getMark("__heg_deputy")
  end
  if player.general ~= "anjiang" then return player.general end
  return player:getMark("__heg_general")
end

--- 技能调用的可用武将牌堆（排除本局禁用、君主、天然野心家、士兵及指定排除名单）。
function M.skillAvailablePool(room, options)
  options = options or {}
  local disabled = room.disabled_generals or {}
  local exclude = options.exclude or {}
  local result = {}
  local reserve = Hermit.renwo(options.player) and room:getTag(Hermit.reserveKey) or {}
  for _, name in ipairs(Hermit.pool(room, options.player)) do
    local entry = Guest.factionsOf(room, name, options.player, true)
    if not Hermit.code(name) and entry ~= nil and not entry.wild and not Versions.is_lord(name)
      and not Exchange.isSoldier(name)
      and (not table.contains(disabled, name) or (table.contains(reserve, name) and not Discard.contains(room, name)))
      and not table.contains(exclude, name)
      and not table.contains(result, name) then
      if options.any_kingdom then
        result[#result + 1] = name
      elseif type(options.kingdoms) == "table" then
        for _, k in ipairs(options.kingdoms) do
          if table.contains(entry.kingdoms, k) then
            result[#result + 1] = name
            break
          end
        end
      else
        result[#result + 1] = name
      end
      if options.limit and #result >= options.limit then break end
    end
  end
  return result
end

--- 合法候选：本局将池内同（牌面/客将）势力普通武将，排除当前主副将、君主版、
--- 天然野心家、禁用牌及重复。专属野心家变更普通副将时随机从可用将池取将。
function M.candidates(room, player, isDeputy, options)
  options = options or {}
  -- 君主武将牌不能被选择或实际变更，包括暗置的牌；该位置没有变更候选。
  if Exchange.isLordPosition(player, isDeputy) or Identity.publiclyProtected(player, isDeputy)
    or Identity.selfProtected(player, isDeputy) or Wei.isPositionRestricted(room, player, isDeputy) then return {} end
  local currentMain = positionName(player, false)
  local currentDeputy = positionName(player, true)
  local currentPos = isDeputy and currentDeputy or currentMain
  if options.require_general_card and (currentPos == nil or currentPos == "" or Exchange.isSoldier(currentPos)) then
    return {}
  end
  local exclude = table.simpleClone(options.exclude or {})
  if currentMain and currentMain ~= "" then table.insertIfNeed(exclude, currentMain) end
  if currentDeputy and currentDeputy ~= "" then table.insertIfNeed(exclude, currentDeputy) end
  local kingdoms = options.kingdoms
  -- 仅在未显式限定势力时，专属野心家变更普通副将才放宽至全可用将池；显式传入 kingdoms（如【焚心】额外备选）仍严格按指定势力筛选。
  local anyKingdom = options.any_kingdom == true
    or (kingdoms == nil and isDeputy and player:getMark("__heg_wild") == 1)
  if not anyKingdom and kingdoms == nil then
    kingdoms = pendingForPool(room, player, isDeputy, options) or { kingdomOf(player) }
  end
  return M.skillAvailablePool(room, {
    player = player, any_kingdom = anyKingdom,
    kingdoms = kingdoms,
    exclude = exclude,
  })
end

local function chooseCandidate(room, player, isDeputy, shown, options)
  options = options or {}
  local guestIllustrations = Guest.replacementEnabled(room)
  local guestFactions, commanderDetails, personalFactions = {}, {}, {}
  for _, name in ipairs(shown) do
    local entry = Guest.factionsOf(room, name, player, true)
    if guestIllustrations then guestFactions[name] = Guest.displayFactions(entry) end
    if Hermit.renwo(player) and entry and not entry.wild then personalFactions[name] = entry.kingdoms end
    local spec = Commander.commanders[name]
    if spec then
      local retinues = table.filter(spec.retinues, function(id) return Commander.retinueAllowed(room, id) end)
      local text = Commander.describeSource(name, retinues)
      if Commander.limitedAbilityUsed(room, name) then
        text = text .. Fk:translate("qiao_change_general-commander-used")
      end
      commanderDetails[name] = text
    end
  end
  local partner = positionName(player, not isDeputy)
  local ask = options.ask_dialog or room.askToCustomDialog
  local reply = ask(room, player, {
    skill_name = options.skill_name or "change_general",
    component = {
      url = "packages/qiao/pkg/qiao_mode/qml/GeneralChangeBox.qml",
      prop = {
        candidates = shown,
        cancelable = options.cancelable ~= false,
        actions = options.actions or {},
        searchable = options.searchable,
        prompt = options.prompt or "#qiao_change_general-choose",
        guestIllustrations = guestIllustrations,
        guestFactions = guestFactions, personalFactions = personalFactions,
        commanderDetails = commanderDetails,
        partner = Fk.generals[partner] and partner or "",
        isDeputy = isDeputy,
        aiReplacement = options.ai_replacement == true,
      },
    },
  })
  if type(reply) == "table" and type(reply.general) == "string" and table.contains(shown, reply.general) then
    if not options.actions or table.contains(options.actions, reply.action) then
      return reply.general, reply.action
    end
  end
  if options.cancelable == false then
    return shown[1], options.actions and options.actions[1]
  end
end

--- 复用变更选将面板，让玩家从给定武将牌列表中选择一张（带详情与珠联预览）。
function M.chooseGeneral(room, player, isDeputy, candidates, options)
  if type(candidates) ~= "table" or #candidates == 0 then return nil end
  return chooseCandidate(room, player, isDeputy == true, candidates, options)
end

--- 将指定位置直接变更为给定的合法武将牌（明置加入、不触发明置后、旧将入弃牌堆）。
function M.changeTo(room, player, isDeputy, chosen, options)
  options = options or {}
  isDeputy = isDeputy == true
  if player == nil or player.dead or player:isRemoved() then return false end
  if type(chosen) ~= "string" or Fk.generals[chosen] == nil or Hermit.code(chosen) then return false, "invalid_candidate" end
  if options.debug_change then
    local Debug = require "packages.qiao.pkg.qiao_mode.rules.debug_mode"
    if not Debug.authorized(room, player)
      or Fk.generals[chosen].package.extensionName ~= "qiao" then return false, "restricted" end
  end
  if Identity.preventOperation(player, isDeputy) then return false, "restricted_identity" end
  if not options.debug_change then
    if Versions.is_lord(chosen) or Exchange.isLordGeneral(chosen) then return false, "restricted_lord" end
    if Exchange.isLordPosition(player, isDeputy) then return false, "restricted_lord" end
    if Wei.isPositionRestricted(room, player, isDeputy) then return false, "restricted" end
  end
  local oldName = positionName(player, isDeputy)
  if options.require_general_card and (oldName == nil or oldName == "" or Exchange.isSoldier(oldName)) then
    return false, "not_general_card"
  end
  local kingdom = entryKingdom(room, player, chosen, options)
  local entry = Guest.factionsOf(room, chosen, player, true)
  if entry and entry.source == "mixed" and not table.contains(entry.kingdoms, kingdomOf(player)) then
    local choices = table.filter(entry.kingdoms, function(k)
      return options.any_kingdom or (not options.kingdoms and not options.extra_kingdoms)
        or table.contains(options.kingdoms or {}, k) or table.contains(options.extra_kingdoms or {}, k)
    end)
    if #choices == 0 then choices = entry.kingdoms end
    if #choices > 1 then
      kingdom = room:askToChoice(player, { choices = choices, skill_name = options.skill_name or "changeDeputy",
        prompt = "#qiao_change-entry-kingdom" })
      if player.dead or player:isRemoved() or positionName(player, isDeputy) ~= oldName then
        return false, "position_changed"
      end
    end
  end
  local mark = isDeputy and "__heg_deputy" or "__heg_general"
  if options.hidden then
    -- 先暗置离场的旧牌。新牌在首次明置之前始终不进入公共武将属性或变更日志。
    local shown = isDeputy and player.deputyGeneral or player.general
    if shown ~= "anjiang" then player:hideGeneral(isDeputy) end
    if player.dead or positionName(player, isDeputy) ~= oldName then return false, "position_changed" end
    local deferred = require "packages.qiao.pkg.qiao_mode.rules.deferred_kingdom"
    local pending = player.kingdom == "unknown" and deferred.pending(player)
    CardState.clearLeavingCardState(player, oldName, isDeputy)
    local private = require "packages.qiao.pkg.qiao_mode.rules.private_marks"
    private.setStored(room, player, mark, chosen, function(owner)
      return (isDeputy and owner.deputyGeneral or owner.general) == "anjiang"
    end)
    if pending then
      local legal = Guest.pairKingdoms(room, player:getMark("__heg_general"), player:getMark("__heg_deputy"), nil, player)
      if #legal > 0 then deferred.store(room, player, legal) end
    end
    local wrongPlace = isDeputy and Skill.MainPlace or Skill.DeputyPlace
    for _, name in ipairs(Fk.generals[chosen]:getSkillNameList(true)) do
      local sk = Fk.skills[name]
      if not sk:hasTag(wrongPlace) then player:addFakeSkill(sk) end
    end
    local compulsory = table.find(player._fake_skills, function(sk) return sk:hasTag(Skill.Compulsory) end)
    if compulsory then
      player:addFakeSkill("reveal_skill&")
    elseif player:isFakeSkill("reveal_skill&") then
      player:loseFakeSkill("reveal_skill&")
    end
    room:sendLog {type = "#ChangeHiddenGeneral", from = player.id, arg = isDeputy and "deputyGeneral" or "mainGeneral"}
  else
    if oldName ~= nil and oldName ~= "" then CardState.clearLeavingCardState(player, oldName, isDeputy) end
    local ok
    if options.debug_change then
      ok = Exchange.debugChangeHero(room, player, chosen, isDeputy)
    else
      ok = room:changeHero(player, chosen, false, isDeputy, true, false, false)
    end
    if ok == false or positionName(player, isDeputy) ~= chosen then return false, "change_failed" end
    room:setPlayerMark(player, mark, chosen)
  end
  Guest.recordEntry(room, chosen, kingdom, player, true)
  if oldName and oldName ~= "" and not Exchange.isSoldier(oldName) and not options.retain_old_general then
    Discard.add(room, { oldName })
  end
  if options.from_pile ~= false then
    Hermit.take(room, chosen)
    while table.removeOne(room.general_pile, chosen) do end
  end
  if CardSkills and CardSkills.sync then CardSkills.sync(room) end
  if not options.hidden and Commander.isCommander(chosen) then
    Commander.onPublicGeneralsChanged(room, player)
  end
  notifyCompletion(room, {
    player = player,
    isDeputy = isDeputy,
    oldGeneral = oldName,
    newGeneral = chosen,
  })
  return true, chosen
end

--- 变更一个武将位置。支持通过 options.extra_kingdoms / options.extra_num 合并额外备选池。
---@return boolean, string?
function M.change(room, player, isDeputy, options)
  options = options or {}
  isDeputy = isDeputy == true
  if player == nil or player.dead or player:isRemoved() then return false end
  if Identity.preventOperation(player, isDeputy) then return false, "restricted_identity" end
  -- 先于候选、选将询问及任何离牌状态清理拒绝；君主牌所在位置不可变更。
  if Exchange.isLordPosition(player, isDeputy) then return false, "restricted_lord" end
  if Wei.isPositionRestricted(room, player, isDeputy) then
    return false, "restricted"
  end
  local oldName = positionName(player, isDeputy)
  if options.require_general_card and (oldName == nil or oldName == "" or Exchange.isSoldier(oldName)) then
    return false, "not_general_card"
  end
  local pool = M.candidates(room, player, isDeputy, options)
  local pending = pendingForPool(room, player, isDeputy, options)
  if pending then
    if #pool == 0 then
      local extra = options.extra_kingdoms and M.candidates(room, player, isDeputy, {
        kingdoms = options.extra_kingdoms, exclude = options.exclude, require_general_card = options.require_general_card,
      })
      if not extra or #extra == 0 then return false, "no_candidate" end
    end
    local ascension = require "packages.qiao.pkg.qiao_mode.rules.ascension"
    if not ascension.determineForEffect(room, player, pending)
      or player.dead or player:isRemoved() or positionName(player, isDeputy) ~= oldName then
      return false, "invalid_candidate"
    end
    pool = M.candidates(room, player, isDeputy, options)
  end
  local shown = {}
  if #pool > 0 then
    local num = math.min(options.num or 3, #pool)
    shown = room:tableRandomPick(pool, num)
  end
  local extraPool = {}
  if type(options.extra_kingdoms) == "table" and #options.extra_kingdoms > 0 then
    extraPool = M.candidates(room, player, isDeputy, {
      kingdoms = options.extra_kingdoms,
      exclude = table.connect(options.exclude or {}, shown),
      require_general_card = options.require_general_card,
    })
    local need = (options.extra_num or 3) - #extraPool
    if need > 0 and #shown > 0 then
      local eligible = M.candidates(room, player, isDeputy, { kingdoms = options.extra_kingdoms,
        exclude = options.exclude, require_general_card = options.require_general_card })
      local replacements = table.filter(pool, function(name)
        return not table.contains(shown, name) and not table.contains(eligible, name)
      end)
      for i, name in ipairs(shown) do
        if need <= 0 or #replacements == 0 then break end
        if table.contains(eligible, name) then
          local replacement = room:tableRandomPick(replacements, 1)[1]
          table.removeOne(replacements, replacement)
          shown[i] = replacement
          table.insert(extraPool, name)
          need = need - 1
        end
      end
    end
    if #extraPool > 0 then
      local extraNum = math.min(options.extra_num or 3, #extraPool)
      for _, name in ipairs(room:tableRandomPick(extraPool, extraNum)) do
        table.insertIfNeed(shown, name)
      end
    end
  end
  if #shown == 0 then return false, "no_candidate" end
  local display = table.simpleClone(options)
  display.cancelable = false
  display.ai_replacement = true
  local chosen = chooseCandidate(room, player, isDeputy, shown, display)
  if chosen == nil then return false, "cancel" end
  if player.dead or player:isRemoved() or positionName(player, isDeputy) ~= oldName then
    return false, "invalid_candidate"
  end
  local validNow = table.contains(M.candidates(room, player, isDeputy, options), chosen)
  if not validNow and type(options.extra_kingdoms) == "table" and #options.extra_kingdoms > 0 then
    validNow = table.contains(M.candidates(room, player, isDeputy, {
      kingdoms = options.extra_kingdoms,
      exclude = options.exclude,
      require_general_card = options.require_general_card,
    }), chosen)
  end
  if not validNow then
    return false, "invalid_candidate"
  end
  return M.changeTo(room, player, isDeputy, chosen, options)
end

function M.changeDeputy(room, player, options)
  return M.change(room, player, true, options)
end

--- 按第 14 项公共裁定定位“每技能每局限一次变更”的来源键：武将牌自带技能随武将牌记录。
function M.skillChangeSourceKey(room, holder, skillName)
  if holder ~= nil then
    for _, deputy in ipairs({ false, true }) do
      local general = Exchange.actualGeneral(holder, deputy)
      if Exchange.cardProvidesSkill(room, general, skillName) then
        return "qiao_skill_change_used:" .. skillName .. ":card:" .. general
      end
    end
    return "qiao_skill_change_used:" .. skillName .. ":player:" .. tostring(holder.id)
  end
  return "qiao_skill_change_used:" .. skillName
end

function M.canUseSkillChange(room, holder, skillName)
  return not room:getTag(M.skillChangeSourceKey(room, holder, skillName))
end

function M.markSkillChangeUsed(room, holder, skillName)
  room:setTag(M.skillChangeSourceKey(room, holder, skillName), true)
end

function M.unmarkSkillChangeUsed(room, holder, skillName)
  room:setTag(M.skillChangeSourceKey(room, holder, skillName), nil)
end

--- 公共入口：受“每技能每局限一次”约束的变更副将（先锁定发动时来源键，成功变更才消耗次数）。
function M.performSkillChangeDeputy(room, target, sourceHolder, skillName, options, sourceKey)
  if target == nil or target.dead or target:isRemoved() then return false end
  local key = sourceKey or M.skillChangeSourceKey(room, sourceHolder, skillName)
  if room:getTag(key) then return false, "used" end
  local opts = table.simpleClone(options or {})
  opts.skill_name = opts.skill_name or skillName
  local ok, result = M.changeDeputy(room, target, opts)
  if ok then room:setTag(key, true) end
  return ok, result
end

Fk:loadTranslationTable {
  ["#qiao_change-entry-kingdom"] = "变更武将：选择新武将牌以哪个势力入场",
  ["changeDeputy"] = "变更副将",
  ["#qiao_change_general-choose"] = "变更武将：选择一名同势力武将",
  ["qiao_change_general-commander"] = "统领能力",
  ["qiao_change_general-commander-used"] = "此限一统领能力本局已使用。",
  ["qiao_change_general-companion"] = "与保留的武将牌珠联璧合",
}

return M
