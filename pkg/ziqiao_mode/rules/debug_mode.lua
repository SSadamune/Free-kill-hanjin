local Scry = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.scry"
-- 调试房间各座位均保留面板，能否执行由当前控制者决定。
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local PromptSkip = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prompt_skip"
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local Ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"
local Heg = require "packages.hegemony.util"
local M = { name = "ziqiao_debug" }
local actions, byName = {}, {}
local natures = { fk.NormalDamage, fk.FireDamage, fk.ThunderDamage, fk.IceDamage }
local MAIN, DEPUTY = "ziqiao_debug_main", "ziqiao_debug_deputy"
local HIDE_MAIN, HIDE_DEPUTY = "ziqiao_debug_hide_main", "ziqiao_debug_hide_deputy"

M.jingkong = "ziqiao_debug_jingkong"
M.fuhuo = "ziqiao_debug_fuhuo"
M.kongding = "ziqiao_debug_kongding"
M.yinpai = "ziqiao_debug_yinpai"
M.nullification = TriggerEvent:subclass("ZiqiaoDebugNullification")
local triggers = { M.jingkong, M.fuhuo, M.kongding, M.yinpai }

local function panelAvailable(player)
  local room = Fk:currentRoom()
  return player ~= nil and not player.dead and Modes.inRoom(room) and Modes.debugEnabled(room)
    and player:hasSkill(M.name)
end

for _, name in ipairs(triggers) do
  PromptSkip.register {
    id = name, skill_name = name, scope = "game", clear_on_hide_skill = false,
    skip_label = "#ziqiao_debug_skip", panel_button = panelAvailable, can_skip = panelAvailable,
  }
end

function M.buttons(player)
  if not panelAvailable(player) then return {} end
  return table.map(triggers, function(name)
    return { id = name, title = Fk:translate(name), description = Fk:translate(":" .. name),
      muted = PromptSkip.isSkipped(player, name) }
  end)
end

function M.attach(room)
  if not Modes.debugEnabled(room) or room.ziqiaoDebugAttached then return end
  room.ziqiaoDebugAttached = true
  for _, player in ipairs(room.players) do
    room:handleAddLoseSkills(player, M.name, nil, false, true)
  end
  room:addSkill("#ziqiao_debug_triggers")
  -- 多人【无懈可击】不经过 AskForCardUse，且空手时原生候选可能为空。
  local ask = room.askToNullification
  function room:askToNullification(players, params)
    if params.pattern == "nullification" and params.event_data then
      local request = { pattern = params.pattern, eventData = params.event_data, extraData = params.extra_data }
      self.logic:trigger(M.nullification, nil, request)
      if request.result then
        Fk.currentResponsePattern = nil
        self.logic:trigger(fk.AfterAskForNullification, nil, request)
        return request.result
      end
    end
    return ask(self, players, params)
  end
end

local function available(room, player)
  return Modes.debugEnabled(room) and Present.isPresent(player) and player.phase == Player.Play
    and player:hasSkill(M.name)
end

function M.authorized(room, player)
  return available(room, player) and player.serverplayer:getState() == fk.Player_Online
end

function M.enabled(player, name)
  return player.serverplayer:getState() == fk.Player_Online and Present.isPresent(player)
    and panelAvailable(player) and not PromptSkip.isSkipped(player, name)
end

local function markOptions()
  local common = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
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
    local common = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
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

-- 每次刷新都用新请求重启房间的计时器。只带回界面状态，候选始终取自原请求。
local function askDebugDialog(room, player, params)
  local prop = params.component.prop
  prop.refreshState = { query = "", offset = 0 }
  while M.authorized(room, player) do
    local reply = room:askToCustomDialog(player, params)
    if type(reply) ~= "table" or reply.refresh ~= true then return reply end
    local state = {
      query = type(reply.query) == "string" and reply.query or "",
      offset = type(reply.offset) == "number" and math.max(0, reply.offset) or 0,
    }
    if prop.cards and type(reply.ids) == "table" then
      local allowed = {}
      for _, card in ipairs(prop.cards) do allowed[card.id] = true end
      state.ids = {}
      for _, id in ipairs(reply.ids) do
        if allowed[id] then
          allowed[id] = nil
          table.insert(state.ids, id)
        end
      end
    elseif prop.candidates and type(reply.general) == "string" and table.contains(prop.candidates, reply.general) then
      state.general = reply.general
    end
    prop.refreshState = state
  end
end

local function change(room, player, _, name)
  local names = {}
  for id, general in pairs(Fk.generals) do
    if general.package.extensionName == "ziqiao_hanjin" and not Exchange.isWhiteSoldier(id) then
      table.insert(names, id)
    end
  end
  table.sort(names)
  local chosen, action = Change.chooseGeneral(room, player, false, names, {
    skill_name = name, prompt = "#ziqiao_debug_change", searchable = true, actions = { MAIN, DEPUTY },
    ask_dialog = askDebugDialog,
  })
  if not chosen or not M.authorized(room, player) then return end
  local deputy = action == DEPUTY
  if Exchange.actualGeneral(player, deputy) == chosen then return end
  local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
  if not Guest.factionsOf(room, chosen) then Guest.ensureFree(room, { chosen }) end
  Change.changeTo(room, player, deputy, chosen, { skill_name = name, debug_change = true })
