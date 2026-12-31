local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.nu"
local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local skill = fk.CreateSkill { name = "ziqiao__skill_jin076_2" }
skill:addEffect(fk.FinishJudge, {
  global = true,
  can_refresh = function(self, event, target, p, data) return p == target and data.card ~= nil end,
  on_refresh = function(self, event, target, p, data)
    local color = data.card.color
    data.ziqiao_tianshu = color ~= Card.NoColor and p.room:getBanner(Status.tianshuLast) == color
    p.room:setBanner(Status.tianshuLast, color)
  end,
  can_trigger = function(self, event, target, p, data) return data.ziqiao_tianshu and S.present(target) and p:hasSkill(skill.name) end,
  on_use = function(self, event, target, p) target:drawCards(1, skill.name) end,
})
return skill
