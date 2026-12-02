local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "qiao__skill_han038_1" }
skill.qiaoImplemented = true

local pending = "qiao_jiejun_owners"
local general = "qiao_heg__han038"
skill:addEffect(fk.TargetConfirming, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return target == p and data.card.type == Card.TypeTrick and p:getMark(pending) ~= 0
  end,
  on_refresh = function(self, event, target, p)
    p.room:setPlayerMark(p, pending, 0)
  end,
  can_trigger = function(self, event, target, p, data)
    local slot = M.slot(p, general)
    if
      not p:hasSkill(skill.name)
      or slot == nil
      or not M.canReveal(p, slot)
      or data.card.type ~= Card.TypeTrick
    then
      return false
    end
    local all = p.room:getPresentPlayers()
    return not table.find(all, function(to)
      return to.hp < target.hp
    end) or not table.find(all, function(to)
      return to:getHandcardNum() < target:getHandcardNum()
    end)
  end,
  on_use = function(self, event, target, p)
    local d = M.slot(p, general)
    if d == nil then
      return
    end
    if M.canReveal(p, d) then
      p:revealGeneral(d)
    end
    if M.removeForTurn(target) then
      p.room:addTableMarkIfNeed(target, pending, p.id)
      if not p.dead then
        p:drawCards(2, skill.name)
      end
    end
  end,
})
skill:addEffect(fk.EventPhaseStart, {
  global = true,
  is_delay_effect = true,
  can_refresh = function(self, event, target, p)
    return target == p and p.phase == Player.Start and p:getMark(pending) ~= 0
  end,
  on_refresh = function(self, event, target, p)
    local ids = p:getTableMark(pending)
    p.room:setPlayerMark(p, pending, 0)
    for _, id in ipairs(ids) do
      local who = p.room:getPlayerById(id)
      if M.present(who) then
        H.doHideGeneral(p.room, who, who, skill.name)
      end
    end
  end,
})

return skill
