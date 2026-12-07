"""Offscreen Qt verification (and optional screenshot capture) for PromptSkip UI.

Loads PromptSkipButton.qml, PortraitStatusLabels.qml, and PortraitStatusLabel.qml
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
import QiaoUi

Controls.ApplicationWindow {
  id: win
  visible: true
  width: 960
  height: 460
  color: "#1B1612"

  property int dashboardId: 1
  property var activePromptSkip: ({ id: "qiao__skill_shu067_1", label: "本阶段不再提示", targetId: 1 })
  property var ownStates: []
  property var otherStates: []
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
      "PushRequest:qiao_prompt_skip," + info.id + ",true," + targetId,
      "UpdateRequestUI:Button:Cancel",
    ]);
    win.okCancelVisible = false;
    win.ownStates = [{
      id: "qiao_prompt_skip_" + info.id,
      title: "恢复往烈提示",
      value: "",
      parameterized: false,
      description: "本阶段已暂停〖往烈〗询问，点击恢复提示。",
      action: "prompt_skip_resume",
      skipId: info.id,
    }];
  }

  function resumeSkippedPrompt(skipId, targetId) {
    const resolvedTarget = targetId ?? win.dashboardId;
    win.events = win.events.concat(["PushRequest:qiao_prompt_skip," + skipId + ",false," + resolvedTarget]);
    win.ownStates = [];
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
        text: "本人视角（点击恢复提示）"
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
            if (entry.action === "prompt_skip_resume" && entry.skipId)
              win.resumeSkippedPrompt(entry.skipId, win.dashboardId);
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
        "PromptSkipButton.qml": "pkg/qiao_mode/qml/PromptSkipButton.qml",
        "PortraitStatusLabels.qml": "pkg/qiao_mode/qml/PortraitStatusLabels.qml",
        "PortraitStatusLabel.qml": "pkg/qiao_mode/qml/PortraitStatusLabel.qml",
    }
    with ZipFile(archive) as zf:
        names = set(zf.namelist())
        prefix = "qiao/" if "qiao/init.lua" in names else ""
        for out_name, rel in needed.items():
            member = prefix + rel
            assert member in names, f"Missing {member} in {archive}"
            (target_dir / out_name).write_bytes(zf.read(member))


def run(archive, screenshot_dir=None):
    app = QGuiApplication([])
    libian_family = "Microsoft YaHei"
    libian_ttf = RUNTIME / "fonts/FZLBGBK.ttf"
    if libian_ttf.is_file():
        font_id = QFontDatabase.addApplicationFont(str(libian_ttf))
        families = QFontDatabase.applicationFontFamilies(font_id)
        if families:
            libian_family = families[0]

    core = RUNTIME / "packages/freekill-core"
    if not (core / "Fk/Components/Common/MetroButton.qml").is_file():
        core = RUNTIME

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

        # Extract Qiao UI components directly from release ZIP
        qiao_ui = work / "QiaoUi"
        qiao_ui.mkdir(parents=True, exist_ok=True)
        extract_zip_qml(archive, qiao_ui)
        write(
            "QiaoUi/qmldir",
            "module QiaoUi\n"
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

        portrait = ROOT / "image/generals/qiao_heg__shu067.jpg"
        if portrait.is_file():
            win.setProperty("portraitSource", portrait.as_uri())

        QTest.qWait(120)

        # 1. Verify bottom PromptSkipButton geometry, text, alignment, and screenshot before click
        skip_btns = find_items(win.contentItem(), "qiaoPromptSkipButton")
        ok_btns = find_items(win.contentItem(), "nativeOkButton")
        assert len(skip_btns) == 1 and skip_btns[0].isVisible(), "PromptSkipButton should be visible"
        skip_btn, ok_btn = skip_btns[0], ok_btns[0]
        assert skip_btn.property("text") == "本阶段不再提示"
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
            "PushRequest:qiao_prompt_skip,qiao__skill_shu067_1,true,1",
            "UpdateRequestUI:Button:Cancel",
        ], f"Unexpected events after skip click: {events}"
        assert not skip_btn.isVisible(), "PromptSkipButton should hide after click"

        own_labels = find_items(win.contentItem(), "ownStatusLabels")[0]
        other_labels = find_items(win.contentItem(), "otherStatusLabels")[0]
        own_tags = find_items(own_labels, "qiaoPortraitStatusLabel")
        other_tags = find_items(other_labels, "qiaoPortraitStatusLabel")
        assert len(own_tags) == 1 and own_tags[0].isVisible(), "Own portrait should show 1 resume tag"
        assert len(other_tags) == 0, "Other/observer portrait must show 0 resume tags"
        resume_tag = own_tags[0]
        assert resume_tag.property("label") == "恢复往烈提示"

        # 3. Hover resume tag -> wait for ToolTip delay (300ms) -> verify hovered & capture screenshot
        QTest.mouseMove(win, center_in_window(resume_tag))
        QTest.qWait(420)
        assert bool(resume_tag.property("hovered")) is True, "Resume tag should enter hovered state"
        if screenshot_dir:
            win.grabWindow().save(str(Path(screenshot_dir) / "02_prompt_skip_resume_badge_hover.png"))

        # 4. Click resume tag -> verify resume PushRequest and tag cleared
        QTest.mouseClick(win, Qt.LeftButton, Qt.NoModifier, center_in_window(resume_tag))
        QTest.qWait(120)
        events2 = win.property("events").toVariant() if hasattr(win.property("events"), "toVariant") else list(win.property("events"))
        assert events2[-1] == "PushRequest:qiao_prompt_skip,qiao__skill_shu067_1,false,1", f"Missing resume event: {events2}"
        assert len(find_items(own_labels, "qiaoPortraitStatusLabel")) == 0, "Resume tag should clear after click"

    print("PromptSkip offscreen Qt UI check PASSED (button click, privacy, tooltip hover, resume click)")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("archive", nargs="?", help="Release ZIP path (defaults to latest in .dev/dist)")
    parser.add_argument("--screenshot-dir", help="Optional directory to save verification PNG screenshots")
    args = parser.parse_args()
    archive = Path(args.archive) if args.archive else max(
        (ROOT / ".dev/dist").glob("qiao-*.zip"), key=lambda p: p.stat().st_mtime
    )
    run(archive, args.screenshot_dir)


if __name__ == "__main__":
    main()
