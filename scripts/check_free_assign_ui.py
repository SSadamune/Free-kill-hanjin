"""Drive the HanJin free-assignment popup with the runtime model and entry gestures.

The gesture fixture drives the extension popup. A runtime GeneralCardItem
also checks the rendered faction labels, border and health images.
"""
import os
import shutil
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
QML_QA = ROOT / ".dev" / "qml-qa"
RUNTIME_ROOT = ROOT / ".dev" / "runtime" / "FreeKill-release"
RUNTIME_FILES = (
    "Fk/Widgets/TapHandler.qml",
    "Fk/Widgets/PopupItem.qml",
    "Fk/Components/GameCommon/BasicItem.qml",
    "Fk/Components/GameCommon/BasicCard.qml",
    "LunarLtk/Components/Photo/Shield.qml",
    "LunarLtk/Models/GeneralCardModel.qml",
    "LunarLtk/Models/Popups/ChooseGeneralModel.qml",
)
sys.path.insert(0, str(QML_QA))
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")

from PySide6.QtCore import QMetaObject, QPoint, QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem  # Registers the QML Item property converter.
from PySide6.QtTest import QTest

FIXTURE_PARTS = {
    # PySide6 Essentials does not ship the decorative Qt5Compat effects.
    "Qt5Compat/GraphicalEffects/qmldir": """module Qt5Compat.GraphicalEffects
Glow 1.0 Glow.qml
RectangularGlow 1.0 RectangularGlow.qml
LinearGradient 1.0 LinearGradient.qml
OpacityMask 1.0 OpacityMask.qml
""",
    "Qt5Compat/GraphicalEffects/Glow.qml": """import QtQuick
Item { property Item source; property color color; property real spread; property real radius }""",
    "Qt5Compat/GraphicalEffects/RectangularGlow.qml": """import QtQuick
Item { property color color; property real spread; property real glowRadius; property real cornerRadius }""",
    "Qt5Compat/GraphicalEffects/LinearGradient.qml": "import QtQuick\nItem { property Gradient gradient }",
    "Qt5Compat/GraphicalEffects/OpacityMask.qml": "import QtQuick\nItem { property Item source; property Item maskSource }",
    "Fk/qmldir": "module Fk\nimport Fk.Base auto\nMediaArea 1.0 MediaArea.qml\n"
                 "singleton Backend 1.0 Backend.qml\n",
    "Fk/MediaArea.qml": "import QtQuick\nImage { property bool pause: true }\n",
    "Fk/Backend.qml": "pragma Singleton\nimport QtQuick\nQtObject { function exists(path) { return false } }\n",
    "Fk/Components/GameCommon/qmldir": "BasicItem 1.0 BasicItem.qml\nBasicCard 1.0 BasicCard.qml\n",
    "Fk/Base/qmldir": "module Fk.Base\nsingleton Lua 1.0 Lua.qml\n"
                      "singleton Config 1.0 Config.qml\nsingleton SkinBank 1.0 SkinBank.qml\n",
    "Fk/Base/Lua.qml": """pragma Singleton
import QtQuick
QtObject {
  property var client: QtObject { function getSettings(key) { return false } }
  property var fk: ({ extensions: { "ziqiao_hanjin": ["ziqiao_generals"] } })
  function tr(text) {
    if (text === "ziqiao_hanjin") return "平行时空国战";
    if (text === "ziqiao_bingqing") return "君临天下·兵情篇";
    if (text === "ziqiao_buchen") return "君临天下·不臣篇";
    if (text === "Same General Convert") return "替换武将";
    if (text === "Show General Detail") return "查看技能";
    if (text === ":ziqiao__skill_ys006_1") return "任我客将版";
    return text === ":ziqiao__skill_ys006_1_plain" ? "任我普通版" : text;
  }
  function hasTranslate(text) { return true }
  function ev(code) {
    if (code === 'json.encode(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_references").catalog())') {
      const generals = ["ziqiao_heg__qunhan026", "ziqiao_heg__han055", "ziqiao_heg__qun001", "ziqiao_heg__wei013"].map(id =>
        ({ id, title: id, page: "general", commander: { card: "card", label: "card", retinues: [] } }));
      return JSON.stringify({ skills: [], cards: {}, generals });
    }
    if (code === 'require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions").guests')
      return { ziqiao_heg__han055: ["qun", "shu"], ziqiao_heg__qun001: ["wei", "shu", "wu", "han"],
        ziqiao_heg__wei013: ["han"] };
    if (code === 'json.encode(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.general_overview").zhenshiRanks())')
      return "{}";
    if (code.startsWith('json.encode(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.general_metadata").detail('))
      return code.includes("ziqiao_heg__ys006") ? JSON.stringify({
        credits: { normal: {title:"普通称号"}, guest: {title:"客将称号"}, designer:"示例设计" },
        lines: [{kind:"技能", owner:"任我", text:"示例台词".repeat(100)}]
      }) : "null";
    if (code.startsWith("Fk.generals[") && code.endsWith(".ziqiaoKingdoms)")) {
      if (code.includes('Fk.generals["ziqiao_heg__weishujin028"]'))
        return '["wei","shu","jin"]'
      return undefined
    }
    throw new Error("Unexpected fixture Lua query: " + code)
  }
}
""",
    "Fk/Base/Config.qml": """pragma Singleton
import QtQuick
QtObject {
  property bool banChangeSkin: false
  property string libianName: "Arial"
  property string li2Name: libianName
  property var enabledSkins: ({})
  property var favoriteGenerals: []
  property real winScale: 1
  readonly property color panelColor: "#EDF5FC"
  readonly property color accentColor: "#1f62a4"
  function uiFontSize(size) { return size; }
  property bool darkMode: false
  readonly property color lineColor: "#93B4CD"
}
""",
    "Fk/Base/SkinBank.qml": """pragma Singleton
import QtQuick
QtObject {
  readonly property url generalsDir: "__GENERALS_DIR__"
  readonly property url generalCardDir: "__CARD_DIR__"
  readonly property url cardDir: "__CARD_DIR__../"
  readonly property url cardSuitDir: cardDir + "suit"
  function getCardPicture(name) { return "__GENERALS_DIR__../card/" + name + ".png"; }
  function searchBuiltinPic(folder, name) { return "__RUNTIME__" + folder + name + ".png"; }
  readonly property string miscDir: "__RUNTIME__/image/misc/"
  readonly property url magatamaDir: "__CARD_DIR__../../photo/magatama/"
  function getGeneralPicture(name) {
    if (!name) return "";
    return name === "anjiang" ? "__HIDDEN_PORTRAIT__" : generalsDir + name + ".jpg"
  }
  function getGeneralExtraPic(name, dir) {
    if (dir === "portraitTop/" && ["ziqiao_heg__qun233", "ziqiao_guest__qun233"].includes(name))
      return generalsDir + dir + name + ".jpg"
    if (dir === "" && ["ziqiao_guest__qun012", "ziqiao_guest__han014", "ziqiao_guest__han055",
      "ziqiao_guest__qun001", "ziqiao_guest__wei007", "ziqiao_guest__qun233", "ziqiao_guest__ys006"].includes(name))
      return generalsDir + dir + name + ".jpg"
  }
  function getGeneralCardDir(name) { return ["han", "jin"].includes(name) ? "__KINGDOM_DIR__" : generalCardDir }
  property string missingDetailIcon: ""
  function searchPkgResourceWithExtension(extension, path, name) {
    if (extension === "ziqiao_hanjin" && path === "/image/card/general/" && name !== missingDetailIcon)
      return "__DETAIL_DIR__" + name + ".png";
  }
}
""",
    "Fk/Widgets/qmldir": "TapHandler 1.0 TapHandler.qml\nPopupItem 1.0 PopupItem.qml\n",
    "Fk/Components/Common/qmldir": "MetroButton 1.0 MetroButton.qml\nAvatar 1.0 Avatar.qml\nGlowText 1.0 GlowText.qml\n",
    "Fk/Components/Common/Avatar.qml": "import QtQuick\nImage { property string general }\n",
    "Fk/Components/Common/GlowText.qml": """import QtQuick
Text {
  property alias textItem: self
  property Glow glow: Glow {}
  component Glow: QtObject {
    property color color
    property real spread
    property real radius
  }
  id: self
}
""",
    "Fk/Components/Common/MetroButton.qml": """import QtQuick
Rectangle {
  property string text: ""
  property bool checked: false
  signal clicked()
  width: label.implicitWidth + 24
  height: 40
  color: "gray"
  Text { id: label; anchors.centerIn: parent; text: parent.text }
  MouseArea { anchors.fill: parent; onClicked: parent.clicked() }
}
""",
    "LunarLtk/qmldir": "module LunarLtk\nimport LunarLtk.Models auto\nsingleton Ltk 1.0 Ltk.qml\n",
    "LunarLtk/Ltk.qml": """pragma Singleton
import QtQuick
import LunarLtk.Models
QtObject {
  property var roomScene
  property Component cardComp: Component {
    GeneralCardModel {}
  }
  function getAllGeneralPack() { return ["ziqiao_generals"] }
  function getGenerals(pack) { return ["ziqiao_heg__jin001", "ziqiao_heg__qun012", "ziqiao_heg__ys006", "ziqiao_heg__han004"] }
  function getSameGenerals(name) { return roomScene?.sameNames?.[name] ?? [] }
  function getGeneralData(name) {
    if (/^ziqiao_heg__ys00[1-6]$/.test(name))
      return { extension: "ziqiao_hanjin", package: "ziqiao_yinshi", kingdom: "unknown", subkingdom: "" };
    if (name === "ziqiao_heg__hanjin058") return { kingdom: "han", subkingdom: "jin" };
    if (name === "ziqiao_heg__qunhan026") return { extension: "ziqiao_hanjin", kingdom: "qun", subkingdom: "han" };
    if (name === "ziqiao_heg__han055") return { extension: "ziqiao_hanjin", kingdom: "han", subkingdom: "" };
    if (name === "ziqiao_heg__qun001") return { extension: "ziqiao_hanjin", kingdom: "qun", subkingdom: "" };
    if (name === "ziqiao_heg__wei013") return { extension: "ziqiao_hanjin", kingdom: "wei", subkingdom: "" };
    if (name === "ziqiao_heg__am_qunweiwu035") return { kingdom: "wild", subkingdom: "" };
    const kingdoms = { ziqiao_heg__qun012: "qun", ziqiao_heg__han014: "han" };
    return { kingdom: kingdoms[name] ?? "jin", subkingdom: "" };
  }
  function getGeneralDetail(name) {
    if (name === "ziqiao_heg__ys006") return Object.assign(getGeneralData(name), {
      hp: 0, maxHp: 0, companions: [], skill: [{name: "ziqiao__skill_ys006_1", description: roomScene.renwoDescription}]
    });
    const skill = name === "ziqiao_heg__jin001" ? [{name: "示例", description: "技能原文<孤军><br/>".repeat(40)}] : [];
    if (name === "ziqiao_heg__qunhan026") skill.push({ name: "示例", description: "图鉴技能正文" });
    return Object.assign(getGeneralData(name), { hp: 4, maxHp: 4, companions: [], skill });
  }
  function processPrompt(prompt) { return prompt }
  function chooseGeneralFilter(rule, name, selected) { return !selected.includes(name) }
  function chooseGeneralFeasible() { return true }
  __CARD_FACTORY__
  function createGeneralCardModel(name, values) {
    const hp = name === "ziqiao_heg__ys005" ? 3 : 0;
    return cardComp.createObject(null, Object.assign({ name, kingdom: getGeneralData(name).kingdom, hp, maxHp: hp }, values));
  }
  function isCompanionWith(first, second) { return false }
}
""",
    "LunarLtk/Models/qmldir": "GeneralCardModel 1.0 GeneralCardModel.qml\n",
    "LunarLtk/Components/qmldir": "GeneralCardItem 1.0 GeneralCardItem.qml\n"
                                  "NativeGeneralCard 1.0 NativeGeneralCard.qml\n"
                                  "CompactGeneralCardItem 1.0 CompactGeneralCardItem.qml\n"
                                  "CardItem 1.0 CardItem.qml\nPhotoBase 1.0 PhotoBase.qml\nPhoto 1.0 Photo.qml\n",
    "LunarLtk/Components/CompactGeneralCardItem.qml": """import QtQuick
import Fk
Item {
  property var dataModel
  Image {
    property bool useSmallPic: false
    source: SkinBank.getGeneralPicture(parent.dataModel.name)
  }
}
""",
    "LunarLtk/Components/CardItem.qml": """import QtQuick
import Fk
Item {
  width: 93 * cardScale
  height: 130 * cardScale
  property real cardScale: 1
  property bool autoBack: true
  property bool selectable: true
  property bool showDetail: true
  property var dataModel
  property url cardFrontSource: SkinBank.getGeneralPicture(dataModel.picName.slice(8))
}
""",
    "LunarLtk/Components/PhotoBase.qml": """import QtQuick
import Fk
import LunarLtk.Components.Photo
Item {
  id: photo
  property string general
  property string deputyGeneral
  property alias artwork: artwork
  property Item photoMask: Item { width: 100; height: 160; x: 20 }
  Item {
    property Item maskSource: photo.photoMask
    property Item source: artwork
    Item {
      id: artwork
      visible: false
      width: 206; height: 332
      Image {
        width: 103; height: 332; fillMode: Image.PreserveAspectCrop
        source: SkinBank.getGeneralPicture(photo.general)
      }
      SkinMedia {}
      Image {
        x: 103; width: 103; height: 332; fillMode: Image.PreserveAspectCrop
        source: SkinBank.getGeneralPicture(photo.deputyGeneral)
      }
      SkinMedia {}
    }
  }
}
""",
    "LunarLtk/Components/Photo.qml": """import QtQuick
import Fk
PhotoBase {
  id: photo
  property string role
  Image {
    objectName: "nativeRoleBadge"
    source: SkinBank.getGeneralCardDir(photo.role) + photo.role
  }
}
""",
    "LunarLtk/Components/GeneralCardItem.qml": """import QtQuick
import Fk.Widgets as W
Rectangle {
  id: root
  width: 93
  height: 130
  required property var dataModel
  property url cardFrontSource: dataModel.frontSkin
  readonly property Item cardBg: portrait
  readonly property url renderedPortrait: portrait.source
  readonly property bool portraitReady: portrait.status === Image.Ready
  property string footnote: ""
  property bool footnoteVisible: false
  property bool selectable: true
  property bool draggable: false
  property bool dragging: false
  property bool chosenInBox: false
  property bool autoBack: true
  property real origX: 0
  property real origY: 0
  property real origOpacity: 1
  signal clicked()
  signal rightClicked()
  signal released()
  function goBack(animated) { x = origX; y = origY; opacity = origOpacity }
  Image { id: portrait; anchors.fill: parent; source: root.cardFrontSource }
  // Reuse the runtime gesture component, including its long-press behavior.
  W.TapHandler {
    onTapped: (point, button) => {
      if (button === Qt.RightButton) root.rightClicked()
      else root.clicked()
    }
    onLongPressed: root.rightClicked()
  }
}
""",
    "LunarLtk/Components/Photo/qmldir": "SkinMedia 1.0 SkinMedia.qml\nShield 1.0 Shield.qml\n",
    "LunarLtk/Components/Photo/SkinMedia.qml": "import QtQuick\nItem {}\n",
    "LunarLtk/Models/Popups/qmldir": "ChooseGeneralModel 1.0 ChooseGeneralModel.qml\n",
    "LunarLtk/Pages/Popups/qmldir": "GraphicsBox 1.0 GraphicsBox.qml\n",
    # Native overview shell. The extension installs its own skill tab into this loader.
    "LunarLtk/Pages/qmldir": "GeneralsOverview 1.0 GeneralsOverview.qml\n",
    "LunarLtk/Pages/GeneralsOverview.qml": """import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Fk
import LunarLtk
import LunarLtk.Components
Item {
  id: catalog
  property int stat: 0
  property string currentModName: "ziqiao_hanjin"
  property string currentPkgName: "ziqiao_bingqing"
  property string activeSearchKeyword: ""
  property bool hasActiveFilter: false
  property var generals: ["ziqiao_heg__qunhan026", "ziqiao_heg__han055", "ziqiao_heg__qun001", "ziqiao_heg__wei013"]
  Item {
    ListView {
      width: 80; height: 120
      model: ["ziqiao_hanjin", "ziqiao_bingqing", "ziqiao_buchen"]
      delegate: Item {
        required property string modelData
        width: 80; height: 32
        Text {
          objectName: parent.modelData
          width: 80; font.pixelSize: 16; elide: Text.ElideRight
          text: Lua.tr(parent.modelData)
        }
      }
    }
  }
  ColumnLayout {
    Item {
      RowLayout {
        Text { objectName: "packagePath"; text: "平行时空国战 · 君临天下·兵情篇"; elide: Text.ElideRight }
        ToolButton { text: "Filter"; font.pixelSize: 15 }
        ToolButton { text: "Revert Selection"; font.pixelSize: 15; visible: catalog.stat === 2 }
      }
    }
    Item {
      GridView {
        width: 450; height: 150; cellWidth: 100; cellHeight: 140
        model: catalog.generals
        delegate: GeneralCardItem {
          required property string modelData
          dataModel: Ltk.createGeneralCardModel(modelData)
          onClicked: {
            detailLoader.item.general = modelData;
            detailPopup.open();
          }
        }
      }
    }
  }
  Popup {
    id: detailPopup
    width: 450; height: 400
    enter: Transition { PauseAnimation { duration: 60 } }
    contentItem: Item { Loader { id: detailLoader; anchors.fill: parent; source: "GeneralDetailPage.qml" } }
  }
}
""",
    "LunarLtk/Pages/GeneralDetailPage.qml": """import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunarLtk
import LunarLtk.Components
Item {
  id: detail
  property string general: ""
  property var updateGroup: null
  ColumnLayout {
    GeneralCardItem {
      objectName: "catalogDetailCard"
      dataModel: Ltk.createGeneralCardModel(detail.general || "ziqiao_heg__qunhan026")
    }
  }
  SwipeView {
    anchors.fill: parent
    anchors.leftMargin: 100
    clip: true
    interactive: false
    Loader { active: SwipeView.isCurrentItem }
    Loader {
      active: SwipeView.isCurrentItem
      sourceComponent: Flickable {
        contentHeight: grid.implicitHeight
        GridLayout {
          id: grid
          width: parent.width
          columns: 2
          Rectangle { visible: detail.general === "other"; ColumnLayout {} }
        }
        Text { text: "该武将暂无配音台词" }
      }
    }
    Loader {
      active: SwipeView.isCurrentItem
      sourceComponent: Flickable { property var profileKvs: [] }
    }
  }
}
""",
    "LunarLtk/Pages/Popups/GraphicsBox.qml": """import QtQuick
Item {
  property alias title: titleText
  signal shown()
  signal accepted()
  signal finished()
  Text { id: titleText }
}
""",
}

