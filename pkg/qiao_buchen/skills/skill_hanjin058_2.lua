local skill = fk.CreateSkill { name = "qiao__skill_hanjin058_2" }
skill.qiaoImplemented = true
local H = require "packages.hegemony.util"
local E = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local B = require "packages.qiao.pkg.qiao_buchen.util"
local function targets(p)
  return table.filter(p.room:getOtherPlayers(p), function(to) return H.getGeneralsRevealedNum(to) > 0 end)
end
skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p) return target == p and p:hasSkill(skill.name) and #targets(p) > 0 end,
  on_cost = function(self, event, target, p) return B.chooseCost(self, event, p, targets(p), "#qiao_yongyi-target") end,
  on_use = function(self, event, target, p)
    local room, to = p.room, event:getCostData(self).tos[1]
    local positions = {}
    if to.general ~= "anjiang" and not E.isLordPosition(to, false) then table.insert(positions, "mainGeneral") end
    if to.deputyGeneral ~= "" and to.deputyGeneral ~= "anjiang" and not E.isLordPosition(to, true) then table.insert(positions, "deputyGeneral") end
    if #positions == 0 or room:askToChoice(to, {choices = {"qiao_yongyi_hide", "loseHp"}, skill_name = skill.name, prompt = "#qiao_yongyi-choice::" .. p.id}) == "loseHp" then
      room:loseHp(to, 1, skill.name)
    else
      local pos = #positions == 1 and positions[1] or room:askToChoice(p, {choices = positions, skill_name = skill.name, prompt = "#qiao_yongyi-hide::" .. to.id})
      local deputy = pos == "deputyGeneral"
      room:addTableMarkIfNeed(to, "RevealProhibited-turn", deputy and "d" or "m")
      to:hideGeneral(deputy)
    end
  end,
})
Fk:loadTranslationTable { qiao_yongyi_hide = "由呼延氏暗置一张已明置的武将牌" }

return skill
