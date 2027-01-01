local H = require "packages.hegemony.util"
local Yindan = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.yindan"
local Extra = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_qun240_2" }

local function options(room, use)
  return {
    skill_name = skill.name, prompt = "#ziqiao-chigui",
    -- 饮丹已替换【以逸待劳】的同势力限制。追加目标不参与起初的两两不同检查。
    target_condition = Yindan.isUse(use) and {} or nil,
    eligible = function(to)
      return table.find(room.players, function(dead)
        return dead.dead and H.compareKingdomWith(dead, to)
      end) ~= nil
    end,
  }
end

skill:addEffect(fk.AfterCardTargetDeclared, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) or player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0
      or not Extra.isRoleTargetUse(data) then return false end
    local opts = options(player.room, data)
    return table.find(Extra.candidates(player.room, data, opts), opts.eligible) ~= nil
  end,
  on_cost = function(self, event, target, player, data)
    local choice = Extra.chooseTarget(player.room, data, options(player.room, data))
    if not choice then return false end
    event:setCostData(self, { tos = { choice.main }, choice = choice })
    return true
  end,
  on_use = function(self, event, target, player, data)
    Extra.applyTarget(player.room, data, event:getCostData(self).choice, options(player.room, data))
  end,
})

Fk:loadTranslationTable { ["#ziqiao-chigui"] = "敕鬼：你可以追加一个所属势力有角色已死亡的目标" }
return skill
