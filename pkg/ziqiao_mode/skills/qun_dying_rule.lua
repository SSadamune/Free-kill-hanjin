-- 群势力标准包：濒死入口的房间级规则（QUN001 济世 / QUN007 完杀）。
--
-- 由模式在 logic:start 时以 `room:addSkill("ziqiao__qun_dying_rule")` 接入；
-- 不设 global 触发，避免进入非汉晋房间。本技能是独立的房间来源：
--   * 完杀的用桃禁止在此注册，不依赖贾诩的完杀技能本体在濒死中是否仍存在；
--   * EnterDying/AfterDying 的序号、清理走 refresh，不进入同时机技能发动选择，
--     避免干扰不屈等原有濒死触发；
--   * AfterDying 的 refresh 先取走本次救援记录并弹栈，再把记录挂到事件 data；
--     只有存在该记录的濒死才进入实际交换触发。
local Q = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.qun_dying"

local skill = fk.CreateSkill {
  name = Q.RULE_SKILL,
  tags = { Skill.Compulsory },
}

-- 每个生效的完杀都允许发动者救人和濒死者自救，来源身份在触发时确定。
skill:addEffect("prohibit", {
  is_prohibited = function(self, from, to, card)
    if from == nil or to == nil or card == nil then return false end
    if card.trueName ~= "peach" then return false end
    if from == to then return false end
    local owners = to:getMark(Q.WANSHA_MARK)
    if owners == 1 then
      -- 旧版濒死记录只有开关，当时仅当前回合角色可以发动完杀。
      return from ~= Fk:currentRoom().current
    end
    return type(owners) == "table" and table.find(owners, function(id) return id ~= from.id end) ~= nil
  end,
})

-- refresh：只维护事实序号，不参与技能发动选择。
skill:addEffect(fk.EnterDying, {
  can_refresh = function(self, event, target, player, data)
    return target == player and not target.dead
  end,
  on_refresh = function(self, event, target, player, data)
    -- 同一人再次濒死时，内层结束后恢复外层仍生效的限制。
    data.ziqiao_previous_wansha = target:getMark(Q.WANSHA_MARK)
    Q.beginDying(player.room, target)
  end,
})

-- refresh：清理完杀标记，取走救援记录并弹栈；记录暂存到本次事件 data。
skill:addEffect(fk.AfterDying, {
  can_refresh = function(self, event, target, player, data)
    return target == player
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    room:setPlayerMark(target, Q.WANSHA_MARK, data.ziqiao_previous_wansha or 0)
    Q.finishDying(room, target, data)
  end,
})

-- 仅当 refresh 留下了本次济世救援记录时才实际交换；无记录不进入触发池。
skill:addEffect(fk.AfterDying, {
  priority = -1,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.ziqiao_jishi_exchange ~= nil
  end,
  on_trigger = function(self, event, target, player, data)
    Q.exchangeRescue(player.room, target, data.ziqiao_jishi_exchange)
  end,
})

return skill
