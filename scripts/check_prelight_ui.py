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


def check(folder, core, room, dashboard):
    def put(name, text):
        path = folder / name
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_text(text, encoding="utf8")

    put("Fk/qmldir", "module Fk\nsingleton Lua 1.0 Lua.qml\nsingleton Cpp 1.0 Cpp.qml\n")
    put("Fk/Cpp.qml", "pragma Singleton\nimport QtQuick\nQtObject { property var self: ({id: 1}) }")
    put("Fk/Lua.qml", """pragma Singleton
import QtQuick
QtObject {
  property var client: ({getBanner: () => 1})
  function ev(query) {
    if (query === "#ClientInstance.draw_pile") return 1;
    return {label: "测试", dynamic: false};
  }
  property var selfPlayer: ({
    getCardIds: () => [],
    player_skills: ["trigger", "mixed", "active"].map(name => ({ name, visible: true })),
    _fake_skills: ["trigger", "mixed", "active"].map(name => ({ name, visible: true })),
    prelighted_skills: [{ name: "trigger" }]
  })
}""")
    put("ZiqiaoDashboardModel.qml", dashboard)
    put("LunarLtk/qmldir", "module LunarLtk\nimport LunarLtk.Models auto\nsingleton Ltk 1.0 Ltk.qml\n")
    models = ("RoomModel", "DashboardModel", "SkillModel", "CardModel", "PhotoModel", "OptionsModel")
    put("LunarLtk/Models/qmldir", "module LunarLtk.Models\n" +
        "".join(f"{model} 1.0 {model}.qml\n" for model in models))
    for model in ("RoomModel", "DashboardModel", "SkillModel"):
        path = f"LunarLtk/Models/{model}.qml"
        put(path, (core / path).read_text(encoding="utf8"))
    put("LunarLtk/Models/CardModel.qml", "import QtQuick\nQtObject { property int ticks: 0; function refreshData(){ ++ticks; } }")
    for model in ("PhotoModel", "OptionsModel", "Popups/AGModel"):
        put(f"LunarLtk/Models/{model}.qml", "import QtQuick\nQtObject {}")
    put("LunarLtk/Models/Popups/qmldir", "module LunarLtk.Models.Popups\nAGModel 1.0 AGModel.qml\n")
    put("LunarLtk/Ltk.qml", """pragma Singleton
import QtQuick
import LunarLtk
QtObject {
  property Component factory: Component { SkillModel {} }
  function createSkillModel(name) { return factory.createObject(null, { origName: name }) }
  function processPrompt(prompt) { return prompt; }
  function getSkill(name) { return {isEffectable: () => false, getTimes: () => 2}; }
}""")
    start = room.index("  function refreshPrelightButtons(")
    callback = room[start:room.index("  Column {", start)]
    put("TestRoom.qml", """import QtQuick
import LunarLtk
Item {
  property alias dataModel: model
  RoomModel { id: model }
}""")
    put("test.qml", """import QtQuick
import LunarLtk
TestRoom {
  id: room
  property string clicked: ""
  function activateSkill(name, selected, action) { if (selected && action === "click") clicked = name; }
  property CardModel handcard: CardModel {}
  function rebuild(observer) {
    const d = dataModel.dashboard;
    dataModel.changeSelf();
    const entries = [["trigger", false, !observer, !observer],
                     ["mixed", true, !observer, false], ["active", !observer, false, false]];
    refreshPrelightButtons(null, entries);
    refreshPrelightButtons(null, entries);
    d.handcards = [handcard];
    handcard.ticks = 0;
    dataModel.refreshData();
    if (handcard.ticks !== 1 || !d.skills[0].nullified || d.skills[0].times !== 2) return "refresh failed";
    clicked = "";
    d.skills[0].enabled = true;
    d.skills[0].selected = true;
    if (clicked !== "mixed" || d.skills[0].name !== "测试") return "wrong button";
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
    def source(name):
        path = "pkg/ziqiao_mode/qml/" + name
        if args.zip:
            with ZipFile(args.zip) as archive:
                return archive.read("ziqiao_hanjin/" + path).decode().replace("\r\n", "\n")
        return (ROOT / path).read_text(encoding="utf8")

    room = source("ZiqiaoRoom.qml")
    dashboard = source("ZiqiaoDashboardModel.qml")
    for core in qml_cores(args.runtime, args.core):
        with TemporaryDirectory() as tmp:
            check(Path(tmp), core, room, dashboard)
