-- WEI067 郝昭 · 屹筑
-- 出牌阶段限一次，你可以弃置任意名相互势力相同的角色共计三张牌，
-- 然后失去牌数最多的角色摸一张牌，唯一最多的角色回复1点体力。
local H = require "packages.hegemony.util"
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei067_1",
}
skill.ziqiaoImplemented = true

local function discardableIds(from, target)
  if target == nil or not SP.present(target) then return {} end
  if target == from then
    return SharedDiscard.discardableCards(from, {
      include_equip = true,
      skill_name = skill.name,
    })
  end
  return target:getCardIds("he")
end

local function canGroupDiscardThree(from)
  local room = Fk:currentRoom()
  if not room then return false end
  local present = room:getPresentPlayers()
  local byKingdom = {}
  for _, p in ipairs(present) do
    local n = #discardableIds(from, p)
    if n >= 3 then return true end
    if n > 0 and p.kingdom ~= "unknown" then
      local key = H.getKingdom(p)
      byKingdom[key] = (byKingdom[key] or 0) + n
      if byKingdom[key] >= 3 then return true end
    end
  end
  return false
end

skill:addEffect("active", {
  anim_type = "control",
  prompt = "#ziqiao__skill_wei067_1-prompt",
  card_num = 0,
  min_target_num = 1,
  max_target_num = 3,
  max_phase_use_time = 1,
  can_use = function(self, player)
    return player:usedSkillTimes(skill.name, Player.HistoryPhase) == 0
      and canGroupDiscardThree(player)
  end,
  card_filter = Util.FalseFunc,
  target_filter = function(self, player, to_select, selected)
    if #selected >= 3 then return false end
    if #discardableIds(player, to_select) == 0 then return false end
    if #selected == 0 then return true end
    for _, prev in ipairs(selected) do
      if not H.compareKingdomWith(prev, to_select) then return false end
    end
    return true
  end,
  feasible = function(self, player, selected, selected_cards)
    if #selected < 1 or #selected > 3 or #selected_cards ~= 0 then return false end
    local total = 0
    for i, p in ipairs(selected) do
      local n = #discardableIds(player, p)
      if n == 0 then return false end
      total = total + n
      for j = i + 1, #selected do
        if not H.compareKingdomWith(p, selected[j]) then return false end
      end
    end
    return total >= 3
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local targets = table.simpleClone(effect.tos or {})
    if not SP.present(player) or #targets == 0 then return end
    room:sortByAction(targets)

    -- 第二步：按结算顺序逐人选齐三张牌，期间尚未弃置任何牌。
    local caps = {}
    for i, t in ipairs(targets) do
      caps[i] = #discardableIds(player, t)
    end
    local remaining = 3
    local plan = {}
    for i, t in ipairs(targets) do
      local restCount = #targets - i
      local restMax = 0
      for j = i + 1, #targets do
        restMax = restMax + caps[j]
      end
      local minPick = math.max(1, remaining - restMax)
      local maxPick = math.min(caps[i], remaining - restCount)
      if minPick > maxPick or maxPick <= 0 then return end
      local picked
      if t == player then
        local legal = discardableIds(player, player)
        picked = room:askToCards(player, {
          min_num = minPick,
          max_num = maxPick,
          include_equip = true,
          pattern = tostring(Exppattern { id = legal }),
          skill_name = skill.name,
          cancelable = false,
          prompt = "#ziqiao__skill_wei067_1-self:::" .. minPick .. ":" .. maxPick,
        })
      else
        picked = room:askToChooseCards(player, {
          target = t,
          min = minPick,
          max = maxPick,
          flag = "he",
          skill_name = skill.name,
          prompt = "#ziqiao__skill_wei067_1-other:" .. t.id .. "::" .. minPick .. ":" .. maxPick,
        })
      end
      if not picked or #picked < minPick then return end
      plan[i] = { target = t, cards = table.simpleClone(picked) }
      remaining = remaining - #picked
    end

    -- 第三步：三张全部选齐后依次弃置，并统计每人实际失去的张数。
    local lostCount = {}
    for _, item in ipairs(plan) do
      local t = item.target
      local actual = 0
      if SP.present(t) then
        local presentIds = table.filter(item.cards, function(cid)
          return table.contains(t:getCardIds("he"), cid)
        end)
        if #presentIds > 0 then
          for _, move in ipairs(SharedDiscard.discardFrom(player, t, presentIds, skill.name)) do
            if move.from == t and not (move.to == t and
              (move.toArea == Card.PlayerHand or move.toArea == Card.PlayerEquip)) then
              actual = actual + #move.moveInfo
            end
          end
        end
      end
      lostCount[t.id] = actual
    end

    -- 第四步：失去牌数最多的角色摸一张牌，唯一最多的角色回复 1 点体力。
    local maxLost = 0
    for _, t in ipairs(targets) do
      local n = lostCount[t.id] or 0
      if n > maxLost then maxLost = n end
    end
    if maxLost <= 0 then return end

    local winners = {}
    for _, t in ipairs(targets) do
      if (lostCount[t.id] or 0) == maxLost then
        table.insert(winners, t)
      end
    end
    for _, w in ipairs(winners) do
      if SP.present(w) then
        w:drawCards(1, skill.name)
      end
    end
    if #winners == 1 then
      local sole = winners[1]
      if SP.present(sole) and sole:isWounded() then
        room:recover {
          who = sole,
          num = 1,
          recoverBy = player,
          skillName = skill.name,
        }
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei067_1-prompt"] = "屹筑：选择一至三名相互势力相同的角色（合计至少三张可弃牌）",
  ["#ziqiao__skill_wei067_1-self"] = "屹筑：选择弃置自己的 %arg 至 %arg2 张牌",
  ["#ziqiao__skill_wei067_1-other"] = "屹筑：选择弃置 %src 的 %arg 至 %arg2 张牌",
}

return skill
