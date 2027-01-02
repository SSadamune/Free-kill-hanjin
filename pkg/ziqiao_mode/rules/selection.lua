-- HanJin selection interaction and server-side validation.
--
-- The final pair uses the engine's ChooseGeneralModel with a HanJin
-- choose-general rule (registered by the mode package). The rule receives the
-- per-room pairing map as extra data, so a guest candidate is filtered by its
-- actual this-game factions instead of the engine's global general definition.
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
local Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local PairHp = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
local RoomBans = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.room_general_bans"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local Privileges = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.landlord_privileges"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local M = {}

local function inKingdom(room, name, kingdom)
  if not kingdom then return true end
  local entry = Guest.factionsOf(room, name)
  return entry ~= nil and (table.contains(entry.kingdoms, kingdom)
    or (entry.wild and Locked.allowsWildCandidate(room, kingdom)))
end

M.defaultTimeout = 90
M.rule = "ziqiao_heg_pair"
M.redraw_url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/GuestRedrawBox.qml"
M.choose_url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoChooseGeneralBox.qml"

local function strings(list)
  local result = {}
  for _, value in ipairs(list or {}) do
    if type(value) == "string" and value ~= "" then table.insert(result, value) end
  end
  return result
end

---Decode a pair reply. Accepts the engine's legacy "a,b"/"kingdom,x" shape,
---the ChooseGeneralModel array shape, and a { generals = ... } table.
---@param reply any
---@return string[], table
function M.decode(reply)
  if type(reply) ~= "table" then return {}, {} end
  local names, extra = {}, {}
  if type(reply.generals) == "table" then
    names = strings(reply.generals)
  elseif type(reply[1]) == "table" then
    names = strings(reply[1])
  elseif type(reply[1]) == "string" then
    if reply[1]:find(",", 1, true) then
      names = strings(reply[1]:split(","))
    elseif type(reply[2]) == "string" and not reply[2]:find("kingdom", 1, true) then
      -- ChooseGeneralModel replies with a plain array of two names.
      names = strings({ reply[1], reply[2] })
    else
      names = strings({ reply[1] })
    end
  end
  if type(reply[2]) == "string" then
    extra = reply[2]:split(",")
  elseif type(reply[2]) == "table" then
    extra = reply[2]
  end
  if #names ~= 2 then return {}, {} end
  local kingdom
  if type(reply.kingdom) == "string" then
    kingdom = reply.kingdom
  elseif extra[1] == "kingdom" and type(extra[2]) == "string" then
    kingdom = extra[2]
  end
  return names, { kingdom = kingdom }
end

---Whether a pair is legal for this room: different cards, different true names
---when same-name conversion is enabled, and a non-empty faction intersection.
local function dealableGeneral(name)
  return Hermit.canOccupy(name, true) and Fk.generals[name] ~= nil and not Commander.isSoldier(name) and not Versions.is_lord(name)
end

---@param room Room
---@param main string
---@param deputy string
---@return boolean
function M.canPair(room, main, deputy, kingdom, player)
  if main == deputy then return false end
  local a, b = Fk.generals[main], Fk.generals[deputy]
  if not (dealableGeneral(main) and dealableGeneral(deputy)) then return false end
  if kingdom and a.kingdom == "wild" and not Locked.allowsWildCandidate(room, kingdom) then return false end
  if not room:getSettings("disableSameConvert") and a.trueName == b.trueName then return false end
  return #Guest.pairKingdoms(room, main, deputy, kingdom and { kingdom }, player) > 0
end

---@param room Room
---@param names string[]
---@return table[]
function M.legalPairs(room, names, kingdom, player)
  local result = {}
  local allowed = kingdom and { kingdom }
  for i = 1, #names do
    for j = i + 1, #names do
      -- Wild-exclusive generals may only be main generals, so the same two
      -- cards can be legal in one orientation and illegal in the other. The
      -- final offers are shuffled, so both orders must be considered.
      if M.canPair(room, names[i], names[j], kingdom, player) then
        table.insert(result, {
          main = names[i], deputy = names[j],
          kingdoms = Guest.pairKingdoms(room, names[i], names[j], allowed, player),
        })
      elseif M.canPair(room, names[j], names[i], kingdom, player) then
        table.insert(result, {
          main = names[j], deputy = names[i],
          kingdoms = Guest.pairKingdoms(room, names[j], names[i], allowed, player),
        })
      end
    end
  end
  return result
