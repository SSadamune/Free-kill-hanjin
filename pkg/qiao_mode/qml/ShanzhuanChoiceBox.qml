// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import Fk
import Fk.Components.Common
import LunarLtk
import LunarLtk.Pages.Popups

pragma ComponentBehavior: Bound

GraphicsBox {
  id: root

  required property var choices
  required property var allChoices
  required property string prompt

  width: 480
  height: root.title.height + content.implicitHeight + 36
  title.text: Lua.tr(prompt)

  function submit(result) {
    close();
    Ltk.roomModel.replyToServer(result);
  }

  ColumnLayout {
    id: content
    anchors.top: root.title.bottom
    anchors.topMargin: 12
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.leftMargin: 16
    anchors.rightMargin: 16
    spacing: 12

    GridLayout {
      Layout.fillWidth: true
      columns: 2
      uniformCellWidths: true
      columnSpacing: 10
      rowSpacing: 8

      Repeater {
        model: root.allChoices

        MetroButton {
          required property string modelData
          Layout.fillWidth: true
          Layout.preferredHeight: 38
          text: Lua.tr(modelData)
          enabled: root.choices.includes(modelData)
          onClicked: root.submit([modelData])
        }
      }
    }

    MetroButton {
      Layout.alignment: Qt.AlignHCenter
      Layout.preferredWidth: 120
      Layout.preferredHeight: 38
      text: Lua.tr("Cancel")
      onClicked: root.submit([])
    }
  }
}
