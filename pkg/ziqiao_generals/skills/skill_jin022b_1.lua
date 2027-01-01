-- JIN022B 牵弘 · 烈戎
-- 出牌阶段限一次（不是阶段开始）：失去1点体力，按此时已损体力选择
-- “本回合攻击范围至多+X”，然后视为使用火【杀】并附加〈助战→伤害+1〉。
local U = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_jin"
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin022b_1",
}
skill.ziqiaoImplemented = true

skill:addEffect("active", {
  prompt = "#ziqiao__skill_jin022b_1-prompt",
  target_num = 0,
  card_num = 0,
  max_phase_use_time = 1,
  can_use = function(self, player)
    return player.hp > 0 and not player.dead
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    if player == nil or player.dead or player.hp <= 0 then return end

    room:loseHp(player, 1, skill.name)
    if player.dead then return end

    local lost = math.max(0, player.maxHp - player.hp)
    if lost > 0 then
      local add = 1
      if lost > 1 then
        -- Reuse the number control while keeping the minimum on timeout.
        local _, reply = room:askToUseActiveSkill(player, {
          skill_name = "spin_skill",
          prompt = "#ziqiao__skill_jin022b_1-range:::" .. lost,
          cancelable = false,
          extra_data = { min = 1, max = lost, skillName = skill.name },
        })
        local selected = reply and math.tointeger(reply.interaction)
        if selected and selected >= 1 and selected <= lost then add = selected end
      end
      room:addPlayerMark(player, U.RANGE, add)
    end

    local use = C.selectVirtualCard(room, player, {
      name = "ziqiao__fire__slash",
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin022b_1-use",
      cancelable = false,
    })
    if use == nil then return end
    A.addEntry(use, {
      id = "ziqiao__skill_jin022b_1_support",
      condition = "zhuzhan",
      effect = "damage",
    })
    C.useCard(room, player, use, C.default())
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_jin022b_1"] = "烈戎",
  ["#ziqiao__skill_jin022b_1-prompt"] = "烈戎：失去1点体力，按结算时已损失的体力增加攻击范围，视为使用火【杀】",
  ["#ziqiao__skill_jin022b_1-range"] = "烈戎：选择本回合攻击范围的增加量，至多 %arg",
  ["#ziqiao__skill_jin022b_1-use"] = "烈戎：视为使用火【杀】",
}

return skill
