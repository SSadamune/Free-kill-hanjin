local Invoke = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.invoke_targets"
local Wu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
local skill = fk.CreateSkill { name = "ziqiao__skill_wu045_1" }
skill.ziqiaoImplemented = true
local own, other = "ziqiao_canshi_own-round", "ziqiao_canshi_other-round"
skill.ziqiao_exchange_marks = { own, other }

local function obtainable(source, chooser)
  return table.filter(source:getCardIds("hej"), function(id)
    return source.room:getCardArea(id) ~= Card.PlayerEquip or not Wu.isPubliclyProtectedTreasure(source, chooser, id)
  end)
end

local function enough(source, chooser)
  return source:isAlive() and not source:isRemoved() and not chooser:isHandAreaSealed() and #obtainable(source, chooser) >= 2
end

local function choosePair(room, chooser, source, legal)
  local prompt = "#ziqiao-canshi-cards::" .. source.id
  if #legal == #source:getCardIds("hej") then
    return room:askToChooseCards(chooser, { target = source, flag = "hej", min = 2, max = 2,
      skill_name = skill.name, prompt = prompt })
  end
  if #legal == 2 then return legal end
  -- 自定义区域的 askToChooseCards 不传手牌可见性。直接交给同一个原生选牌框，
  -- 剔除受保护宝物，仍按询问者的视角显示、打乱暗手牌。
  local groups, visible, hidden = {}, {}, {}
  for _, zone in ipairs({ { "$Hand", "h" }, { "$Equip", "e" }, { "$Judge", "j" } }) do
    local ids = table.filter(source:getCardIds(zone[2]), function(id) return table.contains(legal, id) end)
    if #ids > 0 then table.insert(groups, {zone[1], ids}) end
    if zone[2] == "h" then
      for _, id in ipairs(ids) do
        if not chooser:cardVisible(id) then visible[tostring(id)] = false; table.insert(hidden, id) end
      end
    end
  end
  local picked = room:askToPoxi(chooser, { poxi_type = "AskForCardsChosen", data = groups, cancelable = false,
    extra_data = { to = source.id, min = 2, max = 2, skillName = skill.name, prompt = prompt, visible_data = visible } })
  local ids = table.filter(picked, function(id) return id ~= -1 end)
  if #ids < #picked then
    local available = table.filter(hidden, function(id) return not table.contains(ids, id) end)
    table.insertTable(ids, room:tableRandomPick(available, #picked - #ids))
  end
  return ids
end

skill:addEffect(fk.BeforeDrawCard, {
  anim_type = "control",
  can_trigger = function(self, event, target, p, data)
    if not target or data.num <= 0 or not p:hasSkill(skill.name) then return false end
    if target == p then
      return p:getMark(own) == 0 and table.find(p.room:getOtherPlayers(p), function(source) return enough(source, p) end) ~= nil
    end
    return p:hasShownSkill(skill.name) and target:isKongcheng() and p:getMark(other) == 0 and enough(p, target)
  end,
  on_cost = function(self, event, target, p, data)
    if p == target then
      local list = Invoke.ask(p.room, p, { targets = table.filter(p.room:getOtherPlayers(p), function(source) return enough(source, p) end),
        min_num = 1, max_num = 1, skill_name = skill.name, prompt = "#ziqiao-canshi-choose:::" .. data.num })
      if #list == 0 then return false end
      event:setCostData(self, { tos = list })
      return true
    end
    if target.room:askToSkillInvoke(target, { skill_name = skill.name, prompt = "#ziqiao-canshi-other::" .. p.id .. ":" .. data.num }) then
      event:setCostData(self, { tos = { p }, ziqiaoInvoker = target.id })
      return true
    end
  end,
  on_use = function(self, event, target, p, data)
    local source = event:getCostData(self).tos[1]
    local mark = target == p and own or other
    if data.num <= 0 or p:getMark(mark) ~= 0 or not enough(source, target) or (target ~= p and not target:isKongcheng()) then return end
    local ids = choosePair(p.room, target, source, obtainable(source, target))
    local legal = obtainable(source, target)
    if #ids ~= 2 or ids[1] == ids[2] or not table.every(ids, function(id)
      return table.contains(legal, id)
    end) then return end
    data.num = 0
    p.room:setPlayerMark(p, mark, 1)
    p.room:obtainCard(target, ids, false, fk.ReasonPrey, target, skill.name)
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao-canshi-choose"] = "残蚀：你可以选择一名其他角色，改为获得其区域内两张牌",
  ["#ziqiao-canshi-other"] = "残蚀：你可以改为获得 %dest 区域内两张牌",
  ["#ziqiao-canshi-cards"] = "残蚀：获得 %dest 区域内两张牌",
}
return skill
