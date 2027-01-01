// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk
import "SkillReferenceLinks.js" as Links

Item {
  id: root
  required property Item panel
  required property int playerId
  signal send(string kind)
  signal tap(var button)

  parent: Links.findChild(panel, item => "clicked" in item && item.text === Lua.tr("Give Egg"))
  width: 2
  height: 2
  enabled: !!parent?.enabled && playerId !== 0 && playerId !== -1 && !Config.replaying
  property bool armed: false
  property string lastKind: ""
  readonly property int nextInterval: !lastKind ? 1500 : lastKind === "Shoe" ? 1000 : 500
  onPlayerIdChanged: armed = false
  onParentChanged: armed = false
  onVisibleChanged: if (!visible) armed = false
  onEnabledChanged: if (!enabled) armed = false
  Window.onActiveChanged: if (!Window.active) armed = false

  function pick(roll) {
    return roll < 0.5 ? "Egg" : roll < 0.8 ? "Shoe" : "GiantEgg";
  }

  // 独占小格内的左键，避免等候室按钮按下缩放后将鼠标移出热区。
  // 短按沿用按钮的点击回调，长按后松手不会额外砸蛋。
  TapHandler {
    id: hold
    acceptedDevices: PointerDevice.Mouse
    acceptedButtons: Qt.LeftButton
    gesturePolicy: TapHandler.WithinBounds
    onPressedChanged: {
      if (pressed) {
        root.lastKind = "";
        root.armed = true;
      }
    }
    onTapped: if (root.armed && !root.lastKind) root.tap(root.parent)
  }

  Timer {
    running: hold.pressed && root.armed
    interval: root.nextInterval
    repeat: true
    onTriggered: {
      root.lastKind = root.lastKind ? root.pick(Math.random()) : "Shoe";
      root.send(root.lastKind);
    }
  }
}
