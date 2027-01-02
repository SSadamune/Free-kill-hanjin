-- 同名技能可来自主副将或独立授技。实例 ID 隔离触发和次数，显示仍沿用原名。
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local Snapshot = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.private_marks"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"

local M = {}
local instances = {}
local originals = {}
local effectPairs = {}
local historyKeys = {}
local canonicalKeys = {}
local scopes = setmetatable({}, { __mode = "k" })
local tracked = setmetatable({}, { __mode = "k" })
local primaryCards = setmetatable({}, { __mode = "k" })
local cardInstances = {}
-- 武将牌之间的第二份保留给主副将。角色获授的同名技能另用实例，避免
-- 与武将牌交换、暗置及其次数迁移互相占用。技能原名始终保留给第一份。
local grantInstances = {}
local grantOrder = setmetatable({}, { __mode = "k" })
local hiddenCopies = setmetatable({}, { __mode = "k" })
local managedGrants = {}
local swapHistory
M.GRANT_SOURCE = "#ziqiao_grant_instances"

-- 除常规武将牌外，以下技能还能同时由多个不同的角色授技入口提供。
local extraGrants = {
  ziqiao__skill_wu005_1 = 2, -- 〖魂殇〗、缘江烽火图
  ziqiao__skill_wu014_1 = 2, -- 〖缔盟〗、缘江烽火图
  ziqiao__skill_wei008_1 = 2, -- 〖轻辎〗与其他角色授技
}

function M.instanceName(name)
  return name .. "_second_source"
end

function M.addCardInstance(name, id, owner, managesGrant)
  cardInstances[id] = { name = name, owner = owner }
  if managesGrant then managedGrants[name] = managesGrant end
end

--- 原实现的查询可能捕获原技能名。仅在实例回调期间解释为实例本身。
function M.querySkillName(player, name)
  local scope = scopes[coroutine.running()]
  if scope and name == scope.name and (scope.player == player or scope.other == player) then return scope.instance end
  return name
end

local function installQueries()
  for _, method in ipairs({ "hasSkill", "hasShownSkill", "usedSkillTimes", "usedEffectTimes" }) do
    local original = Player[method]
    Player[method] = function(player, name, ...)
      return original(player, M.querySkillName(player, name), ...)
    end
  end
end

local function ownsInstance(player, skill)
  if type(player) ~= "table" or not player.player_skills then return false end
  if table.contains(player.player_skills, skill) then return true end
  if table.contains(player.prelighted_skills or {}, skill) and player:isFakeSkill(skill) then return true end
  for _, skills in pairs(player.derivative_skills or {}) do
    if table.contains(skills, skill) then return true end
  end
  return false
end

local function scoped(callback, name, instance, ownerIndex, field, paired)
  return function(self, ...)
    local owner = select(ownerIndex, ...)
    -- 距离加减可由起点、终点或两端同时提供。两端的查询都只看本实例。
    local other = paired and select(2, ...) or nil
    if not ownsInstance(owner, Fk.skills[instance]) and not (other and ownsInstance(other, Fk.skills[instance])) then
      -- 引擎逐座先比较可触发次数，再检查 can_trigger。未持有该实例时上限为 0。
      if field == "trigger_times" then return 0 end
      return
    end
    local thread = coroutine.running()
    local old = scopes[thread]
    scopes[thread] = { player = owner, other = other, name = name, instance = instance }
    local ok, result = pcall(callback, self, ...)
    scopes[thread] = old
    if not ok then error(result, 0) end
    return result
  end
end

-- Active/ViewAs 和大部分状态技以第一个参数为角色；Filter 的牌过滤以第二个
-- 参数为角色。触发技的第三个参数是技能持有者，而非事件目标。
local statusOwner = {
  card_filter = 2, is_prohibited = 2,
  equip_skill_filter = 2, card_skill_filter = 2,
}
local ownedChecks = {
  can_use = true, enabled_at_play = true, enabled_at_response = true,
  enabled_at_nullification = true, can_trigger = true, can_refresh = true,
  can_wake = true, trigger_times = true,
}

