local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local Distance = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.distance_corrections"
local Formation = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_formation"
local MountDistance = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.mount_distance"
local Marks = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.attribute_marks"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Text = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.portrait_text"
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"

local M = {}
local OTHER = "ziqiao_portrait_other_stat"
Fk:loadTranslationTable { [OTHER] = "其他效果" }

local publicSources = {
  ziqiao__zhoujun_turn_bonus = "ziqiao_zhoujun_status",
  ziqiao__bian_rules = "ziqiao__skill_wei022_2",
  ziqiao__quan_rules = "ziqiao__skill_wu019_1",
  ziqiao__skill_jin022b_range = "ziqiao__skill_jin022b_1",
  ziqiao__skill_shu012_2_rule = "ziqiao__skill_shu012_2",
  ziqiao__six_swords_skill = "ziqiao__six_swords_skill",
  ziqiao__skill_han043_1 = "ziqiao__skill_han043_1",
  ziqiao__skill_han088_2 = "ziqiao__skill_han088_2",
  ziqiao__skill_em_shu013_1 = "ziqiao__skill_em_shu013_1",
  ziqiao__skill_em_wu001_flag = "ziqiao__skill_em_wu001_flag",
  ziqiao__skill_qun233_1 = "ziqiao__skill_qun233_1",
  ziqiao__skill_shu054_2 = "ziqiao__skill_shu054_2",
  ziqiao__skill_wu028_1 = "ziqiao__skill_wu028_1",
  ziqiao__skill_weijin053_2 = "ziqiao__skill_weijin053_2",
  ziqiao__skill_jinqun078_1 = "ziqiao__skill_jinqun078_1",
  ziqiao__skill_wei021a_1 = "ziqiao__skill_wei021a_1",
}

local function sourceFor(modifier, player)
  local skeleton = modifier:getSkeleton()
  if not skeleton then return OTHER end
  local name = skeleton.name
  if publicSources[name] then return publicSources[name] end
  if skeleton.attached_equip then return skeleton.attached_equip end
  if PublicSkills.isShown(player, name) then return name end
  return OTHER
end

local function add(effects, source, delta)
  if delta ~= 0 then
    table.insert(effects, { source = source, delta = delta })
  end
  return delta
end

local function append(states, id, title, base, amount, effects)
  if #effects == 0 then return end
  local lines = {}
  if base ~= nil then lines[1] = { label = "默认" .. title .. " ", value = tostring(base), tone = "base" } end
  for _, effect in ipairs(effects) do
    local delta = effect.delta
    -- 进攻距离越短越有利，只反转配色判断，保留修正值的原符号。
    local benefit = id == "attack_distance" and -delta or delta
    table.insert(lines, {
      label = Fk:translate(effect.source) .. " ", value = Text.signedNumber(delta),
      tone = effect.tone or (benefit > 0 and "gain" or "loss"),
    })
  end
  local description = table.map(lines, function(line) return line.label .. line.value end)
  table.insert(states, {
    id = id, title = title, value = tostring(amount), parameterized = true,
    description = table.concat(description, "\n"), tooltipLines = lines,
  })
end

-- 距离修正只归属本席。两人间的 distanceTo 还包含座次、对方修正、固定距离
-- 和下限，不能用它的差值推算本席的进攻或防御修正。
local function appendDistances(states, player)
  local outgoing, incoming = {}, {}
  local langji = Distance.total(player, Distance.LANGJI)
  add(outgoing, Distance.MASHU, Distance.total(player, Distance.MASHU))
  add(outgoing, Distance.TUNTIAN, Distance.total(player, Distance.TUNTIAN))
  add(incoming, Distance.BILUAN, Distance.total(player, Distance.BILUAN))
  add(outgoing, Distance.LANGJI, langji)
  add(incoming, Distance.LANGJI, langji)
  -- 通形按已建立的后效计数，飞影按公开的独立来源层数计数。
  add(outgoing, "ziqiao__skill_jin044_2", -player:getMark(SP.TONGXING_MARK))
  add(incoming, Formation.FEIYING_SKILL, player:getMark(Formation.FEIYING_LAYERS_MARK))
  if #outgoing == 0 and #incoming == 0 then return end

  local function addRide(effects, card, delta)
    if #effects > 0 and delta ~= 0 then
      table.insert(effects, 1, { source = card.name, delta = delta, tone = "base" })
    end
  end
  MountDistance.eachRide(player, function(_, card, attack, defense)
    addRide(outgoing, card, attack)
    addRide(incoming, card, defense)
  end)
  local function direction(id, title, effects)
    local total = 0
    for _, effect in ipairs(effects) do total = total + effect.delta end
    append(states, id, title, nil, total == 0 and "0" or Text.signedNumber(total), effects)
  end
  direction("attack_distance", "进攻距离", outgoing)
  direction("defense_distance", "防御距离", incoming)
