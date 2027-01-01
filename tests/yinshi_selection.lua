local support = __dofile("../../../tests/support/hegemony.lua")
local T = __dofile("../../../tests/support/skill_test.lua")
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local Draft = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.draft"
local H = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local Offers = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.offers"
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"

Testziqiao_yinshi_selection = {}
function Testziqiao_yinshi_selection:tearDown()
  if FkTest.room then support.clearRoom() end
end

local function id(code) return "ziqiao_heg__" .. code end
local caocao, xiahou, zhangliao = id("wei001"), id("wei003"), id("wei004")
local huangzhong, xiaoqiao = id("shu008"), id("wu011")
local huatuo, lvbu = id("qun001"), id("qun002")
local function run(fn)
  local room = support.initBlankZiqiaoRoom({ "wei", "shu", "wu", "qun", "han", "jin", "wei", "shu" })
  local ok, err
  FkTest.runInRoom(function()
    room:setBanner("ziqiao_candidate_kingdoms", { "wei", "shu", "wu", "qun", "han", "jin" })
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun", "han", "jin" })
    Guest.store(room, {})
    room.general_pile = { id("wei002"), id("wei005"), id("shu006"), id("wu002"), id("wu003"), id("qun006"), id("qun007") }
    room.disabled_generals = {}
    -- 空白开局直接代答，未经过 Draft.finish。自设牌堆时清掉随机发框留下的预留牌。
    room.ziqiaoYinshiReserves = nil
    room:setTag(H.reserveKey, {})
    ok, err = pcall(fn, room, table.unpack(room.players))
  end)
  if not ok then error(err, 0) end
end

local function request(room, special, assigned)
  -- 白板房间已走完开局。重新发框时恢复选将阶段，不能沿用局中入场身份。
  room:setBanner("ziqiao_selection_finished", false)
  local offers, updates = {}, {}
  for _, p in ipairs(room.players) do
    offers[p] = special[p] or { caocao, xiahou, huangzhong, xiaoqiao, huatuo, lvbu }
    local notify = p.doNotify
    function p:doNotify(command, data)
      if command == "UpdateMiniGame" then updates[p] = data[2] return end
      return notify(self, command, data)
    end
  end
  local req = Request:new(room.players, "CustomDialog")
  local session = Draft.begin(room, room.players, offers, assigned, req)
  return session, req, updates
end

local function act(p, ...)
  return Draft.update(p, { "yinshi", ... })
end

