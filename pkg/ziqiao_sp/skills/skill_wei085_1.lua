-- WEI085 田豫 · 扫狄
-- 每回合限一次，你使用【杀】或普通锦囊牌指定唯一目标时，
-- 你可以令你与其一条最短路径上的任意名角色也成为目标（无距离限制）。
local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei085_1",
}
skill.ziqiaoImplemented = true

--- 计算从 from 到 target 的最短座次路径中间角色列表（不含端点）；
--- 返回 { cwLegalIds, ccwLegalIds }（若只有唯一最短路径，则另一侧为空表）。
local function shortestLegalPaths(room, use, from, target)
  if from == nil or target == nil or from == target then return {}, {} end
  local cw, ccw = {}, {}
  local cur = from:getNextAlive(false)
  while cur ~= nil and cur ~= from and cur ~= target do
    table.insert(cw, cur)
    cur = cur:getNextAlive(false)
  end
  cur = from:getLastAlive(false)
  while cur ~= nil and cur ~= from and cur ~= target do
    table.insert(ccw, cur)
    cur = cur:getLastAlive(false)
  end
  local useCw = #cw <= #ccw
  local useCcw = #ccw <= #cw
  local function filterIds(path)
    local ids = {}
    for _, p in ipairs(path) do
      if SP.present(p) and not table.contains(use.tos or {}, p)
        and ExtraTargets.targetLegal(room, use, p, { bypass_distance = true }) then
        table.insert(ids, p.id)
      end
    end
    return ids
  end
  return useCw and filterIds(cw) or {}, useCcw and filterIds(ccw) or {}
end

skill:addEffect(fk.AfterCardTargetDeclared, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) or not SP.present(player) then
      return false
    end
    if player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then return false end
    if data == nil or data.card == nil or #(data.tos or {}) ~= 1 then return false end
    if data.card.trueName ~= "slash" and not data.card:isCommonTrick() then return false end
    local cw, ccw = shortestLegalPaths(player.room, data, player, data.tos[1])
    return #cw > 0 or #ccw > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local cw, ccw = shortestLegalPaths(room, data, player, data.tos[1])
    if #cw == 0 and #ccw == 0 then return false end
    local ok, dat = room:askToUseActiveSkill(player, {
      skill_name = "#ziqiao__skill_wei085_1_select",
      prompt = "#ziqiao__skill_wei085_1-choose:::" .. data.card:toLogString(),
      cancelable = true,
      no_indicate = false,
      extra_data = { skillName = skill.name, cw = cw, ccw = ccw },
    })
    if ok and dat and dat.targets and #dat.targets > 0 then
      event:setCostData(self, { tos = dat.targets })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local tos = (event:getCostData(self) or {}).tos or {}
    if #tos == 0 then return end
    local rule = ExtraTargets.ruleFor(data.card)
    for _, main in ipairs(tos) do
      if SP.present(main) and not table.contains(data.tos or {}, main)
        and ExtraTargets.targetLegal(room, data, main, { bypass_distance = true }) then
        if rule ~= nil and rule.sub_candidates ~= nil then
          local subs = ExtraTargets.subCandidates(room, data, main)
          if #subs > 0 then
            local subChosen = room:askToChoosePlayers(player, {
              min_num = 1,
              max_num = 1,
              targets = subs,
              skill_name = skill.name,
              prompt = "#ziqiao__skill_wei085_1-sub:" .. main.id,
              cancelable = false,
            })
            if subChosen and subChosen[1] then
              data:addTarget(main, { subChosen[1] })
            end
          elseif rule.allow_no_sub then
            data:addTarget(main)
            data.subTos[#data.tos] = {}
          end
        else
          data:addTarget(main)
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei085_1_select"] = "扫狄",
  ["#ziqiao__skill_wei085_1-choose"] = "扫狄：选择你与目标间一条最短路径上的任意名角色也成为%arg的目标",
  ["#ziqiao__skill_wei085_1-sub"] = "扫狄：为新增目标 %src 选择合法副目标",
}

return skill
