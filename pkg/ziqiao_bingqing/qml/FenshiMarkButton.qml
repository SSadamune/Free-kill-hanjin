// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import Fk
import LunarLtk

Controls.AbstractButton {
  id: button
  objectName: "ziqiaoFenshiButton"
  required property var rows
  required property int holderId
  hoverEnabled: true
  implicitWidth: 58
  implicitHeight: 21
  padding: 0
  text: Lua.tr("ziqiao_fenshi")

  background: Rectangle {
    radius: 4
    color: button.down ? "#383020" : "#59432b"
    border.color: button.hovered || button.visualFocus ? "#fff0b4" : "#cfaa64"
  }
  contentItem: Text {
    text: button.text
    font.family: Config.libianName
    font.pixelSize: 15
    color: "#ffdf99"
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
  }
  Controls.ToolTip {
    visible: button.visible && button.hovered
    delay: 300
    text: Lua.tr(":ziqiao_fenshi")
  }

  onClicked: {
    const component = Qt.createComponent(
      "packages/ziqiao_hanjin/pkg/ziqiao_bingqing/qml/FenshiPanel.qml");
    if (component.status === Component.Ready)
      Ltk.roomScene.showInfoPopup(component, { rows: button.rows });
  }
}
