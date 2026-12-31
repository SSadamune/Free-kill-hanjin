local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.data.cards"
local skill = fk.CreateSkill { name = "ziqiao__skill_wu100_1" }
local watching, count = "ziqiao_yingyan_target-turn", "ziqiao_yingyan_count-turn"
local back = "ziqiao_yingyan_pending"

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player)
    return target ~= player and target.phase == Player.Play and not target:isKongcheng()
      and player:hasSkill(skill.name) and player:usedSkillTimes(skill.name, Player.HistoryRound) == 0
  end,
  on_cost = function(self, event, target, player)
    return player.room:askToSkillInvoke(player, { skill_name = skill.name, prompt = "#ziqiao-yingyan::" .. target.id })
  end,
  on_use = function(self, event, target, player)
    player.room:setPlayerMark(player, watching, target.id)
    player.room:viewCards(player, { cards = target:getCardIds("h"), skill_name = skill.name })
  end,
})

local function choices()
  -- 固定牌名表与用牌者的实时手牌无关。同名属性杀只提供一个入口。
  local result, seen = {}, {}
  for _, spec in ipairs(cards.types) do
    local card = Fk.all_card_types[spec.id]
    if card and not seen[card.trueName] then
      seen[card.trueName] = true
      table.insert(result, { name = card.trueName, label = spec.display, category = spec.type })
    end
  end
  return result
end

-- 原生 UseCard 在 PreCardUse 返回后才广播牌名、语音和处理区移牌。
-- 此处只公开已声明的座次，不移动实体，也不发送实体 ID 或牌面。
skill:addEffect(fk.PreCardUse, {
  global = true, is_delay_effect = true, mute = true, priority = 10,
  can_trigger = function(self, event, target, player, data)
    return player:getMark(watching) == target.id and player:getMark(count) < 5 and Present.isPresent(player)
      and not data.card:isVirtual() and table.contains(target:getCardIds("h"), data.card.id)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local seats = table.map(data.tos or {}, function(to) return to.seat end)
    local pending = { from = target.seat, targets = seats }
    local n = player:getMark(count) + 1
    room:setPlayerMark(player, count, n)
    room:setBanner(back, pending)
    room:sendLog { type = "#ziqiao-yingyan-back", from = target.id, to = table.map(data.tos or {}, Util.IdMapper) }
    room:doIndicate(target, data.tos or {})
    local reply = room:askToCustomDialog(player, {
      skill_name = skill.name,
      component = {
        url = "packages/ziqiao_hanjin/pkg/ziqiao_miaoxian/YingyanGuess.qml",
        prop = { names = choices(), pending = pending, attempt = n },
      },
    })
    room:setBanner(back, 0)
    if type(reply) == "table" and type(reply.name) == "string" then
      local guessed = table.find(choices(), function(item) return item.name == reply.name end)
      if guessed then
        room:sendLog { type = "#ziqiao-yingyan-guess", from = player.id, arg = guessed.label }
        if guessed.name == data.card.trueName then
          data.ziqiao_yingyan = data.ziqiao_yingyan or {}
          data.ziqiao_yingyan[player.id] = true
        end
      end
    end
  end,
})

skill:addEffect(fk.AfterCardUseDeclared, {
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, player, data)
    return data.ziqiao_yingyan and data.ziqiao_yingyan[player.id] and Present.isPresent(player)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    local to = player.room:askToChoosePlayers(player, {
      targets = table.filter({ player, target }, Present.isPresent), min_num = 1, max_num = 1,
      skill_name = skill.name, prompt = "#ziqiao-yingyan-draw", cancelable = false,
    })[1]
    if to then to:drawCards(1, skill.name) end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao-yingyan"] = "应验：你可以观看 %dest 的手牌，并猜测其本回合前五次使用的非转化手牌",
  ["#ziqiao-yingyan-back"] = "%from 扣置一张手牌，声明目标 %to",
  ["#ziqiao-yingyan-guess"] = "%from 猜测此牌为【%arg】",
  ["#ziqiao-yingyan-draw"] = "应验：猜测正确，选择你或用牌者摸一张牌",
}
return skill
