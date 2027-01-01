// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls
import QtQuick.Templates as T
import QtQuick.Layouts

import Fk
import LunarLtk
import LunarLtk.Pages
import LunarLtk.Components as Components
import "SkillReferenceLinks.js" as SkillLinks
import "GeneralCredits.js" as Credits

GeneralsOverview {
  id: overview

  property GridView standardGrid: null
  property RowLayout toolbarRow: null
  property T.AbstractButton guestToggle: null
  GeneralDetailTabs { id: details }
  readonly property alias generalDetailPopup: details.popup
  readonly property alias detailPage: details.page
  readonly property alias detailTabs: details.tabs
  readonly property Loader skillLoader: detailTabs?.itemAt(0) ?? null
  readonly property Flickable audioPage: detailTabs?.itemAt(1)?.item ?? null
  // 只取台词页最外层布局。外置核心每个播放按钮里也有 ColumnLayout。
  readonly property Item audioLayout: audioPage?.contentItem.children.find(child =>
    child instanceof ColumnLayout || child instanceof GridLayout) ?? null
  readonly property Flickable statsPage: detailTabs?.itemAt(2)?.item ?? null
  readonly property color detailInk: detailPage?.cardInkColor ?? Config.inkColor
    ?? (Config.darkMode ? "#f4f4f5" : "#292620")
  readonly property var detailColumn: detailPage?.children.find(item => item instanceof ColumnLayout
    && item.children.some(child => child instanceof Components.GeneralCardItem))
  readonly property var summaryText: detailColumn?.children.find(item => item instanceof Text) ?? null
  readonly property string detailName: detailPage?.general ?? ""
  readonly property var metadata: {
    if (!detailName.startsWith("ziqiao_heg__")) return null;
    const key = JSON.stringify(detailName);
    return JSON.parse(Lua.ev(
      `json.encode(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.general_metadata").detail(${key}))`) ?? "null");
  }
  readonly property bool guestFace: !!metadata?.credits?.guest
    && !!guestPresentation.appearanceFor(detailName).picture
  readonly property bool showingGuests: !!guestToggle?.checked && stat === 0
  readonly property var registeredGuests: showingGuests
    ? (Lua.ev('require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions").guests') ?? ({})) : ({})
  readonly property var zhenshiRanks: JSON.parse(Lua.ev(
    'json.encode(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.general_overview").zhenshiRanks())') ?? "{}")

  function sortZhenshi() {
    const names = Array.from(generals ?? []);
    if (!names.length || !names.every(name => zhenshiRanks[name] > 0)) return;
    const sorted = names.slice().sort((first, second) => zhenshiRanks[first] - zhenshiRanks[second]);
    if (sorted.some((name, index) => name !== names[index])) generals = sorted;
  }

  onGeneralsChanged: sortZhenshi()

  function packageTitle(key) {
    const title = Lua.tr(key);
    return key === "ziqiao_bingqing" || key === "ziqiao_buchen" ? title.replace(/^君临天下·/, "") : title;
  }

  // 列表滚动、切换大包时原生委托会重建。只改对应行，不改包名翻译和查询键。
  function watchPackageLists(item) {
    for (const child of item.children) {
      if (child instanceof ListView) {
        packageLabels.createObject(child, { target: child.contentItem });
      } else if (!(child instanceof GridView || child instanceof RowLayout || child instanceof T.Control)) {
        watchPackageLists(child);
      }
    }
  }

  Component {
    id: packageLabels
    Connections {
      function updateLabels() {
        for (const row of target?.children ?? []) {
          const key = row.name ?? row.modelData;
          if (key !== "ziqiao_hanjin" && key !== "ziqiao_bingqing" && key !== "ziqiao_buchen") continue;
          const label = SkillLinks.findChild(row, child => child instanceof Text && child.text === Lua.tr(key));
          if (!label) continue;
          if (key === "ziqiao_hanjin") {
            label.fontSizeMode = Text.HorizontalFit;
            label.minimumPixelSize = 9;
          } else {
            label.text = packageTitle(key);
          }
        }
      }
      Component.onCompleted: Qt.callLater(updateLabels)
      function onChildrenChanged() { Qt.callLater(updateLabels); }
    }
  }

  Component {
    id: toolbarButton
    ToolButton {}
  }

  function placeGuestToggle(revert) {
    if (!(revert?.parent instanceof RowLayout)) return;
    toolbarRow = revert.parent;
    // 内置核心没有 MButton，按同一行的原生按钮选择组件。
    const modern = "variant" in revert && "iconName" in revert
      ? Qt.createComponent("Fk.Widgets", "MButton") : null;
    const component = modern?.status === Component.Ready ? modern : toolbarButton;
    guestToggle = component.createObject(toolbarRow, {
      objectName: "ziqiaoGuestToggle",
      visible: Qt.binding(() => !!overview.standardGrid && overview.stat === 0),
      checkable: true,
      text: Qt.binding(() => Lua.tr("ziqiao_guest_illustrations")),
    });
    if (!guestToggle) return;
    if (component === modern) {
      guestToggle.size = Qt.binding(() => revert.size);
      guestToggle.variant = Qt.binding(() => guestToggle.checked ? "gold" : "ghost");
      guestToggle.iconName = Qt.binding(() => guestToggle.checked ? "check" : "users");
    } else {
      guestToggle.font.pixelSize = Qt.binding(() => revert.font.pixelSize);
    }
    const controls = Array.from(toolbarRow.children);
    const current = controls.indexOf(guestToggle);
    if (current < 0 || controls[current + 1] === revert) return;
    controls.splice(current, 1);
    controls.splice(controls.indexOf(revert), 0, guestToggle);
    toolbarRow.children = controls;
  }

  // 外置核心标题栏还显示当前分包。搜索和筛选时保留原生提示。
  Binding {
    target: overview.toolbarRow?.children.find(child => child instanceof Text && child.elide === Text.ElideRight) ?? null
    when: !!target && "currentModName" in overview && overview.currentModName === "ziqiao_hanjin"
      && !!overview.currentPkgName && !overview.activeSearchKeyword && !overview.hasActiveFilter
    property: "text"
    value: "currentPkgName" in overview && overview.currentPkgName ? packageTitle(overview.currentPkgName) : ""
  }

  Component.onCompleted: {
    // 内置核心用 ToolBar，外置核心把标题行和网格分别嵌在右栏中。
    const revert = SkillLinks.findChild(overview, child =>
      child instanceof T.AbstractButton && child.text === Lua.tr("Revert Selection"));
    placeGuestToggle(revert);
    watchPackageLists(overview);
    standardGrid = SkillLinks.findChild(overview, child => child instanceof GridView);
    guestPresentation.watch(standardGrid);
    details.attach(overview);
  }

  Binding {
    target: overview.skillLoader
    property: "sourceComponent"
    value: linkedSkillTab
    when: !!overview.skillLoader && !!overview.detailPage?.general
      && Ltk.getGeneralData(overview.detailPage.general).extension === "ziqiao_hanjin"
  }

  onDetailPageChanged: guestPresentation.watch(detailPage)
  onDetailNameChanged: {
    if (metadata && audioPage) audioPage.contentY = 0;
  }

  readonly property var profile: {
    if (!metadata) return [];
    const data = Ltk.getGeneralData(detailName);
    const key = "#" + detailName;
    const title = Lua.tr(key);
    return Credits.profile(metadata.credits, guestFace, data.package,
      title === key ? "" : title, data.hidden, key => Lua.tr(key));
  }

  Binding {
    target: overview.summaryText
    property: "text"
    when: !!overview.summaryText && !!overview.metadata
    value: Credits.summary(overview.profile)
  }

  // 0.5.28 将原左栏移到数据页，切将时原生 update() 会重建该页。
  onStatsPageChanged: Qt.callLater(refreshProfile)
  onProfileChanged: Qt.callLater(refreshProfile)
  function refreshProfile() {
    if (!statsPage || !profile.length) return;
    if ("profileKvs" in statsPage) {
      statsPage.profileKvs = profile;
    } else if (typeof statsPage.generalCredits === "function") {
      // 内置核心将署名和战绩放在同一富文本内，只替换开头的署名段。
      const body = statsPage.contentItem.children.find(child => child instanceof TextEdit);
      if (!body) return;
      const end = body.getText(0, body.length).indexOf("技能描述全字符数");
      if (end < 0) return;
      body.remove(0, end);
      body.insert(0, Credits.summary(profile) + "<br><br>");
    }
  }

  Binding {
    target: overview.audioPage?.contentItem.children.find(child =>
      child instanceof Text && child.text === "该武将暂无配音台词") ?? null
    property: "visible"
    when: !!target && !!overview.metadata && !!overview.audioLayout
    value: false
  }

  // The native tab only creates play buttons for real sound files. Append
  // selectable text to its layout without replacing its loader or buttons.
  TextEdit {
    objectName: "ziqiaoGeneralTranscript"
    parent: overview.metadata ? overview.audioLayout : null
    visible: !!parent
    Layout.fillWidth: true
    Layout.minimumWidth: 0
    Layout.columnSpan: parent instanceof GridLayout ? parent.columns : 1
    Layout.preferredWidth: 1
    Layout.preferredHeight: implicitHeight + 10
    readOnly: true
    selectByMouse: true
    wrapMode: TextEdit.Wrap
    textFormat: TextEdit.RichText
    font.pixelSize: 17
    color: overview.detailInk
    text: parent && overview.metadata ? Credits.transcript(overview.metadata, overview.guestFace, Config.darkMode) : ""
  }

  GeneralCardPresentation {
    id: guestPresentation
    detailCard: overview.detailName && Ltk.getGeneralData(overview.detailName).extension === "ziqiao_hanjin"
      ? SkillLinks.findChild(overview.detailPage, child => child instanceof Components.GeneralCardItem)
      : null
    enabledInContext: overview.showingGuests
    registeredGuests: overview.registeredGuests
  }

  Component {
    id: linkedSkillTab

    Flickable {
      id: skillViewport
      clip: true
      contentHeight: skillPane.y + skillPane.height
      ScrollBar.vertical: ScrollBar {}

      // The overview calls update() on the active tab after a general change.
      // The linked view reads the general directly through its bindings.
      function update() { contentY = 0; }

      // 外置核心从「最近上新」进入时，详情页提供本批次逐将说明。
      Text {
        id: updateNote
        objectName: "ziqiaoGeneralUpdateNote"
        readonly property var group: overview.detailPage?.updateGroup
        readonly property string description: group?.descriptions?.[overview.detailName] ?? ""
        visible: !!description && !skillPane.currentPage
        width: skillViewport.width - 8
        x: 4
        text: description ? [group.date, group.label, description].join("　") : ""
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        color: Config.accentColor
        font.pixelSize: Config.uiFontSize(13)
        font.weight: Font.DemiBold
      }

      SkillReferencePane {
        id: skillPane
        viewport: skillViewport
        generalCardPresentation: guestPresentation
        width: skillViewport.width - 4
        x: 2
        y: updateNote.visible ? updateNote.height + 8 : 0
        active: visible && overview.visible && overview.generalDetailPopup.visible
        referenceKey: overview.detailPage?.general ?? ""
        textColor: overview.detailInk
        darkBackground: Config.darkMode
        rootText: (catalog, theme) => {
          const name = skillPane.referenceKey;
          if (!name) return "";
          const detail = Ltk.getGeneralDetail(name);
          if (name === "ziqiao_heg__ys006") {
            // 图鉴按当前牌面预览两版〖任我〗，不沿用上一间房的客将设置。
            const renwo = detail.skill.find(skill => skill.name === "ziqiao__skill_ys006_1");
            if (renwo) renwo.description = Lua.tr(":" + renwo.name + (overview.guestFace ? "" : "_plain"));
          }
          const groups = [{ name, detail }];
          return SkillLinks.generalText(catalog, theme, groups, key => Lua.tr(key), false);
        }
      }
    }
  }

}
