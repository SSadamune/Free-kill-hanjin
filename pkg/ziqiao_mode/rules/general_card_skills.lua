-- 明确由武将牌获得的后天技能：每房间、每张牌记录，不修改全局将牌定义。
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local M = {}
M.TAG="ziqiao_general_card_skills_v1"
M.SOURCE="ziqiao__general_card_skill_source"
local HIDDEN="ziqiao_general_card_skills_hidden"
local SYNCING="ziqiao_general_card_skills_syncing"
local listeners={}
local primarySource = function() return true end

function M.setPrimarySourceFilter(filter)
  primarySource = filter
end
local function data(room,create)
  local value=room:getTag(M.TAG)
  if type(value)~="table" then
    value={}
    if create then room:setTag(M.TAG,value) end
  end
  return value
end
function M.addChangeListener(fn)
  assert(type(fn)=="function")
  table.insertIfNeed(listeners,fn)
  return fn
end
function M.skills(room,generalName)
  local entry=data(room,false)[generalName]
  return entry and table.simpleClone(entry.skills) or {}
end
function M.provides(room,generalName,skillName)
  return table.contains(M.skills(room,generalName),skillName)
end
local function actual(player,deputy)
  local name=deputy and player.deputyGeneral or player.general
  if name=="anjiang" then return player:getMark(deputy and "__heg_deputy" or "__heg_general") end
  return name
end
local function printedAt(player,skillName,hiddenOnly)
  for _,deputy in ipairs({false,true}) do
    local public=deputy and player.deputyGeneral or player.general
    local general=Fk.generals[actual(player,deputy)]
    if general and (not hiddenOnly or public=="anjiang")
      and table.contains(general:getSkillNameList(true),skillName) then return true end
  end
  return false
end
local function otherSource(player,skill,source)
  if table.contains(player.player_skills,skill) then return true end
  for key,list in pairs(player.derivative_skills) do
    if key~=source and table.contains(list,skill) then return true end
  end
  return false
end
--- 撤回这一份派生来源。角色仍有同名来源时，保留关联技能及无效状态。
function M.detachSource(room,player,name,source,noTrigger)
  local skill=Fk.skills[name]
  local list=player.derivative_skills[source]
  if not list or not table.contains(list,skill) then return end
  require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards").endGrant(player, source.name, name)
  if otherSource(player,skill,source) then
    table.removeOne(list,skill)
    if #list==0 then player.derivative_skills[source]=nil end
    require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills").syncGrants(player,skill)
    require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.derived_skills").prune(player)
  else
    room:handleAddLoseSkills(player,"-"..name,source,false,noTrigger or false)
  end
end
function M.grant(room,generalName,skillName)
  local E=require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
  assert(Fk.generals[generalName] and not E.isSoldier(generalName),"Expected a general card")
  assert(Fk.skills[skillName],"Unknown card-bound skill")
  local all=data(room,true)
  all[generalName]=all[generalName] or {skills={}}
  table.insertIfNeed(all[generalName].skills,skillName)
  room:setTag(M.TAG,all)
  M.sync(room)
end
function M.revoke(room,generalName,skillName)
  local all=data(room,false)
  if not all[generalName] then return end
  if not table.removeOne(all[generalName].skills,skillName) then return end
  local printed = Fk.generals[generalName]:getSkillNameList(true)
  if not table.contains(printed, skillName) then
    require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards").endCard(room, generalName, skillName)
  end
  if #all[generalName].skills==0 then all[generalName]=nil end
  room:setTag(M.TAG,all)
  M.sync(room)
end
-- 位置交换的牌技列表仍包含后天技能；真实授予由本模块的独立来源统一管理。
function M.manages(player,name)
  for _,deputy in ipairs({false,true}) do
    if M.provides(player.room,actual(player,deputy),name) then return true end
  end
  return false
