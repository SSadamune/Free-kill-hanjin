-- 自弃牌共用的候选、代弃与实际支付张数。交给、重铸、弃他人牌单独结算。
local Qun = require "packages.qiao.pkg.qiao_buchen.upper.qizhen"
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

local function discardable(p, ids, spec, reason)
  return table.filter(ids, function(id)
    local card = Fk:getCardById(id)
    if p:prohibitDiscard(id) or not spec:match(card) then return false end
    if reason == "phase_discard" then
      for _, sk in ipairs(Fk:currentRoom().status_skills[MaxCardsSkill] or {}) do
        if sk:excludeFrom(p, card) then return false end
      end
    end
    return true
  end)
end

-- 吴势力使用“薪”，群势力使用“奇珍”。两者互斥，共用一次选牌和移牌。
local Sun = require "packages.qiao.pkg.qiao_bingqing.fa_sunce"
local function sharedPile(p)
  if p and p.kingdom == "wu" then return Sun.wood(p), Sun.pile end
  return Qun.assets(p), Qun.pile
end

local function ownDiscards(p, params)
  return discardable(p, p:getCardIds(params.include_equip and "he" or "h"),
    Exppattern:Parse(params.pattern or "."), params.skill_name)
end

local function sharedDiscards(p, params)
  local assets, pile = sharedPile(p)
  if #assets == 0 then return {}, pile end
  return discardable(p, assets, asHandPattern(params.pattern, pile), params.skill_name), pile
end

function M.discardableCards(p, params)
  local shared = sharedDiscards(p, params)
  return table.connect(ownDiscards(p, params), shared)
end

function M.discardableCount(p, params)
  return #M.discardableCards(p, params)
end

-- 主动技使用同一批合法牌；额外牌堆只展开来自旗上的牌。
function M.discardSkillPile(skill, player)
  local cards = sharedDiscards(player, {skill_name = skill.name})
  return cards
end

-- 记录这次支付前的持有者和区域，核对同一直接移牌事件中的所有移动分组。
-- 嵌套弃牌、牌移动后的再利用，以及被取消的移动均不能冒充本次支付。
local function countActualDiscards(room, payer, name, ids, discard)
  local sources = {}
  for _, id in ipairs(ids) do
    local owner = room:getCardOwner(id)
    local area = room:getCardArea(id)
    sources[id] = {owner = owner, area = area, pile = area == Card.PlayerSpecial and owner:getPileNameOfId(id)}
  end
  local logic = room.logic
  local before, parent = logic.current_event_id, logic:getCurrentEvent()
  discard()
  local count, moved = 0, {}
  logic:getEventsByRule(GameEvent.MoveCards, 1, function(e)
    if e.parent ~= parent or e.interrupted then return false end
    for _, move in ipairs(e.data) do
      if move.proposer == payer and move.skillName == name and move.toArea == Card.DiscardPile
        and move.moveReason == fk.ReasonDiscard then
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
    end
    return count == #ids
  end, before)
  return count, moved
end

-- 仅用于后续效果要求实际弃足这些牌的场合。重新检查提交的牌仍可由此人支付。
function M.discardForCost(player, ids, params)
  if #ids == 0 then return 0, {} end
  local candidates = M.discardableCards(player, params)
  for _, id in ipairs(ids) do
    if not table.removeOne(candidates, id) then return 0, {} end
  end
  return countActualDiscards(player.room, player, params.skill_name, ids, function()
    player.room:throwCard(ids, params.skill_name, player, player)
  end)
end

function M.install(room)
  if room.qiaoMojunInstalled then return end
  room.qiaoMojunInstalled = true
  local discard, throw = room.askToDiscard, room.throwCard
  function room:askToDiscard(p, params)
    local eligible, pile = sharedDiscards(p, params)
    if #eligible == 0 then return discard(self, p, params) end
    local own = ownDiscards(p, params)
    local groups = { { pile, eligible } }
    if #own > 0 then table.insert(groups, 1, { "$Hand", own }) end
    local max = math.min(params.max_num, #own + #eligible)
    if params.cancelable ~= false and max < params.min_num then return {} end
    local ids = self:askToChooseCards(p, {
      target = p,
      flag = { card_data = groups },
      min = math.min(params.min_num, max),
      max = max,
      cancelable = params.cancelable ~= false,
      skill_name = params.skill_name,
      prompt = params.prompt,
    })
    if #ids == 0 then return {} end
    if #ids < math.min(params.min_num, max) or #ids > max then return {} end
    local legal = M.discardableCards(p, params)
    for _, id in ipairs(ids) do
      if not table.removeOne(legal, id) then return {} end
    end
    if not params.skip then self:throwCard(ids, params.skill_name, p, p) end
    return ids
  end
  function room:throwCard(ids, name, who, proposer)
    local own, shared = {}, {}
    local assets, pile = sharedPile(who)
    for _, id in ipairs(Card:getIdList(ids)) do
      if table.contains(assets, id) and (not proposer or proposer == who) then
        table.insert(shared, id)
      else
        table.insert(own, id)
      end
    end
    if #shared == 0 then return throw(self, ids, name, who, proposer) end
    local moves = {
      {
        ids = shared,
        from = self:getCardOwner(shared[1]),
        toArea = Card.DiscardPile,
        moveReason = fk.ReasonDiscard,
        proposer = who,
        skillName = name,
      },
    }
    if #own > 0 then
      assert(table.every(own, function(id) return self:getCardOwner(id) == who end))
      table.insert(
        moves,
        { ids = own, from = who, toArea = Card.DiscardPile, moveReason = fk.ReasonDiscard, proposer = who, skillName = name }
      )
    end
    if pile ~= Sun.pile then
      self:moveCards(table.unpack(moves))
      return
    end
    local paid = countActualDiscards(self, who, name, shared, function()
      self:moveCards(table.unpack(moves))
    end)
    if paid > 0 and not who.dead then
      who:drawCards(2, Sun.source)
    end
  end
end

return M
