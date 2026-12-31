-- JIN007 王元姬 · 恤下
--
-- 规则基线：docs/rules/generals/jin007-wangyuanji.md。
-- 每回合限一次：实际明置武将牌数少于王元姬的其他角色受到伤害后，王元姬可以
-- 交给其两张自己的牌，然后摸两张。两张牌是发动消耗，不能以零张或一张代替；
-- 比较读取真实明置武将牌数，不按技能数、体力、势力，也不把士兵牌算作武将牌。
-- 暗置王元姬自身的明置数为 0，不能靠“发动时会明置”提前取得优势。
local E = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin007_2",
}

--- 当前可交付的两张自己的牌（手牌或装备）。
---@param player ServerPlayer
---@return integer[]
local function ownCards(player)
  return player:getCardIds("he")
end

skill:addEffect(fk.Damaged, {
  anim_type = "support",
  global = true,
  can_trigger = function(self, event, target, player, data)
    if target == player or target == nil or target.dead or player.dead then return false end
    if not player:hasSkill(skill.name) then return false end
    if player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then return false end
    if #ownCards(player) < 2 then return false end
    return E.revealedGeneralNum(target) < E.revealedGeneralNum(player)
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    -- 条件按发动前的实际明置状态判断；暗置来源的明置不能反过来令条件成立。
    if E.revealedGeneralNum(target) >= E.revealedGeneralNum(player) then
      return false
    end
    -- “交给”不是弃置，不能用弃置接口过滤禁弃牌。
    local cards = room:askToCards(player, {
      min_num = 2,
      max_num = 2,
      include_equip = true,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin007_2-give::" .. target.id,
      cancelable = true,
    })
    if not cards or #cards ~= 2 or cards[1] == cards[2] then return false end
    local legal = ownCards(player)
    for _, id in ipairs(cards) do
      if not table.contains(legal, id) then return false end
    end
    event:setCostData(self, { cards = cards })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cards = (event:getCostData(self) or {}).cards or {}
    local legal = ownCards(player)
    local give = {}
    for _, id in ipairs(cards) do
      if table.contains(legal, id) then table.insert(give, id) end
    end
    -- 费用支付后按当时的实际明置数再次复核，避免支付期间状态变化。
    if target.dead or E.revealedGeneralNum(target) >= E.revealedGeneralNum(player) then
      return
    end
    if #give ~= 2 then return end
    -- 先真实交给其两张牌，再摸两张；不是同时执行。
    room:moveCardTo(give, Card.PlayerHand, target, fk.ReasonGive,
      skill.name, nil, false, player)
    if not player.dead then
      player:drawCards(2, skill.name)
    end
  end,
})

skill.ziqiaoImplemented = true

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin007_2-invoke"] = "恤下：你可以交给 %dest 两张牌，然后摸两张牌",
  ["#ziqiao__skill_jin007_2-give"] = "恤下：选择交给 %dest 的两张牌",
}

return skill
