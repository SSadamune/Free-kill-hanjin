-- SHU008 黄忠 · 烈勇
--
-- 规则基线：docs/rules/standard-generals.md 蜀区 SHU008。
-- 锁定技：攻击范围+X（X为已损失体力值，至少为1）；
-- 当使用【杀】指定手牌数不大于你、或体力值不小于你的目标后，你令此【杀】
-- 不能被其响应，或对其伤害+1（由你任选一项，不绑定满足的条件）。
-- 多目标【杀】逐目标分别选择；伤害加成只作用于该目标本次【杀】的伤害。
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu008_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local DMG = "ziqiao__skill_shu008_1_damage"
local OPT_DISRESPONSIVE = "#ziqiao__skill_shu008_1-disresponsive"
local OPT_DAMAGE = "#ziqiao__skill_shu008_1-damage"

local function canAffect(player, to, card)
  return card ~= nil and card.trueName == "slash" and to ~= nil and to ~= player and not to.dead
    and (to:getHandcardNum() <= player:getHandcardNum() or to.hp >= player.hp)
end
skill.ziqiaoTargetPreview = canAffect

skill:addEffect("atkrange", {
  correct_func = function(self, from, to)
    if PublicSkills.isShown(from, skill.name) then
      return math.max(from:getLostHp(), 1)
    end
    return 0
  end,
})

skill:addEffect(fk.TargetSpecified, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and canAffect(player, data.to, data.card)
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local to = data.to
    local choice = Selection.askOption(room, player, {
      choices = { OPT_DISRESPONSIVE, OPT_DAMAGE },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu008_1-choice:" .. to.id,
      cancelable = false,
    })
    event:setCostData(self, { to = to, choice = choice })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local cost = event:getCostData(self) or {}
    local to = cost.to
    if to == nil or to.dead or to:isRemoved() then return end
    if cost.choice == OPT_DISRESPONSIVE then
      data:setDisresponsive(to)
    else
      local use = data.use
      if use ~= nil then
        use[DMG] = use[DMG] or {}
        use[DMG][to.id] = true
      end
    end
  end,
})

-- 普通目标不会继承 AimData.additionalDamage，按本次使用记录的目标结算伤害+1。
-- 具体 +1 由模式级持续技能读取本次使用的目标标记完成，避免失去烈勇后本次
-- 【杀】已建立的加伤消失，也不消费一次性标记。

Fk:loadTranslationTable {
  ["ziqiao__skill_shu008_1"] = "烈勇",
  [":ziqiao__skill_shu008_1"] = "锁定技，你的攻击范围+X（X为你已损失体力值，至少为1）；当你使用【杀】指定手牌数小于等于你或体力值大于等于你的目标后，你令此【杀】不能被其响应或对其伤害+1。",
  ["#ziqiao__skill_shu008_1-choice"] = "烈勇：选择令此【杀】不能被其响应，或对其伤害+1",
  [OPT_DISRESPONSIVE] = "此【杀】不能被其响应",
  [OPT_DAMAGE] = "对其伤害+1",
}

return skill
