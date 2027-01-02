-- Public adapter for "增加/指定额外目标" in the HanJin national-war mode.
--
-- Design rules:
-- * The central algorithm only applies independent/common rules: the target
--   must be alive, not currently selected, and not prohibited by the card.
-- * The concrete card's own target condition is expressed by its CardSkill's
--   modTargetFilter (the engine's hook for extra/alternate targets).  The
--   central adapter checks the intrinsic use requirements before evaluating
--   replaceable target conditions.
-- * Cards with semantics that cannot be recovered from the current target list
--   (for example a group card that has already expanded its targets) attach a
--   structured rule to their own skill.  The rule supplies a stable selection
--   context and/or an explicit candidate predicate; the center only composes
--   it with the common rules above.
-- * A skill may provide a structured `target_condition` in the adaptation
--   entry.  It *replaces* the card's printed target condition (it is not ANDed
--   with it).  Quantity-only effects simply omit it and therefore keep the
--   printed condition.  Example:
--
--     A.addEntry(use, {
--       condition = "fujia", effect = "add_target",
--       target_condition = { max_distance = 1 }, -- or filter(room, use, target)
--     })
--
local E = {}
local TargetRoles = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.target_roles"

local rules = setmetatable({}, { __mode = "k" })

local function hegemony()
  return require "packages.hegemony.util"
end

--- Attach a structured extra-target rule to one concrete card skill.
--- rule fields (all optional):
---   context(room, use) -> any
---   selected(room, use, context) -> ServerPlayer[]   -- selection context for
---       the card's own modTargetFilter
---   requires_selection boolean                        -- no context => no candidate
---   filter(room, use, target, context) -> boolean     -- replaces modTargetFilter
---   sub_candidates(room, use, main, context) -> ServerPlayer[]
---       -- attached targets this main target can legally choose; when present a
---       -- candidate main target must have at least one, unless the card opts out
---       -- with allow_no_sub.
---   allow_no_sub boolean                             -- a main target with no legal
---       attached target is still a candidate; adding it skips the sub request.
function E.attach(skill, rule)
  assert(skill ~= nil, "ExtraTargets.attach needs a concrete card skill")
  assert(type(rule) == "table", "ExtraTargets.attach needs a rule table")
  for _, key in ipairs({ "context", "selected", "filter", "sub_candidates" }) do
    assert(rule[key] == nil or type(rule[key]) == "function",
      "ExtraTargets rule field must be a function: " .. key)
  end
  assert(rule.allow_no_sub == nil or type(rule.allow_no_sub) == "boolean",
    "ExtraTargets allow_no_sub must be a boolean")
  rules[skill] = rule
  return rule
end

function E.ruleFor(card)
  local skill = type(card) == "table" and card.skill or nil
  return skill and rules[skill] or nil
end

--- Cards that use a role target list can receive role extra targets.  Equipment
--- and delayed tricks cannot; a passive response card whose target is a card
--- (闪、无懈可击) is represented by `use.toCard` and likewise has no role list.
function E.isRoleTargetUse(use)
  local card = use and use.card
  if card == nil then return false end
  if card.type == Card.TypeEquip or card.sub_type == Card.SubtypeDelayedTrick then return false end
  if use.toCard ~= nil then return false end
  return card.skill ~= nil and type(card.skill.modTargetFilter) == "function"
end

--- 基础目标资格不随技能指定的目标条件改变。
function E.meetsIntrinsicTargetRequirements(player, card, target)
  local name = card.trueName
  if name == "slash" then return target ~= player end
  return (name ~= "peach" and name ~= "ziqiao__peach") or target:isWounded()
end

local function commonLegal(use, target)
  return target ~= nil
    and target:isAlive()
    and not target:isRemoved()
    and not table.contains(use.tos or {}, target)
    and E.meetsIntrinsicTargetRequirements(use.from, use.card, target)
    and not use.from:isProhibited(target, use.card)
end

