local B = require "packages.qiao.pkg.qiao_buchen.util"
local H = require "packages.hegemony.util"
local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local M = { WEIGU_SUITS = "qiao_weigu_suits-turn" }

function M.present(p)
  return p and not p.dead and not p:isRemoved()
end

function M.discard(p, skill, prompt, min, max, optional, skip)
  if not M.present(p) then
    return {}
  end
  local params = {
    min_num = min,
    max_num = max or min,
    include_equip = true,
    cancelable = optional == true,
    skill_name = skill,
    skip = skip == true,
    prompt = prompt,
  }
  local n = Discard.discardableCount(p, params)
  if n == 0 or (params.cancelable and n < min) then return {} end
  return p.room:askToDiscard(p, params)
end

function M.invoke(p, skill, prompt)
  return p.room:askToSkillInvoke(p, { skill_name = skill, prompt = prompt })
end

function M.card(name, skill, ids)
  local card = Fk:cloneCard("qiao__" .. name)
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
  local ids = M.discard(p, name, "#qiao_gongqin-discard::" .. dying.id, 4)
  local suits = {}
  for _, id in ipairs(ids) do
    table.insertIfNeed(suits, Fk:getCardById(id).suit)
  end
  if #suits == 4 and not table.contains(suits, Card.NoSuit) and M.present(dying) and M.present(p) then
    local C = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"
    C.useVirtualCard(p.room, p, "qiao__peach", nil, { dying }, name, true, nil, C.explicit({}))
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
