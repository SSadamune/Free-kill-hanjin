local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__buchen_shili&" }
skill.ziqiaoImplemented = true

local root = "ziqiao__skill_qunwu254_2"
skill:addEffect("active", {
  prompt = "#ziqiao_shili-activate",
  card_num = 0,
  target_num = 1,
  max_phase_use_time = 1,
  card_filter = Util.FalseFunc,
  target_filter = function(self, p, to, selected)
    return #selected == 0 and p ~= to and to:hasShownSkill(root) and p:canPindian(to)
  end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos[1]
    if not to:hasShownSkill(root) or not p:canPindian(to) then
      return
    end
    local pd = p:pindian({ to }, root)
    if not M.present(to) then
      return
    end
    if pd.results[to].winner == to then
      to:drawCards(1, root)
    else
      local deputy = M.slot(to, "ziqiao_heg__qunwu254")
      if deputy ~= nil then
        to:hideGeneral(deputy)
      end
    end
  end,
})
Fk:loadTranslationTable {
  [skill.name] = "恃力",
  [":" .. skill.name] = "出牌阶段限一次，你可以与拥有〖恃力〗的其他角色拼点。若其赢，其摸一张牌；若其没赢，其暗置祖郎。",
}

return skill
