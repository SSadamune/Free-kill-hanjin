-- 调试操作只由汉晋模式在开局授予真人，独立于主副将的技能来源。
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Control = require "packages.qiao.pkg.qiao_mode.rules.server_control"
local Present = require "packages.qiao.pkg.qiao_mode.rules.removed_targets"
local Selection = require "packages.qiao.pkg.qiao_mode.rules.trigger_selection"
local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local Change = require "packages.qiao.pkg.qiao_mode.rules.general_change"
local Dianhou = require "packages.qiao.pkg.qiao_mode.rules.dianhou"
local Ci = require "packages.qiao.pkg.qiao_generals.util.jin_ci"
local Heg = require "packages.hegemony.util"
local M = { skills = {}, byName = {}, names = {} }
local natures = { fk.NormalDamage, fk.FireDamage, fk.ThunderDamage, fk.IceDamage }
local MAIN, DEPUTY = "qiao_debug_main", "qiao_debug_deputy"
local HIDE_MAIN, HIDE_DEPUTY = "qiao_debug_hide_main", "qiao_debug_hide_deputy"

local function human(player)
  return player._splayer:getState() ~= fk.Player_Robot and not Control.isRobot(player)
end

function M.attach(room)
  if not Modes.debugEnabled(room) then return end
  for _, player in ipairs(room.players) do
    if human(player) then room:handleAddLoseSkills(player, M.names, nil, false, true) end
  end
end

local function available(room, player, name)
  return Modes.debugEnabled(room) and Present.isPresent(player) and player.phase == Player.Play
    and player:hasSkill(name)
end

function M.authorized(room, player, name)
  return available(room, player, name) and player.serverplayer == player._splayer
    and player.serverplayer:getState() == fk.Player_Online
end

local function markOptions()
  local common = require "packages.qiao.pkg.qiao_sp.common"
  local keys = table.map(common.HEG_MARKS, common.hegMarkKey)
  table.insertIfNeed(keys, Ci.MARK)
  return keys
end

local function grantMark(room, player, key)
  if key == Dianhou.mark then
    Dianhou.grant(room, player)
  elseif key == Ci.MARK then
    -- “赐”必须携带一张可实际消耗的剩余武将牌。
    local name = table.find(room.general_pile, function(id)
      return not Exchange.isSoldier(id) and not table.contains(room.disabled_generals, id)
    end)
    if not name then return end
    table.removeOne(room.general_pile, name)
    local list = Ci.cards(player)
    table.insert(list, name)
    Ci.save(room, player, list)
  else
    local common = require "packages.qiao.pkg.qiao_sp.common"
    for _, kind in ipairs(common.HEG_MARKS) do
      if common.hegMarkKey(kind) == key then return Heg.addHegMark(player, kind) end
    end
  end
end

local function hideOptions(player)
  local result = {}
  if player.general ~= "" and player.general ~= "anjiang" then table.insert(result, HIDE_MAIN) end
  if player.deputyGeneral and player.deputyGeneral ~= "" and player.deputyGeneral ~= "anjiang" then
    table.insert(result, HIDE_DEPUTY)
  end
  return result
end

local function change(room, player, _, name)
  local names = {}
  for id, general in pairs(Fk.generals) do
    if general.package.extensionName == "qiao" and not Exchange.isWhiteSoldier(id) then
      table.insert(names, id)
    end
  end
  table.sort(names)
  local chosen, action = Change.chooseGeneral(room, player, false, names, {
    skill_name = name, prompt = "#qiao_debug_change", actions = { MAIN, DEPUTY },
  })
  if not chosen or not M.authorized(room, player, name) then return end
  local deputy = action == DEPUTY
  if Exchange.actualGeneral(player, deputy) == chosen then return end
  local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
  if not Guest.factionsOf(room, chosen) then Guest.ensureFree(room, { chosen }) end
  Change.changeTo(room, player, deputy, chosen, { skill_name = name, debug_change = true })
end

local function chooseCards(room, player, _, name)
  local catalog = require "packages.qiao.pkg.qiao_mode.rules.debug_cards"
  local entries = catalog.entries(room)
  local reply = room:askToCustomDialog(player, {
    skill_name = name,
    component = {
      url = "packages/qiao/pkg/qiao_mode/qml/DebugCards.qml",
      prop = { cards = entries },
    },
  })
  if M.authorized(room, player, name) then catalog.obtain(room, player, name, entries, reply) end
