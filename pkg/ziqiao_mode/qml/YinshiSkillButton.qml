// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls

Controls.AbstractButton {
  id: button
  width: 56
  height: width
  padding: 0
  hoverEnabled: true
  readonly property bool highlighted: hovered || visualFocus
  opacity: enabled ? 1 : 0.6
  scale: down ? 0.94 : highlighted ? 1.05 : 1
  Behavior on scale { NumberAnimation { duration: 90 } }

  // 圆外仍属于武将牌，点到四角不会误发动。
  containmentMask: QtObject {
    function contains(point: point): bool {
      const r = button.width / 2;
      return (point.x - r) ** 2 + (point.y - r) ** 2 <= r ** 2;
    }
  }

  background: Rectangle {
    radius: width / 2
    border.color: "#351907"
    gradient: Gradient {
      GradientStop { position: 0; color: "#fff2b6" }
      GradientStop { position: 0.48; color: "#c58c40" }
      GradientStop { position: 1; color: "#ffda85" }
    }
    Rectangle {
      anchors.fill: parent
      anchors.margins: 3
      radius: width / 2
      border.color: "#50200d"
      gradient: Gradient {
        GradientStop { position: 0; color: button.highlighted ? "#c6502e" : "#92371f" }
        GradientStop { position: 1; color: "#400e0c" }
      }
      Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: width / 2
        color: "transparent"
        border.color: button.highlighted ? "#ffdf88" : "#b97f43"
      }
    }
  }
  contentItem: Text {
    text: button.text
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    font.pixelSize: 18
    font.bold: true
    color: "#fff1bd"
    style: Text.Raised
    styleColor: "#380a08"
  }
}
