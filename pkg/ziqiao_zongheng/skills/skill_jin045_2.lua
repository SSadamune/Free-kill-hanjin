local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local skill = fk.CreateSkill { name = "ziqiao__skill_jin045_2" }

local spec = {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.from and data.to
      and not data.from.dead and not data.to.dead and not (data.ziqiao_feidu_asked or {})[p.id]
      and (data.from == p or p:hasShownSkill(skill.name))
  end,
  on_cost = function(self, event, target, p, data)
    data.ziqiao_feidu_asked = data.ziqiao_feidu_asked or {}
    data.ziqiao_feidu_asked[p.id] = true
    if not p.room:askToSkillInvoke(data.from, { skill_name = skill.name, prompt = "#ziqiao-feidu::" .. data.to.id }) then return false end
    event:setCostData(self, { ziqiaoInvoker = data.from.id })
    return true
  end,
  on_use = function(self, event, target, p, data)
    p.room:setPlayerMark(data.to, Z.responseBan, 1)
    -- 已在结算中的牌（如多目标锦囊）也可能继续询问响应。
    local current = p.room.logic:getCurrentEvent()
    while current do
      if current.event == GameEvent.UseCard then
        local use = current.data
        use.disresponsiveList = use.disresponsiveList or {}
        table.insertIfNeed(use.disresponsiveList, data.to)
      end
      current = current.parent
    end
    if data.to == p then
      local owner = Exchange.skillOwner(p, skill.name)
      local deputy = owner and owner == Exchange.actualGeneral(p, true)
      if owner and Quan.canHideGeneralPosition(p, deputy) then p:hideGeneral(deputy) end
    end
  end,
}
skill:addEffect(fk.Damage, spec)
skill:addEffect(fk.Damaged, spec)

return skill