MAIN_QML = """
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Window
import Fk
import Fk.Widgets
import LunarLtk
import LunarLtk.Components
import LunarLtk.Models.Popups
import "__QML_DIR__" as Ziqiao

Window {
  id: scene
  width: 1000
  height: 800
  visible: true
  property var model: null
  property var box: null
  readonly property Item popup: info.item
  property var popupParams: null
  property int finishCount: 0
  property string request
  function notifyServer(command, data) { request = data }
  function reply(names, redraw, actions, renwo) {
    box.updateData(["yinshi", Object.assign({}, model.extraData, {
      offers: names, guests: redraw,
      yinshi: { actions, renwo, removed: renwo ? { ziqiao_heg__ys006: true } : {} }
    })])
  }
  function card(i) { return box.generalCardList.itemAt(i) }
  readonly property Item first: box?.generalCardList.itemAt(0) ?? null
  readonly property string selectedGeneral: model.result[0] ?? ""
  readonly property alias generalCardPresentation: presentation

  Loader { id: overviewLoader; active: false; sourceComponent: Ziqiao.ZiqiaoGeneralsOverview {} }

  property bool reproducedOffset: false
  property string renwoDescription: "任我客将版"
  function openOverview() {
    overviewLoader.active = true;
    const overview = overviewLoader.item;
    const tabs = overview.detailTabs;
    // Reproduce the offset left by Qt 6.10 when the hidden page first becomes visible.
    overview.generalDetailPopup.openedChanged.connect(() => {
      if (!overview.generalDetailPopup.opened) return;
      tabs.contentItem.contentX = -tabs.count * tabs.width;
      reproducedOffset = tabs.width > 0 && overview.skillLoader.mapToItem(tabs, 0, 0).x >= tabs.width;
    });
    overview.standardGrid.forceLayout();
    overview.standardGrid.itemAtIndex(0).clicked();
  }

  function selectDetailTab(index, dark) {
    Config.darkMode = dark;
    overviewLoader.item.detailTabs.currentIndex = index;
  }
  function checkTranscript() {
    const page = overviewLoader.item.audioPage;
    const body = find(page, child => child.objectName === "ziqiaoGeneralTranscript");
    const empty = find(page, child => child.text === "该武将暂无配音台词");
    return body?.visible && !empty.visible && body.width >= page.width - 10
      && body.text.includes("示例台词") && body.text.includes("示例设计")
      && page.contentHeight > page.height && body.color.r > 0.8;
  }
  function profileTitle() { return overviewLoader.item.statsPage.profileKvs[1][1] }
  function checkUpdateNote() {
    const o = overviewLoader.item;
    const page = o.detailPage;
    const note = find(o.skillLoader.item, child => child.objectName === "ziqiaoGeneralUpdateNote");
    const pane = find(o.skillLoader.item, child => child.objectName === "ziqiaoSkillReferencePane");
    if (!note || note.visible || pane.y !== 0) return false;
    const name = page.general;
    const message = "更新说明 <测试>".repeat(30);
    page.updateGroup = {date:"2027-01-01", label:"调整", descriptions:{[name]: message}};
    const shown = note.visible && note.text === "2027-01-01　调整　" + message
      && note.textFormat === Text.PlainText && pane.y >= note.height
      && o.skillLoader.item.contentHeight >= pane.y + pane.height;
    page.general = "ziqiao_heg__han055";
    const cleared = !note.visible && pane.y === 0;
    page.general = name;
    page.updateGroup = null;
    return shown && cleared && !note.visible && pane.y === 0;
  }
  function overviewSkillsVisible() {
    const overview = overviewLoader.item;
    const tabs = overview.detailTabs;
    const label = find(overview.skillLoader.item, child => child.objectName === "ziqiaoSkillReferenceDescription");
    if (!label?.visible || !label.text.includes("图鉴技能正文")) return false;
    const point = label.mapToItem(tabs, 0, 0);
    return tabs.currentIndex === 0 && point.x >= 0 && point.x < tabs.width
      && point.y >= 0 && point.y < tabs.height;
  }

  function checkGuestToolbar() {
    const overview = overviewLoader.item;
    const row = overview.toolbarRow.children;
    const toggle = overview.guestToggle;
    const i = Array.from(row).indexOf(toggle);
    if (!(toggle instanceof Controls.ToolButton) || row[i - 1]?.text !== "Filter"
        || row[i + 1]?.text !== "Revert Selection" || toggle.height !== row[i - 1].height) return false;
    toggle.click();
    overview.stat = 2;
    const hidden = !toggle.visible && !overview.showingGuests;
    overview.stat = 0;
    const restored = toggle.visible && overview.showingGuests;
    toggle.click();
    return hidden && restored && !overview.showingGuests;
  }

  function overviewLinkTitle(name, showGuests) {
    const overview = overviewLoader.item;
    const toggle = find(overview.toolbarRow, child => child.text === "ziqiao_guest_illustrations");
    if (toggle.checked !== showGuests) toggle.click();
    overview.detailPage.general = name;
    const pane = find(overview.skillLoader.item, child => child.objectName === "ziqiaoSkillReferencePane");
    pane.reset();
    const text = find(pane, child => child.objectName === "ziqiaoSkillReferenceDescription");
    if (name === "ziqiao_heg__ys006") return text.getText(0, text.length);
    if (!text.text.includes('href="' + name + '"')) return "missing commander link";
    text.linkActivated(name);
    return text.getText(0, text.length);
  }

  Ziqiao.GeneralCardPresentation {
    id: presentation
    inRoom: true
    enabledInContext: true
    factions: ({
      ziqiao_heg__qun012: ["han", "qun"], ziqiao_heg__qunweiwu035: ["wei", "wu"],
      ziqiao_heg__hanjin058: ["han", "shu"],
    })
  }

  // PhotoBase keeps the source of its opacity mask hidden. Sample the same
  // subtree without the decorative rounded corners, at native texture size.
  ShaderEffectSource {
    id: sampledPhoto
    visible: false
    z: 1000
    width: 206; height: 332
    sourceItem: visible ? battlefield.artwork : null
  }
  function samplePhoto(enabled) { sampledPhoto.visible = enabled }

  Item {
    id: previews
    x: scene.width + 10
    width: 500
    height: 380

    Photo { id: battlefield; general: "ziqiao_heg__qun012"; deputyGeneral: "ziqiao_heg__han014"; role: "qun" }
    Photo { id: opponent; general: "ziqiao_heg__han014"; deputyGeneral: "ziqiao_heg__qun012"; role: "han" }
    PhotoBase { id: popupPhoto; general: battlefield.general; deputyGeneral: battlefield.deputyGeneral }
    GeneralCardItem { id: playerDetails; dataModel: Ltk.createGeneralCardModel(battlefield.general) }
    CompactGeneralCardItem { id: compact; dataModel: Ltk.createGeneralCardModel(battlefield.general) }
    CardItem { id: soul; dataModel: ({ known: true, picName: "general:" + battlefield.general }) }
    Ziqiao.CiPile { id: ci; cardNames: [battlefield.general, battlefield.deputyGeneral] }
    Ziqiao.ZiqiaoGeneralChoiceBox {
      id: privateChoice
      dataModel: ({
        cards: [battlefield.general], all_cards: [battlefield.general], prompt: "", max: 0,
        disable_cards: [], result: [], ok_options: [], isSearching: false,
      })
    }
  }

  function find(item, match) {
    for (const child of item.children) {
      if (match(child)) return child;
      const nested = find(child, match);
      if (nested) return nested;
    }
    return null;
  }

  function previewFactions(name) {
    return presentation.appearanceFor(name).factions;
  }

  function cardBorder(card) {
    const border = find(card, child => child instanceof Ziqiao.GuestFactionBorder && child.visible);
    return border ? Array.from(border.factions) : [];
  }

  function detailBorder() { return cardBorder(playerDetails); }

  function overviewAppearance(name) {
    function rendered(card) {
      const border = find(card, child => child instanceof Ziqiao.GuestFactionBorder && child.visible);
      const badges = find(card, child => child instanceof Ziqiao.GuestFactionBadges && child.visible);
      const labels = badges?.clustered
        ? badges.children.filter(child => child instanceof Image).map(child => String(child.source).split("/").pop())
        : [card.dataModel.kingdom, card.dataModel.subkingdom].filter(Boolean);
      return [labels, Array.from(border?.colors ?? []), String(card.cardFrontSource).includes("/ziqiao_guest__"),
              badges?.useDetailIcons];
    }
    const overview = overviewLoader.item;
    const card = find(overview.detailPage, child => child.objectName === "catalogDetailCard");
    const tile = find(overview.standardGrid, child => child instanceof GeneralCardItem && child.dataModel.name === name);
    return [rendered(card), rendered(tile)];
  }

  function detailColors() {
    const border = find(playerDetails, child => child instanceof Ziqiao.GuestFactionBorder && child.visible);
    return border ? Array.from(border.colors) : [];
  }

  NativeGeneralCard {
    id: nativeCard
    dataModel: GeneralCardModel { name: "ziqiao_heg__hanjin058"; kingdom: "han"; subkingdom: "jin"; hp: 3; maxHp: 3 }
    Ziqiao.GuestCardAppearance {
      id: nativeAppearance
      card: nativeCard
      inRoom: true
      appearance: presentation.appearanceFor(nativeCard.dataModel.name)
    }
  }

  function nativeFactionIcons(detail, missing) {
    SkinBank.missingDetailIcon = missing;
    nativeAppearance.useDetailIcons = detail;
    return nativeCard.children.filter(item => item instanceof Image && item.width === 34)
      .map(item => [String(item.source), item.status === Image.Ready, item.sourceSize.width, item.sourceSize.height]);
  }

  function nativeCardState() {
    const halves = [], labels = [];
    function scan(item) {
      if (item instanceof Image) {
        const res = String(item.source).split("/").pop().replace(/[.]png$/, "");
        if (/-magatama-[lr]$/.test(res))
          halves.push([res, item.status === Image.Ready && item.paintedWidth > 0, item.visible && item.opacity > 0]);
        if (item.visible && /^(han|jin|qun|wei|shu|wu|wild)$/.test(res)) labels.push(res);
      }
      for (const child of item.children) scan(child);
    }
    scan(nativeCard);
    return [labels, cardBorder(nativeCard), nativeCard.dataModel.maxHp, halves];
  }

  function setRoomFactions(name, factions, replacement) {
    presentation.enabledInContext = replacement;
    presentation.factions = Object.assign({}, presentation.factions, { [name]: factions });
    changePortraits(name, "anjiang");
  }

  function checkPreviews(on, replaced) {
    const faction = replaced ? "han" : "qun";
    const art = "/" + (on ? battlefield.general.replace("ziqiao_heg__", "ziqiao_guest__") : battlefield.general) + ".jpg";
    const guestArt = source => String(source).includes("/ziqiao_guest__");
    const correct = card => card && card.dataModel.kingdom === faction
      && String(card.cardFrontSource).endsWith(art) && guestArt(card.cardFrontSource) === on;
    const ciCard = find(ci, child => child.objectName === "ziqiaoCiCard");
    const secondCi = find(ci, child => child.objectName === "ziqiaoCiCard" && child.index === 1);
    const privateCard = find(privateChoice, child => child.generalName === battlefield.general);
    const compactBadge = find(compact, child => child.source?.toString().endsWith("/" + faction));
    const soulBadge = find(soul, child => child.source?.toString().endsWith("/" + faction));
    const portrait = battlefield.children.filter(child => child.objectName === "ziqiaoGuestPortrait");
    return correct(playerDetails) && correct(ciCard) && correct(privateCard)
      && secondCi?.dataModel.kingdom === "han" && guestArt(secondCi.cardFrontSource) === on
      && guestArt(compact.children[0].source) === on && compactBadge !== null
      && guestArt(soul.cardFrontSource) === on && soulBadge !== null
      && portrait.length === 2 && guestArt(portrait[0].art.source) === on
      && guestArt(portrait[1].art.source) === on && !portrait[0].skin.visible
      && portrait[0].appearance.factions[0] === faction && portrait[1].appearance.factions[0] === "han";
  }

  function changePortraits(main, deputy) {
    battlefield.general = main;
    battlefield.deputyGeneral = deputy;
  }

  function portraitCenters() {
    return battlefield.children.filter(child => child.objectName === "ziqiaoGuestPortrait").map(child => {
      const rect = child.art.sourceClipRect;
      return rect.width === 0 ? 0 : rect.x + rect.width / 2;
    });
  }

  function groupPortraits() {
    return battlefield.children.filter(child => child.objectName === "ziqiaoGuestPortrait").map(child => {
      const item = child.art.children.find(c => c instanceof Loader)?.item;
      if (!item) return [];
      const detail = find(item, child => child.objectName === "ziqiaoPortraitDetail" && child.source != "");
      const top = detail?.status === Image.Ready ? String(detail.source).split("/").slice(-2).join("/") : "";
      return [String(item.source).split("/").pop(), item.frames.length, item.frames[0][0], top];
    });
  }

  function pairDirections() {
    return battlefield.children.filter(child => child.objectName === "ziqiaoGuestPortrait").map(child => {
      const [upper, lower] = child.frames;
      return [Math.sign(upper[0] - lower[0]), Math.sign(upper[4])];
    });
  }

  function checkDesktopFactionMarkers() {
    const cardBadge = photo => find(photo, child => child instanceof Ziqiao.GuestFactionBadges && child.visible);
    const roleBadge = photo => find(photo, child => child.objectName === "nativeRoleBadge" && child.visible
      && String(child.source).endsWith("/" + photo.role));
    return !cardBadge(battlefield) && !cardBadge(opponent) && !!roleBadge(battlefield) && !!roleBadge(opponent)
      && !!cardBadge(popupPhoto);
  }

  function checkHiddenPortraits(main, deputy) {
    const portraits = battlefield.children.filter(child => child.objectName === "ziqiaoGuestPortrait");
    return portraits.length === 2 && [main, deputy].every((hidden, index) => {
      const portrait = portraits[index];
      return String(portrait.art.source).endsWith("/anjiang.jpg") === hidden
        && (portrait.appearance.factions.length === 0) === hidden;
    });
  }

  function allowOriginalFaction() {
    presentation.factions = { ziqiao_heg__qun012: ["qun"] };
  }

  function showInfoPopup(component, params) {
    popupParams = params
    info.setSourceComponent(component, params)
    popup.finish.connect(function() { finishCount += 1 })
    info.open()
  }

  function disableGuestIllustrations() {
    presentation.enabledInContext = false
  }

  PopupItem {
    id: info
    width: 630
    height: 460
    anchors.centerIn: parent
  }

  ChooseGeneralModel {
    id: model
    generals: ["ziqiao_heg__qun012", "ziqiao_heg__jin002"]
    choiceNum: 2
    hegemony: true
    prompt: "选择主将与副将"
    extraData: ({
      freeAssign: true,
      guestIllustrations: true,
      offers: ["ziqiao_heg__qun012", "ziqiao_heg__jin002"],
      guests: [],
      guestFactions: { ziqiao_heg__qun012: ["han", "qun"] },
      ascensions: { ziqiao_heg__jin001: true }
    })
  }

  Component.onCompleted: {
    scene.model = model
    model.initialize()
    // This is the only room route. Do not add a bare roomScene context property.
    Ltk.roomScene = scene
    // Simulate native restoration leaving a cached URL behind, as seen in Qt 6.10.
    const nativeArtwork = battlefield.children.find(child => child.maskSource === battlefield.photoMask).source;
    for (const art of nativeArtwork.children.filter(child => child instanceof Image))
      art.source = art.source;
    presentation.watch(previews)
    let component = Qt.createComponent("__SOURCE__")
    if (component.status === Component.Error) throw new Error(component.errorString())
    box = component.createObject(scene, { dataModel: model })
    box.shown()
  }
}
"""


