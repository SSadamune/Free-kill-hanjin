// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls

// 原生 SkillArea 用独立的 Repeater 区分普通、预亮和主动技能。预亮保留原处理。
Item {
  id: root
  required property Item dashboard
  required property var controls
  signal changeRequested(string skill, bool muted, int seat)
  signal debugRequested()
  readonly property Item area: dashboard?.children.find(c => "not_active_buttons" in c) ?? null
  readonly property var buttons: area?.not_active_buttons ?? null
  readonly property var active: area?.skill_buttons ?? null

  function attachDebug(button) {
    if (button?.dataModel.origName === "ziqiao_debug" &&
        !button.children.some(c => c.objectName === "ziqiaoDebugShortcut"))
      shortcut.createObject(button, { button: button });
  }
  Connections {
    target: root.active
    function onItemAdded(index, item) { root.attachDebug(item); }
  }
  Component {
    id: shortcut
    Rectangle {
      id: debugLink
      objectName: "ziqiaoDebugShortcut"
      required property Item button
      anchors.fill: parent
      anchors.margins: 2
      radius: 5
      color: "transparent"
      border.color: "#cfb06e"
      visible: !!root.controls.debug?.length && !button.dataModel.enabled && !button.dataModel.selected
      Connections {
        target: button.data.find(obj => obj instanceof TapHandler) ?? null
        function onTapped(point, mouseButton) {
          if (debugLink.visible && (mouseButton === Qt.LeftButton || mouseButton === Qt.NoButton))
            root.debugRequested();
        }
      }
    }
  }

  function attach(button) {
    if (!button || button.children.some(c => c.objectName === "ziqiaoPromptToggle")) return;
    toggle.createObject(button, { button: button });
  }
  Connections {
    target: root.buttons
    function onItemAdded(index, item) { root.attach(item); }
  }
  Component.onCompleted: {
    for (let i = 0; i < (active?.count ?? 0); ++i) attachDebug(active.itemAt(i));
    for (let i = 0; i < (buttons?.count ?? 0); ++i) attach(buttons.itemAt(i));
  }

  Component {
    id: toggle
    Item {
      id: control
      objectName: "ziqiaoPromptToggle"
      required property Item button
      readonly property string skill: button.dataModel.origName
      readonly property var muted: root.controls.buttons?.[skill]
      anchors.fill: parent
      z: 4
      visible: typeof muted === "boolean" && !button.dataModel.isPrelight && !button.dataModel.isActive

      // 原生普通按钮按技能名的隐式宽度排版，为禁用符号预留位置，切换时不挪动相邻按钮。
      readonly property Item title: button.children.find(item => item instanceof Text) ?? null
      Binding {
        target: control.title
        property: "rightPadding"
        when: control.visible && control.title !== null
        value: 20
      }

      // 复用技能按钮的原生点击判定，保留右键和长按查看详情、拖动技能区的行为。
      Connections {
        target: control.visible ? control.button.data.find(obj => obj instanceof TapHandler) ?? null : null
        function onTapped(point, mouseButton) {
          if (mouseButton === Qt.LeftButton || mouseButton === Qt.NoButton)
            root.changeRequested(control.skill, !control.muted, root.controls.seat);
        }
      }
      HoverHandler { id: hover }
      Controls.ToolTip.visible: hover.hovered && control.visible
      Controls.ToolTip.delay: 450
      Controls.ToolTip.text: control.muted ? "点击恢复询问" : "点击关闭询问"

      PromptMutedIcon { visible: control.muted === true }
    }
  }
}