function Testziqiao_yinshi_selection:testRosterAndLockedExclusions()
  run(function(room)
    local pack = Fk.packages.ziqiao_yinshi
    lu.assertEquals(#pack.generals, 6)
    lu.assertEquals(Fk:translate(pack.name), "隐世")
    for _, mode in ipairs(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.modes").names) do
      lu.assertTrue(table.contains(Fk.game_modes[mode].whitelist, pack.name), mode)
      lu.assertTrue(table.contains(pack.game_modes_whitelist, mode), mode)
    end
    for i = 1, 6 do
      local name = id(string.format("ys%03d", i))
      local g = Fk.generals[name]
      lu.assertEquals(g.kingdom, "unknown")
      lu.assertEquals(g.hp, i == 5 and 3 or 0)
      lu.assertEquals(#g:getSkillNameList(), 1)
      lu.assertFalse(Selection.canPair(room, name, caocao))
      lu.assertEquals(Selection.canPair(room, caocao, name), i == 5)
    end
    local all = { caocao, H.ys001, H.ys002, H.ys003, H.ys004, H.ys005, H.ys006, xiahou }
    for _, locked in ipairs({ true, false }) do
      room.general_pile = table.simpleClone(all)
      local dealt = H.extract(room, locked)
      lu.assertEquals(#dealt, locked and 0 or 6)
      lu.assertEquals(table.contains(dealt, H.ys001), not locked)
      lu.assertEquals(table.contains(dealt, H.ys006), not locked)
      lu.assertEquals(room.general_pile, { caocao, xiahou })
    end
    room:returnToGeneralPile({ H.ys005, H.ys001 }, "bottom")
    lu.assertEquals(room.general_pile, { caocao, xiahou })
    room.general_pile = all
    lu.assertEquals(Change.skillAvailablePool(room, { any_kingdom = true }), { caocao, xiahou })
  end)
end

function Testziqiao_yinshi_selection:testZhaoshiRotatesOneLiveRequest()
  run(function(room)
    local old = table.simpleClone(room.players)
    local owner, other = old[4], old[6]
    local session, req, updates = request(room, { [owner] = { H.ys001, caocao, xiahou } })
    lu.assertEquals(#req.default_reply[other.id], 2)
    req.result[old[1].id] = { H.ys001, caocao }
    lu.assertTrue(act(owner, "ys001"))
    lu.assertIs(room.current, owner)
    lu.assertIs(room.players[1], owner)
    lu.assertEquals(other.seat, 3)
    for i, p in ipairs(old) do
      lu.assertIs(p.next, old[i % #old + 1])
      if i ~= 1 then
        lu.assertEquals(updates[p].yinshi.seat, p.seat)
        lu.assertTrue(updates[p].yinshi.rotated)
        lu.assertIs(p.mini_game_data.req, req)
      end
    end
    lu.assertEquals(session.states[owner].offers[owner], { caocao, xiahou })
    lu.assertTrue(updates[owner].yinshi.removed[H.ys001])
    lu.assertFalse(act(owner, "ys001"))
  end)
end

function Testziqiao_yinshi_selection:testZhaoshiBlockedOnlyByConfirmedLegalPair()
  run(function(room, p, a)
    local session, req = request(room, { [p] = { H.ys001, huatuo, lvbu } })
    req.result[a.id] = { caocao, xiahou }
    lu.assertFalse(act(p, "ys001"))
    lu.assertEquals(session.states[p].offers[p][1], H.ys001)
    lu.assertFalse(session.rotated)
  end)
end

function Testziqiao_yinshi_selection:testHuminDescriptionAndDisjointKingdoms()
  run(function(room, p)
    local session, req, updates = request(room,
      { [p] = { H.ys002, caocao, xiahou, zhangliao, huangzhong, xiaoqiao } })
    local state = session.states[p]
    local eligible = Offers.exchangeable(p, state)
    lu.assertEquals(eligible[caocao], { "wei" })
    lu.assertNotNil(eligible[xiahou])
    lu.assertNil(eligible[zhangliao])
    lu.assertEquals(eligible[huangzhong], { "shu" })
    lu.assertFalse(act(p, "ys002", caocao, xiahou))
    lu.assertFalse(act(p, "ys002", huangzhong, huangzhong))
    lu.assertFalse(act(p, "ys002", zhangliao))
    lu.assertFalse(act(p, "ys002", huatuo))
    lu.assertEquals(#state.offers[p], 6)
    local before = #room.general_pile
    lu.assertTrue(act(p, "ys002", caocao, huangzhong))
    lu.assertEquals({ #state.offers[p], #room.general_pile }, { 5, before - 2 })
    lu.assertTrue(Discard.contains(room, caocao))
    lu.assertTrue(Discard.contains(room, huangzhong))
    lu.assertFalse(Discard.contains(room, H.ys002))
    lu.assertEquals({ updates[p].offers[3], updates[p].offers[4] }, { xiahou, zhangliao })
    lu.assertFalse(act(p, "ys002", xiahou))
    lu.assertEquals(#req.default_reply[p.id], 2)
  end)
end

local function banWeiShu(room)
  room:setBanner("all_kingdoms", { "wu", "han", "qun", "jin" })
  room:setBanner("ziqiao_banned_kingdoms", { "wei", "shu" })
end

function Testziqiao_yinshi_selection:testHuminGuestIntersection()
  run(function(room, p)
    banWeiShu(room)
    local yujin = id("wei024")
    local session = request(room, { [p] = { H.ys002, caocao, huangzhong, xiaoqiao, yujin, huatuo } })
    local state = session.states[p]
    local map = Offers.exchangeable(p, state)
    lu.assertNil(map[yujin])
    lu.assertTrue(table.contains(map[caocao], "qun"))
    lu.assertTrue(table.contains(map[caocao], "han"))
    lu.assertEquals(map[huangzhong], { "qun" })
    lu.assertFalse(act(p, "ys002", caocao, huangzhong))
    lu.assertTrue(act(p, "ys002", caocao, xiaoqiao))
    lu.assertTrue(table.contains(state.offers[p], huangzhong))
  end)
end

function Testziqiao_yinshi_selection:testRenwoPrivateDecisionAndGuestEntry()
  run(function(room, p, a)
    room:setBanner("all_kingdoms", { "wei", "wu", "qun", "jin" })
    room:setBanner("ziqiao_banned_kingdoms", { "han", "shu" })
    local session, req, updates = request(room, { [p] = { H.ys006, H.ys002, huatuo, caocao, lvbu } })
    local state = session.states[p]
    local prop = req.data[p.id].component.model.prop
    lu.assertEquals(prop.generals, state.offers[p])
    lu.assertItemsEquals(prop.extraData.yinshi.actions, { "ys002", "ys006" })
    lu.assertEquals(#prop.extraData.yinshi.factions[huatuo], 5)
    lu.assertEquals(prop.extraData.yinshi.exchange[caocao], { "wei" })
    lu.assertNil(updates[a])
    lu.assertFalse(Selection.canPair(room, caocao, lvbu, nil, p))
    lu.assertTrue(act(p, "ys006"))
    lu.assertTrue(H.renwo(p))
    lu.assertFalse(H.renwo(a))
    lu.assertTrue(Selection.canPair(room, caocao, lvbu, nil, p))
    lu.assertFalse(Selection.canPair(room, caocao, lvbu, nil, a))
    lu.assertEquals(state.offers[p], { H.ys002, huatuo, caocao, lvbu })
    lu.assertTrue(table.contains(updates[p].pairing[caocao], lvbu))
    lu.assertItemsEquals(updates[p].yinshi.legalFactions[huatuo], { "qun", "wei", "wu", "han", "shu" })
    lu.assertEquals(#updates[p].yinshi.factions[huatuo], 5)
    local answer = Selection.validate(room, state.offers[p], { caocao, lvbu }, nil, p)
    lu.assertFalse(answer.fallback)
    lu.assertTrue(table.contains(answer.kingdoms, "qun"))
    Guest.recordEntry(room, caocao, "qun", p)
    lu.assertTrue(Guest.enteredAsGuest(room, caocao))
    Guest.recordEntry(room, caocao, "wei", p)
    lu.assertFalse(Guest.enteredAsGuest(room, caocao))
    lu.assertFalse(act(p, "ys006"))
  end)
end

function Testziqiao_yinshi_selection:testRenwoRedrawOneBlockedCardBeforeActivation()
  run(function(room, p)
    banWeiShu(room)
    local settings = room.getSettings
    function room:getSettings(key)
      if key == "ziqiao_guest_replacement" then return false end
      return settings(self, key)
    end
    room.general_pile = { id("wu002"), id("wu003"), id("qun006") }
    local list = { H.ys006, caocao, H.ys001, xiahou, huatuo, lvbu, xiaoqiao }
    local _, req, updates = request(room, { [p] = list })
    local prop = req.data[p.id].component.model.prop
    lu.assertEquals(prop.extraData.yinshi.factions[caocao], { "wei" })
    local extra = prop.extraData
    local rule = Fk.choose_general_rule.ziqiao_heg_pair
    lu.assertEquals(extra.yinshi.blocked, { [caocao] = true, [xiahou] = true })
    lu.assertEquals(extra.guests, { caocao, xiahou })
    lu.assertFalse(Draft.update(p, { "assign", "5", huatuo, H.ys004 }))
    lu.assertFalse(rule.card_filter(caocao, {}, nil, extra))
    lu.assertTrue(rule.feasible({ huatuo, lvbu }, nil, extra))
    lu.assertTrue(table.contains(extra.yinshi.actions, "ys001"))
    lu.assertFalse(Draft.update(p, { "redraw", "4", caocao }))
    lu.assertFalse(Draft.update(p, { "redraw", "5", huatuo }))
    lu.assertTrue(Draft.update(p, { "redraw", "2", caocao }))
    lu.assertTrue(Discard.contains(room, caocao))
    lu.assertNotEquals(list[2], caocao)
    lu.assertNotNil(Guest.factionsOf(room, list[2], p))
    lu.assertEquals(updates[p].yinshi.blocked, { [xiahou] = true })
    lu.assertFalse(Draft.update(p, { "redraw", "2", caocao }))
    lu.assertFalse(H.renwo(p))
    local replacement = list[2]
    lu.assertTrue(act(p, "ys006"))
    lu.assertEquals(list, { replacement, H.ys001, xiahou, huatuo, lvbu, xiaoqiao })
    lu.assertEquals(updates[p].yinshi.blocked, {})
    lu.assertEquals(updates[p].guests, {})
    lu.assertTrue(updates[p].yinshi.removed[H.ys006])
    lu.assertTrue(rule.card_filter(xiahou, {}, nil, updates[p]))
    lu.assertTrue(rule.feasible({ huatuo, lvbu }, nil, updates[p]))
    lu.assertFalse(Draft.update(p, { "redraw", "4", xiahou }))
    lu.assertFalse(act(p, "ys006"))
  end)
end

function Testziqiao_yinshi_selection:testRenwoRedrawWithNoPairAndGuestEnabled()
  run(function(room, p)
    banWeiShu(room)
    room.general_pile = {}
    room.ziqiaoYinshiReserves = { [p] = { lvbu, huatuo } }
    local list = { H.ys006, caocao, xiahou }
    local session, req, updates = request(room, { [p] = list })
    local extra = req.data[p.id].component.model.prop.extraData
    lu.assertEquals(extra.guests, { caocao, xiahou })
    lu.assertEquals(extra.yinshi.blocked, { [xiahou] = true })
    lu.assertEquals(req.default_reply[p.id], {})
    lu.assertTrue(Draft.update(p, { "redraw", "3", xiahou }))
    lu.assertEquals(#room.ziqiaoYinshiReserves[p], 1)
    lu.assertFalse(table.contains(room.ziqiaoYinshiReserves[p], list[3]))
    lu.assertEquals(updates[p].yinshi.blocked, {})
    lu.assertTrue(table.contains(updates[p].yinshi.actions, "ys006"))
    lu.assertEquals(req.default_reply[p.id], { caocao, list[3] })
    lu.assertNotNil(Offers.canPair(p, session.states[p]))
  end)
end

function Testziqiao_yinshi_selection:testRenwoInvalidReplyDoesNotKeepBlockedSlotsAfterReforge()
  run(function(room, p)
    banWeiShu(room)
    room.general_pile = {}
    room.ziqiaoYinshiReserves = { [p] = { lvbu } }
    local session, req = request(room, { [p] = { H.ys006, xiahou, huatuo } })
    function req:getResult(player)
      if player == p then return { xiahou, huatuo } end
      return self.default_reply[player.id]
    end
    local answers = Draft.finish(room, session)
    lu.assertEquals(answers[p], {})
    lu.assertFalse(H.renwo(p))
    lu.assertItemsEquals(session.states[p].offers[p], { huatuo, lvbu })
    lu.assertTrue(Discard.contains(room, xiahou))
    lu.assertNil(room.ziqiaoYinshiReserves)
  end)
end

function Testziqiao_yinshi_selection:testRenwoReserveSharesOneSlotWhenBothZhaoVersionsAreBanned()
  run(function(room)
    local standard, loyalty = id("jin003"), id("jinwei003")
    room:setBanner("all_kingdoms", { "shu", "wu", "qun", "han" })
    local settings = room.getSettings
    function room:getSettings(key)
      if key == "disableSameConvert" or key == "ziqiao_guest_replacement" then return false end
      return settings(self, key)
    end
    local plan = { kept = {}, excluded = { standard, loyalty } }
    H.reserve(room, plan)
    lu.assertEquals(#room:getTag(H.reserveKey), 1)
    -- 被房主禁用的牌不占牌位，仍可发同名的另一版。
    room.disabled_generals = { standard }
    H.reserve(room, plan)
    lu.assertEquals(room:getTag(H.reserveKey), { loyalty })
  end)
end

function Testziqiao_yinshi_selection:testRenwoSameSlotRequiresPersonalPermissionAndEnabledPack()
  run(function(room, owner, other)
    local standard, loyalty, wild = id("jin003"), id("jinwei003"), id("am_jinwei003")
    local settings = room.getSettings
    function room:getSettings(key)
      -- 关闭客将，避免标准版司马昭按魏客籍直接配张辽。
      if key == "disableSameConvert" or key == "ziqiao_guest_replacement" then return false end
      return settings(self, key)
    end
    room:setPlayerMark(owner, H.mark, 1)
    -- 普通将池已有标准版时，效忠版只用来切换，不能占用第二个发将牌位。
    local plan = { kept = { standard }, excluded = { loyalty, wild } }
    H.reserve(room, plan)
    lu.assertEquals(room:getTag(H.reserveKey), {})
    room.disabled_generals = { loyalty, wild }
    lu.assertTrue(Selection.offered(room, { standard }, loyalty, owner))
    lu.assertFalse(Selection.offered(room, { standard }, loyalty, other))
    lu.assertFalse(Selection.offered(room, { standard }, wild, owner))
    lu.assertFalse(Selection.offered(room, { zhangliao }, loyalty, owner))
    lu.assertNil(Selection.firstLegalPair(room, { standard, zhangliao }, nil, other))
    room.disabled_generals = {}
    table.insert(room.disabled_packs, Fk.generals[loyalty].package.name)
    H.reserve(room, plan)
    lu.assertFalse(H.canConvert(room, owner, loyalty))
    lu.assertFalse(Selection.offered(room, { standard }, loyalty, owner))
    lu.assertNil(Selection.firstLegalPair(room, { standard, zhangliao }, nil, owner))
  end)
end

local function prepareZhaoConversion(room)
  local standard, loyalty = id("jin003"), id("jinwei003")
  room:setBanner("all_kingdoms", { "shu", "wu", "qun", "han" })
  local settings = room.getSettings
  function room:getSettings(key)
    if key == "disableSameConvert" or key == "ziqiao_guest_replacement" then return false end
    return settings(self, key)
  end
  H.reserve(room, { kept = {}, excluded = { standard, loyalty, zhangliao } })
  room.disabled_generals = { standard, loyalty, id("am_jinwei003"), zhangliao }
  H.take(room, zhangliao)
  return standard, loyalty
end

function Testziqiao_yinshi_selection:testRenwoConvertedDefaultRequiresTwoSlotsAndPersonalPermission()
  run(function(room, p, other)
    local standard, loyalty = prepareZhaoConversion(room)
    H.take(room, standard)
    local names = { standard, zhangliao, id("shu001"), lvbu }
    room.general_pile = { id("wu003") }
    for i = 1, 10 do table.insert(room.general_pile, "ziqiao_test__shu_" .. i) end
    local session, req = request(room, { [p] = table.connect({ H.ys006 }, names) })
    lu.assertTrue(act(p, "ys006"))
    local state = session.states[p]
    lu.assertFalse(Offers.reforge(p, state))
    lu.assertEquals({ state.offers[p], #room.general_pile, Discard.list(room) }, { names, 11, {} })
    lu.assertEquals(req.default_reply[p.id], { loyalty, zhangliao })
    -- 非法回包也必须回退到同一对，不能把一个牌位的两个版本选作双将。
    local result = Selection.validate(room, names, { standard, loyalty }, nil, p)
    lu.assertEquals({ result.main, result.deputy, result.kingdoms, result.fallback },
      { loyalty, zhangliao, { "wei" }, true })
    lu.assertNil(Selection.firstLegalPair(room, { standard, lvbu }, nil, p))
    lu.assertNil(Selection.firstLegalPair(room, names, nil, other))
    local ordinary = Selection.firstLegalPair(room, { standard, zhangliao, caocao }, nil, p)
    lu.assertEquals({ ordinary.main, ordinary.deputy }, { zhangliao, caocao })
  end)
end

function Testziqiao_yinshi_selection:testRenwoTinyReforgeTakesPrintedCardBeforeConversion()
  run(function(room, p)
    local standard, loyalty = prepareZhaoConversion(room)
    room.general_pile = {}
    local session, req = request(room, { [p] = { H.ys006, zhangliao } })
    lu.assertTrue(act(p, "ys006"))
    lu.assertEquals(H.pool(room, p), { standard })
    local fill = Selection.replacements(room, {}, { 1, 2 }, p, nil, false, { standard, zhangliao })
    lu.assertItemsEquals(fill, { standard, zhangliao })
    lu.assertTrue(act(p, "reforge"))
    lu.assertEquals(session.states[p].offers[p], { zhangliao, standard })
    lu.assertEquals(req.default_reply[p.id], { zhangliao, loyalty })
    lu.assertEquals(H.pool(room, p), {})
    lu.assertEquals(Discard.list(room), {})
  end)
end

function Testziqiao_yinshi_selection:testRenwoBannedCardsNeverBecomeOrdinaryCandidates()
  run(function(room, p, a)
    banWeiShu(room)
    local settings = room.getSettings
    function room:getSettings(key)
      if key == "ziqiao_guest_replacement" then return false end
      return settings(self, key)
    end
    room.general_pile = { huatuo, lvbu }
    H.reserve(room, { kept = room.general_pile, excluded = { caocao, xiahou } })
    room.disabled_generals = { caocao, xiahou }
    local session = request(room, { [p] = { H.ys006, caocao, xiahou, huatuo, lvbu } })
    lu.assertTrue(act(p, "ys006"))
    lu.assertEquals(Guest.pairKingdoms(room, caocao, xiahou, nil, p), { "wei" })
    lu.assertEquals(Guest.pairKingdoms(room, caocao, lvbu, nil, p), {})
    lu.assertEquals(Guest.pairKingdoms(room, caocao, xiahou, nil, a), {})
    local query = { getPlayerById = function(_, i) return room:getPlayerById(i) end,
      getBanner = function(_, name) return room:getBanner(name) end }
    lu.assertTrue(table.contains(ZiqiaoClient.guessableKingdoms(query, p.id), "wei"))
    lu.assertFalse(table.contains(ZiqiaoClient.guessableKingdoms(query, a.id), "wei"))
    lu.assertEquals(Change.skillAvailablePool(room, { player = p, kingdoms = { "wei" } }), { caocao, xiahou })
    lu.assertEquals(Change.skillAvailablePool(room, { player = a, kingdoms = { "wei" } }), {})
    H.take(room, caocao)
    lu.assertFalse(table.contains(H.pool(room, p), caocao))
    H.returnUnused(room, { caocao, H.ys005 })
    lu.assertFalse(table.contains(room.general_pile, caocao))
    lu.assertTrue(table.contains(H.pool(room, p), caocao))
    lu.assertFalse(table.contains(room.general_pile, H.ys005))
  end)
end

function Testziqiao_yinshi_selection:testShiluConsumesRenwoReserveBeforeDiscard()
  run(function(room, p)
    local S = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"
    local skill, chosen = "ziqiao__skill_am_wu122_1", id("qun004")
    T.installDualGenerals(room, p, { main = id("am_wu122"), deputy = id("wu012") })
    room.current, p.phase = p, Player.Play
    room:setPlayerMark(p, H.mark, 1)
    room:setPlayerMark(p, "__heg_wild", 1)
    room:setBanner("all_kingdoms", { "wu", "shu", "qun", "jin" })
    room.general_pile = { chosen, id("shu004") }
    H.reserve(room, { kept = room.general_pile, excluded = { xiahou, caocao } })
    room.disabled_generals = { xiahou, caocao }
    Discard.add(room, { caocao })
    lu.assertEquals(room:getTag(H.reserveKey), { xiahou })
    local function available()
      return table.contains(Change.candidates(room, p, true, { any_kingdom = true }), xiahou)
    end
    lu.assertTrue(available())
    T.withSkillRequests(room, skill, {
      askToCustomDialog = function(_, who, params)
        lu.assertIs(who, p)
        lu.assertItemsEquals(params.component.prop.candidates, { chosen, id("shu004"), xiahou })
        return { general = chosen }
      end,
    }, function()
      local reply = FkTest.ReplyUseSkill(skill, {}, {})
      reply.interaction_data = "ziqiao_shilu_change"
      room:handleUseCardReply(p, reply)
    end)
    lu.assertEquals(p.deputyGeneral, chosen)
    lu.assertTrue(table.contains(p:getTableMark(S.pile), xiahou))
    lu.assertFalse(Discard.contains(room, xiahou))
    lu.assertEquals(room:getTag(H.reserveKey), {})
    lu.assertFalse(available())
    room:handleAddLoseSkills(p, "-" .. skill)
    lu.assertTrue(Discard.contains(room, xiahou))
    lu.assertFalse(available())
  end)
end

function Testziqiao_yinshi_selection:testShezhaoUsesTargetGuestPermissionWithoutChangingJianji()
  run(function(room, p, target)
    local J = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.recommendations"
    local skill = "ziqiao__skill_wei041_2"
    T.installDualGenerals(room, p, { main = id("wei041"), deputy = "ziqiao_test__wei_2", hp = 2 })
    T.installDualGenerals(room, target, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", hp = 2 })
    room:setBanner("all_kingdoms", { "wu", "shu", "qun", "jin" })
    room:setPlayerMark(target, H.mark, 1)
    room:setPlayerMark(p, J.mark, { huatuo })
    lu.assertEquals(J.kingdoms(room, huatuo), { "qun" })
    lu.assertFalse(table.contains(J.kingdoms(room, huatuo, p), "wei"))
    room.current = p
    p:throwAllCards("h", "test")
    for _, suit in ipairs({ Card.Spade, Card.Heart, Card.Club, Card.Diamond }) do
      room:obtainCard(p, room:printCard("ziqiao__slash", suit, 6), false, fk.ReasonJustMove)
    end
    lu.assertEquals(p:getHandcardNum() - p:getMaxCards(), 2)
    local asked = 0
    T.withSkillRequests(room, skill, {
      askToChoosePlayers = function(_, who, params)
        lu.assertTrue(table.contains(params.targets, target))
        return { target }
      end,
      askToSkillInvoke = function(_, who)
        lu.assertIs(who, target)
        asked = asked + 1
        return true
      end,
      askToCustomDialog = function(_, who, params)
        lu.assertIs(who, target)
        lu.assertEquals(params.component.prop.candidates, { huatuo })
        return { general = huatuo }
      end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = p, phase = Player.Discard, reason = "game_rule" }):exec()
    end)
    lu.assertEquals({ asked, target.hp, target.general, target.kingdom }, { 1, 2, huatuo, "wei" })
    lu.assertEquals(p:getTableMark(J.mark), {})
    lu.assertTrue(Guest.enteredAsGuest(room, huatuo))
    lu.assertEquals(J.kingdoms(room, huatuo), { "qun" })
  end)
end

function Testziqiao_yinshi_selection:testHuminCanExchangeBeforeReforgingShortOffer()
  run(function(room, p)
    local session, req, updates = request(room, { [p] = { H.ys002, caocao } })
    local state = session.states[p]
    lu.assertTrue(act(p, "ys002", caocao))
    lu.assertEquals(#state.offers[p], 1)
    lu.assertTrue(Discard.contains(room, caocao))
    lu.assertTrue(table.contains(updates[p].yinshi.actions, "reforge"))
    lu.assertTrue(act(p, "reforge"))
    lu.assertEquals(#state.offers[p], 2)
    lu.assertNotNil(Offers.canPair(p, state))
    lu.assertEquals(#req.default_reply[p.id], 2)
    lu.assertFalse(table.contains(updates[p].offers, H.ys002))
    lu.assertFalse(act(p, "reforge"))
  end)
end

function Testziqiao_yinshi_selection:testTinyPoolKeepsOnlyPlayableSlots()
  run(function(room, p)
    room.general_pile = { xiahou }
    local session, req, updates = request(room,
      { [p] = { caocao, H.ys002, H.ys003, H.ys004 } })
    local state = session.states[p]
    lu.assertTrue(act(p, "reforge"))
    lu.assertEquals(#state.offers[p], 2)
    lu.assertEquals(#updates[p].offers, 4)
    lu.assertEquals(#req.default_reply[p.id], 2)
    lu.assertEquals(updates[p].yinshi.removed, { [H.ys002] = "reforge", [H.ys003] = "reforge" })
    local shown = table.filter(updates[p].offers, function(name) return not updates[p].yinshi.removed[name] end)
    lu.assertEquals(shown, state.offers[p])
    lu.assertTrue(table.contains(shown, caocao))
    lu.assertTrue(table.contains(shown, xiahou))
    lu.assertFalse(Discard.contains(room, caocao))
    lu.assertFalse(act(p, "ys002", caocao))
  end)
end

function Testziqiao_yinshi_selection:testHuminKeepsLastPairWhenExchangeCannotReforge()
  run(function(room, p)
    room.general_pile = {}
    room.ziqiaoYinshiReserves = { [p] = { xiahou } }
    local session, req = request(room, { [p] = { H.ys002, caocao } })
    local state = session.states[p]
    lu.assertFalse(act(p, "ys002", caocao))
    lu.assertEquals(state.offers[p], { H.ys002, caocao })
    lu.assertEquals(room.ziqiaoYinshiReserves[p], { xiahou })
    lu.assertEquals({ room.general_pile, state.removed, Discard.list(room) }, { {}, {}, {} })
    function req:getResult() return {} end
    Draft.finish(room, session)
    lu.assertItemsEquals(state.offers[p], { caocao, xiahou })
    lu.assertNotNil(Offers.canPair(p, state))
  end)
end

function Testziqiao_yinshi_selection:testHuminReservesReforgeUntilTimeout()
  run(function(room, p)
    room.general_pile = { zhangliao }
    room.ziqiaoYinshiReserves = { [p] = { xiahou } }
    local session, req = request(room, { [p] = { H.ys002, caocao } })
    lu.assertTrue(act(p, "ys002", caocao))
    lu.assertEquals(#session.states[p].offers[p], 1)
    lu.assertEquals(room.general_pile, {})
    lu.assertEquals(#room.ziqiaoYinshiReserves[p], 1)
    function req:getResult() return {} end
    Draft.finish(room, session)
    lu.assertItemsEquals(session.states[p].offers[p], { xiahou, zhangliao })
    lu.assertTrue(Discard.contains(room, caocao))
    lu.assertNil(room.ziqiaoYinshiReserves)
  end)
end

function Testziqiao_yinshi_selection:testRenwoDetailBeforeEnteringRoom()
  local Ltk = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
  local clientRoom = __dofile("../../../tests/support/client_room.lua")
  local lobby = Client:new(ClientInstance.client)
  lu.assertNil(lobby.settings)
  clientRoom.run(lobby, function()
    for _, previous in ipairs({ H.ys005, H.ys004 }) do
      lu.assertNotEquals(Ltk:getGeneralDetail(previous).skill[1].name, "ziqiao__skill_ys006_1")
      local skill = Ltk:getGeneralDetail(H.ys006).skill[1]
      lu.assertEquals(skill.name, "ziqiao__skill_ys006_1")
      lu.assertEquals(skill.description, Fk:translate(":" .. skill.name))
    end
  end)
end

function Testziqiao_yinshi_selection:testRenwoDetailMatchesTheDeck()
  local Ltk = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
  run(function(room)
    local function description() return Ltk:getGeneralDetail(H.ys006).skill[1].description end
    lu.assertNotNil(description():find("和非禁选势力的客将", 1, true))
    room.settings.ziqiao_guest_replacement = false
    lu.assertEquals(description(), "选将阶段，你可以移去此牌，本局你可以选择禁选势力的武将。")
    room.settings.ziqiao_guest_replacement = true
    lu.assertNotNil(description():find("和非禁选势力的客将", 1, true))
  end)
end

function Testziqiao_yinshi_selection:testPrivateDraftUpdatesAreNotForwardedToObservers()
  run(function(room, p)
    local session, _, updates = request(room, { [p] = { H.ys003, caocao, xiahou } })
    local state = session.states[p]
    lu.assertTrue(act(p, "ys003"))
    local hand = p:getCardIds("h")
    lu.assertTrue(#hand > 0)
    local function receiver()
      return { getState = function() return fk.Player_Online end,
        doNotify = function(self, command, bytes)
          if command == "UpdateMiniGame" then self.update = cbor.decode(bytes) end
        end }
    end
    local controller, observer = receiver(), receiver()
    local observers, original, settings = room.observers, p._observers, room.getSettings
    room.observers, p._observers = { { p.id, observer } }, { controller }
    for _, allowed in ipairs({ false, true }) do
      function room:getSettings(key)
        if key == "enableObserverViewCard" then return allowed end
        return settings(self, key)
      end
      updates[p], controller.update = nil, nil
      Draft.refresh(p, state, true)
      lu.assertNil(updates[p])
      lu.assertNil(observer.update)
      lu.assertEquals(controller.update[1], "yinshi")
      lu.assertEquals(controller.update[2].yinshi.opening.hand, hand)
    end
    room.observers, p._observers, room.getSettings = observers, original, settings
  end)
end

return { name = "ziqiao_yinshi_selection" }