def write_fixture(root, *, card_factory="", parts=None, runtime=None):
    runtime = runtime or RUNTIME_ROOT
    imports = root / "imports"
    for rel, text in (parts or FIXTURE_PARTS).items():
        path = imports / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        text = text.replace("__GENERALS_DIR__", (ROOT / "image/generals").as_uri() + "/")
        text = text.replace("__RUNTIME__", runtime.as_uri())
        text = text.replace("__CARD_FACTORY__", card_factory)
        text = text.replace("__CARD_DIR__", (runtime / "image/card/general").as_uri() + "/")
        text = text.replace("__KINGDOM_DIR__", (ROOT / "image/kingdom").as_uri() + "/")
        text = text.replace("__DETAIL_DIR__", (ROOT / "image/card/general").as_uri() + "/")
        text = text.replace("__HIDDEN_PORTRAIT__",
                            (runtime / "packages/standard/image/generals/anjiang.jpg").as_uri())
        path.write_text(text, encoding="utf-8")
    for rel in RUNTIME_FILES:
        shutil.copyfile(runtime / rel, imports / rel)
    # Keep the native health and faction delegates intact beside the gesture fixture.
    shutil.copyfile(runtime / "LunarLtk/Components/GeneralCardItem.qml",
                    imports / "LunarLtk/Components/NativeGeneralCard.qml")


