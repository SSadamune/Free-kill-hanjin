// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import Fk.Components.Common
import LunarLtk
import LunarLtk.Components
import LunarLtk.Pages.Popups

GraphicsBox {
  id: root
  required property var cards
  property var refreshState: null
  property var selected: refreshState?.ids ?? []
  readonly property var filtered: search.predicate
    ? cards.filter(card => search.predicate(term => card.keywords.toLowerCase().includes(term))) : []
  readonly property bool compact: width < 570 || height < 420
  width: Math.min(850, (parent?.width ?? 880) - 24)
  height: Math.min(480, (parent?.height ?? 610) - 28)
  // 两种核心的 GraphicsBox 都使用 DragHandler，仅外置核心提供 movable。
  // 禁用外框拖动，避免与内部的选牌滚动手势争抢。
  Component.onCompleted: {
    for (const item of root.data) {
      if (item instanceof DragHandler) item.enabled = false;
    }
  }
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
  DebugSearchField {
    id: search
    objectName: "debugCardSearch"
    width: Math.min(260, root.width * 0.42)
    placeholderText: "牌名或标记，可用 & | ( )"
    example: "(杀 | 决斗) & 合纵"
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
      text: search.predicate ? "没有符合条件的牌" : "请检查搜索条件和括号"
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
