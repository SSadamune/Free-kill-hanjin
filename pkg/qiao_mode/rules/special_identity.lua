-- Printed special identities. The printed spy kingdom stays the original kingdom.
local H = require "packages.hegemony.util"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"

local M = {
  rebels = {},
  covers = {},
  invitation = "qiao_rebel_invite",
}

local function enabled(room)
  return room and Modes.allowsPack(room:getSettings("gameMode"), Modes.undeterminedPack)
end

-- Match the native limited-skill display window before the next public event.
function M.animate(room, owner, name)
  room:doAnimate("InvokeUltSkill", {name = name, player = owner.id, deputy = false})
  room:delay(2000)
end

local function actualMain(p)
  return p.general == "anjiang" and p:getMark("__heg_general") or p.general
end

function M.isRebel(p)
  return p and M.rebels[actualMain(p)] ~= nil and enabled(Fk:currentRoom())
end

function M.printedCover(room, name)
  local cover = M.covers[name]
  if cover and enabled(room) then return cover end
end

function M.spyCover(p)
  if not p then return end
  local cover = M.printedCover(Fk:currentRoom(), actualMain(p))
  if cover and p:getMark("__heg_init_kingdom") == cover then return cover end
end

-- Intended faction before the population check; the second result identifies a covered pair.
function M.revealKingdom(p, deputy)
  local cover = M.spyCover(p)
  if not cover then return p:getMark("__heg_kingdom") end
  if deputy and p.general == "anjiang" and not p.dead then return cover, cover end
  return Fk.generals[actualMain(p)].kingdom, cover
end

function M.publiclyProtected(p, deputy)
  return not deputy and p and (p.general ~= "anjiang" and (M.isRebel(p) or M.spyCover(p) ~= nil)) or false
end

function M.selfProtected(p, deputy)
  if deputy or not M.spyCover(p) then return false end
  if not (ServerPlayer and p:isInstanceOf(ServerPlayer)) then return p == Self end
  local logic = p.room.logic
  local event = logic and logic:getCurrentEvent()
  local skill = event and event:findParent(GameEvent.SkillEffect, true)
  return skill and skill.data.who == p
end

function M.preventOperation(p, deputy)
  if deputy or not p then return false end
  if M.spyCover(p) and p.general == "anjiang" then
    if not M.selfProtected(p, deputy) then p:revealGeneral(false) end
    return true
  end
  return M.publiclyProtected(p, false)
end

function M.blocksKingdom(p, kingdom)
  if not kingdom or (p.tag and p.tag.qiao_founding_country) or p.kingdom == kingdom or not M.fixedFaction(p) then return false end
  return p.kingdom ~= "unknown" or kingdom ~= p:getMark("__heg_kingdom")
end

function M.installRoom(room)
  local change, choose = room.changeKingdom, room.askToChoice
  function room:changeKingdom(p, kingdom, ...)
    if not M.blocksKingdom(p, kingdom) then return change(self, p, kingdom, ...) end
  end
  function room:askToChoice(p, params)
    if params.prompt == "#wild_join-choose" and M.fixedFaction(p) then return "Cancel" end
    return choose(self, p, params)
  end
end

function M.fixedFaction(p)
  return enabled(Fk:currentRoom()) and (M.isRebel(p) or M.spyCover(p) or p:getMark("__heg_join_wild") ~= 0)
end

local function capacity(room, p, kingdom)
  local faq = require "packages.qiao.pkg.qiao_mode.rules.faq_core_rules"
  return faq.count_kingdom(room, kingdom, p) >= faq.max_kingdom_players(room)
end

local function exposed(room, cover, except)
  local spies = table.filter(room.alive_players, function(other)
    return other ~= except and other.general == "anjiang" and other.kingdom == cover
      and M.spyCover(other) == cover
  end)
  if #spies > 1 then room:sortByAction(spies) end
  return spies
end

