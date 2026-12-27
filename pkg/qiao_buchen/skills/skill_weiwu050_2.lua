local Scry = require "packages.qiao.pkg.qiao_mode.rules.scry"
local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local H = require "packages.hegemony.util"
local KingdomSize = require "packages.qiao.pkg.qiao_mode.rules.kingdom_size"
local Identity = require "packages.qiao.pkg.qiao_mode.rules.special_identity"
local skill = fk.CreateSkill { name = "qiao__skill_weiwu050_2" }
skill.qiaoImplemented = true

local name = "qiao_heg__weiwu050"
local firstReveal = setmetatable({}, { __mode = "k" })
skill:addEffect(fk.GeneralRevealed, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return target == p and (data.m == name or data.d == name) and not p.room:getTag("qiao_juyi_seen")
  end,
  on_refresh = function(self, event, target, p, data)
    firstReveal[event] = p
    p.room:setTag("qiao_juyi_seen", true)
  end,
  can_trigger = function(self, event, target, p, data)
    return target == p
      and (data.m == name or data.d == name)
      and p:hasSkill(skill.name)
      and firstReveal[event] == p
  end,
  on_cost = function(self, event, target, p, data)
    return M.invoke(p, skill.name, "#qiao_juyi-wild")
  end,
  on_use = function(self, event, target, p, data)
    local room = p.room
    local n = KingdomSize.countPresent()
    if n > 0 then
      room:askToGuanxing(p, { cards = Scry.cards(room, p, n), skill_name = skill.name })
      p:drawCards(n, skill.name)
    end
    if
      not M.present(p)
      or p.general ~= name
      or p.kingdom == "wild"
      or Identity.blocksKingdom(p, "wild")
      or table.find(room:getPresentPlayers(), function(to)
        return to.kingdom == "unknown"
      end)
    then
      return
    end
    p.tag.qiao_departed_kingdom = p.kingdom
    room:setPlayerMark(p, "__heg_kingdom", "wild")
    room:setPlayerProperty(p, "kingdom", "wild")
    room:setPlayerProperty(p, "role", "wild")
    H.addHegMark(p, "wild", 1)
  end,
})

return skill
