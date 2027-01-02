"""Check Qian labels, native detail dismissal and the separate removal dialog."""
import argparse
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from check_room_records_ui import ROOT, install_card_fixture, visible_items
from prepare_runtime import RUNTIME, qml_cores
from PySide6.QtCore import QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest


def setup(engine, folder, runtime, core, archive):
    install_card_fixture(engine, folder, core=core, runtime=runtime)

    def extension(name):
        path = f"pkg/ziqiao_mode/qml/{name}.qml"
        return (archive.read("ziqiao_hanjin/" + path).decode() if archive
                else (ROOT / path).read_text(encoding="utf8")).replace("\r\n", "\n")

    def module_item(module, name, body):
        path = folder / module
        path.mkdir(parents=True, exist_ok=True)
        with (path / "qmldir").open("a", encoding="utf8") as types:
            types.write(f"{name} 1.0 {name}.qml\n")
        (path / (name + ".qml")).write_text("import QtQuick\n" + body, encoding="utf8")

    module_item("LunarLtk/Components", "BigGlowText", "Text {}")
    module_item("Fk/Widgets", "PopupItem", (core / "Fk/Widgets/PopupItem.qml").read_text(encoding="utf8"))
    config = folder / "Fk/Config.qml"
    config.write_text(config.read_text(encoding="utf8").replace("QtObject {", """QtObject {
      property int winWidth: 960
      property int winHeight: 480
      property real winScale: 1
      property color panelColor: "white"
      property color lineColor: "black"
      property color surfaceColor: "white"
      property color outlineVariantColor: "black"
      property color scrimColor: "#66000000"
    """), encoding="utf8")
    module_item("Fk/Components/Common", "MetroButton", "Text { signal clicked() }")
    module_item("LunarLtk/Models/Popups", "ChooseCardsAndChoiceModel",
                (core / "LunarLtk/Models/Popups/ChooseCardsAndChoiceModel.qml").read_text(encoding="utf8"))
    module_item("Qt5Compat/GraphicalEffects", "LinearGradient",
                "Item { property Item source; property Gradient gradient }")
    shutil.copyfile(core / "LunarLtk/Pages/Popups/ChooseCardsAndChoiceBox.qml",
                    folder / "ChooseCardsAndChoiceBox.qml")
    (folder / "GraphicsBox.qml").write_text(
        "import QtQuick\nItem { property alias title: label; Text { id: label } }", encoding="utf8")
    ltk = folder / "LunarLtk/Ltk.qml"
    lua = folder / "Fk/Lua.qml"
    lua.write_text(lua.read_text(encoding="utf8").replace(
        "QtObject {", """QtObject {
          property var selfPlayer: ({id:42})
          property bool seen: true
          function ev(expr) {
            if (expr !== "json.encode(ClientInstance:qianCardsForDisplay(42))") return "[]";
            return JSON.stringify([{id:1, shown:seen}, {id:2, shown:seen}, {id:3, shown:false}]);
          }
        """), encoding="utf8")
    ltk.write_text(ltk.read_text(encoding="utf8").replace(
        "property var cards: ({})", """function processPrompt(s) {return s}
        property var cards: ({
          1: {name:"fire_slash"}, 2: {name:"thunder_slash"}, 3: {name:"jink"}
        })"""), encoding="utf8")
    (folder / "QianPile.qml").write_text(extension("QianPile"), encoding="utf8")
    room = extension("ZiqiaoRoom")
    native = (core / "LunarLtk/Pages/RoomBase.qml").read_text(encoding="utf8")
    start = native.index("  W.PopupItem {\n    id: infoPopup")
    popup = native[start:native.index("\n  }", start) + 4]
    start = room.index("  Binding {\n    target: room.infoPopup")
    popup += "\n" + room[start:room.index("\n  }", start) + 4]
    functions = room[room.index("  function decorateArrangeCards"):room.index("  function decorateProcessingCards")]
    engine.loadData(("""import QtQuick
import Fk
import Fk.Widgets as W
import LunarLtk
import LunarLtk.Components as LtkComponents
import LunarLtk.Models as LtkModels
import LunarLtk.Models.Popups
Window {
  id: room
  visible: true; width: Config.winWidth; height: Config.winHeight
  property alias infoPopup: infoPopup
  property alias showing: infoPopup.visible
  property alias chosen: hand.selected
  property alias popupItem: chooser
  function roundEnd() { Lua.seen = false }
  function picked() { return chooser.dataModel.result.cards.join(",") }
  function removeCards() { infoPopup.close(); chooser.visible = true; decorateArrangeCards() }
  function openPile() { chooser.visible = false; infoPopup.setSourceComponent(pile, {}); infoPopup.open() }
  Component.onCompleted: openPile()
  LtkComponents.CardItem {
    id: hand; objectName: "hand"; x: 40; y: 180; autoBack: false
    dataModel: LtkModels.CardModel { cardId: 2; selectable: true }
  }
  Component {
    id: pile
    QianPile { cards: room.qianCardsForDisplay(42) }
  }
  ChooseCardsAndChoiceBox {
    id: chooser; visible: false
    dataModel: ChooseCardsAndChoiceModel { cards:[3,2,1]; prompt:"#ziqiao-yunzhuan:::1"; maxNum:1 }
  }
""" + popup + "\n" + functions + "}").encode(), QUrl.fromLocalFile(str(folder / "test.qml")))


