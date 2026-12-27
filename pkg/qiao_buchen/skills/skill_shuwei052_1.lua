local Scry = require "packages.qiao.pkg.qiao_mode.rules.scry"
local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local Change = require "packages.qiao.pkg.qiao_mode.rules.general_change"
local Markers = require "packages.qiao.pkg.qiao_mode.rules.marker_cards"
local S = require "packages.qiao.pkg.qiao_bingqing.shi"
local skill = fk.CreateSkill { name = "qiao__skill_shuwei052_1" }
skill.qiaoImplemented = true

local general = "qiao_heg__shuwei052"
local pile = "qiao_buchen_shu"
Markers.register(skill.name, pile)
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target == p and p.phase == Player.Start and p:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    local source = Markers.chooseForSkill(p, self, skill.name)
    if not source then
      return
    end
    local cards = Scry.cards(room, p, 3)
    if #cards == 0 then
      return
    end
    local result = room:askToGuanxing(p, { cards = cards, skill_name = skill.name })
    local top = table.filter(result.top or {}, function(id)
      return room:getCardArea(id) == Card.DrawPile
    end)
    local bottom = table.filter(result.bottom or {}, function(id)
      return room:getCardArea(id) == Card.DrawPile
    end)
    if #top + #bottom == 0 then
      return
    end
    local chosen = room:askToPoxi(p, {
      poxi_type = "qiao_jianshu",
      skill_name = skill.name,
      data = { { "qiao_jianshu_top", top }, { "qiao_jianshu_bottom", bottom } },
      extra_data = { min = 1, max = 1 },
      cancelable = false,
    })
    if #chosen ~= 1 then
      return
    end
    Markers.put(p, source, skill.name, { chosen[1] }, true)
    local d = M.slot(p, general)
    if d == nil then
      return
    end
    local list = table.filter(room:getOtherPlayers(p), function(to)
      return M.same(p, to)
    end)
    local ally = M.choose(p, list, skill.name, "#qiao_jianshu-ally", true)
    if not ally then
      return
    end
    local pairs = S.pairs(room, p, ally, general)
    local choice = #pairs > 0
      and room:askToChoice(
        ally,
        { choices = { "qiao_jianshu_exchange", "qiao_jianshu_change" }, skill_name = skill.name }
      )
    if choice == "qiao_jianshu_exchange" then
      S.exchange(room, ally, pairs, skill.name)
    else
      Change.change(room, p, d, { skill_name = skill.name })
    end
  end,
})
Fk:addPoxiMethod {
  name = "qiao_jianshu",
  card_filter = function(to_select, selected)
    return #selected == 0 or table.contains(selected, to_select)
  end,
  feasible = function(selected) return #selected == 1 end,
  prompt = function() return "#qiao_jianshu-choose" end,
  default_choice = function(data)
    for _, row in ipairs(data) do
      if row[2] and row[2][1] then return { row[2][1] } end
    end
    return {}
  end,
}
Fk:loadTranslationTable {
  [pile] = "疏",
  qiao_jianshu_top = "置于牌堆顶的牌",
  qiao_jianshu_bottom = "置于牌堆底的牌",
  ["#qiao_jianshu-choose"] = "谏疏：从牌堆顶/底的卜算结果中选择一张置于武将牌上",
  qiao_jianshu_exchange = "用一个武将交换黄权",
  qiao_jianshu_change = "令其变更黄权",
}

return skill
