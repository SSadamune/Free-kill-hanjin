"""Check opening pair selection, card hover and layout in short rooms."""
import json
import shutil
import tempfile
from pathlib import Path

from check_free_assign_ui import (
    ROOT, RUNTIME_ROOT, QGuiApplication, QQmlApplicationEngine, QPoint, QPointF, Qt, QTest,
    center_point, visible_of_type, walk, write_fixture,
)
from PySide6.QtGui import QFontDatabase

def runtime_function(file, name):
    """Keep the locked runtime's popup positioning, refresh and card factory intact."""
    source = (RUNTIME_ROOT / "LunarLtk" / file).read_text(encoding="utf-8")
    start = source.index(f"  function {name}(")
    return source[start:source.index("\n  }", start) + 4]


HOST = """
import QtQuick
import LunarLtk
import LunarLtk.Models.Popups

Window {
  id: scene
  width: 1200
  visible: true
  property Item box: room.popupItem
  property alias selectionPrompt: model.prompt
  readonly property bool titleFits: !!box && box.title.implicitWidth <= box.width &&
    box.title.y + box.title.implicitHeight <= 40
  Item {
    id: room
    anchors.fill: parent
    readonly property Item roomScene: room
    property Item popupItem
    property Item samePopup
    property var sameNames: ({})
    function showInfoPopup(component, args) {
      if (args.generals) {
        scene.preview = args.generals[0];
        scene.previewList = args.generals.join(",");
        return;
      }
      samePopup = component.createObject(room, args);
      samePopup.z = 100;
      samePopup.finish.connect(() => samePopup.destroy());
    }
    property var displayCardFactions: ({"ziqiao_heg__qun001": ["qun"]})
    Item { id: roomArea; width: scene.width; height: scene.height - 233 + 20 }
    onPopupItemChanged: {
      if (popupItem) for (let i = 0; i < model.generals.length; i++)
        popupItem.generalCardList.itemAt(i).goBackDuration = 0;
    }
    property var generalCardPresentation: ({appearanceFor: name =>
      ({ factions: /^ziqiao_heg__ys00/.test(name) ? [] : ["wei", "jin"] })})
    __SHOW_POPUP__
    __UPDATE_MINI_GAME__
  }
  property bool confirmed: false
  property string reply
  function replyToServer(data) { reply = JSON.stringify(data) }
  property string request
  property string preview
  property string previewList
  property string initialDraft
  // Fk.Base.Mediator.commandGot crosses a QVariant boundary, including nested lists.
  signal commandGot(variant sender, string command, variant data)
  onCommandGot: (sender, command, data) => {
    if (command === "UpdateMiniGame") {
      room.updateMiniGame(sender, data);
    } else {
      model.extraData = data.extraData;
      model.convertDisabled = !model.extraData.allowConvert;
      model.generals = data.generals;
    }
  }
  function refreshDraft(raw) { commandGot(null, "UpdateMiniGame", ["yinshi", JSON.parse(raw)]) }
  function setSameNames(a, b) {
    // Lua 的查询结果发生变化时，原生模型没有收到武将名变更信号。
    room.sameNames[a] = [b];
    room.sameNames[b] = [a];
  }
  function badgeList(index) {
    const labels = [];
    function scan(item) {
      if (!item.visible || item.opacity === 0) return;
      if (item instanceof Image) {
        const key = String(item.source).split("/").pop().replace(/[.]png$/, "");
        if (/^(wei|shu|wu|qun|han|jin|wild)$/.test(key)) labels.push(key);
      }
      for (const child of item.children) scan(child);
    }
    scan(card(index));
    return labels.join("/");
  }
  function selection() { return model.result.join(",") }
  function ready(card) {
    return card.known && card.cardBg.status === Image.Ready && card.cardBg.source.toString()
      === card.cardFrontSource.toString() && card.dataModel.cardId === card.modelData;
  }
  function notifyServer(command, data) { request = data }
  function card(index) { return box.generalCardList.itemAt(index) }
  function replaceFirst() { model.changeGeneral(0, Ltk.createGeneralCardModel("ziqiao_heg__jin010")) }
  function setKnown(known) { card(0).dataModel.known = known }
  ChooseGeneralModel {
    id: model
    choiceNum: 2
    hegemony: true
    convertDisabled: true
    prompt: "选择主将与副将　本局禁用势力：汉/蜀（禁用野心家专属武将）"
    onAccepted: scene.confirmed = true
  }
  function open(url, count, guests) {
    Ltk.roomScene = room;
    model.generals = Array.from({length: count}, (_, i) => "ziqiao_heg__jin0" + String(i + 1).padStart(2, "0"));
    model.extraData = { offers: model.generals.slice(), guests: guests.map(i => model.generals[i]) };
    if (initialDraft) {
      const extraData = JSON.parse(initialDraft);
      commandGot(null, "CustomDialog", { extraData, generals: extraData.offers.slice() });
    }
    model.initialize();
    const component = Qt.createComponent(url);
    if (component.status !== Component.Ready) throw new Error(component.errorString());
    room.showPopup(component, {dataModel: model});
  }
}
"""
HOST = HOST.replace("__SHOW_POPUP__", runtime_function("Pages/RoomBase.qml", "showPopup"))
HOST = HOST.replace("__UPDATE_MINI_GAME__", runtime_function("Pages/RoomBase.qml", "updateMiniGame"))

