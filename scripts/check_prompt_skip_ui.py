"""Offscreen Qt verification (and optional screenshot capture) for PromptSkip UI.

Loads the prompt button, portrait labels and interaction settings
directly from the release ZIP into a local mock-room harness. Click assertions
verify the QML component geometry, visibility, hover tooltip, and event dispatch
against the harness's simulated room handlers.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
from zipfile import ZipFile

from prepare_runtime import qml_cores

ROOT = Path(__file__).resolve().parents[1]
RUNTIME = ROOT / ".dev/runtime/FreeKill-release"

for candidate in (
    ROOT / ".dev/qml-qa",
    ROOT / ".dev/qml-qt-deps",
    (ROOT / ".dev/runtime").resolve().parent / "qml-qa",
    (ROOT / ".dev/runtime").resolve().parent / "qml-qt-deps",
):
    if candidate.is_dir():
        sys.path.insert(0, str(candidate))

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")

from PySide6.QtCore import QPoint, QPointF, Qt, QUrl  # noqa: E402
from PySide6.QtGui import QFontDatabase, QGuiApplication  # noqa: E402
from PySide6.QtQml import QQmlApplicationEngine  # noqa: E402
from PySide6.QtQuick import QQuickItem  # noqa: E402
from PySide6.QtTest import QTest  # noqa: E402


HARNESS_QML = """
import QtQuick
import QtQuick.Controls as Controls
import Fk
import Fk.Components.Common
import ZiqiaoUi
import LunarLtk

