local S = require "packages.qiao.pkg.qiao_bingqing.fa_simayi"
local Targets = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"
local skill = fk.CreateSkill { name = S.bottom }
skill.qiaoImplemented = true

local function available(p)
  return p:hasShownSkill(skill.name) and p:getMark(S.used) < S.limit(p)
end
skill:addEffect("viewas", {
  card_num = 1,
  pattern = ".", expand_pile = function(self, p) return S.window(Fk:currentRoom(), p) end,
  enabled_at_play = function(self, p) return available(p) end,
  enabled_at_response = function(self, p, response) return not response and available(p) end,
  card_filter = function(self, p, id, selected)
    return #selected == 0 and available(p) and table.contains(S.window(Fk:currentRoom(), p), id)
      and p:canUseOrResponseInCurrent(Fk:getCardById(id))
  end,
  view_as = function(self, p, cards)
    if #cards == 1 and available(p) and table.contains(S.window(Fk:currentRoom(), p), cards[1]) then
      return Fk:getCardById(cards[1])
    end
  end,
  on_use = function(self, room, effect, card, params)
    local p = effect.from
    if not card or not available(p) or not table.contains(S.window(room, p), card.id)
      or p:prohibitUse(card) or (params and params.is_response) then return skill.name end
    if not params and (room.current ~= p or p.phase ~= Player.Play) then return skill.name end
    local extra = params and params.extra_data or {}
    if params and params.pattern and not card:matchVSPattern(params.pattern) then return skill.name end
    if card.is_passive then
      if not params or not params.pattern or extra.not_passive or #effect.tos > 0 then return skill.name end
    elseif not card:getSkill(p):canUse(p, card, extra) then return skill.name end
    local use = {from = p, card = card, tos = effect.tos, extra_data = table.simpleClone(extra)}
    if not Targets.validateTargets(room, p, use, nil, "selection") then return skill.name end
    use.extra_data.qiao_zanshi = true
    return use
  end,
})
skill:addEffect(fk.AfterCardUseDeclared, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and data.extra_data and data.extra_data.qiao_zanshi
  end,
  on_refresh = function(self, event, target, p) p.room:addPlayerMark(p, S.used) end,
})
for _, timing in ipairs({ fk.AfterCardsMove, fk.AfterDrawPileShuffle, fk.GeneralShown, fk.GeneralHidden,
  fk.EventAcquireSkill, fk.EventLoseSkill, fk.Death, fk.GameStart }) do
  skill:addEffect(timing, {
    global = true,
    can_refresh = function(self, event, target, p)
      return p:hasShownSkill(skill.name) or p.tag.qiao_zanshi_view ~= nil
    end,
    on_refresh = function(self, event, target, p) S.refresh(p.room, p) end,
  })
end
Fk:addQmlMark {
  name = "qiao_zanshi", how_to_show = function(_, value) return type(value) == "table" and tostring(#value) or "" end,
  qml = function(_, value)
    if type(value) == "table" then
      return { url = "packages/qiao/pkg/qiao_bingqing/qml/ZanshiPile.qml", prop = { ids = value } }
    end
  end,
}
Fk:loadTranslationTable { [S.view] = "攒势", qiao_zanshi_bottom = "攒势", qiao_zanshi = "攒势" }
return skill
