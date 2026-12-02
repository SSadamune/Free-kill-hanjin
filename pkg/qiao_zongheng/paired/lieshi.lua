local Z = require "packages.qiao.pkg.qiao_zongheng.manoeuvre"
local C = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"
return function(variant)
  return Z.active("qiao__skill_han027_1", variant, {
    allowSelf = true, anim = "offensive",
    resolve = function(room, p, to, name)
      local responders = table.filter(room:getPresentPlayers(), function(who) return who:inMyAttackRange(to) end)
      room:sortByAction(responders)
      local used = {}
      local pattern = variant and ".|.|heart" or ".|.|red"
      for _, who in ipairs(responders) do
        if to.dead or to:isRemoved() then break end
        local slash = Fk:cloneCard("qiao__slash")
        if not who.dead and not who:isRemoved() and not who:isKongcheng()
          and not who:prohibitUse(slash) and not who:isProhibited(to, slash) then
          local ids = room:askToDiscard(who, { min_num = 1, max_num = 1, include_equip = false,
            cancelable = true, skill_name = name, pattern = pattern, prompt = (variant and "#qiao_lieshi-heart::" or "#qiao-lieshi::") .. to.id })
          if #ids > 0 and not who.dead and not to.dead then
            local use = C.useVirtualCard(room, who, "qiao__slash", nil, { to }, name, true, nil,
              C.explicit({ other_roles = true }, { names = { "qiao__slash" } }))
            if use then table.insert(used, who) end
          end
        end
      end
      if not variant then Z.offer(room, p, used, name) end
    end,
  })
end
