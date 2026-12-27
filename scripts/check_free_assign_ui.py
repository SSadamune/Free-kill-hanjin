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
    "LunarLtk/Components/UltSkillAnimation.qml",
    "LunarLtk/Pages/InfoPopups/SameConvert.qml",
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
  property var fk: ({ extensions: { qiao: ["qiao_generals"] } })
  function tr(text) {
    if (text === "Same General Convert") return "替换武将";
    if (text === "Show General Detail") return "查看技能";
    return text === ":qiao__skill_ys006_1_plain" ? "任我普通版" : text;
  }
  function hasTranslate(text) { return true }
  function ev(code) {
    if (code === 'json.encode(require("packages.qiao.pkg.qiao_mode.skill_references").catalog())') {
      const generals = ["qiao_heg__qunhan026", "qiao_heg__han055", "qiao_heg__qun001", "qiao_heg__wei013"].map(id =>
        ({ id, title: id, page: "general", commander: { card: "card", label: "card", retinues: [] } }));
      return JSON.stringify({ skills: [], cards: {}, generals });
    }
    if (code === 'require("packages.qiao.pkg.qiao_mode.rules.special_identity").covers')
      return { qiao_heg__weixu_songxian: "qun", qiao_heg__spy_diaochan: "qun" };
    if (code === 'require("packages.qiao.pkg.qiao_mode.rules.guest_factions").guests')
      return { qiao_heg__han055: ["qun", "shu"], qiao_heg__qun001: ["wei", "shu", "wu", "han"],
        qiao_heg__wei013: ["han"] };
    if (code === 'json.encode(require("packages.qiao.pkg.qiao_mode.general_overview").zhenshiRanks())')
      return "{}";
    if (code.startsWith('json.encode(require("packages.qiao.pkg.qiao_mode.general_metadata").detail('))
      return code.includes("qiao_heg__ys006") ? JSON.stringify({ credits: { normal: {}, guest: {} } }) : "null";
    if (code.startsWith("Fk.generals[") && code.endsWith(".qiaoKingdoms)")) {
      if (code.includes('Fk.generals["qiao_heg__weishujin028"]'))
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
    if (dir === "portraitTop/" && ["qiao_heg__qun233", "qiao_guest__qun233"].includes(name))
      return generalsDir + dir + name + ".jpg"
    if (dir === "" && ["qiao_guest__qun012", "qiao_guest__han014", "qiao_guest__han055",
      "qiao_guest__qun001", "qiao_guest__wei007", "qiao_guest__qun233", "qiao_guest__ys006"].includes(name))
      return generalsDir + dir + name + ".jpg"
  }
  function getGeneralCardDir(name) { return ["han", "jin"].includes(name) ? "__KINGDOM_DIR__" : generalCardDir }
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
  function getAllGeneralPack() { return ["qiao_generals", "qiao_identities"] }
  function getGenerals(pack) { return ["qiao_heg__jin001", "qiao_heg__qun012"] }
  function getSameGenerals(name) {
    if (name === "qiao_heg__qun003") return ["qiao_heg__spy_diaochan"];
    if (name === "qiao_heg__spy_diaochan") return ["qiao_heg__qun003"];
    return roomScene?.sameNames?.[name] ?? [];
  }
  function getGeneralData(name) {
    if (name === "qiao_heg__weixu_songxian" || name === "qiao_heg__spy_diaochan")
      return { kingdom: name.endsWith("diaochan") ? "han" : "wei", package: "qiao_identities", subkingdom: "" };
    if (/^qiao_heg__ys00[1-6]$/.test(name))
      return { extension: "qiao", package: "qiao_yinshi", kingdom: "unknown", subkingdom: "" };
    if (name === "qiao_heg__hanjin058") return { kingdom: "han", subkingdom: "jin" };
    if (name === "qiao_heg__qunhan026") return { extension: "qiao", kingdom: "qun", subkingdom: "han" };
    if (name === "qiao_heg__han055") return { extension: "qiao", kingdom: "han", subkingdom: "" };
    if (name === "qiao_heg__qun001") return { extension: "qiao", kingdom: "qun", subkingdom: "" };
    if (name === "qiao_heg__wei013") return { extension: "qiao", kingdom: "wei", subkingdom: "" };
    if (name === "qiao_heg__am_qunweiwu035") return { kingdom: "wild", subkingdom: "" };
    const kingdoms = { qiao_heg__qun012: "qun", qiao_heg__han014: "han" };
    return { kingdom: kingdoms[name] ?? "jin", subkingdom: "" };
  }
  function getGeneralDetail(name) {
    if (name === "qiao_heg__ys006") return Object.assign(getGeneralData(name), {
      hp: 0, maxHp: 0, companions: [], skill: [{name: "qiao__skill_ys006_1", description: "任我客将版"}]
    });
    const skill = name === "qiao_heg__jin001" ? [{name: "示例", description: "技能原文<孤军><br/>".repeat(40)}] : [];
    if (name === "qiao_heg__qunhan026") skill.push({ name: "示例", description: "图鉴技能正文" });
    return Object.assign(getGeneralData(name), { hp: 4, maxHp: 4, companions: [], skill });
  }
  function processPrompt(prompt) { return prompt }
  function chooseGeneralFilter(rule, name, selected) { return !selected.includes(name) }
  function chooseGeneralFeasible() { return true }
  __CARD_FACTORY__
  function createGeneralCardModel(name, values) {
    const hp = name === "qiao_heg__ys005" ? 3 : 0;
    return cardComp.createObject(null, Object.assign({ name, kingdom: getGeneralData(name).kingdom, hp, maxHp: hp }, values));
  }
  function isCompanionWith(first, second) { return false }
}
""",
    "LunarLtk/Models/qmldir": "GeneralCardModel 1.0 GeneralCardModel.qml\n",
    "LunarLtk/Components/qmldir": "GeneralCardItem 1.0 GeneralCardItem.qml\n"
                                  "NativeGeneralCard 1.0 NativeGeneralCard.qml\n"
                                  "UltSkillAnimation 1.0 UltSkillAnimation.qml\n"
                                  "CompactGeneralCardItem 1.0 CompactGeneralCardItem.qml\n"
                                  "CardItem 1.0 CardItem.qml\nPhotoBase 1.0 PhotoBase.qml\nPhoto 1.0 Photo.qml\n",
    "LunarLtk/Components/CompactGeneralCardItem.qml": """import QtQuick
