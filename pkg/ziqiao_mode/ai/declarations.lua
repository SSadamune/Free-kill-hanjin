-- Declared names come from the live interaction. In particular 死拒 exposes
-- translated labels, whereas CardNameBox sends the internal card name.
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local D = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_decisions"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local V = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_values"
local Native = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_view_as"
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local SameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"

local M = {}
local taoluan, botong = "ziqiao__skill_han004_1", "ziqiao__skill_han012_2"
local wuhuo, moumo = "ziqiao__skill_am_jin039_1", "ziqiao__skill_am_weishujin028_3"
local xuming, siju = "ziqiao__skill_shuhan053_1", "ziqiao__skill_shujin096_2"
local wuku = "ziqiao__skill_jin006_3"
local stages = {[wuku] = "draw", [taoluan] = "draw", [botong] = "setup", [wuhuo] = "draw", [moumo] = "disrupt",
  [xuming] = "draw", [siju] = "damage"}

-- RoomScene creates buttons only for getAllSkills(). Hidden generals keep
-- their own buttons in _manually_fake_skills. Register only on this request,
-- without granting the skill or changing the player's prelight state.
function M.prepareButton(ai, name)
  local handler = ai.handler
  local scene = handler.scene
  if not scene:getAllItems("SkillButton")[name] and handler:skillButtonValidity(name) then
    scene:addItem(require("ui_emu.common").SkillButton:new(scene, name))
    scene:update("SkillButton", name, {enabled = true})
  end
end

function M.prepare(ai, active)
  local handler = ai.handler
  if not handler or not handler.scene or not handler.skillButtonValidity then return end
  local scene, p = handler.scene, ai.player
  for _, skill in ipairs(p._manually_fake_skills or {}) do
    local name = skill.name
    local root = SameName.canonicalHistoryKey(name)
    if (stages[root] or active and active[root]) and not scene:getAllItems("SkillButton")[name]
      and p:isFakeSkill(skill) and skill:isEffectable(p)
      and require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.reactive_reveal").canReveal(p, skill) then
      M.prepareButton(ai, name)
    end
  end
end