CARD_FACTORY = """
  readonly property var roomModel: roomScene?.Window.window
  function getCardData(id) {
    const name = ["ziqiao__slash", "ziqiao__jink", "ziqiao__peach", "ziqiao__duel"][id % 4];
    return { cid: id, name, pic_name: name, extension: "ziqiao_hanjin", number: id % 13 + 1,
      suit: id % 2 ? "heart" : "spade", color: id % 2 ? "red" : "black", type: 1, subtype: "", mark: [] };
  }
""" + runtime_function("LtkLuaUtil.qml", "createCardModel")


def check_hover(scene, card):
    tip = next(item for item in walk(scene.contentItem()) if item.objectName() == "ziqiaoSelectionGeneralTooltip")
    point = center_point(card)
    QTest.mouseMove(scene, point)
    QTest.qWait(80)
    assert not tip.isVisible()
    QTest.qWait(310)
    assert tip.isVisible()
    assert 0 <= tip.y() <= scene.height() - tip.height()
    assert 0 <= tip.x() <= scene.width() - tip.width()
    assert not tip.contains(tip.mapFromScene(QPointF(point)))
    body = visible_of_type(tip, "Text")[0]
    text = body.property("text")
    assert "wei／jin" in text and "ziqiao_heg__jin001" in text and "技能原文&lt;孤军&gt;" in text, text
    assert body.height() > tip.height()
    QTest.wheelEvent(scene, point, QPoint(0, -120))
    QTest.qWait(40)
    assert body.y() < 0
    scene.replaceFirst()
    QTest.qWait(390)
    assert tip.isVisible() and body.y() == 0 and "ziqiao_heg__jin010" in body.property("text")
    assert "技能原文" not in body.property("text")
    scene.setKnown(False)
    assert not tip.isVisible()
    scene.setKnown(True)
    QTest.mouseMove(scene, QPoint(4, 4))
    QTest.qWait(350)
    assert not tip.isVisible()
    return tip


def check(engine, name, count, height, guests):
    engine.loadData(HOST.encode())
    scene = engine.rootObjects()[-1]
    engine.rootContext().setContextProperty("ClientInstance", scene)
    if name == "ZiqiaoChooseGeneralBox.qml" and count == 9:
        scene.setWidth(860)  # Insufficient room for the tooltip outside the box.
    scene.setHeight(height)
    QTest.qWait(35)
    scene.open((ROOT / "pkg/ziqiao_mode/qml" / name).as_uri(), count, guests)
    QTest.qWait(100)
    box = scene.property("box")
    first, last = scene.card(0), scene.card(count - 1)
    last_row_y = last.y()

    def check_bounds():
        top = box.mapToScene(QPointF(0, 0)).y()
        bottom = box.mapToScene(QPointF(0, box.height())).y()
        assert 0 <= top < bottom <= scene.height(), (name, count, scene.height(), top, bottom)

    check_bounds()
    rows = {}
    for index in range(count):
        card = scene.card(index)
        rows.setdefault(card.y(), []).append(card)
    row_sizes = [len(row) for row in rows.values()]
    assert row_sizes == {8: [8], 9: [5, 4], 10: [5, 5], 12: [6, 6]}[count], row_sizes
    for row in rows.values():
        assert all(left.x() + left.width() <= right.x() for left, right in zip(row, row[1:]))
    if count > 8 and not guests:
        assert 0 < last.y() - first.y() - first.height() <= 12
        if height == 669:
            assert box.scale() == 1
            scene.setHeight(540)
            QTest.qWait(50)
            check_bounds()

    buttons = visible_of_type(box, "MetroButton")
    redraw = [b for b in buttons if b.property("text") == "重抽"]
    ok = next(b for b in buttons if b.property("text") == "OK")
    assert len(redraw) == len(guests)
    for index, button in zip(guests, redraw):
        card = scene.card(index)
        assert card.y() + card.height() < button.y()
        if card.y() < last_row_y:
            assert button.y() + button.height() < last_row_y
    offer_bottom = max([last_row_y + last.height()] + [b.y() + b.height() for b in redraw])
    tip = check_hover(scene, first) if count == 9 and not guests else None
    QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(first))
    QTest.qWait(80)
    if tip:
        QTest.mouseMove(scene, center_point(last))
        QTest.qWait(390)
        assert tip.isVisible() and tip.property("general") == "ziqiao_heg__jin009"
        point = center_point(last)
        QTest.mousePress(scene, Qt.LeftButton, Qt.NoModifier, point)
        assert not tip.isVisible()
        # The native tap keeps the grab until the pointer leaves the card.
        for distance in (20, 50, 65, 80):
            QTest.mouseMove(scene, point + QPoint(distance, 0), 20)
        QTest.qWait(350)
        assert last.property("dragging") and not tip.isVisible()
        destination = center_point(first) + QPoint(round((first.width() + 10) * box.scale()), 0)
        QTest.mouseMove(scene, destination, 20)
        QTest.mouseRelease(scene, Qt.LeftButton, Qt.NoModifier, destination)
    else:
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(last))
    QTest.qWait(80)
    assert offer_bottom < first.y() == last.y()
    if tip:
        QTest.mouseMove(scene, center_point(first))
        QTest.qWait(390)
        assert tip.isVisible() and tip.property("general") == "ziqiao_heg__jin010"
    ok_y = ok.mapToItem(box, QPointF()).y()
    assert first.y() + first.height() < ok_y <= box.height() - ok.height()
    if redraw:
        for button in redraw:
            assert first.y() + first.height() < button.y()
            assert button.y() + button.height() < ok_y
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(redraw[0]))
        slot = guests[0] + 1
        assert scene.property("request") == f"updatemini,redraw,{slot},ziqiao_heg__jin{slot:03d}"
    else:
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(ok))
        assert scene.property("confirmed")
    print(f"PASS {name} rows={row_sizes} guests={guests} height={box.height()} scale={box.scale():.3f}")
    scene.close()


