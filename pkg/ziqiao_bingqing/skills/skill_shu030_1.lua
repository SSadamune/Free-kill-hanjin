local Invoke = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.invoke_targets"
local Markers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"
local skill = fk.CreateSkill { name = "ziqiao__skill_shu030_1", attached_skill_name = "ziqiao__xiansi_other&" }
skill.ziqiaoImplemented = true
Markers.register(skill.name, "ziqiao_fa_ni")

local function candidates(room)
  return table.filter(room:getPresentPlayers(), function(who) return not who:isNude() end)
end

skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p, data)
    return target == p and data.phase == Player.Start and p:hasSkill(skill.name) and #candidates(p.room) > 0
  end,
  on_cost = function(self, event, target, p)
    local list = Invoke.ask(p.room, p, { targets = candidates(p.room), min_num = 1, max_num = 2,
      skill_name = skill.name, prompt = "#ziqiao-xiansi-choose" })
    if #list == 0 then return false end
    event:setCostData(self, { tos = list })
    return true
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    local source = Markers.chooseForSkill(p, self, skill.name)
    if not source then return end
    local tos = event:getCostData(self).tos
    room:sortByAction(tos)
    for _, who in ipairs(tos) do
      if p.dead or source.ended then break end
      if not who.dead and not who:isRemoved() and not who:isNude() then
        local id = room:askToChooseCard(p, { target = who, flag = "he", skill_name = skill.name })
        if table.contains(who:getCardIds("he"), id) then Markers.put(p, source, skill.name, { id }, true) end
      end
    end
  end,
})
Fk:loadTranslationTable { ["ziqiao_fa_ni"] = "逆", ["#ziqiao-xiansi-choose"] = "陷嗣：你可以选择至多两名角色，将其各一张牌置为“逆”" }
return skill