Controls.ApplicationWindow {
  id: win
  visible: true
  width: 960
  height: 460
  color: "#1B1612"

  property int dashboardId: 1
  property var activePromptSkip: ({ id: "ziqiao__skill_shu067_1", label: "不再询问", targetId: 1 })
  property var ownStates: []
  property var otherStates: []
  function showCardCount(value) {
    otherStates = [{ id: "card_count", title: "用牌", value: value, description: "本回合用牌详情" }];
  }
  property var events: []
  property bool okCancelVisible: true
  property string promptText: "往烈：你可以令此 ♠3【顺手牵羊】 不能被响应，且你本出牌阶段不能再使用手牌"
  property string portraitSource: ""

  function skipActivePrompt() {
    const info = win.activePromptSkip;
    if (!info || !info.id) return;
    win.activePromptSkip = null;
    const targetId = info.targetId ?? win.dashboardId;
    win.events = win.events.concat([
      "PushRequest:ziqiao_prompt_skip," + info.id + ",true," + targetId,
      "UpdateRequestUI:Button:Cancel",
    ]);
    win.okCancelVisible = false;
    const options = win.ownStates[0]?.options ?? [];
    const label = info.id === "yinyangfish_skill&"
      ? "阴阳鱼 · 本局手牌未溢出则不再询问" : "往烈 · 不再询问";
    win.setOptions(options.concat([{ id: info.id, label: label }]));
  }

  function setOptions(options) {
    win.ownStates = options.length ? [{
      id: "ziqiao_interaction_settings", title: "交互设置", value: "",
      description: "点击查看已开启的选项，取消勾选即可恢复询问。",
      action: "ziqiao_interaction_settings", options: options,
    }] : [];
  }

  InteractionSettings {
    id: settings
    dashboardId: win.dashboardId
    onResume: (skipId, seat) => {
      win.events = win.events.concat(["PushRequest:ziqiao_prompt_skip," + skipId + ",false," + seat]);
      win.setOptions(win.ownStates[0].options.filter(o => o.id !== skipId));
    }
  }

  property bool shown: true
  property var buttonEvents: []
  property int debugOpens: 0
  property string skillLabels: area.activeSkills.map(s => s.name).join("/")
  property real skillWidth: area.contentWidth
  function showLongSkills() { model.skills = [fan, summon]; }
  property int nameChanges: 0
  property int nameQueries: Lua.nameQueries
  property int labelQueries: Lua.labelQueries
  function showTreasure() {
    model.skills = [alliance, debugSkill, treasure, wanglie];
    nameChanges = 0;
    Lua.nameQueries = Lua.labelQueries = 0;
  }
  function refreshDashboard() {
    model.refreshData();
    // Layout can run before the next event-loop turn, as in the recorded flicker.
    area.skill_buttons.parent.forceLayout();
  }
  function showRetinue() {
    model.skills = [passive, wanglie];
    model.fakeSkills = [prelight];
  }
  property string passiveLabels: area.nonactiveSkills.map(s => s.name).join("/")
  property string prelightLabels: model.fakeSkills.map(s => s.name).join("/")
  function showDynamic() {
    model.skills = [alliance, changing];
    Lua.nameQueries = Lua.labelQueries = 0;
  }
  function changeName(name) {
    Lua.dynamicName = name;
    refreshDashboard();
  }
  Item {
    id: room
    x: 100; y: 160; width: 100; height: 50
    SkillModel { id: fan; name: "五行鹤翎扇"; origName: "ziqiao__five_elements_fan_skill"; isActive: true }
    SkillModel { id: summon; name: "阵法召唤"; origName: "ziqiao__array_summon"; isActive: true }
    SkillModel { id: alliance; name: "合纵"; origName: "ziqiao__alliance"; isActive: true }
    SkillModel { id: treasure; name: "血海魔王樽"; origName: "ziqiao__xuehai_mowangzun_skill"; isActive: true
      onNameChanged: ++win.nameChanges
    }
    SkillModel { id: changing; name: "初始"; origName: "dynamic"; isActive: true }
    SkillModel { id: passive; name: "白马义从"; origName: "ziqiao__retinue_skill_baima_yicong" }
    SkillModel { id: prelight; name: "白马义从"; origName: passive.origName; isPrelight: true }
    SkillModel { id: debugSkill; name: "调试"; origName: "ziqiao_debug"; isActive: true; enabled: false }
    SkillModel { id: wanglie; name: "往烈"; origName: "ziqiao__skill_shu067_1" }
    SkillArea {
      id: area
      dataModel: ZiqiaoDashboardModel { id: model; roomScene: room }
      Component.onCompleted: model.skills = [wanglie, debugSkill]
    }
  }
  PromptSkillButtons {
    dashboard: room
    onDebugRequested: ++win.debugOpens
    controls: ({seat: win.dashboardId, debug: [{id:"test"}], buttons: win.shown ? {
      "ziqiao__skill_shu067_1": !!win.ownStates[0]?.options.some(o => o.id === wanglie.origName)
    } : {}})
    onChangeRequested: (skill, muted, seat) => {
      win.buttonEvents = win.buttonEvents.concat([[skill, muted, seat]]);
      win.setOptions(muted ? [{id: skill, label: "往烈 · 不再询问"}] : []);
    }
  }

  // 上半区：左右对比本人视角与他家视角的头像状态栏
  Row {
    id: portraitsRow
    anchors.top: parent.top
    anchors.topMargin: 28
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: 88

    Column {
      spacing: 8
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "本人视角（点击交互设置）"
        color: "#E8D4A8"
        font.family: "SimHei"
        font.pixelSize: 15
      }
      Rectangle {
        id: ownPhoto
        width: 175
        height: 233
        radius: 6
        color: "#2A221C"
        border.color: "#B99457"
        border.width: 2
        clip: false

        Image {
          anchors.fill: parent
          anchors.margins: 2
          source: win.portraitSource
          fillMode: Image.PreserveAspectCrop
          opacity: 0.92
        }

        Rectangle {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.margins: 2
          height: 52
          color: "#AA1A1410"
        }

        PortraitStatusLabels {
          id: ownLabels
          objectName: "ownStatusLabels"
          x: 22
          width: 131
          anchors.bottom: parent.bottom
          anchors.bottomMargin: 56
          states: win.ownStates
          interactive: true
          onActivated: entry => {
            if (entry.action === "ziqiao_interaction_settings")
              settings.openFor(ownLabels, win.dashboardId);
          }
        }
      }
    }

    Column {
      spacing: 8
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "其他玩家／旁观视角（完全不可见）"
        color: "#B8AEA0"
        font.family: "SimHei"
        font.pixelSize: 15
      }
      Rectangle {
        id: otherPhoto
        width: 175
        height: 233
        radius: 6
        color: "#2A221C"
        border.color: "#6C5B47"
        border.width: 2

        Image {
          anchors.fill: parent
          anchors.margins: 2
          source: win.portraitSource
          fillMode: Image.PreserveAspectCrop
          opacity: 0.92
        }

        Rectangle {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.margins: 2
          height: 52
          color: "#AA1A1410"
        }

        PortraitStatusLabels {
          id: otherLabels
          objectName: "otherStatusLabels"
          x: 22
          width: 131
          anchors.bottom: parent.bottom
          anchors.bottomMargin: 56
          states: win.otherStates
          interactive: true
        }
      }
    }
  }

  // 下半区：复刻 LunarLtk/Pages/Room.qml 的提示条、读条与底部操作按钮栏
  Item {
    id: promptBar
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 18
    height: 124

    Rectangle {
      id: promptBox
      visible: win.okCancelVisible
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: parent.top
      width: Math.min(parent.width - 64, promptLabel.implicitWidth + 44)
      height: 34
      radius: 6
      color: "#CC1E1712"
      border.color: "#8E7248"
      border.width: 1

      Text {
        id: promptLabel
        anchors.centerIn: parent
        text: win.promptText
        color: "#F3E6C8"
        font.family: "SimHei"
        font.pixelSize: 16
      }
    }

    Rectangle {
      id: progress
      visible: win.okCancelVisible
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: promptBox.bottom
      anchors.topMargin: 8
      width: 460
      height: 8
      radius: 4
      color: "#3A2F26"

      Rectangle {
        width: parent.width * 0.72
        height: parent.height
        radius: 4
        color: "#D99B38"
      }
    }

    Row {
      id: okCancel
      anchors.bottom: parent.bottom
      anchors.horizontalCenter: progress.horizontalCenter
      spacing: 20
      visible: win.okCancelVisible

      MetroButton {
        id: okButton
        objectName: "nativeOkButton"
        width: 136
        height: 56
        padding: 8
        textFont.bold: true
        textFont.family: Config.libianName
        textFont.pixelSize: 20
        title.style: Text.Outline
        textColor: "#f7dbcb"
        title.styleColor: "#975a36"
        backgroundColor: "#C26028"
        text: "确定"
      }

      MetroButton {
        id: cancelButton
        objectName: "nativeCancelButton"
        width: 136
        height: 56
        padding: 8
        textFont.bold: true
        textFont.family: Config.libianName
        textFont.pixelSize: 20
        title.style: Text.Outline
        textColor: "#f4dbc1"
        title.styleColor: "#746c60"
        backgroundColor: "#ae7842"
        text: "取消"
      }
    }

    PromptSkipButton {
      id: skipBtn
      anchors.right: okCancel.left
      anchors.rightMargin: 20
      anchors.verticalCenter: okCancel.verticalCenter
      visible: okCancel.visible && !!win.activePromptSkip
      text: win.activePromptSkip?.label ?? ""
      checkbox: win.activePromptSkip?.checkbox ?? false
      onClicked: win.skipActivePrompt()
    }
  }
}
"""


def find_items(root, object_name):
    found = []
    if root.objectName() == object_name:
        found.append(root)
    for child in root.childItems():
        found.extend(find_items(child, object_name))
    return found


def center_in_window(item):
    pt = item.mapToScene(QPointF(item.width() / 2, item.height() / 2))
    return QPoint(int(round(pt.x())), int(round(pt.y())))


def extract_zip_qml(archive, target_dir):
    needed = {
        "ZiqiaoDashboardModel.qml": "pkg/ziqiao_mode/qml/ZiqiaoDashboardModel.qml",
        "PromptMutedIcon.qml": "pkg/ziqiao_mode/qml/PromptMutedIcon.qml",
        "PromptSkillButtons.qml": "pkg/ziqiao_mode/qml/PromptSkillButtons.qml",
        "InteractionSettings.qml": "pkg/ziqiao_mode/qml/InteractionSettings.qml",
        "PromptSkipButton.qml": "pkg/ziqiao_mode/qml/PromptSkipButton.qml",
        "PortraitStatusLabels.qml": "pkg/ziqiao_mode/qml/PortraitStatusLabels.qml",
        "PortraitStatusLabel.qml": "pkg/ziqiao_mode/qml/PortraitStatusLabel.qml",
    }
    with ZipFile(archive) as zf:
        names = set(zf.namelist())
        prefix = "ziqiao_hanjin/" if "ziqiao_hanjin/init.lua" in names else ""
        for out_name, rel in needed.items():
            member = prefix + rel
            assert member in names, f"Missing {member} in {archive}"
            (target_dir / out_name).write_bytes(zf.read(member))


def run(archive, runtime, core, screenshot_dir=None):
    libian_family = "Microsoft YaHei"
    libian_ttf = runtime / "fonts/FZLBGBK.ttf"
    if libian_ttf.is_file():
        font_id = QFontDatabase.addApplicationFont(str(libian_ttf))
        families = QFontDatabase.applicationFontFamilies(font_id)
        if families:
            libian_family = families[0]

    with tempfile.TemporaryDirectory(dir=ROOT / ".dev") as tmp:
        work = Path(tmp)

        def write(rel, content):
            p = work / rel
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(content, encoding="utf-8")

        # Core QML modules required by PromptSkipButton (MetroButton)
        for module, names in {
            "Fk/Components/Common": ("MetroButton",),
            "Fk/Widgets": ("TapHandler",),
        }.items():
            mname = module.replace("/", ".")
            write(module + "/qmldir", f"module {mname}\n" + "".join(f"{n} 1.0 {n}.qml\n" for n in names))
            for n in names:
                shutil.copyfile(core / f"{module}/{n}.qml", work / f"{module}/{n}.qml")

        write("Fk/qmldir", "module Fk\nsingleton Config 1.0 Config.qml\n")
        write(
            "Fk/Config.qml",
            f"pragma Singleton\nimport QtQuick\nQtObject {{\n"
            f"  property string libianName: {json.dumps(libian_family)}\n"
            f"  property string li2Name: libianName\n"
            f"  property string language: 'zh_CN'\n"
            f"  property int winHeight: 460\n"
            f"  property int winWidth: 960\n"
            f"}}\n",
        )
        write(
            "Qt5Compat/GraphicalEffects/qmldir",
            "module Qt5Compat.GraphicalEffects\nRectangularGlow 1.0 RectangularGlow.qml\n",
        )
        write(
            "Qt5Compat/GraphicalEffects/RectangularGlow.qml",
            "import QtQuick\nItem { property real glowRadius; property real spread; property real cornerRadius; property color color }\n",
        )

        # Use the packaged dashboard subclass and native button layout with simulated Lua data.
        write("LunarLtk/Models/qmldir", "module LunarLtk.Models\nDashboardModel 1.0 DashboardModel.qml\n")
        shutil.copyfile(core / "LunarLtk/Models/DashboardModel.qml", work / "LunarLtk/Models/DashboardModel.qml")
        write("LunarLtk/qmldir", "module LunarLtk\nSkillModel 1.0 SkillModel.qml\n"
              "CardModel 1.0 CardModel.qml\nsingleton Ltk 1.0 Ltk.qml\n"
              "import LunarLtk.Models auto\nSkillArea 1.0 SkillArea.qml\nSkillButton 1.0 SkillButton.qml\n"
              "singleton Cpp 1.0 Cpp.qml\nsingleton Lua 1.0 Lua.qml\n")
        write("LunarLtk/Cpp.qml", "pragma Singleton\nimport QtQuick\nQtObject { property string path: "
              + json.dumps(runtime.as_uri()) + " }\n")
        write("LunarLtk/Lua.qml", """pragma Singleton
