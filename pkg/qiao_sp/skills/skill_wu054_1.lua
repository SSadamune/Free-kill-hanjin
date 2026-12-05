-- WU054 张温 · 合异
-- 锁定技，你的每个“出牌阶段限一次”技能均与合纵共用次数。
-- 支持两个方向互借次数（借合纵重用已用尽的出限一技能；借未用的出限一技能额外合纵），
-- 且在最终选牌/选目标确认前取消时不消耗所选来源次数；不支持两个非合纵技能直接互借。
local ActiveSkillLimits = require "packages.qiao.pkg.qiao_mode.rules.active_skill_limits"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill {
  name = "qiao__skill_wu054_1",
  tags = { Skill.Compulsory },
}
skill.qiaoImplemented = true

local ALLIANCE = "qiao__alliance"

local function mainEffectName(name)
  return string.format("#%s_main_skill", name)
end

local function isUsedThisPhase(player, name)
  return player:usedSkillTimes(name, Player.HistoryPhase) > 0
    or player:usedEffectTimes(name, Player.HistoryPhase) > 0
end

local function getPhaseHistory(player, name)
  return player:usedSkillTimes(name, Player.HistoryPhase),
    player:usedEffectTimes(name, Player.HistoryPhase)
end

local function setPhaseHistory(player, name, skillNum, effectNum)
  player:setSkillUseHistory(name, skillNum, Player.HistoryPhase)
  player:setSkillUseHistory(mainEffectName(name), effectNum, Player.HistoryPhase)
end

local function spendPhaseOnce(player, name)
  player:addSkillUseHistory(name, 1)
  player:addSkillUseHistory(mainEffectName(name), 1)
end

local function isEligibleOnceInPlay(player, sk)
  if sk == nil or sk.name == ALLIANCE or sk.name == skill.name then return false end
  local skel = sk:getSkeleton()
  if skel == nil or skel.name ~= sk.name then return false end
  if not (sk:isInstanceOf(ActiveSkill) or sk:isInstanceOf(ViewAsSkill)) then return false end
  if not player:hasShownSkill(sk.name) or not sk:isEffectable(player) then return false end
  if not ActiveSkillLimits.declaresOnceInPlayPhase(sk, player) then return false end

  local descKey = ":" .. sk.name
  local desc = Fk:translate(descKey)
  local hasDesc = type(desc) == "string" and desc ~= descKey
  if hasDesc and desc:find("每阶段限一次", 1, true) and not desc:find("出牌阶段限一次", 1, true) then
    return false
  end

  local rawDecl = (sk.max_use_time and sk.max_use_time[Player.HistoryPhase])
    or (skel.max_use_time and skel.max_use_time[Player.HistoryPhase])
  if type(rawDecl) == "function" then
    if not (sk.qiaoBasePlayOnce or skel.qiaoBasePlayOnce
      or (hasDesc and desc:find("出牌阶段限一次", 1, true))) then
      return false
    end
  end
  return true
end

local function collectEligibleSkills(player)
  local list, seen = {}, {}
  for _, sk in ipairs(player:getAllSkills()) do
    if sk and not seen[sk.name] and isEligibleOnceInPlay(player, sk) then
      seen[sk.name] = true
      table.insert(list, sk)
    end
  end
  return list
end

--- 在不触发网络广播的前提下，探测若将某技能本阶段历史归零时当前能否发动。
local function canUseIfFresh(player, sk)
  if sk == nil then return false end
  local hist = player.skillUsedHistory
  if type(hist) ~= "table" then return false end
  local name = sk.name
  local mname = mainEffectName(name)
  local oldSkill, oldMain = hist[name], hist[mname]
  hist[name] = { 0, 0, 0, 0 }
  hist[mname] = { 0, 0, 0, 0 }
  local ok, result = pcall(function()
    if sk:isInstanceOf(ViewAsSkill) then
      return sk:enabledAtPlay(player) == true
    end
    return sk:canUse(player) == true
  end)
  hist[name] = oldSkill
  hist[mname] = oldMain
  return ok and result == true
end

local function availableOptions(player)
  local eligible = collectEligibleSkills(player)
  local alliance = Fk.skills[ALLIANCE]
  local allianceUsed = isUsedThisPhase(player, ALLIANCE)
  local donors, reusables = {}, {}
  for _, sk in ipairs(eligible) do
    if isUsedThisPhase(player, sk.name) then
      if not allianceUsed and canUseIfFresh(player, sk) then
        table.insert(reusables, sk.name)
      end
    else
      table.insert(donors, sk.name)
    end
  end
  local canBorrowAlliance = #donors > 0 and alliance ~= nil and canUseIfFresh(player, alliance)
  return canBorrowAlliance, donors, reusables
