local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Mode = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.mode"
local Client = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
local Session = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.session"
local extension = Package:new("ziqiao_mode", Package.SpecialPack)
extension.extensionName = "ziqiao_hanjin"
extension:loadSkillSkelsByPath("./packages/ziqiao_hanjin/pkg/ziqiao_mode/skills")
extension:loadSkillSkels { require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.debug_mode").skill }
local lockedExtension = Package:new("ziqiao_locked_modes", Package.SpecialPack)
lockedExtension.extensionName = "ziqiao_hanjin"

local unusedGameSettings = {
  generalNum = true,
  generalTimeout = true,
  timeoutAsGeneralTimeout = true,
  enableDeputy = true,
  disableSameConvert = true,
}

-- Register after all extensions are installed; ziqiao_hanjin may load before hegemony.
-- Do not create a second boardgame: Fk:loadPackages() iterates Fk.boardgames and
-- postLoads every entry. The views below share the registered board's engine and classes.
Fk:addPostLoadFunc(function()
  local base = assert(Fk.game_modes.new_heg_mode, "Ziqiao requires the hegemony extension")
  Mode.installRules()
  Session.installServer()
  local board = assert(Fk:getBoardGame(base.name), "Ziqiao requires the hegemony boardgame")
  board.client_klass = Client
  local boards = {}
  for _, name in ipairs(Modes.names) do
    local settings = table.clone(board.ui_settings)
    for _, group in ipairs(settings) do
      if group.title == "Properties" then group._qml = Mode.gamePropertiesQml end
      -- The stock room summary uses the same descriptors and reads saved values even for disabled rows.
      group._children = table.filter(group._children, function(row)
        local key = row._settingsKey
        if key == "enableFreeAssign" then
          if Modes.isLocked(name) then return false end
          -- 只改汉晋自己的设置副本。旧版自由选将偏好不能解锁隐藏信息。
          row._settingsKey = Modes.debugSetting
          row.title = Modes.debugSetting
          row.subTitle = "help: " .. Modes.debugSetting
        end
        return not unusedGameSettings[key]
          and (key ~= "luckTime" or name == Modes.free)
      end)
    end
    boards[name] = setmetatable({
      page = { url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoRoom.qml" },
      ui_settings = settings,
    }, { __index = board })
  end
  local getBoardGame = Fk.getBoardGame
  function Fk:getBoardGame(name)
    return boards[name] or getBoardGame(self, name)
  end
  for _, name in ipairs(Modes.names) do
    local mode = Mode.create(base, name)
    mode.game_name = base.game_name
    -- Keep the old mode registered for saved rooms and recordings.
    if name ~= Modes.locked then
      local pack = Modes.isLocked(name) and lockedExtension or extension
      pack:addGameMode(mode)
    end
    Fk:addGameMode(mode)
  end
  Fk:loadDisabled()
end)

Fk:loadTranslationTable {
  [Modes.debugSetting] = "调试模式",
  ["help: " .. Modes.debugSetting] = "允许自由选将，所有真人可查看并获得隐藏牌、调试角色和武将。本局不计胜负。",
  ["ziqiao_game_over_wild"] = "野",
  ["#ziqiao_temporary_effect_ended"] = "%from 的〖%arg〗效果结束",
  ["ziqiao_wolves"] = "群狼环鼎",
  ["help: ziqiao_wolves"] = "开启历史事件与奇珍规则。",
  ["ziqiao_locked_landlord"] = "斗地主",
  [":" .. Modes.landlord] = "固定三人，一名地主对两名农民，地主增加1点体力上限和体力。",
  ["ziqiao_landlord_privileges"] = "地主特权",
  ["ziqiao_landlord_extra_offers"] = "额外备选武将牌数",
  ["ziqiao_landlord_skills"] = "拥有技能〖飞扬〗〖跋扈〗",
  ["ziqiao_landlord_wild_mark"] = "获得一枚野心家标记",
  ["ziqiao_landlord_extra_skill"] = "额外技能",
  ["help: ziqiao_landlord_extra_skill"] = "选将阶段，你可以从剩余备选武将牌中获得一个武将技能（部分技能除外）。",
  ["#ZiqiaoExtraSkillChosen"] = "%from 通过地主特权「额外技能」选择了 %arg，获得了〖%arg2〗",
  ["ziqiao_farmer_privileges"] = "农民特权",
  ["ziqiao_farmer_retinue"] = "额外兵种",
  ["help: ziqiao_farmer_retinue"] = "选将阶段，农民各自获得相同的随机兵种。",
  ["ziqiao_farmer_dianhou"] = "获得一枚殿后标记",
  ["ziqiao_farmer_share_hand"] = "互通手牌",
  ["#ZiqiaoNoFarmerRetinue"] = "农民势力没有可用的非限一翼从，本局跳过额外兵种",
  ["ziqiao_locked_2v2"] = "2v2",
  [":" .. Modes.twoVsTwo] = "四人分两方，座次随机，首位少一张初始手牌，末位多一张。",
  ["ziqiao_locked_human_vs_ai"] = "人机对抗",
  [":" .. Modes.humanVsAI] = "二至十人，真人与机器人分属不同势力，按人数分为两方或三方。",
  ["ziqiao_ai_human_hostility"] = "AI对人仇恨度",
  ["ziqiao_hostility_slight"] = "不痛不痒",
  ["ziqiao_hostility_medium"] = "略微针对",
  ["ziqiao_hostility_high"] = "仇视人类",
  ["ziqiao_hostility_crisis"] = "智械危机",
  ["help: ziqiao_hostility_slight"] = "机器人对真人的基础仇恨为 0.05。",
  ["help: ziqiao_hostility_medium"] = "机器人对真人的基础仇恨为 0.15。",
  ["help: ziqiao_hostility_high"] = "机器人对真人的基础仇恨为 0.30。",
  ["help: ziqiao_hostility_crisis"] = "机器人对真人的基础仇恨为 0.50。",
  ["ziqiao_locked_opening_kingdom"] = "开局确定势力",
  ["help: ziqiao_locked_opening_kingdom"] = "选将结束后，所有角色同时确定并公开势力，主副将仍保持暗置。",
  ["ziqiao_locked_battle_royal"] = "鏖战规则",
  ["help: ziqiao_locked_battle_royal"] = "开启后按国战人数和势力条件进入鏖战。",
  ["ziqiao_late_seat_compensation"] = "后置位补偿",
  ["ziqiao_free_late_seat_help"] = "座次号不小于7的玩家，在开局时获得额外补偿",
  ["ziqiao_late_seat_none"] = "无",
  ["ziqiao_late_seat_luck_card"] = "手气卡",
  ["ziqiao_late_seat_dianhou"] = "殿后标记",
  ["help: ziqiao_late_seat_none"] = "",
  ["help: ziqiao_late_seat_luck_card"] = "7 人及以上的对局中，7 号位及之后的玩家各额外获得 1 次手气卡。",
  ["help: ziqiao_late_seat_dianhou"] = "7 人及以上的对局中，7 号位及之后的玩家各额外获得 1 枚殿后标记。",
  ["ziqiao_mode"] = "国战平行时空",
  ["ziqiao_locked_modes"] = "锁定势力国战",
  ["ziqiao_skill_reference_back"] = "后退",
  ["han"] = "汉",
  ["jin"] = "晋",
  [Modes.collection] = "汉晋大合集",
  [":" .. Modes.collection] = "原汁原味的《国战的平行时空》规则和将池。规则和设计思路请参见：<a href=\"https://www.bilibili.com/opus/930248693277261857\">紫乔的专栏</a>",
  [Modes.free] = "平行全时空",
  [":" .. Modes.free] = "仍在施工中，可能不够稳定。未来会包括未发布的汉晋机制、以及各种DLC。适合熟悉汉晋的老玩家食用。",
  [Modes.locked] = "锁定势力国战",
  [":" .. Modes.locked] = "每人从获配势力选主将、副将。",
  ["ziqiao_faction_ban_enabled"] = "势力禁用",
  ["help: ziqiao_faction_ban_enabled"] = "随机禁用势力至最多四个",
  ["ziqiao_faction_ban_disabled_help"] = "不进行势力禁用",
  ["ziqiao_guest_replacement"] = "客将替换",
  ["ziqiao_guest_illustrations"] = "客将",
  ["help: ziqiao_guest_replacement"] = "主势力被禁用的武将牌可作为客将出场",
  ["ziqiao_guest_replacement_disabled_help"] = "禁用客将替换规则",
  ["ziqiao_candidate_kingdoms"] = "备选势力",
  ["help: ziqiao_candidate_kingdoms"] = "候选外的势力不会出现。",
  ["ziqiao_collection_candidates_help"] = "魏、蜀、吴、群固定开启。",
  ["ziqiao_candidate_wei"] = "魏",
  ["ziqiao_candidate_shu"] = "蜀",
  ["ziqiao_candidate_wu"] = "吴",
  ["ziqiao_candidate_qun"] = "群",
  ["ziqiao_candidate_han"] = "汉",
  ["ziqiao_candidate_jin"] = "晋",
  ["ziqiao_kingdom_limit"] = "启用势力数",
  ["help: ziqiao_kingdom_limit"] = "每局从上述势力中随机选择，其余禁用",
  ["ziqiao_offer_count"] = "选将数目",
  ["ziqiao_rule_settings"] = "国战模式规则",
  ["ziqiao_basic_rules"] = "基础规则",
  ["ziqiao_additional_rules"] = "附加规则",
  [Modes.sameConvertSetting] = "开启同名替换",
  ["help: " .. Modes.sameConvertSetting] = "同名武将牌共用一个发将牌位，选将时可替换为合法的同名版本。",
  ["ziqiao_kingdom_declaration"] = "声明势力",
  ["ziqiao_declare_after_selection"] = "选将结束后",
  ["ziqiao_declare_when_needed"] = "确定势力时",
  ["ziqiao_declare_locked"] = "锁定势力",
  ["help: ziqiao_declare_after_selection"] = "选将结束后从合法势力中选择势力（官方规则）",
  ["help: ziqiao_declare_when_needed"] = "选将结束后不询问势力，改为需要确定势力时从合法势力中选择（汉晋默认）",
  ["help: ziqiao_declare_locked"] = "每名角色只能从特定势力的武将中选择",
  ["ziqiao_wild_count"] = "野心家专属武将数量",
  ["help: ziqiao_wild_count"] = "将池中出现的野心家专属武将的数量上限",
  ["#ZiqiaoFactionBan"] = "本局禁选势力：%arg；允许势力：%arg2",
  ["#ZiqiaoFactionBanNoWild"] = "本局禁选势力：%arg；允许势力：%arg2；禁用野心家专属武将",
  ["#ZiqiaoChooseGenerals"] = "选择主将与副将",
  ["#ZiqiaoChooseGeneralsBans"] = "选择主将与副将　本局禁用势力：%arg",
  ["#ZiqiaoChooseGeneralsBansNoWild"] = "选择主将与副将　本局禁用势力：%arg（禁用野心家专属武将）",
  ["ziqiao_selection_can_ascend"] = "可君主升变",
  ["ziqiao_selection_can_pledge_loyalty"] = "可效忠升变",
  ["ziqiao_selection_pledge_loyalty"] = "效忠",
  ["ziqiao_selection_can_yingqi"] = "可应期",
  ["ziqiao_selection_can_jinqi"] = "可金契",
  ["ziqiao_lord_ascension"] = "君主升变",
  ["ziqiao_lord_ascension_enabled"] = "开启",
  ["ziqiao_lord_ascension_first_only"] = "仅开启初代君主",
  ["ziqiao_lord_ascension_disabled"] = "禁用",
  ["ziqiao_lord_ascension_by_bans"] = "自由选择",
  ["help: ziqiao_lord_ascension_enabled"] = "启用君主升变规则",
  ["help: ziqiao_lord_ascension_first_only"] = "每势力仅编号最小的君主可升变",
  ["help: ziqiao_lord_ascension_disabled"] = "禁用君主升变规则",
  ["help: ziqiao_lord_ascension_by_bans"] = "哪些武将能君主升变取决于房主的「禁将方案」设置",
  ["$ziqiao_lord_ascension1"] = "君主升变",
  ["#ZiqiaoLockedWrongPlayerCount"] = "开局取消：房间人数与锁定势力国战的游戏规则不符。",
  ["#ZiqiaoLockedMissingHumanOrRobot"] = "开局取消：人机对抗须至少有一名真人和一名机器人。",
  ["#ZiqiaoLockedInsufficientGenerals"] = "开局取消：当前禁将和备选势力无法为两方发足合法的武将牌。",
  ["#ZiqiaoInsufficientKingdomSlots"] = "开局取消：按同势力人数上限无法分配所有玩家，请增加可用势力数量。",
  ["#ZiqiaoLockedFewerOffers"] = "将池不足，本局每人的基础备选武将牌统一减为 %arg 张。",
  ["#ZiqiaoChooseLockedKingdom"] = "你是%arg2，势力为%arg，请选择主将与副将",
  ["#ZiqiaoChooseLandlord"] = "你是地主（%arg2），势力为%arg，请选择主将与副将",
  ["#ZiqiaoChooseFarmer"] = "你是农民（%arg2），势力为%arg，请选择主将与副将",
  ["#ZiqiaoChooseFarmerRetinue"] = "农民（%arg2）　%arg\n请选择主将与副将",
  ["#ZiqiaoChooseKingdom"] = "选择你的初始势力",
  ["#ZiqiaoGuestRedrawn"] = "%from 重抽客将：%arg → %arg2",
}

-- Client-side pairing rule for the final selection dialog. The server sends the
-- per-room compatibility map as extra data, so guest candidates are judged by
-- the faction resolution for this game rather than the engine's static data.
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local function availableForPair(name, deputy, data)
  if not Hermit.canOccupy(name, deputy) then return false end
  local y = data and data.yinshi
  return not y or not ((y.blocked and y.blocked[name]) or (y.removed and y.removed[name]) or (y.opening and y.opening.running))
end

if not Fk.choose_general_rule.ziqiao_heg_pair then
  Fk:addChooseGeneralRule {
    name = "ziqiao_heg_pair",
    card_filter = function(to_select, selected, data, extra_data)
      if not availableForPair(to_select, #selected == 1, extra_data) then return false end
      if #selected == 0 then
        return not (extra_data and extra_data.locked) or extra_data.pairing[to_select] ~= nil
      end
      if #selected >= 2 then return false end
      -- Free assignment deliberately ignores the pairing map. The server still
      -- requires two distinct real cards, so the client only blocks a duplicate.
      if extra_data and extra_data.freeAssign then return to_select ~= selected[1] end
      local pairing = extra_data and extra_data.pairing or {}
      local wild = extra_data and extra_data.wild or {}
      -- Wild-exclusive generals may only be the main general.
      if wild[to_select] then return false end
      if wild[selected[1]] and not extra_data.locked then return true end
      local partners = pairing[selected[1]]
      return partners ~= nil and table.contains(partners, to_select)
    end,
    feasible = function(selected, data, extra_data)
      if #selected ~= 2 or not availableForPair(selected[1], false, extra_data)
        or not availableForPair(selected[2], true, extra_data) then return false end
      if extra_data and extra_data.freeAssign then return selected[1] ~= selected[2] end
      local pairing = extra_data and extra_data.pairing or {}
      local wild = extra_data and extra_data.wild or {}
      if wild[selected[2]] then return false end
      if wild[selected[1]] and not extra_data.locked then return true end
      local partners = pairing[selected[1]]
      return partners ~= nil and table.contains(partners, selected[2])
    end,
    default_choice = function(generals, extra_data)
      local pairing = extra_data and extra_data.pairing or {}
      local wild = extra_data and extra_data.wild or {}
      for _, first in ipairs(generals) do
        for _, second in ipairs(generals) do
          local partners = pairing[first]
          if first ~= second and not wild[second] and partners and table.contains(partners, second)
            and availableForPair(first, false, extra_data) and availableForPair(second, true, extra_data) then
            return { first, second }
          end
        end
      end
      if extra_data and extra_data.freeAssign then
        for _, first in ipairs(generals) do
          for _, second in ipairs(generals) do
            if first ~= second and availableForPair(first, false, extra_data)
              and availableForPair(second, true, extra_data) then return { first, second } end
          end
        end
      end
      return {}
    end,
    prompt = function() return "#ZiqiaoChooseGenerals" end,
  }
end

return { extension, lockedExtension }
