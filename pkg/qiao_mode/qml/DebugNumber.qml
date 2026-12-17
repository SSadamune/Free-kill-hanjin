// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls
import Fk
import LunarLtk

Item {
  id: root
  property bool damage: false
  property int maximum: 1
  property int nature: 1
  readonly property var scene: Ltk.roomScene
  readonly property Item progress: scene?.progress ?? null
  width: 0
  height: 0

  // 与原生 optionbox 相同，finish 只写交互值，不重建已选目标。
  function submit() {
    const data = damage ? { nature: nature, amount: amount.value } : amount.value;
    Lua.updateRequestUI("Interaction", "1", "finish", data);
  }
  function clicked() {}
  function clear() {}

  Rectangle {
    parent: root.progress?.parent ?? root
    readonly property bool ready: root.progress !== null && parent === root.progress.parent
    anchors.horizontalCenter: ready ? root.progress.horizontalCenter : undefined
    anchors.bottom: ready ? root.progress.top : undefined
    anchors.bottomMargin: root.progress ? Math.max(0, prompt.implicitHeight - root.progress.height) + 8 : 0
    visible: root.visible && (root.scene?.skillInteraction.visible ?? false)
    width: controls.implicitWidth + 16
    height: controls.implicitHeight + 8
    radius: 6
    color: "#ef302419"
    border.color: "#a98a5b"
    z: 2

    Text {
      id: prompt
      visible: false
      text: root.scene?.dataModel.promptText ?? ""
      textFormat: Text.RichText
      font.pixelSize: 16
      font.family: Config.libianName
    }
    Row {
      id: controls
      anchors.centerIn: parent
      spacing: 6
      Repeater {
        model: root.damage ? ["无属性", "火", "雷", "冰"] : []
        delegate: RadioButton {
          required property int index
          required property string modelData
          anchors.verticalCenter: parent.verticalCenter
          text: modelData
          palette.windowText: "#ffe9b8"
          checked: root.nature === index + 1
          onClicked: {
            root.nature = index + 1;
            root.submit();
          }
        }
      }
      SpinBox {
        id: amount
        objectName: "debugAmount"
        anchors.verticalCenter: parent.verticalCenter
        from: 1
        to: root.maximum
        value: 1
        editable: true
        onValueModified: root.submit()
      }
    }
  }
}
