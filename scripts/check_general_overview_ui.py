"""Run the same catalog interactions on native FreeKill overview and detail pages.

Pass --runtime pointing at a 0.5.28 installation. Its built-in pages and any
installed freekill-core pages are tested in separate QML engines. Lua, game
records, audio availability and unrelated widgets use fixture data.
"""
import argparse
from pathlib import Path
import re
import tempfile
from zipfile import ZipFile

from prepare_runtime import qml_cores

from check_free_assign_ui import (
    FIXTURE_PARTS, ROOT, RUNTIME_ROOT, QGuiApplication, QQmlApplicationEngine,
    Qt, QTest, QUrl, center_point, walk, write_fixture,
)


def prepare(folder, runtime, core, archive):
    parts = FIXTURE_PARTS.copy()
    pages = "LunarLtk/Pages/"
    for page in ("GeneralsOverview", "GeneralDetailPage"):
        path = pages + page + ".qml"
        parts[path] = (core / path).read_text(encoding="utf8")
    parts[pages + "GeneralSkinOverview.qml"] = "import QtQuick\nItem { property string general }"
    parts["LunarLtk/Components/CompactGeneralCardItem.qml"] = parts["LunarLtk/Components/GeneralCardItem.qml"]
    widgets = {
        "PageBase": None, "MButton": None,
        "ButtonContent": "Button { property bool plainButton }",
        "SceneCanvas": "Item {}",
        "CommonScrollBar": "ScrollBar {}",
        "UiIcon": "Item { property string name; property int size; property color iconColor; implicitWidth: size; implicitHeight: size }",
        "MIconButton": "Button { property string iconName; property int iconSize; property bool small }",
        "MTag": "Item { property string tone; property string iconName; property string text }",
        "MTextField": "TextField { property bool small; property bool clearable; property bool searchable; signal searchTriggered(); signal cleared() }",
        "RightDrawer": "Popup { property int drawerWidth; property string title; property bool hasFooter }",
    }
    for name, stub in widgets.items():
        path = "Fk/Widgets/" + name + ".qml"
        if not stub and not (core / path).is_file():
            continue
        parts["Fk/Widgets/qmldir"] += f"{name} 1.0 {name}.qml\n"
        parts[path] = ("import QtQuick\nimport QtQuick.Controls\n" + stub if stub
                       else (core / path).read_text(encoding="utf8"))

    def add(path, code):
        parts[path] = parts[path].replace("QtObject {", "QtObject {\n" + code + "\n", 1)

    config = "Fk/Base/Config.qml"
    colors = set(re.findall(r"Config\.(\w+Color)", "\n".join(parts.values())))
    add(config, "\n".join(f'property color {c}: "#294766"' for c in sorted(colors)
                          if f"color {c}:" not in parts[config]) + """
  property int themeIndex: 0
  property string fontBody: "Arial"
  property string fontMono: fontBody
  property var generalUpdates: []
  property var unreadGenerals: ({})
  property bool hasGeneralUpdates: false
  property var serverHiddenPacks: []
  property var curScheme: ({banPkg:{},normalPkg:{}})
  property bool usingCloudScheme: false
  property int currentDisableIdx: 0
  property int winWidth: 1200
  property int winHeight: 620
  property bool touchUi: false
""")
    skin = "Fk/Base/SkinBank.qml"
    parts[skin] = parts[skin].replace('name === "anjiang"', '["anjiang", "caocao", "other"].includes(name)')
    add(skin, """
  property bool withAudio: false
  function getAudioRealPath(name, ext, kind) { return kind === "death" && withAudio ? "audio" : "" }
""")
    lua = "Fk/Base/Lua.qml"
    parts[lua] = parts[lua].replace('extensions: { "ziqiao_hanjin": ["ziqiao_generals"] }',
        'extension_names: ["ziqiao_hanjin"], extensions: {ziqiao_hanjin: ["ziqiao_generals","ziqiao_bingqing","ziqiao_buchen"]}'
    ).replace("function tr(text) {", """function tr(text) {
    if (text === "ziqiao_heg_mode") return "汉晋国战";"""
    ).replace("function ev(code) {", """function ev(code) {
    if (code.includes(":getSkillNameList(")) return [];""")
    add(lua, 'function fn(code) { return () => code.includes("same_generals") ? [] : 77 }')
    ltk = "LunarLtk/Ltk.qml"
    parts[ltk] = parts[ltk].replace('return ["ziqiao_generals"]', 'return ["ziqiao_generals","ziqiao_bingqing","ziqiao_buchen"]')
    add(ltk, """
  function getSkillData(name) { return null }
  function getSkinNamesByGeneral(name) { return [] }
  function searchGenerals(pkg, term) { return ["ziqiao_heg__ys006", "ziqiao_heg__han055"] }
""")
    write_fixture(folder, runtime=runtime, parts=parts)
    if archive:
        with ZipFile(archive) as src:
            for name in src.namelist():
                if name.startswith("ziqiao_hanjin/pkg/ziqiao_mode/qml/"):
                    src.extract(name, folder)
        return folder / "ziqiao_hanjin/pkg/ziqiao_mode/qml"
    return ROOT / "pkg/ziqiao_mode/qml"