def check(window, touch):
    def labels(text):
        return [item for item in visible_items(window.contentItem()) if item.property("text") == text]

    def rect(item):
        return item.mapRectToScene(item.boundingRect())

    QTest.qWait(120)
    first, second = sorted(labels("展示过"), key=lambda item: rect(item).x())
    for label in (first, second):
        assert label.property("lineCount") == 3 and label.property("styleColor").name() == "#ff0000"
    assert not labels("本回合已展示")
    hand = next(item for item in visible_items(window.contentItem()) if item.objectName() == "hand")
    point = rect(hand).center().toPoint()
    for device in (None, touch):
        def click():
            if device is None:
                QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, point)
            else:
                QTest.touchEvent(window, device).press(0, point, window).commit()
                QTest.touchEvent(window, device).release(0, point, window).commit()
            QTest.qWait(100)

        assert window.property("showing") and not window.property("chosen")
        click()
        assert not window.property("showing") and not window.property("chosen")
        click()
        assert window.property("chosen"), "the hand must be selectable after dismissal"
        click()
        window.openPile()
        QTest.qWait(120)
    window.removeCards()
    QTest.qWait(120)
    thunder, fire = sorted(labels("展示过"), key=lambda item: rect(item).x())
    assert not labels("本回合已展示")
    for label, card_id in ((thunder, "2"), (fire, "1")):
        assert label.property("lineCount") == 3 and label.property("styleColor").name() == "#ff0000"
        point = rect(label).center().toPoint()
        QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, point)
        QTest.qWait(200)
        assert window.picked() == card_id
        QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, rect(label).center().toPoint())
        QTest.qWait(200)
        assert not window.picked()
    window.openPile()
    QTest.qWait(120)
    assert len(labels("展示过")) == 2
    window.roundEnd()
    QTest.qWait(100)
    assert not labels("展示过")
    window.removeCards()
    QTest.qWait(100)
    assert not labels("展示过")
    print("PASS: mouse/touch dismissal, hand selection, round tips, selectable removal cards and reset")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--runtime", type=Path, default=RUNTIME)
    parser.add_argument("--core", type=Path)
    parser.add_argument("--zip", type=Path)
    args = parser.parse_args()
    app = QGuiApplication([])
    touch = QTest.createTouchDevice()
    for core in qml_cores(args.runtime, args.core):
        print(core)
        with TemporaryDirectory() as tmp:
            engine = QQmlApplicationEngine()
            errors = []
            engine.warnings.connect(lambda warnings: errors.extend(w.toString() for w in warnings))
            setup(engine, Path(tmp), args.runtime.resolve(), core, ZipFile(args.zip) if args.zip else None)
            assert engine.rootObjects(), errors
            check(engine.rootObjects()[0], touch)
            assert not errors, errors
