local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local FaqRules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faq_core_rules"
local H = require "packages.hegemony.util"

-- 模式级升变规则。由统领规则在所有包加载完成后挂到实际 Skill 对象上，
-- 避免和其他会话同时修改 mode.lua 的 rule 字段；房间建立时已有的模式技会一并加载。
local skill = fk.CreateSkill {
  name = A.RULE_SKILL,
}

skill:addEffect(fk.GameStart, {
  can_refresh = function(self, event, target, player)
    return player.seat == 1
  end,
  on_refresh = function(self, event, target, player)
    A.reset(player.room)
  end,
})

-- 四人及以下局首亮不获得先驱标记：高优先级早于上游 heg_rule 置位
-- `_vanguard_gained`，保留 `TheFirstToShowRewarded` 记录且不影响技能主动授先驱。
skill:addEffect(fk.GeneralRevealed, {
  priority = 1001,
  can_trigger = function(self, event, target, player)
    local room = player.room
    return target == player and not FaqRules.allows_first_show_vanguard(room)
      and room:getTag("TheFirstToShowRewarded") == player.id
      and player:getMark("_vanguard_gained") == 0
  end,
  on_trigger = function(self, event, target, player)
    player.room:setPlayerMark(player, "_vanguard_gained", 1)
  end,
})

-- 普通双亮奖励实际发放时记录历史资格。priority 高于上游 consume 逻辑，
-- 先读取 pending 快照；不改 event.data。
skill:addEffect(fk.GeneralRevealed, {
  priority = 1000,
  can_trigger = function(self, event, target, player)
    return target == player and player.general ~= "anjiang" and player.deputyGeneral ~= "anjiang"
      and player.deputyGeneral ~= ""
      and (player:getMark("HalfMaxHpLeft") > 0 or player:getMark("CompanionEffect") > 0)
  end,
  on_trigger = function(self, event, target, player)
    local room = player.room
    local fish = player:getMark("HalfMaxHpLeft")
    if fish > 0 then
      room:setPlayerMark(player, A.YINYANG_MARK, 1)
      if fish > 1 then
        room:setPlayerMark(player, "HalfMaxHpLeft", 0)
        H.addHegMark(player, "yinyangfish", fish)
      end
    end
    if player:getMark("CompanionEffect") > 0 then
      player.room:setPlayerMark(player, A.COMPANION_MARK, 1)
    end
  end,
})
skill:addEffect(fk.TurnEnd, {
  priority = -100,
  can_trigger = function(self, event, target, player)
    return target == player
  end,
  on_trigger = function(self, event, target, player)
    A.on_turn_end(player.room, player)
  end,
})

-- 野心家效忠与明置武将牌共用 TurnStart 的同一询问，避免准备阶段
-- 单独弹出效忠选项而暴露暗将身份。入口见 A.on_turn_start。

-- 10 人局第 5 人起超员转野：先于 ensure_wild_role（priority 1000）与身份同步
-- （priority 0）修正 kingdom，使随后的 ensure_wild_role 顺带把私有 role 归一为 wild。
skill:addEffect(fk.GeneralShown, {
  priority = 1100,
  can_trigger = function(self, event, target, player, data)
    return target == player and target.kingdom ~= "wild" and target.kingdom ~= "unknown"
  end,
  on_trigger = function(self, event, target, player, data)
    FaqRules.enforce_reveal_overflow(player.room, player)
  end,
})

-- 溢出转野：引擎在触发 GeneralShown 前已把 kingdom 设为 wild，但溢出角色的
-- 私有 role 仍是初始常规势力。在明置身份同步前归一，避免普通超员者建国。
skill:addEffect(fk.GeneralShown, {
  priority = 1000,
  can_trigger = function(self, event, target, player, data)
    return target == player and target.kingdom == "wild"
  end,
  on_trigger = function(self, event, target, player, data)
    A.ensure_wild_role(player)
  end,
})

