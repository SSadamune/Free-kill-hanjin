-- HAN035 孔融 · 名士
-- 当你受到伤害时，若来源有暗置的武将牌，则你可以令此伤害-1；
-- 否则你可以弃置你和来源各一张牌，然后手牌较少的角色摸一张牌。
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han035_1",
}
skill.ziqiaoImplemented = true

local function hasHiddenGeneral(who)
  return who ~= nil and (who.general == "anjiang" or who.deputyGeneral == "anjiang")
end

local function canDiscardPair(player, from)
  if not SP.present(player) or not SP.present(from) then return false end
  local needSelf = from == player and 2 or 1
  local selfPlan = SharedDiscard.check(player, {
    skill_name = skill.name,
    discard_mode = "cost",
    include_equip = true,
    min_num = needSelf,
    max_num = needSelf,
  })
  if not selfPlan.executable then return false end
  if from == player then return true end
  return #from:getCardIds("he") > 0
end

skill:addEffect(fk.DamageInflicted, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) or not SP.present(player) then return false end
    if data == nil or data.from == nil or data.damage <= 0 or data.prevented then return false end
    if hasHiddenGeneral(data.from) then
      return true
    end
    return canDiscardPair(player, data.from)
  end,
  on_cost = function(self, event, target, player, data)
    local hidden = hasHiddenGeneral(data.from)
    local prompt = hidden
      and "#ziqiao__skill_han035_1-reduce"
      or ("#ziqiao__skill_han035_1-discard::" .. data.from.id)
    if player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = prompt,
    }) then
      event:setCostData(self, { hidden = hidden })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local from = data.from
    if hasHiddenGeneral(from) then
      data:changeDamage(-1)
      return
    end
    if not canDiscardPair(player, from) then return end
    room:askToDiscard(player, {
      min_num = 1,
      max_num = 1,
      include_equip = true,
      discard_mode = "cost",
      skill_name = skill.name,
      cancelable = false,
      prompt = "#ziqiao__skill_han035_1-self",
    })
    if SP.present(player) and SP.present(from) and not from:isNude() then
      local id = room:askToChooseCard(player, {
        target = from,
        flag = "he",
        skill_name = skill.name,
        prompt = "#ziqiao__skill_han035_1-other::" .. from.id,
      })
      if id and table.contains(from:getCardIds("he"), id) then
        room:throwCard({ id }, skill.name, from, player)
      end
    end
    if not SP.present(player) or not SP.present(from) or player == from then return end
    local myHand = player:getHandcardNum()
    local fromHand = from:getHandcardNum()
    if myHand < fromHand then
      player:drawCards(1, skill.name)
    elseif fromHand < myHand then
      from:drawCards(1, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han035_1-reduce"] = "名士：来源有暗置的武将牌，你可以令此伤害-1",
  ["#ziqiao__skill_han035_1-discard"] = "名士：你可以弃置你和 %dest 各一张牌，手牌较少者摸一张牌",
  ["#ziqiao__skill_han035_1-self"] = "名士：弃置你的一张牌",
  ["#ziqiao__skill_han035_1-other"] = "名士：弃置 %dest 的一张牌",
}

return skill
