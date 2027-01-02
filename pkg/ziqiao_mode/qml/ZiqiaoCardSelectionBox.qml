// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Fk
import Fk.Components.Common
import LunarLtk
import LunarLtk.Components
import LunarLtk.Pages.Popups

pragma ComponentBehavior: Bound

GraphicsBox {
  id: root

  required property string kind
  required property var groups
  property string prompt: ""
  property var visibility: ({})
  property int minimum: 0
  property int maximum: candidates.length
  property var choices: ["OK"]
  property var cancelChoices: []
  property var disabledCards: []
  property string filterSkill: ""
  property string poxiType: ""
  property bool cancelable: false
  property var extra: ({})
  property var board: ({})
  property var players: []

  readonly property var roomScene: Ltk.roomScene
  readonly property var candidates: {
    const ids = new Set();
    for (const row of groups) for (const id of row[1]) ids.add(id);
    return Array.from(ids);
  }
  readonly property var selectedIds: selection.selected
  readonly property bool canConfirm: selection.canConfirm
  signal replied(var reply)
  onReplied: reply => Ltk.roomModel.replyToServer(reply)

  title.text: kind === "poxi"
    ? Ltk.processPrompt(Ltk.poxiPrompt(poxiType, groups, extra, selectedIds))
    : Ltk.processPrompt(prompt || "$ChooseCard")
  title.width: width - 24
  title.wrapMode: Text.Wrap
  title.anchors.topMargin: 4 + selectionHintRow
  readonly property real selectionHintRow: minimum > 0 ? selectionHint.implicitHeight + 4 : 0
  width: Math.min(770, Math.max(280, (roomScene?.width ?? 800) - 24))
  height: 74 + title.implicitHeight + selectionHintRow
    + Math.min(rows.implicitHeight, Math.max(132, (roomScene?.height ?? 550) - 136 - title.implicitHeight - selectionHintRow))

  CardSelectionState {
    id: selection
    candidates: root.candidates
    minimum: root.minimum
    minimumFor: ids => root.poxiType === "ziqiao_dianhua_select" && ids.length
      ? 1 + (root.extra?.options?.[ids[0]]?.count ?? 0) : root.minimum
    maximum: root.maximum
    filter: (id, prefix) => !root.disabledCards.includes(id)
      && (root.kind !== "poxi" || Ltk.poxiFilter(root.poxiType, id, prefix, root.groups, root.extra))
    feasible: ids => root.kind !== "poxi" || Ltk.poxiFeasible(root.poxiType, ids, root.groups, root.extra)
  }

  Component.onCompleted: selection.selectRequired()

  SelectionHint {
    id: selectionHint
    objectName: "ziqiaoPopupSelectionHint"
    cards: Math.max(0, selection.minimumFor(root.selectedIds) - root.selectedIds.length)
    width: root.width - 24
    anchors.top: parent.top
    anchors.topMargin: 4
    anchors.horizontalCenter: parent.horizontalCenter
  }

  function rowCards(index) {
    if (kind !== "board" || !selectedIds.length) return groups[index][1];
    const chosen = selectedIds[0];
    const from = board[chosen];
    return from === index ? Array.from(groups[index][1]).filter(id => id !== chosen) : [...groups[index][1], chosen];
  }

  function choiceEnabled(choice, index) {
    const ids = selectedIds;
    return canConfirm && (kind !== "choice" || index === 0 || !filterSkill
      || Lua.fn(`Fk.skill_skels['${filterSkill}'].extra.choiceFilter`)(ids, choice, extra));
  }

  function submit(choice, index) {
    if (!choiceEnabled(choice, index)) return;
    const ids = selectedIds;
    if (kind === "choice") replied({ cards: ids, choice });
    else if (kind === "card" || kind === "ag") replied(ids[0]);
    else if (kind === "board") replied({ cardId: ids[0], pos: board[ids[0]] });
    else replied(ids);
  }

  Flickable {
    anchors.top: root.title.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: actions.top
    anchors.margins: 12
    contentWidth: width
    contentHeight: rows.implicitHeight
    clip: true
    Controls.ScrollBar.vertical: Controls.ScrollBar {}

    Column {
      id: rows
      width: parent.width
      spacing: 8

      Repeater {
        model: root.groups
        delegate: RowLayout {
          id: row
          required property int index
          required property var modelData
          width: rows.width
          visible: root.kind === "board" || modelData[1].length > 0

          PoxiLabel {
            Layout.alignment: Qt.AlignVCenter
            visible: text !== ""
            text: Lua.tr(root.kind === "board" ? Ltk.getPlayerStr(root.players[row.index]) : row.modelData[0])
          }

          Flow {
            Layout.fillWidth: true
            spacing: 5
            Repeater {
              model: root.rowCards(row.index)
              delegate: CardItem {
                id: card
                required property int modelData
                objectName: "ziqiaoSelectCard-" + modelData
                autoBack: false
                markVisible: known
                dataModel: Ltk.createCardModel(modelData, {
                  known: root.visibility[modelData] === undefined || !!root.visibility[modelData],
                  virtName: root.kind === "board"
                    ? Ltk.getVirtualEquipData(root.players[root.board[modelData]], modelData)?.name ?? ""
                    : root.extra?.virtualNames?.[modelData] ?? "",
                })
                chosenInBox: root.selectedIds.includes(modelData)
                selectable: selection.canToggle(modelData)
                onClicked: selection.toggle(modelData)

                Rectangle {
                  anchors.bottom: parent.bottom
                  anchors.horizontalCenter: parent.horizontalCenter
                  visible: seatLabel.text !== ""
                  width: seatLabel.implicitWidth + 10
                  height: seatLabel.implicitHeight + 4
                  color: "#dc202025"
                  radius: 3
                  z: 10
                  Text {
                    id: seatLabel
                    anchors.centerIn: parent
                    text: root.extra?.equipLabels?.[card.modelData] ?? ""
                    color: "#fff2c3"
                    font.pixelSize: 15
                    font.bold: true
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  Row {
    id: actions
    spacing: 8
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 10

    MetroButton {
      visible: root.kind === "poxi" && root.maximum > 1
      text: Lua.tr("Revert Selection")
      onClicked: selection.invert()
    }
    Repeater {
      model: root.choices
      MetroButton {
        required property int index
        required property string modelData
        objectName: "ziqiaoSelectAction-" + index
        text: Ltk.processPrompt(modelData)
        enabled: root.choiceEnabled(modelData, index)
        onClicked: root.submit(modelData, index)
      }
    }
    Repeater {
      model: root.cancelChoices
      MetroButton {
        required property string modelData
        text: Ltk.processPrompt(modelData)
        onClicked: root.replied({ cards: [], choice: modelData })
      }
    }
    MetroButton {
      visible: root.cancelable
      text: Lua.tr("Cancel")
      onClicked: root.replied(root.kind === "ag" ? "" : [])
    }
  }
}