--- Shared structured target condition.  This is used by both the extra-target
--- adapter and the initial-use target policy so the two cannot drift.
--- Supported fields (all ANDed):
---   filter(room, player, card, target) -> boolean
---   other_roles (boolean; target ~= player)
---   distance / min_distance / max_distance (integer, from the user)
---   same_kingdom / different_kingdom (boolean)
---   kingdom (string, actual Hegemony kingdom)
---   area_has_cards ("h"/"e"/"j"/"hej"/true)
function E.matchesTarget(room, player, card, target, condition)
  if type(condition) ~= "table" or not E.meetsIntrinsicTargetRequirements(player, card, target) then return false end
  if condition.filter ~= nil
    and condition.filter(room, player, card, target) ~= true then return false end
  if condition.other_roles ~= nil and (target ~= player) ~= (condition.other_roles == true) then
    return false
  end
  local distance
  local function currentDistance()
    distance = distance or player:distanceTo(target)
    return distance
  end
  if condition.distance ~= nil and currentDistance() ~= condition.distance then return false end
  if condition.min_distance ~= nil and currentDistance() < condition.min_distance then return false end
  if condition.max_distance ~= nil and currentDistance() > condition.max_distance then return false end
  local H = hegemony()
  if condition.same_kingdom ~= nil then
    if H.compareKingdomWith(target, player) ~= (condition.same_kingdom == true) then return false end
  end
  if condition.different_kingdom ~= nil then
    if H.compareKingdomWith(target, player, true) ~= (condition.different_kingdom == true) then return false end
  end
  if condition.kingdom ~= nil then
    if H.getKingdom(target) ~= condition.kingdom then return false end
  end
  if condition.area_has_cards ~= nil then
    local area = condition.area_has_cards
    if area == true then area = "hej" end
    local ids = {}
    for code in tostring(area):gmatch(".") do
      table.insertTable(ids, target:getCardIds(code))
    end
    if #ids == 0 then return false end
  end
  if condition.in_attack_range_of ~= nil then
    local anchor = room:getPlayerById(condition.in_attack_range_of)
    if anchor == nil or anchor.dead or not anchor:inMyAttackRange(target) then
      return false
    end
  end
  return true
end

--- Backwards-compatible use-shaped condition used by adaptation add_target.
--- Table filters in this API historically receive (room, use, target); the
--- shared initial-use API uses (room, player, card, target).
function E.matchesCondition(room, use, target, condition)
  if type(condition) == "function" then return condition(room, use, target) == true end
  if type(condition) == "table" and condition.filter ~= nil then
    local wrapped = table.simpleClone(condition)
    local filter = condition.filter
    wrapped.filter = function(room2, player, card, target2)
      return filter(room2, use, target2)
    end
    return E.matchesTarget(room, use.from, use.card, target, wrapped)
  end
  return E.matchesTarget(room, use.from, use.card, target, condition)
end

local function ruleContext(rule, room, use)
  if rule == nil or rule.context == nil then return nil end
  return rule.context(room, use)
end

local function selectionFor(rule, room, use, context)
  if rule == nil then return use.tos end
  if rule.selected ~= nil then return rule.selected(room, use, context) or {} end
  return use.tos
end

local function subCandidates(room, use, main, rule, context)
  if rule == nil or rule.sub_candidates == nil then return {} end
  local list = rule.sub_candidates(room, use, main, context) or {}
  return table.filter(list, function(player)
    return player ~= nil and player ~= main and player:isAlive() and not player:isRemoved()
  end)
end

