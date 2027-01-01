local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local skill = fk.CreateSkill { name = "ziqiao__buchen_guixin&" }
skill.ziqiaoImplemented = true
skill.ziqiaoDeferredLog = true
local Log = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.invocation_log"

local root = "ziqiao__skill_weihan088_1"
local function owners(p, to)
  return table.filter(Fk:currentRoom():getPresentPlayers(), function(owner)
    return owner ~= p and owner:hasShownSkill(root) and (owner == to or owner:distanceTo(to) <= 1)
  end)
end
skill:addEffect("active", {
  prompt = "#ziqiao_guixin-activate",
  card_num = 1,
  target_num = 1,
  max_phase_use_time = 1,
  card_filter = function(self, p, id, selected)
    return #selected == 0 and M.own(p, id) and Fk:getCardById(id).trueName == "slash"
  end,
  target_filter = function(self, p, to, selected, ids)
    return #ids == 1
      and #selected == 0
      and #owners(p, to) > 0
      and p:canUseTo(M.card("befriend_attacking", root, ids), to)
  end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos[1]
    local list = owners(p, to)
    local owner = #list == 1 and list[1] or M.choose(p, list, root, "#ziqiao_guixin-owner", true)
    if owner then
      room:sendLog(Log.message(p.id, owner.id, root))
      C.useVirtualCard(
        room,
        p,
        "ziqiao__befriend_attacking",
        effect.cards,
        { to },
        root,
        false,
        { ziqiao_guixin_owner = owner.id }
      )
    end
  end,
})
Fk:loadTranslationTable {
  [skill.name] = "归信",
  [":" .. skill.name] = "出牌阶段限一次，你可以将一张【杀】当【远交近攻】使用，须指定阎柔距离1以内的角色。",
}

return skill
