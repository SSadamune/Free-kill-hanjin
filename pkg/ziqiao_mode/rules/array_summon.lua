-- 汉晋阵法召唤。来源同步只发布明置将牌上的阵法技；选择亮将只在服务端进行。
local H = require "packages.hegemony.util"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Deferred = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local M = { skill = "ziqiao__array_summon", labels = { formation = "ziqiao_array_formation", siege = "ziqiao_array_siege" } }

local sourcesMark = "ziqiao_array_summon_sources"
local types = {
  ziqiao__skill_wu086_2 = "formation", -- 吴景·风扬
  ziqiao__skill_weihan088_2 = "formation", -- 鲁芝
  ziqiao__skill_qunhan026_2 = "formation",
  ziqiao__skill_wei018_2 = "formation", -- 曹洪·鹤翼
  ziqiao__skill_shu012_2 = "formation", -- 姜维·天覆
  ziqiao__skill_qun024_2 = "formation", -- 张任·龙飞
  ziqiao__skill_han014_2 = "siege",     -- 朱儁·虎翼
  ziqiao__skill_wu017_2 = "siege",      -- 蒋钦·鸟翔
  ziqiao__skill_jin023_2 = "siege",     -- 马隆·锥形
  ziqiao__skill_wei085_2 = "formation", -- 田豫·圆阵
  ziqiao__skill_wei067_2 = "formation", -- 郝昭·冲轭
  ziqiao__skill_qun063_2 = "formation", -- 审配·率然
}

function M.watchesSkill(name)
  return types[name] ~= nil
end

function M.kind(name)
  return types[name]
end

function M.sync(room)
  if not Modes.inRoom(room) then return end
  for _, player in ipairs(room.players) do
    local sources = {}
    for _, deputy in ipairs({false, true}) do
      if Exchange.isRevealed(player, deputy) then
        local general = Exchange.publicGeneral(player, deputy)
        for _, name in ipairs(Exchange.positionSkills(general, deputy, false, false, room)) do
          if types[name] and Exchange.cardProvidesSkill(room, general, name) then
            table.insertIfNeed(sources, name)
          end
        end
      end
    end
    local previous = player:getTableMark(sourcesMark)
    if table.concat(previous, "|") ~= table.concat(sources, "|") then
      room:setPlayerMark(player, sourcesMark, #sources > 0 and sources or 0)
      if (#previous == 0) ~= (#sources == 0) then
        room:handleAddLoseSkills(player, #sources > 0 and M.skill or "-" .. M.skill, nil, false, true)
      end
    end
  end
end

local function canRecruit(room, player, kingdom)
  kingdom = kingdom or player.kingdom
  if player.dead or player:isRemoved() or kingdom == "unknown" or kingdom == "wild" then
    return false
  end
  -- 首次明置的势力人数含死亡和暂时移出的角色。十人局第五人起转野。
  local count = 0
  local limit = #room.players == 10 and 4 or #room.players // 2
  for _, other in ipairs(room.players) do
    if other == player or other.kingdom == kingdom then count = count + 1 end
  end
  return count < limit
end

-- 每次从发动者沿当前座次重新寻找，亮将引起的移出、死亡或势力变化即时生效。
local function candidate(player, kind, step, compare)
  compare = compare or H.compareKingdomWith
  local other = step(player)
  if kind == "siege" then
    if not compare(player, other, true) then return end
    other = step(other)
  else
    while other ~= player and compare(player, other) do
      other = step(other)
    end
  end
  if other ~= player and other.kingdom == "unknown" then return other end
end

local directions = {
  function(p) return p:getNextAlive() end,
  function(p) return p:getLastAlive() end,
}

-- 明置前只预演公开座次与人数，不探查受邀者的暗置武将牌。
function M.hasCandidate(room, player, kind, kingdom, compare)
  return canRecruit(room, player, kingdom) and
    (candidate(player, kind, directions[1], compare) or candidate(player, kind, directions[2], compare)) ~= nil
end

-- 点击前后两端共用的公开查询，全暗角色选了哪两张将牌不影响按钮。
function M.choices(room, player)
  local choices = {}
  if room.current ~= player or player.phase ~= Player.Play then return choices end
  for _, source in ipairs(player:getTableMark(sourcesMark)) do
    local kind = types[source]
    if player:hasShownSkill(source) and not table.contains(choices, kind)
      and M.hasCandidate(room, player, kind) then
      table.insert(choices, kind)
    end
  end
  return choices
end

local function respond(room, target, player, kind)
  -- 延迟确定势力时，双暗角色按全部候选势力参与响应；响应后以发动者的
  -- 势力完成本次确定，不再单独询问。已确定势力或旧规则沿用原标记。
  local choices = {}
  local main = "revealMain:::" .. target:getMark("__heg_general")
  local deputy = "revealDeputy:::" .. target:getMark("__heg_deputy")
  local eligible = target:getMark("__heg_kingdom") == player.kingdom
    or Deferred.includes(target, player.kingdom)
  local function cardEligible(isDeputy)
    if Deferred.pending(target) then
      return Deferred.includes(target, player.kingdom)
        and Deferred.cardSupports(target, isDeputy, player.kingdom)
    end
    return target:getMark("__heg_kingdom") == player.kingdom
  end
  if eligible then
    if target.general == "anjiang" and target:getMark("__heg_wild") ~= 1
      and cardEligible(false) and not target:prohibitReveal() then
      table.insert(choices, main)
    end
    if target.deputyGeneral == "anjiang" and cardEligible(true)
      and not target:prohibitReveal(true) then
      table.insert(choices, deputy)
    end
  end
  local prompt = (#choices == 0 and "#ziqiao_array_pass_" or "#ziqiao_array_respond_") .. kind
  if #choices == 2 then table.insert(choices, "revealAll") end
  table.insert(choices, "Cancel")
  -- 上游 askToRevealGenerals 使用不可取消的请求，超时可能随机亮将。
  -- 公开座次命中的人均收到私有选择，以免公开的思考读条泄露暗将势力。
  local choice = room:askToChoice(target, {
    skill_name = M.skill, choices = choices, all_choices = choices, cancelable = true,
    -- v0.5.28 的紧凑单选框会隐藏标题，召唤人及阵法须始终对响应者可见。
    detailed = true, prompt = prompt .. ":" .. player.id,
  })
  if choice == main then Deferred.revealAs(target, false, player.kingdom)
  elseif choice == deputy then Deferred.revealAs(target, true, player.kingdom)
  elseif choice == "revealAll" then Deferred.revealGeneralsAs(target, player.kingdom)
  else return false end
  return H.compareKingdomWith(target, player)
end

function M.resolve(room, player, kind)
  if not table.contains(M.choices(room, player), kind) then return end
  local asked = {}
  for _, step in ipairs(directions) do
    while canRecruit(room, player) do
      local target = candidate(player, kind, step)
      if not target or asked[target] then break end
      asked[target] = true
      if not respond(room, target, player, kind) or kind == "siege" then break end
    end
  end
end

return M
