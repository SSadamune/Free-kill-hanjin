local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local H = require "packages.hegemony.util"
local M = { WEIGU_SUITS = "ziqiao_weigu_suits-turn" }

function M.present(p)
  return p and not p.dead and not p:isRemoved()
end

function M.discard(p, skill, prompt, mode, min, max, optional, skip)
  if not M.present(p) then
    return {}
  end
  local params = {
    min_num = min,
    max_num = max or min,
    discard_mode = mode,
    include_equip = true,
    cancelable = optional == true,
    skill_name = skill,
    skip = skip == true,
    prompt = prompt,
  }
  return p.room:askToDiscard(p, params)
end

function M.invoke(p, skill, prompt)
  return p.room:askToSkillInvoke(p, { skill_name = skill, prompt = prompt })
end

function M.card(name, skill, ids)
  local card = Fk:cloneCard("ziqiao__" .. name)
  card.skillName = skill
  if ids then
    card:addSubcards(ids)
  end
  return card
end

function M.own(p, id)
  return table.contains(p:getCardIds("he"), id)
end

function M.slot(p, name)
  for _, deputy in ipairs({ false, true }) do
    if H.getActualGeneral(p, deputy) == name then
      return deputy
    end
  end
end

function M.events(room, kind, scope, f)
  room.logic:getEventsOfScope(kind, 1, function(e)
    f(e.data, e)
    return false
  end, scope)
end

function M.dyingAid(p, dying, name)
  p:drawCards(4, name)
  -- 只选牌，移牌前读取当前有效花色；牌离区后会恢复印刷花色。
  local ids = M.discard(p, name, "#ziqiao_gongqin-discard::" .. dying.id, "effect", 4, nil, nil, true)
  if #ids == 0 then return end
  local suitById = {}
  for _, id in ipairs(ids) do
    suitById[id] = Fk:getCardById(id).suit
  end
  local _, discarded = Discard.discardAndCount(p, ids, name)
  local suits = {}
  for id in pairs(discarded) do
    table.insertIfNeed(suits, suitById[id])
  end
  if #suits == 4 and not table.contains(suits, Card.NoSuit) and M.present(dying) and M.present(p) then
    local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
    C.useVirtualCard(p.room, p, "ziqiao__peach", nil, { dying }, name, true, nil, C.explicit({}))
  end
end

M.choose = B.choose
M.same = B.same
function M.removeForTurn(p)
  if not M.present(p) or p == p.room.current or p.hp < 1 then
    return false
  end
  p.room:setPlayerMark(p, MarkEnum.PlayerRemoved .. "-turn", 1)
  p.room:setPlayerMark(p, "@@lure_tiger-turn", 1)
  p.room.logic:trigger(H.PlayerRemoved, p, { who = p })
  return true
end

function M.canReveal(p, deputy)
  return M.present(p) and (deputy and p.deputyGeneral or p.general) == "anjiang" and not p:prohibitReveal(deputy)
end
return M
