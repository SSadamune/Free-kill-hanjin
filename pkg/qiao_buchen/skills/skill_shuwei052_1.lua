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
    local cards = room:getNCards(3)
    if #cards == 0 then
      return
    end
    room:askToGuanxing(p, { cards = cards, skill_name = skill.name })
    local remaining = table.filter(cards, function(id)
      return room:getCardArea(id) == Card.DrawPile
    end)
    if #remaining == 0 then
      return
    end
    local chosen = room:askToChooseCard(
      p,
      { target = p, flag = { card_data = { { "qiao_jianshu_cards", remaining } } }, skill_name = skill.name, prompt = "#qiao_jianshu-store:::" .. skill.name }
    )
    Markers.put(p, source, skill.name, { chosen }, true)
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
Fk:loadTranslationTable {
  [pile] = "疏",
  qiao_jianshu_cards = "卜算的牌",
  qiao_jianshu_exchange = "用一个武将交换黄权",
  qiao_jianshu_change = "令其变更黄权",
}

return skill