def draft_scene(engine, data, width, *, settle=True):
    engine.loadData(HOST.encode())
    scene = engine.rootObjects()[-1]
    engine.rootContext().setContextProperty("ClientInstance", scene)
    scene.setWidth(width)
    scene.setHeight(540)
    QTest.qWait(35)
    scene.setProperty("initialDraft", json.dumps(data))
    scene.open((ROOT / "pkg/ziqiao_mode/qml/GuestRedrawBox.qml").as_uri(), len(data["offers"]), [])
    if settle:
        QTest.qWait(90)
    return scene, scene.property("box")


def check_landlord(engine):
    names = [f"ziqiao_heg__jin{i:03}" for i in range(1, 10)]
    data = {"offers": names, "guests": [], "freeAssign": False, "locked": True,
            "skillChoices": {names[0]: ["激昂", "鹰扬"], names[3]: ["英姿"]}}
    scene, box = draft_scene(engine, data, 800)

    def named(key):
        return next(item for item in walk(box) if item.objectName() == key and item.isVisible())

    def click(item):
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(item))
        QTest.qWait(50)

    slot = named("ziqiaoExtraSkillSlot")
    ok = next(b for b in visible_of_type(box, "MetroButton") if b.property("text") == "OK")

    def drag(card):
        point = center_point(card)
        QTest.mousePress(scene, Qt.LeftButton, Qt.NoModifier, point)
        for distance in (20, 50, 65, 80):
            QTest.mouseMove(scene, point + QPoint(distance, 0), 20)
        assert card.property("dragging")
        QTest.mouseMove(scene, center_point(slot), 20)
        QTest.mouseRelease(scene, Qt.LeftButton, Qt.NoModifier, center_point(slot))
        QTest.qWait(80)

    drag(scene.card(2))
    assert box.property("extraIndex") == -1 and scene.selection() == ""
    drag(scene.card(0))
    assert center_point(scene.card(0)) == center_point(slot)
    assert named("ziqiaoExtraSkill-激昂").property("checked") and not ok.property("enabled")
    click(scene.card(1))
    click(scene.card(2))
    assert scene.selection() == ",".join(names[1:3]) and ok.property("enabled")
    assert center_point(slot).x() - center_point(scene.card(2)).x() > 115
    click(scene.card(3))
    assert named("ziqiaoExtraSkill-英姿").property("checked")
    click(scene.card(3))
    assert box.property("extraIndex") == -1 and ok.property("enabled")
    click(scene.card(0))
    click(named("ziqiaoExtraSkill-鹰扬"))
    assert named("ziqiaoExtraSkill-鹰扬").property("checked")
    assert not named("ziqiaoExtraSkill-激昂").property("checked")
    click(ok)
    assert json.loads(scene.property("reply")) == {
        "generals": names[1:3], "extraSkill": {"general": names[0], "skill": "鹰扬"}}
    assert not scene.property("confirmed")
    scene.close()
    scene, box = draft_scene(engine, data, 800)
    click(scene.card(1))
    click(scene.card(2))
    click(scene.card(0))
    scene.replaceFirst()
    assert box.property("extraIndex") == -1
    click(next(b for b in visible_of_type(box, "MetroButton") if b.property("text") == "OK"))
    assert scene.property("confirmed") and not scene.property("reply")
    scene.close()


