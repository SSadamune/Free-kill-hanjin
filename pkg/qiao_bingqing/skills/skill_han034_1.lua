local Qun = require "packages.qiao.pkg.qiao_generals.util.qun_control"
local SharedDiscard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "qiao__skill_han034_1" }
skill.qiaoImplemented = true
local function eligible(data)
  return data.from and not data.from.dead and SharedDiscard.check(data.from, {skill_name = skill.name, discard_mode = "cost", min_num = 2}).executable
end
local function damageEffect(outgoing)
  return {
    can_trigger = function(self, event, target, p, data)
      return target == p and p:hasSkill(skill.name) and (outgoing or data.from ~= p) and eligible(data)
    end,
    on_cost = function(self, event, target, p, data)
      local ids = p.room:askToDiscard(data.from, { min_num = 2, max_num = 2, discard_mode = "cost", include_equip = false,
        skill_name = skill.name, cancelable = true, prompt = "#qiao-huozhong::" .. data.to.id })
      return #ids == 2
    end,
    on_use = function(self, event, target, p, data)
      data:changeDamage(1)
      data.extra_data = data.extra_data or {}
      data.extra_data.qiao_huozhong = data.extra_data.qiao_huozhong or {}
      table.insert(data.extra_data.qiao_huozhong, p.id)
    end,
  }
end
skill:addEffect(fk.DamageCaused, damageEffect(true))
skill:addEffect(fk.DamageInflicted, damageEffect(false))
skill:addEffect(fk.EnterDying, {
  global = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    local owners = data.damage and data.damage.extra_data and data.damage.extra_data.qiao_huozhong
    return owners and table.contains(owners, p.id) and not p.dead and #Qun.hideablePositions(p) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    for _, id in ipairs(data.damage.extra_data.qiao_huozhong) do
      if id == p.id and not p.dead and #Qun.hideablePositions(p) > 0 then
        Qun.hideRevealedGeneral(p.room, p, p, skill.name)
      end
    end
  end,
})
Fk:loadTranslationTable {
  [skill.name] = "祸众",
  [":" .. skill.name] = "当你造成或受到伤害时，来源可以弃置两张手牌并令此伤害+1，受伤角色因此进入濒死时，你暗置一张武将牌。",
  ["#qiao-huozhong"] = "祸众：你可以弃置两张手牌令对 %dest 的伤害+1",
}
return skill
