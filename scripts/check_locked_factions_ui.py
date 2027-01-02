"""Verify the stock lobby's selection controls, room requests, and settings summary.

Run with PySide6 and the v0.5.28 development runtime.
The fixture loads the bundled lobby without local development edits. Services and the Lua bridge are
stubbed, with the real Lua feasibility rules covered by tests/locked_factions.lua.
Use --development to check recovery from an unavailable saved mode.
"""
import argparse
import json
import os
from pathlib import Path
import re
import sys
from tempfile import TemporaryDirectory

from prepare_runtime import RUNTIME, prepare_layout, qml_edits, replacements

ROOT = Path(__file__).resolve().parents[1]
CORE = RUNTIME
sys.path.insert(0, str(ROOT / '.dev/qml-qa'))
os.environ.setdefault('QT_QPA_PLATFORM', 'offscreen')
os.environ.setdefault('QT_QUICK_BACKEND', 'software')
os.environ.setdefault('QT_QUICK_CONTROLS_STYLE', 'Basic')

from PySide6.QtCore import QObject, QTimer, QUrl, Slot, qInstallMessageHandler
from PySide6.QtGui import QDesktopServices, QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
widgets = [
    'ActionRow', 'EntryRow', 'PreferenceGroup', 'PreferencePage', 'SpinRow',
    'SwitchRow',
]
lobby = ['CreateRoom', 'GameModeSelectPage', 'LuaSettingsPage', 'RoomGeneralSettings']
singletons = {
    'Config': '''
  property bool darkMode: false
  readonly property color accentColor: darkMode ? "#94C8FF" : "#245D98"
  readonly property color panelColor: "#EFF5FC"
  readonly property color lineColor: "#93B4CD"
  readonly property color inkColor: darkMode ? "#F4F3EF" : "#201F24"
  readonly property color mutedColor: "#535353"
  readonly property color selectedColor: "#D6E7FB"
  readonly property color surfaceColor: darkMode ? "#262F3C" : "#FFFFFF"
  property int preferedPlayerNum: 8
  property int preferredTimeout: 30
  readonly property int ziqiaoOperationTimeout: preferredTimeout
  property bool ziqiaoConsoleStart: false
  property int ziqiaoConsoleTimeout: -1
  property int roomTimeout: 29
  property string preferedMode: "ziqiao_free_mode"
  property string headerName: ""
  property bool hideScreenName: false
  property var serverHiddenPacks: []
  property var curScheme: ({ banPkg: {}, normalPkg: {}, banCardPkg: [] })
  function saveConf() {}
''',
    'Self': 'property string screenName: "Tester"',
    'App': 'function setBusy(busy) {} function showToast(text) { console.log(text); }',
    'ClientInstance': '''
  property var lastRequest
  function notifyServer(method, payload) { lastRequest = [method, payload]; }
''',
    'Db': '''
  property var data: ({})
  function getModeSettings(key) { return JSON.parse(data[key] ?? "{}"); }
  function saveModeSettings(key, cfg) { data[key] = JSON.stringify(cfg); }
  function sanitizeRoomName(name) { return name; }
''',
    'Lua': '''
  property var client
  function tr(label) {
    return TRANSLATIONS[label] ?? ({
      "Player num": "房间人数",
      ziqiao_locked_game_rule: "游戏规则", "Enable free assign": "自由选将", "$RoomName": "%1",
    })[label] ?? (label === undefined ? "" : String(label));
  }
  function hasTranslate(label) {
    return label === "#Enable free assign" ? "自由选将" : null;
  }
  function getUIDataOfSettings(mode, cfg, board) {
    return fn("GetUIDataOfSettings")(mode, cfg, board);
  }
  property int invalidModeQueries: 0
  function hasMode(mode) {
    return ["ziqiao_heg_mode", "ziqiao_free_mode", "ziqiao_locked_landlord",
      "ziqiao_locked_2v2", "ziqiao_locked_human_vs_ai"].includes(mode);
  }
  function fixedCapacity(mode) {
    return ({ ziqiao_locked_landlord: 3, ziqiao_locked_2v2: 4 })[mode] ?? 0;
  }
  function evaluate(code) { return fn(code)(); }
  function ev(code) { return fn(code)(); }
  function fn(code) {
    if (code.includes("Fk.package_names")) return () => [
      { name: "ziqiao_mode", modes: ["ziqiao_heg_mode", "ziqiao_free_mode"].map(name => ({ name })) },
      { name: "ziqiao_locked_modes", modes: ["ziqiao_locked_landlord", "ziqiao_locked_2v2",
        "ziqiao_locked_human_vs_ai"].map(name => ({ name })) },
    ];
    if (code === "GetUIDataOfSettings") return (mode, cfg, board) => {
      if (!hasMode(mode)) {
        invalidModeQueries++;
        throw Error("Settings queried for unavailable mode " + mode);
      }
      const group = { _qml: { name: "PreferenceGroup" }, _needcopy: true, _children: [] };
      const properties = { _qml: { ext: "GameProperties" }, _needcopy: true, _children: [] };
      const locked = mode.startsWith("ziqiao_locked_");
      if (board) {
        properties.title = "Properties";
        if (mode === "ziqiao_free_mode") properties._children.push({
          _qml: { name: "SpinRow" }, _settingsKey: "luckTime", _children: [],
          title: "Luck Card Times", from: 0, to: 999,
        });
        if (!locked) group._children.push({
          _qml: { name: "SwitchRow" }, _settingsKey: "enableFreeAssign", _children: [],
          title: "Enable free assign",
        });
        return group._children.length ? [properties, group] : [properties];
      }
      properties.selectionSettings = true;
      properties._children = [
        { _qml: { name: "SpinRow" }, _settingsKey: "ziqiao_offer_count", _children: [],
          title: "ziqiao_offer_count", from: locked ? 2 : 5, to: locked ? 6 : 12, editable: true,
          value: cfg._mode.ziqiao_offer_count ?? (locked ? 5 : 7) },
        { _qml: { name: "SpinRow" }, _settingsKey: "generalTimeout", _children: [],
          title: "Choose General timeout", from: 10, to: 300, editable: true,
          value: cfg._mode.generalTimeout ?? 90 },
      ];
      if (!locked) {
        const key = "ziqiao_lord_ascension_policy";
        const policies = ["ziqiao_lord_ascension_enabled", "ziqiao_lord_ascension_first_only",
          "ziqiao_lord_ascension_disabled", "ziqiao_lord_ascension_by_bans"];
        const free = mode === "ziqiao_free_mode";
        const value = cfg._mode[key] ?? (free ? policies[3] : true);
        const row = { _qml: free ? { ext: "ModeChoiceRow" } : { name: "SwitchRow" }, _settingsKey: key,
          _children: [], title: "ziqiao_lord_ascension", value };
        if (free) Object.assign(row, { model: policies, showChoiceInHelp: true });
        else row.subTitle = "help: " + policies[value ? 0 : 2];
        group._children.push(row);
      }
      if (mode === "ziqiao_free_mode" || mode === "ziqiao_locked_human_vs_ai") {
        const key = "ziqiao_late_seat_compensation";
        const model = ["ziqiao_late_seat_none", "ziqiao_late_seat_luck_card", "ziqiao_late_seat_dianhou"];
        const row = { _qml: { ext: "ModeChoiceRow" }, _settingsKey: key,
          _children: [], title: key, model, value: cfg._mode[key] ?? model[0] };
        if (mode === "ziqiao_free_mode") row.subTitle = "ziqiao_free_late_seat_help";
        group._children.push(row);
      }
      if (mode === "ziqiao_free_mode") {
        const key = "ziqiao_kingdom_declaration";
        const model = ["ziqiao_declare_after_selection", "ziqiao_declare_when_needed", "ziqiao_declare_locked"];
        const value = cfg._mode[key] ?? model[cfg._mode.ziqiao_defer_kingdom === false ? 0 : 1];
        group._children.push({ _qml: { ext: "ModeChoiceRow" }, _settingsKey: key,
          _children: [], title: key, model, value, showChoiceInHelp: true });
      }
      if (mode === "ziqiao_locked_human_vs_ai") {
        const key = "ziqiao_ai_human_hostility";
        const model = ["ziqiao_hostility_slight", "ziqiao_hostility_medium",
          "ziqiao_hostility_high", "ziqiao_hostility_crisis"];
        group._children.push({ _qml: { ext: "ModeChoiceRow" }, _settingsKey: key,
          _children: [], title: key, model, value: cfg._mode[key] ?? model[1] });
      }
      const ruleSwitches = [];
      if (mode === "ziqiao_locked_landlord" || mode === "ziqiao_locked_2v2") {
        const key = "ziqiao_locked_opening_kingdom";
        ruleSwitches.push({ _qml: { name: "SwitchRow" }, _settingsKey: key, _children: [],
          title: key, value: cfg._mode[key] ?? false, subTitle: "help: " + key });
      }
      for (const [key, defaultValue, offHelp] of [
        ["ziqiao_guest_replacement", true, "ziqiao_guest_replacement_disabled_help"],
        ...(mode === "ziqiao_heg_mode" ? [["ziqiao_faction_ban_enabled", true, "ziqiao_faction_ban_disabled_help"]] : []),
      ]) {
        const value = cfg._mode[key] ?? defaultValue;
        ruleSwitches.push({ _qml: { name: "SwitchRow" }, _settingsKey: key, _children: [],
          title: key, value, subTitle: value ? "help: " + key : offHelp });
      }
      group._children.push(...ruleSwitches);
      const intro = { _qml: { ext: "ModeIntro" }, _children: [],
        modeName: mode, lockedMode: locked, fixedCapacity: fixedCapacity(mode),
        description: INTRO_TEXT[mode] };
      const rows = [intro, group, properties];
      if (mode === "ziqiao_locked_landlord") {
        rows.push({ _qml: { name: "PreferenceGroup" }, title: "ziqiao_landlord_privileges",
          _needcopy: true, _children: [
            ["ziqiao_landlord_skills", true], ["ziqiao_landlord_wild_mark", false],
            ["ziqiao_landlord_extra_skill", false],
          ].map(([key, fallback]) => ({
            _qml: { name: "SwitchRow" }, _settingsKey: key, _children: [],
            title: key, value: cfg._mode[key] ?? fallback,
          })) });
        const key = "ziqiao_landlord_extra_offers";
        rows[rows.length - 1]._children.unshift({ _qml: { name: "SpinRow" }, _settingsKey: key, _children: [],
          title: key, value: cfg._mode[key] ?? 2, from: 0, to: 3, editable: true });
        rows.push({ _qml: { name: "PreferenceGroup" }, title: "ziqiao_farmer_privileges",
          _needcopy: true, _children: ["ziqiao_farmer_dianhou", "ziqiao_farmer_retinue", "ziqiao_farmer_share_hand"].map(key => ({
            _qml: { name: "SwitchRow" }, _settingsKey: key, _children: [],
            title: key, value: cfg._mode[key] ?? false,
          })) });
      }
      return rows;
    };
    if (code.includes("minPlayer =")) return mode => {
      if (!hasMode(mode)) {
        invalidModeQueries++;
        throw Error("Capacity queried for unavailable mode " + mode);
      }
      const capacity = fixedCapacity(mode);
      return capacity ? { playerNums: [capacity], minPlayer: capacity, maxPlayer: capacity } :
        { minPlayer: 2, maxPlayer: mode === "ziqiao_locked_human_vs_ai" ? 10 : 8 };
    };
    if (code.includes("mode:feasible")) return (mode, cfg) => {
      if (!hasMode(mode)) return false;
      if (!mode.startsWith("ziqiao_locked_")) return true;
      const capacity = fixedCapacity(mode);
      const validCount = capacity ? cfg.playerNum === capacity : cfg.playerNum >= 2 && cfg.playerNum <= 10;
      return validCount && !cfg.ziqiaoLockedBanScheme?.normalPkg?.["ziqiao_hanjin"];
    };
    if (code.includes("getBoardGame")) return () => code.includes("== 'lunarltk'") ? true : "lunarltk";
    if (code.includes(" ~= nil")) return hasMode;
    throw new Error("Unexpected Lua query: " + code);
  }
  function createComponent(spec) {
    return spec.ext ? Qt.createComponent(Qt.resolvedUrl("../" + spec.ext + ".qml")) :
      Qt.createComponent("Fk.Widgets", spec.name);
  }
''',
}