import QtQuick
QtObject {
  property var selfPlayer: ({_L: "Self"})
  property int nameQueries: 0
  property int labelQueries: 0
  property string dynamicName: "初始"
  function tr(s) {
    return ({ziqiao__alliance: "合纵", ziqiao_debug: "调试", ziqiao__skill_shu067_1: "往烈",
             ziqiao__xuehai_mowangzun_skill: "血海魔王樽"})[s] ?? s;
  }
  function evaluate(s) { return ""; }
  function ev(query) {
    if (query.startsWith("Fk:getSkillName")) {
      ++nameQueries;
      return dynamicName;
    }
    ++labelQueries;
    const [id, name, prelight] = JSON.parse("[" + query.slice(query.indexOf("(") + 1, -1) + "]");
    let label = name.slice(0, 3);
    if (id === "ziqiao__retinue_skill_baima_yicong" && !prelight) label = false;
    if (id === "ziqiao__xuehai_mowangzun_skill") label = "魔王樽";
    if (id === "ziqiao__five_elements_fan_skill") label = "五行扇";
    return {label, dynamic: id === "dynamic"};
  }
}
""")
        write("LunarLtk/CardModel.qml", "import QtQuick\nQtObject {}\n")
        write("LunarLtk/Ltk.qml", "pragma Singleton\nimport QtQuick\nQtObject { "
              "function getSkill(id) { return {isEffectable: () => true, getTimes: () => -1}; } }\n")
        for rel in ("Models/SkillModel.qml",
                    "Components/SkillArea.qml", "Components/SkillButton.qml"):
            shutil.copyfile(core / "LunarLtk" / rel, work / "LunarLtk" / Path(rel).name)
        effects = "Qt5Compat/GraphicalEffects/"
        with (work / effects / "qmldir").open("a", encoding="utf-8") as module:
            module.write("Glow 1.0 Glow.qml\nLinearGradient 1.0 LinearGradient.qml\n")
        write(effects + "Glow.qml", "import QtQuick\nItem { property Item source; property color color; "
              "property real spread; property real radius }\n")
        write(effects + "LinearGradient.qml", "import QtQuick\nItem { property Item source; property Gradient gradient; "
              "Text { anchors.fill: parent; rightPadding: parent.source.rightPadding; text: parent.source.text; font: parent.source.font; color: '#FEF7C2' } }\n")

        # Extract Ziqiao UI components directly from release ZIP
        ziqiao_ui = work / "ZiqiaoUi"
        ziqiao_ui.mkdir(parents=True, exist_ok=True)
        extract_zip_qml(archive, ziqiao_ui)
        write(
            "ZiqiaoUi/qmldir",
            "module ZiqiaoUi\n"
            "ZiqiaoDashboardModel 1.0 ZiqiaoDashboardModel.qml\n"
            "PromptMutedIcon 1.0 PromptMutedIcon.qml\n"
            "PromptSkillButtons 1.0 PromptSkillButtons.qml\n"
            "InteractionSettings 1.0 InteractionSettings.qml\n"
            "PromptSkipButton 1.0 PromptSkipButton.qml\n"
            "PortraitStatusLabels 1.0 PortraitStatusLabels.qml\n"
            "PortraitStatusLabel 1.0 PortraitStatusLabel.qml\n",
        )

        harness_path = work / "Harness.qml"
        harness_path.write_text(HARNESS_QML, encoding="utf-8")

        engine = QQmlApplicationEngine()
        engine.addImportPath(str(work))
        engine.load(QUrl.fromLocalFile(str(harness_path)))
        assert engine.rootObjects(), "Failed to load offscreen Qt harness"
        win = engine.rootObjects()[0]

        portrait = ROOT / "image/generals/ziqiao_heg__shu067.jpg"
        if portrait.is_file():
            win.setProperty("portraitSource", portrait.as_uri())

        QTest.qWait(120)

        # 1. Verify bottom PromptSkipButton geometry, text, alignment, and screenshot before click
        skip_btns = find_items(win.contentItem(), "ziqiaoPromptSkipButton")
        ok_btns = find_items(win.contentItem(), "nativeOkButton")
        assert len(skip_btns) == 1 and skip_btns[0].isVisible(), "PromptSkipButton should be visible"
        skip_btn, ok_btn = skip_btns[0], ok_btns[0]
        assert skip_btn.property("text") == "不再询问"
        skip_right = skip_btn.mapToScene(QPointF(skip_btn.width(), 0)).x()
        ok_left = ok_btn.mapToScene(QPointF(0, 0)).x()
        assert abs((ok_left - skip_right) - 20.0) < 2.0, f"Expected 20px gap, got {ok_left - skip_right}"
        assert skip_btn.width() >= 136, f"Skip button too narrow: {skip_btn.width()}"

        if screenshot_dir:
            out_dir = Path(screenshot_dir)
            out_dir.mkdir(parents=True, exist_ok=True)
            win.grabWindow().save(str(out_dir / "01_prompt_skip_invoke_bar.png"))

        # 2. Click PromptSkipButton -> verify PushRequest first, then Cancel, then portrait resume tag appears
        QTest.mouseClick(win, Qt.LeftButton, Qt.NoModifier, center_in_window(skip_btn))
        QTest.qWait(120)
        events = win.property("events").toVariant() if hasattr(win.property("events"), "toVariant") else list(win.property("events"))
        assert events == [
            "PushRequest:ziqiao_prompt_skip,ziqiao__skill_shu067_1,true,1",
            "UpdateRequestUI:Button:Cancel",
        ], f"Unexpected events after skip click: {events}"
        assert not skip_btn.isVisible(), "PromptSkipButton should hide after click"

        symbol = find_items(win.contentItem(), "ziqiaoPromptMuted")[0]
        assert symbol.isVisible(), "Skipping from the prompt must also mark the skill"
        assert symbol.x() >= 48, "The muted symbol must leave space for both characters"
        own_labels = find_items(win.contentItem(), "ownStatusLabels")[0]
        other_labels = find_items(win.contentItem(), "otherStatusLabels")[0]
        own_tags = find_items(own_labels, "ziqiaoPortraitStatusLabel")
        other_tags = find_items(other_labels, "ziqiaoPortraitStatusLabel")
        assert len(own_tags) == 1 and own_tags[0].isVisible(), "Own portrait should show 1 resume tag"
        assert len(other_tags) == 0, "Other/observer portrait must show 0 resume tags"
        resume_tag = own_tags[0]
        assert resume_tag.property("label") == "交互设置"

        win.showCardCount("基 ♠♥")
        QTest.qWait(50)
        caption = find_items(other_labels, "ziqiaoPortraitStatusCaption")[0]
        assert caption.property("text") == "用牌 基 ♠♥"
        full = "回合3(4) 阶段2 基锦装 ♠♥♣♦"
        win.showCardCount(full)
        QTest.qWait(50)
        tag = find_items(other_labels, "ziqiaoPortraitStatusLabel")[0]
        caption = find_items(tag, "ziqiaoPortraitStatusCaption")[0]
        assert tag.property("fullLabel") == "用牌 " + full
        assert caption.property("text").endswith("..."), caption.property("text")
        assert caption.property("contentWidth") <= caption.width()
        other_labels.setWidth(360)
        QTest.qWait(50)
        assert caption.property("text") == "用牌 " + full
        other_labels.setWidth(131)
        win.setProperty("otherStates", [
            {"id": "card_count", "title": "用牌", "value": "♠♥♣"},
            {"id": "@ziqiao_qianbian-phase", "title": "权变禁用", "value": "♥♣"},
        ])
        QTest.qWait(50)
        captions = find_items(other_labels, "ziqiaoPortraitStatusCaption")
        assert [item.property("text") for item in captions] == ["用牌 ♠♥♣", "权变禁用 ♥♣"]
        assert all(item.property("contentWidth") <= item.width() for item in captions)
        win.setProperty("otherStates", [])

        # 3. Hover resume tag -> wait for ToolTip delay (300ms) -> verify hovered & capture screenshot
        QTest.mouseMove(win, center_in_window(resume_tag))
        QTest.qWait(420)
        assert bool(resume_tag.property("hovered")) is True, "Resume tag should enter hovered state"
        if screenshot_dir:
            win.grabWindow().save(str(Path(screenshot_dir) / "02_prompt_skip_resume_badge_hover.png"))

        # Opening or closing settings never changes an option. Each uncheck affects one ID.
        def click(item):
            QTest.mouseClick(win, Qt.LeftButton, Qt.NoModifier, center_in_window(item))
            QTest.qWait(140)

        def option(skill):
            return find_items(win.contentItem(), "ziqiaoSkipOption_" + skill)[0]

        wanglie, fish = "ziqiao__skill_shu067_1", "yinyangfish_skill&"
        win.setProperty("promptText", "你可弃一枚“阴阳鱼”，此回合手牌上限+2")
        win.setProperty("activePromptSkip", {"id": fish, "label": "手牌未溢出则不再询问", "targetId": 1})
        win.setProperty("okCancelVisible", True)
        QTest.qWait(100)
        assert skip_btn.isVisible() and skip_btn.property("text") == "手牌未溢出则不再询问"
        assert skip_btn.mapToScene(QPointF(0, 0)).x() >= 0
        click(skip_btn)
        events += [f"PushRequest:ziqiao_prompt_skip,{fish},true,1", "UpdateRequestUI:Button:Cancel"]
        assert len(find_items(own_labels, "ziqiaoPortraitStatusLabel")) == 1
        click(resume_tag)
        assert option(wanglie).property("checked") and option(fish).property("checked")
        if screenshot_dir:
            win.grabWindow().save(str(Path(screenshot_dir) / "03_interaction_settings.png"))
        click(find_items(win.contentItem(), "ziqiaoSettingsClose")[0])
        click(resume_tag)
        win.setProperty("dashboardId", 2)
        QTest.qWait(140)
        assert not find_items(win.contentItem(), "ziqiaoSkipOption_" + fish)
        win.setProperty("dashboardId", 1)
        click(resume_tag)
        click(option(wanglie))
        assert not find_items(win.contentItem(), "ziqiaoSkipOption_" + wanglie)
        assert not symbol.isVisible(), "Unchecking in settings must restore the skill"
        assert option(fish).isVisible() and option(fish).property("checked")
        click(option(fish))
        assert win.property("events").toVariant() == events + [
            f"PushRequest:ziqiao_prompt_skip,{wanglie},false,1",
            f"PushRequest:ziqiao_prompt_skip,{fish},false,1",
        ]
        assert not find_items(own_labels, "ziqiaoPortraitStatusLabel")
        assert not find_items(win.contentItem(), "ziqiaoSkipOption_" + fish)

        button = find_items(win.contentItem(), "ziqiaoPromptToggle")[0]
        win.setProperty("shown", False)
        QTest.qWait(50)
        assert not button.isVisible()
        win.setProperty("shown", True)
        QTest.qWait(50)
        click(button)
        assert symbol.isVisible(), "Native skill click must mute the prompt"
        assert len(find_items(own_labels, "ziqiaoPortraitStatusLabel")) == 1
        if screenshot_dir:
            win.grabWindow().save(str(Path(screenshot_dir) / "04_skill_muted.png"))
        click(find_items(own_labels, "ziqiaoPortraitStatusLabel")[0])
        assert option(wanglie).property("checked")
        click(find_items(win.contentItem(), "ziqiaoSettingsClose")[0])
        click(button)
        assert not symbol.isVisible()
        assert not find_items(own_labels, "ziqiaoPortraitStatusLabel")
        assert win.property("buttonEvents").toVariant() == [[wanglie, True, 1], [wanglie, False, 1]]

        win.setProperty("promptText", "复活：是否将体力回复至体力上限？")
        win.setProperty("activePromptSkip", {"id": "ziqiao_debug_fuhuo", "label": "不再询问", "targetId": 1, "checkbox": True})
        win.setProperty("okCancelVisible", True)
        QTest.qWait(100)
        shortcut = find_items(win.contentItem(), "ziqiaoDebugShortcut")[0]
        assert shortcut.metaObject().indexOfProperty("border") < 0
        click(shortcut)
        assert win.property("debugOpens") == 1 and skip_btn.isVisible()
        check = find_items(win.contentItem(), "ziqiaoPromptSkipCheck")[0]
        assert check.isVisible()
        if screenshot_dir:
            win.grabWindow().save(str(Path(screenshot_dir) / "debug-skip.png"))
        click(check)
        assert win.property("events").toVariant()[-2:] == [
            "PushRequest:ziqiao_prompt_skip,ziqiao_debug_fuhuo,true,1",
            "UpdateRequestUI:Button:Cancel",
        ]

        win.showLongSkills()
        for _ in range(3):
            win.refreshDashboard()
            assert win.property("skillLabels") == "五行扇/阵法召", win.property("skillLabels")
            QTest.qWait(50)
            assert win.property("skillLabels") == "五行扇/阵法召", win.property("skillLabels")
            assert 160 <= win.property("skillWidth") <= 180, win.property("skillWidth")

        win.showTreasure()
        QTest.qWait(50)
        width = win.property("skillWidth")
        assert 160 <= width <= 180, width
        for _ in range(3):
            win.refreshDashboard()
            layout = win.property("skillLabels"), win.property("skillWidth")
            assert layout == ("合纵/调试/魔王樽", width), layout
            QTest.qWait(50)
        assert win.property("nameChanges") == 0
        assert win.property("nameQueries") == win.property("labelQueries") == 0

        win.showDynamic()
        for full, label in (("初始", "初始"), ("变化之后", "变化之"), ("变化之后", "变化之"), ("恢复", "恢复")):
            win.changeName(full)
            assert win.property("skillLabels") == "合纵/" + label
        assert win.property("nameQueries") == 4
        assert win.property("labelQueries") == 2

        win.showRetinue()
        assert win.property("prelightLabels") == "白马义"
        QTest.qWait(50)
        assert win.property("passiveLabels") == "往烈"
        assert win.property("prelightLabels") == "白马义"

    print("PromptSkip offscreen Qt UI check PASSED (skill labels, native toggle, prompt, privacy, hover, independent checkboxes)")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("archive", nargs="?", help="Release ZIP path (defaults to latest in .dev/dist)")
    parser.add_argument("--screenshot-dir", help="Optional directory to save verification PNG screenshots")
    parser.add_argument("--runtime", type=Path, default=RUNTIME)
    parser.add_argument("--core", type=Path)
    args = parser.parse_args()
    archive = Path(args.archive) if args.archive else max(
        (ROOT / ".dev/dist").glob("ziqiao_hanjin-*.zip"), key=lambda p: p.stat().st_mtime
    )
    app = QGuiApplication([])
    runtime = args.runtime.resolve()
    cores = qml_cores(runtime, args.core)
    for core in cores:
        print(core)
        directory = args.screenshot_dir
        if directory and len(cores) > 1:
            directory = Path(directory) / core.name
        run(archive, runtime, core, directory)


if __name__ == "__main__":
    main()
