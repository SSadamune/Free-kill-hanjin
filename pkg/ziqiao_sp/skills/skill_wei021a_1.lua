-- WEI021A 崔琰 · 雅俊
-- 摸牌阶段，你可以多摸一张牌，然后与一名角色拼点：若你赢，你本回合手牌上限+X
-- （X为场上暗置武将牌数，至少为1）；若你没赢，你本回合手牌上限-1。
local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local PENDING = "__ziqiao_yajun_pending"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei021a_1",
}
skill.ziqiaoImplemented = true

local function hiddenGeneralCardCount(room)
  local count = 0
  for _, p in ipairs(room:getPresentPlayers()) do
    if p.general == "anjiang" then count = count + 1 end
    if p.deputyGeneral == "anjiang" then count = count + 1 end
  end
  return count
end

skill:addEffect(fk.DrawNCards, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei021a_1-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    DrawCount.set(player, data, skill.name, data.n + 1)
    data[PENDING] = player.id
  end,
})

skill:addEffect(fk.AfterDrawNCards, {
  mute = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data[PENDING] == player.id
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data[PENDING] = nil
    local room = player.room
    if not SP.present(player) or player:isKongcheng() then return end
    local targets = table.filter(room:getPresentPlayers(), function(other)
      return other ~= player and player:canPindian(other)
    end)
    if #targets == 0 then return end
    local chosen = room:askToChoosePlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      cancelable = false,
      prompt = "#ziqiao__skill_wei021a_1-pindian",
    })
    local to = chosen and chosen[1]
    if not to or not player:canPindian(to) then return end
    local pindian = player:pindian({ to }, skill.name)
    local result = pindian and pindian.results and pindian.results[to]
    if not SP.present(player) then return end
    local delta
    if result and result.winner == player then
      delta = math.max(1, hiddenGeneralCardCount(room))
    else
      delta = -1
    end
    room:setPlayerMark(player, SP.YAJUN_MARK, (player:getMark(SP.YAJUN_MARK) or 0) + delta)
  end,
})

skill:addEffect("maxcards", {
  correct_func = function(self, player)
    return player:getMark(SP.YAJUN_MARK)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei021a_1-invoke"] = "雅俊：你可以多摸一张牌，然后与一名角色拼点",
  ["#ziqiao__skill_wei021a_1-pindian"] = "雅俊：选择一名角色与其拼点",
}

return skill
