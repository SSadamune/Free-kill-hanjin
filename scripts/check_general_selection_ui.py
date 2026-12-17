"""Check opening pair selection at the two-row threshold and minimum room height."""
import shutil
import tempfile
from pathlib import Path

from check_free_assign_ui import (
    ROOT, RUNTIME_ROOT, QGuiApplication, QQmlApplicationEngine, QPointF, Qt, QTest,
    center_point, visible_of_type, write_fixture,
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
  property bool confirmed: false
  property string request
  function notifyServer(command, data) { request = data }
  function card(index) { return box.generalCardList.itemAt(index) }
  ChooseGeneralModel {
    id: model
    choiceNum: 2
    hegemony: true
    convertDisabled: true
    prompt: "选择主将与副将　本局禁用势力：汉/蜀（禁用野心家专属武将）"
    onAccepted: scene.confirmed = true
  }
  function open(url, count, guests) {
    Ltk.roomScene = contentItem;
    model.generals = Array.from({length: count}, (_, i) => "qiao_heg__jin0" + String(i + 1).padStart(2, "0"));
    model.extraData = { offers: model.generals.slice(), guests: guests.map(i => model.generals[i]) };
    model.initialize();
    box = Qt.createComponent(url).createObject(contentItem, {dataModel: model});
    // Room.qml dashboard height and RoomBase.showPopup placement in v0.5.25.
    box.x = Math.round((width - box.width) / 2);
    box.y = Math.round((height - 233 + 20) * 0.67 - box.height / 2);
    box.shown();
  }
}
"""


def check(engine, name, count, height, guests):
    engine.loadData(HOST.encode())
    scene = engine.rootObjects()[-1]
    engine.rootContext().setContextProperty("ClientInstance", scene)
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
    for card in (first, last):
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(card))
        QTest.qWait(80)
    assert offer_bottom < first.y() == last.y()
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
