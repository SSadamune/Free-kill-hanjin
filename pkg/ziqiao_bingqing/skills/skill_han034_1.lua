local Qun = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.qun_control"
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_han034_1" }
skill.ziqiaoImplemented = true
local function payment()
  return { skill_name = skill.name, discard_mode = "cost", include_equip = false, min_num = 2, max_num = 2 }
end
local function eligible(data)
  return data.from and not data.from.dead and SharedDiscard.check(data.from, payment()).executable
end
local function damageEffect(outgoing)
  return {
    can_trigger = function(self, event, target, p, data)
      -- 受到他人伤害时仅明置生效，避免敌方借暗置赵忠弃牌加伤。
      local has = outgoing and p:hasSkill(skill.name) or p:hasShownSkill(skill.name)
      return target == p and has and (outgoing or data.from ~= p) and eligible(data)
    end,
    on_cost = function(self, event, target, p, data)
      local ids = p.room:askToDiscard(data.from, { min_num = 2, max_num = 2, discard_mode = "cost", include_equip = false,
        skill_name = skill.name, cancelable = true, prompt = "#ziqiao-huozhong::" .. data.to.id, skip = true })
      if #ids == 2 then
        event:setCostData(self, { cards = ids })
        return true
      end
      return false
    end,
    on_use = function(self, event, target, p, data)
      local cost = event:getCostData(self) or {}
      if not SharedDiscard.payDiscardCost(data.from, cost.cards or {}, payment()) then return end
      data:changeDamage(1)
      data.extra_data = data.extra_data or {}
      data.extra_data.ziqiao_huozhong = data.extra_data.ziqiao_huozhong or {}
      table.insert(data.extra_data.ziqiao_huozhong, p.id)
    end,
  }
end
skill:addEffect(fk.DamageCaused, damageEffect(true))
skill:addEffect(fk.DamageInflicted, damageEffect(false))
skill:addEffect(fk.EnterDying, {
  global = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    local owners = data.damage and data.damage.extra_data and data.damage.extra_data.ziqiao_huozhong
    return owners and table.contains(owners, p.id) and not p.dead and #Qun.hideablePositions(p) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    for _, id in ipairs(data.damage.extra_data.ziqiao_huozhong) do
      if id == p.id and not p.dead and #Qun.hideablePositions(p) > 0 then
        Qun.hideRevealedGeneral(p.room, p, p, skill.name)
      end
    end
  end,
})
Fk:loadTranslationTable {
  [skill.name] = "祸众",
  [":" .. skill.name] = "当你造成或受到伤害时，来源可以弃置两张手牌并令此伤害+1，受伤角色因此进入濒死时，你暗置一张武将牌。",
  ["#ziqiao-huozhong"] = "祸众：你可以弃置两张手牌令对 %dest 的伤害+1",
}
return skill
