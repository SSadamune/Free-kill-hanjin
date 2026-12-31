// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import Fk.Components.Common
import LunarLtk

MetroButton {
  required property var stateData
  required property Item searchField
  required property GridView gridView
  required property var selection
  signal restored()

  anchors.left: parent.left
  anchors.leftMargin: 12
  visible: !!stateData
  text: "刷新"
  iconSource: Qt.resolvedUrl("../../../image/ui/ziqiao_debug_refresh.svg")
  Controls.ToolTip.visible: hovered
  Controls.ToolTip.delay: 350
  Controls.ToolTip.text: "重置本次操作的倒计时，保留搜索和选择"
  onClicked: Ltk.roomModel.replyToServer(Object.assign({
    refresh: true, query: searchField.text, offset: gridView.contentY - gridView.originY
  }, selection))
  Component.onCompleted: {
    if (!stateData) return;
    searchField.text = stateData.query;
    restored();
    gridView.forceLayout();
    gridView.contentY = gridView.originY + Math.min(stateData.offset,
      Math.max(0, gridView.contentHeight - gridView.height));
  }
}
