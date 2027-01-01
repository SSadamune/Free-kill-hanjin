"""Offscreen mouse tests using native gift controls and a local Chat recorder.

Run with PySide6 and the development runtime. Optionally pass a release ZIP.
Use the engine's button handlers, panel reparenting, room command dispatch and
Chat serialization. Unrelated page contents, effects and services are omitted.
"""
import json
import os
from pathlib import Path
import sys
import time
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from prepare_runtime import qml_core

ROOT = Path(__file__).resolve().parents[1]
CORE = qml_core()
sys.path.insert(0, str(ROOT / ".dev/qml-qa"))
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QPoint, Qt, QUrl, qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
from PySide6.QtQuick import QQuickWindow


def native(path):
    return (CORE / (path + ".qml")).read_text(encoding="utf8")


def section(text, start, end):
    i = text.index(start)
    return text[i:text.index(end, i)]


def setup(folder, archive):
    def write(name, data):
        path = folder / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(data, encoding="utf8")

    def module(name, entries):
        base = name.replace(".", "/") + "/"
        lines = ["module " + name]
        for key, body in entries.items():
            kind = key.split()[-1]
            filename = kind + (".mjs" if kind == "Command" else ".qml")
            lines.append(f"{key} 1.0 {filename}")
            write(base + filename, body or native(base + kind))
        write(base + "qmldir", "\n".join(lines))

    def singleton(body):
        return "pragma Singleton\nimport QtQuick\nQtObject {\n" + body + "\n}"

    for name in ["EggHold.qml", "ZiqiaoRoomPage.qml", "ZiqiaoRoom.qml", "SkillReferenceLinks.js"]:
        path = "pkg/ziqiao_mode/qml/" + name
        write("ziqiao_hanjin/" + name, (archive.read("ziqiao_hanjin/" + path).decode() if archive
                               else (ROOT / path).read_text(encoding="utf8")))
    write("ziqiao_hanjin/ZiqiaoGeneralsOverview.qml", 'import QtQuick\nItem { objectName: "ziqiaoCatalog" }')
    module("Fk", {
        "singleton Config": singleton('''
          property int roomCapacity
          property int roomTimeout
          property bool heg
          property string headerName
          property bool observing
          property bool replaying
        '''),
        "Command": (CORE / "Fk/Base/command.mjs").read_text(encoding="utf8"),
        "singleton Lua": singleton('function tr(key) { return key }'),
        "singleton App": singleton('function setBusy(b) {}'),
        "singleton ClientInstance": singleton('''
          property var events: []
          function notifyServer(cmd, payload) {
            events.push([cmd, payload.type, payload.msg, Date.now()]);
          }
        '''),
    })
    module("Fk.Widgets", {"PageBase": None, "TapHandler": None})
    metro = native("Fk/Components/Common/MetroButton")
    module("Fk.Components.Common", {"MetroButton": metro.replace("import Qt5Compat.GraphicalEffects", "")
           .replace(section(metro, "  RectangularGlow {", "  // 主背景"), "")})
    module("Fk.Components.GameCommon", {"BasicItem": None})
    module("Fk.Components.WaitingRoom", {"WButton": None})
    room = native("Fk/Pages/Common/RoomPage")
    waiting = native("Fk/Pages/Common/WaitingRoom")
    seat = native("Fk/Components/WaitingRoom/AvatarCardItem")
    detail = native("LunarLtk/Pages/InfoPopups/PlayerDetail")
    imports = "import QtQuick\nimport Fk\nimport Fk.Widgets as W\n"
    module("Fk.Pages.Common", {
        "RoomPage": imports + "import QtQuick.Controls\nItem {\n" + section(room, "  readonly property alias gameContent", "  property real") + '''
          Popup {
            Loader {
              id: catalog
              property string overviewType: "GeneralPool"
              sourceComponent: Component { Item { objectName: "native" } }
            }
          }
          function openCatalog(type) {
            catalog.overviewType = type;
            return catalog.item.objectName;
          }
          Loader { id: gameLoader; anchors.fill: parent }
          W.PageBase { id: overlay }
        ''' + section(room, "  function canHandleCommand", "  function enterLobby") + "}",
        "WaitingRoom": imports + '''import Fk.Components.WaitingRoom
        W.PageBase {
          id: roomScene
          property alias areaHandler: globalTapHandler
          Item {
            id: root
            x: 50; y: 60
            property int playerid: -301
            Item {
              id: panel
              width: 100; height: 50
              function show() { eggButton.enabled = true }
              function close() {}
              Flow {
                width: parent.width
                Item { width: 50; height: 50 }
        ''' + section(seat, "      WButton {\n        id: eggButton", "      WButton {\n        id: wineButton")
        .replace('SkinBank.pixAnimDir + "/egg/egg"', '""') + '''
              }
            }
          }
          function open() { globalTapHandler.show(panel) }
        ''' + section(waiting, "  MouseArea {\n    id: globalTapHandler", "  // 弹幕")
        + section(waiting, "  function givePresent", "  function getPhotoModel") + "}",
    })
    module("Info", {"PlayerDetail": imports + '''import Fk.Components.Common
      Item {
        id: root
        property QtObject dataModel: QtObject { property int playerid: 23 }
        signal finish()
      ''' + section(detail, '    MetroButton {\n      text: Lua.tr("Give Egg")',
                    '    MetroButton {\n      text: Lua.tr("Give Wine")')
        + section(detail, "  function givePresent", "  function getSkillDescText") + "}"})
    game = (folder / "ziqiao_hanjin/ZiqiaoRoom.qml").read_text(encoding="utf8")
    write("main.qml", imports + '''import QtQuick.Controls
      import "ziqiao_hanjin"
      import Info as Info
      Window {
        id: win
        width: 480; height: 320; visible: true
        StackView { id: stack; anchors.fill: parent }
        readonly property var page: stack.currentItem
        property int finished: 0
        Component.onCompleted: {
          const data = { component: Qt.resolvedUrl("ziqiao_hanjin/ZiqiaoRoomPage.qml").toString() };
        ''' + section(native("Fk/Base/RootPage"), "    const { component, prop }", "\n  }")
        .replace("mainStack", "stack") + '''
          page.handleCommand(null, Command.EnterRoom, [4, 31, {roomName:"Test", roomId:9, gameMode:"ziqiao_heg_mode"}]);
        }
        function entered() {
          return Config.roomCapacity === 4 && Config.roomTimeout === 30 && Config.heg
            && Config.headerName === "Test[9]" && !Config.observing;
        }
        function open() { page.gameContent.open() }
        function log() { return JSON.stringify(ClientInstance.events) }
        function reset() { ClientInstance.events = [] }
        function start() { page.gameComponent = game }
        function back() { page.gameComponent = Qt.createComponent("Fk.Pages.Common", "WaitingRoom") }
        function change() { page.gameContent.areaHandler.tmpParent.playerid++ }
        function closePanel() { page.gameContent.areaHandler.closeItem() }
        EggHold { id: probe; panel: null; playerId: 0 }
        function pick(n) { return probe.pick(n) }
        function nextInterval(kind) { probe.lastKind = kind; return probe.nextInterval }
        Component {
          id: game
          W.PageBase {
            id: room
            property alias infoPopup: popup
            Item {
              id: popup
              property alias item: detail
              Info.PlayerDetail { id: detail; x: 100; y: 60; onFinish: ++win.finished }
            }
        ''' + section(game, "  EggHold {", "  Connections {") + "}}}")