local function materials(ai)
  local best, price
  for _, field in ipairs({"type", "suit"}) do
    local count = field == "type" and 3 or 4
    local ids, seen, total = {}, {}, 0
    for _ = 1, count do
      local id, score = R.bestCard(ai:getEnabledCards(), function(cid)
        if not seen[Fk:getCardById(cid)[field]] then return -Cost.value(ai, cid) end
      end)
      if not id then break end
      seen[Fk:getCardById(id)[field]] = true
      table.insert(ids, id)
      total = total - score
    end
    if #ids == count and (not price or total < price) then best, price = ids, total end
  end
  if best then
    local _, gift = D.bestFriend(ai, function(to) return D.draw(ai, to, #best) end)
    return best, math.max(0, price - gift)
  end
end

local function forecast(ai, gain)
  local suits, n = {}, 0
  for _, id in ipairs(ai.player:getPile("ziqiao_wu")) do
    local s = Fk:getCardById(id).suit
    if not suits[s] then suits[s], n = true, n + 1 end
  end
  -- Unknown judgement. A matching name also succeeds on a duplicate suit.
  return Personality.binaryValue(ai, 1 - n / 4, gain)
end

local function costOfTurn(ai)
  return (A.conditionSatisfied(ai.room, ai.player, "gujun") and 0.55 or 0.85) * Health.selfLoss(ai, 1)
end

local function tryCard(ai, name, button, pattern, budget)
  ai:selectSkill(button or name, true)
  local item = ai.handler.scene:getAllItems("Interaction")["1"]
  local choices = (name == xuming or name == wuku) and {false} or item and item.spec.choices or {}
  local best, value = nil, 0
  local function evaluate(cost)
    local card = ai.handler:getUsingCard()
    if not card or pattern and card.trueName ~= pattern then return end
    local reply, gain
    if budget then
      reply, gain = R.reply(ai), budget
    elseif name == wuku and (card.trueName == "archery_attack" or card.trueName == "savage_assault"
      or card.trueName == "burning_camps") then
      local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
      local outcome = Cards.groupOutcome(ai, card)
      if Damage.worth(outcome) then reply, gain = R.reply(ai), Damage.positionValue(ai, outcome) end
    else
      local limit = name == wuku and card.trueName == "iron_chain" and 2 or 1
      reply, gain = V.selectCardTargets(ai, card, limit, cost)
      if name == moumo and reply and #reply.targets ~= 1 then reply = nil end
    end
    if type(reply) == "table" then
      if name == wuhuo then gain = forecast(ai, gain) end
      if name == taoluan and #reply.targets > 0 then gain = gain + Income.unknown(ai, ai.player) end
      if gain - cost > value then best, value = reply, gain - cost end
    end
    ai:unSelectAllTargets()
  end
  for _, option in ipairs(choices) do
    local kind = option and Fk.all_card_types[option]
    if not pattern or kind and kind.trueName == pattern then
      if option then ai.handler:updateInteraction(option) end
      if name == botong then
        local ids, cost = materials(ai)
        if not ids then break end
        for _, id in ipairs(ids) do
          if table.contains(ai:getEnabledCards(), id) then ai:selectCard(id, true) end
        end
        evaluate(cost)
        for _, id in ipairs(ai:getSelectedCards()) do ai:selectCard(id, false) end
      elseif name == xuming or name == moumo or name == wuku then
        for _, id in ipairs(ai:getEnabledCards()) do
          ai:selectCard(id, true)
          evaluate(name ~= moumo and Cost.value(ai, id) or 0)
          ai:selectCard(id, false)
        end
      else
        evaluate(name == siju and costOfTurn(ai) or 0)
      end
    end
  end
  ai:unSelectAll()
  return best, value
end

function M.play(ai, name, stage, button)
  if stages[name] ~= stage then return end
  if name == wuku then
    -- Keep the existing attack, rescue and response policies. The recorded
    -- name fixes the trick, so only material and targets remain to be chosen.
    local last = require("packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_jin").lastUse(ai.player)
    local card = last and Fk.all_card_types[last]
    if not card or card.type ~= Card.TypeTrick or card.trueName == "duel"
      or card.trueName == "unexpectation" or card.trueName == "nullification" then return end
  end
  return tryCard(ai, name, button)
end

function M.answer(ai, pattern, budget)
  if ai.command ~= "AskForUseCard" then return end
  M.prepare(ai)
  local result, best = nil, 0
  for _, button in ipairs(ai:getEnabledSkills()) do
    local name = SameName.canonicalHistoryKey(button)
    if name == wuhuo or name == taoluan or name == botong then
      local reply, gain = tryCard(ai, name, button, pattern, budget)
      if reply and gain > best then result, best = reply, gain end
    end
  end
  return result
end

local native = {
  ["#ziqiao__skill_qun022a_2-use"] = true, ["#ziqiao__skill_jin022b_1-use"] = true,
  ["#ziqiao_xuchuan-use"] = true, ["#ziqiao_fuji-targets"] = true,
  ["#ziqiao_yibian-slash"] = true, ["#ziqiao_zhongyi-use"] = true,
}

function M.active(ai, skill, key, extra)
  if key == "#ziqiao_kanzhen-use" then
    return D.targets(ai, function(to) return D.feast(ai, to) end, 1)
  elseif native[key] then
    if key == "#ziqiao_zhongyi-use" and not D.pay(ai, 1) then return "" end
    return Native.nativeCard(ai, skill, extra)
  end
end

function M.heji(ai, data)
  if data[1] ~= "ziqiao__skill_wu086_1" then return end
  local to = D.player(ai, data[3]:split(":")[3])
  if not to or not ai:isEnemy(to) then return "" end
  local reply = Cards.play(ai)
  if reply then return reply end
  return M.answer(ai, "slash") or ""
end

return M
