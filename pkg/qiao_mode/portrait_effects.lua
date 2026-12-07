-- Status entries derived from public settlement marks. The tooltip never
-- enumerates concealed generals or card IDs.
local Deck = require "packages.qiao.pkg.qiao_generals.util.jin_deck"
local Qianxi = require "packages.qiao.pkg.qiao_generals.util.shu019_qianxi"
local QunControl = require "packages.qiao.pkg.qiao_generals.util.qun_control"
local WeiFlag = require "packages.qiao.pkg.qiao_generals.util.zhen_shi_lord_wei"
local WuFlag = require "packages.qiao.pkg.qiao_generals.util.zhen_shi_lord_wu"
local WuHistory = require "packages.qiao.pkg.qiao_mode.rules.wu_history"
local WeiHistory = require "packages.qiao.pkg.qiao_mode.rules.wei_history"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local M = {}
local reveal = MarkEnum.RevealProhibited
local dangguPrefix = reveal .. "-qiao_danggu-"
local bladePrefix = reveal .. "-turn-qiao_blade-"
local bladeSuits = "qiao_blade_bans"
local yujue = "qiao_reveal_yujue-turn"
local yongyi = "qiao_reveal_yongyi-turn"
local yingbing = "qiao_yinbing_protection"
local tempGrants = "qiao_fa_temp_grants"
Fk:loadTranslationTable {
  qiao_portrait_reveal = "禁明置",
  qiao_portrait_gushe = "激词",
}

local function colorsText(colors)
  local labels = {}
  for _, entry in ipairs({ {Card.Red, "红色"}, {Card.Black, "黑色"}, {Card.NoColor, "无色"} }) do
    if table.contains(colors, entry[1]) then table.insert(labels, entry[2]) end
  end
  return table.concat(labels, "／")
end

local function seat(player)
  return Fk:translate("seat#" .. player.seat)
end

local function distanceEffect(ids, description)
  local room = Fk:currentRoom()
  local names = {}
  for _, id in ipairs(ids) do
    local other = room:getPlayerById(id)
    if SP.present(other) then table.insert(names, seat(other)) end
  end
  if #names == 0 then return end
  return description:format(table.concat(names, "、")), "距离1"
end

local function grantsForTurn(value)
  local names = table.map(value, function(name) return "〖" .. Fk:translate(name) .. "〗" end)
  return "本回合获得" .. table.concat(names, "、") .. "。", "授技"
end

