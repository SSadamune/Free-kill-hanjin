-- 自弃牌共用的候选、代弃与实际支付张数。交给、重铸、弃他人牌单独结算。
local Qun = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.qizhen"
local M = {}

local function asHandPattern(pattern, pile)
  local spec = Exppattern:Parse(pattern or ".")
  for _, matcher in ipairs(spec.matchers) do
    local places = matcher.place
    if places then
      local hand = table.contains(places, "hand")
      for _, group in ipairs(places.neg or {}) do
        if
          type(group) == "table" and not table.contains(group, "hand")
          or type(group) == "string" and group ~= "hand"
        then
          hand = true
        end
      end
      -- 对旗上的实体按手牌解释整个区域条件，包括排除手牌的写法。
      matcher.place = hand and {pile} or {}
    end
  end
  return spec
end

local function discardable(p, ids, spec, params)
  return table.filter(ids, function(id)
    local card = Fk:getCardById(id)
    if p:prohibitDiscard(id) or not spec:match(card) then return false end
    if params.exclude_ids and table.contains(params.exclude_ids, id) then return false end
    if params.skill_name == "phase_discard" then
      for _, sk in ipairs(Fk:currentRoom().status_skills[MaxCardsSkill] or {}) do
        if sk:excludeFrom(p, card) then return false end
      end
    end
    return true
  end)
end

-- 吴势力使用“薪”，群势力使用“奇珍”。两者互斥，共用一次选牌和移牌。
local Sun = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local function sharedPile(p)
  if p and p.kingdom == "wu" then return Sun.wood(p), Sun.pile end
  return Qun.assets(p), Qun.pile
end

local function ownDiscards(p, params)
  return discardable(p, p:getCardIds(params.include_equip and "he" or "h"),
    Exppattern:Parse(params.pattern or "."), params)
end

local function sharedDiscards(p, params)
  if params.actual_only or (params.discard_mode == "effect" and p:isKongcheng()) then return {} end
  local assets, pile = sharedPile(p)
  if #assets == 0 then return {}, pile end
  return discardable(p, assets, asHandPattern(params.pattern, pile), params), pile
end

local function canAdd(id, selected, limits)
  if #selected >= limits.max or table.contains(selected, id) then return false end
  if limits.hand_cap and table.contains(limits.hand, id) then
    local handCount = 0
    for _, chosen in ipairs(selected) do
      if table.contains(limits.hand, chosen) then handCount = handCount + 1 end
    end
    if handCount >= limits.hand_cap then return false end
  end
  if limits.distinct_types then
    local cardType = Fk:getCardById(id).type
    return table.every(selected, function(chosen) return Fk:getCardById(chosen).type ~= cardType end)
  end
  return true
end

local function discardPlan(p, params)
  local handIds = p:getCardIds("h")
  local shared, pile = sharedDiscards(p, params)
  local own = ownDiscards(p, params)
  local hand, equip = table.simpleClone(shared), {}
  for _, id in ipairs(own) do
    table.insert(table.contains(handIds, id) and hand or equip, id)
  end
  local candidates = table.connect(own, shared)
  local limits = {
    max = params.max_num or #candidates,
    hand_cap = params.discard_mode == "effect" and #handIds or nil,
    hand = hand,
    distinct_types = params.distinct_types,
  }
  -- Use eligible equipment first, so that a type available in both areas
  -- need not occupy one of the limited hand slots.
  local sample = {}
  for _, id in ipairs(table.connect(equip, hand)) do
    if canAdd(id, sample, limits) then table.insert(sample, id) end
  end
  limits.max = #sample
  limits.min = params.min_num or 1
  if params.discard_mode == "effect" then limits.min = math.min(limits.min, limits.max) end
  return {own = own, shared = shared, pile = pile, cards = candidates,
    limits = limits, sample = sample, executable = limits.max >= limits.min}
end

-- Pure query for the current state. A zero-card ordinary effect can resolve
-- even though it has no discard to prompt for or move.
function M.check(p, params)
  return discardPlan(p, params)
end

function M.discardableCards(p, params)
  local shared = sharedDiscards(p, params)
  return table.connect(ownDiscards(p, params), shared)
end

function M.discardableCount(p, params)
  return discardPlan(p, params).limits.max
end

function M.canSelect(p, id, selected, params)
  local plan = discardPlan(p, params)
  return table.contains(plan.cards, id) and canAdd(id, selected, plan.limits)
end

-- 主动技使用同一批合法牌；额外牌堆只展开来自旗上的牌。
function M.discardSkillPile(skill, player)
  local cards = sharedDiscards(player, {skill_name = skill.name})
  return cards
end

