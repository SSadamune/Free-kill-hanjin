local C = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"
local H = require "packages.hegemony.util"
local F = require "packages.qiao.pkg.qiao_generals.util.zhen_shi_formation"
local M = {}

function M.slash(room, from, to, skill, extra)
  local name = "qiao__slash"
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

function M.inArray(p)
  if F.inFormation(p) then return true end
  return table.find(p.room:getOtherPlayers(p), function(other)
    return H.inSiegeRelation(p, p, other) or H.inSiegeRelation(other, other, p)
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
