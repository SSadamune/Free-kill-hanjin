local G = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_lord_grants"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Sources = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_sources"
local SameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
local M = {
  skill = "ziqiao__skill_em_han003_1",
  STATUS_MARK = "@ziqiao_zhongping_cards",
  defaults = { "ziqiao__skill_han034_1", "ziqiao__skill_han005_1", "ziqiao__skill_han051_1" },
}
local cardsMark, ownersMark = "ziqiao_zhongping_cards", "ziqiao_zhongping_holders"
local function gainMark(lord) return "ziqiao_zhongping_gains" .. lord.id .. "-turn" end

function M.cards(lord)
  if lord:getMark(cardsMark) == 0 then return table.simpleClone(M.defaults) end
  return lord:getTableMark(cardsMark)
end
function M.owners(lord) return lord:getTableMark(ownersMark) end
function M.holds(lord, who)
  return who and table.find(M.cards(lord), function(name) return M.owners(lord)[name] == who.id end) ~= nil
end
local function setHolders(room, lord, owners)
  local old = M.owners(lord)
  room:setPlayerMark(lord, ownersMark, next(owners) and owners or 0)
  for name, id in pairs(old) do
    if id ~= owners[name] then G.detach(room, room:getPlayerById(id), name, M.skill) end
  end
  for name, id in pairs(owners) do
    if id ~= old[name] then
      local p = room:getPlayerById(id)
      G.attach(room, p, name, M.skill, "ziqiao__yunei_quhengquan", lord)
      if old[name] and old[name] ~= lord.id then room:addTableMarkIfNeed(p, gainMark(lord), name) end
    end
  end
  for _, p in ipairs(room.players) do
    local held = {}
    for _, name in ipairs(M.cards(lord)) do
      if owners[name] == p.id then table.insert(held, name) end
    end
    local previous = p:getMark(M.STATUS_MARK)
    if #held == 0 then
      if previous ~= 0 then room:setPlayerMark(p, M.STATUS_MARK, 0) end
    elseif type(previous) ~= "table" or table.concat(previous, ",") ~= table.concat(held, ",") then
      room:setPlayerMark(p, M.STATUS_MARK, held)
    end
  end
end
function M.distribute(room, lord, holders)
  local cards, owners, seen = M.cards(lord), {}, {}
  if #holders ~= #cards then return false end
  for i, p in ipairs(holders) do
    if not p or p.dead or p:isRemoved() or seen[p.id] then return false end
    seen[p.id], owners[cards[i]] = true, p.id
  end
  setHolders(room, lord, owners)
  return true
end
function M.transfer(room, lord, from, to)
  local owners = M.owners(lord)
  if not M.holds(lord, from) or not M.holds(lord, to) then return end
  for name, id in pairs(owners) do if id == from.id then owners[name] = to.id end end
  setHolders(room, lord, owners)
end
function M.redraft(room, lord, added, removed, origin)
  local cards, owners = M.cards(lord), M.owners(lord)
  local origins = lord:getTableMark("ziqiao_zhongping_origins")
  origins[added] = origin
  table.insertIfNeed(cards, added)
  for _, name in ipairs(removed) do
    if name ~= added then
      table.removeOne(cards, name)
      owners[name] = nil
      origins[name] = nil
    end
  end
  room:setPlayerMark(lord, "ziqiao_zhongping_origins", next(origins) and origins or 0)
  room:setPlayerMark(lord, cardsMark, cards)
  setHolders(room, lord, owners)
end
function M.remove(room, lord)
  setHolders(room, lord, {})
  room:setPlayerMark(lord, cardsMark, 0)
  room:setPlayerMark(lord, "ziqiao_zhongping_origins", 0)
end
-- 暂定：只在刘宏与自己之间初始分配，未从第三人处取得卡，不满足第4项。
function M.collected(lord, to)
  local owners = M.owners(lord)
  if not M.holds(lord, to) then return false end
  local gained = to:getTableMark(gainMark(lord))
  if not table.find(gained, function(name) return owners[name] == to.id end) then return false end
  return table.every(M.cards(lord), function(name)
    local id = owners[name]
    return id == lord.id or id == to.id
  end)
end
-- 记录死亡时角色实际拥有的武将技能，含暗置牌及后天授予的技能。
function M.deathSkills(dead)
  local names = {}
  for _, sk in ipairs(dead:getAllSkills()) do
    if Sources.isGeneralSkill(sk, dead) then
      table.insertIfNeed(names, SameName.canonicalHistoryKey(sk:getSkeleton().name))
    end
  end
  for _, deputy in ipairs({false, true}) do
    if not Exchange.isRevealed(dead, deputy) then
      local name = Exchange.actualGeneral(dead, deputy)
      local general = Fk.generals[name]
      for _, id in ipairs(general and general:getSkillNameList(true) or {}) do
        if Exchange.cardProvidesSkill(dead.room, name, id) then table.insertIfNeed(names, id) end
      end
    end
  end
  return names
end
function M.unlabelled(dead, lord)
  local out = {}
  for _, name in ipairs(dead.tag.ziqiao_gezhi_candidates or M.deathSkills(dead)) do
    local sk = Fk.skill_skels[name]
    -- 汉晋的君主技、轮次技等牌面标签不一定登记为同名引擎标签。
    local text = Fk:translate(":" .. name, "zh_CN")
    if sk and #sk.tags == 0 and not text:match("^[^，。]+技，")
      and not table.contains(M.cards(lord), name) then
      table.insertIfNeed(out, name)
    end
  end
  return out
end
return M
