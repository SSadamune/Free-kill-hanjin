local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
return function(variant)
  return Z.active("ziqiao__skill_han027_1", variant, {
    allowSelf = true, anim = "offensive",
    resolve = function(room, p, to, name)
      local responders = table.filter(room:getPresentPlayers(), function(who) return who:inMyAttackRange(to) end)
      room:sortByAction(responders)
      local used = {}
      local pattern = variant and ".|.|heart" or ".|.|red"
      local payment = {min_num = 1, max_num = 1, discard_mode = "cost", include_equip = false, cancelable = true,
        skill_name = name, pattern = pattern, prompt = (variant and "#ziqiao_lieshi-heart::" or "#ziqiao-lieshi::") .. to.id}
      for _, who in ipairs(responders) do
        if to.dead or to:isRemoved() then break end
        local slash = Fk:cloneCard("ziqiao__slash")
        if not who.dead and not who:isRemoved() and Discard.check(who, payment).executable
          and not who:prohibitUse(slash) and not who:isProhibited(to, slash) then
          local ids = room:askToDiscard(who, payment)
          if #ids > 0 and not who.dead and not to.dead then
            local use = C.useVirtualCard(room, who, "ziqiao__slash", nil, { to }, name, true, nil,
              C.explicit({ other_roles = true }, { names = { "ziqiao__slash" } }))
            if use then table.insert(used, who) end
          end
        end
      end
      if not variant then Z.offer(room, p, used, name) end
    end,
  })
end
