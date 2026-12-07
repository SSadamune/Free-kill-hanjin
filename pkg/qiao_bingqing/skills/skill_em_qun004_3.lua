local Heg = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "qiao__skill_em_qun004_3" }
skill.qiaoImplemented = true
local luanji = "qiao__skill_qun004_1"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    if p ~= target or not p:hasSkill(skill.name) or p.phase ~= Player.Play then return false end
    local counts = {}
    for _, who in ipairs(p.room:getPresentPlayers()) do
      local k = Heg.getKingdom(who)
      if k ~= "unknown" then
        counts[k] = (counts[k] or 0) + who:getHandcardNum()
      end
    end
    for _, n in pairs(counts) do if n > (counts.qun or 0) then return false end end
    return counts.qun ~= nil
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    local turn = room.logic:getCurrentEvent():findParent(GameEvent.Turn, true)
    if not turn then return end
    if p:hasSkill(luanji, true, true) then p:addSkill(luanji, skill.name)
    else room:handleAddLoseSkills(p, luanji, skill.name) end
    room:setPlayerMark(p, "qiao_junshi_grant-turn", 1)
    turn:addExitFunc(function()
      require("packages.qiao.pkg.qiao_mode.rules.general_card_skills").detachSource(room, p, luanji, Fk.skills[skill.name])
    end)
  end,
})
return skill