def run(win):
    def messages():
        return json.loads(win.log())

    assert win.entered()
    page = win.property("page")
    for kind in ("GeneralPool", "Generals", "Cards", "Generals", "GeneralPool"):
        assert page.openCatalog(kind) == ("ziqiaoCatalog" if kind == "Generals" else "native")
    assert [win.pick(i / 100) for i in range(100)] == ["Egg"] * 50 + ["Shoe"] * 30 + ["GiantEgg"] * 20
    intervals = {"Shoe": 1000, "Egg": 500, "GiantEgg": 500}
    assert win.nextInterval("") == 1500
    for kind, delay in intervals.items():
        assert win.nextInterval(kind) == delay
    left = Qt.LeftButton
    pos = QPoint(101, 61)
    for context in ["waiting", "game"]:
        if context == "waiting":
            win.open()
        else:
            win.start()
        QTest.qWait(200)
        win.reset()
        start = time.time_ns() // 1_000_000
        QTest.mousePress(win, left, pos=pos)
        QTest.qWait(1350)
        assert not messages(), messages()
        deadline = time.monotonic() + 3.7
        while len(messages()) < 4 and time.monotonic() < deadline:
            QTest.qWait(20)
        QTest.mouseRelease(win, left, pos=pos)
        QTest.qWait(1100)
        events = messages()
        pid = "-301" if context == "waiting" else "23"
        assert len(events) == 4 and events[0][:3] == ["Chat", 2, "$@Shoe:" + pid], events
        assert 1470 <= events[0][3] - start <= 1620, events
        for prev, event in zip(events, events[1:]):
            delay = intervals[prev[2][2:].split(":")[0]]
            assert abs(event[3] - prev[3] - delay) < 70, events
            assert event[2] in ["$@" + k + ":" + pid for k in intervals]
        assert win.property("finished") == 0
        print(context, [(e[2], e[3] - start) for e in events])
        win.reset()
        QTest.mouseClick(win, left, pos=pos)
        assert len(messages()) == 1 and messages()[0][2] in ["$@Egg:" + pid, "$@GiantEgg:" + pid], messages()
    assert win.property("finished") == 1
    win.back()
    win.open()
    win.reset()
    QTest.qWait(250)
    corner = QPoint(100, 60)
    QTest.mousePress(win, left, pos=corner)
    QTest.qWait(1630)
    win.change()
    QTest.qWait(1100)
    QTest.mouseRelease(win, left, pos=corner)
    assert [e[2] for e in messages()] == ["$@Shoe:-301"], messages()
    win.reset()
    for action in ("outside", "move", "change", "close"):
        p = QPoint(102, 61) if action == "outside" else pos
        QTest.mousePress(win, left, pos=p)
        QTest.qWait(150)
        if action == "move":
            QTest.mouseMove(win, QPoint(115, 65))
        if action == "change":
            win.change()
        if action == "close":
            win.closePanel()
        QTest.qWait(1500)
        QTest.mouseRelease(win, left, pos=p)
        assert not messages(), (action, messages())
    win.open()
    QTest.mouseClick(win, left, pos=QPoint(115, 65))
    assert len(messages()) == 1 and messages()[0][2].endswith(":-299"), messages()
    print("PASS: native short clicks, timing, cancellation, return to waiting room")


if __name__ == "__main__":
    qInstallMessageHandler(lambda typ, ctx, msg: print(msg))
    app = QGuiApplication([])
    with TemporaryDirectory() as tmp:
        folder = Path(tmp)
        setup(folder, ZipFile(sys.argv[1]) if len(sys.argv) > 1 else None)
        engine = QQmlApplicationEngine()
        warnings = []
        engine.warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
        engine.addImportPath(tmp)
        engine.load(QUrl.fromLocalFile(str(folder / "main.qml")))
        assert engine.rootObjects(), warnings
        run(engine.rootObjects()[0])
        assert not warnings, warnings
