local H = require "packages.hegemony.util"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local skill = fk.CreateSkill { name = "ziqiao__skill_wei084_1" }

local spec = {
  can_trigger = function(self, event, target, p)
    return target == p and p:hasSkill(skill.name) and p:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
  end,
  on_cost = function(self, event, target, p)
    if H.allGeneralsRevealed(p) then return p.room:askToSkillInvoke(p, {
      skill_name = skill.name,
      prompt = "#ziqiao_wanggui-draw",
    }) end
    local determined = table.filter(p.room:getPresentPlayers(), function(to) return to.kingdom ~= "unknown" end)
    if #determined == 0 then return false end
    local tos = p.room:askToChoosePlayers(p, { targets = determined, min_num = 1, max_num = 1,
      cancelable = true, skill_name = skill.name, prompt = "#ziqiao-wanggui" })
    if #tos == 0 then return false end
    event:setCostData(self, { tos = tos })
    return true
  end,
  on_use = function(self, event, target, p, data)
    local room = p.room
    local tos = (event:getCostData(self) or {}).tos
    if tos then
      room:loseHp(tos[1], 1, skill.name)
    else
      local allies = table.filter(room:getPresentPlayers(), function(who) return H.compareKingdomWith(p, who) end)
      room:sortByAction(allies)
      for _, who in ipairs(allies) do if not who.dead then who:drawCards(1, skill.name) end end
    end
    if p.dead or not data.card or data.card.color ~= Card.Black then return end
    local owner = Exchange.skillOwner(p, skill.name)
    if not owner then return end
    local otherDeputy = Exchange.actualGeneral(p, false) == owner
    if not Exchange.isRevealed(p, otherDeputy) then
      H.askToRevealGenerals(p, { flag = otherDeputy and "d" or "m", skill_name = skill.name })
    elseif Quan.canHideGeneralPosition(p, otherDeputy) and room:askToSkillInvoke(p, {
      skill_name = skill.name, prompt = "#ziqiao-wanggui-hide",
    }) then p:hideGeneral(otherDeputy) end
  end,
}
skill:addEffect(fk.Damage, spec)
skill:addEffect(fk.Damaged, spec)

return skill
