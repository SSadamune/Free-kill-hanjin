local W = require "packages.qiao.pkg.qiao_bingqing.fa_wei"
local Cancellation = require "packages.qiao.pkg.qiao_generals.util.cancel_source"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local createLordSkill = require "packages.qiao.pkg.qiao_mode.rules.lord_skill"
local skill = createLordSkill { name = W.huangchu }
skill.qiaoImplemented = true
skill:addEffect(fk.Death, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return target == p and data.killer ~= nil and Modes.inRoom(p.room)
  end,
  on_refresh = function(self, event, target, p, data) p.room:addPlayerMark(data.killer, W.kills, 1) end,
})
skill:addEffect("targetmod", {
  residue_func = function(self, p, cardSkill, scope, card)
    if scope == Player.HistoryPhase and card and card.trueName == "slash" then
      return W.rank(Fk:currentRoom(), p, "kills")
    end
  end,
})
skill:addEffect(fk.CardEffectCancelledOut, {
  can_trigger = function(self, event, target, p, data)
    if not p:hasShownSkill(skill.name) then return false end
    local by = Cancellation.canceller(p.room, data)
    local n = W.rank(p.room, by, "hand")
    if n > 0 then event:setCostData(self, { by = by, n = n }) return true end
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event)
    local r = event:getCostData(self)
    r.by:drawCards(r.n, skill.name)
  end,
})
skill:addEffect(fk.PreHpRecover, {
  can_trigger = function(self, event, target, p, data)
    return p:hasShownSkill(skill.name) and target.dying and data.card and data.card.trueName == "peach"
      and W.rank(p.room, data.recoverBy, "hp") > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    data:changeRecover(W.rank(p.room, data.recoverBy, "hp"))
  end,
})
return skill