local function registerInstance(original, instance)
  local source = original:getSkeleton()
  if not source or #source.effect_spec_list == 0 then return end
  local name = source.name
  local id = instance or M.instanceName(name)
  local alias = setmetatable(table.simpleClone(source), getmetatable(source))
  alias.name = id
  alias.effects, alias.effect_names, alias.effect_spec_list = {}, {}, {}
  alias.tests, alias.aux_spec_list = {}, {}
  if source.dynamicName then alias.dynamicName = function(_, ...) return source:dynamicName(...) end end
  if source.dynamicDesc then alias.dynamicDesc = function(self, ...) return source.dynamicDesc(self, ...) end end
  -- 派生牌堆及全局/延时规则与原技能共享。
  alias.derived_piles = nil
  local sourceIndexes = {}
  for index, effect in ipairs(source.effect_spec_list) do
    local key, attr, spec = table.unpack(effect, 1, 3)
    if not (spec.global or spec.is_delay_effect or attr and attr.is_delay_effect) then
      local copy = table.simpleClone(spec)
      copy.derived_piles = nil
      local trigger = type(key) == "table"
      local status = not trigger and key ~= "active" and key ~= "viewas"
      for field, callback in pairs(spec) do
        if type(callback) == "function" and (status or ownedChecks[field]) then
          copy[field] = scoped(callback, name, id, trigger and 3 or status and (statusOwner[field] or 1) or 1,
            field, key == "distance" and field == "correct_func")
        end
      end
      if trigger and not copy.can_trigger and (copy.on_trigger or copy.on_cost or copy.on_use) then
        copy.can_trigger = function(_, _, _, player) return player:hasSkill(id) end
      end
      table.insert(alias.effect_spec_list, { key, attr, copy })
      table.insert(sourceIndexes, index)
    end
  end
  if #alias.effect_spec_list == 0 then return end
  local descKey = ":" .. name
  local desc = Fk:translate(descKey)
  local translations = { [id] = Fk:translate(name) }
  if desc ~= descKey then translations[":" .. id] = desc end
  Fk:loadTranslationTable(translations, Config.language)
  Fk.skill_skels[id] = alias
  local skill = alias:createSkill()
  skill.package = original.package
  for _, effect in ipairs(skill.related_skills) do effect.package = original.package end
  Fk:addSkill(skill)
  originals[id] = name
  local pairsOfKeys = { { name, id } }
  for index, originalIndex in ipairs(sourceIndexes) do
    table.insert(pairsOfKeys, { source.effect_names[originalIndex], alias.effect_names[index] })
  end
  for _, keys in ipairs(pairsOfKeys) do
    local first, second = table.unpack(keys)
    canonicalKeys[second] = first
    if not instance then historyKeys[first] = { root = name, second = second } end
  end
  effectPairs[id] = pairsOfKeys
  if not instance then instances[name] = id end
end

function M.register()
  installQueries()
  local skills = {}
  for name, skill in pairs(Fk.skills) do
    if skill.visible and skill.package and skill.package.extensionName == "ziqiao_hanjin"
      and skill:getSkeleton() and skill:getSkeleton().name == name
      and not skill:getSkeleton().attached_equip then
      table.insert(skills, skill)
    end
  end
  table.sort(skills, function(first, second) return first.name < second.name end)
  for _, skill in ipairs(skills) do
    registerInstance(skill)
    local name = skill.name
    -- 额外武将技能和直接获授的技能可来自不同武将。飞影和翼从已有专用计层。
    if instances[name] and (name:startsWith("ziqiao__skill_") or name == "ziqiao__gongxin") then
      grantInstances[name] = {}
      for i = 1, extraGrants[name] or 1 do
        local id = name .. "_grant_" .. i
        registerInstance(skill, id)
        table.insert(grantInstances[name], id)
      end
    end
  end
  for id, source in pairs(cardInstances) do registerInstance(Fk.skills[source.name], id) end
  Cards.installRevealAdapter()
  local ServerPlayer = require "ltk.server.serverplayer"
  local playSound = ServerPlayer.broadcastSkillInvoke
  ServerPlayer.broadcastSkillInvoke = function(player, name, ...)
    return playSound(player, originals[name] or name, ...)
  end