--- Public candidate query. `opts.target_condition` replaces the printed target
--- condition. `opts.excluded_player_id` excludes a player independently of it.
--- The target list is recomputed from current state.
function E.candidates(room, use, opts)
  if use == nil or use.from == nil or use.card == nil then return {} end
  if not E.isRoleTargetUse(use) then return {} end
  opts = opts or {}
  local rule = E.ruleFor(use.card)
  local context = ruleContext(rule, room, use)
  local explicit = opts.target_condition
  local selected
  if explicit == nil then
    selected = selectionFor(rule, room, use, context)
    if rule ~= nil and rule.requires_selection and (type(selected) ~= "table" or #selected == 0) then
      return {}
    end
  end

  local result = {}
  for _, target in ipairs(room:getPresentPlayers()) do
    if target.id ~= opts.excluded_player_id and commonLegal(use, target) then
      local legal
      if explicit ~= nil then
        legal = E.matchesCondition(room, use, target, explicit)
      elseif rule ~= nil and rule.filter ~= nil then
        legal = rule.filter(room, use, target, context) == true
      else
        legal = use.card.skill:modTargetFilter(use.from, target, selected, use.card, use.extra_data) == true
      end
      if legal and rule ~= nil and rule.sub_candidates ~= nil and not rule.allow_no_sub then
        legal = #subCandidates(room, use, target, rule, context) > 0
      end
      if legal then table.insert(result, target) end
    end
  end
  return result
end

function E.isCandidate(room, use, target, opts)
  if target == nil then return false end
  return table.contains(E.candidates(room, use, opts), target)
end

--- Public attached-target query.  A card with `sub_candidates` must choose one
--- of these for each newly added main target; it is independent of the sub
--- target already used by the original main target.
function E.subCandidates(room, use, main, opts)
  if use == nil or main == nil then return {} end
  local rule = E.ruleFor(use.card)
  return subCandidates(room, use, main, rule, ruleContext(rule, room, use))
end

local function withBypass(extra_data)
  local ret = extra_data and table.simpleClone(extra_data) or {}
  ret.bypass_distances = true
  return ret
end

--- Legality of one main target that was added after the initial selection
--- (group expansion or "target +1"), or rechecked at PreCardUse.  Unlike
--- E.isCandidate this does not require the target to be absent from use.tos.
--- The concrete card's own extra-target interface is used; an explicit
--- strategy condition replaces it exactly as it replaces the printed condition.
function E.targetLegal(room, use, target, opts)
  if use == nil or use.from == nil or use.card == nil then return false end
  if not E.isRoleTargetUse(use) then return false end
  if target == nil or not target:isAlive() or target:isRemoved() then return false end
  if not E.meetsIntrinsicTargetRequirements(use.from, use.card, target)
    or use.from:isProhibited(target, use.card) then return false end
  opts = opts or {}

  local explicit = false
  for _, entry in ipairs(opts.entries or {}) do
    if entry.effect == "add_target" and entry.target_condition ~= nil
      and E.matchesCondition(room, use, target, entry.target_condition) then
      explicit = true
      break
    end
  end

  local legal
  if explicit then
    legal = true
  elseif opts.condition ~= nil then
    -- Scripted strategy ("视为对 X 名其他角色使用……"): the structured
    -- condition replaces the card's printed target condition, not adds to it.
    legal = E.matchesTarget(room, use.from, use.card, target, opts.condition)
  else
    local rule = E.ruleFor(use.card)
    local context = ruleContext(rule, room, use)
    if rule ~= nil and rule.filter ~= nil then
      legal = rule.filter(room, use, target, context) == true
    else
      local selected = use.tos
      if rule ~= nil and rule.selected ~= nil then
        selected = rule.selected(room, use, context) or {}
      end
      local extra_data = opts.extra_data or use.extra_data
      if opts.bypass_distance then extra_data = withBypass(extra_data) end
      legal = use.card.skill:modTargetFilter(use.from, target, selected, use.card, extra_data) == true
    end
  end
  if not legal then return false end

  local rule = E.ruleFor(use.card)
  local context = ruleContext(rule, room, use)
  if rule ~= nil and rule.sub_candidates ~= nil and not rule.allow_no_sub then
    return #subCandidates(room, use, target, rule, context) > 0
  end
  return true
end

--- Legality of one attached sub target for a concrete main target.  The card's
--- own structural rule decides; there is no generic "same as the first target's
--- sub target" inheritance.
function E.subTargetLegal(room, use, main, sub, opts)
  if use == nil or use.from == nil or use.card == nil or main == nil or sub == nil then
    return false
  end
  if sub == main or not sub:isAlive() or sub:isRemoved() then return false end
  if use.from:isProhibited(sub, use.card) then return false end
  local rule = E.ruleFor(use.card)
  if rule ~= nil and rule.sub_candidates ~= nil then
    return table.contains(E.subCandidates(room, use, main, opts), sub)
  end
  local skill = use.card.skill
  if type(skill.modTargetFilter) ~= "function" then return false end
  return skill:modTargetFilter(use.from, sub, { main }, use.card,
    opts and opts.extra_data or use.extra_data) == true
end

function E.askSubTarget(room, player, card, main, params)
  if #params.targets == 0 then return end
  params.min_num, params.max_num = 1, 1
  params.extra_data = TargetRoles.extraForCollateral(card, main)
  local chosen = room:askToChoosePlayers(player, params)
  return chosen and chosen[1]
end

-- Public evidence for a later nullification decision. Attribute each target
-- separately in case a skill changes the user or redirects the trick.
function E.recordTrickChoice(use, target)
  if use.card.type ~= Card.TypeTrick then return end
  use.ziqiaoTrickTargetChoosers = use.ziqiaoTrickTargetChoosers or {}
  use.ziqiaoTrickTargetChoosers[target] = use.from
  if use.card.trueName == "collateral" then
    use.ziqiaoChosenSubTargets = use.ziqiaoChosenSubTargets or {}
    use.ziqiaoChosenSubTargets[target] = table.simpleClone(use:getSubTos(target))
  end
end

--- 先完成所有选人询问，允许触发技在支付代价时选择、生效时再加入目标。
function E.chooseTarget(room, use, opts)
  if use == nil or use.from == nil or use.card == nil then return false end
  if use.from.dead then return false end
  opts = opts or {}
  local rule = E.ruleFor(use.card)
  local candidates = E.candidates(room, use, opts)
  if opts.eligible then candidates = table.filter(candidates, opts.eligible) end
  if #candidates == 0 then return false end
  local skill_name = opts.skill_name or "#ziqiao_adaptation_rule"
  local prompt = opts.prompt or "#ziqiao_adaptation_add_target"
  local sub_prompt = opts.sub_prompt or "#ziqiao_adaptation_sub_target"

  local chosen = room:askToChoosePlayers(use.from, {
    min_num = 1, max_num = 1, targets = candidates,
    skill_name = skill_name,
    prompt = prompt,
    cancelable = true,
    extra_data = TargetRoles.extraForCollateral(use.card),
  })
  local main = chosen and chosen[1]
  if not table.contains(candidates, main) or use.from.dead or not E.isCandidate(room, use, main, opts) then return false end

  if rule ~= nil and rule.sub_candidates ~= nil then
    local subs = E.subCandidates(room, use, main, opts)
    if #subs == 0 then
      if rule.allow_no_sub then
        return { main = main, noSub = true }
      end
      return false
    end
    local sub = E.askSubTarget(room, use.from, use.card, main, {
      targets = subs,
      skill_name = skill_name,
      prompt = sub_prompt,
      cancelable = true,
    })
    if sub == nil or use.from.dead then return false end
    -- Both the main target condition and the attached-target condition may have
    -- changed while the second request was being answered.
    if not E.isCandidate(room, use, main, opts) then return false end
    if not table.contains(E.subCandidates(room, use, main, opts), sub) then return false end
    return { main = main, sub = sub }
  end
  return { main = main }
end

function E.applyTarget(room, use, choice, opts)
  if not choice or use.from.dead then return false end
  local main, sub = choice.main, choice.sub
  if not E.isCandidate(room, use, main, opts) or (opts and opts.eligible and not opts.eligible(main)) then return false end
  if sub then
    if not table.contains(E.subCandidates(room, use, main, opts), sub) then return false end
    use:addTarget(main, { sub })
  else
    use:addTarget(main)
    if choice.noSub then use.subTos[#use.tos] = {} end
  end
  E.recordTrickChoice(use, main)
  return true
end

function E.addTarget(room, use, opts)
  return E.applyTarget(room, use, E.chooseTarget(room, use, opts), opts)
end

--- 按实际牌效果顺序令剩余目标无效。当前目标的抵消仍可由〖贯石斧〗处理。
---@param effect CardEffectData
function E.nullifyRemainingTargets(effect)
  local targets = effect.use.tos
  local index = table.indexOf(targets, effect.to)
  if index > 0 and index < #targets then
    effect:setNullified(table.slice(targets, index + 1))
  end
end

Fk:loadTranslationTable {
  ["#ziqiao_adaptation_sub_target"] = "应变：请选择新增目标的合法副目标",
}

return E
