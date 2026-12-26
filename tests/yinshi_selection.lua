local support = __dofile("../../../tests/support/hegemony.lua")
local Selection = require "packages.qiao.pkg.qiao_mode.rules.selection"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local Discard = require "packages.qiao.pkg.qiao_mode.rules.general_discard"
local Change = require "packages.qiao.pkg.qiao_mode.rules.general_change"
local Draft = require "packages.qiao.pkg.qiao_yinshi.draft"
local H = require "packages.qiao.pkg.qiao_yinshi.catalog"
local Offers = require "packages.qiao.pkg.qiao_yinshi.offers"
local QiaoClient = require "packages.qiao.pkg.qiao_mode.client"

Testqiao_yinshi_selection = {}
function Testqiao_yinshi_selection:tearDown()
  if FkTest.room then support.clearRoom() end
end

local function id(code) return "qiao_heg__" .. code end
local caocao, xiahou, zhangliao = id("wei001"), id("wei003"), id("wei004")
local huangzhong, xiaoqiao = id("shu008"), id("wu011")
local huatuo, lvbu = id("qun001"), id("qun002")
local function run(fn)
  local room = support.initBlankQiaoRoom({ "wei", "shu", "wu", "qun", "han", "jin", "wei", "shu" })
  local ok, err
  FkTest.runInRoom(function()
    room:setBanner("qiao_candidate_kingdoms", { "wei", "shu", "wu", "qun", "han", "jin" })
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun", "han", "jin" })
    Guest.store(room, {})
    room.general_pile = { id("wei002"), id("wei005"), id("shu006"), id("wu002"), id("wu003"), id("qun006"), id("qun007") }
    room.disabled_generals = {}
    room:setTag(H.reserveKey, {})
    ok, err = pcall(fn, room, table.unpack(room.players))
  end)
  if not ok then error(err, 0) end
end

local function request(room, special, assigned)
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

