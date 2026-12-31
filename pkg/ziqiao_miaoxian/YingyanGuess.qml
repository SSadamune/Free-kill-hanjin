// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import LunarLtk
import LunarLtk.Pages.Popups
import "../ziqiao_mode/qml" as Ziqiao

pragma ComponentBehavior: Bound

GraphicsBox {
  id: root
  required property var names
  required property var pending
  required property int attempt
  readonly property var types: ["basic", "trick", "equip"]
  width: Math.min(680, (Ltk.roomScene?.width ?? 750) - 28)
  height: Math.min(430, (Ltk.roomScene?.height ?? 500) - 24)
  title.text: "应验  " + attempt + "/5    " + pending.from + "号位扣置一张手牌"
    + (pending.targets?.length ? "  →  " + pending.targets.join("、") + "号位" : "")
    + "\n点击牌名猜测，猜对可令你或用牌者摸一张牌"
  title.width: width - 26
  title.font.pixelSize: width >= 480 ? 16 : 14
  title.wrapMode: Text.Wrap

  Ziqiao.SelectionBoxFit { box: root }

  Controls.TabBar {
    id: tabs
    anchors { top: root.title.bottom; left: parent.left; right: parent.right; margins: 16; topMargin: 8 }
    Repeater {
      model: ["基本牌", "锦囊牌", "装备牌"]
      delegate: Controls.TabButton { required property string modelData; text: modelData }
    }
  }

  GridView {
    id: grid
    anchors { top: tabs.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14 }
    clip: true
    cellHeight: 45
    cellWidth: width / Math.max(1, Math.floor(width / 110))
    model: root.names.filter(item => item.category === root.types[tabs.currentIndex])
    onModelChanged: positionViewAtBeginning()
    Controls.ScrollBar.vertical: Controls.ScrollBar {}
    delegate: Controls.Button {
      required property var modelData
      width: grid.cellWidth - 6
      height: grid.cellHeight - 4
      text: modelData.label
      font.pixelSize: text.length > 6 ? 12 : 15
      onClicked: {
        const reply = { name: modelData.name };
        root.close();
        Ltk.roomModel.replyToServer(reply);
      }
    }
  }
}
