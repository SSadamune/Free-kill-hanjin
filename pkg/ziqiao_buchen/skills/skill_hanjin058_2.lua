local skill = fk.CreateSkill { name = "ziqiao__skill_hanjin058_2" }
skill.ziqiaoImplemented = true
local E = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local function targets(p)
  return table.filter(p.room:getOtherPlayers(p), function(to) return E.revealedGeneralNum(to) > 0 end)
end
skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p) return target == p and p:hasSkill(skill.name) and #targets(p) > 0 end,
  on_cost = function(self, event, target, p) return B.chooseCost(self, event, p, targets(p), "#ziqiao_yongyi-target") end,
  on_use = function(self, event, target, p)
    local room, to = p.room, event:getCostData(self).tos[1]
    local positions = {}
    for _, deputy in ipairs({ false, true }) do
      if Quan.canHideGeneralPosition(to, deputy) then
        table.insert(positions, deputy and "deputyGeneral" or "mainGeneral")
      end
    end
    if #positions == 0 or room:askToChoice(to, {choices = {"ziqiao_yongyi_hide", "loseHp"}, skill_name = skill.name, prompt = "#ziqiao_yongyi-choice::" .. p.id}) == "loseHp" then
      room:loseHp(to, 1, skill.name)
    else
      local pos = #positions == 1 and positions[1] or room:askToChoice(p, {choices = positions, skill_name = skill.name, prompt = "#ziqiao_yongyi-hide::" .. to.id})
      local deputy = pos == "deputyGeneral"
      room:addTableMarkIfNeed(to, "RevealProhibited-turn", deputy and "d" or "m")
      room:addTableMarkIfNeed(to, "ziqiao_reveal_yongyi-turn", deputy and "d" or "m")
      to:hideGeneral(deputy)
    end
  end,
})
Fk:loadTranslationTable { ziqiao_yongyi_hide = "由呼延氏暗置一张已明置的武将牌" }

return skill
