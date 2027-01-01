-- JIN022A 胡烈 · 惠化
-- 结束阶段，你可以选择一个势力，若此势力的所有角色本回合均成为过你使用牌的目标，
-- 你令这些角色各摸一张牌或各弃置一张手牌。
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin022a_2",
}
skill.ziqiaoImplemented = true

local function membersOfKingdom(room, kingdom)
  local list = {}
  for _, p in ipairs(room:getPresentPlayers()) do
    if p.kingdom == kingdom then
      table.insert(list, p)
    end
  end
  return list
end

local function coveredKingdoms(room, player)
  local targeted = player:getTableMark(SP.TARGETED_IDS)
  if #targeted == 0 then return {} end
  local choices = {}
  for _, kingdom in ipairs(Cards.regularKingdoms) do
    local members = membersOfKingdom(room, kingdom)
    if #members > 0 and table.every(members, function(p)
      return table.contains(targeted, p.id)
    end) then
      table.insert(choices, kingdom)
    end
  end
  return choices
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
      and data ~= nil and data.phase == Player.Finish
      and #coveredKingdoms(player.room, player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local choices = coveredKingdoms(player.room, player)
    if #choices == 0 then return false end
    table.insert(choices, "Cancel")
    local chosen = player.room:askToChoice(player, {
      choices = choices,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin022a_2-kingdom",
    })
    if chosen and chosen ~= "Cancel" then
      event:setCostData(self, { kingdom = chosen })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local kingdom = (event:getCostData(self) or {}).kingdom
    if not kingdom then return end
    local members = membersOfKingdom(room, kingdom)
    local targeted = player:getTableMark(SP.TARGETED_IDS)
    if #members == 0 or not table.every(members, function(p)
      return table.contains(targeted, p.id)
    end) then
      return
    end
    room:sortByAction(members)
    local mode = room:askToChoice(player, {
      choices = { "ziqiao_sp_huihua_draw", "ziqiao_sp_huihua_discard" },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin022a_2-mode:::" .. kingdom,
    })
    for _, p in ipairs(members) do
      if SP.present(p) then
        if mode == "ziqiao_sp_huihua_draw" then
          p:drawCards(1, skill.name)
        elseif mode == "ziqiao_sp_huihua_discard" and not p:isKongcheng() then
          room:askToDiscard(p, {
            min_num = 1,
            max_num = 1,
            include_equip = false,
            discard_mode = "effect",
            skill_name = skill.name,
            cancelable = false,
            prompt = "#ziqiao__skill_jin022a_2-discard",
          })
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin022a_2-kingdom"] = "惠化：你可以选择一个本回合全部成员均成为过你用牌目标的势力",
  ["#ziqiao__skill_jin022a_2-mode"] = "惠化：选择令 %arg 势力所有角色执行的效果",
  ["ziqiao_sp_huihua_draw"] = "各摸一张牌",
  ["ziqiao_sp_huihua_discard"] = "各弃置一张手牌",
  ["#ziqiao__skill_jin022a_2-discard"] = "惠化：请弃置一张手牌",
}

return skill
