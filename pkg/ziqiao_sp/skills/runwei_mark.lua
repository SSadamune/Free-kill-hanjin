local AttributeMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.attribute_marks"
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"

local skill = fk.CreateSkill { name = "ziqiao__runwei_mark&" }

local function otherMarkEntries(room, player, allowedKinds)
  local entries = {}
  for _, owner in ipairs(SP.runweiSources(room, player)) do
    if owner ~= player then
      for _, kind in ipairs(allowedKinds) do
        if (owner:getMark("@!!" .. kind) or 0) > 0 then
          table.insert(entries, { owner = owner, kind = kind })
        end
      end
    end
  end
  return entries
end

local function consumeOne(room, player, allowedKinds)
  local entries = otherMarkEntries(room, player, allowedKinds)
  if #entries == 0 then return nil end
  local picked = entries[1]
  if #entries > 1 then
    local singleOwner = true
    for i = 2, #entries do
      if entries[i].owner ~= entries[1].owner then
        singleOwner = false
        break
      end
    end
    local choices, map = {}, {}
    for _, entry in ipairs(entries) do
      local key = singleOwner and ("@!!" .. entry.kind)
        or ("ziqiao_runwei_mark_owner:" .. entry.owner.id .. "::" .. entry.kind)
      table.insert(choices, key)
      map[key] = entry
    end
    local chosen = room:askToChoice(player, {
      choices = choices,
      skill_name = skill.name,
      prompt = "#ziqiao__runwei_mark-pick",
    })
    picked = map[chosen] or entries[1]
  end
  H.removeHegMark(room, picked.owner, picked.kind, 1)
  return picked
end

local function playActions(room, player)
  local actions = {}
  if #otherMarkEntries(room, player, { "yinyangfish", "wild" }) > 0 then
    table.insert(actions, "ziqiao_runwei_yinyang_draw")
  end
  if #otherMarkEntries(room, player, { "companion", "wild" }) > 0 then
    table.insert(actions, "ziqiao_runwei_companion_draw")
    local peach = Fk:cloneCard("ziqiao__peach")
    peach.skillName = skill.name
    if player:canUse(peach) then
      table.insert(actions, "ziqiao_runwei_companion_peach")
    end
  end
  if #otherMarkEntries(room, player, { "vanguard", "wild" }) > 0 then
    table.insert(actions, "ziqiao_runwei_vanguard")
  end
  return actions
end

