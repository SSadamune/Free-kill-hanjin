local SlashTiming = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_wei"

local Text = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.portrait_text"
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local M = {}
local title = "ziqiao_skill_status_slash_count"
Fk:loadTranslationTable { [title] = "出杀次数" }

local tianyiWin = "ziqiao_wu012_tianyi_win-turn"
local tianyi = "ziqiao__skill_wu012_1"
local slashResidue = MarkEnum.SlashResidue or "__slash_residue"
local slashBypass = MarkEnum.SlashBypassTimes or "__slash_by_times"
local zhaxiang = "ziqiao_wu004_zhaxiang_times-turn"
local limitSources = {
  ziqiao__quan_rules = "ziqiao__skill_wu019_1",
  ziqiao__zhoujun_turn_bonus = "ziqiao_zhoujun_status",
  ziqiao__zhen_shi_retinue_bonus = "ziqiao__retinue_skill_lujiang_shangjia",
  ziqiao__skill_hanwei031_1 = "ziqiao__skill_hanwei031_1",
  ziqiao__skill_qun233_1 = "ziqiao__skill_qun233_1",
  [Wei.huangchu] = Wei.huangchu,
}

-- 按实际 TargetModSkill 回调查绕过条件，暗置的来源不会出现在公开标签上。
local bypassEffects = {
  ziqiao__crossbow_skill = { source = "ziqiao__crossbow", shown = true },
  ziqiao__skill_shu003_1 = { shown = true },
  ziqiao__skill_qun060_1 = { shown = true },
  ziqiao__skill_shu042_1 = { shown = true, black = true, prefix = "首张黑色【杀】" },
  ziqiao__skill_jin017_1 = { shown = true, target = true },
  ziqiao__skill_shuwei041_1 = { shown = true, target = true },
  ziqiao__bian_rules = { source = "ziqiao__skill_han023_1", target = true },
  global_slash_targetmod = { source = title },
}

local watched = {
  [tianyiWin] = true, [zhaxiang] = true, [SlashTiming.zhengyiDelta] = true,
  [SP.ANGUO_STATE] = true, [Quan.JUEYAN_SLASH_MARK] = true,
  [SP.XIACE_MINUS_MARK] = true, [SP.ZXC_SLASH_SPENT] = true, [SP.ZXC_SLASH_REFUND] = true,
  [Wei.kills] = true, ["ziqiao_han023_chujian-phase"] = true,
  ziqiao_zhoujun_slash = true, ["ziqiao_lujiang_shangjia_slash_bonus-phase"] = true, ["ziqiao_xuelu-turn"] = true,
}
local tempMarks = {
  slashResidue, slashBypass, MarkEnum.BypassTimesLimit, MarkEnum.BypassTimesLimitTo,
  MarkEnum.InvalidSkills, MarkEnum.UncompulsoryInvalidity, MarkEnum.PlayerRemoved,
}
for _, mark in ipairs(tempMarks) do
  watched[mark] = true
  for _, suffix in ipairs(MarkEnum.TempMarkSuffix) do watched[mark .. suffix] = true end
end

function M.watches(mark)
  return watched[mark] == true
end

function M.watchesSkill(skill)
  return bypassEffects[skill] ~= nil or limitSources[skill] ~= nil or skill == "ziqiao__skill_wu037_1"
end

local function bypassPrefix(mod, spec, room, player, slash)
  if spec.shown and not PublicSkills.isShown(player, mod:getSkeleton().name) then return end
  local card = spec.black and Fk:cloneCard(slash.name, Card.Spade, 1) or slash
  local phase = Player.HistoryPhase
  if not spec.target then
    if mod:bypassTimesCheck(player, card.skill, phase, card) then return spec.prefix or "" end
    return
  end
  local targets = table.filter(room:getPresentPlayers(), function(target)
    return target ~= player and mod:bypassTimesCheck(player, card.skill, phase, card, target)
  end)
  if #targets > 0 then return "对" .. Text.seats(targets) end
end

