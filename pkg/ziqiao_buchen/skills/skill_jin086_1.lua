local skill = fk.CreateSkill { name = "ziqiao__skill_jin086_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local Pool = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local mark, later = "ziqiao_huanchao_kingdoms", "ziqiao_huanchao-turn"
local function entry(room, kingdom)
  return table.find(Pool.availableTricks(room), function(trick) return trick.kingdom == kingdom end)
end
skill:addEffect(fk.Deathed, {
  can_trigger = function(self, event, target, p)
    -- 野心家的死亡本身即为公开事实：即使此前没有经过明置/转野登记，
    -- 也应先满足洛水之誓的池门槛，再尝试取得该势力锦囊。
    return p:hasSkill(skill.name)
      and target.kingdom ~= "unknown"
      and not table.contains(p:getTableMark(mark), target.kingdom)
      and (target.kingdom == "wild"
        or entry(p.room, target.kingdom) ~= nil or B.same(p, target))
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    room:addTableMarkIfNeed(p, mark, target.kingdom)
    if target.kingdom == "wild" then
      Cards.markWildSeen(room)
      Pool.syncTricks(room)
    end
    local trick = entry(room, target.kingdom)
    if B.same(p, target) then room:addPlayerMark(p, later, 1) end
    if trick then room:obtainCard(p, trick.id, true, fk.ReasonJustMove, p, skill.name) end
  end,
})
skill:addEffect(fk.TurnEnd, {
  is_delay_effect = true,
  mute = true,
  can_trigger = function(self, event, target, p) return not p.dead and p:getMark(later) > 0 end,
  on_use = function(self, event, target, p)
    local n = p:getMark(later)
    p.room:setPlayerMark(p, later, 0)
    for _ = 1, n do
      if p.dead then break end
      local to = B.choose(p, p.room:getPresentPlayers(), skill.name, "#ziqiao_huanchao-turn", true)
      if to then to:gainAnExtraTurn(true, skill.name) end
    end
  end,
})
Fk:loadTranslationTable { ["#ziqiao_huanchao-turn"] = "还朝：令一名角色获得一个额外回合" }

return skill
