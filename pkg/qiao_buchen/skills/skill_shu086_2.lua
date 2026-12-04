local skill = fk.CreateSkill { name = "qiao__skill_shu086_2", tags = {Skill.Compulsory} }
skill.qiaoImplemented = true
local mark = "qiao_liuba_targeted-turn"
skill:addEffect(fk.TargetConfirming, {
  global = true,
  can_refresh = function(self, event, target, p) return p == target and p:getMark(mark) == 0 end,
  on_refresh = function(self, event, target, p)
    p.room:setPlayerMark(p, mark, 1)
    p.room:setPlayerMark(p, "@qiao_langji-turn", 0)
  end,
})
local function display(p)
  p.room:setPlayerMark(p, "@qiao_langji-turn", p:hasShownSkill(skill.name) and p:getMark(mark) == 0 and "+1" or 0)
end
skill:addAcquireEffect(function(self, p) display(p) end)
skill:addLoseEffect(function(self, p) p.room:setPlayerMark(p, "@qiao_langji-turn", 0) end)
skill:addEffect(fk.TurnStart, {
  can_refresh = function(self, event, target, p) return p:hasShownSkill(skill.name) and p:hasSkill(skill.name) end,
  on_refresh = function(self, event, target, p) p.room:setPlayerMark(p, "@qiao_langji-turn", "+1") end,
})
skill:addEffect("distance", {
  correct_func = function(self, from, to)
    local function bonus(p) return p:hasSkill(skill.name) and p:getMark(mark) == 0 and 1 or 0 end
    return bonus(from) + bonus(to)
  end,
})
Fk:loadTranslationTable {["@qiao_langji-turn"] = "浪迹"}

return skill
