-- HAN015 卢植 · 备寇
--
-- 主将技（☯️-1）。每名角色整局限一次：一名角色明置后已无暗置武将牌时，
-- 卢植可以令其摸两张或弃两张。包含卢植自己；已用对象按技能来源记录在卢植身上。
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han015_2",
  tags = { Skill.MainPlace },
}
skill.ziqiaoImplemented = true

local USED = "ziqiao__skill_han015_2-used"
local DRAW = "ziqiao__skill_han015_2-draw"
local DISCARD = "ziqiao__skill_han015_2-discard"
local payment = {min_num = 2, max_num = 2, include_equip = true, discard_mode = "cost",
  skill_name = skill.name, prompt = "#ziqiao__skill_han015_2-discard", cancelable = false}

---@param target ServerPlayer
---@return boolean
local function fullyRevealed(target)
  return target.general ~= "anjiang" and target.deputyGeneral ~= "anjiang"
end

skill:addEffect(fk.GeneralRevealed, {
  global = true,
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return player ~= nil and player:hasSkill(skill.name) and not player.dead
      and target ~= nil and not target.dead and fullyRevealed(target)
      and not table.contains(player:getTableMark(USED), target.id)
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local choices = { DRAW }
    if Discard.check(target, payment).executable then
      table.insert(choices, DISCARD)
    end
    local choice = Selection.askOption(room, player, {
      choices = choices,
      all_choices = { DRAW, DISCARD },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_han015_2-choice::" .. target.id,
    })
    if not table.contains(choices, choice) then return false end
    event:setCostData(self, { choice = choice })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local choice = (event:getCostData(self) or {}).choice
    if target == nil or target.dead or target:isRemoved() then return end
    if choice == DISCARD and not Discard.check(target, payment).executable then return end
    room:addTableMarkIfNeed(player, USED, target.id)
    if choice == DRAW then
      target:drawCards(2, skill.name)
    else
      room:askToDiscard(target, table.simpleClone(payment))
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_han015_2"] = "备寇",
  [":ziqiao__skill_han015_2"] = "主将技（☯️-1），每名角色限一次，当一名角色的武将牌明置后，若其已没有暗置的武将牌，你可以令其摸两张牌或弃置两张牌。",
  ["#ziqiao__skill_han015_2-choice"] = "备寇：你可以令 %dest 摸两张牌或弃置两张牌",
  ["#ziqiao__skill_han015_2-discard"] = "备寇：弃置两张牌",
  [DRAW] = "令其摸两张牌",
  [DISCARD] = "令其弃置两张牌",
}

return skill
