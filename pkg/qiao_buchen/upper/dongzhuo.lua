local H = require "packages.hegemony.util"
local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local C = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"

local M = {
  source = "qiao__skill_em_qun006_1",
  entry = "qiao__mojun_xijieling",
  pile = "qiao_qizhen",
  used = "qiao_mojun_used",
}

function M.owner(p)
  if not p or p.dead or p:isRemoved() or p.kingdom ~= "qun" then return end
  return table.find(
    Fk:currentRoom():getPresentPlayers(),
    function(lord) return lord:hasShownSkill(M.source) and lord:hasSkill(M.source) end
  )
end

function M.assets(p)
  local owner = M.owner(p)
  if owner and Fk:currentRoom().current ~= p then return owner:getPile(M.pile) end
  return {}
end

function M.options(lord)
  return table.filter(
    { "qiao__mojun_fencheng", "qiao__mojun_luanwu" },
    function(option) return not table.contains(lord:getTableMark(M.used), option) end
  )
end

function M.canSacrifice(p)
  local name = Exchange.actualGeneral(p, true)
  return type(name) == "string" and name ~= "" and not Exchange.isSoldier(name)
end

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
      if hand then table.insertIfNeed(places, pile) end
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
  return M.assets(p), M.pile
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
    if #ids > 0 and not params.skip then self:throwCard(ids, params.skill_name, p, p) end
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
    local logic = self.logic
    local before = logic.current_event_id
    local parent = logic:getCurrentEvent()
    self:moveCards(table.unpack(moves))
    if pile ~= Sun.pile or who.dead then return end
    -- 只认本次支付的实际移动；空吟等后续移动和嵌套支付各自结算。
    local paid = logic:getEventsByRule(GameEvent.MoveCards, 1, function(e)
      return e.parent == parent and table.find(e.data, function(move)
        return move.from == moves[1].from and move.proposer == who and move.moveReason == fk.ReasonDiscard
          and move.toArea == Card.DiscardPile and table.find(move.moveInfo, function(info)
            return info.fromSpecialName == pile and table.contains(shared, info.cardId)
          end)
      end)
    end, before)
    if #paid > 0 then
      who:drawCards(2, Sun.source)
    end
  end
end

function M.sync(room)
  M.install(room)
  for _, to in ipairs(room.players) do
    local desired = M.owner(to) ~= nil
    local present = to:hasSkill(M.entry, true, true)
    if desired and not present then
      room:handleAddLoseSkills(to, M.entry, nil, false, true)
    elseif not desired and present then
      room:handleAddLoseSkills(to, "-" .. M.entry, nil, false, true)
    end
  end
end

function M.resolve(p, choice)
  local room = p.room
  local targets = table.filter(room:getPresentPlayers(), function(to) return to ~= p end)
  room:sortByAction(targets)
  local last = 0
  for _, to in ipairs(targets) do
    if not to.dead and not to:isRemoved() then
      if choice == "qiao__mojun_fencheng" then
        local maximum = M.discardableCount(to, {include_equip = true, skill_name = choice})
        local ids = {}
        if maximum > last then
          ids = room:askToDiscard(
            to,
            {
              min_num = last + 1,
              max_num = maximum,
              include_equip = true,
              skill_name = choice,
              cancelable = true,
              prompt = "#qiao_mojun-burn:::" .. (last + 1),
            }
          )
        end
        last = #ids
        if last == 0 then
          room:damage { from = p, to = to, damage = 2, damageType = fk.FireDamage, skillName = choice }
        end
      else
        local others = table.filter(room:getPresentPlayers(), function(other) return other ~= to end)
        local nearest = math.huge
        for _, other in ipairs(others) do
          nearest = math.min(nearest, to:distanceTo(other))
        end
        local ids = table.map(
          table.filter(others, function(other) return to:distanceTo(other) == nearest end),
          function(other) return other.id end
        )
        local use = #ids > 0
          and C.askToUseCard(
            room,
            to,
            {
              names = C.concreteNames("slash"),
              pattern = "slash",
              skill_name = choice,
              policy = C.bypassDistance(),
              extra_data = { exclusive_targets = ids },
              cancelable = true,
              prompt = "#qiao_mojun-chaos",
            }
          )
        if use then
          room:useCard(use)
        else
          room:loseHp(to, 1, choice)
        end
      end
    end
  end
end

function M.attached(name, text)
  local skill = fk.CreateSkill { name = name, tags = { Skill.Limited } }
  skill.qiaoImplemented = true
  skill:addEffect("active", {
    card_num = 0, target_num = 0,
    prompt = "#" .. name .. "-activate",
    can_use = function(self, p) return p:usedSkillTimes(name, Player.HistoryGame) == 0 end,
    on_use = function(self, room, effect) M.resolve(effect.from, name) end,
  })
  Fk:loadTranslationTable { [":" .. name] = text }
  return skill
end

return M