window = '''
import QtQuick
import QtQuick.Controls
import Fk
import Fk.Pages.Common

ApplicationWindow {
  visible: true
  width: 1050
  height: 700
  Loader { id: lobbyLoader; anchors.fill: parent; source: "Fk/Pages/Lobby/CreateRoom.qml" }
  Component { id: roomSummary; RoomInfoContainer {} }
  readonly property Item createRoom: lobbyLoader.item
  property int phase: 0

  function find(item, predicate) {
    if (predicate(item)) return item;
    for (const child of item.children) {
      const found = find(child, predicate);
      if (found) return found;
    }
    return null;
  }

  function check(value, label) {
    if (!value) throw Error(label);
  }

  function switchMode(label) {
    const option = find(createRoom, item => item instanceof RadioButton && item.text === label);
    check(option, "missing mode " + label);
    option.checked = true;
  }

  function checkIntro(intro, mode) {
    check(intro?.modeName === mode && intro.description.length > 0, "missing introduction for " + mode);
    for (const dark of [true, false]) {
      Config.darkMode = dark;
      check(Qt.colorEqual(intro.color, Config.inkColor) && Qt.colorEqual(intro.linkColor, Config.accentColor),
        "mode introduction and article link should follow theme for " + mode);
    }
    check(intro.parent.children[0] === intro, "intro should be first in mode settings");
  }

  function checkToggle(row, onText, offText) {
    check(row.checked && row.subTitle === onText, "wrong default description for " + row.title);
    row.clicked();
    check(!row.checked && row.subTitle === offText, "wrong disabled description for " + row.title);
  }

  function checkSelectionControls(offers, timeout, count, seconds) {
    const properties = find(createRoom, item => item.objectName === "ziqiaoGameProperties");
    const selection = find(properties, item => item.objectName === "ziqiaoSelectionSettings");
    check(offers.parent === selection && timeout.parent === selection,
      "selection controls belong to the game properties section");
    check(offers.editable && timeout.editable && offers.value === count && timeout.value === seconds,
      "game properties show editable mode defaults or saved values");
  }

  function checkRoomSummary(settings, count, seconds) {
    Lua.client = { settings };
    const summary = roomSummary.createObject(createRoom, { visible: false, width: 345, height: 500 });
    summary.viewFalse = true;
    const times = summary.settings.filter(row => row[0] === "Choose General timeout");
    check(times.length === 1 && times[0][1] === String(seconds), "room summary should show only the effective timeout");
    check(summary.settings.some(row => row[0] === "选将数目" && row[1] === String(count)),
      "room summary should show the configured offer count");
    check(!summary.settings.some(row => ["Select generals num", "Luck Card Times", "自由选将"].includes(row[0])),
      "old settings should stay out of the room summary even when false values are shown");
    summary.destroy();
  }

  Timer {
    interval: 75
    running: true
    repeat: true
    onTriggered: {
      try {
        const playerCount = find(createRoom, item => item.title === "房间人数");
        const intro = find(createRoom, item => item.modeName === createRoom.config.gameMode && !!item.description);
        const freeAssign = find(createRoom, item => item.title === "自由选将");
        const offers = find(createRoom, item => item.title === "选将数目");
        const timeout = find(createRoom, item => item.title === "Choose General timeout");
        const ascension = find(createRoom, item => item.title === "君主升变");
        const ban = find(createRoom, item => item.title === "势力禁用");
        const guest = find(createRoom, item => item.title === "客将替换");
        const extraOffers = find(createRoom, item => item.title === "额外备选武将牌数");
        const opening = find(createRoom, item => item.title === "开局确定势力");
        const extraSkills = find(createRoom, item => item.title === "拥有技能〖飞扬〗〖跋扈〗");
        const wildMark = find(createRoom, item => item.title === "获得一枚野心家标记");
        const extraSkill = find(createRoom, item => item.title === "额外技能");
        const retinue = find(createRoom, item => item.title === "额外兵种");
        const dianhou = find(createRoom, item => item.title === "获得一枚殿后标记");
        const shareHand = find(createRoom, item => item.title === "互通手牌");
        const confirm = find(createRoom, item => item.text === "OK");
        const sidebar = find(createRoom, item => item.objectName === "nativeSidebar");
        if (phase === 0) {
          check(Lua.invalidModeQueries === 0, "initialization queried an unavailable mode");
          check(createRoom.config.gameMode === INITIAL_MODE && Config.preferedMode === INITIAL_MODE,
            "room configuration should use a registered mode");
          if (CHECK_RECOVERY) {
            check(confirm.enabled, "fallback mode should allow room creation");
            confirm.clicked();
            check(ClientInstance.lastRequest[0] === "CreateRoom" &&
              ClientInstance.lastRequest[1][3].gameMode === INITIAL_MODE,
              "creation should send the fallback mode");
          }
          Db.saveModeSettings("lunarltk", { enableFreeAssign: true, generalNum: 3, generalTimeout: 10, luckTime: 1 });
          Db.saveModeSettings("lunarltk:ziqiao_locked_landlord", { generalTimeout: 45 });
          sidebar.currentIndex = 1;
        } else if (phase === 1) {
          check(find(createRoom, item => item.text === "国战平行时空"), "missing parallel category");
          check(find(createRoom, item => item.text === "锁定势力国战" && !(item instanceof RadioButton)),
            "missing locked category");
          check(!find(createRoom, item => item.text === "锁定势力国战" && item instanceof RadioButton),
            "legacy mode must not appear as a radio button");
          switchMode("斗地主");
          sidebar.currentIndex = 2;
        } else if (phase === 2) {
          checkIntro(intro, "ziqiao_locked_landlord");
          check(find(createRoom, item => item.title === "游戏规则") === null, "old rule selection still present");
          check(freeAssign === null, "locked mode should not display free assignment");
          check(ascension === null, "locked mode should not display an ascension setting");
          check(ban === null, "locked mode should not display faction ban");
          checkSelectionControls(offers, timeout, 5, 45);
          check(offers.visible && timeout.visible, "the game settings tab should show the relocated controls");
          check(!playerCount.enabled && playerCount.value === 3, "default capacity should be disabled at 3");
          check(createRoom.config.playerNum === 3 && confirm.enabled, "3-player room confirmation");
          confirm.clicked();
          check(ClientInstance.lastRequest[0] === "CreateRoom" && ClientInstance.lastRequest[1][1] === 3,
            "native CreateRoom request should send capacity 3");
          check(ClientInstance.lastRequest[1][3]._mode.ziqiao_offer_count === 5 &&
            ClientInstance.lastRequest[1][3]._mode.generalTimeout === 45,
            "native request should include both the default and saved selection values");
          checkRoomSummary(ClientInstance.lastRequest[1][3], 5, 45);
          offers.suffixLoader.item.value = 4;
          timeout.suffixLoader.item.value = 55;
          const perks = find(createRoom, item => item.title === "地主特权");
          check(extraOffers.parent === perks && extraSkills.parent === perks && wildMark.parent === perks,
            "landlord switches belong to the landlord privileges section");
          check(extraOffers.value === 2 && extraOffers.from === 0 && extraOffers.to === 3 &&
            extraSkills.checked && !wildMark.checked, "incorrect landlord defaults");
          check(!opening.checked && offers.to === 6, "landlord defaults");
          opening.clicked();
          const farmers = find(createRoom, item => item.title === "农民特权");
          check(extraSkill.parent === perks && dianhou.parent === farmers && retinue.parent === farmers && shareHand.parent === farmers,
            "privileges should be grouped by role");
          check(!extraSkill.checked && !dianhou.checked && !retinue.checked && !shareHand.checked, "new privileges default off");
          dianhou.clicked();
          extraSkill.clicked();
          retinue.clicked();
          shareHand.clicked();
          extraOffers.suffixLoader.item.value = 3;
          extraSkills.clicked();
          wildMark.clicked();
          switchMode("2v2");
        } else if (phase === 3) {
          checkIntro(intro, "ziqiao_locked_2v2");
          check(!opening.checked && offers.to === 6, "2v2 settings must be independent");
          check(!extraOffers && !extraSkills && !wildMark && !ban, "2v2 should omit landlord options and faction ban");
          check(!extraSkill && !dianhou && !retinue && !shareHand, "2v2 should omit all new privileges");
          checkSelectionControls(offers, timeout, 5, 90);
          check(!playerCount.enabled && playerCount.value === 4, "2v2 capacity should be disabled at 4");
          check(createRoom.config.playerNum === 4 && confirm.enabled, "4-player room confirmation");
          confirm.clicked();
          check(ClientInstance.lastRequest[0] === "CreateRoom" && ClientInstance.lastRequest[1][1] === 4,
            "native CreateRoom request should send capacity 4");
          check(ClientInstance.lastRequest[1][3].gameMode === "ziqiao_locked_2v2",
            "native CreateRoom request should send the selected mode");
          Config.curScheme.normalPkg.ziqiao_hanjin = ["ziqiao_heg__wei001"];
          Config.curSchemeChanged();
        } else if (phase === 4) {
          check(!confirm.enabled, "an infeasible ban scheme should disable room creation");
          Config.curScheme = ({ banPkg: {}, normalPkg: {}, banCardPkg: [] });
        } else if (phase === 5) {
          check(confirm.enabled, "restoring a feasible scheme should re-enable room creation");
          switchMode("平行全时空");
        } else if (phase === 6) {
          checkIntro(intro, "ziqiao_free_mode");
          check(playerCount.enabled, "switching away should release the spinner");
          check(freeAssign?.enabled && freeAssign.suffixLoader.item.checked,
            "switching away should restore the saved free assignment setting");
          checkSelectionControls(offers, timeout, 7, 90);
          const choices = ascension.suffixLoader.item;
          check(choices.displayText === "自由选择" && ascension.subTitle === "自由选择：哪些武将能君主升变取决于房主的「禁将方案」设置",
            "free mode should default to using the ban scheme");
          choices.activated(0);
          check(choices.displayText === "开启" && ascension.subTitle === "开启：启用君主升变规则",
            "free mode should describe enabling ascension");
          choices.activated(1);
          check(choices.displayText === "仅开启初代君主" && ascension.subTitle === "仅开启初代君主：每势力仅编号最小的君主可升变",
            "free mode should describe the first-lord policy");
          choices.activated(2);
          check(choices.displayText === "禁用" && ascension.subTitle === "禁用：禁用君主升变规则",
            "free mode should describe disabling ascension");
          const compensation = find(createRoom, item => item.title === "后置位补偿");
          const seatChoices = compensation.suffixLoader.item;
          const seatHelp = "座次号不小于7的玩家，在开局时获得额外补偿";
          check(seatChoices.displayText === "无" && compensation.subTitle === seatHelp, "seat compensation defaults to none");
          seatChoices.activated(1);
          check(seatChoices.displayText === "手气卡" && compensation.subTitle === seatHelp,
            "seat compensation should keep the shared description");
          seatChoices.activated(2);
          check(seatChoices.displayText === "殿后标记" && compensation.subTitle === seatHelp &&
            Db.getModeSettings("lunarltk:ziqiao_free_mode").ziqiao_late_seat_compensation === "ziqiao_late_seat_dianhou",
            "seat compensation should keep the shared description and save the Dianhou choice");
          const declaration = find(createRoom, item => item.title === "声明势力");
          const timing = declaration.suffixLoader.item;
          check(timing.displayText === "确定势力时" && declaration.subTitle ===
            "确定势力时：选将结束后不询问势力，改为需要确定势力时从合法势力中选择（汉晋默认）", "default declaration");
          timing.activated(0);
          check(timing.displayText === "选将结束后" && declaration.subTitle ===
            "选将结束后：选将结束后从合法势力中选择势力（官方规则）", "immediate declaration");
          timing.activated(2);
          check(timing.displayText === "锁定势力" && declaration.subTitle === "锁定势力：每名角色只能从特定势力的武将中选择",
            "locked declaration");
          confirm.clicked();
          check(ClientInstance.lastRequest[1][3]._mode.ziqiao_kingdom_declaration === "ziqiao_declare_locked",
            "send the locked declaration to the server");
          const luck = find(createRoom, item => item.title === "Luck Card Times");
          check(luck?.parent === offers.parent.parent && luck.value === 1,
            "free mode should display the effective shared luck setting in game properties");
          playerCount.value = 6;
          check(createRoom.config.playerNum === 6, "the other mode should allow manual capacity");
          switchMode("斗地主");
        } else if (phase === 7) {
          checkIntro(intro, "ziqiao_locked_landlord");
          checkSelectionControls(offers, timeout, 4, 55);
          check(!playerCount.enabled && playerCount.value === 3, "switching back should restore capacity 3");
          check(extraOffers.value === 3 && opening.checked && !extraSkills.checked && wildMark.checked,
            "landlord settings should persist");
          confirm.clicked();
          check(ClientInstance.lastRequest[1][3]._mode.ziqiao_offer_count === 4 &&
            ClientInstance.lastRequest[1][3]._mode.generalTimeout === 55 &&
            ClientInstance.lastRequest[1][3]._game.generalTimeout === 10,
            "editing game properties should send mode values and preserve the shared profile");
          const settings = ClientInstance.lastRequest[1][3]._mode;
          check(settings.ziqiao_landlord_extra_offers === 3 && settings.ziqiao_locked_opening_kingdom === true &&
            settings.ziqiao_landlord_skills === false &&
            settings.ziqiao_landlord_wild_mark === true && settings.ziqiao_landlord_extra_skill === true &&
            settings.ziqiao_farmer_dianhou === true && settings.ziqiao_farmer_retinue === true && settings.ziqiao_farmer_share_hand === true,
            "native request should preserve all landlord and farmer switches");
          checkRoomSummary(ClientInstance.lastRequest[1][3], 4, 55);
          switchMode("人机对抗");
        } else if (phase === 8) {
          checkIntro(intro, "ziqiao_locked_human_vs_ai");
          check(playerCount.enabled, "human vs AI should enable capacity changes");
          const seatRow = find(createRoom, item => item.title === "后置位补偿");
          const seat = seatRow.suffixLoader.item;
          const hostility = find(createRoom, item => item.title === "AI对人仇恨度").suffixLoader.item;
          check(seat.displayText === "无" && seatRow.subTitle === "" && hostility.displayText === "略微针对",
            "human vs AI defaults should be independent of free mode");
          seat.activated(1);
          check(seatRow.subTitle === "7 人及以上的对局中，7 号位及之后的玩家各额外获得 1 次手气卡。",
            "human vs AI should keep the per-choice seat description");
          hostility.activated(3);
          check(seat.displayText === "手气卡" && hostility.displayText === "智械危机",
            "human vs AI choices should update");
          playerCount.value = 9;
        } else if (phase === 9) {
          check(playerCount.value === 9 && createRoom.config.playerNum === 9 && confirm.enabled, "editable capacity above 4");
          createRoom.isChangeRoom = true;
          confirm.clicked();
          check(ClientInstance.lastRequest[0] === "ChangeRoom" && ClientInstance.lastRequest[1][1] === 9,
            "native ChangeRoom request should send the chosen human vs AI capacity");
          check(ClientInstance.lastRequest[1][3].gameMode === "ziqiao_locked_human_vs_ai",
            "native ChangeRoom request should send human vs AI");
          const settings = ClientInstance.lastRequest[1][3]._mode;
          check(settings.ziqiao_late_seat_compensation === "ziqiao_late_seat_luck_card" &&
            settings.ziqiao_ai_human_hostility === "ziqiao_hostility_crisis",
            "native ChangeRoom request should include both human vs AI choices");
          switchMode("汉晋大合集");
          sidebar.currentIndex = 3;
        } else if (phase === 10) {
          checkIntro(intro, "ziqiao_heg_mode");
          checkToggle(ban, "随机禁用势力至最多四个", "不进行势力禁用");
          checkToggle(guest, "主势力被禁用的武将牌可作为客将出场", "禁用客将替换规则");
          checkSelectionControls(offers, timeout, 7, 90);
          check(freeAssign?.enabled && find(createRoom, item => item.title === "Luck Card Times") === null,
            "collection mode should show free assignment and omit shared luck");
          check(ascension.checked && ascension.subTitle === "启用君主升变规则",
            "collection mode should default to enabling ascension");
          check(Db.getModeSettings("lunarltk:ziqiao_heg_mode").ziqiao_lord_ascension_policy === true,
            "the default switch state should be persisted for the room summary");
          ascension.clicked();
          check(!ascension.checked && ascension.subTitle === "禁用君主升变规则" &&
            Db.getModeSettings("lunarltk:ziqiao_heg_mode").ziqiao_lord_ascension_policy === false,
            "collection mode should save and describe disabling ascension");
          let href = "";
          for (let y = 2; y < intro.height && !href; y += 2) {
            for (let x = 2; x < intro.width && !href; x += 2) href = intro.linkAt(x, y);
          }
          check(href === "https://www.bilibili.com/opus/930248693277261857", "collection article link");
          intro.linkActivated(href);
        } else if (phase === 11) {
          check(linkProbe.matchesArticle(), "article link should dispatch through the desktop browser");
          console.log("PASS: native lobby categories, per-mode settings, and external article link");
          Qt.exit(0);
        }
        phase++;
      } catch (error) {
        console.error("FAIL phase " + phase + ": " + error);
        Qt.exit(1);
      }
    }
  }
}
'''