function M.forPlayer(player)
  local room = Fk:currentRoom()
  if not room or player:isRemoved() then return end

  local lines, details = {}, {}
  local function add(source, prefix, value, tone)
    local name = Fk:translate(source)
    table.insert(lines, { label = name .. " " .. prefix, value = value, tone = tone })
    table.insert(details, name .. " " .. prefix .. value)
  end
  local function addDelta(source, prefix, delta, positiveIsGain)
    if delta == 0 then return end
    add(source, prefix, Text.signedNumber(delta), (delta > 0) == positiveIsGain and "gain" or "loss")
  end

  local mods = room.status_skills[TargetModSkill] or {}
  local slash = Fk:cloneCard("ziqiao__slash")
  local xiace = player:getMark(SP.XIACE_MINUS_MARK)
  local knownDelta = 0
  local function addLimit(source, delta)
    knownDelta = knownDelta + delta
    addDelta(source, "上限", delta, true)
  end

  addLimit("ziqiao__skill_jin058_1", -xiace)
  addDelta("ziqiao__skill_shu042_1", "计次", -player:getMark(SP.ZXC_SLASH_REFUND), false)
  local zhengyi = player:getMark(SlashTiming.zhengyiDelta)
  addDelta("ziqiao__skill_han061_1", "计次", zhengyi, false)
  for _, mod in ipairs(mods) do
    local skeleton = mod:getSkeleton()
    local name = skeleton and skeleton.name
    local source = limitSources[name]
    if source then
      addLimit(source, mod:getResidueNum(player, slash.skill, Player.HistoryPhase, slash) or 0)
    elseif name == "ziqiao__wu_turn_effects" then
      addLimit(tianyi, player:getMark(tianyiWin))
      addLimit("ziqiao__skill_wu004_2", player:getMark(zhaxiang))
    elseif name == "ziqiao__sp_rules" then
      local delta = mod:getResidueNum(player, slash.skill, Player.HistoryPhase, slash) or 0
      addLimit("ziqiao__skill_wu037_1", delta + xiace)
    elseif name == "global_slash_targetmod" then
      addLimit("ziqiao__skill_shu009_1", player:getMark(slashResidue .. "-turn"))
    end
  end

  local limit = SlashTiming.regularLimit(player, slash)
  addDelta(title, "上限", limit - 1 - knownDelta, true)
  for _, mod in ipairs(mods) do
    local skeleton = mod:getSkeleton()
    local name = skeleton and skeleton.name
    local spec = bypassEffects[name]
    local prefix = spec and bypassPrefix(mod, spec, room, player, slash)
    if prefix then
      add(spec.source or name, prefix ~= "" and prefix .. " " or "", "无视次数", "gain")
    end
  end
  if player:hasMark(MarkEnum.BypassTimesLimit) then add(title, "", "无视次数", "gain") end
  local targets = table.filter(room:getPresentPlayers(), function(target)
    return target ~= player and target:hasMark(MarkEnum.BypassTimesLimitTo)
  end)
  if #targets > 0 then
    add(title, "对" .. Text.seats(targets) .. " ", "无视次数", "gain")
  end
  if #lines == 0 then return end

  local used = 0
  if room.current == player then
    local scope = player.phase == Player.Play and Player.HistoryPhase or Player.HistoryTurn
    used = player:usedCardTimes("slash", scope)
  end
  table.insert(lines, 1, { label = "用杀次数 ", value = tostring(used), tone = "base" })
  table.insert(details, 1, "用杀次数 " .. used)
  local x, y = used, math.max(0, limit)
  -- 阶段历史已含〖正一〗的调整。重置后再次用尽额度时，仍优先提示次数已满。
  local usedTone
  if zhengyi < 0 and (x == 0 or x < y) then
    usedTone = "gain"
  elseif x >= y or zhengyi > 0 then
    usedTone = "loss"
  end
  return {
    id = "slash_count", title = Fk:translate(title), value = ("%d/%d"):format(x, y),
    parameterized = true, description = table.concat(details, "\n"), tooltipLines = lines,
    valueParts = {
      { text = tostring(x), tone = usedTone },
      { text = "/" },
      { text = tostring(y), tone = y > 1 and "gain" or y < 1 and "loss" or nil },
    },
  }
end

return M
