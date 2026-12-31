// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic
import Fk

Basic.Popup {
  id: popup
  objectName: "ziqiaoInteractionSettings"
  required property int dashboardId
  property real uiScale: 1
  property Item sourcePanel: null
  property int holderId: -1
  signal resume(string skipId, int targetId)

  // 始终读取受控座位的最新状态，阶段结束、失去控制权或最后一项恢复时收起。
  readonly property var options: holderId === dashboardId && sourcePanel
    ? sourcePanel.states.find(s => s.action === "ziqiao_interaction_settings")?.options ?? [] : []
  function openFor(panel, seat) {
    if (seat !== dashboardId) return;
    holderId = seat;
    sourcePanel = panel;
    if (options.length) open();
  }
  onOptionsChanged: if (visible && !options.length) close()
  onClosed: sourcePanel = null

  parent: Controls.Overlay.overlay
  anchors.centerIn: parent
  width: Math.min(parent.width - 24, 406 * uiScale)
  padding: 18 * uiScale
  focus: true
  modal: true
  dim: false
  closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
  background: Rectangle {
    radius: 6 * popup.uiScale
    color: "#f529251f"
    border.color: "#b99b66"
  }
  contentItem: Column {
    spacing: 8 * popup.uiScale
    Text {
      text: "交互设置"
      font.family: Config.libianName
      font.pixelSize: 24 * popup.uiScale
      color: "#f4da9e"
    }
    Text {
      text: "取消勾选即可恢复对应的询问。"
      font.pixelSize: 14 * popup.uiScale
      color: "#d6c7ae"
    }
    Rectangle { width: parent.width; height: 1; color: "#78654b" }
    Repeater {
      model: popup.options
      delegate: Basic.CheckBox {
        id: choice
        required property var modelData
        objectName: "ziqiaoSkipOption_" + modelData.id
        width: parent.width
        checked: true
        text: modelData.label
        font.pixelSize: 17 * popup.uiScale
        spacing: 10 * popup.uiScale
        padding: 8 * popup.uiScale
        palette.base: "#ebc782"
        palette.text: "#302316"
        palette.windowText: "#302316"
        palette.highlight: "#ebc782"
        background: Rectangle {
          radius: 3
          color: choice.hovered || choice.activeFocus ? "#594833" : "#393128"
        }
        contentItem: Text {
          leftPadding: choice.indicator.width + choice.spacing
          text: choice.text
          font: choice.font
          color: "#fff0d2"
          wrapMode: Text.Wrap
          verticalAlignment: Text.AlignVCenter
        }
        onToggled: if (!checked) popup.resume(modelData.id, popup.holderId)
      }
    }
    Basic.Button {
      objectName: "ziqiaoSettingsClose"
      anchors.horizontalCenter: parent.horizontalCenter
      text: "关闭"
      font.pixelSize: 16 * popup.uiScale
      horizontalPadding: 24 * popup.uiScale
      background: Rectangle {
        radius: 3
        color: parent.down ? "#755536" : parent.hovered ? "#654d32" : "#463825"
        border.color: "#b99b66"
      }
      palette.buttonText: "#f4da9e"
      onClicked: popup.close()
    }
  }
}