end

local function appendMaxCards(states, room, player)
  local base, effects, corrections = math.max(player.hp, 0), {}, {}
  local fixed, fixedSource
  for _, modifier in ipairs(room.status_skills[MaxCardsSkill] or {}) do
    local initial = modifier:getFixed(player)
    if initial ~= nil and (fixed == nil or initial > fixed) then
      fixed, fixedSource = initial, sourceFor(modifier, player)
    end
    local delta = modifier:getCorrect(player) or 0
    local skeleton = modifier:getSkeleton()
    local name = skeleton and skeleton.name
    if name == "max_cards_skill" then
      delta = delta - add(corrections, "ziqiao__skill_jin027_1", -player:getMark(MarkEnum.MinusMaxCards))
      delta = delta - add(corrections, "ziqiao__skill_wei023_1", -player:getMark("ziqiao_hengjiang_limit-turn"))
      for _, entry in ipairs(player:getTableMark(Marks.HAND)) do
        delta = delta - add(corrections, entry.source, entry.delta)
      end
      add(corrections, OTHER, delta)
    elseif name == "ziqiao__sp_rules" and delta ~= 0 then
      local _, _, anguo = SP.anguoEffectsFor(room, player, false)
      delta = delta - add(corrections, "ziqiao__skill_wu037_1", anguo)
      delta = delta - add(corrections, "ziqiao__skill_jin035_1", player:getMark(SP.QINKE_MARK))
      add(corrections, "ziqiao__skill_han070_2", delta)
    elseif delta ~= 0 then
      add(corrections, sourceFor(modifier, player), delta)
    end
  end
  if fixed ~= nil then add(effects, fixedSource, math.max(fixed, 0) - base) end
  table.insertTable(effects, corrections)
  if #effects > 0 then append(states, "hand_limit", "手牌上限", base, player:getMaxCards(), effects) end
end

local function appendRange(states, room, player)
  local modifiers = room.status_skills[AttackRangeSkill] or {}
  local excluded = table.map(modifiers, function(modifier) return modifier.name end)
  local base, effects, corrections = player:getAttackRange(nil, excluded), {}, {}
  local initial, initialSource = base, nil
  for _, modifier in ipairs(modifiers) do
    local skeleton = modifier:getSkeleton()
    local sharedSP = skeleton and skeleton.name == "ziqiao__sp_rules"
    local source = sourceFor(modifier, player)
    local final = modifier:getFinal(player)
    if final ~= nil then
      add(effects, source, math.max(0, final) - base)
      append(states, "attack_range", "攻击范围", base, math.max(0, final), effects)
      return
    end
    local weapon = modifier:getVirtualWeaponAttackRange(player) or 0
    if weapon > initial then initial, initialSource = weapon, sharedSP and "ziqiao__skill_wu037_1" or source end
    local fixed = modifier:getFixed(player) or 0
    if fixed > initial then initial, initialSource = fixed, source end
    add(corrections, sharedSP and "ziqiao__skill_han070_2" or source, modifier:getCorrect(player) or 0)
  end
  if initialSource then add(effects, initialSource, initial - base) end
  table.insertTable(effects, corrections)
  if #effects > 0 then append(states, "attack_range", "攻击范围", base, player:getAttackRange(), effects) end
end

function M.append(states, player)
  local room = Fk:currentRoom()
  if not room or not SP.present(player) then return end
  local amount, effects = DrawCount.forPlayer(player)
  append(states, "draw_count", "摸牌数", DrawCount.BASE, amount, effects)
  appendRange(states, room, player)
  appendDistances(states, player)
  appendMaxCards(states, room, player)
end

function M.watches(mark)
  return DrawCount.watches(mark) or mark == Marks.HAND or mark == Quan.JUEYAN_RANGE_MARK
    or mark == Distance.LANGJI_TARGETED or mark == SP.TONGXING_MARK
    or mark == "ziqiao_zhoujun_hand" or mark == "ziqiao_kuangcai_damage-turn" or mark == "ziqiao_kuangcai_used-turn"
    or mark:startsWith(MarkEnum.AddMaxCards) or mark:startsWith(MarkEnum.MinusMaxCards)
end

function M.watchesSkill(name)
  local skill = Fk.skills[name]
  local skeleton = skill and skill:getSkeleton()
  return DrawCount.watchesSkill(name) or (skeleton and table.find(skeleton.effect_spec_list, function(effect)
    return effect[1] == "maxcards" or effect[1] == "atkrange" or effect[1] == "distance"
  end) ~= nil)
end

return M
