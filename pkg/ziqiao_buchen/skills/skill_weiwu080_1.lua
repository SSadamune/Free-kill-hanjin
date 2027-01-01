local skill = fk.CreateSkill { name = "ziqiao__skill_weiwu080_1" }
skill.ziqiaoImplemented = true
local E = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local function candidates(p, use)
  local tos = E.candidates(p.room, use)
  if use.from == p then return tos end
  return use.from:inMyAttackRange(p) and table.contains(tos, p) and {p} or {}
end
skill:addEffect(fk.AfterCardTargetDeclared, {
  can_trigger = function(self, event, target, p, use)
    -- 其他角色使用【杀】时，是否追加文钦由用牌者决定；文钦未明置时
    -- 该技能尚未公开，不能据此向用牌者提供只有技能持有者才知道的选项。
    return p:hasSkill(skill.name) and use.card.trueName == "slash"
      and (use.from == p or p:hasShownSkill(skill.name))
      and #candidates(p, use) > 0
  end,
  on_cost = function(self, event, target, p, use)
    local to = B.choose(use.from, candidates(p, use), skill.name, "#ziqiao_guangao-add")
    if to then event:setCostData(self, {tos = {to}, ziqiaoInvoker = use.from.id}) return true end
  end,
  on_use = function(self, event, target, p, use)
    use:addTarget(event:getCostData(self).tos[1])
    use.extra_data = use.extra_data or {}
    use.extra_data.ziqiao_guangao = use.extra_data.ziqiao_guangao or {}
    table.insertIfNeed(use.extra_data.ziqiao_guangao, p.id)
  end,
})
for _, timing in ipairs({fk.TargetSpecified, fk.TargetConfirmed}) do
  skill:addEffect(timing, {
    is_delay_effect = true,
    can_trigger = function(self, event, target, p, data)
      return target == p and (timing == fk.TargetSpecified and data.firstTarget or timing == fk.TargetConfirmed and data.from ~= p)
        and data.use and table.contains((data.use.extra_data or {}).ziqiao_guangao or {}, p.id) and p:getHandcardNum() % 2 == 0
    end,
    on_cost = Util.TrueFunc,
    on_use = function(self, event, target, p, data)
      p:drawCards(1, skill.name)
      local tos = p.room:askToChoosePlayers(p, {
        targets = data.use.tos, min_num = 1, max_num = #data.use.tos, cancelable = true, skill_name = skill.name,
        prompt = "#ziqiao_guangao-nullify",
      })
      data.use.nullifiedTargets = data.use.nullifiedTargets or {}
      table.insertTableIfNeed(data.use.nullifiedTargets, tos)
    end,
  })
end

return skill