def check_farmer(engine):
    names = ["ziqiao_heg__jin002", "ziqiao_heg__jin003"]
    troop = "ziqiao_heg__jin001"  # Fixture with a long skill description.
    data = {"offers": names, "guests": [], "freeAssign": False, "locked": True, "farmerRetinue": troop}
    scene, box = draft_scene(engine, data, 800)
    card = next(item for item in walk(box) if item.objectName() == "ziqiaoFarmerRetinue")
    detail = next(b for b in visible_of_type(box, "MetroButton") if b.property("text") == "查看技能")
    ok = next(b for b in visible_of_type(box, "MetroButton") if b.property("text") == "OK")

    def click(item):
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(item))
        QTest.qWait(50)

    click(detail)
    assert scene.property("previewList") == troop
    point = center_point(card)
    QTest.mouseMove(scene, point)
    QTest.qWait(420)
    tip = next(item for item in walk(scene.contentItem()) if item.objectName() == "ziqiaoSelectionGeneralTooltip")
    assert tip.isVisible() and tip.property("general") == troop
    assert "技能原文" in visible_of_type(tip, "Text")[0].property("text")
    assert not tip.contains(tip.mapFromScene(QPointF(point)))
    click(card)
    # The native dialog itself can be dragged. The retinue must stay in its slot.
    offset = point - center_point(box)
    QTest.mousePress(scene, Qt.LeftButton, Qt.NoModifier, point)
    QTest.mouseMove(scene, point - QPoint(90, 0), 40)
    QTest.mouseRelease(scene, Qt.LeftButton, Qt.NoModifier, point - QPoint(90, 0))
    point = center_point(card)
    assert point - center_point(box) == offset
    assert not scene.selection(), scene.selection()
    assert not card.property("selected")
    click(scene.card(0))
    click(scene.card(1))
    assert scene.selection() == ",".join(names) and ok.property("enabled")
    assert point.x() - center_point(scene.card(1)).x() >= 85
    assert point.y() == center_point(scene.card(1)).y()
    click(detail)
    assert scene.property("previewList") == ",".join(names + [troop])
    click(ok)
    assert scene.property("confirmed") and not scene.property("reply")
    scene.close()
    print("PASS farmer fixed retinue, tooltip, skill details and normal pair reply")


def check_faction_badges(engine):
    hermits = [f"ziqiao_heg__ys{i:03}" for i in range(1, 7)]
    faces = {
        "ziqiao_heg__qun174": ["qun", "han", "wei"],
        "ziqiao_heg__jinhan092": ["jin", "han", "shu"],
        "ziqiao_heg__shuqun038": ["shu", "qun"],
        "ziqiao_heg__qun001": ["qun", "wei", "shu", "wu", "han"],
    }
    draft = {"removed": {}, "actions": ["ys006"], "factions": faces}
    data = {"offers": hermits + list(faces), "guests": [], "yinshi": draft}
    scene, box = draft_scene(engine, data, 960, settle=False)

    def check_labels():
        for index, name in enumerate(data["offers"]):
            actual = scene.badgeList(index)
            expected = "/".join(faces.get(name, []))
            assert actual == expected, (name, expected, actual)

    check_labels()
    QTest.qWait(90)
    check_labels()
    button = next(x for x in walk(box) if x.objectName() == "ziqiaoYinshiSlot-5")
    QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(button))
    assert scene.property("request") == "updatemini,yinshi,ys006"
    draft.update(renwo=True, actions=[], removed={hermits[-1]: True})
    scene.refreshDraft(json.dumps(data))
    check_labels()
    # Qt 6.10 下旧的 150 ms 定时器会重建绑定，首屏正常也可能重新露出原生图。
    QTest.qWait(200)
    check_labels()
    for code, factions in (("hanjin058", ["han", "jin", "shu", "qun"]),
                           ("qun002", ["qun"]), ("shuqun038", ["shu", "qun"])):
        name = "ziqiao_heg__" + code
        data["offers"][6] = name
        faces[name] = factions
        scene.refreshDraft(json.dumps(data))
        check_labels()
    scene.close()
    print("PASS GuestRedrawBox.qml rendered faction icons before and after Renwo")


