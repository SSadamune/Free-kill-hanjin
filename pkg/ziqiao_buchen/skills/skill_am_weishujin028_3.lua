local skill = fk.CreateSkill { name = "ziqiao__skill_am_weishujin028_3" }
skill.ziqiaoImplemented = true
local Names = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.virtual_names"
local used = "ziqiao_moumo_names-turn"
local function holders(room)
  return table.filter(room.alive_players, function(p) return not p:isRemoved() and #p:getPile("ziqiao_quan") > 0 end)
end
local function owner(room, id)
  return table.find(holders(room), function(p) return table.contains(p:getPile("ziqiao_quan"), id) end)
end
skill:addEffect("viewas", {
  card_num = 1,
  prompt = "#ziqiao_moumo-activate",
  pattern = ".",
  expand_pile = function(self, player)
    local ids = {}
    for _, p in ipairs(holders(Fk:currentRoom())) do table.insertTable(ids, p:getPile("ziqiao_quan")) end
    return ids
  end,
  interaction = function(self, player)
    local names = Names.singleTricks(player)
    local available = table.filter(names, function(n) return not table.contains(player:getTableMark(used), n) end)
    return UI.CardNameBox {choices = player:getViewAsCardNames(self.name, available), all_choices = names}
  end,
  card_filter = function(self, player, id, selected)
    return #selected == 0 and owner(Fk:currentRoom(), id) ~= nil
  end,
  view_as = function(self, player, cards)
    local name = self.interaction.data
    if #cards ~= 1 or not table.contains(Names.singleTricks(player), name) or table.contains(player:getTableMark(used), name) then return end
    local to = owner(Fk:currentRoom(), cards[1])
    if not to then return end
    local card = Fk:cloneCard(name)
    card.skillName = skill.name
    card:addSubcard(cards[1])
    card.ziqiaoMoumoTarget = to.id
    return card
  end,
  before_use = function(self, player, use)
    local to = owner(player.room, use.card:getEffectiveId())
    if not to or #(use.tos or {}) ~= 1 or use.tos[1] ~= to then return skill.name end
  end,
  enabled_at_response = function(self, player, response) return not response end,
})
skill:addEffect("prohibit", {
  is_prohibited = function(self, from, to, card)
    return card and card.ziqiaoMoumoTarget ~= nil and card.ziqiaoMoumoTarget ~= to.id
  end,
})
skill:addEffect(fk.CardUsing, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and data.card:isCommonTrick() and not table.contains(player:getTableMark(used), data.card.name)
  end,
  on_refresh = function(self, event, target, player, data)
    player.room:addTableMarkIfNeed(player, used, data.card.name)
  end,
})

return skill
