local H = require "packages.hegemony.util"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local Select = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.dianhua_select"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.dianhua_cards"
local M = { name = "ziqiao__skill_qun073_2", attached = "ziqiao_dianhua&", pile = "$ziqiao_falu" }

-- 只列可单独发动的时机。常驻修正、卸装结算、后续延时不能作为发动入口。
-- 值为 own 的时机还要求该实体确实在操作者自己的装备区。
local triggers, timings = {}, {}
local function register(timing, entries)
  table.insert(timings, timing)
  triggers[timing] = entries
end

register(fk.AskForCardUse, { ziqiao__eight_diagram = true, ziqiao__zouyu_fan = true })
register(fk.AskForCardResponse, { ziqiao__eight_diagram = true, ziqiao__zouyu_fan = true })
register(fk.CardEffectCancelledOut, { ziqiao__axe = true })
register(fk.TargetSpecifying, { ziqiao__blade = true })
register(fk.TargetSpecified, { ziqiao__qinggang_sword = true, ziqiao__black_chain = true, ziqiao__chixiao_sword = true,
    ziqiao__double_swords = true, ziqiao__dragon_phoenix = true })
register(fk.TargetConfirmed, { ziqiao__dark_armor = true, ziqiao__jinxiu_zhengpao = true })
register(fk.AfterCardUseDeclared, { ziqiao__bronze_sparrow = true })
register(fk.AfterCardTargetDeclared, { ziqiao__halberd = true })
register(fk.PreCardEffect, { ziqiao__vine = true, ziqiao__nioh_shield = true })
register(fk.DamageCaused, { ziqiao__kylin_bow = true })
register(fk.DamageInflicted, { ziqiao__vine = true, ziqiao__breastplate = "own" })
register(fk.DetermineDamageInflicted, { ziqiao__peace_spell = true })
register(fk.Damage, { ziqiao__triblade = true })
register(fk.EnterDying, { ziqiao__dragon_phoenix = true })
register(fk.AfterDying, { ziqiao__xuehai_mowangzun = "own" })
register(fk.EventPhaseChanging, { ziqiao__shenshou_sizhao = "own" })
register(fk.EventPhaseStart, { ziqiao__jade_seal = true, ziqiao__taigong_tactics = true,
    ziqiao__zhoujun_lingbingyin = true })
register(fk.EventPhaseEnd, { ziqiao__taigong_tactics = true })
register(fk.DrawNCards, { ziqiao__jade_seal = true, ziqiao__xuwang_zhimian = true })
register(fk.AfterCardsMove, { ziqiao__wonder_map = "own", ziqiao__zhoujun_lingbingyin = "own" })

local function sources(player)
  local room = Fk:currentRoom()
  local colors = {}
  if not Present.isPresent(player) or not Modes.inRoom(room) then return colors end
  for _, owner in ipairs(room:getPresentPlayers()) do
    local pile = owner:getPile(M.pile)
    if #pile > 0 and owner:hasShownSkill(M.name)
      and (player == owner or H.compareKingdomWith(player, owner)) then
      for _, id in ipairs(pile) do
        local color = Fk:getCardById(id, true).color
        colors[color] = colors[color] or {}
        table.insert(colors[color], id)
      end
    end
  end
  return colors
end

-- 两张牌沿用标准包技能，原条件把「持有技能」写死在 player:hasSkill 内。
-- 这里只对借用者检查余下的牌与目标条件。费用、结算和青釭标记清理仍走原技能。
local reused = {
  ziqiao__qinggang_sword = {
    name = "#qinggang_sword_skill",
    accepts = function(player, target, data)
      return player == target and data.card and data.card.trueName == "slash" and not data.to.dead
    end,
  },
  ziqiao__nioh_shield = {
    name = "#nioh_shield_skill",
    accepts = function(player, target, data)
      return data.to == player and data.card.trueName == "slash" and data.card.color == Card.Black
    end,
  },
}

local function original(player, item, request)
  local access = triggers[request.timing] and triggers[request.timing][item.name]
  if not access or (access == "own" and item.owner ~= player) then return end
  for _, effect in ipairs(item.skill:getSkeleton().effects) do
    if effect.event == request.timing then
      local rule = reused[item.name]
      if rule then return rule.accepts(player, request.target, request.data) and effect or nil end
      -- 只给条件检查一个临时视图。不写全局技能、不临时穿装备，避免连带获得距离、
      -- 手牌上限或玉玺的大势力效果。后续支付和效果仍由原技能处理。
      local check = setmetatable({ ziqiao_borrowed = true }, { __index = effect })
      if check:triggerable(request.event, request.target, player, request.data) then return effect end
    end
  end
end

local function allowed(player, item, request)
  if not item.skill or not item.skill:isEffectable(player) then return false end
  if (item.name == "ziqiao__sihai_liuqian" or item.name == "ziqiao__wooden_ox") and item.owner ~= player then
    return false
  end
  item.effect = original(player, item, request)
  return item.effect or (request.hand and Cards.canOffer(player, item, request))
end

function M.options(player, request)
  local colors = sources(player)
  local options = {}
  if not next(colors) then return options end
  if request.play or request.pattern then request.hand = player:getHandlyIds() end
  for _, owner in ipairs(Fk:currentRoom():getPresentPlayers()) do
    for _, id in ipairs(owner:getCardIds("e")) do
      local card = owner:getVirtualEquip(id) or Fk:getCardById(id)
      local payments = colors[card.color]
      if payments and not table.contains(request.used or {}, id) then
        local item = { id = id, owner = owner, name = card.name, color = card.color,
          skill = Fk.skills[reused[card.name] and reused[card.name].name or card.name .. "_skill"], payments = payments }
        if allowed(player, item, request) then
          table.insert(options, item)
          if request.probe then return options end
        end
      end
    end
  end
  return options
