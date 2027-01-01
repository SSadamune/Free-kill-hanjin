-- HAN070 桥瑁 · 盼义
-- 限定技，出牌阶段，你可以视为使用【敕令】、【勠力同心】、【联军盛宴】中的任意张牌，
-- 因此被指定至少两次的角色可以视为使用【杀】。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han070_1",
  tags = { Skill.Limited },
}
skill.ziqiaoImplemented = true

local function imperialTargets(room, player)
  local card = Fk:cloneCard("ziqiao__imperial_order")
  card.skillName = skill.name
  if player:prohibitUse(card) then return {} end
  return table.filter(room:getPresentPlayers(), function(p)
    return p.kingdom == "unknown" and not player:isProhibited(p, card)
  end)
end

local function representativeTargets(room, player, cardName)
  local card = Fk:cloneCard(cardName)
  card.skillName = skill.name
  if player:prohibitUse(card) then return {} end
  return table.filter(room:getPresentPlayers(), function(p)
    return not player:isProhibited(p, card)
      and card.skill:targetFilter(player, p, {}, {}, card) == true
  end)
end

local function canUseOrder(room, player)
  return #imperialTargets(room, player) > 0
end

local function canUseFight(room, player)
  return #representativeTargets(room, player, "ziqiao__fight_together") > 0
end

local function canUseFeast(room, player)
  return #representativeTargets(room, player, "ziqiao__alliance_feast") > 0
end

skill:addEffect("active", {
  anim_type = "big",
  prompt = "#ziqiao__skill_han070_1-prompt",
  card_num = 0,
  target_num = 0,
  can_use = function(self, player)
    if player:usedSkillTimes(skill.name, Player.HistoryGame) > 0 then return false end
    local room = Fk:currentRoom()
    if not room then return false end
    return canUseOrder(room, player) or canUseFight(room, player) or canUseFeast(room, player)
  end,
  card_filter = Util.FalseFunc,
  target_filter = Util.FalseFunc,
  on_use = function(self, room, effect)
    local player = effect.from
    if not SP.present(player) then return end

    local counts = {}
    local usedCount = 0

    -- 1. 【敕令】
    if SP.present(player) then
      local tos = imperialTargets(room, player)
      if #tos > 0 then
        local laterAvailable = canUseFight(room, player) or canUseFeast(room, player)
        local doUse = not laterAvailable
        if not doUse then
          doUse = room:askToSkillInvoke(player, {
            skill_name = skill.name,
            prompt = "#ziqiao__skill_han070_1-imperial",
          })
        end
        if doUse then
          room:sortByAction(tos)
          local card = Fk:cloneCard("ziqiao__imperial_order")
          card.skillName = skill.name
          usedCount = usedCount + 1
          room:useCard {
            from = player,
            tos = tos,
            card = card,
            extra_data = { ziqiao_panyi_counts = counts },
          }
        end
      end
    end

    -- 2. 【勠力同心】
    if SP.present(player) then
      local reps = representativeTargets(room, player, "ziqiao__fight_together")
      if #reps > 0 then
        local canSkip = usedCount > 0 or canUseFeast(room, player)
        local chosen = room:askToChoosePlayers(player, {
          min_num = 1,
          max_num = 1,
          targets = reps,
          skill_name = skill.name,
          cancelable = canSkip,
          prompt = "#ziqiao__skill_han070_1-fight",
        })
        if chosen and chosen[1] then
          local card = Fk:cloneCard("ziqiao__fight_together")
          card.skillName = skill.name
          usedCount = usedCount + 1
          room:useCard {
            from = player,
            tos = { chosen[1] },
            card = card,
            extra_data = { ziqiao_panyi_counts = counts },
          }
        end
      end
    end

    -- 3. 【联军盛宴】
    if SP.present(player) then
      local reps = representativeTargets(room, player, "ziqiao__alliance_feast")
      if #reps > 0 then
        local canSkip = usedCount > 0
        local chosen = room:askToChoosePlayers(player, {
          min_num = 1,
          max_num = 1,
          targets = reps,
          skill_name = skill.name,
          cancelable = canSkip,
          prompt = "#ziqiao__skill_han070_1-feast",
        })
        if chosen and chosen[1] then
          local card = Fk:cloneCard("ziqiao__alliance_feast")
          card.skillName = skill.name
          usedCount = usedCount + 1
          room:useCard {
            from = player,
            tos = { chosen[1] },
            card = card,
            extra_data = { ziqiao_panyi_counts = counts },
          }
        end
      end
    end

    -- 因此被指定至少两次的角色依次可以视为使用【杀】（遵守各自攻击范围）。
    local eligible = {}
    for _, p in ipairs(room:getPresentPlayers()) do
      if (counts[p.id] or 0) >= 2 then
        table.insert(eligible, p)
      end
    end
    room:sortByAction(eligible)
    for _, actor in ipairs(eligible) do
      if SP.present(actor) then
        local slash = Fk:cloneCard("ziqiao__slash")
        slash.skillName = skill.name
        if not actor:prohibitUse(slash) then
          local targets = table.filter(room:getPresentPlayers(), function(t)
            return t ~= actor and actor:canUseTo(slash, t, { bypass_times = true })
          end)
          local maxT = slash.skill:getMaxTargetNum(actor, slash)
          if #targets > 0 and maxT >= 1 then
            local chosen = room:askToChoosePlayers(actor, {
              min_num = 1,
              max_num = math.min(maxT, #targets),
              targets = targets,
              skill_name = skill.name,
              cancelable = true,
              prompt = "#ziqiao__skill_han070_1-slash",
            })
            if chosen and #chosen > 0 then
              room:sortByAction(chosen)
              room:useCard {
                from = actor,
                tos = chosen,
                card = slash,
                extraUse = true,
              }
            end
          end
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han070_1-prompt"] = "盼义：依次决定是否视为使用【敕令】、【勠力同心】、【联军盛宴】",
  ["#ziqiao__skill_han070_1-imperial"] = "盼义：是否视为使用【敕令】？",
  ["#ziqiao__skill_han070_1-fight"] = "盼义：选择一名代表角色视为使用【勠力同心】",
  ["#ziqiao__skill_han070_1-feast"] = "盼义：选择一名其他势力角色视为使用【联军盛宴】",
  ["#ziqiao__skill_han070_1-slash"] = "盼义：你可以选择目标视为使用一张【杀】",
}

return skill
