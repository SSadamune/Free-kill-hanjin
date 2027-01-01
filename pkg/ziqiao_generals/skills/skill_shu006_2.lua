local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local Tieqi = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.tieqi"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu006_2",
}
skill.ziqiaoImplemented = true

local MAIN = "#ziqiao__skill_shu006_2-main"
local DEPUTY = "#ziqiao__skill_shu006_2-deputy"

skill.ziqiaoTargetPreview = function(player, to, card)
  if card.trueName ~= "slash" or to == player then return false end
  if to.general == "anjiang" or to.deputyGeneral == "anjiang" then return true end
  return to.general ~= "" and Tieqi.hasGeneral(to, false)
    or to.deputyGeneral ~= "" and Tieqi.hasGeneral(to, true)
end

Fk:loadTranslationTable {
  ["ziqiao__skill_shu006_2"] = "铁骑",
  [":ziqiao__skill_shu006_2"] = "当你使用【杀】指定一个目标后，你可以令其一张武将牌本回合非锁定技失效，然后你判定，除非其展示手牌并弃置结果花色的所有牌，否则其不能响应此【杀】。",
  ["#ziqiao__skill_shu006_2-ask"] = "铁骑：选择 %dest 的一张武将牌，令其非锁定技失效并判定",
  [MAIN] = "主将",
  [DEPUTY] = "副将",
  ["#ziqiao__skill_shu006_2-discard"] = "铁骑：展示所有手牌并弃置判定花色的所有手牌和装备区里的牌，否则不能响应此【杀】",
}

skill:addEffect(fk.TargetSpecified, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and data.card ~= nil
      and data.card.trueName == "slash" and data.to ~= nil and data.to ~= player
  end,
  on_cost = function(self, event, target, player, data)
    local to = data.to
    local choices = {}
    if Tieqi.hasGeneral(to, false) then table.insert(choices, MAIN) end
    if Tieqi.hasGeneral(to, true) then table.insert(choices, DEPUTY) end
    if #choices == 0 then return false end
    local choice = Selection.askOption(player.room, player, {
      choices = choices,
      all_choices = { MAIN, DEPUTY },
      buttons = true,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu006_2-ask::" .. to.id,
    })
    if choice == nil then return false end
    event:setCostData(self, choice)
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local to = data.to
    local deputy = event:getCostData(self) == DEPUTY
    if Tieqi.hasGeneral(to, deputy) then Tieqi.mark(room, to, deputy) end

    local judge = { who = player, reason = skill.name }
    room:judge(judge)
    if judge.card == nil or judge.card.suit == Card.NoSuit then
      data:setDisresponsive(to)
      return
    end
    local suit = judge.card:getSuitString()
    local matches = {}
    for _, id in ipairs(to:getCardIds("he")) do
      if Fk:getCardById(id).suit == judge.card.suit then table.insert(matches, id) end
    end
    if to:isKongcheng() then
      data:setDisresponsive(to)
      return
    end
    -- 有手牌就照常询问。公开读条不能随暗手牌是否匹配而改变。
    local required = math.max(1, #matches)
    local cards = room:askToDiscard(to, {
      min_num = required,
      max_num = required,
      include_equip = true,
      skill_name = skill.name,
      pattern = ".|.|" .. suit,
      prompt = "#ziqiao__skill_shu006_2-discard:::" .. suit,
      cancelable = true,
      skip = true,
    })
    if #matches == 0 or not cards or #cards ~= #matches or not table.every(matches, function(id)
      return table.contains(cards, id) and table.contains(to:getCardIds("he"), id)
        and not to:prohibitDiscard(id)
    end) then
      data:setDisresponsive(to)
      return
    end
    to:showCards(to:getCardIds("h"), player)
    room:throwCard(cards, skill.name, to, to)
  end,
})

return skill
