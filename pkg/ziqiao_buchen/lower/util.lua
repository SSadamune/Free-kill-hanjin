local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local H = require "packages.hegemony.util"
local F = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_formation"
local M = {}

function M.slash(room, from, to, skill, extra)
  local name = "ziqiao__slash"
  return C.useVirtualCard(room, from, name, nil, {to}, skill, true, extra,
    C.explicit({ other_roles = true }, {names = {name}, fixed_targets = {to}, min_targets = 1, max_targets = 1}))
end

function M.askSlash(room, from, to, skill, prompt)
  local use = C.askToUseCard(room, from, {
    names = C.concreteNames("slash"), pattern = "slash", skill_name = skill, cancelable = true, prompt = prompt,
    extra_data = { exclusive_targets = {to.id}, bypass_times = true },
    policy = C.explicit({other_roles = true}, {fixed_targets = {to}, min_targets = 1, max_targets = 1}),
  })
  if use then room:useCard(use) end
  return use
end

function M.inArray(p, players)
  if F.inFormation(p) then return true end
  return table.find(players or p.room:getOtherPlayers(p), function(other)
    return other ~= p and (H.inSiegeRelation(p, p, other) or H.inSiegeRelation(other, other, p))
  end) ~= nil
end

-- 客户端显式传入公开角色列表，服务端沿用房间的其他角色查询。
function M.yingshouDraw(p, target, players)
  if not H.compareKingdomWith(p, target) or not M.inArray(p, players) then return false end
  return p == target or H.inFormationRelation(p, target)
    or table.find(players or p.room:getOtherPlayers(p), function(to)
      return to ~= p and H.inSiegeRelation(p, target, to)
    end) ~= nil
end

function M.costDiscard(self, event, player, prompt, pattern)
  local cards = player.room:askToDiscard(player, {
    min_num = 1, max_num = 1, include_equip = true, skill_name = self:getSkeleton().name,
    pattern = pattern, cancelable = true, skip = true, prompt = prompt,
  })
  if #cards > 0 then event:setCostData(self, {cards = cards}) return true end
end

return M
