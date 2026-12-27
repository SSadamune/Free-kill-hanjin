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
local JinFlag = require "packages.qiao.pkg.qiao_bingqing.fa_jin040"
local Wei = require "packages.qiao.pkg.qiao_bingqing.fa_wei"

local Text = require "packages.qiao.pkg.qiao_mode.portrait_text"
local PublicSkills = require "packages.qiao.pkg.qiao_mode.rules.public_skills"
local seat = Text.seat
local M = {}
local reveal = MarkEnum.RevealProhibited
local dangguPrefix = reveal .. "-qiao_danggu-"
local bladePrefix = reveal .. "-turn-qiao_blade-"
local bladeSuits = "qiao_blade_bans"
local yujue = "qiao_reveal_yujue-turn"
local yongyi = "qiao_reveal_yongyi-turn"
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

local function cardLabel(card)
  return Deck.suitSymbols({ card.suit }) .. (card.number > 0 and card:getNumberStr() or "")
    .. "【" .. Fk:translate(card.name) .. "】"
end

local function distanceEffect(ids, description)
  local room = Fk:currentRoom()
  local names = {}
  for _, id in ipairs(ids) do
    local other = room:getPlayerById(id)
    if SP.present(other) then table.insert(names, seat(other)) end
  end
  if #names == 0 then return end
  return description:format(table.concat(names, "、"))
end

local function grantsForTurn(value)
  local names = table.map(value, function(name) return "〖" .. Fk:translate(name) .. "〗" end)
  return "获得" .. table.concat(names, "、") .. "。"
end

