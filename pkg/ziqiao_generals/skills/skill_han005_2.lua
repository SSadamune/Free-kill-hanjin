-- HAN005 何进 · 构难
--
-- 规则基线：docs/rules/standard-generals.md 汉区 HAN005、rulebook/events/death.md、
-- rulebook/events/damage.md。锁定技：你死亡后，来源本局因普通【杀】造成或
-- 受到伤害时，此伤害+1。
--
-- 来源在死亡结算中按公共死亡数据确定；无来源则不建立印记，来源已死也照常
-- 记录（死亡通则下不再结算，但本局印记保留）。印记不随何进失技、暗置、移将
-- 或死亡清标记而消失，因此使用房间级监听器与 "-noclear" 常驻标记。
--
-- 普通【杀】按牌名识别：只认正式普通杀牌名，排除火/雷/冰杀；不以普通伤害
-- 属性代替牌名判断。造成与受到两个方向都监听。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_han005_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local NORMAL_SLASH = "ziqiao__slash"
local MARK = "@@ziqiao_skill_han005_2_source-noclear"
local DELAY_SKILL_NAME = "#ziqiao_skill_han005_2_delay"

local delay_skill

--- 安装/复用房间级普通杀加伤监听器；保留到整局结束。
---@param room Room
local function ensureDelaySkill(room)
  if room == nil then return end
  if delay_skill == nil then delay_skill = Fk.skills[DELAY_SKILL_NAME] end
  if delay_skill == nil then
    local skel = fk.CreateSkill { name = DELAY_SKILL_NAME }
    -- 两个时机的事件目标分别是伤害来源、受到伤害的角色。每个时机只检查
    -- 该角色一次，同一角色兼具两种身份时两项加伤均执行。
    for _, timing in ipairs({ fk.DamageCaused, fk.DamageInflicted }) do
      skel:addEffect(timing, {
        global = true,
        can_refresh = function(self, event, target, player, data)
          return target == player and player:getMark(MARK) > 0
            and data.damage > 0 and data.card ~= nil and data.card.name == NORMAL_SLASH
        end,
        on_refresh = function(self, event, target, player, data)
          data:changeDamage(1)
        end,
      })
    end
    delay_skill = skel:createSkill()
    -- 房间按名查找每个效果。只登记本骨架，避免把延时监听器装入后续所有房间。
    for _, effect in ipairs(skel.effects) do Fk.skills[effect.name] = effect end
  end
  if not room:hasSkill(DELAY_SKILL_NAME) then
    room:addSkill(delay_skill)
  end
end

skill:addEffect(fk.Death, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player
      and player:hasSkill(skill.name, false, true)
      and data.killer ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    -- 死亡翻牌后确认何进拥有〖构难〗，埋葬清理技能后不再反查。
    data.ziqiao_gounan_source = data.killer
  end,
})

skill:addEffect(fk.Deathed, {
  global = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data.ziqiao_gounan_source ~= nil
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    ensureDelaySkill(room)
    room:setPlayerMark(data.ziqiao_gounan_source, MARK, 1)
  end,
})

skill:addAcquireEffect(function(self, player)
  ensureDelaySkill(player.room)
end)

Fk:loadTranslationTable {
  ["ziqiao__skill_han005_2"] = "构难",
  [MARK] = "构难",
  [":ziqiao__skill_han005_2"] = "锁定技，你死亡后，来源本局因普通【杀】造成或受到伤害时，此伤害+1。",
}

return skill
