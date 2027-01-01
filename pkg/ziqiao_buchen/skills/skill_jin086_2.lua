local skill = fk.CreateSkill { name = "ziqiao__skill_jin086_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local F = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_tricks"
local mark = "ziqiao_daxian_first-turn"
skill:addEffect(fk.TargetConfirmed, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return target == p and data.card.type == Card.TypeTrick and p:getMark(mark) == 0
  end,
  on_refresh = function(self, event, target, p, data)
    p.room:setPlayerMark(p, mark, 1)
    event.ziqiao_daxian_first = p
  end,
  can_trigger = function(self, event, target, p) return event.ziqiao_daxian_first == p and p:hasSkill(skill.name) end,
  on_use = function(self, event, target, p, data)
    if F.isFactionTrick(data.card) and p.kingdom ~= "unknown" then
      local use = data.use
      use.extra_data = use.extra_data or {}
      local extra = use.extra_data
      extra.ziqiao_daxian_kingdoms = extra.ziqiao_daxian_kingdoms or {}
      table.insertIfNeed(extra.ziqiao_daxian_kingdoms, require("packages.hegemony.util").getKingdom(p))
      data.extra_data = extra
    end
    p:drawCards(1, skill.name)
  end,
}, { priority = 1 })

return skill
