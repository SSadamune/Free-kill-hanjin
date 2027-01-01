local W = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local Placement = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.mount_placement"
local skill = fk.CreateSkill { name = "ziqiao__skill_em_wu010_2" }
skill.ziqiaoImplemented = true
skill:addEffect("active", {
  anim_type = "offensive", card_num = 0, target_num = 1, card_filter = Util.FalseFunc,
  max_phase_use_time = 1,
  can_use = function(self,p)
    return p:usedSkillTimes(skill.name, Player.HistoryPhase) == 0 and
      table.find(Fk:currentRoom():getPresentPlayers(), function(to) return W.boatFor(p, to) end) ~= nil
  end,
  target_filter = function(self,p,to,selected) return #selected == 0 and W.boatFor(p,to) ~= nil end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos[1]
    if not to or p:usedSkillTimes(skill.name, Player.HistoryPhase) > 1 then return end
    local id = W.boatFor(p, to)
    if not id then return end
    Placement.put(room, to, id, skill.name, p)
    if p == to or to.dead or to:isRemoved() or room:getCardOwner(id) ~= to or room:getCardArea(id) ~= Card.PlayerEquip then return end
    local paths = W.paths(room, p, to)
    local path = paths[1] or {}
    if #paths == 2 and #path > 0 then
      local function label(arc)
        return "ziqiao_polang_path:::" .. table.concat(table.map(arc, function(v) return tostring(v.seat) end), "、")
      end
      local chosen = room:askToChoice(p, { choices = { label(paths[1]), label(paths[2]) }, skill_name = skill.name })
      if chosen == label(paths[2]) then path = paths[2] end
    end
    local hits = #path > 0 and room:askToChoosePlayers(p, { targets = path,
      min_num = 1, max_num = #path, cancelable = true, skill_name = skill.name, prompt = "#ziqiao-polang-hit" }) or {}
    table.insertIfNeed(hits, to)
    room:sortByAction(hits)
    for _, other in ipairs(hits) do
      if not other.dead and not other:isRemoved() then
        room:damage{ from = p, to = other, damage = 1, damageType = fk.ThunderDamage, skillName = skill.name }
      end
    end
  end,
})
Fk:loadTranslationTable{ ["ziqiao_polang_path"] = "经过座次 %arg", ["#ziqiao-polang-hit"] = "破浪：可选择这条路径上的角色一并受到雷电伤害" }
return skill
