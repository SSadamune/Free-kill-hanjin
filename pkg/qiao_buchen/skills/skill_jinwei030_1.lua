local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "qiao__skill_jinwei030_1", tags = {Skill.Compulsory} }
skill.qiaoImplemented = true
local H = require "packages.hegemony.util"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return p == target and p.phase == Player.Draw and p:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, p)
    local room, n = p.room, 0
    local function size(who) return H.getSameKingdomPlayersNum(room, who) end
    for _, metric in ipairs({function(who) return who:getHandcardNum() end, function(who) return who.hp end, size}) do
      local own = metric(p)
      if not table.find(room.alive_players, function(other) return metric(other) > own end) then n = n + 1 end
    end
    if n == 0 then
      p:skip(Player.Play)
      p:skip(Player.Discard)
    elseif Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) > 0 then
      room:askToDiscard(p, {
        min_num = n, max_num = n, include_equip = true, cancelable = false, skill_name = skill.name,
        prompt = "#qiao_zhangding-discard:::" .. n,
      })
    end
  end,
})
skill:addEffect(fk.DrawNCards, {
  can_refresh = function(self, event, target, p) return target == p and p:hasShownSkill(skill.name) and p:hasSkill(skill.name) end,
  on_refresh = function(self, event, target, p, data) data.n = data.n + 3 end,
})

return skill