end

local function chooseCards(room, player, _, name)
  local catalog = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.debug_cards"
  local entries = catalog.entries(room)
  local reply = askDebugDialog(room, player, {
    skill_name = name,
    component = {
      url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/DebugCards.qml",
      prop = { cards = entries },
    },
  })
  if M.authorized(room, player) then catalog.obtain(room, player, name, entries, reply) end
end

local function limit(room, spec)
  if spec.deck then return #room.draw_pile + #room.discard_pile end
  return 2147483647 -- Qt SpinBox 的正整数范围
end

local function validInput(spec, room, player, data)
  if spec.options then return table.contains(spec.options(player), data) end
  if not spec.number then return data == nil end
  if spec.damage then
    if type(data) ~= "table" or not natures[data.nature] then return false end
    data = data.amount
  end
  return type(data) == "number" and data >= 1 and data <= limit(room, spec) and data % 1 == 0
end

local function actionOf(choice)
  if type(choice) == "table" then return byName[choice.action] end
end

local function validSelection(room, player, choice, cards, targets)
  local spec = actionOf(choice)
  return spec ~= nil and #cards == 0 and #targets == (spec.target and 1 or 0)
    and validInput(spec, room, player, choice.value)
end

function M.validReply(room, player, cards, targets, choice)
  return M.authorized(room, player) and validSelection(room, player, choice, cards, targets)
    and (#targets == 0 or Present.isPresent(room:getPlayerById(targets[1])))
end

local function register(id, title, text, spec)
  local name = "ziqiao_debug_" .. id
  table.insert(actions, name)
  byName[name] = spec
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
    room:askToGuanxing(player, { cards = Scry.cards(room, player, data), skill_name = name })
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

-- 八个主动操作共用一个技能，四个可选触发技在同一面板开关。
M.skill = fk.CreateSkill { name = M.name, mode_skill = true }
M.skill:addEffect("active", {
  audio_index = 0, anim_type = "support", card_num = 0,
  can_use = function(self, player)
    if ServerPlayer and player:isInstanceOf(ServerPlayer) then return M.authorized(player.room, player) end
    return available(Fk:currentRoom(), player)
  end,
  interaction = function(self, player)
    local room = Fk:currentRoom()
    local items = table.map(actions, function(name)
      local spec = byName[name]
      local options = spec.options and spec.options(player)
      return {
        name = name, options = options, damage = spec.damage,
        maximum = spec.number and limit(room, spec),
        enabled = (not spec.deck or limit(room, spec) > 0) and (not options or #options > 0),
      }
    end)
    return { type = "custom", qml = {
      url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/DebugMenu.qml", prop = { actions = items },
    } }
  end,
  prompt = function(self)
    local choice = self.interaction.data
    return actionOf(choice) and Fk:translate(":" .. choice.action) or "#ziqiao_debug"
  end,
  target_num = function(self)
    local spec = actionOf(self.interaction.data)
    return spec and spec.target and 1 or 0
  end,
  target_filter = function(self, player, target, selected)
    local spec = actionOf(self.interaction.data)
    return spec ~= nil and spec.target == true and #selected == 0 and Present.isPresent(target)
  end,
  feasible = function(self, player, targets, cards)
    return validSelection(Fk:currentRoom(), player, self.interaction.data, cards, targets)
  end,
  on_use = function(self, room, effect)
    local player, choice = effect.from, effect.interaction_data
    if not M.authorized(room, player) or not validSelection(room, player, choice, effect.cards, effect.tos) then return end
    local spec = actionOf(choice)
    if spec.target and not Present.isPresent(effect.tos[1]) then return end
    spec.run(room, player, choice.value, choice.action, effect.tos[1])
  end,
})

Fk:loadTranslationTable {
  [M.name] = "调试",
  [":" .. M.name] = "你可以随时切换精控、复活、控顶、印牌的询问。出牌阶段，你可以选择伤害、回复、卜算、抽牌、选牌、标记、变更或暗置。",
  ["#ziqiao_debug_skip"] = "不再询问",
  [M.jingkong] = "精控", [":" .. M.jingkong] = "其他角色回合开始时，你可以将其本回合改为由你操纵。",
  [M.fuhuo] = "复活", [":" .. M.fuhuo] = "你处于濒死状态时，可以回复所有体力。",
  [M.kongding] = "控顶", [":" .. M.kongding] = "其他角色的判定阶段开始时，你可以将你的任意张手牌置于牌堆顶，且可以卜算10。",
  [M.yinpai] = "印牌", [":" .. M.yinpai] = "在你的回合外，当你需要使用或打出基本牌或普通锦囊牌时，你可以视为使用或打出之。",
  ["#ziqiao_debug"] = "调试：请选择一项功能",
  [MAIN] = "变更主将", [DEPUTY] = "变更副将",
  [HIDE_MAIN] = "暗置主将", [HIDE_DEPUTY] = "暗置副将",
  ["#ziqiao_debug_change"] = "变更：请选择一张武将牌或翼从牌",
}
return M
