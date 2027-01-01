-- SHU009 魏延 · 狂骨
--
-- 规则基线：docs/rules/generals/shu009-weiyan.md。
-- 当你对距离1以内的角色造成伤害后，你可以选择摸一张牌或回复1点体力；
-- 若选择项与本回合上次不同，你本回合使用【杀】的次数+1。
-- 每次伤害事件只发动一次（不按伤害点数逐点触发）。首次发动没有“上次”，
-- 不增加次数；次数加成写入回合标记，由公共回合效果读取，失去狂骨后仍保留。
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu009_1",
}
skill.ziqiaoImplemented = true

local LAST = "ziqiao__skill_shu009_1-last-turn"
-- utility 扩展定义的公共“使用杀次数+1”标记；本地兜底同值，避免依赖枚举
-- 是否已在当前加载顺序中赋值。
local SLASH_RESIDUE = MarkEnum.SlashResidue or "__slash_residue"
local ELIGIBLE = "ziqiao__skill_shu009_1_eligible"
local OPT_DRAW = "#ziqiao__skill_shu009_1-draw"
local OPT_RECOVER = "#ziqiao__skill_shu009_1-recover"

-- 扣减体力前记录最终伤害目标的距离。濒死和死亡会改变之后的座次距离。
skill:addEffect(fk.BeforeHpChanged, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    local damage = data.damageEvent
    return data.reason == "damage" and damage and damage.from == player
      and player:hasSkill(skill.name) and player:distanceTo(data.who) <= 1
  end,
  on_refresh = function(self, event, target, player, data)
    data.damageEvent[ELIGIBLE] = true
  end,
})

skill:addEffect(fk.Damage, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    if not player:hasSkill(skill.name) or data.from ~= player or data.to == nil then return false end
    return data[ELIGIBLE] == true
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local choices = { OPT_DRAW }
    if player.hp < player.maxHp then table.insert(choices, OPT_RECOVER) end
    local choice = Selection.askOption(room, player, {
      choices = choices,
      all_choices = { OPT_DRAW, OPT_RECOVER },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu009_1-choice",
    })
    if choice == nil then return false end
    event:setCostData(self, { choice = choice })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local choice = (event:getCostData(self) or {}).choice
    if choice == nil or player.dead then return end
    -- 若摸牌或回复期间再次发动〖狂骨〗，需以上一次已选定的选项作比较。
    local last = player:getMark(LAST)
    room:setPlayerMark(player, LAST, choice)
    if choice == OPT_RECOVER then
      if player.hp < player.maxHp then
        room:recover {
          who = player,
          num = 1,
          recoverBy = player,
          skillName = skill.name,
        }
      end
    else
      player:drawCards(1, skill.name)
    end
    if last ~= 0 and last ~= choice then
      room:addPlayerMark(player, SLASH_RESIDUE .. "-turn", 1)
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_shu009_1"] = "狂骨",
  [":ziqiao__skill_shu009_1"] = "当你对距离1以内的角色造成伤害后，你可以选择摸一张牌或回复1点体力，若选择项与本回合上次不同，你本回合使用【杀】的次数+1。",
  ["#ziqiao__skill_shu009_1-choice"] = "狂骨：选择摸牌或回复",
  [OPT_DRAW] = "摸一张牌",
  [OPT_RECOVER] = "回复1点体力",
}

return skill