def check_yinshi(engine):
    # Use the runtime model, card gestures and buttons. Lua pairing is tested in yinshi_selection.
    names = [f"ziqiao_heg__ys{i:03}" for i in range(1, 7)] + [f"ziqiao_heg__jin{i:03}" for i in range(1, 5)]
    first, hu, li, gao, guan, ji, a, b, c, d = names
    faces = ["wei", "wu", "qun", "han", "jin"]
    data = {"offers": names, "guests": [], "freeAssign": False, "yinshi": {
        "removed": {}, "seat": 4, "actions": ["ys001", "ys002", "ys003", "ys004", "ys006"],
        "exchange": {a: ["wei", "shu"], b: ["shu"], c: ["jin"]}, "factions": {a: faces}}}
    draft = data["yinshi"]
    scene, box = draft_scene(engine, data, 960)

    def named(key):
        item = next((item for item in walk(box) if item.objectName() == key and item.isVisible()), None)
        assert item, (key, [b.property("text") for b in visible_of_type(box, "MetroButton")])
        return item

    def click(item, *, touch=False):
        if isinstance(item, str):
            item = named("ziqiaoYinshiAction-" + item)
        elif isinstance(item, int):
            item = named(f"ziqiaoYinshiSlot-{item}")
        assert item.property("enabled") and item.isVisible() and item.opacity() > 0, item.objectName()
        scene.setProperty("request", "")
        point = center_point(item)
        if touch:
            device = QTest.createTouchDevice()
            QTest.touchEvent(scene, device).press(0, point, scene).commit()
            QTest.touchEvent(scene, device).release(0, point, scene).commit()
        else:
            QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, point)
        QTest.qWait(50)

    def sent(suffix):
        assert scene.property("request") == "updatemini," + suffix, scene.property("request")
        assert box.property("waitingForRedraw")

    def check_bounds():
        start = box.mapToScene(QPointF())
        end = box.mapToScene(QPointF(box.width(), box.height()))
        assert 0 <= start.y() < end.y() <= scene.height(), (start, end, box.height(), box.scale())
        assert 0 <= start.x() < end.x() <= scene.width(), (start, end, box.width(), box.scale())
        assert named("ziqiaoSelectionSlots").isVisible()
        labels = {b.property("text") for b in visible_of_type(box, "MetroButton")}
        assert "OK" in labels and "查看技能" in labels
        assert not labels.intersection({"发动任我", "拒绝发动"})
        for index, name in enumerate(data["offers"]):
            removed = draft.get("removed", {}).get(name)
            fired = removed is True and name in (first, hu, li, gao, ji)
            card = scene.card(index)
            mark = next(x for x in walk(box) if x.objectName() == f"ziqiaoYinshiWatermark-{index}")
            assert mark.isVisible() == fired
            if mark.isVisible():
                label = "已发动"
                assert mark.property("text") == label and mark.property("lineCount") == len(label)
                assert mark.property("styleColor").name() == "#00ac49"
                assert (center_point(mark) - center_point(card)).manhattanLength() <= 2
                assert mark.height() <= card.height() and mark.opacity() > 0.8
        for item in walk(box):
            if not item.isVisible() or not item.objectName().startswith("ziqiaoYinshiSlot-"):
                continue
            card = scene.card(int(item.objectName().split("-")[-1]))
            pos = item.mapToItem(card, QPointF(item.width() / 2, item.height() / 2))
            assert item.width() == item.height() == 56
            assert abs(pos.x() - card.width() / 2) < 1 and 0.65 < pos.y() / card.height() < 0.8
            assert pos.y() + item.height() / 2 <= card.height()
        for item in visible_of_type(box, "MetroButton"):
            pos = item.mapToItem(box, QPointF())
            assert 0 <= pos.x() <= box.width() - item.width() + 1, item.property("text")
            assert 0 <= pos.y() <= box.height() - item.height() + 1, item.property("text")
        hand = visible_of_type(box, "CardItem")
        assert [card.property("modelData") for card in hand] == (draft.get("opening", {}).get("hand") or [])
        last = 0
        for card in hand:
            at = card.mapToItem(box, QPointF())
            assert last <= at.x() < at.x() + card.width() <= box.width()
            assert at.y() + card.height() < box.height()
            assert scene.ready(card) and card.property("selectable") and not card.isEnabled()
            last = at.x() + card.width()

    def refresh(**kw):
        draft.update(kw)
        scene.refreshDraft(json.dumps(data))
        QTest.qWait(100)
        check_bounds()

    check_bounds()
    assert box.property("choosing") and scene.card(6).property("draggable")
    assert scene.badgeList(4) == "" and scene.badgeList(6) == "/".join(faces)
    QTest.mouseMove(scene, center_point(scene.card(6)))
    QTest.qWait(430)
    tip = next(i for i in walk(scene.contentItem()) if i.objectName() == "ziqiaoSelectionGeneralTooltip")
    assert "／".join(faces) in visible_of_type(tip, "Text")[0].property("text")
    QTest.mouseMove(scene, QPoint(4, 4))
    click(5)
    sent("yinshi,ys006")
    refresh(renwo=True, actions=["ys001", "ys002", "ys003", "ys004"], removed={ji: True})
    assert scene.card(5).property("consumed") and not scene.card(5).property("selectable")
    assert named("ziqiaoYinshiStatus-4").property("text") == "仅副将"
    click(scene.card(9))
    assert scene.selection() == d
    click(1)
    assert box.property("exchanging")
    click(scene.card(6))
    assert scene.card(6).property("chosenInBox")
    assert not scene.card(7).property("selectable")
    assert not scene.card(9).property("selectable")
    click(scene.card(6))
    assert not scene.card(6).property("chosenInBox") and scene.card(7).property("selectable")
    click("cancel")
    assert not box.property("exchanging") and not scene.property("request")
    assert scene.selection() == d
    click(scene.card(9))
    click(1)
    click(scene.card(6))
    refresh(rotated=True, seat=5, actions=["ys002", "ys003", "ys004"])
    assert box.property("exchanging") and scene.card(6).property("chosenInBox")
    assert any("你现在是 5 号位" in str(x.property("text")) for x in visible_of_type(box, "Text"))
    click(scene.card(8))
    click("ys002")
    sent(f"yinshi,ys002,{a},{c}")
    names[6], names[8] = "ziqiao_heg__jin008", "ziqiao_heg__jin009"
    refresh(removed={ji: True, hu: True}, actions=["ys003", "ys004"])
    assert not box.property("exchanging") and scene.card(6).property("generalName") == names[6]
    assert not named("ziqiaoYinshiSlot-0").property("enabled")
    click(2, touch=True)
    sent("yinshi,ys003")
    refresh(removed={ji: True, hu: True, li: True}, actions=["ys004", "keep", "luck"],
            opening={"hand": [16, 25, 36, 47], "luck": 1})
    first_card = visible_of_type(box, "CardItem")[0]
    for button in (Qt.LeftButton, Qt.RightButton):
        QTest.mouseClick(scene, button, Qt.NoModifier, center_point(first_card))
    assert not first_card.property("selected") and not scene.selection()
    click("luck")
    sent("yinshi,luck")
    refresh(opening={"hand": [17, 27, 37, 47], "luck": 0}, actions=["ys004"])
    click(3, touch=True)
    sent("yinshi,ys004")
    refresh(removed={ji: True, hu: True, li: True, gao: True}, actions=["keep", "qianshi"])
    assert named("ziqiaoYinshiAction-qianshi").property("text") == "发动〖谦示〗"
    click("qianshi")
    sent("yinshi,qianshi")
    refresh(actions=["stop", "qianshi"], opening={"hand": [19, 23, 31, 47], "running": True})
    assert named("ziqiaoYinshiAction-qianshi").property("text") == "继续〖谦示〗"
    assert not box.property("choosing")
    click("qianshi")
    sent("yinshi,qianshi")
    refresh(actions=["stop", "qianshi"],
            opening={"hand": [17, 27, 37, 47], "running": True})
    assert not box.property("choosing")
    click("stop", touch=True)
    sent("yinshi,stop")
    refresh(actions={}, opening={"hand": [17, 27, 37, 47]})
    click(scene.card(7))
    click(scene.card(4), touch=True)
    assert scene.selection() == f"{b},{guan}"
    refresh()
    assert scene.selection() == f"{b},{guan}"
    click(scene.card(7))
    assert scene.selection() == ""  # 仅副将不能随主将撤销而滑入主将位。
    click(scene.card(7))
    click(scene.card(4))
    click(next(x for x in visible_of_type(box, "MetroButton") if x.property("text") == "OK"))
    assert scene.property("confirmed")
    print("PASS GuestRedrawBox.qml 任我、护民、座次更新、纡料、手气卡、谦示和管宁副将")
    scene.close()

    # 九张候选，第二排第三张嵇康。先选双将，分别验证直接确认、重抽后发动。
    for activate in (True, False):
        names = [f"ziqiao_heg__jin{i:03}" for i in range(1, 9)]
        names.insert(7, ji)
        names[0], names[3], names[5] = "ziqiao_heg__wei003", "ziqiao_heg__wei001", "ziqiao_heg__wei005"
        draft = {"actions": ["ys006"], "removed": {}, "blocked": {names[0]: True, names[5]: True}}
        data = {"offers": names, "guests": [names[0], names[3], names[5]], "yinshi": draft, "freeAssign": False}
        scene, box = draft_scene(engine, data, 960)
        check_bounds()
        button = named("ziqiaoYinshiSlot-7")
        assert button.property("text") == "任我"
        assert button.contains(QPointF(28, 28)) and not button.contains(QPointF(1, 1))
        point = button.mapToScene(QPointF(2, 2)).toPoint()
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, point)
        assert scene.property("preview") == ji and not scene.property("request")
        for index in (0, 3, 5):
            redraw = named(f"ziqiaoGuestRedraw-{index}")
            card = scene.card(index)
            assert redraw.property("text") == "重抽" and redraw.property("enabled")
            assert card.y() + card.height() < redraw.y()
            if index < 5:
                assert redraw.y() + redraw.height() < scene.card(5).y()
            assert card.property("selectable") == (index == 3)
            assert card.property("draggable") == (index == 3)
        click(scene.card(0), touch=True)
        assert scene.property("preview") == names[0] and not scene.selection()
        scene.setProperty("preview", "")
        click(scene.card(1))
        click(scene.card(2))
        pair = ",".join(names[1:3])
        ok = next(x for x in visible_of_type(box, "MetroButton") if x.property("text") == "OK")
        assert scene.selection() == pair and ok.property("enabled") and button.isEnabled()
        if activate:
            click(named("ziqiaoGuestRedraw-0"))
            sent(f"redraw,1,{names[0]}")
            names[0] = "ziqiao_heg__jin009"
            data["guests"] = [names[3], names[5]]
            refresh(blocked={names[5]: True})
            assert scene.card(0).property("generalName") == names[0] and scene.selection() == pair
            click(7, touch=True)
            sent("yinshi,ys006")
            assert not scene.property("preview"), scene.property("preview")
            assert not button.isEnabled() and not ok.property("enabled"), (button.isEnabled(), ok.property("enabled"))
            data["guests"] = []
            refresh(actions=[], removed={ji: True}, renwo=True, blocked={})
            assert scene.selection() == pair and ok.property("enabled")
            assert not button.isVisible() and not scene.card(5).property("blocked")
            assert not any(x.property("text") == "重抽" for x in visible_of_type(box, "MetroButton"))
            click(named("ziqiaoYinshiWatermark-7"))
            assert not scene.property("request") and not scene.property("preview")
            click(scene.card(2))
            click(scene.card(1))
            assert scene.card(5).property("selectable") and scene.card(5).property("draggable")
            click(scene.card(5))
            click(scene.card(3))
            pair = f"{names[5]},{names[3]}"
        click(ok)
        assert scene.property("confirmed") and scene.selection() == pair and not scene.property("request")
        print("PASS GuestRedrawBox.qml 九候选" + ("重抽、发动任我、保留双将和解锁" if activate else "不发动直接确认双将"))
        scene.close()

    draft = {"seat": 4, "actions": ["ys001", "reforge"], "removed": {}}
    data = {"offers": [first, a, "ziqiao_heg__wei004"], "guests": [], "yinshi": draft}
    scene, box = draft_scene(engine, data, 640)
    click(0, touch=True)
    sent("yinshi,ys001")
    prompt = "#ZiqiaoChooseLockedKingdom:::蜀:seat#1"
    refresh(rotated=True, seat=1, prompt=prompt, actions=["reforge"], removed={first: True})
    assert scene.property("selectionPrompt") == prompt
    assert any("你现在是 1 号位" in str(x.property("text")) for x in visible_of_type(box, "Text"))
    click("reforge")
    sent("yinshi,reforge")
    data.update(offers=[first, b, c], pairing={b: [c], c: [b]}, yingqiPairs={b: {c: "active"}})
    refresh(actions=[])
    assert named("ziqiaoPairBonusBadge").property("caption") == "ziqiao_selection_can_yingqi"
    click(scene.card(1))
    click(scene.card(2))
    assert scene.selection() == f"{b},{c}"
    print("PASS GuestRedrawBox.qml 肇始换座、重铸、配将提示和重新选择")
    scene.close()

    # 小将池重铸后，未发动技能的隐士也可能留下不可选的空位。
    draft = {"removed": {hu: "reforge", li: "reforge"}, "actions": []}
    data = {"offers": [a, hu, li, b], "guests": [], "yinshi": draft}
    scene, box = draft_scene(engine, data, 640)
    check_bounds()
    assert not scene.card(1).property("selectable") and not scene.card(2).property("selectable")
    print("PASS GuestRedrawBox.qml 重铸空位不显示已发动")
    scene.close()

    # 禁魏，华佗依〖任我〗以魏客籍配曹爽。对照发动前后相同牌面的效忠提示。
    cao, hua = "ziqiao_heg__am_wei077", "ziqiao_heg__qun001"
    draft = {"renwo": False, "seat": 1, "actions": ["ys006"], "removed": {},
             "factions": {hua: ["qun", "wei", "shu", "wu", "han"]},
             "legalFactions": {hua: ["qun"]}}
    data = {"offers": [ji, cao, hua], "guests": [], "freeAssign": False, "yinshi": draft,
            "ascensions": {cao: True}, "loyaltyAscensions": {cao: ["wei"]},
            "pairing": {cao: [hua]}, "wild": {cao: True}}
    scene, box = draft_scene(engine, data, 960)
    click(scene.card(1))
    click(scene.card(2))
    assert scene.selection() == f"{cao},{hua}"
    badge = next(x for x in walk(scene.card(1)) if x.objectName() == "ziqiaoAscensionBadge")
    assert not badge.isVisible()
    click(0)
    sent("yinshi,ys006")
    refresh(renwo=True, actions=[], removed={ji: True}, legalFactions=draft["factions"])
    assert scene.selection() == f"{cao},{hua}"
    assert badge.isVisible() and "wei" in badge.property("caption"), badge.property("caption")
    print("PASS GuestRedrawBox.qml 曹爽配华佗选满后按〖任我〗合法客籍显示效忠提示")
    scene.close()

    # 只更新〖任我〗权限，五个牌位不变。通过原生同名替换弹窗切换两次。
    standard, loyalty, liao = "ziqiao_heg__jin003", "ziqiao_heg__jinwei003", "ziqiao_heg__wei004"
    names = [ji, standard, liao, "ziqiao_heg__shu001", "ziqiao_heg__shu002"]
    draft = {"removed": {}, "seat": 1, "actions": ["ys006"]}
    data = {"offers": names, "guests": [], "freeAssign": False, "allowConvert": True, "yinshi": draft}
    scene, box = draft_scene(engine, data, 960)
    check_bounds()
    click(0)
    sent("yinshi,ys006")
    scene.setSameNames(standard, loyalty)
    refresh(renwo=True, actions=[], removed={ji: True})
    convert = next(x for x in visible_of_type(box, "MetroButton") if x.property("text") == "替换武将")
    for expected in (loyalty, standard):
        click(convert)
        # 左侧的原牌也使用 CompactGeneralCardItem，右侧候选才带有 modelData。
        choices = [c for c in visible_of_type(scene.contentItem(), "CompactGeneralCardItem") if c.property("modelData")]
        assert [c.property("modelData") for c in choices] == [expected]
        click(choices[0])
        click(scene.card(1))
        assert scene.selection() == expected, scene.selection()
        click(scene.card(1))
    print("PASS GuestRedrawBox.qml 〖任我〗发动后同一牌位可切换效忠版司马昭和标准版")
    scene.close()

    # 带起始手牌重建选将框。未选中的客将重抽应保留双将，已选主将变化后管宁退回候选。
    guests = ["ziqiao_heg__qun012", "ziqiao_heg__han014"]
    names = [li, guan, *guests, a]
    draft = {"removed": {li: True}, "seat": 2, "actions": ["keep", "luck"],
             "opening": {"hand": [16, 25, 36, 47], "luck": 1}}
    data = {"offers": names, "guests": guests, "freeAssign": False, "yinshi": draft}
    scene, box = draft_scene(engine, data, 640)
    check_bounds()
    click(scene.card(2))
    click(scene.card(1))
    click(named("ziqiaoGuestRedraw-3"))
    sent(f"redraw,4,{guests[1]}")
    names[3] = b
    guests.pop()
    refresh()
    assert scene.selection() == f"{guests[0]},{guan}" and scene.card(3).property("generalName") == b
    click(named("ziqiaoGuestRedraw-2"))
    sent(f"redraw,3,{guests[0]}")
    names[2] = c
    guests.clear()
    refresh()
    assert scene.selection() == "" and scene.card(2).property("generalName") == c
    # 常见 3～5 张，另测空列表、空表和扩展增加手牌的场景。
    for hand in ([], {}, [2, 4, 7], [2, 4, 7, 13, 14], list(range(1, 11))):
        refresh(opening={"hand": hand, "luck": 1})
    click("keep")
    sent("yinshi,keep")
    refresh(actions=[], opening={"hand": [2, 4, 7, 13], "fixed": True})
    assert any("已保留" in str(x.property("text")) for x in visible_of_type(box, "Text"))
    assert not any(x.objectName().startswith("ziqiaoYinshiAction-") for x in visible_of_type(box, "MetroButton"))
    print("PASS GuestRedrawBox.qml 窄窗重开、原生手牌、重抽后保留与回退")
    scene.close()


