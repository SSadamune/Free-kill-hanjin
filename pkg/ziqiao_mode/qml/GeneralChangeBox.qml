// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls
import Fk
import Fk.Components.Common
import LunarLtk
import LunarLtk.Components
import LunarLtk.Pages.Popups
import "SkillReferenceLinks.js" as Links
import "DebugSearch.js" as Search

GraphicsBox {
  id: root

  property bool cancelable: true
  property bool aiReplacement: false
  property bool searchable: false
  property var refreshState: null
  property var actions: []
  property var skillChoices: null
  readonly property var availableActions: skillChoices ? (skillChoices[selectedName] ?? []) : actions
  required property var candidates
  required property string prompt
  // Keep the recorded request shape. The card reads the room presentation.
  required property bool guestIllustrations
  required property var guestFactions
  property var personalFactions: ({})
  required property var commanderDetails
  required property string partner
  required property bool isDeputy

  property string selectedName: ""
  property string previewName: ""
  readonly property int columns: Math.min(candidates.length, 7,
    Math.max(1, Math.floor(((parent?.width ?? 740) - 44) / 104)))

  title.text: searchable ? "" : Ltk.processPrompt(prompt)
  width: Math.max(skillChoices ? 510 : refreshState ? 360 : 300, columns * 104 + 44)
  height: grid.height + grid.anchors.topMargin + 60

  function matchesPartner(name) {
    return partner !== "" && Ltk.isCompanionWith(name, partner);
  }

  function descriptionFor(name) {
    if (!name) return "";
    const detail = Ltk.getGeneralDetail(name);
    const factions = personalFactions[name] ?? Ltk.roomScene?.generalCardPresentation?.appearanceFor(name).factions ?? [detail.kingdom];
    let text = "<b>" + factions.map(faction => Links.nameText(Lua.tr(faction))).join("／")
      + " " + Links.nameText(Lua.tr(name)) + "</b>";
    if (detail.headnote) text += "<br/>" + Lua.tr(detail.headnote);
    if (detail.companions.length > 0) {
      text += "<br/><b>" + Lua.tr("Companions") + "</b>　"
        + Array.from(detail.companions, companion => Links.nameText(Lua.tr(companion))).join("、");
    }
    if (matchesPartner(name)) text += "<br/>" + Lua.tr("ziqiao_change_general-companion");
    const commander = commanderDetails[name];
    if (commander) text += "<br/><b>" + Lua.tr("ziqiao_change_general-commander") + "</b>　" + commander;
    for (const skill of detail.skill) {
      text += "<br/><b>" + Links.nameText(Lua.tr(skill.name)) + "</b>　" + skill.description;
    }
    if (detail.endnote) text += "<br/>" + Lua.tr(detail.endnote);
    return text;
  }

  // Keep the catalog independent of the input so typing doesn't repeat Lua lookups.
  readonly property var catalog: searchable ? candidates.map(id => {
    const data = Ltk.getGeneralData(id);
    const display = Ltk.roomScene?.generalCardPresentation;
    const printed = data.subkingdom && display ? display.printedFactions(id) : [data.kingdom, data.subkingdom];
    const factions = printed.concat(display?.factions?.[id] ?? []).filter(Boolean)
      .map(key => key === "wild" ? "野心家" : Lua.tr(key));
    if (factions.includes("野心家")) factions.push("野");
    const prefix = data.prefix ? Lua.tr(data.prefix) : "";
    return {
      id, name: Lua.tr(id).toLowerCase(), factions, fish: data.maxHp,
      pack: (Lua.tr(data.package) + " " + prefix + "包").toLowerCase(),
    };
  }) : []
  readonly property var filtered: !searchable || !search.text.trim() ? candidates :
    search.predicate ? catalog.filter(entry => search.predicate(term => Search.matchesGeneral(entry, term)))
      .map(entry => entry.id) : []

  Text {
    visible: root.searchable
    anchors.left: parent.left
    anchors.leftMargin: 16
    anchors.right: search.left
    anchors.rightMargin: 8
    anchors.verticalCenter: search.verticalCenter
    text: "变更  ·  " + root.filtered.length + " 名"
    font.pixelSize: root.width < 500 ? 15 : 18
    color: "#f4dfa7"
    elide: Text.ElideRight
  }
  DebugSearchField {
    id: search
    objectName: "debugGeneralSearch"
    visible: root.searchable
    width: Math.min(root.width - 148, 350)
    placeholderText: "武将名、势力、分包、阴阳鱼数，可用 & | ( )"
    example: "(魏 | 蜀) & 标准包 & 4鱼\n武将名:魏延 | 势力:吴"
    onTextChanged: {
      root.selectedName = "";
      root.previewName = "";
      grid.positionViewAtBeginning();
    }
  }

  GridView {
    id: grid
    anchors.top: parent.top
    anchors.topMargin: root.searchable ? search.y + search.height + 8 : 44
    anchors.horizontalCenter: parent.horizontalCenter
    width: root.columns * cellWidth
    readonly property int visibleRows: Math.max(1, Math.min(3,
      Math.floor(((root.parent?.height ?? 800) * 0.66 - 104) / cellHeight)))
    height: Math.min(visibleRows, Math.ceil(root.candidates.length / Math.max(1, root.columns))) * cellHeight
    cellWidth: 104
    cellHeight: 140
    clip: true
    model: root.filtered
    ScrollBar.vertical: ScrollBar {}
    Text {
      visible: !grid.count && root.searchable
      anchors.centerIn: parent
      color: "#d9b98b"
      text: search.predicate ? "没有符合条件的武将或翼从" : "请检查搜索条件和括号"
    }

    delegate: Item {
      required property string modelData
      width: grid.cellWidth
      height: grid.cellHeight

      ZiqiaoGeneralCard {
        id: card
        anchors.centerIn: parent
        generalName: parent.modelData
        personalFactions: root.personalFactions[generalName]
        selectable: true
        selected: root.selectedName === generalName
        chosenInBox: root.selectedName === generalName
        dataModel: {
          const properties = { heg: true, inPosition: root.isDeputy ? -1 : 1 };
          properties.hasCompanion = root.matchesPartner(generalName);
          return Ltk.createGeneralCardModel(generalName, properties);
        }

        HoverHandler {
          cursorShape: Qt.PointingHandCursor
          onHoveredChanged: {
            if (hovered) {
              dismissPreview.stop();
              root.previewName = card.generalName;
            } else if (root.previewName === card.generalName) {
              dismissPreview.restart();
            }
          }
        }
        onClicked: root.selectedName = root.selectedName === generalName ? "" : generalName
        Connections {
          target: root
          function onSelectedNameChanged() { card.selected = root.selectedName === card.generalName; }
        }
      }
    }
  }

  DebugRefreshButton {
    id: refresh
    anchors.verticalCenter: buttons.verticalCenter
    stateData: root.refreshState
    searchField: search
    gridView: grid
    selection: ({ general: root.selectedName })
    onRestored: root.selectedName = root.refreshState.general ?? ""
  }

  Row {
    id: buttons
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 12
    x: Math.max((root.width - width) / 2, refresh.visible ? refresh.x + refresh.width + 8 : 0)
    spacing: 8

    MetroButton {
      visible: !root.skillChoices && root.actions.length === 0
      enabled: root.selectedName !== ""
      text: Lua.tr("OK")
      onClicked: Ltk.roomModel.replyToServer({ general: root.selectedName })
    }
    Repeater {
      model: root.availableActions
      delegate: MetroButton {
        required property string modelData
        enabled: root.selectedName !== ""
        text: Lua.tr(modelData)
        onClicked: Ltk.roomModel.replyToServer({ general: root.selectedName, action: modelData })
      }
    }
    MetroButton {
      visible: root.cancelable
      text: root.skillChoices ? "放弃" : Lua.tr("Cancel")
      onClicked: Ltk.roomModel.replyToServer("__cancel")
    }
  }

  Timer {
    id: dismissPreview
    interval: 350
    onTriggered: root.previewName = ""
  }

  Popup {
    id: preview
    parent: root.parent
    visible: root.visible && root.previewName !== ""
    modal: false
    closePolicy: Popup.NoAutoClose
    padding: 12
    width: Math.min(430, (parent?.width ?? 454) - 24)
    readonly property bool fitsRight: root.x + root.width + width + 16 <= (parent?.width ?? 0)
    readonly property bool fitsLeft: root.x >= width + 16
    readonly property bool fitsSide: fitsLeft || fitsRight
    height: Math.min(description.implicitHeight + 2 * padding,
      fitsSide ? (parent?.height ?? 460) - 24 : Math.max(80, root.y - 20))
    x: fitsRight ? root.x + root.width + 8 : fitsLeft ? root.x - width - 8
      : Math.max(8, ((parent?.width ?? width) - width) / 2)
    y: fitsSide ? Math.max(8, Math.min(root.y, (parent?.height ?? height) - height - 8))
      : Math.max(8, root.y - height - 8)

    background: Rectangle {
      radius: 6
      color: "#302419"
      border.color: "#846c48"
    }
    contentItem: ScrollView {
      id: descriptionScroll
      clip: true
      contentWidth: availableWidth

      HoverHandler {
        onHoveredChanged: {
          if (hovered) dismissPreview.stop();
          else dismissPreview.restart();
        }
      }
      DescriptionText {
        id: description
        width: descriptionScroll.availableWidth
        color: "#f0dfb2"
        font.pixelSize: 16
        Connections {
          target: root
          function onPreviewNameChanged() {
            description.clearSavedText();
            description.text = root.descriptionFor(root.previewName);
            descriptionScroll.contentItem.contentY = 0;
          }
        }
      }
    }
  }
}
