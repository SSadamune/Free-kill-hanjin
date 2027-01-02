-- 主动明置只比较原生请求给出的选项。不为试算改势力、预亮或取得技能。
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Deferred = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom"
local FAQ = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faq_core_rules"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Effects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Hidden = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hidden_targets"
local Mark = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Team = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.team_reveal"
local Influence = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.influence_reveal"
local Array = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.array_summon"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.commander_reveal"
local Ascend = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.ascension_reveal"
local Declarations = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.declarations"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local M = {}

local function covers(name)
  return Team.covers(name) or Array.covers(name) or Influence.covers(name)
end

local function position(ai, deputy, choices)
  local p = ai.player
  if Exchange.publicGeneral(p, deputy) ~= "anjiang" or p:prohibitReveal(deputy) then return end
  local general = Exchange.actualGeneral(p, deputy)
  local option = table.find(choices, function(c)
    if deputy then return c == "revealDeputy:::" .. general or c == "ziqiao_turn_reveal_deputy:::" .. general
      or c == "ziqiao_turn_reveal_also_deputy" end
    return c == "revealMain:::" .. general or c == "ziqiao_turn_reveal:::" .. general or c == "ziqiao_turn_reveal_also_main"
  end)
  if not option then return end
  local skills, relevant = {}, C.commanders[general] ~= nil
  -- 错误位置或失效的技能只用于识别本策略的处理范围，不能产生明置收益。
  if Fk.generals[general] then
    relevant = relevant or table.find(Fk.generals[general]:getSkillNameList(true), covers)
  end
  for key, name in pairs(Exchange.positionSkillKeys(ai.room, p, deputy, false)) do
    relevant = relevant or covers(name)
    if p:isFakeSkill(key) and Fk.skills[key]:isEffectable(p) then table.insert(skills, name) end
  end
  return { option = option, deputy = deputy, skills = skills, commander = C.commanders[general], relevant = relevant }
end