skill:addEffect(fk.GeneralShown, {
  priority = 0,
  can_trigger = function(self, event, target, player) return target == player end,
  on_trigger = function(self, event, target, player, data)
    return A.on_general_shown(player.room, player, data)
  end,
})

-- 死亡继位先于胜负判定，未继位的转野延至奖惩之后。
skill:addEffect(fk.BeforeGameOverJudge, {
  priority = 100,
  can_trigger = function(self, event, target, player, data)
    return target == player
  end,
  on_trigger = function(self, event, target, player, data)
    A.on_before_game_over(player.room, player, data)
  end,
})

-- 埋葬时的死亡奖惩完成后、Deathed 前处理转野及先主引出的逐人选择。
skill:addEffect(fk.BuryVictim, {
  priority = -1,
  can_trigger = function(self, event, target, player, data) return target == player and data.ziqiaoLordConversion ~= nil end,
  on_trigger = function(self, event, target, player, data)
    local plan = data.ziqiaoLordConversion
    data.ziqiaoLordConversion = nil
    A.convert_to_wild(player.room, player, plan.kingdom, plan.country, plan.keepShu)
    local killer = data.killer
    if plan.country and killer and killer:hasShownSkill("ziqiao__skill_em_am_wei002_jin009_1")
      and not table.find(player.room:getPresentPlayers(), function(p) return p.kingdom == plan.kingdom end) then
      -- 仅在保蜀等选择全部结束后记录灭国，奖励由〖嘉平〗在死亡后统一发放。
      data.ziqiao_fenshi_extinct = true
    end
    local pending = (player.room:getTag("ziqiao_pending_lord_conversion") or 1) - 1
    player.room:setTag("ziqiao_pending_lord_conversion", pending > 0 and pending or nil)
    if pending == 0 and player.rest <= 0 and not player.room:getTag("SkipGameRule") then
      local winner = player.room:getGameMode():getWinner(player)
      if winner ~= "" then player.room:gameOver(winner) end
    end
  end,
})

-- 汉晋自己接管胜负判定；高优先级先于标准规则和上游君主特例执行，避免
-- 上游在胜利时按 heg_* 国号询问野心家建国。无胜利者时交回标准流程。
skill:addEffect(fk.GameOverJudge, {
  priority = 1000,
  can_trigger = function(self, event, target, player, data)
    return target == player and player.rest <= 0
  end,
  on_trigger = function(self, event, target, player, data)
    local room = player.room
    if room:getTag("SkipGameRule") then return false end
    -- 死者已在阵亡日志前声明势力。普通角色在这里翻牌，君主已在继位前翻牌。
    if player.general == "anjiang" then player:revealGeneral(false) end
    if player.deputyGeneral == "anjiang" then player:revealGeneral(true) end
    local winner = room:getGameMode():getWinner(player)
    if winner ~= "" then
      room:gameOver(winner)
      return true
    end
  end,
})

Fk:loadTranslationTable {
  [A.RULE_SKILL] = "汉晋升变规则",
  [A.ASCEND_ACCEPT] = "君主升变",
  [A.ASCEND_KINGDOM] = "升变为%arg的君主",
  ["ziqiao_turn_reveal"] = "明置%arg",
  ["ziqiao_turn_reveal_deputy"] = "明置%arg",
  ["#ZiqiaoTurnRevealAlso"] = "是否要同时明置另一个武将牌？",
  ["ziqiao_turn_reveal_also_main"] = "同时明置主将",
  ["ziqiao_turn_reveal_also_deputy"] = "同时明置副将",
  [A.WILD_ASCEND] = "效忠并加入%arg",
  ["#ZiqiaoSecondLordSuccession"] = "君主死亡：你的主将可继位为君主，是否升变？",
  ["#ZiqiaoWildAllegiance"] = "野心家效忠：你的主将可升变为效忠版，是否升变？",
  ["#ZiqiaoAscension"] = "%from 将主将 %arg 升变为 %arg2，势力改为 %arg3",
  ["#ZiqiaoLordDeathWild"] = "%from 因君主死亡改为野心家（原势力 %arg）",
}

return skill