WINDOW = """
import QtQuick
import Fk
import LunarLtk
import "__CATALOG__" as Z
Window {
  id: win
  width: 1200; height: 620; visible: true
  property string renwoDescription: "技能"
  Component.onCompleted: Ltk.roomScene = win
  Z.ZiqiaoGeneralsOverview { id: o; anchors.fill: parent }
  function tile() { return o.standardGrid.itemAtIndex(0) }
  function art() { return tile().cardFrontSource.toString() }
  function toggle() { return o.guestToggle }
  function toolbarOK() {
    const row = Array.from(o.toolbarRow.children);
    const i = row.indexOf(o.guestToggle);
    return row[i - 1]?.text === "Filter" && row[i + 1]?.text === "Revert Selection"
        && ("variant" in o.guestToggle) === ("variant" in row[i - 1])
        && o.guestToggle.height === row[i - 1].height;
  }
  function ban(mode) { o.stat = mode }
  function openPage(tab, audio) {
    SkinBank.withAudio = audio;
    Config.darkMode = audio;
    o.detailTabs.currentIndex = tab;
  }
  function closePage() { o.generalDetailPopup.close() }
  function changeGeneral() { o.detailPage.general = "other" }
  function transcriptOK(audio) {
    const a = o.audioPage;
    const t = o.audioLayout.children.find(c => c.objectName === "ziqiaoGeneralTranscript");
    return t?.visible && t.text.includes("示例台词") && t.width >= a.width - 12
      && a.contentHeight > a.height && (!audio || t.y > 15)
      && !a.contentItem.children.some(c => c.visible && c.text === "该武将暂无配音台词");
  }
  function stats() {
    function text(item) {
      if (!item.visible) return "";
      return (item.text ?? "") + item.children.map(text).join("");
    }
    return text(o.statsPage);
  }
}
"""


def check(folder, runtime, core, archive):
    catalog = prepare(folder, runtime, core, archive)
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(folder / "imports"))
    warnings = []
    engine.warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    engine.rootContext().setContextProperty("Self", {"id": 1})
    engine.rootContext().setContextProperty("ClientInstance", engine.evaluate('({peerAddress:()=>""})'))
    engine.rootContext().setContextProperty("Cpp", engine.evaluate(
        '({path:"' + runtime.as_uri() + '", self:{avatar:""}, sqlquery:q=>q.includes("ys006")'
        ' ? [{mode:"ziqiao_heg_mode",total:8,win:3}] : []})'))
    engine.loadData(WINDOW.replace("__CATALOG__", catalog.as_uri()).encode(), QUrl.fromLocalFile(str(folder / "main.qml")))
    assert engine.rootObjects(), warnings
    win = engine.rootObjects()[0]

    def click(item):
        QTest.mouseClick(win, Qt.LeftButton, Qt.NoModifier, center_point(item))
        QTest.qWait(350)

    def label_ready(label):
        return any(c.isVisible() and c.property("text") == label and not c.property("truncated")
                   for c in walk(win.contentItem()))

    # The package list can render before the initial grid transition ends.
    QTest.qWait(500)
    for _ in range(50):
        missing = [label for label in ("平行时空国战", "兵情篇", "不臣篇") if not label_ready(label)]
        if not missing and win.tile() is not None:
            break
        QTest.qWait(50)
    assert not missing and win.tile() is not None, missing
    toggle = win.toggle()
    assert win.toolbarOK()
    for guest in (False, True):
        if guest:
            click(toggle)
            for mode in (1, 2):
                win.ban(mode)
                assert not toggle.isVisible() and "ziqiao_guest__ys006" not in win.art()
            win.ban(0)
            assert toggle.isVisible()
        assert ("ziqiao_guest__ys006" in win.art()) == guest, win.art()
        click(win.tile())
        win.openPage(1, guest)
        QTest.qWait(150)
        assert win.transcriptOK(guest)
        win.openPage(2, guest)
        QTest.qWait(150)
        text = win.stats()
        assert ("客将称号" if guest else "普通称号") in text and "示例设计" in text, text[:300]
        assert "汉晋国战" in text and "37.5" in text, text[-300:]
        win.changeGeneral()
        QTest.qWait(100)
        assert "示例设计" not in win.stats() and "没有出战记录" in win.stats()
        win.closePage()
        QTest.qWait(200)
    click(toggle)
    assert "ziqiao_guest__ys006" not in win.art()
    assert not warnings, warnings
    win.close()
    print("PASS native catalog, guest toggle, audio, credits and records:", core)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--runtime", type=Path, default=RUNTIME_ROOT)
    parser.add_argument("--core", type=Path)
    parser.add_argument("--zip", type=Path)
    args = parser.parse_args()
    app = QGuiApplication([])
    runtime = args.runtime.resolve()
    for core in qml_cores(runtime, args.core):
        with tempfile.TemporaryDirectory() as tmp:
            check(Path(tmp), runtime, core, args.zip)
