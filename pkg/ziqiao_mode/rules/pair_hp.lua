-- 单独阴阳鱼数以半格为单位，开局修正记录在本局的武将牌上。
-- 普通武将牌在本局以其程序 ID 标识，交换时直接沿用该牌的记录。
-- 开局未被选中的武将牌按牌面取值，无需在变更或升变时补记。
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"

local M = {}
local OPENING_FISH = "ziqiao_opening_single_fish"

--- 应期（WEI002/JIN009 同名同文锁定技）的唯一技能 ID。两版司马懿引用同一
--- 技能，不按武将来源另设识别项；君主版/效忠版若沿用同一技能名，也一并识别。
M.YINGQI_SKILLS = {
  ["ziqiao__skill_wei002_3"] = true,
}

--- 应期的半格修正值：☯️+2。
M.YINGQI_HALF = 2

--- 金契（SHUXXX 夏侯岚锁定技：若配将为女性，☯️+2）。
M.JINQI_SKILLS = {
  ["ziqiao__skill_shuxxx_2"] = true,
}
M.JINQI_HALF = 2

local function skillList(general)
  if type(general.getSkillNameList) == "function" then
    return general:getSkillNameList()
  end
  return general.skills or {}
end

---@param generalName string?
---@return boolean
function M.has_yingqi(generalName)
  if type(generalName) ~= "string" or generalName == "" then return false end
  local general = Fk.generals[generalName]
  if general == nil then return false end
  for _, name in ipairs(skillList(general)) do
    if M.YINGQI_SKILLS[name] then return true end
  end
  return false
end

---@param generalName string?
---@return boolean
function M.has_jinqi(generalName)
  if type(generalName) ~= "string" or generalName == "" then return false end
  local general = Fk.generals[generalName]
  if general == nil then return false end
  for _, name in ipairs(skillList(general)) do
    if M.JINQI_SKILLS[name] then return true end
  end
  return false
end

---@param generalName string|table?
---@return boolean
function M.is_female(generalName)
  local general = type(generalName) == "table" and generalName or Fk.generals[generalName]
  return general ~= nil and general.gender == General.Female
end

--- 一个位置（主将或副将）的体力贡献，单位半格。
---@param generalName string
---@param adjustmentKey string
---@return integer?
local function position_half(generalName, adjustmentKey)
  local general = Fk.generals[generalName]
  if general == nil then return nil end
  return general.maxHp + (general[adjustmentKey] or 0)
end

--- 不含☯️修正的半格合计，供对照与测试。
---@param main string
---@param deputy string
---@return integer?
function M.base_half_hp(main, deputy)
  local a = position_half(main, "mainMaxHpAdjustedValue")
  local b = position_half(deputy, "deputyMaxHpAdjustedValue")
  if a == nil or b == nil then return nil end
  return a + b
end

