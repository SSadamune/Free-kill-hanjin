// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Fk
import Fk.Components.Common
import LunarLtk

ColumnLayout {
  id: root
  anchors.fill: parent
  property string name  // The native mark loader supplies the full mark key.
  required property var rows
  spacing: 8

  Text {
    Layout.fillWidth: true
    text: "天下纷势录"
    color: "#ffe6b1"
    font.family: Config.libianName
    font.pixelSize: 22
    font.bold: true
    horizontalAlignment: Text.AlignHCenter
  }

  Flickable {
    id: viewport
    Layout.fillWidth: true
    Layout.fillHeight: true
    clip: true
    contentWidth: width
    contentHeight: list.height
    flickableDirection: Flickable.VerticalFlick
    Controls.ScrollBar.vertical: Controls.ScrollBar {}

    Column {
      id: list
      width: viewport.width
      spacing: 6

      Repeater {
        model: root.rows

        Column {
          required property var modelData
          width: list.width
          spacing: 2

          Row {
            width: parent.width
            spacing: 8
            Text {
              text: modelData.name
              color: "#ffe6b1"
              font.pixelSize: 16
              font.bold: true
            }
            Text {
              text: modelData.status
              color: modelData.status === "已获得" ? "#9ed98b"
                : modelData.status === "可发动" ? "#f0d36b" : "#b8b8b8"
              font.pixelSize: 14
            }
          }
          Text {
            width: parent.width
            text: modelData.description
            color: "#ddd2b7"
            font.pixelSize: 13
            wrapMode: Text.Wrap
          }
          Rectangle {
            width: parent.width
            height: 1
            color: "#55452f"
          }
        }
      }
    }
  }

  MetroButton {
    Layout.alignment: Qt.AlignHCenter
    text: Lua.tr("ziqiao_fenshi_close")
    onClicked: Ltk.roomScene.closeInfoPopup()
  }
}
