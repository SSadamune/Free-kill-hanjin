// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Rectangle {
  objectName: "ziqiaoPromptMuted"
  width: 18
  height: width
  anchors.right: parent.right
  anchors.verticalCenter: parent.verticalCenter
  radius: width / 2
  color: "#c51c0e0b"
  border.width: 2.5
  border.color: "#ff4848"
  Rectangle {
    anchors.centerIn: parent
    width: parent.width - 3
    height: 2.5
    rotation: -45
    color: parent.border.color
    antialiasing: true
  }
}
