local Support = __dofile("../../../tests/support/hegemony.lua")
local Heg = require "packages.hegemony.util"
local Hermit = require "packages.qiao.pkg.qiao_yinshi.catalog"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local Ascension = require "packages.qiao.pkg.qiao_mode.rules.ascension"
local Change = require "packages.qiao.pkg.qiao_mode.rules.general_change"
local Deferred = require "packages.qiao.pkg.qiao_mode.rules.deferred_kingdom"
local WildLord = require "packages.qiao.pkg.qiao_mode.rules.wild_lord"

Testqiao_yinshi_renwo = {}
function Testqiao_yinshi_renwo:tearDown()
  if FkTest.room then Support.clearRoom() end
end

local function id(code) return "qiao_heg__" .. code end
local caocao, mengda, huatuo = id("wei001"), id("weishu079"), id("qun001")
local caoshuang, simazhao = id("am_wei077"), id("am_jinwei003")
local guanning = Hermit.ys005

local function place(list, name, index)
  local old = table.indexOf(list, name)
  assert(old > 0, "候选牌未入池 " .. name)
  list[index], list[old] = list[old], list[index]
end

-- 只固定抽样位置。普通牌、禁选备牌、隐士和选将结束后的回收仍由模式分配。
local function fixDraw(room, main, deputy, spare)
  local shuffle, pick = room.shuffleTable, room.tableRandomPick
  local drafting, done = false, false
  function room:tableRandomPick(list, count)
    local drawn = pick(self, list, count)
    if not done and Fk.generals[main].kingdom == "wild" and table.contains(list, main)
      and not table.contains(drawn, main) then drawn[1] = main end
    return drawn
  end
  function room:shuffleTable(list)
    shuffle(self, list)
    if done or not self:getTag(Guest.key) then return end
    if drafting then
      -- 嵇康持有人的普通牌从含禁选备牌的牌堆末尾抽取。
      place(list, main, #list)
      if deputy ~= guanning then place(list, deputy, #list - 1) end
      if spare then place(list, spare, #list - 2) end
      done = true
    elseif table.contains(list, Hermit.ys006) then
      for i = 1, 5 do place(list, Hermit[string.format("ys%03d", i)], i) end
      place(list, Hermit.ys006, #list)
      if deputy == guanning then place(list, deputy, #list - 1) end
      drafting = true
    elseif #list == #self.general_pile then
      -- 普通发将先从头部配对，再从末尾补框。所需牌留在中间给嵇康。
      for i = 1, #self.players do
        place(list, "qiao_test__qun_" .. i, i)
        place(list, "qiao_test__jin_" .. i, #self.players + i)
      end
      for i, name in ipairs({ main, deputy, spare }) do
        if table.contains(list, name) then place(list, name, #list // 2 + i) end
      end
    end
  end
end

-- 上局胜方决定本局禁选。选将请求真正发出后移去嵇康，再回传双将与势力。
local function play(main, deputy, kingdom, opts, fn)
  local backend = FkTest.createFakeRoom({ 1, 2, 3, 4, 5, 6, 7, 8 })
  backend._session_data = json.encode { qiao_faction_ban_v1 = {
    version = 1, winners = opts.bans or { "wei", "han" }, banned = {},
  } }
  local ask, extra, declarations = Request.ask, nil, {}
  local function answer(self, ...)
    if self.focus_text == "AskForGeneral" then
      local player, send = self.room.players[1], self._sendPacket
      FkTest.setNextReplies(player, { { main, deputy } })
      function self:_sendPacket(p)
        send(self, p)
        if p == self.players[#self.players] then
          self.room:handleUpdateMini(player.id, { "UpdateMiniGame", player.id, "yinshi", "ys006" })
          extra = self.data[player.id].component.model.prop.extraData
        end
      end
    elseif self.players[1] == self.room.players[1] and self.data[self.players[1].id]
      and self.data[self.players[1].id][6] == "#QiaoChooseKingdom" then
      table.insert(declarations, table.simpleClone(self.data[self.players[1].id][1]))
      FkTest.setNextReplies(self.players[1], { { kingdom } })
    end
    return ask(self, ...)
  end
  Request.ask = answer
  local ok, room = pcall(Support.createRoom, {
    mode = opts.immediate and "qiao_free_mode" or "qiao_heg_mode", realSelection = true, backend = backend,
    settings = { disableSameConvert = true, qiao_wild_count = 12, qiao_guest_replacement = not opts.noGuest,
      qiao_faction_ban_enabled = true, qiao_kingdom_limit = 4, qiao_defer_kingdom = not opts.immediate },
    configure = function(r) fixDraw(r, main, deputy, opts.spare) end,
  })
  Request.ask = ask
  assert(ok, room)
  local p, err = room.players[1], nil
  lu.assertTrue(extra.yinshi.removed[Hermit.ys006])
  lu.assertTrue(Hermit.renwo(p))
  lu.assertFalse(Hermit.renwo(room.players[2]))
  lu.assertFalse(table.contains(room:getTag("qiao_selection_fallbacks"), p.id))
  lu.assertEquals({ Ascension.actual_main(p), Ascension.actual_deputy(p) }, { main, deputy })
  lu.assertEquals({ p.general, p.deputyGeneral, p.kingdom }, { "anjiang", "anjiang", "unknown" })
  local legal = Guest.pairKingdoms(room, main, deputy, nil, p)
  local initial = opts.immediate and kingdom or legal[1]
  lu.assertEquals({ p:getMark("__heg_kingdom"), p:getMark("__heg_init_kingdom") }, { initial, initial })
  if opts.immediate then
    lu.assertNil(Deferred.options(room, p))
  else
    lu.assertEquals(Deferred.options(room, p), legal)
    lu.assertEquals(declarations, {})
  end
  Request.ask = answer
  FkTest.runInRoom(function() ok, err = pcall(fn, room, p, extra, declarations) end)
  Request.ask = ask
  if not ok then error(err, 0) end
end

-- 四人禁晋，乙固定拿到效忠版。甲的嵇康若还能抽到标准版，两席会同时选中司马昭。
local function checkZhaoSlots(convert)
  local standard, loyalty, yan, liao = id("jin003"), id("jinwei003"), id("jin001"), id("wei004")
  for i = 5, 8 do ClientInstance:removePlayer({ i }) end
  local backend = FkTest.createFakeRoom({ 1, 2, 3, 4 })
  backend._session_data = json.encode { qiao_faction_ban_v1 = {
    version = 1, winners = { "jin", "han" }, banned = {},
  } }
  local slots = 0
  local function configure(room)
    local shuffle, drawing, done = room.shuffleTable, false, false
    function room:shuffleTable(list)
      shuffle(self, list)
      if done or not self:getTag(Guest.key) then return end
      if drawing then
        -- 只从实际可抽的牌中调整次序。标准版缺席时，甲收到司马师，仍提交原来的司马昭回包。
        place(list, table.contains(list, standard) and standard or id("jin002"), #list)
        place(list, yan, #list - 1)
        done = true
      elseif table.contains(list, Hermit.ys006) then
        for i = 1, 5 do place(list, Hermit[string.format("ys%03d", i)], i) end
        place(list, Hermit.ys006, #list)
        drawing = true
      elseif #list == #self.general_pile then
        for i, name in ipairs({ caocao, id("wei003"), loyalty, liao }) do place(list, name, i) end
      end
    end
    local notify = room.notifyMoveFocus
    function room:notifyMoveFocus(players, command, timeout)
      if command ~= "AskForGeneral" then return notify(self, players, command, timeout) end
      self.notifyMoveFocus = notify
      local req, a, b = self.current_request, self.players[1], self.players[2]
      for _, p in ipairs(req.players) do
        for _, name in ipairs(req.data[p.id].component.model.prop.generals) do
          if Fk.generals[name].trueName == Fk.generals[standard].trueName then slots = slots + 1 end
        end
      end
      FkTest.setNextReplies(a, { { standard, yan } })
      FkTest.setNextReplies(b, { { loyalty, liao } })
      local send = req._sendPacket
      function req:_sendPacket(p)
        send(self, p)
        if p == self.players[#self.players] then
          self.room:handleUpdateMini(a.id, { "UpdateMiniGame", a.id, "yinshi", "ys006" })
        end
      end
      return notify(self, players, command, timeout)
    end
  end
  local room = Support.createRoom {
    mode = "qiao_free_mode", realSelection = true, backend = backend, configure = configure,
    settings = { _mode = { qiao_enable_same_convert = convert }, qiao_guest_replacement = false,
      qiao_kingdom_limit = 4, qiao_defer_kingdom = false, qiao_offer_count = 5 },
  }
  lu.assertEquals(room:getSettings("disableSameConvert"), not convert)
  lu.assertFalse(Guest.replacementEnabled(room))
  lu.assertTrue(table.contains(room:getBanner("qiao_banned_kingdoms"), "jin"))
  local a, b = room.players[1], room.players[2]
  local fallbacks = room:getTag("qiao_selection_fallbacks")
  lu.assertTrue(Hermit.renwo(a))
  lu.assertEquals({ Ascension.actual_main(b), Ascension.actual_deputy(b), b:getMark("__heg_kingdom") },
    { loyalty, liao, "wei" })
  lu.assertFalse(table.contains(fallbacks, b.id))
  lu.assertEquals(slots, convert and 1 or 2)
  lu.assertEquals(table.contains(fallbacks, a.id), convert)
  lu.assertEquals({ Ascension.actual_main(a), Ascension.actual_deputy(a), a:getMark("__heg_kingdom") },
    { convert and id("jin002") or standard, yan, "jin" })
  lu.assertFalse(table.contains(Hermit.pool(room, a), standard))
end

function Testqiao_yinshi_renwo:testSameConvertSharesOneZhaoSlotAcrossSeats()
  checkZhaoSlots(true)
end

function Testqiao_yinshi_renwo:testSeparateVersionsLetBothZhaosPlay()
  checkZhaoSlots(false)
end

local function ascend(room, p, option)
  local ask, choices = room.askToOptions, {}
  function room:askToOptions(who, params)
    if who == p and params.prompt == "#HegRevealGenerals" then
      choices = params.options
      return { table.contains(choices, option) and option or "Cancel" }
    elseif who == p and params.prompt == "#QiaoTurnRevealAlso" then
      return { "Cancel" }
    end
    return ask(self, who, params)
  end
  local result = Heg.askToRevealGenerals(p, { skill_name = "heg_rule", lord_convert = true })
  room.askToOptions = ask
  lu.assertTrue(table.contains(choices, option))
  lu.assertEquals(result, "m")
  return choices
end

function Testqiao_yinshi_renwo:testBannedPrintedKingdomWithoutGuests()
  play(mengda, guanning, "wei", { noGuest = true }, function(room, p, _, declarations)
    lu.assertEquals(Guest.pairKingdoms(room, mengda, guanning, nil, p), { "wei", "shu" })
    lu.assertEquals(Guest.pairKingdoms(room, mengda, guanning, nil, room.players[2]), { "shu" })
    lu.assertTrue(Deferred.cardSupports(p, true, "wei"))
    p:revealGeneral(true)
    lu.assertEquals(declarations, { { "wei", "shu" } })
    lu.assertNil(Deferred.options(room, p))
    lu.assertEquals({ p.kingdom, p.role, p.deputyGeneral }, { "wei", "wei", guanning })
    p:revealGeneral(false)
    lu.assertEquals({ p.kingdom, p.role }, { "wei", "wei" })
    lu.assertNotEquals(p.deputyGeneral, guanning)
    lu.assertTrue(table.contains(Guest.factionsOf(room, p.deputyGeneral, p).kingdoms, "wei"))
  end)
end

function Testqiao_yinshi_renwo:testRemainingMengdaAndResponseKeepBannedFaction()
  play(mengda, guanning, "shu", { noGuest = true }, function(room, p, _, declarations)
    Heg.removeGeneral(p, true)
    lu.assertEquals({ p.kingdom, Deferred.options(room, p) }, { "unknown", { "wei", "shu" } })
    lu.assertTrue(Deferred.cardSupports(p, false, "wei"))
    Deferred.revealAs(p, false, "wei")
    lu.assertEquals({ p.general, p.kingdom, #declarations }, { mengda, "wei", 0 })
  end)
end

function Testqiao_yinshi_renwo:testImmediateDeclarationKeepsPersonalFactions()
  play(mengda, guanning, "shu", { noGuest = true, immediate = true }, function(room, p, _, declarations)
    lu.assertEquals(declarations, { { "wei", "shu" } })
    p:revealGeneral(true)
    lu.assertEquals({ p.kingdom, #declarations }, { "shu", 1 })
  end)
end

function Testqiao_yinshi_renwo:testGuestEvenWhenBothOriginalFactionsAreAvailable()
  play(mengda, guanning, "qun", { bans = { "wu", "han" } }, function(room, p)
    lu.assertFalse(Guest.enteredAsGuest(room, mengda))
    lu.assertEquals(Guest.pairKingdoms(room, mengda, guanning, nil, room.players[2]), { "wei", "shu" })
    p:revealGeneral(true)
    lu.assertTrue(Guest.enteredAsGuest(room, mengda))
    lu.assertEquals(p.kingdom, "qun")
    p:revealGeneral(false)
    lu.assertEquals({ p.kingdom, p.role }, { "qun", "qun" })
    lu.assertNotEquals(p.deputyGeneral, guanning)
  end)
end

function Testqiao_yinshi_renwo:testLordWithBannedHiddenDeputy()
  play(caocao, id("wei003"), "wei", { noGuest = true }, function(room, p, extra)
    lu.assertTrue(extra.ascensions[caocao])
    ascend(room, p, Ascension.ASCEND_ACCEPT)
    lu.assertEquals({ p.general, p.kingdom, p.deputyGeneral }, { id("em_wei001"), "wei", "anjiang" })
    lu.assertEquals(p:getMark("CompanionEffect"), 1)
    p:revealGeneral(true)
    lu.assertEquals(p:getMark("@!!companion"), 1)
  end)
end

function Testqiao_yinshi_renwo:testLordWithShownGuestDeputy()
  play(caocao, huatuo, "wei", { bans = { "shu", "han" } }, function(room, p)
    lu.assertTrue(Guest.enteredAsGuest(room, huatuo))
    p:revealGeneral(true)
    ascend(room, p, Ascension.ASCEND_ACCEPT)
    lu.assertEquals({ p.general, p.kingdom }, { id("em_wei001"), "wei" })
    lu.assertEquals(p:getMark("@!!companion"), 1)
  end)
end

function Testqiao_yinshi_renwo:testMixedLoyaltyBeforeAndAfterDeclaration()
  play(simazhao, guanning, "wei", {}, function(room, p, extra)
    local loyalty = id("jinwei003")
    local offered = Ascension.wild_candidates(room, p)
    lu.assertEquals(extra.loyaltyAscensions[simazhao], { "jin", "wei" })
    lu.assertEquals(offered, { { general = loyalty, kingdom = "jin" }, { general = loyalty, kingdom = "wei" } })
    p:revealGeneral(true)
    lu.assertEquals({ p.kingdom, p.role }, { "wei", "wei" })
    local choices = ascend(room, p, Ascension.WILD_ASCEND .. "::wei::" .. loyalty)
    lu.assertFalse(table.contains(choices, Ascension.WILD_ASCEND .. "::jin::" .. loyalty))
    lu.assertEquals({ p.general, p.kingdom, p:getMark("__heg_wild") }, { loyalty, "wei", 0 })
    lu.assertNotEquals(p.deputyGeneral, guanning)
  end)
end

function Testqiao_yinshi_renwo:testLoyaltyWithGuestDeputy()
  play(caoshuang, huatuo, "wei", { bans = { "shu", "han" } }, function(room, p, extra)
    lu.assertEquals(extra.loyaltyAscensions[caoshuang], { "wei" })
    p:revealGeneral(true)
    lu.assertTrue(Guest.enteredAsGuest(room, huatuo))
    ascend(room, p, Ascension.WILD_ASCEND .. "::wei::" .. id("wei077"))
    lu.assertEquals({ p.general, p.kingdom }, { id("wei077"), "wei" })
  end)
end

function Testqiao_yinshi_renwo:testLoyaltyRegistersHiddenGuestOnAscension()
  play(caoshuang, huatuo, "wei", { bans = { "shu", "han" } }, function(room, p, _, declarations)
    lu.assertFalse(Guest.enteredAsGuest(room, huatuo))
    ascend(room, p, Ascension.WILD_ASCEND .. "::wei::" .. id("wei077"))
    lu.assertEquals({ p.general, p.deputyGeneral, p.kingdom, #declarations }, { id("wei077"), "anjiang", "wei", 0 })
    lu.assertNil(Deferred.options(room, p))
    lu.assertTrue(Guest.enteredAsGuest(room, huatuo))
  end)
end

function Testqiao_yinshi_renwo:testFoundingAfterBannedDeclaration()
  play(caoshuang, guanning, "wei", {}, function(room, p)
    p:revealGeneral(true)
    lu.assertEquals({ p.kingdom, p.role }, { "wei", "wei" })
    local ask, country = room.askToChoice
    function room:askToChoice(who, params)
      if who == p and params.prompt == "#wild-choose" then
        country = params.choices[1]
        return country
      end
      return ask(self, who, params)
    end
    p:revealGeneral(false)
    room.askToChoice = ask
    lu.assertNotNil(country)
    lu.assertEquals({ p.kingdom, p.role }, { "wild", country })
    lu.assertNotEquals(p.deputyGeneral, guanning)
  end)
end

function Testqiao_yinshi_renwo:testWildLordOriginFollowsGuestEntry()
  local simayi = id("wei002")
  play(simayi, guanning, "jin", { bans = { "shu", "han" } }, function(room, p)
    p:revealGeneral(true)
    lu.assertTrue(Guest.enteredAsGuest(room, simayi))
    lu.assertEquals(p.kingdom, "jin")
    lu.assertEquals(WildLord.originKingdom(room, p, simayi), "jin")
    lu.assertNil(Ascension.lord_candidate(room, p, "wei"))
    lu.assertEquals(Ascension.lord_candidate(room, p, "jin"), { general = WildLord.general, kingdom = "jin" })
  end)
end

-- 禁魏时不能以魏客籍选华佗，但局中可以换入。换入后只保留此次实际使用的禁选客籍。
local function withChangedGuest(main, fn)
  play(main, guanning, "wei", { spare = huatuo }, function(room, p)
    lu.assertTrue(table.contains(room.general_pile, huatuo))
    lu.assertFalse(table.contains(Guest.factionsOf(room, huatuo, p).kingdoms, "wei"))
    p:revealGeneral(true)
    lu.assertTrue(Change.changeTo(room, p, true, huatuo))
    lu.assertEquals({ p.kingdom, p.deputyGeneral }, { "wei", huatuo })
    lu.assertTrue(Guest.enteredAsGuest(room, huatuo))
    local active = Guest.factionsOf(room, huatuo, p).kingdoms
    lu.assertTrue(table.contains(active, "wei"))
    lu.assertFalse(table.contains(active, "han"))
    lu.assertFalse(table.contains(Guest.factionsOf(room, huatuo, room.players[2]).kingdoms, "wei"))
    fn(room, p)
  end)
end

function Testqiao_yinshi_renwo:testBannedGuestCompanionAfterChange()
  withChangedGuest(caocao, function(room, p)
    ascend(room, p, Ascension.ASCEND_ACCEPT)
    lu.assertEquals({ p.general, p.kingdom }, { id("em_wei001"), "wei" })
    lu.assertEquals(p:getMark("@!!companion"), 1)
  end)
end

function Testqiao_yinshi_renwo:testBannedGuestLoyaltyAfterChange()
  withChangedGuest(caoshuang, function(room, p)
    ascend(room, p, Ascension.WILD_ASCEND .. "::wei::" .. id("wei077"))
    lu.assertEquals({ p.general, p.kingdom }, { id("wei077"), "wei" })
  end)
end

return { name = "qiao_yinshi_renwo" }
