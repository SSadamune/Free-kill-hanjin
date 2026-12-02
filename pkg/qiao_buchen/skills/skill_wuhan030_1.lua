local skill = fk.CreateSkill { name = "qiao__skill_wuhan030_1" }
skill.qiaoImplemented = true
local B = require "packages.qiao.pkg.qiao_buchen.util"
local used = "qiao_zongxuan-turn"

skill:addEffect(fk.AfterCardsMove, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and player:getMark(used) < 3 and #B.discarded(player.room, data, player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local ids = B.discarded(room, data, player)
    local limit = math.min(#ids, 3 - player:getMark(used))
    local rows = room:askToArrangeCards(player, {
      skill_name = skill.name, card_map = ids, names = { "discard_pile", "Top" },
      prompt = "#qiao-zongxuan-order", free_arrange = true,
      min_limit = { 0, 0 }, max_limit = { #ids, limit }, default_choice = { ids, {} },
    })
    local top = rows and rows[2] or {}
    if #top == 0 or #top > limit then return false end
    local seen = {}
    for _, id in ipairs(top) do
      if seen[id] or not table.contains(ids, id) or room:getCardArea(id) ~= Card.DiscardPile then return false end
      seen[id] = true
    end
    event:setCostData(self, { cards = top })
    return true
  end,
  on_use = function(self, event, target, player)
    local room = player.room
    local ids = table.filter(event:getCostData(self).cards, function(id) return room:getCardArea(id) == Card.DiscardPile end)
    if #ids == 0 then return end
    room:addPlayerMark(player, used, #ids)
    room:moveCards { ids = table.reverse(ids), toArea = Card.DrawPile, drawPilePosition = 1,
      moveReason = fk.ReasonPut, proposer = player, skillName = skill.name }
  end,
})

Fk:loadTranslationTable { ["#qiao-zongxuan-order"] = "纵玄：将要置顶的牌按从牌堆顶往下的顺序排列，留空可取消" }

return skill
