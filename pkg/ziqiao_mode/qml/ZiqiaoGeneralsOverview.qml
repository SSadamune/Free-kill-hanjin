// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls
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
  GeneralDetailTabs { id: details }
  readonly property alias generalDetailPopup: details.popup
  readonly property alias detailPage: details.page
  readonly property alias detailTabs: details.tabs
  readonly property Loader skillLoader: detailTabs?.itemAt(0) ?? null
  readonly property Flickable audioPage: detailTabs?.itemAt(1)?.item ?? null
  readonly property var audioLayout: SkillLinks.findChild(audioPage?.contentItem,
    child => child instanceof ColumnLayout)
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
  readonly property bool showingGuests: guestToggle.checked && stat === 0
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

  function placeGuestToggle() {
    if (!toolbarRow) return;
    const controls = Array.from(toolbarRow.children);
    const revert = controls.find(child => child instanceof ToolButton && child.text === Lua.tr("Revert Selection"));
    const current = controls.indexOf(guestToggle);
    if (!revert || current < 0 || controls[current + 1] === revert) return;
    controls.splice(current, 1);
    controls.splice(controls.indexOf(revert), 0, guestToggle);
    toolbarRow.children = controls;
  }

  Component.onCompleted: {
    // The registered overview does not expose its toolbar or card grid.
    const bar = children.find(child => child instanceof ToolBar);
    toolbarRow = bar?.contentItem.children.find(child => child instanceof RowLayout) ?? null;
    Qt.callLater(placeGuestToggle);
    standardGrid = children.find(child => child instanceof GridView) ?? null;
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

  Binding {
    target: overview.summaryText
    property: "text"
    when: !!overview.summaryText && !!overview.metadata
    value: {
      if (!overview.metadata) return "";
      const data = Ltk.getGeneralData(overview.detailName);
      const key = "#" + overview.detailName;
      const title = Lua.tr(key);
      return Credits.summary(overview.metadata.credits, overview.guestFace, data.package,
        title === key ? "" : title, data.hidden, key => Lua.tr(key));
    }
  }

  // The native tab only creates play buttons for real sound files. Append
  // selectable text to its layout without replacing its loader or buttons.
  TextEdit {
    objectName: "ziqiaoGeneralTranscript"
    parent: overview.metadata ? overview.audioLayout : null
    visible: !!parent
    Layout.fillWidth: true
    Layout.minimumWidth: 0
    Layout.preferredWidth: 1
    Layout.preferredHeight: implicitHeight + 10
    readOnly: true
    selectByMouse: true
    wrapMode: TextEdit.Wrap
    textFormat: TextEdit.RichText
    font.pixelSize: 17
    color: "#292620"
    text: parent && overview.metadata ? Credits.transcript(overview.metadata, overview.guestFace) : ""
  }

  GeneralCardPresentation {
    id: guestPresentation
    detailCard: overview.detailName && Ltk.getGeneralData(overview.detailName).extension === "ziqiao_hanjin"
      ? (overview.detailColumn?.children.find(child => child instanceof Components.GeneralCardItem) ?? null)
      : null
    enabledInContext: overview.showingGuests
    registeredGuests: overview.registeredGuests
  }

  Component {
    id: linkedSkillTab

    Flickable {
      id: skillViewport
      clip: true
      contentHeight: skillPane.height
      ScrollBar.vertical: ScrollBar {}

      // The overview calls update() on the active tab after a general change.
      // The linked view reads the general directly through its bindings.
      function update() {}

      SkillReferencePane {
        id: skillPane
        viewport: skillViewport
        generalCardPresentation: guestPresentation
        width: skillViewport.width - 4
        x: 2
        active: visible && overview.visible && overview.generalDetailPopup.visible
        referenceKey: overview.detailPage?.general ?? ""
        textColor: "#292620"
        darkBackground: false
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

  ToolButton {
    id: guestToggle
    parent: overview.toolbarRow
    visible: !!overview.toolbarRow && !!overview.standardGrid
    enabled: overview.stat === 0
    checkable: true
    text: Lua.tr("ziqiao_guest_illustrations")
    font.pixelSize: 20
  }

}
