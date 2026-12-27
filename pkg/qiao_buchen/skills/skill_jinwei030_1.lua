local DrawCount = require "packages.qiao.pkg.qiao_mode.draw_count_status"
local skill = fk.CreateSkill { name = "qiao__skill_jinwei030_1", tags = {Skill.Compulsory} }
skill.qiaoImplemented = true
local H = require "packages.hegemony.util"
local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local function maxima(p)
  local room, n = p.room, 0
  local function size(who) return H.getSameKingdomPlayersNum(room, who) end
  for _, metric in ipairs({function(who) return who:getHandcardNum() end, function(who) return who.hp end, size}) do
    local own = metric(p)
    if not table.find(room.alive_players, function(other) return metric(other) > own end) then n = n + 1 end
  end
  return n
end

skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    if p ~= target or p.phase ~= Player.Draw or not p:hasSkill(skill.name) then return false end
    return maxima(p) == 0 or Discard.check(p, {
      discard_mode = "effect", include_equip = true, skill_name = skill.name,
    }).limits.max > 0
  end,
  on_use = function(self, event, target, p)
    local room, n = p.room, maxima(p)
    if n == 0 then
      p:skip(Player.Play)
      p:skip(Player.Discard)
    else
      room:askToDiscard(p, {
        min_num = n, max_num = n, discard_mode = "effect", include_equip = true, cancelable = false, skill_name = skill.name,
        prompt = "#qiao_zhangding-discard:::" .. n,
      })
    end
  end,
})
skill:addEffect(fk.DrawNCards, {
  can_refresh = function(self, event, target, p) return target == p and p:hasShownSkill(skill.name) and p:hasSkill(skill.name) end,
  on_refresh = function(self, event, target, p, data) DrawCount.set(p, data, skill.name, data.n + 3) end,
})

return skill