local function board(ai, slot, forced)
  local p, room = ai.player, ai.room
  local public = Diplomacy.publicFaction(p)
  local guaranteed = FAQ.guaranteed_kingdom(room, p)
  -- 多势力沿用声明询问的首个合法默认项。双亮时按两个位置的共同候选。
  local faction = public or forced or guaranteed or Deferred.revealOptions(room, p, slot)[1] or Hidden.ownFaction(ai)
  if not faction or faction == 0 or faction == "unknown" then return end
  if not public and not guaranteed and (faction == "wild"
    or FAQ.count_kingdom(room, faction, p) >= FAQ.max_kingdom_players(room)) then return end
  local b = { ai = ai, p = p, faction = faction, card = Diplomacy.pointsPerCard, public = public,
    present = room:getPresentPlayers(), side = {p}, allies = {}, others = {}, friend = {}, enemy = {}, enemies = {} }
  local possible = 0
  for _, other in ipairs(b.present) do
    if other ~= p then
      table.insert(b.others, other)
      local known = Diplomacy.publicFaction(other)
      if not known then
        local side = Hidden.side(ai, other)
        if side ~= "enemy" then possible = possible + (side == "friend" and 1 or 0.2) end
      elseif (public and ai:isFriend(other)) or (not public and known == faction) then
        b.friend[other] = true
        table.insert(b.allies, other)
        table.insert(b.side, other)
      else
        b.enemy[other] = true
        table.insert(b.enemies, other)
      end
    end
  end
  -- 尚未确定势力者只贡献配合预期，不能作为当前合法队友、阵法成员或移将者。
  b.team = math.min(2.5, #b.allies + math.min(0.8, possible))
  for _, id in ipairs(p:getCardIds("h")) do
    local card = Fk:getCardById(id)
    if card.trueName == "slash" then
      b.slash = true
      if card.color == Card.Black then b.blackSlash = true end
    elseif card.trueName == "jink" then b.jink = true end
  end
  return b
end

local function reward(b, both)
  local room, p = b.ai.room, b.p
  local value = 0
  if FAQ.allows_first_show_vanguard(room) and not room:getTag("TheFirstToShowRewarded")
    and p:getMark("_vanguard_gained") == 0 then value = Mark.vanguard end
  if both or p.general ~= "anjiang" or p.deputyGeneral ~= "anjiang" then
    value = value + p:getMark("HalfMaxHpLeft") * Mark.yinyangfish + p:getMark("CompanionEffect") * Mark.companion
  end
  -- 延后亮将仍可能拿到标记，只计提前领取的价值。
  return value * 0.25 / b.card
end

local function score(ai, slots, plan)
  local p = ai.player
  if not table.find(slots, function(slot) return slot.relevant end) then return end
  local single
  if #slots == 1 then single = slots[1].deputy end
  if single ~= true and p:getMark("__heg_wild") == 1 then return 0 end
  local b = board(ai, single, plan.kingdom)
  if not b then return 0 end
  b.full = plan.upgraded or #slots == 2 or p.general ~= "anjiang" or p.deputyGeneral ~= "anjiang"
  local specs, gain, cost = {}, 0, 0
  for _, slot in ipairs(slots) do
    local surprise = table.find(slot.skills, function(name)
      return Effects.recoveryReactions[name] or Effects.dyingProtection[name] or name == "ziqiao__skill_wu006_2"
    end)
    local price = math.min(0.45, math.max(1, #slot.skills) * 0.15) + (surprise and 0.2 or 0)
    cost = cost + price
    if slot.option == plan.flag then gain = gain + price + plan.net / b.card end
    if slot.commander then
      table.insert(specs, slot.commander)
      -- 自然触发时也会明置统领。只计提前到这个窗口能额外获得的机会。
      if plan.wait and table.find(slot.skills, function(name) return (plan.wait[name] or 0) > 0 end) then
        b.waitForTrigger = true
      end
    end
    for _, name in ipairs(slot.skills) do
      local value = Team.value(b, name) or Array.revealValue(b, name) or Influence.value(b, name)
      gain = gain + (value or 0)
    end
  end
  gain = gain + Commander.value(b, specs)
  if gain <= 0 then return 0 end
  if not b.public and not plan.upgraded then
    cost = cost + (#b.allies > 0 and 0.12 or 0.35) * (1 - 0.25 * Personality.axis(ai, "risk"))
  end
  local turns = ai.room.logic:getEventsOfScope(GameEvent.Turn, 3, function(e)
    return e.data.who == p
  end, Player.HistoryGame)
  local delay = math.max(0, #turns - 1) * 0.12
  local marks = plan.upgraded and 0 or reward(b, #slots == 2)
  return gain * (1 + 0.1 * Personality.axis(ai, "cooperation")) + delay + marks - cost
end

local function choose(ai, choices, plan)
  local main, deputy = position(ai, false, choices), position(ai, true, choices)
  if not main and not deputy then return end
  local best, value, relevant = plan.flag or "Cancel", (plan.net or 0) / Diplomacy.pointsPerCard, false
  local function consider(slots)
    local n = score(ai, slots, plan)
    if n == nil then return end
    relevant = true
    if n > value then
      value = n
      best = #slots == 2 and "revealAll" or slots[1].option
    end
  end
  if deputy then consider({deputy}) end
  if main then consider({main}) end
  if plan.both and main and deputy then consider({main, deputy}) end
  if relevant then return best, main and deputy and deputy.option, value end
end

function M.turn(ai, choices, also, flag, net, wait)
  -- 两次询问均在翻牌之前。第二问只消费本次计划，仍以真实候选为准。
  local pending = ai.alsoReveal
  ai.alsoReveal = nil
  if also and pending then
    return table.contains(choices, pending) and pending or "Cancel"
  end
  if not table.contains(choices, "Cancel") then return end
  local pick, firstDeputy, value = choose(ai, choices, {both = not also, flag = flag, net = net, wait = wait})
  if not also and Ascend.offered(choices) then
    local deputy = position(ai, true, choices)
    local upgrade, gain, extra = Ascend.best(ai, choices, function(kingdom)
      if not deputy then return 0 end
      return math.max(0, score(ai, {deputy}, {kingdom = kingdom, upgraded = true}) or 0)
    end)
    if gain > (value or 0) then
      if deputy then ai.alsoReveal = extra and "ziqiao_turn_reveal_also_deputy" or "Cancel" end
      return upgrade
    end
    if not pick then return "Cancel" end
  end
  if not pick then return flag end
  if pick == "revealAll" then
    ai.alsoReveal = "ziqiao_turn_reveal_also_main"
    return firstDeputy
  end
  if firstDeputy and pick ~= "Cancel" then ai.alsoReveal = "Cancel" end
  return pick
end

function M.respond(ai, choices, kingdom)
  local pick = choose(ai, choices, {both = table.contains(choices, "revealAll"), kingdom = kingdom})
  if pick and pick ~= "Cancel" then return pick end
end

local button = "reveal_skill&"
-- 原生按钮用客户端 player_skills 查锁定技；服务端暗将只列在 _fake_skills。
-- 仅为本次按钮构造视图，避免向实际角色授技或提前触发状态效果。
local function buttonView(ai)
  local p = ai.player
  local skills = table.simpleClone(p.player_skills)
  for _, deputy in ipairs({false, true}) do
    if Exchange.publicGeneral(p, deputy) == "anjiang" and not p:prohibitReveal(deputy) then
      for id, name in pairs(Exchange.positionSkillKeys(ai.room, p, deputy, false)) do
        if p:isFakeSkill(id) and Fk.skills[id]:isEffectable(p) and Fk.skills[name]:hasTag(Skill.Compulsory) then
          table.insertIfNeed(skills, Fk.skills[name])
        end
      end
    end
  end
  return setmetatable({player_skills = skills}, {__index = p})
end

function M.play(ai)
  local p = ai.player
  if not p:isFakeSkill(button) then return end
  local view = buttonView(ai)
  local interaction = Fk.skills[button]:interaction(view)
  if not interaction then return end
  local pick = choose(ai, interaction.choices, {})
  if not pick or pick == "Cancel" then return end
  local handler = ai.handler
  handler.player = view
  Declarations.prepareButton(ai, button)
  local enabled = table.contains(ai:getEnabledSkills(), button)
  if enabled then ai:selectSkill(button, true) end
  handler.player = p
  if not enabled then return end
  ai.handler:updateInteraction(pick)
  local reply = Requests.reply(ai)
  if reply ~= "" and reply.interaction_data == pick then return reply end
  ai:unSelectAll()
end

return M
