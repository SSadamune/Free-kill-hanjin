"""Check Zhou Qun's two independent reveal labels with native card and removal delegates."""
import argparse
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from check_room_records_ui import ROOT, install_card_fixture, visible_items
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest


def setup(engine, folder, core, archive):
    core = install_card_fixture(engine, folder, core=core)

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
        "return text;", 'return text === "@@ziqiao_qiuqian-turn" ? "本回合已展示" : text;'), encoding="utf8")
    ltk.write_text(ltk.read_text(encoding="utf8").replace(
        "property var cards: ({})", """function processPrompt(s) {return s}
        property var cards: ({
          1: {name:"fire_slash", marks:[{origName:"@@ziqiao_qiuqian-turn",name:"本回合已展示",value:""}]},
          2: {name:"thunder_slash"}, 3: {name:"jink"}
        })"""), encoding="utf8")
    (folder / "QianPile.qml").write_text(extension("QianPile"), encoding="utf8")
    room = extension("ZiqiaoRoom")
    functions = room[room.index("  function decorateArrangeCards"):room.index("  function decorateProcessingCards")]
    functions += room[room.index("  function setCardMark"):room.index("  Component { id: deputyFrame")]
    engine.loadData(("""import QtQuick
import LunarLtk
import LunarLtk.Components as LtkComponents
import LunarLtk.Models.Popups
Window {
  id: room
  visible: true; width: 540; height: 380
  property var dataModel: ({processing:[], setCardMark:()=>{}})
  property var infoPopup: ({item:pile})
  property alias popupItem: chooser
  property int revision: 0
  property bool seen: true
  function requestSkillStatusRefresh() { ++revision }
  function turnEnd() {
    setCardMark(null, [1,"@@ziqiao_qiuqian-turn",0]);
  }
  function roundEnd() { seen = false }
  function removeCards() { pile.visible = false; chooser.visible = true; decorateArrangeCards() }
  QianPile {
    id: pile
    cards: {
      return [{id:1, shown:room.seen, shownThisTurn:room.revision === 0},
              {id:2, shown:room.seen}, {id:3, shown:false}];
    }
  }
  ChooseCardsAndChoiceBox {
    id: chooser; visible: false
    dataModel: ChooseCardsAndChoiceModel { cards:[1,2,3]; prompt:"#ziqiao-yunzhuan:::1"; maxNum:1 }
  }
""" + functions + "}").encode(), QUrl.fromLocalFile(str(folder / "test.qml")))


def check(window):
    def labels(text):
        return [item for item in visible_items(window.contentItem()) if item.property("text") == text]

    def rect(item):
        return item.mapRectToScene(item.boundingRect())

    QTest.qWait(120)
    first, second = sorted(labels("展示过"), key=lambda item: rect(item).x())
    for label in (first, second):
        assert label.property("lineCount") == 3 and label.property("styleColor").name() == "#ff0000"
    badge, = labels("本回合已展示")
    assert abs(rect(first).center().x() - rect(badge).center().x()) < 2
    assert rect(first).bottom() < rect(badge).top() and not badge.property("truncated")
    window.turnEnd()
    QTest.qWait(100)
    assert not labels("本回合已展示") and len(labels("展示过")) == 2
    window.roundEnd()
    QTest.qWait(100)
    assert not labels("展示过")
    # The separate removal dialog was constructed with the original snapshot.
    window.removeCards()
    QTest.qWait(100)
    assert len(labels("本回合已展示")) == 1 and not labels("展示过")
    print("PASS: separate turn and round labels, reset and removal dialog")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--core", type=Path)
    parser.add_argument("--zip", type=Path)
    args = parser.parse_args()
    app = QGuiApplication([])
    with TemporaryDirectory() as tmp:
        engine = QQmlApplicationEngine()
        errors = []
        engine.warnings.connect(lambda warnings: errors.extend(w.toString() for w in warnings))
        setup(engine, Path(tmp), args.core, ZipFile(args.zip) if args.zip else None)
        assert engine.rootObjects(), errors
        check(engine.rootObjects()[0])
        assert not errors, errors