function Testqiao_yinshi_selection:testRosterAndLockedExclusions()
  run(function(room)
    local pack = Fk.packages.qiao_yinshi
    lu.assertEquals(#pack.generals, 6)
    lu.assertEquals(Fk:translate(pack.name), "隐世")
    for _, mode in ipairs(require("packages.qiao.pkg.qiao_mode.modes").names) do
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
      lu.assertEquals(#dealt, locked and 4 or 6)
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

function Testqiao_yinshi_selection:testZhaoshiRotatesOneLiveRequest()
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

function Testqiao_yinshi_selection:testZhaoshiBlockedOnlyByConfirmedLegalPair()
  run(function(room, p, a)
    local session, req = request(room, { [p] = { H.ys001, huatuo, lvbu } })
    req.result[a.id] = { caocao, xiahou }
    lu.assertFalse(act(p, "ys001"))
    lu.assertEquals(session.states[p].offers[p][1], H.ys001)
    lu.assertFalse(session.rotated)
  end)
end

function Testqiao_yinshi_selection:testHuminDescriptionAndDisjointKingdoms()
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
  room:setBanner("qiao_banned_kingdoms", { "wei", "shu" })
end

function Testqiao_yinshi_selection:testHuminGuestIntersection()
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

function Testqiao_yinshi_selection:testRenwoPrivateDecisionAndGuestEntry()
  run(function(room, p, a)
    room:setBanner("all_kingdoms", { "wei", "wu", "qun", "jin" })
    room:setBanner("qiao_banned_kingdoms", { "han", "shu" })
    local session, req, updates = request(room, { [p] = { H.ys006, H.ys002, huatuo, caocao, lvbu } })
    local state = session.states[p]
    local prop = req.data[p.id].component.model.prop
    lu.assertEquals(prop.generals, state.offers[p])
    lu.assertTrue(prop.extraData.yinshi.pending)
    lu.assertEquals(#prop.extraData.yinshi.factions[huatuo], 5)
    lu.assertFalse(act(p, "ys002", caocao))
    lu.assertNil(updates[a])
    lu.assertFalse(Selection.canPair(room, caocao, lvbu, nil, p))
    lu.assertTrue(act(p, "ys006"))
    lu.assertTrue(H.renwo(p))
    lu.assertFalse(H.renwo(a))
    lu.assertTrue(Selection.canPair(room, caocao, lvbu, nil, p))
    lu.assertFalse(Selection.canPair(room, caocao, lvbu, nil, a))
    lu.assertEquals(state.offers[p], { H.ys002, huatuo, caocao, lvbu })
    lu.assertTrue(table.contains(updates[p].pairing[caocao], lvbu))
    local answer = Selection.validate(room, state.offers[p], { caocao, lvbu }, nil, p)
    lu.assertFalse(answer.fallback)
    lu.assertTrue(table.contains(answer.kingdoms, "qun"))
    Guest.recordEntry(room, caocao, "qun", p)
    lu.assertTrue(Guest.enteredAsGuest(room, caocao))
    Guest.recordEntry(room, caocao, "wei", p)
    lu.assertFalse(Guest.enteredAsGuest(room, caocao))
    lu.assertFalse(act(p, "decline"))
  end)
end

function Testqiao_yinshi_selection:testRenwoDeclineReplacesOnlyInvalid()
  run(function(room, p)
    banWeiShu(room)
    local settings = room.getSettings
    function room:getSettings(key)
      if key == "qiao_guest_replacement" then return false end
      return settings(self, key)
    end
    room.general_pile = { id("wu002"), id("wu003"), id("qun006") }
    local list = { H.ys006, caocao, H.ys001, xiahou, huatuo, lvbu, xiaoqiao }
    local session, req, updates = request(room, { [p] = list })
    local prop = req.data[p.id].component.model.prop
    lu.assertEquals(prop.extraData.yinshi.factions[caocao], { "wei" })
    lu.assertFalse(act(p, "ys001"))
    lu.assertTrue(act(p, "decline"))
    lu.assertFalse(H.renwo(p))
    lu.assertFalse(updates[p].yinshi.pending)
    lu.assertTrue(table.contains(updates[p].yinshi.actions, "ys001"))
    lu.assertEquals({ list[1], list[3], list[5], list[6], list[7] }, { H.ys006, H.ys001, huatuo, lvbu, xiaoqiao })
    lu.assertNotEquals(list[2], caocao)
    lu.assertNotEquals(list[4], xiahou)
    lu.assertEquals(#list, 7)
    lu.assertFalse(act(p, "ys006"))
  end)
end

function Testqiao_yinshi_selection:testRenwoBannedCardsNeverBecomeOrdinaryCandidates()
  run(function(room, p, a)
    banWeiShu(room)
    local settings = room.getSettings
    function room:getSettings(key)
      if key == "qiao_guest_replacement" then return false end
      return settings(self, key)
    end
    room.general_pile = { huatuo, lvbu }
    H.reserve(room, { caocao, xiahou })
    room.disabled_generals = { caocao, xiahou }
    local session = request(room, { [p] = { H.ys006, caocao, xiahou, huatuo, lvbu } })
    lu.assertTrue(act(p, "ys006"))
    lu.assertEquals(Guest.pairKingdoms(room, caocao, xiahou, nil, p), { "wei" })
    lu.assertEquals(Guest.pairKingdoms(room, caocao, lvbu, nil, p), {})
    lu.assertEquals(Guest.pairKingdoms(room, caocao, xiahou, nil, a), {})
    local query = { getPlayerById = function(_, i) return room:getPlayerById(i) end,
      getBanner = function(_, name) return room:getBanner(name) end }
    lu.assertTrue(table.contains(QiaoClient.guessableKingdoms(query, p.id), "wei"))
    lu.assertFalse(table.contains(QiaoClient.guessableKingdoms(query, a.id), "wei"))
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

function Testqiao_yinshi_selection:testHuminCanExchangeBeforeReforgingShortOffer()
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

function Testqiao_yinshi_selection:testLockedTinyPoolKeepsOnlyPlayableSlots()
  run(function(room, p)
    room.general_pile = { xiahou }
    local session, req, updates = request(room,
      { [p] = { caocao, H.ys002, H.ys003, H.ys004 } }, { [p] = "wei" })
    local state = session.states[p]
    lu.assertTrue(act(p, "reforge"))
    lu.assertEquals(#state.offers[p], 2)
    lu.assertEquals(#updates[p].offers, 4)
    lu.assertEquals(#req.default_reply[p.id], 2)
    local shown = table.filter(updates[p].offers, function(name) return not updates[p].yinshi.removed[name] end)
    lu.assertEquals(shown, state.offers[p])
    lu.assertTrue(table.contains(shown, caocao))
    lu.assertTrue(table.contains(shown, xiahou))
    lu.assertFalse(Discard.contains(room, caocao))
    lu.assertFalse(act(p, "ys002", caocao))
  end)
end

function Testqiao_yinshi_selection:testLockedHuminCannotDrawOtherKingdom()
  run(function(room, p)
    local replacement = id("wei005")
    room.general_pile = { id("shu003"), replacement, id("wu003") }
    local session = request(room, { [p] = { H.ys002, caocao, xiahou } }, { [p] = "wei" })
    lu.assertTrue(act(p, "ys002", caocao))
    lu.assertEquals(session.states[p].offers[p], { replacement, xiahou })
    lu.assertEquals(room.general_pile, { id("shu003"), id("wu003") })
  end)
end

function Testqiao_yinshi_selection:testRenwoDetailMatchesTheDeck()
  local Ltk = require "packages.freekill-core.ltk.client.util"
  run(function(room)
    local function description() return Ltk:getGeneralDetail(H.ys006).skill[1].description end
    lu.assertNotNil(description():find("和非禁选势力的客将", 1, true))
    room.settings.qiao_guest_replacement = false
    lu.assertEquals(description(), "选将阶段，你可以移去此牌，本局你可以选择禁选势力的武将。")
    room.settings.qiao_guest_replacement = true
    lu.assertNotNil(description():find("和非禁选势力的客将", 1, true))
  end)
end

function Testqiao_yinshi_selection:testPrivateDraftUpdatesAreNotForwardedToObservers()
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

return { name = "qiao_yinshi_selection" }