end

local function originalCost(player, item, request)
  local event, effect = request.event, item.effect
  local saved = event:getCostData(effect)
  event:setCostData(effect, nil)
  -- 选装备本身已确认发动，原技能有额外目标、选项或费用时仍需完成。
  local ok = effect.cost == TriggerSkill.cost
    or effect:cost(event, request.target, player, request.data, true)
  local cost = event:getCostData(effect)
  event:setCostData(effect, saved)
  if ok then return { original = cost } end
end

function M.choose(player, request)
  local entries = M.options(player, request)
  local item, ids = Select.ask(player, entries, request.hand, M.name)
  if not item then return end
  local payment = item.payments[1]
  if #item.payments > 1 then
    local selected = player.room:askToChooseCardsAndChoice(player, {
      cards = item.payments, min_num = 1, max_num = 1, choices = { "OK" }, cancel_choices = { "Cancel" },
      skill_name = M.name, prompt = "#ziqiao-dianhua-pay:::" .. item.name,
    })
    if #selected ~= 1 or not table.contains(item.payments, selected[1]) then return end
    payment = selected[1]
  end
  local cost
  if item.effect then cost = originalCost(player, item, request)
  else cost = Cards.prepare(player, item, request, ids) end
  if cost then return { item = item, payment = payment, cost = cost, request = request } end
end

local Log = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.invocation_log"
local function pay(player, choice)
  local room, item, payment = player.room, choice.item, choice.payment
  if not Present.isPresent(item.owner) or not table.contains(item.owner:getCardIds("e"), item.id)
    or not table.contains(sources(player)[item.color] or {}, payment) then return false end
  local card = item.owner:getVirtualEquip(item.id) or Fk:getCardById(item.id)
  if card.name ~= item.name or card.color ~= item.color or not item.skill:isEffectable(player) then return false end
  if choice.request.play then
    local owner = room:getCardOwner(payment)
    room:sendLog(owner and owner ~= player and Log.message(player.id, owner.id, M.name)
      or { type = "#InvokeSkill", from = player.id, arg = M.name })
  end
  room:moveCardTo(payment, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, M.name, nil, true, player)
  -- 合法执行移去动作即支付，势力锦囊等改道不影响借用。
  return Present.isPresent(player)
end

function M.use(player, choice)
  if not choice or not pay(player, choice) then return end
  local item, request, cost = choice.item, choice.request, choice.cost
  if not item.effect then
    local use = Cards.execute(player, item, request, cost)
    if use and request.data then request.data.result = use end
    return use ~= nil
  end
  local event, effect = request.event, item.effect
  local saved = event:getCostData(effect)
  event:setCostData(effect, cost.original)
  local detail = type(cost.original) == "table" and cost.original or {}
  local result = player.room:useSkill(player, effect, function()
    return effect:use(event, request.target, player, request.data)
  end, { cost_data = cost.original, trigger_event = event, cards = detail.cards or {}, tos = detail.tos or {} })
  event:setCostData(effect, saved)
  return result.trigger_break
end

function M.active()
  return {
    card_num = 0, target_num = 0,
    can_use = function(self, player)
      return player.phase == Player.Play and #M.options(player, { play = true, probe = true }) > 0
    end,
    on_use = function(self, room, effect)
      local player = effect.from
      if player.phase == Player.Play and room.current == player then
        M.use(player, M.choose(player, { play = true }))
      end
    end,
  }
end

local function opportunity(self, event, target, player, data, timing)
  if not Present.isPresent(player) then return end
  if target ~= player and timing ~= fk.AfterCardsMove and timing ~= fk.EnterDying
    and timing ~= fk.PreCardEffect and timing ~= fk.CardEffectCancelledOut then return end
  local request = { timing = timing, event = event, target = target, data = data,
    used = event:getSkillData(self, "equips_" .. player.id) or {} }
  if timing == fk.AskForCardUse or timing == fk.AskForCardResponse then
    if data.result or not data.pattern then return end
    request.response, request.pattern = timing == fk.AskForCardResponse, data.pattern
    request.extra = data.extraData or {}
  end
  return request
end

function M.install(skill)
  for _, timing in ipairs(timings) do
    skill:addEffect(timing, {
      trigger_times = function(self, event, target, player)
        return 1 + #(event:getSkillData(self, "equips_" .. player.id) or {})
      end,
      can_trigger = function(self, event, target, player, data)
        local request = opportunity(self, event, target, player, data, timing)
        if not request then return false end
        request.probe = true
        return #M.options(player, request) > 0
      end,
      on_cost = function(self, event, target, player, data)
        local request = opportunity(self, event, target, player, data, timing)
        local choice = request and M.choose(player, request)
        if not choice then return false end
        local owner = player.room:getCardOwner(choice.payment)
        event:setCostData(self, { choice = choice, ziqiaoOwner = owner and owner.id })
        return true
      end,
      on_use = function(self, event, target, player)
        local choice = event:getCostData(self).choice
        local used = choice.request.used
        table.insert(used, choice.item.id)
        event:setSkillData(self, "equips_" .. player.id, used)
        return M.use(player, choice)
      end,
    })
  end
end

Fk:loadTranslationTable {
  [M.attached] = "点化",
  [":" .. M.attached] = require("packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.data").translations[":" .. M.name],
  ["#ziqiao-dianhua-pay"] = "点化：为【%arg】移去一张同色“法箓”",
}
return M