end

local function eligibleCandidate(room, name, dealt, player)
  return dealableGeneral(name) and (dealt or Fk:canUseGeneral(name) or Hermit.canConvert(room, player, name))
end

---Whether a reply name is an offered card or a legal same-name replacement.
---@param room Room
---@param offers string[]
---@param name any
---@param player? ServerPlayer
---@return boolean
function M.offered(room, offers, name, player)
  if type(name) ~= "string" then return false end
  local general = Fk.generals[name]
  local dealt = table.contains(offers, name)
  if not eligibleCandidate(room, name, dealt, player) then return false end
  if dealt then return true end
  return table.find(offers, function(original)
    return not room:getSettings("disableSameConvert")
      and Fk.generals[original].trueName == general.trueName
  end) ~= nil
end

-- 选将框与自动配将使用同一份可选版本。记录版本对应的实体牌，换牌时仍从原牌位取牌。
local function candidates(room, offers, kingdom, player)
  local names, slots = {}, {}
  local function add(name, original)
    if not slots[name] and eligibleCandidate(room, name, name == original, player) and inKingdom(room, name, kingdom) then
      slots[name] = original
      table.insert(names, name)
    end
  end
  for _, name in ipairs(offers) do
    -- 候选牌已由本房间将池和禁选流程筛过；这里不能再用 canUseGeneral
    -- 过滤，否则 currentRoom 状态不稳定时会把整组候选（含野心家主将）
    -- 误判为不可用。
    add(name, name)
    if not room:getSettings("disableSameConvert") then
      -- getSameGenerals 已按全房禁用名单过滤，按真名枚举后，候选和回包都按持有者权限筛选。
      local general = Fk.generals[name]
      if general then
        for _, same in ipairs(Fk.same_generals[general.trueName] or {}) do add(same, name) end
      end
    end
  end
  return names, slots
end

-- 优先保留原候选能组成的双将。仅在无解时检查换版，canPair 负责排除同一真名占用两个位置。
---@return table? @ main、deputy 是选用版本。换版时 slots 保存对应的两张原候选。
function M.firstLegalPair(room, offers, kingdom, player)
  local pair = M.legalPairs(room, offers, kingdom, player)[1]
  if pair or #offers < 2 or room:getSettings("disableSameConvert") then return pair end
  local names, slots = candidates(room, offers, kingdom, player)
  pair = M.legalPairs(room, names, kingdom, player)[1]
  if pair then pair.slots = { slots[pair.main], slots[pair.deputy] } end
  return pair
end

---Pairing map for the client rule, including legal same-name conversion targets.
---@param room Room
---@param offers string[]
---@return string[], table<string, string[]>
function M.pairing(room, offers, kingdom, player)
  local names = candidates(room, offers, kingdom, player)
  local pairing = {}
  for _, name in ipairs(names) do pairing[name] = {} end
  for i = 1, #names do
    for j = i + 1, #names do
      if M.canPair(room, names[i], names[j], kingdom, player) or M.canPair(room, names[j], names[i], kingdom, player) then
        table.insert(pairing[names[i]], names[j])
        table.insert(pairing[names[j]], names[i])
      end
    end
  end
  return names, pairing
end

local function kingdomList(kingdoms)
  return table.concat(table.map(kingdoms, Ban.kingdomLabel), "/")
end

---Free assignment is only a test/room option. When enabled it ignores this
---extension's pairing rule and the room's faction bans, but a reply must still
---name two distinct, real general cards.
---@param room Room
---@return boolean
function M.freeAssign(room)
  return not Modes.locksSelection(room) and room:getSettings("enableFreeAssign") == true
end

---@param name any
---@return boolean
function M.validFreeGeneral(name)
  if type(name) ~= "string" then return false end
  local general = Fk.generals[name]
  return general ~= nil and not general.total_hidden and name ~= "anjiang"
end