-- 只查这次操作的直接移动。〖天钺〗、〖天授〗可拆分并改写去向和技能名。
local function discardMoves(room, actor, discard)
  local logic = room.logic
  local before, parent = logic.current_event_id, logic:getCurrentEvent()
  discard()
  local moves = {}
  logic:getEventsByRule(GameEvent.MoveCards, 1, function(e)
    if e.parent ~= parent or e.interrupted then return false end
    for _, move in ipairs(e.data) do
      if move.proposer == actor and move.moveReason == fk.ReasonDiscard and #move.moveInfo > 0 then
        table.insert(moves, move)
      end
    end
    return #moves > 0
  end, before)
  return moves
end

-- 指定角色为弃置执行者。发生〖挽危〗等替换时，以移动记录中的持有者和实体为准。
function M.discardFrom(actor, owner, ids, name)
  return discardMoves(actor.room, actor, function()
    actor.room:throwCard(ids, name, owner, actor)
  end)
end

-- 记录这次支付前的持有者和区域，核对同一直接移牌事件中的所有移动分组。
-- 嵌套弃牌、牌移动后的再利用，以及被取消的移动均不能冒充本次支付。
local function countActualDiscards(room, payer, ids, discard)
  local sources = {}
  for _, id in ipairs(ids) do
    local owner = room:getCardOwner(id)
    local area = room:getCardArea(id)
    sources[id] = {owner = owner, area = area, pile = area == Card.PlayerSpecial and owner:getPileNameOfId(id)}
  end
  local count, moved = 0, {}
  for _, move in ipairs(discardMoves(room, payer, discard)) do
    for _, info in ipairs(move.moveInfo) do
      local source = sources[info.cardId]
      if source and move.from == source.owner and info.fromArea == source.area
        and (source.area ~= Card.PlayerSpecial or info.fromSpecialName == source.pile) then
        count = count + 1
        moved[info.cardId] = true
        sources[info.cardId] = nil
      end
    end
  end
  return count, moved
end

-- 对已选定的合法牌执行一次弃置。改移仍计入，防止或取消的牌不计入。
-- 返回的张数和实体集合用于后效，不能据此判断消耗是否支付。
function M.discardAndCount(player, ids, name)
  if #ids == 0 then return 0, {} end
  return countActualDiscards(player.room, player, ids, function()
    player.room:throwCard(ids, name, player, player)
  end)
end

-- 分别返回实际弃置的实体和所选的牌。后者供调用方区分取消选择与移动被防止。
function M.askAndDiscard(player, params)
  local request = table.simpleClone(params)
  request.skip = true
  local ids = player.room:askToDiscard(player, request)
  local _, discarded = M.discardAndCount(player, ids, params.skill_name)
  return table.filter(ids, function(id) return discarded[id] end), ids
end

-- 服务端按当前牌区、禁弃条件及身份复核选择。重复提交同一实体不能支付两次。
function M.canPay(player, ids, params)
  if #ids == 0 then return false end
  local plan = discardPlan(player, params)
  if #ids < plan.limits.min or #ids > plan.limits.max then return false end
  local selected = {}
  for _, id in ipairs(ids) do
    if not table.contains(plan.cards, id) or not canAdd(id, selected, plan.limits) then return false end
    table.insert(selected, id)
  end
  return true
end

-- 发动消耗只要求合法执行弃置动作，去向被替换不撤销已经支付的消耗。
function M.payDiscardCost(player, ids, params)
  if not M.canPay(player, ids, params) then return false end
  player.room:throwCard(ids, params.skill_name, player, player)
  return true
end

-- 复核选牌并统计以此法弃置的牌。若还要从弃牌堆取牌，调用方须另查牌区。
function M.discardForCost(player, ids, params)
  if not M.canPay(player, ids, params) then return 0, {} end
  return M.discardAndCount(player, ids, params.skill_name)
end

-- 有代弃牌，或规则要求连同弃他人牌同批移动时，按各自的真实来源构造移动。
local function moveDiscards(room, payer, name, ids, otherMove)
  local assets, pile = sharedPile(payer)
  local own, shared = {}, {}
  for _, id in ipairs(ids) do
    table.insert(table.contains(assets, id) and shared or own, id)
  end
  if #shared == 0 and not otherMove then return false end
  local moves = {}
  if #shared > 0 then
    table.insert(moves, {ids = shared, from = room:getCardOwner(shared[1]), toArea = Card.DiscardPile,
      moveReason = fk.ReasonDiscard, proposer = payer, skillName = name})
  end
  if #own > 0 then
    assert(table.every(own, function(id) return room:getCardOwner(id) == payer end))
    table.insert(moves, {ids = own, from = payer, toArea = Card.DiscardPile,
      moveReason = fk.ReasonDiscard, proposer = payer, skillName = name})
  end
  if otherMove then table.insert(moves, otherMove) end
  if #shared > 0 and pile == Sun.pile then
    local paid = countActualDiscards(room, payer, shared, function()
      room:moveCards(table.unpack(moves))
    end)
    if paid > 0 and not payer.dead then payer:drawCards(2, Sun.source) end
  else
    room:moveCards(table.unpack(moves))
  end
  return true
