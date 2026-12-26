"""Exercise the installed selection popup with real Qt card and button clicks."""
import argparse
import json
from pathlib import Path
import shutil
import sys
import tempfile
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / ".dev/qml-qt-deps"))
from check_room_records_ui import (  # noqa: E402
    ROOT, QGuiApplication, QQmlApplicationEngine, QQmlExpression,
    QPointF, QTest, Qt, QUrl, install_card_fixture, visible_items,
)


def run(archive):
    app = QGuiApplication([])
    with tempfile.TemporaryDirectory(dir=ROOT / ".dev") as tmp:
        work = Path(tmp)
        engine = QQmlApplicationEngine()
        core = install_card_fixture(engine, work)
        for module, part in [("LunarLtk/Components", "PoxiLabel"), ("LunarLtk/Pages/Popups", "GraphicsBox"),
                             ("Fk/Components/Common", "MetroButton")]:
            folder = work / module
            folder.mkdir(parents=True, exist_ok=True)
            qmldir = folder / "qmldir"
            if not qmldir.exists():
                qmldir.write_text(f"module {module.replace('/', '.')}\n", encoding="utf-8")
            with qmldir.open("a", encoding="utf-8") as stream:
                stream.write(f"{part} 1.0 {part}.qml\n")
            shutil.copyfile(core / module / (part + ".qml"), folder / (part + ".qml"))
        ltk = work / "LunarLtk/Ltk.qml"
        text = ltk.read_text(encoding="utf-8").replace("property var cards: ({})", """
          property Item roomScene
          property var answer: null
          property var roomModel: ({ replyToServer: reply => { answer = reply; } })
          property var cards: ({1: { name: "qiao__slash" }, 2: { name: "qiao__jink" }, 3: { name: "qiao__peach" }})
          function processPrompt(text) { return text; }
          function getPlayerStr(id) { return String(id); }
          function getVirtualEquipData(owner, id) { return null; }
          function poxiPrompt() { return "选牌"; }
          function poxiFilter(type, id, prefix, groups, extra) {
            return prefix.length < extra.max && !extra.disabled.includes(id);
          }
          function poxiFeasible(type, ids, groups, extra) { return ids.length >= extra.min && ids.length <= extra.max; }
        """)
        ltk.write_text(text, encoding="utf-8")
        lua = work / "Fk/Lua.qml"
        lua.write_text(lua.read_text(encoding="utf-8").replace("function tr(text) { return text; }", """
          function fn(name) { return (ids, choice, extra) => ids.includes(2); }
          function tr(text) {
            return ({qiao_choose_more_cards: "需要再选择%arg张牌", qiao_choose_more_targets: "再选择%arg个角色"})[text] ?? text;
          }"""), encoding="utf-8")
        for filename in ("CardSelectionState.qml", "QiaoCardSelectionBox.qml", "SelectionHint.qml"):
            relative = f"pkg/qiao_mode/qml/{filename}"
            (work / filename).write_bytes(archive.read(f"qiao/{relative}") if archive else (ROOT / relative).read_bytes())
        warnings = []
        engine.warnings.connect(lambda errors: warnings.extend(error.toString() for error in errors))
        engine.loadData(b"""
          import QtQuick
          import Fk
          import LunarLtk
          Window {
            id: window
            visible: true; width: 850; height: 600
            property var selection
            Component.onCompleted: Ltk.roomScene = contentItem
            SelectionHint {
              objectName: "testTargetHint"
              anchors.top: parent.top
              targets: 2
            }
            function open(spec) {
              selection?.destroy();
              Ltk.answer = null;
              selection = box.createObject(contentItem, spec);
            }
            Component { id: box; QiaoCardSelectionBox {} }
          }
        """, QUrl.fromLocalFile(str(work / "SelectionWindow.qml")))
        assert engine.rootObjects(), warnings
        window = engine.rootObjects()[0]

        def js(code):
            expr = QQmlExpression(engine.contextForObject(window), window, code)
            result, _ = expr.evaluate()
            assert not expr.hasError(), expr.error().toString()
            return result

        def open_box(**spec):
            js(f"open({json.dumps(spec)})")
            QTest.qWait(70)
            assert js("selection !== null"), warnings

        def visible(name):
            return next(item for item in visible_items(window.contentItem()) if item.objectName() == name)

        def click(name):
            item = visible(name)
            point = item.mapToScene(QPointF(item.width() / 2, item.height() / 2)).toPoint()
            QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, point)
            QTest.qWait(30)

        def selected():
            return json.loads(js("JSON.stringify(selection.selectedIds)"))

        def reply():
            return json.loads(js("JSON.stringify(Ltk.answer)"))

        target_hint = visible("testTargetHint")
        assert target_hint.property("text") == "再选择2个角色" and target_hint.property("color").name() == "#ff5353"

        open_box(kind="card", groups=[["Hand", [1, 2]]], visibility={"1": False}, minimum=1, maximum=1)
        assert selected() == [] and reply() is None, (selected(), reply(), warnings)
        hint = visible("qiaoPopupSelectionHint")
        assert hint.property("font").family() == target_hint.property("font").family() == js("Config.libianName")
        assert hint.property("text") == "需要再选择1张牌" and hint.property("color").name() == "#ff5353"
        assert not visible("qiaoSelectCard-1").property("known")
        click("qiaoSelectCard-1")
        assert selected() == [1] and not hint.isVisible()
        click("qiaoSelectCard-2")
        assert selected() == [2]
        click("qiaoSelectCard-2")
        assert selected() == [] and not js("selection.canConfirm")
        click("qiaoSelectAction-0")
        assert reply() is None
        click("qiaoSelectCard-1")
        click("qiaoSelectAction-0")
        assert reply() == 1

        open_box(kind="poxi", poxiType="test", groups=[["Hand", [1, 2, 3]]], minimum=2, maximum=3,
                 extra={"min": 2, "max": 3, "disabled": []})
        assert selected() == [] and visible("qiaoPopupSelectionHint").property("text") == "需要再选择2张牌"
        click("qiaoSelectCard-1")
        assert selected() == [1] and visible("qiaoPopupSelectionHint").property("text") == "需要再选择1张牌"
        click("qiaoSelectCard-3")
        assert js("selection.canConfirm") and not js("selection.children.some(item => item.objectName === 'qiaoPopupSelectionHint' && item.visible)")
        click("qiaoSelectCard-2")
        click("qiaoSelectAction-0")
        assert reply() == [1, 3, 2]

        open_box(kind="poxi", poxiType="test", groups=[["Hand", [1, 2, 3]]], minimum=2, maximum=3,
                 extra={"min": 2, "max": 3, "disabled": [2]})
        assert selected() == [1, 3] and js("selection.canConfirm")
        assert not js("selection.children.some(item => item.objectName === 'qiaoPopupSelectionHint' && item.visible)")
        click("qiaoSelectAction-0")
        assert reply() == [1, 3]
        open_box(kind="poxi", poxiType="test", groups=[["Hand", [1, 2]]], minimum=2, maximum=2,
                 extra={"min": 2, "max": 2, "disabled": [2]})
        assert selected() == [1] and not js("selection.canConfirm")
        assert visible("qiaoPopupSelectionHint").property("text") == "需要再选择1张牌"

        open_box(kind="choice", groups=[["", [1, 2, 3]]], minimum=1, maximum=1,
                 choices=["first", "second"], filterSkill="test", disabledCards=[1])
        assert selected() == []
        click("qiaoSelectCard-3")
        click("qiaoSelectAction-1")
        assert reply() is None
        click("qiaoSelectAction-0")
        assert reply() == {"cards": [3], "choice": "first"}

        open_box(kind="board", groups=[["", [1]], ["", [2]]], board={"1": 0, "2": 1}, players=[10, 11],
                 minimum=1, maximum=1)
        assert selected() == []
        click("qiaoSelectCard-2")
        assert selected() == [2]
        click("qiaoSelectAction-0")
        assert reply() == {"cardId": 2, "pos": 1}

        open_box(kind="ag", groups=[["", [1, 2]]], minimum=1, maximum=1, cancelable=True)
        assert selected() == []
        click("qiaoSelectCard-2")
        click("qiaoSelectAction-0")
        assert reply() == 2

        js("width = 320")
        open_box(kind="card", prompt="选择一张牌并核对这条提示是否能够完整换行" * 5,
                 groups=[["Hand", [1, 2]]], minimum=1, maximum=1)
        hint = visible("qiaoPopupSelectionHint")
        assert hint.x() >= 0 and hint.x() + hint.width() <= js("selection.width")
        assert hint.y() + hint.height() < js("selection.title.y")
        assert js("selection.title.lineCount > 1 && selection.title.paintedWidth <= selection.title.width")
        assert not warnings, warnings
        window.close()
        app.processEvents()
    print("Card selection: visibility, defaults, switching, disabled actions and native replies passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zip", type=Path)
    args = parser.parse_args()
    if args.zip:
        with ZipFile(args.zip) as package:
            run(package)
    else:
        run(None)
