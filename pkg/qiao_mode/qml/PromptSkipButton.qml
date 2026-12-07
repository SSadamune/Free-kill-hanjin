// SPDX-License-Identifier: GPL-3.0-or-later
// 复用引擎原生 OKCancelButton / SkipNullification 的 MetroButton 样式，
// 供汉晋通用「跳过可选询问」公共接口在底部操作栏展示。
import QtQuick
import Fk
import Fk.Components.Common

MetroButton {
  id: root
  objectName: "qiaoPromptSkipButton"
  width: Math.max(136, title.implicitWidth + padding * 2 + 28)
  height: 56
  padding: 8
  textFont.bold: true
  textFont.family: Config.libianName
  textFont.pixelSize: 20
  title.style: Text.Outline
}
