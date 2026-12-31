// SPDX-License-Identifier: GPL-3.0-or-later
// 复用引擎原生 OKCancelButton / SkipNullification 的 MetroButton 样式，
// 供汉晋通用「跳过可选询问」公共接口在底部操作栏展示。
import QtQuick
import QtQuick.Controls.Basic as Basic
import Fk
import Fk.Components.Common

Item {
  id: root
  objectName: "ziqiaoPromptSkipButton"
  property string text
  property bool checkbox: false
  signal clicked()
  width: Math.max(136, button.title.implicitWidth + 44, checkbox ? check.implicitWidth : 0)
  height: 56

  MetroButton {
    id: button
    visible: !root.checkbox
    anchors.fill: parent
    padding: 8
    text: root.text
    textFont.bold: true
    textFont.family: Config.libianName
    textFont.pixelSize: 20
    title.style: Text.Outline
    onClicked: root.clicked()
  }

  Basic.CheckBox {
    id: check
    objectName: "ziqiaoPromptSkipCheck"
    visible: root.checkbox
    anchors.centerIn: parent
    text: root.text
    font.family: Config.libianName
    font.pixelSize: 20
    font.bold: true
    palette.windowText: "#ffedc3"
    palette.text: "#ffedc3"
    background: Rectangle {
      radius: 5
      color: "#ed2a211b"
      border.color: "#bd9760"
    }
    onClicked: {
      checked = false;
      root.clicked();
    }
  }
}
