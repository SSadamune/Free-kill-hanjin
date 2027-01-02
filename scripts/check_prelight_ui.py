"""Replay a seat change using the installed dashboard and the packaged room callback."""
import argparse
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from prepare_runtime import ROOT, RUNTIME, qml_cores

sys.path.append(str(ROOT / ".dev/qml-qa"))
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine


def check(folder, core, room):
    def put(name, text):
        path = folder / name
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_text(text, encoding="utf8")

    put("Fk/qmldir", "module Fk\nsingleton Lua 1.0 Lua.qml\n")
    put("Fk/Lua.qml", """pragma Singleton
import QtQuick
QtObject {
  property var selfPlayer: ({
    getCardIds: () => [],
    player_skills: ["trigger", "mixed", "active"].map(name => ({ name, visible: true })),
    _fake_skills: ["trigger", "mixed", "active"].map(name => ({ name, visible: true })),
    prelighted_skills: [{ name: "trigger" }]
  })
}""")
    put("LunarLtk/qmldir", """module LunarLtk
singleton Ltk 1.0 Ltk.qml
CardModel 1.0 CardModel.qml
SkillModel 1.0 SkillModel.qml
DashboardModel 1.0 DashboardModel.qml
""")
    put("LunarLtk/CardModel.qml", "import QtQuick\nQtObject {}")
    for model in ("DashboardModel.qml", "SkillModel.qml"):
        put("LunarLtk/" + model, (core / "LunarLtk/Models" / model).read_text(encoding="utf8"))
    put("LunarLtk/Ltk.qml", """pragma Singleton
import QtQuick
import LunarLtk
QtObject {
  property Component factory: Component { SkillModel {} }
  function createSkillModel(name) { return factory.createObject(null, { origName: name }) }
}""")
    callback = room[room.index("  function refreshPrelightButtons("):room.index("  function refreshSkillButtonLabels(")]
    put("test.qml", """import QtQuick
import LunarLtk
QtObject {
  property QtObject dataModel: QtObject { property DashboardModel dashboard: DashboardModel {} }
  function rebuild(observer) {
    const d = dataModel.dashboard;
    d.changeSelf();
    const entries = [["trigger", false, !observer, !observer],
                     ["mixed", true, !observer, false], ["active", !observer, false, false]];
    refreshPrelightButtons(null, entries);
    refreshPrelightButtons(null, entries);
    return d.skills.map(s => s.origName).join(",") + "|" +
      d.fakeSkills.map(s => [s.origName, s.prelighted, s.enabled].join("/")).join(",");
  }
""" + callback + "}")
    engine = QQmlApplicationEngine()
    errors = []
    engine.warnings.connect(lambda warnings: errors.extend(w.toString() for w in warnings))
    engine.addImportPath(str(folder))
    engine.load(QUrl.fromLocalFile(str(folder / "test.qml")))
    assert engine.rootObjects(), errors
    fixture = engine.rootObjects()[0]
    for observer in (False, True, False):
        result = fixture.rebuild(observer)
        expected = "mixed|" if observer else "mixed,active|trigger/true/true,mixed/false/true"
        assert result == expected, (result, expected)
    assert not errors, errors
    print("PASS: seat change, prelight, mixed skill, observer and repeated refresh", core)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--runtime", type=Path, default=RUNTIME)
    parser.add_argument("--core", type=Path)
    parser.add_argument("--zip", type=Path)
    args = parser.parse_args()
    app = QGuiApplication([])
    path = "pkg/ziqiao_mode/qml/ZiqiaoRoom.qml"
    if args.zip:
        with ZipFile(args.zip) as archive:
            room = archive.read("ziqiao_hanjin/" + path).decode().replace("\r\n", "\n")
    else:
        room = (ROOT / path).read_text(encoding="utf8")
    for core in qml_cores(args.runtime, args.core):
        with TemporaryDirectory() as tmp:
            check(Path(tmp), core, room)
