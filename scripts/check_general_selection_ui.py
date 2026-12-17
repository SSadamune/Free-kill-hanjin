"""Check opening pair selection, card hover and layout in short rooms."""
import shutil
import tempfile
from pathlib import Path

from check_free_assign_ui import (
    ROOT, RUNTIME_ROOT, QGuiApplication, QQmlApplicationEngine, QPoint, QPointF, Qt, QTest,
    center_point, visible_of_type, walk, write_fixture,
)

HOST = """
import QtQuick
import LunarLtk
import LunarLtk.Models.Popups

Window {
  id: scene
  width: 1200
  visible: true
  property Item box
  Item {
    id: room
    anchors.fill: parent
    property var generalCardPresentation: ({appearanceFor: name => ({ factions: ["wei", "jin"] })})
  }
  property bool confirmed: false
  property string request
  function notifyServer(command, data) { request = data }
  function card(index) { return box.generalCardList.itemAt(index) }
  function replaceFirst() { model.changeGeneral(0, Ltk.createGeneralCardModel("qiao_heg__jin010")) }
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
    model.generals = Array.from({length: count}, (_, i) => "qiao_heg__jin0" + String(i + 1).padStart(2, "0"));
    model.extraData = { offers: model.generals.slice(), guests: guests.map(i => model.generals[i]) };
    model.initialize();
    const component = Qt.createComponent(url);
    if (component.status !== Component.Ready) throw new Error(component.errorString());
    box = component.createObject(room, {dataModel: model});
    for (let i = 0; i < count; i++) card(i).goBackDuration = 0;
    // Room.qml dashboard height and RoomBase.showPopup placement in v0.5.25.
    box.x = Math.round((width - box.width) / 2);
    box.y = Math.round((height - 233 + 20) * 0.67 - box.height / 2);
    box.shown();
  }
}
"""


def check_hover(scene, card):
    tip = next(item for item in walk(scene.contentItem()) if item.objectName() == "qiaoSelectionGeneralTooltip")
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
    assert "wei／jin" in text and "qiao_heg__jin001" in text and "技能原文&lt;孤军&gt;" in text, text
    assert body.height() > tip.height()
    QTest.wheelEvent(scene, point, QPoint(0, -120))
    QTest.qWait(40)
    assert body.y() < 0
    scene.replaceFirst()
    QTest.qWait(390)
    assert tip.isVisible() and body.y() == 0 and "qiao_heg__jin010" in body.property("text")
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
    if name == "QiaoChooseGeneralBox.qml" and count == 9:
        scene.setWidth(860)  # Insufficient room for the tooltip outside the box.
    scene.setHeight(height)
    scene.open((ROOT / "pkg/qiao_mode/qml" / name).as_uri(), count, guests)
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
    assert row_sizes == {8: [8], 9: [5, 4], 10: [5, 5]}[count], row_sizes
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
        assert tip.isVisible() and tip.property("general") == "qiao_heg__jin009"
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
        assert tip.isVisible() and tip.property("general") == "qiao_heg__jin010"
    ok_y = ok.mapToItem(box, QPointF()).y()
    assert first.y() + first.height() < ok_y <= box.height() - ok.height()
    if redraw:
        for button in redraw:
            assert first.y() + first.height() < button.y()
            assert button.y() + button.height() < ok_y
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(redraw[0]))
        slot = guests[0] + 1
        assert scene.property("request") == f"updatemini,redraw,{slot},qiao_heg__jin{slot:03d}"
    else:
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(ok))
        assert scene.property("confirmed")
    print(f"PASS {name} rows={row_sizes} guests={guests} height={box.height()} scale={box.scale():.3f}")
    scene.close()


def main():
    app = QGuiApplication([])
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        write_fixture(work)
        # Use the runtime card's own HoverHandler, TapHandler and DragHandler.
        for path in ("LunarLtk/Components/GeneralCardItem.qml", "Fk/Components/Common/MetroButton.qml"):
            shutil.copyfile(RUNTIME_ROOT / path, work / "imports" / path)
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
        for count in (8, 9, 10):
            check(engine, "QiaoChooseGeneralBox.qml", count, 540, [])
            check(engine, "GuestRedrawBox.qml", count, 669 if count == 9 else 540, [])
            check(engine, "GuestRedrawBox.qml", count, 540, [0])
            if count > 8:
                check(engine, "GuestRedrawBox.qml", count, 540, [count - 1])
                check(engine, "GuestRedrawBox.qml", count, 540, [0, count - 1])
        assert not warnings, warnings
        engine.deleteLater()
        app.processEvents()


if __name__ == "__main__":
    main()
