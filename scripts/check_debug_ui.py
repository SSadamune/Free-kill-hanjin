"""Exercise the shipped debug controls with the native card renderer, without a server."""
from check_room_records_ui import (
    ROOT, QGuiApplication, QQmlApplicationEngine, QQmlExpression, QObject, QPointF,
    Qt, QTest, QUrl, install_card_fixture, visible_items,
)
import shutil
import sys
import tempfile
from pathlib import Path


WINDOW = """
import QtQuick
import QtQuick.Controls
import Fk
import LunarLtk
ApplicationWindow {
  id: app
  visible: true
  width: 960
  height: 620
  property alias progress: bar
  property alias skillInteraction: amount
  property var dataModel: ({ promptText: "请选择目标" })
  Item { id: bar; x: 180; y: 480; width: 600; height: 36 }
  DebugMenu {
    id: amount
    actions: [
      {name: "伤害", damage: true, maximum: 99, enabled: true},
      {name: "回复", maximum: 99, enabled: true},
      {name: "卜算", maximum: 50, enabled: true},
      {name: "抽牌", maximum: 50, enabled: true},
      {name: "选牌", enabled: true},
      {name: "标记", enabled: true, options: ["阴阳鱼", "珠联璧合", "先驱", "殿后", "野心家", "赐"]},
      {name: "变更", enabled: true},
      {name: "暗置", enabled: false}
    ]
  }
  DebugCards { id: panel; anchors.centerIn: parent; cards: []; visible: false }
  Component.onCompleted: {
    Ltk.roomScene = app;
    Ltk.cards = {
      10: {name: "qiao__slash", suit: "spade", number: 7},
      11: {name: "qiao__duel", suit: "diamond", number: 1},
      12: {name: "qiao__slash", suit: "club", number: 3}
    };
    panel.cards = [
      {id: 10, keywords: "杀 合纵", location: "二号位手牌区"},
      {id: 11, keywords: "决斗 残躯", location: "三号位“田”"},
      {id: 12, keywords: "杀", location: "游戏外"}
    ];
  }
}
"""


def run():
    app = QGuiApplication(sys.argv)
    with tempfile.TemporaryDirectory(dir=ROOT / ".dev") as tmp:
        directory = Path(tmp)
        engine = QQmlApplicationEngine()
        core = install_card_fixture(engine, directory)
        for module, name in (("LunarLtk/Pages/Popups", "GraphicsBox"), ("Fk/Components/Common", "MetroButton")):
            dest = directory / module
            dest.mkdir(parents=True, exist_ok=True)
            with (dest / "qmldir").open("a", encoding="utf-8") as f:
                if not f.tell():
                    f.write("module " + module.replace("/", ".") + "\n")
                f.write(f"{name} 1.0 {name}.qml\n")
            shutil.copyfile(core / module / (name + ".qml"), dest / (name + ".qml"))
        ltk = directory / "LunarLtk/Ltk.qml"
        ltk.write_text(ltk.read_text(encoding="utf-8").replace("QtObject {", """QtObject {
          property var roomScene: null
          property var reply
          property QtObject roomModel: QtObject { function replyToServer(data) { Ltk.reply = data; } }
          function getCardDescription(id) { return "卡牌说明" + id; }
        """), encoding="utf-8")
        (directory / "Fk/Lua.qml").write_text("""pragma Singleton
import QtQuick
QtObject {
  property var last
  property var choice
  function tr(key) { return key; }
  function updateRequestUI(type, id, action, data) { last = [type, id, action, data]; if (type === "Interaction") choice = data; }
}
""", encoding="utf-8")
        warnings = []
        engine.warnings.connect(lambda errors: warnings.extend(error.toString() for error in errors))
        engine.loadData(WINDOW.encode(), QUrl.fromLocalFile(str(ROOT / "pkg/qiao_mode/qml/DebugCheck.qml")))
        assert engine.rootObjects(), warnings
        window = engine.rootObjects()[0]

        def js(code):
            exp = QQmlExpression(engine.contextForObject(window), window, code)
            value, _ = exp.evaluate()
            assert not exp.hasError(), exp.error().toString()
            return value

        def find(text):
            return next(i for i in visible_items(window.contentItem()) if i.property("text") == text
                        and i.metaObject().indexOfSignal("clicked()") >= 0)

        def center(item):
            return item.mapToScene(QPointF(item.width() / 2, item.height() / 2)).toPoint()

        def click(item):
            QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, center(item))
            QTest.qWait(40)

        QTest.qWait(120)
        def open_menu():
            js("amount.current = null; amount.clicked()")
            QTest.qWait(220)
            for label in ("伤害", "回复", "卜算", "抽牌", "选牌", "标记", "变更", "暗置"):
                find(label)
            assert not find("暗置").property("enabled")

        open_menu()
        click(find("取消"))
        QTest.qWait(240)
        assert js("Lua.last[1]") == "Cancel"
        open_menu()
        click(find("标记"))
        click(find("返回"))
        click(find("标记"))
        click(find("赐"))
        assert js("Lua.choice.value") == "赐" and js("Lua.last[1]") == "OK"
        open_menu()
        click(find("选牌"))
        assert js("Lua.choice.action") == "选牌" and js("Lua.last[1]") == "OK"
        open_menu()
        click(find("伤害"))
        QTest.qWait(250)
        assert js("Lua.choice.action") == "伤害"
        for i, label in enumerate(("无属性", "火", "雷", "冰"), 1):
            click(find(label))
            assert js("Lua.last[3].value.nature") == i
        spin = window.findChild(QObject, "debugAmount")
        spin.forceActiveFocus()
        QTest.keyClick(window, Qt.Key_Up)
        assert js("Lua.last[3].value.amount") == 2
        open_menu()
        click(find("回复"))
        QTest.qWait(250)
        spin.forceActiveFocus()
        QTest.keyClick(window, Qt.Key_Up)
        assert js("Lua.last[3].value") == 2, js("JSON.stringify(Lua.last)")
        js("amount.visible = false; panel.visible = true")
        search = window.findChild(QObject, "debugCardSearch")
        for query, expected in (("杀", 2), ("合纵", 1), ("残躯", 1), ("无匹配", 0)):
            search.setProperty("text", query)
            QTest.qWait(55)
            assert js("panel.filtered.length") == expected
            if expected == 1:
                card = next(i for i in visible_items(window.contentItem()) if i.property("cardScale"))
                QTest.mouseMove(window, center(card))
                QTest.qWait(350)
                texts = [i.property("text") for i in visible_items(window.contentItem())]
                assert any(isinstance(t, str) and "位置：" in t and "卡牌说明" in t for t in texts), texts
                click(card)
        click(find("获得"))
        assert js("JSON.stringify(Ltk.reply.ids)") == "[10,11]"
        click(find("取消"))
        assert js("Ltk.reply") == "__cancel"
        assert not warnings, warnings
        window.close()
        print("PASS: menu, mark submenu, four natures, amount, card search, tooltip, multi-select, obtain and cancel")


if __name__ == "__main__":
    run()