local entries = {
  { Qianxi.RESTRICTIONS, "qiao__skill_shu019_2", function(_, player)
    local colors = colorsText(Qianxi.colorsFor(player))
    if colors == "" then return end
    return "本回合不能使用或打出" .. colors .. "手牌。", colors
  end },
  { "qiao_pianan_colors-turn", "qiao__skill_qunhan030_2", function(value)
    local colors = colorsText(value)
    if colors == "" then return end
    return "本回合不能使用或打出" .. colors .. "牌。", colors
  end },
  { SP.TANFENG_LIMIT_MARK, "qiao__skill_wei163_1", function(value)
    local allowed = table.simpleClone(value[1].ids)
    for i = 2, #value do
      allowed = table.filter(allowed, function(id) return table.contains(value[i].ids, id) end)
    end
    if #allowed == 0 then return "本回合不能使用或打出牌。", "禁牌" end
    return "本回合只能使用或打出符合所有〖探锋〗限制的展示牌。", "限牌"
  end },
  { "qiao_bafang_damage_only-turn", "qiao__bafang_taozexi", "因八方讨贼檄合纵摸多于一张牌，本回合只能使用伤害牌。", "伤害牌" },
  { "qiao_zhidao-turn", "qiao__skill_qun050_1", function(value)
    local room = Fk:currentRoom()
    local other = room:getPlayerById(value)
    if not other then return end
    return ("本回合只能对自己和%s使用牌。你与其距离视为1，每次对其造成伤害后获得其一张牌。"):format(seat(other)), "限目标"
  end },
  { WeiHistory.WEIKUI_DISTANCE_MARK, "qiao__skill_wei011_1", function(value)
    return distanceEffect({value}, "本回合你计算与%s的距离视为1。")
  end },
  { "qiao_daoyun-turn", "qiao__skill_wei086_2", function(value)
    return distanceEffect(value, "本回合你计算与%s的距离视为1。")
  end },
  { "qiao_kangrui_damage-turn", "qiao__skill_shu054_2", function(value)
    return ("本回合你下次造成伤害时，此伤害+%d，然后本回合手牌上限为0。"):format(value), "伤害+" .. value
  end },
  { "qiao_kangrui_limit-turn", "qiao__skill_shu054_2", "本回合手牌上限为0。", "上限0" },
  { WuFlag.REDUCE, WuFlag.FLAG, function(value)
    return ("本回合下次受到伤害时，伤害−1。剩余%d次。"):format(value), "减伤×" .. value
  end },
  { "qiao_zouyu_pending", "qiao__zouyu_fan", "本回合下次受到伤害后，失去1点体力，然后弃置对应的【驺虞幡】。", "待失体力" },
  { SP.XIANGBEI_MARK, "qiao__skill_jin046_2", "你的下一个摸牌阶段改为亮出牌堆顶两张牌并可以使用其中的牌。", "改摸牌" },
  { "qiao_bingjie_command", "qiao__skill_han086_1", function(value, player)
    local command = Fk:translate(value)
    local progress = player:getMark("qiao_bingjie_checked-turn") > 0 and "本回合已触发。" or "本回合尚未触发。"
    return ("直到你的下回合开始，每回合首次成为他人伤害牌的目标时，你对其发起%s。其不执行则取消此目标。%s")
      :format(command, progress), command
  end },
  { "qiao__skill_han018_1_x-turn", "qiao__skill_han018_1", function(value)
    return "回合结束时检查各次门槛（" .. table.concat(value, "、") .. "）。本回合造成的伤害每有一项未达到，失去1点体力。", "伤害门槛"
  end },
  { "qiao__skill_weijin069_2-phase", "qiao__skill_weijin069_2", "本出牌阶段结束时，你选择一名手牌最少的角色并与其交换手牌。", "待换手牌" },
  { "qiao_dujin-phase", "qiao__skill_wei077_1", function(value)
    return ("本弃牌阶段结束时，每弃置过一张【杀】，失去%d点体力。"):format(value), "弃杀失体力"
  end },
  { "qiao_jiejun_owners", "qiao__skill_han038_1", "若下个准备阶段前未再成为锦囊牌目标，发动者暗置自己的一张武将牌。", "待暗置" },
  { "qiao_quanyu_cost-phase", "qiao__quanyu_zhilijie", "本出牌阶段结束时，若手牌中仍有因此得到的牌，失去1点体力。", "待检查",
    function(player) return #player:getTableMark("qiao_quanyu_taken-turn") > 0 end },
  { "qiao__threaten_emperor-turn", "qiao__threaten_emperor", "本回合结束时，弃置一张手牌并获得一个额外回合。", "待额外回合" },
  { "qiao_shenshou_active-turn", "qiao__shenshou_sizhao", "本回合新置入的【神授思召】仍生效。使用牌无距离限制且跳过弃牌阶段。", "无距",
    function(player) return player:hasSkill("qiao__shenshou_sizhao_skill") end },
  { "qiao__skill_wu010_1-disabled-turn", "qiao__skill_wu010_1", "本回合〖激昂〗失效。", "失效" },
  { "qiao__skill_wujin046_1-turn", "qiao__skill_wujin046_1", "本回合〖除害〗失效。", "失效" },
  { SP.LANQIE_INVALID, "qiao__skill_shuxxx_1", "本轮〖岚切〗失效。", "失效" },
  { SP.MINZE_TWICE, "qiao__skill_han016b_1", "本出牌阶段〖悯泽〗的发动上限为两次。", "限2次" },
  { "qiao_jici-turn", "qiao_portrait_gushe", "本回合〖鼓舌〗的发动上限为两次。", "鼓舌2次",
    function(player) return player:hasShownSkill("qiao__skill_wei058_1") end },
  { MarkEnum.MinusMaxCards, "qiao__skill_jin027_1", function(value)
    return ("因〖福极〗，本局手牌上限累计−%d。"):format(value), "−" .. value
  end },
  { "qiao_kongyin-turn", "qiao__skill_jinqun078_1", function(value)
    return ("本回合手牌上限+%d。"):format(value), "+" .. value
  end },
  { "qiao_lieyi_prevent-turn", "qiao__skill_han019_1", "本回合防止你造成的伤害。", "防伤" },
  { "qiao_gudu_pending-turn", "qiao__skill_han019_2", function(value)
    return ("本回合结束时，逐项结算%d次。每次失去1点体力；若你仍存活，移除对应来源武将牌。")
      :format(value), "待失体力"
  end },
  { "qiao_yicheng_pending-turn", "qiao__skill_wu020_1", function(value)
    return ("本回合结束时，分别弃置一张牌，共%d次；无可弃置的牌时跳过。"):format(value), "待弃×" .. value
  end },
  { "qiao_xiongsuan_pending-turn", "qiao__skill_qun022a_1", function(value)
    local room = Fk:currentRoom()
    local count = #table.filter(value, function(id)
      local source = room:getPlayerById(id)
      return source and not source.dead
    end)
    if count > 0 then
      return ("本回合结束时，存活的发动者分别为你选择复原一个限定技，共%d次。"):format(count), "待复原"
    end
  end },
  { "qiao_bajia_lost-phase", "qiao__skill_han043_1", function(value)
    return ("本阶段结束时结算%d次。每次失去1点体力并暗置〖拔驾〗所属的武将牌。"):format(value), "待结算"
  end },
  { "qiao_luoshui_pending-turn", "qiao__luoshui_zhishi", "本回合下一预定阶段开始前，若该阶段未跳过且原牌仍可置回判定区，将该阶段改为判定阶段。", "待重判" },
  { "qiao_junshi_grant-turn", "qiao__skill_em_qun004_3", "本回合获得〖乱击〗。", "乱击" },
  { "qiao_suzhi_langgu", "qiao__skill_am_jinwei003_1", "因〖夙智〗获得〖狼顾〗，直到你的下回合开始。", "狼顾" },
  { "qiao_liushi_grants-turn", "qiao__skill_em_shu001_flag", grantsForTurn },
  { "qiao_fenghuo_grants-turn", WuFlag.FLAG, grantsForTurn },
}