end
function M.sync(room)
  if not room or room:getTag(SYNCING) then return end
  if type(room:getTag(M.TAG))~="table" and type(room:getTag(HIDDEN))~="table" then
    for _,fn in ipairs(listeners) do fn(room) end
    return
  end
  M.installRevealAdapter()
  local source=assert(Fk.skills[M.SOURCE],"Missing pre-registered card-skill source")
  local E=require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
  room:setTag(SYNCING,true)
  local ok,err=pcall(function()
    local previous=room:getTag(HIDDEN) or {}
    local nextHidden={}
    for _,player in ipairs(room.players) do
      local desired,hidden={},{}
      if not player.dead then
        for _,deputy in ipairs({false,true}) do
          local name=actual(player,deputy)
          local shown=(deputy and player.deputyGeneral or player.general)~="anjiang"
          for _,skillName in ipairs(M.skills(room,name)) do
            local skill=Fk.skills[skillName]
            local wrong=(deputy and skill:hasTag(Skill.MainPlace))
              or (not deputy and skill:hasTag(Skill.DeputyPlace))
            if not wrong and E.cardProvidesSkill(room,name,skillName)
              and primarySource(player, name, skillName) then
              if shown then desired[skillName]=true else hidden[skillName]=true end
            end
          end
        end
      end
      local prior=table.simpleClone(player.derivative_skills[source] or {})
      for _,skill in ipairs(prior) do
        if not desired[skill.name] then M.detachSource(room,player,skill.name,source) end
      end
      for name in pairs(previous[player.id] or {}) do
        if not hidden[name] and not printedAt(player,name,true) and player:isFakeSkill(name) then
          player:prelightSkill(name,false)
          player:loseFakeSkill(name)
        end
      end
      for name in pairs(desired) do
        if player:isFakeSkill(name) then
          player:prelightSkill(name,false)
          player:loseFakeSkill(name)
        end
        local skill=Fk.skills[name]
        if not table.contains(player.derivative_skills[source] or {},skill) then
          if player:hasSkill(name,true,true) then player:addSkill(skill,source)
          else room:handleAddLoseSkills(player,name,source,false,false) end
        end
      end
      for name in pairs(hidden) do
        if not desired[name] and not otherSource(player,Fk.skills[name],source) then
          if not player:isFakeSkill(name) then player:addFakeSkill(name) end
        end
      end
      nextHidden[player.id]=hidden
    end
    room:setTag(HIDDEN,nextHidden)
  end)
  room:setTag(SYNCING,nil)
  if not ok then error(err,0) end
  for _,fn in ipairs(listeners) do fn(room) end
end
-- 所有原生技能发动入口仍调用 revealBySkillName；补齐其对后天附将技能的识别。
local function acquiredRevealPosition(player, name)
  local E = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
  for _, deputy in ipairs({ false, true }) do
    local public = deputy and player.deputyGeneral or player.general
    local generalName = actual(player, deputy)
    if public == "anjiang" and M.provides(player.room, generalName, name)
      and E.cardProvidesSkill(player.room, generalName, name) then
      return deputy
    end
  end
end

function M.revealPosition(player, name)
  local sameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
  if sameName.roleOwnsName(player, name) then return end
  local instancePosition = sameName.revealPosition(player, name)
  if instancePosition ~= nil then return instancePosition end
  local deputy = acquiredRevealPosition(player, name)
  if deputy ~= nil then return deputy end
  for _, slot in ipairs({ false, true }) do
    local public = slot and player.deputyGeneral or player.general
    local general = Fk.generals[actual(player, slot)]
    if public == "anjiang" and general and table.contains(general:getSkillNameList(true), name) then
      return slot
    end
  end
end

-- 只在技能实际发动时处理。武将牌来源沿用明置前的选势力请求，角色直接
-- 获得的技能没有要明置的来源，此时须另行声明，不能按选将占位值结算。
local precheck = {
  ziqiao__skill_qun013_2 = true, -- 〖雄异〗
  ziqiao__skill_shu023_1 = true, -- 〖将略〗
  ziqiao__skill_qun024_1 = true, -- 〖穿心〗
}

function M.installRevealAdapter()
  local ServerPlayer=require "ltk.server.serverplayer"
  if ServerPlayer.__ziqiao_card_skills then return end
  ServerPlayer.__ziqiao_card_skills=true
  local original=ServerPlayer.revealBySkillName
  ServerPlayer.revealBySkillName=function(player,name)
    if Modes.inRoom(player.room) then
      local effect=Fk.skills[name]
      local root=effect and effect:getSkeleton().name or name
      if precheck[root] and player.kingdom == "unknown" and M.revealPosition(player, root) == nil then
        local pending = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom").options(player.room, player)
        if pending then
          require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension").determineForEffect(player.room, player, pending)
        end
      end
      local sameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
      if sameName.roleOwnsName(player, root) then return end
      local deputy = sameName.revealPosition(player, root)
      if deputy == nil then deputy = acquiredRevealPosition(player, root) end
      if deputy ~= nil then
        player:revealGeneral(deputy)
        return
      end
    end
    return original(player,name)
  end
end
return M
