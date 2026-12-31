// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import Fk

Controls.AbstractButton {
  id: button
  objectName: "ziqiaoCiButton"
  required property var cards
  visible: cards != null
  hoverEnabled: true
  implicitWidth: 21
  implicitHeight: 21
  padding: 0
  text: Lua.tr("@[ziqiao_ci]")
  Accessible.name: text + " " + (cards?.length ?? 0)

  Controls.ToolTip {
    visible: button.visible && button.hovered
    delay: 300
    text: Lua.tr(":@[ziqiao_ci]")
  }

  background: Rectangle {
    radius: width / 2
    color: "transparent"
    border.color: "#fff0b4"
    visible: button.hovered || button.visualFocus
  }
  contentItem: Image {
    source: SkinBank.getMarkPic("ziqiao_ci")
    fillMode: Image.PreserveAspectFit
    opacity: button.down ? 0.8 : 1
  }
  Text {
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    text: button.cards?.length ?? 0
    visible: button.cards != null && button.cards.length !== 1
    font.bold: true
    font.pixelSize: 11
    color: "white"
    style: Text.Outline
    styleColor: "#392918"
  }
}