--- 牌面多势力：牌面左上角多个势力字（kingdom + subkingdom）。与禁选无关。
--- 正式流程传武将名；也接受 General 形态的对象以便纯规则核对。
---@param generalName string|table
---@return boolean
function M.is_multi_faction(generalName, room)
  local general = type(generalName) == "table" and generalName or Fk.generals[generalName]
  return general ~= nil and (#Ban.affiliations(general) > 1
    or (M.is_guest(generalName, room) and #Guest.guestKingdoms(generalName) > 1))
end

--- 按本局选将解析判断客籍已经生效。
---@param generalName string
---@return boolean
function M.is_guest(generalName, room)
  if room == nil or type(generalName) ~= "string" then return false end
  if room:getBanner("ziqiao_selection_finished") then return Guest.enteredAsGuest(room, generalName) end
  return Guest.isGuest(room, generalName)
end

--- 配将是否满足应期条件（多势力或客将）。
---@param generalName string|table
---@return boolean
function M.qualifies(generalName, room)
  return M.is_multi_faction(generalName, room) or M.is_guest(generalName, room)
end

function M.yingqiBonus(general, partner, room)
  return M.has_yingqi(general) and M.qualifies(partner, room) and M.YINGQI_HALF or 0
end

function M.jinqiBonus(general, partner)
  return M.has_jinqi(general) and M.is_female(partner) and M.JINQI_HALF or 0
end

function M.pairFishBonus(general, partner, room)
  return M.yingqiBonus(general, partner, room) + M.jinqiBonus(general, partner)
end

--- 只计算开局应期／金契修正。
---@param main string?
---@param deputy string?
---@return integer
function M.yinyang(main, deputy, room)
  return M.pairFishBonus(main, deputy, room) + M.pairFishBonus(deputy, main, room)
end

local function opening_fish(main, deputy, room)
  local a = position_half(main, "mainMaxHpAdjustedValue")
  local b = position_half(deputy, "deputyMaxHpAdjustedValue")
  if a == nil or b == nil then return a, b end
  return a + M.pairFishBonus(main, deputy, room), b + M.pairFishBonus(deputy, main, room)
end

--- 服务端读取本局武将牌的单独阴阳鱼数。无房间数据时可读取印刷值。
function M.single_fish(generalName, room)
  local locked = room and room:getTag(OPENING_FISH)
  local general = Fk.generals[generalName]
  return (locked and locked[generalName]) or (general and general.maxHp)
end

local function pair_fish(main, deputy, room)
  if room and room:getTag(OPENING_FISH) then
    return M.single_fish(main, room), M.single_fish(deputy, room)
  end
  return opening_fish(main, deputy, room)
end

--- 含☯️修正的半格合计。
---@param main string
---@param deputy string
---@return integer?
function M.half_hp(main, deputy, room)
  local a, b = pair_fish(main, deputy, room)
  return a and b and a + b
end

local function doubleHeavyPair(main, a, b)
  -- 双五鱼开局才预留两枚阴阳鱼。君主版仅在局中升变或继位时入场。
  return a == 5 and b == 5 and not Versions.is_lord(main)
end

--- 组合体力上限。双 2.5 贡献组合保留一格给双亮时的两枚阴阳鱼。
---@param main string
---@param deputy string
---@return integer?
function M.max_hp(main, deputy, room)
  local a, b = pair_fish(main, deputy, room)
  if a == nil or b == nil then return nil end
  return (a + b) // 2 - (doubleHeavyPair(main, a, b) and 1 or 0)
end

--- 双亮待领的阴阳鱼数量，通常为余下的半格，双 2.5 组合为两枚。
---@param main string
---@param deputy string
---@return integer
function M.half_left(main, deputy, room)
  local a, b = pair_fish(main, deputy, room)
  if a == nil or b == nil then return 0 end
  return doubleHeavyPair(main, a, b) and 2 or (a + b) % 2
end

--- 实际主将：明置时看牌面，暗置时看选将记录。
---@param player ServerPlayer?
---@return string?
function M.actual_main(player)
  if player == nil then return nil end
  if player.general and player.general ~= "anjiang" then return player.general end
  local mark = player:getMark("__heg_general")
  return type(mark) == "string" and mark ~= "" and mark or nil
end

--- 实际副将：明置时看牌面，暗置时看选将记录。
---@param player ServerPlayer?
---@return string?
function M.actual_deputy(player)
  if player == nil then return nil end
  if player.deputyGeneral and player.deputyGeneral ~= "anjiang" then return player.deputyGeneral end
  local mark = player:getMark("__heg_deputy")
  return type(mark) == "string" and mark ~= "" and mark or nil
end

--- 选将完成后记录每张开局武将牌的实际半格数。
function M.lock_opening(room)
  local locked = {}
  for _, player in ipairs(room.players) do
    local main, deputy = M.actual_main(player), M.actual_deputy(player)
    local a, b = opening_fish(main, deputy, room)
    if a ~= nil then locked[main] = a end
    if b ~= nil then locked[deputy] = b end
  end
  room:setTag(OPENING_FISH, locked)
end

--- 引擎开局广播后，应用已锁定的体力上限及待领阴阳鱼。
---@param room Room
---@param player ServerPlayer
---@return boolean @ 是否实际调整了体力上限
function M.apply_start(room, player)
  local main, deputy = M.actual_main(player), M.actual_deputy(player)
  if main == nil or deputy == nil then return false end
  local desired = M.max_hp(main, deputy, room)
  if desired == nil then return false end
  local delta = desired - player.maxHp
  local fish = M.half_left(main, deputy, room)
  if fish ~= player:getMark("HalfMaxHpLeft") then room:setPlayerMark(player, "HalfMaxHpLeft", fish) end
  if delta == 0 then return false end
  room:setPlayerProperty(player, "maxHp", desired)
  room:setPlayerProperty(player, "hp", math.min(player.hp + delta, desired))
  return true
end

--- 技能骨架不注册 GameStart 效果：体力上限只在模式的开局 broadcastGeneral 单点
--- 计算一次，不在这里重算，因此不会因其他 GameStart 效果改动上限而被错误补回，
--- 也不会让暗置武将的技能在开局被假触发而预亮。

return M