end

skill:addEffect("active", {
  anim_type = "support",
  prompt = "#qiao__skill_wu054_1-prompt",
  card_num = 0,
  target_num = 0,
  can_use = function(self, player)
    if player == nil or player.phase ~= Player.Play or not SP.present(player) then
      return false
    end
    local canAlliance, _, reusables = availableOptions(player)
    return canAlliance or #reusables > 0
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    if not SP.present(player) or player.phase ~= Player.Play then return end
    local canAlliance, donors, reusables = availableOptions(player)
    local choices = {}
    if canAlliance then
      table.insert(choices, ALLIANCE)
    end
    for _, name in ipairs(reusables) do
      table.insert(choices, name)
    end
    if #choices == 0 then return end
    table.insert(choices, "Cancel")

    local choice = room:askToChoice(player, {
      choices = choices,
      skill_name = skill.name,
      prompt = "#qiao__skill_wu054_1-choice",
    })
    if not choice or choice == "Cancel" then return end

    if choice == ALLIANCE then
      local donorChoices = table.simpleClone(donors)
      table.insert(donorChoices, "Cancel")
      local donor = room:askToChoice(player, {
        choices = donorChoices,
        skill_name = skill.name,
        prompt = "#qiao__skill_wu054_1-donor",
      })
      if not donor or donor == "Cancel" or not table.contains(donors, donor) then return end

      local sOld, mOld = getPhaseHistory(player, ALLIANCE)
      setPhaseHistory(player, ALLIANCE, 0, 0)
      room:setPlayerMark(player, SP.HEYI_BORROWING_MARK, 1)
      local ok, dat = room:askToUseActiveSkill(player, {
        skill_name = ALLIANCE,
        cancelable = true,
        skip = true,
        prompt = "#qiao__skill_wu054_1-use_alliance:::" .. Fk:translate(donor),
      })
      setPhaseHistory(player, ALLIANCE, sOld, mOld)
      if not ok or not dat then
        room:setPlayerMark(player, SP.HEYI_BORROWING_MARK, 0)
        return
      end
      spendPhaseOnce(player, donor)
      room:notifySkillInvoked(player, ALLIANCE)
      local allianceSkill = Fk.skills[ALLIANCE]
      local execOk, err = pcall(function()
        allianceSkill:onUse(room, {
          from = player,
          cards = dat.cards or {},
          tos = dat.targets or {},
          interaction_data = dat.interaction,
        })
      end)
      room:setPlayerMark(player, SP.HEYI_BORROWING_MARK, 0)
      if not execOk then error(err, 0) end
      return
    end

    if isUsedThisPhase(player, ALLIANCE) then return end
    local targetSkill = Fk.skills[choice]
    if targetSkill == nil or not table.contains(reusables, choice) then return end

    local sOld, mOld = getPhaseHistory(player, choice)
    setPhaseHistory(player, choice, 0, 0)
    local ok, dat = room:askToUseActiveSkill(player, {
      skill_name = choice,
      cancelable = true,
      skip = true,
      prompt = "#qiao__skill_wu054_1-reuse:::" .. Fk:translate(choice),
    })
    setPhaseHistory(player, choice, sOld, mOld)
    if not ok or not dat then return end

    spendPhaseOnce(player, ALLIANCE)
    if targetSkill.interaction then
      targetSkill.interaction.data = dat.interaction
    end
    local use_data = {
      from = player,
      cards = dat.cards or {},
      tos = dat.targets or {},
      interaction_data = dat.interaction,
    }
    if targetSkill:isInstanceOf(ViewAsSkill) then
      local card = targetSkill:viewAs(player, use_data.cards)
      if card ~= nil then
        local use = targetSkill:onUse(room, use_data, card)
        if type(use) == "table" then
          room:useCard(use)
        end
      end
    else
      room:notifySkillInvoked(player, choice)
      player:broadcastSkillInvoke(choice)
      targetSkill:onUse(room, use_data)
    end
  end,
})

Fk:loadTranslationTable {
  ["#qiao__skill_wu054_1-prompt"] = "合异：借用合纵与“出牌阶段限一次”技能之间的次数",
  ["#qiao__skill_wu054_1-choice"] = "合异：选择要借用次数发动的技能或合纵",
  ["#qiao__skill_wu054_1-donor"] = "合异：选择要消耗本阶段次数的“出牌阶段限一次”技能以执行合纵",
  ["#qiao__skill_wu054_1-use_alliance"] = "合异：消耗〖%arg〗的次数执行合纵（取消则保留该技能次数）",
  ["#qiao__skill_wu054_1-reuse"] = "合异：消耗合纵次数再次发动〖%arg〗（取消则保留合纵次数）",
}

return skill