def main():
    app = QGuiApplication([])
    # Use the bundled Chinese font even on offscreen platforms without system fonts.
    font_id = QFontDatabase.addApplicationFont(str(RUNTIME_ROOT / "fonts/FZLBGBK.ttf"))
    families = QFontDatabase.applicationFontFamilies(font_id)
    if families:
        font = app.font()
        font.setFamily(families[0])
        app.setFont(font)
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        write_fixture(work, card_factory=CARD_FACTORY)
        for module, part in (("LunarLtk/Models", "CardModel"), ("Fk/Components/GameCommon", "PokerCard")):
            with (work / "imports" / module / "qmldir").open("a", encoding="utf-8") as stream:
                stream.write(f"{part} 1.0 {part}.qml\n")
            shutil.copyfile(RUNTIME_ROOT / module / f"{part}.qml", work / "imports" / module / f"{part}.qml")
        # Use the runtime card's own HoverHandler, TapHandler and DragHandler.
        for path in ("LunarLtk/Components/GeneralCardItem.qml", "Fk/Components/Common/MetroButton.qml",
                     "LunarLtk/Components/CardItem.qml", "LunarLtk/Components/CompactGeneralCardItem.qml"):
            shutil.copyfile(RUNTIME_ROOT / path, work / "imports" / path)
        info = Path("LunarLtk/Pages/InfoPopups")
        folder = work / "imports" / info
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "qmldir").write_text("module LunarLtk.Pages.InfoPopups\nSameConvert 1.0 SameConvert.qml\n", encoding="utf-8")
        shutil.copyfile(RUNTIME_ROOT / info / "SameConvert.qml", folder / "SameConvert.qml")
        popups = Path("LunarLtk/Pages/Popups")
        folder = work / "imports" / popups
        for name in ("GraphicsBox.qml", "ChooseGeneralBox.qml"):
            shutil.copyfile(RUNTIME_ROOT / popups / name, folder / name)
        with (folder / "qmldir").open("a", encoding="utf-8") as stream:
            stream.write("ChooseGeneralBox 1.0 ChooseGeneralBox.qml\n")
        engine = QQmlApplicationEngine()
        engine.addImportPath(str(work / "imports"))
        warnings = []
        engine.warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
        check_faction_badges(engine)
        check_landlord(engine)
        check_farmer(engine)
        for name in ("ZiqiaoChooseGeneralBox.qml", "GuestRedrawBox.qml"):
            engine.loadData(HOST.encode())
            scene = engine.rootObjects()[-1]
            engine.rootContext().setContextProperty("ClientInstance", scene)
            scene.setHeight(540)
            scene.setProperty("selectionPrompt", "农民（二号位）　魏　额外兵种：西凉精骑\n请选择主副将（禁用野心家专属武将）")
            scene.open((ROOT / "pkg/ziqiao_mode/qml" / name).as_uri(), 2, [])
            QTest.qWait(100)
            assert scene.property("titleFits"), name
            scene.close()
        for count in (8, 9, 10, 12):
            check(engine, "ZiqiaoChooseGeneralBox.qml", count, 540, [])
            check(engine, "GuestRedrawBox.qml", count, 669 if count == 9 else 540, [])
            check(engine, "GuestRedrawBox.qml", count, 540, [0])
            if count > 8:
                check(engine, "GuestRedrawBox.qml", count, 540, [count - 1])
                check(engine, "GuestRedrawBox.qml", count, 540, [0, count - 1])
        check_yinshi(engine)
        assert not warnings, warnings
        engine.deleteLater()
        app.processEvents()


if __name__ == "__main__":
    main()
