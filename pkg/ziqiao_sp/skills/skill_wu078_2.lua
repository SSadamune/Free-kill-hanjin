local H = require "packages.hegemony.util"
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu078_2",
  tags = { Skill.Compulsory },
}

local function availableChoices(player)
  local choices = {}
  if SharedDiscard.discardableCount(player, {
    discard_mode = "effect",
    include_equip = true,
    skill_name = skill.name,
  }) > 0 then
    table.insert(choices, "ziqiao_shuanghuai_fish")
  end
  if (player:getMark("@!!companion") or 0) == 0 and player.hp >= 1 then
    table.insert(choices, "ziqiao_shuanghuai_companion")
  end
  return choices
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player.phase == Player.Finish
      and SP.present(player) and player:hasSkill(skill.name)
      and #availableChoices(player) > 0
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local choices = availableChoices(player)
    if #choices == 0 then return end
    local choice = #choices == 1 and choices[1] or room:askToChoice(player, {
      choices = choices,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu078_2-choice",
    })
    if choice == "ziqiao_shuanghuai_fish" then
      local ids = room:askToDiscard(player, {
        min_num = 1,
        max_num = 1,
        include_equip = true,
        discard_mode = "effect",
        skill_name = skill.name,
        cancelable = false,
        prompt = "#ziqiao__skill_wu078_2-discard",
      })
      if ids and #ids > 0 and SP.present(player) then
        H.addHegMark(player, "yinyangfish", 1)
      end
    else
      room:loseHp(player, 1, skill.name)
      if SP.present(player) and (player:getMark("@!!companion") or 0) == 0 then
        H.addHegMark(player, "companion", 1)
      end
    end
  end,
})

skill:addEffect(SP.LastHegMarkLost, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player)
    return target == player and SP.present(player) and player:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, player)
    player:drawCards(1, skill.name)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu078_2-choice"] = "霜怀：选择一项执行",
  ["#ziqiao__skill_wu078_2-discard"] = "霜怀：弃置一张牌以获得一枚阴阳鱼标记",
  ["ziqiao_shuanghuai_fish"] = "弃置一张牌并获得一枚阴阳鱼标记",
  ["ziqiao_shuanghuai_companion"] = "失去1点体力并补充珠联璧合标记",
}

return skill