local watched = {
  [reveal] = true, [yujue] = true, [yongyi] = true, [WeiFlag.TEMP] = true,
  [bladeSuits] = true, [WuHistory.FENXUN_MARK] = true,
  ["qiao_bingjie_checked-turn"] = true,
  [yingbing] = true, [tempGrants] = true,
  ["qiao_quanyu_taken-turn"] = true,
}
for _, entry in ipairs(entries) do watched[entry[1]] = true end

function M.watches(mark)
  return watched[mark] or mark:startsWith(reveal .. "-")
end

local function appendReveal(states, player, append)
  local room = Fk:currentRoom()
  local places, details = {}, {}
  local function add(source, positions, expiry)
    local names = {}
    for _, position in ipairs({ { "m", "主将牌" }, { "d", "副将牌" } }) do
      if table.contains(positions, position[1]) then
        places[position[1]] = true
        table.insert(names, position[2])
      end
    end
    if #names > 0 then
      table.insertIfNeed(details, ("%s：%s不能明置，%s。"):format(source, table.concat(names, "、"), expiry))
    end
  end
  for _, mark in ipairs(player:getMarkNames()) do
    if mark:startsWith(dangguPrefix) then
      local id = tonumber(mark:sub(#dangguPrefix + 1):match("^(-?%d+)%-noclear$"))
      local source = id and room:getPlayerById(id)
      add("【党锢之祸】" .. (source and "（" .. seat(source) .. "）" or ""),
        player:getTableMark(mark), "直到用牌者下回合开始或死亡")
    elseif mark:startsWith(bladePrefix) then
      add("〖青龙偃月刀〗", player:getTableMark(mark), "直到对应【杀】结算结束")
    elseif mark:startsWith(QunControl.KEY_PREFIX .. "qiao__skill_qun018_1:") then
      add("〖祸水〗", player:getTableMark(mark), "直到当前回合结束或此来源失效")
    end
  end
  add("〖鬻爵〗", player:getTableMark(yujue), "直到本回合结束")
  add("〖雍仪〗", player:getTableMark(yongyi), "直到本回合结束")
  local flag = player:getTableMark(WeiFlag.TEMP)
  if type(flag.isDeputy) == "boolean" then
    add("霸者求贤状", { flag.isDeputy and "d" or "m" }, "直到你的下回合开始或受限武将牌离开原位置")
  end
  if #details > 0 then
    table.sort(details)
    append(states, "reveal_restriction", "qiao_portrait_reveal", table.concat(details, "\n"),
      places.m and (places.d and "主／副" or "主") or "副")
  end
end

function M.append(states, player, append)
  local room = Fk:currentRoom()
  if not room or not SP.present(player) then return end
  for _, entry in ipairs(entries) do
    local mark, name, render, value, enabled = table.unpack(entry, 1, 5)
    local state = player:getMark(mark)
    if state ~= 0 and (type(state) ~= "table" or next(state)) and (not enabled or enabled(player)) then
      local description = render
      if type(render) == "function" then description, value = render(state, player) end
      if description then append(states, mark, name, description, value) end
    end
  end
  appendReveal(states, player, append)

  local suits = table.map(player:getTableMark(bladeSuits), function(record) return record.suit end)
  local symbols = Deck.suitSymbols(suits)
  if symbols ~= "" then
    append(states, bladeSuits, "qiao__blade_skill",
      "对应【杀】结算结束前，不能使用" .. symbols .. "花色的手牌。", symbols)
  end

  local related = {}
  for _, entry in ipairs(player:getTableMark(tempGrants)) do
    local source = room:getPlayerById(entry.source)
    local pingming = entry.skill == "qiao__skill_shu013_2"
    local skill = pingming and "qiao__skill_em_shu013_2" or "qiao__skill_em_wei014_2"
    local grant = Fk:translate(entry.skill)
    if source then
      append(states, tempGrants .. source.id .. entry.skill, skill,
        ("从%s获得〖%s〗，直到该角色下回合开始。"):format(seat(source), grant), grant)
    end
  end
  local protection = {}
  local ownTarget = player:getMark(WuHistory.FENXUN_MARK)
  for _, other in ipairs(room:getPresentPlayers()) do
    if other.id == ownTarget or other:getMark(WuHistory.FENXUN_MARK) == player.id then
      table.insert(related, other.id)
    end
    for _, entry in ipairs(other:getTableMark(yingbing)) do
      if entry.target == player.id then
        table.insert(protection, ("%s剩余%d张可保护你的「帻」。"):format(seat(other), entry.count))
      end
    end
  end
  if #protection > 0 then
    append(states, yingbing, "qiao__skill_wu041_1",
      "你受到伤害时，移去一张适用的「帻」，防止此次伤害。\n" .. table.concat(protection, "\n"), "受护")
  end
  local description, value = distanceEffect(related, "本回合你与%s的双向距离均视为1。")
  if description then append(states, WuHistory.FENXUN_MARK, "qiao__skill_wu016_2", description, value) end
end

return M
