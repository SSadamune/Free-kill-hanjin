-- WEI075 蒋干 · 盗书
-- 轮次技，其他角色的准备阶段，你可以声明一种花色，获得并展示一名其他角色一张手牌，
-- 若为此花色，则你对后者造成1点伤害；否则你展示手牌，交给后者一张其他花色的手牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei075_1",
}
skill.ziqiaoImplemented = true

local SUITS = {
  { name = "spade", value = Card.Spade },
  { name = "club", value = Card.Club },
  { name = "heart", value = Card.Heart },
  { name = "diamond", value = Card.Diamond },
}

local SUIT_BY_NAME = {}
local SUIT_NAMES = {}
for _, item in ipairs(SUITS) do
  SUIT_BY_NAME[item.name] = item.value
  table.insert(SUIT_NAMES, item.name)
end

local function handTargets(room, player)
  return table.filter(room:getPresentPlayers(), function(other)
    return other ~= player and not other:isKongcheng()
  end)
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return target ~= player and data ~= nil and data.phase == Player.Start
      and player:hasSkill(skill.name) and SP.present(player)
      and player:usedSkillTimes(skill.name, Player.HistoryRound) == 0
      and #handTargets(player.room, player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local choice = room:askToChoice(player, {
      choices = SUIT_NAMES,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei075_1-suit",
      cancelable = true,
    })
    local suit = SUIT_BY_NAME[choice]
    if not suit then return false end
    local targets = handTargets(room, player)
    if #targets == 0 then return false end
    local chosen = room:askToChoosePlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_wei075_1-target:::" .. choice,
    })
    local to = chosen and chosen[1]
    if not to then return false end
    event:setCostData(self, { suit = suit, suitName = choice, tos = { to } })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local victim = cost.tos and cost.tos[1]
    local declaredSuit = cost.suit
    if not declaredSuit or not SP.present(player) or not SP.present(victim) or victim:isKongcheng() then
      return
    end
    local id = room:askToChooseCard(player, {
      target = victim,
      flag = "h",
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei075_1-pick::" .. victim.id,
    })
    if not id or not table.contains(victim:getCardIds("h"), id) then return end

    -- 先于原持有者处展示以保留原持有者的锁视花色（如小乔〖红颜〗），记下展示花色后再移入蒋干手牌。
    victim:showCards({ id }, player)
    local shownCard = Fk:getCardById(id)
    local shownSuit = shownCard and shownCard.suit or Card.NoSuit
    room:obtainCard(player, id, true, fk.ReasonPrey, player, skill.name)

    if shownSuit == declaredSuit then
      if SP.present(victim) then
        room:damage {
          from = player,
          to = victim,
          damage = 1,
          skillName = skill.name,
        }
      end
    else
      if not SP.present(player) then return end
      local hand = player:getCardIds("h")
      if #hand > 0 then
        player:showCards(hand)
      end
      if not SP.present(player) or not SP.present(victim) then return end
      local valid = table.filter(player:getCardIds("h"), function(cid)
        local c = Fk:getCardById(cid)
        return c ~= nil and c.suit ~= shownSuit
      end)
      if #valid == 0 then return end
      local give = room:askToCards(player, {
        min_num = 1,
        max_num = 1,
        include_equip = false,
        pattern = tostring(Exppattern { id = valid }),
        skill_name = skill.name,
        cancelable = false,
        prompt = "#ziqiao__skill_wei075_1-give::" .. victim.id,
      })
      if give and #give > 0 then
        room:obtainCard(victim, give, false, fk.ReasonGive, player, skill.name)
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei075_1-suit"] = "盗书：你可以声明一种花色，获得并展示一名其他角色的一张手牌",
  ["#ziqiao__skill_wei075_1-target"] = "盗书：已声明 %arg，选择一名有手牌的其他角色",
  ["#ziqiao__skill_wei075_1-pick"] = "盗书：获得并展示 %dest 的一张手牌",
  ["#ziqiao__skill_wei075_1-give"] = "盗书：交给 %dest 一张与所展示花色不同的手牌",
}

return skill
