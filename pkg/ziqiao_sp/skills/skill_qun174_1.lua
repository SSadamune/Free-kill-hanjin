-- QUN174 张燕 · 轻劫
-- 出牌阶段开始时，你可以选择一名其他角色，其与你依次可以弃置至少一张牌。
-- 若如此做，此阶段你使用牌指定其为唯一目标后，若你的牌数小于其，你获得其一张牌。
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun174_1",
}
skill.ziqiaoImplemented = true

local function otherPresent(room, player)
  return table.filter(room:getPresentPlayers(), function(p)
    return p ~= player
  end)
end

local function optionalDiscardAtLeastOne(room, who, prompt)
  if not SP.present(who) then return end
  local maxN = #who:getCardIds("he")
  if maxN == 0 then return end
  local check = SharedDiscard.check(who, {
    skill_name = skill.name,
    discard_mode = "effect",
    include_equip = true,
    min_num = 1,
    max_num = maxN,
  })
  if not check.executable then return end
  room:askToDiscard(who, {
    min_num = 1,
    max_num = maxN,
    include_equip = true,
    discard_mode = "effect",
    skill_name = skill.name,
    cancelable = true,
    prompt = prompt,
  })
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return target == player and player.phase == Player.Play
      and SP.present(player) and player:hasSkill(skill.name)
      and #otherPresent(player.room, player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local targets = otherPresent(room, player)
    if #targets == 0 then return false end
    local chosen = room:askToChoosePlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_qun174_1-choose",
    })
    local to = chosen and chosen[1]
    if to and SP.present(to) then
      event:setCostData(self, { to = to })
      return true
    end
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local to = cost.to
    if not SP.present(player) or not SP.present(to) then return end
    room:addTableMarkIfNeed(player, SP.QINGJIE_TARGET, to.id)
    optionalDiscardAtLeastOne(room, to, "#ziqiao__skill_qun174_1-discard_target:" .. player.id)
    optionalDiscardAtLeastOne(room, player, "#ziqiao__skill_qun174_1-discard_self:" .. to.id)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun174_1-choose"] = "轻劫：选择一名其他角色，其与你依次可以弃置至少一张牌",
  ["#ziqiao__skill_qun174_1-discard_target"] = "轻劫：你可以弃置至少一张牌（%src 本阶段单目标指定你且牌数少于你时将获得你一张牌）",
  ["#ziqiao__skill_qun174_1-discard_self"] = "轻劫：你可以弃置至少一张牌",
  ["#ziqiao__skill_qun174_1-prey"] = "轻劫：获得 %src 的一张牌",
}

return skill