def walk(item):
    result = [item]
    for child in item.childItems():
        result.extend(walk(child))
    return result


def visible_of_type(root, name):
    return [item for item in walk(root)
            if name in item.metaObject().className() and item.isVisible()]


def center_point(item):
    center = item.mapToScene(QPointF(item.width() / 2, item.height() / 2))
    return QPoint(int(center.x()), int(center.y()))


def long_press_point(scene, point):
    QTest.mousePress(scene, Qt.LeftButton, Qt.NoModifier, point)
    QTest.qWait(1200)
    QTest.mouseRelease(scene, Qt.LeftButton, Qt.NoModifier, point)


def main():
    warnings = []
    app = QGuiApplication([])
    engine = QQmlApplicationEngine()
    # A process-wide Python message handler can deadlock the QML loader thread.
    engine.warnings.connect(lambda errors: warnings.extend(error.toString() for error in errors))
    fixture = Path(tempfile.mkdtemp(prefix="ziqiao-free-assign-"))
    try:
        write_fixture(fixture)
        engine.addImportPath(str(fixture / "imports"))
        source = (ROOT / "pkg/ziqiao_mode/qml/GuestRedrawBox.qml").resolve().as_uri()
        engine.loadData(MAIN_QML.replace("__SOURCE__", source)
                        .replace("__QML_DIR__", (ROOT / "pkg/ziqiao_mode/qml").as_uri()).encode(),
                        QUrl.fromLocalFile(str(fixture / "main.qml")))
        if not engine.rootObjects():
            raise RuntimeError("QML failed to load: " + repr(warnings))
        scene = engine.rootObjects()[0]
        engine.rootContext().setContextProperty("ClientInstance", scene)
        QTest.qWait(200)
        offer = scene.property("first")
        model = scene.property("model")

        def fail(message):
            raise AssertionError(message + "\nQML diagnostics:\n" + "\n".join(warnings[-20:]))

        def choose_from_popup(label, name, index=0):
            popup = scene.property("popup")
            if popup is None:
                fail("The %s entry did not create a popup" % label)
            if "ZiqiaoFreeAssign" not in popup.metaObject().className():
                fail("The %s entry created %s, expected ZiqiaoFreeAssign" %
                     (label, popup.metaObject().className()))
            params = scene.property("popupParams").toVariant()
            if params["index"] != index:
                fail("The %s entry opened the wrong slot: %r" % (label, params["index"]))
            packages = visible_of_type(popup, "ItemDelegate")
            if not packages:
                fail("The %s popup has no package delegate" % label)
            QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(packages[0]))
            QTest.qWait(400)
            card = next((item for item in visible_of_type(popup, "ZiqiaoGeneralCard")
                         if item.property("dataModel").property("name") == name), None)
            if card is None:
                fail("The %s popup did not show %s" % (label, name))
            preview = card.property("cardFrontSource")
            original = scene.card(index).property("original")
            if not QMetaObject.invokeMethod(card, "clicked"):
                fail(f"Could not activate the {label} popup's delegate for {name}")
            expected = f"updatemini,assign,{index + 1},{original},{name}"
            if scene.property("request") != expected or scene.card(index).property("generalName") != original:
                fail(f"Assignment must wait for the server: {scene.property('request')}")
            return preview

        def check_offer(name, kingdom, subkingdom, image_path, ascension):
            card_model = offer.property("dataModel")
            identity = tuple(card_model.property(key) for key in ("name", "kingdom", "subkingdom"))
            if identity != (name, kingdom, subkingdom):
                fail(f"Wrong name or factions on the offer for {name}: {identity}")
            expected = ROOT / "image/generals" / image_path
            actual = offer.property("renderedPortrait").toLocalFile()
            if Path(actual) != expected or not offer.property("portraitReady"):
                fail(f"Wrong portrait for {name}: {actual}, expected {expected}")
            badge = next((item for item in walk(offer) if item.objectName() == "ziqiaoAscensionBadge"), None)
            if badge is None or badge.isVisible() != ascension:
                fail("Wrong ascension badge on the offer for " + name)

        if offer is None:
            fail("Missing candidate card")
        cai = "ziqiao_heg__qun012"
        cai_guest = "ziqiao_guest__qun012.jpg"
        sima = "ziqiao_heg__jin001"
        for name, expected in (
            ("ziqiao_heg__han014", ["han"]),
            ("ziqiao_heg__weishujin028", ["wei", "shu", "jin"]),
        ):
            actual = scene.previewFactions(name).toVariant()
            if actual != expected:
                fail(f"Wrong printed factions for {name}: {actual}, expected {expected}")
        check_offer(cai, "han", "qun", cai_guest, False)
        if scene.cardBorder(offer).toVariant() != ["han", "qun"]:
            fail("An active guest must have a border in just its allowed factions")
        for name, border in (
            ("ziqiao_heg__hanjin058", ["han", "shu"]),  # Huyan: Jin and Qun banned
            ("ziqiao_heg__qunweiwu035", ["wei", "wu"]),  # Ordinary card, Qun banned
            ("ziqiao_heg__am_qunweiwu035", ["wild"]),   # Original: its own wild border
        ):
            scene.changePortraits(name, "anjiang")
            actual = scene.detailBorder().toVariant()
            if actual != border:
                fail(f"Wrong detail border for {name}: {actual}, expected {border}")
        if scene.detailColors().toVariant() != ["#5a2b73"]:
            fail("The wild-exclusive general must use the dark purple border")
        huyan = "ziqiao_heg__hanjin058"
        # Each snapshot comes from the client resolution exercised in guest_allegiance.lua.
        for replacement, resolved in (
            (True, ["han", "jin"]),         # Both printed factions allowed
            (True, ["han", "shu", "qun"]),  # Jin banned, both guest factions allowed
            (True, ["han", "shu"]),         # Jin and the guest faction Qun banned
            (False, ["han"]),               # Same ban, replacement disabled
            (False, ["han", "jin"]),        # Native card before banning both
            (False, []),                    # Both printed factions banned
            (False, ["han", "jin"]),        # Restore the same card
            (True, ["qun"]),                # Qun is a real guest faction here
        ):
            scene.setRoomFactions(huyan, resolved, replacement)
            if scene.detailBorder().toVariant() != resolved:
                fail(f"Wrong room border with replacement={replacement}, factions={resolved}")
            QTest.qWait(200)
            labels, border, max_hp, halves = scene.nativeCardState().toVariant()
            if labels != resolved or border != resolved or max_hp != 3:
                fail(f"Native Huyan card has labels={labels}, border={border}, maxHp={max_hp} for {resolved}")
            left = resolved[0] if resolved else "qun"
            right = resolved[1] if len(resolved) > 1 else left
            expected = [f"{left}-magatama-l", f"{right}-magatama-r"] * 2
            if (sorted(part[0] for part in halves) != sorted(expected)
                    or not all(part[1] for part in halves)
                    or sorted(part[0] for part in halves if part[2]) != sorted(expected[:3])):
                fail(f"Native Huyan card must load four halves and display three for {resolved}: {halves}")
        # The same card is reused when leaving this extension and returning to it.
        def faction_icon(name, large):
            path = f"card/general/{name}.png" if large else f"kingdom/{name}"
            size = (75, 75) if large else (44, 48)
            return [(ROOT / "image" / path).as_uri(), True, *size]

        scene.setRoomFactions(huyan, ["han", "jin"], False)
        for detail, missing in ((False, ""), (True, ""), (True, "jin"), (True, ""), (False, ""), (True, "han"), (True, "")):
            icons = scene.nativeFactionIcons(detail, missing).toVariant()
            expected = [faction_icon(name, detail and name != missing) for name in ("han", "jin")]
            if icons != expected:
                fail(f"Wrong Huyan faction icons for {detail=}, {missing=}: {icons!r}, expected {expected!r}")
        scene.nativeFactionIcons(False, "")
        print("PASS: native Han/Jin detail icons, missing secondary icon, fallback and restoration")
        scene.setRoomFactions(huyan, ["han", "shu"], True)
        cao, zhen = "ziqiao_heg__am_wei077", "ziqiao_heg__wei007"
        for main, deputy, expected in (
            (cao, zhen, [162, 186]),  # No guest art for Cao Shuang.
            (zhen, cao, [186, 162]),
            ("anjiang", cao, [0, 162]),
            (cao, "", [0, 0]),
            (cao, "anjiang", [162, 0]),
        ):
            scene.changePortraits(main, deputy)
            actual = scene.portraitCenters().toVariant()
            if actual != expected:
                fail(f"Unexpected portrait centers for {main}/{deputy}: {actual}, expected {expected}")
        scene.setRoomFactions(zhen, ["wei"], False)
        if scene.portraitCenters().toVariant() != [0, 0]:
            fail("Ordinary Zhen Ji inherited her guest crop")
        scene.setRoomFactions(zhen, ["wei"], True)
        if scene.portraitCenters().toVariant() != [186, 0]:
            fail("Guest Zhen Ji did not recover her crop")
        duo, trio = "ziqiao_heg__jin037", "ziqiao_heg__qun233"
        scene.changePortraits("anjiang", "anjiang")
        scene.samplePhoto(True)
        scene.changePortraits("ziqiao_heg__wu023", "anjiang")
        QTest.qWait(150)
        frame = scene.grabWindow().scaled(scene.width(), scene.height())
        scene.samplePhoto(False)
        # The gold divider must survive mask sampling, including its slope.
        for x in (15, 51, 87):
            y = round(150 + (x - 51.5) * 0.38)
            pixels = [frame.pixelColor(x, row).getRgb()[:3] for row in range(y - 2, y + 3)]
            if not any(max(abs(a - b) for a, b in zip(rgb, (219, 186, 121))) < 30 for rgb in pixels):
                fail(f"Missing WU023 portrait divider at {x},{y}: {pixels}")
        cheng = ["ziqiao_heg__jin037.jpg", 2, 198, ""]
        yuan = ["ziqiao_heg__qun233.jpg", 3, 216, "portraitTop/ziqiao_heg__qun233.jpg"]
        guest_yuan = ["ziqiao_guest__qun233.jpg", 3, 130, "portraitTop/ziqiao_guest__qun233.jpg"]
        for main, deputy, guests, expected in (
            (duo, trio, True, [cheng, guest_yuan]),
            (trio, duo, False, [yuan, cheng]),
            (trio, "anjiang", True, [guest_yuan, []]),
            ("anjiang", zhen, True, [[], []]),
            (duo, "", True, [[], []]),
        ):
            scene.setRoomFactions(main, ["jin"], guests)
            scene.changePortraits(main, deputy)
            actual = scene.groupPortraits().toVariant()
            if actual != expected:
                fail(f"Wrong group portraits for {main}/{deputy}: {actual}, expected {expected}")
        for main, deputy, expected in (
            ("ziqiao_heg__qun005", "ziqiao_heg__jin027", [[1, 1], [1, 1]]),
            ("ziqiao_heg__shuwu071", "ziqiao_heg__weiqun112", [[-1, -1], [-1, -1]]),
        ):
            scene.changePortraits(main, deputy)
            actual = scene.pairDirections().toVariant()
            if actual != expected:
                fail(f"Wrong head order or seam for {main}/{deputy}: {actual}")
        print("PASS: two- and three-person portraits follow the source, head order and diagonal")
        print("PASS: dual portrait framing follows guest art, fallback, swaps, concealment and single generals")
        scene.changePortraits(cai, "ziqiao_heg__han014")
        if not scene.checkPreviews(True, True):
            fail("The room previews did not show guest artwork and factions together")
        if not scene.checkDesktopFactionMarkers():
            fail("Desktop portraits must show only the native role marker, with popup portrait badges preserved")
        scene.changePortraits("anjiang", "anjiang")
        if not scene.checkHiddenPortraits(True, True):
            fail("The concealed battlefield portraits retained a previous artwork or faction")
        scene.changePortraits(cai, "anjiang")
        if not scene.checkHiddenPortraits(False, True):
            fail("Revealing the main general did not leave the deputy portrait concealed")
        scene.changePortraits(cai, "ziqiao_heg__han014")
        if not scene.checkPreviews(True, True):
            fail("Revealing both generals did not restore their proper artwork and factions")

        QTest.mouseClick(scene, Qt.RightButton, Qt.NoModifier, center_point(offer))
        QTest.qWait(150)
        preview = choose_from_popup("right-click", sima)
        scene.reply([sima, "ziqiao_heg__jin002"], [], [], False)
        check_offer(sima, "jin", "", f"{sima}.jpg", True)
        if model.property("generals").toVariant()[0] != sima or offer.property("cardFrontSource") != preview:
            fail("Right-click selection did not apply the general and its preview to the offer")
        QTest.qWait(150)
        if scene.property("finishCount") != 1 or scene.property("popup") is not None:
            fail("Right-click popup did not finish and close")

        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(offer))
        long_press_point(scene, center_point(offer))
        QTest.qWait(150)
        preview = choose_from_popup("long press", cai)
        scene.reply([cai, "ziqiao_heg__jin002"], [], [], False)
        check_offer(cai, "han", "qun", cai_guest, False)
        if scene.property("selectedGeneral") != cai or offer.property("cardFrontSource") != preview:
            fail("Long-press selection did not refresh the selected slot with its preview")
        QTest.qWait(150)
        if scene.property("finishCount") != 2 or scene.property("popup") is not None:
            fail("Long-press popup did not finish and close")

        scene.allowOriginalFaction()
        check_offer(cai, "qun", "", cai_guest, False)
        if scene.cardBorder(offer).toVariant() != ["qun"] or scene.detailBorder().toVariant() != ["qun"]:
            fail("The offer and detail must both keep the printed Qun border when guests are inactive")
        if not scene.checkPreviews(True, False):
            fail("Cards with a permitted original faction did not keep their faction with guest artwork")

        QMetaObject.invokeMethod(scene, "disableGuestIllustrations")
        check_offer(cai, "qun", "", f"{cai}.jpg", False)
        if not scene.checkPreviews(False, False):
            fail("The room previews did not restore default artwork and printed factions together")
        if not scene.checkDesktopFactionMarkers():
            fail("Toggling guest artwork changed the desktop role markers or popup portrait badges")
        scene.changePortraits("anjiang", "anjiang")
        if not scene.checkHiddenPortraits(True, True):
            fail("Concealing the generals with guest artwork disabled did not show two dark portraits")

        # Replacement uses the same server refresh as the initial hermit draft.
        ji, zhang = "ziqiao_heg__ys006", "ziqiao_heg__han004"
        box = scene.property("box")
        def button(key):
            return next((x for x in walk(box) if x.objectName() == key and x.isVisible()), None)

        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(offer))
        QTest.qWait(200)
        for i, name in ((0, ji), (1, zhang)):
            QTest.mouseClick(scene, Qt.RightButton, Qt.NoModifier, center_point(scene.card(i)))
            QTest.qWait(150)
            choose_from_popup("debug", name, i)
            scene.reply([ji, zhang if i else "ziqiao_heg__jin002"], [zhang] if i else [], ["ys006"], False)
            QTest.qWait(230)
        assert scene.card(1).property("selectable") and scene.card(1).property("draggable")
        redraw = button("ziqiaoGuestRedraw-1")
        assert redraw and redraw.property("enabled") and redraw.property("text") == "重抽"
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(redraw))
        assert scene.property("request") == f"updatemini,redraw,2,{zhang}"
        scene.reply([ji, cai], [cai], ["ys006"], False)
        QTest.qWait(200)
        assert scene.card(1).property("generalName") == cai
        skill = button("ziqiaoYinshiSlot-0")
        assert skill and skill.isEnabled() and skill.property("text") == "任我"
        QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(skill))
        assert scene.property("request") == "updatemini,yinshi,ys006"
        scene.reply([ji, cai], [], [], True)
        QTest.qWait(100)
        assert button("ziqiaoGuestRedraw-1") is None and button("ziqiaoYinshiSlot-0") is None
        assert button("ziqiaoYinshiWatermark-0").property("text") == "已发动"
        print("PASS: debug assignment, redraw, Renwo and consumed watermark")
        scene.openOverview()
        QTest.qWait(300)
        labels = {item.objectName(): item for item in walk(scene.contentItem())}
        assert labels["ziqiaoGuestToggle"].isVisible() and scene.checkGuestToolbar()
        assert labels["packagePath"].property("text") == "兵情篇"
        assert not labels["ziqiao_hanjin"].property("truncated")
        assert labels["ziqiao_bingqing"].property("text") == "兵情篇"
        assert labels["ziqiao_buchen"].property("text") == "不臣篇"
        if not scene.property("reproducedOffset"):
            fail("Fixture did not place the selected skill tab outside the viewport")
        if not scene.overviewSkillsVisible():
            fail("First catalog skill text is outside the visible tab before switching pages")
        if not scene.checkUpdateNote():
            fail("Recent general update should precede the skills and clear outside its batch")
        colors = {"qun": "#92959a", "han": "#aa832e", "shu": "#c34f37", "wei": "#477cbd", "wu": "#448b50"}
        for name, printed, guests, has_guest_art in (
            ("ziqiao_heg__qunhan026", ["qun", "han"], [], False),
            ("ziqiao_heg__han055", ["han"], ["qun", "shu"], True),
            ("ziqiao_heg__qun001", ["qun"], ["wei", "shu", "wu", "han"], True),
            ("ziqiao_heg__wei013", ["wei"], ["han"], False),  # Simulate missing guest artwork.
        ):
            for show_guests in (False, True, False):
                title = scene.overviewLinkTitle(name, show_guests)
                expected = guests if show_guests and guests else printed
                # Clustered badges expose the actual filename, including the detail resource suffix.
                detail_labels = [k + ".png" if len(expected) >= 3 and k in ("han", "jin") else k for k in expected]
                common = [[colors[faction] for faction in expected], show_guests and has_guest_art]
                expected_cards = [[detail_labels, *common, True], [expected, *common, False]]
                cards = scene.overviewAppearance(name).toVariant()
                if not title.startswith("／".join(expected) + " ") or cards != expected_cards:
                    fail(f"Wrong catalog appearance for {name}, guest preview={show_guests}: {title!r}, {cards!r}")

        # The lobby preview must also work after leaving a room that disabled guests.
        for initial in ("任我客将版", "任我普通版"):
            scene.setProperty("renwoDescription", initial)
            for show_guests in (False, True, False):
                text = scene.overviewLinkTitle("ziqiao_heg__ys006", show_guests)
                if ("任我客将版" if show_guests else "任我普通版") not in text:
                    fail(f"Wrong Renwo description for {initial=}, guest preview={show_guests}: {text!r}")
        print("PASS: Ji Kang's Renwo description follows the ordinary and guest artwork")
        scene.selectDetailTab(1, True)
        QTest.qWait(150)
        if not scene.checkTranscript():
            fail("Missing full-width transcript or unreadable dark theme")
        for guest, title in ((False, "普通称号"), (True, "客将称号")):
            scene.selectDetailTab(0, False)
            scene.overviewLinkTitle("ziqiao_heg__ys006", guest)
            scene.selectDetailTab(2, False)
            QTest.qWait(100)
            if scene.profileTitle() != title:
                fail("Profile title does not match the artwork")
        print("PASS: full-width transcript, dark theme and guest profile")

        if any("font" not in warning.lower() for warning in warnings):
            fail("Unexpected QML diagnostics")
        print("PASS: right-click and long press refresh the portrait, factions and ascension badge in place")
        print("PASS: disabling guest replacements restores the ordinary portrait and faction")
        print("PASS: room portraits, role details, private choices, Ci, compact cards and general: cards share both displays")
        print("PASS: own and opposing desktop portraits keep native role markers without card faction badges")
        print("PASS: catalog faction labels, colors and titles follow the guest toggle and artwork fallback")
        print("PASS: first catalog click shows skill text within the active page without switching tabs")
        print("PASS: room bans, active and inactive guests, wild purple and empty borders")
        print("PASS: native Huyan card keeps three visible health halves across faction bans and restoration")
    finally:
        engine.deleteLater()
        app.processEvents()
        shutil.rmtree(fixture, ignore_errors=True)


if __name__ == "__main__":
    main()
