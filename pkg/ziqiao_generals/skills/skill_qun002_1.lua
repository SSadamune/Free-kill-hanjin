-- QUN002 吕布 · 无双
--
-- 规则基线：docs/rules/standard-generals.md 群区 QUN002、
-- docs/rules/generals/qun002-lvbu.md。
-- 「多一张」按当前响应张数累加，不写死为 2；短兵等其他增量先写入时仍在
-- 其基础上 +1。已写入某次用牌的数量不因随后暗置、失技而撤销（AimData 保存）。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun002_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local function addOne(data, target)
  if target == nil then return end
  data:setResponseTimes((data:getResponseTimes(target) or 1) + 1, target)
end

-- 首次指定时发动一次。后续目标由房间规则沿用本次用牌的发动结果。
skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, player, data)
    return target == player and data.firstTarget and player:hasSkill(skill.name)
      and data.card ~= nil and (data.card.trueName == "slash" or data.card.trueName == "duel")
      and data.use ~= nil and data.to ~= nil
  end,
  on_use = function(self, event, target, player, data)
    data.use.ziqiao_wushuang = true
    addOne(data, data.to)
  end,
})

-- 成为【决斗】的目标后：对方（使用者）每次需多打出一张【杀】。
skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
      and data.card ~= nil and data.card.trueName == "duel"
      and data.from ~= nil and data.from ~= player
  end,
  on_use = function(self, event, target, player, data)
    addOne(data, data.from)
  end,
})

return skill
