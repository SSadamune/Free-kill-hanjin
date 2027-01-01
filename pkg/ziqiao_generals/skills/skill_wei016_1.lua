local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
-- WEI016 乐进 · 骁果
--
-- 其他角色的准备阶段，你可以弃置任意张基本牌；然后其弃置装备区等量的牌
-- （不足全弃，无牌不弃）。若你以此法弃置的基本牌多于装备牌，则你对其造成
-- 1点伤害；否则你摸一张牌。弃置基本牌是发动消耗，“任意张”须实际弃置
-- 至少一张，不能零弃牌发动。比较使用实际弃置的基本牌数与目标实际弃置的
-- 装备牌数。
--
-- 发动确认并入这一次弃牌请求，不再另发 askToSkillInvoke：取消请求即不发动；
-- 请求返回空（没有合法成本）也不发动。被禁止弃置的基本牌不能支付消耗，也
-- 不计入可选张数。手牌内容只影响可选牌和确认，不影响是否收到询问。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei016_1",
}
skill.ziqiaoImplemented = true

local BASIC_PATTERN = ".|.|.|hand|.|basic"
local EQUIP_PATTERN = ".|.|.|equip"

local basicPayment = {skill_name = skill.name, pattern = BASIC_PATTERN}
local equipPayment = {skill_name = skill.name, include_equip = true, pattern = EQUIP_PATTERN}

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target ~= player and data.phase == Player.Start
      and player:hasSkill(skill.name) and target:isAlive()
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local basic = Discard.discardableCards(player, basicPayment)
    local cards = room:askToDiscard(player, {
      min_num = 1,
      max_num = math.max(1, #basic),
      include_equip = false,
      pattern = BASIC_PATTERN,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei016_1-discard::" .. target.id,
      cancelable = true,
      skip = true,
    })
    if not Discard.canPay(player, cards, basicPayment) then return false end
    event:setCostData(self, { cards = cards, to = target })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self)
    local basics = cost.cards
    local to = cost.to
    if to == nil or to.dead or not Discard.canPay(player, basics, basicPayment) then return end
    local paid = Discard.discardAndCount(player, basics, skill.name)
    if to.dead then return end

    local equipIds = table.filter(to:getCardIds(Player.Equip), function(id) return not to:prohibitDiscard(id) end)
    local discarded = 0
    local need = math.min(paid, #equipIds)
    if need > 0 then
      if need < #equipIds then
        equipIds = room:askToDiscard(to, {
          min_num = need,
          max_num = need,
          actual_only = true,
          discard_mode = "effect",
          include_equip = true,
          pattern = EQUIP_PATTERN,
          skill_name = skill.name,
          prompt = "#ziqiao__skill_wei016_1-equip:::" .. need,
          cancelable = false,
          skip = true,
        })
      end
      discarded = Discard.discardForCost(to, equipIds, equipPayment)
    end

    if player.dead then return end
    if paid > discarded then
      if to.dead then return end
      room:damage {
        from = player,
        to = to,
        damage = 1,
        skillName = skill.name,
      }
    else
      player:drawCards(1, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei016_1-discard"] =
    "骁果：弃置至少一张基本牌发动，令 %dest 弃置等量装备牌；若你弃置的基本牌多于其装备牌，你对其造成1点伤害，否则你摸一张牌",
  ["#ziqiao__skill_wei016_1-equip"] = "骁果：弃置装备区 %arg 张牌",
}

return skill