import Fk
Item {
  property var dataModel
  property bool selectable: false
  signal clicked()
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
  property Item photoMask: Item { width: 100; height: 160; x: 20 }
  Item {
    property Item maskSource: photo.photoMask
    property Item source: Item {
      Image { source: SkinBank.getGeneralPicture(photo.general) }
      SkinMedia {}
      Image { source: SkinBank.getGeneralPicture(photo.deputyGeneral) }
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
    "LunarLtk/Pages/InfoPopups/qmldir": "module LunarLtk.Pages.InfoPopups\nSameConvert 1.0 SameConvert.qml\n",
    "LunarLtk/Pages/Popups/qmldir": "GraphicsBox 1.0 GraphicsBox.qml\n",
    # Native overview shell. The extension installs its own skill tab into this loader.
    "LunarLtk/Pages/qmldir": "GeneralsOverview 1.0 GeneralsOverview.qml\n",
    "LunarLtk/Pages/GeneralsOverview.qml": """import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunarLtk
import LunarLtk.Components
Item {
  id: catalog
  property int stat: 0
  property var generals: ["qiao_heg__qunhan026", "qiao_heg__han055", "qiao_heg__qun001", "qiao_heg__wei013"]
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
  ToolBar { contentItem: Item { RowLayout { ToolButton { text: "Revert Selection" } } } }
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
import LunarLtk
import LunarLtk.Components
Item {
  id: detail
  property string general: ""
  GeneralCardItem {
    objectName: "catalogDetailCard"
    dataModel: Ltk.createGeneralCardModel(detail.general || "qiao_heg__qunhan026")
  }
  SwipeView {
    anchors.fill: parent
    anchors.leftMargin: 100
    clip: true
    interactive: false
    Loader { active: SwipeView.isCurrentItem }
    Loader { active: SwipeView.isCurrentItem; sourceComponent: Flickable {} }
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
import QtQuick.Window
import Fk
import Fk.Widgets
import LunarLtk
import LunarLtk.Components
import LunarLtk.Models.Popups
import "__QML_DIR__" as Qiao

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
  readonly property Item first: box?.generalCardList.itemAt(0) ?? null
  readonly property string selectedGeneral: model.result[0] ?? ""
  readonly property alias generalCardPresentation: presentation

  Loader { id: overviewLoader; active: false; sourceComponent: Qiao.QiaoGeneralsOverview {} }

  property bool reproducedOffset: false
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

  function overviewSkillsVisible() {
    const overview = overviewLoader.item;
    const tabs = overview.detailTabs;
    const label = find(overview.skillLoader.item, child => child.objectName === "qiaoSkillReferenceDescription");
    if (!label?.visible || !label.text.includes("图鉴技能正文")) return false;
    const point = label.mapToItem(tabs, 0, 0);
    return tabs.currentIndex === 0 && point.x >= 0 && point.x < tabs.width
      && point.y >= 0 && point.y < tabs.height;
  }

  function overviewLinkTitle(name, showGuests) {
    const overview = overviewLoader.item;
    const toggle = find(overview.toolbarRow, child => child.text === "qiao_guest_illustrations");
    if (toggle.checked !== showGuests) toggle.click();
    overview.detailPage.general = name;
    const pane = find(overview.skillLoader.item, child => child.objectName === "qiaoSkillReferencePane");
    pane.reset();
    const text = find(pane, child => child.objectName === "qiaoSkillReferenceDescription");
    if (name === "qiao_heg__ys006") return text.getText(0, text.length);
    if (!text.text.includes('href="' + name + '"')) return "missing commander link";
    text.linkActivated(name);
    return text.getText(0, text.length);
  }

  Qiao.GeneralCardPresentation {
    id: presentation
    inRoom: true
    enabledInContext: true
    factions: ({
      qiao_heg__qun012: ["han", "qun"], qiao_heg__qunweiwu035: ["wei", "wu"],
      qiao_heg__hanjin058: ["han", "shu"],
    })
  }

  Item {
    id: previews
    x: scene.width + 10
    width: 500
    height: 380

    Photo { id: battlefield; general: "qiao_heg__qun012"; deputyGeneral: "qiao_heg__han014"; role: "qun" }
    Photo { id: opponent; general: "qiao_heg__han014"; deputyGeneral: "qiao_heg__qun012"; role: "han" }
    PhotoBase { id: popupPhoto; general: battlefield.general; deputyGeneral: battlefield.deputyGeneral }
    GeneralCardItem { id: playerDetails; dataModel: Ltk.createGeneralCardModel(battlefield.general) }
    CompactGeneralCardItem { id: compact; dataModel: Ltk.createGeneralCardModel(battlefield.general) }
    CardItem { id: soul; dataModel: ({ known: true, picName: "general:" + battlefield.general }) }
    Qiao.CiPile { id: ci; cardNames: [battlefield.general, battlefield.deputyGeneral] }
    Qiao.QiaoGeneralChoiceBox {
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
    const border = find(card, child => child instanceof Qiao.GuestFactionBorder && child.visible);
    return border ? Array.from(border.factions) : [];
  }

  function detailBorder() { return cardBorder(playerDetails); }

  function overviewAppearance(name) {
    function rendered(card) {
      const border = find(card, child => child instanceof Qiao.GuestFactionBorder && child.visible);
      const badges = find(card, child => child instanceof Qiao.GuestFactionBadges && child.visible);
      const labels = badges?.clustered
        ? badges.children.filter(child => child instanceof Image).map(child => String(child.source).split("/").pop())
        : [card.dataModel.kingdom, card.dataModel.subkingdom].filter(Boolean);
      return [labels, Array.from(border?.colors ?? []), String(card.cardFrontSource).includes("/qiao_guest__")];
    }
    const overview = overviewLoader.item;
    const card = find(overview.detailPage, child => child.objectName === "catalogDetailCard");
    const tile = find(overview.standardGrid, child => child instanceof GeneralCardItem && child.dataModel.name === name);
    return [rendered(card), rendered(tile)];
  }

  function detailColors() {
    const border = find(playerDetails, child => child instanceof Qiao.GuestFactionBorder && child.visible);
    return border ? Array.from(border.colors) : [];
  }

  NativeGeneralCard {
    id: nativeCard
    dataModel: GeneralCardModel { name: "qiao_heg__hanjin058"; kingdom: "han"; subkingdom: "jin"; hp: 3; maxHp: 3 }
    Qiao.GuestCardAppearance {
      card: nativeCard
      inRoom: true
      appearance: presentation.appearanceFor(nativeCard.dataModel.name)
    }
  }

  Component {
    id: catalogProbe
    Qiao.QiaoFreeAssign { dataModel: model; index: 0; visible: false }
  }

  Component {
    id: conversionModel
    ChooseGeneralModel { prompt: "选择"; choiceNum: 2; generals: ["qiao_heg__qun003", "qiao_heg__qun012"] }
  }
  function convertsBothVersions() {
    const selection = conversionModel.createObject(scene);
    selection.initialize();
    const component = Qt.createComponent("LunarLtk.Pages.InfoPopups", "SameConvert");
    let passed = selection.canConvert && !selection.convertDisabled && component.status === Component.Ready;
    for (const name of ["qiao_heg__spy_diaochan", "qiao_heg__qun003"]) {
      if (!passed) break;
      const dialog = component.createObject(scene.contentItem, { dataModel: selection });
      const target = find(dialog, item => item instanceof CompactGeneralCardItem && item.selectable && item.dataModel.name === name);
      if (target) target.clicked();
      passed = !!target && selection.generals[0] === name && selection.generalDict[0].name === name;
      dialog.destroy();
    }
    selection.destroy();
    return passed;
  }

  function catalogScopeCorrect() {
    const catalog = catalogProbe.createObject(scene.contentItem);
    const names = ["qiao_heg__qun003", "qiao_heg__spy_diaochan"];
    const previous = model.extraData;
    catalog.showGenerals(names);
    const unrestricted = catalog.packageGroups.some(group => group.includes("qiao_identities")) && catalog.generals.length === 2;
    model.extraData = Object.assign({}, previous, { excludedPack: "qiao_identities" });
    catalog.showGenerals(names);
    const filtered = !catalog.packageGroups.some(group => group.includes("qiao_identities"))
      && catalog.generals.length === 1 && catalog.generals[0] === names[0];
    catalog.destroy();
    model.extraData = previous;
    return unrestricted && filtered;
  }

  function showIdentityCard(name, kingdom, hp) {
    presentation.factions = Object.assign({}, presentation.factions, { [name]: [kingdom] });
    nativeCard.dataModel.name = name;
    nativeCard.dataModel.maxHp = hp;
    nativeCard.dataModel.hp = hp;
  }

  Loader {
    id: animationProbe
    anchors.fill: parent
    active: false
    property string general
    sourceComponent: UltSkillAnimation { generalName: animationProbe.general }
  }

  function playIdentityAnimation(general, skill) {
    animationProbe.general = general;
    animationProbe.active = true;
    animationProbe.item.loadData({ general: general, skillName: skill });
  }

  function identityAnimationVisible(general, skill) {
    const card = find(animationProbe.item, item => item instanceof GeneralCardItem);
    const title = find(animationProbe.item, item => item instanceof Text && item.text === Lua.tr(skill));
    const visible = card?.dataModel.name === general && card.portraitReady && card.opacity > 0
      && title !== null && title.opacity > 0;
    animationProbe.active = false;
    return visible;
  }

  function spyBadgeRows() {
    const rows = [];
    function scan(item) {
      if (item instanceof Text && item.visible && (item.text === "假" || item.text === "真")) {
        const icon = item.parent.children.find(child => child instanceof Image);
        const pos = item.parent.mapToItem(nativeCard, 0, 0);
        rows.push([item.text, pos.x, pos.y, icon?.status === Image.Ready && icon.paintedWidth > 0]);
      }
      for (const child of item.children) scan(child);
    }
    scan(nativeCard);
    return rows;
  }

  function identityArtworkReady(name) {
    const badge = find(nativeCard, item => item instanceof Image && item.visible
      && String(item.source).endsWith("/" + name + ".png") && item.status === Image.Ready);
    return badge !== null && badge.paintedWidth > 0;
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
    const art = "/" + (on ? battlefield.general.replace("qiao_heg__", "qiao_guest__") : battlefield.general) + ".jpg";
    const guestArt = source => String(source).includes("/qiao_guest__");
    const correct = card => card && card.dataModel.kingdom === faction
      && String(card.cardFrontSource).endsWith(art) && guestArt(card.cardFrontSource) === on;
    const ciCard = find(ci, child => child.objectName === "qiaoCiCard");
    const secondCi = find(ci, child => child.objectName === "qiaoCiCard" && child.index === 1);
    const privateCard = find(privateChoice, child => child.generalName === battlefield.general);
    const compactBadge = find(compact, child => child.source?.toString().endsWith("/" + faction));
    const soulBadge = find(soul, child => child.source?.toString().endsWith("/" + faction));
    const portrait = battlefield.children.filter(child => child.objectName === "qiaoGuestPortrait");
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
    return battlefield.children.filter(child => child.objectName === "qiaoGuestPortrait").map(child => {
      const rect = child.art.sourceClipRect;
      return rect.width === 0 ? 0 : rect.x + rect.width / 2;
    });
  }

  function groupPortraits() {
    return battlefield.children.filter(child => child.objectName === "qiaoGuestPortrait").map(child => {
      const item = child.art.children.find(c => c instanceof Loader)?.item;
      if (!item) return [];
      const detail = find(item, child => child.objectName === "qiaoPortraitDetail" && child.source != "");
      const top = detail?.status === Image.Ready ? String(detail.source).split("/").slice(-2).join("/") : "";
      return [String(item.source).split("/").pop(), item.frames.length, item.frames[0][0], top];
    });
  }

  function pairDirections() {
    return battlefield.children.filter(child => child.objectName === "qiaoGuestPortrait").map(child => {
      const [upper, lower] = child.frames;
      return [Math.sign(upper[0] - lower[0]), Math.sign(upper[4])];
    });
  }

  function checkDesktopFactionMarkers() {
    const cardBadge = photo => find(photo, child => child instanceof Qiao.GuestFactionBadges && child.visible);
    const roleBadge = photo => find(photo, child => child.objectName === "nativeRoleBadge" && child.visible
      && String(child.source).endsWith("/" + photo.role));
    return !cardBadge(battlefield) && !cardBadge(opponent) && !!roleBadge(battlefield) && !!roleBadge(opponent)
      && !!cardBadge(popupPhoto);
  }

  function checkHiddenPortraits(main, deputy) {
    const portraits = battlefield.children.filter(child => child.objectName === "qiaoGuestPortrait");
    return portraits.length === 2 && [main, deputy].every((hidden, index) => {
      const portrait = portraits[index];
      return String(portrait.art.source).endsWith("/anjiang.jpg") === hidden
        && (portrait.appearance.factions.length === 0) === hidden;
    });
  }

  function allowOriginalFaction() {
    presentation.factions = { qiao_heg__qun012: ["qun"] };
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
    generals: ["qiao_heg__qun012", "qiao_heg__jin002"]
    choiceNum: 2
    hegemony: true
    prompt: "选择主将与副将"
    extraData: ({
      freeAssign: true,
      guestIllustrations: true,
      offers: ["qiao_heg__qun012", "qiao_heg__jin002"],
      guests: [],
      guestFactions: { qiao_heg__qun012: ["han", "qun"] },
      ascensions: { qiao_heg__jin001: true }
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
    box = component.createObject(scene, { dataModel: model })
    box.shown()
  }
}
"""


def write_fixture(root, *, card_factory=""):
    imports = root / "imports"
    for rel, text in FIXTURE_PARTS.items():
        path = imports / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        text = text.replace("__GENERALS_DIR__", (ROOT / "image/generals").as_uri() + "/")
        text = text.replace("__RUNTIME__", RUNTIME_ROOT.as_uri())
        text = text.replace("__CARD_FACTORY__", card_factory)
        text = text.replace("__CARD_DIR__", (RUNTIME_ROOT / "image/card/general").as_uri() + "/")
        text = text.replace("__KINGDOM_DIR__", (ROOT / "image/kingdom").as_uri() + "/")
        text = text.replace("__HIDDEN_PORTRAIT__",
                            (RUNTIME_ROOT / "packages/standard/image/generals/anjiang.jpg").as_uri())
        path.write_text(text, encoding="utf-8")
    for rel in RUNTIME_FILES:
        shutil.copyfile(RUNTIME_ROOT / rel, imports / rel)
    # Keep the native health and faction delegates intact beside the gesture fixture.
    shutil.copyfile(RUNTIME_ROOT / "LunarLtk/Components/GeneralCardItem.qml",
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
    fixture = Path(tempfile.mkdtemp(prefix="qiao-free-assign-"))
    try:
        write_fixture(fixture)
        engine.addImportPath(str(fixture / "imports"))
        source = (ROOT / "pkg/qiao_mode/qml/GuestRedrawBox.qml").resolve().as_uri()
        engine.loadData(MAIN_QML.replace("__SOURCE__", source)
                        .replace("__QML_DIR__", (ROOT / "pkg/qiao_mode/qml").as_uri()).encode(),
                        QUrl.fromLocalFile(str(fixture / "main.qml")))
        if not engine.rootObjects():
            raise RuntimeError("QML failed to load: " + repr(warnings))
        scene = engine.rootObjects()[0]
        QTest.qWait(200)
        offer = scene.property("first")
        model = scene.property("model")

        def fail(message):
            raise AssertionError(message + "\nQML diagnostics:\n" + "\n".join(warnings[-20:]))

        def choose_from_popup(label, name):
            popup = scene.property("popup")
            if popup is None:
                fail("The %s entry did not create a popup" % label)
            if "QiaoFreeAssign" not in popup.metaObject().className():
                fail("The %s entry created %s, expected QiaoFreeAssign" %
                     (label, popup.metaObject().className()))
            params = scene.property("popupParams").toVariant()
            if params["index"] != 0:
                fail("The %s entry opened the wrong slot: %r" % (label, params["index"]))
            if label == "right-click" and not scene.catalogScopeCorrect():
                fail("Free-assignment package or same-name search includes an excluded general")
            packages = visible_of_type(popup, "ItemDelegate")
            if not packages:
                fail("The %s popup has no package delegate" % label)
            QTest.mouseClick(scene, Qt.LeftButton, Qt.NoModifier, center_point(packages[0]))
            QTest.qWait(400)
            card = next((item for item in visible_of_type(popup, "QiaoGeneralCard")
                         if item.property("dataModel").property("name") == name), None)
            if card is None:
                fail("The %s popup did not show %s" % (label, name))
            preview = card.property("cardFrontSource")
            if not QMetaObject.invokeMethod(card, "clicked"):
                fail(f"Could not activate the {label} popup's delegate for {name}")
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
            badge = next((item for item in walk(offer) if item.objectName() == "qiaoAscensionBadge"), None)
            if badge is None or badge.isVisible() != ascension:
                fail("Wrong ascension badge on the offer for " + name)

        if offer is None:
            fail("Missing candidate card")
        cai = "qiao_heg__qun012"
        cai_guest = "qiao_guest__qun012.jpg"
        sima = "qiao_heg__jin001"
        for name, expected in (
            ("qiao_heg__han014", ["han"]),
            ("qiao_heg__weishujin028", ["wei", "shu", "jin"]),
        ):
            actual = scene.previewFactions(name).toVariant()
            if actual != expected:
                fail(f"Wrong printed factions for {name}: {actual}, expected {expected}")
        check_offer(cai, "han", "qun", cai_guest, False)
        if scene.cardBorder(offer).toVariant() != ["han", "qun"]:
            fail("An active guest must have a border in just its allowed factions")
        for name, border in (
            ("qiao_heg__hanjin058", ["han", "shu"]),  # Huyan: Jin and Qun banned
            ("qiao_heg__qunweiwu035", ["wei", "wu"]),  # Ordinary card, Qun banned
            ("qiao_heg__am_qunweiwu035", ["wild"]),   # Original: its own wild border
        ):
            scene.changePortraits(name, "anjiang")
            actual = scene.detailBorder().toVariant()
            if actual != border:
                fail(f"Wrong detail border for {name}: {actual}, expected {border}")
        if scene.detailColors().toVariant() != ["#5a2b73"]:
            fail("The wild-exclusive general must use the dark purple border")
        huyan = "qiao_heg__hanjin058"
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
        for name, printed, frame, hp, rebel in (
            ("qiao_heg__reb_wei211", "wei", "wei", 3, True),
            ("qiao_heg__reb_qun001", "qun", "qun", 3, True),
            ("qiao_heg__weixu_songxian", "wei", "qun", 4, False),
            ("qiao_heg__spy_diaochan", "han", "qun", 3, False),
        ):
            scene.showIdentityCard(name, printed, hp)
            QTest.qWait(250)
            labels, border, max_hp, halves = scene.nativeCardState().toVariant()
            if labels != ([] if rebel else [frame, printed]) or border != [frame] or max_hp != hp:
                fail(f"Unexpected identity card {name}: {labels}, {border}, {max_hp}")
            if rebel != scene.identityArtworkReady(name):
                fail(f"Unexpected identity badge on {name}")
            if scene.spyBadgeRows().toVariant() != ([] if rebel else [["假", 1, 1, True], ["真", 1, 14, True]]):
                fail(f"Missing or misplaced identity labels on {name}")
        scene.showIdentityCard("anjiang", "", 3)
        QTest.qWait(80)
        if scene.spyBadgeRows().toVariant():
            fail("Hidden general exposes spy affiliations")
        print("PASS: both rebel totems, both spies' labeled cover/true factions and hidden-card privacy")
        for general, skill in (("qiao_heg__reb_wei211", "qiao_rebel_invite"),
                               ("qiao_heg__spy_diaochan", "qiao_spy_revealed")):
            scene.playIdentityAnimation(general, skill)
            QTest.qWait(400)
            if not scene.identityAnimationVisible(general, skill):
                fail(f"Native limited-skill animation did not show {general} and {skill}")
        print("PASS: native limited-skill animations show the public general and identity title")
        if not scene.convertsBothVersions():
            fail("Native same-name popup could not switch both Diaochan versions")
        print("PASS: native same-name popup switches both Diaochan versions in the offered slot")
        scene.setRoomFactions(huyan, ["han", "shu"], True)
        cao, zhen = "qiao_heg__am_wei077", "qiao_heg__wei007"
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
        duo, trio = "qiao_heg__jin037", "qiao_heg__qun233"
        cheng = ["qiao_heg__jin037.jpg", 2, 198, ""]
        yuan = ["qiao_heg__qun233.jpg", 3, 216, "portraitTop/qiao_heg__qun233.jpg"]
        guest_yuan = ["qiao_guest__qun233.jpg", 3, 130, "portraitTop/qiao_guest__qun233.jpg"]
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
            ("qiao_heg__qun005", "qiao_heg__jin027", [[1, 1], [1, 1]]),
            ("qiao_heg__shuwu071", "qiao_heg__weiqun112", [[-1, -1], [-1, -1]]),
        ):
            scene.changePortraits(main, deputy)
            actual = scene.pairDirections().toVariant()
            if actual != expected:
                fail(f"Wrong head order or seam for {main}/{deputy}: {actual}")
        print("PASS: two- and three-person portraits follow the source, head order and diagonal")
        print("PASS: dual portrait framing follows guest art, fallback, swaps, concealment and single generals")
        scene.changePortraits(cai, "qiao_heg__han014")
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
        scene.changePortraits(cai, "qiao_heg__han014")
        if not scene.checkPreviews(True, True):
            fail("Revealing both generals did not restore their proper artwork and factions")

        QTest.mouseClick(scene, Qt.RightButton, Qt.NoModifier, center_point(offer))
        QTest.qWait(150)
        preview = choose_from_popup("right-click", sima)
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

        scene.openOverview()
        QTest.qWait(300)
        if not scene.property("reproducedOffset"):
            fail("Fixture did not place the selected skill tab outside the viewport")
        if not scene.overviewSkillsVisible():
            fail("First catalog skill text is outside the visible tab before switching pages")
        colors = {"qun": "#92959a", "han": "#aa832e", "shu": "#c34f37", "wei": "#477cbd", "wu": "#448b50"}
        for name, printed, guests, has_guest_art in (
            ("qiao_heg__qunhan026", ["qun", "han"], [], False),
            ("qiao_heg__han055", ["han"], ["qun", "shu"], True),
            ("qiao_heg__qun001", ["qun"], ["wei", "shu", "wu", "han"], True),
            ("qiao_heg__wei013", ["wei"], ["han"], False),  # Simulate missing guest artwork.
        ):
            for show_guests in (False, True, False):
                title = scene.overviewLinkTitle(name, show_guests)
                expected = guests if show_guests and guests else printed
                expected_card = [expected, [colors[faction] for faction in expected], show_guests and has_guest_art]
                cards = scene.overviewAppearance(name).toVariant()
                if not title.startswith("／".join(expected) + " ") or cards != [expected_card, expected_card]:
                    fail(f"Wrong catalog appearance for {name}, guest preview={show_guests}: {title!r}, {cards!r}")

        for show_guests in (False, True, False):
            text = scene.overviewLinkTitle("qiao_heg__ys006", show_guests)
            if ("任我客将版" if show_guests else "任我普通版") not in text:
                fail(f"Wrong Renwo description for guest preview={show_guests}: {text!r}")
        print("PASS: Ji Kang's Renwo description follows the ordinary and guest artwork")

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
