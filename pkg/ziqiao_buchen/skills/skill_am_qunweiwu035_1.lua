local skill = fk.CreateSkill { name = "ziqiao__skill_am_qunweiwu035_1" }
skill.ziqiaoImplemented = true
local G = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.gongsunyuan"
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
skill:addEffect("active", {
  prompt = "#ziqiao_huaier-activate",
  card_num = 0, target_num = 0, card_filter = Util.FalseFunc,
  can_use = function(self, player)
    return not player:isKongcheng() and player:usedSkillTimes(skill.name, Player.HistoryPhase) == 0
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local targets = G.targets(player, skill.name, false)
    local least, tied = math.huge, {}
    for _, p in ipairs(targets) do
      if player.dead then return end
      local n = #p:getCardIds("he")
      if not p.dead and n > 0 then
        local cards = room:askToCards(p, { min_num = 1, max_num = n, include_equip = true,
          cancelable = false, skill_name = skill.name, prompt = "#ziqiao_huaier-give:" .. player.id })
        room:moveCardTo(cards, Card.PlayerHand, player, fk.ReasonGive, skill.name, nil, false, p)
        if #cards < least then least, tied = #cards, {} end
        if #cards == least then table.insert(tied, p) end
      end
    end
    if player.dead then return end
    local p = B.choose(player, table.filter(tied, function(q) return not q.dead end),
      skill.name, "#ziqiao_huaier-remove", true)
    if not p then return end
    local orig = Exchange.actualGeneral(p, true)
    if not Fk.generals[orig] or Exchange.isSoldier(orig) then return end
    Discard.removeTo(p, true, skill.name, function(removed)
      if player.dead then Discard.add(room, {removed})
      else room:addTableMarkIfNeed(player, G.pile, removed) end
    end)
  end,
})
skill:addLoseEffect(function(self, player)
  local names = player:getTableMark(G.pile)
  if #names > 0 then
    Discard.add(player.room, names)
    player.room:setPlayerMark(player, G.pile, 0)
  end
end)
Fk:loadTranslationTable {
  ["#ziqiao_huaier-give"] = "怀贰：交给 %src 至少一张牌。其将从交牌最少者中选一人移除副将",
  ["#ziqiao_huaier-remove"] = "怀贰：从交牌最少者中选择一人移除其副将",
}

return skill
