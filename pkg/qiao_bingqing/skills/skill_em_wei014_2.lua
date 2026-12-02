local W = require "packages.qiao.pkg.qiao_bingqing.fa_wei"
local G = require "packages.qiao.pkg.qiao_bingqing.fa_lord_grants"
local skill = fk.CreateSkill { name = "qiao__skill_em_wei014_2" }
skill.qiaoImplemented = true
local function eligible(to)
  return to.kingdom == "wei" and not to.dead and not to:isRemoved()
    and #table.filter(to:getCardIds("he"), function(id) return not to:prohibitDiscard(id) end) >= 2
end
skill:addEffect("active", {
  card_num = 0, target_num = 1, card_filter = Util.FalseFunc, prompt = "#qiao-chenyin",
  can_use = function(self, p)
    return p:usedSkillTimes(skill.name, Player.HistoryPhase) == 0
      and table.find(Fk:currentRoom():getPresentPlayers(), eligible) ~= nil
  end,
  target_filter = function(self, p, to, selected) return #selected == 0 and eligible(to) end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos[1]
    if not to or not eligible(to) then return end
    local ids = room:askToDiscard(to, {min_num = 2, max_num = 2, include_equip = true,
      skill_name = skill.name, cancelable = false})
    if #ids ~= 2 then return end
    if to == p then
      G.untilNextTurn(room, p, p, "qiao__skill_wei014_2")
    else
      p:drawCards(2, skill.name)
      if to:isWounded() and not to.dead and W.fourSuits(room) then
        room:recover{who = to, num = 1, recoverBy = p, skillName = skill.name}
      end
    end
  end,
})
Fk:loadTranslationTable { ["#qiao-chenyin"] = "沉吟：选择一名可弃置两张牌的魏势力角色" }
return skill