end

-- 弃自己与另一角色各一张。只有自弃的一张可用旗牌代付。
function M.discardSelfAndOther(payer, id, other, otherId, params, otherArea)
  -- 国色的第二张固定来自判定区，也可在发动者自己面前。
  if id == otherId or (payer == other and otherArea ~= Player.Judge)
    or not table.contains(other:getCardIds(otherArea or "he"), otherId)
    or not M.canPay(payer, {id}, params) then return false end
  return moveDiscards(payer.room, payer, params.skill_name, {id}, {
    ids = {otherId}, from = other, toArea = Card.DiscardPile, moveReason = fk.ReasonDiscard,
    proposer = payer, skillName = params.skill_name,
  })
end

local selector = "ziqiao_discard_candidates"
Fk:addPoxiMethod {
  name = selector,
  card_filter = function(id, selected, data, limits) return canAdd(id, selected, limits) end,
  feasible = function(selected, data, limits) return #selected >= limits.min and #selected <= limits.max end,
  prompt = function(data, limits) return limits.prompt end,
  default_choice = function(data, limits) return limits.fallback end,
}
Fk:loadTranslationTable { [selector] = "弃置" }

local function minimumSelection(plan, preferred)
  local ids = {}
  if preferred then
    for _, id in ipairs(table.connect(preferred, plan.sample)) do
      if table.contains(plan.cards, id) and canAdd(id, ids, plan.limits) then
        ids[#ids + 1] = id
        if #ids == plan.limits.min then return ids end
      end
    end
    ids = {}
  end
  for i = 1, plan.limits.min do ids[i] = plan.sample[i] end
  return ids
end

local function askForPlan(room, player, params, plan)
  local limits, groups = plan.limits, {}
  if #plan.own > 0 then groups[#groups + 1] = {"$Hand", plan.own} end
  if #plan.shared > 0 then groups[#groups + 1] = {plan.pile, plan.shared} end
  local cancelable = params.cancelable ~= false
  local needsFilter = limits.distinct_types or (limits.hand_cap and #limits.hand > limits.hand_cap
    and limits.max > limits.hand_cap)
  if not needsFilter then
    local prompt = params.prompt
    if not prompt and params.skill_name == "phase_discard" then
      prompt = string.format("#AskForDiscard:::%d:%d", limits.max, limits.min)
    end
    return room:askToChooseCards(player, {target = player, flag = {card_data = groups},
      min = limits.min, max = limits.max, cancelable = cancelable,
      skill_name = params.skill_name, prompt = prompt})
  end
  limits.prompt = params.prompt or string.format("#AskForDiscard:::%d:%d", limits.max, limits.min)
  limits.skillName = params.skill_name
  limits.fallback = cancelable and {} or minimumSelection(plan)
  return room:askToPoxi(player, {poxi_type = selector, data = groups, extra_data = limits,
    skill_name = params.skill_name, cancelable = cancelable})
end

function M.install(room)
  if room.ziqiaoMojunInstalled then return end
  room.ziqiaoMojunInstalled = true
  local discard, throw = room.askToDiscard, room.throwCard
  function room:askToDiscard(p, params)
    local rules = params
    if params.skill_name == "phase_discard" and not params.discard_mode then
      rules = table.simpleClone(params)
      rules.discard_mode = "effect"
    end
    local plan = discardPlan(p, rules)
    if not rules.discard_mode and #plan.shared == 0 and not params.distinct_types then
      return discard(self, p, params)
    end
    if not rules.discard_mode and not plan.executable and params.cancelable == false then
      rules = table.simpleClone(params)
      rules.min_num = plan.limits.max
      plan = discardPlan(p, rules)
    end
    if not plan.executable or plan.limits.max == 0 then return {} end

    local ids
    if #plan.shared == 0 and not params.distinct_types then
      local request = table.simpleClone(params)
      request.min_num, request.max_num, request.skip = plan.limits.min, plan.limits.max, true
      if params.exclude_ids then request.pattern = tostring(Exppattern {id = plan.cards}) end
      ids = discard(self, p, request)
    else
      ids = askForPlan(self, p, params, plan)
    end
    if not M.canPay(p, ids, rules) then
      -- 效果弃的非空回包已确认选择；取消仍保留为空回包。
      local normalize = rules.discard_mode == "effect" and #ids > 0
      if params.cancelable ~= false and not normalize then return {} end
      plan = discardPlan(p, rules)
      if not plan.executable or plan.limits.min == 0 then return {} end
      ids = minimumSelection(plan, normalize and ids or nil)
    end
    if not params.skip then self:throwCard(ids, params.skill_name, p, p) end
    return ids
  end
  function room:throwCard(ids, name, who, proposer)
    if (not proposer or proposer == who) and moveDiscards(self, who, name, Card:getIdList(ids)) then return end
    return throw(self, ids, name, who, proposer)
  end
end

return M
