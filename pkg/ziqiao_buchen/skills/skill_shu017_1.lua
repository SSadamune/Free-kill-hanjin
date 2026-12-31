local skill = fk.CreateSkill { name = "ziqiao__skill_shu017_1" }
skill.ziqiaoImplemented = true
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, to, p)
    return to ~= p
      and to.phase == Player.Finish
      and p:hasSkill(skill.name)
      and #p.room.logic:getActualDamageEvents(1, function(e) return e.data.from == to end, Player.HistoryTurn) > 0
  end,
  on_cost = function(self, event, to, p)
    local use = C.askToUseCard(
      p.room,
      p,
      {
        names = C.concreteNames("slash"),
        pattern = "slash",
        skill_name = skill.name,
        cancelable = true,
        policy = C.bypassDistance(),
        extra_data = { exclusive_targets = { to.id } },
        prompt = "#ziqiao_zhuhai-use::" .. to.id,
      }
    )
    if use and use.tos[1] == to then
      event:setCostData(self, { use = use })
      return true
    end
  end,
  on_use = function(self, event, to, p)
    local use = event:getCostData(self).use
    use.extra_data.ziqiao_zhuhai = to.id
    p.room:useCard(use)
  end,
})
skill:addEffect(fk.TargetConfirmed, {
  global = true,
  is_delay_effect = true,
  can_refresh = function(self, event, to, p, data) return to == p and (data.extra_data or {}).ziqiao_zhuhai == p.id end,
  on_refresh = function(self, event, to, p, data) p:addQinggangTag(data) end,
})
skill:addEffect(fk.PreCardEffect, {
  global = true,
  is_delay_effect = true,
  -- 先处理此杀是否生效，再在响应前判断能否抵消。
  priority = -10,
  can_trigger = function(self, event, target, p, data)
    return data.to == p
      and (data.extra_data or {}).ziqiao_zhuhai == p.id
      and not data:isNullified()
      and not data.disresponsive and not data.unoffsetable
  end,
  on_trigger = function(self, event, target, p, data)
    local ids = p.room:askToDiscard(
      p,
      {
        min_num = 1,
        max_num = 1,
        include_equip = true,
        pattern = ".|.|.|.|.|basic",
        cancelable = true,
        skill_name = skill.name,
        prompt = "#ziqiao_zhuhai-discard",
      }
    )
    if #ids == 0 then
      data.disresponsive = true
    end
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_zhuhai-use"] = "诛害：可对 %dest 使用一张无视防具的【杀】",
  ["#ziqiao_zhuhai-discard"] = "诛害：弃置一张基本牌，才可抵消此【杀】",
}

return skill
