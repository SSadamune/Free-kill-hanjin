local H = require "packages.hegemony.util"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_ys005_1" }
local general = "ziqiao_heg__ys005"
local pending = setmetatable({}, { __mode = "k" })

-- 在双亮成立的当下记录。主将最后明置和副将最后明置均可，不能等到
-- 明置后时机才检查明暗状态，也不能在导致明置的牌或伤害结算中提前换将。
skill:addEffect(fk.GeneralShown, {
  can_refresh = function(self, event, target, player)
    -- 上游为移除暗将而执行的翻牌不生成明置后时机。
    if player ~= target or pending[player] or not player:hasShownSkill(skill.name) then return false end
    local current = player.room.logic:getCurrentEvent()
    return not (current and current.event == H.GameEvent.RemoveGeneral)
      and (player.general == general or player.deputyGeneral == general)
      and Exchange.isRevealed(player, false) and Exchange.isRevealed(player, true)
  end,
  on_refresh = function(self, event, target, player, data)
    pending[player] = data
  end,
})

skill:addEffect(fk.GeneralRevealed, {
  is_delay_effect = true,
  can_refresh = function(self, event, target, player, data)
    -- 单亮沿用原数据，双亮合并为一条，升变另发只含新主将的事件。
    local shown = pending[player]
    return player == target and shown ~= nil and (shown == data
      or (data.m ~= nil and data.d ~= nil) or (shown.ziqiaoAscension and data.m == shown.m))
  end,
  on_refresh = function(self, event, target, player)
    pending[player] = nil
    event:setSkillData(self, "fujiao", true)
  end,
  can_trigger = function(self, event, target, player)
    return player == target and event:getSkillData(self, "fujiao") and Present.isPresent(player)
      and (Exchange.actualGeneral(player, true) == general or Exchange.actualGeneral(player, false) == general)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    -- 结算前可被暗置或与另一位置交换，只变更这张管宁。
    local deputy = Exchange.actualGeneral(player, true) == general
    if deputy or Exchange.actualGeneral(player, false) == general then
      Change.change(player.room, player, deputy, { skill_name = skill.name, require_general_card = true })
    end
  end,
})

return skill
