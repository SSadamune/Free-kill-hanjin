"""Exercise the card selection and Yingyan popups with real Qt card and button clicks."""
import argparse
import json
from pathlib import Path
import re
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
          property var cards: ({1: { name: "ziqiao__slash" }, 2: { name: "ziqiao__jink" }, 3: { name: "ziqiao__fire__slash" },
                                4: { name: "ziqiao__spear" }, 5: { name: "ziqiao__peach" }, 6: { name: "ziqiao__five_elements_fan" }})
          function processPrompt(text) { return text; }
          function getPlayerStr(id) { return String(id); }
          function getVirtualEquipData(owner, id) { return null; }
          function poxiPrompt() { return "选牌"; }
          function poxiFilter(type, id, prefix, groups, extra) {
            // Fixture for the equipment choices below. Native Lua tests cover the rule itself.
            if (type === "ziqiao_dianhua_select") {
              if (!prefix.length) return groups[0][1].includes(id);
              const { count, materials } = extra.options[prefix[0]];
              if (prefix.length > count) return false;
              return prefix.length === 1 ? !!materials[id] : !!materials[prefix[1]]?.includes(id);
            }
            return prefix.length < extra.max && !extra.disabled.includes(id);
          }
          function poxiFeasible(type, ids, groups, extra) {
            if (type === "ziqiao_dianhua_select") return ids.length === extra.options[ids[0]]?.count + 1;
            return ids.length >= extra.min && ids.length <= extra.max;
          }
        """)
        ltk.write_text(text, encoding="utf-8")
        lua = work / "Fk/Lua.qml"
        lua.write_text(lua.read_text(encoding="utf-8").replace("function tr(text) { return text; }", """
          function fn(name) { return (ids, choice, extra) => ids.includes(2); }
          function tr(text) {
            return ({ziqiao_choose_more_cards: "需要再选择%arg张牌", ziqiao_choose_more_targets: "再选择%arg个角色",
                     ziqiao__luminous_pearl: "定澜夜明珠", equip: "装备", hand_card: "手牌"})[text] ?? text;
          }"""), encoding="utf-8")
        def source(relative):
            return archive.read(f"ziqiao_hanjin/{relative}") if archive else (ROOT / relative).read_bytes()

        for filename in ("CardSelectionState.qml", "ZiqiaoCardSelectionBox.qml", "SelectionHint.qml"):
            (work / filename).write_bytes(source(f"pkg/ziqiao_mode/qml/{filename}"))
        for relative in ("ziqiao_miaoxian/YingyanGuess.qml", "ziqiao_mode/qml/SelectionBoxFit.qml"):
            (work / relative).parent.mkdir(parents=True, exist_ok=True)
            (work / relative).write_bytes(source(f"pkg/{relative}"))
        warnings = []
        engine.warnings.connect(lambda errors: warnings.extend(error.toString() for error in errors))
        engine.loadData(b"""
          import QtQuick
          import Fk
          import LunarLtk
          import "ziqiao_miaoxian" as Miaoxian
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
            function open(spec, guess = false) {
              selection?.destroy();
              Ltk.answer = null;
              selection = (guess ? yingyan : box).createObject(contentItem, spec);
              if (guess) {
                // Match the runtime's RoomBase.showPopup placement and signal order.
                selection.x = Math.round((width - selection.width) / 2);
                selection.y = Math.round((height - 233 + 20) * .67 - selection.height / 2);
                selection.finished.connect(() => selection.destroy());
                selection.shown();
              }
            }
            Component { id: box; ZiqiaoCardSelectionBox {} }
            Component { id: yingyan; Miaoxian.YingyanGuess {} }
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

        def tap(item):
            point = item.mapToScene(QPointF(item.width() / 2, item.height() / 2)).toPoint()
            QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, point)
            QTest.qWait(30)

        def click(name):
            tap(visible(name))

        def selected():
            return json.loads(js("JSON.stringify(selection.selectedIds)"))

        def reply():
            return json.loads(js("JSON.stringify(Ltk.answer)"))

        target_hint = visible("testTargetHint")
        assert target_hint.property("text") == "再选择2个角色" and target_hint.property("color").name() == "#ff5353"

        # 同一标记数据在明牌上显示，暗牌上不能泄露。
        js('Ltk.cards[1].marks = Ltk.cards[2].marks = ['
           '{origName:"@@ziqiao_retinue_xiyuanjun_lock-turn-inhand", name:"西园军", value:""},'
           '{origName:"@@ziqiao_wenji_card", name:"问计", value:""}]')
        open_box(kind="card", groups=[["Hand", [1, 2]]], visibility={"1": False}, minimum=1, maximum=1)
        js("delete Ltk.cards[1].marks; delete Ltk.cards[2].marks")
        assert selected() == [] and reply() is None, (selected(), reply(), warnings)
        hint = visible("ziqiaoPopupSelectionHint")
        assert hint.property("font").family() == target_hint.property("font").family() == js("Config.libianName")
        assert hint.property("text") == "需要再选择1张牌" and hint.property("color").name() == "#ff5353"
        assert not visible("ziqiaoSelectCard-1").property("known")

        def card_labels(index):
            return {item.property("text") for item in visible_items(visible(f"ziqiaoSelectCard-{index}"))
                    if isinstance(item.property("text"), str)}

        assert {"西园军", "问计"}.isdisjoint(card_labels(1))
        assert {"西园军", "问计"} <= card_labels(2)
        click("ziqiaoSelectCard-1")
        assert selected() == [1] and not hint.isVisible()
        click("ziqiaoSelectCard-2")
        assert selected() == [2]
        click("ziqiaoSelectCard-2")
        assert selected() == [] and not js("selection.canConfirm")
        click("ziqiaoSelectAction-0")
        assert reply() is None
        click("ziqiaoSelectCard-1")
        click("ziqiaoSelectAction-0")
        assert reply() == 1

        open_box(kind="poxi", poxiType="test", groups=[["Hand", [1, 2, 3]]], minimum=2, maximum=3,
                 extra={"min": 2, "max": 3, "disabled": []})
        assert selected() == [] and visible("ziqiaoPopupSelectionHint").property("text") == "需要再选择2张牌"
        click("ziqiaoSelectCard-1")
        assert selected() == [1] and visible("ziqiaoPopupSelectionHint").property("text") == "需要再选择1张牌"
        click("ziqiaoSelectCard-3")
        assert js("selection.canConfirm") and not js("selection.children.some(item => item.objectName === 'ziqiaoPopupSelectionHint' && item.visible)")
        click("ziqiaoSelectCard-2")
        click("ziqiaoSelectAction-0")
        assert reply() == [1, 3, 2]

        open_box(kind="poxi", poxiType="test", groups=[["Hand", [1, 2, 3]]], minimum=2, maximum=3,
                 extra={"min": 2, "max": 3, "disabled": [2]})
        assert selected() == [1, 3] and js("selection.canConfirm")
        assert not js("selection.children.some(item => item.objectName === 'ziqiaoPopupSelectionHint' && item.visible)")
        click("ziqiaoSelectAction-0")
        assert reply() == [1, 3]
        open_box(kind="poxi", poxiType="test", groups=[["Hand", [1, 2]]], minimum=2, maximum=2,
                 extra={"min": 2, "max": 2, "disabled": [2]})
        assert selected() == [1] and not js("selection.canConfirm")
        assert visible("ziqiaoPopupSelectionHint").property("text") == "需要再选择1张牌"

        # 〖点化〗保留原实体牌，装备显示座次和虚拟牌名，手牌只作为自己的转化材料。
        open_box(kind="poxi", poxiType="ziqiao_dianhua_select", cancelable=True,
                 groups=[["equip", [4, 5, 6]], ["hand_card", [1, 2, 3]]], minimum=1, maximum=3,
                 extra={"min": 1, "max": 3, "equipLabels": {"4": "3号位", "5": "10号位", "6": "6号位"},
                        "virtualNames": {"5": "ziqiao__luminous_pearl"},
                        "options": {"4": {"count": 2, "materials": {"1": [2, 3], "2": [1, 3], "3": [1, 2]}},
                                    "5": {"count": 0}, "6": {"count": 1, "materials": {"3": True}}}})
        spear, pearl = visible("ziqiaoSelectCard-4"), visible("ziqiaoSelectCard-5")
        first = visible("ziqiaoSelectCard-1")
        assert spear.mapToScene(QPointF(0, spear.height())).y() < first.mapToScene(QPointF()).y()

        def label(card, text):
            item = next(i for i in visible_items(card) if i.property("text") == text)
            point = item.mapToItem(card, QPointF())
            assert 0 <= point.x() <= card.width() - item.width()
            assert 0 <= point.y() <= card.height() - item.height()
            return point.y(), point.y() + item.height()

        label(spear, "3号位")
        assert label(pearl, "定澜夜明珠")[1] < label(pearl, "10号位")[0]
        assert not any(str(i.property("text")).endswith("号位") for i in visible_items(first))
        assert not first.property("selectable") and not selected()
        click("ziqiaoSelectCard-5")
        assert selected() == [5] and js("selection.canConfirm") and not first.property("selectable")
        click("ziqiaoSelectCard-5")
        click("ziqiaoSelectCard-6")
        assert selected() == [6, 3] and js("selection.canConfirm") and reply() is None
        assert not first.property("selectable")
        click("ziqiaoSelectCard-6")
        click("ziqiaoSelectCard-4")
        assert first.property("selectable") and visible("ziqiaoSelectCard-2").property("selectable")
        assert visible("ziqiaoPopupSelectionHint").property("text") == "需要再选择2张牌"
        click("ziqiaoSelectCard-1")
        click("ziqiaoSelectAction-0")
        assert selected() == [4, 1] and not js("selection.canConfirm") and reply() is None
        assert visible("ziqiaoPopupSelectionHint").property("text") == "需要再选择1张牌"
        click("ziqiaoSelectCard-3")
        assert selected() == [4, 1, 3] and js("selection.canConfirm")
        click("ziqiaoSelectCard-4")
        assert selected() == [] and not js("selection.canConfirm")
        for card_id in (4, 3, 1):
            click(f"ziqiaoSelectCard-{card_id}")
        click("ziqiaoSelectAction-0")
        assert reply() == [4, 3, 1]

        # 仅有一件装备、两张可用材料时，自动选中完整组合，但仍可取消。
        open_box(kind="poxi", poxiType="ziqiao_dianhua_select", cancelable=True,
                 groups=[["equip", [4]], ["hand_card", [1, 2, 3]]], minimum=1, maximum=3,
                 extra={"min": 1, "max": 3, "equipLabels": {"4": "3号位"},
                        "options": {"4": {"count": 2, "materials": {"1": [3], "3": [1]}}}})
        assert selected() == [4, 1, 3] and js("selection.canConfirm") and reply() is None
        assert not visible("ziqiaoSelectCard-2").property("selectable")
        click("ziqiaoSelectCard-3")
        assert selected() == [4, 1] and not js("selection.canConfirm")
        assert visible("ziqiaoPopupSelectionHint").property("text") == "需要再选择1张牌"
        tap(next(i for i in visible_items(window.contentItem()) if i.property("text") == "Cancel"))
        assert reply() == []

        open_box(kind="choice", groups=[["", [1, 2, 3]]], minimum=1, maximum=1,
                 choices=["first", "second"], filterSkill="test", disabledCards=[1])
        assert selected() == []
        click("ziqiaoSelectCard-3")
        click("ziqiaoSelectAction-1")
        assert reply() is None
        click("ziqiaoSelectAction-0")
        assert reply() == {"cards": [3], "choice": "first"}

        open_box(kind="board", groups=[["", [1]], ["", [2]]], board={"1": 0, "2": 1}, players=[10, 11],
                 minimum=1, maximum=1)
        assert selected() == []
        click("ziqiaoSelectCard-2")
        assert selected() == [2]
        click("ziqiaoSelectAction-0")
        assert reply() == {"cardId": 2, "pos": 1}

        open_box(kind="ag", groups=[["", [1, 2]]], minimum=1, maximum=1, cancelable=True)
        assert selected() == []
        click("ziqiaoSelectCard-2")
        click("ziqiaoSelectAction-0")
        assert reply() == 2

        js("width = 320")
        open_box(kind="card", prompt="选择一张牌并核对这条提示是否能够完整换行" * 5,
                 groups=[["Hand", [1, 2]]], minimum=1, maximum=1)
        hint = visible("ziqiaoPopupSelectionHint")
        assert hint.x() >= 0 and hint.x() + hint.width() <= js("selection.width")
        assert hint.y() + hint.height() < js("selection.title.y")
        assert js("selection.title.lineCount > 1 && selection.title.paintedWidth <= selection.title.width")

        # 〖应验〗按正式牌表提供一组菜单数据。Qt 使用原生分页、滚动和点击，房间回包由夹具接收。
        cards = source("pkg/ziqiao_cards/data/cards.lua").decode("utf-8")
        names = {}
        for card, label, category in re.findall(r'id = "(\w+)", display = "([^"]+)", type = "(\w+)"', cards):
            key = card.split("__")[-1]
            names.setdefault(key, dict(name=key, label=label, category=category))
        equipment = [entry for entry in names.values() if entry["category"] == "equip"]
        assert len(equipment) > 30

        def button(text):
            return next(i for i in visible_items(window.contentItem())
                        if i.inherits("QQuickAbstractButton") and i.property("text") == text)

        def guess(attempt, targets, width, height):
            window.resize(width, height)
            QTest.qWait(50)
            spec = dict(names=list(names.values()), pending={"from": 2, "targets": targets}, attempt=attempt)
            js(f"open({json.dumps(spec)}, true)")
            QTest.qWait(70)
            assert js("selection !== null") and reply() is None, warnings
            assert js("selection.x >= 0 && selection.y >= 0 && selection.x + selection.width <= width"
                      " && selection.y + selection.height <= height")
            title = js("selection.title.text")
            assert f"{attempt}/5" in title and "2号位" in title and "决斗" not in title, title
            if targets:
                assert "、".join(map(str, targets)) in title
            else:
                assert "→" not in title
            assert js("!selection.title.truncated && selection.title.paintedWidth <= selection.title.width")
            assert button("基本牌").mapToScene(QPointF()).y() > js(
                "selection.y + selection.title.y + selection.title.height")

        guess(1, [3], 850, 540)
        tap(button("锦囊牌"))
        assert reply() is None
        tap(button("决斗"))
        assert reply() == {"name": "duel"} and js("!selection")
        guess(2, {}, 850, 540)
        tap(button("杀"))
        assert reply() == {"name": "slash"}
        guess(5, [1, 3, 4, 5, 6, 7, 8, 9, 10], 320, 480)
        tap(button("装备牌"))
        grid = next(i for i in visible_items(window.contentItem()) if i.inherits("QQuickGridView"))
        assert grid.property("contentHeight") > grid.height() and grid.property("count") == len(equipment)
        grid.positionViewAtEnd()
        QTest.qWait(90)
        tap(button(equipment[-1]["label"]))
        assert reply() == {"name": equipment[-1]["name"]} and js("!selection")
        assert not warnings, warnings
        window.close()
        app.processEvents()
    print("Card selection: visibility, card marks, defaults, switching, Dianhua materials and Yingyan guesses passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zip", type=Path)
    args = parser.parse_args()
    if args.zip:
        with ZipFile(args.zip) as package:
            run(package)
    else:
        run(None)