-- 第二个位置留给旧调用传入的候选列表。禁选提示只取决于房间规则与该席分配。
function M.prompt(room, _, kingdom, seat)
  if kingdom then
    local key = "#ZiqiaoChooseLockedKingdom"
    if Locked.isLandlord(room) then key = seat == 1 and "#ZiqiaoChooseLandlord" or "#ZiqiaoChooseFarmer" end
    local label = Ban.kingdomLabel(kingdom)
    local retinue = key == "#ZiqiaoChooseFarmer" and room:getTag(Locked.retinueKey)
    if retinue then
      key = "#ZiqiaoChooseFarmerRetinue"
      label = label .. "　额外兵种：" .. Fk:translate(retinue)
    end
    return key .. ":::" .. label .. ":seat#" .. seat
  end
  local suffix = room:getBanner("ziqiao_wild_generals_banned") and "NoWild" or ""
  local banned = room:getBanner("ziqiao_banned_kingdoms") or {}
  return "#ZiqiaoChooseGeneralsBans" .. suffix .. ":::" .. (#banned > 0 and kingdomList(banned) or "无")
end

local function isPrintedMultiFaction(name)
  local general = Fk.generals[name]
  return general ~= nil and #Ban.affiliations(general) > 1
end

local function isGuestWithKingdom(room, name, kingdom, player)
  if not kingdom or not Guest.replacementEnabled(room) then return false end
  local entry = Guest.factionsOf(room, name, player)
  if not entry then return false end
  local guest = entry.guestKingdoms or (entry.source == "guest" and entry.kingdoms) or {}
  return table.contains(guest, kingdom)
end

local function pairLegalKingdoms(room, main, deputy, kingdom, freeAssign, player)
  if main == deputy then return {} end
  if freeAssign then
    if not (M.validFreeGeneral(main) and M.validFreeGeneral(deputy))
      or not Hermit.canOccupy(main, false) or not Hermit.canOccupy(deputy, true) then return {} end
    local normal = Guest.pairKingdoms(room, main, deputy, nil, player)
    if #normal > 0 then return normal end
    local fallback = Guest.freePairKingdoms(room, main, deputy)
    return #fallback > 0 and fallback or { Guest.fallbackKingdom(room) }
  end
  if not M.canPair(room, main, deputy, kingdom, player) then return {} end
  return Guest.pairKingdoms(room, main, deputy, kingdom and { kingdom }, player)
end

---Determine whether pairing (main, deputy) triggers 〖应期〗 or 〖金契〗 during selection.
---Returns "multi", "guest", "conditional", "jinqi", or nil.
function M.yingqiStatus(room, main, deputy, kingdom, freeAssign, player)
  local mainHas = PairHp.has_yingqi(main)
  local deputyHas = PairHp.has_yingqi(deputy)
  local mainJinqi = PairHp.has_jinqi(main)
  local deputyJinqi = PairHp.has_jinqi(deputy)
  if not mainHas and not deputyHas and not mainJinqi and not deputyJinqi then return nil end
  local legal = pairLegalKingdoms(room, main, deputy, kingdom, freeAssign, player)
  if #legal == 0 then return nil end

  local matched, allMulti = 0, true
  for _, k in ipairs(legal) do
    local mainMulti = mainHas and isPrintedMultiFaction(deputy)
    local deputyMulti = deputyHas and isPrintedMultiFaction(main)
    local mainGuest = mainHas and isGuestWithKingdom(room, deputy, k, player)
    local deputyGuest = deputyHas and isGuestWithKingdom(room, main, k, player)
    if mainMulti or deputyMulti or mainGuest or deputyGuest then
      matched = matched + 1
      if not (mainMulti or deputyMulti) then allMulti = false end
    end
  end
  if matched > 0 then
    if matched < #legal then return "conditional" end
    return allMulti and "multi" or "guest"
  end
  if (mainJinqi and PairHp.is_female(deputy)) or (deputyJinqi and PairHp.is_female(main)) then
    return "jinqi"
  end
  return nil
end

function M.yingqiPairs(room, names, kingdom, freeAssign, player)
  local pool = names
  if freeAssign then
    pool = {}
    for name in pairs(Fk.generals) do
      if M.validFreeGeneral(name) then table.insert(pool, name) end
    end
  end
  local holders = table.filter(pool, function(name)
    return PairHp.has_yingqi(name) or PairHp.has_jinqi(name)
  end)
  if #holders == 0 then return {}, {} end
  local pairsMap, bonuses = {}, {}
  local function record(main, deputy)
    local status = M.yingqiStatus(room, main, deputy, kingdom, freeAssign, player)
    if status then
      pairsMap[main] = pairsMap[main] or {}
      pairsMap[main][deputy] = status
      local bonus = PairHp.pairFishBonus(main, deputy, room)
      if bonus > 0 then
        bonuses[main] = bonuses[main] or {}
        bonuses[main][deputy] = bonus
      end
    end
  end
  for _, holder in ipairs(holders) do
    for _, partner in ipairs(pool) do
      if partner ~= holder then
        record(holder, partner)
        record(partner, holder)
      end
    end
  end
  return pairsMap, bonuses
end

local function ascensionHints(room, names, freeAssign, player, kingdom)
  local allowed = kingdom and room:getSettings("gameMode") == Modes.free and { kingdom }
    or Hermit.allowedFor(room, player)
  local hints, loyaltyHints = {}, {}
  local function add(name, general)
    if general.kingdom == "wild" then
      local kingdoms = {}
      for _, loyalty in ipairs(Versions.loyalty_versions(name)) do
        if RoomBans.allows(room, loyalty) then
          if freeAssign then
            local entry = Guest.factionsOf(room, loyalty, player)
            for _, kingdom in ipairs(entry and entry.kingdoms or {}) do
              if table.contains(allowed, kingdom) then table.insertIfNeed(kingdoms, kingdom) end
            end
          else
            for _, deputy in ipairs(names) do
              if deputy ~= name then
                for _, kingdom in ipairs(Guest.pairKingdoms(room, loyalty, deputy, allowed, player)) do
                  table.insertIfNeed(kingdoms, kingdom)
                end
              end
            end
          end
        end
      end
      if #kingdoms > 0 then
        hints[name] = true
        loyaltyHints[name] = kingdoms
      end
    else
      local lord = Versions.lord_version(name)
      local factions = Versions.lord_kingdoms(lord)
      if lord and Versions.lords[lord].wildLord then
        local original = Guest.resolve(name, allowed, Guest.replacementEnabled(room))
        factions = original and original.kingdoms or {}
      end
      if table.find(factions, function(kingdom)
        return table.contains(allowed, kingdom) and Ascension.allows_lord_ascension(room, lord, kingdom)
      end) then hints[name] = true end
    end
  end
  if freeAssign then
    for name, general in pairs(Fk.generals) do
      if M.validFreeGeneral(name) then add(name, general) end
    end
  else
    for _, name in ipairs(names) do add(name, Fk.generals[name]) end
  end
  return hints, loyaltyHints
end

---Dialog data for the final pair selection.
---@param room Room
---@param offers string[]
---@return table
function M.askData(room, offers, failed, kingdom, seat, player)
  -- 沿用协议字段 guests，只下发当前可重抽的牌名。牌面客籍另由 guestFactions 表示。
  local guests = Guest.redrawCandidates(room, offers, player, failed)
  local names, pairing = M.pairing(room, offers, kingdom, player)
  local freeAssign = M.freeAssign(room)
  local guestIllustrations = Guest.replacementEnabled(room)
  local ascensions, loyaltyAscensions = ascensionHints(room, names, freeAssign, player, kingdom)
  local yingqiPairs, yingqiBonuses = M.yingqiPairs(room, names, kingdom, freeAssign, player)
  local wild, guestFactions = {}, {}
  local function markFactions(name)
    if guestFactions[name] ~= nil then return end
    local entry = Guest.factionsOf(room, name, player)
    guestFactions[name] = Guest.displayFactions(entry)
    if entry and entry.wild then wild[name] = true end
  end
  for _, name in ipairs(names) do markFactions(name) end
  -- 即使某张野心家候选因外部状态未进入 pairing，也必须让客户端识别其
  -- “只能作主将”的标记，否则选中后会把所有副将都判成不可选。
  for _, name in ipairs(offers) do markFactions(name) end
  if freeAssign and guestIllustrations then
    -- 自由选将的预览展示完整客籍，重抽名单只按当前候选计算。
    for name in pairs(Guest.guests) do
      if not guestFactions[name] and M.validFreeGeneral(name) then
        guestFactions[name] = Guest.displayFactions(Guest.factionsOf(room, name, player))
      end
    end
  end
  local skillChoices, farmerRetinue
  if Locked.isLandlord(room) then
    if seat == 1 and room:getSettings(Locked.extraSkillKey) == true then
      skillChoices = Privileges.skillChoices(offers)
    elseif seat == 2 or seat == 3 then
      farmerRetinue = room:getTag(Locked.retinueKey)
    end
  end
  return {
    component = {
      url = (skillChoices or farmerRetinue or guestIllustrations or freeAssign or #guests > 0)
        and M.redraw_url or M.choose_url,
      model = {
        name = "ChooseGeneralModel", uri = "LunarLtk.Models.Popups",
        prop = {
          generals = table.simpleClone(offers),
          choiceNum = 2,
          prompt = M.prompt(room, offers, kingdom, seat),
          hegemony = true,
          convertDisabled = room:getSettings("disableSameConvert") or false,
          ruleType = M.rule,
          extraData = { pairing = pairing, wild = wild, guests = guests, guestFactions = guestFactions,
            ascensions = ascensions, loyaltyAscensions = loyaltyAscensions, yingqiPairs = yingqiPairs, yingqiBonuses = yingqiBonuses,
            locked = kingdom ~= nil, freeAssign = freeAssign, guestIllustrations = guestIllustrations,
            offers = table.simpleClone(offers), skillChoices = skillChoices, farmerRetinue = farmerRetinue },
        },
      },
    },
  }
end

---Ask every player for a final pair.
---@param room Room
---@param players ServerPlayer[]
---@param offers table<ServerPlayer, string[]>
---@return table<ServerPlayer, string[]>, table? @ 双将与地主可选的额外技能
function M.ask(room, players, offers, assigned)
  -- 调试桌首发可能没有隐士，后续自由选将仍需能加入同一个选将请求。
  if M.freeAssign(room) or table.find(players, function(p) return table.find(offers[p], Hermit.code) end) then
    return require("packages.ziqiao_hanjin.pkg.ziqiao_yinshi.draft").ask(room, players, offers, assigned)
  end
  local answers, extraSkill = {}, nil
  local req = Request:new(players, "CustomDialog")
  req.focus_text = "AskForGeneral"
  req.timeout = room:getSettings("generalTimeout") or M.defaultTimeout
  for _, player in ipairs(players) do
    local kingdom = assigned and assigned[player]
    local data = M.askData(room, offers[player], nil, kingdom, player.seat, player)
    req:setData(player, data)
    local default = assert(M.firstLegalPair(room, offers[player], kingdom, player))
    req:setDefaultReply(player, { default.main, default.deputy })
    if data.component.url == M.redraw_url and Guest.redrawEnabled(room) then
      player.mini_game_data = { type = "ziqiao_guest_selection",
        offers = offers, req = req, failed = {} }
    end
  end
  req:ask()
  for _, player in ipairs(players) do
    player.mini_game_data = nil
    local reply = req:getResult(player)
    answers[player] = M.decode(reply)
    if player.seat == 1 and type(reply) == "table" then extraSkill = reply.extraSkill end
  end
  return answers, extraSkill
end

local function freePair(room, main, deputy, player)
  local kingdoms = pairLegalKingdoms(room, main, deputy, nil, true, player)
  if #kingdoms == 0 then return end
  return { main = main, deputy = deputy, kingdoms = kingdoms, fallback = false }
end

-- 调试换将后可能只剩跨势力组合。能直接确认的组合也能用于超时兜底。
function M.defaultPair(room, offers, kingdom, player)
  local pair = M.firstLegalPair(room, offers, kingdom, player)
  if pair or not M.freeAssign(room) then return pair end
  for _, main in ipairs(offers) do
    for _, deputy in ipairs(offers) do
      pair = freePair(room, main, deputy, player)
      if pair then return pair end
    end
  end
end

---Validate one pair reply and return the pair that will actually be used.
---Invalid, cancelled or stale replies fall back to the player's offered pair.
function M.validate(room, offers, answer, kingdom, player)
  local main, deputy = answer and answer[1], answer and answer[2]
  if M.freeAssign(room) then
    local pair = freePair(room, main, deputy, player)
    if pair then return pair end
  elseif main and deputy and main ~= deputy
    and M.offered(room, offers, main, player) and M.offered(room, offers, deputy, player)
    and M.canPair(room, main, deputy, kingdom, player) then
    return {
      main = main, deputy = deputy,
      kingdoms = Guest.pairKingdoms(room, main, deputy, kingdom and { kingdom }, player),
      fallback = false,
    }
  end
  local pair = M.defaultPair(room, offers, kingdom, player)
  if not pair then return nil end
  return { main = pair.main, deputy = pair.deputy, kingdoms = pair.kingdoms, fallback = true }
end

---Remove every selected exact card name from the cards that may return to the
---pile. This matters under free assignment because a player may pick a card that
---belongs to another player's offers; that card must not come back as drawable.
---@param unused string[]
---@param selected table<string, boolean>
---@return string[]
function M.pruneUnused(unused, selected)
  return table.filter(unused, function(name) return not selected[name] end)
end

---Ask for the initial kingdom after a legal pair is known.
---@param room Room
---@param player ServerPlayer
---@param legal string[]
---@return string?
function M.askKingdom(room, player, legal)
  if #legal == 0 then return nil end
  if #legal == 1 then return legal[1] end
  local mode = room:getSettings("gameMode")
  local req = Request:new(player, "AskForChoices")
  req.focus_text = mode
  req.timeout = room:getSettings("generalTimeout") or M.defaultTimeout
  req:setData(player, { legal, legal, { 1, 1 }, false, mode,
    "#ZiqiaoChooseKingdom", false, true })
  req:setDefaultReply(player, { legal[1] })
  local result = req:getResult(player)
  if type(result) == "table" and table.contains(legal, result[1]) then return result[1] end
  return legal[1]
end

---Ask, validate and resolve the initial kingdom for every player.
---When `defer` is true the choice is not asked here: the first legal faction is
---kept as an internal placeholder and every legal faction is returned in the
---fourth value. The mode records those options and asks at the first reveal.
---@return table<ServerPlayer, string[]>, table<ServerPlayer, string>, number[], table<ServerPlayer, string[]>?, table?
function M.choose(room, players, offers, assigned, defer)
  local answers, extraSkill = M.ask(room, players, offers, assigned)
  local pairs, kingdoms, fallbacks, options = {}, {}, {}, {}
  for _, player in ipairs(players) do
    local valid = assert(M.validate(room, offers[player], answers[player], assigned and assigned[player], player),
      "Each player must keep a legal pair")
    if valid.fallback then
      table.insert(fallbacks, player.id)
      if player.seat == 1 then extraSkill = nil end
    end
    local kingdom
    if defer then
      kingdom = valid.kingdoms[1]
      options[player] = table.simpleClone(valid.kingdoms)
    else
      kingdom = assert(M.askKingdom(room, player, valid.kingdoms),
        "A legal pair must have an initial kingdom")
    end
    pairs[player] = { valid.main, valid.deputy }
    kingdoms[player] = kingdom
  end
  return pairs, kingdoms, fallbacks, defer and options or nil, extraSkill
end

---Find a replacement set that keeps a legal pair and does not take the old
---candidates before success. Prefers any legal pair in the remaining offers;
---otherwise constructs a pair with one or two replacement cards.
---@param room Room
---@param offers string[]
---@param removing string[]
---@return string[]? , string?
---@param pool? string[] @ 预检换牌及重铸时传入扣除已取牌的备选牌堆。
function M.replacements(room, offers, removing, player, kingdom, allowUnpaired, pool)
  local available = table.filter(pool or Hermit.pool(room, player), function(name)
    return not Hermit.code(name) and inKingdom(room, name, kingdom)
  end)
  room:shuffleTable(available)
  local k = #removing
  if k == 0 then return {}, nil end
  if #available < k then return nil, "pool_too_small" end
  local remaining = table.filter(offers, function(name) return not table.contains(removing, name) end)

  local function extras(pair)
    local result = {}
    for _, name in ipairs(available) do
      if #result >= k - #pair then break end
      if not table.contains(pair, name) then table.insert(result, name) end
    end
    if #result < k - #pair then return nil end
    return result
  end

  if M.firstLegalPair(room, remaining, kingdom, player) then
    local result = table.slice(available, 1, k + 1)
    if #result == k then return result end
  end

  -- 两种补牌方式都要复核主副将顺序和可换版本，实际补入的仍是 available 中的牌。
  if k >= 1 then
    for _, first in ipairs(remaining) do
      for _, second in ipairs(available) do
        if M.firstLegalPair(room, { first, second }, kingdom, player) then
          local rest = extras({ second })
          if rest then
            table.insert(rest, second)
            return rest
          end
        end
      end
    end
  end
  -- Pairs using two replacement cards.
  if k >= 2 then
    for i = 1, #available do
      for j = i + 1, #available do
        if M.firstLegalPair(room, { available[i], available[j] }, kingdom, player) then
          local rest = extras({ available[i], available[j] })
          if rest then
            table.insert(rest, available[i])
            table.insert(rest, available[j])
            return rest
          end
        end
      end
    end
  end
  -- 〖护民〗可以在仅有一张普通牌时先换牌，仍无法配将再走展示重铸。
  if allowUnpaired then return table.slice(available, 1, k + 1) end
  return nil, "no_legal_replacement"
end

---Commit one player's redraw. Nothing moves unless a legal replacement exists.
---@param room Room
---@param player ServerPlayer
---@param offers table<ServerPlayer, string[]>
---@param names string[]
---@return boolean, string[]?, string?
function M.applyRedraw(room, player, offers, names, state)
  if not Guest.redrawEnabled(room) then return false, nil, "redraw_disabled" end
  names = table.filter(names, function(name)
    return Guest.canRedraw(room, name, player) and table.contains(offers[player], name)
  end)
  if #names == 0 then return false, nil, "no_guest_candidate" end
  local pool, saved = Hermit.personalPool(player)
  -- 已无普通组合的隐士框可逐张补齐，调试模式还可直接确认跨势力双将。
  local allowUnpaired = M.freeAssign(room) or (state and state.yinshi
    and not M.firstLegalPair(room, offers[player], nil, player))
  local replacements, reason = M.replacements(room, offers[player], names, player, nil, allowUnpaired, pool)
  if not replacements then
    local failures = room:getTag("ziqiao_guest_redraw_failures_v1") or {}
    table.insert(failures, { player = player.id, names = table.simpleClone(names), reason = reason })
    room:setTag("ziqiao_guest_redraw_failures_v1", failures)
    return false, nil, reason
  end

  for i, name in ipairs(names) do
    offers[player][table.indexOf(offers[player], name)] = replacements[i]
  end
  Discard.add(room, Hermit.physical(state, names))
  for _, name in ipairs(replacements) do
    table.removeOne(saved, name)
    Hermit.take(room, name)
  end
  Guest.ensure(room, replacements)
  local log = room:getTag("ziqiao_guest_redraws_v1") or {}
  for i, name in ipairs(names) do
    table.insert(log, { player = player.id, from = name, to = replacements[i] })
  end
  room:setTag("ziqiao_guest_redraws_v1", log)
  return true, replacements
end

-- 普通框、自由选将与隐士框共用原牌位校验和同一套换牌结算。
function M.redrawSlot(player, state, slot, original)
  local slots = state.slots or state.offers[player]
  if not slot or not original or slots[slot] ~= original or state.failed[original]
    or (state.removed and state.removed[original]) then return false end
  local ok, _, reason = M.applyRedraw(player.room, player, state.offers, { original }, state)
  if not ok and (reason == "pool_too_small" or reason == "no_legal_replacement") then
    state.failed[original] = true
  end
  return ok
end

-- Intermediate messages update the active dialog. Only the final pair answers
-- the Request, so other players and the original deadline are unaffected.
Fk:addMiniGame {
  name = "ziqiao_guest_selection",
  update_func = function(player, message)
    local room = player.room
    local state = player.mini_game_data
    if state and state.yinshi then
      return require("packages.ziqiao_hanjin.pkg.ziqiao_yinshi.draft").update(player, message)
    end
    if not Guest.redrawEnabled(room) then return end
    if not state or state.type ~= "ziqiao_guest_selection" or state.req.result[player.id] ~= nil then return end
    local slot, original = tonumber(message[2]), message[3]
    local offers = state.offers[player]
    if message[1] ~= "redraw" or not slot or not original or offers[slot] ~= original then return end
    M.redrawSlot(player, state, slot, original)
    local data = M.askData(room, offers, state.failed, nil, player.seat, player)
    state.req:setData(player, data)
    local pair = assert(M.firstLegalPair(room, offers, nil, player))
    state.req:setDefaultReply(player, { pair.main, pair.deputy })
    player:doNotify("UpdateMiniGame", { slot, original, offers[slot], data.component.model.prop.extraData })
  end,
}

return M