-- Called before the engine decides the first reveal's kingdom (and before overflow).
function M.beforeReveal(room, p, deputy)
  if not enabled(room) then return end
  local previous = p.kingdom
  local intended, cover = M.revealKingdom(p, deputy)
  if cover then
    room:setPlayerMark(p, "__heg_kingdom", intended)
  end
  if type(intended) ~= "string" or intended == "wild" then return end
  if previous ~= "unknown" and not (cover and previous ~= intended) then return end
  local faq = require "packages.qiao.pkg.qiao_mode.rules.faq_core_rules"
  if not faq.guaranteed_kingdom(room, p) and capacity(room, p, intended) then
    for _, other in ipairs(exposed(room, intended, p)) do
      other:revealGeneral(false)
      if not capacity(room, p, intended) then break end
    end
    if cover and deputy and intended == cover and capacity(room, p, intended) and p.general == "anjiang" then
      p:revealGeneral(false)
      return
    end
  end
  if cover and previous ~= "unknown" and previous ~= intended then
    -- Let the ordinary reveal apply the real faction's population cap. No
    -- intermediate unknown property is sent to clients.
    p.kingdom = "unknown"
  end
end

function M.afterHide(room, p)
  local cover = M.spyCover(p)
  if not cover or p.dead or p.general ~= "anjiang" or p.deputyGeneral == "anjiang" or p.kingdom == cover then return end
  room:setPlayerMark(p, "__heg_kingdom", cover)
  room:setPlayerProperty(p, "kingdom", cover)
  if not require("packages.qiao.pkg.qiao_mode.rules.faq_core_rules").guaranteed_kingdom(room, p)
    and capacity(room, p, cover) then p:revealGeneral(false) end
end

function M.beforeVictory(room, faction)
  if not enabled(room) then return false end
  local spies = exposed(room, faction)
  for _, p in ipairs(spies) do
    if p.general == "anjiang" and p.kingdom == faction then p:revealGeneral(false) end
  end
  return #spies > 0
end

local function joinable(p)
  local exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
  return not (M.fixedFaction(p) or p:getMark("__heg_construct_wild") ~= 0
    or exchange.isLordPosition(p, false) or exchange.isLordPosition(p, true)
    or exchange.isWildGeneral(exchange.actualGeneral(p, false)) or exchange.isWildGeneral(exchange.actualGeneral(p, true)))
end

local function enter(room, p, country)
  p.tag.qiao_founding_country = true
  room:setPlayerMark(p, "__heg_kingdom", country)
  room:setPlayerProperty(p, "role_shown", true)
  room:setPlayerProperty(p, "role", country)
  room:changeKingdom(p, country, true)
  p.tag.qiao_founding_country = nil
end

local function invite(room, owner)
  local adaptation = require "packages.qiao.pkg.qiao_mode.rules.adaptation"
  if owner:getMark("__heg_join_wild") ~= 0 or (owner:getMark("__heg_construct_wild") ~= 0
    and table.find(room:getOtherPlayers(owner), function(p) return H.compareKingdomWith(owner, p) end)) then return end
  local order = table.filter(room:getOtherPlayers(owner), function(other)
    return adaptation.conditionSatisfied(room, other, "gujun")
  end)
  room:sortByAction(order)
  local countries = table.filter(H.wildKingdoms, function(k)
    return k ~= "heg_han" and k ~= "heg_jin" and not table.find(room.players, function(p)
      return p.role == k or p.kingdom == k
    end)
  end)
  if #countries == 0 then return end
  local country = room:askToChoice(owner, {choices = countries, skill_name = M.invitation, prompt = "#qiao_rebel-found"})
  if not table.contains(countries, country) then return end
  M.animate(room, owner, M.invitation)
  owner.tag.qiao_rebel_started = true
  local spec = M.rebels[actualMain(owner)]
  local remaining = spec and spec.responseLimit and spec.responseLimit(owner) or 1
  enter(room, owner, country)
  for _, other in ipairs(order) do
    if owner.dead or owner:isRemoved() then break end
    if not other.dead and not other:isRemoved() and adaptation.conditionSatisfied(room, other, "gujun") then
      local choice = room:askToChoice(other, { choices = joinable(other) and {"qiao_rebel_join"} or {},
        all_choices = {"qiao_rebel_join"}, cancelable = true, skill_name = M.invitation,
        prompt = "#qiao_rebel-join::" .. owner.id .. ":" .. country })
      if choice == "qiao_rebel_join" and joinable(other) then
        room:setPlayerMark(owner, "__heg_construct_wild", 1)
        enter(room, other, country)
        room:setPlayerMark(other, "__heg_join_wild", 1)
        remaining = remaining - 1
        if remaining == 0 then break end
      end
    end
  end
end

