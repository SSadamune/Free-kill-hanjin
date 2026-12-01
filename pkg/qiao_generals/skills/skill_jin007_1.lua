-- JIN007 王元姬 · 识人
--
-- 规则基线：docs/rules/generals/jin007-wangyuanji.md。
-- 准备阶段选择至多三名其他势力角色各一张隐藏手牌并先固定；这些角色按结算
-- 顺序各声明一个牌名。然后只展示并获得其中一张；仅将这张牌的实际牌名与其
-- 拥有者的声明比较，不同才获得其余被选择的牌。选牌阶段不展示、不提前公开。
local H = require "packages.hegemony.util"
local U = require "packages.utility.utility"
local Invoke = require "packages.qiao.pkg.qiao_generals.util.invoke_targets"

local skill = fk.CreateSkill {
  name = "qiao__skill_jin007_1",
}

Fk:addTargetTip {
  name = skill.name,
  target_tip = function(self, player, to_select, selected, selected_cards, card, selectable, extra_data)
    local declared = extra_data.extra_data[tostring(to_select.id)]
    return declared and Fk:translate(declared)
  end,
}

--- 按规则牌名去重，界面、战报和头像提示使用有翻译的注册牌名。
---@return string[]
local function declarationNames()
  local seen, ret = {}, {}
  for _, name in ipairs(Fk.all_card_names) do
    local ct = Fk.all_card_types[name]
    local declared = (ct and ct.trueName) or name
    if not seen[declared] then
      seen[declared] = true
      local hanjinName = "qiao__" .. declared
      if Fk.all_card_types[hanjinName] then
        table.insert(ret, hanjinName)
      elseif Fk.all_card_types[declared] then
        table.insert(ret, declared)
      else
        table.insert(ret, name)
      end
    end
  end
  return ret
end

--- 与王元姬势力不同的其他角色，且仍有手牌。
---@param player ServerPlayer
---@return ServerPlayer[]
local function candidates(player)
  local room = player.room
  local ret = {}
  for _, p in ipairs(room:getPresentPlayers()) do
    if p ~= player and not p.dead and not p:isRemoved() and not p:isKongcheng()
      and not H.compareKingdomWith(p, player)
      and (player.kingdom ~= "unknown" or p.kingdom == "unknown"
        or H.compareExpectedKingdomWith(player, p, true)) then
      table.insert(ret, p)
    end
  end
  return ret
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return target == player and not player.dead and player:hasSkill(skill.name)
      and data.phase == Player.Start and #candidates(player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local targets = candidates(player)
    local chosen = Invoke.ask(player.room, player, {
      targets = targets,
      min_num = 1,
      max_num = math.min(3, #targets),
      skill_name = skill.name,
      prompt = "#qiao__skill_jin007_1-target",
      invoke_prompt = "#qiao__skill_jin007_1-invoke",
    })
    if #chosen == 0 then return false end
    event:setCostData(self, { tos = chosen })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local picked = {}
    local eligible = candidates(player)
    local selected = event:getCostData(self).tos

    room:sortByAction(selected)
    for _, to in ipairs(selected) do
      if table.contains(eligible, to) and not to:isKongcheng() then
        local id = room:askToChooseCard(player, {
          target = to,
          flag = "h",
          skill_name = skill.name,
          prompt = "#qiao__skill_jin007_1-card:::" .. to.seat,
        })
        if id ~= nil and id ~= -1 and table.contains(to:getCardIds(Player.Hand), id) then
          table.insert(picked, { owner = to, id = id, declared = nil })
        end
      end
    end

    if #picked == 0 then return end

    -- 按结算顺序公开声明的牌名，所选手牌仍保持隐藏。
    local owners = table.map(picked, function(e) return e.owner end)
    room:sortByAction(owners)
    local names = declarationNames()
    for _, owner in ipairs(owners) do
      local entry = table.find(picked, function(e) return e.owner == owner end)
      if entry ~= nil and table.contains(owner:getCardIds(Player.Hand), entry.id) then
        local chosenCard = Fk:getCardById(entry.id, true)
        local prompt = "#qiao__skill_jin007_1-declare:::" .. chosenCard:toLogString()
        local choice = U.askForChooseCardNames(room, owner, names, 1, 1, skill.name, prompt)[1]
        entry.declared = table.contains(names, choice) and choice or names[1]
        room:sendLog {
          type = "#qiao__skill_jin007_1-declared",
          from = owner.id,
          arg = entry.declared,
        }
      end
    end

    -- 只选一张展示并获得；之后再比较这张牌与其拥有者的声明。
    local valid = table.filter(picked, function(e)
      return e.declared ~= nil
        and table.contains(e.owner:getCardIds(Player.Hand), e.id)
    end)
    if #valid == 0 then return end
    local validOwners, declarations = {}, {}
    for _, entry in ipairs(valid) do
      table.insert(validOwners, entry.owner)
      declarations[tostring(entry.owner.id)] = entry.declared
    end
    local chosenOwner = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = 1,
      targets = validOwners,
      skill_name = skill.name,
      prompt = "#qiao__skill_jin007_1-reveal",
      cancelable = false,
      target_tip_name = skill.name,
      extra_data = declarations,
    })
    local revealEntry = table.find(valid, function(e)
      return chosenOwner ~= nil and e.owner == chosenOwner[1]
    end)
    if revealEntry == nil then return end

    local card = Fk:getCardById(revealEntry.id, true)
    if card == nil or not table.contains(revealEntry.owner:getCardIds(Player.Hand), revealEntry.id) then
      return
    end
    local actualName = card.trueName or card.name
    -- 展示与获得是两个操作：先由牌拥有者公开展示，再交给发动者。
    room:showCards(revealEntry.id, revealEntry.owner, revealEntry.owner)
    room:obtainCard(player, revealEntry.id, false, fk.ReasonPrey,
      revealEntry.owner, skill.name)

    if actualName ~= Fk.all_card_types[revealEntry.declared].trueName then
      for _, entry in ipairs(valid) do
        if entry ~= revealEntry and table.contains(entry.owner:getCardIds(Player.Hand), entry.id) then
          room:obtainCard(player, entry.id, false, fk.ReasonPrey, entry.owner, skill.name)
        end
      end
    end
  end,
})

skill.qiaoImplemented = true

Fk:loadTranslationTable {
  ["#qiao__skill_jin007_1-invoke"] = "识人：选择其他势力角色各一张隐藏手牌，依次声明牌名后展示并获得其中一张",
  ["#qiao__skill_jin007_1-target"] = "识人：选择一至三名其他势力角色",
  ["#qiao__skill_jin007_1-card"] = "识人：选择 %arg 号位的一张手牌（不展示）",
  ["#qiao__skill_jin007_1-declare"] = "识人：你被选中的手牌是 %arg，请声明一个牌名",
  ["#qiao__skill_jin007_1-declared"] = "“识人”：%from 声明了【%arg】",
  ["#qiao__skill_jin007_1-reveal"] = "识人：选择展示并获得其中一张被选择的牌",
}

return skill
