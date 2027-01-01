local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local M = {}
-- 仅用于展示本阶段〖正一〗对已用次数的实际调整，次数本身由阶段历史提供。
M.zhengyiDelta = "ziqiao_han061_zhengyi_delta-phase"

local idleUses = setmetatable({}, { __mode = "k" })
local idleReplies = setmetatable({}, { __mode = "k" })
local wrappedViewAs = setmetatable({}, { __mode = "k" })
local wrappedCardSkills = setmetatable({}, { __mode = "k" })
local EFFECT_REQUEST = "ziqiao_slash_effect_request"

-- 用常规【杀】的牌技能计算上限，保留 TargetModSkill 的次数修正。
-- Card:getSkill 会应用临时选目标用的代理，状态栏与预估无需进入这层。
function M.regularLimit(player, slash)
  slash = slash or Fk:cloneCard("ziqiao__slash")
  return slash.skill:getMaxUseTime(player, Player.HistoryPhase, slash)
end

-- 常规出杀在每个出牌阶段重新计次，〖血路〗结束阶段的弃牌数则查整个回合。
function M.remainingUses(player, historyScope)
  local limit = M.regularLimit(player)
  local used = player:usedCardTimes("slash", historyScope)
  return math.max(0, limit - used), limit, used
end

--- 【杀】在效果中的候选查询与执行使用同一份次数参数。
function M.effectTargetData(extra)
  local data = table.simpleClone(extra or {})
  data.bypass_times = true
  return data
end

function M.applyEffectUse(use)
  if type(use) == "table" and use.card and use.card.trueName == "slash" and not idleUses[use] then
    if not (use.extra_data or {}).bypass_times then
      use.extra_data = M.effectTargetData(use.extra_data)
    end
    use.extraUse = true
  end
  return use
end

function M.requestBypassesTimes(extra)
  return extra and (extra.bypass_times or extra[EFFECT_REQUEST])
end

-- 仅为本次选牌、选首目标放宽次数。不要写回请求或修改 withinTimesLimit，
-- 否则确认时无法分辨目标本来就合法，还是必须发动〖阙足〗。
local function slashRequestData(player, card, extra, ignoreTimesCandidate)
  if extra and extra.bypass_times then return extra end
  if M.requestBypassesTimes(extra) then return M.effectTargetData(extra) end
  local room = Fk:currentRoom()
  if player.phase == Player.Play and card and card.trueName == "slash" and Modes.inRoom(room) then
    local use = { from = player, card = card, extra_data = extra }
    if ignoreTimesCandidate(room, player, card, use) then
      return M.effectTargetData(extra)
    end
  end
  return extra
end

-- 引擎的 canUseTo 通过 fix_targets 指定目标。通常次数耗尽后，只有该范围内
-- 合法的首目标能让〖豹烈〗等目标修正放行，且此时仍照常计次。
local function canUseSlash(self, player, card, extra)
  if player:prohibitUse(card) then return false end
  return (extra and extra.bypass_times) or player.phase ~= Player.Play
    or self:withinTimesLimit(player, Player.HistoryPhase, card, "slash")
    or table.find(Fk:currentRoom():getPresentPlayers(), function(to)
      local fixed = extra and extra.fix_targets
      return to ~= player and (not fixed or table.contains(fixed, to.id))
        and self:withinTimesLimit(player, Player.HistoryPhase, card, "slash", to)
        and Util.CardTargetFilter(self, player, to, {}, card.subcards, card, extra)
    end) ~= nil
end

--- 两端按请求上下文检查【杀】，混合用牌请求中的其他牌仍遵循原参数。
function M.installCardChecks(ignoreTimesCandidate)
  local standardCanUse = Fk.skills.slash_skill.canUse
  for _, card in pairs(Fk.all_card_types) do
    local skill = card.trueName == "slash" and card.skill
    if skill and not wrappedCardSkills[skill] then
      wrappedCardSkills[skill] = true
      local canUse, targetFilter = skill.canUse, skill.targetFilter
      function skill:canUse(player, card, extra)
        local data = slashRequestData(player, card, extra, ignoreTimesCandidate)
        -- 仅替换标准【杀】的选牌判断，保留其他牌技能自定义的使用条件。
        if canUse == standardCanUse and Modes.inRoom(Fk:currentRoom()) then
          return canUseSlash(self, player, card, data)
        end
        return canUse(self, player, card, data)
      end
      function skill:targetFilter(player, target, selected, cards, card, extra)
        local data = slashRequestData(player, card, extra, ignoreTimesCandidate)
        return targetFilter(self, player, target, selected, cards, card, data)
      end
    end
  end
end

local function markIdleUse(use)
  if type(use) == "table" and use.card then idleUses[use] = true end
  return use
end

local function wrapViewAs(skill)
  if wrappedViewAs[skill] then return end
  wrappedViewAs[skill] = true
  local onUse = skill.onUse
  function skill:onUse(room, effect, card, params)
    if params ~= nil or idleReplies[room] ~= self then return onUse(self, room, effect, card, params) end
    -- 引擎会在回包函数内部执行视为使用。只标记视为技交回的牌，
    -- 其支付代价或执行其他效果途中产生的用牌仍属于结算。
    idleReplies[room] = nil
    return markIdleUse(onUse(self, room, effect, card, params))
  end
end

local function viewAsForReply(data)
  local id = type(data.card) == "table" and data.card.skill or data.special_skill
  local skill = id and Fk.skills[id]
  if skill and skill:isInstanceOf(ViewAsSkill) then return skill end
end

function M.installServer(room)
  local useReply = room.handleUseCardReply
  function room:handleUseCardReply(player, data, params)
    if params ~= nil or type(data) ~= "table" then return useReply(self, player, data, params) end
    -- 锁定引擎的 PlayCard 是唯一不传询问参数的正常回包入口。
    local skill = viewAsForReply(data)
    if skill then wrapViewAs(skill) end
    local previous = idleReplies[self]
    idleReplies[self] = skill
    local ok, result = pcall(useReply, self, player, data, params)
    idleReplies[self] = previous
    if not ok then error(result, 0) end
    return markIdleUse(result)
  end

  -- 引擎的效果用牌请求已经在选择时放宽次数。把同一语义保存到返回的
  -- 实际用牌，供转化、服务端复核及最终计次使用。
  for _, method in ipairs({ "askToUseCard", "askToUseRealCard", "askToUseVirtualCard" }) do
    local ask = room[method]
    room[method] = function(self, player, params)
      local request = table.simpleClone(params)
      request.extra_data = table.simpleClone(params.extra_data or {})
      -- 例如〖求签〗按通常次数使用。此选项只认服务端询问参数，
      -- 回包不能自行把一般效果的【杀】改为计次使用。
      if method == "askToUseVirtualCard" and params.ziqiao_regular_use then
        request.extra_data.bypass_times, request.extra_data.extraUse = false, false
        request.skip = true
        local use = markIdleUse(ask(self, player, request))
        if use and not params.skip then self:useCard(use) end
        return use
      end
      request.extra_data[EFFECT_REQUEST] = true
      return M.applyEffectUse(ask(self, player, request))
    end
  end

  local useCard = room.useCard
  function room:useCard(use)
    -- 只有普通回包直接产生的使用已登记。其余用牌默认属于效果结算，
    -- 即使在出牌阶段，或由普通回包选中的主动技间接产生。
    M.applyEffectUse(use)
    return useCard(self, use)
  end
end

return M