end

function M.grantInstances(name)
  return grantInstances[name]
end

function M.shownCount(player, name)
  local count = PublicSkills.isShown(player, name) and 1 or 0
  if instances[name] and PublicSkills.isShown(player, instances[name]) then count = count + 1 end
  for _, id in ipairs(grantInstances[name] or {}) do
    if PublicSkills.isShown(player, id) then count = count + 1 end
  end
  return count
end

-- 原生重连快照只保存基础技能，补入公开的同名实例及其原名。
local function addVisibleGrants(room, snapshot)
  for _, p in ipairs(room.players) do
    local record = snapshot.players[p.id]
    for skill, sources in pairs(grantOrder[p] or {}) do
      if record and sources[1] ~= Fk.skills[Cards.SOURCE] and p:hasShownSkill(skill.name, true, true) then
        table.insertIfNeed(record.skills, skill.name)
      end
    end
    for _, skill in ipairs(p.derivative_skills[Fk.skills[M.GRANT_SOURCE]] or {}) do
      if record and p:hasShownSkill(skill.name, true, true) then
        table.insertIfNeed(record.skills, skill.name)
        table.insertIfNeed(record.skills, originals[skill.name])
      end
    end
  end
end

function M.roleOwnsName(player, name)
  local sources = (grantOrder[player] or {})[Fk.skills[name]]
  return sources and sources[1] ~= Fk.skills[Cards.SOURCE]
end

-- 原名由公开授技占用时，暗将的预亮改用仅发给本人的空闲实例。
-- 明置、失技或撤回授技时先撤掉私有实例，避免以公开来源发动却误亮暗将。
local function syncHidden(player, skill, id)
  local previous = (hiddenCopies[player] or {})[skill]
  if not previous and not player:isFakeSkill(skill) then return end
  local general
  for _, deputy in ipairs({ false, true }) do
    local name = Exchange.actualGeneral(player, deputy)
    if not Exchange.isRevealed(player, deputy) and Exchange.cardProvidesSkill(player.room, name, skill.name) then
      general = name
      break
    end
  end
  if previous and previous.id == id and previous.general == general then return end
  if not previous and (not id or not general) then return end
  local old = previous and Fk.skills[previous.id] or skill
  local prelit = table.contains(player.prelighted_skills, old)
  if prelit then player:prelightSkill(old, false) end
  player:loseFakeSkill(old)
  hiddenCopies[player] = hiddenCopies[player] or {}
  hiddenCopies[player][skill] = nil
  if general then
    if id then hiddenCopies[player][skill] = { id = id, general = general } end
    player:addFakeSkill(id or skill)
    if prelit then player:prelightSkill(id or skill, true) end
  end
end