local entries = {
  { "qiao_wumei-turn", "qiao__skill_wei100_1", function(hp)
    return "此额外回合开始时体力为" .. hp .. "，结束时回复或失去体力至该值。", tostring(hp)
  end },
  { "qiao_qirang-turn", "qiao__skill_shu061_1", function(shown)
    return "展示了" .. shown.label .. "牌，本回合结束时与牌堆顶牌比较点数、颜色和类别。", shown.label
  end },
  { "qiao_xundao-turn", "qiao__skill_jin101_2", function(n)
    return "本回合亮出" .. (3 + n) .. "张牌，至多使用其中" .. (1 + n) .. "张类别各不同的牌。", "+" .. n
  end },
  { "qiao_dujie-turn", "qiao__skill_jin101_1", function(n)
    return "本回合每次受到的伤害-" .. n .. "。", "-" .. n
  end },
  { Qianxi.RESTRICTIONS, "qiao__skill_shu019_2", function(_, player)
    local colors = colorsText(Qianxi.colorsFor(player))
    if colors == "" then return end
    return "不能使用或打出" .. colors .. "手牌。", colors
  end },
  { "qiao_pianan_colors-turn", "qiao__skill_qunhan030_2", function(value)
    local colors = colorsText(value)
    if colors == "" then return end
    return "不能使用或打出" .. colors .. "牌。", colors
  end },
  { SP.TANFENG_LIMIT_MARK, "qiao__skill_wei163_1", function(value)
    local allowed = table.simpleClone(value[1].ids)
    for i = 2, #value do
      allowed = table.filter(allowed, function(id) return table.contains(value[i].ids, id) end)
    end
    if #allowed == 0 then return "不能使用或打出牌。", "0" end
    local cards = table.map(allowed, function(id) return cardLabel(Fk:getCardById(id, true)) end)
    return "只能使用或打出" .. table.concat(cards, "、") .. "。", tostring(#allowed)
  end },
  { "qiao_bafang_damage_only-turn", "qiao__bafang_taozexi", "只能使用伤害牌。", displayTitle = "讨贼檄" },
  { "qiao_zhidao-turn", "qiao__skill_qun050_1", function(value, player)
    local room = Fk:currentRoom()
    local other = room:getPlayerById(value)
    if not other then return end
    local target = seat(other)
    return ("只能对%s和%s使用牌。计算与%s的距离视为1，每次对%s造成伤害后获得%s一张牌。")
      :format(seat(player), target, target, target, target)
  end },
  { WeiHistory.WEIKUI_DISTANCE_MARK, "qiao__skill_wei011_1", function(value)
    return distanceEffect({value}, "计算与%s的距离视为1。")
  end },
  { "qiao_daoyun-turn", "qiao__skill_wei086_2", function(value)
    return distanceEffect(value, "计算与%s的距离视为1。")
  end },
  { "qiao_kangrui_damage-turn", "qiao__skill_shu054_2", function(value)
    return ("下次造成的伤害+%d，然后手牌上限为0。"):format(value), "加伤"
  end },
  { WuFlag.REDUCE, WuFlag.FLAG, function(value)
    return ("下次受到伤害时，伤害−1。剩余%d次。"):format(value), "减伤"
  end, displayTitle = "烽火图" },
  { "qiao_zouyu_pending", "qiao__zouyu_fan", function(_, player)
    local id = player:getMark("qiao_zouyu_card")
    local card = id ~= 0 and Fk:getCardById(id, true)
    local name = card and cardLabel(card) or "【驺虞幡】"
    return "下次受到伤害后，失去1点体力，然后弃置装备区里的" .. name .. "。"
  end },
  { SP.XIANGBEI_MARK, "qiao__skill_jin046_2", "下一个摸牌阶段改为亮出牌堆顶两张牌，并可以使用亮出的牌。" },
  { "qiao_bingjie_command", "qiao__skill_han086_1", function(value, player)
    local command = Fk:translate(value)
    local progress = player:getMark("qiao_bingjie_checked-turn") > 0 and "本回合已触发。" or "本回合尚未触发。"
    local holder = seat(player)
    return ("%s：%s。\n每回合首次成为其他角色伤害牌的目标时，%s向用牌者发起此军令。用牌者不执行则取消对%s的指定。%s")
      :format(command, Fk:translate(":" .. value), holder, holder, progress), command
  end },
  { "qiao__skill_han018_1_x-turn", "qiao__skill_han018_1", function(value)
    return "回合结束时检查各次门槛（" .. table.concat(value, "、") .. "）。本回合造成的伤害每有一项未达到，失去1点体力。"
  end },
  { "qiao__skill_weijin069_2-phase", "qiao__skill_weijin069_2", "本出牌阶段结束时，与一名手牌最少的角色交换手牌。" },
  { "qiao_dujin-phase", "qiao__skill_wei077_1", function(value)
    return ("本弃牌阶段结束时，每弃置过一张【杀】，失去%d点体力。"):format(value)
  end },
  { "qiao_jiejun_owners", "qiao__skill_han038_1", function(ids, player)
    local details = {}
    for _, source in ipairs(Text.playersById(ids)) do
      table.insert(details, ("若%s下个准备阶段前未再成为锦囊牌目标，%s暗置一张武将牌。"):format(seat(player), seat(source)))
    end
    if #details > 0 then return table.concat(details, "\n") end
  end },
  { "qiao_quanyu_cost-phase", "qiao__quanyu_zhilijie", function(_, player)
    local count = #player:getTableMark(JinFlag.taken)
    if count == 0 then return end
    local shown = player:getTableMark(JinFlag.shown)
    local description = "因此获得的牌"
    if #shown == count then
      local cards = table.map(shown, function(id) return cardLabel(Fk:getCardById(id, true)) end)
      description = table.concat(cards, "、")
    end
    return "本出牌阶段结束时，若手牌中仍有" .. description .. "，失去1点体力。", tostring(count)
  end, displayTitle = "权欲" },
  { "qiao__threaten_emperor-turn", "qiao__threaten_emperor", "本回合结束时，弃置一张手牌并获得一个额外回合。",
    displayTitle = "挟天子" },
  { "qiao_shenshou_active-turn", "qiao__shenshou_sizhao", "使用牌无距离限制且跳过弃牌阶段。", nil,
    function(player) return player:hasSkill("qiao__shenshou_sizhao_skill") end, displayTitle = "神授思召" },
  { "qiao__skill_wu010_1-disabled-turn", "qiao__skill_wu010_1", "〖激昂〗失效。", "失效" },
  { "qiao__skill_wujin046_1-turn", "qiao__skill_wujin046_1", "〖除害〗失效。", "失效" },
  { SP.LANQIE_INVALID, "qiao__skill_shuxxx_1", "〖岚切〗失效。", "失效" },
  { SP.MINZE_TWICE, "qiao__skill_han016b_1", "每个出牌阶段至多发动两次。" },
  { "qiao_jici-turn", "qiao_portrait_gushe", "本回合〖鼓舌〗的发动上限为两次。", nil,
    function(player) return PublicSkills.isShown(player, "qiao__skill_wei058_1") end },
  { "qiao_lieyi_prevent-turn", "qiao__skill_han019_1", function(_, player)
    return "防止" .. seat(player) .. "造成的伤害。"
  end },
  { "qiao_gudu_pending-turn", "qiao__skill_han019_2", function(value)
    return ("本回合结束时，失去1点体力，若仍存活，移除发动〖蛊毒〗的武将牌。共%d次。")
      :format(value)
  end },
  { "qiao_yicheng_pending-turn", "qiao__skill_wu020_1", function(value)
    return ("本回合结束时，分别弃置一张牌，共%d次。"):format(value), value > 1 and tostring(value) or nil
  end },
  { "qiao_xiongsuan_pending-turn", "qiao__skill_qun022a_1", function(value, player)
    local details = {}
    for _, source in ipairs(Text.playersById(value)) do
      if not source.dead then
        table.insert(details, ("本回合结束时，%s为%s选择复原一个限定技。"):format(seat(source), seat(player)))
      end
    end
    if #details > 0 then return table.concat(details, "\n") end
  end },
  { "qiao_bajia_lost-phase", "qiao__skill_han043_1", function(value)
    return ("本阶段结束时结算%d次。每次失去1点体力并暗置%s的武将牌。"):format(value, Fk:translate("qiao_heg__han043"))
  end },
  { "qiao_luoshui_pending-turn", "qiao__luoshui_zhishi", "本回合下个阶段改为判定阶段，开始前将【洛水之誓】置回判定区。",
    displayTitle = "洛水之誓" },
  { "qiao_junshi_grant-turn", "qiao__skill_em_qun004_3", "获得〖乱击〗。" },
  { "qiao_suzhi_langgu", "qiao__skill_am_jinwei003_1", "获得〖狼顾〗。" },
  { "qiao_liushi_grants-turn", "qiao__skill_em_shu001_flag", grantsForTurn, displayTitle = "率义旗" },
  { "qiao_fenghuo_grants-turn", WuFlag.FLAG, function(value) return grantsForTurn(value), "授技" end,
    displayTitle = "烽火图" },
}

local watched = {
  qiao_zouyu_card = true,
  [reveal] = true, [yujue] = true, [yongyi] = true, [WeiFlag.TEMP] = true,
  [bladeSuits] = true, [WuHistory.FENXUN_MARK] = true,
  ["qiao_bingjie_checked-turn"] = true,
  [tempGrants] = true,
  [JinFlag.taken] = true, [JinFlag.shown] = true,
}
for _, entry in ipairs(entries) do watched[entry[1]] = true end

function M.watches(mark)
  return watched[mark] or mark:startsWith(reveal .. "-")
end

function M.watchesSkill(name)
  return name == "qiao__skill_wei058_1" or name == "qiao__shenshou_sizhao_skill"
end

local function appendReveal(states, player, append)
  local blocked = { m = player:prohibitReveal(false), d = player:prohibitReveal(true) }
  if not blocked.m and not blocked.d then return end
  local room = Fk:currentRoom()
  local attributed, details = {}, {}
  local function add(source, positions, expiry)
    local names = {}
    for _, position in ipairs({ { "m", "主将牌" }, { "d", "副将牌" } }) do
      local key, name = table.unpack(position)
      if blocked[key] and table.contains(positions, key) then
        attributed[key] = true
        table.insert(names, name)
      end
    end
    if #names > 0 then
      table.insertIfNeed(details, ("%s：%s不能明置%s。"):format(source, table.concat(names, "、"), expiry and "，" .. expiry or ""))
    end
  end
  for _, mark in ipairs(player:getMarkNames()) do
    if mark:startsWith(dangguPrefix) then
      local id = tonumber(mark:sub(#dangguPrefix + 1):match("^(-?%d+)%-noclear$"))
      local source = id and room:getPlayerById(id)
      if source then
        add("【党锢之祸】", player:getTableMark(mark), "直到" .. seat(source) .. "下回合开始或死亡")
      end
    elseif mark:startsWith(bladePrefix) then
      add("〖青龙偃月刀〗", player:getTableMark(mark))
    elseif mark:startsWith(QunControl.KEY_PREFIX .. "qiao__skill_qun018_1:") then
      add("〖祸水〗", player:getTableMark(mark))
    end
  end
  add("〖鬻爵〗", player:getTableMark(yujue))
  add("〖雍仪〗", player:getTableMark(yongyi))
  local flag = player:getTableMark(WeiFlag.TEMP)
  if type(flag.isDeputy) == "boolean" then
    add("霸者求贤状", { flag.isDeputy and "d" or "m" }, "直到下回合开始")
  end
  -- Some legacy marks only sync positions. Keep those restrictions visible without guessing the source.
  local unattributed = {}
  for _, key in ipairs({ "m", "d" }) do
    if blocked[key] and not attributed[key] then table.insert(unattributed, key) end
  end
  add("其他效果", unattributed)
  table.sort(details)
  append(states, "reveal_restriction", "qiao_portrait_reveal", table.concat(details, "\n"),
    Text.generalPositionLabel(blocked.m, blocked.d))
end

-- 旗标汇总与受益者标签共用结算的排名，不保存上一次的领先者。
local jiupin = {
  { kind = "hand", short = "抵", effect = "抵消牌后摸牌" },
  { kind = "kills", short = "杀", effect = "使用【杀】次数上限" },
  { kind = "hp", short = "桃", effect = "对濒死角色使用【桃】回复量" },
}

function M.jiupinSummary(room)
  local lines = {}
  local players = room:getPresentPlayers()
  for _, item in ipairs(jiupin) do
    local result = "无"
    for _, player in ipairs(players) do
      local n = Wei.rank(room, player, item.kind)
      if n > 0 then
        result = seat(player) .. " +" .. n
        break
      end
    end
    table.insert(lines, item.effect .. "：" .. result)
  end
  return table.concat(lines, "\n")
end

local function appendJiupin(room, states, player, append)
  if player.kingdom ~= "wei" then return end
  local labels, details = {}, {}
  for _, item in ipairs(jiupin) do
    local n = Wei.rank(room, player, item.kind)
    if n > 0 then
      table.insert(labels, item.short .. "+" .. n)
      table.insert(details, item.effect .. "+" .. n .. "。")
    end
  end
  if #labels > 0 then
    append(states, "qiao_jiupin", "qiao__jiupin_zhongzhenggao",
      table.concat(details, "\n"), table.concat(labels, " "), "九品")
  end
end

function M.append(states, player, append)
  local room = Fk:currentRoom()
  if not room or not SP.present(player) then return end
  appendJiupin(room, states, player, append)
  for _, entry in ipairs(entries) do
    local mark, name, render, value, enabled = table.unpack(entry, 1, 5)
    local state = player:getMark(mark)
    if state ~= 0 and (type(state) ~= "table" or next(state)) and (not enabled or enabled(player)) then
      local description = render
      if type(render) == "function" then description, value = render(state, player) end
      if description then append(states, mark, name, description, value, entry.displayTitle) end
    end
  end
  appendReveal(states, player, append)

  local suits = table.map(player:getTableMark(bladeSuits), function(record) return record.suit end)
  local symbols = Deck.suitSymbols(suits)
  if symbols ~= "" then
    append(states, bladeSuits, "qiao__blade_skill",
      "不能使用" .. symbols .. "花色的手牌。", symbols, "偃月刀")
  end

  local related = {}
  for _, entry in ipairs(player:getTableMark(tempGrants)) do
    local source = room:getPlayerById(entry.source)
    local pingming = entry.skill == "qiao__skill_shu013_2"
    local skill = pingming and "qiao__skill_em_shu013_2" or "qiao__skill_em_wei014_2"
    local grant = Fk:translate(entry.skill)
    if source then
      append(states, tempGrants .. source.id .. entry.skill, skill,
        ("从%s获得〖%s〗，直到%s下回合开始。"):format(seat(source), grant, seat(source)))
    end
  end
  local ownTarget = player:getMark(WuHistory.FENXUN_MARK)
  for _, other in ipairs(room.alive_players) do
    if (other.id == ownTarget or other:getMark(WuHistory.FENXUN_MARK) == player.id) and SP.present(other) then
      table.insert(related, other.id)
    end
  end
  local description = distanceEffect(related, seat(player) .. "与%s的双向距离均视为1。")
  if description then append(states, WuHistory.FENXUN_MARK, "qiao__skill_wu016_2", description) end
end

return M
