-- WEI068 毌丘俭 · 鸿举
-- 限定技，你使用【杀】可以多指定任意个目标（无距离限制）并选择结算顺序，
-- 此【杀】被目标抵消后，你可以令其本回合移出游戏。
local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei068_2",
  tags = { Skill.Limited },
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.AfterCardTargetDeclared, {
  anim_type = "big",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
      and player:usedSkillTimes(skill.name, Player.HistoryGame) == 0
      and data ~= nil and data.card ~= nil and data.card.trueName == "slash"
      and #(data.tos or {}) > 0
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei068_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local extras = table.filter(room:getPresentPlayers(), function(p)
      return not table.contains(data.tos or {}, p)
        and ExtraTargets.targetLegal(room, data, p, { bypass_distance = true })
    end)
    if #extras > 0 then
      local added = room:askToChoosePlayers(player, {
        min_num = 1,
        max_num = #extras,
        targets = extras,
        skill_name = skill.name,
        cancelable = true,
        prompt = "#ziqiao__skill_wei068_2-extra",
      })
      for _, t in ipairs(added or {}) do
        if SP.present(t) and not table.contains(data.tos or {}, t)
          and ExtraTargets.targetLegal(room, data, t, { bypass_distance = true }) then
          data:addTarget(t)
        end
      end
    end

    data.extra_data = data.extra_data or {}
    data.extra_data.ziqiao_hongju_user = player.id

    -- 当目标数不少于 2 时，逐一决定结算顺序，交由 sp_rules 在 BeforeCardUseEffect 应用。
    local pool = table.simpleClone(data.tos or {})
    if #pool >= 2 then
      local orderIds = {}
      local idx = 1
      while #pool > 1 do
        local picked = room:askToChoosePlayers(player, {
          min_num = 1,
          max_num = 1,
          targets = pool,
          skill_name = skill.name,
          cancelable = false,
          prompt = "#ziqiao__skill_wei068_2-order:::" .. idx,
        })
        local chosen = (picked and picked[1]) or pool[1]
        table.insert(orderIds, chosen.id)
        table.removeOne(pool, chosen)
        idx = idx + 1
      end
      if #pool == 1 then
        table.insert(orderIds, pool[1].id)
      end
      data.extra_data.ziqiao_hongju_order = orderIds
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei068_2-invoke"] = "鸿举：是否发动限定技，可追加任意目标并自选结算顺序，且抵消者可被移出游戏？",
  ["#ziqiao__skill_wei068_2-extra"] = "鸿举：选择任意名额外目标（无距离限制，取消则不追加）",
  ["#ziqiao__skill_wei068_2-order"] = "鸿举：请选择第 %arg 个结算此【杀】的目标",
  ["#ziqiao__skill_wei068_2-remove"] = "鸿举：是否令抵消此【杀】的 %src 本回合移出游戏？",
}

return skill