-- 来源表按原名保存，便于逐项撤技。引擎按技能 ID 去重，故额外来源还需
-- 挂入实际参与触发和计次的实例。只统计已挂载的技能，不把暗将预亮算成授技。
function M.syncGrants(player, skill)
  local ids = grantInstances[skill.name]
  if not ids then return end
  local card = Fk.skills[Cards.SOURCE]
  local prior = (grantOrder[player] or {})[skill] or {}
  local sources = {}
  -- 主副将的第二份由 second_source 管理。武将牌有技能时优先占用原名。
  if table.contains(player.player_skills, skill) or table.contains(player.derivative_skills[card] or {}, skill) then
    table.insert(sources, card)
  end
  for _, source in ipairs(prior) do
    if source ~= card and table.contains(player.derivative_skills[source] or {}, skill) then
      table.insert(sources, source)
    end
  end
  for source, list in pairs(player.derivative_skills) do
    if source ~= skill and table.contains(list, skill)
      and not (managedGrants[skill.name] and managedGrants[skill.name](player, source)) then
      table.insertIfNeed(sources, source)
    end
  end
  -- 原名换了来源时，让仍在的那份带着已用次数换位，避免失去另一份后刷新次数。
  if prior[1] and sources[1] and prior[1] ~= sources[1] then
    local index = table.indexOf(prior, sources[1])
    if index < 1 then index = table.indexOf(sources, prior[1]) end
    if ids[index - 1] then swapHistory(player, skill.name, ids[index - 1]) end
  end
  if #sources > 1 or (sources[1] and sources[1] ~= card) then
    Snapshot.registerSnapshotFilter(player.room, addVisibleGrants)
    grantOrder[player] = grantOrder[player] or {}
    grantOrder[player][skill] = sources
  elseif grantOrder[player] then
    grantOrder[player][skill] = nil
  end
  syncHidden(player, skill, sources[1] ~= card and ids[#sources] or nil)
  for i, id in ipairs(ids) do
    local attached = table.contains(player.derivative_skills[Fk.skills[M.GRANT_SOURCE]] or {}, Fk.skills[id])
    if attached ~= (#sources > i) then
      player.room:handleAddLoseSkills(player, attached and "-" .. id or id, M.GRANT_SOURCE, false, true)
    end
  end
end

local function position(player, deputy)
  local name = Exchange.actualGeneral(player, deputy)
  local skills = {}
  for _, root in ipairs(Exchange.positionSkills(name, deputy, false, false, player.room)) do
    if instances[root] and Exchange.cardProvidesSkill(player.room, name, root) then skills[root] = true end
  end
  return { name = name, shown = Exchange.isRevealed(player, deputy), skills = skills }
end

local function hasRealSkill(player, name)
  return table.contains(player.player_skills, Fk.skills[name])
end

function M.owner(player, name)
  local card = cardInstances[name]
  if card then return card.owner(player) end
  local root = originals[name]
  if root and instances[root] == name then return (tracked[player] or {})[root] end
  local hidden = root and (hiddenCopies[player] or {})[Fk.skills[root]]
  if hidden and hidden.id == name then return hidden.general end
  if (tracked[player] or {})[name] then return (primaryCards[player] or {})[name] end
end

function M.revealPosition(player, name)
  if not originals[name] then return end
  local general = M.owner(player, name)
  if not general then return end
  for _, deputy in ipairs({ false, true }) do
    if not Exchange.isRevealed(player, deputy) and Exchange.actualGeneral(player, deputy) == general then
      return deputy
    end
  end
end

function M.canonicalHistoryKey(key)
  return canonicalKeys[key] or key
end

function M.historyKey(player, general, key)
  local pair = historyKeys[key]
  if pair and (tracked[player] or {})[pair.root] == general then return pair.second end
  return key
end

-- 原技能名留给仍明置的一份。更换占用原名的将牌时，计数随来源对调，
-- 复明后同一份技能仍保留此前的阶段、回合、轮次及整局使用记录。
swapHistory = function(player, root, id)
  local previous = {}
  for _, keys in ipairs(effectPairs[id]) do
    for _, key in ipairs(keys) do
      previous[key] = table.simpleClone(player.skillUsedHistory[key] or {})
    end
  end
  for _, keys in ipairs(effectPairs[id]) do
    local first, second = table.unpack(keys)
    for scope = Player.HistoryPhase, Player.HistoryGame do
      if previous[first][scope] or previous[second][scope] then
        player:setSkillUseHistory(first, previous[second][scope] or 0, scope)
        player:setSkillUseHistory(second, previous[first][scope] or 0, scope)
      end
    end
  end
  local counts = player.skillBranchUsedHistory
  local first = table.clone(counts[root] or {})
  local second = table.clone(counts[id] or {})
  local branches = {}
  for branch in pairs(first) do branches[branch] = true end
  for branch in pairs(second) do branches[branch] = true end
  for branch in pairs(branches) do
    for scope = Player.HistoryPhase, Player.HistoryGame do
      player:setSkillBranchUseHistory(root, branch, (second[branch] or {})[scope] or 0, scope)
      player:setSkillBranchUseHistory(id, branch, (first[branch] or {})[scope] or 0, scope)
    end
  end
end

local function sync(room)
  if not Modes.inRoom(room) or room:getTag("ziqiao_sync_same_name_skills") then return end
  room:setTag("ziqiao_sync_same_name_skills", true)
  local ok, err = pcall(function()
    local reassign = false
    for _, player in ipairs(room.alive_players) do
      local main, deputy = position(player, false), position(player, true)
      local prior = tracked[player] or {}
      local previousPrimary = primaryCards[player] or {}
      local nextSources, nextPrimary = {}, {}
      if deputy.shown then
        for root in pairs(deputy.skills) do nextPrimary[root] = deputy.name end
      end
      for root in pairs(main.skills) do
        if main.shown then nextPrimary[root] = main.name end
        if deputy.skills[root] then
          if main.shown or deputy.shown then
            local keepDeputy = deputy.shown and (not main.shown or previousPrimary[root] == deputy.name)
            nextSources[root] = keepDeputy and main.name or deputy.name
          end
        end
      end
      for root, source in pairs(prior) do
        if (main.name == source and main.skills[root]) or (deputy.name == source and deputy.skills[root]) then
          nextSources[root] = source
        end
      end
      local changes = {}
      for root, source in pairs(nextSources) do
        local id = instances[root]
        local first, second = main, deputy
        if main.name == source then first, second = deputy, main end
        local primary = first.shown and first.skills[root]
        local additional = second.shown and second.name == source and second.skills[root]
        if additional and not primary then
          swapHistory(player, root, id)
          nextSources[root] = first.skills[root] and first.name or nil
          first, primary, additional = second, true, false
          reassign = true
        end
        if primary then
          nextPrimary[root] = first.name
          if player:isFakeSkill(root) then
            player:prelightSkill(root, false)
            player:loseFakeSkill(root)
          end
          if not player:hasSkill(root, true, true) and not Cards.provides(room, first.name, root) then
            table.insert(changes, root)
          end
        end
        if additional and not hasRealSkill(player, id) then
          table.insert(changes, id)
        elseif not additional and hasRealSkill(player, id) then
          table.insert(changes, "-" .. id)
        end
      end
      for root in pairs(prior) do
        if not nextSources[root] and hasRealSkill(player, instances[root]) then
          table.insert(changes, "-" .. instances[root])
        end
      end
      -- 断肠等效果为保留同名授技会跳过原生撤技。牌面来源已失去时，
      -- 清除合并条目，保留角色仍拥有的原名及关联技能。
      for _, alias in ipairs(table.simpleClone(player.derivative_skills[Fk.skills[M.GRANT_SOURCE]] or {})) do
        local root = originals[alias.name]
        if not nextPrimary[root] and table.removeOne(player.player_skills, Fk.skills[root]) then
          M.syncGrants(player, Fk.skills[root])
        end
      end
      for skill, sources in pairs(grantOrder[player] or {}) do
        if sources[1] ~= Fk.skills[Cards.SOURCE] then
          syncHidden(player, skill, grantInstances[skill.name][#sources])
        end
      end
      tracked[player] = nextSources
      primaryCards[player] = nextPrimary
      if #changes > 0 then room:handleAddLoseSkills(player, changes, nil, false, true) end
    end
    if reassign then Cards.sync(room) end
  end)
  room:setTag("ziqiao_sync_same_name_skills", nil)
  if not ok then error(err, 0) end
end

Cards.addChangeListener(sync)
Cards.setPrimarySourceFilter(function(player, general, name)
  return not tracked[player] or tracked[player][name] ~= general
end)

return M
