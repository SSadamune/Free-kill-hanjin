-- QUN209 木鹿大王 · 驭兽
-- 每回合限一次，当你使用牌指定多个目标后，你可以令此牌无效，
-- 然后视为对目标角色使用【南蛮入侵】。
local CardUseTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun209_1",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.TargetSpecified, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) or not SP.present(player) then
      return false
    end
    if not data.firstTarget or not data.use or #(data.use.tos or {}) <= 1 then
      return false
    end
    return player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun209_1-invoke:::" .. data.card:toLogString(),
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    data.use.nullifiedTargets = table.simpleClone(room.players)
    if not SP.present(player) then return end
    local savage = Fk:cloneCard("ziqiao__savage_assault")
    savage.skillName = skill.name
    if player:prohibitUse(savage) then return end
    local tos = {}
    for _, to in ipairs(data.use.tos or {}) do
      -- 跳过木鹿大王本人等无法成为【南蛮入侵】目标的原目标。
      if to ~= player and SP.present(to) and not player:isProhibited(to, savage) then
        table.insertIfNeed(tos, to)
      end
    end
    if #tos == 0 then return end
    CardUseTargets.useVirtualCard(room, player, "ziqiao__savage_assault", nil, tos, skill.name, true, nil,
      CardUseTargets.explicit({ other_roles = true }, {
        names = { "ziqiao__savage_assault" },
        min_targets = #tos,
        max_targets = #tos,
      }))
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun209_1-invoke"] = "驭兽：你可以令 %arg 无效，改为对目标角色视为使用【南蛮入侵】",
}

return skill
