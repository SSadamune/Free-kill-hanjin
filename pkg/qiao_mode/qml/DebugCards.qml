// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic
import Fk.Components.Common
import LunarLtk
import LunarLtk.Components
import LunarLtk.Pages.Popups

GraphicsBox {
  id: root
  required property var cards
  property var refreshState: null
  property var selected: refreshState?.ids ?? []
  readonly property var filtered: cards.filter(card => card.keywords.includes(search.text.trim()))
  readonly property bool compact: width < 570 || height < 420
  width: Math.min(850, (parent?.width ?? 880) - 24)
  height: Math.min(570, (parent?.height ?? 610) - 28)
  movable: false
  background.opacity: 0.94

  function toggle(id) {
    selected = selected.includes(id) ? selected.filter(value => value !== id) : selected.concat(id);
  }

  Text {
    anchors.left: parent.left
    anchors.leftMargin: 16
    anchors.verticalCenter: search.verticalCenter
    text: "选牌  ·  " + root.filtered.length + " 张    已选 " + root.selected.length + " 张"
    font.pixelSize: root.compact ? 14 : 18
    color: "#f4dfa7"
  }
  Basic.TextField {
    id: search
    objectName: "debugCardSearch"
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.margins: 12
    width: Math.min(260, root.width * 0.42)
    placeholderText: "搜索牌名或标记"
    color: "#ffedc3"
    placeholderTextColor: "#c8ad82"
    background: Rectangle {
      radius: 4
      color: "#241d17"
      border.color: search.activeFocus ? "#ffd783" : "#967850"
    }
    onTextChanged: grid.positionViewAtBeginning()
  }

  GridView {
    id: grid
    anchors.top: search.bottom
    anchors.bottom: buttons.top
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.margins: 10
    clip: true
    cellWidth: width / Math.max(1, Math.floor(width / (root.compact ? 84 : 103)))
    cellHeight: root.compact ? 110 : 140
    model: root.filtered
    Controls.ScrollBar.vertical: Controls.ScrollBar {}
    delegate: Item {
      id: slot
      required property var modelData
      width: grid.cellWidth
      height: grid.cellHeight
      readonly property bool chosen: root.selected.includes(modelData.id)
      property CardModel face: null

      function refresh() {
        if (face) face.destroy();
        const model = Ltk.createCardModel(modelData.id, { selectable: true, known: true, markVisible: true });
        const marks = [...model.marks];
        for (const { k, v } of modelData.marks ?? []) Ltk.setMark(marks, k, v);
        model.marks = marks;
        face = model;
      }
      onModelDataChanged: refresh()
      Component.onCompleted: if (!face) refresh()
      Component.onDestruction: if (face) face.destroy()

      Rectangle {
        anchors.centerIn: parent
        width: card.width + 6
        height: card.height + 6
        color: "transparent"
        radius: 6
        border.width: 3
        border.color: "#ffc555"
        visible: slot.chosen
      }
      CardItem {
        id: card
        anchors.centerIn: parent
        cardScale: root.compact ? 0.76 : 1
        enabled: false
        showDetail: false
        dataModel: slot.face ?? covered
        CardModel { id: covered; known: false; selectable: true }
      }
      MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle(slot.modelData.id)
        Controls.ToolTip {
          delay: 250
          visible: mouse.containsMouse || mouse.pressed
          width: Math.min(360, root.width - 30)
          contentItem: Text {
            wrapMode: Text.Wrap
            textFormat: Text.RichText
            font.pixelSize: 15
            color: "#ffedc3"
            text: "<b>位置：" + slot.modelData.location + "</b><br/>" + Ltk.getCardDescription(slot.modelData.id)
          }
          background: Rectangle { color: "#302419"; radius: 5; border.color: "#a98a5b" }
        }
      }
    }
    Text {
      visible: !grid.count
      anchors.centerIn: parent
      color: "#d9b98b"
      text: "没有符合条件的牌"
    }
  }

  DebugRefreshButton {
    id: refresh
    anchors.verticalCenter: buttons.verticalCenter
    stateData: root.refreshState
    searchField: search
    gridView: grid
    selection: ({ ids: root.selected })
  }

  Row {
    id: buttons
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 10
    x: Math.max((root.width - width) / 2, refresh.visible ? refresh.x + refresh.width + 8 : 0)
    spacing: 12
    MetroButton {
      text: "获得"
      enabled: root.selected.length > 0
      onClicked: Ltk.roomModel.replyToServer({ ids: root.selected })
    }
    MetroButton {
      text: "取消"
      onClicked: Ltk.roomModel.replyToServer("__cancel")
    }
  }
}