function M.beforeFirstInvitation(p)
  return M.isRebel(p) and not p.tag.qiao_rebel_started
end

function M.afterKill(room, killer)
  if killer and not killer.dead and not killer:isRemoved() and M.beforeFirstInvitation(killer) then
    if killer.general == "anjiang" then killer:revealGeneral(false) end
    if not killer.dead and M.beforeFirstInvitation(killer) then invite(room, killer) end
  end
end

local function majority(room, p)
  local counts = H.getKingdomPlayersNum(room)
  local own = counts[H.getKingdom(p)] or 0
  if own == 1 then return true end
  for _, n in pairs(counts) do if n > own then return false end end
  return own > 0
end

local function idle(e)
  return not e or e.event == GameEvent.Game or e.event == GameEvent.Round or e.event == GameEvent.Turn or e.event == GameEvent.Phase
end

local function allPresentDetermined(room)
  return not table.find(room:getPresentPlayers(), function(p) return p.kingdom == "unknown" end)
end

local function settle(room, state)
  if state.resolving then return end
  local determined = state.pending and allPresentDetermined(room)
  state.pending, state.killPending, state.resolving = nil, nil, true
  if determined then state.done = true end
  local actors = determined and table.filter(room:getPresentPlayers(), M.isRebel) or {}
  room:sortByAction(actors)
  for _, p in ipairs(actors) do
    if not p.dead and not p:isRemoved() and M.isRebel(p) then
      if p.general == "anjiang" then p:revealGeneral(false) end
      if not p.dead and M.isRebel(p) and majority(room, p) then invite(room, p) end
    end
  end
  state.resolving = nil
  if state.resume and not room.game_finished then
    local resume = state.resume
    state.resume = nil
    resume()
  end
  if state.victim and not room.game_finished then
    local victim = state.victim
    state.victim = nil
    local winners = room:getGameMode():getWinner(victim)
    if winners ~= "" then room:gameOver(winners) end
  end
end

function M.observe(room, defer, killer)
  local state = room:getTag("qiao_rebel_state")
  if not state then state = {}; room:setTag("qiao_rebel_state", state) end
  if state.resolving then return end
  if killer and not killer.dead and M.beforeFirstInvitation(killer) then state.killPending = true end
  if not state.done and not state.pending and allPresentDetermined(room) then
    if table.find(room:getPresentPlayers(), M.isRebel) then state.pending = true else state.done = true end
  end
  if not (state.pending or state.killPending) then return end
  local event = room.logic:getCurrentEvent()
  if idle(event) then
    if not defer then settle(room, state) end
  elseif not state.anchor then
    while not idle(event.parent) do event = event.parent end
    state.anchor = event
    event:addExitFunc(function()
      event:addExitFunc(function()
        state.anchor = nil
        settle(room, state)
      end)
    end)
  end
end

function M.deferWinner(room, victim)
  local state = room:getTag("qiao_rebel_state")
  if state and (state.pending or state.killPending or state.resolving) then state.victim = victim; return true end
end

-- The upstream GeneralShown rule bypasses the mode winner on a unanimous
-- table. Postpone only its unanimity check, preserving its other reveal work.
function M.installShowRule()
  local effect = table.find(Fk.skill_skels.heg_rule.effects, function(e) return e.event == fk.GeneralShown end)
  local trigger, counts = effect.trigger, H.getKingdomPlayersNum
  local showing = setmetatable({}, {__mode = "k"})
  function effect:trigger(event, target, p, data)
    local room = p.room
    local state = room:getTag("qiao_rebel_state")
    if not state or not (state.pending or state.killPending or state.resolving) then return trigger(self, event, target, p, data) end
    local previous, outer = state.inShown, showing[room]
    showing[room] = state
    state.inShown = function()
      for _, n in pairs(counts(room)) do
        if n == #room.alive_players then return trigger(self, event, target, p, {}) end
      end
    end
    local result = trigger(self, event, target, p, data)
    state.inShown, showing[room] = previous, outer
    return result
  end
  function H.getKingdomPlayersNum(room, includeDead)
    local result = counts(room, includeDead)
    local state = showing[room]
    if state and state.inShown and not includeDead then
      for _, n in pairs(result) do
        if n == #room.alive_players then state.resume = state.inShown; return {} end
      end
    end
    return result
  end
end

return M
