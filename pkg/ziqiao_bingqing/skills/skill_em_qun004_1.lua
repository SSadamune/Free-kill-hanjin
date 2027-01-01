local Y = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_yuanshao"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local skill = fk.CreateSkill { name = Y.source }
skill.ziqiaoImplemented = true
skill:addAcquireEffect(function(self, p) Y.sync(p.room) end)
skill:addLoseEffect(function(self, p) Y.sync(p.room) end)
local sync = {
  global = true, mute = true,
  can_refresh = function(self, event, target, p, data)
    if event == fk.EventAcquireSkill or event == fk.EventLoseSkill then
      return target == p and data.skill.name == skill.name
    end
    if event == fk.GameStart then return p.seat == 1 end
    return target == p
  end,
  on_refresh = function(self, event, target, p) Y.sync(p.room) end,
}
for _, e in ipairs({ fk.GameStart, fk.EventAcquireSkill, fk.EventLoseSkill, fk.GeneralShown, fk.GeneralRevealed,
  fk.GeneralHidden, fk.AfterPropertyChange, fk.Death, fk.TurnStart }) do skill:addEffect(e, sync) end
skill:addEffect("prohibit", {
  prohibit_use = function(self, p, card) return p:getMark(Y.restricted) ~= 0 and not Damage.isDamageCard(card) end,
})
return skill
