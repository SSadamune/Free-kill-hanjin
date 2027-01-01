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
  property var promptControls: ({seat: 1, debug: ["精控", "复活", "控顶", "印牌"].map(name =>
    ({id: name, title: name, muted: true, description: name}))})
  function setPromptMuted(skill, muted, seat) {
    promptControls = {seat: seat, debug: promptControls.debug.map(o => o.id === skill ? Object.assign({}, o, {muted: muted}) : o)};
  }
  DebugMenu { id: outside; standalone: true }
  property alias skillInteraction: amount
  property var dataModel: ({ promptText: "请选择目标" })
  property var generalCardPresentation: ({
    printedFactions: id => id === "武将1" ? ["wei", "wu", "jin"] : ["shu"],
    factions: { "武将2": ["wei"] }
  })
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
  DebugCards {
    id: panel; anchors.centerIn: parent; cards: []; visible: false
    refreshState: ({ query: "", offset: 0 })
  }
  property var reopened
  Component { id: cardDialog; DebugCards { anchors.centerIn: parent; cards: panel.cards } }
  Component {
    id: changeDialog
    GeneralChangeBox {
      anchors.centerIn: parent
      candidates: Array.from({ length: 50 }, (_, i) => "武将" + i)
      prompt: "变更"; guestIllustrations: false; guestFactions: ({}); commanderDetails: ({})
      partner: ""; isDeputy: false; searchable: true
      actions: ["变更主将", "变更副将"]
    }
  }
  Component.onCompleted: {
    Ltk.roomScene = app;
    Ltk.cards = {
      10: {name: "ziqiao__slash", suit: "spade", number: 7},
      11: {name: "ziqiao__duel", suit: "diamond", number: 1},
      12: {name: "ziqiao__slash", suit: "club", number: 3}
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
    from PySide6.QtGui import QFont, QFontDatabase
    app = QGuiApplication(sys.argv)
    font = ROOT / ".dev/runtime/FreeKill-release/fonts/FZLBGBK.ttf"
    if font.is_file():
        families = QFontDatabase.applicationFontFamilies(QFontDatabase.addApplicationFont(str(font)))
        if families:
            app.setFont(QFont(families[0]))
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
          function processPrompt(key) { return key; }
          function getGeneralData(name) {
            return name === "武将1" ? {kingdom: "wei", subkingdom: "wu", package: "君临天下", prefix: "势", maxHp: 3}
              : {kingdom: "shu", package: "标准包", prefix: "标", maxHp: 4};
          }
          function getGeneralDetail(name) { return {kingdom: getGeneralData(name).kingdom, companions: [], skill: []}; }
          function createGeneralCardModel(name) { return {name: name}; }
        """), encoding="utf-8")
        (directory / "Fk/Lua.qml").write_text("""pragma Singleton
import QtQuick
QtObject {
  property var last
  property var choice
  function tr(key) { return ({wei: "魏", shu: "蜀", wu: "吴", jin: "晋"})[key] ?? key; }
  function updateRequestUI(type, id, action, data) { last = [type, id, action, data]; if (type === "Interaction") choice = data; }
}
""", encoding="utf-8")
        warnings = []
        engine.warnings.connect(lambda errors: warnings.extend(error.toString() for error in errors))
        # Keep the actual dialog and buttons. Stub the general artwork and hover description.
        qml = directory / "pkg/ziqiao_mode/qml"
        qml.mkdir(parents=True)
        for name in ("PromptMutedIcon.qml", "DebugMenu.qml", "DebugNumber.qml", "DebugCards.qml", "DebugRefreshButton.qml",
                     "GeneralChangeBox.qml", "SkillReferenceLinks.js", "DebugSearch.js", "DebugSearchField.qml"):
            shutil.copyfile(ROOT / "pkg/ziqiao_mode/qml" / name, qml / name)
        (directory / "image/ui").mkdir(parents=True)
        shutil.copyfile(ROOT / "image/ui/ziqiao_debug_refresh.svg", directory / "image/ui/ziqiao_debug_refresh.svg")
        (qml / "ZiqiaoGeneralCard.qml").write_text("""import QtQuick
Item {
  required property string generalName
  property var personalFactions
  property bool selectable
  property bool selected
  property bool chosenInBox
  property var dataModel
  signal clicked()
}
""", encoding="utf-8")
        (qml / "DescriptionText.qml").write_text("import QtQuick\nText { function clearSavedText() {} }")
        engine.loadData(WINDOW.encode(), QUrl.fromLocalFile(str(qml / "DebugCheck.qml")))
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

        js("outside.clicked()")
        QTest.qWait(220)
        for label in ("精控", "复活", "控顶", "印牌"):
            assert not find(label).property("checked")
            click(find(label))
            assert find(label).property("checked")
        click(find("关闭"))
        QTest.qWait(220)
        assert js("Lua.last === undefined")
        open_menu()
        assert find("精控").property("checked")
        click(find("精控"))
        assert not find("精控").property("checked")
        if len(sys.argv) > 1:
            window.grabWindow().save(sys.argv[1])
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
        assert js("panel.height <= 480 && panel.y >= 14 && panel.y + panel.height <= height - 14")
        search = window.findChild(QObject, "debugCardSearch")
        for query, expected in (("杀 | 决斗 & 残躯", 3), ("(杀|决斗)&残躯", 1),
                                ("杀&（合纵｜残躯）", 1), ("(杀|决斗", 0), ("杀&", 0), ("", 3)):
            search.setProperty("text", query)
            assert js("panel.filtered.length") == expected, query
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
        refresh = find("刷新")
        assert center(refresh).x() < center(find("获得")).x()
        click(refresh)
        assert js("Ltk.reply.refresh && Ltk.reply.query === '无匹配'")
        js("panel.visible = false; reopened = cardDialog.createObject(contentItem, {refreshState: Ltk.reply})")
        QTest.qWait(60)
        assert js("reopened.filtered.length") == 0
        click(find("获得"))
        assert js("JSON.stringify(Ltk.reply.ids)") == "[10,11]"
        click(find("取消"))
        assert js("Ltk.reply") == "__cancel"
        js("reopened.destroy(); reopened = changeDialog.createObject(contentItem)")
        QTest.qWait(60)
        assert not any(i.property("text") == "刷新" for i in visible_items(window.contentItem()))
        # Renwo can override the factions for one candidate without changing the catalog.
        assert js("reopened.descriptionFor('武将1')") == "<b>魏 武将1</b>"
        js("reopened.personalFactions = {'武将1': ['jin', 'wu']}")
        assert js("reopened.descriptionFor('武将1')") == "<b>晋／吴 武将1</b>"
        assert js("reopened.descriptionFor('武将2')") == "<b>蜀 武将2</b>"
        js("reopened.personalFactions = ({})")
        assert js("reopened.descriptionFor('武将1')") == "<b>魏 武将1</b>"
        field = next(i for i in visible_items(window.contentItem()) if i.objectName() == "debugGeneralSearch")
        assert center(field).x() > window.width() / 2
        for query, expected in (("武将12", 1), ("魏", 2), ("势力:晋&势包", 1),
                                ("(魏|吴)&标准包&4鱼", 1), ("分包:势 & 阴阳鱼数:3", 1),
                                ("武将名:武将2&4", 11), ("3|4&晋", 1), ("((晋|蜀)&3)|魏", 2),
                                ("3&4", 0), ("魏||吴", 0), ("", 50)):
            field.setProperty("text", query)
            assert js("reopened.filtered.length") == expected, (query, js("reopened.filtered.length"))
        js("""reopened.destroy(); reopened = changeDialog.createObject(contentItem,
            {refreshState: {query: "武将&(魏|蜀)", general: "武将4", offset: 140}})""")
        QTest.qWait(80)
        refresh = find("刷新")
        assert center(refresh).x() < center(find("变更主将")).x()
        click(refresh)
        assert js("Ltk.reply.refresh && Ltk.reply.query === '武将&(魏|蜀)' && Ltk.reply.general === '武将4'")
        assert js("Ltk.reply.offset") == 140
        js("reopened.destroy(); reopened = changeDialog.createObject(contentItem, {refreshState: Ltk.reply})")
        QTest.qWait(60)
        click(find("变更副将"))
        assert js("Ltk.reply.general === '武将4' && Ltk.reply.action === '变更副将'")
        js("""reopened.destroy(); reopened = changeDialog.createObject(contentItem, {
            candidates: ["武将1", "武将2"], searchable: false, actions: [], prompt: "额外技能",
            skillChoices: {"武将1": ["激昂", "鹰扬"], "武将2": ["英姿"]}})""")
        QTest.qWait(60)
        click(find("放弃"))
        assert js("Ltk.reply === '__cancel'")
        js("reopened.selectedName = '武将1'")
        QTest.qWait(60)
        assert find("激昂").isVisible()
        js("reopened.selectedName = '武将2'")
        QTest.qWait(60)
        click(find("英姿"))
        assert js("Ltk.reply.general === '武将2' && Ltk.reply.action === '英姿'")
        assert not warnings, warnings
        window.close()
        print("PASS: debug menu, numbers, marks, combined card and general filters, refresh and selection restoration")


if __name__ == "__main__":
    run()
