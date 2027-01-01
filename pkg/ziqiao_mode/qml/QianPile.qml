// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import Fk
import LunarLtk
import LunarLtk.Components

// 与 ViewPile 的布局一致。每张签按本轮牌名记录单独设置查看用的牌面模型。
ColumnLayout {
  id: root
  anchors.fill: parent
  required property var cards
  signal finish()

  BigGlowText {
    Layout.fillWidth: true
    Layout.preferredHeight: childrenRect.height + 4
    text: Lua.tr("$ziqiao_qian")
  }

  GridView {
    cellWidth: 97
    cellHeight: 134
    Layout.preferredWidth: root.width - root.width % cellWidth
    Layout.fillHeight: true
    Layout.alignment: Qt.AlignHCenter
    clip: true
    model: root.cards
    delegate: CardItem {
      id: face
      required property var modelData
      autoBack: false
      dataModel: Ltk.createCardModel(modelData.id, {
        selectable: !modelData.shown,
        prohibitReason: modelData.shown ? "展示过" : "",
      })
      // 原生牌面标记列在牌心，会盖住竖排提示。只把本回合的实体标记放在牌底。
      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        width: parent.width - 4
        height: 18
        radius: 2
        color: "#f0ebd1"
        visible: face.known && !!face.modelData.shownThisTurn
        Text {
          anchors.fill: parent
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
          font.pixelSize: 12
          fontSizeMode: Text.HorizontalFit
          color: "#554b3f"
          text: Lua.tr("@@ziqiao_qiuqian-turn")
        }
      }
    }
  }
}
