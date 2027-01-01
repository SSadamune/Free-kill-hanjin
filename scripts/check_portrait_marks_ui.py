"""Reproduce a queued portrait update outliving its player on spectator exit.

Run with PySide6 and the Windows dev runtime, optionally passing a local release
ZIP. The QML timer, label binding, LuaUtil and Lua player lookup are real. The
room, photo model and Qt/Lua value conversions are reduced to this scenario.
"""
import ctypes as c
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from prepare_runtime import qml_core

ROOT = Path(__file__).resolve().parents[1]
RUNTIME = ROOT / ".dev/runtime/FreeKill-release"
CORE = qml_core()
sys.path.insert(0, str(ROOT / ".dev/qml-qa"))
os.environ["QT_QPA_PLATFORM"] = "offscreen"
from PySide6.QtCore import QObject, QUrl, Slot
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest


def section(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i)]


with os.add_dll_directory(str(RUNTIME)):
    lua = c.CDLL(str(RUNTIME / "lua54.dll"))
lua.luaL_newstate.restype = c.c_void_p
lua.luaL_loadstring.argtypes = [c.c_void_p, c.c_char_p]
lua.lua_pcallk.argtypes = [c.c_void_p, c.c_int, c.c_int, c.c_int, c.c_ssize_t, c.c_void_p]
lua.lua_tolstring.argtypes = [c.c_void_p, c.c_int, c.c_void_p]
lua.lua_tolstring.restype = c.c_char_p
lua.lua_type.argtypes = [c.c_void_p, c.c_int]
lua.lua_geti.argtypes = [c.c_void_p, c.c_int, c.c_longlong]
lua.lua_settop.argtypes = [c.c_void_p, c.c_int]
lua.luaL_openlibs.argtypes = lua.lua_close.argtypes = [c.c_void_p]
lua.luaL_openlibs.restype = lua.lua_close.restype = lua.lua_settop.restype = None


class Bridge(QObject):
    def __init__(self):
        super().__init__()
        self.errors = []
        self.state = lua.luaL_newstate()
        if not self.state:
            raise MemoryError("Cannot create Lua state")
        lua.luaL_openlibs(self.state)
        util = (CORE / "lua/core/util.lua").read_text(encoding="utf8")
        find = section(util, "function table.find(", "\nend") + "\nend"
        self.evalLuaExp(f'''
          class = dofile("{CORE.as_posix()}/lua/lib/middleclass.lua")
          {find}
          ClientInstance = dofile("{CORE.as_posix()}/lua/core/roombase.lua"):new()
          player = dofile("{CORE.as_posix()}/lua/core/player.lua"):new()
          player.id = -8
          player:setMark("@@test", 2)
          ClientInstance.players = {{ player }}
        ''')
        assert not self.errors, self.errors

    @Slot(str, result=str)
    def translate(self, key):
        return key

    @Slot(str, result="QVariant")
    def evalLuaExp(self, code):
        state = self.state
        lua.lua_settop(state, 0)
        if lua.luaL_loadstring(state, code.encode()) or lua.lua_pcallk(state, 0, 1, 0, 0, None):
            self.errors.append(lua.lua_tolstring(state, -1, None).decode())
            return None
        # Only the proxy method descriptor and numeric counts cross this bridge.
        if lua.lua_type(state, -1) == 5:  # LUA_TTABLE
            lua.lua_geti(state, -1, 1)
            return [lua.lua_tolstring(state, -1, None).decode(), None]
        value = lua.lua_tolstring(state, -1, None)
        return int(value) if value else None


def run(source):
    source = source.replace("\r\n", "\n")
    schedule = section(source, "  property var pendingStatusSeats", "  function skipActivePrompt")
    states = section(source, "      states: {\n        room.skillStatusRevision;", "\n      Binding {")
    qml = '''import QtQuick
import Fk
Item {
  id: room
  property int skillStatusRevision: 0
  property var photoModel: ({count: 1, get: () => ({modelData:{photoItem: photo}})})
  function refresh() { room.requestSkillStatusRefresh(photo.playerid, true) }
  function labels() { return panel.result.map(e => e.id).join(",") }
  ''' + schedule + '''
  Item {
    id: photo
    property int playerid: -8
    property bool dead: false
    property QtObject dataModel: QtObject {
      property var luaPlayer: Lua.createProxy("ClientInstance:getPlayerById(-8)")
      property var marks: [{origName:"@seat"}, {origName:"@@test"}, {origName:"@text"}]
    }
    Item {
      id: panel
      objectName: "ziqiaoPortraitStatusLabels"
      property int nativeMarkRevision: 0
      property var managedStates: []
      readonly property var result: ''' + states.split("states: ", 1)[1] + '''
    }
  }
}'''
    bridge = Bridge()
    warnings = []
    try:
        with TemporaryDirectory() as tmp:
            check_room(Path(tmp), qml, bridge, warnings)
    finally:
        lua.lua_close(bridge.state)


def check_room(folder, qml, bridge, warnings):
    fk = folder / "Fk"
    fk.mkdir()
    (fk / "qmldir").write_text("module Fk\nsingleton Lua 1.0 LuaUtil.qml\n")
    (fk / "LuaUtil.qml").write_bytes((CORE / "Fk/Base/LuaUtil.qml").read_bytes())
    engine = QQmlEngine()
    engine.warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    engine.rootContext().setContextProperty("Backend", bridge)
    engine.addImportPath(str(folder))
    component = QQmlComponent(engine)
    component.setData(qml.encode(), QUrl())
    room = component.create()
    assert room, component.errorString()
    assert room.labels() == "@@test,@@test,@text", (room.labels(), warnings, bridge.errors)
    # The proxy is still present in the photo while the live player is gone.
    room.refresh()
    bridge.evalLuaExp("ClientInstance.players = {}")
    QTest.qWait(120)
    assert not bridge.errors and not warnings, (bridge.errors, warnings)
    assert room.labels() == "", room.labels()
    bridge.evalLuaExp('player:setMark("@@test", 3); ClientInstance.players = { player }')
    room.refresh()
    QTest.qWait(120)
    assert room.labels() == "@@test,@@test,@@test,@text", room.labels()
    assert not bridge.errors and not warnings, (bridge.errors, warnings)
    bridge.evalLuaExp('player:setMark("@@test", true)')
    room.refresh()
    QTest.qWait(120)
    assert room.labels() == "@@test,@text", room.labels()
    assert not bridge.errors and not warnings, (bridge.errors, warnings)
    print("PASS: stacked marks, delayed refresh after exit, re-entry, nonnumeric mark")


if __name__ == "__main__":
    app = QGuiApplication([])
    path = "pkg/ziqiao_mode/qml/ZiqiaoRoom.qml"
    if len(sys.argv) > 1:
        with ZipFile(sys.argv[1]) as archive:
            run(archive.read("ziqiao_hanjin/" + path).decode())
    else:
        run((ROOT / path).read_text(encoding="utf8"))
