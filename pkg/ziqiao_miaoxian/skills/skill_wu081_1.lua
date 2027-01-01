local H = require "packages.hegemony.util"
local First = require("packages.ziqiao_hanjin.pkg.ziqiao_sp.common").firstReveal
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_wu081_1", tags = { Skill.Compulsory } }
local general = "ziqiao_heg__wu081"
First.register(general, skill.name)

skill:addEffect(fk.GeneralRevealed, {
  global = true, anim_type = "support",
  can_trigger = function(self, event, target, player)
    return target == player and First.isPending(player, general, skill.name)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    if not First.consume(player, general, skill.name) then return end
    local room, counts, chosen = player.room, {}, {}
    local allies = table.filter(room:getPresentPlayers(), function(to) return H.compareKingdomWith(player, to) end)
    for i = 1, 4 do
      local to = room:askToChoosePlayers(player, {
        targets = allies, min_num = 1, max_num = 1, cancelable = false, skill_name = skill.name,
        prompt = "#ziqiao-chongxu:::" .. i,
      })[1]
      if not table.contains(allies, to) then to = player end
      table.insertIfNeed(chosen, to)
      counts[to] = (counts[to] or 0) + 1
    end
    room:sortByAction(chosen)
    for _, to in ipairs(chosen) do
      if Present.isPresent(to) then to:drawCards(counts[to], skill.name) end
    end
  end,
})

skill:addEffect("maxcards", {
  correct_func = function(self, player)
    return player:hasSkill(skill.name) and 4 or 0
  end,
})

-- 只限制使用，保留打出；无实体的视为使用没有消耗她的牌。
skill:addEffect("prohibit", {
  prohibit_use = function(self, player, card)
    local room = Fk:currentRoom()
    return table.find(Card:getIdList(card), function(id)
      local owner = room:getCardOwner(id)
      local area = room:getCardArea(id)
      return owner and (area == Card.PlayerHand or area == Card.PlayerEquip)
        and owner:getHandcardNum() <= owner.hp and owner:hasShownSkill(skill.name) and owner:hasSkill(skill.name)
    end) ~= nil
  end,
})

Fk:loadTranslationTable { ["#ziqiao-chongxu"] = "冲虚：为第 %arg 张牌选择摸牌角色（共四张，可以重复选择）" }
return skill