end

local function limit(room, spec)
  if spec.deck then return #room.draw_pile + #room.discard_pile end
  return 2147483647 -- Qt SpinBox 的正整数范围
end

local function validInput(spec, room, player, data)
  if spec.options then return table.contains(spec.options(player), data) end
  if not spec.number then return true end
  if spec.damage then
    if type(data) ~= "table" or not natures[data.nature] then return false end
    data = data.amount
  end
  return type(data) == "number" and data >= 1 and data <= limit(room, spec) and data % 1 == 0
end

function M.validReply(room, player, name, cards, targets, data)
  local spec = M.byName[name]
  return M.authorized(room, player, name) and #cards == 0 and #targets == (spec.target and 1 or 0)
    and (not spec.target or Present.isPresent(room:getPlayerById(targets[1])))
    and validInput(spec, room, player, data)
end

local function interaction(skill, spec)
  if spec.options then return Selection.optionButtons(skill, spec.options) end
  if spec.number then
    return function()
      return {
        type = "custom", default = spec.damage and { nature = 1, amount = 1 } or 1,
        qml = {
          url = "packages/qiao/pkg/qiao_mode/qml/DebugNumber.qml",
          prop = { damage = spec.damage == true, maximum = math.max(1, limit(Fk:currentRoom(), spec)) },
        },
      }
    end
  end
end

local function register(id, title, text, spec)
  local name = "qiao_debug_" .. id
  local skill = fk.CreateSkill { name = name, mode_skill = true }
  skill:addEffect("active", {
    card_num = 0, target_num = spec.target and 1 or 0,
    audio_index = 0, anim_type = "support",
    interaction = interaction(skill, spec),
    can_use = function(self, player)
      local room = Fk:currentRoom()
      return available(room, player, name) and (not spec.deck or limit(room, spec) > 0)
        and (not spec.options or #spec.options(player) > 0)
    end,
    target_filter = function(self, player, target, selected)
      return spec.target == true and #selected == 0 and Present.isPresent(target)
    end,
    on_use = function(self, room, effect)
      local player, data = effect.from, effect.interaction_data
      if not M.authorized(room, player, name) or not validInput(spec, room, player, data) then return end
      if spec.target and (#effect.tos ~= 1 or not Present.isPresent(effect.tos[1])) then return end
      spec.run(room, player, data, name, effect.tos[1])
    end,
  })
  table.insert(M.skills, skill)
  table.insert(M.names, name)
  M.byName[name] = spec
  Fk:loadTranslationTable { [name] = title, [":" .. name] = "出牌阶段，你可以" .. text .. "。" }
end

register("damage", "伤害", "选择一名角色，对其造成任意点伤害", {
  number = true, damage = true, target = true,
  run = function(room, player, data, name, target)
    room:damage { from = player, to = target, damage = data.amount, damageType = natures[data.nature], skillName = name }
  end,
})
register("recover", "回复", "选择一名角色，令其回复任意点体力", {
  number = true, target = true,
  run = function(room, player, data, name, target)
    room:recover { who = target, num = data, recoverBy = player, skillName = name }
  end,
})
register("scry", "卜算", "卜算任意值", {
  number = true, deck = true,
  run = function(room, player, data, name)
    room:askToGuanxing(player, { cards = room:getNCards(data), skill_name = name })
  end,
})
register("draw", "抽牌", "抽任意张牌", {
  number = true, deck = true,
  run = function(room, player, data, name) player:drawCards(data, name) end,
})
register("cards", "选牌", "声明任意张实体牌，从任意位置获得此牌", { run = chooseCards })
register("mark", "标记", "声明一种国战标记，获得一枚此标记", { options = markOptions, run = grantMark })
register("change", "变更", "声明一张武将牌或翼从牌，将主将或副将变更为此武将", { run = change })
register("hide", "暗置", "暗置你的主将或副将", {
  options = hideOptions,
  run = function(room, player, data) player:hideGeneral(data == HIDE_DEPUTY) end,
})

Fk:loadTranslationTable {
  [MAIN] = "变更主将", [DEPUTY] = "变更副将",
  [HIDE_MAIN] = "暗置主将", [HIDE_DEPUTY] = "暗置副将",
  ["#qiao_debug_change"] = "变更：请选择一张武将牌或翼从牌",
}
return M
