-- 阵/势包公共回合历史：记录本回合明置的武将牌。
-- 由模式在 logic:start 安装；不依赖任何武将是否持有或已明置。
local H = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_history"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"

local skill = fk.CreateSkill {
  name = "ziqiao__zhen_shi_history_rule",
}

skill:addEffect(fk.GeneralRevealed, {
  can_refresh = function(self, event, target, player, data)
    return target ~= nil and target == player and data ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    H.record(player.room, data)
  end,
})

-- 每个真实回合开始清空，修体只数本回合记录；避免依赖事件上下文 turn id，
-- 非 Turn 夹具也不会读到上回合残留。
skill:addEffect(fk.AfterCardUseDeclared, {
  global = true,
  can_refresh = function(self, event, target, player)
    return target ~= nil and target == player
  end,
  on_refresh = function(self, event, target, player)
    H.recordCard(player.room, player, "use")
  end,
})

skill:addEffect(fk.CardResponding, {
  global = true,
  can_refresh = function(self, event, target, player)
    return target ~= nil and target == player
  end,
  on_refresh = function(self, event, target, player, data)
    H.recordCard(player.room, player, "play")
    -- 引擎会归集每个牌效果的响应牌，但只自动填写以「使用」作出的响应。
    local effect = data.responseToEvent
    if effect and effect.use and Modes.inRoom(player.room) then
      effect.cardsResponded = effect.cardsResponded or {}
      table.insertIfNeed(effect.cardsResponded, data.card)
    end
  end,
})

skill:addEffect(fk.TurnStart, {
  can_refresh = function(self, event, target, player)
    return target ~= nil and target == player
  end,
  on_refresh = function(self, event, target, player)
    H.clear(player.room)
  end,
})

skill:addEffect(fk.AfterDrawNCards, {
  global = true,
  late_refresh = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and player.phase == Player.Draw and data and type(data.n) == "number"
  end,
  on_refresh = function(self, event, target, player, data)
    DrawCount.finish(player, data)
  end,
})

return skill
