local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
return function(variant)
  return Z.active("ziqiao__skill_jin042_1", variant, {
    available = function(p) return not p:isKongcheng() and #p:getTableMark(Z.responses) > 0 end,
    target = function(p, to) return p:canPindian(to) end,
    resolve = function(room, p, to, name)
      local pd = p:pindian({ to }, name)
      local result = pd.results[to]
      if not result then return end
      local winner = result.winner
      if winner and not winner.dead then
        local names = table.filter(p:getTableMark(Z.responses), function(cardName)
          local card = Fk:cloneCard(cardName)
          return #card:getAvailableTargets(winner, { bypass_times = true }) > 0
        end)
        if #names > 0 then
          local use = C.selectVirtualCard(room, winner, { name = names, skill_name = name,
            prompt = variant and "#ziqiao_cihuang-use-variant" or "#ziqiao_cihuang-use",
            cancelable = false, extra_data = { bypass_times = true } })
          if use then
            if variant then use.disresponsiveList = { winner == p and to or p } end
            room:useCard(use)
          end
        end
      end
      if not variant then Z.offer(room, p, { to }, name) end
    end,
  })
end
