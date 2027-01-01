-- 仅在开启调试的房间注册。询问和效果均属于当前座位，面板不新增武将技能。
local Debug = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.debug_mode"
local Scry = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.scry"
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local CardData = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.data.cards"
local skill = fk.CreateSkill { name = "#ziqiao_debug_triggers", mode_skill = true }

local function ask(player, name, prompt)
  return player.room:askToSkillInvoke(player, { skill_name = name, prompt = prompt })
end

local function register(timing, name, condition, effect)
  Selection.addNamedTrigger(skill, timing, Fk:translate(name), {
    mute = true,
    can_trigger = function(self, event, target, player, data)
      return Debug.enabled(player, name) and condition(player, target, data)
    end,
    on_cost = function(self, event, target, player)
      return ask(player, name, "#" .. name .. "::" .. target.id)
    end,
    on_use = function(self, event, target, player)
      effect(player.room, player, target)
    end,
  })
end

register(fk.TurnStart, Debug.jingkong, function(player, target)
  return target ~= player and Present.isPresent(target) and target.serverplayer == target._splayer
    and player.serverplayer ~= target.serverplayer
end, function(room, player, target)
  local turn = room.logic:getCurrentEvent():findParent(GameEvent.Turn, true)
  if not turn or turn.data.who ~= target then return end
  -- 与〖纵恣〗共用引擎控制栈，按实际操作连接取得控制者，回合中断也要归还。
  local controller = room:getPlayerById(player.serverplayer:getId())
  if not controller then return end
  controller:control(target)
  turn:addCleaner(function() controller:uncontrol(target) end)
end)

register(fk.EnterDying, Debug.fuhuo, function(player, target)
  return player == target and player.dying and player.hp < 1
end, function(room, player)
  room:recover { who = player, num = player.maxHp - player.hp, recoverBy = player, skillName = Debug.fuhuo }
end)

register(fk.EventPhaseStart, Debug.kongding, function(player, target)
  return target ~= player and Present.isPresent(target) and target.phase == Player.Judge
end, function(room, player)
  if not player:isKongcheng() then
    local ids = room:askToCards(player, {
      min_num = 1, max_num = player:getHandcardNum(), include_equip = false, cancelable = true,
      skill_name = Debug.kongding, prompt = "#ziqiao_debug_put_top",
    })
    if #ids > 0 then
      room:moveCards {
        ids = table.reverse(ids), from = player, toArea = Card.DrawPile, drawPilePosition = 1,
        moveReason = fk.ReasonPut, skillName = Debug.kongding, moveVisible = false,
      }
    end
  end
  if not Debug.enabled(player, Debug.kongding) then return end
  local n = math.min(10, #room.draw_pile + #room.discard_pile)
  if n > 0 and ask(player, Debug.kongding, "#ziqiao_debug_scry_top") then
    room:askToGuanxing(player, { cards = Scry.cards(room, player, n), skill_name = Debug.kongding })
  end
end)

local function virtual(name)
  local card = Fk:cloneCard(name)
  card.skillName = Debug.yinpai
  return card
end

local function choices(player, data, response)
  local result = {}
  if data.result or not data.pattern or data.pattern == "" then return result end
  local extra = data.extraData or {}
  local pattern = Exppattern:Parse(data.pattern)
  for _, spec in ipairs(CardData.types) do
    if spec.type == "basic" or (spec.type == "trick" and not spec.delayed) then
      local card = virtual(spec.id)
      if pattern:match(card) and not table.contains((data.eventData or {}).prohibitedCardNames or {}, card.trueName) then
        if response then
          if not player:prohibitResponse(card) then table.insert(result, spec.id) end
        elseif not player:prohibitUse(card) and
          (card.is_passive and not extra.not_passive or not card.is_passive and #card:getAvailableTargets(player, extra) > 0) then
          table.insert(result, spec.id)
        end
      end
    end
  end
  return result
end

local function printCard(player, data, response, names)
  local room, name = player.room, names[1]
  if #names > 1 then
    name = room:askToChoice(player, { choices = names, skill_name = Debug.yinpai, prompt = "#ziqiao_debug_print_name" })
    if not table.contains(names, name) then return end
  end
  local card, extra = virtual(name), data.extraData or {}
  local use = { from = player, card = card, responseToEvent = data.eventData }
  if response then return use end
  if card.is_passive then
    use.tos = {}
  elseif card:getFixedTargets(player, extra) then
    use.tos = card:getAvailableTargets(player, extra)
    use.extraUse = extra.extraUse
  else
    -- 只取待使用数据，由发起请求的效果执行一次。复用原生选目标界面。
    use = room:askToUseVirtualCard(player, {
      name = name, skill_name = Debug.yinpai, cancelable = true, skip = true, extra_data = extra,
    })
    if not use or use.card.name ~= name or #use.card.subcards > 0 then return end
    local targets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
    if not targets.validateTargets(room, player, use, nil, "selection", { extra_data = extra }) then return end
    use.responseToEvent = data.eventData
  end
  return use
end

for _, timing in ipairs({ fk.AskForCardUse, fk.AskForCardResponse, Debug.nullification }) do
  local response = timing == fk.AskForCardResponse
  Selection.addNamedTrigger(skill, timing, "印牌", {
    mute = true,
    can_trigger = function(self, event, target, player, data)
      if not Debug.enabled(player, Debug.yinpai) or player.room.current == player or data.result then return false end
      if timing == Debug.nullification then
        local effect = data.eventData
        if effect:isDisresponsive(player) or effect:isUnoffsetable(player) then return false end
      elseif player ~= target then
        return false
      end
      return #choices(player, data, response) > 0
    end,
    on_cost = function(self, event, target, player, data)
      local names = choices(player, data, response)
      if #names == 0 then return false end
      local text = #names <= 4 and table.concat(table.map(names, function(name)
        return Fk:translate(name)
      end), "、") or "ziqiao_debug_print_cards"
      local prompt = response and "#ziqiao_debug_print_response" or "#ziqiao_debug_print_use"
      if not ask(player, Debug.yinpai, prompt .. ":::" .. text) then return false end
      local use = printCard(player, data, response, names)
      if not use then return false end
      event:setCostData(self, use)
      return true
    end,
    on_use = function(self, event, target, player, data)
      data.result = event:getCostData(self)
      return true
    end,
  })
end

Fk:loadTranslationTable {
  [skill.name] = "调试",
  ["#ziqiao_debug_jingkong"] = "精控：是否由你操纵 %dest 的本回合？",
  ["#ziqiao_debug_fuhuo"] = "复活：是否将体力回复至体力上限？",
  ["#ziqiao_debug_kongding"] = "控顶：%dest 的判定阶段开始，是否将手牌置于牌堆顶或卜算10？",
  ["#ziqiao_debug_put_top"] = "控顶：按从顶到底的顺序选择手牌，取消则不放牌，仍可卜算",
  ["#ziqiao_debug_scry_top"] = "控顶：是否卜算10？",
  ["#ziqiao_debug_print_name"] = "印牌：选择要视为的牌",
  ["ziqiao_debug_print_cards"] = "符合条件的牌",
  ["#ziqiao_debug_print_use"] = "印牌：是否视为使用 %arg？",
  ["#ziqiao_debug_print_response"] = "印牌：是否视为打出 %arg？",
}
return skill
