local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local M = {
  lord = "qiao_heg__em_jin040", flag = "qiao__skill_em_jin040_1", lijie = "qiao__skill_em_jin040_3",
  count = "qiao_lijie_exchanges", lost = "qiao_yongning_lost", taken = "qiao_quanyu_taken-turn",
  shown = "qiao_quanyu_shown-turn",
}
function M.reward(room,victim,killer)
  return killer ~= nil and killer.kingdom == "jin" and victim.kingdom == "jin"
    and table.find(room:getPresentPlayers(), function(lord)
      return lord ~= victim and lord:hasShownSkill(M.flag)
    end) ~= nil
end
function M.others(room,p)
  return table.filter(room:getPresentPlayers(), function(to) return to ~= p and to.kingdom == "jin" end)
end
function M.resolve(room, lord, actor)
  if actor.dead or actor:isRemoved() or actor == lord or lord.dead or not lord:hasShownSkill(M.lijie) then return end
  local a = { player = actor, isDeputy = false, general = actor.general }
  local b = { player = lord, isDeputy = false, general = M.lord }
  if Exchange.validate(room,a,b,{lijie = true}) then
    local choice = room:askToChoice(actor,{choices = {"qiao_lijie_swap", "qiao_lijie_turn"},
      skill_name = M.lijie, prompt = "#qiao-lijie-choice::" .. lord.id })
    if choice == "qiao_lijie_swap" then
      Exchange.exchange(room,a,b,{lijie = true})
      return
    end
  end
  actor:turnOver()
  if not actor.dead then actor:drawCards(2,M.lijie) end
end
Exchange.registerSkillProviderFilter(function(room,general,name)
  return general ~= M.lord or name ~= M.flag or room:getTag(M.lost) ~= true
end)
Exchange.addCompletionListener(function(room,context)
  for _,move in ipairs(context.moved) do
    if move.general == M.lord then
      room:setTag(M.count,(room:getTag(M.count) or 0) + 1)
      -- 交换直接同步技能和武将牌，刷新两人旗标。
      local display = require "packages.qiao.pkg.qiao_mode.rules.lord_flag_display"
      for _,side in ipairs(context.sides) do display.refresh(side.player,"qiao__quanyu_zhilijie") end
      return
    end
  end
end)
return M
