-- WEI042 杨修 · 鸡肋
-- 当你受到伤害后，你可以声明一种类别，来源本回合不能使用或打出此类别的手牌。
local PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei042_2",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.Damaged, {
  anim_type = "masochism",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
      and data ~= nil and data.from ~= nil and SP.present(data.from)
  end,
  on_cost = function(self, event, target, player, data)
    local choice = player.room:askToChoice(player, {
      choices = { "basic", "trick", "equip", "Cancel" },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei042_2-choose:" .. data.from.id,
    })
    if choice == "basic" or choice == "trick" or choice == "equip" then
      event:setCostData(self, { cardType = choice })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cardType = (event:getCostData(self) or {}).cardType
    if not cardType or not data.from or not SP.present(data.from) then return end
    local types = table.simpleClone(data.from:getTableMark(SP.JILEI_MARK))
    if not table.contains(types, cardType) then
      table.insert(types, cardType)
      PublicState.setPlayerMark(room, data.from, SP.JILEI_MARK, types)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei042_2-choose"] = "鸡肋：你可以声明一种类别，令 %src 本回合不能使用或打出该类别手牌",
}

return skill
