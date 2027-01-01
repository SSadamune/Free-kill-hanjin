-- 六张纵横技能卡共用授予期限，原版和受授版分别记录使用次数。
local M = {}
M.grants = "ziqiao_zongheng_grants"
M.rule = "ziqiao__zongheng_rule"
M.gusheLimit = "ziqiao_jici-turn"
M.responses = "ziqiao_cihuang-turn"
M.handBan = "@@ziqiao_boyan-turn"
M.handBanSource = "ziqiao_boyan_source-turn"
M.responseBan = "@@ziqiao_feidu-turn"

function M.turnId(room)
  local turn = room.logic:getCurrentEvent():findParent(GameEvent.Turn, true)
  return turn and turn.id or 0
end

function M.offer(room, owner, candidates, base, mandatory)
  local variant = base .. "_zongheng"
  if owner.dead then return end
  local eligible = table.filter(candidates, function(p)
    return p ~= owner and not p.dead and not p:isRemoved() and not p:hasSkill(variant, true)
  end)
  if #eligible == 0 then return end
  local to = eligible[1]
  if not mandatory then
    to = room:askToChoosePlayers(owner, { targets = eligible, min_num = 1, max_num = 1,
      cancelable = true, skill_name = base, prompt = "#ziqiao-zongheng-grant:::" .. variant })[1]
  end
  if not to then return end
  local grants = to:getTableMark(M.grants)
  grants[base] = M.turnId(room)
  room:setPlayerMark(to, M.grants, grants)
  room:handleAddLoseSkills(to, variant, M.rule)
  require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.derived_skills").record(to, variant, M.rule, base, { owner.id })
end

-- 交牌者自行挑选；“区域内”包含判定区，其余交牌使用手牌或装备牌。
function M.give(room, giver, recipient, flag, count, name)
  if giver.dead or recipient.dead then return end
  local ids = giver:getCardIds(flag)
  if #ids > count then
    ids = room:askToChooseCards(giver, { target = giver, flag = flag,
      min = count, max = count, skill_name = name, prompt = "#ziqiao-zongheng-give::" .. recipient.id .. ":" .. name .. ":" .. count })
  end
  if #ids > 0 then room:moveCardTo(ids, Card.PlayerHand, recipient, fk.ReasonGive, name, nil, false, giver) end
end

function M.active(base, variant, spec)
  local name = variant and base .. "_zongheng" or base
  local skill = fk.CreateSkill { name = name, max_phase_use_time = spec.limit or 1 }
  skill:addEffect("active", {
    prompt = "#" .. name .. "-activate",
    anim_type = spec.anim or "control", card_num = 0, target_num = 1,
    card_filter = Util.FalseFunc,
    can_use = function(self, player)
      return skill:withinTimesLimit(player, Player.HistoryPhase) and (not spec.available or spec.available(player, variant))
    end,
    target_filter = function(self, p, to, selected)
      return #selected == 0 and not to.dead and not to:isRemoved()
        and (spec.allowSelf or p ~= to) and (not spec.target or spec.target(p, to))
    end,
    on_use = function(self, room, effect)
      local p, to = effect.from, effect.tos[1]
      if #effect.tos ~= 1 or not to or p.dead or to.dead or to:isRemoved() then return end
      if not spec.allowSelf and p == to then return end
      if spec.target and not spec.target(p, to) then return end
      if spec.available and not spec.available(p, variant) then return end
      spec.resolve(room, p, to, name, variant)
    end,
  })
  return skill
end

return M
