local Extra = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_qun233_1" }
skill.ziqiaoImplemented = true
local branch = "@ziqiao_neifa-turn"

skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p, data)
    return p == target and data.phase == Player.Play and p:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, p)
    p:drawCards(1, skill.name)
    if p.dead then return end
    local ids = Discard.askAndDiscard(p, { min_num = 1, max_num = 1, include_equip = true,
      skill_name = skill.name, cancelable = false })
    if ids[1] then
      p.room:setPlayerMark(p, branch, Fk:getCardById(ids[1], true).type == Card.TypeBasic and "basic" or "ziqiao_neifa_nonbasic")
    end
  end,
})

skill:addEffect("prohibit", {
  prohibit_use = function(self, p, card)
    local mode = p:getMark(branch)
    return (mode == "basic" and card.type ~= Card.TypeBasic)
      or (mode == "ziqiao_neifa_nonbasic" and card.type == Card.TypeBasic)
  end,
})
skill:addEffect("atkrange", {
  correct_func = function(self, p) return p:getMark(branch) == "basic" and 1 or 0 end,
})
skill:addEffect("targetmod", {
  residue_func = function(self, p, cardSkill, scope, card)
    return p:getMark(branch) == "basic" and card and card.type == Card.TypeBasic and 1 or 0
  end,
  extra_target_func = function(self, p, cardSkill, card)
    return p:getMark(branch) == "basic" and card and card.type == Card.TypeBasic and 1 or 0
  end,
})

local function counter(p, data)
  local kind = data.card.type
  if kind ~= Card.TypeTrick and kind ~= Card.TypeEquip then return end
  local history = p.room.logic:getEventsOfScope(GameEvent.UseCard, 2, function(e)
    return e.data.from == p and e.data.card.type == kind
  end, Player.HistoryTurn)
  local use = p.room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
  return use and table.contains(history, use)
end

-- 对每次用牌固定其序号，嵌套使用、额外出牌阶段和换将都不会重新计数。
skill:addEffect(fk.AfterCardUseDeclared, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return p == target and p:getMark(branch) == "ziqiao_neifa_nonbasic" and counter(p, data)
  end,
  on_refresh = function(self, event, target, p, data) data.ziqiao_neifa_first_two = true end,
})

skill:addEffect(fk.AfterCardTargetDeclared, {
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, p, data)
    if p ~= target or not Extra.isRoleTargetUse(data) then return false end
    if data.card.type == Card.TypeBasic and p:getMark(branch) == "basic" then
      -- 【杀】等自由选目标的牌直接在客户端选额外目标。固定目标的【桃】【酒】在此询问。
      return data.card:getFixedTargets(p, data.extra_data) ~= nil and #data.tos == 1
        and #Extra.candidates(p.room, data) > 0
    end
    return data.card.type == Card.TypeTrick and data.ziqiao_neifa_first_two
      and (#data.tos > 2 or (#data.tos == 1 and #Extra.candidates(p.room, data) > 0))
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    if #data.tos > 2 then
      local keep = p.room:askToChoosePlayers(p, { targets = data.tos, min_num = 2, max_num = 2,
        cancelable = false, skill_name = skill.name, prompt = "#ziqiao-neifa-keep" })
      if #keep ~= 2 or keep[1] == keep[2] or not table.every(keep, function(to) return data:hasTarget(to) end) then
        keep = {data.tos[1], data.tos[2]}
      end
      data:removeTarget(table.filter(data.tos, function(to) return not table.contains(keep, to) end))
    else
      Extra.addTarget(p.room, data, { skill_name = skill.name, prompt = "#ziqiao-neifa-add", sub_prompt = "#ziqiao-neifa-sub" })
    end
  end,
})
skill:addEffect(fk.CardUsing, {
  global = true, is_delay_effect = true, mute = true,
  can_refresh = function(self, event, target, p, data)
    return p == target and not p.dead and data.card.type == Card.TypeEquip and data.ziqiao_neifa_first_two
  end,
  on_refresh = function(self, event, target, p) p:drawCards(2, skill.name) end,
})
Fk:loadTranslationTable {
  [branch] = "内伐", ["ziqiao_neifa_nonbasic"] = "非基本牌",
  ["#ziqiao-neifa-keep"] = "内伐：选择此牌保留的两名目标",
  ["#ziqiao-neifa-add"] = "内伐：你可以增加一名合法目标",
  ["#ziqiao-neifa-sub"] = "内伐：为新增的角色选择合法副目标",
}
return skill
