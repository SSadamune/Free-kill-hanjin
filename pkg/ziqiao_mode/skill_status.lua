-- Read only public, synchronized state for the character panel. Keep the
-- underlying marks and their existing cleanup rules as the source of truth.
local Longfei = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_longfei"
local Deck = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_deck"
local Pojun = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pojun"
local Tieqi = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.tieqi"
local Duanchang = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.qun_duanchang"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local Formation = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_formation"
local ZhenShiJin = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_jin"
local History = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_history"
local WuHistory = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wu_history"
local Tairan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_resources"
local SlashTiming = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
local SlashStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.slash_status"
local Attributes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.portrait_attributes"
local PortraitEffects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.portrait_effects"
local PortraitFormations = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.portrait_formations"
local BuchenMiddle = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local SunChen = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"
local GongsunYuan = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.gongsunyuan"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
local Equipment = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.derived_equipment"
local Derived = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.derived_skills"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local Text = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.portrait_text"
local PromptSkip = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prompt_skip"
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local HanLord = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local seat = Text.seat
local M = {}
local JIAN_MARK = require("packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.recommendations").mark
local ZANSHI_SKILL = "ziqiao__skill_em_am_wei002_jin009_2"
local ZANSHI_USED = "ziqiao_zanshi_used-turn"
local ZANSHI_DECREASE = "ziqiao__skill_em_am_wei002_jin009_2-decrease"
Fk:loadTranslationTable {
  ["ziqiao_skill_status_card_count"] = "用牌计数",
  ["ziqiao_skill_status_card_use"] = "用牌",
  ["ziqiao_skill_status_qianbian_ban"] = "权变禁用",
  ["ziqiao_zhoujun_status"] = "领兵印",
  ["ziqiao_sp_yinbing_protected"] = "引兵保护",
  [JIAN_MARK] = "荐",
}

local suits = { Card.Spade, Card.Club, Card.Heart, Card.Diamond }
function M.fuliSuitMark(suit)
  return "ziqiao_jin016_1_suit" .. suit .. "-turn"
end
local fuli = table.map(suits, M.fuliSuitMark)

M.hengjiang = "ziqiao_hengjiang_limit-turn"
M.luoyi = "ziqiao_wei005_luoyi-turn"

M.tianshuLast = "ziqiao_tianshu_last"
local jiliSkills = { "ziqiao__skill_shu020_1", "ld__jilis" }
local cuipo, jingce, tianshu = "ziqiao__skill_han014_1", "ziqiao__skill_wei032_1", "ziqiao__skill_jin076_2"
local zhukou = "ziqiao__skill_wu088_1"
local suwei = "ziqiao__retinue_skill_suwei_zhongjun"
local tushe = "ziqiao__skill_am_qunhan068_2"
local keji, mouduan = "ziqiao__skill_wu003_1", "ziqiao__skill_wu003_2"
local qinke = "ziqiao__skill_jin035_1"
local neifaBranch = "@ziqiao_neifa-turn"
local tunchu = "ziqiao__skill_shu060_1"

function M.watchesSkill(skillName)
  return Equipment.watchesSkill(skillName) or skillName == Deck.QIANBIAN or table.contains(jiliSkills, skillName)
    or skillName == cuipo or skillName == jingce or skillName == tianshu
    or skillName == zhukou or skillName == suwei or skillName == tushe or skillName == mouduan or skillName == tunchu
    or skillName == keji or skillName == qinke
    or skillName == ZANSHI_SKILL or skillName == "ziqiao__skill_shu039_2" or skillName == HanLord.ZHUANPENG
    or SlashStatus.watchesSkill(skillName) or Attributes.watchesSkill(skillName)
    or PortraitEffects.watchesSkill(skillName) or PortraitFormations.watchesSkill(skillName)
end

local function bonus(description, prefix)
  return function(value)
    local amount = Text.signedNumber(value)
    return description:format(amount), (prefix or "") .. amount
  end
end

local function xueluState(_, player)
  local room = Fk:currentRoom()
  local rem = SlashTiming.remainingUses(player, Player.HistoryTurn)
  if room and room.current == player and player.phase == Player.Finish then
    return ("结束阶段至多弃置同一名其他角色%d张牌。"):format(rem), "弃" .. rem
  end
  return ("结束阶段可弃置一名其他角色至多%d张牌（按剩余【杀】次数计算）。"):format(rem)
end

local function affectedCardName(player, position, own)
  local deputy = position == "deputy"
  local positionName = deputy and "副将牌" or "主将牌"
  local name = deputy and (player.deputyGeneral or "") or player.general
  if name == "anjiang" and own then
    name = player:getMark(deputy and "__heg_deputy" or "__heg_general")
  end
  return Fk.generals[name] and name ~= "anjiang" and Fk:translate(name) or positionName
end

