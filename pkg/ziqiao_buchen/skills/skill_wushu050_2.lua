local skill = fk.CreateSkill { name = "ziqiao__skill_wushu050_2", tags = {Skill.Compulsory} }
skill.ziqiaoImplemented = true
-- 只保护这次伤害的数值和防止标记，冰杀等效果的弃牌仍照常执行。
skill:addEffect(fk.PreDamage, {
  priority = 9999,
  can_trigger = function(self, event, target, p, data) return data.from == p and p:hasSkill(skill.name) end,
  on_use = function(self, event, target, p, data)
    local original = rawget(data, "_data")
    if not original then return end
    local guarded = setmetatable({}, {
      __index = original,
      __newindex = function(_, key, value)
        if (key == "prevented" and value) or (key == "damage" and value < original.damage) then return end
        original[key] = value
      end,
      __pairs = function() return pairs(original) end,
    })
    rawset(data, "_data", guarded)
    rawset(data, "preventDamage", Util.DummyFunc)
    local change = data.changeDamage
    rawset(data, "changeDamage", function(damage, n) if n > 0 then change(damage, n) end end)
  end,
})

return skill
