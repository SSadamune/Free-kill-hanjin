-- 晋应变批次：已建立用牌属性的房间级结算。
--
-- 乘流在 PreCardUse 给本次伤害牌写入 use.extra_data.ziqiao_damage_type；本次使用
-- 中途即使王濬失去乘流或死亡，已经建立的“此牌造成雷电伤害”仍应生效。因此
-- 雷伤改写不能依赖技能持有者当前是否仍有乘流，而由本房间规则只按本次 use 标记
-- 执行。规则由乘流在赋条目时按需加入房间；模式也可在开局统一 addSkill，二者
-- 都以房间是否已有同名技能去重。
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"

local skill = fk.CreateSkill {
  name = "ziqiao__jin_adaptation_rule",
  tags = { Skill.Compulsory },
}

skill:addEffect(fk.PreDamage, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return J.useDamageType(player.room, data) ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    data.damageType = J.useDamageType(player.room, data) or data.damageType
  end,
})

local MARK = "ziqiao_skill_jin015_1"
skill:addEffect(fk.CardUseFinished, {
  global = true,
  can_trigger = function(self, event, target, player, data)
    return target == player
      and data.card ~= nil and data.card.trueName == "slash"
      and (data.extra_data or {})[MARK] == true
      and J.dealtDamage(data)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data.extra_data[MARK] = nil
    local room = player.room
    local receiver = room.current
    if receiver == nil or receiver.dead then return end

    -- “获得此杀并摸一张牌”要求取得对应材料或国战标记后才摸牌。
    local obtained, ids = MarkCards.obtain(room, receiver, data.card, {
      proposer = player, skillName = "ziqiao__skill_jin015_1",
    })
    if not obtained or receiver.dead then return end
    for _, id in ipairs(ids) do
      if room:getCardOwner(id) ~= receiver then return end
    end
    receiver:drawCards(1, "ziqiao__skill_jin015_1")
  end,
})

-- 显示名由 skill_source_labels.lua 的 DISPLAY_NAME_SOURCES 统一映射至〖前驱〗
-- （本骨架中唯一进入触发询问与战报的 CardUseFinished 效果专属于石苞〖前驱〗；
-- 王濬〖乘流〗的 PreDamage 为纯 on_refresh，不产生技能提示或战报）。
return skill