local entries = {
  { HanLord.USED_TRICKS, HanLord.ZHUANPENG, function(used, player)
    if not PublicSkills.isShown(player, HanLord.ZHUANPENG) then return end
    local factions, details = {}, {}
    for _, kingdom in ipairs(Cards.trickKingdoms) do
      if used[kingdom] then
        local name = Fk:translate(kingdom)
        table.insert(factions, kingdom == "wild" and "野" or name)
        table.insert(details, ("%s【%s】"):format(name, Fk:translate(used[kingdom])))
      end
    end
    return table.concat(details, "、"), table.concat(factions, "·")
  end },
  { Tairan.TAIRAN_RECORD, Tairan.TAIRAN_SKILL, function(value)
    local hp, cards = 0, 0
    for _, record in ipairs(value) do
      hp = hp + (record.hp or 0)
      cards = cards + (record.cards or 0)
    end
    if hp == 0 and cards == 0 then return end
    return ("回合结束时回复%d点体力并摸%d张牌。"):format(hp, cards),
      ("回%d摸%d"):format(hp, cards)
  end },
  { "ziqiao_wei022_yuejian-turn", "ziqiao__skill_wei022_2", function(_, player)
    return ("手牌上限的初值为体力上限（%d）。弃牌阶段结束时，若弃牌阶段未弃置牌，摸1张牌。"):format(player.maxHp)
  end },
  { "@@ziqiao__skill_shu004_2_kong", "ziqiao__skill_shu004_2", "直到下次摸牌前，【杀】和【决斗】对{座次}无效。" },
  { "ziqiao_shanzhuan", "ziqiao__skill_am_wei077_2", function(value)
    return require("packages.ziqiao_hanjin.pkg.ziqiao_buchen.caoshuang").status(value)
  end },
  { "@[ziqiao_luanji_suits]", "ziqiao__skill_qun004_1", function(value)
    local symbols = Deck.suitSymbols(value)
    return "发动〖乱击〗时不能再选择" .. symbols .. "牌。", symbols
  end },
  { "ziqiao_jin017_2_cruise", "ziqiao__skill_jin017_2", "杀死角色的奖惩改为摸3张牌。" },
  { M.luoyi, "ziqiao__skill_wei005_1", "使用【杀】或【决斗】造成的伤害+1。" },
  { "ziqiao_shuangxiong_color", "ziqiao__qun_cards_state", function(value)
    local color = value == "red" and "黑色" or value == "black" and "红色" or value == "both" and "红色、黑色"
    if color then return "可以将" .. color .. "牌当【决斗】使用。", color end
  end },
  { "ziqiao__skill_shu004_1_finish-turn", "ziqiao__skill_shu004_1", function(value)
    return ("本回合结束阶段额外卜算%d次。"):format(type(value) == "table" and #value or value)
  end },
  { "ziqiao__skill_shu013_2_turn-turn", "ziqiao__skill_shu013_2", "本回合结束时可弃1张手牌，令一名其他角色获得额外回合。" },
  { Tieqi.POSITIONS, "ziqiao__skill_shu006_2", function(value, player, own)
    local details = {}
    for _, position in ipairs({ "main", "deputy" }) do
      if table.contains(value, position) then
        local name = affectedCardName(player, position, own)
        table.insert(details, name .. "的非锁定技失效。")
      end
    end
    return table.concat(details, "\n"), Text.generalPositionLabel(table.contains(value, "main"), table.contains(value, "deputy"))
  end },
  { "ziqiao_xuelu-turn", "ziqiao__skill_hanwei031_1", xueluState },
  { "ziqiao_zhuliu_run-turn", "ziqiao__skill_weiqun112_1", function(value)
    if value > 0 then
      return ("本回合已连续使用%d张伤害牌。"):format(value), "伤害" .. value
    elseif value < 0 then
      return ("本回合已连续使用%d张非伤害且非回复牌。"):format(-value), "非伤害" .. (-value)
    end
  end },
  { "ziqiao_wu004_zhaxiang_times-turn", "ziqiao__skill_wu004_2", function()
    return "使用红色【杀】无距离限制。"
  end },
  { "ziqiao_wu012_tianyi_win-turn", "ziqiao__skill_wu012_1", function(value)
    return ("使用【杀】无距离限制，且可多指定%d个目标。"):format(value),
      value > 1 and tostring(value) or nil
  end },
  { "ziqiao_wu012_tianyi_lose-turn", "ziqiao__skill_wu012_1", function()
    return "不能使用【杀】。", "禁杀"
  end },
  { "ziqiao_han023_chujian-phase", "ziqiao__skill_han023_1", function(value, player)
    if type(value) ~= "table" then return end
    local players = Text.playersById(value)
    if #players > 0 then
      local sources = Text.seats(players)
      return ("对%s使用【杀】无距离和次数限制。阶段结束时，%s%s对%s造成1点伤害。")
        :format(sources, sources, #players > 1 and "各" or "", seat(player))
    end
  end },
  { neifaBranch, "ziqiao__skill_qun233_1", function(value)
    if value == "basic" then
      return "只能使用基本牌，基本牌的目标上限和攻击范围各+1，其他基本牌的次数上限+1。", "基本牌"
    elseif value == "ziqiao_neifa_nonbasic" then
      return "只能使用非基本牌，不能使用【杀】。前两张锦囊牌的目标上限为2，使用前两张装备牌时各摸两张牌。", "非基本牌"
    end
  end },
  { "ziqiao_skill_han006_1_next_damage-turn", "ziqiao__skill_han006_1", bonus("下次受到的伤害%s。") },
  { "@@ziqiao__skill_han008_1_no_damage-turn", "ziqiao__skill_han008_1", "防止{座次}造成的伤害。" },
  { "ziqiao__skill_han017_2-bonus-turn", "ziqiao__skill_han017_2", bonus("拼点牌点数%s。") },
  { "@[ziqiao_kannan_damage]-turn", "ziqiao__skill_han017_1", bonus("使用下一张【杀】造成的伤害%s。") },
  { Quan.YUJUE_DRAW_MARK, "ziqiao__skill_han003_1", function(value)
    return ("下次造成伤害后，摸牌%d次，每次2张（共%d张）。"):format(value, 2 * value), "摸" .. 2 * value
  end },
  { Quan.ZHENGPI_TWICE_MARK, "ziqiao__skill_wei021b_1", function()
    return "每个出牌阶段至多发动两次。"
  end },
  { Quan.WUDANG_PENDING_MARK, "ziqiao__retinue_skill_wudang_feijun", function(value)
    return ("还能防止%d次回复体力。回合结束时，每剩1次，每个区域各弃置1张牌。"):format(value),
      value > 1 and ("×" .. value) or nil
  end, displayTitle = "飞军" },
  { "ziqiao_jinqu-turn", "ziqiao__skill_weijin053_2", function(value)
    return ("手牌上限+%d，〖奇制〗可发动次数+%d。"):format(value, value), tostring(value)
  end },
  { "ziqiao_sp_qianya", "ziqiao__skill_shu050_2", "【杀】和锦囊牌对{座次}无效。" },
  { "ziqiao_sp_ge_suits", "ziqiao_sp_ge", function(value)
    if type(value) ~= "table" or (value.count or 0) <= 0 then return end
    local symbols = Deck.suitSymbols(value.suits or {})
    local text = symbols ~= "" and (value.count .. " " .. symbols) or tostring(value.count)
    return ("当前置于武将牌上的“戈”共%d张（%s）。"):format(value.count, symbols), text
  end },
  { "ziqiao_sp_kuaijian-phase", "ziqiao__skill_jin088_2", function(value)
    if value == 1 then return "本出牌阶段结束时失去1点体力。", "失去体力" end
    if value == 2 then return "本出牌阶段结束时弃置两张牌。", "弃牌" end
  end },
  { "ziqiao_sp_xinghuo", "ziqiao__skill_wu088_3", function(value)
    return ("造成的火焰伤害+%d。"):format(value), value > 1 and ("+" .. value) or nil
  end },
  { "ziqiao_sp_gongfen", "ziqiao__skill_shu039_2", function(value, player)
    local sk = Fk.skills["ziqiao__skill_shu039_2"]
    local room = Fk:currentRoom()
    if value <= 0 or not player or not PublicSkills.isShown(player, "ziqiao__skill_shu039_2")
      or (sk and not sk:isEffectable(player)) or not room then
      return
    end
    local met, lost, count = SP.gongfenConditionMet(room, player)
    if not met then return end
    return ("%s势力已损失的体力共%d点，超过势力人数%d。%s势力角色均能触发残躯。"):format(Fk:translate(player.kingdom), lost, count, Fk:translate(player.kingdom))
  end },
  { "ziqiao_sp_guanchao-phase", "ziqiao__skill_wu052_1", function(value)
    if type(value) ~= "table" or not value.dir then return end
    local increasing = value.dir == "inc"
    local dirText = increasing and "递增" or "递减"
    if value.locked then
      return ("已选%s并以无点数牌起手，后续无法再使用牌。"):format(dirText), dirText .. "-"
    elseif value.lastStr then
      local badge = (increasing and "大于" or "小于") .. value.lastStr
      return ("须按点数严格%s使用牌（上一张点数：%s），使用牌时摸一张牌。"):format(dirText, value.lastStr), badge
    end
    return ("须按点数严格%s使用牌，使用牌时摸一张牌。"):format(dirText), dirText
  end },
  { "ziqiao_sp_jilei-turn", "ziqiao__skill_wei042_2", function(value)
    if type(value) ~= "table" or #value == 0 then return end
    local labels = { basic = "基本", trick = "锦囊", equip = "装备" }
    local names = {}
    for _, key in ipairs({ "basic", "trick", "equip" }) do
      if table.contains(value, key) then
        table.insert(names, labels[key])
      end
    end
    if #names == 0 then return end
    local text = table.concat(names, " ")
    return ("不能使用或打出%s手牌。"):format(table.concat(names, "、")), text
  end },
  { "ziqiao_sp_wanglie_ban-phase", "ziqiao__skill_shu067_1", function()
    return "不能再使用手牌。"
  end },
  { "ziqiao_sp_xiongling", "ziqiao__skill_qun209_2", "受到火焰伤害+1；每张【南蛮入侵】首次造成伤害后，{座次}与伤害来源各摸一张牌。" },
  { "ziqiao_sp_chonge", "ziqiao__skill_wei067_2", "跳过弃牌阶段。" },
  { SP.LIANTUN_MARK, "ziqiao__skill_han070_2", function(value)
    if type(value) == "table" and (value.atk or 0) > 0 then
      return "小势力角色在阵法中视为同势力。"
    end
  end },
  { SP.RUNWEI_OWNERS, "ziqiao__skill_wu078_1", function(_, player)
    local details = {}
    for _, source in ipairs(SP.runweiSources(Fk:currentRoom(), player)) do
      local who = seat(source)
      table.insert(details, ("直到%s下回合开始，可消耗%s的国战标记，或将%s的一枚国战标记当【杀】或【闪】使用或打出。"):format(who, who, who))
    end
    if #details > 0 then return table.concat(details, "\n") end
  end },
  { Longfei.SHARED_MARK, Longfei.LONG_FEI, function(value)
    if value > 0 then
      return ("拥有%d个共享翼从。"):format(value), tostring(value)
    end
  end },
  { "@ziqiao_zhaoran-phase", "ziqiao__skill_jin003_1", function(value)
    if value == " " then return "手牌公开。尚无花色结算过失去最后一张手牌的效果。" end
    return "手牌公开。已结算失去最后一张手牌的花色：" .. value .. "。", value
  end },
  { "ziqiao_mushun_punish-turn", "ziqiao__retinue_skill_mushun", "下次弃置牌或被其他角色弃置牌后，失去1点体力。" },
  { "ziqiao__skill_han017_1-locked-turn", "ziqiao__skill_han017_1", "不能再次发动〖戡难〗。" },
  { "ziqiao__skill_hanwu071_2-turn", "ziqiao__skill_hanwu071_2", "〖诫言〗失效。", "失效" },
  { "ziqiao__skill_shujin082_1-turn", "ziqiao__skill_shujin082_1", "〖孑守〗失效。", "失效" },
  { "ziqiao_luanchang_active", "ziqiao__skill_em_qun006_2", function(_, player)
    local room = Fk:currentRoom()
    local used = room and room.current and room.current:getMark("ziqiao_luanchang_count-turn") or 0
    return ("直到%s下回合开始，所有角色使用【酒】无次数限制，每回合【酒】和【桃】合计至多使用3张。本回合已使用%d张。")
      :format(seat(player), used), used > 0 and used .. "/3" or nil
  end },
  { "@@lure_tiger-turn", "@@lure_tiger-turn", "移出游戏，直到当前回合结束。" },
  { "@@ziqiao_xizhen-turn", "ziqiao__skill_qun079_1", "不能使用或打出牌。" },
  { BuchenMiddle.WEIGU_SUITS, "ziqiao__skill_shuwu081_1", function(suits)
    local symbols = Deck.suitSymbols(suits)
    return "不能使用" .. symbols .. "花色的牌。", symbols
  end },
  { "@ziqiao_duduan-turn", "ziqiao__skill_shu091_1", function(value)
    local names = table.map(value, function(id) return Fk:translate(id) end)
    return "不能使用或打出【" .. table.concat(names, "】或【") .. "】。", table.concat(names, "／")
  end },
  { "@@ziqiao_skill_han005_2_source-noclear", "ziqiao__skill_han005_2", "因普通【杀】造成或受到的伤害+1。" },
  { "@ziqiao_jin018_wudu", "ziqiao__skill_jin018_2", "手牌对所有角色公开。" },
  { "@@ziqiao_bazhen_viewas", "ziqiao__retinue_skill_bazhenbing_viewas", "本次【调虎离山】结算中，可以将1张【杀】当【无懈可击】使用。" },
  { "@@command4_effect-turn", "command4", function() return Fk:translate(":command4") .. "。" end },
  { "@@command5_effect-turn", "command5", function() return Fk:translate(":command5") .. "。" end },
  { "@[ziqiao_keqing]", "ziqiao__skill_jin013_2", function(value)
    local details = {}
    for _, source in ipairs(Text.playersById(value)) do
      table.insert(details, ("直到%s再次发动〖克清〗或死亡，横置期间每次使用或打出牌时弃置一张牌。"):format(seat(source)))
    end
    if #details > 0 then return table.concat(details, "\n"), #details > 1 and tostring(#details) or nil end
  end },
  { "@[ziqiao_bingzhou_pairs]", "ziqiao__retinue_skill_bingzhou_langqi", function(value)
    local names = {}
    local room = Fk:currentRoom()
    for _, pair in ipairs(value) do
      local other = room:getPlayerById(type(pair) == "table" and pair.other or pair)
      if other then table.insertIfNeed(names, Fk:translate("seat#" .. other.seat)) end
    end
    if #names == 0 then return end
    return "{座次}与" .. table.concat(names, "、") .. "的双向距离均视为1。", table.concat(names, "／")
  end, displayTitle = "狼骑" },
}

-- 公开的武将牌列表统一由头像接管，避免原生文字标记重复显示。戮的势力与牌数可以不同。
M.generalPileMarks = {
  [JIAN_MARK] = true,
  [SunChen.pile] = true,
  [SunChen.factions] = true,
  [GongsunYuan.pile] = true,
}

local watched = {
  -- 只由手牌上限、攻击范围汇总显示的标记也要刷新头像。
  [M.hengjiang] = true, [SP.YAJUN_MARK] = true, [SP.QINKE_MARK] = true,
  [ZhenShiJin.RANGE] = true, [SP.SUXING_BONUS_MARK] = true, ["@ziqiao_gongqi-turn"] = true,
  ["ziqiao_kangrui_limit-turn"] = true, ["ziqiao_kongyin-turn"] = true,
  [Formation.FEIYING_LAYERS_MARK] = true,
  ["@ziqiao_langji-turn"] = true, -- 旧录像的独立标签由距离汇总替代。
  [History.USE_COUNT] = true,
  [History.PHASE_USE_COUNT] = true,
  [History.USE_OR_RESPOND_COUNT] = true,
  [WuHistory.USED_MARK] = true,
  [SP.QINKE_SUITS] = true,
  ["ziqiao_luanchang_count-turn"] = true,
  ziqiao_zhoujun_draw = true, ziqiao_zhoujun_slash = true, ziqiao_zhoujun_hand = true,
  [Deck.BAN_DISPLAY] = true,
  [Deck.BAN_SUITS] = true,
  [Deck.USED_SUITS] = true,
  [Pojun.COUNT] = true,
  [Pojun.CARDS] = true,
  [Duanchang.DISPLAY_MARK] = true,
  [Duanchang.PRIVATE_MARK] = true,
  ["@ziqiao_zhongping_cards"] = true, -- 技能卡由「拥有」汇总，拦截原生标记。
  [Derived.MARK] = true,
  [require("packages.ziqiao_hanjin.pkg.ziqiao_bingqing.bajia").mark] = true,
  [Locked.extraSkillKey] = true,
  [ZANSHI_USED] = true,
  [ZANSHI_DECREASE] = true,
  [SP.ZHUKOU_DONE] = true,
  ["ziqiao_sp_anguo_state"] = true,
  [SP.QIMEI_HAND_DONE] = true,
  [SP.QIMEI_HP_DONE] = true,
  [SP.QIMEI_PARTNER] = true,
  [SP.QIMEI_OWNER] = true,
  ["ziqiao_sp_yinbing_protected"] = true,
  ["ziqiao_sp_yinbing_targets"] = true,
}
for _, entry in ipairs(entries) do watched[entry[1]] = true end
for _, mark in ipairs(fuli) do watched[mark] = true end

function M.watches(mark)
  return watched[mark] == true or M.generalPileMarks[mark] == true or SlashStatus.watches(mark)
    or PortraitEffects.watches(mark) or PortraitFormations.watches(mark) or PromptSkip.watches(mark) or Attributes.watches(mark)
end

local function append(states, id, skill, description, value, displayTitle)
  table.insert(states, {
    id = id, title = Fk:translate(skill), description = description, value = value or "",
    parameterized = value ~= nil, displayTitle = displayTitle,
  })
end

local function appendQimei(states, id, owner, other, partner)
  local a, b = seat(owner), seat(other)
  local rule = ("直到%s下回合开始，%s的手牌数或体力值变至与%s相同时，%s摸一张牌；%s变至与%s相同时，%s摸一张牌。每回合每项各限一次。")
    :format(a, a, b, b, b, a, a)
  append(states, id, "ziqiao__skill_jin088_1", rule, seat(partner))
  Text.addTriggerProgress(states[#states], {
    { "本回合手牌：", owner:getMark(SP.QIMEI_HAND_DONE) <= 0 },
    { "体力：", owner:getMark(SP.QIMEI_HP_DONE) <= 0 },
  })
end

local function appendDuanchang(states, player, own)
  local affected = player:getMark(Duanchang.DISPLAY_MARK)
  if affected == 0 then return end
  if type(affected) ~= "table" then
    append(states, Duanchang.DISPLAY_MARK, Duanchang.SKILL, "一张武将牌永久失去当时拥有的技能。")
    return
  end

  local details = {}
  for _, name in ipairs(affected.shown) do
    table.insert(details, Fk:translate(name) .. "永久失去当时拥有的技能。")
  end
  local hidden = own and player:getTableMark(Duanchang.PRIVATE_MARK) or {}
  for i = 1, affected.hidden do
    local name = hidden[i] and Fk:translate(hidden[i]) or "暗置武将牌"
    table.insert(details, name .. "永久失去当时拥有的技能。")
  end
  local positions = affected.positions or {}
  local value = Text.generalPositionLabel(table.contains(positions, "main"), table.contains(positions, "deputy"))
  if not value and #details == 2 then value = "双将" end
  append(states, Duanchang.DISPLAY_MARK, Duanchang.SKILL, table.concat(details, "\n"), value)
end

local function cardHistorySummary(player, visible)
  local hasMouduan, hasKeji = visible(mouduan), visible(keji)
  -- 非基本牌分支的效果持续到回合结束，锦囊和装备各自从本回合第一张开始数。
  local neifa = player:getMark(neifaBranch) == "ziqiao_neifa_nonbasic"
  local parts, details = {}, {}
  local function add(value, explanation)
    if value ~= "" then table.insert(parts, value) end
    table.insert(details, { label = explanation })
  end
  local types, usedSuits, colors = {}, {}, {}
  if hasMouduan or hasKeji or neifa then
    for _, record in ipairs(WuHistory.used(player)) do
      if hasMouduan or neifa then types[record.type] = (types[record.type] or 0) + 1 end
      if hasMouduan then table.insertIfNeed(usedSuits, record.suit) end
      if hasKeji and record.phase == Player.Play and record.color then colors[record.color] = true end
    end
  end
  local symbols = Deck.suitSymbols(usedSuits)
  if hasMouduan and next(types) then
    local names = (types[Card.TypeBasic] and "基" or "") .. (types[Card.TypeTrick] and "锦" or "")
      .. (types[Card.TypeEquip] and "装" or "")
    add(names .. (symbols ~= "" and " " .. symbols or ""),
      ("〖谋断〗：本回合已使用的牌类别为%s，花色为%s。"):format(names, symbols ~= "" and symbols or "无"))
  end
  if colors[Card.Red] or colors[Card.Black] then
    local value = (colors[Card.Red] and "红" or "") .. (colors[Card.Black] and "黑" or "")
    add(value, "〖克己〗：本回合出牌阶段已使用的牌的颜色为" .. value .. "。")
  end
  if neifa and (types[Card.TypeTrick] or types[Card.TypeEquip]) then
    local tricks, equips = types[Card.TypeTrick] or 0, types[Card.TypeEquip] or 0
    add(("锦%d装%d"):format(tricks, equips),
      ("〖内伐〗：本回合已使用%d张锦囊牌、%d张装备牌，各自前两张生效。"):format(tricks, equips))
  end
  -- 花色集合相同时只在标签上列一次，详情仍按技能分别解释。
  local both = visible(qinke) and Deck.suitSymbols(player:getTableMark(SP.QINKE_SUITS)) or ""
  local hand = visible(Deck.QIANBIAN) and Deck.suitSymbols(player:getTableMark(Deck.USED_SUITS)) or ""
  if both ~= "" then
    local prefix = symbols ~= "" or (hand ~= "" and hand ~= both)
    add(both == symbols and "" or (prefix and "含打出" or "") .. both,
      "〖勤恪〗：本回合已使用或打出的花色为" .. both .. "。")
  end
  if hand ~= "" then
    local prefix = symbols ~= "" or both ~= ""
    add((hand == symbols or hand == both) and "" or (prefix and "手牌" or "") .. hand,
      "〖权变〗：本出牌阶段已使用的手牌花色为" .. hand .. "。")
  end
  return parts, details
end

local function appendCardCount(states, player, own)
  -- 每项用牌统计单独判断视角，公开的计数不能带出暗置技能的口径或提示。
  local function visible(name)
    return PublicSkills.isShown(player, name) or (own and Fk.skills[name] and player:isFakeSkill(name))
  end
  local jili = table.find(jiliSkills, visible)
  local hasJingce, hasZhukou = visible(jingce), visible(zhukou)
  local zhukouDone = player:getMark(SP.ZHUKOU_DONE) > 0
  local turnUsed = player:getMark(History.USE_COUNT)
  local used = (visible(cuipo) or visible(suwei) or (hasZhukou and not zhukouDone))
    and turnUsed or nil
  local total = (jili or hasJingce) and player:getMark(History.USE_OR_RESPOND_COUNT) or nil
  local phaseUsed = player:getMark(History.PHASE_USE_COUNT)
  local showTurn = (used or 0) > 0 or (total or 0) > 0
  local showPhaseUse = phaseUsed > 0 and player.phase == Player.Play and visible(tushe)
  local summary, explanations = cardHistorySummary(player, visible)
  if not showTurn and not showPhaseUse and #summary == 0 then return end
  local combined = #summary > 0 or (showTurn and showPhaseUse)
  local parts, details = {}, {}
  if showTurn then
    local value = used and total and used ~= total and ("%d(%d)"):format(used, total) or tostring(total or used)
    table.insert(parts, combined and "回合" .. value or value)
    local counts
    if used and total then
      counts = ("本回合已使用%d张牌、已使用或打出%d张牌。"):format(used, total)
    elseif used then
      counts = ("本回合已使用%d张牌。"):format(used)
    else
      counts = ("本回合已使用或打出%d张牌。"):format(total)
    end
    table.insert(details, { label = counts })
    if hasZhukou then
      local n = zhukouDone and player:getMark(SP.ZHUKOU_DRAW) or math.min(5, turnUsed)
      local rule = ("本回合首次造成伤害后可摸%d张牌。"):format(n)
      table.insert(details, zhukouDone and { label = "〖逐寇〗：", value = "已触发", tone = "loss", suffix = " " .. rule }
        or { label = "〖逐寇〗：" .. rule })
    end
    if jili then
      local nextCard = total + 1
      local condition = player:getAttackRange() == nextCard and "" or ("如果你的攻击范围为%d，"):format(nextCard)
      table.insert(details, { label = ("〖蒺藜〗：%s你下一次使用或打出牌时，可以摸%d张牌。"):format(condition, nextCard) })
    end
    if hasJingce then
      local remaining = player.hp - total
      local guidance = remaining > 0 and ("需再使用或打出%d张牌触发。"):format(remaining)
        or ("回合结束时可以摸%s张牌。"):format(remaining == 0 and "两" or "一")
      table.insert(details, { label = "〖精策〗：" .. guidance })
    end
  end
  if showPhaseUse then
    local nextUse = phaseUsed + 1
    table.insert(parts, combined and "阶段" .. phaseUsed or tostring(phaseUsed))
    table.insert(details, { label = ("本出牌阶段已使用%d张牌（下一张为第%d张）。"):format(phaseUsed, nextUse) })
    table.insert(details, { label = ("〖图射〗：本阶段第%d张牌指定%d名目标后，可以摸%d张牌。"):format(nextUse, nextUse, nextUse) })
  end
  table.insertTable(parts, summary)
  table.insertTable(details, explanations)
  local title = combined and "ziqiao_skill_status_card_use" or "ziqiao_skill_status_card_count"
  local description = table.map(details, function(line)
    return line.label .. (line.value or "") .. (line.suffix or "")
  end)
  append(states, "card_count", title, table.concat(description, "\n"), table.concat(parts, " "))
  local entry = states[#states]
  details[1].label = entry.title .. "：" .. details[1].label
  entry.tooltipLines = details
end

local function visiblePileIds(player, pileName)
  local pile = player:getPile(pileName)
  if #pile == 0 then return {} end
  if not Self then return table.simpleClone(pile) end
  return table.filter(pile, function(id)
    return Fk:getCardById(id) ~= nil and Self:cardVisible(id)
  end)
end

local function appendYinbing(states, player)
  local room = Fk:currentRoom()
  if not room then return end
  local protected = player:getMark("ziqiao_sp_yinbing_protected")
  local targets = player:getMark("ziqiao_sp_yinbing_targets")
  local selfCount = 0
  local otherProtectors, otherTargets = {}, {}
  local targetTotal = 0
  if type(protected) == "table" then
    for _, item in ipairs(protected) do
      local holder = item and item.holder and room:getPlayerById(item.holder)
      local count = item and tonumber(item.count) or 0
      if holder and count > 0 then
        if holder == player then
          selfCount = selfCount + count
        else
          table.insert(otherProtectors, {
            seat = Fk:translate("seat#" .. holder.seat),
            count = count,
          })
        end
      end
    end
  end
  if type(targets) == "table" then
    for _, item in ipairs(targets) do
      local target = item and item.target and room:getPlayerById(item.target)
      local count = item and tonumber(item.count) or 0
      if target and count > 0 then
        targetTotal = targetTotal + count
        table.insert(otherTargets, {
          seat = Fk:translate("seat#" .. target.seat),
          count = count,
        })
      end
    end
  end

  local zePile = player:getPile("ziqiao_sp_ze")
  local zeIds = visiblePileIds(player, "ziqiao_sp_ze")
  local zeQml = #zeIds > 0 and {
    uri = "LunarLtk.Pages.InfoPopups",
    name = "ViewPile",
    prop = { name = "ziqiao_sp_ze", ids = zeIds },
  } or nil

  if selfCount > 0 then
    local details = { ("受%s的〖引兵〗保护，剩余%d张“帻”。"):format(seat(player), selfCount) }
    for _, item in ipairs(otherProtectors) do
      table.insert(details, ("被%s的〖引兵〗保护，剩余%d张“帻”。"):format(item.seat, item.count))
    end
    for _, item in ipairs(otherTargets) do
      table.insert(details, ("〖引兵〗保护%s，剩余%d张“帻”。"):format(item.seat, item.count))
    end
    local badgeCount = math.max(selfCount + targetTotal, #zePile)
    append(states, "ziqiao_sp_ze", "ziqiao_sp_yinbing_protected",
      table.concat(details, "\n"), tostring(badgeCount))
    states[#states].qml = zeQml
  else
    if #otherTargets > 0 then
      local details = {}
      for _, item in ipairs(otherTargets) do
        table.insert(details, ("〖引兵〗保护%s，剩余%d张“帻”。"):format(item.seat, item.count))
      end
      local badgeCount = math.max(targetTotal, #zePile)
      append(states, "ziqiao_sp_ze", "ziqiao_sp_ze",
        table.concat(details, "\n"), tostring(badgeCount))
      states[#states].qml = zeQml
    end
    if #otherProtectors > 0 then
      local details = {}
      for _, item in ipairs(otherProtectors) do
        table.insert(details, ("被%s的〖引兵〗保护，剩余%d张“帻”。"):format(item.seat, item.count))
      end
      append(states, "ziqiao_sp_yinbing_protected", "ziqiao_sp_yinbing_protected",
        table.concat(details, "\n"))
    end
  end
end

local function appendGeneralPile(states, player, mark)
  local cards = player:getTableMark(mark)
  if #cards == 0 then return end
  local names = table.map(cards, function(name) return Fk:translate(name) end)
  local description = ("%s（共%d张）：%s。"):format(Fk:translate(mark), #cards, table.concat(names, "、"))
  if mark == SunChen.pile then
    local factions = table.map(player:getTableMark(SunChen.factions), function(k) return Fk:translate(k) end)
    description = description .. "\n所含势力：" .. (#factions > 0 and table.concat(factions, "、") or "无") .. "。"
  end
  append(states, mark, mark, description .. "点击查看。", tostring(#cards))
  states[#states].qml = {
    uri = "LunarLtk.Pages.InfoPopups",
    name = "ViewGeneralPile",
    prop = { name = mark, cardNames = cards },
  }
end

local function appendDerived(states, player)
  local grants = table.simpleClone(player:getTableMark(Derived.MARK))
  Equipment.appendVirtual(grants, player)
  if #grants == 0 then return end
  local room = Fk:currentRoom()
  local skills, names, byId = {}, {}, {}
  for _, grant in ipairs(grants) do
    local item = byId[grant.skill]
    if not item then
      item = { name = Fk:translate(grant.skill), description = Fk:getDescription(grant.skill), sources = {} }
      byId[grant.skill] = item
      table.insert(skills, item)
      table.insert(names, item.name)
    end
    local from = room:getPlayerById(grant.from)
    local owner = grant.from == player.id and "自己的" or from and seat(from) or ""
    if grant.via == Locked.extraSkillKey then
      local general = player:getTableMark(Locked.extraSkillKey).general
      table.insertIfNeed(item.sources, "地主特权·额外技能" .. (general and "（" .. Fk:translate(general) .. "）" or ""))
    elseif grant.via == Locked.retinueKey then
      table.insertIfNeed(item.sources, "农民特权·额外兵种")
    elseif grant.via then
      table.insertIfNeed(item.sources, owner .. "〖" .. Fk:translate(grant.via) .. "〗")
    else
      item.direct = true
    end
  end
  for _, item in ipairs(skills) do
    local origin = #item.sources > 0 and "来自" .. table.concat(item.sources, "、") or ""
    if item.direct then origin = origin == "" and "直接获得" or origin .. "，另有直接获得" end
    item.heading = item.name .. "（" .. origin .. "）"
  end
  table.insert(states, {
    id = Derived.MARK, action = "derivedSkills", title = "拥有", skills = skills,
    value = #names > 2 and ("衍生技能×%d"):format(#names) or table.concat(names, " "),
  })
end

local function collectStates(player, own)
  local states = {}
  if not player or player.dead then return states end
  local slash = SlashStatus.forPlayer(player)
  if slash then table.insert(states, slash) end
  for _, entry in ipairs(entries) do
    local mark, skill, render, parameter = table.unpack(entry)
    local value = player:getMark(mark)
    if value ~= 0 and (type(value) ~= "table" or next(value)) then
      local description = render
      if type(render) == "function" then description, parameter = render(value, player, own) end
      if description then
        if description:find("{座次}", 1, true) then description = description:gsub("{座次}", seat(player)) end
        if parameter then
          append(states, mark, skill, description, parameter, entry.displayTitle)
        else
          -- Constant binary effects can repeat. A renderer may intentionally
          -- leave a single charge unparameterized.
          local count = type(render) == "string" and type(value) == "number" and math.max(1, value) or 1
          for _ = 1, count do append(states, mark, skill, description, nil, entry.displayTitle) end
        end
      end
    end
  end
  if PublicSkills.isShown(player, ZANSHI_SKILL) then
    local used = player:getMark(ZANSHI_USED)
    local limit = math.max(0, 3 - player:getMark(ZANSHI_DECREASE))
    append(states, ZANSHI_USED, ZANSHI_SKILL,
      ("本回合已发动%d次〖攒势〗，上限%d次。"):format(used, limit),
      ("%d/%d"):format(used, limit))
  end
  local room = Fk:currentRoom()
  if room then
    local partnerId = player:getMark(SP.QIMEI_PARTNER)
    for _, other in ipairs(room.alive_players) do
      local outgoing = other.id == partnerId
      local incoming = other:getMark(SP.QIMEI_PARTNER) == player.id
      if (outgoing or incoming) and SP.present(player) and SP.present(other) then
        if outgoing then appendQimei(states, SP.QIMEI_PARTNER, player, other, other) end
        if incoming then appendQimei(states, SP.QIMEI_OWNER, other, player, other) end
      end
    end
  end
  Attributes.append(states, player)
  appendYinbing(states, player)
  appendDuanchang(states, player, own)
  if PublicSkills.isShown(player, tunchu) and #player:getPile("ziqiao_sp_liang") > 0 then
    append(states, "ziqiao_tunchu_slash_ban", tunchu, "不能使用【杀】。")
  end
  appendDerived(states, player)

  local banned = {}
  for index, mark in ipairs(fuli) do
    if player:getMark(mark) > 0 then table.insert(banned, suits[index]) end
  end
  if #banned > 0 then
    local symbols = Deck.suitSymbols(banned)
    append(states, "fuli", "ziqiao__skill_jin016_1",
      "不能使用或打出" .. symbols .. "牌。", symbols)
  end

  local bannedSuits = Deck.suitSymbols(Deck.bannedSuits(player))
  local legacySuits = player:getMark(Deck.BAN_DISPLAY)
  if bannedSuits == "" and type(legacySuits) == "string" then bannedSuits = legacySuits end
  if bannedSuits ~= "" then
    append(states, Deck.BAN_DISPLAY, "ziqiao_skill_status_qianbian_ban", "禁止使用的手牌花色：" .. bannedSuits, bannedSuits)
  end

  local pojunCount = player:getMark(Pojun.COUNT)
  if pojunCount > 0 then
    local ownCards = Self == player and not Fk:currentRoom().observing and player:getTableMark(Pojun.CARDS) or {}
    append(states, Pojun.COUNT, "ziqiao__skill_wu020_2",
      ("当前回合结束时返还暂扣的%d张牌。"):format(pojunCount), tostring(pojunCount))
    if #ownCards > 0 then
      states[#states].cards = ownCards
      states[#states].action = "pojun"
    end
  end

  appendGeneralPile(states, player, JIAN_MARK)
  appendGeneralPile(states, player, SunChen.pile)
  appendGeneralPile(states, player, GongsunYuan.pile)

  appendCardCount(states, player, own)
  PortraitEffects.append(states, player, append)
  PortraitFormations.append(states, player, append)
  PromptSkip.appendStates(states, player, own)
  if PublicSkills.isShown(player, tianshu) then
    local colors = { [Card.Red] = "红色", [Card.Black] = "黑色", [Card.NoColor] = "无色" }
    local color = colors[Fk:currentRoom():getBanner(M.tianshuLast)]
    append(states, M.tianshuLast, tianshu, color and ("上次生效的判定结果为" .. color .. "。")
      or "本局尚无生效的判定结果。", color or "未判定")
  end
  return states
end

function M.forPlayer(player, own)
  return PublicState.withQuery(collectStates, player, own)
end

return M