def write(folder, name, content):
    path = folder / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding='utf-8')

def copy_from_stock(folder, path):
    output = folder / path
    output.parent.mkdir(parents=True, exist_ok=True)
    text = (CORE / path).read_text(encoding='utf-8')
    # The Windows release has no Git metadata. Undo only our exact changes
    # in the temporary fixture, leaving the installed files untouched.
    for original, patched in [*replacements().get(path, []), *qml_edits(path, text)]:
        text = text.replace(patched, original)
    output.write_text(text, encoding='utf-8')


class LinkProbe(QObject):
    url = QUrl()

    @Slot(QUrl)
    def open(self, url):
        self.url = url

    @Slot(result=bool)
    def matchesArticle(self):
        return self.url == QUrl('https://www.bilibili.com/opus/930248693277261857')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--development', action='store_true')
    args = parser.parse_args()
    source = (ROOT / 'pkg/ziqiao_mode/init.lua').read_text(encoding='utf-8')
    ids = dict(re.findall(r'(\w+) = "(ziqiao_\w+)"', (ROOT / 'pkg/ziqiao_mode/modes.lua').read_text(encoding='utf-8')))
    translations = dict(re.findall(r'\["([^"]+)"\] = "((?:\\.|[^"\\])*)"', source))
    intros = {}
    for prefix, key, value in re.findall(r'\[(":" \.\. )?Modes\.(\w+)\] = "((?:\\.|[^"\\])*)"', source):
        if prefix:
            intros[ids[key]] = value.replace(r'\"', '"')
        else:
            translations[ids[key]] = value
    qInstallMessageHandler(lambda _level, _context, message: print(message, flush=True))
    with TemporaryDirectory(dir=ROOT / '.dev') as tmp:
        folder = Path(tmp)
        for name in widgets:
            copy_from_stock(folder, f'Fk/Widgets/{name}.qml')
        for name in lobby:
            copy_from_stock(folder, f'Fk/Pages/Lobby/{name}.qml')
        if args.development:
            for path, content in prepare_layout(
                folder, {'Fk/Widgets/SpinRow.qml', *(f'Fk/Pages/Lobby/{name}.qml' for name in lobby)},
            ).items():
                path.write_text(content, encoding='utf-8')
        copy_from_stock(folder, 'Fk/Pages/Common/RoomInfoContainer.qml')
        write(folder, 'Fk/Pages/Common/qmldir', 'module Fk.Pages.Common\n'
              'RoomInfoContainer 1.0 RoomInfoContainer.qml\n')
        write(folder, 'Fk/Components/WaitingRoom/qmldir', 'module Fk.Components.WaitingRoom\n'
              'WButton 1.0 WButton.qml\n')
        write(folder, 'Fk/Components/WaitingRoom/WButton.qml', '''import QtQuick
Item {
  property alias bg: background
  property alias border: background.border
  property alias title: label
  property alias text: label.text
  property alias textFont: label.font
  signal clicked()
  Rectangle { id: background }
  Text { id: label }
}
''')

        write(folder, 'Fk/Widgets/CommonScrollBar.qml', 'import QtQuick.Controls\nScrollBar {}')
        write(folder, 'Fk/Widgets/SideBarSwitcher.qml',
              'import QtQuick\nItem { objectName: "nativeSidebar"; property var model; property int currentIndex: 0 }')
        write(folder, 'Fk/Widgets/ButtonContent.qml', 'import QtQuick.Controls\nButton {}')
        widget_names = widgets + ['CommonScrollBar', 'SideBarSwitcher', 'ButtonContent']
        write(folder, 'Fk/Widgets/qmldir', 'module Fk.Widgets\n' +
              '\n'.join(f'{name} 1.0 {name}.qml' for name in widget_names) + '\n')

        for name in ('RoomPackageSettings', 'BanGeneralSetting'):
            write(folder, f'Fk/Pages/Lobby/{name}.qml', 'import QtQuick\nItem {}')
        lobby_names = lobby + ['RoomPackageSettings', 'BanGeneralSetting']
        write(folder, 'Fk/Pages/Lobby/qmldir', 'module Fk.Pages.Lobby\n' +
              '\n'.join(f'{name} 1.0 {name}.qml' for name in lobby_names) + '\n')

        write(folder, 'Fk/qmldir', 'module Fk\n' +
              '\n'.join(f'singleton {name} 1.0 {name}.qml' for name in singletons) + '\n')
        for name, body in singletons.items():
            if name == 'Config' and args.development:
                body = body.replace('preferedMode: "ziqiao_free_mode"', 'preferedMode: "ziqiao_removed_mode"')
            if name == 'Lua':
                body = body.replace('TRANSLATIONS', json.dumps(translations, ensure_ascii=False))
                body = body.replace('INTRO_TEXT', json.dumps(intros, ensure_ascii=False))
            write(folder, f'Fk/{name}.qml', 'pragma Singleton\nimport QtQuick\nQtObject {\n' + body + '\n}\n')
        write(folder, 'LunarLtk/qmldir', 'module LunarLtk\nsingleton Ltk 1.0 Ltk.qml\n')
        write(folder, 'LunarLtk/Ltk.qml', 'pragma Singleton\nimport QtQuick\n'
              'QtObject { function getAllCardPack() { return []; } }')

        for name in ('GameProperties.qml', 'ModeIntro.qml', 'ModeChoiceRow.qml'):
            write(folder, name, (ROOT / 'pkg/ziqiao_mode/qml' / name).read_text(encoding='utf-8'))
        initial_mode = 'ziqiao_heg_mode' if args.development else 'ziqiao_free_mode'
        scenario = window.replace('INITIAL_MODE', json.dumps(initial_mode))
        scenario = scenario.replace('CHECK_RECOVERY', json.dumps(args.development))
        write(folder, 'Test.qml', scenario)
        app = QGuiApplication([])
        engine = QQmlApplicationEngine()
        probe = LinkProbe()
        QDesktopServices.setUrlHandler('https', probe, 'open')
        engine.rootContext().setContextProperty('linkProbe', probe)
        engine.addImportPath(str(folder))
        engine.exit.connect(app.exit)
        engine.load(QUrl.fromLocalFile(str(folder / 'Test.qml')))
        if not engine.rootObjects():
            raise SystemExit(1)
        QTimer.singleShot(8000, lambda: app.exit(1))
        return app.exec()

if __name__ == '__main__':
    raise SystemExit(main())
