// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import Fk
import Fk.Components.Common

Item {
  id: root
  property var actions: []
  property var current: null
  property bool pending: false
  width: 0
  height: 0

  function clicked() {
    pending = true;
    menu.open();
  }

  function clear() {
    pending = false;
    menu.close();
  }

  function choose(item, value) {
    current = item;
    if (item.options && value === undefined) return;
    clear();
    if (item.maximum) {
      // 切换功能时更新可选目标。之后仅写交互值，保留已选的角色。
      Lua.updateRequestUI("Interaction", "1", "update", {
        action: item.name, value: item.damage ? { nature: 1, amount: 1 } : 1
      });
    } else {
      const choice = { action: item.name };
      if (value !== undefined) choice.value = value;
      Lua.updateRequestUI("Interaction", "1", "finish", choice);
      Lua.updateRequestUI("Button", "OK");
    }
  }

  DebugNumber {
    visible: !!root.current?.maximum
    damage: root.current?.damage ?? false
    maximum: root.current?.maximum ?? 1
    onModified: value => Lua.updateRequestUI("Interaction", "1", "finish",
      { action: root.current.name, value })
  }

  Controls.Popup {
    id: menu
    parent: Controls.Overlay.overlay
    anchors.centerIn: parent
    modal: true
    focus: true
    padding: 16
    readonly property bool second: !!root.current?.options
    readonly property int columns: (parent?.width ?? 700) < 530 ? 2 : (second ? 3 : 4)
    background: Rectangle {
      color: "#f92a211b"
      border.color: "#bd9760"
      radius: 8
    }
    onClosed: {
      if (root.pending) {
        root.pending = false;
        Lua.updateRequestUI("Button", "Cancel");
      }
    }
    contentItem: Column {
      spacing: 12
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: menu.second ? Lua.tr(root.current.name) : "调试"
        font.pixelSize: 20
        font.bold: true
        color: "#ffedc3"
      }
      Grid {
        columns: menu.columns
        spacing: 8
        Repeater {
          model: menu.second ? root.current.options : root.actions
          delegate: MetroButton {
            required property var modelData
            width: 106
            height: 44
            textFont.pixelSize: 18
            text: Lua.tr(menu.second ? modelData : modelData.name)
            enabled: menu.second || modelData.enabled
            Controls.ToolTip.visible: hovered && !menu.second
            Controls.ToolTip.delay: 300
            Controls.ToolTip.text: menu.second ? "" : Lua.tr(":" + modelData.name)
            onClicked: {
              if (menu.second) root.choose(root.current, modelData);
              else root.choose(modelData);
            }
          }
        }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8
        MetroButton {
          visible: menu.second
          text: "返回"
          onClicked: root.current = null
        }
        MetroButton {
          text: "取消"
          onClicked: menu.close()
        }
      }
    }
  }
}