skill:addEffect("viewas", {
  anim_type = "support",
  pattern = ".",
  prompt = "#ziqiao__runwei_mark&",
  interaction = function(self, player)
    if Fk.currentResponsePattern == nil then
      local choices = playActions(Fk:currentRoom(), player)
      if #choices == 0 then return end
      return UI.ComboBox { choices = choices }
    end
  end,
  card_filter = Util.FalseFunc,
  feasible = function(self, player, targets, cards)
    return #targets == 0 and #cards == 0 and not Fk.currentResponsePattern
      and table.contains(playActions(Fk:currentRoom(), player), self.interaction.data)
  end,
  view_as = function(self, player, cards)
    if Fk.currentResponsePattern then
      local peach = Fk:cloneCard("ziqiao__peach")
      peach.skillName = skill.name
      return peach
    end
  end,
  on_use = function(self, room, effect, card, params)
    local player = effect.from
    local choice = not params and effect.interaction_data or nil
    if not params and not table.contains(playActions(room, player), choice) then return skill.name end
    if choice == "ziqiao_runwei_yinyang_draw" then
      if not consumeOne(room, player, { "yinyangfish", "wild" }) then return end
      if SP.present(player) then
        player:drawCards(1, skill.name)
      end
    elseif choice == "ziqiao_runwei_companion_draw" then
      if not consumeOne(room, player, { "companion", "wild" }) then return end
      if SP.present(player) then
        player:drawCards(2, skill.name)
      end
    elseif choice == "ziqiao_runwei_vanguard" then
      if not consumeOne(room, player, { "vanguard", "wild" }) then return end
      if not SP.present(player) then return end
      local diff = 4 - player:getHandcardNum()
      if diff > 0 then
        player:drawCards(diff, skill.name)
      end
      if not SP.present(player) then return end
      local hiddenTargets = table.filter(room:getPresentPlayers(), function(p)
        return p ~= player and (p.general == "anjiang" or p.deputyGeneral == "anjiang")
      end)
      if #hiddenTargets == 0 then return end
      local tos = room:askToChoosePlayers(player, {
        targets = hiddenTargets,
        min_num = 1,
        max_num = 1,
        skill_name = skill.name,
        prompt = "#ziqiao__runwei_mark-vanguard",
        cancelable = false,
      })
      local target = (tos and tos[1]) or hiddenTargets[1]
      local posChoices = {}
      if target.general == "anjiang" then table.insert(posChoices, "known_both_main") end
      if target.deputyGeneral == "anjiang" then table.insert(posChoices, "known_both_deputy") end
      if #posChoices == 0 then return end
      local pos = #posChoices == 1 and posChoices[1] or room:askToChoice(player, {
        choices = posChoices,
        skill_name = skill.name,
        prompt = "#known_both-choice::" .. target.id,
      })
      H.viewGeneral(player, target, skill.name, pos == "known_both_main", pos == "known_both_deputy")
    else
      -- 出牌阶段选视为使用【桃】，或响应求【桃】窗口
      local spent = consumeOne(room, player, { "companion", "wild" })
      if not spent then return skill.name end
      local peach = Fk:cloneCard("ziqiao__peach")
      peach.skillName = skill.name
      MarkCards.record(room, peach, spent.kind)
      return {
        from = player,
        tos = (#(effect.tos or {}) > 0) and effect.tos or { player },
        card = peach,
      }
    end
  end,
  enabled_at_play = function(self, player)
    return #playActions(Fk:currentRoom(), player) > 0
  end,
  enabled_at_response = function(self, player, response)
    if response then return false end
    local room = Fk:currentRoom()
    if #otherMarkEntries(room, player, { "companion", "wild" }) == 0 then return false end
    local peach = Fk:cloneCard("ziqiao__peach")
    peach.skillName = skill.name
    return player:canUseOrResponseInCurrent(peach)
  end,
})

-- 弃牌阶段开始时：可消耗陆郁生的阴阳鱼或野心家标记令本回合手牌上限 +2（遵循汉晋放宽门槛规则）。
skill:addEffect(fk.EventPhaseStart, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player.phase == Player.Discard and SP.present(player)
      and player:hasSkill(skill.name)
      and #otherMarkEntries(player.room, player, { "yinyangfish", "wild" }) > 0
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__runwei_mark-discard",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    if not consumeOne(room, player, { "yinyangfish", "wild" }) then return end
    AttributeMarks.addHandLimit(room, player, "@!!yinyangfish", 2)
    room:broadcastProperty(player, "MaxCards")
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__runwei_mark&"] = "润微·标记",
  [":ziqiao__runwei_mark&"] = "你可以消耗陆郁生的国战标记并执行对应效果。",
  ["#ziqiao__runwei_mark&"] = "润微：消耗陆郁生的一枚国战标记并执行对应效果",
  ["#ziqiao__runwei_mark-pick"] = "润微：选择要消耗的陆郁生国战标记",
  ["#ziqiao__runwei_mark-vanguard"] = "润微（先驱）：选择一名有暗置武将牌的其他角色观看一张暗将",
  ["#ziqiao__runwei_mark-discard"] = "润微：是否消耗陆郁生的一枚阴阳鱼／野心家标记，令本回合手牌上限+2？",
  ["ziqiao_runwei_yinyang_draw"] = "阴阳鱼：摸一张牌",
  ["ziqiao_runwei_companion_draw"] = "珠联璧合：摸两张牌",
  ["ziqiao_runwei_companion_peach"] = "珠联璧合：视为使用【桃】",
  ["ziqiao_runwei_vanguard"] = "先驱：摸至四张牌并观暗将",
}

return skill
