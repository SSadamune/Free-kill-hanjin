// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic
import Fk

Basic.Popup {
  id: popup
  objectName: "ziqiaoDerivedSkillsPopup"
  property Item sourcePanel
  property int holderId
  readonly property real unit: Config.winScale
  readonly property var skills: sourcePanel?.photo?.playerid === holderId
    ? sourcePanel.managedStates.find(s => s.action === "derivedSkills")?.skills ?? [] : []

  function openFor(panel, playerId) {
    holderId = playerId
    sourcePanel = panel
    if (skills.length) open()
  }
  function closeIfEmpty() {
    if (visible && !skills.length) close()
  }
  onSkillsChanged: if (visible && !skills.length) Qt.callLater(closeIfEmpty)
  onClosed: sourcePanel = null
  onOpened: list.contentY = 0
  parent: Controls.Overlay.overlay
  anchors.centerIn: parent
  width: Math.min(parent.width - 24, 510 * unit)
  padding: 18 * unit
  focus: true
  modal: true
  dim: false
  closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
  background: Rectangle {
    radius: 6 * popup.unit
    color: "#f529251f"
    border.color: "#b99b66"
  }
  contentItem: Column {
    spacing: 12 * popup.unit
    Text {
      text: "衍生技能"
      font.family: Config.libianName
      font.pixelSize: 24 * popup.unit
      color: "#f4da9e"
    }
    Flickable {
      id: list
      width: parent.width
      height: Math.min(contentHeight, popup.parent.height * 0.57)
      contentHeight: rows.height
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      Controls.ScrollBar.vertical: Basic.ScrollBar {}
      Column {
        id: rows
        width: list.width - 12 * popup.unit
        spacing: 12 * popup.unit
        Repeater {
          model: popup.skills
          delegate: Column {
            required property var modelData
            width: rows.width
            spacing: 6 * popup.unit
            Rectangle { width: parent.width; height: 1; color: "#78654b" }
            Text {
              width: parent.width
              text: parent.modelData.heading
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              font.pixelSize: 18 * popup.unit
              font.bold: true
              color: "#f4da9e"
            }
            Text {
              width: parent.width
              text: parent.modelData.description.replace(/\n/g, "<br/>")
              textFormat: Text.RichText
              wrapMode: Text.Wrap
              font.pixelSize: 16 * popup.unit
              color: "#fff0d2"
            }
          }
        }
      }
    }
    Basic.Button {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "关闭"
      font.pixelSize: 16 * popup.unit
      horizontalPadding: 24 * popup.unit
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
