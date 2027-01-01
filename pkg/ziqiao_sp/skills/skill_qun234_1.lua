local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill { name = "ziqiao__skill_qun234_1" }

local function discardableEquips(player)
  return table.filter(player:getCardIds("e"), function(id)
    return not player:prohibitDiscard(id)
  end)
end

skill:addEffect(fk.DamageCaused, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.from == player
      and data.to ~= nil and SP.present(data.to) and SP.present(player)
      and player:hasSkill(skill.name)
      and player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun234_1-invoke:" .. data.to.id,
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local to = data.to
    if not to or not SP.present(to) then return end
    local doBoth = false
    if to:isFemale() and SharedDiscard.discardableCount(player, {
      include_equip = true,
      skill_name = skill.name,
    }) > 0 then
      local disc = room:askToDiscard(player, {
        min_num = 1,
        max_num = 1,
        include_equip = true,
        discard_mode = "cost",
        skill_name = skill.name,
        cancelable = true,
        prompt = "#ziqiao__skill_qun234_1-female:" .. to.id,
      })
      if disc and #disc > 0 then
        doBoth = true
      end
    end

    if doBoth then
      local equips = discardableEquips(to)
      if #equips > 0 then
        room:throwCard(equips, skill.name, to, to)
      end
      data:changeDamage(1)
      return
    end

    local equips = discardableEquips(to)
    if #equips > 0 then
      local choice = room:askToChoice(to, {
        choices = { "ziqiao_zhuidu_discard", "ziqiao_zhuidu_damage" },
        skill_name = skill.name,
        prompt = "#ziqiao__skill_qun234_1-choice:" .. player.id,
      })
      if choice == "ziqiao_zhuidu_discard" then
        room:throwCard(equips, skill.name, to, to)
        return
      end
    end
    data:changeDamage(1)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun234_1-invoke"] = "追妒：是否对 %src 发动“追妒”？",
  ["#ziqiao__skill_qun234_1-female"] = "追妒：%src 为女性角色，你可以弃置一张牌令其两项均执行",
  ["#ziqiao__skill_qun234_1-choice"] = "追妒：选择一项执行",
  ["ziqiao_zhuidu_discard"] = "弃置装备区里的所有牌",
  ["ziqiao_zhuidu_damage"] = "令此伤害+1",
}

return skill
