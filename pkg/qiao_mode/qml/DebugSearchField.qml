// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic
import "DebugSearch.js" as Search

Basic.TextField {
  id: field
  required property string example
  readonly property var predicate: Search.compile(text)
  maximumLength: 256
  anchors.top: parent.top
  anchors.right: parent.right
  anchors.margins: 12
  selectByMouse: true
  color: "#ffedc3"
  placeholderTextColor: "#c8ad82"
  background: Rectangle {
    radius: 4
    color: "#241d17"
    border.color: !field.predicate ? "#ff8278" : field.activeFocus ? "#ffd783" : "#967850"
  }
  Controls.ToolTip.visible: hovered
  Controls.ToolTip.delay: 350
  Controls.ToolTip.text: "& 表示同时满足，| 表示任一满足，括号内优先\n" + example
}
